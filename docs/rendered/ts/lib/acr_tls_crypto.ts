// [Alien pure view (ts) | 70 fns, 2 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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

import * as crypto_scalar25519 from "./crypto_scalar25519";

import * as r from "./result";

import * as x509c from "./x509_crypto";

export namespace acr_tls_crypto {
  // export: bytes-ct-eq, ascii-lower-byte, bytes-xor, bytes-u16-be, bytes-u24-be, bytes-u32-be, word64, make-word64, word64-hi, word64-lo, word64-be, u16-be-at, u24-be-at, decimal-to-le32, le32-decimal, u32, zero-bytes, tls-cipher-key-len, tls-cipher-hash-len, tls-hash, tls-th, tls-hmac, tls-traffic-key, tls-traffic-iv, tls-key-cipher, hkdf-extract-impl, hkdf-expand-impl, hkdf-expand-label-impl, derive-secret-impl, zero-key, hkdf-extract-h, hkdf-expand-label-h, derive-secret-h, sha384-impl, hmac-sha384-impl, tls13-derive-hs-secrets, tls13-derive-app-secrets, tls13-finished-verify, word64-add, sha512-impl, ed-expand-secret, ed-hash-to-scalar, p256-decode-public, ecdsa-p256-verify-impl, p256-scalar-ok, ecdsa-p256-public-key-impl, ecdsa-p256-sign-impl, mgf1-h, mgf1-sha256, rsa-pss-sha256-verify-impl, rsa-pkcs1-sha256-verify-impl, der-wrap, der-seq, der-bitstring, ed25519-oid, p256point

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
  export function bytesCtEq(a: string, b: string): boolean {
    const na = al_len(a);
    const nb = al_len(b);
    if ((!(na === nb))) {
      return null;
    } else {
      return bytesCtEqLoop(a, b, 0n, na, 0n);
    }
  }

  /** Lowercase one ASCII byte while leaving nonletters unchanged. */
  export function asciiLowerByte(c: bigint): bigint {
    if (((c >= 65n) && (c <= 90n))) {
      return al_wrap((c + 32n));
    } else {
      return c;
    }
  }

  /** XOR equal-length byte strings into sb without secret-indexed table lookups. */
  // local
  /** @unique sb: !strbuf */
  function bytesXorLoop(a: string, b: string, i: bigint, n: bigint, sb: Strbuf): string {
    if ((i >= n)) {
      return strbufToStr(sb);
    } else {
      return bytesXorLoop(a, b, al_wrap((i + 1n)), n, strbufPushByteBang(sb, (al_at(a, i) ^ al_at(b, i))));
    }
  }

  /** XOR equal-length byte strings for the per-record nonce. */
  export function bytesXor(a: string, b: string): string {
    const n = al_len(a);
    return bytesXorLoop(a, b, 0n, n, strbufNew(n));
  }

  /** Encode 16-bit big-endian. */
  export function bytesU16Be(v: bigint): string {
    return (bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
  }

  /** Encode 24-bit big-endian. */
  export function bytesU24Be(v: bigint): string {
    return (bytesByte(((v >> 16n) & 255n)) + bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
  }

  /** Serialize an unsigned 32-bit word without shifting BigInts. */
  export function bytesU32Be(v: bigint): string {
    return (bytesByte((v >> 24n)) + bytesByte((v >> 16n)) + bytesByte((v >> 8n)) + bytesByte(v));
  }

  /** Represent an unsigned 64-bit word as two independent fixnum lanes. */
  export interface Word64 {
    readonly hi: bigint;
    readonly lo: bigint;
  }

  /** Serialize the two lanes most-significant first, including values beyond the fixnum range. */
  export function word64Be(v: Word64): string {
    return (bytesU32Be(word64Hi(v)) + bytesU32Be(word64Lo(v)));
  }

  /** Read 16-bit big-endian from string. */
  export function u16BeAt(s: string, i: bigint): bigint {
    return bytesU16beAt(s, i);
  }

  /** Read 24-bit big-endian from string. */
  export function u24BeAt(s: string, i: bigint): bigint {
    return (al_wrap((al_at(s, i) << 16n)) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 8n)) | al_at(s, al_wrap((i + 2n)))));
  }

  /**
   * Encode the exact integer written in decimal text as 32 little-endian bytes, for public constants in self-checks
   * (strict typing has no BigInt type; secret Ed25519 scalars use crypto_scalar25519 instead).
   */
  export function decimalToLe32(dec: string): string {
    const number = al_int(dec);
    const radix = 18446744073709551616n;
    const hi = al_div(number, radix);
    const hi2 = al_div(hi, radix);
    return (bytesU64(al_mod(number, radix)) + bytesU64(al_mod(hi, radix)) + bytesU64(al_mod(hi2, radix)) + bytesU64(al_div(hi2, radix)));
  }

  /** Decode four exact little-endian words as decimal text, without introducing a fixnum guard on the value. */
  export function le32Decimal(input: string): string {
    const radix = 18446744073709551616n;
    return al_str((bytesU64At(input, 0n) + (radix * (bytesU64At(input, 8n) + (radix * (bytesU64At(input, 16n) + (radix * bytesU64At(input, 24n))))))));
  }

  /** Mask a fixnum to the low 32 bits. */
  export function u32(x: bigint): bigint {
    return (x & 4294967295n);
  }

  /** Fill n zero bytes into an exact-sized affine strbuf (CT-clean, zero bytes-u64 or sub calls). */
  // local
  /** @unique sb: !strbuf */
  function zeroBytesLoop(n: bigint, sb: Strbuf): string {
    if ((n <= 0n)) {
      return strbufToStr(sb);
    } else if ((n >= 4n)) {
      return zeroBytesLoop(al_wrap((n - 4n)), strbufPushU32Bang(sb, 0n));
    } else {
      return zeroBytesLoop(al_wrap((n - 1n)), strbufPushByteBang(sb, 0n));
    }
  }

  /** Build the zero padding bytes needed by HKDF, SHA-512 and AEAD. */
  export function zeroBytes(n: bigint): string {
    if ((n <= 0n)) {
      return "";
    } else {
      return zeroBytesLoop(n, strbufNew(n));
    }
  }

  /**
   * AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32
   * (TLS_AES_256_GCM_SHA384 0x1302 and TLS_CHACHA20_POLY1305_SHA256 0x1303).
   */
  export function tlsCipherKeyLen(cipher: bigint): bigint {
    if ((cipher === 4865n)) {
      return 16n;
    } else {
      return 32n;
    }
  }

  /** Hash.length of a suite's transcript hash and HKDF: 48 for TLS_AES_256_GCM_SHA384 (0x1302), else 32. */
  export function tlsCipherHashLen(cipher: bigint): bigint {
    if ((cipher === 4866n)) {
      return 48n;
    } else {
      return 32n;
    }
  }

  /** Hash msg with SHA-384 when hl is 48 and SHA-256 otherwise. */
  export function tlsHash(hl: bigint, msg: string): string {
    if ((hl === 48n)) {
      return sha384Impl(msg);
    } else {
      return sha256(msg);
    }
  }

  /** Transcript-Hash(msgs) under the negotiated suite's hash. */
  export function tlsTh(cipher: bigint, msgs: string): string {
    return tlsHash(tlsCipherHashLen(cipher), msgs);
  }

  /** HMAC with SHA-384 when hl is 48 and SHA-256 otherwise. */
  export function tlsHmac(hl: bigint, key: string, msg: string): string {
    if ((hl === 48n)) {
      return hmacSha384Impl(key, msg);
    } else {
      return hmacSha256(key, msg);
    }
  }

  /**
   * Record protection key from a traffic secret. An AES-256-GCM key carries one trailing 0x02 suite byte
   * (33 bytes), so record sealing and the RFC 8446 5.5 budget dispatch on key length alone:
   * 16 AES-128-GCM, 32 ChaCha20-Poly1305, 33 AES-256-GCM.
   */
  export function tlsTrafficKey(cipher: bigint, secret: string): string {
    const k = hkdfExpandLabelH(tlsCipherHashLen(cipher), secret, "key", "", tlsCipherKeyLen(cipher));
    if ((cipher === 4866n)) {
      return (k + bytesByte(2n));
    } else {
      return k;
    }
  }

  /** Record protection IV (12 bytes) from a traffic secret under the suite's hash. */
  export function tlsTrafficIv(cipher: bigint, secret: string): string {
    return hkdfExpandLabelH(tlsCipherHashLen(cipher), secret, "iv", "", 12n);
  }

  /** Suite of a record key as tls-traffic-key builds it: 16 bytes 0x1301, 33 bytes 0x1302, else 0x1303. */
  export function tlsKeyCipher(key: string): bigint {
    if ((al_len(key) === 16n)) {
      return 4865n;
    } else if ((al_len(key) === 33n)) {
      return 4866n;
    } else {
      return 4867n;
    }
  }

  /** HKDF-Extract(salt, ikm) = HMAC-Hash(salt, ikm) with the hl-byte hash. */
  export function hkdfExtractH(hl: bigint, salt: string, ikm: string): string {
    return tlsHmac(hl, salt, ikm);
  }

  /** HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm). */
  export function hkdfExtractImpl(salt: string, ikm: string): string {
    return hmacSha256(salt, ikm);
  }

  /** Derive HKDF blocks with a one-byte counter into an exact-sized affine strbuf (zero 1-byte sub interning). */
  // local
  /** @unique sb: !strbuf */
  function hkdfExpandLoop(hl: bigint, bsz: bigint, prk: string, info: string, n: bigint, done: bigint, i: bigint, prev: string, sb: Strbuf): string {
    if ((done >= n)) {
      return strbufToStr(sb);
    } else {
      const mb: Strbuf = strbufNew(al_wrap((al_wrap((al_len(prev) + al_len(info))) + 1n))); // !unique
      const mb_2: Strbuf = strbufPushStrBang(mb, prev); // !unique
      const mb_3: Strbuf = strbufPushStrBang(mb_2, info); // !unique
      const mb_4: Strbuf = strbufPushByteBang(mb_3, i); // !unique
      const block = tlsHmac(hl, prk, strbufToStr(mb_4));
      const rem = al_wrap((n - done));
      if ((rem >= bsz)) {
        const sb1: Strbuf = strbufPushStrBang(sb, block); // !unique
        return hkdfExpandLoop(hl, bsz, prk, info, n, al_wrap((done + bsz)), al_wrap((i + 1n)), block, sb1);
      } else {
        const sb1: Strbuf = strbufPushSliceBang(sb, block, 0n, rem); // !unique
        return strbufToStr(sb1);
      }
    }
  }

  /** Expand up to 255 hash blocks as required by RFC 5869 (stack-only native path for SHA-256, CT strbuf for SHA-384). */
  // local
  function hkdfExpandH(hl: bigint, prk: string, info: string, length: bigint): string {
    if ((!((hl === 32n) || (hl === 48n)))) {
      throw new Error("Invalid HKDF hash length");
    } else if (((length < 0n) || (length > al_wrap((255n * hl))))) {
      throw new Error("Invalid HKDF output length");
    } else if ((hl === 32n)) {
      return bytesHkdfSha256Expand(prk, info, length);
    } else {
      return hkdfExpandLoop(hl, hl, prk, info, length, 0n, 1n, "", strbufNew(length));
    }
  }

  /** Expand up to 255 SHA-256 blocks as required by RFC 5869 (stack-only native kernel). */
  export function hkdfExpandImpl(prk: string, info: string, length: bigint): string {
    if (((length < 0n) || (length > 8160n))) {
      throw new Error("Invalid HKDF output length");
    } else {
      return bytesHkdfSha256Expand(prk, info, length);
    }
  }

  /** Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding, with the hl-byte hash. */
  export function hkdfExpandLabelH(hl: bigint, secret: string, label: string, context: string, length: bigint): string {
    if ((!((hl === 32n) || (hl === 48n)))) {
      throw new Error("Invalid HKDF hash length");
    } else if ((al_equal(label, "") ||
      (al_len(label) > 249n) ||
      (al_len(context) > 255n) ||
      (length < 0n) ||
      (length > al_wrap((255n * hl))))) {
      throw new Error("Invalid TLS HKDF label or length");
    } else if ((hl === 32n)) {
      return bytesHkdfSha256ExpandLabel(secret, label, context, length);
    } else {
      const tlsLabel = ("tls13 " + label);
      const ib: Strbuf = strbufNew(al_wrap((4n + al_wrap((al_len(tlsLabel) + al_len(context)))))); // !unique
      const ib_2: Strbuf = strbufPushByteBang(ib, ((length >> 8n) & 255n)); // !unique
      const ib_3: Strbuf = strbufPushByteBang(ib_2, (length & 255n)); // !unique
      const ib_4: Strbuf = strbufPushByteBang(ib_3, al_len(tlsLabel)); // !unique
      const ib_5: Strbuf = strbufPushStrBang(ib_4, tlsLabel); // !unique
      const ib_6: Strbuf = strbufPushByteBang(ib_5, al_len(context)); // !unique
      const ib_7: Strbuf = strbufPushStrBang(ib_6, context); // !unique
      return hkdfExpandH(hl, secret, strbufToStr(ib_7), length);
    }
  }

  /** Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding (SHA-256, zero intermediate allocs). */
  export function hkdfExpandLabelImpl(secret: string, label: string, context: string, length: bigint): string {
    if ((al_equal(label, "") ||
      (al_len(label) > 249n) ||
      (al_len(context) > 255n) ||
      (length < 0n) ||
      (length > 8160n))) {
      throw new Error("Invalid TLS HKDF label or length");
    } else {
      return bytesHkdfSha256ExpandLabel(secret, label, context, length);
    }
  }

  /** Derive-Secret(secret, label, messages) for the hl-byte hash. */
  export function deriveSecretH(hl: bigint, secret: string, label: string, messages: string): string {
    return hkdfExpandLabelH(hl, secret, label, tlsHash(hl, messages), hl);
  }

  /** Derive-Secret for TLS 1.3 key schedule. */
  export function deriveSecretImpl(secret: string, label: string, messages: string): string {
    return deriveSecretH(32n, secret, label, messages);
  }

  /** 32 zero bytes for HKDF inputs. */
  export function zeroKey(): string {
    return zeroBytes(32n);
  }

  /** Derive TLS 1.3 handshake secrets; key-len is the suite AEAD key size (16 AES-128-GCM, 32 ChaCha20). */
  export function tls13DeriveHsSecrets(sharedSecret: string, helloHash: string, keyLen: bigint): ReadonlyMap<string, string> {
    const earlySecret = hkdfExtractImpl(zeroKey(), zeroKey());
    const derived = deriveSecretImpl(earlySecret, "derived", "");
    const hsSecret = hkdfExtractImpl(derived, sharedSecret);
    const cHs = hkdfExpandLabelImpl(hsSecret, "c hs traffic", helloHash, 32n);
    const sHs = hkdfExpandLabelImpl(hsSecret, "s hs traffic", helloHash, 32n);
    const cKey = hkdfExpandLabelImpl(cHs, "key", "", keyLen);
    const cIv = hkdfExpandLabelImpl(cHs, "iv", "", 12n);
    const sKey = hkdfExpandLabelImpl(sHs, "key", "", keyLen);
    const sIv = hkdfExpandLabelImpl(sHs, "iv", "", 12n);
    return new Map<any, any>([
      [sym("hs-secret"), hsSecret],
      [sym("c-hs"), cHs],
      [sym("s-hs"), sHs],
      [sym("c-key"), cKey],
      [sym("c-iv"), cIv],
      [sym("s-key"), sKey],
      [sym("s-iv"), sIv]
    ]);
  }

  /** Derive TLS 1.3 application secrets and record keys of cipher from the hash through server Finished. */
  export function tls13DeriveAppSecrets(hsSecret: string, fullHash: string, cipher: bigint): ReadonlyMap<string, string> {
    const hl = tlsCipherHashLen(cipher);
    const derived = deriveSecretH(hl, hsSecret, "derived", "");
    const master = hkdfExtractH(hl, derived, zeroBytes(hl));
    const cAp = hkdfExpandLabelH(hl, master, "c ap traffic", fullHash, hl);
    const sAp = hkdfExpandLabelH(hl, master, "s ap traffic", fullHash, hl);
    return new Map<any, any>([
      [sym("c-key"), tlsTrafficKey(cipher, cAp)],
      [sym("c-iv"), tlsTrafficIv(cipher, cAp)],
      [sym("s-key"), tlsTrafficKey(cipher, sAp)],
      [sym("s-iv"), tlsTrafficIv(cipher, sAp)],
      [sym("c-ap"), cAp],
      [sym("s-ap"), sAp]
    ]);
  }

  /** Compute Finished verify_data; a 48-byte base key is a SHA-384 traffic secret, any other a SHA-256 one. */
  export function tls13FinishedVerify(baseKey: string, th: string): string {
    const hl = ((al_len(baseKey) === 48n) ? 48n : 32n);
    const fk = hkdfExpandLabelH(hl, baseKey, "finished", "", hl);
    return tlsHmac(hl, fk, th);
  }

  /** Add two SHA-512 words, propagating the low-lane carry before truncating. */
  export function word64Add(a: Word64, b: Word64): Word64 {
    const lo = al_wrap((word64Lo(a) + word64Lo(b)));
    return makeWord64(u32(al_wrap((al_wrap((word64Hi(a) + word64Hi(b))) + (lo >> 32n)))), u32(lo));
  }

  /** Compute the raw, 64-byte SHA-512 digest (`bytes-sha512` runtime builtin). */
  export function sha512Impl(msg: string): string {
    return bytesSha512(msg);
  }

  /** Compute the raw, 48-byte SHA-384 digest (`bytes-sha384` runtime builtin). */
  export function sha384Impl(msg: string): string {
    return bytesSha384(msg);
  }

  /** XOR every byte of s[0..n) with the constant c without secret-indexed table lookups. */
  // local
  /** @unique sb: !strbuf */
  function xorConstBytes(s: string, c: bigint, i: bigint, n: bigint, sb: Strbuf): string {
    if ((i >= n)) {
      return strbufToStr(sb);
    } else {
      return xorConstBytes(s, c, al_wrap((i + 1n)), n, strbufPushByteBang(sb, (al_at(s, i) ^ c)));
    }
  }

  /** RFC 2104 / RFC 4231 HMAC-SHA384 (128-byte block; longer keys are hashed first). */
  export function hmacSha384Impl(key: string, msg: string): string {
    const k = ((al_len(key) > 128n) ? sha384Impl(key) : key);
    const kb = (k + zeroBytes(al_wrap((128n - al_len(k)))));
    return sha384Impl((xorConstBytes(kb, 92n, 0n, 128n, strbufNew(128n)) + sha384Impl((xorConstBytes(kb, 54n, 0n, 128n, strbufNew(128n)) + msg))));
  }

  /** Expand Ed25519 secret: returns (cons scalar prefix). */
  export function edExpandSecret(seed: string): [string, string] {
    const h = sha512Impl(seed);
    const aBytes = al_sub(h, 0n, 32n);
    const b0 = (al_at(aBytes, 0n) & 248n);
    const b31 = ((al_at(aBytes, 31n) & 63n) | 64n);
    const a = (bytesByte(b0) + al_sub(aBytes, 1n, 31n) + bytesByte(b31));
    return cons(a, al_sub(h, 32n, 64n));
  }

  /**
   * Reduce the 64-byte little-endian hash modulo the group order with the constant-time fixed-limb
   * crypto_scalar25519 reduction (no BigInt or decimal-string conversion of secret nonces).
   */
  export function edHashToScalar(h: string): string {
    return edReduce64Ct(h);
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
        const r_2 = al_mod((s2 - s1), pp);
        const hh = al_mod((h * h), pp);
        const hhh = al_mod((h * hh), pp);
        const v = al_mod((u1 * hh), pp);
        const nx = al_mod((((r_2 * r_2) - hhh) - (2n * v)), pp);
        const ny = al_mod(((r_2 * al_mod((v - nx), pp)) - (s1 * hhh)), pp);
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
    const zi = x509c.modPow(al_mod(al_int(p256pointZ(p)), pp), (pp - 2n), pp);
    const zi2 = al_mod((zi * zi), pp);
    return al_str(al_mod((al_int(p256pointX(p)) * zi2), pp));
  }

  /** Validate and decode an uncompressed SEC1 P-256 public point. */
  export function p256DecodePublic(wire: string): P256Point | null {
    if (((!(al_len(wire) === 65n)) || (!(al_at(wire, 0n) === 4n)))) {
      return null;
    } else {
      const pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951n;
      const x = x509c.bytesToUint(al_sub(wire, 1n, 33n));
      const y = x509c.bytesToUint(al_sub(wire, 33n, 65n));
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
        return cons(al_str(x509c.bytesToUint(al_sub(s, start, next))), next);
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
      const r_2 = derPositiveInteger(sig, 2n, al_len(sig));
      if ((r_2 === null)) {
        return null;
      } else {
        const s = derPositiveInteger(sig, tail(r_2), al_len(sig));
        if (((s === null) || (!(tail(s) === al_len(sig))))) {
          return null;
        } else {
          return cons(head(r_2), head(s));
        }
      }
    }
  }

  /** Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order). */
  export function ecdsaP256VerifyImpl(publicKey: string, msg: string, signature: string): boolean {
    const q = p256DecodePublic(publicKey);
    const rs = ecdsaDerRs(signature);
    if (((q === null) || (rs === null))) {
      return null;
    } else {
      const pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369n;
      const r_2 = al_int(head(rs));
      const s = al_int(tail(rs));
      if (((r_2 <= 0n) || (r_2 >= pn) || (s <= 0n) || (s >= pn))) {
        return null;
      } else {
        const w = x509c.modPow(al_mod(s, pn), (pn - 2n), pn);
        const z = x509c.bytesToUint(sha256(msg));
        const u1 = al_mod((z * w), pn);
        const u2 = al_mod((r_2 * w), pn);
        const g = makeP256point(
          "48439561293906451759052585252797914202762949526041747995844080717082404635286",
          "36134250956749795798585127919587881956611106672985015071877198253568414405109",
          "1"
        );
        const rpoint = p256Add(p256MulLoop(al_str(u1), g, p256Infinity()), p256MulLoop(al_str(u2), q, p256Infinity()));
        return (
          al_bool((!(al_int(p256pointZ(rpoint)) === 0n))) &&
          al_bool((al_mod(al_int(p256AffineX(rpoint)), pn) === r_2))
        );
      }
    }
  }

  /**
   * A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n, checked branch-free on fixed
   * radix-2^52 limbs by x509_crypto (no BigInt conversion of the secret; only the accept bit is released).
   */
  export function p256ScalarOk(d: string): boolean {
    return x509c.p256ScalarOkP(d);
  }

  /**
   * Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range,
   * with the constant-time fixed-window Montgomery ladder of x509_crypto.
   */
  export function ecdsaP256PublicKeyImpl(privateKey: string): string | null {
    const __xar_m = x509c.p256PublicKey(privateKey);
    if (false) {
      return pub;
    }
    if (false) {
      return null;
    }
    return null;
  }

  /** Minimal positive DER INTEGER for a 32-byte unsigned big-endian public value (zero bytes stripped from i). */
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

  /**
   * Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key outside
   * 1 <= d < n. The secret scalars d, k, k^-1 and s stay in x509_crypto fixed-limb Montgomery arithmetic.
   */
  export function ecdsaP256SignImpl(privateKey: string, msg: string): string | null {
    const __xar_m = x509c.p256Sign(privateKey, msg);
    if (false) {
      return derSeq((derUint32Bytes(head(rs), 0n) + derUint32Bytes(tail(rs), 0n)));
    }
    if (false) {
      return null;
    }
    return null;
  }

  /** Expand RFC 8017 MGF1 blocks (hl=32 SHA-256 or hl=48 SHA-384) into an exact-sized affine strbuf (zero sub interning). */
  // local
  /** @unique sb: !strbuf */
  function mgf1Loop(hl: bigint, seed: string, maskLen: bigint, done: bigint, counter: bigint, sb: Strbuf): string {
    if ((done >= maskLen)) {
      return strbufToStr(sb);
    } else {
      const mb: Strbuf = strbufNew(al_wrap((al_len(seed) + 4n))); // !unique
      const mb_2: Strbuf = strbufPushStrBang(mb, seed); // !unique
      const mb_3: Strbuf = strbufPushByteBang(mb_2, ((counter >> 24n) & 255n)); // !unique
      const mb_4: Strbuf = strbufPushByteBang(mb_3, ((counter >> 16n) & 255n)); // !unique
      const mb_5: Strbuf = strbufPushByteBang(mb_4, ((counter >> 8n) & 255n)); // !unique
      const mb_6: Strbuf = strbufPushByteBang(mb_5, (counter & 255n)); // !unique
      const block = tlsHash(hl, strbufToStr(mb_6));
      const rem = al_wrap((maskLen - done));
      if ((rem >= hl)) {
        const sb1: Strbuf = strbufPushStrBang(sb, block); // !unique
        return mgf1Loop(hl, seed, maskLen, al_wrap((done + hl)), al_wrap((counter + 1n)), sb1);
      } else {
        const sb1: Strbuf = strbufPushSliceBang(sb, block, 0n, rem); // !unique
        return strbufToStr(sb1);
      }
    }
  }

  /** RFC 8017 MGF1 using SHA-256 (hl=32) or SHA-384 (hl=48) with exact pre-sized strbuf output. */
  export function mgf1H(hl: bigint, seed: string, maskLen: bigint): string {
    if ((!((hl === 32n) || (hl === 48n)))) {
      throw new Error("Invalid MGF1 hash length");
    } else if (((maskLen < 0n) || (maskLen > al_wrap((4294967296n * hl))))) {
      throw new Error("Invalid MGF1 mask length");
    } else if ((maskLen === 0n)) {
      return "";
    } else {
      return mgf1Loop(hl, seed, maskLen, 0n, 0n, strbufNew(maskLen));
    }
  }

  /** MGF1 with SHA-256. */
  export function mgf1Sha256(seed: string, maskLen: bigint): string {
    return mgf1H(32n, seed, maskLen);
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

  /** Recover a fixed-width RSA encoded message using binary BigInt arithmetic after checking lengths up front. */
  // local
  function rsaRecover(modulus: string, exponent: bigint, signature: string): string | null {
    const k = al_len(modulus);
    if (((k < 256n) ||
      (k > 512n) ||
      (!(al_len(signature) === k)) ||
      (exponent <= 1n) ||
      ((exponent & 1n) === 0n) ||
      (!((al_at(modulus, 0n) & 128n) === 128n)) ||
      ((al_at(modulus, al_wrap((k - 1n))) & 1n) === 0n))) {
      return null;
    } else {
      const n = x509c.bytesToUint(modulus);
      const s = x509c.bytesToUint(signature);
      if (((s >= n) || (n === 0n))) {
        return null;
      } else {
        const __xar_m = x509c.uintToBytesBe(x509c.modPow(s, exponent, n), k);
        if (false) {
          return b;
        }
        if (false) {
          return null;
        }
        return null;
      }
    }
  }

  /** Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt. */
  export function rsaPssSha256VerifyImpl(modulus: string, exponent: bigint, msg: string, signature: string): boolean {
    const em = rsaRecover(modulus, exponent, signature);
    if ((em === null)) {
      return null;
    } else {
      const emLen = al_len(em);
      const emBits = al_wrap((al_wrap((emLen * 8n)) - 1n));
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
  export function rsaPkcs1Sha256VerifyImpl(modulus: string, exponent: bigint, msg: string, signature: string): boolean {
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
  export function derWrap(tag: bigint, content: string): string {
    return (bytesByte(tag) + derLength(al_len(content)) + content);
  }

  /** DER SEQUENCE. */
  export function derSeq(content: string): string {
    return derWrap(48n, content);
  }

  /** DER BIT STRING with 0 unused bits. */
  export function derBitstring(content: string): string {
    return derWrap(3n, (bytesByte(0n) + content));
  }

  /** Ed25519 OID: 1.3.101.112. */
  export function ed25519Oid(): string {
    return (bytesByte(6n) + bytesByte(3n) + bytesByte(43n) + bytesByte(101n) + bytesByte(112n));
  }

}

