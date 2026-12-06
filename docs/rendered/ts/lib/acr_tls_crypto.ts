// [Alien pure view (ts) | 114 fns, 2 structs | 3 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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

export namespace acr_tls_crypto {
  // export: bytes-ct-eq, ascii-lower-byte, random32, random32-pair, bytes-xor, bytes-u16-be, bytes-u24-be, bytes-u32-be, word64, make-word64, word64-hi, word64-lo, word64-be, u16-be-at, u24-be-at, decimal-to-le32, le32-decimal, u32, zero-bytes, field, fp-small, fp-load, fp-to-bytes, fp-eq, fp-select-limb, scalar-bit, x25519-clamp-scalar, tls-cipher-key-len, hkdf-extract-impl, hkdf-expand-impl, hkdf-expand-label-impl, derive-secret-impl, zero-key, tls13-derive-hs-secrets, tls13-derive-app-secrets, tls13-finished-verify, word64-add, sha512-impl, ed-d2, ed-d, ed-by, ed-sqrt-minus-one, ed-bx, ed-identity, ed-table-store, ed-table-entry, ed-comb-digits, ed-comb-entry, ed-expand-secret, ed-hash-to-scalar, p256-decode-public, ecdsa-p256-verify-impl, p256-scalar-ok, ecdsa-p256-public-key-impl, ecdsa-p256-sign-impl, rsa-pss-sha256-verify-impl, rsa-pkcs1-sha256-verify-impl, der-wrap, der-seq, der-bitstring, ed25519-oid, p256point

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
  /** @caps !fs-ro */
  export function random32(): string {
    return sha256((randomUuid() + randomUuid() + randomUuid()));
  }

  /**
   * Two independent 32-byte secrets (an ephemeral X25519 key and a hello random) expanded with HKDF from one
   * random32 seed, so a handshake reads the kernel UUID source three times instead of six.
   */
  /** @caps !fs-ro */
  export function random32Pair(): [string, string] {
    const seed = random32();
    return cons(
      hkdfExpandLabelImpl(seed, "alien key share", "", 32n),
      hkdfExpandLabelImpl(seed, "alien hello random", "", 32n)
    );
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
  export function bytesXor(a: string, b: string): string {
    return bytesXorLoop(a, b, al_wrap((al_len(a) - 1n)), null);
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
    return (al_wrap((al_at(s, i) << 8n)) | al_at(s, al_wrap((i + 1n))));
  }

  /** Read 24-bit big-endian from string. */
  export function u24BeAt(s: string, i: bigint): bigint {
    return (al_wrap((al_at(s, i) << 16n)) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 8n)) | al_at(s, al_wrap((i + 2n)))));
  }

  /**
   * Encode the exact integer written in decimal text as 32 little-endian bytes. Ed25519 scalar reduction uses exact
   * local arithmetic and crosses function boundaries as decimal text or bytes (strict typing has no BigInt type).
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

  /** Build n zero bytes eight at a time; private so its recursion skips the exported entry checks. */
  // local
  function zeroBytesRun(n: bigint): string {
    if ((n <= 8n)) {
      return al_sub(bytesU64(0n), 0n, n);
    } else {
      return (bytesU64(0n) + zeroBytesRun(al_wrap((n - 8n))));
    }
  }

  /** Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD. */
  export function zeroBytes(n: bigint): string {
    return zeroBytesRun(n);
  }

  /**
   * Ten limbs in radix 2^25.5 (26 bits for even limbs, 25 for odd) span exactly 255 bits; 2^255 folds to 19
   * modulo p. Limbs are kept nonnegative.
   */
  export type Field = bigint[] /* len=10 */;

  /** Build the public field constants smaller than one limb. */
  export function fpSmall(x: bigint): Field {
    return mapPut(new Array(al_idx(10n)).fill(0n), 0n, x);
  }

  /** Bit width of limb i. */
  // local
  function fpWidth(i: bigint): bigint {
    if (((i & 1n) === 0n)) {
      return 26n;
    } else {
      return 25n;
    }
  }

  /** Load little-endian bytes into limbs i.. through a bit accumulator (always under 34 bits), ignoring bit 255. */
  // local
  function fpLoadBits(s: string, b: bigint, acc: bigint, nbits: bigint, i: bigint, v: bigint[] /* len=10 */): Field {
    if ((i === 10n)) {
      return v;
    } else if ((nbits >= fpWidth(i))) {
      const v_2: bigint[] /* len=10 */ = mapPut(v, i, (acc & al_wrap((al_wrap((1n << (fpWidth(i) & 63n))) - 1n))));
      return fpLoadBits(s, b, (acc >> (fpWidth(i) & 63n)), al_wrap((nbits - fpWidth(i))), al_wrap((i + 1n)), v_2);
    } else {
      return fpLoadBits(s, al_wrap((b + 1n)), (acc | al_wrap((al_at(s, b) << (nbits & 63n)))), al_wrap((nbits + 8n)), i, v);
    }
  }

  /** Load a 32-byte little-endian field element, ignoring bit 255. */
  export function fpLoad(s: string): Field {
    return fpLoadBits(s, 0n, 0n, 0n, 0n, new Array(al_idx(10n)).fill(0n));
  }

  /** Copy limbs i.. of a into the unique vector v. */
  // local
  function fpCopy(a: Field, v: bigint[] /* len=10 */, i: bigint): bigint[] /* len=10 */ {
    if ((i === 10n)) {
      return v;
    } else {
      const v_2: bigint[] /* len=10 */ = mapPut(v, i, al_vec_ref(a, i));
      return fpCopy(a, v_2, al_wrap((i + 1n)));
    }
  }

  /**
   * One carry pass from limb i with incoming carry c, masking each limb to its width; the carry out of limb 9 is
   * added back to limb 0 times fold (19, or 0 to drop bit 255).
   */
  // local
  function fpNormPass(v: bigint[] /* len=10 */, i: bigint, c: bigint, fold: bigint): bigint[] /* len=10 */ {
    if ((i === 10n)) {
      const x = al_wrap((al_vec_ref(v, 0n) + al_wrap((c * fold))));
      const v_2: bigint[] /* len=10 */ = mapPut(v, 0n, x);
      return v_2;
    } else {
      const x = al_wrap((al_vec_ref(v, i) + c));
      const v_2: bigint[] /* len=10 */ = mapPut(v, i, (x & al_wrap((al_wrap((1n << (fpWidth(i) & 63n))) - 1n))));
      return fpNormPass(v_2, al_wrap((i + 1n)), (x >> (fpWidth(i) & 63n)), fold);
    }
  }

  /**
   * Two carry passes bring a reduced element (every limb within its width except limb 1, below 2^25 + 2^13) into
   * [0, 2^255) with every limb within its width.
   */
  // local
  function fpNormalize(a: Field): Field {
    const v: bigint[] /* len=10 */ = fpNormPass(fpCopy(a, new Array(al_idx(10n)).fill(0n), 0n), 0n, 0n, 19n);
    return fpNormPass(v, 0n, 0n, 19n);
  }

  /** Carry out of limb 9 when 19 is added to normalized limbs: 1 exactly when the value is at least p. */
  // local
  function fpGeP(v: Field, i: bigint, c: bigint): bigint {
    if ((i === 10n)) {
      return c;
    } else {
      return fpGeP(v, al_wrap((i + 1n)), (al_wrap((al_vec_ref(v, i) + c)) >> (fpWidth(i) & 63n)));
    }
  }

  /** Pack normalized limbs i.. into little-endian bytes through a bit accumulator (always under 34 bits). */
  // local
  function fpPack(v: Field, i: bigint, acc: bigint, nbits: bigint, out: readonly string[]): string {
    if ((nbits >= 8n)) {
      return fpPack(v, i, (acc >> 8n), al_wrap((nbits - 8n)), cons(bytesByte((acc & 255n)), out));
    } else if ((i === 10n)) {
      return bytesConcat(reverse(cons(bytesByte(acc), out)));
    } else {
      return fpPack(v, al_wrap((i + 1n)), (acc | al_wrap((al_vec_ref(v, i) << (nbits & 63n)))), al_wrap((nbits + fpWidth(i))), out);
    }
  }

  /**
   * Canonical 32-byte encoding without data-dependent branches: after normalizing into [0, 2^255), p is subtracted
   * (add 19, drop bit 255) exactly when the value is at least p.
   */
  export function fpToBytes(a: Field): string {
    const n = fpNormalize(a);
    const x0 = al_wrap((al_vec_ref(n, 0n) + al_wrap((19n * fpGeP(n, 0n, 19n)))));
    const v: bigint[] /* len=10 */ = fpCopy(n, new Array(al_idx(10n)).fill(0n), 0n);
    const v_2: bigint[] /* len=10 */ = mapPut(v, 0n, x0);
    return fpPack(fpNormPass(v_2, 0n, 0n, 0n), 0n, 0n, 0n, null);
  }

  /** Public curve-point validation compares canonical field encodings. */
  export function fpEq(a: Field, b: Field): boolean {
    return al_equal(fpToBytes(a), fpToBytes(b));
  }

  /** One limb of a masked coordinate selection. */
  export function fpSelectLimb(a: Field, b: Field, mask: bigint, i: bigint): bigint {
    const x = al_vec_ref(a, i);
    return (x ^ (mask & (x ^ al_vec_ref(b, i))));
  }

  /** Read a scalar bit directly from a byte rather than repeatedly dividing a BigInt. */
  export function scalarBit(s: string, i: bigint): bigint {
    return ((al_at(s, (i >> 3n)) >> ((i & 7n) & 63n)) & 1n);
  }

  /** Clear the low three bits and top bit, then set bit 254 (RFC 7748). */
  export function x25519ClampScalar(k: string): string {
    return (bytesByte((al_at(k, 0n) & 248n)) + al_sub(k, 1n, 31n) + bytesByte(((al_at(k, 31n) & 127n) | 64n)));
  }

  /** AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32. */
  export function tlsCipherKeyLen(cipher: bigint): bigint {
    if ((cipher === 4865n)) {
      return 16n;
    } else {
      return 32n;
    }
  }

  /** HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm). */
  export function hkdfExtractImpl(salt: string, ikm: string): string {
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
  export function hkdfExpandImpl(prk: string, info: string, length: bigint): string {
    if (((length < 0n) || (length > 8160n))) {
      throw new Error("Invalid HKDF output length");
    } else {
      return hkdfExpandLoop(prk, info, length, 1n, "", "");
    }
  }

  /** Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding. */
  export function hkdfExpandLabelImpl(secret: string, label: string, context: string, length: bigint): string {
    const tlsLabel = ("tls13 " + label);
    if ((al_equal(label, "") ||
      (al_len(tlsLabel) > 255n) ||
      (al_len(context) > 255n) ||
      (length < 0n) ||
      (length > 8160n))) {
      throw new Error("Invalid TLS HKDF label or length");
    } else {
      return hkdfExpandImpl(secret, (bytesU16Be(length) + bytesByte(al_len(tlsLabel)) + tlsLabel + bytesByte(al_len(context)) + context), length);
    }
  }

  /** Derive-Secret for TLS 1.3 key schedule. */
  export function deriveSecretImpl(secret: string, label: string, messages: string): string {
    return hkdfExpandLabelImpl(secret, label, sha256(messages), 32n);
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
  export function tls13DeriveAppSecrets(hsSecret: string, fullHash: string, keyLen: bigint): ReadonlyMap<string, string> {
    const derived = deriveSecretImpl(hsSecret, "derived", "");
    const master = hkdfExtractImpl(derived, zeroKey());
    const cAp = hkdfExpandLabelImpl(master, "c ap traffic", fullHash, 32n);
    const sAp = hkdfExpandLabelImpl(master, "s ap traffic", fullHash, 32n);
    const cKey = hkdfExpandLabelImpl(cAp, "key", "", keyLen);
    const cIv = hkdfExpandLabelImpl(cAp, "iv", "", 12n);
    const sKey = hkdfExpandLabelImpl(sAp, "key", "", keyLen);
    const sIv = hkdfExpandLabelImpl(sAp, "iv", "", 12n);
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
  export function tls13FinishedVerify(baseKey: string, th: string): string {
    const fk = hkdfExpandLabelImpl(baseKey, "finished", "", 32n);
    return hmacSha256(fk, th);
  }

  /** Add two SHA-512 words, propagating the low-lane carry before truncating. */
  export function word64Add(a: Word64, b: Word64): Word64 {
    const lo = al_wrap((word64Lo(a) + word64Lo(b)));
    return makeWord64(u32(al_wrap((al_wrap((word64Hi(a) + word64Hi(b))) + (lo >> 32n)))), u32(lo));
  }

  /** Select y or z bitwise with x as the per-lane mask. */
  // local
  function choose32(x: bigint, y: bigint, z: bigint): bigint {
    return (z ^ (x & (y ^ z)));
  }

  /** Take the majority of three bits in parallel across a lane. */
  // local
  function majority32(x: bigint, y: bigint, z: bigint): bigint {
    return ((x & y) | ((x | y) & z));
  }

  /** Read a 32-bit word in SHA-512's big-endian wire order. */
  // local
  function u32BeAt(s: string, i: bigint): bigint {
    return (al_wrap((u16BeAt(s, i) << 16n)) | u16BeAt(s, al_wrap((i + 2n))));
  }

  /**
   * Emit one 32-bit lane (half 0 high, 1 low) of the 64-bit word hi:lo rotated right by n (shift when shr is true).
   * Bits shifted past bit 31 are masked off, so the fixnum's own upper bits never matter.
   */
  // macro
  export function w64Rot(hi: unknown, lo: unknown, n: unknown, half: unknown, shr: unknown): unknown {
    const swap = al_bool((n >= 32n));
    const k = (al_truthy(swap) ? (n - 32n) : n);
    const a = (al_truthy(swap) ? lo : hi);
    const b = (al_truthy(swap) ? hi : lo);
    if ((al_truthy(shr) && (half === 0n))) {
      return [sym("fxshr"), hi, n];
    } else if (al_truthy(shr)) {
      return [sym("fxand"), [sym("fxor"), [sym("fxshr"), lo, n], [sym("fxshl"), hi, (32n - n)]], 4294967295n];
    } else if ((half === 0n)) {
      return [sym("fxand"), [sym("fxor"), [sym("fxshr"), a, k], [sym("fxshl"), b, (32n - k)]], 4294967295n];
    } else {
      return [sym("fxand"), [sym("fxor"), [sym("fxshr"), b, k], [sym("fxshl"), a, (32n - k)]], 4294967295n];
    }
  }

  /**
   * Emit one lane of a SHA-512 sigma: the XOR of rotations r1 and r2 and a rotation (or, for the message schedule's
   * lowercase sigmas, a shift) r3.
   */
  // macro
  export function w64Sigma(hi: unknown, lo: unknown, r1: unknown, r2: unknown, r3: unknown, half: unknown, shr: unknown): unknown {
    return [
      sym("fxxor"),
      [sym("fxxor"), [sym("w64-rot"), hi, lo, r1, half, null], [sym("w64-rot"), hi, lo, r2, half, null]],
      [sym("w64-rot"), hi, lo, r3, half, shr]
    ];
  }

  /** Emit a static byte string of 32-bit words, four little-endian bytes each, for indexed bytes-u32-at reads. */
  // macro
  export function u32TableLit(...words: readonly unknown[]): unknown {
    const go = ((self, ws, acc) => {
      if ((ws === null)) {
        return bytesConcat(reverse(acc));
      } else {
        const w = head(ws);
        return self(self, tail(ws), cons(
          (bytesByte(al_mod(w, 256n)) + bytesByte(al_mod(al_div(w, 256n), 256n)) + bytesByte(al_mod(al_div(w, 65536n), 256n)) + bytesByte(al_div(w, 16777216n))),
          acc
        ));
      }
    });
    return go(go, words, null);
  }

  /** SHA-512 round constants as (high, low) 32-bit word pairs. */
  // local
  function sha512K(): string {
    return u32TableLit(1116352408n, 3609767458n, 1899447441n, 602891725n, 3049323471n, 3964484399n, 3921009573n, 2173295548n, 961987163n, 4081628472n, 1508970993n, 3053834265n, 2453635748n, 2937671579n, 2870763221n, 3664609560n, 3624381080n, 2734883394n, 310598401n, 1164996542n, 607225278n, 1323610764n, 1426881987n, 3590304994n, 1925078388n, 4068182383n, 2162078206n, 991336113n, 2614888103n, 633803317n, 3248222580n, 3479774868n, 3835390401n, 2666613458n, 4022224774n, 944711139n, 264347078n, 2341262773n, 604807628n, 2007800933n, 770255983n, 1495990901n, 1249150122n, 1856431235n, 1555081692n, 3175218132n, 1996064986n, 2198950837n, 2554220882n, 3999719339n, 2821834349n, 766784016n, 2952996808n, 2566594879n, 3210313671n, 3203337956n, 3336571891n, 1034457026n, 3584528711n, 2466948901n, 113926993n, 3758326383n, 338241895n, 168717936n, 666307205n, 1188179964n, 773529912n, 1546045734n, 1294757372n, 1522805485n, 1396182291n, 2643833823n, 1695183700n, 2343527390n, 1986661051n, 1014477480n, 2177026350n, 1206759142n, 2456956037n, 344077627n, 2730485921n, 1290863460n, 2820302411n, 3158454273n, 3259730800n, 3505952657n, 3345764771n, 106217008n, 3516065817n, 3606008344n, 3600352804n, 1432725776n, 4094571909n, 1467031594n, 275423344n, 851169720n, 430227734n, 3100823752n, 506948616n, 1363258195n, 659060556n, 3750685593n, 883997877n, 3785050280n, 958139571n, 3318307427n, 1322822218n, 3812723403n, 1537002063n, 2003034995n, 1747873779n, 3602036899n, 1955562222n, 1575990012n, 2024104815n, 1125592928n, 2227730452n, 2716904306n, 2361852424n, 442776044n, 2428436474n, 593698344n, 2756734187n, 3733110249n, 3204031479n, 2999351573n, 3329325298n, 3815920427n, 3391569614n, 3928383900n, 3515267271n, 566280711n, 3940187606n, 3454069534n, 4118630271n, 4000239992n, 116418474n, 1914138554n, 174292421n, 2731055270n, 289380356n, 3203993006n, 460393269n, 320620315n, 685471733n, 587496836n, 852142971n, 1086792851n, 1017036298n, 365543100n, 1126000580n, 2618297676n, 1288033470n, 3409855158n, 1501505948n, 4234509866n, 1607167915n, 987167468n, 1816402316n, 1246189591n);
  }

  /** SHA-512 initial hash values as (high, low) 32-bit word pairs. */
  // local
  function sha512H0(): string {
    return u32TableLit(1779033703n, 4089235720n, 3144134277n, 2227873595n, 1013904242n, 4271175723n, 2773480762n, 1595750129n, 1359893119n, 2917565137n, 2600822924n, 725511199n, 528734635n, 4215389547n, 1541459225n, 327033209n);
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

  /** Fill the 80-word schedule in place as (high, low) lanes, the first 16 words loaded big-endian from the block. */
  // local
  function sha512Schedule(msg: string, off: bigint, i: bigint, w: bigint[] /* len=160 */): bigint[] /* len=160 */ {
    if ((i === 80n)) {
      return w;
    } else if ((i < 16n)) {
      const p = al_wrap((off + al_wrap((i * 8n))));
      const w_2: bigint[] /* len=160 */ = mapPut(w, al_wrap((i * 2n)), u32BeAt(msg, p));
      const w_3: bigint[] /* len=160 */ = mapPut(w_2, al_wrap((al_wrap((i * 2n)) + 1n)), u32BeAt(msg, al_wrap((p + 4n))));
      return sha512Schedule(msg, off, al_wrap((i + 1n)), w_3);
    } else {
      const j = al_wrap((i * 2n));
      const ah = al_vec_ref(w, al_wrap((j - 4n)));
      const al = al_vec_ref(w, al_wrap((j - 3n)));
      const bh = al_vec_ref(w, al_wrap((j - 30n)));
      const bl = al_vec_ref(w, al_wrap((j - 29n)));
      const lo = al_wrap((al_wrap((w64Sigma(ah, al, 19n, 61n, 6n, 1n, true) + al_vec_ref(w, al_wrap((j - 13n))))) + al_wrap((w64Sigma(bh, bl, 1n, 8n, 7n, 1n, true) + al_vec_ref(w, al_wrap((j - 31n)))))));
      const hi = al_wrap((al_wrap((w64Sigma(ah, al, 19n, 61n, 6n, 0n, true) + al_vec_ref(w, al_wrap((j - 14n))))) + al_wrap((al_wrap((w64Sigma(bh, bl, 1n, 8n, 7n, 0n, true) + al_vec_ref(w, al_wrap((j - 32n))))) + (lo >> 32n)))));
      const w_2: bigint[] /* len=160 */ = mapPut(w, j, u32(hi));
      const w_3: bigint[] /* len=160 */ = mapPut(w_2, al_wrap((j + 1n)), u32(lo));
      return sha512Schedule(msg, off, al_wrap((i + 1n)), w_3);
    }
  }

  /**
   * Run rounds i..79 on the working variables a..h held as (high, low) 32-bit lanes in locals, so a round allocates
   * nothing; returns the final working variables.
   */
  // local
  function sha512Rounds(k: string, w: bigint[] /* len=160 */, i: bigint, ah: bigint, al: bigint, bh: bigint, bl: bigint, ch: bigint, cl: bigint, dh: bigint, dl: bigint, eh: bigint, el: bigint, fh: bigint, fl: bigint, gh: bigint, gl: bigint, hh: bigint, hl: bigint): bigint[] /* len=16 */ {
    if ((i === 80n)) {
      return [...[ah, al, bh, bl, ch, cl, dh, dl, eh, el, fh, fl, gh, gl, hh, hl]];
    } else {
      const t1l = al_wrap((al_wrap((al_wrap((hl + w64Sigma(eh, el, 14n, 18n, 41n, 1n, null))) + choose32(el, fl, gl))) + al_wrap((bytesU32At(k, al_wrap((al_wrap((i * 8n)) + 4n))) + al_vec_ref(w, al_wrap((al_wrap((i * 2n)) + 1n)))))));
      const t1h = al_wrap((al_wrap((al_wrap((hh + w64Sigma(eh, el, 14n, 18n, 41n, 0n, null))) + choose32(eh, fh, gh))) + al_wrap((al_wrap((bytesU32At(k, al_wrap((i * 8n))) + al_vec_ref(w, al_wrap((i * 2n))))) + (t1l >> 32n)))));
      const t2l = al_wrap((w64Sigma(ah, al, 28n, 34n, 39n, 1n, null) + majority32(al, bl, cl)));
      const t2h = al_wrap((al_wrap((w64Sigma(ah, al, 28n, 34n, 39n, 0n, null) + majority32(ah, bh, ch))) + (t2l >> 32n)));
      const nel = al_wrap((dl + u32(t1l)));
      const nal = al_wrap((u32(t1l) + u32(t2l)));
      return sha512Rounds(k, w, al_wrap((i + 1n)), u32(al_wrap((al_wrap((t1h + t2h)) + (nal >> 32n)))), u32(nal), ah, al, bh, bl, ch, cl, u32(al_wrap((al_wrap((dh + t1h)) + (nel >> 32n)))), u32(nel), eh, el, fh, fl, gh, gl);
    }
  }

  /** Add the working variables to the chaining state lane pair by lane pair, modulo 2^64. */
  // local
  function sha512Add(h: bigint[] /* len=16 */, v: bigint[] /* len=16 */, i: bigint, out: bigint[] /* len=16 */): bigint[] /* len=16 */ {
    if ((i === 16n)) {
      return out;
    } else {
      const lo = al_wrap((al_vec_ref(h, al_wrap((i + 1n))) + al_vec_ref(v, al_wrap((i + 1n)))));
      const out_2: bigint[] /* len=16 */ = mapPut(out, i, u32(al_wrap((al_wrap((al_vec_ref(h, i) + al_vec_ref(v, i))) + (lo >> 32n)))));
      const out_3: bigint[] /* len=16 */ = mapPut(out_2, al_wrap((i + 1n)), u32(lo));
      return sha512Add(h, v, al_wrap((i + 2n)), out_3);
    }
  }

  /** Serialize the sixteen state lanes big-endian. */
  // local
  function sha512Out(h: bigint[] /* len=16 */, i: bigint, acc: readonly string[]): string {
    if ((i < 0n)) {
      return bytesConcat(acc);
    } else {
      return sha512Out(h, al_wrap((i - 1n)), cons(bytesU32Be(al_vec_ref(h, i)), acc));
    }
  }

  /** Compress each 128-byte block of the padded message into the state h. */
  // local
  function sha512Loop(msg: string, off: bigint, k: string, h: bigint[] /* len=16 */): string {
    if ((off >= al_len(msg))) {
      return sha512Out(h, 15n, null);
    } else {
      const w = sha512Schedule(msg, off, 0n, new Array(al_idx(160n)).fill(0n));
      return sha512Loop(msg, al_wrap((off + 128n)), k, sha512Add(h, sha512Rounds(k, w, 0n, al_vec_ref(h, 0n), al_vec_ref(h, 1n), al_vec_ref(h, 2n), al_vec_ref(h, 3n), al_vec_ref(h, 4n), al_vec_ref(h, 5n), al_vec_ref(h, 6n), al_vec_ref(h, 7n), al_vec_ref(h, 8n), al_vec_ref(h, 9n), al_vec_ref(h, 10n), al_vec_ref(h, 11n), al_vec_ref(h, 12n), al_vec_ref(h, 13n), al_vec_ref(h, 14n), al_vec_ref(h, 15n)), 0n, new Array(al_idx(16n)).fill(0n)));
    }
  }

  /** Initial state lanes read from the static table. */
  // local
  function sha512Init(t0: string, i: bigint, v: bigint[] /* len=16 */): bigint[] /* len=16 */ {
    if ((i === 16n)) {
      return v;
    } else {
      const v_2: bigint[] /* len=16 */ = mapPut(v, i, bytesU32At(t0, al_wrap((i * 4n))));
      return sha512Init(t0, al_wrap((i + 1n)), v_2);
    }
  }

  /** Compute the raw, 64-byte SHA-512 digest. */
  export function sha512Impl(msg: string): string {
    return sha512Loop(sha512Pad(msg), 0n, sha512K(), sha512Init(sha512H0(), 0n, new Array(al_idx(16n)).fill(0n)));
  }

  /** Twice the Edwards constant, used in the extended-coordinate addition formula. */
  export function edD2(): Field {
    return [...[
      45281625n,
      27714825n,
      36363642n,
      13898781n,
      229458n,
      15978800n,
      54557047n,
      27058993n,
      29715967n,
      9444199n
    ]];
  }

  /** Ed25519 curve constant d = -121665 / 121666 mod p. */
  export function edD(): Field {
    return [...[
      56195235n,
      13857412n,
      51736253n,
      6949390n,
      114729n,
      24766616n,
      60832955n,
      30306712n,
      48412415n,
      21499315n
    ]];
  }

  /** Ed25519 base point y coordinate (4/5 mod p). */
  export function edBy(): Field {
    return [...[
      40265304n,
      26843545n,
      13421772n,
      20132659n,
      26843545n,
      6710886n,
      53687091n,
      13421772n,
      40265318n,
      26843545n
    ]];
  }

  /** RFC 8032 square root of -1, used when the first root candidate has the opposite square. */
  export function edSqrtMinusOne(): Field {
    return [...[
      34513072n,
      25610706n,
      9377949n,
      3500415n,
      12389472n,
      33281959n,
      41962654n,
      31548777n,
      326685n,
      11406482n
    ]];
  }

  /** Ed25519 base point x coordinate. */
  export function edBx(): Field {
    return [...[
      52811034n,
      25909283n,
      16144682n,
      17082669n,
      27570973n,
      30858332n,
      40966398n,
      8378388n,
      20764389n,
      8758491n
    ]];
  }

  /** Ed25519 identity point. */
  export function edIdentity(): readonly Field[] {
    return [fpSmall(0n), fpSmall(1n), fpSmall(1n), fpSmall(0n)];
  }

  /** Copy the four 10-limb coordinates of one point into its 40-limb slot of a flat table. */
  export function edTableStore(tbl: bigint[] /* len=640 */, pt: readonly Field[], base: bigint, i: bigint): bigint[] /* len=640 */ {
    if ((i === 40n)) {
      return tbl;
    } else {
      const tbl_2: bigint[] /* len=640 */ = mapPut(tbl, al_wrap((base + i)), al_vec_ref(nth(al_wrap(al_div(i, 10n)), pt), al_mod(i, 10n)));
      return edTableStore(tbl_2, pt, base, al_wrap((i + 1n)));
    }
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
  function edTableLimb(tbl: bigint[] /* len=640 */, masks: bigint[] /* len=16 */, off: bigint, j: bigint, acc: bigint): bigint {
    if ((j === 16n)) {
      return acc;
    } else {
      return edTableLimb(tbl, masks, al_wrap((off + 40n)), al_wrap((j + 1n)), (acc | (al_vec_ref(masks, j) & al_vec_ref(tbl, off))));
    }
  }

  /** Materialize coordinate c of the selected entry, either under masks or (masks nil) by direct index. */
  // local
  function edTableCoord(tbl: bigint[] /* len=640 */, masks: bigint[] /* len=16 */ | null, digit: bigint, c: bigint, v: bigint[] /* len=10 */, i: bigint): Field {
    if ((i === 10n)) {
      return v;
    } else {
      const off = al_wrap((al_wrap((c * 10n)) + i));
      const x = (
        (masks === null)
          ? al_vec_ref(tbl, al_wrap((al_wrap((digit * 40n)) + off)))
          : edTableLimb(tbl, masks, off, 0n, 0n)
      );
      const v_2: bigint[] /* len=10 */ = mapPut(v, i, x);
      return edTableCoord(tbl, masks, digit, c, v_2, al_wrap((i + 1n)));
    }
  }

  /** Read [digit]P; secret digits use the constant-time masked scan, public ones a direct index. */
  export function edTableEntry(tbl: bigint[] /* len=640 */, digit: bigint, secret: boolean): readonly Field[] {
    const masks = (al_truthy(secret) ? edDigitMasks(digit, new Array(al_idx(16n)).fill(0n), 0n) : null);
    return [
      edTableCoord(tbl, masks, digit, 0n, new Array(al_idx(10n)).fill(0n), 0n),
      edTableCoord(tbl, masks, digit, 1n, new Array(al_idx(10n)).fill(0n), 0n),
      edTableCoord(tbl, masks, digit, 2n, new Array(al_idx(10n)).fill(0n), 0n),
      edTableCoord(tbl, masks, digit, 3n, new Array(al_idx(10n)).fill(0n), 0n)
    ];
  }

  /**
   * Emit, at compile time with exact integers, the radix-16 comb table for the Ed25519 base point B as one byte
   * string: for j = 0..31 and k = 1..8 the affine Niels form (y+x, y-x, 2dxy) of [k * 256^j]B, each coordinate as
   * ten radix-2^25.5 limbs of four little-endian bytes (120 bytes per entry, 30,720 bytes in all).
   */
  // macro
  export function edCombTableLit(): unknown {
    const p = 57896044618658097711785492504343953926634992332820282019728792003956564819949n;
    const pow = ((self, b, e, acc) => {
      if ((e === 0n)) {
        return acc;
      } else {
        return self(self, al_mod((b * b), p), al_div(e, 2n), ((al_mod(e, 2n) === 1n) ? al_mod((acc * b), p) : acc));
      }
    });
    const inv = ((x) => {
      return pow(pow, al_mod(x, p), (p - 2n), 1n);
    });
    const d = al_mod((-121665n * inv(121666n)), p);
    const add = ((a, b) => {
      const x1 = head(a);
      const y1 = tail(a);
      const x2 = head(b);
      const y2 = tail(b);
      const k = al_mod((d * x1 * x2 * y1 * y2), p);
      const q = inv(((1n + k) * (1n - k)));
      return cons(
        al_mod((((x1 * y2) + (y1 * x2)) * (1n - k) * q), p),
        al_mod((((y1 * y2) + (x1 * x2)) * (1n + k) * q), p)
      );
    });
    const limbs = ((self, v, i, acc) => {
      if ((i === 10n)) {
        return acc;
      } else {
        const w = ((al_mod(i, 2n) === 0n) ? 67108864n : 33554432n);
        const l = al_mod(v, w);
        return self(self, al_div(v, w), (i + 1n), cons(
          bytesByte(al_div(l, 16777216n)),
          cons(
            bytesByte(al_mod(al_div(l, 65536n), 256n)),
            cons(bytesByte(al_mod(al_div(l, 256n), 256n)), cons(bytesByte(al_mod(l, 256n)), acc))
          )
        ));
      }
    });
    const niels = ((pt, acc) => {
      const x = head(pt);
      const y = tail(pt);
      return limbs(limbs, al_mod((2n * d * x * y), p), 0n, limbs(limbs, al_mod((y - x), p), 0n, limbs(limbs, al_mod((y + x), p), 0n, acc)));
    });
    const dbl = ((self, pt, n) => {
      if ((n === 0n)) {
        return pt;
      } else {
        return self(self, add(pt, pt), (n - 1n));
      }
    });
    const entries = ((self, base, cur, k, acc) => {
      const acc_2 = niels(cur, acc);
      if ((k === 8n)) {
        return cons(dbl(dbl, cur, 5n), acc_2);
      } else {
        return self(self, base, add(cur, base), (k + 1n), acc_2);
      }
    });
    const tables = ((self, base, j, acc) => {
      if ((j === 32n)) {
        return acc;
      } else {
        const r = entries(entries, base, base, 1n, acc);
        return self(self, head(r), (j + 1n), tail(r));
      }
    });
    const b = cons(
      15112221349535400772501151409588531511454012693041857206046113283949847762202n,
      46316835694926478169428394003475163141307993866256225615783033603165251855960n
    );
    return bytesConcat(reverse(tables(tables, b, 0n, null)));
  }

  /** The comb table above as a static constant string. */
  // local
  function edCombTable(): string {
    return edCombTableLit();
  }

  /**
   * Recode a scalar below 2^255 into 64 signed radix-16 digits in [-8, 8) (the top digit in [0, 8]) with
   * arithmetic carries only, so no step branches on a secret nibble.
   */
  // local
  function edCombRecode(s: string, i: bigint, carry: bigint, e: bigint[] /* len=64 */): bigint[] /* len=64 */ {
    if ((i === 64n)) {
      return e;
    } else {
      const v = al_wrap((((al_at(s, (i >> 1n)) >> (al_wrap(((i & 1n) << 2n)) & 63n)) & 15n) + carry));
      const c = ((i === 63n) ? 0n : (al_wrap((v + 8n)) >> 4n));
      const e_2: bigint[] /* len=64 */ = mapPut(e, i, al_wrap((v - al_wrap((c << 4n)))));
      return edCombRecode(s, al_wrap((i + 1n)), c, e_2);
    }
  }

  /**
   * Signed radix-16 digits of a 32-byte little-endian scalar below 2^255; every caller passes a clamped or reduced
   * scalar, so the range check never depends on secret data.
   */
  export function edCombDigits(s: string): bigint[] /* len=64 */ {
    if (((!(al_len(s) === 32n)) || (al_at(s, 31n) >= 128n))) {
      throw new Error("Ed25519 comb scalar must be below 2^255");
    } else {
      return edCombRecode(s, 0n, 0n, new Array(al_idx(64n)).fill(0n));
    }
  }

  /** All-ones when a equals b (both in 0..15), else zero, without a branch. */
  // local
  function ctEqMask(a: bigint, b: bigint): bigint {
    return al_wrap((0n - ((al_wrap(((a ^ b) - 1n)) >> 8n) & 1n)));
  }

  /** One limb at byte offset off of every entry of a comb row, each under its mask; all eight are always read. */
  // local
  function edCombLimb(tbl: string, off: bigint, m: bigint[] /* len=9 */): bigint {
    return ((((al_vec_ref(m, 1n) & bytesU32At(tbl, off)) | (al_vec_ref(m, 2n) & bytesU32At(tbl, al_wrap((off + 120n))))) | ((al_vec_ref(m, 3n) & bytesU32At(tbl, al_wrap((off + 240n)))) | (al_vec_ref(m, 4n) & bytesU32At(tbl, al_wrap((off + 360n)))))) | (((al_vec_ref(m, 5n) & bytesU32At(tbl, al_wrap((off + 480n)))) | (al_vec_ref(m, 6n) & bytesU32At(tbl, al_wrap((off + 600n))))) | ((al_vec_ref(m, 7n) & bytesU32At(tbl, al_wrap((off + 720n)))) | (al_vec_ref(m, 8n) & bytesU32At(tbl, al_wrap((off + 840n)))))));
  }

  /** Coordinate limbs i.. read from byte offset off; the identity's (1, 1, 0) is or-ed in under mask m[0]. */
  // local
  function edCombCoord(tbl: string, off: bigint, m: bigint[] /* len=9 */, one: bigint, v: bigint[] /* len=10 */, i: bigint): Field {
    if ((i === 10n)) {
      return v;
    } else {
      const v_2: bigint[] /* len=10 */ = mapPut(v, i, (edCombLimb(tbl, al_wrap((off + al_wrap((i * 4n)))), m) | ((i === 0n) ? (one & al_vec_ref(m, 0n)) : 0n)));
      return edCombCoord(tbl, off, m, one, v_2, al_wrap((i + 1n)));
    }
  }

  /** Masks selecting entry |digit| (0 meaning the identity) of a comb row. */
  // local
  function edCombMasks(a: bigint, m: bigint[] /* len=9 */, j: bigint): bigint[] /* len=9 */ {
    if ((j === 9n)) {
      return m;
    } else {
      const m_2: bigint[] /* len=9 */ = mapPut(m, j, ctEqMask(a, j));
      return edCombMasks(a, m_2, al_wrap((j + 1n)));
    }
  }

  /**
   * Niels coordinates (y+x, y-x, 2dxy) of [|digit| * 256^row]B and the digit's sign bit (1 when negative), read
   * with a full masked scan of the row; the caller applies the sign with masked selection.
   */
  export function edCombEntry(row: bigint, digit: bigint): [readonly Field[], bigint] {
    const neg = ((al_wrap((digit + 16n)) >> 4n) ^ 1n);
    const a = al_wrap((digit - al_wrap((al_wrap((2n * neg)) * digit))));
    const m = edCombMasks(a, new Array(al_idx(9n)).fill(0n), 0n);
    const tbl = edCombTable();
    const base = al_wrap((row * 960n));
    return cons(
      [
        edCombCoord(tbl, base, m, 1n, new Array(al_idx(10n)).fill(0n), 0n),
        edCombCoord(tbl, al_wrap((base + 40n)), m, 1n, new Array(al_idx(10n)).fill(0n), 0n),
        edCombCoord(tbl, al_wrap((base + 80n)), m, 0n, new Array(al_idx(10n)).fill(0n), 0n)
      ],
      neg
    );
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

  /** Reduce the 64-byte little-endian hash modulo the group order. */
  export function edHashToScalar(h: string): string {
    return decimalToLe32(al_str(al_mod((al_int(le32Decimal(al_sub(h, 0n, 32n))) + (115792089237316195423570985008687907853269984665640564039457584007913129639936n * al_int(le32Decimal(al_sub(h, 32n, 64n))))), 7237005577332262213973186563042994240857116359379907606001950938285454250989n)));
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
  export function p256DecodePublic(wire: string): P256Point | null {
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
  export function ecdsaP256VerifyImpl(publicKey: string, msg: string, signature: string): boolean {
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
  export function p256ScalarOk(d: string): boolean {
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
  export function ecdsaP256PublicKeyImpl(privateKey: string): string | null {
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
  export function ecdsaP256SignImpl(privateKey: string, msg: string): string | null {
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
  export function rsaPssSha256VerifyImpl(modulus: string, exponent: bigint, msg: string, signature: string): boolean {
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

