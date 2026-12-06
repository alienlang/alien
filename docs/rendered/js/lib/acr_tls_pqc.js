// [Alien pure view (js) | 12 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_tls_pqc

// export: tls-record-seal, tls-record-open, tls-next-traffic, tls-mldsa-level, tls-mldsa-scheme-kind, tls-mldsa-sign, tls-mldsa-verify, tls-pqc-self-check

// import acr_tls_crypto

// import result as r

// import exp.crypto_mldsa as mldsa

/** AEAD inputs inside the RFC 8446 / SP 800-38D limits for a record key: 12-byte nonce, plaintext under 2^32-2 blocks. */
// local
/** @param {string} key @param {string} nonce @param {bigint} n @returns {boolean} */
function acr_tls_pqc__recordInputsOk(key, nonce, n) {
  const kl = al_len(key);
  return (
    (
      al_bool((kl === 16n)) ||
      (al_bool((kl === 32n)) || (al_bool((kl === 33n)) && al_bool((al_at(key, 32n) === 2n))))
    ) &&
    (al_bool((al_len(nonce) === 12n)) && (al_bool((n >= 0n)) && al_bool((n <= 68719476704n))))
  );
}

/**
 * Seal plaintext as ciphertext || 16-byte tag under the record key's suite: AES-128-GCM (16 bytes),
 * ChaCha20-Poly1305 (32 bytes) or AES-256-GCM (32 key bytes plus the 0x02 suite byte); errors on invalid inputs.
 */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} plaintext @returns {string} */
function acr_tls_pqc__tlsRecordSeal(key, nonce, aad, plaintext) {
  if ((!(al_truthy(acr_tls_pqc__recordInputsOk(key, nonce, al_len(plaintext)))))) {
    throw new Error("TLS record AEAD: invalid key or nonce");
  } else if ((al_len(key) === 16n)) {
    return bytesAes128GcmSeal(key, nonce, aad, plaintext);
  } else if ((al_len(key) === 33n)) {
    return bytesAes256GcmSeal(al_sub(key, 0n, 32n), nonce, aad, plaintext);
  } else {
    return bytesChacha20Poly1305Seal(key, nonce, aad, plaintext);
  }
}

/** Open ciphertext || tag under the record key's suite; nil on malformed input or authentication failure. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} ct @returns {(string | null)} */
function acr_tls_pqc__tlsRecordOpen(key, nonce, aad, ct) {
  if (((al_len(ct) < 16n) ||
    (!(al_truthy(acr_tls_pqc__recordInputsOk(key, nonce, al_wrap((al_len(ct) - 16n)))))))) {
    return null;
  } else if ((al_len(key) === 16n)) {
    return bytesAes128GcmOpen(key, nonce, aad, ct);
  } else if ((al_len(key) === 33n)) {
    return bytesAes256GcmOpen(al_sub(key, 0n, 32n), nonce, aad, ct);
  } else {
    return bytesChacha20Poly1305Open(key, nonce, aad, ct);
  }
}

/**
 * RFC 8446 7.2 KeyUpdate for the suite of record key key: the "traffic upd" successor of secret (Hash.length
 * bytes) with its record key and IV, as #(secret key iv).
 */
/** @param {string} secret @param {string} key @returns {[string, string, string]} */
function acr_tls_pqc__tlsNextTraffic(secret, key) {
  const cipher = tlsKeyCipher(key);
  const hl = tlsCipherHashLen(cipher);
  const next = hkdfExpandLabelH(hl, secret, "traffic upd", "", hl);
  return [next, tlsTrafficKey(cipher, next), tlsTrafficIv(cipher, next)];
}

/** FIPS 204 parameter set of an ML-DSA key kind ('mldsa44, 'mldsa65, 'mldsa87), else 0. */
/** @param {string} kind @returns {bigint} */
function acr_tls_pqc__tlsMldsaLevel(kind) {
  if (al_eq(kind, sym("mldsa44"))) {
    return 44n;
  } else if (al_eq(kind, sym("mldsa65"))) {
    return 65n;
  } else if (al_eq(kind, sym("mldsa87"))) {
    return 87n;
  } else {
    return 0n;
  }
}

/** Key kind of an ML-DSA SignatureScheme (0x0904, 0x0905, 0x0906), else 'none. */
/** @param {bigint} scheme @returns {string} */
function acr_tls_pqc__tlsMldsaSchemeKind(scheme) {
  if ((scheme === 2308n)) {
    return sym("mldsa44");
  } else if ((scheme === 2309n)) {
    return sym("mldsa65");
  } else if ((scheme === 2310n)) {
    return sym("mldsa87");
  } else {
    return sym("none");
  }
}

/**
 * Hedged pure ML-DSA signature (empty context) over the RFC 8446 4.4.3 CertificateVerify content msg with the
 * 32-byte seed xi and a fresh 32-byte rnd; nil for a non-ML-DSA kind or malformed key.
 */
/** @param {string} kind @param {string} xi @param {string} msg @param {string} rnd @returns {(string | null)} */
function acr_tls_pqc__tlsMldsaSign(kind, xi, msg, rnd) {
  const lvl = acr_tls_pqc__tlsMldsaLevel(kind);
  if (((lvl === 0n) || (!(al_len(xi) === 32n)) || (!(al_len(rnd) === 32n)))) {
    return null;
  } else {
    const __xar_m = mldsa.mldsaSign(lvl, xi, msg, "", rnd);
    if (false) {
      return sig;
    }
    if (false) {
      return null;
    }
    return null;
  }
}

/** Verify a pure ML-DSA signature (empty context) of kind over msg with public key pk (strict FIPS 204 lengths). */
/** @param {string} kind @param {string} pk @param {string} msg @param {string} sig @returns {boolean} */
function acr_tls_pqc__tlsMldsaVerify(kind, pk, msg, sig) {
  const lvl = acr_tls_pqc__tlsMldsaLevel(kind);
  return ((lvl > 0n) ? mldsa.mldsaVerify(lvl, pk, msg, "", sig) : null);
}

/** Value of one ASCII hex digit. */
// local
/** @param {bigint} c @returns {bigint} */
function acr_tls_pqc__hexVal(c) {
  if ((c <= 57n)) {
    return al_wrap((c - 48n));
  } else {
    return al_wrap((c - 87n));
  }
}

/** Decode a lowercase hex fixture. */
// local
/** @param {string} s @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_tls_pqc__unhex(s, i, acc) {
  if ((i >= al_len(s))) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_tls_pqc__unhex(s, al_wrap((i + 2n)), cons(
      bytesByte((al_wrap((acr_tls_pqc__hexVal(al_at(s, i)) << 4n)) | acr_tls_pqc__hexVal(al_at(s, al_wrap((i + 1n)))))),
      acc
    ));
  }
}

/** n copies of byte b. */
// local
/** @param {bigint} b @param {bigint} n @returns {string} */
function acr_tls_pqc__bytesRepeatByte(b, n) {
  if ((n <= 0n)) {
    return "";
  } else {
    return (bytesByte(b) + acr_tls_pqc__bytesRepeatByte(b, al_wrap((n - 1n))));
  }
}

/**
 * FIPS 180-4 SHA-384 "abc", RFC 4231 HMAC-SHA384 test cases 1 and 6, NIST GCM test cases 13 and 14 (AES-256),
 * tagged-key tamper and untagged 33-byte key rejection, and the SHA-384 KeyUpdate successor lengths.
 */
/** @returns {boolean} */
function acr_tls_pqc__tlsPqcSelfCheck() {
  const k = (zeroBytes(32n) + bytesByte(2n));
  const iv = zeroBytes(12n);
  const tc13 = acr_tls_pqc__tlsRecordSeal(k, iv, "", "");
  const tc14 = acr_tls_pqc__tlsRecordSeal(k, iv, "", zeroBytes(16n));
  const bad = (al_sub(tc14, 0n, 31n) + bytesByte((al_at(tc14, 31n) ^ 1n)));
  const sec = zeroBytes(48n);
  const nx = acr_tls_pqc__tlsNextTraffic(sec, k);
  return (
    al_equal(sha384Impl("abc"), acr_tls_pqc__unhex(("cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed" + "8086072ba1e7cc2358baeca134c825a7"), 0n, null)) &&
    (
      al_equal(hmacSha384Impl(acr_tls_pqc__unhex("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b", 0n, null), "Hi There"), acr_tls_pqc__unhex(("afd03944d84895626b0825f4ab46907f15f9dadbe4101ec682aa034c7cebc59c" + "faea9ea9076ede7f4af152e8b2fa9cb6"), 0n, null)) &&
      (
        al_equal(hmacSha384Impl(
          acr_tls_pqc__bytesRepeatByte(170n, 131n),
          "Test Using Larger Than Block-Size Key - Hash Key First"
        ), acr_tls_pqc__unhex(("4ece084485813e9088d2c63a041bc5b44f9ef1012a2b588f3cd11f05033ac4c6" + "0c2ef6ab4030fe8296248df163f44952"), 0n, null)) &&
        (
          al_equal(tc13, acr_tls_pqc__unhex("530f8afbc74536b9a963b4f1c4cb738b", 0n, null)) &&
          (
            al_equal(tc14, acr_tls_pqc__unhex("cea7403d4d606b6e074ec5d3baf39d18d0d1c8a799996bf0265b98b5d48ab919", 0n, null)) &&
            (
              al_equal(acr_tls_pqc__tlsRecordOpen(k, iv, "", tc14), zeroBytes(16n)) &&
              (
                al_bool((acr_tls_pqc__tlsRecordOpen(k, iv, "", bad) === null)) &&
                (
                  al_bool((acr_tls_pqc__tlsRecordOpen(k, iv, "x", tc14) === null)) &&
                  (
                    al_bool((acr_tls_pqc__tlsRecordOpen((zeroBytes(32n) + bytesByte(1n)), iv, "", tc14) === null)) &&
                    (
                      al_bool((tlsKeyCipher(k) === 4866n)) &&
                      (
                        al_bool((al_len(al_at(nx, 0n)) === 48n)) &&
                        (
                          al_bool((al_len(al_at(nx, 1n)) === 33n)) &&
                          (
                            al_bool((al_len(al_at(nx, 2n)) === 12n)) &&
                            (
                              al_equal(al_at(nx, 0n), hkdfExpandLabelH(48n, sec, "traffic upd", "", 48n)) &&
                              (
                                al_bool((acr_tls_pqc__tlsMldsaLevel(acr_tls_pqc__tlsMldsaSchemeKind(2309n)) === 65n)) &&
                                al_eq(acr_tls_pqc__tlsMldsaSchemeKind(2055n), sym("none"))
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

