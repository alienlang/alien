// [Alien pure view (ts) | 178 fns, 3 structs | 74 effectful]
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
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as acr_net from "./acr_net";

import * as acr_tls_crypto from "./acr_tls_crypto";

import * as crypto_field25519 from "./crypto_field25519";

import * as crypto_scalar25519 from "./crypto_scalar25519";

import * as acr_tls_asn1 from "./acr_tls_asn1";

import * as acr_tls_msg from "./acr_tls_msg";

import * as acr_tls_psk from "./acr_tls_psk";

import * as acr_tls_pqc from "./acr_tls_pqc";

export namespace acr_tls {
  // export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-ecb-block, aes128-gcm-encrypt, aes128-gcm-decrypt, aes128-gcm-slot-seal, aes128-gcm-slot-open, aes256-gcm-slot-seal, aes256-gcm-slot-open, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-connect-insecure, acr-tls-handoff, acr-tls-handoff-duplex, acr-tls-read-duplex, acr-tls-read-ahead, acr-tls-record-limit, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-write-deadline, acr-tls-write-and-close-notify, acr-tls-close, acr-tls-close-notify, acr-tls-scrub, acr-tls-close-scrub, acr-tls-session-secrets, acr-tls-dir-slots, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-tls-resumed, acr-tls-take-ticket, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

  /** Match a host against SAN identities, falling back to CN only when SAN is absent. */
  export function acrTlsHostnameMatch(host: string, sanNames: readonly string[], commonName: string, sanPresent: boolean): boolean {
    return x509HostnameMatch(host, sanNames, commonName, sanPresent);
  }

  /** Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body. */
  export function acrTlsParsePem(pem: string): readonly string[] {
    return pemParseCerts(pem);
  }

  /** Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths. */
  /** @caps (!fs-ro !try) */
  export function acrTlsLoadSystemCa(): string {
    return pemLoadSystemCa();
  }

  /**
   * 32 fresh bytes straight from the OS CSPRNG (getrandom / arc4random_buf / BCryptGenRandom via the runtime PAL),
   * with no userspace pool to duplicate across fork; sys-random-bytes raises instead of returning short output.
   */
  // local
  /** @caps !fs-ro */
  function random32(): string {
    const r = sysRandomBytes(32n);
    if ((al_len(r) === 32n)) {
      return r;
    } else {
      throw new Error("acr_tls: OS CSPRNG returned short output");
    }
  }

  /**
   * Independent handshake secrets expanded with HKDF from one seed (a fresh OS CSPRNG random32 unless eseed is a
   * 32-byte single-use acr_tls_vault seed): key share, hello random, and 64-byte ML-KEM seed only when hybrid is used.
   */
  // local
  /** @caps !fs-ro */
  function tlsRandSet(eseed: string, needKem: boolean): [string, string, string] {
    const seed = ((al_len(eseed) === 32n) ? eseed : random32());
    return [
      hkdfExpandLabelImpl(seed, "alien key share", "", 32n),
      hkdfExpandLabelImpl(seed, "alien hello random", "", 32n),
      (al_truthy(needKem) ? hkdfExpandLabelImpl(seed, "alien mlkem seed", "", 64n) : "")
    ];
  }

  /** Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys. */
  export function x25519Scalarmult(k: string, u: string): string {
    if (((!(al_len(k) === 32n)) || (!(al_len(u) === 32n)))) {
      throw new Error("X25519 requires 32-byte inputs");
    } else {
      return x25519Raw(k, u);
    }
  }

  /**
   * X25519 base-point multiplication (u = 9) through the birationally equivalent Ed25519 base point: the flat-limb
   * fixed-base comb gives [k]B and u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y), byte-identical to the ladder on u = 9.
   */
  export function x25519Base(k: string): string {
    if ((!(al_len(k) === 32n))) {
      throw new Error("X25519 requires 32-byte inputs");
    } else {
      return x25519BaseRaw(k);
    }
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

  /** Produce one 64-byte ChaCha20 block (`bytes-chacha20-block` SIMD fast path); reject invalid inputs before dispatch. */
  export function chacha20Block(key: string, counter: bigint, nonce: string): string {
    if (al_truthy(chacha20InputsOk(key, counter, nonce, 64n))) {
      return bytesChacha20Block(key, counter, nonce);
    } else {
      throw new Error("Invalid ChaCha20 key, nonce or counter");
    }
  }

  /** Encrypt/decrypt a stream without ever reusing block counter zero on overflow (`bytes-chacha20-xor` SIMD fast path). */
  export function chacha20Encrypt(key: string, counter: bigint, nonce: string, plaintext: string): string {
    if (al_truthy(chacha20InputsOk(key, counter, nonce, al_len(plaintext)))) {
      return bytesChacha20Xor(key, counter, nonce, plaintext);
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
      return poly1305Loop(key, seg[0], 0n, seg[1], tail(segs), padded, r0, r1, r2, r3, r4, h0, h1, h2, h3, h4);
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

  /** AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag (HW AVX2 + native Poly1305). */
  export function aeadEncrypt(key: string, nonce: string, aad: string, plaintext: string): string {
    if ((!(al_truthy(chacha20InputsOk(key, 1n, nonce, al_len(plaintext)))))) {
      throw new Error("ChaCha20-Poly1305 requires a 32-byte key and a 12-byte nonce");
    } else {
      return bytesChacha20Poly1305Seal(key, nonce, aad, plaintext);
    }
  }

  /** AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on malformed input or tag mismatch. */
  export function aeadDecrypt(key: string, nonce: string, aad: string, ciphertextTag: string): string | null {
    const total = al_len(ciphertextTag);
    if (((total < 16n) || (!(al_truthy(chacha20InputsOk(key, 1n, nonce, al_wrap((total - 16n)))))))) {
      return null;
    } else {
      return bytesChacha20Poly1305Open(key, nonce, aad, ciphertextTag);
    }
  }

  /** Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks. */
  // local
  function aesGcmInputsOk(key: string, nonce: string, n: bigint): boolean {
    return (
      al_bool((al_len(key) === 16n)) &&
      (al_bool((al_len(nonce) === 12n)) && (al_bool((n >= 0n)) && al_bool((n <= 68719476704n))))
    );
  }

  /** FIPS 197 AES-128 single-block encrypt (16-byte key, 16-byte block -> 16-byte output; QUIC header protection). */
  export function aes128EcbBlock(key: string, block: string): string {
    if (((!(al_len(key) === 16n)) || (!(al_len(block) === 16n)))) {
      throw new Error("AES-128-ECB requires 16-byte key and block");
    } else {
      return bytesAes128EcbBlock(key, block);
    }
  }

  /** AES-128-GCM encrypt: returns ciphertext || 16-byte tag (HW AES-NI + PCLMULQDQ when available). */
  export function aes128GcmEncrypt(key: string, nonce: string, aad: string, plaintext: string): string {
    if ((!(al_truthy(aesGcmInputsOk(key, nonce, al_len(plaintext)))))) {
      throw new Error("AES-128-GCM requires a 16-byte key and a 12-byte nonce");
    } else {
      return bytesAes128GcmSeal(key, nonce, aad, plaintext);
    }
  }

  /** AES-128-GCM decrypt: returns plaintext, or nil on malformed input or tag mismatch. */
  export function aes128GcmDecrypt(key: string, nonce: string, aad: string, ciphertextTag: string): string | null {
    const total = al_len(ciphertextTag);
    if (((total < 16n) || (!(al_truthy(aesGcmInputsOk(key, nonce, al_wrap((total - 16n)))))))) {
      return null;
    } else {
      return bytesAes128GcmOpen(key, nonce, aad, ciphertextTag);
    }
  }

  /** Pre-expanded SecretSlot AES-128-GCM seal returning `ct || tag(16)` with zero GC key copy. */
  export function aes128GcmSlotSeal(keySlot: bigint, nonce: string, aad: string, plaintext: string): string {
    return secretSlotAeadSeal(1n, keySlot, nonce, aad, plaintext);
  }

  /** Pre-expanded SecretSlot AES-128-GCM open returning plaintext or nil on auth failure. */
  export function aes128GcmSlotOpen(keySlot: bigint, nonce: string, aad: string, ctTag: string): string | null {
    return secretSlotAeadOpen(1n, keySlot, nonce, aad, ctTag);
  }

  /** Pre-expanded SecretSlot AES-256-GCM seal returning `ct || tag(16)` with zero GC key copy. */
  export function aes256GcmSlotSeal(keySlot: bigint, nonce: string, aad: string, plaintext: string): string {
    return secretSlotAeadSeal(2n, keySlot, nonce, aad, plaintext);
  }

  /** Pre-expanded SecretSlot AES-256-GCM open returning plaintext or nil on auth failure. */
  export function aes256GcmSlotOpen(keySlot: bigint, nonce: string, aad: string, ctTag: string): string | null {
    return secretSlotAeadOpen(2n, keySlot, nonce, aad, ctTag);
  }

  /**
   * Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305 and
   * 33-byte (suite-tagged) keys AES-256-GCM.
   */
  // local
  function tlsAeadEncrypt(key: string, nonce: string, aad: string, plaintext: string): string {
    return tlsRecordSeal(key, nonce, aad, plaintext);
  }

  /** Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure. */
  // local
  function tlsAeadDecrypt(key: string, nonce: string, aad: string, ct: string): string | null {
    return tlsRecordOpen(key, nonce, aad, ct);
  }

  /** HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm). */
  export function hkdfExtract(salt: string, ikm: string): string {
    return hkdfExtractImpl(salt, ikm);
  }

  /** Expand up to 255 SHA-256 blocks as required by RFC 5869. */
  export function hkdfExpand(prk: string, info: string, length: bigint): string {
    return hkdfExpandImpl(prk, info, length);
  }

  /** Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding. */
  export function hkdfExpandLabel(secret: string, label: string, context: string, length: bigint): string {
    return hkdfExpandLabelImpl(secret, label, context, length);
  }

  /** Derive-Secret for TLS 1.3 key schedule. */
  export function deriveSecret(secret: string, label: string, messages: string): string {
    return deriveSecretImpl(secret, label, messages);
  }

  /** Compute the raw, 64-byte SHA-512 digest. */
  export function sha512(msg: string): string {
    return sha512Impl(msg);
  }

  /** The fixed-base comb and flat-limb Straus verifier must agree, including [L]B = identity and non-zero k. */
  // local
  function edWindowSelfCheck(): boolean {
    const k = (bytesU64(-1n) + bytesU64(81985529216486895n) + zeroBytes(15n) + bytesByte(15n));
    const lb = decimalToLe32("7237005577332262213973186563042994240857116359379907606001950938285454250989");
    const idEnc = (bytesByte(1n) + zeroBytes(31n));
    const one = (bytesByte(1n) + zeroBytes(31n));
    const bEnc = edBaseEncode5(one);
    const kbEnc = edBaseEncode5(k);
    const bPt = edDecodeValid5(bEnc);
    const kbPt = edDecodeValid5(kbEnc);
    return (
      (!(bPt === null))
        ? (
          (!(kbPt === null))
            ? (
              al_equal(edBaseEncode5(lb), idEnc)
                ? (
                  al_truthy(edVerifyFlat5(kbPt, bPt, k, zeroBytes(32n)))
                    ? edVerifyFlat5(bPt, kbPt, (bytesByte(1n) + zeroBytes(31n)), zeroBytes(32n))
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
   * ed-point-status5 accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
   * y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
   * or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
   */
  // local
  function edDecodeSelfCheck(): boolean {
    return (
      al_bool((!(al_eq(edPointStatus5((bytesByte(3n) + zeroBytes(31n))), sym("invalid"))))) &&
      al_eq(edPointStatus5(decimalToLe32("57896044618658097711785492504343953926634992332820282019728792003956564819952")), sym("invalid"))
    );
  }

  /** Compute Ed25519 public key from seed with the constant-time flat-limb base-point multiplication. */
  // local
  function ed25519Pubkey(seed: string): string {
    const expanded = edExpandSecret(seed);
    const a = head(expanded);
    return edBaseEncode5(a);
  }

  /** Sign a message with Ed25519 (returns 64-byte signature) from a 32-byte seed. */
  export function ed25519Sign(seed: string, msg: string): string {
    if ((!(al_len(seed) === 32n))) {
      throw new Error("Ed25519 requires a 32-byte seed");
    } else {
      return edSignCore(seed, null, msg);
    }
  }

  /**
   * Ed25519 signature with the public key derived from seed here (pub nil) or once per server configuration
   * (pub given), which saves one of the two secret scalar multiplications per signature. Both use the flat-limb
   * masked radix-16 comb, so no table read depends on a key bit; S = r + k*a mod L uses the
   * constant-time fixed-limb crypto_scalar25519 arithmetic (no BigInt, no secret branches).
   */
  // local
  function edSignCore(seed: string, pub: string | null, msg: string): string {
    const expanded = edExpandSecret(seed);
    const a = head(expanded);
    const prefix = tail(expanded);
    const pub_2 = ((pub === null) ? edBaseEncode5(a) : pub);
    const rHash = sha512((prefix + msg));
    const rSc = edHashToScalar(rHash);
    const rEnc = edBaseEncode5(rSc);
    const kHash = sha512((rEnc + pub_2 + msg));
    const k = edHashToScalar(kHash);
    const sv = edScalarMuladdCt(rSc, k, a);
    return (rEnc + sv);
  }

  /** Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points. */
  export function ed25519Verify(pub: string, msg: string, sig: string): boolean {
    if (((!(al_len(pub) === 32n)) || (!(al_len(sig) === 64n)))) {
      return null;
    } else {
      const sv = al_sub(sig, 32n, 64n);
      if ((!al_truthy(edScalarLtLCt(sv)))) {
        return null;
      } else {
        const rBytes = al_sub(sig, 0n, 32n);
        const r = edDecodeValid5(rBytes);
        const a = edDecodeValid5(pub);
        if (((r === null) || (a === null))) {
          return null;
        } else {
          const k = edHashToScalar(sha512((rBytes + pub + msg)));
          return edVerifyFlat5(r, a, sv, k);
        }
      }
    }
  }

  /** Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order). */
  export function ecdsaP256Verify(publicKey: string, msg: string, signature: string): boolean {
    return ecdsaP256VerifyImpl(publicKey, msg, signature);
  }

  /** Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range. */
  export function ecdsaP256PublicKey(privateKey: string): string | null {
    return ecdsaP256PublicKeyImpl(privateKey);
  }

  /**
   * Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
   * outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
   */
  export function ecdsaP256Sign(privateKey: string, msg: string): string | null {
    return ecdsaP256SignImpl(privateKey, msg);
  }

  /**
   * Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
   * (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
   */
  export function acrTlsParseEcKey(pem: string): [string, string] | null {
    return pemParseEcKey(pem);
  }

  /** Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt. */
  export function rsaPssSha256Verify(modulus: string, exponent: bigint, msg: string, signature: string): boolean {
    return rsaPssSha256VerifyImpl(modulus, exponent, msg, signature);
  }

  /** Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block. */
  export function rsaPkcs1Sha256Verify(modulus: string, exponent: bigint, msg: string, signature: string): boolean {
    return rsaPkcs1Sha256VerifyImpl(modulus, exponent, msg, signature);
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

  /**
   * Per-connection metadata: KeyUpdate owed, negotiated suite, ALPN, peer leaf DER, read-ahead buffer/offset,
   * single-owner epoch/lane, and PSK resumption state (resumed flag, resumption_master_secret, latest ticket,
   * scope, and anchored wall-clock second + monotonic nanosecond base).
   */
  export interface TLSConnMeta {
    readonly updateOwed: boolean;
    readonly cipher: bigint;
    readonly alpn: string;
    readonly peerCert: string;
    readonly rbuf: string;
    readonly roff: bigint;
    readonly epoch: bigint;
    readonly lane: bigint;
    readonly resumed: boolean;
    readonly resSecret: string;
    readonly ticket: string;
    readonly ticketScope: string;
    readonly ticketEpoch: bigint;
    readonly ticketBaseNs: bigint;
    readonly cKeySlot: bigint;
    readonly sKeySlot: bigint;
    readonly cSecSlot: bigint;
    readonly sSecSlot: bigint;
  }

  /**
   * Single-owner application traffic state: acquiring the socket epoch spends the previous state. It keeps
   * both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
   * interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
   * The handshake reads through the same 4 KiB read-ahead buffer as acr-tls-read and carries any unread ciphertext
   * into the connection metadata (rbuf, roff). lib/acr_grpc_tls.aln splits a connection only through the one-shot
   * acr-tls-handoff and carries acr-tls-read-ahead into its reader.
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
    readonly meta: TLSConnMeta;
  }

  /**
   * Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
   * server preference order, client trust anchors (non-empty requests a client certificate), whether a
   * client certificate is mandatory, optional single permitted suite, enabled key exchange groups
   * (X25519MLKEM768 then X25519 by default), and optional session ticket key/lifetime.
   * The private constructor pre-encodes the Certificate (the only stored chain representation)
   * and ALPN messages. Callers cannot install or mutate individual cache entries.
   */
  export interface TLSServerCfg {
    readonly certMsg: string;
    readonly key: string;
    readonly keyKind: string;
    readonly alpn: readonly string[];
    readonly clientRoots: readonly X509certificate[];
    readonly requireClient: boolean;
    readonly cipherPref: bigint;
    readonly groups: readonly bigint[];
    readonly ticketKey: string;
    readonly ticketLifetime: bigint;
    readonly certRequestMsg: string;
    readonly eeCache: readonly [string, string][];
  }

  /** Seal one bounded TLSInnerPlaintext using a non-moving SecretSlot (zero GC-heap key copy). */
  // local
  function tlsSealSlot(cipher: bigint, slot: bigint, iv: string, seq: Word64, ct: bigint, body: string): string | null {
    if (((!al_truthy(tlsSeqOk(seq))) || (al_len(body) > 16384n))) {
      return null;
    } else {
      const inner = (body + bytesByte(ct));
      const aad = tlsHeader(23n, al_wrap((al_len(inner) + 16n)));
      return (aad + tlsSlotSeal(cipher, slot, tlsNonce(iv, seq), aad, inner));
    }
  }

  /** Authenticate and decode one encrypted record using a non-moving SecretSlot (zero GC-heap key copy). */
  // local
  function tlsDecryptRecordSlot(rec: Tlsrecord, cipher: bigint, slot: bigint, iv: string, seq: Word64): [bigint, string] | null {
    if (((!(al_at(rec, 0n) === 23n)) || (!al_truthy(tlsSeqOk(seq))))) {
      return null;
    } else {
      const inner = tlsSlotOpen(cipher, slot, tlsNonce(iv, seq), al_at(rec, 1n), al_at(rec, 2n));
      if (((inner === null) || (al_len(inner) > 16624n))) {
        return null;
      } else {
        return tlsStripInner(inner, al_wrap((al_len(inner) - 1n)));
      }
    }
  }

  /**
   * Seal one bounded TLSInnerPlaintext under (key, iv XOR seq), authenticating the exact outer header; nil once seq
   * is exhausted or body exceeds 16 KiB. Sealing is pure: the owner of seq writes the record at most once.
   */
  // local
  function tlsSeal(key: string, iv: string, seq: Word64, ct: bigint, body: string): string | null {
    if (((!al_truthy(tlsSeqOk(seq))) || (al_len(body) > 16384n))) {
      return null;
    } else {
      const inner = (body + bytesByte(ct));
      const aad = tlsHeader(23n, al_wrap((al_len(inner) + 16n)));
      return (aad + tlsAeadEncrypt(key, tlsNonce(iv, seq), aad, inner));
    }
  }

  /** Seal and write one handshake-epoch record. */
  // local
  /** @caps !io */
  function tlsWriteEnc(fd: bigint, key: string, iv: string, seq: Word64, ct: bigint, body: string): bigint | null {
    const rec = tlsSeal(key, iv, seq, ct, body);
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
  function tlsDecryptRecord(rec: Tlsrecord, key: string, iv: string, seq: Word64): [bigint, string] | null {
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

  /** Reassembled handshake message with trailing handshake fragment, next sequence, and buffered socket read-ahead. */
  export type TLSBufHs = [string, string, Word64, string, bigint];

  /**
   * Read one handshake fragment through the 4 KiB read-ahead buffer under the current traffic keys (empty key means
   * plaintext). When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
   */
  // local
  /** @caps !io @ensures al_truthy(tuple(word64, str, str, i64)) */
  function tlsReadHsFragment(fd: bigint, deadline: bigint, key: string, iv: string, seq: Word64, allowCcs: boolean, rbuf: string, roff: bigint): P {
    const rr = tlsBufRecord(fd, rbuf, roff, deadline);
    if ((rr === null)) {
      return null;
    } else {
      const rec = al_at(rr, 0n);
      const nb = al_at(rr, 1n);
      const no = al_at(rr, 2n);
      if ((al_truthy(allowCcs) && al_truthy(tlsDummyCcs(rec)))) {
        return tlsReadHsFragment(fd, deadline, key, iv, seq, null, nb, no);
      } else if (al_equal(key, "")) {
        if ((al_at(rec, 0n) === 22n)) {
          return [seq, al_at(rec, 2n), nb, no];
        } else {
          return null;
        }
      } else {
        const dec = tlsDecryptRecord(rec, key, iv, seq);
        if (((!(dec === null)) && (head(dec) === 22n))) {
          return [tlsSeqNext(seq), tail(dec), nb, no];
        } else {
          return null;
        }
      }
    }
  }

  /** Gather a known-length handshake body, copying all fragments only once at completion (no interleaved CCS). */
  // local
  /** @caps !io */
  function tlsGatherHs(fd: bigint, deadline: bigint, key: string, iv: string, seq: Word64, want: bigint, acc: readonly string[], rbuf: string, roff: bigint): TLSBufHs | null {
    const part = tlsReadHsFragment(fd, deadline, key, iv, seq, null, rbuf, roff);
    if ((part === null)) {
      return null;
    } else {
      const seq_2 = al_at(part, 0n);
      const body = al_at(part, 1n);
      const nb = al_at(part, 2n);
      const no = al_at(part, 3n);
      const n = al_len(body);
      if ((n < want)) {
        return tlsGatherHs(fd, deadline, key, iv, seq_2, al_wrap((want - n)), cons(body, acc), nb, no);
      } else {
        return [bytesConcat(reverse(cons(al_sub(body, 0n, want), acc))), al_sub(body, want, n), seq_2, nb, no];
      }
    }
  }

  /** Reassemble one expected message across record boundaries before deadline (256 KiB cap; optional leading CCS). */
  // local
  /** @caps !io */
  function tlsReadHs(fd: bigint, deadline: bigint, key: string, iv: string, seq: Word64, buf: string, expectedType: bigint, allowCcs: boolean, rbuf: string, roff: bigint): TLSBufHs | null {
    const n = al_len(buf);
    if (((n > 0n) && (!(al_truthy(tlsHsTypeOk(al_at(buf, 0n), expectedType)))))) {
      return null;
    } else if ((n < 4n)) {
      const part = tlsReadHsFragment(fd, deadline, key, iv, seq, (al_truthy(allowCcs) ? al_bool((n === 0n)) : null), rbuf, roff);
      if ((part === null)) {
        return null;
      } else {
        return tlsReadHs(fd, deadline, key, iv, al_at(part, 0n), (buf + al_at(part, 1n)), expectedType, null, al_at(part, 2n), al_at(part, 3n));
      }
    } else {
      const end = al_wrap((4n + u24BeAt(buf, 1n)));
      if ((end > 262144n)) {
        return null;
      } else if ((n >= end)) {
        return [al_sub(buf, 0n, end), al_sub(buf, end, n), seq, rbuf, roff];
      } else {
        return tlsGatherHs(fd, deadline, key, iv, seq, al_wrap((end - n)), [buf], rbuf, roff);
      }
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

  /**
   * Seal a handshake suffix into 16 KiB records, newest first, advancing the sequence once per record.
   * Start before transcript end so nil means sealing failed, never an empty flight.
   */
  // local
  function tlsSealHsChunks(key: string, iv: string, seq: Word64, tr: string, off: bigint, acc: readonly string[]): readonly string[] {
    const end = tlsChunkEnd(tr, off);
    const rec = tlsSeal(key, iv, seq, 22n, al_sub(tr, off, end));
    if ((rec === null)) {
      return null;
    } else if ((end === al_len(tr))) {
      return cons(rec, acc);
    } else {
      return tlsSealHsChunks(key, iv, tlsSeqNext(seq), tr, end, cons(rec, acc));
    }
  }

  /**
   * RFC 8446 §5.1 allows consecutive handshake messages under the same key to share a record.
   * Seal only the suffix after ServerHello, ending at Finished (the key change remains on a record boundary).
   * Nil means an empty flight or failed sealing; callers must abort rather than writing a partial flight.
   */
  // local
  function tlsSealServerFlight(hk: ReadonlyMap<string, string>, tr: string, start: bigint): string | null {
    if ((start >= al_len(tr))) {
      return null;
    } else {
      const rev = tlsSealHsChunks((hk.get(sym("s-key")) ?? null), (hk.get(sym("s-iv")) ?? null), tlsSeqZero(), tr, start, null);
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
  /** @caps !io */
  function tlsWriteServerFlight(fd: bigint, deadline: bigint, wire: string): boolean {
    const left = tlsMsLeft(deadline);
    return (
      al_bool((!(left === 0n))) &&
      al_equal(acrTcpWriteOpt(fd, wire, ((left < 0n) ? 10000n : left)), al_len(wire))
    );
  }

  /** Build a checked ServerHello or HelloRetryRequest record with the optional compatibility CCS. */
  // local
  function tlsFrameServerPlain(hello: string, sendCcs: boolean): string | null {
    const sh = tlsPlainRecord(22n, hello);
    if ((sh === null)) {
      return null;
    } else if (al_truthy(sendCcs)) {
      return (sh + tlsHeader(20n, 1n) + bytesByte(1n));
    } else {
      return sh;
    }
  }

  /** Send a checked ServerHello or HelloRetryRequest with the optional compatibility CCS in one write. */
  // local
  /** @caps !io */
  function tlsWriteServerPlain(fd: bigint, deadline: bigint, hello: string, sendCcs: boolean): boolean {
    const wire = tlsFrameServerPlain(hello, sendCcs);
    return ((!(wire === null)) ? tlsWriteServerFlight(fd, deadline, wire) : null);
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

  /** Check coalescing across a record boundary: exclude the prefix and use consecutive nonces. */
  // local
  function tlsServerFlightSelfCheck(): boolean {
    const key = zeroKey();
    const iv = zeroBytes(12n);
    const hk = new Map<any, any>([[sym("s-key"), key], [sym("s-iv"), iv]]);
    const first = zeroBytes(16384n);
    const tr = ("prefix" + first + "end");
    const wire = tlsSealServerFlight(hk, tr, 6n);
    const split = 16406n;
    const seq = tlsSeqZero();
    return (
      al_bool((tlsPlainRecord(22n, "") === null)) &&
      (
        al_bool((tlsPlainRecord(22n, (first + "x")) === null)) &&
        (
          al_equal(tlsPlainRecord(22n, first), (tlsHeader(22n, 16384n) + first)) &&
          (
            al_bool((tlsSealServerFlight(hk, tr, al_len(tr)) === null)) &&
            (
              al_bool((!(wire === null))) &&
              (
                al_bool((al_len(wire) === al_wrap((split + 25n)))) &&
                (
                  al_equal(tlsDecryptRecord([23n, al_sub(wire, 0n, 5n), al_sub(wire, 5n, split)], key, iv, seq), cons(22n, first)) &&
                  al_equal(tlsDecryptRecord([23n, al_sub(wire, split, al_wrap((split + 5n))), al_sub(wire, al_wrap((split + 5n)), al_len(wire))], key, iv, tlsSeqNext(seq)), cons(22n, "end"))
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
                                                                                          al_truthy(edDecodeSelfCheck())
                                                                                            ? (
                                                                                              al_truthy(tlsPostHsSelfCheck())
                                                                                                ? (
                                                                                                  al_truthy(httpsSelfCheck())
                                                                                                    ? (
                                                                                                      al_truthy(tlsCertMsgSelfCheck())
                                                                                                        ? (
                                                                                                          al_truthy(tlsAesAlpnSelfCheck())
                                                                                                            ? (
                                                                                                              al_truthy(x509SelfCheck())
                                                                                                                ? (
                                                                                                                  al_truthy(tlsKexSelfCheck())
                                                                                                                    ? (
                                                                                                                      al_equal(sha256Empty(), sha256(""))
                                                                                                                        ? (
                                                                                                                          al_equal(tlsGroupsSha256([29n]), sha256("(29)"))
                                                                                                                            ? (
                                                                                                                              al_equal(tlsGroupsSha256([4588n, 29n]), sha256("(4588 29)"))
                                                                                                                                ? (
                                                                                                                                  al_truthy(tlsLimitSelfCheck())
                                                                                                                                    ? (al_truthy(tlsServerFlightSelfCheck()) ? tlsPqcSelfCheck() : null)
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
   * Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519, ECDSA-P256-SHA256
   * or hedged ML-DSA (32-byte seed, fresh rnd, empty context); nil when the signing key is unusable.
   */
  // local
  function tlsBuildCv(key: string, kind: string, th: string, client: boolean, rnd: string): string | null {
    const ctx = tlsCvContext(th, client);
    const sig = (al_eq(kind, sym("p256")) ? ecdsaP256Sign(key, ctx) : ((tlsMldsaLevel(kind) > 0n) ? tlsMldsaSign(kind, key, ctx, rnd) : ((al_len(key) === 32n) ? ed25519Sign(key, ctx) : ((al_len(key) === 64n) ? edSignCore(al_sub(key, 0n, 32n), al_sub(key, 32n, 64n), ctx) : null))));
    if ((sig === null)) {
      return null;
    } else {
      const body = (bytesU16Be(tlsKeyScheme(kind)) + bytesU16Be(al_len(sig)) + sig);
      return (bytesByte(15n) + bytesU24Be(al_len(body)) + body);
    }
  }

  /** Precomputed SHA-256 of "" (avoiding redundant empty-field hashes in tls-client-ticket-scope). */
  // local
  function sha256Empty(): string {
    return (beWords(3820012610n, 2566659092n, 2600203464n, 2574235940n) + beWords(665731556n, 1687917388n, 2761267483n, 2018687061n));
  }

  /** Hash s with SHA-256, returning the precomputed digest directly when s is empty. */
  // local
  function sha256Opt(s: string): string {
    if ((al_len(s) === 0n)) {
      return sha256Empty();
    } else {
      return sha256(s);
    }
  }

  /** Precomputed SHA-256 for common group lists, empty Certificate, and http/1.1 ALPN wire bytes. */
  // local
  function tlsGroupsSha256(gs: readonly bigint[]): string {
    if (((!(gs === null)) && (head(gs) === 29n) && (tail(gs) === null))) {
      return (beWords(2820446952n, 3338239987n, 3334830544n, 3058523977n) + beWords(3266737940n, 30045977n, 3633815009n, 607328057n));
    } else if (((!(gs === null)) &&
      (head(gs) === 4588n) &&
      (!(tail(gs) === null)) &&
      (head(tail(gs)) === 29n) &&
      (tail(tail(gs)) === null))) {
      return (beWords(446172575n, 3322722340n, 3649674263n, 1771018011n) + beWords(3706215358n, 4264442888n, 3269774010n, 330700410n));
    } else {
      return sha256(formatSexp(gs));
    }
  }

  /** Bind cached tickets to the endpoint, reference identity, groups, and credentials. */
  // local
  function tlsClientTicketScope(host: string, port: bigint, cfg: Tlsclientcfg): string {
    const sni = tlsclientcfgSni(cfg);
    const hHost = sha256Opt(host);
    const alpn = tlsclientcfgAlpn(cfg);
    const hAlpn = ((alpn === null) ? sha256Empty() : ((al_equal(head(alpn), "http/1.1") && (tail(alpn) === null)) ? (beWords(495643369n, 3992681254n, 3858476197n, 406955127n) + beWords(2039264337n, 2467217574n, 1943359659n, 21589699n)) : sha256(tlsAlpnWire(alpn, null))));
    const hCert = (
      (tlsclientcfgCertChain(cfg) === null)
        ? (beWords(3760840687n, 254815751n, 1291246213n, 710397459n) + beWords(2317027767n, 4183239369n, 393377298n, 816458675n))
        : sha256(tlsBuildCert(tlsclientcfgCertChain(cfg)))
    );
    const hInsec = (
      al_truthy(tlsclientcfgInsecure(cfg))
        ? (beWords(1803989619n, 4281662689n, 2641068110n, 4284104535n) + beWords(1202562282n, 2720996681n, 3223212765n, 3079101259n))
        : (beWords(1609362278n, 4291325752n, 3646060652n, 1835625593n) + beWords(3269182009n, 3712913844n, 1730795322n, 670783465n))
    );
    return sha256(("alien-tls13-client-scope-v1" + hHost + sha256(al_str(port)) + (al_equal(sni, host) ? hHost : sha256Opt(sni)) + sha256Opt(tlsclientcfgPin(cfg)) + sha256Opt(tlsclientcfgCaPem(cfg)) + sha256Opt(tlsclientcfgKey(cfg)) + hAlpn + hCert + hInsec + tlsGroupsSha256(tlsclientcfgGroups(cfg))));
  }

  /**
   * Advance an anchored wall-clock second base by whole elapsed monotonic seconds without phase-rollover skew:
   * floor(W0) + floor(t1 - t0) <= floor(W0 + (t1 - t0)) = floor(W1) always holds for monotonic wall clocks.
   */
  // local
  function tlsAnchoredNowSec(baseSec: bigint, baseNs: bigint, nowNs: bigint): bigint {
    if ((baseSec <= 0n)) {
      return 0n;
    } else {
      const dt = al_wrap((nowNs - baseNs));
      return al_wrap((baseSec + ((dt < 0n) ? 0n : al_wrap(al_div(dt, 1000000000n)))));
    }
  }

  /** Install the wall-clock anchor once, leaving application reads in the !io capability. */
  // local
  function tlsClientInstallTicketContext(c: TLSConnection, scope: string, baseSec: bigint, baseNs: bigint): TLSConnection {
    const m1 = tlsconnmetaWithTicketScope(tlsconnectionMeta(c), scope);
    const m2 = tlsconnmetaWithTicketEpoch(m1, baseSec);
    return tlsconnectionWithMeta(c, tlsconnmetaWithTicketBaseNs(m2, baseNs));
  }

  /** One key share per configured group, reusing X25519 scalar priv inside X25519MLKEM768; nil if a share fails. */
  // local
  function tlsClientShares(groups: readonly bigint[], priv: string, kseed: string, acc: readonly [bigint, string][]): readonly [bigint, string][] | null {
    if ((groups === null)) {
      return reverse(acc);
    } else {
      const share = ((head(groups) === tlsGroupHybrid()) ? tlsKemClientShare(kseed, priv) : x25519Base(priv));
      if ((share === null)) {
        return null;
      } else {
        return tlsClientShares(tail(groups), priv, kseed, cons(cons(head(groups), share), acc));
      }
    }
  }

  /** Client handshake shared secret for the group ServerHello selected, or nil (all-zero X25519 / bad ct). */
  // local
  function tlsClientShared(group: bigint, priv: string, kseed: string, share: string): string | null {
    if ((group === tlsGroupHybrid())) {
      return tlsKemClientDecaps(kseed, priv, share);
    } else {
      return tlsSharedSecret(priv, share);
    }
  }

  /**
   * Connect with optional RFC 8446 session ticket and configured key-exchange groups (X25519MLKEM768 / X25519).
   * Fails closed before connecting unless tls-client-trust-ok holds.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsConnectPskImpl(host: string, port: bigint, cfg: Tlsclientcfg, timeoutMs: bigint, tkt: Tlsclientticket | null, scope: string, baseSec: bigint, baseNs: bigint, eseed: string): TLSConnection | null {
    if ((!al_truthy(tlsClientTrustOk(cfg)))) {
      return null;
    } else {
      const deadline = tlsDeadline(timeoutMs);
      const fd = acrTcpConnect(host, port, timeoutMs);
      if ((fd === null)) {
        return null;
      } else {
        const groups = tlsclientcfgGroups(cfg);
        const rnd = tlsRandSet(eseed, i64Member(tlsGroupHybrid(), groups));
        const priv = al_at(rnd, 0n);
        const kseed = al_at(rnd, 2n);
        const shares = tlsClientShares(groups, priv, kseed, null);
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
        const now = tlsAnchoredNowSec(baseSec, baseNs, sysTimeNs());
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
        const rec = ((wr === null) ? null : tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 2n, null, "", 0n));
        if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
          return tlsAbort(fd);
        } else {
          const sh = al_at(rec, 0n);
          const parsed = tlsParseServerHelloPsk(sh, tlsclientcfgCiphers(cfg), groups, useTkt);
          const shared = ((parsed === null) ? null : tlsClientShared(al_at(parsed, 1n), priv, kseed, al_at(parsed, 2n)));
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
              const conn = tlsClientProcessHs(fd, hk, tr, cfg, deadline, cipher, resumed, peer0, tktAlpn, al_at(rec, 3n), al_at(rec, 4n));
              if ((conn === null)) {
                return null;
              } else {
                return tlsClientInstallTicketContext(conn, scope, baseSec, baseNs);
              }
            }
          }
        }
      }
    }
  }

  /** Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys. */
  // local
  /** @caps (!io !fs-ro) */
  function tlsConnectImpl(host: string, port: bigint, cfg: Tlsclientcfg, timeoutMs: bigint): TLSConnection | null {
    return tlsConnectPskImpl(host, port, cfg, timeoutMs, null, "", 0n, 0n, "");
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
   * Establish TLS 1.3 authenticated by the system CA bundle (acr-tls-load-system-ca paths) with RFC 6125 host
   * identity checks against host (a DNS name or IP literal); fails closed when no system trust store is usable.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnect(host: string, port: bigint, timeoutMs: bigint): TLSConnection | null {
    if ((!al_truthy(httpsWireAtomP(host)))) {
      return null;
    } else {
      return tlsConnectImpl(host, port, tlsClientCfg(host, "", tlsSystemCaPem(), true), timeoutMs);
    }
  }

  /**
   * Explicitly UNAUTHENTICATED TLS 1.3: verifies CertificateVerify + Finished against whatever key the server
   * presents but trusts no CA or pin, so an active attacker can impersonate the server. For tests and lab use only.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnectInsecure(host: string, port: bigint, timeoutMs: bigint): TLSConnection | null {
    return tlsConnectImpl(host, port, tlsclientcfgWithInsecure(tlsClientCfg(host, "", "", null), true), timeoutMs);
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

  /**
   * Connect with an options map (all values strings): 'ca-pem (PEM or path; the server chain must then reach it
   * and match the RFC 6125 identity sni, or host when sni is ""), 'pin (32-byte Ed25519 key), 'alpn
   * ("h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20"), 'groups ("x25519mlkem768,x25519"
   * default, sending both shares; "x25519" or "x25519mlkem768" alone), 'timeout-ms, the client identity options of tls-client-identity, and
   * 'insecure-skip-verify ("true" explicitly accepts an unauthenticated server when no 'ca-pem or 'pin is set), and
   * 'ephemeral-seed (32 bytes, single use: the key-share / hello-random / ML-KEM seed, see acr-tls-connect-vault).
   * Without 'ca-pem, 'pin or that opt-in, and for any invalid option, it returns nil before connecting.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnectOpts(host: string, port: bigint, sni: string, opts: ReadonlyMap<string, string>): TLSConnection | null {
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
      const scope = tlsClientTicketScope(host, port, cfg);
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
      return tlsConnectPskImpl(host, port, cfg, timeout, tkt, scope, baseSec, baseNs, al_map_get_or(opts, sym("ephemeral-seed"), ""));
    }
  }

  /** Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil). */
  export function acrTlsCertPubkey(certDer: string): string | null {
    return x509CertPubkey(certDer);
  }

  /** Verify one certificate signature with the issuer public key. */
  // local
  function x509VerifySignature(cert: X509certificate, issuer: X509certificate): boolean {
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
  function x509TryRoots(cert: X509certificate, roots: readonly X509certificate[], now: bigint, caBelow: bigint, clientAuth: boolean, budget: bigint): X509pathres {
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

  /**
   * Try every matching intermediate candidate in cands and continue path building toward roots; each
   * intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
   * from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
   * is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
   * rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
   * or renewed intermediate sharing a subject and key with a rejected one is still tried.
   */
  // local
  function x509TryIntermediates(cert: X509certificate, cands: readonly X509certificate[], allInter: readonly X509certificate[], roots: readonly X509certificate[], now: bigint, caBelow: bigint, depth: bigint, clientAuth: boolean, budget: bigint): X509pathres {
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
  function x509ValidatePathLoop(cert: X509certificate, intermediates: readonly X509certificate[], roots: readonly X509certificate[], now: bigint, caBelow: bigint, depth: bigint, clientAuth: boolean, budget: bigint): X509pathres {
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

  /**
   * Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
   * spending at most x509-max-sig-checks signature verifications on the whole search.
   */
  // local
  function x509ValidateChain(chain: readonly X509certificate[], roots: readonly X509certificate[], hostname: string, now: bigint): boolean {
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
                                      ? x509pathresOk(x509ValidatePathLoop(leaf, tail(chain), roots, now, 0n, 0n, null, x509MaxSigChecks()))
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
  function x509ValidateClientChain(chain: readonly X509certificate[], roots: readonly X509certificate[], now: bigint): boolean {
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

  /**
   * Parse and verify a supported TLS 1.3 CertificateVerify signature over the cipher's transcript hash, using
   * the client context when client is true (mTLS) and the server context otherwise. An ML-DSA scheme must match
   * the certificate's parameter set exactly.
   */
  // local
  function tlsVerifyCv(msg: string, certPub: X509publickey, transcript: string, client: boolean, cipher: bigint): boolean {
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
  function tlsClientFlight(fd: bigint, hk: ReadonlyMap<string, string>, tr: string, cfg: Tlsclientcfg, deadline: bigint, expected: bigint, seq: Word64, buf: string, pub: X509publickey, cipher: bigint, alpn: string, creq: string, peer: string, resumed: boolean, rbuf: string, roff: bigint): TLSConnection | null {
    const allowCcs = (
      al_bool((expected === 8n)) &&
      (al_bool((word64Hi(seq) === 0n)) && (al_bool((word64Lo(seq) === 0n)) && al_equal(buf, "")))
    );
    const part = tlsReadHs(fd, deadline, (hk.get(sym("s-key")) ?? null), (hk.get(sym("s-iv")) ?? null), seq, buf, expected, allowCcs, rbuf, roff);
    if ((part === null)) {
      return tlsAbort(fd);
    } else {
      const msg = al_at(part, 0n);
      const rest = al_at(part, 1n);
      const next = al_at(part, 2n);
      const nb = al_at(part, 3n);
      const no = al_at(part, 4n);
      if ((expected === 8n)) {
        const ext = tlsExtAt(msg, 4n);
        const sel = ((ext === null) ? null : tlsEeAlpn(ext, tlsclientcfgAlpn(cfg)));
        if (((sel === null) || (al_truthy(resumed) && (!(al_equal(sel, alpn)))))) {
          return tlsAbort(fd);
        } else {
          return tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, (al_truthy(resumed) ? 20n : 1311n), next, rest, pub, cipher, sel, creq, peer, resumed, nb, no);
        }
      } else if ((al_at(msg, 0n) === 13n)) {
        const algs = tlsParseCertRequest(msg);
        if ((algs === null)) {
          return tlsAbort(fd);
        } else {
          return tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 11n, next, rest, pub, cipher, alpn, algs, peer, resumed, nb, no);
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
          return tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 15n, next, rest, key, cipher, alpn, creq, head(ders), resumed, nb, no);
        }
      } else if ((expected === 15n)) {
        if (al_truthy(tlsVerifyCv(msg, pub, tr, null, cipher))) {
          return tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 20n, next, rest, pub, cipher, alpn, creq, peer, resumed, nb, no);
        } else {
          return tlsAbort(fd);
        }
      } else if ((expected === 20n)) {
        if ((al_equal(rest, "") &&
          al_truthy(tlsFinishedOk(msg, (hk.get(sym("s-hs")) ?? null), tlsTh(cipher, tr))))) {
          return tlsClientSendFinished(fd, hk, cfg, (tr + msg), cipher, alpn, creq, peer, resumed, nb, no);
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
  /** @caps (!io !fs-ro) */
  function tlsClientProcessHs(fd: bigint, hk: ReadonlyMap<string, string>, tr: string, cfg: Tlsclientcfg, deadline: bigint, cipher: bigint, resumed: boolean, peer: string, ticketAlpn: string, rbuf: string, roff: bigint): TLSConnection | null {
    return tlsClientFlight(fd, hk, tr, cfg, deadline, 8n, tlsSeqZero(), "", makeX509publickey(sym("none"), "", 0n), cipher, ticketAlpn, "", peer, resumed, rbuf, roff);
  }

  /**
   * Install application traffic keys and secrets in non-moving SecretSlots only after expected Finished is verified.
   * Live traffic keys (c-key, s-key) are cleared to "" on TLSConnection so zero GC copies of active AEAD keys persist.
   */
  // local
  function tlsAppConnection(fd: bigint, ak: ReadonlyMap<string, string>, client: boolean, cipher: bigint, alpn: string, peer: string, resumed: boolean, resSecret: string, rbuf: string, roff: bigint): TLSConnection {
    const cks = tlsSlotFromKey((ak.get(sym("c-key")) ?? null));
    const sks = tlsSlotFromKey((ak.get(sym("s-key")) ?? null));
    const css = secretSlotFromBytes((ak.get(sym("c-ap")) ?? null));
    const sss = secretSlotFromBytes((ak.get(sym("s-ap")) ?? null));
    return makeTlsconnection(
      fd,
      client,
      "",
      (ak.get(sym("c-iv")) ?? null),
      "",
      (ak.get(sym("s-iv")) ?? null),
      tlsSeqZero(),
      tlsSeqZero(),
      (ak.get(sym("c-ap")) ?? null),
      (ak.get(sym("s-ap")) ?? null),
      makeTlsconnmeta(
        null,
        cipher,
        alpn,
        peer,
        rbuf,
        roff,
        0n,
        0n,
        resumed,
        resSecret,
        "",
        "",
        0n,
        0n,
        cks,
        sks,
        css,
        sss
      )
    );
  }

  /**
   * Send the client's second flight, then install application keys derived from the transcript through
   * server Finished (tr) and resumption_master_secret through client Finished.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsClientSendFinished(fd: bigint, hk: ReadonlyMap<string, string>, cfg: Tlsclientcfg, tr: string, cipher: bigint, alpn: string, creq: string, peer: string, resumed: boolean, rbuf: string, roff: bigint): TLSConnection | null {
    const kind = tlsclientcfgKeyKind(cfg);
    const asked = al_bool((!(al_equal(creq, ""))));
    const useCert = (
      al_truthy(asked)
        ? ((!(tlsclientcfgCertChain(cfg) === null)) ? tlsIdOffered(creq, 2n, tlsKeyScheme(kind)) : null)
        : null
    );
    const certMsg = ((!al_truthy(asked)) ? "" : (al_truthy(useCert) ? tlsBuildCert(tlsclientcfgCertChain(cfg)) : tlsBuildCert(null)));
    const tr2 = (al_truthy(asked) ? (tr + certMsg) : tr);
    const trHash = tlsTh(cipher, tr);
    const cv = (
      al_truthy(useCert)
        ? tlsBuildCv(tlsclientcfgKey(cfg), kind, tlsTh(cipher, tr2), true, sysRandomBytes(32n))
        : ""
    );
    if ((cv === null)) {
      return tlsAbort(fd);
    } else {
      const ck = (hk.get(sym("c-key")) ?? null);
      const civ = (hk.get(sym("c-iv")) ?? null);
      const finTr = (al_truthy(useCert) ? (tr2 + cv) : tr2);
      const finHash = (al_truthy(asked) ? tlsTh(cipher, finTr) : trHash);
      const fin = tlsBuildFinished((hk.get(sym("c-hs")) ?? null), finHash);
      const s1 = tlsWriteHs(fd, ck, civ, tlsSeqZero(), certMsg, 0n);
      const s2 = ((s1 === null) ? null : tlsWriteHs(fd, ck, civ, s1, cv, 0n));
      const s3 = ((s2 === null) ? null : tlsWriteHs(fd, ck, civ, s2, fin, 0n));
      if ((s3 === null)) {
        return tlsAbort(fd);
      } else {
        const hs = (hk.get(sym("hs-secret")) ?? null);
        const ak = tls13DeriveAppSecrets(hs, trHash, cipher);
        const rms = tlsPskResumptionMaster(hs, tlsTh(cipher, (finTr + fin)));
        return tlsAppConnection(fd, ak, true, cipher, alpn, peer, resumed, rms, rbuf, roff);
      }
    }
  }

  /** Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order. */
  // local
  function tlsServerCfg(certDer: string, seed: string): TLSServerCfg {
    return makeTlsservercfg(
      tlsBuildCert([certDer]),
      seed,
      sym("ed25519"),
      null,
      null,
      null,
      0n,
      tlsServerGroupsDefault(),
      "",
      0n,
      "",
      tlsEeCache(null)
    );
  }

  /** Server key exchange preference: X25519MLKEM768 whenever the client offers it, else X25519. */
  // local
  function tlsServerGroupsDefault(): readonly bigint[] {
    return [tlsGroupHybrid(), tlsGroupX25519()];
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

  /**
   * Accept with an options map (all values strings): 'key-kind ("ed25519" default, "p256" with a 32-byte
   * scalar, or "mldsa44"/"mldsa65"/"mldsa87" with a 32-byte ML-DSA seed, as acr-tls-parse-ec-key returns them),
   * 'alpn (server preference, "h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20" to permit
   * only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
   * CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
   * clients without a certificate; needs 'client-ca-pem) and 'groups (enabled key exchange groups in preference
   * order, default "x25519mlkem768,x25519"). Invalid options return nil without accepting.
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
   * client CA roots, required client certificate, optional session ticket key/lifetime, and 'timeout-ms)
   * for reuse across many acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsServerCfgOpts(certDer: string, key: string, opts: ReadonlyMap<string, string>): TLSServerCfg | null {
    const kind = tlsKeyKindOpt(al_map_get_or(opts, sym("key-kind"), "ed25519"));
    const alpnS = al_map_get_or(opts, sym("alpn"), "");
    const caArg = al_map_get_or(opts, sym("client-ca-pem"), "");
    const roots = (al_equal(caArg, "") ? null : x509ParseRoots(acrTlsParsePem(x509LoadCaArgument(caArg)), null));
    const required = tlsOptFlag(opts, sym("require-client-cert"));
    const pref = tlsServerSuite(al_map_get_or(opts, sym("cipher-pref"), ""));
    const groups = tlsGroupsOpt(al_map_get_or(opts, sym("groups"), ""), tlsServerGroupsDefault());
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
      const tkey = (((!al_truthy(tkOn)) || (!(roots === null))) ? "" : ((!(al_equal(tkRaw, ""))) ? hmacSha256(tlsPskTicketKey32(tkRaw), ("alien-tls13-server-scope-v2" + bytesU32Be(tlife) + certDer)) : sysRandomBytes(32n)));
      const alpnList = tlsAlpnCsv(alpnS, 0n, null);
      return makeTlsservercfg(
        tlsBuildCert([certDer]),
        (al_eq(kind, sym("ed25519")) ? (key + ed25519Pubkey(key)) : key),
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
  function tlsServerKeyOk(cfg: TLSServerCfg): boolean {
    const n = al_len(tlsservercfgKey(cfg));
    return (
      al_bool((n === 32n)) ||
      (al_bool((n === 64n)) && al_eq(tlsservercfgKeyKind(cfg), sym("ed25519")))
    );
  }

  /**
   * Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
   * accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
   * A nonnegative timeout-ms is shared by handshake reads and the ServerHello and encrypted flight writes.
   * With no handshake deadline (negative timeout-ms), each of those writes uses a 10 s timeout.
   * On failure the socket is closed and nil returned.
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
  function tlsServerPick(hello: Tlshello, cfg: TLSServerCfg): bigint {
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
   * Reassemble and validate ClientHello before deriving keys or writing the server flight. Picks the first
   * enabled group with a client share (or sends one HelloRetryRequest) and enforces RFC 8446 §4.2.11 PSK rules.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerHs(fd: bigint, cfg: TLSServerCfg, deadline: bigint): TLSConnection | null {
    const rec = tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1n, null, "", 0n);
    if (((rec === null) ||
      (!(al_equal(al_at(rec, 1n), ""))) ||
      (al_len(tlsservercfgCertMsg(cfg)) > 262144n) ||
      (!al_truthy(tlsServerKeyOk(cfg))))) {
      return tlsAbort(fd);
    } else {
      const ch = al_at(rec, 0n);
      const nb = al_at(rec, 3n);
      const no = al_at(rec, 4n);
      const hello = tlsParseClientHello(ch);
      if ((hello === null)) {
        return tlsAbort(fd);
      } else {
        const cipher = tlsServerPick(hello, cfg);
        const kx = tlsGroupWithShare(hello, tlsservercfgGroups(cfg));
        const retry = ((kx === null) ? tlsGroupSupported(hello, tlsservercfgGroups(cfg)) : null);
        const rgroup = ((retry === null) ? 0n : head(retry));
        if (((cipher === 0n) || ((kx === null) && (rgroup === 0n)))) {
          return tlsAbort(fd);
        } else if ((kx === null)) {
          return tlsServerRetry(fd, cfg, deadline, ch, hello, cipher, rgroup, nb, no);
        } else {
          return tlsServerHello(fd, cfg, deadline, "", ch, hello, cipher, null, kx, nb, no);
        }
      }
    }
  }

  /** Send HelloRetryRequest for group (plus compatibility CCS), then require second ClientHello to carry its share. */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerRetry(fd: bigint, cfg: TLSServerCfg, deadline: bigint, ch1: string, hello1: Tlshello, cipher: bigint, group: bigint, rbuf: string, roff: bigint): TLSConnection | null {
    const sid = al_at(hello1, 1n);
    const hrr = tlsBuildHrr(sid, cipher, group);
    const sent = tlsWriteServerPlain(fd, deadline, hrr, al_bool((!(al_equal(sid, "")))));
    const rec = (
      al_truthy(sent)
        ? tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1n, true, rbuf, roff)
        : null
    );
    if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
      return tlsAbort(fd);
    } else {
      const ch2 = al_at(rec, 0n);
      const hello = tlsParseClientHello(ch2);
      if ((hello === null)) {
        return tlsAbort(fd);
      } else if ((al_equal(tlsHelloShare(hello, group), "") ||
        (!(al_equal(al_at(hello, 1n), sid))) ||
        (tlsServerPick(hello, cfg) === 0n) ||
        (!(al_truthy(i64Member(cipher, al_at(hello, 2n))))))) {
        return tlsAbort(fd);
      } else {
        return tlsServerHello(fd, cfg, deadline, (bytesByte(254n) + bytesU24Be(tlsCipherHashLen(cipher)) + tlsTh(cipher, ch1) + hrr), ch2, hello, cipher, true, cons(group, tlsHelloShare(hello, group)), al_at(rec, 3n), al_at(rec, 4n));
      }
    }
  }

  /** Server (share . shared-secret) for (group . client-share): X25519 or X25519MLKEM768; nil on invalid share. */
  // local
  function tlsServerKex(kx: [bigint, string], priv: string, kemRnd: string): [string, string] | null {
    if ((kx[0] === tlsGroupHybrid())) {
      return tlsKemServerEncaps(kx[1], al_sub(kemRnd, 0n, 32n), priv);
    } else {
      const shared = tlsSharedSecret(priv, kx[1]);
      if ((shared === null)) {
        return null;
      } else {
        return cons(x25519Base(priv), shared);
      }
    }
  }

  /** Validate and select a PSK identity from ClientHello; nil for full handshake, (cons idx ticket) on match, idx<0 on bad binder. */
  // local
  /** @caps !io @ensures al_truthy(pair(i64, tlsserverticket)) */
  function tlsServerTryPsk(cfg: TLSServerCfg, hrrPfx: string, ch: string, cipher: bigint, alpn: string): P {
    const tkey = tlsservercfgTicketKey(cfg);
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
            tlsservercfgRequireClient(cfg),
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
  /** @caps !fs-ro */
  function tlsServerAuthTranscript(cfg: TLSServerCfg, tr: string, cipher: bigint, alpn: string, resumed: boolean): string | null {
    const ee = tlsEeCacheGet(tlsservercfgEeCache(cfg), alpn);
    if (al_truthy(resumed)) {
      return (tr + ee);
    } else {
      const tr1 = (tr + ee + tlsservercfgCertRequestMsg(cfg) + tlsservercfgCertMsg(cfg));
      const cv = tlsBuildCv(tlsservercfgKey(cfg), tlsservercfgKeyKind(cfg), tlsTh(cipher, tr1), null, sysRandomBytes(32n));
      if ((cv === null)) {
        return null;
      } else {
        return (tr1 + cv);
      }
    }
  }

  /**
   * Validate the PSK binder before sending ServerHello (+ CCS, unless already sent after HRR).
   * On full handshakes, write ServerHello before signing so client key exchange overlaps server signing;
   * on PSK resumptions (no signing), coalesce ServerHello + EncryptedExtensions + Finished into one socket write.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerHello(fd: bigint, cfg: TLSServerCfg, deadline: bigint, hrrPfx: string, ch: string, hello: Tlshello, cipher: bigint, ccsSent: boolean, kx: [bigint, string], rbuf: string, roff: bigint): TLSConnection | null {
    const rnd = tlsRandSet("", al_bool((kx[0] === tlsGroupHybrid())));
    const ks = tlsServerKex(kx, al_at(rnd, 0n), al_at(rnd, 2n));
    const sid = al_at(hello, 1n);
    if ((ks === null)) {
      return tlsAbort(fd);
    } else {
      const alpn = tlsAlpnSelect(tlsservercfgAlpn(cfg), al_at(hello, 3n));
      const pskSel = tlsServerTryPsk(cfg, hrrPfx, ch, cipher, alpn);
      const pskIdx = ((pskSel === null) ? -1n : head(pskSel));
      if (((!(pskSel === null)) && (pskIdx < 0n))) {
        return tlsAbort(fd);
      } else {
        const sh = tlsBuildServerHelloPsk(al_at(rnd, 1n), kx[0], head(ks), sid, cipher, pskIdx);
        const shWire = tlsFrameServerPlain(sh, (al_bool((!al_truthy(ccsSent))) && al_bool((!(al_equal(sid, ""))))));
        if ((shWire === null)) {
          return tlsAbort(fd);
        } else if ((!(pskSel === null))) {
          return tlsServerEncryptedFlight(fd, cfg, deadline, (hrrPfx + ch + sh), tail(ks), cipher, alpn, pskSel, shWire, rbuf, roff);
        } else if ((!(al_truthy(tlsWriteServerFlight(fd, deadline, shWire))))) {
          return tlsAbort(fd);
        } else {
          return tlsServerEncryptedFlight(fd, cfg, deadline, (hrrPfx + ch + sh), tail(ks), cipher, alpn, null, "", rbuf, roff);
        }
      }
    }
  }

  /**
   * Seal the full or resumed flight before writing (coalescing sh-pfx on PSK resumption), then read the peer's flight.
   * Signing, sealing or a short write fails closed without retrying any encrypted sequence number.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerEncryptedFlight(fd: bigint, cfg: TLSServerCfg, deadline: bigint, tr: string, shared: string, cipher: bigint, alpn: string, pskSel: [bigint, Tlsserverticket] | null, shPfx: string, rbuf: string, roff: bigint): TLSConnection | null {
    const psk = ((pskSel === null) ? "" : tlsserverticketPsk(tail(pskSel)));
    const hk = tlsPskDeriveHsSecrets(psk, shared, tlsTh(cipher, tr), cipher);
    const auth = tlsServerAuthTranscript(cfg, tr, cipher, alpn, al_bool((!(pskSel === null))));
    if ((auth === null)) {
      return tlsAbort(fd);
    } else {
      const trFin = (auth + tlsBuildFinished((hk.get(sym("s-hs")) ?? null), tlsTh(cipher, auth)));
      const wire0 = tlsSealServerFlight(hk, trFin, al_len(tr));
      const wire = ((wire0 === null) ? null : ((al_len(shPfx) === 0n) ? wire0 : (shPfx + wire0)));
      if (((wire === null) || (!(al_truthy(tlsWriteServerFlight(fd, deadline, wire)))))) {
        return tlsAbort(fd);
      } else if ((pskSel === null)) {
        return tlsServerReadFin(fd, cfg, hk, trFin, deadline, cipher, alpn, rbuf, roff);
      } else {
        return tlsServerClientFin(fd, cfg, hk, trFin, trFin, deadline, tlsSeqZero(), "", true, cipher, alpn, tlsserverticketPeerCert(tail(pskSel)), true, rbuf, roff);
      }
    }
  }

  /**
   * Read the client's second flight. Without client authentication only Finished is expected; otherwise
   * Certificate comes first, and an empty one is accepted only when a client certificate is optional.
   * tr runs through server Finished and keys the application secrets.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerReadFin(fd: bigint, cfg: TLSServerCfg, hk: ReadonlyMap<string, string>, tr: string, deadline: bigint, cipher: bigint, alpn: string, rbuf: string, roff: bigint): TLSConnection | null {
    if ((tlsservercfgClientRoots(cfg) === null)) {
      return tlsServerClientFin(fd, cfg, hk, tr, tr, deadline, tlsSeqZero(), "", true, cipher, alpn, "", null, rbuf, roff);
    } else {
      const cm = tlsReadHs(fd, deadline, (hk.get(sym("c-key")) ?? null), (hk.get(sym("c-iv")) ?? null), tlsSeqZero(), "", 11n, true, rbuf, roff);
      if ((cm === null)) {
        return tlsAbort(fd);
      } else if (al_truthy(tlsEmptyCertMsg(al_at(cm, 0n)))) {
        if (al_truthy(tlsservercfgRequireClient(cfg))) {
          return tlsAbort(fd);
        } else {
          return tlsServerClientFin(fd, cfg, hk, tr, (tr + al_at(cm, 0n)), deadline, al_at(cm, 2n), al_at(cm, 1n), null, cipher, alpn, "", null, al_at(cm, 3n), al_at(cm, 4n));
        }
      } else {
        return tlsServerClientCert(fd, cfg, hk, tr, deadline, cm, cipher, alpn);
      }
    }
  }

  /**
   * Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
   * CertificateVerify must sign the transcript through that Certificate with the client context.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerClientCert(fd: bigint, cfg: TLSServerCfg, hk: ReadonlyMap<string, string>, tr: string, deadline: bigint, cm: TLSBufHs, cipher: bigint, alpn: string): TLSConnection | null {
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
      const cv = tlsReadHs(fd, deadline, (hk.get(sym("c-key")) ?? null), (hk.get(sym("c-iv")) ?? null), al_at(cm, 2n), al_at(cm, 1n), 15n, null, al_at(cm, 3n), al_at(cm, 4n));
      if (((cv === null) ||
        (!(al_truthy(tlsVerifyCv(al_at(cv, 0n), x509certificatePublicKey(head(chain)), tr2, true, cipher)))))) {
        return tlsAbort(fd);
      } else {
        return tlsServerClientFin(fd, cfg, hk, tr, (tr2 + al_at(cv, 0n)), deadline, al_at(cv, 2n), al_at(cv, 1n), null, cipher, alpn, head(ders), null, al_at(cv, 3n), al_at(cv, 4n));
      }
    }
  }

  /** Emit an encrypted post-handshake NewSessionTicket (RFC 8446 §4.6.1) under server app keys when enabled. */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerEmitTicket(conn: TLSConnection, cfg: TLSServerCfg, rms: string, cipher: bigint, alpn: string, peer: string): TLSConnection | null {
    const tkey = tlsservercfgTicketKey(cfg);
    if (al_equal(tkey, "")) {
      return conn;
    } else {
      const rnd = sysRandomBytes(24n);
      const tnonce = al_sub(rnd, 0n, 8n);
      const ageAdd = bytesU32beAt(rnd, 8n);
      const nonce12 = al_sub(rnd, 12n, 24n);
      const life = tlsservercfgTicketLifetime(cfg);
      const psk = tlsPskFromNonce(rms, tnonce);
      const stkt = makeTlsserverticket(cipher, x509NowSeconds(), life, ageAdd, psk, alpn, peer);
      const blob = tlsPskSealServerTicket(tkey, nonce12, stkt);
      const nst = tlsPskBuildNst(life, ageAdd, tnonce, blob);
      const rec = tlsSealTx(conn, 22n, nst);
      const ok = ((rec === null) ? null : acrTcpWrite(tlsconnectionFd(conn), rec, 10000n));
      if ((ok === null)) {
        return tlsAbortConnBang(conn);
      } else {
        return tlsUpdateSeq(conn, null, tlsSeqNext(tlsconnectionSSeq(conn)));
      }
    }
  }

  /**
   * Verify the reassembled client Finished over ftr (the transcript through the client's last message),
   * then derive application keys from tr (through server Finished) and emit NewSessionTicket if configured.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerClientFin(fd: bigint, cfg: TLSServerCfg, hk: ReadonlyMap<string, string>, tr: string, ftr: string, deadline: bigint, seq: Word64, buf: string, allowCcs: boolean, cipher: bigint, alpn: string, peer: string, resumed: boolean, rbuf: string, roff: bigint): TLSConnection | null {
    const fin = tlsReadHs(fd, deadline, (hk.get(sym("c-key")) ?? null), (hk.get(sym("c-iv")) ?? null), seq, buf, 20n, allowCcs, rbuf, roff);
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
        const conn = tlsAppConnection(fd, ak, null, cipher, alpn, peer, resumed, rms, al_at(fin, 3n), al_at(fin, 4n));
        return tlsServerEmitTicket(conn, cfg, rms, cipher, alpn, peer);
      }
    }
  }

  /** Whether this side still owes the peer its own KeyUpdate. */
  // local
  function tlsUpdateOwed(c: TLSConnection): boolean {
    return tlsconnmetaUpdateOwed(tlsconnectionMeta(c));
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
      tlsconnmetaWithUpdateOwed(tlsconnectionMeta(c), owed)
    );
  }

  /** Copy the state with one current direction's record sequence advanced. */
  // local
  function tlsUpdateSeq(c: TLSConnection, clientDir: boolean, seq: Word64): TLSConnection {
    return tlsSetDir(c, clientDir, (al_truthy(clientDir) ? tlsconnectionCSecret(c) : tlsconnectionSSecret(c)), (al_truthy(clientDir) ? tlsconnectionCKey(c) : tlsconnectionSKey(c)), (al_truthy(clientDir) ? tlsconnectionCIv(c) : tlsconnectionSIv(c)), seq, tlsUpdateOwed(c));
  }

  /**
   * RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor under the suite hash,
   * restart its sequence at zero, and record whether this side now owes the peer a KeyUpdate.
   * When live SecretSlots are installed, derives next secret/key/IV SecretSlot -> SecretSlot and wipes old slots.
   */
  // local
  function tlsRotate(c: TLSConnection, clientDir: boolean, owed: boolean): TLSConnection {
    const m = tlsconnectionMeta(c);
    const ks = (al_truthy(clientDir) ? tlsconnmetaCKeySlot(m) : tlsconnmetaSKeySlot(m));
    const ss = (al_truthy(clientDir) ? tlsconnmetaCSecSlot(m) : tlsconnmetaSSecSlot(m));
    if ((ss > 0n)) {
      const nx = tlsSlotNextTraffic(tlsconnmetaCipher(m), ss, ks);
      const m1 = tlsconnmetaWithUpdateOwed(m, owed);
      const m2 = (
        al_truthy(clientDir)
          ? tlsconnmetaWithCSecSlot(tlsconnmetaWithCKeySlot(m1, al_at(nx, 1n)), al_at(nx, 0n))
          : tlsconnmetaWithSSecSlot(tlsconnmetaWithSKeySlot(m1, al_at(nx, 1n)), al_at(nx, 0n))
      );
      return makeTlsconnection(
        tlsconnectionFd(c),
        tlsconnectionClient(c),
        (al_truthy(clientDir) ? "" : tlsconnectionCKey(c)),
        (al_truthy(clientDir) ? al_at(nx, 2n) : tlsconnectionCIv(c)),
        (al_truthy(clientDir) ? tlsconnectionSKey(c) : ""),
        (al_truthy(clientDir) ? tlsconnectionSIv(c) : al_at(nx, 2n)),
        (al_truthy(clientDir) ? tlsSeqZero() : tlsconnectionCSeq(c)),
        (al_truthy(clientDir) ? tlsconnectionSSeq(c) : tlsSeqZero()),
        (al_truthy(clientDir) ? "" : tlsconnectionCSecret(c)),
        (al_truthy(clientDir) ? tlsconnectionSSecret(c) : ""),
        m2
      );
    } else {
      const nx = tlsNextTraffic(
        (al_truthy(clientDir) ? tlsconnectionCSecret(c) : tlsconnectionSSecret(c)),
        (al_truthy(clientDir) ? tlsconnectionCKey(c) : tlsconnectionSKey(c))
      );
      return tlsSetDir(c, clientDir, al_at(nx, 0n), al_at(nx, 1n), al_at(nx, 2n), tlsSeqZero(), owed);
    }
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

  /**
   * Spend the complete original state before any key use, or the matching direction after duplex handoff.
   * No consumed epoch is rolled back, even if the operation does not return to its caller.
   */
  // local
  /** @caps !io */
  function tlsClaim(c: TLSConnection, dir: bigint, retire: boolean): TLSConnection | null {
    const m = tlsconnectionMeta(c);
    const e = tlsconnmetaEpoch(m);
    const lane = tlsconnmetaLane(m);
    const next = ((al_truthy(retire) || (e === 1152921504606846975n) || (e === -1152921504606846976n)) ? -1n : ((lane === 1n) ? al_wrap((e - 1n)) : al_wrap((e + 1n))));
    if ((((!(lane === 0n)) && (!(lane === dir))) ||
      (!(al_truthy(acrTcpOwnerCas(tlsconnectionFd(c), lane, e, next)))))) {
      return null;
    } else if (((!al_truthy(retire)) && (next === -1n))) {
      return tlsAbortConnBang(c);
    } else {
      return tlsconnectionWithMeta(c, tlsconnmetaWithEpoch(m, next));
    }
  }

  /** Effective key-length tag for record budget checks (16 AES-128, 33 AES-256, 32 ChaCha20). */
  // local
  function tlsDirKlen(c: TLSConnection, clientDir: boolean): bigint {
    const m = tlsconnectionMeta(c);
    const sl = (al_truthy(clientDir) ? tlsconnmetaCKeySlot(m) : tlsconnmetaSKeySlot(m));
    if ((sl > 0n)) {
      return tlsSlotKlenTag(tlsconnmetaCipher(m));
    } else {
      return al_len((al_truthy(clientDir) ? tlsconnectionCKey(c) : tlsconnectionSKey(c)));
    }
  }

  /** Seal one record of content type ct under this endpoint's current transmit key and sequence (nil when exhausted). */
  // local
  function tlsSealTx(c: TLSConnection, ct: bigint, body: string): string | null {
    const client = tlsconnectionClient(c);
    const m = tlsconnectionMeta(c);
    const sl = (al_truthy(client) ? tlsconnmetaCKeySlot(m) : tlsconnmetaSKeySlot(m));
    const seq = tlsWriteSeq(c);
    const iv = (al_truthy(client) ? tlsconnectionCIv(c) : tlsconnectionSIv(c));
    if ((tlsSeqCount(seq) >= tlsRecordLimit(tlsDirKlen(c, client), null))) {
      return null;
    } else if ((sl > 0n)) {
      return tlsSealSlot(tlsconnmetaCipher(m), sl, iv, seq, ct, body);
    } else {
      return tlsSeal((al_truthy(client) ? tlsconnectionCKey(c) : tlsconnectionSKey(c)), iv, seq, ct, body);
    }
  }

  /** True once the next transmit record must be a KeyUpdate to keep the key within its RFC 8446 5.5 record budget. */
  // local
  function tlsTxAtLimit(c: TLSConnection): boolean {
    return al_bool((tlsSeqCount(tlsWriteSeq(c)) >= al_wrap((tlsRecordLimit(tlsDirKlen(c, tlsconnectionClient(c)), null) - 1n))));
  }

  /**
   * Seal a KeyUpdate under the current transmit key, then switch this side's sending keys (RFC 8446 4.6.3),
   * returning (next state . sealed record); sending it settles any owed update.
   */
  // local
  function tlsSealKu(c: TLSConnection, request: boolean): [TLSConnection, string] | null {
    const rec = tlsSealTx(c, 22n, (bytesByte(24n) + bytesU24Be(1n) + bytesByte((al_truthy(request) ? 1n : 0n))));
    if ((rec === null)) {
      return null;
    } else {
      return cons(tlsRotate(c, tlsconnectionClient(c), null), rec);
    }
  }

  /**
   * Flush the already sealed pending batch before deadline (absolute monotonic ns, or < 0 for the default
   * 10 s per-batch budget). ACR resumes short sends from the exact offset in this string; nil means the
   * offset is no longer available to TLS and this batch must never be retried.
   */
  // local
  /** @caps !io */
  function tlsFlush(c: TLSConnection, acc: readonly string[], deadline: bigint): boolean {
    return (
      (acc === null)
        ? true
        : (() => {
          const left = tlsMsLeft(deadline);
          return (
            (!(left === 0n))
              ? (() => {
                const pending = ((tail(acc) === null) ? head(acc) : bytesConcat(reverse(acc)));
                return al_equal(acrTcpWriteOpt(tlsconnectionFd(c), pending, ((left < 0n) ? 10000n : left)), al_len(pending));
              })()
              : null
          );
        })()
    );
  }

  /**
   * Pure sealing step of acr-tls-write: seal any owed or budget KeyUpdate and then data from off in records of at
   * most 16 KiB, at most 4 records per batch, as (state off sealed-records-newest-first); nil once a sequence is
   * exhausted. Rotation happens before a key would protect its record budget, so no key exceeds it.
   */
  // local
  function tlsSealBatch(c: TLSConnection, data: string, off: bigint, acc: readonly string[], n: bigint): [TLSConnection, bigint, readonly string[]] | null {
    if ((n >= 4n)) {
      return [c, off, acc];
    } else if ((al_truthy(tlsUpdateOwed(c)) || ((off < al_len(data)) && al_truthy(tlsTxAtLimit(c))))) {
      const ku = tlsSealKu(c, null);
      if ((ku === null)) {
        return null;
      } else {
        return tlsSealBatch(head(ku), data, off, cons(tail(ku), acc), al_wrap((n + 1n)));
      }
    } else if ((off < al_len(data))) {
      const end = tlsChunkEnd(data, off);
      const rec = tlsSealTx(c, 23n, al_sub(data, off, end));
      if ((rec === null)) {
        return null;
      } else {
        return tlsSealBatch(tlsUpdateSeq(c, tlsconnectionClient(c), tlsSeqNext(tlsWriteSeq(c))), data, end, cons(rec, acc), al_wrap((n + 1n)));
      }
    } else {
      return [c, off, acc];
    }
  }

  /**
   * Seal and write batches until data is sent. The transmit lane is already claimed, so only this call can seal
   * these sequence numbers; a failed write is terminal (wiping all slots on c and any rotated successor before closing).
   */
  // local
  /** @caps !io */
  function tlsWriteLoop(c: TLSConnection, data: string, off: bigint, deadline: bigint): TLSConnection | null {
    const b = tlsSealBatch(c, data, off, null, 0n);
    if ((b === null)) {
      return tlsAbortConnBang(c);
    } else if ((!(al_truthy(tlsFlush(c, al_at(b, 2n), deadline))))) {
      tlsWipeConnSlotsBang(al_at(b, 0n));
      return tlsAbortConnBang(c);
    } else if ((al_at(b, 1n) >= al_len(data))) {
      return al_at(b, 0n);
    } else {
      return tlsWriteLoop(al_at(b, 0n), data, al_at(b, 1n), deadline);
    }
  }

  /**
   * Write application data, first sending any KeyUpdate the peer requested and rotating before a key reaches its
   * record limit (2^23 AES-128-GCM, 2^36 ChaCha20-Poly1305). Use only the returned state: nil for a stale or
   * handed-off state (the socket is left to its owner), and otherwise nil is terminal and closes the socket.
   */
  /** @caps !io */
  export function acrTlsWrite(conn: TLSConnection, data: string): TLSConnection | null {
    const c = tlsClaim(conn, 1n, null);
    if ((c === null)) {
      return null;
    } else {
      return tlsWriteLoop(c, data, 0n, -1n);
    }
  }

  /**
   * Write application data bounded by one absolute monotonic deadline (sys-time-ns / acr-monotonic-ns); a
   * deadline <= 0 or already reached fails closed instead of waiting indefinitely. Use only the returned state:
   * nil for a stale or handed-off state leaves the socket alone, otherwise nil is terminal and closes the socket.
   */
  /** @caps !io */
  export function acrTlsWriteDeadline(conn: TLSConnection, data: string, deadlineNs: bigint): TLSConnection | null {
    const c = tlsClaim(conn, 1n, null);
    if ((c === null)) {
      return null;
    } else if (((deadlineNs <= 0n) || (tlsMsLeft(deadlineNs) === 0n))) {
      return tlsAbortConnBang(c);
    } else {
      return tlsWriteLoop(c, data, 0n, deadlineNs);
    }
  }

  /**
   * Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
   * Use only the returned state; nil as for acr-tls-write.
   */
  /** @caps !io */
  export function acrTlsKeyUpdate(conn: TLSConnection, requestPeer: boolean): TLSConnection | null {
    const c = tlsClaim(conn, 1n, null);
    if ((c === null)) {
      return null;
    } else {
      const ku = tlsSealKu(c, requestPeer);
      if ((ku === null)) {
        return tlsAbortConnBang(c);
      } else if (al_truthy(tlsFlush(c, [tail(ku)], -1n))) {
        return head(ku);
      } else {
        tlsWipeConnSlotsBang(head(ku));
        return tlsAbortConnBang(c);
      }
    }
  }

  /** Atomically retire both directions of the original socket owner. A stale handoff has no side effects. */
  /** @caps !io */
  export function acrTlsHandoff(conn: TLSConnection): TLSConnection | null {
    return tlsClaim(conn, 0n, true);
  }

  /**
   * Consume the original state and create write-only and read-only owners for the WSS actor pair.
   * One CAS retires the original epoch and enables both lanes without losing buffered input or sequences.
   * Each lane receives strictly its own direction's SecretSlots (zeroing the peer lane's slots) so wipes never race.
   */
  /** @caps !io */
  export function acrTlsHandoffDuplex(conn: TLSConnection): [TLSConnection, TLSConnection] | null {
    const m = tlsconnectionMeta(conn);
    if (((tlsconnmetaLane(m) === 0n) &&
      al_truthy(acrTcpOwnerCas(tlsconnectionFd(conn), 0n, tlsconnmetaEpoch(m), -2n)))) {
      const cli = tlsconnectionClient(conn);
      const mTx0 = (
        al_truthy(cli)
          ? tlsconnmetaWithSSecSlot(tlsconnmetaWithSKeySlot(m, 0n), 0n)
          : tlsconnmetaWithCSecSlot(tlsconnmetaWithCKeySlot(m, 0n), 0n)
      );
      const mRx0 = (
        al_truthy(cli)
          ? tlsconnmetaWithCSecSlot(tlsconnmetaWithCKeySlot(m, 0n), 0n)
          : tlsconnmetaWithSSecSlot(tlsconnmetaWithSKeySlot(m, 0n), 0n)
      );
      return cons(
        tlsconnectionWithMeta(conn, tlsconnmetaWithEpoch(tlsconnmetaWithLane(mTx0, 1n), -2n)),
        tlsconnectionWithMeta(
          conn,
          tlsconnmetaWithUpdateOwed(tlsconnmetaWithEpoch(tlsconnmetaWithLane(mRx0, 2n), 0n), null)
        )
      );
    } else {
      return null;
    }
  }

  /** Whether a record with sequence seq may still be opened under receive key rkey (RFC 8446 5.5 receive budget). */
  // local
  function tlsRxBudgetOk(seq: Word64, rkey: string): boolean {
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
  function tlsLimitSelfCheck(): boolean {
    const k = zeroBytes(16n);
    const iv = zeroBytes(12n);
    const sec = zeroBytes(32n);
    const lim = tlsRecordLimit(16n, null);
    const seq = makeWord64(0n, al_wrap((lim - 1n)));
    const conn = makeTlsconnection(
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
      makeTlsconnmeta(null, 4865n, "", "", "", 0n, 0n, 0n, null, "", "", "", 0n, 0n, 0n, 0n, 0n, 0n)
    );
    const b = tlsSealBatch(conn, "hi", 0n, null, 0n);
    const recs = ((b === null) ? null : reverse(al_at(b, 2n)));
    const ku = (
      (recs === null)
        ? null
        : tlsAeadDecrypt(k, tlsNonce(iv, seq), al_sub(head(recs), 0n, 5n), al_sub(head(recs), 5n, al_len(head(recs))))
    );
    const b2 = tlsSealBatch(tlsUpdateSeq(conn, true, makeWord64(0n, al_wrap((lim - 2n)))), "hi", 0n, null, 0n);
    const ck = zeroBytes(32n);
    const cc = makeTlsconnection(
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
      makeTlsconnmeta(null, 4867n, "", "", "", 0n, 0n, 0n, null, "", "", "", 0n, 0n, 0n, 0n, 0n, 0n)
    );
    return (
      (!(b === null))
        ? (
          (al_len(recs) === 2n)
            ? (
              al_equal(ku, (bytesByte(24n) + bytesU24Be(1n) + bytesByte(0n) + bytesByte(22n)))
                ? (
                  al_equal(tlsconnectionCSecret(al_at(b, 0n)), hkdfExpandLabel(sec, "traffic upd", "", 32n))
                    ? (
                      al_equal(word64Be(tlsconnectionCSeq(al_at(b, 0n))), word64Be(makeWord64(0n, 1n)))
                        ? (
                          (!(b2 === null))
                            ? (
                              (al_len(al_at(b2, 2n)) === 1n)
                                ? (
                                  al_truthy(tlsScrubbedP(acrTlsScrub(conn)))
                                    ? (
                                      (!al_truthy(tlsTxAtLimit(cc)))
                                        ? (
                                          al_truthy(tlsTxAtLimit(tlsUpdateSeq(cc, true, makeWord64(15n, 4294967295n))))
                                            ? (
                                              al_truthy(tlsRxBudgetOk(makeWord64(0n, al_wrap((tlsRecordLimit(16n, true) - 1n))), k))
                                                ? (
                                                  al_bool((!(al_truthy(tlsRxBudgetOk(makeWord64(0n, tlsRecordLimit(16n, true)), k))))) &&
                                                  al_bool((!(al_truthy(tlsRxBudgetOk(makeWord64(16n, 0n), ck)))))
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
  export function acrTlsReadAhead(conn: TLSConnection): string {
    const m = tlsconnectionMeta(conn);
    const b = tlsconnmetaRbuf(m);
    return al_sub(b, tlsconnmetaRoff(m), al_len(b));
  }

  /**
   * RFC 8446 5.5 per-key record budget for a key of key-len bytes: the transmit rotation point (rx nil) or the
   * receive rejection point (rx t), shared with the split-direction actors of lib/acr_grpc_tls.aln.
   */
  export function acrTlsRecordLimit(keyLen: bigint, rx: boolean): bigint {
    return tlsRecordLimit(keyLen, rx);
  }

  /** Capture a validated NewSessionTicket into client connection metadata (rejecting lifetime > 604800). */
  // local
  function tlsPhCaptureTicket(c: TLSConnection, m: string, nowNs: bigint): TLSConnection | null {
    if ((!al_truthy(tlsTicketOk(m)))) {
      return null;
    } else {
      const life = bytesU32beAt(m, 4n);
      if ((life > tlsPskMaxLifetime())) {
        return null;
      } else {
        const meta = tlsconnectionMeta(c);
        const rms = tlsconnmetaResSecret(meta);
        const recvSec = tlsAnchoredNowSec(tlsconnmetaTicketEpoch(meta), tlsconnmetaTicketBaseNs(meta), nowNs);
        if ((al_equal(rms, "") || (recvSec <= 0n))) {
          return c;
        } else {
          const tkt = tlsPskParseNst(
            m,
            rms,
            tlsconnmetaCipher(meta),
            tlsconnmetaAlpn(meta),
            tlsconnmetaPeerCert(meta),
            recvSec
          );
          if ((tkt === null)) {
            return c;
          } else {
            return tlsconnectionWithMeta(
              c,
              tlsconnmetaWithTicket(meta, (tlsconnmetaTicketScope(meta) + tlsPskEncodeClientTicket(tkt)))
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
  function tlsPhApply(c: TLSConnection, msgs: readonly string[], aligned: boolean, nowNs: bigint): TLSConnection | null {
    if ((msgs === null)) {
      return c;
    } else {
      const m = head(msgs);
      if ((al_at(m, 0n) === 4n)) {
        const c1 = tlsPhCaptureTicket(c, m, nowNs);
        if ((c1 === null)) {
          return null;
        } else {
          return tlsPhApply(c1, tail(msgs), aligned, nowNs);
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
  /** @caps (!io !e) */
  function tlsReadLoop<R>(conn: TLSConnection, deadline: bigint, pend: readonly string[], have: bigint, want: bigint, budget: bigint, notify: (() => boolean)): [TLSConnection, R] | null {
    const client = tlsconnectionClient(conn);
    const m = tlsconnectionMeta(conn);
    const seq = (al_truthy(client) ? tlsconnectionSSeq(conn) : tlsconnectionCSeq(conn));
    const rslot = (al_truthy(client) ? tlsconnmetaSKeySlot(m) : tlsconnmetaCKeySlot(m));
    const rkey = (al_truthy(client) ? tlsconnectionSKey(conn) : tlsconnectionCKey(conn));
    const rklen = tlsDirKlen(conn, al_bool((!al_truthy(client))));
    if (((budget <= 0n) ||
      (!(al_truthy(tlsSeqOk(seq)) && (tlsSeqCount(seq) < tlsRecordLimit(rklen, true)))))) {
      return null;
    } else {
      const rr = tlsBufRecord(tlsconnectionFd(conn), tlsconnmetaRbuf(m), tlsconnmetaRoff(m), deadline);
      const rec = ((rr === null) ? null : al_at(rr, 0n));
      const riv = (al_truthy(client) ? tlsconnectionSIv(conn) : tlsconnectionCIv(conn));
      const dec = ((rec === null) ? null : ((rslot > 0n) ? tlsDecryptRecordSlot(rec, tlsconnmetaCipher(m), rslot, riv, seq) : tlsDecryptRecord(rec, rkey, riv, seq)));
      if ((dec === null)) {
        return null;
      } else {
        const ct = head(dec);
        const body = tail(dec);
        const c1 = tlsUpdateSeq(conn, al_bool((!al_truthy(client))), tlsSeqNext(seq));
        const m1 = tlsconnmetaWithRbuf(tlsconnectionMeta(c1), ((rr === null) ? "" : al_at(rr, 1n)));
        const next = tlsconnectionWithMeta(c1, tlsconnmetaWithRoff(m1, ((rr === null) ? 0n : al_at(rr, 2n))));
        if ((ct === 22n)) {
          const sp = tlsPhSplit(body, 0n, pend, have, want, null, client);
          if ((sp === null)) {
            return null;
          } else {
            const c2 = tlsPhApply(next, al_at(sp, 0n), al_bool((al_at(sp, 2n) === 0n)), sysTimeNs());
            if ((c2 === null)) {
              return null;
            } else {
              const m2 = tlsconnectionMeta(c2);
              const signal = ((tlsconnmetaLane(m2) === 2n) ? tlsconnmetaUpdateOwed(m2) : null);
              const ready = (al_truthy(signal) ? tlsconnectionWithMeta(c2, tlsconnmetaWithUpdateOwed(m2, null)) : c2);
              if ((al_truthy(signal) && (!al_truthy(notify())))) {
                tlsWipeConnSlotsBang(ready);
                return null;
              } else {
                const res = tlsReadLoop(ready, deadline, al_at(sp, 1n), al_at(sp, 2n), al_at(sp, 3n), al_wrap((budget - 1n)), notify);
                if ((res === null)) {
                  tlsWipeConnSlotsBang(ready);
                  return null;
                } else {
                  return res;
                }
              }
            }
          }
        } else if ((!(have === 0n))) {
          return null;
        } else if (((ct === 23n) ||
          ((ct === 21n) && (al_len(body) === 2n) && (al_at(body, 0n) === 1n) && (al_at(body, 1n) === 0n)))) {
          if (((!(ct === 23n)) && (tlsconnmetaLane(tlsconnectionMeta(next)) === 2n))) {
            tlsWipeConnSlotsBang(next);
          }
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
  /** @caps !io */
  function tlsFillLoop(fd: bigint, have: bigint, need: bigint, deadline: bigint, acc: readonly string[]): string | null {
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
        return tlsFillLoop(fd, al_wrap((have + al_len(c))), need, deadline, cons(c, acc));
      }
    }
  }

  /** Read-ahead buffer buf extended to at least need bytes. */
  // local
  /** @caps !io */
  function tlsFill(fd: bigint, buf: string, need: bigint, deadline: bigint): string | null {
    if ((al_len(buf) >= need)) {
      return buf;
    } else if ((al_len(buf) === 0n)) {
      return tlsFillLoop(fd, 0n, need, deadline, null);
    } else {
      return tlsFillLoop(fd, al_len(buf), need, deadline, [buf]);
    }
  }

  /** The read-ahead bytes buf[off..] extended to at least need bytes (from offset 0 once anything is read). */
  // local
  /** @caps !io */
  function tlsFillAt(fd: bigint, buf: string, off: bigint, need: bigint, deadline: bigint): string | null {
    return tlsFill(fd, ((off === 0n) ? buf : al_sub(buf, off, al_len(buf))), need, deadline);
  }

  /**
   * Slice one bounded record out of the read-ahead bytes buf[off..], reading only what is missing, and return it with
   * the buffer and offset of the bytes after it: queued small records cost one socket read between them instead of
   * two per record, and slicing never copies the unread tail.
   */
  // local
  /** @caps !io @ensures al_truthy(tuple(tlsrecord, str, i64)) */
  function tlsBufRecord(fd: bigint, buf: string, off: bigint, deadline: bigint): P {
    const ok5 = al_bool((al_wrap((al_len(buf) - off)) >= 5n));
    const b0 = (al_truthy(ok5) ? buf : tlsFillAt(fd, buf, off, 5n, deadline));
    const b: string = ((b0 === null) ? "" : b0);
    const o = (al_truthy(ok5) ? off : 0n);
    const hdr = ((b0 === null) ? "" : al_sub(b, o, al_wrap((o + 5n))));
    if ((!al_truthy(tlsRecordHeaderOk(hdr)))) {
      return null;
    } else {
      const n = al_wrap((5n + u16BeAt(hdr, 3n)));
      const okb = al_bool((al_wrap((al_len(b) - o)) >= n));
      const all = (al_truthy(okb) ? b : tlsFillAt(fd, b, o, n, deadline));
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
      makeTlsconnmeta(null, 4867n, "", "", "", 0n, 0n, 0n, null, "", "", "", 0n, 0n, 0n, 0n, 0n, 0n)
    );
    const ku = (bytesByte(24n) + bytesU24Be(1n) + bytesByte(1n));
    const nst = (bytesByte(4n) + bytesU24Be(15n) + bytesU32Be(3600n) + bytesU32Be(0n) + bytesByte(1n) + "a" + bytesU16Be(1n) + "b" + bytesU16Be(0n));
    const both = tlsPhSplit((nst + ku), 0n, null, 0n, -1n, null, true);
    const rot = (
      (both === null)
        ? null
        : tlsPhApply(conn, al_at(both, 0n), al_bool((al_at(both, 2n) === 0n)), 0n)
    );
    const half = tlsPhSplit(al_sub(ku, 0n, 2n), 0n, null, 0n, -1n, null, true);
    const rest = (
      (half === null)
        ? null
        : tlsPhSplit(al_sub(ku, 2n, 5n), 0n, al_at(half, 1n), al_at(half, 2n), al_at(half, 3n), null, true)
    );
    const late = tlsPhSplit((ku + nst), 0n, null, 0n, -1n, null, true);
    const anc = tlsClientInstallTicketContext(makeTlsconnection(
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
      makeTlsconnmeta(null, 4867n, "", "", "", 0n, 0n, 0n, null, sec, "", "", 0n, 0n, 0n, 0n, 0n, 0n)
    ), sec, 1796577727n, 27842997000000n);
    const cap0 = tlsPhApply(anc, [nst], true, 27843017000000n);
    const tkt0 = ((cap0 === null) ? "" : acrTlsTakeTicket(cap0));
    const cap1 = tlsPhApply(anc, [nst], true, 27844017000000n);
    const tkt1 = ((cap1 === null) ? "" : acrTlsTakeTicket(cap1));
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
                                            al_bool((tlsPhApply(conn, al_at(late, 0n), true, 0n) === null)) &&
                                            (
                                              al_bool((tlsPhApply(conn, [(bytesByte(24n) + bytesU24Be(1n) + bytesByte(2n))], true, 0n) === null)) &&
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

  /** Spend the RX state before opening records. Failed claimed reads wipe slots & close; rejected claims leave socket alone. */
  // local
  /** @caps (!io !e) */
  function tlsReadOwned<R>(conn: TLSConnection, timeoutMs: bigint, notify: (() => boolean)): [TLSConnection, R] | null {
    const c = tlsClaim(conn, 2n, null);
    if ((c === null)) {
      return null;
    } else {
      const result = tlsReadLoop(c, tlsDeadline(timeoutMs), null, 0n, -1n, 32n, notify);
      if ((result === null)) {
        return tlsAbortConnBang(c);
      } else {
        return result;
      }
    }
  }

  /**
   * Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
   * Unsplittable or stale state leaves the socket untouched; a claimed failed read closes it.
   */
  /** @caps !io */
  export function acrTlsRead<R>(conn: TLSConnection, timeoutMs: bigint): [TLSConnection, R] | null {
    if ((tlsconnmetaLane(tlsconnectionMeta(conn)) === 0n)) {
      return tlsReadOwned(conn, timeoutMs, (() => {
        return true;
      }));
    } else {
      return null;
    }
  }

  /** Read only from a duplex RX owner, notifying the writer as soon as an authenticated update is requested. */
  /** @caps (!io !e) */
  export function acrTlsReadDuplex<R>(conn: TLSConnection, timeoutMs: bigint, notify: (() => boolean)): [TLSConnection, R] | null {
    if ((tlsconnmetaLane(tlsconnectionMeta(conn)) === 2n)) {
      return tlsReadOwned(conn, timeoutMs, notify);
    } else {
      return null;
    }
  }

  /** Seal and flush the terminal alert from a state whose epoch has already been retired. */
  // local
  /** @caps !io */
  function tlsSendClose(c: TLSConnection): boolean {
    const rec = tlsSealTx(c, 21n, bytesU16Be(256n));
    return ((!(rec === null)) ? tlsFlush(c, [rec], -1n) : null);
  }

  /** Wipe all live SecretSlots on conn (idempotent no-op for already-wiped or 0 slots). */
  // local
  function tlsWipeConnSlotsBang(c: TLSConnection): boolean {
    const m = tlsconnectionMeta(c);
    return tlsSlotWipeAllBang(
      tlsconnmetaCKeySlot(m),
      tlsconnmetaSKeySlot(m),
      tlsconnmetaCSecSlot(m),
      tlsconnmetaSSecSlot(m)
    );
  }

  /** Wipe all live SecretSlots on conn and abort the underlying socket, returning nil. */
  // local
  /** @caps !io */
  function tlsAbortConnBang<A>(c: TLSConnection): A | null {
    tlsWipeConnSlotsBang(c);
    return tlsAbort(tlsconnectionFd(c));
  }

  /** Export cipher and live SecretSlot handles #(cipher c-key-slot s-key-slot c-sec-slot s-sec-slot) for acr_grpc_tls. */
  export function acrTlsDirSlots(conn: TLSConnection): [bigint, bigint, bigint, bigint, bigint] {
    const m = tlsconnectionMeta(conn);
    return [
      tlsconnmetaCipher(m),
      tlsconnmetaCKeySlot(m),
      tlsconnmetaSKeySlot(m),
      tlsconnmetaCSecSlot(m),
      tlsconnmetaSSecSlot(m)
    ];
  }

  /** Wipe all live SecretSlots on c1 only when a rotation allocated distinct slot handles from c0. */
  // local
  function tlsWipeIfRotatedBang(c1: TLSConnection, c0: TLSConnection): boolean {
    const m1 = tlsconnectionMeta(c1);
    const m0 = tlsconnectionMeta(c0);
    if (((tlsconnmetaCKeySlot(m1) === tlsconnmetaCKeySlot(m0)) &&
      (tlsconnmetaSKeySlot(m1) === tlsconnmetaSKeySlot(m0)) &&
      (tlsconnmetaCSecSlot(m1) === tlsconnmetaCSecSlot(m0)) &&
      (tlsconnmetaSSecSlot(m1) === tlsconnmetaSSecSlot(m0)))) {
      return true;
    } else {
      return tlsWipeConnSlotsBang(c1);
    }
  }

  /** Seal and write data batches, coalescing close_notify into the final socket write, then wipe all live SecretSlots. */
  // local
  /** @caps !io */
  function tlsWriteCloseLoop(c: TLSConnection, data: string, off: bigint): boolean {
    const b = tlsSealBatch(c, data, off, null, 0n);
    if ((b === null)) {
      tlsAbortConnBang(c);
      return null;
    } else {
      const c1 = al_at(b, 0n);
      const nextOff = al_at(b, 1n);
      const recs = al_at(b, 2n);
      if ((nextOff < al_len(data))) {
        if (al_truthy(tlsFlush(c, recs, -1n))) {
          return tlsWriteCloseLoop(c1, data, nextOff);
        } else {
          tlsWipeIfRotatedBang(c1, c);
          tlsAbortConnBang(c);
          return null;
        }
      } else {
        const rot = tlsTxAtLimit(c1);
        const ku = (al_truthy(rot) ? tlsSealKu(c1, null) : null);
        const c3 = (al_truthy(rot) ? ((ku === null) ? null : head(ku)) : c1);
        const recs1 = (al_truthy(rot) ? ((ku === null) ? null : cons(tail(ku), recs)) : recs);
        const cn = ((c3 === null) ? null : tlsSealTx(c3, 21n, bytesU16Be(256n)));
        const ok = ((!(cn === null)) ? tlsFlush(c, cons(cn, recs1), -1n) : null);
        tlsWipeConnSlotsBang(c);
        tlsWipeIfRotatedBang(c1, c);
        if ((al_truthy(rot) && (!(c3 === null)))) {
          tlsWipeIfRotatedBang(c3, c1);
        }
        if (al_truthy(ok)) {
          return true;
        } else {
          tlsAbort(tlsconnectionFd(c));
          return null;
        }
      }
    }
  }

  /**
   * Atomically retire TLS state, write data and close_notify in one flush, and deterministically wipe all SecretSlots.
   * Returns nil without touching the socket if conn was already spent by a stream or handoff.
   */
  /** @caps !io */
  export function acrTlsWriteAndCloseNotify(conn: TLSConnection, data: string): boolean {
    const c = tlsClaim(conn, 1n, true);
    if ((c === null)) {
      return null;
    } else {
      return tlsWriteCloseLoop(c, data, 0n);
    }
  }

  /** Consume TLS state, send close_notify, and deterministically wipe all live SecretSlots. */
  /** @caps !io */
  export function acrTlsCloseNotify(conn: TLSConnection): boolean {
    const c = tlsClaim(conn, 1n, true);
    if ((c === null)) {
      return null;
    } else {
      const ok = tlsSendClose(c);
      tlsWipeConnSlotsBang(c);
      if (al_truthy(ok)) {
        return true;
      } else {
        tlsAbort(tlsconnectionFd(c));
        return null;
      }
    }
  }

  /** Consume the live state, send close_notify when possible, wipe all live SecretSlots, and release the socket once. */
  /** @caps !io */
  export function acrTlsClose(conn: TLSConnection): boolean {
    const c = tlsClaim(conn, 1n, true);
    if ((c === null)) {
      return null;
    } else {
      tlsSendClose(c);
      tlsWipeConnSlotsBang(c);
      return acrTcpClose(tlsconnectionFd(c));
    }
  }

  /** Deterministically wipe all SecretSlots and return a scrubbed handle with empty strings and retired fd/epoch. */
  export function acrTlsScrub(conn: TLSConnection): TLSConnection {
    const _w = tlsWipeConnSlotsBang(conn);
    const m = tlsconnectionMeta(conn);
    return makeTlsconnection(
      -1n,
      tlsconnectionClient(conn),
      "",
      "",
      "",
      "",
      tlsSeqZero(),
      tlsSeqZero(),
      "",
      "",
      makeTlsconnmeta(
        null,
        tlsconnmetaCipher(m),
        tlsconnmetaAlpn(m),
        tlsconnmetaPeerCert(m),
        "",
        0n,
        -1n,
        0n,
        tlsconnmetaResumed(m),
        "",
        "",
        "",
        0n,
        0n,
        0n,
        0n,
        0n,
        0n
      )
    );
  }

  /** True when an acr-tls-scrub result holds no key, IV, secret, ticket or read-ahead and a retired fd and epoch. */
  // local
  function tlsScrubbedP(c: TLSConnection): boolean {
    const m = tlsconnectionMeta(c);
    return (
      al_bool((tlsconnectionFd(c) === -1n)) &&
      (
        al_bool((tlsconnmetaEpoch(m) === -1n)) &&
        al_equal((tlsconnectionCKey(c) + tlsconnectionCIv(c) + tlsconnectionSKey(c) + tlsconnectionSIv(c) + tlsconnectionCSecret(c) + tlsconnectionSSecret(c) + tlsconnmetaResSecret(m) + tlsconnmetaTicket(m) + tlsconnmetaRbuf(m)), "")
      )
    );
  }

  /** Live client and server application traffic secrets and resumption secret, concatenated (for SecretBuf vaults). */
  export function acrTlsSessionSecrets(conn: TLSConnection): string {
    return (tlsconnectionCSecret(conn) + tlsconnectionSSecret(conn) + tlsconnmetaResSecret(tlsconnectionMeta(conn)));
  }

  /** acr-tls-close, then return the scrubbed handle for the caller to rebind (the close result is not kept). */
  /** @caps !io */
  export function acrTlsCloseScrub(conn: TLSConnection): TLSConnection {
    const _c = acrTlsClose(conn);
    return acrTlsScrub(conn);
  }

  /**
   * Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256), 4866 (TLS_AES_256_GCM_SHA384) or
   * 4867 (TLS_CHACHA20_POLY1305_SHA256).
   */
  export function acrTlsCipher(conn: TLSConnection): bigint {
    return tlsconnmetaCipher(tlsconnectionMeta(conn));
  }

  /** Negotiated ALPN protocol, or "" when none was agreed. */
  export function acrTlsAlpn(conn: TLSConnection): string {
    return tlsconnmetaAlpn(tlsconnectionMeta(conn));
  }

  /** Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response. */
  export function acrTlsUpdateOwed(conn: TLSConnection): boolean {
    return tlsUpdateOwed(conn);
  }

  /**
   * DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
   * verified client certificate on an mTLS server connection, or "" when the peer sent none.
   */
  export function acrTlsPeerCert(conn: TLSConnection): string {
    return tlsconnmetaPeerCert(tlsconnectionMeta(conn));
  }

  /** Whether this connection was resumed via RFC 8446 TLS 1.3 PSK (psk_dhe_ke). */
  export function acrTlsResumed(conn: TLSConnection): boolean {
    return tlsconnmetaResumed(tlsconnectionMeta(conn));
  }

  /**
   * Latest serialized NewSessionTicket and its resumption secret, or "" if absent.
   * Keep it in trusted confidential storage and reuse only via 'session-ticket.
   */
  export function acrTlsTakeTicket(conn: TLSConnection): string {
    return tlsconnmetaTicket(tlsconnectionMeta(conn));
  }

  /** Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper. */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function httpsConnActor<R>(fd: bigint, certDer: string, privSeed: string, handler: ((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>), reaper: Pid<Tlshttpsreapermsg>): boolean {
    acrHttpsHandleConn(fd, certDer, privSeed, handler);
    {
      const me: Pid<Httpsworkermsg> = self();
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
  function httpsReaper<R>(certDer: string, privSeed: string, handler: ((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>), active: ReadonlyMap<Pid<Httpsworkermsg>, bigint>, stopping: boolean): boolean {
    if ((al_truthy(stopping) && (al_len(active) === 0n))) {
      return true;
    } else {
      const msg = recv();
      if ((pairp(msg) && al_eq(head(msg), sym("accept")))) {
        const fd = nth(1n, msg);
        const me: Pid<Tlshttpsreapermsg> = self();
        const w: Pid<Httpsworkermsg> = spawn(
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
          acrTcpClose((active.get(nth(1n, msg)) ?? null));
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
          return new Map<any, any>([[sym("lfd"), lfd], [sym("port"), p]]);
        }
        return null;
      }
    }
  }

  /** Get HTTPS server port. */
  export function acrHttpsPort(handle: ReadonlyMap<string, bigint>): bigint {
    return (handle.get(sym("port")) ?? null);
  }

  /** Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper. */
  /** @caps (!io !actors) */
  export function acrHttpsStop(handle: ReadonlyMap<string, bigint>): boolean {
    acrTcpClose((handle.get(sym("lfd")) ?? null));
    return true;
  }

  /**
   * Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
   * Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
   * Application Data records are tolerated, so an empty-record peer fails fast.
   */
  // local
  /** @caps !io */
  function acrHttpsReadReqLoop(conn: TLSConnection, deadline: bigint, acc: Httpacc, maxLen: bigint, remEmpty: bigint): [TLSConnection, string] | null {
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

  /** Make an HTTPS GET request authenticated by the system CA bundle and the host identity (see acr-tls-connect). */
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

  /**
   * Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
   * linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
   */
  // local
  /** @caps !io */
  function acrHttpsReadLoop(conn: TLSConnection, deadline: bigint, acc: Httpacc, maxLen: bigint, remEmpty: bigint): [TLSConnection, string] | null {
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
   * Internal HTTPS request implementation: Ed25519 pubkey pinning, else system CA trust. timeout-ms bounds the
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

  /**
   * Make an HTTPS request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
   * Returns the verified response body or nil.
   */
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

