// [Alien pure view (ts) | 78 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Builtin table partition for the word builtins, consulted by xa-builtin-info-b, -fx and -st after their own
 * entries: `(arity direct-rt-label closure-rt-label)`, or nil for any other name.
 */
export function xaWordBuiltinInfo(name: unknown): unknown {
  if (al_equal(name, "bytes-u16-at")) {
    return [2n, "rt_b_bytes_u16_at", "rt_clo_bytes_u16_at"];
  } else if (al_equal(name, "bytes-u56-at")) {
    return [2n, "rt_b_bytes_u56_at", "rt_clo_bytes_u56_at"];
  } else if (al_equal(name, "bytes-u16be-at")) {
    return [2n, "rt_b_bytes_u16be_at", "rt_clo_bytes_u16be_at"];
  } else if (al_equal(name, "bytes-u32be-at")) {
    return [2n, "rt_b_bytes_u32be_at", "rt_clo_bytes_u32be_at"];
  } else if (al_equal(name, "fxmulhi")) {
    return [2n, "rt_b_fxmulhi", "rt_clo_fxmulhi"];
  } else if (al_equal(name, "strbuf-push-u16!")) {
    return [2n, "rt_b_strbuf_push_u16", "rt_clo_strbuf_push_u16"];
  } else if (al_equal(name, "strbuf-push-u32!")) {
    return [2n, "rt_b_strbuf_push_u32", "rt_clo_strbuf_push_u32"];
  } else if (al_equal(name, "strbuf-push-u56!")) {
    return [2n, "rt_b_strbuf_push_u56", "rt_clo_strbuf_push_u56"];
  } else if (al_equal(name, "strbuf-push-u64!")) {
    return [2n, "rt_b_strbuf_push_u64", "rt_clo_strbuf_push_u64"];
  } else if (al_equal(name, "bytes-f64-at")) {
    return [2n, "rt_b_bytes_f64_at", "rt_clo_bytes_f64_at"];
  } else if (al_equal(name, "bytes-f32-at")) {
    return [2n, "rt_b_bytes_f32_at", "rt_clo_bytes_f32_at"];
  } else if (al_equal(name, "bytes-f64be-at")) {
    return [2n, "rt_b_bytes_f64be_at", "rt_clo_bytes_f64be_at"];
  } else if (al_equal(name, "f64-vec-make")) {
    return [2n, "rt_b_f64_vec_make", "rt_clo_f64_vec_make"];
  } else if (al_equal(name, "vec-make")) {
    return [2n, "rt_b_vec_make", "rt_clo_vec_make"];
  } else if (al_equal(name, "bytes-ascii-upcase")) {
    return [1n, "rt_b_bytes_ascii_upcase", "rt_clo_bytes_ascii_upcase"];
  } else if (al_equal(name, "bytes-ascii-downcase")) {
    return [1n, "rt_b_bytes_ascii_downcase", "rt_clo_bytes_ascii_downcase"];
  } else if (al_equal(name, "bytes-xxh32")) {
    return [4n, "rt_b_bytes_xxh32", "rt_clo_bytes_xxh32"];
  } else if (al_equal(name, "bytes-xxh64")) {
    return [4n, "rt_b_bytes_xxh64", "rt_clo_bytes_xxh64"];
  } else if (al_equal(name, "bytes-xxh64-low")) {
    return [4n, "rt_b_bytes_xxh64_low", "rt_clo_bytes_xxh64_low"];
  } else if (al_equal(name, "strbuf-push-f64!")) {
    return [2n, "rt_b_strbuf_push_f64", "rt_clo_strbuf_push_f64"];
  } else if (al_equal(name, "strbuf-push-f32!")) {
    return [2n, "rt_b_strbuf_push_f32", "rt_clo_strbuf_push_f32"];
  } else if (al_equal(name, "bytes-aes128-ecb-block")) {
    return [2n, "rt_b_bytes_aes128_ecb_block", "rt_clo_bytes_aes128_ecb_block"];
  } else if (al_equal(name, "bytes-aes128-gcm-seal")) {
    return [4n, "rt_b_bytes_aes128_gcm_seal", "rt_clo_bytes_aes128_gcm_seal"];
  } else if (al_equal(name, "bytes-aes128-gcm-open")) {
    return [4n, "rt_b_bytes_aes128_gcm_open", "rt_clo_bytes_aes128_gcm_open"];
  } else if (al_equal(name, "bytes-aes256-gcm-seal")) {
    return [4n, "rt_b_bytes_aes256_gcm_seal", "rt_clo_bytes_aes256_gcm_seal"];
  } else if (al_equal(name, "bytes-aes256-gcm-open")) {
    return [4n, "rt_b_bytes_aes256_gcm_open", "rt_clo_bytes_aes256_gcm_open"];
  } else if (al_equal(name, "bytes-aes128-gcm-seal-iv")) {
    return [4n, "rt_b_bytes_aes128_gcm_seal_iv", "rt_clo_bytes_aes128_gcm_seal_iv"];
  } else if (al_equal(name, "bytes-aes128-gcm-open-iv")) {
    return [4n, "rt_b_bytes_aes128_gcm_open_iv", "rt_clo_bytes_aes128_gcm_open_iv"];
  } else if (al_equal(name, "bytes-aes256-gcm-seal-iv")) {
    return [4n, "rt_b_bytes_aes256_gcm_seal_iv", "rt_clo_bytes_aes256_gcm_seal_iv"];
  } else if (al_equal(name, "bytes-aes256-gcm-open-iv")) {
    return [4n, "rt_b_bytes_aes256_gcm_open_iv", "rt_clo_bytes_aes256_gcm_open_iv"];
  } else if (al_equal(name, "bytes-chacha20-poly1305-seal")) {
    return [4n, "rt_b_bytes_chacha20_poly1305_seal", "rt_clo_bytes_chacha20_poly1305_seal"];
  } else if (al_equal(name, "bytes-chacha20-poly1305-open")) {
    return [4n, "rt_b_bytes_chacha20_poly1305_open", "rt_clo_bytes_chacha20_poly1305_open"];
  } else if (al_equal(name, "bytes-aes256-gcm-siv-seal")) {
    return [4n, "rt_b_bytes_aes256_gcm_siv_seal", "rt_clo_bytes_aes256_gcm_siv_seal"];
  } else if (al_equal(name, "bytes-aes256-gcm-siv-open")) {
    return [4n, "rt_b_bytes_aes256_gcm_siv_open", "rt_clo_bytes_aes256_gcm_siv_open"];
  } else if (al_equal(name, "secret-slot-from-bytes")) {
    return [1n, "rt_b_secret_slot_from_bytes", "rt_clo_secret_slot_from_bytes"];
  } else if (al_equal(name, "secret-slot-random")) {
    return [1n, "rt_b_secret_slot_random", "rt_clo_secret_slot_random"];
  } else if (al_equal(name, "secret-slot-len")) {
    return [1n, "rt_b_secret_slot_len", "rt_clo_secret_slot_len"];
  } else if (al_equal(name, "secret-slot-live-p")) {
    return [1n, "rt_b_secret_slot_live_p", "rt_clo_secret_slot_live_p"];
  } else if (al_equal(name, "secret-slot-slice")) {
    return [3n, "rt_b_secret_slot_slice", "rt_clo_secret_slot_slice"];
  } else if (al_equal(name, "secret-slot-concat")) {
    return [2n, "rt_b_secret_slot_concat", "rt_clo_secret_slot_concat"];
  } else if (al_equal(name, "secret-slot-wipe!")) {
    return [1n, "rt_b_secret_slot_wipe", "rt_clo_secret_slot_wipe"];
  } else if (al_equal(name, "secret-slot-aead-seal")) {
    return [5n, "rt_b_secret_slot_aead_seal", "rt_clo_secret_slot_aead_seal"];
  } else if (al_equal(name, "secret-slot-aead-open")) {
    return [5n, "rt_b_secret_slot_aead_open", "rt_clo_secret_slot_aead_open"];
  } else if (al_equal(name, "secret-slot-aead-seal-into")) {
    return [7n, "rt_b_secret_slot_aead_seal_into", "rt_clo_secret_slot_aead_seal_into"];
  } else if (al_equal(name, "secret-slot-aead-open-into")) {
    return [7n, "rt_b_secret_slot_aead_open_into", "rt_clo_secret_slot_aead_open_into"];
  } else if (al_equal(name, "secret-slot-hmac-into")) {
    return [3n, "rt_b_secret_slot_hmac_into", "rt_clo_secret_slot_hmac_into"];
  } else if (al_equal(name, "secret-slot-hkdf-expand")) {
    return [4n, "rt_b_secret_slot_hkdf_expand", "rt_clo_secret_slot_hkdf_expand"];
  } else if (al_equal(name, "secret-slot-hkdf-iv12")) {
    return [3n, "rt_b_secret_slot_hkdf_iv12", "rt_clo_secret_slot_hkdf_iv12"];
  } else if (al_equal(name, "secret-slot-aes128-ecb")) {
    return [2n, "rt_b_secret_slot_aes128_ecb", "rt_clo_secret_slot_aes128_ecb"];
  } else if (al_equal(name, "secret-slot-ct-eq")) {
    return [2n, "rt_b_secret_slot_ct_eq", "rt_clo_secret_slot_ct_eq"];
  } else if (al_equal(name, "bytes-keccak-f1600")) {
    return [1n, "rt_b_bytes_keccak_f1600", "rt_clo_bytes_keccak_f1600"];
  } else if (al_equal(name, "bytes-sha512")) {
    return [1n, "rt_b_bytes_sha512", "rt_clo_bytes_sha512"];
  } else if (al_equal(name, "bytes-sha384")) {
    return [1n, "rt_b_bytes_sha384", "rt_clo_bytes_sha384"];
  } else if (al_equal(name, "bytes-sha1")) {
    return [1n, "rt_b_bytes_sha1", "rt_clo_bytes_sha1"];
  } else if (al_equal(name, "bytes-hmac-sha1")) {
    return [2n, "rt_b_bytes_hmac_sha1", "rt_clo_bytes_hmac_sha1"];
  } else if (al_equal(name, "bytes-hmac-sha256-init")) {
    return [1n, "rt_b_bytes_hmac_sha256_init", "rt_clo_bytes_hmac_sha256_init"];
  } else if (al_equal(name, "bytes-hmac-sha256-mac")) {
    return [2n, "rt_b_bytes_hmac_sha256_mac", "rt_clo_bytes_hmac_sha256_mac"];
  } else if (al_equal(name, "bytes-blake2b")) {
    return [3n, "rt_b_bytes_blake2b", "rt_clo_bytes_blake2b"];
  } else if (al_equal(name, "bytes-blake2b-param")) {
    return [5n, "rt_b_bytes_blake2b_param", "rt_clo_bytes_blake2b_param"];
  } else if (al_equal(name, "bytes-modexp-ct")) {
    return [3n, "rt_b_bytes_modexp_ct", "rt_clo_bytes_modexp_ct"];
  } else if (al_equal(name, "bytes-keccak-absorb")) {
    return [3n, "rt_b_bytes_keccak_absorb", "rt_clo_bytes_keccak_absorb"];
  } else if (al_equal(name, "bytes-keccak-sponge")) {
    return [4n, "rt_b_bytes_keccak_sponge", "rt_clo_bytes_keccak_sponge"];
  } else if (al_equal(name, "bytes-keccak-f1600-4x")) {
    return [1n, "rt_b_bytes_keccak_f1600_4x", "rt_clo_bytes_keccak_f1600_4x"];
  } else if (al_equal(name, "bytes-keccak-xof4x")) {
    return [4n, "rt_b_bytes_keccak_xof4x", "rt_clo_bytes_keccak_xof4x"];
  } else if (al_equal(name, "f64->bits")) {
    return [1n, "rt_b_f64_to_bits", "rt_clo_f64_to_bits"];
  } else if (al_equal(name, "bits->f64")) {
    return [1n, "rt_b_bits_to_f64", "rt_clo_bits_to_f64"];
  } else if (al_equal(name, "f16-bits->f32")) {
    return [1n, "rt_b_f16_bits_to_f32", "rt_clo_f16_bits_to_f32"];
  } else if (al_equal(name, "f32->f16-bits")) {
    return [1n, "rt_b_f32_to_f16_bits", "rt_clo_f32_to_f16_bits"];
  } else if (al_equal(name, "i64-popcnt")) {
    return [1n, "rt_b_i64_popcnt", "rt_clo_i64_popcnt"];
  } else if (al_equal(name, "i64-ctz")) {
    return [1n, "rt_b_i64_ctz", "rt_clo_i64_ctz"];
  } else if (al_equal(name, "i64-clz")) {
    return [1n, "rt_b_i64_clz", "rt_clo_i64_clz"];
  } else if (al_equal(name, "crc32-ieee-str")) {
    return [4n, "rt_b_crc32_ieee_str", "rt_clo_crc32_ieee_str"];
  } else if (al_equal(name, "crc32-ieee-u8-vec")) {
    return [4n, "rt_b_crc32_ieee_u8_vec", "rt_clo_crc32_ieee_u8_vec"];
  } else if (al_equal(name, "adler32-update")) {
    return [4n, "rt_b_adler32_update", "rt_clo_adler32_update"];
  } else if (al_equal(name, "adler32-combine")) {
    return [3n, "rt_b_adler32_combine", "rt_clo_adler32_combine"];
  } else {
    return null;
  }
}

/** The strbuf integer appends: two arguments, builder first, returning the builder (an affine update for FBIP). */
export function xaWordPushP(hn: unknown): unknown {
  return xaStrIn(hn, "strbuf-push-u16!", "strbuf-push-u32!", "strbuf-push-u56!", "strbuf-push-u64!");
}

/**
 * The strbuf float appends, shaped like the integer ones: the 8 IEEE-754 bytes of a number as f64, or the 4 of its
 * single rounding.
 */
export function xaWordPushfP(hn: unknown): unknown {
  return xaStrIn(hn, "strbuf-push-f64!", "strbuf-push-f32!");
}

/**
 * Pure two-argument word builtins (the existing `bytes-u32-at` included) that never allocate and always return a
 * fixnum (static type `i64`).
 */
export function xaWordPure2P(hn: unknown): unknown {
  return xaStrIn(
    hn,
    "bytes-u16-at",
    "bytes-u32-at",
    "bytes-u56-at",
    "bytes-u16be-at",
    "bytes-u32be-at",
    "fxmulhi",
    "u8-vec-u16-at",
    "u8-vec-u32-at",
    "u8-vec-u56-at"
  );
}

/** The float string loads: little-endian f64, little-endian f32 widened to f64 and big-endian f64. */
export function xaWordF64loadP(hn: unknown): unknown {
  return xaStrIn(hn, "bytes-f64-at", "bytes-f32-at", "bytes-f64be-at");
}

/** The ASCII case maps, each returning its argument itself when no byte changes. */
export function xaWordCaseP(hn: unknown): unknown {
  return xaStrIn(hn, "bytes-ascii-upcase", "bytes-ascii-downcase");
}

/** The range hashes `(s start end seed)`: XXH32, the exact XXH64 and the low 32 bits of the XXH64. */
export function xaWordXxhP(hn: unknown): unknown {
  return xaStrIn(hn, "bytes-xxh32", "bytes-xxh64", "bytes-xxh64-low");
}

/** The 4-argument AEAD seal/open builtins `(key nonce aad data)`. */
export function xaWordAead4P(hn: unknown): unknown {
  return xaStrIn(
    hn,
    "bytes-aes128-gcm-seal",
    "bytes-aes128-gcm-open",
    "bytes-aes256-gcm-seal",
    "bytes-aes256-gcm-open",
    "bytes-aes128-gcm-seal-iv",
    "bytes-aes128-gcm-open-iv",
    "bytes-aes256-gcm-seal-iv",
    "bytes-aes256-gcm-open-iv",
    "bytes-chacha20-poly1305-seal",
    "bytes-chacha20-poly1305-open",
    "bytes-aes256-gcm-siv-seal",
    "bytes-aes256-gcm-siv-open"
  );
}

/**
 * The Keccak builtins `(bytes-keccak-f1600 st)`, `(bytes-keccak-absorb msg rate ds)`,
 * `(bytes-keccak-sponge msg rate ds outlen)` and the 4-way `(bytes-keccak-f1600-4x st4)` and
 * `(bytes-keccak-xof4x msgs rate ds outlen)`, keyed by their exact arity.
 */
export function xaWordKeccakP(hn: unknown, argc: unknown): unknown {
  if (al_equal(hn, "bytes-keccak-f1600")) {
    return al_equal(argc, 1n);
  } else if (al_equal(hn, "bytes-keccak-absorb")) {
    return al_equal(argc, 3n);
  } else if (al_equal(hn, "bytes-keccak-sponge")) {
    return al_equal(argc, 4n);
  } else if (al_equal(hn, "bytes-keccak-f1600-4x")) {
    return al_equal(argc, 1n);
  } else if (al_equal(hn, "bytes-keccak-xof4x")) {
    return al_equal(argc, 4n);
  } else {
    return null;
  }
}

/** The one-argument SHA-2 builtins `(bytes-sha512 s)` and `(bytes-sha384 s)`. */
export function xaWordSha512P(hn: unknown): unknown {
  return xaStrIn(hn, "bytes-sha512", "bytes-sha384");
}

/** The RFC 7693 BLAKE2b builtins `(bytes-blake2b data out-len key)` and `(bytes-blake2b-param data out-len key salt personal)`. */
export function xaWordBlake2bP(hn: unknown, argc: unknown): unknown {
  if (al_equal(hn, "bytes-blake2b")) {
    return al_equal(argc, 3n);
  } else if (al_equal(hn, "bytes-blake2b-param")) {
    return al_equal(argc, 5n);
  } else {
    return null;
  }
}

/** The FIPS 180-4 SHA-1 and RFC 2104 HMAC-SHA1 builtins `(bytes-sha1 data)` and `(bytes-hmac-sha1 key msg)`. */
export function xaWordSha1P(hn: unknown, argc: unknown): unknown {
  if (al_equal(hn, "bytes-sha1")) {
    return al_equal(argc, 1n);
  } else if (al_equal(hn, "bytes-hmac-sha1")) {
    return al_equal(argc, 2n);
  } else {
    return null;
  }
}

/** The keyed HMAC-SHA256 midstate builtins `(bytes-hmac-sha256-init key)` and `(bytes-hmac-sha256-mac state64 msg)`. */
export function xaWordHmacKeyedP(hn: unknown, argc: unknown): unknown {
  if (al_equal(hn, "bytes-hmac-sha256-init")) {
    return al_equal(argc, 1n);
  } else if (al_equal(hn, "bytes-hmac-sha256-mac")) {
    return al_equal(argc, 2n);
  } else {
    return null;
  }
}

/** The constant-time Montgomery modular exponentiation builtin `(bytes-modexp-ct base exp mod)`. */
export function xaWordModexpP(hn: unknown, argc: unknown): unknown {
  return (al_equal(hn, "bytes-modexp-ct") && al_equal(argc, 3n));
}

/**
 * Static return type of a wave-2 or wave-3 builtin call (0 when unknown): f64 for the float loads, an f64-vec for
 * f64-vec-make, a vec for vec-make, a string for the ASCII case maps and AEAD seals/ECB, a fixnum for XXH32 and the
 * XXH64 low word, an int for XXH64, and for the IEEE-754 bit casts an int (`f64->bits`, a BigInt from 2^60 up) or an
 * f64 (`bits->f64`).
 */
export function xaWordRetType(hn: unknown, argc: unknown): unknown {
  if ((al_equal(argc, 2n) && al_truthy(xaWordF64loadP(hn)))) {
    return "f64";
  } else if ((al_equal(argc, 2n) && al_equal(hn, "f64-vec-make"))) {
    return "f64-vec";
  } else if ((al_equal(argc, 2n) && al_equal(hn, "vec-make"))) {
    return "vec";
  } else if ((al_equal(argc, 2n) && al_equal(hn, "bytes-aes128-ecb-block"))) {
    return "str";
  } else if ((al_equal(argc, 1n) && al_truthy(xaWordCaseP(hn)))) {
    return "str";
  } else if ((al_equal(argc, 4n) && al_truthy(xaWordXxhP(hn)))) {
    if (al_equal(hn, "bytes-xxh64")) {
      return "int";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 4n) &&
    al_truthy(xaStrIn(
      hn,
      "bytes-aes128-gcm-seal",
      "bytes-aes256-gcm-seal",
      "bytes-aes128-gcm-seal-iv",
      "bytes-aes256-gcm-seal-iv",
      "bytes-chacha20-poly1305-seal",
      "bytes-aes256-gcm-siv-seal"
    )))) {
    return "str";
  } else if ((al_equal(argc, 1n) &&
    al_truthy(xaStrIn(hn, "secret-slot-from-bytes", "secret-slot-random", "secret-slot-len")))) {
    return 1n;
  } else if ((al_equal(argc, 2n) && al_equal(hn, "secret-slot-concat"))) {
    return 1n;
  } else if ((al_equal(argc, 3n) && al_equal(hn, "secret-slot-slice"))) {
    return 1n;
  } else if ((al_equal(argc, 5n) && al_equal(hn, "secret-slot-aead-seal"))) {
    return "str";
  } else if ((al_equal(argc, 7n) && al_equal(hn, "secret-slot-aead-seal-into"))) {
    return "u8-vec";
  } else if ((al_equal(argc, 7n) && al_equal(hn, "secret-slot-aead-open-into"))) {
    return "opt:u8-vec";
  } else if ((al_equal(argc, 7n) && al_equal(hn, "i32-vec-argon2-fill-block"))) {
    return "i32-vec";
  } else if ((al_equal(argc, 3n) && al_equal(hn, "secret-slot-hmac-into"))) {
    return 1n;
  } else if ((al_equal(argc, 4n) && al_equal(hn, "secret-slot-hkdf-expand"))) {
    return 1n;
  } else if ((al_equal(argc, 3n) && al_equal(hn, "secret-slot-hkdf-iv12"))) {
    return "str";
  } else if ((al_equal(argc, 2n) && al_equal(hn, "secret-slot-aes128-ecb"))) {
    return "str";
  } else if ((al_equal(argc, 1n) && al_equal(hn, "f64->bits"))) {
    return "int";
  } else if ((al_equal(argc, 1n) && al_truthy(xaStrIn(hn, "bits->f64", "f16-bits->f32")))) {
    return "f64";
  } else if ((al_equal(argc, 1n) && al_equal(hn, "f32->f16-bits"))) {
    return 1n;
  } else if ((al_equal(argc, 3n) && al_truthy(xaStrIn(hn, "f64-fma", "f32-fma")))) {
    return "f64";
  } else if (al_truthy(xaWordKeccakP(hn, argc))) {
    return "str";
  } else if ((al_equal(argc, 1n) && al_truthy(xaWordSha512P(hn)))) {
    return "str";
  } else if (al_truthy(xaWordBlake2bP(hn, argc))) {
    return "str";
  } else if (al_truthy(xaWordSha1P(hn, argc))) {
    return "str";
  } else if (al_truthy(xaWordHmacKeyedP(hn, argc))) {
    return "str";
  } else if (al_truthy(xaWordModexpP(hn, argc))) {
    return "str";
  } else if ((al_equal(argc, 4n) && al_truthy(xaStrIn(hn, "i64-vec-ntt", "i64-vec-pqmul", "i64-vec-ecc")))) {
    return "i64-vec";
  } else if (((al_equal(argc, 4n) &&
      al_truthy(xaStrIn(hn, "crc32-ieee-str", "crc32-ieee-u8-vec", "adler32-update"))) ||
    (al_equal(argc, 3n) && al_equal(hn, "adler32-combine")))) {
    return 1n;
  } else {
    return 0n;
  }
}

/**
 * Static argument type of a wave-2 or wave-3 builtin call (0 = any): the loads take a string and an integer
 * offset, f64-vec-make an integer count and any number, vec-make an integer count and any fill, the ASCII case maps
 * and AEAD builtins take strings, the range hashes a string, two fixnum bounds and an exact integer seed, and
 * `bits->f64` an exact integer (`f64->bits` is typed with the other unary f64 builtins in xa_comp_types.aln).
 */
export function xaWordArgType(hn: unknown, argc: unknown, idx: unknown): unknown {
  if ((al_equal(argc, 2n) && al_truthy(xaWordF64loadP(hn)))) {
    if (al_equal(idx, 0n)) {
      return "str";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 2n) && al_truthy(xaStrIn(hn, "f64-vec-make", "vec-make")))) {
    if (al_equal(idx, 0n)) {
      return 1n;
    } else {
      return 0n;
    }
  } else if ((al_equal(argc, 2n) && al_equal(hn, "bytes-aes128-ecb-block"))) {
    return "str";
  } else if ((al_equal(argc, 1n) && al_truthy(xaWordCaseP(hn)))) {
    return "str";
  } else if ((al_equal(argc, 4n) && al_truthy(xaWordXxhP(hn)))) {
    if (al_equal(idx, 0n)) {
      return "str";
    } else if (al_equal(idx, 3n)) {
      return "int";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 4n) && al_truthy(xaWordAead4P(hn)))) {
    return "str";
  } else if ((al_equal(argc, 1n) && al_equal(hn, "secret-slot-from-bytes"))) {
    return "str";
  } else if ((al_equal(argc, 1n) &&
    al_truthy(xaStrIn(hn, "secret-slot-random", "secret-slot-len", "secret-slot-live-p", "secret-slot-wipe!")))) {
    return 1n;
  } else if ((al_equal(argc, 2n) && al_equal(hn, "secret-slot-concat"))) {
    return 1n;
  } else if ((al_equal(argc, 3n) && al_equal(hn, "secret-slot-slice"))) {
    return 1n;
  } else if ((al_equal(argc, 5n) && al_truthy(xaStrIn(hn, "secret-slot-aead-seal", "secret-slot-aead-open")))) {
    if ((idx < 2n)) {
      return 1n;
    } else {
      return "str";
    }
  } else if ((al_equal(argc, 7n) &&
    al_truthy(xaStrIn(hn, "secret-slot-aead-seal-into", "secret-slot-aead-open-into")))) {
    if ((al_equal(idx, 0n) || al_equal(idx, 5n))) {
      return "u8-vec";
    } else if ((al_equal(idx, 3n) || al_equal(idx, 4n))) {
      return "str";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 7n) && al_equal(hn, "i32-vec-argon2-fill-block"))) {
    if (al_equal(idx, 0n)) {
      return "i32-vec";
    } else if ((al_equal(idx, 2n) || al_equal(idx, 4n))) {
      return 0n;
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 3n) && al_truthy(xaStrIn(hn, "secret-slot-hmac-into", "secret-slot-hkdf-iv12")))) {
    if ((idx < 2n)) {
      return 1n;
    } else {
      return "str";
    }
  } else if ((al_equal(argc, 4n) && al_equal(hn, "secret-slot-hkdf-expand"))) {
    if (al_equal(idx, 2n)) {
      return "str";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 2n) && al_equal(hn, "secret-slot-aes128-ecb"))) {
    if (al_equal(idx, 0n)) {
      return 1n;
    } else {
      return "str";
    }
  } else if ((al_equal(argc, 2n) && al_equal(hn, "secret-slot-ct-eq"))) {
    return 1n;
  } else if ((al_equal(argc, 1n) && al_truthy(xaStrIn(hn, "bits->f64", "f16-bits->f32")))) {
    return "int";
  } else if (al_truthy(xaWordKeccakP(hn, argc))) {
    if (al_equal(idx, 0n)) {
      return "str";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 1n) && al_truthy(xaWordSha512P(hn)))) {
    return "str";
  } else if (al_truthy(xaWordBlake2bP(hn, argc))) {
    if (al_equal(idx, 1n)) {
      return 1n;
    } else {
      return "str";
    }
  } else if (al_truthy(xaWordSha1P(hn, argc))) {
    return "str";
  } else if (al_truthy(xaWordHmacKeyedP(hn, argc))) {
    return "str";
  } else if (al_truthy(xaWordModexpP(hn, argc))) {
    return "str";
  } else if ((al_equal(argc, 4n) && al_equal(hn, "i64-vec-ntt"))) {
    if (al_equal(idx, 0n)) {
      return "i64-vec";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 4n) && al_equal(hn, "i64-vec-pqmul"))) {
    if ((idx < 3n)) {
      return "i64-vec";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 4n) && al_equal(hn, "i64-vec-ecc"))) {
    if (al_equal(idx, 0n)) {
      return "i64-vec";
    } else if (al_equal(idx, 1n)) {
      return "str";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 4n) && al_equal(hn, "crc32-ieee-str"))) {
    if (al_equal(idx, 1n)) {
      return "str";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 4n) && al_equal(hn, "crc32-ieee-u8-vec"))) {
    if (al_equal(idx, 1n)) {
      return "u8-vec";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 4n) && al_equal(hn, "adler32-update"))) {
    if (al_equal(idx, 1n)) {
      return 0n;
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 3n) && al_equal(hn, "adler32-combine"))) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Runtime labels of the float string loads: each returns a boxed f64 that the inline lowering keeps unboxed. */
export function xaWordRtF64P(rtn: unknown): unknown {
  return xaStrIn(rtn, "rt_b_bytes_f64_at", "rt_b_bytes_f32_at", "rt_b_bytes_f64be_at");
}

/** Runtime labels of the 64-bit bit-manipulation builtins (`i64-popcnt`, `i64-ctz`, `i64-clz`). */
export function xaWordRtBitopP(rtn: unknown): unknown {
  return xaStrIn(rtn, "rt_b_i64_popcnt", "rt_b_i64_ctz", "rt_b_i64_clz");
}

/** AIR-L opcode for a 64-bit bit-manipulation runtime label, or nil. */
export function xaWordBitopLop(rtn: unknown): unknown {
  if (al_equal(rtn, "rt_b_i64_popcnt")) {
    return "l.popcnt";
  } else if (al_equal(rtn, "rt_b_i64_ctz")) {
    return "l.ctz";
  } else if (al_equal(rtn, "rt_b_i64_clz")) {
    return "l.clz";
  } else {
    return null;
  }
}

/** Runtime labels of the IEEE-754 bit casts: `rt_b_f64_to_bits` (an exact integer) and `rt_b_bits_to_f64` (an f64). */
export function xaWordRtBitsP(rtn: unknown): unknown {
  return xaStrIn(rtn, "rt_b_f64_to_bits", "rt_b_bits_to_f64");
}

/**
 * Proven result kind of a wave-2 or wave-3 runtime label for the AIR-H facts and the H-to-L kind map, or nil
 * (XXH32 and the XXH64 low word always return a fixnum or raise; `rt_b_bits_to_f64` an f64 or raises; a builder
 * routine returns a builder or raises).
 */
export function xaWordRtKind(rtn: unknown): unknown {
  if ((al_truthy(xaWordRtF64P(rtn)) || al_equal(rtn, "rt_b_bits_to_f64"))) {
    return "f64";
  } else if (al_equal(rtn, "rt_b_f64_vec_make")) {
    return "f64-vec";
  } else if ((al_equal(rtn, "rt_b_vec_make") || al_equal(rtn, "rt_b_list_to_vec"))) {
    return "vec";
  } else if (al_truthy(xaStrIn(
    rtn,
    "rt_b_bytes_ascii_upcase",
    "rt_b_bytes_ascii_downcase",
    "rt_b_bytes_aes128_ecb_block",
    "rt_b_bytes_aes128_gcm_seal",
    "rt_b_bytes_aes256_gcm_seal",
    "rt_b_bytes_aes128_gcm_seal_iv",
    "rt_b_bytes_aes256_gcm_seal_iv",
    "rt_b_bytes_chacha20_poly1305_seal",
    "rt_b_bytes_aes256_gcm_siv_seal",
    "rt_b_secret_slot_aead_seal",
    "rt_b_secret_slot_aes128_ecb",
    "rt_b_secret_slot_hkdf_iv12",
    "rt_b_strbuf_to_str",
    "rt_fbip_strbuf_to_str",
    "rt_b_bytes_keccak_f1600",
    "rt_b_bytes_keccak_absorb",
    "rt_b_bytes_keccak_sponge",
    "rt_b_bytes_sha512",
    "rt_b_bytes_sha384",
    "rt_b_bytes_sha1",
    "rt_b_bytes_hmac_sha1",
    "rt_b_bytes_hmac_sha256_init",
    "rt_b_bytes_hmac_sha256_mac",
    "rt_b_bytes_blake2b",
    "rt_b_bytes_blake2b_param",
    "rt_b_bytes_modexp_ct",
    "rt_b_bytes_keccak_f1600_4x",
    "rt_b_bytes_keccak_xof4x"
  ))) {
    return "string";
  } else if ((al_truthy(xaWordRtBitopP(rtn)) ||
    al_truthy(xaStrIn(
      rtn,
      "rt_b_bytes_xxh32",
      "rt_b_bytes_xxh64_low",
      "rt_b_crc32_ieee_str",
      "rt_b_crc32_ieee_u8_vec",
      "rt_b_adler32_update",
      "rt_b_adler32_combine",
      "rt_b_secret_slot_from_bytes",
      "rt_b_secret_slot_random",
      "rt_b_secret_slot_len",
      "rt_b_secret_slot_slice",
      "rt_b_secret_slot_concat",
      "rt_b_secret_slot_hmac_into",
      "rt_b_secret_slot_hkdf_expand"
    )))) {
    return "fix";
  } else if (al_truthy(xaStrIn(
    rtn,
    "rt_b_u8_vec_set_u16",
    "rt_fbip_u8_vec_set_u16",
    "rt_b_u8_vec_set_u32",
    "rt_fbip_u8_vec_set_u32",
    "rt_b_u8_vec_set_u56",
    "rt_fbip_u8_vec_set_u56",
    "rt_b_u8_vec_copy",
    "rt_fbip_u8_vec_copy",
    "rt_b_u8_vec_fill",
    "rt_fbip_u8_vec_fill",
    "rt_b_secret_slot_aead_seal_into",
    "rt_fbip_secret_slot_aead_seal_into",
    "rt_b_u8_vec_byte_op",
    "rt_fbip_u8_vec_byte_op",
    "rt_b_u8_vec_lut256",
    "rt_fbip_u8_vec_lut256",
    "rt_b_u8_vec_swizzle4",
    "rt_fbip_u8_vec_swizzle4",
    "rt_b_u8_vec_deinterleave",
    "rt_fbip_u8_vec_deinterleave",
    "rt_b_u8_vec_interleave",
    "rt_fbip_u8_vec_interleave",
    "rt_b_u8_vec_macc_u8",
    "rt_fbip_u8_vec_macc_u8",
    "rt_b_u8_vec_resample_v16",
    "rt_fbip_u8_vec_resample_v16"
  ))) {
    return "u8-vec";
  } else if (al_truthy(xaStrIn(
    rtn,
    "rt_b_u8_vec_resample_h",
    "rt_fbip_u8_vec_resample_h",
    "rt_b_i32_vec_argon2_fill_block",
    "rt_fbip_i32_vec_argon2_fill_block"
  ))) {
    return "i32-vec";
  } else if (al_truthy(xaWordStrbufRtP(rtn))) {
    return "strbuf";
  } else {
    return null;
  }
}

/**
 * Runtime labels whose every normal return is a string builder: `strbuf-new` and the shared and affine appends and
 * clears, each of which validates its builder (or allocates a fresh one) before returning it and raises otherwise.
 */
export function xaWordStrbufRtP(rtn: unknown): unknown {
  return (
    stringp(rtn)
      ? al_or(
        stringEqAt(rtn, 0n, "rt_b_strbuf_push_"),
        () => al_or(
          stringEqAt(rtn, 0n, "rt_fbip_strbuf_push_"),
          () => xaStrIn(rtn, "rt_b_strbuf_new", "rt_b_strbuf_clear", "rt_fbip_strbuf_clear")
        )
      )
      : null
  );
}

/**
 * AIR-H proven `kind` fact of a heap result that xa-air-opt-h-rt-proven-fact does not list itself (vec-make's
 * fresh boxed vector, a string builder, or a u8-vec word/copy/fill update), else nil.
 */
export function xaWordRtKindFact(rtn: unknown): unknown {
  const k = xaWordRtKind(rtn);
  if ((al_equal(k, "vec") || al_equal(k, "strbuf") || al_equal(k, "u8-vec") || al_equal(k, "i32-vec"))) {
    return ["kind", k];
  } else {
    return null;
  }
}

/** Runtime labels of the pure word builtins: they return a fixnum, never allocate and never reach a safepoint. */
export function xaWordRtFixP(rtn: unknown): unknown {
  return xaStrIn(
    rtn,
    "rt_b_bytes_u16_at",
    "rt_b_bytes_u32_at",
    "rt_b_bytes_u56_at",
    "rt_b_bytes_u16be_at",
    "rt_b_bytes_u32be_at",
    "rt_b_fxmulhi",
    "rt_b_u8_vec_u16_at",
    "rt_b_u8_vec_u32_at",
    "rt_b_u8_vec_u56_at"
  );
}

/**
 * Runtime labels whose result is always a fixnum (the AIR-H `fix` fact): the pure word builtins, plus the wave-3
 * labels of proven kind `fix` (XXH32 and the XXH64 low word, which raise rather than return anything else).
 */
export function xaWordRtFixresP(rtn: unknown): unknown {
  return al_or(xaWordRtFixP(rtn), () => al_equal(xaWordRtKind(rtn), "fix"));
}

/**
 * Runtime calls the word lowering emits that never allocate or reach a safepoint: the pure word builtins, the
 * 64-bit bitops, the in-place writability probe of the inline appends, and the hand-assembled AEAD hardware leaves.
 */
export function xaWordRtNogcP(rtn: unknown): unknown {
  return al_or(
    xaWordRtFixP(rtn),
    () => al_or(
      xaWordRtBitopP(rtn),
      () => (
        al_equal(rtn, "rt_b_i64_bit_raw")
          ? true
          : xaStrIn(
            rtn,
            "rt_w1d_strbuf_writable",
            "rt_aead_hw_probe",
            "rt_aead_aes128_ecb_hw",
            "rt_aead_aes128_gcm_hw",
            "rt_aead_aes256_gcm_hw",
            "rt_aead_chacha20_avx2",
            "rt_aead_chacha20_avx512",
            "rt_aead_aes256_gcm_siv_hw",
            "rt_argon2_fill_block_avx512",
            "rt_argon2_fill_block_avx2",
            "rt_media_hw_probe",
            "rt_crc32_ieee_hw",
            "rt_adler32_hw",
            "rt_r4_byte_op_hw",
            "rt_r4_swizzle4_hw",
            "rt_r4_deinterleave_hw",
            "rt_r4_interleave_hw",
            "rt_r4_macc_u8_hw",
            "rt_r4_resample_h_hw",
            "rt_r4_resample_v16_hw",
            "rt_b_crc32_ieee_str",
            "rt_b_crc32_ieee_u8_vec",
            "rt_b_adler32_update",
            "rt_b_adler32_combine",
            "rt_ext_bytes_len",
            "rt_ext_bytes_u8_at",
            "rt_ext_bytes_u16_at",
            "rt_ext_bytes_u32_at",
            "rt_ext_bytes_eq",
            "rt_ext_bytes_eq_str_at",
            "rt_ext_bytes_cmp_str_range",
            "rt_ext_bytes_crc32c"
          )
      )
    )
  );
}

/**
 * Runtime labels of the word builtins, their integer and float appends, the float loads, f64-vec-make, vec-make and
 * AES-ECB, all of fixed arity two (backend ABI descriptors).
 */
export function xaWordRtArity2P(rtn: unknown): unknown {
  return al_or(
    xaWordRtFixP(rtn),
    () => (
      (xaWordPushRtWidth(rtn) > 0n)
        ? true
        : (
          (xaWordPushfRtWidth(rtn) > 0n)
            ? true
            : al_or(
              xaWordRtF64P(rtn),
              () => al_or(
                xaStrIn(
                  rtn,
                  "rt_b_f64_vec_make",
                  "rt_b_vec_make",
                  "rt_b_bytes_aes128_ecb_block",
                  "rt_b_bytes_hmac_sha1",
                  "rt_b_bytes_hmac_sha256_mac",
                  "rt_b_secret_slot_aes128_ecb",
                  "rt_b_secret_slot_ct_eq",
                  "rt_b_secret_slot_concat",
                  "rt_ext_bytes_u8_at",
                  "rt_ext_bytes_u16_at",
                  "rt_ext_bytes_u32_at",
                  "rt_ext_bytes_i64_at",
                  "rt_ext_bytes_u64_at",
                  "rt_ext_bytes_eq"
                ),
                () => (
                  al_equal(rtn, "rt_keccak4x_hw") ||
                  (al_equal(rtn, "rt_keccak1x_hw") || al_equal(rtn, "rt_keccak1x_avx512"))
                )
              )
            )
        )
    )
  );
}

/**
 * Runtime labels taking exactly one argument for the backend ABI descriptors: the ASCII case maps, the IEEE-754 bit
 * casts, the 64-bit bitops, the inline FBIP ownership probes (AArch64 calls them; x86-64 expands `rt_w1d_in_nursery`
 * and `rt_w1d_vec_writable` inline), the AEAD hardware leaf entrypoints, the SHA-2 builtins and the SHA-512 HW probe.
 */
export function xaWordRtArity1P(rtn: unknown): unknown {
  return al_or(
    xaWordRtBitsP(rtn),
    () => al_or(
      xaWordRtBitopP(rtn),
      () => (
        al_equal(rtn, "rt_b_i64_bit_raw")
          ? true
          : xaStrIn(
            rtn,
            "rt_b_bytes_ascii_upcase",
            "rt_b_bytes_ascii_downcase",
            "rt_b_list_to_vec",
            "rt_w1d_strbuf_writable",
            "rt_w1d_vec_writable",
            "rt_w1d_in_nursery",
            "rt_aead_hw_probe",
            "rt_aead_aes128_ecb_hw",
            "rt_aead_aes128_gcm_hw",
            "rt_aead_aes256_gcm_hw",
            "rt_aead_chacha20_avx2",
            "rt_aead_chacha20_avx512",
            "rt_aead_aes256_gcm_siv_hw",
            "rt_b_bytes_keccak_f1600",
            "rt_b_bytes_sha512",
            "rt_b_bytes_sha384",
            "rt_b_bytes_sha1",
            "rt_b_bytes_hmac_sha256_init",
            "rt_sha512_hw_probe",
            "rt_b_bytes_keccak_f1600_4x",
            "rt_pqc_hw_probe",
            "rt_media_hw_probe",
            "rt_ext_bytes_from_str",
            "rt_ext_bytes_len",
            "rt_ffi_ext_bytes_wrap",
            "rt_b_secret_slot_from_bytes",
            "rt_b_secret_slot_random",
            "rt_b_secret_slot_len",
            "rt_b_secret_slot_live_p",
            "rt_b_secret_slot_wipe"
          )
      )
    )
  );
}

/**
 * The `i64-vec-ntt`, `i64-vec-pqmul` and `i64-vec-ecc` runtime labels: the copying `rt_b_` forms and the in-place `rt_fbip_`
 * forms, each returning an i64-vec or raising.
 */
export function xaWordNttRtP(rtn: unknown): unknown {
  return xaStrIn(
    rtn,
    "rt_b_i64_vec_ntt",
    "rt_fbip_i64_vec_ntt",
    "rt_b_i64_vec_pqmul",
    "rt_fbip_i64_vec_pqmul",
    "rt_b_i64_vec_ecc",
    "rt_fbip_i64_vec_ecc"
  );
}

/**
 * Runtime labels taking exactly three arguments for the backend ABI descriptors: Keccak absorb, BLAKE2b, modexp,
 * SecretSlot HMAC/IV12, Adler-32 combine, the IEEE CRC-32 HW leaf, and u8-vec LE word stores.
 */
export function xaWordRtArity3P(rtn: unknown): unknown {
  return xaStrIn(
    rtn,
    "rt_b_bytes_keccak_absorb",
    "rt_b_bytes_blake2b",
    "rt_b_bytes_modexp_ct",
    "rt_b_adler32_combine",
    "rt_crc32_ieee_hw",
    "rt_b_secret_slot_hmac_into",
    "rt_b_secret_slot_hkdf_iv12",
    "rt_b_secret_slot_slice",
    "rt_b_u8_vec_set_u16",
    "rt_fbip_u8_vec_set_u16",
    "rt_b_u8_vec_set_u32",
    "rt_fbip_u8_vec_set_u32",
    "rt_b_u8_vec_set_u56",
    "rt_fbip_u8_vec_set_u56",
    "rt_ext_bytes_slice",
    "rt_ext_bytes_to_str",
    "rt_ext_bytes_eq_str_at"
  );
}

/**
 * Runtime labels taking exactly five arguments for the backend ABI descriptors: parameterized BLAKE2b, SecretSlot AEAD,
 * u8-vec-copy, and R4 5-arg hardware leaves.
 */
export function xaWordRtArity5P(rtn: unknown): unknown {
  return xaStrIn(
    rtn,
    "rt_b_bytes_blake2b_param",
    "rt_b_secret_slot_aead_seal",
    "rt_b_secret_slot_aead_open",
    "rt_b_u8_vec_copy",
    "rt_fbip_u8_vec_copy",
    "rt_b_u8_vec_eq_range",
    "rt_keccak1x_absorb_avx512",
    "rt_r4_swizzle4_hw",
    "rt_r4_macc_u8_hw"
  );
}

/** Runtime labels taking exactly six arguments for the backend ABI descriptors: R4 6-arg builtins and HW leaves. */
export function xaWordRtArity6P(rtn: unknown): unknown {
  return xaStrIn(
    rtn,
    "rt_b_u8_vec_lut256",
    "rt_fbip_u8_vec_lut256",
    "rt_b_u8_vec_swizzle4",
    "rt_fbip_u8_vec_swizzle4",
    "rt_r4_byte_op_hw",
    "rt_r4_deinterleave_hw",
    "rt_r4_interleave_hw",
    "rt_r4_resample_h_hw",
    "rt_r4_resample_v16_hw"
  );
}

/** Runtime labels taking exactly seven arguments for the backend ABI descriptors: R4 deinterleave/interleave. */
export function xaWordRtArity7P(rtn: unknown): unknown {
  return xaStrIn(
    rtn,
    "rt_b_u8_vec_deinterleave",
    "rt_fbip_u8_vec_deinterleave",
    "rt_b_u8_vec_interleave",
    "rt_fbip_u8_vec_interleave",
    "rt_b_i32_vec_argon2_fill_block",
    "rt_fbip_i32_vec_argon2_fill_block"
  );
}

/** Runtime labels taking exactly eight arguments for the backend ABI descriptors: R4 8-arg builtins. */
export function xaWordRtArity8P(rtn: unknown): unknown {
  return xaStrIn(
    rtn,
    "rt_b_u8_vec_byte_op",
    "rt_fbip_u8_vec_byte_op",
    "rt_b_u8_vec_macc_u8",
    "rt_fbip_u8_vec_macc_u8",
    "rt_b_u8_vec_resample_h",
    "rt_fbip_u8_vec_resample_h",
    "rt_b_u8_vec_resample_v16",
    "rt_fbip_u8_vec_resample_v16"
  );
}

/**
 * Runtime labels taking exactly four arguments for the backend ABI descriptors: the range hashes, AEAD seal/open, the
 * Keccak sponge, the NTT, the SHA-512 hardware compressor, IEEE CRC-32 / Adler-32 checksums, and u8-vec-fill.
 */
export function xaWordRtArity4P(rtn: unknown): unknown {
  return xaStrIn(
    rtn,
    "rt_b_bytes_xxh32",
    "rt_b_bytes_xxh64",
    "rt_b_bytes_xxh64_low",
    "rt_b_bytes_aes128_gcm_seal",
    "rt_b_bytes_aes128_gcm_open",
    "rt_b_bytes_aes256_gcm_seal",
    "rt_b_bytes_aes256_gcm_open",
    "rt_b_bytes_aes128_gcm_seal_iv",
    "rt_b_bytes_aes128_gcm_open_iv",
    "rt_b_bytes_aes256_gcm_seal_iv",
    "rt_b_bytes_aes256_gcm_open_iv",
    "rt_b_bytes_chacha20_poly1305_seal",
    "rt_b_bytes_chacha20_poly1305_open",
    "rt_b_bytes_aes256_gcm_siv_seal",
    "rt_b_bytes_aes256_gcm_siv_open",
    "rt_ext_bytes_crc32c",
    "rt_ext_bytes_cmp_str_range",
    "rt_b_secret_slot_hkdf_expand",
    "rt_b_bytes_keccak_sponge",
    "rt_b_i64_vec_ntt",
    "rt_fbip_i64_vec_ntt",
    "rt_sha512_blocks_hw",
    "rt_sha512_blocks_avx512",
    "rt_argon2_fill_block_avx512",
    "rt_argon2_fill_block_avx2",
    "rt_b_bytes_keccak_xof4x",
    "rt_ntt_avx2",
    "rt_b_i64_vec_pqmul",
    "rt_fbip_i64_vec_pqmul",
    "rt_b_i64_vec_ecc",
    "rt_fbip_i64_vec_ecc",
    "rt_b_crc32_ieee_str",
    "rt_b_crc32_ieee_u8_vec",
    "rt_b_adler32_update",
    "rt_adler32_hw",
    "rt_b_u8_vec_fill",
    "rt_fbip_u8_vec_fill"
  );
}

/** True when both backend kits give runtime label `rtn` the fixed arity `n`. */
export function xaWordAbiArityOkP(rtn: unknown, n: unknown): unknown {
  return (al_bool((xaBeX64RtFixedArity1(rtn) === n)) && al_bool((xaBeA64RtFixedArity1(rtn) === n)));
}

/**
 * Backend ABI regression check run by xa-be-x64-selftest: both kits give the range hashes arity 4, the float
 * appends arity 2 and the IEEE-754 bit casts arity 1; raises on any mismatch.
 */
export function xaWordAbiSelftest(): unknown {
  if ((al_truthy(xaWordAbiArityOkP("rt_b_bytes_xxh32", 4n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_bytes_xxh64", 4n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_bytes_xxh64_low", 4n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_strbuf_push_f64", 2n)) &&
    al_truthy(xaWordAbiArityOkP("rt_fbip_strbuf_push_f32", 2n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_f64_to_bits", 1n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_bits_to_f64", 1n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_i64_popcnt", 1n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_i64_ctz", 1n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_i64_clz", 1n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_i64_bit_raw", 1n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_bytes_blake2b", 3n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_bytes_blake2b_param", 5n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_bytes_sha1", 1n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_bytes_hmac_sha1", 2n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_bytes_hmac_sha256_init", 1n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_bytes_hmac_sha256_mac", 2n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_bytes_modexp_ct", 3n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_crc32_ieee_str", 4n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_crc32_ieee_u8_vec", 4n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_adler32_update", 4n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_adler32_combine", 3n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_u8_vec_u16_at", 2n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_u8_vec_u32_at", 2n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_u8_vec_u56_at", 2n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_u8_vec_set_u16", 3n)) &&
    al_truthy(xaWordAbiArityOkP("rt_fbip_u8_vec_set_u16", 3n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_u8_vec_set_u32", 3n)) &&
    al_truthy(xaWordAbiArityOkP("rt_fbip_u8_vec_set_u32", 3n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_u8_vec_set_u56", 3n)) &&
    al_truthy(xaWordAbiArityOkP("rt_fbip_u8_vec_set_u56", 3n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_u8_vec_copy", 5n)) &&
    al_truthy(xaWordAbiArityOkP("rt_fbip_u8_vec_copy", 5n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_u8_vec_fill", 4n)) &&
    al_truthy(xaWordAbiArityOkP("rt_fbip_u8_vec_fill", 4n)) &&
    al_truthy(xaWordAbiArityOkP("rt_b_u8_vec_eq_range", 5n)))) {
    return true;
  } else {
    throw new Error("x64 selftest: word builtin runtime arity regression (range hashes 4, float appends 2, bit casts 1)");
  }
}

/** Byte width of an append routine (`rt_b_` or `rt_fbip_strbuf_push_uN`), or 0 for any other label. */
export function xaWordPushRtWidth(rtn: unknown): unknown {
  if (al_truthy(xaStrIn(rtn, "rt_b_strbuf_push_u16", "rt_fbip_strbuf_push_u16"))) {
    return 2n;
  } else if (al_truthy(xaStrIn(rtn, "rt_b_strbuf_push_u32", "rt_fbip_strbuf_push_u32"))) {
    return 4n;
  } else if (al_truthy(xaStrIn(rtn, "rt_b_strbuf_push_u56", "rt_fbip_strbuf_push_u56"))) {
    return 7n;
  } else if (al_truthy(xaStrIn(rtn, "rt_b_strbuf_push_u64", "rt_fbip_strbuf_push_u64"))) {
    return 8n;
  } else {
    return 0n;
  }
}

/** Byte width of a float append routine (`rt_b_` or `rt_fbip_strbuf_push_f64` / `_f32`), or 0 for any other label. */
export function xaWordPushfRtWidth(rtn: unknown): unknown {
  if (al_truthy(xaStrIn(rtn, "rt_b_strbuf_push_f64", "rt_fbip_strbuf_push_f64"))) {
    return 8n;
  } else if (al_truthy(xaStrIn(rtn, "rt_b_strbuf_push_f32", "rt_fbip_strbuf_push_f32"))) {
    return 4n;
  } else {
    return 0n;
  }
}

/** Byte width of an inline u8-vec little-endian word load (`rt_b_u8_vec_u{16,32,56}_at`), or 0. */
export function xaWordU8loadWidth(rtn: unknown): unknown {
  if (al_equal(rtn, "rt_b_u8_vec_u16_at")) {
    return 2n;
  } else if (al_equal(rtn, "rt_b_u8_vec_u32_at")) {
    return 4n;
  } else if (al_equal(rtn, "rt_b_u8_vec_u56_at")) {
    return 7n;
  } else {
    return 0n;
  }
}

/** Byte width of an affine inline u8-vec little-endian word store (`rt_fbip_u8_vec_set_u{16,32,56}`), or 0. */
export function xaWordU8setWidth(rtn: unknown): unknown {
  if (al_equal(rtn, "rt_fbip_u8_vec_set_u16")) {
    return 2n;
  } else if (al_equal(rtn, "rt_fbip_u8_vec_set_u32")) {
    return 4n;
  } else if (al_equal(rtn, "rt_fbip_u8_vec_set_u56")) {
    return 7n;
  } else {
    return 0n;
  }
}

/**
 * Load kind of a string word read routine for xa-air-h2l-emit-str-word, or nil for any other label. The 64-bit
 * loads (`i64s` signed, `u64` unsigned) return a BigInt for a word outside the fixnum range.
 */
export function xaWordLoadRtKind(rtn: unknown): unknown {
  if (al_equal(rtn, "rt_b_bytes_u32_at")) {
    return "i32";
  } else if (al_equal(rtn, "rt_b_bytes_u16_at")) {
    return "i16";
  } else if (al_equal(rtn, "rt_b_bytes_u56_at")) {
    return "u56";
  } else if (al_equal(rtn, "rt_b_bytes_u16be_at")) {
    return "be16";
  } else if (al_equal(rtn, "rt_b_bytes_u32be_at")) {
    return "be32";
  } else if (al_equal(rtn, "rt_b_bytes_i64_at")) {
    return "i64s";
  } else if (al_equal(rtn, "rt_b_bytes_u64_at")) {
    return "u64";
  } else {
    return null;
  }
}

/**
 * Selects the word builtin `call.rt` sites lowered inline by xa-air-h2l-word-emit: a word load on a proven string,
 * a u8-vec LE word load, an affine integer or float append (`rt_fbip_strbuf_push_uN`, `_f64`, `_f32`) and `fxmulhi`,
 * each with two tagged `val` arguments.
 */
export function xaAirH2lWordP(cname: unknown, args: unknown, origArgs: unknown, ak1: unknown, kmap: unknown, valtbl: unknown, dst: unknown): unknown {
  return (
    (xaListLen(args) === 3n)
      ? (
        al_equal(xaAirVOpType(nth(1n, args), valtbl), "val")
          ? (
            al_equal(xaAirVOpType(nth(2n, args), valtbl), "val")
              ? ((!(xaWordLoadRtKind(cname) === null)) ? xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "string") : ((xaWordU8loadWidth(cname) > 0n) ? (al_bool((!(dst === null))) && al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))) : (al_equal(cname, "rt_b_fxmulhi") ? al_bool((!(dst === null))) : ((xaWordPushRtWidth(cname) > 0n) ? (
                al_truthy(stringEqAt(cname, 0n, "rt_fbip_"))
                  ? (al_bool((!(dst === null))) && al_eq(xaAirVOpTag(nth(1n, args)), sym("var")))
                  : null
              ) : ((xaWordPushfRtWidth(cname) > 0n) ? xaAirH2lWordPushfP(cname, args, valtbl, dst) : null)))))
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Selects the affine float appends lowered inline (`rt_fbip_strbuf_push_f64` / `_f32` on a named builder, with two
 * tagged arguments and a destination). The H-to-L box-elision scan applies the same test, since such a site reads
 * its value from `f64-unbox-map` when the producer's box was elided.
 */
export function xaAirH2lWordPushfP(cname: unknown, args: unknown, valtbl: unknown, dst: unknown): unknown {
  return (
    al_truthy(stringEqAt(cname, 0n, "rt_fbip_"))
      ? (
        al_bool((xaWordPushfRtWidth(cname) > 0n)) &&
        (
          al_bool((xaListLen(args) === 3n)) &&
          (
            al_bool((!(dst === null))) &&
            (
              al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
              (
                al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
                al_equal(xaAirVOpType(nth(2n, args), valtbl), "val")
              )
            )
          )
        )
      )
      : null
  );
}

/** Lowers a call accepted by xa-air-h2l-word-p. A constant or proven-fixnum operand drops its tag check. */
export function xaAirH2lWordEmit(cname: unknown, args: unknown, origArgs: unknown, ak1: unknown, ak2: unknown, kmap: unknown, valtbl: unknown, blocks: unknown, dst: unknown, st: unknown): unknown {
  const a1 = nth(1n, args);
  const a2 = nth(2n, args);
  const c2 = xaAirH2lConstFixnum(a2, valtbl, blocks);
  const kf2 = (
    al_equal(ak2, "fix")
      ? true
      : al_or(xaAirH2lOpIsKindP(a2, kmap, "fix"), () => xaAirH2lOpKnownFixP(a2, valtbl, blocks))
  );
  const lk = xaWordLoadRtKind(cname);
  const u8w = xaWordU8loadWidth(cname);
  if ((!(lk === null))) {
    const ck = xaAirH2lConstNonnegIdx(a2, null, c2, 268435450n);
    return xaAirH2lEmitStrWord(a1, a2, null, true, kf2, ck, lk, cname, dst, st);
  } else if ((u8w > 0n)) {
    const ck = xaAirH2lConstNonnegIdx(a2, null, c2, 268435450n);
    const kv = xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "u8-vec");
    return xaAirH2lWordEmitU8load(a1, a2, kv, kf2, ck, u8w, cname, dst, st);
  } else if (al_equal(cname, "rt_b_fxmulhi")) {
    const c1 = xaAirH2lConstFixnum(a1, valtbl, blocks);
    return xaAirH2lWordEmitMulhi(a1, a2, ((!(c1 === null)) ? true : xaAirH2lArgFixP(1n, ak1, origArgs, args, kmap, valtbl, blocks)), ((!(c2 === null)) ? true : kf2), c1, c2, dst, st);
  } else if ((xaWordPushfRtWidth(cname) > 0n)) {
    return xaAirH2lWordEmitPush(args, xaWordPushfRtWidth(cname), xaAirH2lArgKindP(2n, ak2, origArgs, args, kmap, "f64"), true, xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "strbuf"), dst, st);
  } else {
    return xaAirH2lWordEmitPush(args, xaWordPushRtWidth(cname), kf2, null, xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "strbuf"), dst, st);
  }
}

/**
 * `fxmulhi`: the signed high word of the tagged product is floor(a * b / 2^58); doubling it and clearing the low
 * three bits gives the tagged floor(a * b / 2^60), wrapping only for a = b = -2^60. The final `and -8` (not the
 * equal `(H & -4) << 1`) lets alien-ir-verify prove a tagged fixnum live across safepoints. Non-fixnums trap.
 */
export function xaAirH2lWordEmitMulhi(aOp: unknown, bOp: unknown, aFix: unknown, bFix: unknown, aConst: unknown, bConst: unknown, dst: unknown, st: unknown): unknown {
  const gr = xaAirH2lGuardFx2(aOp, bOp, aFix, bFix, aConst, bConst, st);
  const hr = xaAirH2lEmitFresh("i64", "l.mulh", [nth(0n, gr), nth(1n, gr)], nth(2n, gr));
  const sr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(hr)], [sym("imm-i"), 1n]], tail(hr));
  const mr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(sr)], [sym("imm-i"), -8n]], tail(sr));
  return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(mr)]], [["tag0", true]], tail(mr));
}

/** Continue in a fresh block when the `b1` comparison `cmp` holds, else branch to `fail`. */
export function xaAirH2lWordGuard(cmp: unknown, args: unknown, fail: unknown, src: unknown, st: unknown): unknown {
  const test = xaAirH2lEmitFresh("b1", cmp, args, st);
  const next = xaAirH2lFreshBlk(tail(test));
  const __th_1 = tail(next);
  const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(test), head(next), null, fail, null, src), __th_1);
  return xaAirH2lOpenBlk(head(next), null, null, __th_2);
}

/**
 * In-place ownership guard of the inline FBIP fast paths for a tagged heap object `v-op` (a string builder; the
 * packed-vector setters emit the same probe): `rt_w1d_vec_writable` on its base address, the nursery or current
 * arena, or old space outside arenas and the sandbox, exactly the test the runtime FBIP routines and
 * `rt_w1d_strbuf_writable` apply, so large builders stay inline (x86-64 expands the probe without a call). Returns
 * the state in the block where `v-op` may be updated in place; a frozen, arena-foreign or sandboxed object
 * branches to `fail`.
 */
export function xaAirH2lWordOwnerGuard(vOp: unknown, fail: unknown, src: unknown, st: unknown): unknown {
  const vw = xaAirH2lEmitFresh("i64", "l.val.bits", [vOp], st);
  const obj = xaAirH2lEmitFresh("i64", "l.sub", [[sym("var"), head(vw)], [sym("imm-i"), 5n]], tail(vw));
  const own = xaAirH2lEmitFresh(
    "i64",
    "call.rt",
    [[sym("imm-sym"), "rt_w1d_vec_writable"], [sym("var"), head(obj)]],
    tail(obj)
  );
  return xaAirH2lWordGuard("l.ne", [[sym("var"), head(own)], [sym("imm-i"), 0n]], fail, src, tail(own));
}

/**
 * Store the low `k` bytes of raw word `raw` at the builder's length `n`: one exact-width store for 2, 4 or 8 bytes,
 * one 8-byte store for 7 (the guard reserved 8 bytes; the extra byte lies past the new length and is never read).
 */
export function xaAirH2lWordPushStore(sbOp: unknown, nOp: unknown, rawOp: unknown, k: unknown, st: unknown): unknown {
  const sty = ((k === 2n) ? "i16" : ((k === 4n) ? "i32" : "i64"));
  const vr = (
    al_equal(sty, "i64")
      ? cons(rawOp, st)
      : (() => {
        const tr = xaAirH2lEmitFresh(sty, "l.trunc", [[sym("imm-type"), sty], rawOp], st);
        return cons([sym("var"), head(tr)], tail(tr));
      })()
  );
  return xaAirH2lEmitFacts(
    null,
    "l.storex",
    [[sym("imm-type"), sty], sbOp, nOp, [sym("imm-i"), 1n], [sym("imm-i"), 19n], head(vr)],
    null,
    null,
    tail(vr)
  );
}

/**
 * Inline an affine strbuf integer or float append into a writable builder with room for the store
 * (xa-air-h2l-word-owner-guard: the nursery or current arena, or old space outside arenas, so large builders stay
 * inline): length and capacity loads, the store and a length bump. Sandbox mode 2, a non-builder, a frozen or short
 * builder and a value outside the inline case (a non-fixnum for the integer appends, BigInts included; anything but
 * an f64 for the float appends, integers included) branch to the cold `rt_fbip_strbuf_push_*` routine, which owns
 * those cases. `kf` proves the value a fixnum (integer) or an f64 (`float`), and `ksb` the builder (its tag and
 * subtag guards are skipped). The value check comes first, so the sandbox check heads the checks the writable-flag
 * pass (xa-air-opt-pwf-fn) elides.
 */
export function xaAirH2lWordEmitPush(args: unknown, k: unknown, kf: unknown, float_2: unknown, ksb: unknown, dst: unknown, st: unknown): unknown {
  const sbOp = nth(1n, args);
  const xOp = nth(2n, args);
  const uv = (al_truthy(float_2) ? xaAirH2lLookupUnboxedF64(xOp, st) : null);
  const src = xaAirH2lStSrc(st);
  const slow = xaAirH2lFreshBlk(st);
  const fail = head(slow);
  const join = xaAirH2lFreshBlk(tail(slow));
  const xr = xaAirH2lWordPushVal(xOp, float_2, kf, fail, src, tail(join));
  const sbm = xaAirH2lEmitFresh(
    "i64",
    "l.tc.load",
    [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
    tail(xr)
  );
  const s0 = xaAirH2lWordGuard("l.ne", [[sym("var"), head(sbm)], [sym("imm-i"), 2n]], fail, src, tail(sbm));
  const s1 = (al_truthy(ksb) ? s0 : xaAirH2lEmitSubtagGuard(sbOp, 208n, fail, src, s0));
  const s3 = xaAirH2lWordOwnerGuard(sbOp, fail, src, s1);
  const nr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sbOp, [sym("imm-i"), 3n]], s3);
  const capr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sbOp, [sym("imm-i"), 11n]], tail(nr));
  const endr = xaAirH2lEmitFresh(
    "i64",
    "l.add",
    [[sym("var"), head(nr)], [sym("imm-i"), ((k === 7n) ? 8n : k)]],
    tail(capr)
  );
  const s4 = xaAirH2lWordGuard("l.ule", [[sym("var"), head(endr)], [sym("var"), head(capr)]], fail, src, tail(endr));
  const rw = xaAirH2lWordPushRaw(xOp, (al_truthy(float_2) ? k : 0n), head(xr), s4);
  const s5 = xaAirH2lWordPushStore(sbOp, [sym("var"), head(nr)], head(rw), k, tail(rw));
  const n1 = xaAirH2lEmitFresh("i64", "l.add", [[sym("var"), head(nr)], [sym("imm-i"), k]], s5);
  const s6 = xaAirH2lEmitFacts(
    null,
    "l.store",
    [[sym("imm-type"), "i64"], sbOp, [sym("imm-i"), 3n], [sym("var"), head(n1)]],
    null,
    null,
    tail(n1)
  );
  const s7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(join), [xaAirVOpArg1(sbOp)], src), s6);
  const s8 = xaAirH2lOpenBlk(fail, null, ["cold"], s7);
  const ret = xaAirH2lWordPushCold(args, uv, s8);
  const s9 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(join), [head(ret)], src), tail(ret));
  return xaAirH2lOpenBlk(head(join), [[dst, "val", null]], null, s9);
}

/**
 * Value check of an inline append, as `(f64-var . state)`: the fixnum tag guard of an integer append (skipped when
 * `kf` proves it; no f64), or the unboxed f64 of a float append (the elided box's value, a proven f64's payload or a
 * checked f64 box; anything else, an integer included, branches to `fail`).
 */
export function xaAirH2lWordPushVal(xOp: unknown, float_2: unknown, kf: unknown, fail: unknown, src: unknown, st: unknown): unknown {
  if (al_truthy(float_2)) {
    return xaAirH2lUnboxF64Chk(xOp, kf, fail, src, st);
  } else if (al_truthy(kf)) {
    return cons(null, st);
  } else {
    return cons(null, xaAirH2lEmitFixGuard(xOp, fail, src, st));
  }
}

/**
 * Raw little-endian word an inline append stores, as `(operand . state)`: the untagged fixnum `x-op` (`fk` 0), the
 * bits of the f64 `fv` (`fk` 8), or the zero-extended bits of its single rounding (`fk` 4, like f32-vec-set).
 */
export function xaAirH2lWordPushRaw(xOp: unknown, fk: unknown, fv: unknown, st: unknown): unknown {
  if ((fk === 8n)) {
    const b = xaAirH2lEmitFresh("i64", "l.bitcast", [[sym("imm-type"), "i64"], [sym("var"), fv]], st);
    return cons([sym("var"), head(b)], tail(b));
  } else if ((fk === 4n)) {
    const c = xaAirH2lEmitFresh("f32", "l.cvt.f32.f64", [[sym("var"), fv]], st);
    const b = xaAirH2lEmitFresh("i32", "l.bitcast", [[sym("imm-type"), "i32"], [sym("var"), head(c)]], tail(c));
    const z = xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(b)]], tail(b));
    return cons([sym("var"), head(z)], tail(z));
  } else {
    const xw = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], st);
    const raw = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(xw)], [sym("imm-i"), 3n]], tail(xw));
    return cons([sym("var"), head(raw)], tail(raw));
  }
}

/**
 * Cold call of an inline append: the original runtime call, re-boxing an elided f64 operand from its unboxed value
 * `uv` (nil when the operand is an ordinary tagged value).
 */
export function xaAirH2lWordPushCold(args: unknown, uv: unknown, st: unknown): unknown {
  if ((uv === null)) {
    return xaAirH2lEmitFresh("val", "call.rt", args, st);
  } else {
    const bx = xaAirH2lBoxF64To(uv, null, null, null, st);
    return xaAirH2lEmitFresh(
      "val",
      "call.rt",
      [nth(0n, args), nth(1n, args), [sym("var"), head(bx)]],
      tail(bx)
    );
  }
}

/** Bytes spanned by a string word load kind (see xa-air-h2l-emit-str-word). */
export function xaAirH2lWordSpan(ty: unknown): unknown {
  if (al_equal(ty, "i8")) {
    return 1n;
  } else if (al_truthy(xaStrIn(ty, "i16", "be16"))) {
    return 2n;
  } else if (al_equal(ty, "u56")) {
    return 7n;
  } else if (al_truthy(xaStrIn(ty, "i64s", "u64"))) {
    return 8n;
  } else {
    return 4n;
  }
}

/**
 * `(memory-type . payload-displacement)` of a string word load kind. The payload starts at +14 from the tagged
 * pointer; `be16` reads the 32-bit word ending at offset + 2 and `u56` the 64-bit word ending at offset + 7, so
 * neither touches a byte past the string (both stay inside the length word at offset 0).
 */
export function xaAirH2lWordMem(ty: unknown): unknown {
  if (al_equal(ty, "u56")) {
    return cons("i64", 13n);
  } else if (al_equal(ty, "be16")) {
    return cons("i32", 12n);
  } else if (al_equal(ty, "be32")) {
    return cons("i32", 14n);
  } else if (al_truthy(xaStrIn(ty, "i64s", "u64"))) {
    return cons("i64", 14n);
  } else {
    return cons(ty, 14n);
  }
}

/**
 * Turn the loaded `mty` word `wv` into the zero-extended unsigned value of load kind `ty` (the 64-bit kinds keep
 * the whole word): `(var . state)`.
 */
export function xaAirH2lWordValue(ty: unknown, mty: unknown, wv: unknown, st: unknown): unknown {
  if (al_truthy(xaStrIn(ty, "i64s", "u64"))) {
    return cons(wv, st);
  } else if (al_equal(ty, "u56")) {
    return xaAirH2lEmitFresh("i64", "l.shr", [[sym("var"), wv], [sym("imm-i"), 8n]], st);
  } else if (al_truthy(xaStrIn(ty, "be16", "be32"))) {
    const sw = xaAirH2lEmitFresh(mty, "l.bswap", [[sym("var"), wv]], st);
    const zr = xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(sw)]], tail(sw));
    if (al_equal(ty, "be32")) {
      return zr;
    } else {
      return xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(zr)], [sym("imm-i"), 65535n]], tail(zr));
    }
  } else {
    return xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), wv]], st);
  }
}

/**
 * Emit the string tag and fixnum index checks of a word load (each skipped when proven) and return the state
 * positioned in the block where both passed; a failed check branches to `sblk`.
 */
export function xaAirH2lWordStrGuards(sOp: unknown, idxOp: unknown, knownStr: unknown, idxKnown: unknown, sblk: unknown, src: unknown, st1: unknown): unknown {
  if ((al_truthy(knownStr) && al_truthy(idxKnown))) {
    return st1;
  } else if (al_truthy(knownStr)) {
    const brl = xaAirH2lFreshBlk(st1);
    const lblk = head(brl);
    const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], tail(brl));
    const itr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7n]], tail(wir));
    const ifr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0n]], tail(itr));
    const s0 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ifr), lblk, null, sblk, null, src), tail(ifr));
    return xaAirH2lOpenBlk(lblk, null, null, s0);
  } else {
    const brl = xaAirH2lFreshBlk(st1);
    const lblk = head(brl);
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [sOp], tail(brl));
    const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
    const i2r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 2n]], tail(tgr));
    const s0 = (
      al_truthy(idxKnown)
        ? xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i2r), lblk, null, sblk, null, src), tail(i2r))
        : (() => {
          const brix = xaAirH2lFreshBlk(tail(i2r));
          const ixblk = head(brix);
          const s0a = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i2r), ixblk, null, sblk, null, src), tail(brix));
          const s0b = xaAirH2lOpenBlk(ixblk, null, null, s0a);
          const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], s0b);
          const itr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7n]], tail(wir));
          const ifr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0n]], tail(itr));
          return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ifr), lblk, null, sblk, null, src), tail(ifr));
        })()
    );
    return xaAirH2lOpenBlk(lblk, null, null, s0);
  }
}

/**
 * The 64-bit loads keep only fixnum-range words inline, `raw` being the loaded word and `sh` its tagged shift:
 * `i64s` when shifting the tag back out restores the signed word, `u64` when the top four bits are clear. Any other
 * word branches to `sblk`, whose runtime call boxes the exact BigInt. Every narrower kind fits and passes `st` on.
 */
export function xaAirH2lWordFixCheck(ty: unknown, raw: unknown, sh: unknown, sblk: unknown, src: unknown, st: unknown): unknown {
  if (al_equal(ty, "i64s")) {
    const back = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), sh], [sym("imm-i"), 3n]], st);
    return xaAirH2lWordGuard("l.eq", [[sym("var"), head(back)], [sym("var"), raw]], sblk, src, tail(back));
  } else if (al_equal(ty, "u64")) {
    const top = xaAirH2lEmitFresh("i64", "l.shr", [[sym("var"), raw], [sym("imm-i"), 60n]], st);
    return xaAirH2lWordGuard("l.eq", [[sym("var"), head(top)], [sym("imm-i"), 0n]], sblk, src, tail(top));
  } else {
    return st;
  }
}

/**
 * Checked inline string read (`ty` "i8" for `byte`/`char-code-at`, else a word load) into a fixnum `dst`: a bad index
 * reaches the shared `bounds` trap and a failed guard re-runs `rtn`, so the hot path keeps no call and no join (a
 * 64-bit word outside the fixnum range joins from a cold `rtn` call that returns the exact BigInt).
 */
export function xaAirH2lEmitStrWord(sOp: unknown, idxOp: unknown, isI64Idx: unknown, knownStr: unknown, knownFixIdx: unknown, constK: unknown, ty: unknown, rtn: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const hasConstK = al_bool((!(constK === null)));
  const span = xaAirH2lWordSpan(ty);
  const mem = xaAirH2lWordMem(ty);
  const idxKnown = (al_truthy(isI64Idx) ? isI64Idx : (al_truthy(knownFixIdx) ? knownFixIdx : hasConstK));
  const brg = xaAirH2lFreshBlk(st);
  const brt = xaAirH2lEnsureTypeTrapBlk("bounds", src, tail(brg));
  const st4 = xaAirH2lWordStrGuards(sOp, idxOp, knownStr, idxKnown, head(brg), src, tail(brt));
  const uir = xaAirH2lWordRawIdx(idxOp, isI64Idx, constK, st4);
  const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sOp, [sym("imm-i"), 6n]], tail(uir));
  const cr = xaAirH2lWordBoundsTr(head(uir), head(lr), span, (al_bool((span === 1n)) && al_bool((!al_truthy(hasConstK)))), head(brt), src, tail(lr));
  const st5 = (() => {
    const __th_1 = tail(tail(cr));
    const __th_2 = xaAirH2lFinishLocalTrapBlk("bounds", head(brt), src, __th_1);
    return xaAirH2lWordGuardTrap((al_truthy(knownStr) ? idxKnown : null), head(brg), sOp, idxOp, isI64Idx, rtn, src, __th_2);
  })();
  const st6 = xaAirH2lOpenBlk(head(cr), ((nth(1n, cr) === null) ? null : [[nth(1n, cr), "i64", null]]), null, st5);
  const uiOp = ((nth(1n, cr) === null) ? head(uir) : [sym("var"), nth(1n, cr)]);
  const b8r = (
    al_truthy(hasConstK)
      ? xaAirH2lEmitFresh(
        head(mem),
        "l.load",
        [[sym("imm-type"), head(mem)], sOp, [sym("imm-i"), (tail(mem) + constK)]],
        st6
      )
      : xaAirH2lEmitFresh(
        head(mem),
        "l.loadx",
        [[sym("imm-type"), head(mem)], sOp, uiOp, [sym("imm-i"), 1n], [sym("imm-i"), tail(mem)]],
        st6
      )
  );
  const zr = xaAirH2lWordValue(ty, head(mem), head(b8r), tail(b8r));
  const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(zr)], [sym("imm-i"), 3n]], tail(zr));
  if (al_truthy(xaStrIn(ty, "i64s", "u64"))) {
    return xaAirH2lWordEmitWide(ty, head(zr), head(shr), sOp, idxOp, isI64Idx, rtn, dst, src, tail(shr));
  } else {
    return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", true]], tail(shr));
  }
}

/**
 * Tags the 64-bit word `raw` (tagged shift `sh`) into `dst` when it fits a fixnum (xa-air-h2l-word-fix-check); any
 * other word joins from a cold `rtn` call on the original operands, which returns the exact BigInt.
 */
export function xaAirH2lWordEmitWide(ty: unknown, raw: unknown, sh: unknown, sOp: unknown, idxOp: unknown, isI64Idx: unknown, rtn: unknown, dst: unknown, src: unknown, st: unknown): unknown {
  const brs = xaAirH2lFreshBlk(st);
  const sblk = head(brs);
  const brj = xaAirH2lFreshBlk(tail(brs));
  const jblk = head(brj);
  const stf = xaAirH2lWordFixCheck(ty, raw, sh, sblk, src, tail(brj));
  const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), sh]], [["tag0", true]], stf);
  const st7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr)], src), tail(fwr));
  const st8 = xaAirH2lOpenBlk(sblk, null, ["cold"], st7);
  const boxr = (al_truthy(isI64Idx) ? xaAirH2lBoxI64Idx(idxOp, st8) : cons(idxOp, st8));
  const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtn], sOp, head(boxr)], tail(boxr));
  const st9 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
  return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st9);
}

/**
 * Check untagged `ui-op` (first byte, then a word's last) against length `n` into a fresh load block, else `tblk`;
 * `rebase` re-enters a negative index plus `n` from a cold block. Returns `(load-blk index-param-or-nil . st)`.
 */
export function xaAirH2lWordBoundsTr(uiOp: unknown, n: unknown, span: unknown, rebase: unknown, tblk: unknown, src: unknown, st: unknown): unknown {
  const brl = xaAirH2lFreshBlk(st);
  const pr = (al_truthy(rebase) ? xaAirH2lFreshVal(tail(brl)) : cons(null, tail(brl)));
  const st1 = ((al_truthy(rebase) && (!(al_eq(xaAirVOpTag(uiOp), sym("var"))))) ? (() => {
    const ar = xaAirH2lEmitFresh("i64", "l.add", [[sym("var"), n], uiOp], tail(pr));
    const c2 = xaAirH2lEmitFresh("b1", "l.ult", [[sym("var"), head(ar)], [sym("var"), n]], tail(ar));
    return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(c2), head(brl), [head(ar)], tblk, null, src), tail(c2));
  })() : (al_truthy(rebase) ? (() => {
    const c1 = xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), n]], tail(pr));
    const brn = xaAirH2lFreshBlk(tail(c1));
    const s0 = (() => {
      const __th_1 = tail(brn);
      const __th_2 = xaAirH2lCloseBlk(
        xaAirH2lBrTerm(head(c1), head(brl), [xaAirVOpArg1(uiOp)], head(brn), null, src),
        __th_1
      );
      return xaAirH2lOpenBlk(head(brn), null, ["cold"], __th_2);
    })();
    const ar = xaAirH2lEmitFresh("i64", "l.add", [uiOp, [sym("var"), n]], s0);
    const c2 = xaAirH2lEmitFresh("b1", "l.ult", [[sym("var"), head(ar)], [sym("var"), n]], tail(ar));
    return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(c2), head(brl), [head(ar)], tblk, null, src), tail(c2));
  })() : (() => {
    const c1 = xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), n]], tail(pr));
    const more = xaAirH2lFreshBlk(tail(c1));
    const c2 = (
      (span === 1n)
        ? cons(head(c1), tail(more))
        : (() => {
          const s0 = (() => {
            const __th_1 = tail(more);
            const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(c1), head(more), null, tblk, null, src), __th_1);
            return xaAirH2lOpenBlk(head(more), null, null, __th_2);
          })();
          const last = xaAirH2lEmitFresh("i64", "l.add", [uiOp, [sym("imm-i"), al_wrap((span - 1n))]], s0);
          return xaAirH2lEmitFresh("b1", "l.ult", [[sym("var"), head(last)], [sym("var"), n]], tail(last));
        })()
    );
    return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(c2), head(brl), null, tblk, null, src), tail(c2));
  })()));
  return cons(head(brl), cons(head(pr), st1));
}

/**
 * Unless `skip`, emit the cold block `gblk` of a failed string or index guard: `rtn` on the original operands (a raw
 * i64 index boxed, saturating) raises the exact error.
 */
export function xaAirH2lWordGuardTrap(skip: unknown, gblk: unknown, sOp: unknown, idxOp: unknown, isI64Idx: unknown, rtn: unknown, src: unknown, st: unknown): unknown {
  if (al_truthy(skip)) {
    return st;
  } else {
    const st1 = xaAirH2lOpenBlk(gblk, null, ["cold"], st);
    const boxr = (al_truthy(isI64Idx) ? xaAirH2lBoxI64Idx(idxOp, st1) : cons(idxOp, st1));
    return xaAirH2lCloseTrapCall(rtn, sOp, head(boxr), src, tail(boxr));
  }
}

/**
 * Raw string index operand of a checked read: the constant offset, the raw i64 index, or the untagged fixnum
 * index, as `(operand . state)`.
 */
export function xaAirH2lWordRawIdx(idxOp: unknown, isI64Idx: unknown, constK: unknown, st: unknown): unknown {
  if ((!(constK === null))) {
    return cons([sym("imm-i"), constK], st);
  } else if (al_truthy(isI64Idx)) {
    return cons(idxOp, st);
  } else {
    const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], st);
    const sr = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3n]], tail(wir));
    return cons([sym("var"), head(sr)], tail(sr));
  }
}

/**
 * Unsigned bounds check of a span-byte string read at raw index ui-op against the length at +6: the first byte,
 * then (span > 1) the last one, since adding span - 1 to an index below the length cannot wrap. Returns the state
 * opened in `fblk`, where both held; a failure branches to `sblk`.
 */
export function xaAirH2lWordBounds(sOp: unknown, uiOp: unknown, span: unknown, fblk: unknown, sblk: unknown, src: unknown, st: unknown): unknown {
  const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sOp, [sym("imm-i"), 6n]], st);
  const bndr = (
    (span === 1n)
      ? xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), head(lr)]], tail(lr))
      : (() => {
        const first = xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), head(lr)]], tail(lr));
        const more = xaAirH2lFreshBlk(tail(first));
        const sb = (() => {
          const __th_1 = tail(more);
          const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(first), head(more), null, sblk, null, src), __th_1);
          return xaAirH2lOpenBlk(head(more), null, null, __th_2);
        })();
        const last = xaAirH2lEmitFresh("i64", "l.add", [uiOp, [sym("imm-i"), al_wrap((span - 1n))]], sb);
        return xaAirH2lEmitFresh("b1", "l.ult", [[sym("var"), head(last)], [sym("var"), head(lr)]], tail(last));
      })()
  );
  const __th_1 = tail(bndr);
  const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(bndr), fblk, null, sblk, null, src), __th_1);
  return xaAirH2lOpenBlk(fblk, null, null, __th_2);
}

/**
 * Selects the float string load `call.rt` sites lowered inline by xa-air-h2l-word-emit-f64 (two tagged arguments);
 * the H-to-L box-elision scan uses the same test, since every such site joins an unboxed f64.
 */
export function xaAirH2lWordF64P(cname: unknown, args: unknown, valtbl: unknown): unknown {
  return (
    al_truthy(xaWordRtF64P(cname))
      ? (
        al_bool((xaListLen(args) === 3n)) &&
        (
          al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
          al_equal(xaAirVOpType(nth(2n, args), valtbl), "val")
        )
      )
      : null
  );
}

/**
 * Load the float at raw index ui-op (constant offset ck when known) as `(f64-var . state)`: one unaligned f64 load,
 * an f32 load widened by `l.cvt.f64.f32` (exact), or a byte-swapped i64 bitcast to f64 for the big-endian load.
 */
export function xaAirH2lWordF64Load(cname: unknown, sOp: unknown, uiOp: unknown, ck: unknown, st: unknown): unknown {
  const mty = (al_equal(cname, "rt_b_bytes_f64_at") ? "f64" : (al_equal(cname, "rt_b_bytes_f32_at") ? "f32" : "i64"));
  const lr = (
    (ck === null)
      ? xaAirH2lEmitFresh(
        mty,
        "l.loadx",
        [[sym("imm-type"), mty], sOp, uiOp, [sym("imm-i"), 1n], [sym("imm-i"), 14n]],
        st
      )
      : xaAirH2lEmitFresh(mty, "l.load", [[sym("imm-type"), mty], sOp, [sym("imm-i"), (14n + ck)]], st)
  );
  if (al_equal(mty, "f64")) {
    return lr;
  } else if (al_equal(mty, "f32")) {
    return xaAirH2lEmitFresh("f64", "l.cvt.f64.f32", [[sym("var"), head(lr)]], tail(lr));
  } else {
    const sw = xaAirH2lEmitFresh("i64", "l.bswap", [[sym("var"), head(lr)]], tail(lr));
    return xaAirH2lEmitFresh("f64", "l.bitcast", [[sym("imm-type"), "f64"], [sym("var"), head(sw)]], tail(sw));
  }
}

/**
 * Lowers a float string load inline: string tag and fixnum index guards (each skipped when proven), the unsigned
 * bounds check, one load converted to an unboxed f64 and its box, which an f64 consumer elides. A failed check
 * calls the runtime routine (cold) for the error, whose boxed result the join unboxes.
 */
export function xaAirH2lWordEmitF64(cname: unknown, args: unknown, origArgs: unknown, ak1: unknown, ak2: unknown, kmap: unknown, valtbl: unknown, blocks: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  const sOp = nth(1n, args);
  const idxOp = nth(2n, args);
  const ck = xaAirH2lConstNonnegIdx(idxOp, null, xaAirH2lConstFixnum(idxOp, valtbl, blocks), 268435450n);
  const kf = (
    (!(ck === null))
      ? true
      : (
        al_equal(ak2, "fix")
          ? true
          : al_or(xaAirH2lOpIsKindP(idxOp, kmap, "fix"), () => xaAirH2lOpKnownFixP(idxOp, valtbl, blocks))
      )
  );
  const src = xaAirH2lStSrc(st);
  const brf = xaAirH2lFreshBlk(st);
  const brs = xaAirH2lFreshBlk(tail(brf));
  const sblk = head(brs);
  const brj = xaAirH2lFreshBlk(tail(brs));
  const jblk = head(brj);
  const st4 = xaAirH2lWordStrGuards(sOp, idxOp, xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "string"), kf, sblk, src, tail(brj));
  const uir = xaAirH2lWordRawIdx(idxOp, null, ck, st4);
  const st6 = xaAirH2lWordBounds(sOp, head(uir), (al_equal(cname, "rt_b_bytes_f32_at") ? 4n : 8n), head(brf), sblk, src, tail(uir));
  const fr = xaAirH2lWordF64Load(cname, sOp, head(uir), ck, st6);
  const st7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fr)], src), tail(fr));
  const st8 = xaAirH2lOpenBlk(sblk, null, ["cold"], st7);
  const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), cname], sOp, idxOp], st8);
  const uvr = xaAirH2lEmitFresh(
    "f64",
    "call.rt",
    [[sym("imm-sym"), "rt_f64_unbox"], [sym("var"), head(svr)]],
    tail(svr)
  );
  const st9 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(uvr)], src), tail(uvr));
  const fvr = xaAirH2lFreshVal(st9);
  const st10 = xaAirH2lOpenBlk(jblk, [[head(fvr), "f64", null]], null, tail(fvr));
  return tail(xaAirH2lBoxF64To(head(fvr), dst, facts, attrs, st10));
}

/**
 * Selects the `rt_b_f64_to_bits` sites lowered inline (one tagged argument and a destination). The H-to-L
 * box-elision scan applies the same test, since such a site reads its operand from `f64-unbox-map` when the
 * producer's box was elided.
 */
export function xaAirH2lWordF2bP(cname: unknown, args: unknown, valtbl: unknown, dst: unknown): unknown {
  return (
    al_equal(cname, "rt_b_f64_to_bits") &&
    (
      al_bool((xaListLen(args) === 2n)) &&
      (al_bool((!(dst === null))) && al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))
    )
  );
}

/**
 * Lowers `(f64->bits x)` inline: the unboxed f64 (an elided box's value, a proven f64's payload or a checked box),
 * its raw bits by `l.bitcast`, tagged in place when the top four bits are clear. Anything but an f64 (the runtime
 * raises) and a pattern from 2^60 up (the runtime returns the exact BigInt) join from a cold `rt_b_f64_to_bits`
 * call, which re-boxes an elided operand.
 */
export function xaAirH2lWordEmitF2b(xOp: unknown, kf: unknown, dst: unknown, st: unknown): unknown {
  const uv = xaAirH2lLookupUnboxedF64(xOp, st);
  const src = xaAirH2lStSrc(st);
  const brs = xaAirH2lFreshBlk(st);
  const sblk = head(brs);
  const brj = xaAirH2lFreshBlk(tail(brs));
  const jblk = head(brj);
  const fr = xaAirH2lUnboxF64Chk(xOp, kf, sblk, src, tail(brj));
  const br = xaAirH2lEmitFresh("i64", "l.bitcast", [[sym("imm-type"), "i64"], [sym("var"), head(fr)]], tail(fr));
  const st1 = xaAirH2lWordFixCheck("u64", head(br), null, sblk, src, tail(br));
  const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(br)], [sym("imm-i"), 3n]], st1);
  const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", true]], tail(shr));
  const st2 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr)], src), tail(fwr));
  const st3 = xaAirH2lOpenBlk(sblk, null, ["cold"], st2);
  const ar = (
    (uv === null)
      ? cons(xOp, st3)
      : (() => {
        const bx = xaAirH2lBoxF64To(uv, null, null, null, st3);
        return cons([sym("var"), head(bx)], tail(bx));
      })()
  );
  const cr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), "rt_b_f64_to_bits"], head(ar)], tail(ar));
  const st4 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(cr)], src), tail(cr));
  return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st4);
}

/**
 * Selects the `rt_b_bits_to_f64` sites lowered inline (one tagged argument). The H-to-L box-elision scan uses the
 * same test, since every such site joins an unboxed f64 under its (elidable) box.
 */
export function xaAirH2lWordB2fP(cname: unknown, args: unknown, valtbl: unknown): unknown {
  return (
    al_equal(cname, "rt_b_bits_to_f64") &&
    (al_bool((xaListLen(args) === 2n)) && al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))
  );
}

/**
 * The BigInt half of the inline `bits->f64`, from its own block: a two-limb BigInt with a non-negative sign (the
 * canonical form of every pattern from 2^60 up) is the pattern itself, one 64-bit load of its limbs; any other value
 * branches to `sblk`. Returns `(f64-var . state)`.
 */
export function xaAirH2lWordB2fBig(xOp: unknown, w: unknown, sblk: unknown, src: unknown, st: unknown): unknown {
  const tg = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), w], [sym("imm-i"), 7n]], st);
  const st1 = xaAirH2lWordGuard("l.eq", [[sym("var"), head(tg)], [sym("imm-i"), 6n]], sblk, src, tail(tg));
  const nl = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), 10n]], st1);
  const st2 = xaAirH2lWordGuard("l.eq", [[sym("var"), head(nl)], [sym("imm-i"), 2n]], sblk, src, tail(nl));
  const sg = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), 2n]], st2);
  const sh = xaAirH2lEmitFresh("i64", "l.shr", [[sym("var"), head(sg)], [sym("imm-i"), 63n]], tail(sg));
  const st3 = xaAirH2lWordGuard("l.eq", [[sym("var"), head(sh)], [sym("imm-i"), 0n]], sblk, src, tail(sh));
  const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), 18n]], st3);
  return xaAirH2lEmitFresh("f64", "l.bitcast", [[sym("imm-type"), "f64"], [sym("var"), head(lr)]], tail(lr));
}

/**
 * Lowers `(bits->f64 u)` inline: a non-negative fixnum (one test of its tag and sign bits; the sign alone when `kf`
 * proves a fixnum) untags to the pattern, a canonical BigInt (xa-air-h2l-word-b2f-big) loads it, and either bitcasts
 * to the unboxed f64 its box wraps (elided for an f64 consumer). A negative, oversized or non-integer value joins from
 * the cold `rt_b_bits_to_f64` call, which owns the exact range check and the errors.
 */
export function xaAirH2lWordEmitB2f(xOp: unknown, kf: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const brs = xaAirH2lFreshBlk(st);
  const sblk = head(brs);
  const brb = (al_truthy(kf) ? cons(sblk, tail(brs)) : xaAirH2lFreshBlk(tail(brs)));
  const bblk = head(brb);
  const brj = xaAirH2lFreshBlk(tail(brb));
  const jblk = head(brj);
  const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], tail(brj));
  const sg = xaAirH2lEmitFresh("i64", "l.shr", [[sym("var"), head(wr)], [sym("imm-i"), 63n]], tail(wr));
  const tr = (
    al_truthy(kf)
      ? cons(head(sg), tail(sg))
      : (() => {
        const tg = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(sg));
        return xaAirH2lEmitFresh("i64", "l.or", [[sym("var"), head(tg)], [sym("var"), head(sg)]], tail(tg));
      })()
  );
  const st1 = xaAirH2lWordGuard("l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 0n]], bblk, src, tail(tr));
  const rr = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wr)], [sym("imm-i"), 3n]], st1);
  const fr = xaAirH2lEmitFresh("f64", "l.bitcast", [[sym("imm-type"), "f64"], [sym("var"), head(rr)]], tail(rr));
  const st2 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fr)], src), tail(fr));
  const st3 = (
    al_truthy(kf)
      ? st2
      : (() => {
        const gr = xaAirH2lWordB2fBig(xOp, head(wr), sblk, src, xaAirH2lOpenBlk(bblk, null, null, st2));
        return xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(gr)], src), tail(gr));
      })()
  );
  const st4 = xaAirH2lOpenBlk(sblk, null, ["cold"], st3);
  const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), "rt_b_bits_to_f64"], xOp], st4);
  const uvr = xaAirH2lEmitFresh(
    "f64",
    "call.rt",
    [[sym("imm-sym"), "rt_f64_unbox"], [sym("var"), head(svr)]],
    tail(svr)
  );
  const st5 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(uvr)], src), tail(uvr));
  const fvr = xaAirH2lFreshVal(st5);
  const st6 = xaAirH2lOpenBlk(jblk, [[head(fvr), "f64", null]], null, tail(fvr));
  return tail(xaAirH2lBoxF64To(head(fvr), dst, facts, attrs, st6));
}

/** Selects the `rt_b_i64_{popcnt,ctz,clz}` sites lowered inline (one tagged argument and a destination). */
export function xaAirH2lWordBitopP(cname: unknown, args: unknown, valtbl: unknown, dst: unknown): unknown {
  return (
    al_truthy(xaWordRtBitopP(cname))
      ? (
        al_bool((xaListLen(args) === 2n)) &&
        (al_bool((!(dst === null))) && al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))
      )
      : null
  );
}

/**
 * Lowers `(i64-popcnt x)` / `(i64-ctz x)` / `(i64-clz x)` inline to native `l.popcnt`/`l.ctz`/`l.clz`.
 * Proven fixnums emit zero branches and zero calls; unproven values guard tag 0 and delegate BigInt/errors cold.
 */
export function xaAirH2lWordEmitBitop(cname: unknown, xOp: unknown, kf: unknown, dst: unknown, st: unknown): unknown {
  const lop = xaWordBitopLop(cname);
  if (al_truthy(kf)) {
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], st);
    const ur = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wr)], [sym("imm-i"), 3n]], tail(wr));
    const br = xaAirH2lEmitFresh("i64", lop, [[sym("var"), head(ur)]], tail(ur));
    const sr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(br)], [sym("imm-i"), 3n]], tail(br));
    return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(sr)]], [["tag0", true]], tail(sr));
  } else {
    const src = xaAirH2lStSrc(st);
    const brs = xaAirH2lFreshBlk(st);
    const sblk = head(brs);
    const brj = xaAirH2lFreshBlk(tail(brs));
    const jblk = head(brj);
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], tail(brj));
    const tg = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
    const st1 = xaAirH2lWordGuard("l.eq", [[sym("var"), head(tg)], [sym("imm-i"), 0n]], sblk, src, tail(tg));
    const ur = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wr)], [sym("imm-i"), 3n]], st1);
    const br = xaAirH2lEmitFresh("i64", lop, [[sym("var"), head(ur)]], tail(ur));
    const sr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(br)], [sym("imm-i"), 3n]], tail(br));
    const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(sr)]], [["tag0", true]], tail(sr));
    const st2 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr)], src), tail(fwr));
    const st3 = xaAirH2lOpenBlk(sblk, null, ["cold"], st2);
    const cr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), cname], xOp], st3);
    const st4 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(cr)], src), tail(cr));
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st4);
  }
}

/**
 * Emit exact little-endian load of `width` (2, 4, or 7) bytes from u8-vec `v-op` at raw index `ui-op` or constant
 * `const-k`; width 7 composes i32 + i16 + i8 so byte `off + 7` is never read. Returns `(i64-var . state)`.
 */
export function xaAirH2lWordU8loadRaw(vOp: unknown, uiOp: unknown, constK: unknown, width: unknown, st: unknown): unknown {
  const hasCk = al_bool((!(constK === null)));
  if ((width === 2n)) {
    const lr = (
      al_truthy(hasCk)
        ? xaAirH2lEmitFresh(
          "i16",
          "l.load",
          [[sym("imm-type"), "i16"], vOp, [sym("imm-i"), (11n + constK)]],
          st
        )
        : xaAirH2lEmitFresh(
          "i16",
          "l.loadx",
          [[sym("imm-type"), "i16"], vOp, uiOp, [sym("imm-i"), 1n], [sym("imm-i"), 11n]],
          st
        )
    );
    return xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(lr)]], tail(lr));
  } else if ((width === 4n)) {
    const lr = (
      al_truthy(hasCk)
        ? xaAirH2lEmitFresh(
          "i32",
          "l.load",
          [[sym("imm-type"), "i32"], vOp, [sym("imm-i"), (11n + constK)]],
          st
        )
        : xaAirH2lEmitFresh(
          "i32",
          "l.loadx",
          [[sym("imm-type"), "i32"], vOp, uiOp, [sym("imm-i"), 1n], [sym("imm-i"), 11n]],
          st
        )
    );
    return xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(lr)]], tail(lr));
  } else {
    const l0 = (
      al_truthy(hasCk)
        ? xaAirH2lEmitFresh(
          "i32",
          "l.load",
          [[sym("imm-type"), "i32"], vOp, [sym("imm-i"), (11n + constK)]],
          st
        )
        : xaAirH2lEmitFresh(
          "i32",
          "l.loadx",
          [[sym("imm-type"), "i32"], vOp, uiOp, [sym("imm-i"), 1n], [sym("imm-i"), 11n]],
          st
        )
    );
    const z0 = xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(l0)]], tail(l0));
    const l1 = (
      al_truthy(hasCk)
        ? xaAirH2lEmitFresh(
          "i16",
          "l.load",
          [[sym("imm-type"), "i16"], vOp, [sym("imm-i"), (15n + constK)]],
          tail(z0)
        )
        : xaAirH2lEmitFresh(
          "i16",
          "l.loadx",
          [[sym("imm-type"), "i16"], vOp, uiOp, [sym("imm-i"), 1n], [sym("imm-i"), 15n]],
          tail(z0)
        )
    );
    const z1 = xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(l1)]], tail(l1));
    const s1 = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(z1)], [sym("imm-i"), 32n]], tail(z1));
    const o1 = xaAirH2lEmitFresh("i64", "l.or", [[sym("var"), head(z0)], [sym("var"), head(s1)]], tail(s1));
    const l2 = (
      al_truthy(hasCk)
        ? xaAirH2lEmitFresh(
          "i8",
          "l.load",
          [[sym("imm-type"), "i8"], vOp, [sym("imm-i"), (17n + constK)]],
          tail(o1)
        )
        : xaAirH2lEmitFresh(
          "i8",
          "l.loadx",
          [[sym("imm-type"), "i8"], vOp, uiOp, [sym("imm-i"), 1n], [sym("imm-i"), 17n]],
          tail(o1)
        )
    );
    const z2 = xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(l2)]], tail(l2));
    const s2 = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(z2)], [sym("imm-i"), 48n]], tail(z2));
    return xaAirH2lEmitFresh("i64", "l.or", [[sym("var"), head(o1)], [sym("var"), head(s2)]], tail(s2));
  }
}

/**
 * Checked inline u8-vec little-endian word read (`u8-vec-u{16,32,56}-at`) into fixnum `dst`: bad offsets hit the
 * shared `bounds` trap and wrong receivers delegate cold to `rtn`, keeping zero calls and zero joins on the hot path.
 */
export function xaAirH2lWordEmitU8load(vOp: unknown, idxOp: unknown, knownV: unknown, knownFix: unknown, constK: unknown, width: unknown, rtn: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const hasCk = al_bool((!(constK === null)));
  const brg = (al_truthy(knownV) ? cons(null, st) : xaAirH2lFreshBlk(st));
  const brt = xaAirH2lEnsureTypeTrapBlk("bounds", src, tail(brg));
  const tblk = head(brt);
  const st1 = (al_truthy(knownV) ? tail(brt) : xaAirH2lEmitSubtagGuard(vOp, 248n, head(brg), src, tail(brt)));
  const st2 = ((al_truthy(hasCk) || al_truthy(knownFix)) ? st1 : xaAirH2lEmitFixGuard(idxOp, tblk, src, st1));
  const uir = xaAirH2lWordRawIdx(idxOp, null, constK, st2);
  const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], vOp, [sym("imm-i"), 3n]], tail(uir));
  const cr = (
    al_truthy(hasCk)
      ? (() => {
        const c1 = xaAirH2lEmitFresh(
          "b1",
          "l.ult",
          [[sym("imm-i"), (constK + (width - 1n))], [sym("var"), head(lr)]],
          tail(lr)
        );
        const brl = xaAirH2lFreshBlk(tail(c1));
        return cons(
          head(brl),
          cons(null, xaAirH2lCloseBlk(xaAirH2lBrTerm(head(c1), head(brl), null, tblk, null, src), tail(brl)))
        );
      })()
      : xaAirH2lWordBoundsTr(head(uir), head(lr), width, null, tblk, src, tail(lr))
  );
  const st5 = xaAirH2lFinishLocalTrapBlk("bounds", tblk, src, tail(tail(cr)));
  const st6 = (
    al_truthy(knownV)
      ? st5
      : xaAirH2lCloseTrapCall(rtn, vOp, idxOp, src, xaAirH2lOpenBlk(head(brg), null, ["cold"], st5))
  );
  const st7 = xaAirH2lOpenBlk(head(cr), null, null, st6);
  const zr = xaAirH2lWordU8loadRaw(vOp, head(uir), constK, width, st7);
  const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(zr)], [sym("imm-i"), 3n]], tail(zr));
  return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", true]], tail(shr));
}

/**
 * Emit exact little-endian store of the low `width` (2, 4, or 7) bytes of `raw-op` into u8-vec `v-op` at raw index
 * `ui-op` or constant `const-k`; width 7 uses exact 4+2+1 stores so byte `off + 7` is never touched.
 */
export function xaAirH2lWordU8setStore(vOp: unknown, uiOp: unknown, constK: unknown, rawOp: unknown, width: unknown, st: unknown): unknown {
  const hasCk = al_bool((!(constK === null)));
  if ((width === 2n)) {
    const t16 = xaAirH2lEmitFresh("i16", "l.trunc", [[sym("imm-type"), "i16"], rawOp], st);
    if (al_truthy(hasCk)) {
      return xaAirH2lEmitFacts(
        null,
        "l.store",
        [[sym("imm-type"), "i16"], vOp, [sym("imm-i"), (11n + constK)], [sym("var"), head(t16)]],
        null,
        null,
        tail(t16)
      );
    } else {
      return xaAirH2lEmitFacts(
        null,
        "l.storex",
        [
          [sym("imm-type"), "i16"],
          vOp,
          uiOp,
          [sym("imm-i"), 1n],
          [sym("imm-i"), 11n],
          [sym("var"), head(t16)]
        ],
        null,
        null,
        tail(t16)
      );
    }
  } else if ((width === 4n)) {
    const t32 = xaAirH2lEmitFresh("i32", "l.trunc", [[sym("imm-type"), "i32"], rawOp], st);
    if (al_truthy(hasCk)) {
      return xaAirH2lEmitFacts(
        null,
        "l.store",
        [[sym("imm-type"), "i32"], vOp, [sym("imm-i"), (11n + constK)], [sym("var"), head(t32)]],
        null,
        null,
        tail(t32)
      );
    } else {
      return xaAirH2lEmitFacts(
        null,
        "l.storex",
        [
          [sym("imm-type"), "i32"],
          vOp,
          uiOp,
          [sym("imm-i"), 1n],
          [sym("imm-i"), 11n],
          [sym("var"), head(t32)]
        ],
        null,
        null,
        tail(t32)
      );
    }
  } else {
    const t32 = xaAirH2lEmitFresh("i32", "l.trunc", [[sym("imm-type"), "i32"], rawOp], st);
    const s1 = (
      al_truthy(hasCk)
        ? xaAirH2lEmitFacts(
          null,
          "l.store",
          [[sym("imm-type"), "i32"], vOp, [sym("imm-i"), (11n + constK)], [sym("var"), head(t32)]],
          null,
          null,
          tail(t32)
        )
        : xaAirH2lEmitFacts(
          null,
          "l.storex",
          [
            [sym("imm-type"), "i32"],
            vOp,
            uiOp,
            [sym("imm-i"), 1n],
            [sym("imm-i"), 11n],
            [sym("var"), head(t32)]
          ],
          null,
          null,
          tail(t32)
        )
    );
    const r32 = xaAirH2lEmitFresh("i64", "l.shr", [rawOp, [sym("imm-i"), 32n]], s1);
    const t16 = xaAirH2lEmitFresh("i16", "l.trunc", [[sym("imm-type"), "i16"], [sym("var"), head(r32)]], tail(r32));
    const s2 = (
      al_truthy(hasCk)
        ? xaAirH2lEmitFacts(
          null,
          "l.store",
          [[sym("imm-type"), "i16"], vOp, [sym("imm-i"), (15n + constK)], [sym("var"), head(t16)]],
          null,
          null,
          tail(t16)
        )
        : xaAirH2lEmitFacts(
          null,
          "l.storex",
          [
            [sym("imm-type"), "i16"],
            vOp,
            uiOp,
            [sym("imm-i"), 1n],
            [sym("imm-i"), 15n],
            [sym("var"), head(t16)]
          ],
          null,
          null,
          tail(t16)
        )
    );
    const r48 = xaAirH2lEmitFresh("i64", "l.shr", [rawOp, [sym("imm-i"), 48n]], s2);
    const t8 = xaAirH2lEmitFresh("i8", "l.trunc", [[sym("imm-type"), "i8"], [sym("var"), head(r48)]], tail(r48));
    if (al_truthy(hasCk)) {
      return xaAirH2lEmitFacts(
        null,
        "l.store",
        [[sym("imm-type"), "i8"], vOp, [sym("imm-i"), (17n + constK)], [sym("var"), head(t8)]],
        null,
        null,
        tail(t8)
      );
    } else {
      return xaAirH2lEmitFacts(
        null,
        "l.storex",
        [
          [sym("imm-type"), "i8"],
          vOp,
          uiOp,
          [sym("imm-i"), 1n],
          [sym("imm-i"), 17n],
          [sym("var"), head(t8)]
        ],
        null,
        null,
        tail(t8)
      );
    }
  }
}

/**
 * Inline affine FBIP u8-vec word store (`rt_fbip_u8_vec_set_u{16,32,56}`), structured for `xa-air-opt-pwf` writable-flag
 * threading: checks sandbox != 2, subtag 248 (when unproven), `rt_w1d_vec_writable`, overflow-safe bounds, and fixnum
 * value BEFORE any byte store; non-writable, sandboxed, or invalid calls delegate cold to the runtime entry.
 */
export function xaAirH2lWordEmitU8set(width: unknown, args: unknown, knownV: unknown, knownI: unknown, knownX: unknown, constK: unknown, dst: unknown, st: unknown): unknown {
  const v = nth(1n, args);
  const idx = nth(2n, args);
  const x = nth(3n, args);
  const hasCk = al_bool((!(constK === null)));
  const src = xaAirH2lStSrc(st);
  const slow = xaAirH2lFreshBlk(st);
  const fail = head(slow);
  const join = xaAirH2lFreshBlk(tail(slow));
  const sbm = xaAirH2lEmitFresh(
    "i64",
    "l.tc.load",
    [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
    tail(join)
  );
  const s0 = xaAirH2lWordGuard("l.ne", [[sym("var"), head(sbm)], [sym("imm-i"), 2n]], fail, src, tail(sbm));
  const s1 = (al_truthy(knownV) ? s0 : xaAirH2lEmitSubtagGuard(v, 248n, fail, src, s0));
  const s3 = xaAirH2lWordOwnerGuard(v, fail, src, s1);
  const s4 = ((al_truthy(hasCk) || al_truthy(knownI)) ? s3 : xaAirH2lEmitFixGuard(idx, fail, src, s3));
  const lenr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], v, [sym("imm-i"), 3n]], s4);
  const br = (
    al_truthy(hasCk)
      ? cons(
        null,
        xaAirH2lWordGuard("l.ult", [[sym("imm-i"), (constK + (width - 1n))], [sym("var"), head(lenr)]], fail, src, tail(lenr))
      )
      : (() => {
        const iw = xaAirH2lEmitFresh("i64", "l.val.bits", [idx], tail(lenr));
        const ui = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(iw)], [sym("imm-i"), 3n]], tail(iw));
        const sb1 = xaAirH2lWordGuard("l.ult", [[sym("var"), head(ui)], [sym("var"), head(lenr)]], fail, src, tail(ui));
        const lst = xaAirH2lEmitFresh("i64", "l.add", [[sym("var"), head(ui)], [sym("imm-i"), (width - 1n)]], sb1);
        return cons(
          [sym("var"), head(ui)],
          xaAirH2lWordGuard("l.ult", [[sym("var"), head(lst)], [sym("var"), head(lenr)]], fail, src, tail(lst))
        );
      })()
  );
  const s6 = (al_truthy(knownX) ? tail(br) : xaAirH2lEmitFixGuard(x, fail, src, tail(br)));
  const xw = xaAirH2lEmitFresh("i64", "l.val.bits", [x], s6);
  const raw = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(xw)], [sym("imm-i"), 3n]], tail(xw));
  const s7 = xaAirH2lWordU8setStore(v, head(br), constK, [sym("var"), head(raw)], width, tail(raw));
  const s8 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(join), [xaAirVOpArg1(v)], src), s7);
  const s9 = xaAirH2lOpenBlk(fail, null, ["cold"], s8);
  const ret = xaAirH2lEmitFresh("val", "call.rt", args, s9);
  const s10 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(join), [head(ret)], src), tail(ret));
  return xaAirH2lOpenBlk(head(join), [[dst, "val", null]], null, s10);
}

