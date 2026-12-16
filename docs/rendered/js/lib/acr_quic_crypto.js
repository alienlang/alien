// [Alien pure view (js) | 119 fns, 3 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_quic_crypto

// export: cipher-aes-128-gcm, cipher-aes-256-gcm, cipher-chacha20-poly1305, group-x25519, group-x25519-mlkem768, kex-pq-flag, kex-pq-only-flag, kex-classic-flag, aes128-ecb-block, aes256-ecb-block, aes128-hp-mask, aes256-hp-mask, quic-hp-mask, quic-hp-mask-for, quic-aead-encrypt, quic-aead-decrypt, quic-aead-seal, quic-aead-open, quic-key-len, quic-packet-keys, quic-ku-secret, quic-next-app-secret, quic-aead-conf-limit, quic-aead-integ-limit, quic-hkdf-label, quic-suite-for-key, quic-secret-len-ok, quic-transcript-hash, unprotect-raw-any-for, qslotkeys, make-qslotkeys, qslotkeys-cipher, qslotkeys-sec-slot, qslotkeys-key-slot, qslotkeys-iv, qslotkeys-hp-slot, quic-slot-keys-from-secret, quic-slot-ku-next!, quic-slot-aead-seal, quic-slot-aead-open, quic-slot-aes128-hp, quic-slot-aes256-hp, quic-slot-aes128-hp-into, quic-slot-aes256-hp-into, quic-slot-aes128-hp-mask5, quic-slot-keys-wipe!, unmaskedshort, make-unmaskedshort, unmaskedshort-pn, unmaskedshort-hdr, unmaskedshort-ct-off, unmaskedshort-b0, unmask-short-cipher, open-short-unmasked, unmask-short-slot-cipher, open-short-slot-unmasked, protect-short-slot-cipher, protect-short-raw, protect-long-raw, unprotect-raw, unprotect-raw-any, protect-short-cipher, protect-long-cipher, unprotect-cipher, quic-hybrid-client-share, quic-srv-kex, quic-cli-kex, quic-build-ch, quic-ed25519-cert, quic-mldsa-cert, quic-mldsa-id-blob, quic-id-mldsa-level, quic-server-cert, quic-server-scheme, quic-server-cv, tlschparsed, make-tlschparsed, tlschparsed-session-id, tlschparsed-cipher, tlschparsed-peer-pub, tlschparsed-alpn, tlschparsed-tp, tlschparsed-err, tls-build-ch, tls-parse-ch, tls-build-sh, tls-parse-sh, tls-build-ee, tls-parse-ee, tls-build-cert, tls-parse-cert, tls-build-cv, tls-parse-cv, sig-ed25519, sig-mldsa-for-key, tls-parse-cert-key, tls-build-cv-scheme, tls-ch-sig-offered, quic-cv-verify

// import acr_tls as tls

// import acr_tls_crypto as tc

// import acr_tls_asn1 as asn1

// import acr_tls_pqc as tpq

// import acr_quic_wire as w

// import result as res

// import crypto_mlkem as kem

// import crypto_aes_ct as aesct

// import x509_pqc as pqc

/** RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301). */
/** @returns {bigint} */
function acr_quic_crypto__cipherAes128Gcm() {
  return 4865n;
}

/** RFC 8446 TLS_AES_256_GCM_SHA384 (0x1302): AES-256-GCM packets under the SHA-384 key schedule (48-byte secrets). */
/** @returns {bigint} */
function acr_quic_crypto__cipherAes256Gcm() {
  return 4866n;
}

/** RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303). */
/** @returns {bigint} */
function acr_quic_crypto__cipherChacha20Poly1305() {
  return 4867n;
}

/** TLS 1.3 NamedGroup x25519 (0x001d). */
/** @returns {bigint} */
function acr_quic_crypto__groupX25519() {
  return 29n;
}

/** TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC): ML-KEM-768 share first, then X25519. */
/** @returns {bigint} */
function acr_quic_crypto__groupX25519Mlkem768() {
  return 4588n;
}

/** Preference bit OR-ed into cipher-pref: the client offers X25519MLKEM768 and X25519 key shares. */
/** @returns {bigint} */
function acr_quic_crypto__kexPqFlag() {
  return 65536n;
}

/** Preference bit: the client offers only X25519MLKEM768 and the server accepts only X25519MLKEM768. */
/** @returns {bigint} */
function acr_quic_crypto__kexPqOnlyFlag() {
  return 262144n;
}

/** Preference bit: X25519 only (the client offers X25519 alone, the server ignores hybrid shares). */
/** @returns {bigint} */
function acr_quic_crypto__kexClassicFlag() {
  return 131072n;
}

/** Cipher suite part of a combined cipher/key-exchange preference (0 = any). */
// local
/** @param {bigint} pref @returns {bigint} */
function acr_quic_crypto__prefCipher(pref) {
  return (pref & 65535n);
}

/** True when the preference is restricted to X25519. */
// local
/** @param {bigint} pref @returns {boolean} */
function acr_quic_crypto__prefClassic(pref) {
  return al_bool(((pref & 131072n) === 131072n));
}

/** True when the preference is restricted to X25519MLKEM768 (and not overridden by the classic bit). */
// local
/** @param {bigint} pref @returns {boolean} */
function acr_quic_crypto__prefPqOnly(pref) {
  return (
    al_bool((!al_truthy(acr_quic_crypto__prefClassic(pref)))) &&
    al_bool(((pref & 262144n) === 262144n))
  );
}

/** True when a client with this preference offers an X25519MLKEM768 key share. */
// local
/** @param {bigint} pref @returns {boolean} */
function acr_quic_crypto__prefOfferPq(pref) {
  return (
    (!al_truthy(acr_quic_crypto__prefClassic(pref)))
      ? al_or(acr_quic_crypto__prefPqOnly(pref), () => al_bool(((pref & 65536n) === 65536n)))
      : null
  );
}

/** Encode low 16 bits of v big-endian. */
// local
/** @param {bigint} v @returns {string} */
function acr_quic_crypto__u16be(v) {
  return (w.b1((v >> 8n)) + w.b1(v));
}

/** Encode low 24 bits of v big-endian. */
// local
/** @param {bigint} v @returns {string} */
function acr_quic_crypto__u24be(v) {
  return (w.b1((v >> 16n)) + w.b1((v >> 8n)) + w.b1(v));
}

/** Read big-endian 16-bit integer at offset i. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_quic_crypto__rd16(s, i) {
  return (al_wrap((al_at(s, i) << 8n)) | al_at(s, al_wrap((i + 1n))));
}

/** Length-prefixed 16-bit TLS vector. */
// local
/** @param {string} s @returns {string} */
function acr_quic_crypto__vec16(s) {
  return (acr_quic_crypto__u16be(al_len(s)) + s);
}

/** Length-prefixed 24-bit TLS vector. */
// local
/** @param {string} s @returns {string} */
function acr_quic_crypto__vec24(s) {
  return (acr_quic_crypto__u24be(al_len(s)) + s);
}

/** Length-prefixed TLS extension (2-byte type, 2-byte length, body). */
// local
/** @param {bigint} etype @param {string} body @returns {string} */
function acr_quic_crypto__tlsExt(etype, body) {
  return (acr_quic_crypto__u16be(etype) + acr_quic_crypto__vec16(body));
}

/**
 * AES-128 single block on the bytes-aes128-ecb-block builtin (AES-NI / AArch64 AESE, constant-time portable
 * fallback under ALIEN_NO_HW_AEAD=1); other key or block lengths are fatal.
 */
/** @param {string} key @param {string} block @returns {string} */
function acr_quic_crypto__aes128EcbBlock(key, block) {
  if (((!(al_len(key) === 16n)) || (!(al_len(block) === 16n)))) {
    throw new Error("acr_quic_crypto: AES-128-ECB requires 16-byte key and block");
  } else {
    return bytesAes128EcbBlock(key, block);
  }
}

/**
 * AES-256 single block on the constant-time bitsliced crypto_aes_ct (no table lookups, no secret
 * branches); other key or block lengths are fatal.
 */
/** @param {string} key @param {string} block @returns {string} */
function acr_quic_crypto__aes256EcbBlock(key, block) {
  if (((!(al_len(key) === 32n)) || (!(al_len(block) === 16n)))) {
    throw new Error("acr_quic_crypto: AES-256-ECB requires 32-byte key and 16-byte block");
  } else {
    return aesct.aes256CtBlock(key, block);
  }
}

/** RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes). */
/** @param {string} hp @param {string} sample @returns {string} */
function acr_quic_crypto__aes128HpMask(hp, sample) {
  return al_sub((acr_quic_crypto__aes128EcbBlock(hp, sample)), 0n, 5n);
}

/** RFC 9001 Section 5.4.3 AES-256-ECB header protection mask (5 bytes). */
/** @param {string} hp @param {string} sample @returns {string} */
function acr_quic_crypto__aes256HpMask(hp, sample) {
  return al_sub((acr_quic_crypto__aes256EcbBlock(hp, sample)), 0n, 5n);
}

/**
 * Legacy key-length cipher inference used by callers without an explicit suite: 16 B is AES-128-GCM,
 * anything else ChaCha20-Poly1305 (whose helpers reject non-32-byte keys).
 */
// local
/** @param {string} key @returns {bigint} */
function acr_quic_crypto__cipherForKey(key) {
  if ((al_len(key) === 16n)) {
    return acr_quic_crypto__cipherAes128Gcm();
  } else {
    return acr_quic_crypto__cipherChacha20Poly1305();
  }
}

/** Packet protection key length of a suite: 16 bytes for AES-128-GCM, 32 for AES-256-GCM and ChaCha20. */
/** @param {bigint} cipher @returns {bigint} */
function acr_quic_crypto__quicKeyLen(cipher) {
  if ((cipher === acr_quic_crypto__cipherAes128Gcm())) {
    return 16n;
  } else {
    return 32n;
  }
}

/**
 * Header protection mask for an explicit suite: AES-128-ECB, AES-256-ECB or the RFC 9001 Section 5.4.4
 * ChaCha20 block; an unknown suite is fatal.
 */
/** @param {bigint} cipher @param {string} hp @param {string} sample @returns {string} */
function acr_quic_crypto__quicHpMaskFor(cipher, hp, sample) {
  if ((cipher === acr_quic_crypto__cipherAes128Gcm())) {
    return acr_quic_crypto__aes128HpMask(hp, sample);
  } else if ((cipher === acr_quic_crypto__cipherAes256Gcm())) {
    return acr_quic_crypto__aes256HpMask(hp, sample);
  } else if ((cipher === acr_quic_crypto__cipherChacha20Poly1305())) {
    return w.hpMask(hp, sample);
  } else {
    throw new Error("acr_quic_crypto: unsupported header protection suite");
  }
}

/**
 * AEAD seal for an explicit suite on the hardware builtins, returning ciphertext || 16-byte tag; bad key or
 * nonce lengths and unknown suites are fatal.
 */
/** @param {bigint} cipher @param {string} key @param {string} nonce @param {string} aad @param {string} pt @returns {string} */
function acr_quic_crypto__quicAeadSeal(cipher, key, nonce, aad, pt) {
  if ((cipher === acr_quic_crypto__cipherAes128Gcm())) {
    return tls.aes128GcmEncrypt(key, nonce, aad, pt);
  } else if ((cipher === acr_quic_crypto__cipherChacha20Poly1305())) {
    return tls.aeadEncrypt(key, nonce, aad, pt);
  } else if (((cipher === acr_quic_crypto__cipherAes256Gcm()) &&
    (al_len(key) === 32n) &&
    (al_len(nonce) === 12n))) {
    return bytesAes256GcmSeal(key, nonce, aad, pt);
  } else {
    throw new Error("acr_quic_crypto: unsupported AEAD suite or bad key/nonce length");
  }
}

/**
 * AEAD open for an explicit suite: the plaintext, or nil on authentication failure, malformed input or an
 * unknown suite (the full tag is checked before any plaintext is released).
 */
/** @param {bigint} cipher @param {string} key @param {string} nonce @param {string} aad @param {string} ct @returns {(string | null)} */
function acr_quic_crypto__quicAeadOpen(cipher, key, nonce, aad, ct) {
  if ((cipher === acr_quic_crypto__cipherAes128Gcm())) {
    return tls.aes128GcmDecrypt(key, nonce, aad, ct);
  } else if ((cipher === acr_quic_crypto__cipherChacha20Poly1305())) {
    return tls.aeadDecrypt(key, nonce, aad, ct);
  } else if (((cipher === acr_quic_crypto__cipherAes256Gcm()) &&
    (al_len(key) === 32n) &&
    (al_len(nonce) === 12n) &&
    (al_len(ct) >= 16n))) {
    return bytesAes256GcmOpen(key, nonce, aad, ct);
  } else {
    return null;
  }
}

/** Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20. */
/** @param {string} hp @param {string} sample @returns {string} */
function acr_quic_crypto__quicHpMask(hp, sample) {
  return acr_quic_crypto__quicHpMaskFor(acr_quic_crypto__cipherForKey(hp), hp, sample);
}

/** Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} pt @returns {string} */
function acr_quic_crypto__quicAeadEncrypt(key, nonce, aad, pt) {
  return acr_quic_crypto__quicAeadSeal(acr_quic_crypto__cipherForKey(key), key, nonce, aad, pt);
}

/** Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} ct @returns {(string | null)} */
function acr_quic_crypto__quicAeadDecrypt(key, nonce, aad, ct) {
  return acr_quic_crypto__quicAeadOpen(acr_quic_crypto__cipherForKey(key), key, nonce, aad, ct);
}

/**
 * HKDF-Expand-Label(secret, label, "", n) under the hash the secret came from: HKDF-SHA384 for a 48-byte
 * TLS_AES_256_GCM_SHA384 traffic secret, HKDF-SHA256 for any other (RFC 9001 Section 5.1).
 */
/** @param {string} secret @param {string} label @param {bigint} n @returns {string} */
function acr_quic_crypto__quicHkdfLabel(secret, label, n) {
  return tc.hkdfExpandLabelH(((al_len(secret) === 48n) ? 48n : 32n), secret, label, "", n);
}

/** True when secret has a 1-RTT traffic secret length this stack derives: 32 (SHA-256 suites) or 48 (SHA-384). */
/** @param {string} secret @returns {boolean} */
function acr_quic_crypto__quicSecretLenOk(secret) {
  return (al_bool((al_len(secret) === 32n)) || al_bool((al_len(secret) === 48n)));
}

/** TLS 1.3 Transcript-Hash of msgs under the suite's hash (SHA-384 for TLS_AES_256_GCM_SHA384, else SHA-256). */
/** @param {bigint} cipher @param {string} msgs @returns {string} */
function acr_quic_crypto__quicTranscriptHash(cipher, msgs) {
  return tc.tlsTh(cipher, msgs);
}

/** Zero-GC-residue 1-RTT packet protection key set backed by non-moving SecretSlots (zero !ffi needed). */
class AcrQuicCrypto__QSlotKeys {
  constructor(cipher, secSlot, keySlot, iv, hpSlot) {
    this.cipher = cipher;
    this.secSlot = secSlot;
    this.keySlot = keySlot;
    this.iv = iv;
    this.hpSlot = hpSlot;
    Object.freeze(this);
  }
}

/** RFC 8446 / 9001 HkdfLabel wire encoding for secret-slot-hkdf-expand / -iv12. */
// local
/** @param {bigint} outLen @param {string} label @returns {string} */
function acr_quic_crypto__quicSlotHkdfInfo(outLen, label) {
  const full = ("tls13 " + label);
  return (bytesByte(((outLen >> 8n) & 255n)) + bytesByte((outLen & 255n)) + bytesByte(al_len(full)) + full + bytesByte(0n));
}

/** SecretSlot AEAD alg ID matching a QUIC TLS 1.3 cipher suite. */
// local
/** @param {bigint} cipher @returns {bigint} */
function acr_quic_crypto__quicSlotAlg(cipher) {
  if ((cipher === acr_quic_crypto__cipherAes128Gcm())) {
    return 1n;
  } else if ((cipher === acr_quic_crypto__cipherAes256Gcm())) {
    return 2n;
  } else {
    return 3n;
  }
}

/** Derive 1-RTT QSlotKeys (sec-slot, key-slot, 12-B iv, hp-slot) directly into non-moving SecretSlots. */
/** @param {bigint} cipher @param {string} secret @returns {AcrQuicCrypto__QSlotKeys} */
function acr_quic_crypto__quicSlotKeysFromSecret(cipher, secret) {
  const halg = ((al_len(secret) === 48n) ? 2n : 1n);
  const kl = acr_quic_crypto__quicKeyLen(cipher);
  const ss = secretSlotFromBytes(secret);
  const ks = secretSlotHkdfExpand(halg, ss, acr_quic_crypto__quicSlotHkdfInfo(kl, "quic key"), kl);
  const iv = secretSlotHkdfIv12(halg, ss, acr_quic_crypto__quicSlotHkdfInfo(12n, "quic iv"));
  const hs = secretSlotHkdfExpand(halg, ss, acr_quic_crypto__quicSlotHkdfInfo(kl, "quic hp"), kl);
  return acr_quic_crypto__makeQslotkeys(cipher, ss, ks, iv, hs);
}

/** RFC 9001 Section 6.1 Key Update directly SecretSlot -> SecretSlot; wipes previous sec-slot and key-slot. */
/** @param {AcrQuicCrypto__QSlotKeys} sk @returns {AcrQuicCrypto__QSlotKeys} */
function acr_quic_crypto__quicSlotKuNextBang(sk) {
  const cipher = acr_quic_crypto__qslotkeysCipher(sk);
  const oldSs = acr_quic_crypto__qslotkeysSecSlot(sk);
  const oldKs = acr_quic_crypto__qslotkeysKeySlot(sk);
  const hl = ((cipher === acr_quic_crypto__cipherAes256Gcm()) ? 48n : 32n);
  const halg = ((hl === 48n) ? 2n : 1n);
  const kl = acr_quic_crypto__quicKeyLen(cipher);
  const nss = secretSlotHkdfExpand(halg, oldSs, acr_quic_crypto__quicSlotHkdfInfo(hl, "quic ku"), hl);
  const nks = secretSlotHkdfExpand(halg, nss, acr_quic_crypto__quicSlotHkdfInfo(kl, "quic key"), kl);
  const niv = secretSlotHkdfIv12(halg, nss, acr_quic_crypto__quicSlotHkdfInfo(12n, "quic iv"));
  const _w1 = ((oldKs > 0n) ? secretSlotWipeBang(oldKs) : null);
  const _w2 = ((oldSs > 0n) ? secretSlotWipeBang(oldSs) : null);
  return acr_quic_crypto__makeQslotkeys(cipher, nss, nks, niv, acr_quic_crypto__qslotkeysHpSlot(sk));
}

/** Seal a QUIC packet payload reading the AEAD key directly from QSlotKeys (zero GC key copy). */
/** @param {AcrQuicCrypto__QSlotKeys} sk @param {string} nonce @param {string} aad @param {string} pt @returns {string} */
function acr_quic_crypto__quicSlotAeadSeal(sk, nonce, aad, pt) {
  return secretSlotAeadSeal(
    acr_quic_crypto__quicSlotAlg(acr_quic_crypto__qslotkeysCipher(sk)),
    acr_quic_crypto__qslotkeysKeySlot(sk),
    nonce,
    aad,
    pt
  );
}

/** Open a QUIC packet payload reading the AEAD key directly from QSlotKeys; nil on auth failure. */
/** @param {AcrQuicCrypto__QSlotKeys} sk @param {string} nonce @param {string} aad @param {string} ct @returns {(string | null)} */
function acr_quic_crypto__quicSlotAeadOpen(sk, nonce, aad, ct) {
  return secretSlotAeadOpen(
    acr_quic_crypto__quicSlotAlg(acr_quic_crypto__qslotkeysCipher(sk)),
    acr_quic_crypto__qslotkeysKeySlot(sk),
    nonce,
    aad,
    ct
  );
}

/** Compute 5-byte AES-128-ECB QUIC header protection mask directly from QSlotKeys hp-slot. */
/** @param {AcrQuicCrypto__QSlotKeys} sk @param {string} sample @returns {string} */
function acr_quic_crypto__quicSlotAes128Hp(sk, sample) {
  return al_sub((secretSlotAes128Ecb(acr_quic_crypto__qslotkeysHpSlot(sk), sample)), 0n, 5n);
}

/** Compute 5-byte AES-256-ECB QUIC header protection mask directly from QSlotKeys hp-slot. */
/** @param {AcrQuicCrypto__QSlotKeys} sk @param {string} sample @returns {string} */
function acr_quic_crypto__quicSlotAes256Hp(sk, sample) {
  return al_sub((secretSlotAes256Ecb(acr_quic_crypto__qslotkeysHpSlot(sk), sample)), 0n, 5n);
}

/** Zero-allocation 40-bit QUIC header protection mask fixnum from `pkt[off..off+16)` via AES-128-ECB hp-slot. */
/** @param {AcrQuicCrypto__QSlotKeys} sk @param {string} pkt @param {bigint} off @returns {bigint} */
function acr_quic_crypto__quicSlotAes128HpMask5(sk, pkt, off) {
  return secretSlotAes128HpMask5(acr_quic_crypto__qslotkeysHpSlot(sk), pkt, off);
}

/** Zero-allocation FBIP 5-byte AES-128-ECB QUIC header protection mask into `dst[0..5)`. */
/** @param {AcrQuicCrypto__QSlotKeys} sk @param {Uint8Array} dst @param {Uint8Array} sample @unique dst: !u8-vec, -> !u8-vec @returns {Uint8Array} */
function acr_quic_crypto__quicSlotAes128HpInto(sk, dst, sample) {
  return secretSlotAes128EcbInto(dst, acr_quic_crypto__qslotkeysHpSlot(sk), sample, 5n);
}

/** Zero-allocation FBIP 5-byte AES-256-ECB QUIC header protection mask into `dst[0..5)`. */
/** @param {AcrQuicCrypto__QSlotKeys} sk @param {Uint8Array} dst @param {Uint8Array} sample @unique dst: !u8-vec, -> !u8-vec @returns {Uint8Array} */
function acr_quic_crypto__quicSlotAes256HpInto(sk, dst, sample) {
  return secretSlotAes256EcbInto(dst, acr_quic_crypto__qslotkeysHpSlot(sk), sample, 5n);
}

/** Deterministically zeroize (store-rel + fence) all SecretSlots in QSlotKeys. */
/** @param {AcrQuicCrypto__QSlotKeys} sk @returns {boolean} */
function acr_quic_crypto__quicSlotKeysWipeBang(sk) {
  const _1 = (
    (acr_quic_crypto__qslotkeysKeySlot(sk) > 0n)
      ? secretSlotWipeBang(acr_quic_crypto__qslotkeysKeySlot(sk))
      : null
  );
  const _2 = (
    (acr_quic_crypto__qslotkeysSecSlot(sk) > 0n)
      ? secretSlotWipeBang(acr_quic_crypto__qslotkeysSecSlot(sk))
      : null
  );
  const _3 = (
    (acr_quic_crypto__qslotkeysHpSlot(sk) > 0n)
      ? secretSlotWipeBang(acr_quic_crypto__qslotkeysHpSlot(sk))
      : null
  );
  return true;
}

/**
 * Packet protection suite for keys of key's length negotiated as cipher: a 16-byte key is AES-128-GCM (Initial
 * keys are always AES-128-GCM), a 32-byte key AES-256-GCM when that suite was negotiated, else ChaCha20-Poly1305.
 */
/** @param {bigint} cipher @param {string} key @returns {bigint} */
function acr_quic_crypto__quicSuiteForKey(cipher, key) {
  if ((al_len(key) === 16n)) {
    return acr_quic_crypto__cipherAes128Gcm();
  } else if ((cipher === acr_quic_crypto__cipherAes256Gcm())) {
    return acr_quic_crypto__cipherAes256Gcm();
  } else {
    return acr_quic_crypto__cipherChacha20Poly1305();
  }
}

/**
 * RFC 9001 Section 5.1 packet protection material (key iv hp) from a traffic secret; a 48-byte SHA-384 secret
 * (TLS_AES_256_GCM_SHA384) uses HKDF-SHA384, any other the SHA-256 HKDF-Expand-Label schedule.
 */
/** @param {bigint} cipher @param {string} secret @returns {readonly string[]} */
function acr_quic_crypto__quicPacketKeys(cipher, secret) {
  const n = acr_quic_crypto__quicKeyLen(cipher);
  return [
    acr_quic_crypto__quicHkdfLabel(secret, "quic key", n),
    acr_quic_crypto__quicHkdfLabel(secret, "quic iv", 12n),
    acr_quic_crypto__quicHkdfLabel(secret, "quic hp", n)
  ];
}

/**
 * RFC 9001 Section 6.1 next-generation traffic secret of the same length and hash as secret (32-byte SHA-256 or
 * 48-byte SHA-384); the header protection key is never updated.
 */
/** @param {string} secret @returns {string} */
function acr_quic_crypto__quicKuSecret(secret) {
  return acr_quic_crypto__quicHkdfLabel(secret, "quic ku", ((al_len(secret) === 48n) ? 48n : 32n));
}

/** Alias of quic-ku-secret: RFC 9001 Section 6.1 next-generation 1-RTT application traffic secret. */
/** @param {string} secret @returns {string} */
function acr_quic_crypto__quicNextAppSecret(secret) {
  return acr_quic_crypto__quicKuSecret(secret);
}

/** RFC 9001 Section 6.6 AEAD confidentiality packet-count limit per key phase (2^23 for AES-GCM, 2^53 cap for ChaCha20). */
/** @param {bigint} cipher @returns {bigint} */
function acr_quic_crypto__quicAeadConfLimit(cipher) {
  if ((cipher === acr_quic_crypto__cipherChacha20Poly1305())) {
    return 9007199254740991n;
  } else {
    return 8388608n;
  }
}

/** RFC 9001 Section 6.6 AEAD integrity failed-packet limit per connection (2^52 for AES-GCM, 2^36 for ChaCha20). */
/** @param {bigint} cipher @returns {bigint} */
function acr_quic_crypto__quicAeadIntegLimit(cipher) {
  if ((cipher === acr_quic_crypto__cipherChacha20Poly1305())) {
    return 68719476736n;
  } else {
    return 4503599627370496n;
  }
}

/** Unmasked 1-RTT short header ready for AEAD verification under current, previous, or next-generation keys. */
class AcrQuicCrypto__UnmaskedShort {
  constructor(pn, hdr, ctOff, b0) {
    this.pn = pn;
    this.hdr = hdr;
    this.ctOff = ctOff;
    this.b0 = b0;
    Object.freeze(this);
  }
}

/** Remove RFC 9001 header protection from a 1-RTT short header once (hp key never rotates across key updates). */
/** @param {bigint} cipher @param {string} pkt @param {bigint} pnoff @param {bigint} end @param {string} hp @param {bigint} largest @returns {(AcrQuicCrypto__UnmaskedShort | null)} */
function acr_quic_crypto__unmaskShortCipher(cipher, pkt, pnoff, end, hp, largest) {
  const klen = acr_quic_crypto__quicKeyLen(cipher);
  if (((!((cipher === acr_quic_crypto__cipherAes128Gcm()) ||
      (cipher === acr_quic_crypto__cipherAes256Gcm()) ||
      (cipher === acr_quic_crypto__cipherChacha20Poly1305()))) ||
    (!(al_len(hp) === klen)) ||
    (pnoff < 1n) ||
    (end > al_len(pkt)) ||
    (end < 20n) ||
    (pnoff > al_wrap((end - 20n))) ||
    (!((al_at(pkt, 0n) & 128n) === 0n)))) {
    return null;
  } else {
    const mask = acr_quic_crypto__quicHpMaskFor(cipher, hp, al_sub(pkt, al_wrap((pnoff + 4n)), al_wrap((pnoff + 20n))));
    const b0 = (al_at(pkt, 0n) ^ (al_at(mask, 0n) & 31n));
    const pnlen = al_wrap(((b0 & 3n) + 1n));
    const pnraw = w.xorBytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
    const pn = w.pnDecode(largest, w.beInt(pnraw, 0n, al_len(pnraw), 0n), al_wrap((8n * pnlen)));
    const hdr = (w.b1(b0) + al_sub(pkt, 1n, pnoff) + pnraw);
    return acr_quic_crypto__makeUnmaskedshort(pn, hdr, al_wrap((pnoff + pnlen)), b0);
  }
}

/** Authenticate and decrypt a previously unmasked 1-RTT short header packet with candidate (key, iv). */
/** @param {bigint} cipher @param {string} pkt @param {AcrQuicCrypto__UnmaskedShort} u @param {bigint} end @param {string} key @param {string} iv @returns {(string | null)} */
function acr_quic_crypto__openShortUnmasked(cipher, pkt, u, end, key, iv) {
  const klen = acr_quic_crypto__quicKeyLen(cipher);
  if (((!(al_len(key) === klen)) || (!(al_len(iv) === 12n)))) {
    return null;
  } else {
    return acr_quic_crypto__quicAeadOpen(cipher, key, w.pnNonce(iv, acr_quic_crypto__unmaskedshortPn(u)), acr_quic_crypto__unmaskedshortHdr(u), al_sub(pkt, acr_quic_crypto__unmaskedshortCtOff(u), end));
  }
}

/** Compute 5-byte QUIC HP mask using hp-slot (AES-128-ECB inside SecretSlot) when hp-slot > 0, else hp bytes. */
// local
/** @param {bigint} cipher @param {bigint} hpSlot @param {string} hp @param {string} sample @returns {(string | null)} */
function acr_quic_crypto__hpMaskSlotOrBytes(cipher, hpSlot, hp, sample) {
  if (((cipher === acr_quic_crypto__cipherAes128Gcm()) &&
    (hpSlot > 0n) &&
    al_truthy(secretSlotLiveP(hpSlot)))) {
    return al_sub((secretSlotAes128Ecb(hpSlot, sample)), 0n, 5n);
  } else if (((cipher === acr_quic_crypto__cipherAes256Gcm()) &&
    (hpSlot > 0n) &&
    al_truthy(secretSlotLiveP(hpSlot)))) {
    return al_sub((secretSlotAes256Ecb(hpSlot, sample)), 0n, 5n);
  } else if ((al_len(hp) === acr_quic_crypto__quicKeyLen(cipher))) {
    return acr_quic_crypto__quicHpMaskFor(cipher, hp, sample);
  } else {
    return null;
  }
}

/** Remove RFC 9001 header protection from a 1-RTT short header using SecretSlot hp-slot (AES-128/256) or hp bytes. */
/** @param {bigint} cipher @param {string} pkt @param {bigint} pnoff @param {bigint} end @param {bigint} hpSlot @param {string} hp @param {bigint} largest @returns {(AcrQuicCrypto__UnmaskedShort | null)} */
function acr_quic_crypto__unmaskShortSlotCipher(cipher, pkt, pnoff, end, hpSlot, hp, largest) {
  if (((!((cipher === acr_quic_crypto__cipherAes128Gcm()) ||
      (cipher === acr_quic_crypto__cipherAes256Gcm()) ||
      (cipher === acr_quic_crypto__cipherChacha20Poly1305()))) ||
    (pnoff < 1n) ||
    (end > al_len(pkt)) ||
    (end < 20n) ||
    (pnoff > al_wrap((end - 20n))) ||
    (!((al_at(pkt, 0n) & 128n) === 0n)))) {
    return null;
  } else if (((cipher === acr_quic_crypto__cipherAes128Gcm()) &&
    (hpSlot > 0n) &&
    al_truthy(secretSlotLiveP(hpSlot)))) {
    const m5 = secretSlotAes128HpMask5(hpSlot, pkt, al_wrap((pnoff + 4n)));
    const b0 = (al_at(pkt, 0n) ^ (m5 & 31n));
    const pnlen = al_wrap(((b0 & 3n) + 1n));
    const p0 = (al_at(pkt, pnoff) ^ ((m5 >> 8n) & 255n));
    const p1 = ((pnlen >= 2n) ? (al_at(pkt, al_wrap((pnoff + 1n))) ^ ((m5 >> 16n) & 255n)) : 0n);
    const p2 = ((pnlen >= 3n) ? (al_at(pkt, al_wrap((pnoff + 2n))) ^ ((m5 >> 24n) & 255n)) : 0n);
    const p3 = ((pnlen >= 4n) ? (al_at(pkt, al_wrap((pnoff + 3n))) ^ ((m5 >> 32n) & 255n)) : 0n);
    const pnraw = ((pnlen === 1n) ? w.b1(p0) : ((pnlen === 2n) ? (w.b1(p0) + w.b1(p1)) : ((pnlen === 3n) ? (w.b1(p0) + w.b1(p1) + w.b1(p2)) : (w.b1(p0) + w.b1(p1) + w.b1(p2) + w.b1(p3)))));
    const pnBe = ((pnlen === 1n) ? p0 : ((pnlen === 2n) ? (al_wrap((p0 << 8n)) | p1) : ((pnlen === 3n) ? (al_wrap((p0 << 16n)) | (al_wrap((p1 << 8n)) | p2)) : (al_wrap((p0 << 24n)) | (al_wrap((p1 << 16n)) | (al_wrap((p2 << 8n)) | p3))))));
    const pn = w.pnDecode(largest, pnBe, al_wrap((8n * pnlen)));
    const hdr = (w.b1(b0) + al_sub(pkt, 1n, pnoff) + pnraw);
    return acr_quic_crypto__makeUnmaskedshort(pn, hdr, al_wrap((pnoff + pnlen)), b0);
  } else {
    const mask = acr_quic_crypto__hpMaskSlotOrBytes(cipher, hpSlot, hp, al_sub(pkt, al_wrap((pnoff + 4n)), al_wrap((pnoff + 20n))));
    if ((mask === null)) {
      return null;
    } else {
      const b0 = (al_at(pkt, 0n) ^ (al_at(mask, 0n) & 31n));
      const pnlen = al_wrap(((b0 & 3n) + 1n));
      const pnraw = w.xorBytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
      const pn = w.pnDecode(largest, w.beInt(pnraw, 0n, al_len(pnraw), 0n), al_wrap((8n * pnlen)));
      const hdr = (w.b1(b0) + al_sub(pkt, 1n, pnoff) + pnraw);
      return acr_quic_crypto__makeUnmaskedshort(pn, hdr, al_wrap((pnoff + pnlen)), b0);
    }
  }
}

/** Authenticate and decrypt a previously unmasked 1-RTT packet reading the AEAD key directly from key-slot. */
/** @param {bigint} cipher @param {string} pkt @param {AcrQuicCrypto__UnmaskedShort} u @param {bigint} end @param {bigint} keySlot @param {string} iv @returns {(string | null)} */
function acr_quic_crypto__openShortSlotUnmasked(cipher, pkt, u, end, keySlot, iv) {
  if (((keySlot <= 0n) || (!al_truthy(secretSlotLiveP(keySlot))) || (!(al_len(iv) === 12n)))) {
    return null;
  } else {
    return secretSlotAeadOpen(
      acr_quic_crypto__quicSlotAlg(cipher),
      keySlot,
      w.pnNonce(iv, acr_quic_crypto__unmaskedshortPn(u)),
      acr_quic_crypto__unmaskedshortHdr(u),
      al_sub(pkt, acr_quic_crypto__unmaskedshortCtOff(u), end)
    );
  }
}

/**
 * Build a protected 1-RTT short header packet reading the AEAD key directly from key-slot (and AES-128 HP
 * from hp-slot when > 0), with zero GC-heap AEAD key copy.
 */
/** @param {bigint} cipher @param {bigint} phase @param {string} dcid @param {bigint} pn @param {bigint} largestAcked @param {string} payload @param {bigint} keySlot @param {string} iv @param {bigint} hpSlot @param {string} hp @returns {string} */
function acr_quic_crypto__protectShortSlotCipher(cipher, phase, dcid, pn, largestAcked, payload, keySlot, iv, hpSlot, hp) {
  const pnlen = w.pnEncodeLen(pn, largestAcked);
  const hdr = (w.b1((64n | (al_wrap(((phase & 1n) << 2n)) | al_wrap((pnlen - 1n))))) + dcid + w.pnBytes(pn, pnlen));
  const pnoff = al_wrap((1n + al_len(dcid)));
  const pl = w.padMin(payload, al_wrap((4n - pnlen)));
  const ct = secretSlotAeadSeal(acr_quic_crypto__quicSlotAlg(cipher), keySlot, w.pnNonce(iv, pn), hdr, pl);
  const soff = al_wrap((4n - pnlen));
  const mask = acr_quic_crypto__hpMaskSlotOrBytes(cipher, hpSlot, hp, al_sub(ct, soff, al_wrap((soff + 16n))));
  if ((mask === null)) {
    return "";
  } else {
    const b0 = (al_at(hdr, 0n) ^ (al_at(mask, 0n) & 31n));
    const pnm = w.xorBytes(al_sub(hdr, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
    return (w.b1(b0) + al_sub(hdr, 1n, pnoff) + pnm + ct);
  }
}

/** Encrypt payload under hdr and apply RFC 9001 header protection with an explicit suite. */
// local
/** @param {bigint} cipher @param {string} hdr @param {bigint} pnoff @param {bigint} pnlen @param {bigint} pn @param {string} payload @param {string} key @param {string} iv @param {string} hp @param {boolean} long @returns {string} */
function acr_quic_crypto__protectRaw(cipher, hdr, pnoff, pnlen, pn, payload, key, iv, hp, long) {
  const ct = acr_quic_crypto__quicAeadSeal(cipher, key, w.pnNonce(iv, pn), hdr, payload);
  const soff = al_wrap((4n - pnlen));
  const mask = acr_quic_crypto__quicHpMaskFor(cipher, hp, al_sub(ct, soff, al_wrap((soff + 16n))));
  const b0 = (al_at(hdr, 0n) ^ (al_at(mask, 0n) & (al_truthy(long) ? 15n : 31n)));
  const pnm = w.xorBytes(al_sub(hdr, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
  return (w.b1(b0) + al_sub(hdr, 1n, pnoff) + pnm + ct);
}

/**
 * Build a protected 1-RTT short header packet for an explicit suite; phase is the RFC 9001 Section 6
 * Key Phase bit (0 or 1).
 */
/** @param {bigint} cipher @param {bigint} phase @param {string} dcid @param {bigint} pn @param {bigint} largestAcked @param {string} payload @param {string} key @param {string} iv @param {string} hp @returns {string} */
function acr_quic_crypto__protectShortCipher(cipher, phase, dcid, pn, largestAcked, payload, key, iv, hp) {
  const pnlen = w.pnEncodeLen(pn, largestAcked);
  const hdr = (w.b1((64n | (al_wrap(((phase & 1n) << 2n)) | al_wrap((pnlen - 1n))))) + dcid + w.pnBytes(pn, pnlen));
  return acr_quic_crypto__protectRaw(cipher, hdr, al_wrap((1n + al_len(dcid))), pnlen, pn, w.padMin(payload, al_wrap((4n - pnlen))), key, iv, hp, null);
}

/** Build a protected 1-RTT short header packet (Key Phase 0, suite inferred from the key length). */
/** @param {string} dcid @param {bigint} pn @param {bigint} largestAcked @param {string} payload @param {string} key @param {string} iv @param {string} hp @returns {string} */
function acr_quic_crypto__protectShortRaw(dcid, pn, largestAcked, payload, key, iv, hp) {
  return acr_quic_crypto__protectShortCipher(acr_quic_crypto__cipherForKey(key), 0n, dcid, pn, largestAcked, payload, key, iv, hp);
}

/** Build a protected long header packet (ptype 0 Initial, 2 Handshake) for an explicit suite. */
/** @param {bigint} cipher @param {bigint} ptype @param {string} dcid @param {string} scid @param {string} token @param {bigint} pn @param {bigint} largestAcked @param {string} payload @param {string} key @param {string} iv @param {string} hp @returns {string} */
function acr_quic_crypto__protectLongCipher(cipher, ptype, dcid, scid, token, pn, largestAcked, payload, key, iv, hp) {
  const pnlen = w.pnEncodeLen(pn, largestAcked);
  const pl = w.padMin(payload, al_wrap((4n - pnlen)));
  const h0 = (w.b1((192n | (al_wrap((ptype << 4n)) | al_wrap((pnlen - 1n))))) + w.be32(1n) + w.b1(al_len(dcid)) + dcid + w.b1(al_len(scid)) + scid + ((ptype === 0n) ? (w.vlq(al_len(token)) + token) : ""));
  const lenv = w.vlq(al_wrap((pnlen + al_wrap((al_len(pl) + 16n)))));
  const hdr = (h0 + lenv + w.pnBytes(pn, pnlen));
  return acr_quic_crypto__protectRaw(cipher, hdr, al_wrap((al_len(h0) + al_len(lenv))), pnlen, pn, pl, key, iv, hp, true);
}

/** Build a protected long header packet (suite inferred from the key length). */
/** @param {bigint} ptype @param {string} dcid @param {string} scid @param {string} token @param {bigint} pn @param {bigint} largestAcked @param {string} payload @param {string} key @param {string} iv @param {string} hp @returns {string} */
function acr_quic_crypto__protectLongRaw(ptype, dcid, scid, token, pn, largestAcked, payload, key, iv, hp) {
  return acr_quic_crypto__protectLongCipher(acr_quic_crypto__cipherForKey(key), ptype, dcid, scid, token, pn, largestAcked, payload, key, iv, hp);
}

/**
 * True when cipher is a supported QUIC suite, key/hp/iv lengths match it, the header form bit of pkt
 * matches long, and pnoff/end bound a sample-sized protected region inside pkt (fail closed otherwise).
 */
// local
/** @param {bigint} cipher @param {string} pkt @param {bigint} pnoff @param {bigint} end @param {boolean} long @param {string} key @param {string} iv @param {string} hp @returns {boolean} */
function acr_quic_crypto__unprotectArgsOk(cipher, pkt, pnoff, end, long, key, iv, hp) {
  const klen = acr_quic_crypto__quicKeyLen(cipher);
  return (
    (
      al_bool((cipher === acr_quic_crypto__cipherAes128Gcm())) ||
      (
        al_bool((cipher === acr_quic_crypto__cipherAes256Gcm())) ||
        al_bool((cipher === acr_quic_crypto__cipherChacha20Poly1305()))
      )
    ) &&
    (
      al_bool((al_len(key) === klen)) &&
      (
        al_bool((al_len(hp) === klen)) &&
        (
          al_bool((al_len(iv) === 12n)) &&
          (
            al_bool((pnoff >= 1n)) &&
            (
              al_bool((end <= al_len(pkt))) &&
              (
                al_bool((end >= 20n)) &&
                (
                  al_bool((pnoff <= al_wrap((end - 20n)))) &&
                  al_eq(long, al_bool((!((al_at(pkt, 0n) & 128n) === 0n))))
                )
              )
            )
          )
        )
      )
    )
  );
}

/**
 * Remove header protection and authenticate pkt for an explicit suite as (pn . (plaintext . first-byte)), or
 * nil; a short header Key Phase of 1 is accepted only when kp-ok, reserved bits are left to the caller.
 */
// local
/** @param {bigint} cipher @param {string} pkt @param {bigint} pnoff @param {bigint} end @param {boolean} long @param {string} key @param {string} iv @param {string} hp @param {bigint} largest @param {boolean} kpOk @returns {([bigint, [string, bigint]] | null)} */
function acr_quic_crypto__unprotectCore(cipher, pkt, pnoff, end, long, key, iv, hp, largest, kpOk) {
  if ((!(al_truthy(acr_quic_crypto__unprotectArgsOk(cipher, pkt, pnoff, end, long, key, iv, hp))))) {
    return null;
  } else {
    const mask = acr_quic_crypto__quicHpMaskFor(cipher, hp, al_sub(pkt, al_wrap((pnoff + 4n)), al_wrap((pnoff + 20n))));
    const b0 = (al_at(pkt, 0n) ^ (al_at(mask, 0n) & (al_truthy(long) ? 15n : 31n)));
    const pnlen = al_wrap(((b0 & 3n) + 1n));
    const pnraw = w.xorBytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
    const pn = w.pnDecode(largest, w.beInt(pnraw, 0n, al_len(pnraw), 0n), al_wrap((8n * pnlen)));
    if (((!al_truthy(long)) && (!al_truthy(kpOk)) && ((b0 & 4n) === 4n))) {
      return null;
    } else {
      const hdr = (w.b1(b0) + al_sub(pkt, 1n, pnoff) + pnraw);
      const pt = acr_quic_crypto__quicAeadOpen(cipher, key, w.pnNonce(iv, pn), hdr, al_sub(pkt, al_wrap((pnoff + pnlen)), end));
      if ((pt === null)) {
        return null;
      } else {
        return cons(pn, cons(pt, b0));
      }
    }
  }
}

/**
 * True when the unmasked first byte has zero RFC 9001 Section 5.4.1 reserved bits (long 0x0c, short 0x18);
 * strict additionally rejects a short header Key Phase of 1.
 */
// local
/** @param {bigint} b0 @param {boolean} long @param {boolean} strict @returns {boolean} */
function acr_quic_crypto__reservedOk(b0, long, strict) {
  if (al_truthy(long)) {
    return al_bool(((b0 & 12n) === 0n));
  } else {
    return al_bool(((b0 & (al_truthy(strict) ? 28n : 24n)) === 0n));
  }
}

/**
 * Remove header protection and authenticate pkt without rejecting reserved header bits (for
 * RFC 9000 Section 17.2 callers that raise PROTOCOL_VIOLATION only after AEAD authentication).
 */
/** @param {string} pkt @param {bigint} pnoff @param {bigint} end @param {boolean} long @param {string} key @param {string} iv @param {string} hp @param {bigint} largest @returns {([bigint, [string, bigint]] | null)} */
function acr_quic_crypto__unprotectRawAny(pkt, pnoff, end, long, key, iv, hp, largest) {
  if (((!(al_len(key) === 16n)) && (!(al_len(key) === 32n)))) {
    return null;
  } else {
    return acr_quic_crypto__unprotectCore(acr_quic_crypto__cipherForKey(key), pkt, pnoff, end, long, key, iv, hp, largest, null);
  }
}

/**
 * unprotect-raw-any with the suite chosen by quic-suite-for-key from the negotiated cipher (Initial and Handshake
 * spaces under AES-128-GCM, AES-256-GCM or ChaCha20-Poly1305 keys).
 */
/** @param {bigint} cipher @param {string} pkt @param {bigint} pnoff @param {bigint} end @param {boolean} long @param {string} key @param {string} iv @param {string} hp @param {bigint} largest @returns {([bigint, [string, bigint]] | null)} */
function acr_quic_crypto__unprotectRawAnyFor(cipher, pkt, pnoff, end, long, key, iv, hp, largest) {
  if (((!(al_len(key) === 16n)) && (!(al_len(key) === 32n)))) {
    return null;
  } else {
    return acr_quic_crypto__unprotectCore(acr_quic_crypto__quicSuiteForKey(cipher, key), pkt, pnoff, end, long, key, iv, hp, largest, null);
  }
}

/** Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt. */
/** @param {string} pkt @param {bigint} pnoff @param {bigint} end @param {boolean} long @param {string} key @param {string} iv @param {string} hp @param {bigint} largest @returns {([bigint, [string, bigint]] | null)} */
function acr_quic_crypto__unprotectRaw(pkt, pnoff, end, long, key, iv, hp, largest) {
  const r = acr_quic_crypto__unprotectRawAny(pkt, pnoff, end, long, key, iv, hp, largest);
  if (((r === null) || (!(al_truthy(acr_quic_crypto__reservedOk(tail(tail(r)), long, true)))))) {
    return null;
  } else {
    return r;
  }
}

/**
 * Explicit-suite unprotect that accepts either Key Phase (bit 0x04 of the returned first byte, RFC 9001
 * Section 6) and rejects non-zero reserved bits; nil on any failure.
 */
/** @param {bigint} cipher @param {string} pkt @param {bigint} pnoff @param {bigint} end @param {boolean} long @param {string} key @param {string} iv @param {string} hp @param {bigint} largest @returns {([bigint, [string, bigint]] | null)} */
function acr_quic_crypto__unprotectCipher(cipher, pkt, pnoff, end, long, key, iv, hp, largest) {
  const r = acr_quic_crypto__unprotectCore(cipher, pkt, pnoff, end, long, key, iv, hp, largest, true);
  if (((r === null) || (!(al_truthy(acr_quic_crypto__reservedOk(tail(tail(r)), long, null)))))) {
    return null;
  } else {
    return r;
  }
}

/** Encode a DER length field (short form < 128, 1-byte or 2-byte long form). */
// local
/** @param {bigint} n @returns {string} */
function acr_quic_crypto__derLen(n) {
  if ((n < 128n)) {
    return bytesByte(n);
  } else if ((n < 256n)) {
    return (bytesByte(129n) + bytesByte(n));
  } else {
    return (bytesByte(130n) + acr_quic_crypto__u16be(n));
  }
}

/** Wrap DER content bytes with tag and DER length. */
// local
/** @param {bigint} tag @param {string} body @returns {string} */
function acr_quic_crypto__derWrap(tag, body) {
  return (bytesByte(tag) + acr_quic_crypto__derLen(al_len(body)) + body);
}

/** Wrap DER SEQUENCE (tag 0x30). */
// local
/** @param {string} body @returns {string} */
function acr_quic_crypto__derSeq(body) {
  return acr_quic_crypto__derWrap(48n, body);
}

/** Wrap DER BIT STRING (tag 0x03) with 0 unused trailing bits. */
// local
/** @param {string} body @returns {string} */
function acr_quic_crypto__derBits(body) {
  return acr_quic_crypto__derWrap(3n, (bytesByte(0n) + body));
}

/** Build a valid self-signed X.509 v3 Ed25519 DER certificate from (seed, pub) for TLS 1.3 Certificate. */
/** @param {string} seed @param {string} pub @returns {string} */
function acr_quic_crypto__quicEd25519Cert(seed, pub) {
  const edOid = w.hexc("06032b6570");
  const sigAlg = acr_quic_crypto__derSeq(edOid);
  const ver = acr_quic_crypto__derWrap(160n, acr_quic_crypto__derWrap(2n, bytesByte(2n)));
  const ser = acr_quic_crypto__derWrap(2n, bytesByte(1n));
  const cnOid = w.hexc("550403");
  const name = acr_quic_crypto__derSeq(acr_quic_crypto__derWrap(49n, acr_quic_crypto__derSeq((acr_quic_crypto__derWrap(6n, cnOid) + acr_quic_crypto__derWrap(12n, "localhost")))));
  const val = acr_quic_crypto__derSeq((acr_quic_crypto__derWrap(23n, "240101000000Z") + acr_quic_crypto__derWrap(23n, "340101000000Z")));
  const spki = acr_quic_crypto__derSeq((sigAlg + acr_quic_crypto__derBits(pub)));
  const tbs = acr_quic_crypto__derSeq((ver + ser + sigAlg + name + val + name + spki));
  const sig = tls.ed25519Sign(seed, tbs);
  return acr_quic_crypto__derSeq((tbs + sigAlg + acr_quic_crypto__derBits(sig)));
}

/**
 * Self-signed X.509 v3 ML-DSA-level (44, 65, 87) certificate for the FIPS 204 seed xi (CN=localhost, pure
 * ML-DSA signature with x509_pqc) as (cert-der . public-key), or nil for a bad level or seed.
 */
/** @param {bigint} level @param {string} xi @returns {([string, string] | null)} */
function acr_quic_crypto__quicMldsaCert(level, xi) {
  const __xar_m = pqc.mldsaKeyFromSeed(level, xi);
  if (false) {
    return null;
  }
  if (false) {
    const __xar_m_2 = pqc.mldsaSpkiEncode(level, pqc.mldsaprivkeyPk(k));
    if (false) {
      return null;
    }
    if (false) {
      const alg = pqc.mldsaAlgIdDer(level);
      const name = acr_quic_crypto__derSeq(acr_quic_crypto__derWrap(49n, acr_quic_crypto__derSeq((acr_quic_crypto__derWrap(6n, w.hexc("550403")) + acr_quic_crypto__derWrap(12n, "localhost")))));
      const val = acr_quic_crypto__derSeq((acr_quic_crypto__derWrap(23n, "240101000000Z") + acr_quic_crypto__derWrap(23n, "340101000000Z")));
      const tbs = acr_quic_crypto__derSeq((acr_quic_crypto__derWrap(160n, acr_quic_crypto__derWrap(2n, bytesByte(2n))) + acr_quic_crypto__derWrap(2n, bytesByte(level)) + alg + name + val + name + spki));
      const __xar_m_3 = pqc.mldsaSignTbs(k, tbs, "");
      if (false) {
        return cons(acr_quic_crypto__derSeq((tbs + alg + acr_quic_crypto__derBits(sig))), pqc.mldsaprivkeyPk(k));
      }
      if (false) {
        return null;
      }
      return null;
    }
    return null;
  }
  return null;
}

/**
 * QuicConfig seed of an ML-DSA server identity: "mldsa:", the level byte, the 32-byte seed xi, then the DER
 * certificate (a plain 32-byte seed stays an Ed25519 identity).
 */
/** @param {bigint} level @param {string} xi @param {string} cert @returns {string} */
function acr_quic_crypto__quicMldsaIdBlob(level, xi, cert) {
  return ("mldsa:" + bytesByte(level) + xi + cert);
}

/** ML-DSA level (44, 65 or 87) of a server identity seed made by quic-mldsa-id-blob, else 0 (Ed25519). */
/** @param {string} seed @returns {bigint} */
function acr_quic_crypto__quicIdMldsaLevel(seed) {
  if (((al_len(seed) < 40n) || (!(al_equal(al_sub(seed, 0n, 6n), "mldsa:"))))) {
    return 0n;
  } else {
    const l = al_at(seed, 6n);
    if (((l === 44n) || (l === 65n) || (l === 87n))) {
      return l;
    } else {
      return 0n;
    }
  }
}

/** Leaf certificate DER a server identity presents: the ML-DSA blob's certificate or the Ed25519 self-signed one. */
/** @param {string} seed @param {string} pub @returns {string} */
function acr_quic_crypto__quicServerCert(seed, pub) {
  if ((acr_quic_crypto__quicIdMldsaLevel(seed) > 0n)) {
    return al_sub(seed, 39n, al_len(seed));
  } else {
    return acr_quic_crypto__quicEd25519Cert(seed, pub);
  }
}

/** SignatureScheme a server identity signs CertificateVerify with: ML-DSA for an ML-DSA blob, else Ed25519. */
/** @param {string} seed @param {string} pub @returns {bigint} */
function acr_quic_crypto__quicServerScheme(seed, pub) {
  if ((acr_quic_crypto__quicIdMldsaLevel(seed) > 0n)) {
    return acr_quic_crypto__sigMldsaForKey(pub);
  } else {
    return acr_quic_crypto__sigEd25519();
  }
}

/**
 * Server CertificateVerify message over transcript hash th: Ed25519, or hedged pure ML-DSA (empty context) with
 * the 32-byte rnd; "" when signing fails.
 */
/** @param {string} seed @param {string} pub @param {string} th @param {string} rnd @returns {string} */
function acr_quic_crypto__quicServerCv(seed, pub, th, rnd) {
  const msg = w.cvContent(th);
  const scheme = acr_quic_crypto__quicServerScheme(seed, pub);
  if ((scheme === acr_quic_crypto__sigEd25519())) {
    return acr_quic_crypto__tlsBuildCv(tls.ed25519Sign(seed, msg));
  } else {
    const sig = tpq.tlsMldsaSign(tpq.tlsMldsaSchemeKind(scheme), al_sub(seed, 7n, 39n), msg, rnd);
    if ((sig === null)) {
      return "";
    } else {
      return acr_quic_crypto__tlsBuildCvScheme(scheme, sig);
    }
  }
}

/**
 * Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert).
 * peer-pub is the selected key share: a 32-byte X25519 key or a 1216-byte X25519MLKEM768 share.
 */
class AcrQuicCrypto__TlsChParsed {
  constructor(sessionId, cipher, peerPub, alpn, tp, err) {
    this.sessionId = sessionId;
    this.cipher = cipher;
    this.peerPub = peerPub;
    this.alpn = alpn;
    this.tp = tp;
    this.err = err;
    Object.freeze(this);
  }
}

/** Assemble a TLS 1.3 ClientHello from key_share entries ks and the supported_groups list groups. */
// local
/** @param {string} random @param {string} ks @param {string} groups @param {string} alpn @param {string} tp @param {bigint} cipherPref @returns {string} */
function acr_quic_crypto__buildCh(random, ks, groups, alpn, tp, cipherPref) {
  const cp = acr_quic_crypto__prefCipher(cipherPref);
  const suites = ((cp === acr_quic_crypto__cipherAes128Gcm()) ? acr_quic_crypto__u16be(acr_quic_crypto__cipherAes128Gcm()) : ((cp === acr_quic_crypto__cipherAes256Gcm()) ? acr_quic_crypto__u16be(acr_quic_crypto__cipherAes256Gcm()) : ((cp === acr_quic_crypto__cipherChacha20Poly1305()) ? acr_quic_crypto__u16be(acr_quic_crypto__cipherChacha20Poly1305()) : (acr_quic_crypto__u16be(acr_quic_crypto__cipherAes128Gcm()) + acr_quic_crypto__u16be(acr_quic_crypto__cipherAes256Gcm()) + acr_quic_crypto__u16be(acr_quic_crypto__cipherChacha20Poly1305())))));
  const eVer = acr_quic_crypto__tlsExt(43n, (bytesByte(2n) + acr_quic_crypto__u16be(772n)));
  const eGrp = acr_quic_crypto__tlsExt(10n, acr_quic_crypto__vec16(groups));
  const eSig = acr_quic_crypto__tlsExt(13n, acr_quic_crypto__vec16((acr_quic_crypto__u16be(2055n) + acr_quic_crypto__u16be(2308n) + acr_quic_crypto__u16be(2309n) + acr_quic_crypto__u16be(2310n))));
  const eKs = acr_quic_crypto__tlsExt(51n, acr_quic_crypto__vec16(ks));
  const eAlpn = acr_quic_crypto__tlsExt(16n, acr_quic_crypto__vec16(w.alpnBytes(alpn)));
  const eTp = acr_quic_crypto__tlsExt(57n, tp);
  const body = (acr_quic_crypto__u16be(771n) + random + bytesByte(0n) + acr_quic_crypto__vec16(suites) + bytesByte(1n) + bytesByte(0n) + acr_quic_crypto__vec16((eVer + eGrp + eSig + eKs + eAlpn + eTp)));
  return w.hsWrap(1n, body);
}

/**
 * Build a standard RFC 8446 TLS 1.3 ClientHello with one X25519 key share, ALPN and quic_transport_parameters,
 * offering Ed25519 and ML-DSA-44/65/87 signatures. cipher-pref 0 offers AES-128-GCM, AES-256-GCM (SHA-384) and
 * ChaCha20-Poly1305; 0x1301, 0x1302 or 0x1303 offers only that suite.
 */
/** @param {string} random @param {string} pub @param {string} alpn @param {string} tp @param {bigint} cipherPref @returns {string} */
function acr_quic_crypto__tlsBuildCh(random, pub, alpn, tp, cipherPref) {
  return acr_quic_crypto__buildCh(random, (acr_quic_crypto__u16be(29n) + acr_quic_crypto__vec16(pub)), acr_quic_crypto__u16be(29n), alpn, tp, cipherPref);
}

/**
 * Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list: the pinned suite of
 * a non-zero pref, else AES-128-GCM, then AES-256-GCM (SHA-384), then ChaCha20-Poly1305.
 */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {bigint} pref @param {boolean} hasAes @param {boolean} hasCc @param {boolean} has256 @returns {bigint} */
function acr_quic_crypto__pickCipher(s, p, end, pref, hasAes, hasCc, has256) {
  if ((p >= end)) {
    if ((pref === acr_quic_crypto__cipherAes128Gcm())) {
      if (al_truthy(hasAes)) {
        return acr_quic_crypto__cipherAes128Gcm();
      } else {
        return 0n;
      }
    } else if ((pref === acr_quic_crypto__cipherAes256Gcm())) {
      if (al_truthy(has256)) {
        return acr_quic_crypto__cipherAes256Gcm();
      } else {
        return 0n;
      }
    } else if ((pref === acr_quic_crypto__cipherChacha20Poly1305())) {
      if (al_truthy(hasCc)) {
        return acr_quic_crypto__cipherChacha20Poly1305();
      } else {
        return 0n;
      }
    } else if (al_truthy(hasAes)) {
      return acr_quic_crypto__cipherAes128Gcm();
    } else if (al_truthy(has256)) {
      return acr_quic_crypto__cipherAes256Gcm();
    } else if (al_truthy(hasCc)) {
      return acr_quic_crypto__cipherChacha20Poly1305();
    } else {
      return 0n;
    }
  } else {
    const cs = acr_quic_crypto__rd16(s, p);
    return acr_quic_crypto__pickCipher(s, al_wrap((p + 2n)), end, pref, (al_truthy(hasAes) ? hasAes : al_bool((cs === acr_quic_crypto__cipherAes128Gcm()))), (al_truthy(hasCc) ? hasCc : al_bool((cs === acr_quic_crypto__cipherChacha20Poly1305()))), (al_truthy(has256) ? has256 : al_bool((cs === acr_quic_crypto__cipherAes256Gcm()))));
  }
}

/** Check whether a 2-byte big-endian list in s[p..end) contains want. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {bigint} want @returns {boolean} */
function acr_quic_crypto__hasU16(s, p, end, want) {
  if ((al_wrap((p + 2n)) > end)) {
    return null;
  } else if ((acr_quic_crypto__rd16(s, p) === want)) {
    return true;
  } else {
    return acr_quic_crypto__hasU16(s, al_wrap((p + 2n)), end, want);
  }
}

/**
 * Scan client key_share entries for the X25519 (32 B) and X25519MLKEM768 (1216 B) shares as (x25519 hybrid ok);
 * ok is "0" for truncation, a wrongly sized share of either group or a repeated group (RFC 8446 Section 4.2.8).
 */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {string} x @param {string} h @returns {readonly string[]} */
function acr_quic_crypto__findShares(s, p, end, x, h) {
  if ((p === end)) {
    return [x, h, "1"];
  } else if ((al_wrap((p + 4n)) > end)) {
    return ["", "", "0"];
  } else {
    const grp = acr_quic_crypto__rd16(s, p);
    const kl = acr_quic_crypto__rd16(s, al_wrap((p + 2n)));
    const nxt = al_wrap((al_wrap((p + 4n)) + kl));
    if ((nxt > end)) {
      return ["", "", "0"];
    } else if ((grp === 29n)) {
      if (((!(kl === 32n)) || (al_len(x) > 0n))) {
        return ["", "", "0"];
      } else {
        return acr_quic_crypto__findShares(s, nxt, end, al_sub(s, al_wrap((p + 4n)), nxt), h);
      }
    } else if ((grp === 4588n)) {
      if (((!(kl === 1216n)) || (al_len(h) > 0n))) {
        return ["", "", "0"];
      } else {
        return acr_quic_crypto__findShares(s, nxt, end, x, al_sub(s, al_wrap((p + 4n)), nxt));
      }
    } else {
      return acr_quic_crypto__findShares(s, nxt, end, x, h);
    }
  }
}

/** True when a signature_algorithms list in s[p..end) offers Ed25519 or any ML-DSA scheme this stack signs with. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @returns {boolean} */
function acr_quic_crypto__sigAny(s, p, end) {
  return al_or(
    acr_quic_crypto__hasU16(s, p, end, acr_quic_crypto__sigEd25519()),
    () => al_or(
      acr_quic_crypto__hasU16(s, p, end, 2308n),
      () => al_or(
        acr_quic_crypto__hasU16(s, p, end, 2309n),
        () => acr_quic_crypto__hasU16(s, p, end, 2310n)
      )
    )
  );
}

/** Scan result for a ClientHello rejected with marker m (E decode, I duplicate, S sig_alg, P key share). */
// local
/** @param {string} m @returns {readonly string[]} */
function acr_quic_crypto__chErr(m) {
  return [m, "", "", "", "0", "", "0"];
}

/**
 * Walk ClientHello extensions extracting supported_versions, key shares, supported_groups, ALPN, sig_algs and
 * QUIC TP as (v13 x25519 alpn tp got-tp hybrid hybrid-listed). Rejects duplicate extension types (RFC 8446
 * Section 4.2), > 64 extensions (DoS cap), malformed key_share or supported_groups and a sig_alg list with
 * neither Ed25519 nor ML-DSA (the server checks its own scheme with tls-ch-sig-offered).
 */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {string} wantAlpn @param {ReadonlyMap<bigint, boolean>} seen @param {bigint} cnt @param {boolean} v13 @param {string} pub @param {string} alpn @param {string} tp @param {boolean} gotTp @param {string} hyb @param {boolean} ghyb @returns {readonly string[]} */
function acr_quic_crypto__scanChExts(s, p, end, wantAlpn, seen, cnt, v13, pub, alpn, tp, gotTp, hyb, ghyb) {
  if ((p >= end)) {
    return [
      (al_truthy(v13) ? "1" : "0"),
      pub,
      alpn,
      tp,
      (al_truthy(gotTp) ? "1" : "0"),
      hyb,
      (al_truthy(ghyb) ? "1" : "0")
    ];
  } else if (((al_wrap((p + 4n)) > end) || (cnt >= 64n))) {
    return acr_quic_crypto__chErr("E");
  } else {
    const et = acr_quic_crypto__rd16(s, p);
    const el = acr_quic_crypto__rd16(s, al_wrap((p + 2n)));
    const b0 = al_wrap((p + 4n));
    const nxt = al_wrap((b0 + el));
    const sn = mapPut(seen, et, true);
    const c1 = al_wrap((cnt + 1n));
    if ((nxt > end)) {
      return acr_quic_crypto__chErr("E");
    } else if (seen.has(et)) {
      return acr_quic_crypto__chErr("I");
    } else if ((et === 43n)) {
      const ok = (
        (el >= 3n)
          ? (
            (al_wrap((1n + al_at(s, b0))) === el)
              ? acr_quic_crypto__hasU16(s, al_wrap((b0 + 1n)), nxt, 772n)
              : null
          )
          : null
      );
      return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, sn, c1, (al_truthy(v13) ? v13 : ok), pub, alpn, tp, gotTp, hyb, ghyb);
    } else if ((et === 13n)) {
      if (((el < 4n) || (!((el & 1n) === 0n)) || (!(al_wrap((2n + acr_quic_crypto__rd16(s, b0))) === el)))) {
        return acr_quic_crypto__chErr("E");
      } else if ((!(al_truthy(acr_quic_crypto__sigAny(s, al_wrap((b0 + 2n)), nxt))))) {
        return acr_quic_crypto__chErr("S");
      } else {
        return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, alpn, tp, gotTp, hyb, ghyb);
      }
    } else if ((et === 10n)) {
      if (((el < 4n) || (!((el & 1n) === 0n)) || (!(al_wrap((2n + acr_quic_crypto__rd16(s, b0))) === el)))) {
        return acr_quic_crypto__chErr("E");
      } else {
        return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, alpn, tp, gotTp, hyb, acr_quic_crypto__hasU16(s, al_wrap((b0 + 2n)), nxt, 4588n));
      }
    } else if ((et === 51n)) {
      const k = (
        ((el >= 2n) && (al_wrap((2n + acr_quic_crypto__rd16(s, b0))) === el))
          ? acr_quic_crypto__findShares(s, al_wrap((b0 + 2n)), nxt, "", "")
          : ["", "", "0"]
      );
      if ((!(al_equal(nth(2n, k), "1")))) {
        return acr_quic_crypto__chErr("P");
      } else {
        return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, nth(0n, k), alpn, tp, gotTp, nth(1n, k), ghyb);
      }
    } else if ((et === 16n)) {
      const a = (
        ((el >= 2n) && (al_wrap((2n + acr_quic_crypto__rd16(s, b0))) === el))
          ? acr_quic_crypto__findAlpn(s, al_wrap((b0 + 2n)), nxt, wantAlpn)
          : ""
      );
      return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, ((al_len(a) > 0n) ? a : alpn), tp, gotTp, hyb, ghyb);
    } else if ((et === 57n)) {
      return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, alpn, al_sub(s, b0, nxt), true, hyb, ghyb);
    } else {
      return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, alpn, tp, gotTp, hyb, ghyb);
    }
  }
}

/** Scan ALPN protocol_name_list for want-alpn, returning want-alpn on match or "". */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {string} want @returns {string} */
function acr_quic_crypto__findAlpn(s, p, end, want) {
  if ((p >= end)) {
    return "";
  } else {
    const n = al_at(s, p);
    const nxt = al_wrap((al_wrap((p + 1n)) + n));
    if (((n === 0n) || (nxt > end))) {
      return "";
    } else if (al_equal(al_sub(s, al_wrap((p + 1n)), nxt), want)) {
      return want;
    } else {
      return acr_quic_crypto__findAlpn(s, nxt, end, want);
    }
  }
}

/**
 * Choose the key share from a scanned ClientHello under the server preference: X25519MLKEM768 when offered
 * (and listed in supported_groups) unless the preference is classic-only, else X25519; "" when none fits.
 */
// local
/** @param {string} xpub @param {string} hyb @param {bigint} pref @returns {string} */
function acr_quic_crypto__selectShare(xpub, hyb, pref) {
  if (((al_len(hyb) === 1216n) && (!al_truthy(acr_quic_crypto__prefClassic(pref))))) {
    return hyb;
  } else if (al_truthy(acr_quic_crypto__prefPqOnly(pref))) {
    return "";
  } else {
    return xpub;
  }
}

/** Map a ClientHello extension scan to the parsed result, checking versions, cipher, key share, ALPN and TP. */
// local
/** @param {readonly string[]} ex @param {string} sid @param {bigint} cipher @param {string} wantAlpn @param {bigint} pref @returns {AcrQuicCrypto__TlsChParsed} */
function acr_quic_crypto__chFromScan(ex, sid, cipher, wantAlpn, pref) {
  const v13 = nth(0n, ex);
  const hyb = nth(5n, ex);
  const share = acr_quic_crypto__selectShare(nth(1n, ex), hyb, pref);
  const alpn = nth(2n, ex);
  if (al_equal(v13, "E")) {
    return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 306n);
  } else if (al_equal(v13, "I")) {
    return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 303n);
  } else if (al_equal(v13, "P")) {
    return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 303n);
  } else if (al_equal(v13, "S")) {
    return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 296n);
  } else if ((!(al_equal(v13, "1")))) {
    return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 326n);
  } else if (((al_len(hyb) > 0n) && (!(al_equal(nth(6n, ex), "1"))))) {
    return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 303n);
  } else if ((cipher === 0n)) {
    return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 296n);
  } else if ((al_len(share) === 0n)) {
    return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 296n);
  } else if ((!(al_equal(alpn, wantAlpn)))) {
    return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 376n);
  } else if ((!(al_equal(nth(4n, ex), "1")))) {
    return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 365n);
  } else {
    return acr_quic_crypto__makeTlschparsed(sid, cipher, share, alpn, nth(3n, ex), 0n);
  }
}

/**
 * Parse a standard RFC 8446 TLS 1.3 ClientHello body; err != 0 carries the RFC 9001 CRYPTO_ERROR code.
 * cipher-pref may carry the kex-* preference bits selecting which offered key share the server accepts.
 */
/** @param {string} body @param {string} wantAlpn @param {bigint} cipherPref @returns {AcrQuicCrypto__TlsChParsed} */
function acr_quic_crypto__tlsParseCh(body, wantAlpn, cipherPref) {
  const n = al_len(body);
  if (((n < 39n) || (!(acr_quic_crypto__rd16(body, 0n) === 771n)))) {
    return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 306n);
  } else {
    const sidl = al_at(body, 34n);
    const p1 = al_wrap((35n + sidl));
    if (((sidl > 32n) || (al_wrap((p1 + 2n)) > n))) {
      return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 306n);
    } else {
      const sid = al_sub(body, 35n, p1);
      const csl = acr_quic_crypto__rd16(body, p1);
      const p2 = al_wrap((al_wrap((p1 + 2n)) + csl));
      if (((csl < 2n) || (!((csl & 1n) === 0n)) || (al_wrap((p2 + 1n)) > n))) {
        return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 306n);
      } else {
        const cipher = acr_quic_crypto__pickCipher(body, al_wrap((p1 + 2n)), p2, acr_quic_crypto__prefCipher(cipherPref), null, null, null);
        const cml = al_at(body, p2);
        const p3 = al_wrap((al_wrap((p2 + 1n)) + cml));
        if (((!(cml === 1n)) || (al_wrap((p3 + 2n)) > n) || (!(al_at(body, al_wrap((p2 + 1n))) === 0n)))) {
          return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 306n);
        } else {
          const extl = acr_quic_crypto__rd16(body, p3);
          const e0 = al_wrap((p3 + 2n));
          if ((!(al_wrap((e0 + extl)) === n))) {
            return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 306n);
          } else {
            return acr_quic_crypto__chFromScan(acr_quic_crypto__scanChExts(body, e0, n, wantAlpn, new Map(), 0n, null, "", "", "", null, "", null), sid, cipher, wantAlpn, cipherPref);
          }
        }
      }
    }
  }
}

/**
 * Build a standard RFC 8446 TLS 1.3 ServerHello with supported_versions and the selected key share: a
 * 32-byte X25519 key or a 1120-byte X25519MLKEM768 share (ML-KEM-768 ciphertext || X25519 key).
 */
/** @param {string} random @param {string} sessionId @param {bigint} cipher @param {string} pub @returns {string} */
function acr_quic_crypto__tlsBuildSh(random, sessionId, cipher, pub) {
  const eVer = acr_quic_crypto__tlsExt(43n, acr_quic_crypto__u16be(772n));
  const eKs = acr_quic_crypto__tlsExt(51n, (acr_quic_crypto__u16be(((al_len(pub) === 1120n) ? 4588n : 29n)) + acr_quic_crypto__vec16(pub)));
  const body = (acr_quic_crypto__u16be(771n) + random + bytesByte(al_len(sessionId)) + sessionId + acr_quic_crypto__u16be(cipher) + bytesByte(0n) + acr_quic_crypto__vec16((eVer + eKs)));
  return w.hsWrap(2n, body);
}

/** True when a ServerHello key_share body of el bytes at b0 is a group the client offered with its exact size. */
// local
/** @param {string} s @param {bigint} b0 @param {bigint} el @param {bigint} pref @returns {boolean} */
function acr_quic_crypto__shShareOk(s, b0, el, pref) {
  const grp = acr_quic_crypto__rd16(s, b0);
  const kl = acr_quic_crypto__rd16(s, al_wrap((b0 + 2n)));
  if (((el === 36n) && (grp === 29n) && (kl === 32n))) {
    return al_bool((!al_truthy(acr_quic_crypto__prefPqOnly(pref))));
  } else if (((el === 1124n) && (grp === 4588n) && (kl === 1120n))) {
    return acr_quic_crypto__prefOfferPq(pref);
  } else {
    return null;
  }
}

/**
 * Walk ServerHello extensions extracting supported_versions (0x0304) and the key share; rejects duplicates,
 * > 64 extensions and a group the client did not offer.
 */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {ReadonlyMap<bigint, boolean>} seen @param {bigint} cnt @param {boolean} v13 @param {string} pub @param {bigint} pref @returns {(string | null)} */
function acr_quic_crypto__scanShExts(s, p, end, seen, cnt, v13, pub, pref) {
  if ((p >= end)) {
    if ((al_truthy(v13) && (al_len(pub) > 0n))) {
      return pub;
    } else {
      return null;
    }
  } else if (((al_wrap((p + 4n)) > end) || (cnt >= 64n))) {
    return null;
  } else {
    const et = acr_quic_crypto__rd16(s, p);
    const el = acr_quic_crypto__rd16(s, al_wrap((p + 2n)));
    const b0 = al_wrap((p + 4n));
    const nxt = al_wrap((b0 + el));
    if (((nxt > end) || seen.has(et))) {
      return null;
    } else if ((et === 43n)) {
      if (((el === 2n) && (acr_quic_crypto__rd16(s, b0) === 772n))) {
        return acr_quic_crypto__scanShExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), true, pub, pref);
      } else {
        return null;
      }
    } else if ((et === 51n)) {
      if (((el >= 4n) && al_truthy(acr_quic_crypto__shShareOk(s, b0, el, pref)))) {
        return acr_quic_crypto__scanShExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, al_sub(s, al_wrap((b0 + 4n)), nxt), pref);
      } else {
        return null;
      }
    } else {
      return acr_quic_crypto__scanShExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, pub, pref);
    }
  }
}

/** RFC 8446 Section 4.1.3 HelloRetryRequest sentinel random (SHA-256("HelloRetryRequest")). */
// local
/** @returns {string} */
function acr_quic_crypto__hrrRandom() {
  return w.hexc("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c");
}

/**
 * Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-share), or nil; the share is a 32-byte
 * X25519 key or (only when cipher-pref offered it) a 1120-byte X25519MLKEM768 share.
 * Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
 */
/** @param {string} body @param {bigint} cipherPref @returns {([bigint, string] | null)} */
function acr_quic_crypto__tlsParseSh(body, cipherPref) {
  const n = al_len(body);
  const cp = acr_quic_crypto__prefCipher(cipherPref);
  if (((n < 40n) ||
    (!(acr_quic_crypto__rd16(body, 0n) === 771n)) ||
    al_equal(al_sub(body, 2n, 34n), acr_quic_crypto__hrrRandom()))) {
    return null;
  } else {
    const sidl = al_at(body, 34n);
    const p1 = al_wrap((35n + sidl));
    if (((!(sidl === 0n)) || (al_wrap((p1 + 5n)) > n))) {
      return null;
    } else {
      const cs = acr_quic_crypto__rd16(body, p1);
      const comp = al_at(body, al_wrap((p1 + 2n)));
      const extl = acr_quic_crypto__rd16(body, al_wrap((p1 + 3n)));
      const e0 = al_wrap((p1 + 5n));
      const csOk = (
        (
          al_bool((cs === acr_quic_crypto__cipherAes128Gcm())) ||
          (
            al_bool((cs === acr_quic_crypto__cipherAes256Gcm())) ||
            al_bool((cs === acr_quic_crypto__cipherChacha20Poly1305()))
          )
        ) &&
        (al_bool((cp === 0n)) || al_bool((cs === cp)))
      );
      if (((!al_truthy(csOk)) || (!(comp === 0n)) || (!(al_wrap((e0 + extl)) === n)))) {
        return null;
      } else {
        const pub = acr_quic_crypto__scanShExts(body, e0, n, new Map(), 0n, null, "", cipherPref);
        if ((pub === null)) {
          return null;
        } else {
          return cons(cs, pub);
        }
      }
    }
  }
}

/** Build a standard RFC 8446 EncryptedExtensions carrying ALPN and quic_transport_parameters (0x0039). */
/** @param {string} alpn @param {string} tp @returns {string} */
function acr_quic_crypto__tlsBuildEe(alpn, tp) {
  const exts = (acr_quic_crypto__tlsExt(16n, acr_quic_crypto__vec16(w.alpnBytes(alpn))) + acr_quic_crypto__tlsExt(57n, tp));
  return w.hsWrap(8n, acr_quic_crypto__vec16(exts));
}

/** Walk EncryptedExtensions extracting ALPN and quic_transport_parameters; rejects duplicates and > 64 extensions. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {ReadonlyMap<bigint, boolean>} seen @param {bigint} cnt @param {string} alpn @param {string} tp @param {boolean} gotTp @returns {([string, string] | null)} */
function acr_quic_crypto__scanEeExts(s, p, end, seen, cnt, alpn, tp, gotTp) {
  if ((p >= end)) {
    if (al_truthy(gotTp)) {
      return cons(alpn, tp);
    } else {
      return null;
    }
  } else if (((al_wrap((p + 4n)) > end) || (cnt >= 64n))) {
    return null;
  } else {
    const et = acr_quic_crypto__rd16(s, p);
    const el = acr_quic_crypto__rd16(s, al_wrap((p + 2n)));
    const b0 = al_wrap((p + 4n));
    const nxt = al_wrap((b0 + el));
    if (((nxt > end) || seen.has(et))) {
      return null;
    } else if ((et === 16n)) {
      if (((el < 4n) || (!(al_wrap((2n + acr_quic_crypto__rd16(s, b0))) === el)))) {
        return null;
      } else {
        const al = al_at(s, al_wrap((b0 + 2n)));
        if ((!(al_wrap((al_wrap((b0 + 3n)) + al)) === nxt))) {
          return null;
        } else {
          return acr_quic_crypto__scanEeExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), al_sub(s, al_wrap((b0 + 3n)), nxt), tp, gotTp);
        }
      }
    } else if ((et === 57n)) {
      return acr_quic_crypto__scanEeExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), alpn, al_sub(s, b0, nxt), true);
    } else {
      return acr_quic_crypto__scanEeExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), alpn, tp, gotTp);
    }
  }
}

/** Parse a standard RFC 8446 EncryptedExtensions body as (alpn . tp), or nil. */
/** @param {string} body @returns {([string, string] | null)} */
function acr_quic_crypto__tlsParseEe(body) {
  const n = al_len(body);
  if ((n < 2n)) {
    return null;
  } else {
    const extl = acr_quic_crypto__rd16(body, 0n);
    if ((!(al_wrap((2n + extl)) === n))) {
      return null;
    } else {
      return acr_quic_crypto__scanEeExts(body, 2n, n, new Map(), 0n, "", "", null);
    }
  }
}

/** Build a standard RFC 8446 Certificate message containing one X.509 DER certificate. */
/** @param {string} certDer @returns {string} */
function acr_quic_crypto__tlsBuildCert(certDer) {
  const entry = (acr_quic_crypto__vec24(certDer) + acr_quic_crypto__u16be(0n));
  return w.hsWrap(11n, (bytesByte(0n) + acr_quic_crypto__vec24(entry)));
}

/** Walk remaining RFC 8446 CertificateEntry items in body[p..end), verifying exact framing with no truncation. */
// local
/** @param {string} body @param {bigint} p @param {bigint} end @returns {boolean} */
function acr_quic_crypto__walkCertEntries(body, p, end) {
  if ((p === end)) {
    return true;
  } else if ((al_wrap((p + 5n)) > end)) {
    return null;
  } else {
    const clen = w.rd24(body, p);
    const c1 = al_wrap((al_wrap((p + 3n)) + clen));
    if (((clen === 0n) || (al_wrap((c1 + 2n)) > end))) {
      return null;
    } else {
      const extl = acr_quic_crypto__rd16(body, c1);
      const nxt = al_wrap((al_wrap((c1 + 2n)) + extl));
      if ((nxt > end)) {
        return null;
      } else {
        return acr_quic_crypto__walkCertEntries(body, nxt, end);
      }
    }
  }
}

/** Parse a standard RFC 8446 Certificate body and return the leaf certificate's Ed25519 public key, or nil. */
/** @param {string} body @returns {(string | null)} */
function acr_quic_crypto__tlsParseCert(body) {
  const leaf = acr_quic_crypto__certLeaf(body);
  if ((leaf === null)) {
    return null;
  } else {
    return tls.acrTlsCertPubkey(leaf);
  }
}

/** Leaf certificate DER of a strictly framed RFC 8446 Certificate body, or nil. */
// local
/** @param {string} body @returns {(string | null)} */
function acr_quic_crypto__certLeaf(body) {
  const n = al_len(body);
  if ((n < 7n)) {
    return null;
  } else {
    const ctxl = al_at(body, 0n);
    const p1 = al_wrap((1n + ctxl));
    if (((!(ctxl === 0n)) || (al_wrap((p1 + 6n)) > n))) {
      return null;
    } else {
      const listl = w.rd24(body, p1);
      const p2 = al_wrap((p1 + 3n));
      if (((listl < 5n) || (!(al_wrap((p2 + listl)) === n)))) {
        return null;
      } else {
        const clen = w.rd24(body, p2);
        const c0 = al_wrap((p2 + 3n));
        const c1 = al_wrap((c0 + clen));
        if (((clen === 0n) || (al_wrap((c1 + 2n)) > n))) {
          return null;
        } else {
          const extl = acr_quic_crypto__rd16(body, c1);
          const nxt = al_wrap((al_wrap((c1 + 2n)) + extl));
          if (((nxt > n) || (!(al_truthy(acr_quic_crypto__walkCertEntries(body, nxt, n)))))) {
            return null;
          } else {
            return al_sub(body, c0, c1);
          }
        }
      }
    }
  }
}

/**
 * Leaf public key of a Certificate body as (kind . key): ('ed25519 . 32-byte key) for an Ed25519 leaf, or
 * ('mldsa44 / 'mldsa65 / 'mldsa87 . FIPS 204 key) for an ML-DSA leaf parsed by lib/acr_tls_asn1.aln; nil otherwise.
 */
/** @param {string} body @returns {([string, string] | null)} */
function acr_quic_crypto__tlsParseCertKey(body) {
  const leaf = acr_quic_crypto__certLeaf(body);
  if ((leaf === null)) {
    return null;
  } else {
    const ed = tls.acrTlsCertPubkey(leaf);
    if (((!(ed === null)) && (al_len(ed) === 32n))) {
      return cons(sym("ed25519"), ed);
    } else {
      const cs = asn1.x509ParseList([leaf], null);
      if (((cs === null) || (head(cs) === null))) {
        return null;
      } else {
        const pk = asn1.x509certificatePublicKey(head(cs));
        const kind = asn1.x509publickeyKind(pk);
        if ((tpq.tlsMldsaLevel(kind) > 0n)) {
          return cons(kind, asn1.x509publickeyKey(pk));
        } else {
          return null;
        }
      }
    }
  }
}

/** Build a standard RFC 8446 CertificateVerify for Ed25519 (signature scheme 0x0807). */
/** @param {string} sig @returns {string} */
function acr_quic_crypto__tlsBuildCv(sig) {
  return acr_quic_crypto__tlsBuildCvScheme(acr_quic_crypto__sigEd25519(), sig);
}

/** Build a standard RFC 8446 CertificateVerify carrying sig under SignatureScheme scheme. */
/** @param {bigint} scheme @param {string} sig @returns {string} */
function acr_quic_crypto__tlsBuildCvScheme(scheme, sig) {
  return w.hsWrap(15n, (acr_quic_crypto__u16be(scheme) + acr_quic_crypto__vec16(sig)));
}

/** RFC 8032 Ed25519 SignatureScheme (0x0807). */
/** @returns {bigint} */
function acr_quic_crypto__sigEd25519() {
  return 2055n;
}

/** ML-DSA SignatureScheme (0x0904 / 0x0905 / 0x0906) for a FIPS 204 public key of 1312 / 1952 / 2592 bytes, else 0. */
/** @param {string} pk @returns {bigint} */
function acr_quic_crypto__sigMldsaForKey(pk) {
  if ((al_len(pk) === 1312n)) {
    return 2308n;
  } else if ((al_len(pk) === 1952n)) {
    return 2309n;
  } else if ((al_len(pk) === 2592n)) {
    return 2310n;
  } else {
    return 0n;
  }
}

/**
 * Verify a server CertificateVerify (scheme . sig) over the content for transcript hash th against the
 * certificate key pk: Ed25519 (32-byte key, 0x0807) or the pure ML-DSA level matching pk's length (empty context).
 */
/** @param {string} pk @param {bigint} scheme @param {string} sig @param {string} th @returns {boolean} */
function acr_quic_crypto__quicCvVerify(pk, scheme, sig, th) {
  const msg = w.cvContent(th);
  if (((scheme === acr_quic_crypto__sigEd25519()) && (al_len(pk) === 32n) && (al_len(sig) === 64n))) {
    return tls.ed25519Verify(pk, msg, sig);
  } else if (((scheme > 0n) && (scheme === acr_quic_crypto__sigMldsaForKey(pk)))) {
    return tpq.tlsMldsaVerify(tpq.tlsMldsaSchemeKind(scheme), pk, msg, sig);
  } else {
    return null;
  }
}

/** True when a ClientHello body that tls-parse-ch accepted lists scheme in signature_algorithms. */
/** @param {string} body @param {bigint} scheme @returns {boolean} */
function acr_quic_crypto__tlsChSigOffered(body, scheme) {
  const p1 = al_wrap((35n + al_at(body, 34n)));
  const p2 = al_wrap((al_wrap((p1 + 2n)) + acr_quic_crypto__rd16(body, p1)));
  const p3 = al_wrap((al_wrap((p2 + 1n)) + al_at(body, p2)));
  return acr_quic_crypto__chSigScan(body, al_wrap((p3 + 2n)), al_len(body), scheme);
}

/** Walk ClientHello extensions in s[p..end) for signature_algorithms (13) and check it lists scheme. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {bigint} scheme @returns {boolean} */
function acr_quic_crypto__chSigScan(s, p, end, scheme) {
  if ((al_wrap((p + 4n)) > end)) {
    return null;
  } else {
    const nxt = al_wrap((al_wrap((p + 4n)) + acr_quic_crypto__rd16(s, al_wrap((p + 2n)))));
    if ((nxt > end)) {
      return null;
    } else if (((acr_quic_crypto__rd16(s, p) === 13n) && (al_wrap((nxt - p)) >= 6n))) {
      return acr_quic_crypto__hasU16(s, al_wrap((p + 6n)), nxt, scheme);
    } else {
      return acr_quic_crypto__chSigScan(s, nxt, end, scheme);
    }
  }
}

/** Parse a standard RFC 8446 CertificateVerify body as (sig-scheme . sig-bytes), or nil. */
/** @param {string} body @returns {([bigint, string] | null)} */
function acr_quic_crypto__tlsParseCv(body) {
  const n = al_len(body);
  if ((n < 4n)) {
    return null;
  } else {
    const alg = acr_quic_crypto__rd16(body, 0n);
    const sl = acr_quic_crypto__rd16(body, 2n);
    if ((!(al_wrap((4n + sl)) === n))) {
      return null;
    } else {
      return cons(alg, al_sub(body, 4n, n));
    }
  }
}

/**
 * Per-connection key material from the CSPRNG-derived X25519 private scalar under a distinct label, so
 * the hybrid's ML-KEM seed, encapsulation message and X25519 scalar are independent of the classic share.
 */
// local
/** @param {string} priv @param {string} label @param {bigint} n @returns {string} */
function acr_quic_crypto__kexDerive(priv, label, n) {
  return tls.hkdfExpandLabel(priv, label, "", n);
}

/**
 * True when a 64-byte hybrid secret ss_mlkem768 || ss_x25519 has a non-zero X25519 half (checked in
 * constant time; crypto already rejects low-order points, this guards the combined value too).
 */
// local
/** @param {string} ss @returns {boolean} */
function acr_quic_crypto__hybridSsOk(ss) {
  return (
    al_bool((al_len(ss) === 64n)) &&
    (
      al_bool((!(al_truthy(w.ctEq(al_sub(ss, 32n, 64n), w.zeros(32n)))))) &&
      al_bool((!(al_truthy(w.ctEq(al_sub(ss, 0n, 32n), w.zeros(32n))))))
    )
  );
}

/** Client X25519MLKEM768 key share ek_mlkem768 (1184 B) || X25519 public key (32 B) for priv, or "". */
/** @param {string} priv @returns {string} */
function acr_quic_crypto__quicHybridClientShare(priv) {
  const __xar_m = kem.x25519Mlkem768ClientShare(
  acr_quic_crypto__kexDerive(priv, "quic mlkem seed", 64n),
  acr_quic_crypto__kexDerive(priv, "quic hybrid x25519", 32n)
);
  if (false) {
    return s;
  }
  if (false) {
    return "";
  }
  return null;
}

/**
 * Server key agreement on the selected client share as (server-share . shared-secret): a 32-byte X25519 key
 * gives the classic share and secret, a 1216-byte hybrid share is validated (FIPS 203 Section 7.2 length and
 * modulus check, non-zero X25519 output) and encapsulated into a 1120-byte share and 64-byte secret.
 * Any failure returns ("" . "").
 */
/** @param {string} priv @param {string} peer @returns {[string, string]} */
function acr_quic_crypto__quicSrvKex(priv, peer) {
  if ((al_len(peer) === 32n)) {
    const ss = tls.x25519Scalarmult(priv, peer);
    if (al_truthy(w.ctEq(ss, w.zeros(32n)))) {
      return cons("", "");
    } else {
      return cons(tls.x25519Base(priv), ss);
    }
  } else if ((al_len(peer) === 1216n)) {
    const __xar_m = kem.x25519Mlkem768ServerEncaps(
  peer,
  acr_quic_crypto__kexDerive(priv, "quic mlkem m", 32n),
  acr_quic_crypto__kexDerive(priv, "quic hybrid x25519", 32n)
);
    if (false) {
      if (al_truthy(acr_quic_crypto__hybridSsOk(kem.kemencSs(enc)))) {
        return cons(kem.kemencCt(enc), kem.kemencSs(enc));
      } else {
        return cons("", "");
      }
    }
    if (false) {
      return cons("", "");
    }
    return null;
  } else {
    return cons("", "");
  }
}

/**
 * Client shared secret from the ServerHello share (32-byte X25519 or 1120-byte hybrid), or "" for a
 * degenerate X25519 output or a malformed share; a tampered ML-KEM ciphertext yields the FIPS 203 implicit
 * rejection secret, which then fails the server Finished check.
 */
/** @param {string} priv @param {string} peer @returns {string} */
function acr_quic_crypto__quicCliKex(priv, peer) {
  if ((al_len(peer) === 32n)) {
    const ss = tls.x25519Scalarmult(priv, peer);
    if (al_truthy(w.ctEq(ss, w.zeros(32n)))) {
      return "";
    } else {
      return ss;
    }
  } else if ((al_len(peer) === 1120n)) {
    const __xar_m = kem.x25519Mlkem768ClientDecaps(
  acr_quic_crypto__kexDerive(priv, "quic mlkem seed", 64n),
  acr_quic_crypto__kexDerive(priv, "quic hybrid x25519", 32n),
  peer
);
    if (false) {
      if (al_truthy(acr_quic_crypto__hybridSsOk(ss))) {
        return ss;
      } else {
        return "";
      }
    }
    if (false) {
      return "";
    }
    return null;
  } else {
    return "";
  }
}

/**
 * Build the QUIC ClientHello for the X25519 scalar priv under cipher-pref: X25519 alone by default, the
 * X25519MLKEM768 share followed by X25519 with kex-pq-flag, or the hybrid share alone with kex-pq-only-flag.
 * The hybrid ClientHello exceeds one 1200-byte Initial and is carried in several CRYPTO frames.
 */
/** @param {string} random @param {string} priv @param {string} alpn @param {string} tp @param {bigint} cipherPref @returns {string} */
function acr_quic_crypto__quicBuildCh(random, priv, alpn, tp, cipherPref) {
  const xks = (acr_quic_crypto__u16be(29n) + acr_quic_crypto__vec16(tls.x25519Base(priv)));
  const hyb = (
    al_truthy(acr_quic_crypto__prefOfferPq(cipherPref))
      ? acr_quic_crypto__quicHybridClientShare(priv)
      : ""
  );
  const hks = ((al_len(hyb) === 1216n) ? (acr_quic_crypto__u16be(4588n) + acr_quic_crypto__vec16(hyb)) : "");
  if ((al_len(hks) === 0n)) {
    return acr_quic_crypto__buildCh(random, xks, acr_quic_crypto__u16be(29n), alpn, tp, cipherPref);
  } else if (al_truthy(acr_quic_crypto__prefPqOnly(cipherPref))) {
    return acr_quic_crypto__buildCh(random, hks, acr_quic_crypto__u16be(4588n), alpn, tp, cipherPref);
  } else {
    return acr_quic_crypto__buildCh(random, (hks + xks), (acr_quic_crypto__u16be(4588n) + acr_quic_crypto__u16be(29n)), alpn, tp, cipherPref);
  }
}

