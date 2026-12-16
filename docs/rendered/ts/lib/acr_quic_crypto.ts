// [Alien pure view (ts) | 119 fns, 3 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as tls from "./acr_tls";

import * as tc from "./acr_tls_crypto";

import * as asn1 from "./acr_tls_asn1";

import * as tpq from "./acr_tls_pqc";

import * as w from "./acr_quic_wire";

import * as res from "./result";

import * as kem from "./crypto_mlkem";

import * as aesct from "./crypto_aes_ct";

import * as pqc from "./x509_pqc";

export namespace acr_quic_crypto {
  // export: cipher-aes-128-gcm, cipher-aes-256-gcm, cipher-chacha20-poly1305, group-x25519, group-x25519-mlkem768, kex-pq-flag, kex-pq-only-flag, kex-classic-flag, aes128-ecb-block, aes256-ecb-block, aes128-hp-mask, aes256-hp-mask, quic-hp-mask, quic-hp-mask-for, quic-aead-encrypt, quic-aead-decrypt, quic-aead-seal, quic-aead-open, quic-key-len, quic-packet-keys, quic-ku-secret, quic-next-app-secret, quic-aead-conf-limit, quic-aead-integ-limit, quic-hkdf-label, quic-suite-for-key, quic-secret-len-ok, quic-transcript-hash, unprotect-raw-any-for, qslotkeys, make-qslotkeys, qslotkeys-cipher, qslotkeys-sec-slot, qslotkeys-key-slot, qslotkeys-iv, qslotkeys-hp-slot, quic-slot-keys-from-secret, quic-slot-ku-next!, quic-slot-aead-seal, quic-slot-aead-open, quic-slot-aes128-hp, quic-slot-aes256-hp, quic-slot-aes128-hp-into, quic-slot-aes256-hp-into, quic-slot-aes128-hp-mask5, quic-slot-keys-wipe!, unmaskedshort, make-unmaskedshort, unmaskedshort-pn, unmaskedshort-hdr, unmaskedshort-ct-off, unmaskedshort-b0, unmask-short-cipher, open-short-unmasked, unmask-short-slot-cipher, open-short-slot-unmasked, protect-short-slot-cipher, protect-short-raw, protect-long-raw, unprotect-raw, unprotect-raw-any, protect-short-cipher, protect-long-cipher, unprotect-cipher, quic-hybrid-client-share, quic-srv-kex, quic-cli-kex, quic-build-ch, quic-ed25519-cert, quic-mldsa-cert, quic-mldsa-id-blob, quic-id-mldsa-level, quic-server-cert, quic-server-scheme, quic-server-cv, tlschparsed, make-tlschparsed, tlschparsed-session-id, tlschparsed-cipher, tlschparsed-peer-pub, tlschparsed-alpn, tlschparsed-tp, tlschparsed-err, tls-build-ch, tls-parse-ch, tls-build-sh, tls-parse-sh, tls-build-ee, tls-parse-ee, tls-build-cert, tls-parse-cert, tls-build-cv, tls-parse-cv, sig-ed25519, sig-mldsa-for-key, tls-parse-cert-key, tls-build-cv-scheme, tls-ch-sig-offered, quic-cv-verify

  /** RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301). */
  export function cipherAes128Gcm(): bigint {
    return 4865n;
  }

  /** RFC 8446 TLS_AES_256_GCM_SHA384 (0x1302): AES-256-GCM packets under the SHA-384 key schedule (48-byte secrets). */
  export function cipherAes256Gcm(): bigint {
    return 4866n;
  }

  /** RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303). */
  export function cipherChacha20Poly1305(): bigint {
    return 4867n;
  }

  /** TLS 1.3 NamedGroup x25519 (0x001d). */
  export function groupX25519(): bigint {
    return 29n;
  }

  /** TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC): ML-KEM-768 share first, then X25519. */
  export function groupX25519Mlkem768(): bigint {
    return 4588n;
  }

  /** Preference bit OR-ed into cipher-pref: the client offers X25519MLKEM768 and X25519 key shares. */
  export function kexPqFlag(): bigint {
    return 65536n;
  }

  /** Preference bit: the client offers only X25519MLKEM768 and the server accepts only X25519MLKEM768. */
  export function kexPqOnlyFlag(): bigint {
    return 262144n;
  }

  /** Preference bit: X25519 only (the client offers X25519 alone, the server ignores hybrid shares). */
  export function kexClassicFlag(): bigint {
    return 131072n;
  }

  /** Cipher suite part of a combined cipher/key-exchange preference (0 = any). */
  // local
  function prefCipher(pref: bigint): bigint {
    return (pref & 65535n);
  }

  /** True when the preference is restricted to X25519. */
  // local
  function prefClassic(pref: bigint): boolean {
    return al_bool(((pref & 131072n) === 131072n));
  }

  /** True when the preference is restricted to X25519MLKEM768 (and not overridden by the classic bit). */
  // local
  function prefPqOnly(pref: bigint): boolean {
    return (al_bool((!al_truthy(prefClassic(pref)))) && al_bool(((pref & 262144n) === 262144n)));
  }

  /** True when a client with this preference offers an X25519MLKEM768 key share. */
  // local
  function prefOfferPq(pref: bigint): boolean {
    return (
      (!al_truthy(prefClassic(pref)))
        ? al_or(prefPqOnly(pref), () => al_bool(((pref & 65536n) === 65536n)))
        : null
    );
  }

  /** Encode low 16 bits of v big-endian. */
  // local
  function u16be(v: bigint): string {
    return (w.b1((v >> 8n)) + w.b1(v));
  }

  /** Encode low 24 bits of v big-endian. */
  // local
  function u24be(v: bigint): string {
    return (w.b1((v >> 16n)) + w.b1((v >> 8n)) + w.b1(v));
  }

  /** Read big-endian 16-bit integer at offset i. */
  // local
  function rd16(s: string, i: bigint): bigint {
    return (al_wrap((al_at(s, i) << 8n)) | al_at(s, al_wrap((i + 1n))));
  }

  /** Length-prefixed 16-bit TLS vector. */
  // local
  function vec16(s: string): string {
    return (u16be(al_len(s)) + s);
  }

  /** Length-prefixed 24-bit TLS vector. */
  // local
  function vec24(s: string): string {
    return (u24be(al_len(s)) + s);
  }

  /** Length-prefixed TLS extension (2-byte type, 2-byte length, body). */
  // local
  function tlsExt(etype: bigint, body: string): string {
    return (u16be(etype) + vec16(body));
  }

  /**
   * AES-128 single block on the bytes-aes128-ecb-block builtin (AES-NI / AArch64 AESE, constant-time portable
   * fallback under ALIEN_NO_HW_AEAD=1); other key or block lengths are fatal.
   */
  export function aes128EcbBlock(key: string, block: string): string {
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
  export function aes256EcbBlock(key: string, block: string): string {
    if (((!(al_len(key) === 32n)) || (!(al_len(block) === 16n)))) {
      throw new Error("acr_quic_crypto: AES-256-ECB requires 32-byte key and 16-byte block");
    } else {
      return aesct.aes256CtBlock(key, block);
    }
  }

  /** RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes). */
  export function aes128HpMask(hp: string, sample: string): string {
    return al_sub((aes128EcbBlock(hp, sample)), 0n, 5n);
  }

  /** RFC 9001 Section 5.4.3 AES-256-ECB header protection mask (5 bytes). */
  export function aes256HpMask(hp: string, sample: string): string {
    return al_sub((aes256EcbBlock(hp, sample)), 0n, 5n);
  }

  /**
   * Legacy key-length cipher inference used by callers without an explicit suite: 16 B is AES-128-GCM,
   * anything else ChaCha20-Poly1305 (whose helpers reject non-32-byte keys).
   */
  // local
  function cipherForKey(key: string): bigint {
    if ((al_len(key) === 16n)) {
      return cipherAes128Gcm();
    } else {
      return cipherChacha20Poly1305();
    }
  }

  /** Packet protection key length of a suite: 16 bytes for AES-128-GCM, 32 for AES-256-GCM and ChaCha20. */
  export function quicKeyLen(cipher: bigint): bigint {
    if ((cipher === cipherAes128Gcm())) {
      return 16n;
    } else {
      return 32n;
    }
  }

  /**
   * Header protection mask for an explicit suite: AES-128-ECB, AES-256-ECB or the RFC 9001 Section 5.4.4
   * ChaCha20 block; an unknown suite is fatal.
   */
  export function quicHpMaskFor(cipher: bigint, hp: string, sample: string): string {
    if ((cipher === cipherAes128Gcm())) {
      return aes128HpMask(hp, sample);
    } else if ((cipher === cipherAes256Gcm())) {
      return aes256HpMask(hp, sample);
    } else if ((cipher === cipherChacha20Poly1305())) {
      return w.hpMask(hp, sample);
    } else {
      throw new Error("acr_quic_crypto: unsupported header protection suite");
    }
  }

  /**
   * AEAD seal for an explicit suite on the hardware builtins, returning ciphertext || 16-byte tag; bad key or
   * nonce lengths and unknown suites are fatal.
   */
  export function quicAeadSeal(cipher: bigint, key: string, nonce: string, aad: string, pt: string): string {
    if ((cipher === cipherAes128Gcm())) {
      return tls.aes128GcmEncrypt(key, nonce, aad, pt);
    } else if ((cipher === cipherChacha20Poly1305())) {
      return tls.aeadEncrypt(key, nonce, aad, pt);
    } else if (((cipher === cipherAes256Gcm()) && (al_len(key) === 32n) && (al_len(nonce) === 12n))) {
      return bytesAes256GcmSeal(key, nonce, aad, pt);
    } else {
      throw new Error("acr_quic_crypto: unsupported AEAD suite or bad key/nonce length");
    }
  }

  /**
   * AEAD open for an explicit suite: the plaintext, or nil on authentication failure, malformed input or an
   * unknown suite (the full tag is checked before any plaintext is released).
   */
  export function quicAeadOpen(cipher: bigint, key: string, nonce: string, aad: string, ct: string): string | null {
    if ((cipher === cipherAes128Gcm())) {
      return tls.aes128GcmDecrypt(key, nonce, aad, ct);
    } else if ((cipher === cipherChacha20Poly1305())) {
      return tls.aeadDecrypt(key, nonce, aad, ct);
    } else if (((cipher === cipherAes256Gcm()) &&
      (al_len(key) === 32n) &&
      (al_len(nonce) === 12n) &&
      (al_len(ct) >= 16n))) {
      return bytesAes256GcmOpen(key, nonce, aad, ct);
    } else {
      return null;
    }
  }

  /** Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20. */
  export function quicHpMask(hp: string, sample: string): string {
    return quicHpMaskFor(cipherForKey(hp), hp, sample);
  }

  /** Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305. */
  export function quicAeadEncrypt(key: string, nonce: string, aad: string, pt: string): string {
    return quicAeadSeal(cipherForKey(key), key, nonce, aad, pt);
  }

  /** Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305. */
  export function quicAeadDecrypt(key: string, nonce: string, aad: string, ct: string): string | null {
    return quicAeadOpen(cipherForKey(key), key, nonce, aad, ct);
  }

  /**
   * HKDF-Expand-Label(secret, label, "", n) under the hash the secret came from: HKDF-SHA384 for a 48-byte
   * TLS_AES_256_GCM_SHA384 traffic secret, HKDF-SHA256 for any other (RFC 9001 Section 5.1).
   */
  export function quicHkdfLabel(secret: string, label: string, n: bigint): string {
    return tc.hkdfExpandLabelH(((al_len(secret) === 48n) ? 48n : 32n), secret, label, "", n);
  }

  /** True when secret has a 1-RTT traffic secret length this stack derives: 32 (SHA-256 suites) or 48 (SHA-384). */
  export function quicSecretLenOk(secret: string): boolean {
    return (al_bool((al_len(secret) === 32n)) || al_bool((al_len(secret) === 48n)));
  }

  /** TLS 1.3 Transcript-Hash of msgs under the suite's hash (SHA-384 for TLS_AES_256_GCM_SHA384, else SHA-256). */
  export function quicTranscriptHash(cipher: bigint, msgs: string): string {
    return tc.tlsTh(cipher, msgs);
  }

  /** Zero-GC-residue 1-RTT packet protection key set backed by non-moving SecretSlots (zero !ffi needed). */
  export interface QSlotKeys {
    readonly cipher: bigint;
    readonly secSlot: bigint;
    readonly keySlot: bigint;
    readonly iv: string;
    readonly hpSlot: bigint;
  }

  /** RFC 8446 / 9001 HkdfLabel wire encoding for secret-slot-hkdf-expand / -iv12. */
  // local
  function quicSlotHkdfInfo(outLen: bigint, label: string): string {
    const full = ("tls13 " + label);
    return (bytesByte(((outLen >> 8n) & 255n)) + bytesByte((outLen & 255n)) + bytesByte(al_len(full)) + full + bytesByte(0n));
  }

  /** SecretSlot AEAD alg ID matching a QUIC TLS 1.3 cipher suite. */
  // local
  function quicSlotAlg(cipher: bigint): bigint {
    if ((cipher === cipherAes128Gcm())) {
      return 1n;
    } else if ((cipher === cipherAes256Gcm())) {
      return 2n;
    } else {
      return 3n;
    }
  }

  /** Derive 1-RTT QSlotKeys (sec-slot, key-slot, 12-B iv, hp-slot) directly into non-moving SecretSlots. */
  export function quicSlotKeysFromSecret(cipher: bigint, secret: string): QSlotKeys {
    const halg = ((al_len(secret) === 48n) ? 2n : 1n);
    const kl = quicKeyLen(cipher);
    const ss = secretSlotFromBytes(secret);
    const ks = secretSlotHkdfExpand(halg, ss, quicSlotHkdfInfo(kl, "quic key"), kl);
    const iv = secretSlotHkdfIv12(halg, ss, quicSlotHkdfInfo(12n, "quic iv"));
    const hs = secretSlotHkdfExpand(halg, ss, quicSlotHkdfInfo(kl, "quic hp"), kl);
    return makeQslotkeys(cipher, ss, ks, iv, hs);
  }

  /** RFC 9001 Section 6.1 Key Update directly SecretSlot -> SecretSlot; wipes previous sec-slot and key-slot. */
  export function quicSlotKuNextBang(sk: QSlotKeys): QSlotKeys {
    const cipher = qslotkeysCipher(sk);
    const oldSs = qslotkeysSecSlot(sk);
    const oldKs = qslotkeysKeySlot(sk);
    const hl = ((cipher === cipherAes256Gcm()) ? 48n : 32n);
    const halg = ((hl === 48n) ? 2n : 1n);
    const kl = quicKeyLen(cipher);
    const nss = secretSlotHkdfExpand(halg, oldSs, quicSlotHkdfInfo(hl, "quic ku"), hl);
    const nks = secretSlotHkdfExpand(halg, nss, quicSlotHkdfInfo(kl, "quic key"), kl);
    const niv = secretSlotHkdfIv12(halg, nss, quicSlotHkdfInfo(12n, "quic iv"));
    const _w1 = ((oldKs > 0n) ? secretSlotWipeBang(oldKs) : null);
    const _w2 = ((oldSs > 0n) ? secretSlotWipeBang(oldSs) : null);
    return makeQslotkeys(cipher, nss, nks, niv, qslotkeysHpSlot(sk));
  }

  /** Seal a QUIC packet payload reading the AEAD key directly from QSlotKeys (zero GC key copy). */
  export function quicSlotAeadSeal(sk: QSlotKeys, nonce: string, aad: string, pt: string): string {
    return secretSlotAeadSeal(quicSlotAlg(qslotkeysCipher(sk)), qslotkeysKeySlot(sk), nonce, aad, pt);
  }

  /** Open a QUIC packet payload reading the AEAD key directly from QSlotKeys; nil on auth failure. */
  export function quicSlotAeadOpen(sk: QSlotKeys, nonce: string, aad: string, ct: string): string | null {
    return secretSlotAeadOpen(quicSlotAlg(qslotkeysCipher(sk)), qslotkeysKeySlot(sk), nonce, aad, ct);
  }

  /** Compute 5-byte AES-128-ECB QUIC header protection mask directly from QSlotKeys hp-slot. */
  export function quicSlotAes128Hp(sk: QSlotKeys, sample: string): string {
    return al_sub((secretSlotAes128Ecb(qslotkeysHpSlot(sk), sample)), 0n, 5n);
  }

  /** Compute 5-byte AES-256-ECB QUIC header protection mask directly from QSlotKeys hp-slot. */
  export function quicSlotAes256Hp(sk: QSlotKeys, sample: string): string {
    return al_sub((secretSlotAes256Ecb(qslotkeysHpSlot(sk), sample)), 0n, 5n);
  }

  /** Zero-allocation 40-bit QUIC header protection mask fixnum from `pkt[off..off+16)` via AES-128-ECB hp-slot. */
  export function quicSlotAes128HpMask5(sk: QSlotKeys, pkt: string, off: bigint): bigint {
    return secretSlotAes128HpMask5(qslotkeysHpSlot(sk), pkt, off);
  }

  /** Zero-allocation FBIP 5-byte AES-128-ECB QUIC header protection mask into `dst[0..5)`. */
  /** @unique dst: !u8-vec, -> !u8-vec */
  export function quicSlotAes128HpInto(sk: QSlotKeys, dst: Uint8Array, sample: Uint8Array): Uint8Array {
    return secretSlotAes128EcbInto(dst, qslotkeysHpSlot(sk), sample, 5n);
  }

  /** Zero-allocation FBIP 5-byte AES-256-ECB QUIC header protection mask into `dst[0..5)`. */
  /** @unique dst: !u8-vec, -> !u8-vec */
  export function quicSlotAes256HpInto(sk: QSlotKeys, dst: Uint8Array, sample: Uint8Array): Uint8Array {
    return secretSlotAes256EcbInto(dst, qslotkeysHpSlot(sk), sample, 5n);
  }

  /** Deterministically zeroize (store-rel + fence) all SecretSlots in QSlotKeys. */
  export function quicSlotKeysWipeBang(sk: QSlotKeys): boolean {
    const _1 = ((qslotkeysKeySlot(sk) > 0n) ? secretSlotWipeBang(qslotkeysKeySlot(sk)) : null);
    const _2 = ((qslotkeysSecSlot(sk) > 0n) ? secretSlotWipeBang(qslotkeysSecSlot(sk)) : null);
    const _3 = ((qslotkeysHpSlot(sk) > 0n) ? secretSlotWipeBang(qslotkeysHpSlot(sk)) : null);
    return true;
  }

  /**
   * Packet protection suite for keys of key's length negotiated as cipher: a 16-byte key is AES-128-GCM (Initial
   * keys are always AES-128-GCM), a 32-byte key AES-256-GCM when that suite was negotiated, else ChaCha20-Poly1305.
   */
  export function quicSuiteForKey(cipher: bigint, key: string): bigint {
    if ((al_len(key) === 16n)) {
      return cipherAes128Gcm();
    } else if ((cipher === cipherAes256Gcm())) {
      return cipherAes256Gcm();
    } else {
      return cipherChacha20Poly1305();
    }
  }

  /**
   * RFC 9001 Section 5.1 packet protection material (key iv hp) from a traffic secret; a 48-byte SHA-384 secret
   * (TLS_AES_256_GCM_SHA384) uses HKDF-SHA384, any other the SHA-256 HKDF-Expand-Label schedule.
   */
  export function quicPacketKeys(cipher: bigint, secret: string): readonly string[] {
    const n = quicKeyLen(cipher);
    return [
      quicHkdfLabel(secret, "quic key", n),
      quicHkdfLabel(secret, "quic iv", 12n),
      quicHkdfLabel(secret, "quic hp", n)
    ];
  }

  /**
   * RFC 9001 Section 6.1 next-generation traffic secret of the same length and hash as secret (32-byte SHA-256 or
   * 48-byte SHA-384); the header protection key is never updated.
   */
  export function quicKuSecret(secret: string): string {
    return quicHkdfLabel(secret, "quic ku", ((al_len(secret) === 48n) ? 48n : 32n));
  }

  /** Alias of quic-ku-secret: RFC 9001 Section 6.1 next-generation 1-RTT application traffic secret. */
  export function quicNextAppSecret(secret: string): string {
    return quicKuSecret(secret);
  }

  /** RFC 9001 Section 6.6 AEAD confidentiality packet-count limit per key phase (2^23 for AES-GCM, 2^53 cap for ChaCha20). */
  export function quicAeadConfLimit(cipher: bigint): bigint {
    if ((cipher === cipherChacha20Poly1305())) {
      return 9007199254740991n;
    } else {
      return 8388608n;
    }
  }

  /** RFC 9001 Section 6.6 AEAD integrity failed-packet limit per connection (2^52 for AES-GCM, 2^36 for ChaCha20). */
  export function quicAeadIntegLimit(cipher: bigint): bigint {
    if ((cipher === cipherChacha20Poly1305())) {
      return 68719476736n;
    } else {
      return 4503599627370496n;
    }
  }

  /** Unmasked 1-RTT short header ready for AEAD verification under current, previous, or next-generation keys. */
  export interface UnmaskedShort {
    readonly pn: bigint;
    readonly hdr: string;
    readonly ctOff: bigint;
    readonly b0: bigint;
  }

  /** Remove RFC 9001 header protection from a 1-RTT short header once (hp key never rotates across key updates). */
  export function unmaskShortCipher(cipher: bigint, pkt: string, pnoff: bigint, end: bigint, hp: string, largest: bigint): UnmaskedShort | null {
    const klen = quicKeyLen(cipher);
    if (((!((cipher === cipherAes128Gcm()) ||
        (cipher === cipherAes256Gcm()) ||
        (cipher === cipherChacha20Poly1305()))) ||
      (!(al_len(hp) === klen)) ||
      (pnoff < 1n) ||
      (end > al_len(pkt)) ||
      (end < 20n) ||
      (pnoff > al_wrap((end - 20n))) ||
      (!((al_at(pkt, 0n) & 128n) === 0n)))) {
      return null;
    } else {
      const mask = quicHpMaskFor(cipher, hp, al_sub(pkt, al_wrap((pnoff + 4n)), al_wrap((pnoff + 20n))));
      const b0 = (al_at(pkt, 0n) ^ (al_at(mask, 0n) & 31n));
      const pnlen = al_wrap(((b0 & 3n) + 1n));
      const pnraw = w.xorBytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
      const pn = w.pnDecode(largest, w.beInt(pnraw, 0n, al_len(pnraw), 0n), al_wrap((8n * pnlen)));
      const hdr = (w.b1(b0) + al_sub(pkt, 1n, pnoff) + pnraw);
      return makeUnmaskedshort(pn, hdr, al_wrap((pnoff + pnlen)), b0);
    }
  }

  /** Authenticate and decrypt a previously unmasked 1-RTT short header packet with candidate (key, iv). */
  export function openShortUnmasked(cipher: bigint, pkt: string, u: UnmaskedShort, end: bigint, key: string, iv: string): string | null {
    const klen = quicKeyLen(cipher);
    if (((!(al_len(key) === klen)) || (!(al_len(iv) === 12n)))) {
      return null;
    } else {
      return quicAeadOpen(cipher, key, w.pnNonce(iv, unmaskedshortPn(u)), unmaskedshortHdr(u), al_sub(pkt, unmaskedshortCtOff(u), end));
    }
  }

  /** Compute 5-byte QUIC HP mask using hp-slot (AES-128-ECB inside SecretSlot) when hp-slot > 0, else hp bytes. */
  // local
  function hpMaskSlotOrBytes(cipher: bigint, hpSlot: bigint, hp: string, sample: string): string | null {
    if (((cipher === cipherAes128Gcm()) && (hpSlot > 0n) && al_truthy(secretSlotLiveP(hpSlot)))) {
      return al_sub((secretSlotAes128Ecb(hpSlot, sample)), 0n, 5n);
    } else if (((cipher === cipherAes256Gcm()) && (hpSlot > 0n) && al_truthy(secretSlotLiveP(hpSlot)))) {
      return al_sub((secretSlotAes256Ecb(hpSlot, sample)), 0n, 5n);
    } else if ((al_len(hp) === quicKeyLen(cipher))) {
      return quicHpMaskFor(cipher, hp, sample);
    } else {
      return null;
    }
  }

  /** Remove RFC 9001 header protection from a 1-RTT short header using SecretSlot hp-slot (AES-128/256) or hp bytes. */
  export function unmaskShortSlotCipher(cipher: bigint, pkt: string, pnoff: bigint, end: bigint, hpSlot: bigint, hp: string, largest: bigint): UnmaskedShort | null {
    if (((!((cipher === cipherAes128Gcm()) ||
        (cipher === cipherAes256Gcm()) ||
        (cipher === cipherChacha20Poly1305()))) ||
      (pnoff < 1n) ||
      (end > al_len(pkt)) ||
      (end < 20n) ||
      (pnoff > al_wrap((end - 20n))) ||
      (!((al_at(pkt, 0n) & 128n) === 0n)))) {
      return null;
    } else if (((cipher === cipherAes128Gcm()) && (hpSlot > 0n) && al_truthy(secretSlotLiveP(hpSlot)))) {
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
      return makeUnmaskedshort(pn, hdr, al_wrap((pnoff + pnlen)), b0);
    } else {
      const mask = hpMaskSlotOrBytes(cipher, hpSlot, hp, al_sub(pkt, al_wrap((pnoff + 4n)), al_wrap((pnoff + 20n))));
      if ((mask === null)) {
        return null;
      } else {
        const b0 = (al_at(pkt, 0n) ^ (al_at(mask, 0n) & 31n));
        const pnlen = al_wrap(((b0 & 3n) + 1n));
        const pnraw = w.xorBytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
        const pn = w.pnDecode(largest, w.beInt(pnraw, 0n, al_len(pnraw), 0n), al_wrap((8n * pnlen)));
        const hdr = (w.b1(b0) + al_sub(pkt, 1n, pnoff) + pnraw);
        return makeUnmaskedshort(pn, hdr, al_wrap((pnoff + pnlen)), b0);
      }
    }
  }

  /** Authenticate and decrypt a previously unmasked 1-RTT packet reading the AEAD key directly from key-slot. */
  export function openShortSlotUnmasked(cipher: bigint, pkt: string, u: UnmaskedShort, end: bigint, keySlot: bigint, iv: string): string | null {
    if (((keySlot <= 0n) || (!al_truthy(secretSlotLiveP(keySlot))) || (!(al_len(iv) === 12n)))) {
      return null;
    } else {
      return secretSlotAeadOpen(
        quicSlotAlg(cipher),
        keySlot,
        w.pnNonce(iv, unmaskedshortPn(u)),
        unmaskedshortHdr(u),
        al_sub(pkt, unmaskedshortCtOff(u), end)
      );
    }
  }

  /**
   * Build a protected 1-RTT short header packet reading the AEAD key directly from key-slot (and AES-128 HP
   * from hp-slot when > 0), with zero GC-heap AEAD key copy.
   */
  export function protectShortSlotCipher(cipher: bigint, phase: bigint, dcid: string, pn: bigint, largestAcked: bigint, payload: string, keySlot: bigint, iv: string, hpSlot: bigint, hp: string): string {
    const pnlen = w.pnEncodeLen(pn, largestAcked);
    const hdr = (w.b1((64n | (al_wrap(((phase & 1n) << 2n)) | al_wrap((pnlen - 1n))))) + dcid + w.pnBytes(pn, pnlen));
    const pnoff = al_wrap((1n + al_len(dcid)));
    const pl = w.padMin(payload, al_wrap((4n - pnlen)));
    const ct = secretSlotAeadSeal(quicSlotAlg(cipher), keySlot, w.pnNonce(iv, pn), hdr, pl);
    const soff = al_wrap((4n - pnlen));
    const mask = hpMaskSlotOrBytes(cipher, hpSlot, hp, al_sub(ct, soff, al_wrap((soff + 16n))));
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
  function protectRaw(cipher: bigint, hdr: string, pnoff: bigint, pnlen: bigint, pn: bigint, payload: string, key: string, iv: string, hp: string, long: boolean): string {
    const ct = quicAeadSeal(cipher, key, w.pnNonce(iv, pn), hdr, payload);
    const soff = al_wrap((4n - pnlen));
    const mask = quicHpMaskFor(cipher, hp, al_sub(ct, soff, al_wrap((soff + 16n))));
    const b0 = (al_at(hdr, 0n) ^ (al_at(mask, 0n) & (al_truthy(long) ? 15n : 31n)));
    const pnm = w.xorBytes(al_sub(hdr, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
    return (w.b1(b0) + al_sub(hdr, 1n, pnoff) + pnm + ct);
  }

  /**
   * Build a protected 1-RTT short header packet for an explicit suite; phase is the RFC 9001 Section 6
   * Key Phase bit (0 or 1).
   */
  export function protectShortCipher(cipher: bigint, phase: bigint, dcid: string, pn: bigint, largestAcked: bigint, payload: string, key: string, iv: string, hp: string): string {
    const pnlen = w.pnEncodeLen(pn, largestAcked);
    const hdr = (w.b1((64n | (al_wrap(((phase & 1n) << 2n)) | al_wrap((pnlen - 1n))))) + dcid + w.pnBytes(pn, pnlen));
    return protectRaw(cipher, hdr, al_wrap((1n + al_len(dcid))), pnlen, pn, w.padMin(payload, al_wrap((4n - pnlen))), key, iv, hp, null);
  }

  /** Build a protected 1-RTT short header packet (Key Phase 0, suite inferred from the key length). */
  export function protectShortRaw(dcid: string, pn: bigint, largestAcked: bigint, payload: string, key: string, iv: string, hp: string): string {
    return protectShortCipher(cipherForKey(key), 0n, dcid, pn, largestAcked, payload, key, iv, hp);
  }

  /** Build a protected long header packet (ptype 0 Initial, 2 Handshake) for an explicit suite. */
  export function protectLongCipher(cipher: bigint, ptype: bigint, dcid: string, scid: string, token: string, pn: bigint, largestAcked: bigint, payload: string, key: string, iv: string, hp: string): string {
    const pnlen = w.pnEncodeLen(pn, largestAcked);
    const pl = w.padMin(payload, al_wrap((4n - pnlen)));
    const h0 = (w.b1((192n | (al_wrap((ptype << 4n)) | al_wrap((pnlen - 1n))))) + w.be32(1n) + w.b1(al_len(dcid)) + dcid + w.b1(al_len(scid)) + scid + ((ptype === 0n) ? (w.vlq(al_len(token)) + token) : ""));
    const lenv = w.vlq(al_wrap((pnlen + al_wrap((al_len(pl) + 16n)))));
    const hdr = (h0 + lenv + w.pnBytes(pn, pnlen));
    return protectRaw(cipher, hdr, al_wrap((al_len(h0) + al_len(lenv))), pnlen, pn, pl, key, iv, hp, true);
  }

  /** Build a protected long header packet (suite inferred from the key length). */
  export function protectLongRaw(ptype: bigint, dcid: string, scid: string, token: string, pn: bigint, largestAcked: bigint, payload: string, key: string, iv: string, hp: string): string {
    return protectLongCipher(cipherForKey(key), ptype, dcid, scid, token, pn, largestAcked, payload, key, iv, hp);
  }

  /**
   * True when cipher is a supported QUIC suite, key/hp/iv lengths match it, the header form bit of pkt
   * matches long, and pnoff/end bound a sample-sized protected region inside pkt (fail closed otherwise).
   */
  // local
  function unprotectArgsOk(cipher: bigint, pkt: string, pnoff: bigint, end: bigint, long: boolean, key: string, iv: string, hp: string): boolean {
    const klen = quicKeyLen(cipher);
    return (
      (
        al_bool((cipher === cipherAes128Gcm())) ||
        (al_bool((cipher === cipherAes256Gcm())) || al_bool((cipher === cipherChacha20Poly1305())))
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
  function unprotectCore(cipher: bigint, pkt: string, pnoff: bigint, end: bigint, long: boolean, key: string, iv: string, hp: string, largest: bigint, kpOk: boolean): [bigint, [string, bigint]] | null {
    if ((!(al_truthy(unprotectArgsOk(cipher, pkt, pnoff, end, long, key, iv, hp))))) {
      return null;
    } else {
      const mask = quicHpMaskFor(cipher, hp, al_sub(pkt, al_wrap((pnoff + 4n)), al_wrap((pnoff + 20n))));
      const b0 = (al_at(pkt, 0n) ^ (al_at(mask, 0n) & (al_truthy(long) ? 15n : 31n)));
      const pnlen = al_wrap(((b0 & 3n) + 1n));
      const pnraw = w.xorBytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
      const pn = w.pnDecode(largest, w.beInt(pnraw, 0n, al_len(pnraw), 0n), al_wrap((8n * pnlen)));
      if (((!al_truthy(long)) && (!al_truthy(kpOk)) && ((b0 & 4n) === 4n))) {
        return null;
      } else {
        const hdr = (w.b1(b0) + al_sub(pkt, 1n, pnoff) + pnraw);
        const pt = quicAeadOpen(cipher, key, w.pnNonce(iv, pn), hdr, al_sub(pkt, al_wrap((pnoff + pnlen)), end));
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
  function reservedOk(b0: bigint, long: boolean, strict: boolean): boolean {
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
  export function unprotectRawAny(pkt: string, pnoff: bigint, end: bigint, long: boolean, key: string, iv: string, hp: string, largest: bigint): [bigint, [string, bigint]] | null {
    if (((!(al_len(key) === 16n)) && (!(al_len(key) === 32n)))) {
      return null;
    } else {
      return unprotectCore(cipherForKey(key), pkt, pnoff, end, long, key, iv, hp, largest, null);
    }
  }

  /**
   * unprotect-raw-any with the suite chosen by quic-suite-for-key from the negotiated cipher (Initial and Handshake
   * spaces under AES-128-GCM, AES-256-GCM or ChaCha20-Poly1305 keys).
   */
  export function unprotectRawAnyFor(cipher: bigint, pkt: string, pnoff: bigint, end: bigint, long: boolean, key: string, iv: string, hp: string, largest: bigint): [bigint, [string, bigint]] | null {
    if (((!(al_len(key) === 16n)) && (!(al_len(key) === 32n)))) {
      return null;
    } else {
      return unprotectCore(quicSuiteForKey(cipher, key), pkt, pnoff, end, long, key, iv, hp, largest, null);
    }
  }

  /** Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt. */
  export function unprotectRaw(pkt: string, pnoff: bigint, end: bigint, long: boolean, key: string, iv: string, hp: string, largest: bigint): [bigint, [string, bigint]] | null {
    const r = unprotectRawAny(pkt, pnoff, end, long, key, iv, hp, largest);
    if (((r === null) || (!(al_truthy(reservedOk(tail(tail(r)), long, true)))))) {
      return null;
    } else {
      return r;
    }
  }

  /**
   * Explicit-suite unprotect that accepts either Key Phase (bit 0x04 of the returned first byte, RFC 9001
   * Section 6) and rejects non-zero reserved bits; nil on any failure.
   */
  export function unprotectCipher(cipher: bigint, pkt: string, pnoff: bigint, end: bigint, long: boolean, key: string, iv: string, hp: string, largest: bigint): [bigint, [string, bigint]] | null {
    const r = unprotectCore(cipher, pkt, pnoff, end, long, key, iv, hp, largest, true);
    if (((r === null) || (!(al_truthy(reservedOk(tail(tail(r)), long, null)))))) {
      return null;
    } else {
      return r;
    }
  }

  /** Encode a DER length field (short form < 128, 1-byte or 2-byte long form). */
  // local
  function derLen(n: bigint): string {
    if ((n < 128n)) {
      return bytesByte(n);
    } else if ((n < 256n)) {
      return (bytesByte(129n) + bytesByte(n));
    } else {
      return (bytesByte(130n) + u16be(n));
    }
  }

  /** Wrap DER content bytes with tag and DER length. */
  // local
  function derWrap(tag: bigint, body: string): string {
    return (bytesByte(tag) + derLen(al_len(body)) + body);
  }

  /** Wrap DER SEQUENCE (tag 0x30). */
  // local
  function derSeq(body: string): string {
    return derWrap(48n, body);
  }

  /** Wrap DER BIT STRING (tag 0x03) with 0 unused trailing bits. */
  // local
  function derBits(body: string): string {
    return derWrap(3n, (bytesByte(0n) + body));
  }

  /** Build a valid self-signed X.509 v3 Ed25519 DER certificate from (seed, pub) for TLS 1.3 Certificate. */
  export function quicEd25519Cert(seed: string, pub: string): string {
    const edOid = w.hexc("06032b6570");
    const sigAlg = derSeq(edOid);
    const ver = derWrap(160n, derWrap(2n, bytesByte(2n)));
    const ser = derWrap(2n, bytesByte(1n));
    const cnOid = w.hexc("550403");
    const name = derSeq(derWrap(49n, derSeq((derWrap(6n, cnOid) + derWrap(12n, "localhost")))));
    const val = derSeq((derWrap(23n, "240101000000Z") + derWrap(23n, "340101000000Z")));
    const spki = derSeq((sigAlg + derBits(pub)));
    const tbs = derSeq((ver + ser + sigAlg + name + val + name + spki));
    const sig = tls.ed25519Sign(seed, tbs);
    return derSeq((tbs + sigAlg + derBits(sig)));
  }

  /**
   * Self-signed X.509 v3 ML-DSA-level (44, 65, 87) certificate for the FIPS 204 seed xi (CN=localhost, pure
   * ML-DSA signature with x509_pqc) as (cert-der . public-key), or nil for a bad level or seed.
   */
  export function quicMldsaCert(level: bigint, xi: string): [string, string] | null {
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
        const name = derSeq(derWrap(49n, derSeq((derWrap(6n, w.hexc("550403")) + derWrap(12n, "localhost")))));
        const val = derSeq((derWrap(23n, "240101000000Z") + derWrap(23n, "340101000000Z")));
        const tbs = derSeq((derWrap(160n, derWrap(2n, bytesByte(2n))) + derWrap(2n, bytesByte(level)) + alg + name + val + name + spki));
        const __xar_m_3 = pqc.mldsaSignTbs(k, tbs, "");
        if (false) {
          return cons(derSeq((tbs + alg + derBits(sig))), pqc.mldsaprivkeyPk(k));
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
  export function quicMldsaIdBlob(level: bigint, xi: string, cert: string): string {
    return ("mldsa:" + bytesByte(level) + xi + cert);
  }

  /** ML-DSA level (44, 65 or 87) of a server identity seed made by quic-mldsa-id-blob, else 0 (Ed25519). */
  export function quicIdMldsaLevel(seed: string): bigint {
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
  export function quicServerCert(seed: string, pub: string): string {
    if ((quicIdMldsaLevel(seed) > 0n)) {
      return al_sub(seed, 39n, al_len(seed));
    } else {
      return quicEd25519Cert(seed, pub);
    }
  }

  /** SignatureScheme a server identity signs CertificateVerify with: ML-DSA for an ML-DSA blob, else Ed25519. */
  export function quicServerScheme(seed: string, pub: string): bigint {
    if ((quicIdMldsaLevel(seed) > 0n)) {
      return sigMldsaForKey(pub);
    } else {
      return sigEd25519();
    }
  }

  /**
   * Server CertificateVerify message over transcript hash th: Ed25519, or hedged pure ML-DSA (empty context) with
   * the 32-byte rnd; "" when signing fails.
   */
  export function quicServerCv(seed: string, pub: string, th: string, rnd: string): string {
    const msg = w.cvContent(th);
    const scheme = quicServerScheme(seed, pub);
    if ((scheme === sigEd25519())) {
      return tlsBuildCv(tls.ed25519Sign(seed, msg));
    } else {
      const sig = tpq.tlsMldsaSign(tpq.tlsMldsaSchemeKind(scheme), al_sub(seed, 7n, 39n), msg, rnd);
      if ((sig === null)) {
        return "";
      } else {
        return tlsBuildCvScheme(scheme, sig);
      }
    }
  }

  /**
   * Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert).
   * peer-pub is the selected key share: a 32-byte X25519 key or a 1216-byte X25519MLKEM768 share.
   */
  export interface TlsChParsed {
    readonly sessionId: string;
    readonly cipher: bigint;
    readonly peerPub: string;
    readonly alpn: string;
    readonly tp: string;
    readonly err: bigint;
  }

  /** Assemble a TLS 1.3 ClientHello from key_share entries ks and the supported_groups list groups. */
  // local
  function buildCh(random: string, ks: string, groups: string, alpn: string, tp: string, cipherPref: bigint): string {
    const cp = prefCipher(cipherPref);
    const suites = ((cp === cipherAes128Gcm()) ? u16be(cipherAes128Gcm()) : ((cp === cipherAes256Gcm()) ? u16be(cipherAes256Gcm()) : ((cp === cipherChacha20Poly1305()) ? u16be(cipherChacha20Poly1305()) : (u16be(cipherAes128Gcm()) + u16be(cipherAes256Gcm()) + u16be(cipherChacha20Poly1305())))));
    const eVer = tlsExt(43n, (bytesByte(2n) + u16be(772n)));
    const eGrp = tlsExt(10n, vec16(groups));
    const eSig = tlsExt(13n, vec16((u16be(2055n) + u16be(2308n) + u16be(2309n) + u16be(2310n))));
    const eKs = tlsExt(51n, vec16(ks));
    const eAlpn = tlsExt(16n, vec16(w.alpnBytes(alpn)));
    const eTp = tlsExt(57n, tp);
    const body = (u16be(771n) + random + bytesByte(0n) + vec16(suites) + bytesByte(1n) + bytesByte(0n) + vec16((eVer + eGrp + eSig + eKs + eAlpn + eTp)));
    return w.hsWrap(1n, body);
  }

  /**
   * Build a standard RFC 8446 TLS 1.3 ClientHello with one X25519 key share, ALPN and quic_transport_parameters,
   * offering Ed25519 and ML-DSA-44/65/87 signatures. cipher-pref 0 offers AES-128-GCM, AES-256-GCM (SHA-384) and
   * ChaCha20-Poly1305; 0x1301, 0x1302 or 0x1303 offers only that suite.
   */
  export function tlsBuildCh(random: string, pub: string, alpn: string, tp: string, cipherPref: bigint): string {
    return buildCh(random, (u16be(29n) + vec16(pub)), u16be(29n), alpn, tp, cipherPref);
  }

  /**
   * Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list: the pinned suite of
   * a non-zero pref, else AES-128-GCM, then AES-256-GCM (SHA-384), then ChaCha20-Poly1305.
   */
  // local
  function pickCipher(s: string, p: bigint, end: bigint, pref: bigint, hasAes: boolean, hasCc: boolean, has256: boolean): bigint {
    if ((p >= end)) {
      if ((pref === cipherAes128Gcm())) {
        if (al_truthy(hasAes)) {
          return cipherAes128Gcm();
        } else {
          return 0n;
        }
      } else if ((pref === cipherAes256Gcm())) {
        if (al_truthy(has256)) {
          return cipherAes256Gcm();
        } else {
          return 0n;
        }
      } else if ((pref === cipherChacha20Poly1305())) {
        if (al_truthy(hasCc)) {
          return cipherChacha20Poly1305();
        } else {
          return 0n;
        }
      } else if (al_truthy(hasAes)) {
        return cipherAes128Gcm();
      } else if (al_truthy(has256)) {
        return cipherAes256Gcm();
      } else if (al_truthy(hasCc)) {
        return cipherChacha20Poly1305();
      } else {
        return 0n;
      }
    } else {
      const cs = rd16(s, p);
      return pickCipher(s, al_wrap((p + 2n)), end, pref, (al_truthy(hasAes) ? hasAes : al_bool((cs === cipherAes128Gcm()))), (al_truthy(hasCc) ? hasCc : al_bool((cs === cipherChacha20Poly1305()))), (al_truthy(has256) ? has256 : al_bool((cs === cipherAes256Gcm()))));
    }
  }

  /** Check whether a 2-byte big-endian list in s[p..end) contains want. */
  // local
  function hasU16(s: string, p: bigint, end: bigint, want: bigint): boolean {
    if ((al_wrap((p + 2n)) > end)) {
      return null;
    } else if ((rd16(s, p) === want)) {
      return true;
    } else {
      return hasU16(s, al_wrap((p + 2n)), end, want);
    }
  }

  /**
   * Scan client key_share entries for the X25519 (32 B) and X25519MLKEM768 (1216 B) shares as (x25519 hybrid ok);
   * ok is "0" for truncation, a wrongly sized share of either group or a repeated group (RFC 8446 Section 4.2.8).
   */
  // local
  function findShares(s: string, p: bigint, end: bigint, x: string, h: string): readonly string[] {
    if ((p === end)) {
      return [x, h, "1"];
    } else if ((al_wrap((p + 4n)) > end)) {
      return ["", "", "0"];
    } else {
      const grp = rd16(s, p);
      const kl = rd16(s, al_wrap((p + 2n)));
      const nxt = al_wrap((al_wrap((p + 4n)) + kl));
      if ((nxt > end)) {
        return ["", "", "0"];
      } else if ((grp === 29n)) {
        if (((!(kl === 32n)) || (al_len(x) > 0n))) {
          return ["", "", "0"];
        } else {
          return findShares(s, nxt, end, al_sub(s, al_wrap((p + 4n)), nxt), h);
        }
      } else if ((grp === 4588n)) {
        if (((!(kl === 1216n)) || (al_len(h) > 0n))) {
          return ["", "", "0"];
        } else {
          return findShares(s, nxt, end, x, al_sub(s, al_wrap((p + 4n)), nxt));
        }
      } else {
        return findShares(s, nxt, end, x, h);
      }
    }
  }

  /** True when a signature_algorithms list in s[p..end) offers Ed25519 or any ML-DSA scheme this stack signs with. */
  // local
  function sigAny(s: string, p: bigint, end: bigint): boolean {
    return al_or(
      hasU16(s, p, end, sigEd25519()),
      () => al_or(
        hasU16(s, p, end, 2308n),
        () => al_or(hasU16(s, p, end, 2309n), () => hasU16(s, p, end, 2310n))
      )
    );
  }

  /** Scan result for a ClientHello rejected with marker m (E decode, I duplicate, S sig_alg, P key share). */
  // local
  function chErr(m: string): readonly string[] {
    return [m, "", "", "", "0", "", "0"];
  }

  /**
   * Walk ClientHello extensions extracting supported_versions, key shares, supported_groups, ALPN, sig_algs and
   * QUIC TP as (v13 x25519 alpn tp got-tp hybrid hybrid-listed). Rejects duplicate extension types (RFC 8446
   * Section 4.2), > 64 extensions (DoS cap), malformed key_share or supported_groups and a sig_alg list with
   * neither Ed25519 nor ML-DSA (the server checks its own scheme with tls-ch-sig-offered).
   */
  // local
  function scanChExts(s: string, p: bigint, end: bigint, wantAlpn: string, seen: ReadonlyMap<bigint, boolean>, cnt: bigint, v13: boolean, pub: string, alpn: string, tp: string, gotTp: boolean, hyb: string, ghyb: boolean): readonly string[] {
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
      return chErr("E");
    } else {
      const et = rd16(s, p);
      const el = rd16(s, al_wrap((p + 2n)));
      const b0 = al_wrap((p + 4n));
      const nxt = al_wrap((b0 + el));
      const sn = mapPut(seen, et, true);
      const c1 = al_wrap((cnt + 1n));
      if ((nxt > end)) {
        return chErr("E");
      } else if (seen.has(et)) {
        return chErr("I");
      } else if ((et === 43n)) {
        const ok = (
          (el >= 3n)
            ? ((al_wrap((1n + al_at(s, b0))) === el) ? hasU16(s, al_wrap((b0 + 1n)), nxt, 772n) : null)
            : null
        );
        return scanChExts(s, nxt, end, wantAlpn, sn, c1, (al_truthy(v13) ? v13 : ok), pub, alpn, tp, gotTp, hyb, ghyb);
      } else if ((et === 13n)) {
        if (((el < 4n) || (!((el & 1n) === 0n)) || (!(al_wrap((2n + rd16(s, b0))) === el)))) {
          return chErr("E");
        } else if ((!(al_truthy(sigAny(s, al_wrap((b0 + 2n)), nxt))))) {
          return chErr("S");
        } else {
          return scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, alpn, tp, gotTp, hyb, ghyb);
        }
      } else if ((et === 10n)) {
        if (((el < 4n) || (!((el & 1n) === 0n)) || (!(al_wrap((2n + rd16(s, b0))) === el)))) {
          return chErr("E");
        } else {
          return scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, alpn, tp, gotTp, hyb, hasU16(s, al_wrap((b0 + 2n)), nxt, 4588n));
        }
      } else if ((et === 51n)) {
        const k = (
          ((el >= 2n) && (al_wrap((2n + rd16(s, b0))) === el))
            ? findShares(s, al_wrap((b0 + 2n)), nxt, "", "")
            : ["", "", "0"]
        );
        if ((!(al_equal(nth(2n, k), "1")))) {
          return chErr("P");
        } else {
          return scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, nth(0n, k), alpn, tp, gotTp, nth(1n, k), ghyb);
        }
      } else if ((et === 16n)) {
        const a = (
          ((el >= 2n) && (al_wrap((2n + rd16(s, b0))) === el))
            ? findAlpn(s, al_wrap((b0 + 2n)), nxt, wantAlpn)
            : ""
        );
        return scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, ((al_len(a) > 0n) ? a : alpn), tp, gotTp, hyb, ghyb);
      } else if ((et === 57n)) {
        return scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, alpn, al_sub(s, b0, nxt), true, hyb, ghyb);
      } else {
        return scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, alpn, tp, gotTp, hyb, ghyb);
      }
    }
  }

  /** Scan ALPN protocol_name_list for want-alpn, returning want-alpn on match or "". */
  // local
  function findAlpn(s: string, p: bigint, end: bigint, want: string): string {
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
        return findAlpn(s, nxt, end, want);
      }
    }
  }

  /**
   * Choose the key share from a scanned ClientHello under the server preference: X25519MLKEM768 when offered
   * (and listed in supported_groups) unless the preference is classic-only, else X25519; "" when none fits.
   */
  // local
  function selectShare(xpub: string, hyb: string, pref: bigint): string {
    if (((al_len(hyb) === 1216n) && (!al_truthy(prefClassic(pref))))) {
      return hyb;
    } else if (al_truthy(prefPqOnly(pref))) {
      return "";
    } else {
      return xpub;
    }
  }

  /** Map a ClientHello extension scan to the parsed result, checking versions, cipher, key share, ALPN and TP. */
  // local
  function chFromScan(ex: readonly string[], sid: string, cipher: bigint, wantAlpn: string, pref: bigint): TlsChParsed {
    const v13 = nth(0n, ex);
    const hyb = nth(5n, ex);
    const share = selectShare(nth(1n, ex), hyb, pref);
    const alpn = nth(2n, ex);
    if (al_equal(v13, "E")) {
      return makeTlschparsed("", 0n, "", "", "", 306n);
    } else if (al_equal(v13, "I")) {
      return makeTlschparsed("", 0n, "", "", "", 303n);
    } else if (al_equal(v13, "P")) {
      return makeTlschparsed("", 0n, "", "", "", 303n);
    } else if (al_equal(v13, "S")) {
      return makeTlschparsed("", 0n, "", "", "", 296n);
    } else if ((!(al_equal(v13, "1")))) {
      return makeTlschparsed("", 0n, "", "", "", 326n);
    } else if (((al_len(hyb) > 0n) && (!(al_equal(nth(6n, ex), "1"))))) {
      return makeTlschparsed("", 0n, "", "", "", 303n);
    } else if ((cipher === 0n)) {
      return makeTlschparsed("", 0n, "", "", "", 296n);
    } else if ((al_len(share) === 0n)) {
      return makeTlschparsed("", 0n, "", "", "", 296n);
    } else if ((!(al_equal(alpn, wantAlpn)))) {
      return makeTlschparsed("", 0n, "", "", "", 376n);
    } else if ((!(al_equal(nth(4n, ex), "1")))) {
      return makeTlschparsed("", 0n, "", "", "", 365n);
    } else {
      return makeTlschparsed(sid, cipher, share, alpn, nth(3n, ex), 0n);
    }
  }

  /**
   * Parse a standard RFC 8446 TLS 1.3 ClientHello body; err != 0 carries the RFC 9001 CRYPTO_ERROR code.
   * cipher-pref may carry the kex-* preference bits selecting which offered key share the server accepts.
   */
  export function tlsParseCh(body: string, wantAlpn: string, cipherPref: bigint): TlsChParsed {
    const n = al_len(body);
    if (((n < 39n) || (!(rd16(body, 0n) === 771n)))) {
      return makeTlschparsed("", 0n, "", "", "", 306n);
    } else {
      const sidl = al_at(body, 34n);
      const p1 = al_wrap((35n + sidl));
      if (((sidl > 32n) || (al_wrap((p1 + 2n)) > n))) {
        return makeTlschparsed("", 0n, "", "", "", 306n);
      } else {
        const sid = al_sub(body, 35n, p1);
        const csl = rd16(body, p1);
        const p2 = al_wrap((al_wrap((p1 + 2n)) + csl));
        if (((csl < 2n) || (!((csl & 1n) === 0n)) || (al_wrap((p2 + 1n)) > n))) {
          return makeTlschparsed("", 0n, "", "", "", 306n);
        } else {
          const cipher = pickCipher(body, al_wrap((p1 + 2n)), p2, prefCipher(cipherPref), null, null, null);
          const cml = al_at(body, p2);
          const p3 = al_wrap((al_wrap((p2 + 1n)) + cml));
          if (((!(cml === 1n)) || (al_wrap((p3 + 2n)) > n) || (!(al_at(body, al_wrap((p2 + 1n))) === 0n)))) {
            return makeTlschparsed("", 0n, "", "", "", 306n);
          } else {
            const extl = rd16(body, p3);
            const e0 = al_wrap((p3 + 2n));
            if ((!(al_wrap((e0 + extl)) === n))) {
              return makeTlschparsed("", 0n, "", "", "", 306n);
            } else {
              return chFromScan(scanChExts(body, e0, n, wantAlpn, new Map(), 0n, null, "", "", "", null, "", null), sid, cipher, wantAlpn, cipherPref);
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
  export function tlsBuildSh(random: string, sessionId: string, cipher: bigint, pub: string): string {
    const eVer = tlsExt(43n, u16be(772n));
    const eKs = tlsExt(51n, (u16be(((al_len(pub) === 1120n) ? 4588n : 29n)) + vec16(pub)));
    const body = (u16be(771n) + random + bytesByte(al_len(sessionId)) + sessionId + u16be(cipher) + bytesByte(0n) + vec16((eVer + eKs)));
    return w.hsWrap(2n, body);
  }

  /** True when a ServerHello key_share body of el bytes at b0 is a group the client offered with its exact size. */
  // local
  function shShareOk(s: string, b0: bigint, el: bigint, pref: bigint): boolean {
    const grp = rd16(s, b0);
    const kl = rd16(s, al_wrap((b0 + 2n)));
    if (((el === 36n) && (grp === 29n) && (kl === 32n))) {
      return al_bool((!al_truthy(prefPqOnly(pref))));
    } else if (((el === 1124n) && (grp === 4588n) && (kl === 1120n))) {
      return prefOfferPq(pref);
    } else {
      return null;
    }
  }

  /**
   * Walk ServerHello extensions extracting supported_versions (0x0304) and the key share; rejects duplicates,
   * > 64 extensions and a group the client did not offer.
   */
  // local
  function scanShExts(s: string, p: bigint, end: bigint, seen: ReadonlyMap<bigint, boolean>, cnt: bigint, v13: boolean, pub: string, pref: bigint): string | null {
    if ((p >= end)) {
      if ((al_truthy(v13) && (al_len(pub) > 0n))) {
        return pub;
      } else {
        return null;
      }
    } else if (((al_wrap((p + 4n)) > end) || (cnt >= 64n))) {
      return null;
    } else {
      const et = rd16(s, p);
      const el = rd16(s, al_wrap((p + 2n)));
      const b0 = al_wrap((p + 4n));
      const nxt = al_wrap((b0 + el));
      if (((nxt > end) || seen.has(et))) {
        return null;
      } else if ((et === 43n)) {
        if (((el === 2n) && (rd16(s, b0) === 772n))) {
          return scanShExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), true, pub, pref);
        } else {
          return null;
        }
      } else if ((et === 51n)) {
        if (((el >= 4n) && al_truthy(shShareOk(s, b0, el, pref)))) {
          return scanShExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, al_sub(s, al_wrap((b0 + 4n)), nxt), pref);
        } else {
          return null;
        }
      } else {
        return scanShExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, pub, pref);
      }
    }
  }

  /** RFC 8446 Section 4.1.3 HelloRetryRequest sentinel random (SHA-256("HelloRetryRequest")). */
  // local
  function hrrRandom(): string {
    return w.hexc("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c");
  }

  /**
   * Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-share), or nil; the share is a 32-byte
   * X25519 key or (only when cipher-pref offered it) a 1120-byte X25519MLKEM768 share.
   * Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
   */
  export function tlsParseSh(body: string, cipherPref: bigint): [bigint, string] | null {
    const n = al_len(body);
    const cp = prefCipher(cipherPref);
    if (((n < 40n) || (!(rd16(body, 0n) === 771n)) || al_equal(al_sub(body, 2n, 34n), hrrRandom()))) {
      return null;
    } else {
      const sidl = al_at(body, 34n);
      const p1 = al_wrap((35n + sidl));
      if (((!(sidl === 0n)) || (al_wrap((p1 + 5n)) > n))) {
        return null;
      } else {
        const cs = rd16(body, p1);
        const comp = al_at(body, al_wrap((p1 + 2n)));
        const extl = rd16(body, al_wrap((p1 + 3n)));
        const e0 = al_wrap((p1 + 5n));
        const csOk = (
          (
            al_bool((cs === cipherAes128Gcm())) ||
            (al_bool((cs === cipherAes256Gcm())) || al_bool((cs === cipherChacha20Poly1305())))
          ) &&
          (al_bool((cp === 0n)) || al_bool((cs === cp)))
        );
        if (((!al_truthy(csOk)) || (!(comp === 0n)) || (!(al_wrap((e0 + extl)) === n)))) {
          return null;
        } else {
          const pub = scanShExts(body, e0, n, new Map(), 0n, null, "", cipherPref);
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
  export function tlsBuildEe(alpn: string, tp: string): string {
    const exts = (tlsExt(16n, vec16(w.alpnBytes(alpn))) + tlsExt(57n, tp));
    return w.hsWrap(8n, vec16(exts));
  }

  /** Walk EncryptedExtensions extracting ALPN and quic_transport_parameters; rejects duplicates and > 64 extensions. */
  // local
  function scanEeExts(s: string, p: bigint, end: bigint, seen: ReadonlyMap<bigint, boolean>, cnt: bigint, alpn: string, tp: string, gotTp: boolean): [string, string] | null {
    if ((p >= end)) {
      if (al_truthy(gotTp)) {
        return cons(alpn, tp);
      } else {
        return null;
      }
    } else if (((al_wrap((p + 4n)) > end) || (cnt >= 64n))) {
      return null;
    } else {
      const et = rd16(s, p);
      const el = rd16(s, al_wrap((p + 2n)));
      const b0 = al_wrap((p + 4n));
      const nxt = al_wrap((b0 + el));
      if (((nxt > end) || seen.has(et))) {
        return null;
      } else if ((et === 16n)) {
        if (((el < 4n) || (!(al_wrap((2n + rd16(s, b0))) === el)))) {
          return null;
        } else {
          const al = al_at(s, al_wrap((b0 + 2n)));
          if ((!(al_wrap((al_wrap((b0 + 3n)) + al)) === nxt))) {
            return null;
          } else {
            return scanEeExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), al_sub(s, al_wrap((b0 + 3n)), nxt), tp, gotTp);
          }
        }
      } else if ((et === 57n)) {
        return scanEeExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), alpn, al_sub(s, b0, nxt), true);
      } else {
        return scanEeExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), alpn, tp, gotTp);
      }
    }
  }

  /** Parse a standard RFC 8446 EncryptedExtensions body as (alpn . tp), or nil. */
  export function tlsParseEe(body: string): [string, string] | null {
    const n = al_len(body);
    if ((n < 2n)) {
      return null;
    } else {
      const extl = rd16(body, 0n);
      if ((!(al_wrap((2n + extl)) === n))) {
        return null;
      } else {
        return scanEeExts(body, 2n, n, new Map(), 0n, "", "", null);
      }
    }
  }

  /** Build a standard RFC 8446 Certificate message containing one X.509 DER certificate. */
  export function tlsBuildCert(certDer: string): string {
    const entry = (vec24(certDer) + u16be(0n));
    return w.hsWrap(11n, (bytesByte(0n) + vec24(entry)));
  }

  /** Walk remaining RFC 8446 CertificateEntry items in body[p..end), verifying exact framing with no truncation. */
  // local
  function walkCertEntries(body: string, p: bigint, end: bigint): boolean {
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
        const extl = rd16(body, c1);
        const nxt = al_wrap((al_wrap((c1 + 2n)) + extl));
        if ((nxt > end)) {
          return null;
        } else {
          return walkCertEntries(body, nxt, end);
        }
      }
    }
  }

  /** Parse a standard RFC 8446 Certificate body and return the leaf certificate's Ed25519 public key, or nil. */
  export function tlsParseCert(body: string): string | null {
    const leaf = certLeaf(body);
    if ((leaf === null)) {
      return null;
    } else {
      return tls.acrTlsCertPubkey(leaf);
    }
  }

  /** Leaf certificate DER of a strictly framed RFC 8446 Certificate body, or nil. */
  // local
  function certLeaf(body: string): string | null {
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
            const extl = rd16(body, c1);
            const nxt = al_wrap((al_wrap((c1 + 2n)) + extl));
            if (((nxt > n) || (!(al_truthy(walkCertEntries(body, nxt, n)))))) {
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
  export function tlsParseCertKey(body: string): [string, string] | null {
    const leaf = certLeaf(body);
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
  export function tlsBuildCv(sig: string): string {
    return tlsBuildCvScheme(sigEd25519(), sig);
  }

  /** Build a standard RFC 8446 CertificateVerify carrying sig under SignatureScheme scheme. */
  export function tlsBuildCvScheme(scheme: bigint, sig: string): string {
    return w.hsWrap(15n, (u16be(scheme) + vec16(sig)));
  }

  /** RFC 8032 Ed25519 SignatureScheme (0x0807). */
  export function sigEd25519(): bigint {
    return 2055n;
  }

  /** ML-DSA SignatureScheme (0x0904 / 0x0905 / 0x0906) for a FIPS 204 public key of 1312 / 1952 / 2592 bytes, else 0. */
  export function sigMldsaForKey(pk: string): bigint {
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
  export function quicCvVerify(pk: string, scheme: bigint, sig: string, th: string): boolean {
    const msg = w.cvContent(th);
    if (((scheme === sigEd25519()) && (al_len(pk) === 32n) && (al_len(sig) === 64n))) {
      return tls.ed25519Verify(pk, msg, sig);
    } else if (((scheme > 0n) && (scheme === sigMldsaForKey(pk)))) {
      return tpq.tlsMldsaVerify(tpq.tlsMldsaSchemeKind(scheme), pk, msg, sig);
    } else {
      return null;
    }
  }

  /** True when a ClientHello body that tls-parse-ch accepted lists scheme in signature_algorithms. */
  export function tlsChSigOffered(body: string, scheme: bigint): boolean {
    const p1 = al_wrap((35n + al_at(body, 34n)));
    const p2 = al_wrap((al_wrap((p1 + 2n)) + rd16(body, p1)));
    const p3 = al_wrap((al_wrap((p2 + 1n)) + al_at(body, p2)));
    return chSigScan(body, al_wrap((p3 + 2n)), al_len(body), scheme);
  }

  /** Walk ClientHello extensions in s[p..end) for signature_algorithms (13) and check it lists scheme. */
  // local
  function chSigScan(s: string, p: bigint, end: bigint, scheme: bigint): boolean {
    if ((al_wrap((p + 4n)) > end)) {
      return null;
    } else {
      const nxt = al_wrap((al_wrap((p + 4n)) + rd16(s, al_wrap((p + 2n)))));
      if ((nxt > end)) {
        return null;
      } else if (((rd16(s, p) === 13n) && (al_wrap((nxt - p)) >= 6n))) {
        return hasU16(s, al_wrap((p + 6n)), nxt, scheme);
      } else {
        return chSigScan(s, nxt, end, scheme);
      }
    }
  }

  /** Parse a standard RFC 8446 CertificateVerify body as (sig-scheme . sig-bytes), or nil. */
  export function tlsParseCv(body: string): [bigint, string] | null {
    const n = al_len(body);
    if ((n < 4n)) {
      return null;
    } else {
      const alg = rd16(body, 0n);
      const sl = rd16(body, 2n);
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
  function kexDerive(priv: string, label: string, n: bigint): string {
    return tls.hkdfExpandLabel(priv, label, "", n);
  }

  /**
   * True when a 64-byte hybrid secret ss_mlkem768 || ss_x25519 has a non-zero X25519 half (checked in
   * constant time; crypto already rejects low-order points, this guards the combined value too).
   */
  // local
  function hybridSsOk(ss: string): boolean {
    return (
      al_bool((al_len(ss) === 64n)) &&
      (
        al_bool((!(al_truthy(w.ctEq(al_sub(ss, 32n, 64n), w.zeros(32n)))))) &&
        al_bool((!(al_truthy(w.ctEq(al_sub(ss, 0n, 32n), w.zeros(32n))))))
      )
    );
  }

  /** Client X25519MLKEM768 key share ek_mlkem768 (1184 B) || X25519 public key (32 B) for priv, or "". */
  export function quicHybridClientShare(priv: string): string {
    const __xar_m = kem.x25519Mlkem768ClientShare(
    kexDerive(priv, "quic mlkem seed", 64n),
    kexDerive(priv, "quic hybrid x25519", 32n)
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
  export function quicSrvKex(priv: string, peer: string): [string, string] {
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
    kexDerive(priv, "quic mlkem m", 32n),
    kexDerive(priv, "quic hybrid x25519", 32n)
  );
      if (false) {
        if (al_truthy(hybridSsOk(kem.kemencSs(enc)))) {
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
  export function quicCliKex(priv: string, peer: string): string {
    if ((al_len(peer) === 32n)) {
      const ss = tls.x25519Scalarmult(priv, peer);
      if (al_truthy(w.ctEq(ss, w.zeros(32n)))) {
        return "";
      } else {
        return ss;
      }
    } else if ((al_len(peer) === 1120n)) {
      const __xar_m = kem.x25519Mlkem768ClientDecaps(
    kexDerive(priv, "quic mlkem seed", 64n),
    kexDerive(priv, "quic hybrid x25519", 32n),
    peer
  );
      if (false) {
        if (al_truthy(hybridSsOk(ss))) {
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
  export function quicBuildCh(random: string, priv: string, alpn: string, tp: string, cipherPref: bigint): string {
    const xks = (u16be(29n) + vec16(tls.x25519Base(priv)));
    const hyb = (al_truthy(prefOfferPq(cipherPref)) ? quicHybridClientShare(priv) : "");
    const hks = ((al_len(hyb) === 1216n) ? (u16be(4588n) + vec16(hyb)) : "");
    if ((al_len(hks) === 0n)) {
      return buildCh(random, xks, u16be(29n), alpn, tp, cipherPref);
    } else if (al_truthy(prefPqOnly(cipherPref))) {
      return buildCh(random, hks, u16be(4588n), alpn, tp, cipherPref);
    } else {
      return buildCh(random, (hks + xks), (u16be(4588n) + u16be(29n)), alpn, tp, cipherPref);
    }
  }

}

