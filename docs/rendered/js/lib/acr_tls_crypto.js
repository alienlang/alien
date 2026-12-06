// [Alien pure view (js) | 90 fns, 2 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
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

// module acr_tls_crypto

// export: bytes-ct-eq, ascii-lower-byte, bytes-xor, bytes-u16-be, bytes-u24-be, bytes-u32-be, word64, make-word64, word64-hi, word64-lo, word64-be, u16-be-at, u24-be-at, decimal-to-le32, le32-decimal, u32, zero-bytes, tls-cipher-key-len, tls-cipher-hash-len, tls-hash, tls-th, tls-hmac, tls-traffic-key, tls-traffic-iv, tls-key-cipher, hkdf-extract-impl, hkdf-expand-impl, hkdf-expand-label-impl, derive-secret-impl, zero-key, hkdf-extract-h, hkdf-expand-label-h, derive-secret-h, sha384-impl, hmac-sha384-impl, tls13-derive-hs-secrets, tls13-derive-app-secrets, tls13-finished-verify, word64-add, sha512-impl, ed-identity, ed-table-store, ed-table-entry, ed-expand-secret, ed-hash-to-scalar, p256-decode-public, ecdsa-p256-verify-impl, p256-scalar-ok, ecdsa-p256-public-key-impl, ecdsa-p256-sign-impl, rsa-pss-sha256-verify-impl, rsa-pkcs1-sha256-verify-impl, der-wrap, der-seq, der-bitstring, ed25519-oid, p256point

// import exp.crypto_field25519

// import exp.crypto_scalar25519

// import result as r

// import exp.x509_crypto as x509c

/** Accumulate differences in four lanes where possible; the trip count depends only on length. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} n @param {bigint} diff @returns {boolean} */
function acr_tls_crypto__bytesCtEqLoop(a, b, i, n, diff) {
  if ((i >= n)) {
    return al_bool((diff === 0n));
  } else if ((al_wrap((i + 4n)) <= n)) {
    return acr_tls_crypto__bytesCtEqLoop(a, b, al_wrap((i + 4n)), n, (diff | (bytesU32At(a, i) ^ bytesU32At(b, i))));
  } else {
    return acr_tls_crypto__bytesCtEqLoop(a, b, al_wrap((i + 1n)), n, (diff | (al_at(a, i) ^ al_at(b, i))));
  }
}

/** Constant-time byte-string equality comparison for MAC/Finished verification. */
/** @param {string} a @param {string} b @returns {boolean} */
function acr_tls_crypto__bytesCtEq(a, b) {
  const na = al_len(a);
  const nb = al_len(b);
  if ((!(na === nb))) {
    return null;
  } else {
    return acr_tls_crypto__bytesCtEqLoop(a, b, 0n, na, 0n);
  }
}

/** Lowercase one ASCII byte while leaving nonletters unchanged. */
/** @param {bigint} c @returns {bigint} */
function acr_tls_crypto__asciiLowerByte(c) {
  if (((c >= 65n) && (c <= 90n))) {
    return al_wrap((c + 32n));
  } else {
    return c;
  }
}

/** XOR equal-length byte strings from end to front to produce a forward byte list. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_tls_crypto__bytesXorLoop(a, b, i, acc) {
  if ((i < 0n)) {
    return bytesConcat(acc);
  } else {
    return acr_tls_crypto__bytesXorLoop(a, b, al_wrap((i - 1n)), cons(bytesByte((al_at(a, i) ^ al_at(b, i))), acc));
  }
}

/** XOR equal-length byte strings for the per-record nonce. */
/** @param {string} a @param {string} b @returns {string} */
function acr_tls_crypto__bytesXor(a, b) {
  return acr_tls_crypto__bytesXorLoop(a, b, al_wrap((al_len(a) - 1n)), null);
}

/** Encode 16-bit big-endian. */
/** @param {bigint} v @returns {string} */
function acr_tls_crypto__bytesU16Be(v) {
  return (bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
}

/** Encode 24-bit big-endian. */
/** @param {bigint} v @returns {string} */
function acr_tls_crypto__bytesU24Be(v) {
  return (bytesByte(((v >> 16n) & 255n)) + bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
}

/** Serialize an unsigned 32-bit word without shifting BigInts. */
/** @param {bigint} v @returns {string} */
function acr_tls_crypto__bytesU32Be(v) {
  return (bytesByte((v >> 24n)) + bytesByte((v >> 16n)) + bytesByte((v >> 8n)) + bytesByte(v));
}

/** Represent an unsigned 64-bit word as two independent fixnum lanes. */
class AcrTlsCrypto__Word64 {
  constructor(hi, lo) {
    this.hi = hi;
    this.lo = lo;
    Object.freeze(this);
  }
}

/** Serialize the two lanes most-significant first, including values beyond the fixnum range. */
/** @param {AcrTlsCrypto__Word64} v @returns {string} */
function acr_tls_crypto__word64Be(v) {
  return (acr_tls_crypto__bytesU32Be(acr_tls_crypto__word64Hi(v)) + acr_tls_crypto__bytesU32Be(acr_tls_crypto__word64Lo(v)));
}

/** Read 16-bit big-endian from string. */
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_tls_crypto__u16BeAt(s, i) {
  return bytesU16beAt(s, i);
}

/** Read 24-bit big-endian from string. */
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_tls_crypto__u24BeAt(s, i) {
  return (al_wrap((al_at(s, i) << 16n)) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 8n)) | al_at(s, al_wrap((i + 2n)))));
}

/**
 * Encode the exact integer written in decimal text as 32 little-endian bytes, for public constants in self-checks
 * (strict typing has no BigInt type; secret Ed25519 scalars use exp.crypto_scalar25519 instead).
 */
/** @param {string} dec @returns {string} */
function acr_tls_crypto__decimalToLe32(dec) {
  const number = al_int(dec);
  const radix = 18446744073709551616n;
  const hi = al_div(number, radix);
  const hi2 = al_div(hi, radix);
  return (bytesU64(al_mod(number, radix)) + bytesU64(al_mod(hi, radix)) + bytesU64(al_mod(hi2, radix)) + bytesU64(al_div(hi2, radix)));
}

/** Decode four exact little-endian words as decimal text, without introducing a fixnum guard on the value. */
/** @param {string} input @returns {string} */
function acr_tls_crypto__le32Decimal(input) {
  const radix = 18446744073709551616n;
  return al_str((bytesU64At(input, 0n) + (radix * (bytesU64At(input, 8n) + (radix * (bytesU64At(input, 16n) + (radix * bytesU64At(input, 24n))))))));
}

/** Mask a fixnum to the low 32 bits. */
/** @param {bigint} x @returns {bigint} */
function acr_tls_crypto__u32(x) {
  return (x & 4294967295n);
}

/** Build n zero bytes eight at a time; private so its recursion skips the exported entry checks. */
// local
/** @param {bigint} n @returns {string} */
function acr_tls_crypto__zeroBytesRun(n) {
  if ((n <= 8n)) {
    return al_sub(bytesU64(0n), 0n, n);
  } else {
    return (bytesU64(0n) + acr_tls_crypto__zeroBytesRun(al_wrap((n - 8n))));
  }
}

/** Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD. */
/** @param {bigint} n @returns {string} */
function acr_tls_crypto__zeroBytes(n) {
  return acr_tls_crypto__zeroBytesRun(n);
}

/**
 * AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32
 * (TLS_AES_256_GCM_SHA384 0x1302 and TLS_CHACHA20_POLY1305_SHA256 0x1303).
 */
/** @param {bigint} cipher @returns {bigint} */
function acr_tls_crypto__tlsCipherKeyLen(cipher) {
  if ((cipher === 4865n)) {
    return 16n;
  } else {
    return 32n;
  }
}

/** Hash.length of a suite's transcript hash and HKDF: 48 for TLS_AES_256_GCM_SHA384 (0x1302), else 32. */
/** @param {bigint} cipher @returns {bigint} */
function acr_tls_crypto__tlsCipherHashLen(cipher) {
  if ((cipher === 4866n)) {
    return 48n;
  } else {
    return 32n;
  }
}

/** Hash msg with SHA-384 when hl is 48 and SHA-256 otherwise. */
/** @param {bigint} hl @param {string} msg @returns {string} */
function acr_tls_crypto__tlsHash(hl, msg) {
  if ((hl === 48n)) {
    return acr_tls_crypto__sha384Impl(msg);
  } else {
    return sha256(msg);
  }
}

/** Transcript-Hash(msgs) under the negotiated suite's hash. */
/** @param {bigint} cipher @param {string} msgs @returns {string} */
function acr_tls_crypto__tlsTh(cipher, msgs) {
  return acr_tls_crypto__tlsHash(acr_tls_crypto__tlsCipherHashLen(cipher), msgs);
}

/** HMAC with SHA-384 when hl is 48 and SHA-256 otherwise. */
/** @param {bigint} hl @param {string} key @param {string} msg @returns {string} */
function acr_tls_crypto__tlsHmac(hl, key, msg) {
  if ((hl === 48n)) {
    return acr_tls_crypto__hmacSha384Impl(key, msg);
  } else {
    return hmacSha256(key, msg);
  }
}

/**
 * Record protection key from a traffic secret. An AES-256-GCM key carries one trailing 0x02 suite byte
 * (33 bytes), so record sealing and the RFC 8446 5.5 budget dispatch on key length alone:
 * 16 AES-128-GCM, 32 ChaCha20-Poly1305, 33 AES-256-GCM.
 */
/** @param {bigint} cipher @param {string} secret @returns {string} */
function acr_tls_crypto__tlsTrafficKey(cipher, secret) {
  const k = acr_tls_crypto__hkdfExpandLabelH(acr_tls_crypto__tlsCipherHashLen(cipher), secret, "key", "", acr_tls_crypto__tlsCipherKeyLen(cipher));
  if ((cipher === 4866n)) {
    return (k + bytesByte(2n));
  } else {
    return k;
  }
}

/** Record protection IV (12 bytes) from a traffic secret under the suite's hash. */
/** @param {bigint} cipher @param {string} secret @returns {string} */
function acr_tls_crypto__tlsTrafficIv(cipher, secret) {
  return acr_tls_crypto__hkdfExpandLabelH(acr_tls_crypto__tlsCipherHashLen(cipher), secret, "iv", "", 12n);
}

/** Suite of a record key as tls-traffic-key builds it: 16 bytes 0x1301, 33 bytes 0x1302, else 0x1303. */
/** @param {string} key @returns {bigint} */
function acr_tls_crypto__tlsKeyCipher(key) {
  if ((al_len(key) === 16n)) {
    return 4865n;
  } else if ((al_len(key) === 33n)) {
    return 4866n;
  } else {
    return 4867n;
  }
}

/** HKDF-Extract(salt, ikm) = HMAC-Hash(salt, ikm) with the hl-byte hash. */
/** @param {bigint} hl @param {string} salt @param {string} ikm @returns {string} */
function acr_tls_crypto__hkdfExtractH(hl, salt, ikm) {
  return acr_tls_crypto__tlsHmac(hl, salt, ikm);
}

/** HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm). */
/** @param {string} salt @param {string} ikm @returns {string} */
function acr_tls_crypto__hkdfExtractImpl(salt, ikm) {
  return hmacSha256(salt, ikm);
}

/** Derive HKDF blocks with a one-byte counter that terminates before it can wrap. */
// local
/** @param {bigint} hl @param {string} prk @param {string} info @param {bigint} n @param {bigint} i @param {string} prev @param {string} acc @returns {string} */
function acr_tls_crypto__hkdfExpandLoop(hl, prk, info, n, i, prev, acc) {
  if ((al_len(acc) >= n)) {
    return al_sub(acc, 0n, n);
  } else {
    const block = acr_tls_crypto__tlsHmac(hl, prk, (prev + info + bytesByte(i)));
    return acr_tls_crypto__hkdfExpandLoop(hl, prk, info, n, al_wrap((i + 1n)), block, (acc + block));
  }
}

/** Expand up to 255 hash blocks as required by RFC 5869. */
// local
/** @param {bigint} hl @param {string} prk @param {string} info @param {bigint} length @returns {string} */
function acr_tls_crypto__hkdfExpandH(hl, prk, info, length) {
  if (((length < 0n) || (length > al_wrap((255n * hl))))) {
    throw new Error("Invalid HKDF output length");
  } else {
    return acr_tls_crypto__hkdfExpandLoop(hl, prk, info, length, 1n, "", "");
  }
}

/** Expand up to 255 SHA-256 blocks as required by RFC 5869. */
/** @param {string} prk @param {string} info @param {bigint} length @returns {string} */
function acr_tls_crypto__hkdfExpandImpl(prk, info, length) {
  return acr_tls_crypto__hkdfExpandH(32n, prk, info, length);
}

/** Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding, with the hl-byte hash. */
/** @param {bigint} hl @param {string} secret @param {string} label @param {string} context @param {bigint} length @returns {string} */
function acr_tls_crypto__hkdfExpandLabelH(hl, secret, label, context, length) {
  const tlsLabel = ("tls13 " + label);
  if ((al_equal(label, "") ||
    (al_len(tlsLabel) > 255n) ||
    (al_len(context) > 255n) ||
    (length < 0n) ||
    (length > al_wrap((255n * hl))))) {
    throw new Error("Invalid TLS HKDF label or length");
  } else {
    return acr_tls_crypto__hkdfExpandH(hl, secret, (acr_tls_crypto__bytesU16Be(length) + bytesByte(al_len(tlsLabel)) + tlsLabel + bytesByte(al_len(context)) + context), length);
  }
}

/** Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding (SHA-256). */
/** @param {string} secret @param {string} label @param {string} context @param {bigint} length @returns {string} */
function acr_tls_crypto__hkdfExpandLabelImpl(secret, label, context, length) {
  return acr_tls_crypto__hkdfExpandLabelH(32n, secret, label, context, length);
}

/** Derive-Secret(secret, label, messages) for the hl-byte hash. */
/** @param {bigint} hl @param {string} secret @param {string} label @param {string} messages @returns {string} */
function acr_tls_crypto__deriveSecretH(hl, secret, label, messages) {
  return acr_tls_crypto__hkdfExpandLabelH(hl, secret, label, acr_tls_crypto__tlsHash(hl, messages), hl);
}

/** Derive-Secret for TLS 1.3 key schedule. */
/** @param {string} secret @param {string} label @param {string} messages @returns {string} */
function acr_tls_crypto__deriveSecretImpl(secret, label, messages) {
  return acr_tls_crypto__deriveSecretH(32n, secret, label, messages);
}

/** 32 zero bytes for HKDF inputs. */
/** @returns {string} */
function acr_tls_crypto__zeroKey() {
  return acr_tls_crypto__zeroBytes(32n);
}

/** Derive TLS 1.3 handshake secrets; key-len is the suite AEAD key size (16 AES-128-GCM, 32 ChaCha20). */
/** @param {string} sharedSecret @param {string} helloHash @param {bigint} keyLen @returns {ReadonlyMap<string, string>} */
function acr_tls_crypto__tls13DeriveHsSecrets(sharedSecret, helloHash, keyLen) {
  const earlySecret = acr_tls_crypto__hkdfExtractImpl(acr_tls_crypto__zeroKey(), acr_tls_crypto__zeroKey());
  const derived = acr_tls_crypto__deriveSecretImpl(earlySecret, "derived", "");
  const hsSecret = acr_tls_crypto__hkdfExtractImpl(derived, sharedSecret);
  const cHs = acr_tls_crypto__hkdfExpandLabelImpl(hsSecret, "c hs traffic", helloHash, 32n);
  const sHs = acr_tls_crypto__hkdfExpandLabelImpl(hsSecret, "s hs traffic", helloHash, 32n);
  const cKey = acr_tls_crypto__hkdfExpandLabelImpl(cHs, "key", "", keyLen);
  const cIv = acr_tls_crypto__hkdfExpandLabelImpl(cHs, "iv", "", 12n);
  const sKey = acr_tls_crypto__hkdfExpandLabelImpl(sHs, "key", "", keyLen);
  const sIv = acr_tls_crypto__hkdfExpandLabelImpl(sHs, "iv", "", 12n);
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

/** Derive TLS 1.3 application secrets and record keys of cipher from the hash through server Finished. */
/** @param {string} hsSecret @param {string} fullHash @param {bigint} cipher @returns {ReadonlyMap<string, string>} */
function acr_tls_crypto__tls13DeriveAppSecrets(hsSecret, fullHash, cipher) {
  const hl = acr_tls_crypto__tlsCipherHashLen(cipher);
  const derived = acr_tls_crypto__deriveSecretH(hl, hsSecret, "derived", "");
  const master = acr_tls_crypto__hkdfExtractH(hl, derived, acr_tls_crypto__zeroBytes(hl));
  const cAp = acr_tls_crypto__hkdfExpandLabelH(hl, master, "c ap traffic", fullHash, hl);
  const sAp = acr_tls_crypto__hkdfExpandLabelH(hl, master, "s ap traffic", fullHash, hl);
  return new Map([
    [sym("c-key"), acr_tls_crypto__tlsTrafficKey(cipher, cAp)],
    [sym("c-iv"), acr_tls_crypto__tlsTrafficIv(cipher, cAp)],
    [sym("s-key"), acr_tls_crypto__tlsTrafficKey(cipher, sAp)],
    [sym("s-iv"), acr_tls_crypto__tlsTrafficIv(cipher, sAp)],
    [sym("c-ap"), cAp],
    [sym("s-ap"), sAp]
  ]);
}

/** Compute Finished verify_data; a 48-byte base key is a SHA-384 traffic secret, any other a SHA-256 one. */
/** @param {string} baseKey @param {string} th @returns {string} */
function acr_tls_crypto__tls13FinishedVerify(baseKey, th) {
  const hl = ((al_len(baseKey) === 48n) ? 48n : 32n);
  const fk = acr_tls_crypto__hkdfExpandLabelH(hl, baseKey, "finished", "", hl);
  return acr_tls_crypto__tlsHmac(hl, fk, th);
}

/** Add two SHA-512 words, propagating the low-lane carry before truncating. */
/** @param {AcrTlsCrypto__Word64} a @param {AcrTlsCrypto__Word64} b @returns {AcrTlsCrypto__Word64} */
function acr_tls_crypto__word64Add(a, b) {
  const lo = al_wrap((acr_tls_crypto__word64Lo(a) + acr_tls_crypto__word64Lo(b)));
  return acr_tls_crypto__makeWord64(
    acr_tls_crypto__u32(al_wrap((al_wrap((acr_tls_crypto__word64Hi(a) + acr_tls_crypto__word64Hi(b))) + (lo >> 32n)))),
    acr_tls_crypto__u32(lo)
  );
}

/** Select y or z bitwise with x as the per-lane mask. */
// local
/** @param {bigint} x @param {bigint} y @param {bigint} z @returns {bigint} */
function acr_tls_crypto__choose32(x, y, z) {
  return (z ^ (x & (y ^ z)));
}

/** Take the majority of three bits in parallel across a lane. */
// local
/** @param {bigint} x @param {bigint} y @param {bigint} z @returns {bigint} */
function acr_tls_crypto__majority32(x, y, z) {
  return ((x & y) | ((x | y) & z));
}

/** Read a 32-bit word in SHA-512's big-endian wire order. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_tls_crypto__u32BeAt(s, i) {
  return (al_wrap((acr_tls_crypto__u16BeAt(s, i) << 16n)) | acr_tls_crypto__u16BeAt(s, al_wrap((i + 2n))));
}

/**
 * Emit one 32-bit lane (half 0 high, 1 low) of the 64-bit word hi:lo rotated right by n (shift when shr is true).
 * Bits shifted past bit 31 are masked off, so the fixnum's own upper bits never matter.
 */
// macro
function acr_tls_crypto__w64Rot(hi, lo, n, half, shr) {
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
function acr_tls_crypto__w64Sigma(hi, lo, r1, r2, r3, half, shr) {
  return [
    sym("fxxor"),
    [sym("fxxor"), [sym("w64-rot"), hi, lo, r1, half, null], [sym("w64-rot"), hi, lo, r2, half, null]],
    [sym("w64-rot"), hi, lo, r3, half, shr]
  ];
}

/** Emit a static byte string of 32-bit words, four little-endian bytes each, for indexed bytes-u32-at reads. */
// macro
function acr_tls_crypto__u32TableLit(...words) {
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
/** @returns {string} */
function acr_tls_crypto__sha512K() {
  return acr_tls_crypto__u32TableLit(1116352408n, 3609767458n, 1899447441n, 602891725n, 3049323471n, 3964484399n, 3921009573n, 2173295548n, 961987163n, 4081628472n, 1508970993n, 3053834265n, 2453635748n, 2937671579n, 2870763221n, 3664609560n, 3624381080n, 2734883394n, 310598401n, 1164996542n, 607225278n, 1323610764n, 1426881987n, 3590304994n, 1925078388n, 4068182383n, 2162078206n, 991336113n, 2614888103n, 633803317n, 3248222580n, 3479774868n, 3835390401n, 2666613458n, 4022224774n, 944711139n, 264347078n, 2341262773n, 604807628n, 2007800933n, 770255983n, 1495990901n, 1249150122n, 1856431235n, 1555081692n, 3175218132n, 1996064986n, 2198950837n, 2554220882n, 3999719339n, 2821834349n, 766784016n, 2952996808n, 2566594879n, 3210313671n, 3203337956n, 3336571891n, 1034457026n, 3584528711n, 2466948901n, 113926993n, 3758326383n, 338241895n, 168717936n, 666307205n, 1188179964n, 773529912n, 1546045734n, 1294757372n, 1522805485n, 1396182291n, 2643833823n, 1695183700n, 2343527390n, 1986661051n, 1014477480n, 2177026350n, 1206759142n, 2456956037n, 344077627n, 2730485921n, 1290863460n, 2820302411n, 3158454273n, 3259730800n, 3505952657n, 3345764771n, 106217008n, 3516065817n, 3606008344n, 3600352804n, 1432725776n, 4094571909n, 1467031594n, 275423344n, 851169720n, 430227734n, 3100823752n, 506948616n, 1363258195n, 659060556n, 3750685593n, 883997877n, 3785050280n, 958139571n, 3318307427n, 1322822218n, 3812723403n, 1537002063n, 2003034995n, 1747873779n, 3602036899n, 1955562222n, 1575990012n, 2024104815n, 1125592928n, 2227730452n, 2716904306n, 2361852424n, 442776044n, 2428436474n, 593698344n, 2756734187n, 3733110249n, 3204031479n, 2999351573n, 3329325298n, 3815920427n, 3391569614n, 3928383900n, 3515267271n, 566280711n, 3940187606n, 3454069534n, 4118630271n, 4000239992n, 116418474n, 1914138554n, 174292421n, 2731055270n, 289380356n, 3203993006n, 460393269n, 320620315n, 685471733n, 587496836n, 852142971n, 1086792851n, 1017036298n, 365543100n, 1126000580n, 2618297676n, 1288033470n, 3409855158n, 1501505948n, 4234509866n, 1607167915n, 987167468n, 1816402316n, 1246189591n);
}

/** SHA-512 initial hash values as (high, low) 32-bit word pairs. */
// local
/** @returns {string} */
function acr_tls_crypto__sha512H0() {
  return acr_tls_crypto__u32TableLit(1779033703n, 4089235720n, 3144134277n, 2227873595n, 1013904242n, 4271175723n, 2773480762n, 1595750129n, 1359893119n, 2917565137n, 2600822924n, 725511199n, 528734635n, 4215389547n, 1541459225n, 327033209n);
}

/** Pad message for SHA-512. */
// local
/** @param {string} msg @returns {string} */
function acr_tls_crypto__sha512Pad(msg) {
  const ml = al_len(msg);
  const mlBits = (ml * 8n);
  const padded = (msg + bytesByte(128n));
  const pl = al_len(padded);
  const rem = al_mod(pl, 128n);
  const zerosNeeded = ((al_int(rem) > 112n) ? al_wrap((240n - al_int(rem))) : al_wrap((112n - al_int(rem))));
  const padded_2 = (padded + acr_tls_crypto__zeroBytes(zerosNeeded));
  const padded_3 = (padded_2 + bytesU64(0n) + acr_tls_crypto__bytesU32Be(al_div(mlBits, 4294967296n)) + acr_tls_crypto__bytesU32Be(al_mod(mlBits, 4294967296n)));
  return padded_3;
}

/** Fill the 80-word schedule in place as (high, low) lanes, the first 16 words loaded big-endian from the block. */
// local
/** @param {string} msg @param {bigint} off @param {bigint} i @param {bigint[]} w @returns {bigint[]} */
function acr_tls_crypto__sha512Schedule(msg, off, i, w) {
  if ((i === 80n)) {
    return w;
  } else if ((i < 16n)) {
    const p = al_wrap((off + al_wrap((i * 8n))));
    const w_2 = mapPut(w, al_wrap((i * 2n)), acr_tls_crypto__u32BeAt(msg, p));
    const w_3 = mapPut(w_2, al_wrap((al_wrap((i * 2n)) + 1n)), acr_tls_crypto__u32BeAt(msg, al_wrap((p + 4n))));
    return acr_tls_crypto__sha512Schedule(msg, off, al_wrap((i + 1n)), w_3);
  } else {
    const j = al_wrap((i * 2n));
    const ah = al_vec_ref(w, al_wrap((j - 4n)));
    const al = al_vec_ref(w, al_wrap((j - 3n)));
    const bh = al_vec_ref(w, al_wrap((j - 30n)));
    const bl = al_vec_ref(w, al_wrap((j - 29n)));
    const lo = al_wrap((al_wrap((acr_tls_crypto__w64Sigma(ah, al, 19n, 61n, 6n, 1n, true) + al_vec_ref(w, al_wrap((j - 13n))))) + al_wrap((acr_tls_crypto__w64Sigma(bh, bl, 1n, 8n, 7n, 1n, true) + al_vec_ref(w, al_wrap((j - 31n)))))));
    const hi = al_wrap((al_wrap((acr_tls_crypto__w64Sigma(ah, al, 19n, 61n, 6n, 0n, true) + al_vec_ref(w, al_wrap((j - 14n))))) + al_wrap((al_wrap((acr_tls_crypto__w64Sigma(bh, bl, 1n, 8n, 7n, 0n, true) + al_vec_ref(w, al_wrap((j - 32n))))) + (lo >> 32n)))));
    const w_2 = mapPut(w, j, acr_tls_crypto__u32(hi));
    const w_3 = mapPut(w_2, al_wrap((j + 1n)), acr_tls_crypto__u32(lo));
    return acr_tls_crypto__sha512Schedule(msg, off, al_wrap((i + 1n)), w_3);
  }
}

/**
 * Run rounds i..79 on the working variables a..h held as (high, low) 32-bit lanes in locals, so a round allocates
 * nothing; returns the final working variables.
 */
// local
/** @param {string} k @param {bigint[]} w @param {bigint} i @param {bigint} ah @param {bigint} al @param {bigint} bh @param {bigint} bl @param {bigint} ch @param {bigint} cl @param {bigint} dh @param {bigint} dl @param {bigint} eh @param {bigint} el @param {bigint} fh @param {bigint} fl @param {bigint} gh @param {bigint} gl @param {bigint} hh @param {bigint} hl @returns {bigint[]} */
function acr_tls_crypto__sha512Rounds(k, w, i, ah, al, bh, bl, ch, cl, dh, dl, eh, el, fh, fl, gh, gl, hh, hl) {
  if ((i === 80n)) {
    return [...[ah, al, bh, bl, ch, cl, dh, dl, eh, el, fh, fl, gh, gl, hh, hl]];
  } else {
    const t1l = al_wrap((al_wrap((al_wrap((hl + acr_tls_crypto__w64Sigma(eh, el, 14n, 18n, 41n, 1n, null))) + acr_tls_crypto__choose32(el, fl, gl))) + al_wrap((bytesU32At(k, al_wrap((al_wrap((i * 8n)) + 4n))) + al_vec_ref(w, al_wrap((al_wrap((i * 2n)) + 1n)))))));
    const t1h = al_wrap((al_wrap((al_wrap((hh + acr_tls_crypto__w64Sigma(eh, el, 14n, 18n, 41n, 0n, null))) + acr_tls_crypto__choose32(eh, fh, gh))) + al_wrap((al_wrap((bytesU32At(k, al_wrap((i * 8n))) + al_vec_ref(w, al_wrap((i * 2n))))) + (t1l >> 32n)))));
    const t2l = al_wrap((acr_tls_crypto__w64Sigma(ah, al, 28n, 34n, 39n, 1n, null) + acr_tls_crypto__majority32(al, bl, cl)));
    const t2h = al_wrap((al_wrap((acr_tls_crypto__w64Sigma(ah, al, 28n, 34n, 39n, 0n, null) + acr_tls_crypto__majority32(ah, bh, ch))) + (t2l >> 32n)));
    const nel = al_wrap((dl + acr_tls_crypto__u32(t1l)));
    const nal = al_wrap((acr_tls_crypto__u32(t1l) + acr_tls_crypto__u32(t2l)));
    return acr_tls_crypto__sha512Rounds(k, w, al_wrap((i + 1n)), acr_tls_crypto__u32(al_wrap((al_wrap((t1h + t2h)) + (nal >> 32n)))), acr_tls_crypto__u32(nal), ah, al, bh, bl, ch, cl, acr_tls_crypto__u32(al_wrap((al_wrap((dh + t1h)) + (nel >> 32n)))), acr_tls_crypto__u32(nel), eh, el, fh, fl, gh, gl);
  }
}

/** Add the working variables to the chaining state lane pair by lane pair, modulo 2^64. */
// local
/** @param {bigint[]} h @param {bigint[]} v @param {bigint} i @param {bigint[]} out @returns {bigint[]} */
function acr_tls_crypto__sha512Add(h, v, i, out) {
  if ((i === 16n)) {
    return out;
  } else {
    const lo = al_wrap((al_vec_ref(h, al_wrap((i + 1n))) + al_vec_ref(v, al_wrap((i + 1n)))));
    const out_2 = mapPut(out, i, acr_tls_crypto__u32(al_wrap((al_wrap((al_vec_ref(h, i) + al_vec_ref(v, i))) + (lo >> 32n)))));
    const out_3 = mapPut(out_2, al_wrap((i + 1n)), acr_tls_crypto__u32(lo));
    return acr_tls_crypto__sha512Add(h, v, al_wrap((i + 2n)), out_3);
  }
}

/** Serialize the sixteen state lanes big-endian. */
// local
/** @param {bigint[]} h @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_tls_crypto__sha512Out(h, i, acc) {
  if ((i < 0n)) {
    return bytesConcat(acc);
  } else {
    return acr_tls_crypto__sha512Out(h, al_wrap((i - 1n)), cons(acr_tls_crypto__bytesU32Be(al_vec_ref(h, i)), acc));
  }
}

/** Compress each 128-byte block of the padded message into the state h. */
// local
/** @param {string} msg @param {bigint} off @param {string} k @param {bigint[]} h @returns {string} */
function acr_tls_crypto__sha512Loop(msg, off, k, h) {
  if ((off >= al_len(msg))) {
    return acr_tls_crypto__sha512Out(h, 15n, null);
  } else {
    const w = acr_tls_crypto__sha512Schedule(msg, off, 0n, new Array(al_idx(160n)).fill(0n));
    return acr_tls_crypto__sha512Loop(msg, al_wrap((off + 128n)), k, acr_tls_crypto__sha512Add(h, acr_tls_crypto__sha512Rounds(k, w, 0n, al_vec_ref(h, 0n), al_vec_ref(h, 1n), al_vec_ref(h, 2n), al_vec_ref(h, 3n), al_vec_ref(h, 4n), al_vec_ref(h, 5n), al_vec_ref(h, 6n), al_vec_ref(h, 7n), al_vec_ref(h, 8n), al_vec_ref(h, 9n), al_vec_ref(h, 10n), al_vec_ref(h, 11n), al_vec_ref(h, 12n), al_vec_ref(h, 13n), al_vec_ref(h, 14n), al_vec_ref(h, 15n)), 0n, new Array(al_idx(16n)).fill(0n)));
  }
}

/** Initial state lanes read from the static table. */
// local
/** @param {string} t0 @param {bigint} i @param {bigint[]} v @returns {bigint[]} */
function acr_tls_crypto__sha512Init(t0, i, v) {
  if ((i === 16n)) {
    return v;
  } else {
    const v_2 = mapPut(v, i, bytesU32At(t0, al_wrap((i * 4n))));
    return acr_tls_crypto__sha512Init(t0, al_wrap((i + 1n)), v_2);
  }
}

/** Compute the raw, 64-byte SHA-512 digest. */
/** @param {string} msg @returns {string} */
function acr_tls_crypto__sha512Impl(msg) {
  return acr_tls_crypto__sha512Loop(acr_tls_crypto__sha512Pad(msg), 0n, acr_tls_crypto__sha512K(), acr_tls_crypto__sha512Init(acr_tls_crypto__sha512H0(), 0n, new Array(al_idx(16n)).fill(0n)));
}

/** SHA-384 initial hash values (FIPS 180-4 5.3.4) as (high, low) 32-bit word pairs. */
// local
/** @returns {string} */
function acr_tls_crypto__sha384H0() {
  return acr_tls_crypto__u32TableLit(3418070365n, 3238371032n, 1654270250n, 914150663n, 2438529370n, 812702999n, 355462360n, 4144912697n, 1731405415n, 4290775857n, 2394180231n, 1750603025n, 3675008525n, 1694076839n, 1203062813n, 3204075428n);
}

/** Compute the raw, 48-byte SHA-384 digest: SHA-512 compression from the SHA-384 IV, truncated. */
/** @param {string} msg @returns {string} */
function acr_tls_crypto__sha384Impl(msg) {
  return al_sub((acr_tls_crypto__sha512Loop(acr_tls_crypto__sha512Pad(msg), 0n, acr_tls_crypto__sha512K(), acr_tls_crypto__sha512Init(acr_tls_crypto__sha384H0(), 0n, new Array(al_idx(16n)).fill(0n)))), 0n, 48n);
}

/** XOR every byte of s with the constant c. */
// local
/** @param {string} s @param {bigint} c @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_tls_crypto__xorConstBytes(s, c, i, acc) {
  if ((i < 0n)) {
    return bytesConcat(acc);
  } else {
    return acr_tls_crypto__xorConstBytes(s, c, al_wrap((i - 1n)), cons(bytesByte((al_at(s, i) ^ c)), acc));
  }
}

/** RFC 2104 / RFC 4231 HMAC-SHA384 (128-byte block; longer keys are hashed first). */
/** @param {string} key @param {string} msg @returns {string} */
function acr_tls_crypto__hmacSha384Impl(key, msg) {
  const k = ((al_len(key) > 128n) ? acr_tls_crypto__sha384Impl(key) : key);
  const kb = (k + acr_tls_crypto__zeroBytes(al_wrap((128n - al_len(k)))));
  return acr_tls_crypto__sha384Impl((acr_tls_crypto__xorConstBytes(kb, 92n, 127n, null) + acr_tls_crypto__sha384Impl((acr_tls_crypto__xorConstBytes(kb, 54n, 127n, null) + msg))));
}

/** Ed25519 identity point. */
/** @returns {readonly Field[]} */
function acr_tls_crypto__edIdentity() {
  return [fpSmall(0n), fpSmall(1n), fpSmall(1n), fpSmall(0n)];
}

/** Copy the four 5-limb coordinates of one point into its 20-limb slot of a flat table. */
/** @param {bigint[]} tbl @param {readonly Field[]} pt @param {bigint} base @returns {bigint[]} */
function acr_tls_crypto__edTableStore(tbl, pt, base) {
  const tbl_2 = edTableStoreField(tbl, nth(0n, pt), base);
  const tbl_3 = edTableStoreField(tbl_2, nth(1n, pt), al_wrap((base + 5n)));
  const tbl_4 = edTableStoreField(tbl_3, nth(2n, pt), al_wrap((base + 10n)));
  return edTableStoreField(tbl_4, nth(3n, pt), al_wrap((base + 15n)));
}

/** Read [digit]P; secret digits use the full masked scan, public ones a direct index. */
/** @param {bigint[]} tbl @param {bigint} digit @param {boolean} secret @returns {readonly Field[]} */
function acr_tls_crypto__edTableEntry(tbl, digit, secret) {
  const m = edTableMasks(digit, secret);
  return [
    edTableCoord(tbl, m, digit, 0n),
    edTableCoord(tbl, m, digit, 5n),
    edTableCoord(tbl, m, digit, 10n),
    edTableCoord(tbl, m, digit, 15n)
  ];
}

/** Expand Ed25519 secret: returns (cons scalar prefix). */
/** @param {string} seed @returns {[string, string]} */
function acr_tls_crypto__edExpandSecret(seed) {
  const h = acr_tls_crypto__sha512Impl(seed);
  const aBytes = al_sub(h, 0n, 32n);
  const b0 = (al_at(aBytes, 0n) & 248n);
  const b31 = ((al_at(aBytes, 31n) & 63n) | 64n);
  const a = (bytesByte(b0) + al_sub(aBytes, 1n, 31n) + bytesByte(b31));
  return cons(a, al_sub(h, 32n, 64n));
}

/**
 * Reduce the 64-byte little-endian hash modulo the group order with the constant-time fixed-limb
 * exp.crypto_scalar25519 reduction (no BigInt or decimal-string conversion of secret nonces).
 */
/** @param {string} h @returns {string} */
function acr_tls_crypto__edHashToScalar(h) {
  return edReduce64Ct(h);
}

/** Multiply a nonnegative decimal string by 256 and add one byte using fixnum digits. */
// local
/** @param {string} s @param {bigint} i @param {bigint} carry @param {string} acc @returns {string} */
function acr_tls_crypto__decimalMulByteLoop(s, i, carry, acc) {
  if ((i < 0n)) {
    if ((carry === 0n)) {
      return acc;
    } else {
      return (al_str(carry) + acc);
    }
  } else {
    const v = al_wrap((al_wrap((al_wrap((al_at(s, i) - 48n)) * 256n)) + carry));
    const digit = al_mod(v, 10n);
    return acr_tls_crypto__decimalMulByteLoop(s, al_wrap((i - 1n)), al_wrap(al_div(v, 10n)), (bytesByte(al_wrap((48n + digit))) + acc));
  }
}

/** Decode bytes to a decimal string so arbitrary integers never cross a typed boundary. */
// local
/** @param {string} s @param {bigint} i @param {string} v @returns {string} */
function acr_tls_crypto__beToDecimalLoop(s, i, v) {
  if ((i >= al_len(s))) {
    return v;
  } else {
    return acr_tls_crypto__beToDecimalLoop(s, al_wrap((i + 1n)), acr_tls_crypto__decimalMulByteLoop(v, al_wrap((al_len(v) - 1n)), al_at(s, i), ""));
  }
}

/** Emit fixed-width bytes while carrying the exact value as a decimal string. */
// local
/** @param {string} v @param {bigint} n @param {readonly string[]} acc @returns {string} */
function acr_tls_crypto__intStringToBeLoop(v, n, acc) {
  if ((n === 0n)) {
    return bytesConcat(acc);
  } else {
    const number = al_int(v);
    return acr_tls_crypto__intStringToBeLoop(al_str(al_div(number, 256n)), al_wrap((n - 1n)), cons(bytesByte(al_int(al_mod(number, 256n))), acc));
  }
}

/** Count significant bits while carrying the exact value as decimal text. */
// local
/** @param {string} v @param {bigint} n @returns {bigint} */
function acr_tls_crypto__intBitLength(v, n) {
  const number = al_int(v);
  if ((number === 0n)) {
    return n;
  } else {
    return acr_tls_crypto__intBitLength(al_str(al_div(number, 2n)), al_wrap((n + 1n)));
  }
}

/** Binary modular exponentiation with exact state serialized across recursive calls. */
// local
/** @param {string} baseStr @param {string} expStr @param {string} mStr @param {string} accStr @returns {string} */
function acr_tls_crypto__modPowLoop(baseStr, expStr, mStr, accStr) {
  const base = al_int(baseStr);
  const exp = al_int(expStr);
  const m = al_int(mStr);
  const acc = al_int(accStr);
  if ((exp === 0n)) {
    return accStr;
  } else {
    return acr_tls_crypto__modPowLoop(al_str(al_mod((base * base), m)), al_str(al_div(exp, 2n)), mStr, al_str(((al_mod(exp, 2n) === 1n) ? al_mod((acc * base), m) : acc)));
  }
}

/**
 * Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields: each function parses the coordinates
 * it needs into local exact integers and binds the field prime p (115792...) or the group order n locally.
 */
class AcrTlsCrypto__P256Point {
  constructor(x, y, z) {
    this.x = x;
    this.y = y;
    this.z = z;
    Object.freeze(this);
  }
}

/** Return the P-256 identity point. */
// local
/** @returns {AcrTlsCrypto__P256Point} */
function acr_tls_crypto__p256Infinity() {
  return acr_tls_crypto__makeP256point("0", "1", "0");
}

/** Double a Jacobian point using the a=-3 formulas from SEC 1. */
// local
/** @param {AcrTlsCrypto__P256Point} p @returns {AcrTlsCrypto__P256Point} */
function acr_tls_crypto__p256Double(p) {
  const y = al_int(acr_tls_crypto__p256pointY(p));
  const z = al_int(acr_tls_crypto__p256pointZ(p));
  if (((z === 0n) || (y === 0n))) {
    return acr_tls_crypto__p256Infinity();
  } else {
    const pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951n;
    const x = al_int(acr_tls_crypto__p256pointX(p));
    const yy = al_mod((y * y), pp);
    const yyyy = al_mod((yy * yy), pp);
    const zz = al_mod((z * z), pp);
    const s = al_mod((4n * (x * yy)), pp);
    const m = al_mod((3n * (al_mod((x - zz), pp) * al_mod((x + zz), pp))), pp);
    const nx = al_mod(((m * m) - (2n * s)), pp);
    const ny = al_mod(((m * al_mod((s - nx), pp)) - (8n * yyyy)), pp);
    const nz = al_mod((2n * (y * z)), pp);
    return acr_tls_crypto__makeP256point(al_str(nx), al_str(ny), al_str(nz));
  }
}

/** Add two Jacobian points, handling identity, equality and opposite points explicitly. */
// local
/** @param {AcrTlsCrypto__P256Point} p @param {AcrTlsCrypto__P256Point} q @returns {AcrTlsCrypto__P256Point} */
function acr_tls_crypto__p256Add(p, q) {
  const pz = al_int(acr_tls_crypto__p256pointZ(p));
  const qz = al_int(acr_tls_crypto__p256pointZ(q));
  if ((pz === 0n)) {
    return q;
  } else if ((qz === 0n)) {
    return p;
  } else {
    const pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951n;
    const z1z1 = al_mod((pz * pz), pp);
    const z2z2 = al_mod((qz * qz), pp);
    const u1 = al_mod((al_int(acr_tls_crypto__p256pointX(p)) * z2z2), pp);
    const u2 = al_mod((al_int(acr_tls_crypto__p256pointX(q)) * z1z1), pp);
    const s1 = al_mod((al_int(acr_tls_crypto__p256pointY(p)) * (qz * z2z2)), pp);
    const s2 = al_mod((al_int(acr_tls_crypto__p256pointY(q)) * (pz * z1z1)), pp);
    if ((u1 === u2)) {
      if ((s1 === s2)) {
        return acr_tls_crypto__p256Double(p);
      } else {
        return acr_tls_crypto__p256Infinity();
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
      return acr_tls_crypto__makeP256point(al_str(nx), al_str(ny), al_str(nz));
    }
  }
}

/** Multiply a public P-256 point with double-and-add using a serialized scalar. */
// local
/** @param {string} kStr @param {AcrTlsCrypto__P256Point} p @param {AcrTlsCrypto__P256Point} acc @returns {AcrTlsCrypto__P256Point} */
function acr_tls_crypto__p256MulLoop(kStr, p, acc) {
  const k = al_int(kStr);
  if ((k === 0n)) {
    return acc;
  } else {
    return acr_tls_crypto__p256MulLoop(al_str(al_div(k, 2n)), acr_tls_crypto__p256Double(p), ((al_mod(k, 2n) === 1n) ? acr_tls_crypto__p256Add(acc, p) : acc));
  }
}

/** Convert a non-infinity Jacobian x coordinate to serialized affine form. */
// local
/** @param {AcrTlsCrypto__P256Point} p @returns {string} */
function acr_tls_crypto__p256AffineX(p) {
  const pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951n;
  const zi = al_int(acr_tls_crypto__modPowLoop(al_str(al_mod(al_int(acr_tls_crypto__p256pointZ(p)), pp)), al_str((pp - 2n)), al_str(pp), "1"));
  const zi2 = al_mod((zi * zi), pp);
  return al_str(al_mod((al_int(acr_tls_crypto__p256pointX(p)) * zi2), pp));
}

/** Validate and decode an uncompressed SEC1 P-256 public point. */
/** @param {string} wire @returns {(AcrTlsCrypto__P256Point | null)} */
function acr_tls_crypto__p256DecodePublic(wire) {
  if (((!(al_len(wire) === 65n)) || (!(al_at(wire, 0n) === 4n)))) {
    return null;
  } else {
    const pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951n;
    const x = al_int(acr_tls_crypto__beToDecimalLoop(al_sub(wire, 1n, 33n), 0n, "0"));
    const y = al_int(acr_tls_crypto__beToDecimalLoop(al_sub(wire, 33n, 65n), 0n, "0"));
    if (((x >= pp) ||
      (y >= pp) ||
      (!(al_mod((y * y), pp) === al_mod(((((x * x) * x) - (3n * x)) + 41058363725152142129326129780047268409114441015993725554835256314039467401291n), pp))))) {
      return null;
    } else {
      return acr_tls_crypto__makeP256point(al_str(x), al_str(y), "1");
    }
  }
}

/** Parse one canonical positive DER INTEGER and return its value and next offset. */
// local
/** @param {string} s @param {bigint} off @param {bigint} end @returns {([string, bigint] | null)} */
function acr_tls_crypto__derPositiveInteger(s, off, end) {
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
      return cons(al_str(al_int(acr_tls_crypto__beToDecimalLoop(al_sub(s, start, next), 0n, "0"))), next);
    }
  }
}

/** Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s. */
// local
/** @param {string} sig @returns {([string, string] | null)} */
function acr_tls_crypto__ecdsaDerRs(sig) {
  if (((al_len(sig) < 6n) ||
    (!(al_at(sig, 0n) === 48n)) ||
    (!(al_at(sig, 1n) === al_wrap((al_len(sig) - 2n)))) ||
    (al_len(sig) >= 128n))) {
    return null;
  } else {
    const r_2 = acr_tls_crypto__derPositiveInteger(sig, 2n, al_len(sig));
    if ((r_2 === null)) {
      return null;
    } else {
      const s = acr_tls_crypto__derPositiveInteger(sig, tail(r_2), al_len(sig));
      if (((s === null) || (!(tail(s) === al_len(sig))))) {
        return null;
      } else {
        return cons(head(r_2), head(s));
      }
    }
  }
}

/** Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order). */
/** @param {string} publicKey @param {string} msg @param {string} signature @returns {boolean} */
function acr_tls_crypto__ecdsaP256VerifyImpl(publicKey, msg, signature) {
  const q = acr_tls_crypto__p256DecodePublic(publicKey);
  const rs = acr_tls_crypto__ecdsaDerRs(signature);
  if (((q === null) || (rs === null))) {
    return null;
  } else {
    const pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369n;
    const r_2 = al_int(head(rs));
    const s = al_int(tail(rs));
    if (((r_2 <= 0n) || (r_2 >= pn) || (s <= 0n) || (s >= pn))) {
      return null;
    } else {
      const w = al_int(acr_tls_crypto__modPowLoop(al_str(al_mod(s, pn)), al_str((pn - 2n)), al_str(pn), "1"));
      const z = al_int(acr_tls_crypto__beToDecimalLoop(sha256(msg), 0n, "0"));
      const u1 = al_mod((z * w), pn);
      const u2 = al_mod((r_2 * w), pn);
      const g = acr_tls_crypto__makeP256point(
        "48439561293906451759052585252797914202762949526041747995844080717082404635286",
        "36134250956749795798585127919587881956611106672985015071877198253568414405109",
        "1"
      );
      const rpoint = acr_tls_crypto__p256Add(acr_tls_crypto__p256MulLoop(al_str(u1), g, acr_tls_crypto__p256Infinity()), acr_tls_crypto__p256MulLoop(al_str(u2), q, acr_tls_crypto__p256Infinity()));
      return (
        al_bool((!(al_int(acr_tls_crypto__p256pointZ(rpoint)) === 0n))) &&
        al_bool((al_mod(al_int(acr_tls_crypto__p256AffineX(rpoint)), pn) === r_2))
      );
    }
  }
}

/**
 * A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n, checked branch-free on fixed
 * radix-2^52 limbs by exp.x509_crypto (no BigInt conversion of the secret; only the accept bit is released).
 */
/** @param {string} d @returns {boolean} */
function acr_tls_crypto__p256ScalarOk(d) {
  return x509c.p256ScalarOkP(d);
}

/**
 * Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range,
 * with the constant-time fixed-window Montgomery ladder of exp.x509_crypto.
 */
/** @param {string} privateKey @returns {(string | null)} */
function acr_tls_crypto__ecdsaP256PublicKeyImpl(privateKey) {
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
/** @param {string} v @param {bigint} i @returns {string} */
function acr_tls_crypto__derUint32Bytes(v, i) {
  if (((i < 31n) && (al_at(v, i) === 0n))) {
    return acr_tls_crypto__derUint32Bytes(v, al_wrap((i + 1n)));
  } else if ((al_at(v, i) >= 128n)) {
    return acr_tls_crypto__derWrap(2n, (bytesByte(0n) + al_sub(v, i, 32n)));
  } else {
    return acr_tls_crypto__derWrap(2n, al_sub(v, i, 32n));
  }
}

/**
 * Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key outside
 * 1 <= d < n. The secret scalars d, k, k^-1 and s stay in exp.x509_crypto fixed-limb Montgomery arithmetic.
 */
/** @param {string} privateKey @param {string} msg @returns {(string | null)} */
function acr_tls_crypto__ecdsaP256SignImpl(privateKey, msg) {
  const __xar_m = x509c.p256Sign(privateKey, msg);
  if (false) {
    return acr_tls_crypto__derSeq((acr_tls_crypto__derUint32Bytes(head(rs), 0n) + acr_tls_crypto__derUint32Bytes(tail(rs), 0n)));
  }
  if (false) {
    return null;
  }
  return null;
}

/** Expand MGF1-SHA256 blocks until exactly mask-len bytes have been produced. */
// local
/** @param {string} seed @param {bigint} maskLen @param {bigint} counter @param {string} acc @returns {string} */
function acr_tls_crypto__mgf1Loop(seed, maskLen, counter, acc) {
  if ((al_len(acc) >= maskLen)) {
    return al_sub(acc, 0n, maskLen);
  } else {
    return acr_tls_crypto__mgf1Loop(seed, maskLen, al_wrap((counter + 1n)), (acc + sha256((seed + acr_tls_crypto__bytesU32Be(counter)))));
  }
}

/** MGF1 with SHA-256. */
// local
/** @param {string} seed @param {bigint} maskLen @returns {string} */
function acr_tls_crypto__mgf1Sha256(seed, maskLen) {
  return acr_tls_crypto__mgf1Loop(seed, maskLen, 0n, "");
}

/** Require a run of zero bytes followed by the PSS 0x01 delimiter. */
// local
/** @param {string} db @param {bigint} i @param {bigint} one @returns {boolean} */
function acr_tls_crypto__pssDbPrefixOk(db, i, one) {
  if ((i === one)) {
    return al_bool((al_at(db, i) === 1n));
  } else if ((!(al_at(db, i) === 0n))) {
    return null;
  } else {
    return acr_tls_crypto__pssDbPrefixOk(db, al_wrap((i + 1n)), one);
  }
}

/** Recover a fixed-width RSA encoded message after checking signature range. */
// local
/** @param {string} modulus @param {bigint} exponent @param {string} signature @returns {(string | null)} */
function acr_tls_crypto__rsaRecover(modulus, exponent, signature) {
  const n = al_int(acr_tls_crypto__beToDecimalLoop(modulus, 0n, "0"));
  const s = al_int(acr_tls_crypto__beToDecimalLoop(signature, 0n, "0"));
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
    return acr_tls_crypto__intStringToBeLoop(acr_tls_crypto__modPowLoop(al_str(al_mod(s, n)), al_str(exponent), al_str(n), "1"), k, null);
  }
}

/** Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt. */
/** @param {string} modulus @param {bigint} exponent @param {string} msg @param {string} signature @returns {boolean} */
function acr_tls_crypto__rsaPssSha256VerifyImpl(modulus, exponent, msg, signature) {
  const em = acr_tls_crypto__rsaRecover(modulus, exponent, signature);
  if ((em === null)) {
    return null;
  } else {
    const emLen = al_len(em);
    const emBits = al_wrap((acr_tls_crypto__intBitLength(acr_tls_crypto__beToDecimalLoop(modulus, 0n, "0"), 0n) - 1n));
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
      const mask = acr_tls_crypto__mgf1Sha256(h, dbLen);
      const db0 = acr_tls_crypto__bytesXor(masked, mask);
      const topMask = (255n >> (unused & 63n));
      const db = (bytesByte((al_at(db0, 0n) & topMask)) + al_sub(db0, 1n, dbLen));
      const one = al_wrap((dbLen - 33n));
      const salt = al_sub(db, al_wrap((dbLen - 32n)), dbLen);
      const hp = sha256((acr_tls_crypto__zeroBytes(8n) + sha256(msg) + salt));
      return (
        ((al_at(masked, 0n) & (topMask ^ 255n)) === 0n)
          ? (
            al_truthy(acr_tls_crypto__pssDbPrefixOk(db, 0n, one))
              ? acr_tls_crypto__bytesCtEq(h, hp)
              : null
          )
          : null
      );
    }
  }
}

/** Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block. */
/** @param {string} modulus @param {bigint} exponent @param {string} msg @param {string} signature @returns {boolean} */
function acr_tls_crypto__rsaPkcs1Sha256VerifyImpl(modulus, exponent, msg, signature) {
  const em = acr_tls_crypto__rsaRecover(modulus, exponent, signature);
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
                  al_truthy(acr_tls_crypto__rsaPkcsPaddingOk(em, 2n, psEnd))
                    ? (
                      (al_at(em, psEnd) === 0n)
                        ? acr_tls_crypto__bytesCtEq(al_sub(em, sep, al_len(em)), tail_2)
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
}

/** Check every PKCS1 v1.5 padding byte is 0xff. */
// local
/** @param {string} em @param {bigint} i @param {bigint} end @returns {boolean} */
function acr_tls_crypto__rsaPkcsPaddingOk(em, i, end) {
  return (
    (i >= end)
      ? true
      : ((al_at(em, i) === 255n) ? acr_tls_crypto__rsaPkcsPaddingOk(em, al_wrap((i + 1n)), end) : null)
  );
}

/** DER encode length. */
// local
/** @param {bigint} n @returns {string} */
function acr_tls_crypto__derLength(n) {
  if ((n < 128n)) {
    return bytesByte(n);
  } else if ((n < 256n)) {
    return (bytesByte(129n) + bytesByte(n));
  } else {
    return (bytesByte(130n) + acr_tls_crypto__bytesU16Be(n));
  }
}

/** DER wrap content with tag. */
/** @param {bigint} tag @param {string} content @returns {string} */
function acr_tls_crypto__derWrap(tag, content) {
  return (bytesByte(tag) + acr_tls_crypto__derLength(al_len(content)) + content);
}

/** DER SEQUENCE. */
/** @param {string} content @returns {string} */
function acr_tls_crypto__derSeq(content) {
  return acr_tls_crypto__derWrap(48n, content);
}

/** DER BIT STRING with 0 unused bits. */
/** @param {string} content @returns {string} */
function acr_tls_crypto__derBitstring(content) {
  return acr_tls_crypto__derWrap(3n, (bytesByte(0n) + content));
}

/** Ed25519 OID: 1.3.101.112. */
/** @returns {string} */
function acr_tls_crypto__ed25519Oid() {
  return (bytesByte(6n) + bytesByte(3n) + bytesByte(43n) + bytesByte(101n) + bytesByte(112n));
}

