// [Alien pure view (js) | 179 fns, 3 structs | 70 effectful]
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
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_tls

// export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-ecb-block, aes128-gcm-encrypt, aes128-gcm-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-connect-insecure, acr-tls-handoff, acr-tls-handoff-duplex, acr-tls-read-duplex, acr-tls-read-ahead, acr-tls-record-limit, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-close, acr-tls-close-notify, acr-tls-scrub, acr-tls-close-scrub, acr-tls-session-secrets, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-tls-resumed, acr-tls-take-ticket, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

// import acr_net

// import acr_tls_crypto

// import exp.crypto_field25519

// import exp.crypto_scalar25519

// import acr_tls_asn1

// import acr_tls_msg

// import acr_tls_psk

// import acr_tls_pqc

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
 * 32 fresh bytes straight from the OS CSPRNG (getrandom / arc4random_buf / BCryptGenRandom via the runtime PAL),
 * with no userspace pool to duplicate across fork; sys-random-bytes raises instead of returning short output.
 */
// local
/** @caps !fs-ro @returns {string} */
function acr_tls__random32() {
  const r = sysRandomBytes(32n);
  if ((al_len(r) === 32n)) {
    return r;
  } else {
    throw new Error("acr_tls: OS CSPRNG returned short output");
  }
}

/**
 * Independent handshake secrets expanded with HKDF from one seed (a fresh OS CSPRNG random32 unless eseed is a
 * 32-byte single-use acr_tls_vault seed): an ephemeral X25519 key, a hello random, 64 bytes of ML-KEM randomness.
 */
// local
/** @param {string} eseed @caps !fs-ro @returns {[string, string, string]} */
function acr_tls__tlsRandSet(eseed) {
  const seed = ((al_len(eseed) === 32n) ? eseed : acr_tls__random32());
  return [
    hkdfExpandLabelImpl(seed, "alien key share", "", 32n),
    hkdfExpandLabelImpl(seed, "alien hello random", "", 32n),
    hkdfExpandLabelImpl(seed, "alien mlkem seed", "", 64n)
  ];
}

/** Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys. */
/** @param {string} k @param {string} u @returns {string} */
function acr_tls__x25519Scalarmult(k, u) {
  if (((!(al_len(k) === 32n)) || (!(al_len(u) === 32n)))) {
    throw new Error("X25519 requires 32-byte inputs");
  } else {
    return x25519Raw(k, u);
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
    return fpToBytes(fpMul(fpAdd(z, y), fpInv(fpSub(z, y))));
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
      return [sym("let*"), reverse(acc), [sym("strbuf-to-str"), sym("buf")]];
    } else {
      const pos = ((i === 0n) ? off : [sym("fx+"), off, (i * 4n)]);
      const word = [sym("fxxor"), [sym("fx+"), xsym(i), head(ys)], [sym("bytes-u32-at"), data, pos]];
      return self(self, (i + 1n), tail(ys), cons([[sym("buf"), sym("!strbuf")], [sym("strbuf-push-u32!"), sym("buf"), word]], acc));
    }
  });
  const allBnds = reverse(rounds(rounds, 10n, reverse(initBnds)));
  return [
    sym("let*"),
    allBnds,
    outWords(outWords, 0n, inits, [[[sym("buf"), sym("!strbuf")], [sym("strbuf-new"), 64n]]])
  ];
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

/** AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag (HW AVX2 + native Poly1305). */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} plaintext @returns {string} */
function acr_tls__aeadEncrypt(key, nonce, aad, plaintext) {
  if ((!(al_truthy(acr_tls__chacha20InputsOk(key, 1n, nonce, al_len(plaintext)))))) {
    throw new Error("ChaCha20-Poly1305 requires a 32-byte key and a 12-byte nonce");
  } else {
    return bytesChacha20Poly1305Seal(key, nonce, aad, plaintext);
  }
}

/** AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on malformed input or tag mismatch. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} ciphertextTag @returns {(string | null)} */
function acr_tls__aeadDecrypt(key, nonce, aad, ciphertextTag) {
  const total = al_len(ciphertextTag);
  if (((total < 16n) ||
    (!(al_truthy(acr_tls__chacha20InputsOk(key, 1n, nonce, al_wrap((total - 16n)))))))) {
    return null;
  } else {
    return bytesChacha20Poly1305Open(key, nonce, aad, ciphertextTag);
  }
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

/** FIPS 197 AES-128 single-block encrypt (16-byte key, 16-byte block -> 16-byte output; QUIC header protection). */
/** @param {string} key @param {string} block @returns {string} */
function acr_tls__aes128EcbBlock(key, block) {
  if (((!(al_len(key) === 16n)) || (!(al_len(block) === 16n)))) {
    throw new Error("AES-128-ECB requires 16-byte key and block");
  } else {
    return bytesAes128EcbBlock(key, block);
  }
}

/** AES-128-GCM encrypt: returns ciphertext || 16-byte tag (HW AES-NI + PCLMULQDQ when available). */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} plaintext @returns {string} */
function acr_tls__aes128GcmEncrypt(key, nonce, aad, plaintext) {
  if ((!(al_truthy(acr_tls__aesGcmInputsOk(key, nonce, al_len(plaintext)))))) {
    throw new Error("AES-128-GCM requires a 16-byte key and a 12-byte nonce");
  } else {
    return bytesAes128GcmSeal(key, nonce, aad, plaintext);
  }
}

/** AES-128-GCM decrypt: returns plaintext, or nil on malformed input or tag mismatch. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} ciphertextTag @returns {(string | null)} */
function acr_tls__aes128GcmDecrypt(key, nonce, aad, ciphertextTag) {
  const total = al_len(ciphertextTag);
  if (((total < 16n) || (!(al_truthy(acr_tls__aesGcmInputsOk(key, nonce, al_wrap((total - 16n)))))))) {
    return null;
  } else {
    return bytesAes128GcmOpen(key, nonce, aad, ciphertextTag);
  }
}

/**
 * Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305 and
 * 33-byte (suite-tagged) keys AES-256-GCM.
 */
// local
/** @param {string} key @param {string} nonce @param {string} aad @param {string} plaintext @returns {string} */
function acr_tls__tlsAeadEncrypt(key, nonce, aad, plaintext) {
  return tlsRecordSeal(key, nonce, aad, plaintext);
}

/** Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure. */
// local
/** @param {string} key @param {string} nonce @param {string} aad @param {string} ct @returns {(string | null)} */
function acr_tls__tlsAeadDecrypt(key, nonce, aad, ct) {
  return tlsRecordOpen(key, nonce, aad, ct);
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
  return fpMul(fpSquares(head(fpChain250(v)), 2n), v);
}

/** Ed25519 base point in extended coordinates (x, y, z, t). */
// local
/** @returns {readonly Field[]} */
function acr_tls__edB() {
  return [edBx(), edBy(), fpSmall(1n), fpMul(edBx(), edBy())];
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
/** @param {readonly Field[]} p @returns {readonly Field[]} */
function acr_tls__edPointDouble(p) {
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

/** Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry. */
// local
/** @param {bigint[]} tbl @param {readonly Field[]} p @param {readonly Field[]} prev @param {bigint} j @returns {bigint[]} */
function acr_tls__edTableFill(tbl, p, prev, j) {
  if ((j === 16n)) {
    return tbl;
  } else {
    const cur = ((j === 2n) ? acr_tls__edPointDouble(p) : acr_tls__edPointAdd(prev, p));
    const tbl_2 = edTableStore(tbl, cur, al_wrap((j * 20n)));
    return acr_tls__edTableFill(tbl_2, p, cur, al_wrap((j + 1n)));
  }
}

/** Precompute [0]P..[15]P as one 320-limb table for the radix-16 fixed-window multiplication. */
// local
/** @param {readonly Field[]} p @returns {bigint[]} */
function acr_tls__edTable(p) {
  const tbl = edTableStore(new Array(al_idx(320n)).fill(0n), edIdentity(), 0n);
  const tbl_2 = edTableStore(tbl, p, 20n);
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
  const n = entry[0];
  const neg = entry[1];
  const ypx = nth(0n, n);
  const ymx = nth(1n, n);
  const t2d = nth(2n, n);
  const qp = fpSelect(ypx, ymx, neg);
  const qm = fpSelect(ymx, ypx, neg);
  const qt = fpSelect(t2d, fpSub(fpSmall(0n), t2d), neg);
  const x1 = nth(0n, p);
  const y1 = nth(1n, p);
  const z1 = nth(2n, p);
  const a = fpMul(fpSub(y1, x1), qm);
  const b = fpMul(fpAdd(y1, x1), qp);
  const c = fpMul(nth(3n, p), qt);
  const dd = fpAdd(z1, z1);
  const e = fpSub(b, a);
  const f = fpSub(dd, c);
  const g = fpAdd(dd, c);
  const h = fpAdd(b, a);
  return [fpMul(e, f), fpMul(g, h), fpMul(f, g), fpMul(e, h)];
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
  const zi = fpInv(z);
  const xn = fpToBytes(fpMul(x, zi));
  const yn = fpMul(y, zi);
  const enc = fpToBytes(yn);
  return (al_sub(enc, 0n, 31n) + bytesByte((al_at(enc, 31n) | al_wrap(((al_at(xn, 0n) & 1n) << 7n)))));
}

/** Only public point validation uses this field equality helper. */
// local
/** @param {Field} a @param {Field} b @returns {boolean} */
function acr_tls__fpEq(a, b) {
  return al_equal(fpToBytes(a), fpToBytes(b));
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
    const y2 = fpMul(y, y);
    const num = fpSub(y2, fpSmall(1n));
    const den = fpAdd(fpMul(edD(), y2), fpSmall(1n));
    const v2 = fpMul(den, den);
    const v3 = fpMul(v2, den);
    const v7 = fpMul(fpMul(v3, v3), den);
    const x = fpMul(fpMul(num, v3), acr_tls__edPow22523(fpMul(num, v7)));
    const check = fpMul(den, fpMul(x, x));
    const x_2 = (al_truthy(acr_tls__fpEq(check, num)) ? x : (al_truthy(acr_tls__fpEq(check, fpSub(fpSmall(0n), num))) ? fpMul(x, edSqrtMinusOne()) : null));
    if ((x_2 === null)) {
      return null;
    } else if ((al_truthy(acr_tls__fpEq(x_2, fpSmall(0n))) && (!(xSign === 0n)))) {
      return null;
    } else {
      const x_3 = ((((al_at(fpToBytes(x_2), 0n) & 1n) === 0n) && (!(xSign === 0n))) ? fpSub(fpSmall(0n), x_2) : ((((al_at(fpToBytes(x_2), 0n) & 1n) === 1n) && (xSign === 0n)) ? fpSub(fpSmall(0n), x_2) : x_2));
      return [x_3, y, fpSmall(1n), fpMul(x_3, y)];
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
 * table and the masked fixed-window lookup, so no table read depends on a key bit; S = r + k*a mod L uses the
 * constant-time fixed-limb exp.crypto_scalar25519 arithmetic (no BigInt, no secret branches).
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
  const sv = edScalarMuladdCt(rSc, k, a);
  return (rEnc + sv);
}

/** Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding. */
// local
/** @param {readonly Field[]} p @returns {boolean} */
function acr_tls__edSmallOrder(p) {
  const q = acr_tls__edPointDouble(p);
  const q_2 = acr_tls__edPointDouble(q);
  const q_3 = acr_tls__edPointDouble(q_2);
  return (
    al_truthy(acr_tls__fpEq(nth(0n, q_3), fpSmall(0n)))
      ? acr_tls__fpEq(nth(1n, q_3), nth(2n, q_3))
      : null
  );
}

/** Compare two extended points projectively without computing two field inverses. */
// local
/** @param {readonly Field[]} a @param {readonly Field[]} b @returns {boolean} */
function acr_tls__edPointEq(a, b) {
  const az = nth(2n, a);
  const bz = nth(2n, b);
  return (
    al_truthy(acr_tls__fpEq(fpMul(nth(0n, a), bz), fpMul(nth(0n, b), az)))
      ? acr_tls__fpEq(fpMul(nth(1n, a), bz), fpMul(nth(1n, b), az))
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
    if ((!al_truthy(edScalarLtLCt(sv)))) {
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
  const seed = acr_tls__random32();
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
 * Per-connection metadata: KeyUpdate owed, negotiated suite, ALPN, peer leaf DER, read-ahead buffer/offset,
 * single-owner epoch/lane, and PSK resumption state (resumed flag, resumption_master_secret, latest ticket,
 * scope, and anchored wall-clock second + monotonic nanosecond base).
 */
class AcrTls__TLSConnMeta {
  constructor(updateOwed, cipher, alpn, peerCert, rbuf, roff, epoch, lane, resumed, resSecret, ticket, ticketScope, ticketEpoch, ticketBaseNs) {
    this.updateOwed = updateOwed;
    this.cipher = cipher;
    this.alpn = alpn;
    this.peerCert = peerCert;
    this.rbuf = rbuf;
    this.roff = roff;
    this.epoch = epoch;
    this.lane = lane;
    this.resumed = resumed;
    this.resSecret = resSecret;
    this.ticket = ticket;
    this.ticketScope = ticketScope;
    this.ticketEpoch = ticketEpoch;
    this.ticketBaseNs = ticketBaseNs;
    Object.freeze(this);
  }
}

/**
 * Single-owner application traffic state: acquiring the socket epoch spends the previous state. It keeps
 * both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
 * interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
 * The handshake reads exact records, so a fresh connection holds no read-ahead; acr-tls-read keeps what it reads
 * ahead in the metadata. lib/acr_grpc_tls.aln splits a connection only through the one-shot acr-tls-handoff and
 * carries acr-tls-read-ahead into its reader.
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
 * client certificate is mandatory, optional single permitted suite, enabled key exchange groups
 * (X25519MLKEM768 then X25519 by default), and optional session ticket key/lifetime.
 * The private constructor pre-encodes the Certificate (the only stored chain representation)
 * and ALPN messages. Callers cannot install or mutate individual cache entries.
 */
class AcrTls__TLSServerCfg {
  constructor(certMsg, key, keyKind, alpn, clientRoots, requireClient, cipherPref, groups, ticketKey, ticketLifetime, certRequestMsg, eeCache) {
    this.certMsg = certMsg;
    this.key = key;
    this.keyKind = keyKind;
    this.alpn = alpn;
    this.clientRoots = clientRoots;
    this.requireClient = requireClient;
    this.cipherPref = cipherPref;
    this.groups = groups;
    this.ticketKey = ticketKey;
    this.ticketLifetime = ticketLifetime;
    this.certRequestMsg = certRequestMsg;
    this.eeCache = eeCache;
    Object.freeze(this);
  }
}

/**
 * Seal one bounded TLSInnerPlaintext under (key, iv XOR seq), authenticating the exact outer header; nil once seq
 * is exhausted or body exceeds 16 KiB. Sealing is pure: the owner of seq writes the record at most once.
 */
// local
/** @param {string} key @param {string} iv @param {Word64} seq @param {bigint} ct @param {string} body @returns {(string | null)} */
function acr_tls__tlsSeal(key, iv, seq, ct, body) {
  if (((!al_truthy(tlsSeqOk(seq))) || (al_len(body) > 16384n))) {
    return null;
  } else {
    const inner = (body + bytesByte(ct));
    const aad = tlsHeader(23n, al_wrap((al_len(inner) + 16n)));
    return (aad + acr_tls__tlsAeadEncrypt(key, tlsNonce(iv, seq), aad, inner));
  }
}

/** Seal and write one handshake-epoch record. */
// local
/** @param {bigint} fd @param {string} key @param {string} iv @param {Word64} seq @param {bigint} ct @param {string} body @caps !io @returns {(bigint | null)} */
function acr_tls__tlsWriteEnc(fd, key, iv, seq, ct, body) {
  const rec = acr_tls__tlsSeal(key, iv, seq, ct, body);
  if ((rec === null)) {
    return null;
  } else {
    return acrTcpWrite(fd, rec, 10000n);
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

/**
 * Seal a handshake suffix into 16 KiB records, newest first, advancing the sequence once per record.
 * Start before transcript end so nil means sealing failed, never an empty flight.
 */
// local
/** @param {string} key @param {string} iv @param {Word64} seq @param {string} tr @param {bigint} off @param {readonly string[]} acc @returns {readonly string[]} */
function acr_tls__tlsSealHsChunks(key, iv, seq, tr, off, acc) {
  const end = tlsChunkEnd(tr, off);
  const rec = acr_tls__tlsSeal(key, iv, seq, 22n, al_sub(tr, off, end));
  if ((rec === null)) {
    return null;
  } else if ((end === al_len(tr))) {
    return cons(rec, acc);
  } else {
    return acr_tls__tlsSealHsChunks(key, iv, tlsSeqNext(seq), tr, end, cons(rec, acc));
  }
}

/**
 * RFC 8446 §5.1 allows consecutive handshake messages under the same key to share a record.
 * Seal only the suffix after ServerHello, ending at Finished (the key change remains on a record boundary).
 * Nil means an empty flight or failed sealing; callers must abort rather than writing a partial flight.
 */
// local
/** @param {ReadonlyMap<string, string>} hk @param {string} tr @param {bigint} start @returns {(string | null)} */
function acr_tls__tlsSealServerFlight(hk, tr, start) {
  if ((start >= al_len(tr))) {
    return null;
  } else {
    const rev = acr_tls__tlsSealHsChunks((hk.get(sym("s-key")) ?? null), (hk.get(sym("s-iv")) ?? null), tlsSeqZero(), tr, start, null);
    if ((rev === null)) {
      return null;
    } else if ((tail(rev) === null)) {
      return head(rev);
    } else {
      return bytesConcat(reverse(rev));
    }
  }
}

/**
 * Send preframed handshake bytes within the remaining deadline (10 s if none is set).
 * A short write must abort; resending an already transmitted prefix corrupts the stream.
 */
// local
/** @param {bigint} fd @param {bigint} deadline @param {string} wire @caps !io @returns {boolean} */
function acr_tls__tlsWriteServerFlight(fd, deadline, wire) {
  const left = tlsMsLeft(deadline);
  return (
    al_bool((!(left === 0n))) &&
    al_equal(acrTcpWriteOpt(fd, wire, ((left < 0n) ? 10000n : left)), al_len(wire))
  );
}

/** Send a checked ServerHello or HelloRetryRequest with the optional compatibility CCS in one write. */
// local
/** @param {bigint} fd @param {bigint} deadline @param {string} hello @param {boolean} sendCcs @caps !io @returns {boolean} */
function acr_tls__tlsWriteServerPlain(fd, deadline, hello, sendCcs) {
  const sh = tlsPlainRecord(22n, hello);
  return (
    (!(sh === null))
      ? acr_tls__tlsWriteServerFlight(fd, deadline, (al_truthy(sendCcs) ? (sh + tlsHeader(20n, 1n) + bytesByte(1n)) : sh))
      : null
  );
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

/** Check coalescing across a record boundary: exclude the prefix and use consecutive nonces. */
// local
/** @returns {boolean} */
function acr_tls__tlsServerFlightSelfCheck() {
  const key = zeroKey();
  const iv = zeroBytes(12n);
  const hk = new Map([[sym("s-key"), key], [sym("s-iv"), iv]]);
  const first = zeroBytes(16384n);
  const tr = ("prefix" + first + "end");
  const wire = acr_tls__tlsSealServerFlight(hk, tr, 6n);
  const split = 16406n;
  const seq = tlsSeqZero();
  return (
    al_bool((tlsPlainRecord(22n, "") === null)) &&
    (
      al_bool((tlsPlainRecord(22n, (first + "x")) === null)) &&
      (
        al_equal(tlsPlainRecord(22n, first), (tlsHeader(22n, 16384n) + first)) &&
        (
          al_bool((acr_tls__tlsSealServerFlight(hk, tr, al_len(tr)) === null)) &&
          (
            al_bool((!(wire === null))) &&
            (
              al_bool((al_len(wire) === al_wrap((split + 25n)))) &&
              (
                al_equal(acr_tls__tlsDecryptRecord([23n, al_sub(wire, 0n, 5n), al_sub(wire, 5n, split)], key, iv, seq), cons(22n, first)) &&
                al_equal(acr_tls__tlsDecryptRecord([23n, al_sub(wire, split, al_wrap((split + 5n))), al_sub(wire, al_wrap((split + 5n)), al_len(wire))], key, iv, tlsSeqNext(seq)), cons(22n, "end"))
              )
            )
          )
        )
      )
    )
  );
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
                                                                                                      ? (
                                                                                                        al_truthy(acr_tls__tlsAesAlpnSelfCheck())
                                                                                                          ? (
                                                                                                            al_truthy(x509SelfCheck())
                                                                                                              ? (
                                                                                                                al_truthy(tlsKexSelfCheck())
                                                                                                                  ? (
                                                                                                                    al_truthy(acr_tls__tlsLimitSelfCheck())
                                                                                                                      ? (al_truthy(acr_tls__tlsServerFlightSelfCheck()) ? tlsPqcSelfCheck() : null)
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
 * Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519, ECDSA-P256-SHA256
 * or hedged ML-DSA (32-byte seed, fresh rnd, empty context); nil when the signing key is unusable.
 */
// local
/** @param {string} key @param {string} kind @param {string} th @param {boolean} client @param {string} rnd @returns {(string | null)} */
function acr_tls__tlsBuildCv(key, kind, th, client, rnd) {
  const ctx = tlsCvContext(th, client);
  const sig = (al_eq(kind, sym("p256")) ? acr_tls__ecdsaP256Sign(key, ctx) : ((tlsMldsaLevel(kind) > 0n) ? tlsMldsaSign(kind, key, ctx, rnd) : ((al_len(key) === 32n) ? acr_tls__ed25519Sign(key, ctx) : ((al_len(key) === 64n) ? acr_tls__edSignCore(al_sub(key, 0n, 32n), al_sub(key, 32n, 64n), ctx) : null))));
  if ((sig === null)) {
    return null;
  } else {
    const body = (bytesU16Be(tlsKeyScheme(kind)) + bytesU16Be(al_len(sig)) + sig);
    return (bytesByte(15n) + bytesU24Be(al_len(body)) + body);
  }
}

/** Bind cached tickets to the endpoint, reference identity, groups, and credentials. */
// local
/** @param {string} host @param {bigint} port @param {Tlsclientcfg} cfg @returns {string} */
function acr_tls__tlsClientTicketScope(host, port, cfg) {
  return sha256(("alien-tls13-client-scope-v1" + sha256(host) + sha256(al_str(port)) + sha256(tlsclientcfgSni(cfg)) + sha256(tlsclientcfgPin(cfg)) + sha256(tlsclientcfgCaPem(cfg)) + sha256(tlsclientcfgKey(cfg)) + sha256(tlsAlpnWire(tlsclientcfgAlpn(cfg), null)) + sha256(tlsBuildCert(tlsclientcfgCertChain(cfg))) + sha256((al_truthy(tlsclientcfgInsecure(cfg)) ? "1" : "0")) + sha256(formatSexp(tlsclientcfgGroups(cfg)))));
}

/**
 * Advance an anchored wall-clock second base by whole elapsed monotonic seconds without phase-rollover skew:
 * floor(W0) + floor(t1 - t0) <= floor(W0 + (t1 - t0)) = floor(W1) always holds for monotonic wall clocks.
 */
// local
/** @param {bigint} baseSec @param {bigint} baseNs @param {bigint} nowNs @returns {bigint} */
function acr_tls__tlsAnchoredNowSec(baseSec, baseNs, nowNs) {
  if ((baseSec <= 0n)) {
    return 0n;
  } else {
    const dt = al_wrap((nowNs - baseNs));
    return al_wrap((baseSec + ((dt < 0n) ? 0n : al_wrap(al_div(dt, 1000000000n)))));
  }
}

/** Install the wall-clock anchor once, leaving application reads in the !io capability. */
// local
/** @param {AcrTls__TLSConnection} c @param {string} scope @param {bigint} baseSec @param {bigint} baseNs @returns {AcrTls__TLSConnection} */
function acr_tls__tlsClientInstallTicketContext(c, scope, baseSec, baseNs) {
  const m1 = acr_tls__tlsconnmetaWithTicketScope(acr_tls__tlsconnectionMeta(c), scope);
  const m2 = acr_tls__tlsconnmetaWithTicketEpoch(m1, baseSec);
  return acr_tls__tlsconnectionWithMeta(c, acr_tls__tlsconnmetaWithTicketBaseNs(m2, baseNs));
}

/** One key share per configured group, reusing X25519 scalar priv inside X25519MLKEM768; nil if a share fails. */
// local
/** @param {readonly bigint[]} groups @param {string} priv @param {string} kseed @param {readonly [bigint, string][]} acc @returns {(readonly [bigint, string][] | null)} */
function acr_tls__tlsClientShares(groups, priv, kseed, acc) {
  if ((groups === null)) {
    return reverse(acc);
  } else {
    const share = (
      (head(groups) === tlsGroupHybrid())
        ? tlsKemClientShare(kseed, priv)
        : acr_tls__x25519Base(priv)
    );
    if ((share === null)) {
      return null;
    } else {
      return acr_tls__tlsClientShares(tail(groups), priv, kseed, cons(cons(head(groups), share), acc));
    }
  }
}

/** Client handshake shared secret for the group ServerHello selected, or nil (all-zero X25519 / bad ct). */
// local
/** @param {bigint} group @param {string} priv @param {string} kseed @param {string} share @returns {(string | null)} */
function acr_tls__tlsClientShared(group, priv, kseed, share) {
  if ((group === tlsGroupHybrid())) {
    return tlsKemClientDecaps(kseed, priv, share);
  } else {
    return acr_tls__tlsSharedSecret(priv, share);
  }
}

/**
 * Connect with optional RFC 8446 session ticket and configured key-exchange groups (X25519MLKEM768 / X25519).
 * Fails closed before connecting unless tls-client-trust-ok holds.
 */
// local
/** @param {string} host @param {bigint} port @param {Tlsclientcfg} cfg @param {bigint} timeoutMs @param {(Tlsclientticket | null)} tkt @param {string} scope @param {bigint} baseSec @param {bigint} baseNs @param {string} eseed @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsConnectPskImpl(host, port, cfg, timeoutMs, tkt, scope, baseSec, baseNs, eseed) {
  if ((!al_truthy(tlsClientTrustOk(cfg)))) {
    return null;
  } else {
    const deadline = tlsDeadline(timeoutMs);
    const fd = acrTcpConnect(host, port, timeoutMs);
    if ((fd === null)) {
      return null;
    } else {
      const rnd = acr_tls__tlsRandSet(eseed);
      const priv = al_at(rnd, 0n);
      const kseed = al_at(rnd, 2n);
      const shares = acr_tls__tlsClientShares(tlsclientcfgGroups(cfg), priv, kseed, null);
      const ch0 = (
        (shares === null)
          ? ""
          : tlsBuildClientHello(
            al_at(rnd, 1n),
            shares,
            tlsclientcfgSni(cfg),
            tlsclientcfgCiphers(cfg),
            tlsclientcfgAlpn(cfg)
          )
      );
      const now = acr_tls__tlsAnchoredNowSec(baseSec, baseNs, sysTimeNs());
      const ch = (
        ((!(shares === null)) &&
          (!(tkt === null)) &&
          (now > 0n) &&
          al_truthy(tlsPskClientFreshP(tkt, now)) &&
          al_truthy(i64Member(tlsclientticketCipher(tkt), tlsclientcfgCiphers(cfg))))
          ? tlsPskAppendChExt(ch0, tkt, now, "")
          : ch0
      );
      const useTkt = al_bool((al_len(ch) > al_len(ch0)));
      const wr = ((shares === null) ? null : tlsWriteRecord(fd, 22n, ch));
      const rec = ((wr === null) ? null : acr_tls__tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 2n, null));
      if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
        return tlsAbort(fd);
      } else {
        const sh = al_at(rec, 0n);
        const parsed = tlsParseServerHelloPsk(sh, tlsclientcfgCiphers(cfg), tlsclientcfgGroups(cfg), useTkt);
        const shared = (
          (parsed === null)
            ? null
            : acr_tls__tlsClientShared(al_at(parsed, 1n), priv, kseed, al_at(parsed, 2n))
        );
        if (((parsed === null) || (shared === null))) {
          return tlsAbort(fd);
        } else {
          const cipher = al_at(parsed, 0n);
          const resumed = (al_truthy(al_at(parsed, 3n)) ? al_bool((!(tkt === null))) : null);
          const tktCipher = ((tkt === null) ? 0n : tlsclientticketCipher(tkt));
          const tktPsk = ((tkt === null) ? "" : tlsclientticketPsk(tkt));
          const tktPeer = ((tkt === null) ? "" : tlsclientticketPeerCert(tkt));
          const tktAlpn = ((tkt === null) ? "" : tlsclientticketAlpn(tkt));
          if ((al_truthy(resumed) && (!(cipher === tktCipher)))) {
            return tlsAbort(fd);
          } else {
            const tr = (ch + sh);
            const psk = (al_truthy(resumed) ? tktPsk : "");
            const hk = tlsPskDeriveHsSecrets(psk, shared, tlsTh(cipher, tr), cipher);
            const peer0 = (al_truthy(resumed) ? tktPeer : "");
            const conn = acr_tls__tlsClientProcessHs(fd, hk, tr, cfg, deadline, cipher, resumed, peer0, tktAlpn);
            if ((conn === null)) {
              return null;
            } else {
              return acr_tls__tlsClientInstallTicketContext(conn, scope, baseSec, baseNs);
            }
          }
        }
      }
    }
  }
}

/** Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys. */
// local
/** @param {string} host @param {bigint} port @param {Tlsclientcfg} cfg @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsConnectImpl(host, port, cfg, timeoutMs) {
  return acr_tls__tlsConnectPskImpl(host, port, cfg, timeoutMs, null, "", 0n, 0n, "");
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
 * Establish TLS 1.3 authenticated by the system CA bundle (acr-tls-load-system-ca paths) with RFC 6125 host
 * identity checks against host (a DNS name or IP literal); fails closed when no system trust store is usable.
 */
/** @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsConnect(host, port, timeoutMs) {
  if ((!al_truthy(httpsWireAtomP(host)))) {
    return null;
  } else {
    return acr_tls__tlsConnectImpl(host, port, tlsClientCfg(host, "", tlsSystemCaPem(), true), timeoutMs);
  }
}

/**
 * Explicitly UNAUTHENTICATED TLS 1.3: verifies CertificateVerify + Finished against whatever key the server
 * presents but trusts no CA or pin, so an active attacker can impersonate the server. For tests and lab use only.
 */
/** @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsConnectInsecure(host, port, timeoutMs) {
  return acr_tls__tlsConnectImpl(host, port, tlsclientcfgWithInsecure(tlsClientCfg(host, "", "", null), true), timeoutMs);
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
 * Connect with an options map (all values strings): 'ca-pem (PEM or path; the server chain must then reach it
 * and match the RFC 6125 identity sni, or host when sni is ""), 'pin (32-byte Ed25519 key), 'alpn
 * ("h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20"), 'groups ("x25519mlkem768,x25519"
 * default, sending both shares; "x25519" or "x25519mlkem768" alone), 'timeout-ms, the client identity options of tls-client-identity, and
 * 'insecure-skip-verify ("true" explicitly accepts an unauthenticated server when no 'ca-pem or 'pin is set), and
 * 'ephemeral-seed (32 bytes, single use: the key-share / hello-random / ML-KEM seed, see acr-tls-connect-vault).
 * Without 'ca-pem, 'pin or that opt-in, and for any invalid option, it returns nil before connecting.
 */
/** @param {string} host @param {bigint} port @param {string} sni @param {ReadonlyMap<string, string>} opts @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsConnectOpts(host, port, sni, opts) {
  const caArg = al_map_get_or(opts, sym("ca-pem"), "");
  const pin = al_map_get_or(opts, sym("pin"), "");
  const alpnS = al_map_get_or(opts, sym("alpn"), "");
  const suites = tlsClientSuites(al_map_get_or(opts, sym("cipher-pref"), ""));
  const groups = tlsGroupsOpt(al_map_get_or(opts, sym("groups"), ""), tlsClientGroupsDefault());
  const timeout = tlsOptMs(opts, sym("timeout-ms"), 15000n);
  const verifyOpt = al_map_get_or(opts, sym("insecure-skip-verify"), "false");
  const insecure = al_equal(verifyOpt, "true");
  const ident = tlsClientIdentity(opts);
  const idName = ((!(al_equal(sni, ""))) ? sni : (al_truthy(httpsWireAtomP(host)) ? host : ""));
  if (((suites === null) ||
    (groups === null) ||
    (ident === null) ||
    (timeout < 0n) ||
    (!(al_truthy(tlsAlpnCsvOk(alpnS, 0n)))) ||
    (!(al_equal(pin, "") || (al_len(pin) === 32n))) ||
    (!(al_truthy(member(al_len(al_map_get_or(opts, sym("ephemeral-seed"), "")), [0n, 32n])))) ||
    (!(al_truthy(insecure) || al_equal(verifyOpt, "false"))) ||
    (al_equal(caArg, "") && al_equal(pin, "") && (!al_truthy(insecure))) ||
    ((!(al_equal(caArg, ""))) && (!al_truthy(httpsWireAtomP(idName)))))) {
    return null;
  } else {
    const pem = (al_equal(caArg, "") ? "" : x509LoadCaArgument(caArg));
    const hasId = al_bool((!(al_eq(head(head(ident)), sym("none")))));
    const tktRaw = al_map_get_or(opts, sym("session-ticket"), "");
    const cfg = makeTlsclientcfg(
      idName,
      pin,
      pem,
      al_bool((!(al_equal(caArg, "")))),
      suites,
      tlsAlpnCsv(alpnS, 0n, null),
      (al_truthy(hasId) ? tail(ident) : null),
      (al_truthy(hasId) ? tail(head(ident)) : ""),
      (al_truthy(hasId) ? head(head(ident)) : sym("none")),
      groups,
      insecure
    );
    const scope = acr_tls__tlsClientTicketScope(host, port, cfg);
    const now = x509NowSeconds();
    const baseNs = sysTimeNs();
    const baseSec = ((now > 0n) ? now : 0n);
    const tkt = (
      ((baseSec > 0n) &&
        (al_len(tktRaw) > 32n) &&
        al_truthy(bytesCtEq(al_sub(tktRaw, 0n, 32n), scope)))
        ? tlsPskDecodeClientTicket(al_sub(tktRaw, 32n, al_len(tktRaw)), baseSec)
        : null
    );
    return acr_tls__tlsConnectPskImpl(host, port, cfg, timeout, tkt, scope, baseSec, baseNs, al_map_get_or(opts, sym("ephemeral-seed"), ""));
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
  } else if (((tlsMldsaLevel(kind) > 0n) && al_eq(x509publickeyKind(key), kind))) {
    return tlsMldsaVerify(kind, x509publickeyKey(key), msg, sig);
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
                              al_truthy(x509certificateSanPresent(leaf))
                                ? (
                                  al_truthy(x509EndpointMatch(
                                    hostname,
                                    x509certificateSanDnsNames(leaf),
                                    x509certificateSanIpNames(leaf),
                                    "",
                                    true
                                  ))
                                    ? x509pathresOk(acr_tls__x509ValidatePathLoop(leaf, tail(chain), roots, now, 0n, 0n, null, x509MaxSigChecks()))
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
 * Parse and verify a supported TLS 1.3 CertificateVerify signature over the cipher's transcript hash, using
 * the client context when client is true (mTLS) and the server context otherwise. An ML-DSA scheme must match
 * the certificate's parameter set exactly.
 */
// local
/** @param {string} msg @param {X509publickey} certPub @param {string} transcript @param {boolean} client @param {bigint} cipher @returns {boolean} */
function acr_tls__tlsVerifyCv(msg, certPub, transcript, client, cipher) {
  if ((al_len(msg) < 8n)) {
    return null;
  } else {
    const scheme = u16BeAt(msg, 4n);
    const sigLen = u16BeAt(msg, 6n);
    if ((!(al_len(msg) === al_wrap((8n + sigLen))))) {
      return null;
    } else {
      const sig = al_sub(msg, 8n, al_wrap((8n + sigLen)));
      const ctx = tlsCvContext(tlsTh(cipher, transcript), client);
      const mk = tlsMldsaSchemeKind(scheme);
      if ((!(al_eq(mk, sym("none"))))) {
        return (
          al_eq(x509publickeyKind(certPub), mk)
            ? tlsMldsaVerify(mk, x509publickeyKey(certPub), ctx, sig)
            : null
        );
      } else if (((scheme === 2055n) && al_eq(x509publickeyKind(certPub), sym("ed25519")) && (sigLen === 64n))) {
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
/** @param {bigint} fd @param {ReadonlyMap<string, string>} hk @param {string} tr @param {Tlsclientcfg} cfg @param {bigint} deadline @param {bigint} expected @param {Word64} seq @param {string} buf @param {X509publickey} pub @param {bigint} cipher @param {string} alpn @param {string} creq @param {string} peer @param {boolean} resumed @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsClientFlight(fd, hk, tr, cfg, deadline, expected, seq, buf, pub, cipher, alpn, creq, peer, resumed) {
  const allowCcs = (
    al_bool((expected === 8n)) &&
    (al_bool((word64Hi(seq) === 0n)) && (al_bool((word64Lo(seq) === 0n)) && al_equal(buf, "")))
  );
  const part = acr_tls__tlsReadHs(fd, deadline, (hk.get(sym("s-key")) ?? null), (hk.get(sym("s-iv")) ?? null), seq, buf, expected, allowCcs);
  if ((part === null)) {
    return tlsAbort(fd);
  } else {
    const msg = al_at(part, 0n);
    const rest = al_at(part, 1n);
    const next = al_at(part, 2n);
    if ((expected === 8n)) {
      const ext = tlsExtAt(msg, 4n);
      const sel = ((ext === null) ? null : tlsEeAlpn(ext, tlsclientcfgAlpn(cfg)));
      if (((sel === null) || (al_truthy(resumed) && (!(al_equal(sel, alpn)))))) {
        return tlsAbort(fd);
      } else {
        return acr_tls__tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, (al_truthy(resumed) ? 20n : 1311n), next, rest, pub, cipher, sel, creq, peer, resumed);
      }
    } else if ((al_at(msg, 0n) === 13n)) {
      const algs = tlsParseCertRequest(msg);
      if ((algs === null)) {
        return tlsAbort(fd);
      } else {
        return acr_tls__tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 11n, next, rest, pub, cipher, alpn, algs, peer, resumed);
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
        return acr_tls__tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 15n, next, rest, key, cipher, alpn, creq, head(ders), resumed);
      }
    } else if ((expected === 15n)) {
      if (al_truthy(acr_tls__tlsVerifyCv(msg, pub, tr, null, cipher))) {
        return acr_tls__tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 20n, next, rest, pub, cipher, alpn, creq, peer, resumed);
      } else {
        return tlsAbort(fd);
      }
    } else if ((expected === 20n)) {
      if ((al_equal(rest, "") &&
        al_truthy(tlsFinishedOk(msg, (hk.get(sym("s-hs")) ?? null), tlsTh(cipher, tr))))) {
        return acr_tls__tlsClientSendFinished(fd, hk, cfg, (tr + msg), cipher, alpn, creq, peer, resumed);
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
/** @param {bigint} fd @param {ReadonlyMap<string, string>} hk @param {string} tr @param {Tlsclientcfg} cfg @param {bigint} deadline @param {bigint} cipher @param {boolean} resumed @param {string} peer @param {string} ticketAlpn @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsClientProcessHs(fd, hk, tr, cfg, deadline, cipher, resumed, peer, ticketAlpn) {
  return acr_tls__tlsClientFlight(fd, hk, tr, cfg, deadline, 8n, tlsSeqZero(), "", makeX509publickey(sym("none"), "", 0n), cipher, ticketAlpn, "", peer, resumed);
}

/** Install application traffic keys and secrets only after the expected Finished is verified. */
// local
/** @param {bigint} fd @param {ReadonlyMap<string, string>} ak @param {boolean} client @param {bigint} cipher @param {string} alpn @param {string} peer @param {boolean} resumed @param {string} resSecret @returns {AcrTls__TLSConnection} */
function acr_tls__tlsAppConnection(fd, ak, client, cipher, alpn, peer, resumed, resSecret) {
  return acr_tls__makeTlsconnection(
    fd,
    client,
    (ak.get(sym("c-key")) ?? null),
    (ak.get(sym("c-iv")) ?? null),
    (ak.get(sym("s-key")) ?? null),
    (ak.get(sym("s-iv")) ?? null),
    tlsSeqZero(),
    tlsSeqZero(),
    (ak.get(sym("c-ap")) ?? null),
    (ak.get(sym("s-ap")) ?? null),
    acr_tls__makeTlsconnmeta(
      null,
      cipher,
      alpn,
      peer,
      "",
      0n,
      0n,
      0n,
      resumed,
      resSecret,
      "",
      "",
      0n,
      0n
    )
  );
}

/**
 * Send the client's second flight, then install application keys derived from the transcript through
 * server Finished (tr) and resumption_master_secret through client Finished.
 */
// local
/** @param {bigint} fd @param {ReadonlyMap<string, string>} hk @param {Tlsclientcfg} cfg @param {string} tr @param {bigint} cipher @param {string} alpn @param {string} creq @param {string} peer @param {boolean} resumed @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsClientSendFinished(fd, hk, cfg, tr, cipher, alpn, creq, peer, resumed) {
  const kind = tlsclientcfgKeyKind(cfg);
  const asked = al_bool((!(al_equal(creq, ""))));
  const useCert = (
    al_truthy(asked)
      ? ((!(tlsclientcfgCertChain(cfg) === null)) ? tlsIdOffered(creq, 2n, tlsKeyScheme(kind)) : null)
      : null
  );
  const certMsg = ((!al_truthy(asked)) ? "" : (al_truthy(useCert) ? tlsBuildCert(tlsclientcfgCertChain(cfg)) : tlsBuildCert(null)));
  const tr2 = (tr + certMsg);
  const cv = (
    al_truthy(useCert)
      ? acr_tls__tlsBuildCv(tlsclientcfgKey(cfg), kind, tlsTh(cipher, tr2), true, sysRandomBytes(32n))
      : ""
  );
  if ((cv === null)) {
    return tlsAbort(fd);
  } else {
    const ck = (hk.get(sym("c-key")) ?? null);
    const civ = (hk.get(sym("c-iv")) ?? null);
    const fin = tlsBuildFinished((hk.get(sym("c-hs")) ?? null), tlsTh(cipher, (tr2 + cv)));
    const s1 = acr_tls__tlsWriteHs(fd, ck, civ, tlsSeqZero(), certMsg, 0n);
    const s2 = ((s1 === null) ? null : acr_tls__tlsWriteHs(fd, ck, civ, s1, cv, 0n));
    const s3 = ((s2 === null) ? null : acr_tls__tlsWriteHs(fd, ck, civ, s2, fin, 0n));
    if ((s3 === null)) {
      return tlsAbort(fd);
    } else {
      const hs = (hk.get(sym("hs-secret")) ?? null);
      const ak = tls13DeriveAppSecrets(hs, tlsTh(cipher, tr), cipher);
      const rms = tlsPskResumptionMaster(hs, tlsTh(cipher, ((tr2 + cv) + fin)));
      return acr_tls__tlsAppConnection(fd, ak, true, cipher, alpn, peer, resumed, rms);
    }
  }
}

/** Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order. */
// local
/** @param {string} certDer @param {string} seed @returns {AcrTls__TLSServerCfg} */
function acr_tls__tlsServerCfg(certDer, seed) {
  return acr_tls__makeTlsservercfg(
    tlsBuildCert([certDer]),
    seed,
    sym("ed25519"),
    null,
    null,
    null,
    0n,
    acr_tls__tlsServerGroupsDefault(),
    "",
    0n,
    "",
    tlsEeCache(null)
  );
}

/** Server key exchange preference: X25519MLKEM768 whenever the client offers it, else X25519. */
// local
/** @returns {readonly bigint[]} */
function acr_tls__tlsServerGroupsDefault() {
  return [tlsGroupHybrid(), tlsGroupX25519()];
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
 * Accept with an options map (all values strings): 'key-kind ("ed25519" default, "p256" with a 32-byte
 * scalar, or "mldsa44"/"mldsa65"/"mldsa87" with a 32-byte ML-DSA seed, as acr-tls-parse-ec-key returns them),
 * 'alpn (server preference, "h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20" to permit
 * only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
 * CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
 * clients without a certificate; needs 'client-ca-pem) and 'groups (enabled key exchange groups in preference
 * order, default "x25519mlkem768,x25519"). Invalid options return nil without accepting.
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
 * client CA roots, required client certificate, optional session ticket key/lifetime, and 'timeout-ms)
 * for reuse across many acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
 */
/** @param {string} certDer @param {string} key @param {ReadonlyMap<string, string>} opts @caps (!io !fs-ro) @returns {(AcrTls__TLSServerCfg | null)} */
function acr_tls__acrTlsServerCfgOpts(certDer, key, opts) {
  const kind = tlsKeyKindOpt(al_map_get_or(opts, sym("key-kind"), "ed25519"));
  const alpnS = al_map_get_or(opts, sym("alpn"), "");
  const caArg = al_map_get_or(opts, sym("client-ca-pem"), "");
  const roots = (
    al_equal(caArg, "")
      ? null
      : x509ParseRoots(acr_tls__acrTlsParsePem(x509LoadCaArgument(caArg)), null)
  );
  const required = tlsOptFlag(opts, sym("require-client-cert"));
  const pref = tlsServerSuite(al_map_get_or(opts, sym("cipher-pref"), ""));
  const groups = tlsGroupsOpt(al_map_get_or(opts, sym("groups"), ""), acr_tls__tlsServerGroupsDefault());
  const timeout = tlsOptMs(opts, sym("timeout-ms"), 10000n);
  const tkRaw = al_map_get_or(opts, sym("ticket-key"), "");
  const tkOn = ((!(al_equal(tkRaw, ""))) ? true : tlsOptFlag(opts, sym("session-tickets")));
  const tlife = tlsOptMs(opts, sym("ticket-lifetime"), 3600n);
  if ((al_eq(kind, sym("none")) ||
    (!(al_len(key) === 32n)) ||
    (al_eq(kind, sym("p256")) && (!al_truthy(p256ScalarOk(key)))) ||
    al_equal(certDer, "") ||
    (!(al_truthy(tlsAlpnCsvOk(alpnS, 0n)))) ||
    (pref < 0n) ||
    (timeout < 0n) ||
    (groups === null) ||
    ((!(al_equal(caArg, ""))) && (roots === null)) ||
    (al_truthy(required) && (roots === null)) ||
    (al_truthy(tkOn) && ((tlife <= 0n) || (tlife > 604800n))))) {
    return null;
  } else {
    const tkey = ((!al_truthy(tkOn)) ? "" : ((!(al_equal(tkRaw, ""))) ? hmacSha256(tlsPskTicketKey32(tkRaw), ("alien-tls13-server-scope-v1" + bytesU32Be(tlife) + certDer)) : sysRandomBytes(32n)));
    const alpnList = tlsAlpnCsv(alpnS, 0n, null);
    return acr_tls__makeTlsservercfg(
      tlsBuildCert([certDer]),
      (al_eq(kind, sym("ed25519")) ? (key + acr_tls__ed25519Pubkey(key)) : key),
      kind,
      alpnList,
      roots,
      required,
      pref,
      groups,
      tkey,
      tlife,
      ((roots === null) ? "" : tlsBuildCertRequest()),
      tlsEeCache(alpnList)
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
 * A nonnegative timeout-ms is shared by handshake reads and the ServerHello and encrypted flight writes.
 * With no handshake deadline (negative timeout-ms), each of those writes uses a 10 s timeout.
 * On failure the socket is closed and nil returned.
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
 * Reassemble and validate ClientHello before deriving keys or writing the server flight. Picks the first
 * enabled group with a client share (or sends one HelloRetryRequest) and enforces RFC 8446 §4.2.11 PSK rules.
 */
// local
/** @param {bigint} fd @param {AcrTls__TLSServerCfg} cfg @param {bigint} deadline @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerHs(fd, cfg, deadline) {
  const rec = acr_tls__tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1n, null);
  if (((rec === null) ||
    (!(al_equal(al_at(rec, 1n), ""))) ||
    (al_len(acr_tls__tlsservercfgCertMsg(cfg)) > 262144n) ||
    (!al_truthy(acr_tls__tlsServerKeyOk(cfg))))) {
    return tlsAbort(fd);
  } else {
    const ch = al_at(rec, 0n);
    const hello = tlsParseClientHello(ch);
    if ((hello === null)) {
      return tlsAbort(fd);
    } else {
      const cipher = acr_tls__tlsServerPick(hello, cfg);
      const kx = tlsGroupWithShare(hello, acr_tls__tlsservercfgGroups(cfg));
      const retry = ((kx === null) ? tlsGroupSupported(hello, acr_tls__tlsservercfgGroups(cfg)) : null);
      const rgroup = ((retry === null) ? 0n : head(retry));
      if (((cipher === 0n) || ((kx === null) && (rgroup === 0n)))) {
        return tlsAbort(fd);
      } else if ((kx === null)) {
        return acr_tls__tlsServerRetry(fd, cfg, deadline, ch, hello, cipher, rgroup);
      } else {
        return acr_tls__tlsServerHello(fd, cfg, deadline, "", ch, hello, cipher, null, kx);
      }
    }
  }
}

/** Send HelloRetryRequest for group (plus compatibility CCS), then require second ClientHello to carry its share. */
// local
/** @param {bigint} fd @param {AcrTls__TLSServerCfg} cfg @param {bigint} deadline @param {string} ch1 @param {Tlshello} hello1 @param {bigint} cipher @param {bigint} group @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerRetry(fd, cfg, deadline, ch1, hello1, cipher, group) {
  const sid = al_at(hello1, 1n);
  const hrr = tlsBuildHrr(sid, cipher, group);
  const sent = acr_tls__tlsWriteServerPlain(fd, deadline, hrr, al_bool((!(al_equal(sid, "")))));
  const rec = (al_truthy(sent) ? acr_tls__tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1n, true) : null);
  if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
    return tlsAbort(fd);
  } else {
    const ch2 = al_at(rec, 0n);
    const hello = tlsParseClientHello(ch2);
    if ((hello === null)) {
      return tlsAbort(fd);
    } else if ((al_equal(tlsHelloShare(hello, group), "") ||
      (!(al_equal(al_at(hello, 1n), sid))) ||
      (acr_tls__tlsServerPick(hello, cfg) === 0n) ||
      (!(al_truthy(i64Member(cipher, al_at(hello, 2n))))))) {
      return tlsAbort(fd);
    } else {
      return acr_tls__tlsServerHello(fd, cfg, deadline, (bytesByte(254n) + bytesU24Be(tlsCipherHashLen(cipher)) + tlsTh(cipher, ch1) + hrr), ch2, hello, cipher, true, cons(group, tlsHelloShare(hello, group)));
    }
  }
}

/** Server (share . shared-secret) for (group . client-share): X25519 or X25519MLKEM768; nil on invalid share. */
// local
/** @param {[bigint, string]} kx @param {string} priv @param {string} kemRnd @returns {([string, string] | null)} */
function acr_tls__tlsServerKex(kx, priv, kemRnd) {
  if ((kx[0] === tlsGroupHybrid())) {
    return tlsKemServerEncaps(kx[1], al_sub(kemRnd, 0n, 32n), priv);
  } else {
    const shared = acr_tls__tlsSharedSecret(priv, kx[1]);
    if ((shared === null)) {
      return null;
    } else {
      return cons(acr_tls__x25519Base(priv), shared);
    }
  }
}

/** Validate and select a PSK identity from ClientHello; nil for full handshake, (cons idx ticket) on match, idx<0 on bad binder. */
// local
/** @param {AcrTls__TLSServerCfg} cfg @param {string} hrrPfx @param {string} ch @param {bigint} cipher @param {string} alpn @caps !fs-ro @ensures al_truthy(pair(i64, tlsserverticket)) @returns {P} */
function acr_tls__tlsServerTryPsk(cfg, hrrPfx, ch, cipher, alpn) {
  const tkey = acr_tls__tlsservercfgTicketKey(cfg);
  if (al_equal(tkey, "")) {
    return null;
  } else {
    const info = tlsChPskInfo(ch);
    if (((!al_truthy(head(info))) || al_equal(tail(info), ""))) {
      return null;
    } else {
      const chPsk = tlsPskParseChExt(ch, tail(info));
      if ((chPsk === null)) {
        return null;
      } else {
        return tlsPskSelectIdentity(
          chPsk,
          ch,
          hrrPfx,
          tkey,
          cipher,
          alpn,
          acr_tls__tlsservercfgRequireClient(cfg),
          x509NowSeconds()
        );
      }
    }
  }
}

/**
 * Extend the transcript through EncryptedExtensions and the server identity messages, when not resuming.
 * Certificate and other static messages are cached in the profile. Nil when signing fails.
 */
// local
/** @param {AcrTls__TLSServerCfg} cfg @param {string} tr @param {bigint} cipher @param {string} alpn @param {boolean} resumed @caps !fs-ro @returns {(string | null)} */
function acr_tls__tlsServerAuthTranscript(cfg, tr, cipher, alpn, resumed) {
  const ee = tlsEeCacheGet(acr_tls__tlsservercfgEeCache(cfg), alpn);
  if (al_truthy(resumed)) {
    return (tr + ee);
  } else {
    const tr1 = (tr + ee + acr_tls__tlsservercfgCertRequestMsg(cfg) + acr_tls__tlsservercfgCertMsg(cfg));
    const cv = acr_tls__tlsBuildCv(acr_tls__tlsservercfgKey(cfg), acr_tls__tlsservercfgKeyKind(cfg), tlsTh(cipher, tr1), null, sysRandomBytes(32n));
    if ((cv === null)) {
      return null;
    } else {
      return (tr1 + cv);
    }
  }
}

/**
 * Validate the PSK binder before sending ServerHello (+ CCS, unless already sent after HRR).
 * Write it before deriving handshake keys and signing so the client can do its key exchange in parallel.
 */
// local
/** @param {bigint} fd @param {AcrTls__TLSServerCfg} cfg @param {bigint} deadline @param {string} hrrPfx @param {string} ch @param {Tlshello} hello @param {bigint} cipher @param {boolean} ccsSent @param {[bigint, string]} kx @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerHello(fd, cfg, deadline, hrrPfx, ch, hello, cipher, ccsSent, kx) {
  const rnd = acr_tls__tlsRandSet("");
  const ks = acr_tls__tlsServerKex(kx, al_at(rnd, 0n), al_at(rnd, 2n));
  const sid = al_at(hello, 1n);
  if ((ks === null)) {
    return tlsAbort(fd);
  } else {
    const alpn = tlsAlpnSelect(acr_tls__tlsservercfgAlpn(cfg), al_at(hello, 3n));
    const pskSel = acr_tls__tlsServerTryPsk(cfg, hrrPfx, ch, cipher, alpn);
    const pskIdx = ((pskSel === null) ? -1n : head(pskSel));
    if (((!(pskSel === null)) && (pskIdx < 0n))) {
      return tlsAbort(fd);
    } else {
      const sh = tlsBuildServerHelloPsk(al_at(rnd, 1n), kx[0], head(ks), sid, cipher, pskIdx);
      if ((!(al_truthy(acr_tls__tlsWriteServerPlain(fd, deadline, sh, (al_bool((!al_truthy(ccsSent))) && al_bool((!(al_equal(sid, "")))))))))) {
        return tlsAbort(fd);
      } else {
        return acr_tls__tlsServerEncryptedFlight(fd, cfg, deadline, (hrrPfx + ch + sh), tail(ks), cipher, alpn, pskSel);
      }
    }
  }
}

/**
 * Seal the full or resumed flight before the second write, then read the peer's handshake flight.
 * Signing, sealing or a short write fails closed without retrying any encrypted sequence number.
 */
// local
/** @param {bigint} fd @param {AcrTls__TLSServerCfg} cfg @param {bigint} deadline @param {string} tr @param {string} shared @param {bigint} cipher @param {string} alpn @param {([bigint, Tlsserverticket] | null)} pskSel @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerEncryptedFlight(fd, cfg, deadline, tr, shared, cipher, alpn, pskSel) {
  const psk = ((pskSel === null) ? "" : tlsserverticketPsk(tail(pskSel)));
  const hk = tlsPskDeriveHsSecrets(psk, shared, tlsTh(cipher, tr), cipher);
  const auth = acr_tls__tlsServerAuthTranscript(cfg, tr, cipher, alpn, al_bool((!(pskSel === null))));
  if ((auth === null)) {
    return tlsAbort(fd);
  } else {
    const trFin = (auth + tlsBuildFinished((hk.get(sym("s-hs")) ?? null), tlsTh(cipher, auth)));
    const wire = acr_tls__tlsSealServerFlight(hk, trFin, al_len(tr));
    if (((wire === null) || (!(al_truthy(acr_tls__tlsWriteServerFlight(fd, deadline, wire)))))) {
      return tlsAbort(fd);
    } else if ((pskSel === null)) {
      return acr_tls__tlsServerReadFin(fd, cfg, hk, trFin, deadline, cipher, alpn);
    } else {
      return acr_tls__tlsServerClientFin(fd, cfg, hk, trFin, trFin, deadline, tlsSeqZero(), "", true, cipher, alpn, tlsserverticketPeerCert(tail(pskSel)), true);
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
    return acr_tls__tlsServerClientFin(fd, cfg, hk, tr, tr, deadline, tlsSeqZero(), "", true, cipher, alpn, "", null);
  } else {
    const cm = acr_tls__tlsReadHs(fd, deadline, (hk.get(sym("c-key")) ?? null), (hk.get(sym("c-iv")) ?? null), tlsSeqZero(), "", 11n, true);
    if ((cm === null)) {
      return tlsAbort(fd);
    } else if (al_truthy(tlsEmptyCertMsg(al_at(cm, 0n)))) {
      if (al_truthy(acr_tls__tlsservercfgRequireClient(cfg))) {
        return tlsAbort(fd);
      } else {
        return acr_tls__tlsServerClientFin(fd, cfg, hk, tr, (tr + al_at(cm, 0n)), deadline, al_at(cm, 2n), al_at(cm, 1n), null, cipher, alpn, "", null);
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
    const cv = acr_tls__tlsReadHs(fd, deadline, (hk.get(sym("c-key")) ?? null), (hk.get(sym("c-iv")) ?? null), al_at(cm, 2n), al_at(cm, 1n), 15n, null);
    if (((cv === null) ||
      (!(al_truthy(acr_tls__tlsVerifyCv(al_at(cv, 0n), x509certificatePublicKey(head(chain)), tr2, true, cipher)))))) {
      return tlsAbort(fd);
    } else {
      return acr_tls__tlsServerClientFin(fd, cfg, hk, tr, (tr2 + al_at(cv, 0n)), deadline, al_at(cv, 2n), al_at(cv, 1n), null, cipher, alpn, head(ders), null);
    }
  }
}

/** Emit an encrypted post-handshake NewSessionTicket (RFC 8446 §4.6.1) under server app keys when enabled. */
// local
/** @param {AcrTls__TLSConnection} conn @param {AcrTls__TLSServerCfg} cfg @param {string} rms @param {bigint} cipher @param {string} alpn @param {string} peer @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerEmitTicket(conn, cfg, rms, cipher, alpn, peer) {
  const tkey = acr_tls__tlsservercfgTicketKey(cfg);
  if (al_equal(tkey, "")) {
    return conn;
  } else {
    const rnd = sysRandomBytes(24n);
    const tnonce = al_sub(rnd, 0n, 8n);
    const ageAdd = bytesU32beAt(rnd, 8n);
    const nonce12 = al_sub(rnd, 12n, 24n);
    const life = acr_tls__tlsservercfgTicketLifetime(cfg);
    const psk = tlsPskFromNonce(rms, tnonce);
    const stkt = makeTlsserverticket(cipher, x509NowSeconds(), life, ageAdd, psk, alpn, peer);
    const blob = tlsPskSealServerTicket(tkey, nonce12, stkt);
    const nst = tlsPskBuildNst(life, ageAdd, tnonce, blob);
    const seq = acr_tls__tlsWriteHs(acr_tls__tlsconnectionFd(conn), acr_tls__tlsconnectionSKey(conn), acr_tls__tlsconnectionSIv(conn), acr_tls__tlsconnectionSSeq(conn), nst, 0n);
    if ((seq === null)) {
      return tlsAbort(acr_tls__tlsconnectionFd(conn));
    } else {
      return acr_tls__tlsUpdateSeq(conn, null, seq);
    }
  }
}

/**
 * Verify the reassembled client Finished over ftr (the transcript through the client's last message),
 * then derive application keys from tr (through server Finished) and emit NewSessionTicket if configured.
 */
// local
/** @param {bigint} fd @param {AcrTls__TLSServerCfg} cfg @param {ReadonlyMap<string, string>} hk @param {string} tr @param {string} ftr @param {bigint} deadline @param {Word64} seq @param {string} buf @param {boolean} allowCcs @param {bigint} cipher @param {string} alpn @param {string} peer @param {boolean} resumed @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerClientFin(fd, cfg, hk, tr, ftr, deadline, seq, buf, allowCcs, cipher, alpn, peer, resumed) {
  const fin = acr_tls__tlsReadHs(fd, deadline, (hk.get(sym("c-key")) ?? null), (hk.get(sym("c-iv")) ?? null), seq, buf, 20n, allowCcs);
  if (((fin === null) || (!(al_equal(al_at(fin, 1n), ""))))) {
    return tlsAbort(fd);
  } else {
    const finHash = tlsTh(cipher, ftr);
    if ((!(al_truthy(tlsFinishedOk(al_at(fin, 0n), (hk.get(sym("c-hs")) ?? null), finHash))))) {
      return tlsAbort(fd);
    } else {
      const hs = (hk.get(sym("hs-secret")) ?? null);
      const appHash = (al_eq(tr, ftr) ? finHash : tlsTh(cipher, tr));
      const ak = tls13DeriveAppSecrets(hs, appHash, cipher);
      const rms = tlsPskResumptionMaster(hs, tlsTh(cipher, (ftr + al_at(fin, 0n))));
      const conn = acr_tls__tlsAppConnection(fd, ak, null, cipher, alpn, peer, resumed, rms);
      return acr_tls__tlsServerEmitTicket(conn, cfg, rms, cipher, alpn, peer);
    }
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
 * RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor under the suite hash,
 * restart its sequence at zero, and record whether this side now owes the peer a KeyUpdate.
 */
// local
/** @param {AcrTls__TLSConnection} c @param {boolean} clientDir @param {boolean} owed @returns {AcrTls__TLSConnection} */
function acr_tls__tlsRotate(c, clientDir, owed) {
  const nx = tlsNextTraffic(
    (al_truthy(clientDir) ? acr_tls__tlsconnectionCSecret(c) : acr_tls__tlsconnectionSSecret(c)),
    (al_truthy(clientDir) ? acr_tls__tlsconnectionCKey(c) : acr_tls__tlsconnectionSKey(c))
  );
  return acr_tls__tlsSetDir(c, clientDir, al_at(nx, 0n), al_at(nx, 1n), al_at(nx, 2n), tlsSeqZero(), owed);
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

/**
 * Spend the complete original state before any key use, or the matching direction after duplex handoff.
 * No consumed epoch is rolled back, even if the operation does not return to its caller.
 */
// local
/** @param {AcrTls__TLSConnection} c @param {bigint} dir @param {boolean} retire @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsClaim(c, dir, retire) {
  const m = acr_tls__tlsconnectionMeta(c);
  const e = acr_tls__tlsconnmetaEpoch(m);
  const lane = acr_tls__tlsconnmetaLane(m);
  const next = ((al_truthy(retire) || (e === 1152921504606846975n) || (e === -1152921504606846976n)) ? -1n : ((lane === 1n) ? al_wrap((e - 1n)) : al_wrap((e + 1n))));
  if ((((!(lane === 0n)) && (!(lane === dir))) ||
    (!(al_truthy(acrTcpOwnerCas(acr_tls__tlsconnectionFd(c), lane, e, next)))))) {
    return null;
  } else if (((!al_truthy(retire)) && (next === -1n))) {
    return tlsAbort(acr_tls__tlsconnectionFd(c));
  } else {
    return acr_tls__tlsconnectionWithMeta(c, acr_tls__tlsconnmetaWithEpoch(m, next));
  }
}

/** Seal one record of content type ct under this endpoint's current transmit key and sequence (nil when exhausted). */
// local
/** @param {AcrTls__TLSConnection} c @param {bigint} ct @param {string} body @returns {(string | null)} */
function acr_tls__tlsSealTx(c, ct, body) {
  const client = acr_tls__tlsconnectionClient(c);
  const key = (al_truthy(client) ? acr_tls__tlsconnectionCKey(c) : acr_tls__tlsconnectionSKey(c));
  const seq = acr_tls__tlsWriteSeq(c);
  if ((tlsSeqCount(seq) >= tlsRecordLimit(al_len(key), null))) {
    return null;
  } else {
    return acr_tls__tlsSeal(key, (al_truthy(client) ? acr_tls__tlsconnectionCIv(c) : acr_tls__tlsconnectionSIv(c)), seq, ct, body);
  }
}

/** True once the next transmit record must be a KeyUpdate to keep the key within its RFC 8446 5.5 record budget. */
// local
/** @param {AcrTls__TLSConnection} c @returns {boolean} */
function acr_tls__tlsTxAtLimit(c) {
  const key = (
    al_truthy(acr_tls__tlsconnectionClient(c))
      ? acr_tls__tlsconnectionCKey(c)
      : acr_tls__tlsconnectionSKey(c)
  );
  return al_bool((tlsSeqCount(acr_tls__tlsWriteSeq(c)) >= al_wrap((tlsRecordLimit(al_len(key), null) - 1n))));
}

/**
 * Seal a KeyUpdate under the current transmit key, then switch this side's sending keys (RFC 8446 4.6.3),
 * returning (next state . sealed record); sending it settles any owed update.
 */
// local
/** @param {AcrTls__TLSConnection} c @param {boolean} request @returns {([AcrTls__TLSConnection, string] | null)} */
function acr_tls__tlsSealKu(c, request) {
  const rec = acr_tls__tlsSealTx(c, 22n, (bytesByte(24n) + bytesU24Be(1n) + bytesByte((al_truthy(request) ? 1n : 0n))));
  if ((rec === null)) {
    return null;
  } else {
    return cons(acr_tls__tlsRotate(c, acr_tls__tlsconnectionClient(c), null), rec);
  }
}

/**
 * Flush the already sealed pending batch. ACR resumes short sends from the exact offset in this string;
 * nil means the offset is no longer available to TLS and this batch must never be retried.
 */
// local
/** @param {AcrTls__TLSConnection} c @param {readonly string[]} acc @caps !io @returns {boolean} */
function acr_tls__tlsFlush(c, acc) {
  return (
    (acc === null)
      ? true
      : (() => {
        const pending = bytesConcat(reverse(acc));
        return al_equal(acrTcpWriteOpt(acr_tls__tlsconnectionFd(c), pending, 10000n), al_len(pending));
      })()
  );
}

/**
 * Pure sealing step of acr-tls-write: seal any owed or budget KeyUpdate and then data from off in records of at
 * most 16 KiB, at most 4 records per batch, as (state off sealed-records-newest-first); nil once a sequence is
 * exhausted. Rotation happens before a key would protect its record budget, so no key exceeds it.
 */
// local
/** @param {AcrTls__TLSConnection} c @param {string} data @param {bigint} off @param {readonly string[]} acc @param {bigint} n @returns {([AcrTls__TLSConnection, bigint, readonly string[]] | null)} */
function acr_tls__tlsSealBatch(c, data, off, acc, n) {
  if ((n >= 4n)) {
    return [c, off, acc];
  } else if ((al_truthy(acr_tls__tlsUpdateOwed(c)) ||
    ((off < al_len(data)) && al_truthy(acr_tls__tlsTxAtLimit(c))))) {
    const ku = acr_tls__tlsSealKu(c, null);
    if ((ku === null)) {
      return null;
    } else {
      return acr_tls__tlsSealBatch(head(ku), data, off, cons(tail(ku), acc), al_wrap((n + 1n)));
    }
  } else if ((off < al_len(data))) {
    const end = tlsChunkEnd(data, off);
    const rec = acr_tls__tlsSealTx(c, 23n, al_sub(data, off, end));
    if ((rec === null)) {
      return null;
    } else {
      return acr_tls__tlsSealBatch(acr_tls__tlsUpdateSeq(c, acr_tls__tlsconnectionClient(c), tlsSeqNext(acr_tls__tlsWriteSeq(c))), data, end, cons(rec, acc), al_wrap((n + 1n)));
    }
  } else {
    return [c, off, acc];
  }
}

/**
 * Seal and write batches until data is sent. The transmit lane is already claimed, so only this call can seal
 * these sequence numbers; a failed write is terminal (the socket closes), so a sealed sequence is never resealed.
 */
// local
/** @param {AcrTls__TLSConnection} c @param {string} data @param {bigint} off @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsWriteLoop(c, data, off) {
  const b = acr_tls__tlsSealBatch(c, data, off, null, 0n);
  if (((b === null) || (!(al_truthy(acr_tls__tlsFlush(c, al_at(b, 2n))))))) {
    return tlsAbort(acr_tls__tlsconnectionFd(c));
  } else if ((al_at(b, 1n) >= al_len(data))) {
    return al_at(b, 0n);
  } else {
    return acr_tls__tlsWriteLoop(al_at(b, 0n), data, al_at(b, 1n));
  }
}

/**
 * Write application data, first sending any KeyUpdate the peer requested and rotating before a key reaches its
 * record limit (2^23 AES-128-GCM, 2^36 ChaCha20-Poly1305). Use only the returned state: nil for a stale or
 * handed-off state (the socket is left to its owner), and otherwise nil is terminal and closes the socket.
 */
/** @param {AcrTls__TLSConnection} conn @param {string} data @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsWrite(conn, data) {
  const c = acr_tls__tlsClaim(conn, 1n, null);
  if ((c === null)) {
    return null;
  } else {
    return acr_tls__tlsWriteLoop(c, data, 0n);
  }
}

/**
 * Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
 * Use only the returned state; nil as for acr-tls-write.
 */
/** @param {AcrTls__TLSConnection} conn @param {boolean} requestPeer @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsKeyUpdate(conn, requestPeer) {
  const c = acr_tls__tlsClaim(conn, 1n, null);
  if ((c === null)) {
    return null;
  } else {
    const ku = acr_tls__tlsSealKu(c, requestPeer);
    if (((!(ku === null)) && al_truthy(acr_tls__tlsFlush(c, [tail(ku)])))) {
      return head(ku);
    } else {
      return tlsAbort(acr_tls__tlsconnectionFd(conn));
    }
  }
}

/** Atomically retire both directions of the original socket owner. A stale handoff has no side effects. */
/** @param {AcrTls__TLSConnection} conn @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsHandoff(conn) {
  return acr_tls__tlsClaim(conn, 0n, true);
}

/**
 * Consume the original state and create write-only and read-only owners for the WSS actor pair.
 * One CAS retires the original epoch and enables both lanes without losing buffered input or sequences.
 */
/** @param {AcrTls__TLSConnection} conn @caps !io @returns {([AcrTls__TLSConnection, AcrTls__TLSConnection] | null)} */
function acr_tls__acrTlsHandoffDuplex(conn) {
  const m = acr_tls__tlsconnectionMeta(conn);
  if (((acr_tls__tlsconnmetaLane(m) === 0n) &&
    al_truthy(acrTcpOwnerCas(acr_tls__tlsconnectionFd(conn), 0n, acr_tls__tlsconnmetaEpoch(m), -2n)))) {
    return cons(
      acr_tls__tlsconnectionWithMeta(
        conn,
        acr_tls__tlsconnmetaWithEpoch(acr_tls__tlsconnmetaWithLane(m, 1n), -2n)
      ),
      acr_tls__tlsconnectionWithMeta(
        conn,
        acr_tls__tlsconnmetaWithUpdateOwed(
          acr_tls__tlsconnmetaWithEpoch(acr_tls__tlsconnmetaWithLane(m, 2n), 0n),
          null
        )
      )
    );
  } else {
    return null;
  }
}

/** Whether a record with sequence seq may still be opened under receive key rkey (RFC 8446 5.5 receive budget). */
// local
/** @param {Word64} seq @param {string} rkey @returns {boolean} */
function acr_tls__tlsRxBudgetOk(seq, rkey) {
  return (
    al_truthy(tlsSeqOk(seq))
      ? al_bool((tlsSeqCount(seq) < tlsRecordLimit(al_len(rkey), true)))
      : null
  );
}

/**
 * One record short of the AES-128-GCM budget, a write seals a KeyUpdate under the old key before any data and the
 * data at sequence 0 of the rotated key; one record earlier nothing rotates. ChaCha20 rotates only at 2^36 - 1,
 * and a receive sequence at its budget is refused.
 */
// local
/** @returns {boolean} */
function acr_tls__tlsLimitSelfCheck() {
  const k = zeroBytes(16n);
  const iv = zeroBytes(12n);
  const sec = zeroBytes(32n);
  const lim = tlsRecordLimit(16n, null);
  const seq = makeWord64(0n, al_wrap((lim - 1n)));
  const conn = acr_tls__makeTlsconnection(
    -1n,
    true,
    k,
    iv,
    k,
    iv,
    seq,
    tlsSeqZero(),
    sec,
    sec,
    acr_tls__makeTlsconnmeta(null, 4865n, "", "", "", 0n, 0n, 0n, null, "", "", "", 0n, 0n)
  );
  const b = acr_tls__tlsSealBatch(conn, "hi", 0n, null, 0n);
  const recs = ((b === null) ? null : reverse(al_at(b, 2n)));
  const ku = (
    (recs === null)
      ? null
      : acr_tls__tlsAeadDecrypt(k, tlsNonce(iv, seq), al_sub(head(recs), 0n, 5n), al_sub(head(recs), 5n, al_len(head(recs))))
  );
  const b2 = acr_tls__tlsSealBatch(acr_tls__tlsUpdateSeq(conn, true, makeWord64(0n, al_wrap((lim - 2n)))), "hi", 0n, null, 0n);
  const ck = zeroBytes(32n);
  const cc = acr_tls__makeTlsconnection(
    -1n,
    true,
    ck,
    iv,
    ck,
    iv,
    makeWord64(15n, 4294967294n),
    tlsSeqZero(),
    sec,
    sec,
    acr_tls__makeTlsconnmeta(null, 4867n, "", "", "", 0n, 0n, 0n, null, "", "", "", 0n, 0n)
  );
  return (
    (!(b === null))
      ? (
        (al_len(recs) === 2n)
          ? (
            al_equal(ku, (bytesByte(24n) + bytesU24Be(1n) + bytesByte(0n) + bytesByte(22n)))
              ? (
                al_equal(acr_tls__tlsconnectionCSecret(al_at(b, 0n)), acr_tls__hkdfExpandLabel(sec, "traffic upd", "", 32n))
                  ? (
                    al_equal(word64Be(acr_tls__tlsconnectionCSeq(al_at(b, 0n))), word64Be(makeWord64(0n, 1n)))
                      ? (
                        (!(b2 === null))
                          ? (
                            (al_len(al_at(b2, 2n)) === 1n)
                              ? (
                                al_truthy(acr_tls__tlsScrubbedP(acr_tls__acrTlsScrub(conn)))
                                  ? (
                                    (!al_truthy(acr_tls__tlsTxAtLimit(cc)))
                                      ? (
                                        al_truthy(acr_tls__tlsTxAtLimit(acr_tls__tlsUpdateSeq(cc, true, makeWord64(15n, 4294967295n))))
                                          ? (
                                            al_truthy(acr_tls__tlsRxBudgetOk(makeWord64(0n, al_wrap((tlsRecordLimit(16n, true) - 1n))), k))
                                              ? (
                                                al_bool((!(al_truthy(acr_tls__tlsRxBudgetOk(makeWord64(0n, tlsRecordLimit(16n, true)), k))))) &&
                                                al_bool((!(al_truthy(acr_tls__tlsRxBudgetOk(makeWord64(16n, 0n), ck)))))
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

/** Ciphertext already read past the last record of conn (to carry into a split reader after acr-tls-handoff). */
/** @param {AcrTls__TLSConnection} conn @returns {string} */
function acr_tls__acrTlsReadAhead(conn) {
  const m = acr_tls__tlsconnectionMeta(conn);
  const b = acr_tls__tlsconnmetaRbuf(m);
  return al_sub(b, acr_tls__tlsconnmetaRoff(m), al_len(b));
}

/**
 * RFC 8446 5.5 per-key record budget for a key of key-len bytes: the transmit rotation point (rx nil) or the
 * receive rejection point (rx t), shared with the split-direction actors of lib/acr_grpc_tls.aln.
 */
/** @param {bigint} keyLen @param {boolean} rx @returns {bigint} */
function acr_tls__acrTlsRecordLimit(keyLen, rx) {
  return tlsRecordLimit(keyLen, rx);
}

/** Capture a validated NewSessionTicket into client connection metadata (rejecting lifetime > 604800). */
// local
/** @param {AcrTls__TLSConnection} c @param {string} m @param {bigint} nowNs @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsPhCaptureTicket(c, m, nowNs) {
  if ((!al_truthy(tlsTicketOk(m)))) {
    return null;
  } else {
    const life = bytesU32beAt(m, 4n);
    if ((life > tlsPskMaxLifetime())) {
      return null;
    } else {
      const meta = acr_tls__tlsconnectionMeta(c);
      const rms = acr_tls__tlsconnmetaResSecret(meta);
      const recvSec = acr_tls__tlsAnchoredNowSec(acr_tls__tlsconnmetaTicketEpoch(meta), acr_tls__tlsconnmetaTicketBaseNs(meta), nowNs);
      if ((al_equal(rms, "") || (recvSec <= 0n))) {
        return c;
      } else {
        const tkt = tlsPskParseNst(
          m,
          rms,
          acr_tls__tlsconnmetaCipher(meta),
          acr_tls__tlsconnmetaAlpn(meta),
          acr_tls__tlsconnmetaPeerCert(meta),
          recvSec
        );
        if ((tkt === null)) {
          return c;
        } else {
          return acr_tls__tlsconnectionWithMeta(
            c,
            acr_tls__tlsconnmetaWithTicket(
              meta,
              (acr_tls__tlsconnmetaTicketScope(meta) + tlsPskEncodeClientTicket(tkt))
            )
          );
        }
      }
    }
  }
}

/**
 * Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
 * with nothing held (it changes keys); NewSessionTicket is validated and captured for PSK resumption.
 */
// local
/** @param {AcrTls__TLSConnection} c @param {readonly string[]} msgs @param {boolean} aligned @param {bigint} nowNs @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsPhApply(c, msgs, aligned, nowNs) {
  if ((msgs === null)) {
    return c;
  } else {
    const m = head(msgs);
    if ((al_at(m, 0n) === 4n)) {
      const c1 = acr_tls__tlsPhCaptureTicket(c, m, nowNs);
      if ((c1 === null)) {
        return null;
      } else {
        return acr_tls__tlsPhApply(c1, tail(msgs), aligned, nowNs);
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
/** @template R @param {AcrTls__TLSConnection} conn @param {bigint} deadline @param {readonly string[]} pend @param {bigint} have @param {bigint} want @param {bigint} budget @param {(() => boolean)} notify @caps (!io !e) @returns {([AcrTls__TLSConnection, R] | null)} */
function acr_tls__tlsReadLoop(conn, deadline, pend, have, want, budget, notify) {
  const client = acr_tls__tlsconnectionClient(conn);
  const seq = (al_truthy(client) ? acr_tls__tlsconnectionSSeq(conn) : acr_tls__tlsconnectionCSeq(conn));
  const rkey = (al_truthy(client) ? acr_tls__tlsconnectionSKey(conn) : acr_tls__tlsconnectionCKey(conn));
  if (((budget <= 0n) || (!(al_truthy(acr_tls__tlsRxBudgetOk(seq, rkey)))))) {
    return null;
  } else {
    const m = acr_tls__tlsconnectionMeta(conn);
    const rr = acr_tls__tlsBufRecord(acr_tls__tlsconnectionFd(conn), acr_tls__tlsconnmetaRbuf(m), acr_tls__tlsconnmetaRoff(m), deadline);
    const rec = ((rr === null) ? null : al_at(rr, 0n));
    const dec = (
      (rec === null)
        ? null
        : acr_tls__tlsDecryptRecord(rec, rkey, (al_truthy(client) ? acr_tls__tlsconnectionSIv(conn) : acr_tls__tlsconnectionCIv(conn)), seq)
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
          const c2 = acr_tls__tlsPhApply(next, al_at(sp, 0n), al_bool((al_at(sp, 2n) === 0n)), sysTimeNs());
          if ((c2 === null)) {
            return null;
          } else {
            const m2 = acr_tls__tlsconnectionMeta(c2);
            const signal = ((acr_tls__tlsconnmetaLane(m2) === 2n) ? acr_tls__tlsconnmetaUpdateOwed(m2) : null);
            const ready = (
              al_truthy(signal)
                ? acr_tls__tlsconnectionWithMeta(c2, acr_tls__tlsconnmetaWithUpdateOwed(m2, null))
                : c2
            );
            if ((al_truthy(signal) && (!al_truthy(notify())))) {
              return null;
            } else {
              return acr_tls__tlsReadLoop(ready, deadline, al_at(sp, 1n), al_at(sp, 2n), al_at(sp, 3n), al_wrap((budget - 1n)), notify);
            }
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
    acr_tls__makeTlsconnmeta(null, 4867n, "", "", "", 0n, 0n, 0n, null, "", "", "", 0n, 0n)
  );
  const ku = (bytesByte(24n) + bytesU24Be(1n) + bytesByte(1n));
  const nst = (bytesByte(4n) + bytesU24Be(15n) + bytesU32Be(3600n) + bytesU32Be(0n) + bytesByte(1n) + "a" + bytesU16Be(1n) + "b" + bytesU16Be(0n));
  const both = tlsPhSplit((nst + ku), 0n, null, 0n, -1n, null, true);
  const rot = (
    (both === null)
      ? null
      : acr_tls__tlsPhApply(conn, al_at(both, 0n), al_bool((al_at(both, 2n) === 0n)), 0n)
  );
  const half = tlsPhSplit(al_sub(ku, 0n, 2n), 0n, null, 0n, -1n, null, true);
  const rest = (
    (half === null)
      ? null
      : tlsPhSplit(al_sub(ku, 2n, 5n), 0n, al_at(half, 1n), al_at(half, 2n), al_at(half, 3n), null, true)
  );
  const late = tlsPhSplit((ku + nst), 0n, null, 0n, -1n, null, true);
  const anc = acr_tls__tlsClientInstallTicketContext(acr_tls__makeTlsconnection(
    -1n,
    true,
    sec,
    iv,
    sec,
    iv,
    tlsSeqZero(),
    tlsSeqZero(),
    sec,
    sec,
    acr_tls__makeTlsconnmeta(null, 4867n, "", "", "", 0n, 0n, 0n, null, sec, "", "", 0n, 0n)
  ), sec, 1796577727n, 27842997000000n);
  const cap0 = acr_tls__tlsPhApply(anc, [nst], true, 27843017000000n);
  const tkt0 = ((cap0 === null) ? "" : acr_tls__acrTlsTakeTicket(cap0));
  const cap1 = acr_tls__tlsPhApply(anc, [nst], true, 27844017000000n);
  const tkt1 = ((cap1 === null) ? "" : acr_tls__acrTlsTakeTicket(cap1));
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
                  al_bool((al_len(tkt0) > 32n)) &&
                  (
                    al_bool((!(tlsPskDecodeClientTicket(al_sub(tkt0, 32n, al_len(tkt0)), 1796577727n) === null))) &&
                    (
                      al_bool((al_len(tkt1) > 32n)) &&
                      (
                        al_bool((tlsPskDecodeClientTicket(al_sub(tkt1, 32n, al_len(tkt1)), 1796577727n) === null)) &&
                        (
                          al_bool((!(tlsPskDecodeClientTicket(al_sub(tkt1, 32n, al_len(tkt1)), 1796577728n) === null))) &&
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
                                          al_bool((acr_tls__tlsPhApply(conn, al_at(late, 0n), true, 0n) === null)) &&
                                          (
                                            al_bool((acr_tls__tlsPhApply(conn, [(bytesByte(24n) + bytesU24Be(1n) + bytesByte(2n))], true, 0n) === null)) &&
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

/** Spend the RX state before opening records. Failed claimed reads close; rejected claims leave the socket alone. */
// local
/** @template R @param {AcrTls__TLSConnection} conn @param {bigint} timeoutMs @param {(() => boolean)} notify @caps (!io !e) @returns {([AcrTls__TLSConnection, R] | null)} */
function acr_tls__tlsReadOwned(conn, timeoutMs, notify) {
  const c = acr_tls__tlsClaim(conn, 2n, null);
  if ((c === null)) {
    return null;
  } else {
    const result = acr_tls__tlsReadLoop(c, tlsDeadline(timeoutMs), null, 0n, -1n, 32n, notify);
    if ((result === null)) {
      return tlsAbort(acr_tls__tlsconnectionFd(c));
    } else {
      return result;
    }
  }
}

/**
 * Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
 * Unsplittable or stale state leaves the socket untouched; a claimed failed read closes it.
 */
/** @template R @param {AcrTls__TLSConnection} conn @param {bigint} timeoutMs @caps !io @returns {([AcrTls__TLSConnection, R] | null)} */
function acr_tls__acrTlsRead(conn, timeoutMs) {
  if ((acr_tls__tlsconnmetaLane(acr_tls__tlsconnectionMeta(conn)) === 0n)) {
    return acr_tls__tlsReadOwned(conn, timeoutMs, (() => {
      return true;
    }));
  } else {
    return null;
  }
}

/** Read only from a duplex RX owner, notifying the writer as soon as an authenticated update is requested. */
/** @template R @param {AcrTls__TLSConnection} conn @param {bigint} timeoutMs @param {(() => boolean)} notify @caps (!io !e) @returns {([AcrTls__TLSConnection, R] | null)} */
function acr_tls__acrTlsReadDuplex(conn, timeoutMs, notify) {
  if ((acr_tls__tlsconnmetaLane(acr_tls__tlsconnectionMeta(conn)) === 2n)) {
    return acr_tls__tlsReadOwned(conn, timeoutMs, notify);
  } else {
    return null;
  }
}

/** Seal and flush the terminal alert from a state whose epoch has already been retired. */
// local
/** @param {AcrTls__TLSConnection} c @caps !io @returns {boolean} */
function acr_tls__tlsSendClose(c) {
  const rec = acr_tls__tlsSealTx(c, 21n, bytesU16Be(256n));
  return ((!(rec === null)) ? acr_tls__tlsFlush(c, [rec]) : null);
}

/**
 * Consume TLS state and send close_notify. On success the socket owner must drain/close the raw fd;
 * on failure close immediately because the last write's offset may be unknown.
 */
/** @param {AcrTls__TLSConnection} conn @caps !io @returns {boolean} */
function acr_tls__acrTlsCloseNotify(conn) {
  const c = acr_tls__tlsClaim(conn, 1n, true);
  if (((c === null) || al_truthy(acr_tls__tlsSendClose(c)))) {
    return al_bool((!(c === null)));
  } else {
    tlsAbort(acr_tls__tlsconnectionFd(c));
    return null;
  }
}

/** Consume the live state, send close_notify when possible and release the socket once. */
/** @param {AcrTls__TLSConnection} conn @caps !io @returns {boolean} */
function acr_tls__acrTlsClose(conn) {
  const c = acr_tls__tlsClaim(conn, 1n, true);
  if ((c === null)) {
    return null;
  } else {
    acr_tls__tlsSendClose(c);
    return acrTcpClose(acr_tls__tlsconnectionFd(c));
  }
}

/**
 * Copy of conn with every traffic key, IV, traffic and resumption secret, ticket and read-ahead dropped and the
 * fd and epoch retired, so rebinding the caller's handle releases the last references to the session secrets.
 */
/** @param {AcrTls__TLSConnection} conn @returns {AcrTls__TLSConnection} */
function acr_tls__acrTlsScrub(conn) {
  const m = acr_tls__tlsconnectionMeta(conn);
  return acr_tls__makeTlsconnection(
    -1n,
    acr_tls__tlsconnectionClient(conn),
    "",
    "",
    "",
    "",
    tlsSeqZero(),
    tlsSeqZero(),
    "",
    "",
    acr_tls__makeTlsconnmeta(
      null,
      acr_tls__tlsconnmetaCipher(m),
      acr_tls__tlsconnmetaAlpn(m),
      acr_tls__tlsconnmetaPeerCert(m),
      "",
      0n,
      -1n,
      0n,
      acr_tls__tlsconnmetaResumed(m),
      "",
      "",
      "",
      0n,
      0n
    )
  );
}

/** True when an acr-tls-scrub result holds no key, IV, secret, ticket or read-ahead and a retired fd and epoch. */
// local
/** @param {AcrTls__TLSConnection} c @returns {boolean} */
function acr_tls__tlsScrubbedP(c) {
  const m = acr_tls__tlsconnectionMeta(c);
  return (
    al_bool((acr_tls__tlsconnectionFd(c) === -1n)) &&
    (
      al_bool((acr_tls__tlsconnmetaEpoch(m) === -1n)) &&
      al_equal((acr_tls__tlsconnectionCKey(c) + acr_tls__tlsconnectionCIv(c) + acr_tls__tlsconnectionSKey(c) + acr_tls__tlsconnectionSIv(c) + acr_tls__tlsconnectionCSecret(c) + acr_tls__tlsconnectionSSecret(c) + acr_tls__tlsconnmetaResSecret(m) + acr_tls__tlsconnmetaTicket(m) + acr_tls__tlsconnmetaRbuf(m)), "")
    )
  );
}

/** Live client and server application traffic secrets and resumption secret, concatenated (for SecretBuf vaults). */
/** @param {AcrTls__TLSConnection} conn @returns {string} */
function acr_tls__acrTlsSessionSecrets(conn) {
  return (acr_tls__tlsconnectionCSecret(conn) + acr_tls__tlsconnectionSSecret(conn) + acr_tls__tlsconnmetaResSecret(acr_tls__tlsconnectionMeta(conn)));
}

/** acr-tls-close, then return the scrubbed handle for the caller to rebind (the close result is not kept). */
/** @param {AcrTls__TLSConnection} conn @caps !io @returns {AcrTls__TLSConnection} */
function acr_tls__acrTlsCloseScrub(conn) {
  const _c = acr_tls__acrTlsClose(conn);
  return acr_tls__acrTlsScrub(conn);
}

/**
 * Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256), 4866 (TLS_AES_256_GCM_SHA384) or
 * 4867 (TLS_CHACHA20_POLY1305_SHA256).
 */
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

/** Whether this connection was resumed via RFC 8446 TLS 1.3 PSK (psk_dhe_ke). */
/** @param {AcrTls__TLSConnection} conn @returns {boolean} */
function acr_tls__acrTlsResumed(conn) {
  return acr_tls__tlsconnmetaResumed(acr_tls__tlsconnectionMeta(conn));
}

/**
 * Latest serialized NewSessionTicket and its resumption secret, or "" if absent.
 * Keep it in trusted confidential storage and reuse only via 'session-ticket.
 */
/** @param {AcrTls__TLSConnection} conn @returns {string} */
function acr_tls__acrTlsTakeTicket(conn) {
  return acr_tls__tlsconnmetaTicket(acr_tls__tlsconnectionMeta(conn));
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
        acrTcpClose((active.get(nth(1n, msg)) ?? null));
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
  return (handle.get(sym("port")) ?? null);
}

/** Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper. */
/** @param {ReadonlyMap<string, bigint>} handle @caps (!io !actors) @returns {boolean} */
function acr_tls__acrHttpsStop(handle) {
  acrTcpClose((handle.get(sym("lfd")) ?? null));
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

/** Make an HTTPS GET request authenticated by the system CA bundle and the host identity (see acr-tls-connect). */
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
 * Internal HTTPS request implementation: Ed25519 pubkey pinning, else system CA trust. timeout-ms bounds the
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

/**
 * Make an HTTPS request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
 * Returns the verified response body or nil.
 */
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

