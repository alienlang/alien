// [Alien pure view (go) | 78 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	default:
		return alEq(a, b)
	}
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Builtin table partition for the word builtins, consulted by xa-builtin-info-b, -fx and -st after their own
// entries: `(arity direct-rt-label closure-rt-label)`, or nil for any other name.
func xaWordBuiltinInfo(name any) any {
	if alEqual(name, "bytes-u16-at") {
		return []any{2, "rt_b_bytes_u16_at", "rt_clo_bytes_u16_at"}
	} else if alEqual(name, "bytes-u56-at") {
		return []any{2, "rt_b_bytes_u56_at", "rt_clo_bytes_u56_at"}
	} else if alEqual(name, "bytes-u16be-at") {
		return []any{2, "rt_b_bytes_u16be_at", "rt_clo_bytes_u16be_at"}
	} else if alEqual(name, "bytes-u32be-at") {
		return []any{2, "rt_b_bytes_u32be_at", "rt_clo_bytes_u32be_at"}
	} else if alEqual(name, "fxmulhi") {
		return []any{2, "rt_b_fxmulhi", "rt_clo_fxmulhi"}
	} else if alEqual(name, "strbuf-push-u16!") {
		return []any{2, "rt_b_strbuf_push_u16", "rt_clo_strbuf_push_u16"}
	} else if alEqual(name, "strbuf-push-u32!") {
		return []any{2, "rt_b_strbuf_push_u32", "rt_clo_strbuf_push_u32"}
	} else if alEqual(name, "strbuf-push-u56!") {
		return []any{2, "rt_b_strbuf_push_u56", "rt_clo_strbuf_push_u56"}
	} else if alEqual(name, "strbuf-push-u64!") {
		return []any{2, "rt_b_strbuf_push_u64", "rt_clo_strbuf_push_u64"}
	} else if alEqual(name, "bytes-f64-at") {
		return []any{2, "rt_b_bytes_f64_at", "rt_clo_bytes_f64_at"}
	} else if alEqual(name, "bytes-f32-at") {
		return []any{2, "rt_b_bytes_f32_at", "rt_clo_bytes_f32_at"}
	} else if alEqual(name, "bytes-f64be-at") {
		return []any{2, "rt_b_bytes_f64be_at", "rt_clo_bytes_f64be_at"}
	} else if alEqual(name, "f64-vec-make") {
		return []any{2, "rt_b_f64_vec_make", "rt_clo_f64_vec_make"}
	} else if alEqual(name, "vec-make") {
		return []any{2, "rt_b_vec_make", "rt_clo_vec_make"}
	} else if alEqual(name, "bytes-ascii-upcase") {
		return []any{1, "rt_b_bytes_ascii_upcase", "rt_clo_bytes_ascii_upcase"}
	} else if alEqual(name, "bytes-ascii-downcase") {
		return []any{1, "rt_b_bytes_ascii_downcase", "rt_clo_bytes_ascii_downcase"}
	} else if alEqual(name, "bytes-xxh32") {
		return []any{4, "rt_b_bytes_xxh32", "rt_clo_bytes_xxh32"}
	} else if alEqual(name, "bytes-xxh64") {
		return []any{4, "rt_b_bytes_xxh64", "rt_clo_bytes_xxh64"}
	} else if alEqual(name, "bytes-xxh64-low") {
		return []any{4, "rt_b_bytes_xxh64_low", "rt_clo_bytes_xxh64_low"}
	} else if alEqual(name, "strbuf-push-f64!") {
		return []any{2, "rt_b_strbuf_push_f64", "rt_clo_strbuf_push_f64"}
	} else if alEqual(name, "strbuf-push-f32!") {
		return []any{2, "rt_b_strbuf_push_f32", "rt_clo_strbuf_push_f32"}
	} else if alEqual(name, "bytes-aes128-ecb-block") {
		return []any{2, "rt_b_bytes_aes128_ecb_block", "rt_clo_bytes_aes128_ecb_block"}
	} else if alEqual(name, "bytes-aes128-gcm-seal") {
		return []any{4, "rt_b_bytes_aes128_gcm_seal", "rt_clo_bytes_aes128_gcm_seal"}
	} else if alEqual(name, "bytes-aes128-gcm-open") {
		return []any{4, "rt_b_bytes_aes128_gcm_open", "rt_clo_bytes_aes128_gcm_open"}
	} else if alEqual(name, "bytes-aes256-gcm-seal") {
		return []any{4, "rt_b_bytes_aes256_gcm_seal", "rt_clo_bytes_aes256_gcm_seal"}
	} else if alEqual(name, "bytes-aes256-gcm-open") {
		return []any{4, "rt_b_bytes_aes256_gcm_open", "rt_clo_bytes_aes256_gcm_open"}
	} else if alEqual(name, "bytes-aes128-gcm-seal-iv") {
		return []any{4, "rt_b_bytes_aes128_gcm_seal_iv", "rt_clo_bytes_aes128_gcm_seal_iv"}
	} else if alEqual(name, "bytes-aes128-gcm-open-iv") {
		return []any{4, "rt_b_bytes_aes128_gcm_open_iv", "rt_clo_bytes_aes128_gcm_open_iv"}
	} else if alEqual(name, "bytes-aes256-gcm-seal-iv") {
		return []any{4, "rt_b_bytes_aes256_gcm_seal_iv", "rt_clo_bytes_aes256_gcm_seal_iv"}
	} else if alEqual(name, "bytes-aes256-gcm-open-iv") {
		return []any{4, "rt_b_bytes_aes256_gcm_open_iv", "rt_clo_bytes_aes256_gcm_open_iv"}
	} else if alEqual(name, "bytes-chacha20-poly1305-seal") {
		return []any{4, "rt_b_bytes_chacha20_poly1305_seal", "rt_clo_bytes_chacha20_poly1305_seal"}
	} else if alEqual(name, "bytes-chacha20-poly1305-open") {
		return []any{4, "rt_b_bytes_chacha20_poly1305_open", "rt_clo_bytes_chacha20_poly1305_open"}
	} else if alEqual(name, "bytes-aes256-gcm-siv-seal") {
		return []any{4, "rt_b_bytes_aes256_gcm_siv_seal", "rt_clo_bytes_aes256_gcm_siv_seal"}
	} else if alEqual(name, "bytes-aes256-gcm-siv-open") {
		return []any{4, "rt_b_bytes_aes256_gcm_siv_open", "rt_clo_bytes_aes256_gcm_siv_open"}
	} else if alEqual(name, "secret-slot-from-bytes") {
		return []any{1, "rt_b_secret_slot_from_bytes", "rt_clo_secret_slot_from_bytes"}
	} else if alEqual(name, "secret-slot-random") {
		return []any{1, "rt_b_secret_slot_random", "rt_clo_secret_slot_random"}
	} else if alEqual(name, "secret-slot-len") {
		return []any{1, "rt_b_secret_slot_len", "rt_clo_secret_slot_len"}
	} else if alEqual(name, "secret-slot-live-p") {
		return []any{1, "rt_b_secret_slot_live_p", "rt_clo_secret_slot_live_p"}
	} else if alEqual(name, "secret-slot-slice") {
		return []any{3, "rt_b_secret_slot_slice", "rt_clo_secret_slot_slice"}
	} else if alEqual(name, "secret-slot-concat") {
		return []any{2, "rt_b_secret_slot_concat", "rt_clo_secret_slot_concat"}
	} else if alEqual(name, "secret-slot-wipe!") {
		return []any{1, "rt_b_secret_slot_wipe", "rt_clo_secret_slot_wipe"}
	} else if alEqual(name, "secret-slot-aead-seal") {
		return []any{5, "rt_b_secret_slot_aead_seal", "rt_clo_secret_slot_aead_seal"}
	} else if alEqual(name, "secret-slot-aead-open") {
		return []any{5, "rt_b_secret_slot_aead_open", "rt_clo_secret_slot_aead_open"}
	} else if alEqual(name, "secret-slot-aead-seal-into") {
		return []any{7, "rt_b_secret_slot_aead_seal_into", "rt_clo_secret_slot_aead_seal_into"}
	} else if alEqual(name, "secret-slot-aead-open-into") {
		return []any{7, "rt_b_secret_slot_aead_open_into", "rt_clo_secret_slot_aead_open_into"}
	} else if alEqual(name, "secret-slot-hmac-into") {
		return []any{3, "rt_b_secret_slot_hmac_into", "rt_clo_secret_slot_hmac_into"}
	} else if alEqual(name, "secret-slot-hkdf-expand") {
		return []any{4, "rt_b_secret_slot_hkdf_expand", "rt_clo_secret_slot_hkdf_expand"}
	} else if alEqual(name, "secret-slot-hkdf-iv12") {
		return []any{3, "rt_b_secret_slot_hkdf_iv12", "rt_clo_secret_slot_hkdf_iv12"}
	} else if alEqual(name, "secret-slot-aes128-ecb") {
		return []any{2, "rt_b_secret_slot_aes128_ecb", "rt_clo_secret_slot_aes128_ecb"}
	} else if alEqual(name, "secret-slot-ct-eq") {
		return []any{2, "rt_b_secret_slot_ct_eq", "rt_clo_secret_slot_ct_eq"}
	} else if alEqual(name, "bytes-keccak-f1600") {
		return []any{1, "rt_b_bytes_keccak_f1600", "rt_clo_bytes_keccak_f1600"}
	} else if alEqual(name, "bytes-sha512") {
		return []any{1, "rt_b_bytes_sha512", "rt_clo_bytes_sha512"}
	} else if alEqual(name, "bytes-sha384") {
		return []any{1, "rt_b_bytes_sha384", "rt_clo_bytes_sha384"}
	} else if alEqual(name, "bytes-sha1") {
		return []any{1, "rt_b_bytes_sha1", "rt_clo_bytes_sha1"}
	} else if alEqual(name, "bytes-hmac-sha1") {
		return []any{2, "rt_b_bytes_hmac_sha1", "rt_clo_bytes_hmac_sha1"}
	} else if alEqual(name, "bytes-hmac-sha256-init") {
		return []any{1, "rt_b_bytes_hmac_sha256_init", "rt_clo_bytes_hmac_sha256_init"}
	} else if alEqual(name, "bytes-hmac-sha256-mac") {
		return []any{2, "rt_b_bytes_hmac_sha256_mac", "rt_clo_bytes_hmac_sha256_mac"}
	} else if alEqual(name, "bytes-blake2b") {
		return []any{3, "rt_b_bytes_blake2b", "rt_clo_bytes_blake2b"}
	} else if alEqual(name, "bytes-blake2b-param") {
		return []any{5, "rt_b_bytes_blake2b_param", "rt_clo_bytes_blake2b_param"}
	} else if alEqual(name, "bytes-modexp-ct") {
		return []any{3, "rt_b_bytes_modexp_ct", "rt_clo_bytes_modexp_ct"}
	} else if alEqual(name, "bytes-keccak-absorb") {
		return []any{3, "rt_b_bytes_keccak_absorb", "rt_clo_bytes_keccak_absorb"}
	} else if alEqual(name, "bytes-keccak-sponge") {
		return []any{4, "rt_b_bytes_keccak_sponge", "rt_clo_bytes_keccak_sponge"}
	} else if alEqual(name, "bytes-keccak-f1600-4x") {
		return []any{1, "rt_b_bytes_keccak_f1600_4x", "rt_clo_bytes_keccak_f1600_4x"}
	} else if alEqual(name, "bytes-keccak-xof4x") {
		return []any{4, "rt_b_bytes_keccak_xof4x", "rt_clo_bytes_keccak_xof4x"}
	} else if alEqual(name, "f64->bits") {
		return []any{1, "rt_b_f64_to_bits", "rt_clo_f64_to_bits"}
	} else if alEqual(name, "bits->f64") {
		return []any{1, "rt_b_bits_to_f64", "rt_clo_bits_to_f64"}
	} else if alEqual(name, "f16-bits->f32") {
		return []any{1, "rt_b_f16_bits_to_f32", "rt_clo_f16_bits_to_f32"}
	} else if alEqual(name, "f32->f16-bits") {
		return []any{1, "rt_b_f32_to_f16_bits", "rt_clo_f32_to_f16_bits"}
	} else if alEqual(name, "i64-popcnt") {
		return []any{1, "rt_b_i64_popcnt", "rt_clo_i64_popcnt"}
	} else if alEqual(name, "i64-ctz") {
		return []any{1, "rt_b_i64_ctz", "rt_clo_i64_ctz"}
	} else if alEqual(name, "i64-clz") {
		return []any{1, "rt_b_i64_clz", "rt_clo_i64_clz"}
	} else if alEqual(name, "crc32-ieee-str") {
		return []any{4, "rt_b_crc32_ieee_str", "rt_clo_crc32_ieee_str"}
	} else if alEqual(name, "crc32-ieee-u8-vec") {
		return []any{4, "rt_b_crc32_ieee_u8_vec", "rt_clo_crc32_ieee_u8_vec"}
	} else if alEqual(name, "adler32-update") {
		return []any{4, "rt_b_adler32_update", "rt_clo_adler32_update"}
	} else if alEqual(name, "adler32-combine") {
		return []any{3, "rt_b_adler32_combine", "rt_clo_adler32_combine"}
	} else {
		return nil
	}
}

// The strbuf integer appends: two arguments, builder first, returning the builder (an affine update for FBIP).
func xaWordPushP(hn any) any {
	return xaStrIn(hn, "strbuf-push-u16!", "strbuf-push-u32!", "strbuf-push-u56!", "strbuf-push-u64!")
}

// The strbuf float appends, shaped like the integer ones: the 8 IEEE-754 bytes of a number as f64, or the 4 of its
// single rounding.
func xaWordPushfP(hn any) any {
	return xaStrIn(hn, "strbuf-push-f64!", "strbuf-push-f32!")
}

// Pure two-argument word builtins (the existing `bytes-u32-at` included) that never allocate and always return a
// fixnum (static type `i64`).
func xaWordPure2P(hn any) any {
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
		"u8-vec-u56-at",
	)
}

// The float string loads: little-endian f64, little-endian f32 widened to f64 and big-endian f64.
func xaWordF64loadP(hn any) any {
	return xaStrIn(hn, "bytes-f64-at", "bytes-f32-at", "bytes-f64be-at")
}

// The ASCII case maps, each returning its argument itself when no byte changes.
func xaWordCaseP(hn any) any {
	return xaStrIn(hn, "bytes-ascii-upcase", "bytes-ascii-downcase")
}

// The range hashes `(s start end seed)`: XXH32, the exact XXH64 and the low 32 bits of the XXH64.
func xaWordXxhP(hn any) any {
	return xaStrIn(hn, "bytes-xxh32", "bytes-xxh64", "bytes-xxh64-low")
}

// The 4-argument AEAD seal/open builtins `(key nonce aad data)`.
func xaWordAead4P(hn any) any {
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
		"bytes-aes256-gcm-siv-open",
	)
}

// The Keccak builtins `(bytes-keccak-f1600 st)`, `(bytes-keccak-absorb msg rate ds)`,
// `(bytes-keccak-sponge msg rate ds outlen)` and the 4-way `(bytes-keccak-f1600-4x st4)` and
// `(bytes-keccak-xof4x msgs rate ds outlen)`, keyed by their exact arity.
func xaWordKeccakP(hn any, argc any) any {
	if alEqual(hn, "bytes-keccak-f1600") {
		return alEqual(argc, 1)
	} else if alEqual(hn, "bytes-keccak-absorb") {
		return alEqual(argc, 3)
	} else if alEqual(hn, "bytes-keccak-sponge") {
		return alEqual(argc, 4)
	} else if alEqual(hn, "bytes-keccak-f1600-4x") {
		return alEqual(argc, 1)
	} else if alEqual(hn, "bytes-keccak-xof4x") {
		return alEqual(argc, 4)
	} else {
		return nil
	}
}

// The one-argument SHA-2 builtins `(bytes-sha512 s)` and `(bytes-sha384 s)`.
func xaWordSha512P(hn any) any {
	return xaStrIn(hn, "bytes-sha512", "bytes-sha384")
}

// The RFC 7693 BLAKE2b builtins `(bytes-blake2b data out-len key)` and `(bytes-blake2b-param data out-len key salt personal)`.
func xaWordBlake2bP(hn any, argc any) any {
	if alEqual(hn, "bytes-blake2b") {
		return alEqual(argc, 3)
	} else if alEqual(hn, "bytes-blake2b-param") {
		return alEqual(argc, 5)
	} else {
		return nil
	}
}

// The FIPS 180-4 SHA-1 and RFC 2104 HMAC-SHA1 builtins `(bytes-sha1 data)` and `(bytes-hmac-sha1 key msg)`.
func xaWordSha1P(hn any, argc any) any {
	if alEqual(hn, "bytes-sha1") {
		return alEqual(argc, 1)
	} else if alEqual(hn, "bytes-hmac-sha1") {
		return alEqual(argc, 2)
	} else {
		return nil
	}
}

// The keyed HMAC-SHA256 midstate builtins `(bytes-hmac-sha256-init key)` and `(bytes-hmac-sha256-mac state64 msg)`.
func xaWordHmacKeyedP(hn any, argc any) any {
	if alEqual(hn, "bytes-hmac-sha256-init") {
		return alEqual(argc, 1)
	} else if alEqual(hn, "bytes-hmac-sha256-mac") {
		return alEqual(argc, 2)
	} else {
		return nil
	}
}

// The constant-time Montgomery modular exponentiation builtin `(bytes-modexp-ct base exp mod)`.
func xaWordModexpP(hn any, argc any) any {
	return (alEqual(hn, "bytes-modexp-ct") && alEqual(argc, 3))
}

// Static return type of a wave-2 or wave-3 builtin call (0 when unknown): f64 for the float loads, an f64-vec for
// f64-vec-make, a vec for vec-make, a string for the ASCII case maps and AEAD seals/ECB, a fixnum for XXH32 and the
// XXH64 low word, an int for XXH64, and for the IEEE-754 bit casts an int (`f64->bits`, a BigInt from 2^60 up) or an
// f64 (`bits->f64`).
func xaWordRetType(hn any, argc any) any {
	if (alEqual(argc, 2) && alTruthy(xaWordF64loadP(hn))) {
		return "f64"
	} else if (alEqual(argc, 2) && alEqual(hn, "f64-vec-make")) {
		return "f64-vec"
	} else if (alEqual(argc, 2) && alEqual(hn, "vec-make")) {
		return "vec"
	} else if (alEqual(argc, 2) && alEqual(hn, "bytes-aes128-ecb-block")) {
		return "str"
	} else if (alEqual(argc, 1) && alTruthy(xaWordCaseP(hn))) {
		return "str"
	} else if (alEqual(argc, 4) && alTruthy(xaWordXxhP(hn))) {
		if alEqual(hn, "bytes-xxh64") {
			return "int"
		} else {
			return 1
		}
	} else if (alEqual(argc, 4) &&
		alTruthy(xaStrIn(
			hn,
			"bytes-aes128-gcm-seal",
			"bytes-aes256-gcm-seal",
			"bytes-aes128-gcm-seal-iv",
			"bytes-aes256-gcm-seal-iv",
			"bytes-chacha20-poly1305-seal",
			"bytes-aes256-gcm-siv-seal",
		))) {
		return "str"
	} else if (alEqual(argc, 1) &&
		alTruthy(xaStrIn(hn, "secret-slot-from-bytes", "secret-slot-random", "secret-slot-len"))) {
		return 1
	} else if (alEqual(argc, 2) && alEqual(hn, "secret-slot-concat")) {
		return 1
	} else if (alEqual(argc, 3) && alEqual(hn, "secret-slot-slice")) {
		return 1
	} else if (alEqual(argc, 5) && alEqual(hn, "secret-slot-aead-seal")) {
		return "str"
	} else if (alEqual(argc, 7) && alEqual(hn, "secret-slot-aead-seal-into")) {
		return "u8-vec"
	} else if (alEqual(argc, 7) && alEqual(hn, "secret-slot-aead-open-into")) {
		return "opt:u8-vec"
	} else if (alEqual(argc, 7) && alEqual(hn, "i32-vec-argon2-fill-block")) {
		return "i32-vec"
	} else if (alEqual(argc, 3) && alEqual(hn, "secret-slot-hmac-into")) {
		return 1
	} else if (alEqual(argc, 4) && alEqual(hn, "secret-slot-hkdf-expand")) {
		return 1
	} else if (alEqual(argc, 3) && alEqual(hn, "secret-slot-hkdf-iv12")) {
		return "str"
	} else if (alEqual(argc, 2) && alEqual(hn, "secret-slot-aes128-ecb")) {
		return "str"
	} else if (alEqual(argc, 1) && alEqual(hn, "f64->bits")) {
		return "int"
	} else if (alEqual(argc, 1) && alTruthy(xaStrIn(hn, "bits->f64", "f16-bits->f32"))) {
		return "f64"
	} else if (alEqual(argc, 1) && alEqual(hn, "f32->f16-bits")) {
		return 1
	} else if (alEqual(argc, 3) && alTruthy(xaStrIn(hn, "f64-fma", "f32-fma"))) {
		return "f64"
	} else if alTruthy(xaWordKeccakP(hn, argc)) {
		return "str"
	} else if (alEqual(argc, 1) && alTruthy(xaWordSha512P(hn))) {
		return "str"
	} else if alTruthy(xaWordBlake2bP(hn, argc)) {
		return "str"
	} else if alTruthy(xaWordSha1P(hn, argc)) {
		return "str"
	} else if alTruthy(xaWordHmacKeyedP(hn, argc)) {
		return "str"
	} else if alTruthy(xaWordModexpP(hn, argc)) {
		return "str"
	} else if (alEqual(argc, 4) && alTruthy(xaStrIn(hn, "i64-vec-ntt", "i64-vec-pqmul", "i64-vec-ecc"))) {
		return "i64-vec"
	} else if ((alEqual(argc, 4) &&
			alTruthy(xaStrIn(hn, "crc32-ieee-str", "crc32-ieee-u8-vec", "adler32-update"))) ||
		(alEqual(argc, 3) && alEqual(hn, "adler32-combine"))) {
		return 1
	} else {
		return 0
	}
}

// Static argument type of a wave-2 or wave-3 builtin call (0 = any): the loads take a string and an integer
// offset, f64-vec-make an integer count and any number, vec-make an integer count and any fill, the ASCII case maps
// and AEAD builtins take strings, the range hashes a string, two fixnum bounds and an exact integer seed, and
// `bits->f64` an exact integer (`f64->bits` is typed with the other unary f64 builtins in xa_comp_types.aln).
func xaWordArgType(hn any, argc any, idx any) any {
	if (alEqual(argc, 2) && alTruthy(xaWordF64loadP(hn))) {
		if alEqual(idx, 0) {
			return "str"
		} else {
			return 1
		}
	} else if (alEqual(argc, 2) && alTruthy(xaStrIn(hn, "f64-vec-make", "vec-make"))) {
		if alEqual(idx, 0) {
			return 1
		} else {
			return 0
		}
	} else if (alEqual(argc, 2) && alEqual(hn, "bytes-aes128-ecb-block")) {
		return "str"
	} else if (alEqual(argc, 1) && alTruthy(xaWordCaseP(hn))) {
		return "str"
	} else if (alEqual(argc, 4) && alTruthy(xaWordXxhP(hn))) {
		if alEqual(idx, 0) {
			return "str"
		} else if alEqual(idx, 3) {
			return "int"
		} else {
			return 1
		}
	} else if (alEqual(argc, 4) && alTruthy(xaWordAead4P(hn))) {
		return "str"
	} else if (alEqual(argc, 1) && alEqual(hn, "secret-slot-from-bytes")) {
		return "str"
	} else if (alEqual(argc, 1) &&
		alTruthy(xaStrIn(hn, "secret-slot-random", "secret-slot-len", "secret-slot-live-p", "secret-slot-wipe!"))) {
		return 1
	} else if (alEqual(argc, 2) && alEqual(hn, "secret-slot-concat")) {
		return 1
	} else if (alEqual(argc, 3) && alEqual(hn, "secret-slot-slice")) {
		return 1
	} else if (alEqual(argc, 5) && alTruthy(xaStrIn(hn, "secret-slot-aead-seal", "secret-slot-aead-open"))) {
		if (idx < 2) {
			return 1
		} else {
			return "str"
		}
	} else if (alEqual(argc, 7) &&
		alTruthy(xaStrIn(hn, "secret-slot-aead-seal-into", "secret-slot-aead-open-into"))) {
		if (alEqual(idx, 0) || alEqual(idx, 5)) {
			return "u8-vec"
		} else if (alEqual(idx, 3) || alEqual(idx, 4)) {
			return "str"
		} else {
			return 1
		}
	} else if (alEqual(argc, 7) && alEqual(hn, "i32-vec-argon2-fill-block")) {
		if alEqual(idx, 0) {
			return "i32-vec"
		} else if (alEqual(idx, 2) || alEqual(idx, 4)) {
			return 0
		} else {
			return 1
		}
	} else if (alEqual(argc, 3) && alTruthy(xaStrIn(hn, "secret-slot-hmac-into", "secret-slot-hkdf-iv12"))) {
		if (idx < 2) {
			return 1
		} else {
			return "str"
		}
	} else if (alEqual(argc, 4) && alEqual(hn, "secret-slot-hkdf-expand")) {
		if alEqual(idx, 2) {
			return "str"
		} else {
			return 1
		}
	} else if (alEqual(argc, 2) && alEqual(hn, "secret-slot-aes128-ecb")) {
		if alEqual(idx, 0) {
			return 1
		} else {
			return "str"
		}
	} else if (alEqual(argc, 2) && alEqual(hn, "secret-slot-ct-eq")) {
		return 1
	} else if (alEqual(argc, 1) && alTruthy(xaStrIn(hn, "bits->f64", "f16-bits->f32"))) {
		return "int"
	} else if alTruthy(xaWordKeccakP(hn, argc)) {
		if alEqual(idx, 0) {
			return "str"
		} else {
			return 1
		}
	} else if (alEqual(argc, 1) && alTruthy(xaWordSha512P(hn))) {
		return "str"
	} else if alTruthy(xaWordBlake2bP(hn, argc)) {
		if alEqual(idx, 1) {
			return 1
		} else {
			return "str"
		}
	} else if alTruthy(xaWordSha1P(hn, argc)) {
		return "str"
	} else if alTruthy(xaWordHmacKeyedP(hn, argc)) {
		return "str"
	} else if alTruthy(xaWordModexpP(hn, argc)) {
		return "str"
	} else if (alEqual(argc, 4) && alEqual(hn, "i64-vec-ntt")) {
		if alEqual(idx, 0) {
			return "i64-vec"
		} else {
			return 1
		}
	} else if (alEqual(argc, 4) && alEqual(hn, "i64-vec-pqmul")) {
		if (idx < 3) {
			return "i64-vec"
		} else {
			return 1
		}
	} else if (alEqual(argc, 4) && alEqual(hn, "i64-vec-ecc")) {
		if alEqual(idx, 0) {
			return "i64-vec"
		} else if alEqual(idx, 1) {
			return "str"
		} else {
			return 1
		}
	} else if (alEqual(argc, 4) && alEqual(hn, "crc32-ieee-str")) {
		if alEqual(idx, 1) {
			return "str"
		} else {
			return 1
		}
	} else if (alEqual(argc, 4) && alEqual(hn, "crc32-ieee-u8-vec")) {
		if alEqual(idx, 1) {
			return "u8-vec"
		} else {
			return 1
		}
	} else if (alEqual(argc, 4) && alEqual(hn, "adler32-update")) {
		if alEqual(idx, 1) {
			return 0
		} else {
			return 1
		}
	} else if (alEqual(argc, 3) && alEqual(hn, "adler32-combine")) {
		return 1
	} else {
		return 0
	}
}

// Runtime labels of the float string loads: each returns a boxed f64 that the inline lowering keeps unboxed.
func xaWordRtF64P(rtn any) any {
	return xaStrIn(rtn, "rt_b_bytes_f64_at", "rt_b_bytes_f32_at", "rt_b_bytes_f64be_at")
}

// Runtime labels of the 64-bit bit-manipulation builtins (`i64-popcnt`, `i64-ctz`, `i64-clz`).
func xaWordRtBitopP(rtn any) any {
	return xaStrIn(rtn, "rt_b_i64_popcnt", "rt_b_i64_ctz", "rt_b_i64_clz")
}

// AIR-L opcode for a 64-bit bit-manipulation runtime label, or nil.
func xaWordBitopLop(rtn any) any {
	if alEqual(rtn, "rt_b_i64_popcnt") {
		return "l.popcnt"
	} else if alEqual(rtn, "rt_b_i64_ctz") {
		return "l.ctz"
	} else if alEqual(rtn, "rt_b_i64_clz") {
		return "l.clz"
	} else {
		return nil
	}
}

// Runtime labels of the IEEE-754 bit casts: `rt_b_f64_to_bits` (an exact integer) and `rt_b_bits_to_f64` (an f64).
func xaWordRtBitsP(rtn any) any {
	return xaStrIn(rtn, "rt_b_f64_to_bits", "rt_b_bits_to_f64")
}

// Proven result kind of a wave-2 or wave-3 runtime label for the AIR-H facts and the H-to-L kind map, or nil
// (XXH32 and the XXH64 low word always return a fixnum or raise; `rt_b_bits_to_f64` an f64 or raises; a builder
// routine returns a builder or raises).
func xaWordRtKind(rtn any) any {
	if (alTruthy(xaWordRtF64P(rtn)) || alEqual(rtn, "rt_b_bits_to_f64")) {
		return "f64"
	} else if alEqual(rtn, "rt_b_f64_vec_make") {
		return "f64-vec"
	} else if (alEqual(rtn, "rt_b_vec_make") || alEqual(rtn, "rt_b_list_to_vec")) {
		return "vec"
	} else if alTruthy(xaStrIn(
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
		"rt_b_bytes_keccak_xof4x",
	)) {
		return "string"
	} else if (alTruthy(xaWordRtBitopP(rtn)) ||
		alTruthy(xaStrIn(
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
			"rt_b_secret_slot_hkdf_expand",
		))) {
		return "fix"
	} else if alTruthy(xaStrIn(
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
		"rt_fbip_u8_vec_resample_v16",
	)) {
		return "u8-vec"
	} else if alTruthy(xaStrIn(
		rtn,
		"rt_b_u8_vec_resample_h",
		"rt_fbip_u8_vec_resample_h",
		"rt_b_i32_vec_argon2_fill_block",
		"rt_fbip_i32_vec_argon2_fill_block",
	)) {
		return "i32-vec"
	} else if alTruthy(xaWordStrbufRtP(rtn)) {
		return "strbuf"
	} else {
		return nil
	}
}

// Runtime labels whose every normal return is a string builder: `strbuf-new` and the shared and affine appends and
// clears, each of which validates its builder (or allocates a fresh one) before returning it and raises otherwise.
func xaWordStrbufRtP(rtn any) any {
	return alAnd(
		stringp(rtn),
		func() any {
			return alOr(
				stringEqAt(rtn, 0, "rt_b_strbuf_push_"),
				func() any {
					return alOr(
						stringEqAt(rtn, 0, "rt_fbip_strbuf_push_"),
						func() any {
							return xaStrIn(rtn, "rt_b_strbuf_new", "rt_b_strbuf_clear", "rt_fbip_strbuf_clear")
						},
					)
				},
			)
		},
	)
}

// AIR-H proven `kind` fact of a heap result that xa-air-opt-h-rt-proven-fact does not list itself (vec-make's
// fresh boxed vector, a string builder, or a u8-vec word/copy/fill update), else nil.
func xaWordRtKindFact(rtn any) any {
	k := xaWordRtKind(rtn)
	if (alEqual(k, "vec") || alEqual(k, "strbuf") || alEqual(k, "u8-vec") || alEqual(k, "i32-vec")) {
		return []any{"kind", k}
	} else {
		return nil
	}
}

// Runtime labels of the pure word builtins: they return a fixnum, never allocate and never reach a safepoint.
func xaWordRtFixP(rtn any) any {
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
		"rt_b_u8_vec_u56_at",
	)
}

// Runtime labels whose result is always a fixnum (the AIR-H `fix` fact): the pure word builtins, plus the wave-3
// labels of proven kind `fix` (XXH32 and the XXH64 low word, which raise rather than return anything else).
func xaWordRtFixresP(rtn any) any {
	return alOr(xaWordRtFixP(rtn), func() any { return alEqual(xaWordRtKind(rtn), "fix") })
}

// Runtime calls the word lowering emits that never allocate or reach a safepoint: the pure word builtins, the
// 64-bit bitops, the in-place writability probe of the inline appends, and the hand-assembled AEAD hardware leaves.
func xaWordRtNogcP(rtn any) any {
	return alOr(
		xaWordRtFixP(rtn),
		func() any {
			return alOr(
				xaWordRtBitopP(rtn),
				func() any {
					return alOr(
						alEqual(rtn, "rt_b_i64_bit_raw"),
						func() any {
							return xaStrIn(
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
								"rt_ext_bytes_crc32c",
							)
						},
					)
				},
			)
		},
	)
}

// Runtime labels of the word builtins, their integer and float appends, the float loads, f64-vec-make, vec-make and
// AES-ECB, all of fixed arity two (backend ABI descriptors).
func xaWordRtArity2P(rtn any) any {
	return alOr(
		xaWordRtFixP(rtn),
		func() any {
			return alOr(
				(xaWordPushRtWidth(rtn) > 0),
				func() any {
					return alOr(
						(xaWordPushfRtWidth(rtn) > 0),
						func() any {
							return alOr(
								xaWordRtF64P(rtn),
								func() any {
									return alOr(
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
											"rt_ext_bytes_eq",
										),
										func() any {
											return (alEqual(rtn, "rt_keccak4x_hw") ||
												alEqual(rtn, "rt_keccak1x_hw") ||
												alEqual(rtn, "rt_keccak1x_avx512"))
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Runtime labels taking exactly one argument for the backend ABI descriptors: the ASCII case maps, the IEEE-754 bit
// casts, the 64-bit bitops, the inline FBIP ownership probes (AArch64 calls them; x86-64 expands `rt_w1d_in_nursery`
// and `rt_w1d_vec_writable` inline), the AEAD hardware leaf entrypoints, the SHA-2 builtins and the SHA-512 HW probe.
func xaWordRtArity1P(rtn any) any {
	return alOr(
		xaWordRtBitsP(rtn),
		func() any {
			return alOr(
				xaWordRtBitopP(rtn),
				func() any {
					return alOr(
						alEqual(rtn, "rt_b_i64_bit_raw"),
						func() any {
							return xaStrIn(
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
								"rt_b_secret_slot_wipe",
							)
						},
					)
				},
			)
		},
	)
}

// The `i64-vec-ntt`, `i64-vec-pqmul` and `i64-vec-ecc` runtime labels: the copying `rt_b_` forms and the in-place `rt_fbip_`
// forms, each returning an i64-vec or raising.
func xaWordNttRtP(rtn any) any {
	return xaStrIn(
		rtn,
		"rt_b_i64_vec_ntt",
		"rt_fbip_i64_vec_ntt",
		"rt_b_i64_vec_pqmul",
		"rt_fbip_i64_vec_pqmul",
		"rt_b_i64_vec_ecc",
		"rt_fbip_i64_vec_ecc",
	)
}

// Runtime labels taking exactly three arguments for the backend ABI descriptors: Keccak absorb, BLAKE2b, modexp,
// SecretSlot HMAC/IV12, Adler-32 combine, the IEEE CRC-32 HW leaf, and u8-vec LE word stores.
func xaWordRtArity3P(rtn any) any {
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
		"rt_ext_bytes_eq_str_at",
	)
}

// Runtime labels taking exactly five arguments for the backend ABI descriptors: parameterized BLAKE2b, SecretSlot AEAD,
// u8-vec-copy, and R4 5-arg hardware leaves.
func xaWordRtArity5P(rtn any) any {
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
		"rt_r4_macc_u8_hw",
	)
}

// Runtime labels taking exactly six arguments for the backend ABI descriptors: R4 6-arg builtins and HW leaves.
func xaWordRtArity6P(rtn any) any {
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
		"rt_r4_resample_v16_hw",
	)
}

// Runtime labels taking exactly seven arguments for the backend ABI descriptors: R4 deinterleave/interleave.
func xaWordRtArity7P(rtn any) any {
	return xaStrIn(
		rtn,
		"rt_b_u8_vec_deinterleave",
		"rt_fbip_u8_vec_deinterleave",
		"rt_b_u8_vec_interleave",
		"rt_fbip_u8_vec_interleave",
		"rt_b_i32_vec_argon2_fill_block",
		"rt_fbip_i32_vec_argon2_fill_block",
	)
}

// Runtime labels taking exactly eight arguments for the backend ABI descriptors: R4 8-arg builtins.
func xaWordRtArity8P(rtn any) any {
	return xaStrIn(
		rtn,
		"rt_b_u8_vec_byte_op",
		"rt_fbip_u8_vec_byte_op",
		"rt_b_u8_vec_macc_u8",
		"rt_fbip_u8_vec_macc_u8",
		"rt_b_u8_vec_resample_h",
		"rt_fbip_u8_vec_resample_h",
		"rt_b_u8_vec_resample_v16",
		"rt_fbip_u8_vec_resample_v16",
	)
}

// Runtime labels taking exactly four arguments for the backend ABI descriptors: the range hashes, AEAD seal/open, the
// Keccak sponge, the NTT, the SHA-512 hardware compressor, IEEE CRC-32 / Adler-32 checksums, and u8-vec-fill.
func xaWordRtArity4P(rtn any) any {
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
		"rt_fbip_u8_vec_fill",
	)
}

// True when both backend kits give runtime label `rtn` the fixed arity `n`.
func xaWordAbiArityOkP(rtn any, n any) any {
	return ((xaBeX64RtFixedArity1(rtn) == n) && (xaBeA64RtFixedArity1(rtn) == n))
}

// Backend ABI regression check run by xa-be-x64-selftest: both kits give the range hashes arity 4, the float
// appends arity 2 and the IEEE-754 bit casts arity 1; raises on any mismatch.
func xaWordAbiSelftest() any {
	if (alTruthy(xaWordAbiArityOkP("rt_b_bytes_xxh32", 4)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_bytes_xxh64", 4)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_bytes_xxh64_low", 4)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_strbuf_push_f64", 2)) &&
		alTruthy(xaWordAbiArityOkP("rt_fbip_strbuf_push_f32", 2)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_f64_to_bits", 1)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_bits_to_f64", 1)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_i64_popcnt", 1)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_i64_ctz", 1)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_i64_clz", 1)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_i64_bit_raw", 1)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_bytes_blake2b", 3)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_bytes_blake2b_param", 5)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_bytes_sha1", 1)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_bytes_hmac_sha1", 2)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_bytes_hmac_sha256_init", 1)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_bytes_hmac_sha256_mac", 2)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_bytes_modexp_ct", 3)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_crc32_ieee_str", 4)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_crc32_ieee_u8_vec", 4)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_adler32_update", 4)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_adler32_combine", 3)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_u8_vec_u16_at", 2)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_u8_vec_u32_at", 2)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_u8_vec_u56_at", 2)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_u8_vec_set_u16", 3)) &&
		alTruthy(xaWordAbiArityOkP("rt_fbip_u8_vec_set_u16", 3)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_u8_vec_set_u32", 3)) &&
		alTruthy(xaWordAbiArityOkP("rt_fbip_u8_vec_set_u32", 3)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_u8_vec_set_u56", 3)) &&
		alTruthy(xaWordAbiArityOkP("rt_fbip_u8_vec_set_u56", 3)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_u8_vec_copy", 5)) &&
		alTruthy(xaWordAbiArityOkP("rt_fbip_u8_vec_copy", 5)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_u8_vec_fill", 4)) &&
		alTruthy(xaWordAbiArityOkP("rt_fbip_u8_vec_fill", 4)) &&
		alTruthy(xaWordAbiArityOkP("rt_b_u8_vec_eq_range", 5))) {
		return true
	} else {
		panic("x64 selftest: word builtin runtime arity regression (range hashes 4, float appends 2, bit casts 1)")
	}
}

// Byte width of an append routine (`rt_b_` or `rt_fbip_strbuf_push_uN`), or 0 for any other label.
func xaWordPushRtWidth(rtn any) any {
	if alTruthy(xaStrIn(rtn, "rt_b_strbuf_push_u16", "rt_fbip_strbuf_push_u16")) {
		return 2
	} else if alTruthy(xaStrIn(rtn, "rt_b_strbuf_push_u32", "rt_fbip_strbuf_push_u32")) {
		return 4
	} else if alTruthy(xaStrIn(rtn, "rt_b_strbuf_push_u56", "rt_fbip_strbuf_push_u56")) {
		return 7
	} else if alTruthy(xaStrIn(rtn, "rt_b_strbuf_push_u64", "rt_fbip_strbuf_push_u64")) {
		return 8
	} else {
		return 0
	}
}

// Byte width of a float append routine (`rt_b_` or `rt_fbip_strbuf_push_f64` / `_f32`), or 0 for any other label.
func xaWordPushfRtWidth(rtn any) any {
	if alTruthy(xaStrIn(rtn, "rt_b_strbuf_push_f64", "rt_fbip_strbuf_push_f64")) {
		return 8
	} else if alTruthy(xaStrIn(rtn, "rt_b_strbuf_push_f32", "rt_fbip_strbuf_push_f32")) {
		return 4
	} else {
		return 0
	}
}

// Byte width of an inline u8-vec little-endian word load (`rt_b_u8_vec_u{16,32,56}_at`), or 0.
func xaWordU8loadWidth(rtn any) any {
	if alEqual(rtn, "rt_b_u8_vec_u16_at") {
		return 2
	} else if alEqual(rtn, "rt_b_u8_vec_u32_at") {
		return 4
	} else if alEqual(rtn, "rt_b_u8_vec_u56_at") {
		return 7
	} else {
		return 0
	}
}

// Byte width of an affine inline u8-vec little-endian word store (`rt_fbip_u8_vec_set_u{16,32,56}`), or 0.
func xaWordU8setWidth(rtn any) any {
	if alEqual(rtn, "rt_fbip_u8_vec_set_u16") {
		return 2
	} else if alEqual(rtn, "rt_fbip_u8_vec_set_u32") {
		return 4
	} else if alEqual(rtn, "rt_fbip_u8_vec_set_u56") {
		return 7
	} else {
		return 0
	}
}

// Load kind of a string word read routine for xa-air-h2l-emit-str-word, or nil for any other label. The 64-bit
// loads (`i64s` signed, `u64` unsigned) return a BigInt for a word outside the fixnum range.
func xaWordLoadRtKind(rtn any) any {
	if alEqual(rtn, "rt_b_bytes_u32_at") {
		return "i32"
	} else if alEqual(rtn, "rt_b_bytes_u16_at") {
		return "i16"
	} else if alEqual(rtn, "rt_b_bytes_u56_at") {
		return "u56"
	} else if alEqual(rtn, "rt_b_bytes_u16be_at") {
		return "be16"
	} else if alEqual(rtn, "rt_b_bytes_u32be_at") {
		return "be32"
	} else if alEqual(rtn, "rt_b_bytes_i64_at") {
		return "i64s"
	} else if alEqual(rtn, "rt_b_bytes_u64_at") {
		return "u64"
	} else {
		return nil
	}
}

// Selects the word builtin `call.rt` sites lowered inline by xa-air-h2l-word-emit: a word load on a proven string,
// a u8-vec LE word load, an affine integer or float append (`rt_fbip_strbuf_push_uN`, `_f64`, `_f32`) and `fxmulhi`,
// each with two tagged `val` arguments.
func xaAirH2lWordP(cname any, args any, origArgs any, ak1 any, kmap any, valtbl any, dst any) any {
	return alAnd(
		(xaListLen(args) == 3),
		func() any {
			return alAnd(
				alEqual(xaAirVOpType(nth(1, args), valtbl), "val"),
				func() any {
					return alAnd(
						alEqual(xaAirVOpType(nth(2, args), valtbl), "val"),
						func() any {
							return func() any {
								if (!(xaWordLoadRtKind(cname) == nil)) {
									return xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "string")
								} else if (xaWordU8loadWidth(cname) > 0) {
									return ((!(dst == nil)) && alEq(xaAirVOpTag(nth(1, args)), alSym("var")))
								} else if alEqual(cname, "rt_b_fxmulhi") {
									return (!(dst == nil))
								} else if (xaWordPushRtWidth(cname) > 0) {
									return alAnd(
										stringEqAt(cname, 0, "rt_fbip_"),
										func() any {
											return ((!(dst == nil)) && alEq(xaAirVOpTag(nth(1, args)), alSym("var")))
										},
									)
								} else if (xaWordPushfRtWidth(cname) > 0) {
									return xaAirH2lWordPushfP(cname, args, valtbl, dst)
								} else {
									return nil
								}
							}()
						},
					)
				},
			)
		},
	)
}

// Selects the affine float appends lowered inline (`rt_fbip_strbuf_push_f64` / `_f32` on a named builder, with two
// tagged arguments and a destination). The H-to-L box-elision scan applies the same test, since such a site reads
// its value from `f64-unbox-map` when the producer's box was elided.
func xaAirH2lWordPushfP(cname any, args any, valtbl any, dst any) any {
	return alAnd(
		stringEqAt(cname, 0, "rt_fbip_"),
		func() any {
			return ((xaWordPushfRtWidth(cname) > 0) &&
				(xaListLen(args) == 3) &&
				(!(dst == nil)) &&
				alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
				alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
				alEqual(xaAirVOpType(nth(2, args), valtbl), "val"))
		},
	)
}

// Lowers a call accepted by xa-air-h2l-word-p. A constant or proven-fixnum operand drops its tag check.
func xaAirH2lWordEmit(cname any, args any, origArgs any, ak1 any, ak2 any, kmap any, valtbl any, blocks any, dst any, st any) any {
	a1 := nth(1, args)
	a2 := nth(2, args)
	c2 := xaAirH2lConstFixnum(a2, valtbl, blocks)
	kf2 := alOr(
		alEqual(ak2, "fix"),
		func() any {
			return alOr(
				xaAirH2lOpIsKindP(a2, kmap, "fix"),
				func() any {
					return xaAirH2lOpKnownFixP(a2, valtbl, blocks)
				},
			)
		},
	)
	lk := xaWordLoadRtKind(cname)
	u8w := xaWordU8loadWidth(cname)
	if (!(lk == nil)) {
		ck := xaAirH2lConstNonnegIdx(a2, nil, c2, 268435450)
		return xaAirH2lEmitStrWord(a1, a2, nil, true, kf2, ck, lk, cname, dst, st)
	} else if (u8w > 0) {
		ck := xaAirH2lConstNonnegIdx(a2, nil, c2, 268435450)
		kv := xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "u8-vec")
		return xaAirH2lWordEmitU8load(a1, a2, kv, kf2, ck, u8w, cname, dst, st)
	} else if alEqual(cname, "rt_b_fxmulhi") {
		c1 := xaAirH2lConstFixnum(a1, valtbl, blocks)
		return xaAirH2lWordEmitMulhi(
			a1,
			a2,
			alOr(
				(!(c1 == nil)),
				func() any {
					return xaAirH2lArgFixP(1, ak1, origArgs, args, kmap, valtbl, blocks)
				},
			),
			alOr((!(c2 == nil)), func() any { return kf2 }),
			c1,
			c2,
			dst,
			st,
		)
	} else if (xaWordPushfRtWidth(cname) > 0) {
		return xaAirH2lWordEmitPush(
			args,
			xaWordPushfRtWidth(cname),
			xaAirH2lArgKindP(2, ak2, origArgs, args, kmap, "f64"),
			true,
			xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "strbuf"),
			dst,
			st,
		)
	} else {
		return xaAirH2lWordEmitPush(
			args,
			xaWordPushRtWidth(cname),
			kf2,
			nil,
			xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "strbuf"),
			dst,
			st,
		)
	}
}

// `fxmulhi`: the signed high word of the tagged product is floor(a * b / 2^58); doubling it and clearing the low
// three bits gives the tagged floor(a * b / 2^60), wrapping only for a = b = -2^60. The final `and -8` (not the
// equal `(H & -4) << 1`) lets alien-ir-verify prove a tagged fixnum live across safepoints. Non-fixnums trap.
func xaAirH2lWordEmitMulhi(aOp any, bOp any, aFix any, bFix any, aConst any, bConst any, dst any, st any) any {
	gr := xaAirH2lGuardFx2(aOp, bOp, aFix, bFix, aConst, bConst, st)
	hr := xaAirH2lEmitFresh("i64", "l.mulh", []any{nth(0, gr), nth(1, gr)}, nth(2, gr))
	sr := xaAirH2lEmitFresh(
		"i64",
		"l.shl",
		[]any{[]any{alSym("var"), alHead(hr)}, []any{alSym("imm-i"), 1}},
		alTail(hr),
	)
	mr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(sr)}, []any{alSym("imm-i"), -8}},
		alTail(sr),
	)
	return xaAirH2lEmitDst(
		dst,
		"val",
		"l.fix.word",
		[]any{[]any{alSym("var"), alHead(mr)}},
		[]any{[]any{"tag0", true}},
		alTail(mr),
	)
}

// Continue in a fresh block when the `b1` comparison `cmp` holds, else branch to `fail`.
func xaAirH2lWordGuard(cmp any, args any, fail any, src any, st any) any {
	test := xaAirH2lEmitFresh("b1", cmp, args, st)
	next := xaAirH2lFreshBlk(alTail(test))
	__th_1 := alTail(next)
	__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(test), alHead(next), nil, fail, nil, src), __th_1)
	return xaAirH2lOpenBlk(alHead(next), nil, nil, __th_2)
}

// In-place ownership guard of the inline FBIP fast paths for a tagged heap object `v-op` (a string builder; the
// packed-vector setters emit the same probe): `rt_w1d_vec_writable` on its base address, the nursery or current
// arena, or old space outside arenas and the sandbox, exactly the test the runtime FBIP routines and
// `rt_w1d_strbuf_writable` apply, so large builders stay inline (x86-64 expands the probe without a call). Returns
// the state in the block where `v-op` may be updated in place; a frozen, arena-foreign or sandboxed object
// branches to `fail`.
func xaAirH2lWordOwnerGuard(vOp any, fail any, src any, st any) any {
	vw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{vOp}, st)
	obj := xaAirH2lEmitFresh(
		"i64",
		"l.sub",
		[]any{[]any{alSym("var"), alHead(vw)}, []any{alSym("imm-i"), 5}},
		alTail(vw),
	)
	own := xaAirH2lEmitFresh(
		"i64",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_w1d_vec_writable"}, []any{alSym("var"), alHead(obj)}},
		alTail(obj),
	)
	return xaAirH2lWordGuard(
		"l.ne",
		[]any{[]any{alSym("var"), alHead(own)}, []any{alSym("imm-i"), 0}},
		fail,
		src,
		alTail(own),
	)
}

// Store the low `k` bytes of raw word `raw` at the builder's length `n`: one exact-width store for 2, 4 or 8 bytes,
// one 8-byte store for 7 (the guard reserved 8 bytes; the extra byte lies past the new length and is never read).
func xaAirH2lWordPushStore(sbOp any, nOp any, rawOp any, k any, st any) any {
	sty := func() any {
		if (k == 2) {
			return "i16"
		} else if (k == 4) {
			return "i32"
		} else {
			return "i64"
		}
	}()
	vr := func() any {
		if alEqual(sty, "i64") {
			return alCons(rawOp, st)
		} else {
			tr := xaAirH2lEmitFresh(sty, "l.trunc", []any{[]any{alSym("imm-type"), sty}, rawOp}, st)
			return alCons([]any{alSym("var"), alHead(tr)}, alTail(tr))
		}
	}()
	return xaAirH2lEmitFacts(
		nil,
		"l.storex",
		[]any{
			[]any{alSym("imm-type"), sty},
			sbOp,
			nOp,
			[]any{alSym("imm-i"), 1},
			[]any{alSym("imm-i"), 19},
			alHead(vr),
		},
		nil,
		nil,
		alTail(vr),
	)
}

// Inline an affine strbuf integer or float append into a writable builder with room for the store
// (xa-air-h2l-word-owner-guard: the nursery or current arena, or old space outside arenas, so large builders stay
// inline): length and capacity loads, the store and a length bump. Sandbox mode 2, a non-builder, a frozen or short
// builder and a value outside the inline case (a non-fixnum for the integer appends, BigInts included; anything but
// an f64 for the float appends, integers included) branch to the cold `rt_fbip_strbuf_push_*` routine, which owns
// those cases. `kf` proves the value a fixnum (integer) or an f64 (`float`), and `ksb` the builder (its tag and
// subtag guards are skipped). The value check comes first, so the sandbox check heads the checks the writable-flag
// pass (xa-air-opt-pwf-fn) elides.
func xaAirH2lWordEmitPush(args any, k any, kf any, float any, ksb any, dst any, st any) any {
	sbOp := nth(1, args)
	xOp := nth(2, args)
	uv := func() any { if alTruthy(float) { return xaAirH2lLookupUnboxedF64(xOp, st) }; return nil }()
	src := xaAirH2lStSrc(st)
	slow := xaAirH2lFreshBlk(st)
	fail := alHead(slow)
	join := xaAirH2lFreshBlk(alTail(slow))
	xr := xaAirH2lWordPushVal(xOp, float, kf, fail, src, alTail(join))
	sbm := xaAirH2lEmitFresh(
		"i64",
		"l.tc.load",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("imm-sym"), "sandbox"}},
		alTail(xr),
	)
	s0 := xaAirH2lWordGuard(
		"l.ne",
		[]any{[]any{alSym("var"), alHead(sbm)}, []any{alSym("imm-i"), 2}},
		fail,
		src,
		alTail(sbm),
	)
	s1 := func() any { if alTruthy(ksb) { return s0 }; return xaAirH2lEmitSubtagGuard(sbOp, 208, fail, src, s0) }()
	s3 := xaAirH2lWordOwnerGuard(sbOp, fail, src, s1)
	nr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, sbOp, []any{alSym("imm-i"), 3}},
		s3,
	)
	capr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, sbOp, []any{alSym("imm-i"), 11}},
		alTail(nr),
	)
	endr := xaAirH2lEmitFresh(
		"i64",
		"l.add",
		[]any{
			[]any{alSym("var"), alHead(nr)},
			[]any{alSym("imm-i"), func() any { if (k == 7) { return 8 }; return k }()},
		},
		alTail(capr),
	)
	s4 := xaAirH2lWordGuard(
		"l.ule",
		[]any{[]any{alSym("var"), alHead(endr)}, []any{alSym("var"), alHead(capr)}},
		fail,
		src,
		alTail(endr),
	)
	rw := xaAirH2lWordPushRaw(
		xOp,
		func() any { if alTruthy(float) { return k }; return 0 }(),
		alHead(xr),
		s4,
	)
	s5 := xaAirH2lWordPushStore(sbOp, []any{alSym("var"), alHead(nr)}, alHead(rw), k, alTail(rw))
	n1 := xaAirH2lEmitFresh(
		"i64",
		"l.add",
		[]any{[]any{alSym("var"), alHead(nr)}, []any{alSym("imm-i"), k}},
		s5,
	)
	s6 := xaAirH2lEmitFacts(
		nil,
		"l.store",
		[]any{
			[]any{alSym("imm-type"), "i64"},
			sbOp,
			[]any{alSym("imm-i"), 3},
			[]any{alSym("var"), alHead(n1)},
		},
		nil,
		nil,
		alTail(n1),
	)
	s7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(join), []any{xaAirVOpArg1(sbOp)}, src), s6)
	s8 := xaAirH2lOpenBlk(fail, nil, []any{"cold"}, s7)
	ret := xaAirH2lWordPushCold(args, uv, s8)
	s9 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(join), []any{alHead(ret)}, src), alTail(ret))
	return xaAirH2lOpenBlk(alHead(join), []any{[]any{dst, "val", nil}}, nil, s9)
}

// Value check of an inline append, as `(f64-var . state)`: the fixnum tag guard of an integer append (skipped when
// `kf` proves it; no f64), or the unboxed f64 of a float append (the elided box's value, a proven f64's payload or a
// checked f64 box; anything else, an integer included, branches to `fail`).
func xaAirH2lWordPushVal(xOp any, float any, kf any, fail any, src any, st any) any {
	if alTruthy(float) {
		return xaAirH2lUnboxF64Chk(xOp, kf, fail, src, st)
	} else if alTruthy(kf) {
		return alCons(nil, st)
	} else {
		return alCons(nil, xaAirH2lEmitFixGuard(xOp, fail, src, st))
	}
}

// Raw little-endian word an inline append stores, as `(operand . state)`: the untagged fixnum `x-op` (`fk` 0), the
// bits of the f64 `fv` (`fk` 8), or the zero-extended bits of its single rounding (`fk` 4, like f32-vec-set).
func xaAirH2lWordPushRaw(xOp any, fk any, fv any, st any) any {
	if (fk == 8) {
		b := xaAirH2lEmitFresh(
			"i64",
			"l.bitcast",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), fv}},
			st,
		)
		return alCons([]any{alSym("var"), alHead(b)}, alTail(b))
	} else if (fk == 4) {
		c := xaAirH2lEmitFresh("f32", "l.cvt.f32.f64", []any{[]any{alSym("var"), fv}}, st)
		b := xaAirH2lEmitFresh(
			"i32",
			"l.bitcast",
			[]any{[]any{alSym("imm-type"), "i32"}, []any{alSym("var"), alHead(c)}},
			alTail(c),
		)
		z := xaAirH2lEmitFresh(
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(b)}},
			alTail(b),
		)
		return alCons([]any{alSym("var"), alHead(z)}, alTail(z))
	} else {
		xw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, st)
		raw := xaAirH2lEmitFresh(
			"i64",
			"l.sar",
			[]any{[]any{alSym("var"), alHead(xw)}, []any{alSym("imm-i"), 3}},
			alTail(xw),
		)
		return alCons([]any{alSym("var"), alHead(raw)}, alTail(raw))
	}
}

// Cold call of an inline append: the original runtime call, re-boxing an elided f64 operand from its unboxed value
// `uv` (nil when the operand is an ordinary tagged value).
func xaAirH2lWordPushCold(args any, uv any, st any) any {
	if (uv == nil) {
		return xaAirH2lEmitFresh("val", "call.rt", args, st)
	} else {
		bx := xaAirH2lBoxF64To(uv, nil, nil, nil, st)
		return xaAirH2lEmitFresh(
			"val",
			"call.rt",
			[]any{nth(0, args), nth(1, args), []any{alSym("var"), alHead(bx)}},
			alTail(bx),
		)
	}
}

// Bytes spanned by a string word load kind (see xa-air-h2l-emit-str-word).
func xaAirH2lWordSpan(ty any) any {
	if alEqual(ty, "i8") {
		return 1
	} else if alTruthy(xaStrIn(ty, "i16", "be16")) {
		return 2
	} else if alEqual(ty, "u56") {
		return 7
	} else if alTruthy(xaStrIn(ty, "i64s", "u64")) {
		return 8
	} else {
		return 4
	}
}

// `(memory-type . payload-displacement)` of a string word load kind. The payload starts at +14 from the tagged
// pointer; `be16` reads the 32-bit word ending at offset + 2 and `u56` the 64-bit word ending at offset + 7, so
// neither touches a byte past the string (both stay inside the length word at offset 0).
func xaAirH2lWordMem(ty any) any {
	if alEqual(ty, "u56") {
		return alCons("i64", 13)
	} else if alEqual(ty, "be16") {
		return alCons("i32", 12)
	} else if alEqual(ty, "be32") {
		return alCons("i32", 14)
	} else if alTruthy(xaStrIn(ty, "i64s", "u64")) {
		return alCons("i64", 14)
	} else {
		return alCons(ty, 14)
	}
}

// Turn the loaded `mty` word `wv` into the zero-extended unsigned value of load kind `ty` (the 64-bit kinds keep
// the whole word): `(var . state)`.
func xaAirH2lWordValue(ty any, mty any, wv any, st any) any {
	if alTruthy(xaStrIn(ty, "i64s", "u64")) {
		return alCons(wv, st)
	} else if alEqual(ty, "u56") {
		return xaAirH2lEmitFresh("i64", "l.shr", []any{[]any{alSym("var"), wv}, []any{alSym("imm-i"), 8}}, st)
	} else if alTruthy(xaStrIn(ty, "be16", "be32")) {
		sw := xaAirH2lEmitFresh(mty, "l.bswap", []any{[]any{alSym("var"), wv}}, st)
		zr := xaAirH2lEmitFresh(
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(sw)}},
			alTail(sw),
		)
		if alEqual(ty, "be32") {
			return zr
		} else {
			return xaAirH2lEmitFresh(
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(zr)}, []any{alSym("imm-i"), 65535}},
				alTail(zr),
			)
		}
	} else {
		return xaAirH2lEmitFresh(
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), wv}},
			st,
		)
	}
}

// Emit the string tag and fixnum index checks of a word load (each skipped when proven) and return the state
// positioned in the block where both passed; a failed check branches to `sblk`.
func xaAirH2lWordStrGuards(sOp any, idxOp any, knownStr any, idxKnown any, sblk any, src any, st1 any) any {
	if (alTruthy(knownStr) && alTruthy(idxKnown)) {
		return st1
	} else if alTruthy(knownStr) {
		brl := xaAirH2lFreshBlk(st1)
		lblk := alHead(brl)
		wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, alTail(brl))
		itr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 7}},
			alTail(wir),
		)
		ifr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(itr)}, []any{alSym("imm-i"), 0}},
			alTail(itr),
		)
		s0 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ifr), lblk, nil, sblk, nil, src), alTail(ifr))
		return xaAirH2lOpenBlk(lblk, nil, nil, s0)
	} else {
		brl := xaAirH2lFreshBlk(st1)
		lblk := alHead(brl)
		wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{sOp}, alTail(brl))
		tgr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
			alTail(wr),
		)
		i2r := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 2}},
			alTail(tgr),
		)
		s0 := func() any {
			if alTruthy(idxKnown) {
				return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i2r), lblk, nil, sblk, nil, src), alTail(i2r))
			} else {
				brix := xaAirH2lFreshBlk(alTail(i2r))
				ixblk := alHead(brix)
				s0a := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i2r), ixblk, nil, sblk, nil, src), alTail(brix))
				s0b := xaAirH2lOpenBlk(ixblk, nil, nil, s0a)
				wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, s0b)
				itr := xaAirH2lEmitFresh(
					"i64",
					"l.and",
					[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 7}},
					alTail(wir),
				)
				ifr := xaAirH2lEmitFresh(
					"b1",
					"l.eq",
					[]any{[]any{alSym("var"), alHead(itr)}, []any{alSym("imm-i"), 0}},
					alTail(itr),
				)
				return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ifr), lblk, nil, sblk, nil, src), alTail(ifr))
			}
		}()
		return xaAirH2lOpenBlk(lblk, nil, nil, s0)
	}
}

// The 64-bit loads keep only fixnum-range words inline, `raw` being the loaded word and `sh` its tagged shift:
// `i64s` when shifting the tag back out restores the signed word, `u64` when the top four bits are clear. Any other
// word branches to `sblk`, whose runtime call boxes the exact BigInt. Every narrower kind fits and passes `st` on.
func xaAirH2lWordFixCheck(ty any, raw any, sh any, sblk any, src any, st any) any {
	if alEqual(ty, "i64s") {
		back := xaAirH2lEmitFresh("i64", "l.sar", []any{[]any{alSym("var"), sh}, []any{alSym("imm-i"), 3}}, st)
		return xaAirH2lWordGuard(
			"l.eq",
			[]any{[]any{alSym("var"), alHead(back)}, []any{alSym("var"), raw}},
			sblk,
			src,
			alTail(back),
		)
	} else if alEqual(ty, "u64") {
		top := xaAirH2lEmitFresh(
			"i64",
			"l.shr",
			[]any{[]any{alSym("var"), raw}, []any{alSym("imm-i"), 60}},
			st,
		)
		return xaAirH2lWordGuard(
			"l.eq",
			[]any{[]any{alSym("var"), alHead(top)}, []any{alSym("imm-i"), 0}},
			sblk,
			src,
			alTail(top),
		)
	} else {
		return st
	}
}

// Checked inline string read (`ty` "i8" for `byte`/`char-code-at`, else a word load) into a fixnum `dst`: a bad index
// reaches the shared `bounds` trap and a failed guard re-runs `rtn`, so the hot path keeps no call and no join (a
// 64-bit word outside the fixnum range joins from a cold `rtn` call that returns the exact BigInt).
func xaAirH2lEmitStrWord(sOp any, idxOp any, isI64Idx any, knownStr any, knownFixIdx any, constK any, ty any, rtn any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	hasConstK := (!(constK == nil))
	span := xaAirH2lWordSpan(ty)
	mem := xaAirH2lWordMem(ty)
	idxKnown := alOr(isI64Idx, func() any { return alOr(knownFixIdx, func() any { return hasConstK }) })
	brg := xaAirH2lFreshBlk(st)
	brt := xaAirH2lEnsureTypeTrapBlk("bounds", src, alTail(brg))
	st4 := xaAirH2lWordStrGuards(sOp, idxOp, knownStr, idxKnown, alHead(brg), src, alTail(brt))
	uir := xaAirH2lWordRawIdx(idxOp, isI64Idx, constK, st4)
	lr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, sOp, []any{alSym("imm-i"), 6}},
		alTail(uir),
	)
	cr := xaAirH2lWordBoundsTr(
		alHead(uir),
		alHead(lr),
		span,
		((span == 1) && (!alTruthy(hasConstK))),
		alHead(brt),
		src,
		alTail(lr),
	)
	st5 := func() any {
		__th_1 := alTail(alTail(cr))
		__th_2 := xaAirH2lFinishLocalTrapBlk("bounds", alHead(brt), src, __th_1)
		return xaAirH2lWordGuardTrap(
			alAnd(knownStr, func() any { return idxKnown }),
			alHead(brg),
			sOp,
			idxOp,
			isI64Idx,
			rtn,
			src,
			__th_2,
		)
	}()
	st6 := xaAirH2lOpenBlk(
		alHead(cr),
		func() any { if (nth(1, cr) == nil) { return nil }; return []any{[]any{nth(1, cr), "i64", nil}} }(),
		nil,
		st5,
	)
	uiOp := func() any { if (nth(1, cr) == nil) { return alHead(uir) }; return []any{alSym("var"), nth(1, cr)} }()
	b8r := func() any {
		if alTruthy(hasConstK) {
			return xaAirH2lEmitFresh(
				alHead(mem),
				"l.load",
				[]any{[]any{alSym("imm-type"), alHead(mem)}, sOp, []any{alSym("imm-i"), (alTail(mem) + constK)}},
				st6,
			)
		} else {
			return xaAirH2lEmitFresh(
				alHead(mem),
				"l.loadx",
				[]any{
					[]any{alSym("imm-type"), alHead(mem)},
					sOp,
					uiOp,
					[]any{alSym("imm-i"), 1},
					[]any{alSym("imm-i"), alTail(mem)},
				},
				st6,
			)
		}
	}()
	zr := xaAirH2lWordValue(ty, alHead(mem), alHead(b8r), alTail(b8r))
	shr := xaAirH2lEmitFresh(
		"i64",
		"l.shl",
		[]any{[]any{alSym("var"), alHead(zr)}, []any{alSym("imm-i"), 3}},
		alTail(zr),
	)
	if alTruthy(xaStrIn(ty, "i64s", "u64")) {
		return xaAirH2lWordEmitWide(
			ty,
			alHead(zr),
			alHead(shr),
			sOp,
			idxOp,
			isI64Idx,
			rtn,
			dst,
			src,
			alTail(shr),
		)
	} else {
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(shr)}},
			[]any{[]any{"tag0", true}},
			alTail(shr),
		)
	}
}

// Tags the 64-bit word `raw` (tagged shift `sh`) into `dst` when it fits a fixnum (xa-air-h2l-word-fix-check); any
// other word joins from a cold `rtn` call on the original operands, which returns the exact BigInt.
func xaAirH2lWordEmitWide(ty any, raw any, sh any, sOp any, idxOp any, isI64Idx any, rtn any, dst any, src any, st any) any {
	brs := xaAirH2lFreshBlk(st)
	sblk := alHead(brs)
	brj := xaAirH2lFreshBlk(alTail(brs))
	jblk := alHead(brj)
	stf := xaAirH2lWordFixCheck(ty, raw, sh, sblk, src, alTail(brj))
	fwr := xaAirH2lEmitFreshAttrs(
		"val",
		"l.fix.word",
		[]any{[]any{alSym("var"), sh}},
		[]any{[]any{"tag0", true}},
		stf,
	)
	st7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr)}, src), alTail(fwr))
	st8 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st7)
	boxr := func() any { if alTruthy(isI64Idx) { return xaAirH2lBoxI64Idx(idxOp, st8) }; return alCons(idxOp, st8) }()
	svr := xaAirH2lEmitFresh(
		"val",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), rtn}, sOp, alHead(boxr)},
		alTail(boxr),
	)
	st9 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
	return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st9)
}

// Check untagged `ui-op` (first byte, then a word's last) against length `n` into a fresh load block, else `tblk`;
// `rebase` re-enters a negative index plus `n` from a cold block. Returns `(load-blk index-param-or-nil . st)`.
func xaAirH2lWordBoundsTr(uiOp any, n any, span any, rebase any, tblk any, src any, st any) any {
	brl := xaAirH2lFreshBlk(st)
	pr := func() any { if alTruthy(rebase) { return xaAirH2lFreshVal(alTail(brl)) }; return alCons(nil, alTail(brl)) }()
	st1 := func() any {
		if (alTruthy(rebase) && (!(alEq(xaAirVOpTag(uiOp), alSym("var"))))) {
			ar := xaAirH2lEmitFresh("i64", "l.add", []any{[]any{alSym("var"), n}, uiOp}, alTail(pr))
			c2 := xaAirH2lEmitFresh(
				"b1",
				"l.ult",
				[]any{[]any{alSym("var"), alHead(ar)}, []any{alSym("var"), n}},
				alTail(ar),
			)
			return xaAirH2lCloseBlk(
				xaAirH2lBrTerm(alHead(c2), alHead(brl), []any{alHead(ar)}, tblk, nil, src),
				alTail(c2),
			)
		} else if alTruthy(rebase) {
			c1 := xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), n}}, alTail(pr))
			brn := xaAirH2lFreshBlk(alTail(c1))
			s0 := func() any {
				__th_1 := alTail(brn)
				__th_2 := xaAirH2lCloseBlk(
					xaAirH2lBrTerm(alHead(c1), alHead(brl), []any{xaAirVOpArg1(uiOp)}, alHead(brn), nil, src),
					__th_1,
				)
				return xaAirH2lOpenBlk(alHead(brn), nil, []any{"cold"}, __th_2)
			}()
			ar := xaAirH2lEmitFresh("i64", "l.add", []any{uiOp, []any{alSym("var"), n}}, s0)
			c2 := xaAirH2lEmitFresh(
				"b1",
				"l.ult",
				[]any{[]any{alSym("var"), alHead(ar)}, []any{alSym("var"), n}},
				alTail(ar),
			)
			return xaAirH2lCloseBlk(
				xaAirH2lBrTerm(alHead(c2), alHead(brl), []any{alHead(ar)}, tblk, nil, src),
				alTail(c2),
			)
		} else {
			c1 := xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), n}}, alTail(pr))
			more := xaAirH2lFreshBlk(alTail(c1))
			c2 := func() any {
				if (span == 1) {
					return alCons(alHead(c1), alTail(more))
				} else {
					s0 := func() any {
						__th_1 := alTail(more)
						__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(c1), alHead(more), nil, tblk, nil, src), __th_1)
						return xaAirH2lOpenBlk(alHead(more), nil, nil, __th_2)
					}()
					last := xaAirH2lEmitFresh("i64", "l.add", []any{uiOp, []any{alSym("imm-i"), alWrap((span - 1))}}, s0)
					return xaAirH2lEmitFresh(
						"b1",
						"l.ult",
						[]any{[]any{alSym("var"), alHead(last)}, []any{alSym("var"), n}},
						alTail(last),
					)
				}
			}()
			return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(c2), alHead(brl), nil, tblk, nil, src), alTail(c2))
		}
	}()
	return alCons(alHead(brl), alCons(alHead(pr), st1))
}

// Unless `skip`, emit the cold block `gblk` of a failed string or index guard: `rtn` on the original operands (a raw
// i64 index boxed, saturating) raises the exact error.
func xaAirH2lWordGuardTrap(skip any, gblk any, sOp any, idxOp any, isI64Idx any, rtn any, src any, st any) any {
	if alTruthy(skip) {
		return st
	} else {
		st1 := xaAirH2lOpenBlk(gblk, nil, []any{"cold"}, st)
		boxr := func() any { if alTruthy(isI64Idx) { return xaAirH2lBoxI64Idx(idxOp, st1) }; return alCons(idxOp, st1) }()
		return xaAirH2lCloseTrapCall(rtn, sOp, alHead(boxr), src, alTail(boxr))
	}
}

// Raw string index operand of a checked read: the constant offset, the raw i64 index, or the untagged fixnum
// index, as `(operand . state)`.
func xaAirH2lWordRawIdx(idxOp any, isI64Idx any, constK any, st any) any {
	if (!(constK == nil)) {
		return alCons([]any{alSym("imm-i"), constK}, st)
	} else if alTruthy(isI64Idx) {
		return alCons(idxOp, st)
	} else {
		wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, st)
		sr := xaAirH2lEmitFresh(
			"i64",
			"l.sar",
			[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 3}},
			alTail(wir),
		)
		return alCons([]any{alSym("var"), alHead(sr)}, alTail(sr))
	}
}

// Unsigned bounds check of a span-byte string read at raw index ui-op against the length at +6: the first byte,
// then (span > 1) the last one, since adding span - 1 to an index below the length cannot wrap. Returns the state
// opened in `fblk`, where both held; a failure branches to `sblk`.
func xaAirH2lWordBounds(sOp any, uiOp any, span any, fblk any, sblk any, src any, st any) any {
	lr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, sOp, []any{alSym("imm-i"), 6}},
		st,
	)
	bndr := func() any {
		if (span == 1) {
			return xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), alHead(lr)}}, alTail(lr))
		} else {
			first := xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), alHead(lr)}}, alTail(lr))
			more := xaAirH2lFreshBlk(alTail(first))
			sb := func() any {
				__th_1 := alTail(more)
				__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(first), alHead(more), nil, sblk, nil, src), __th_1)
				return xaAirH2lOpenBlk(alHead(more), nil, nil, __th_2)
			}()
			last := xaAirH2lEmitFresh("i64", "l.add", []any{uiOp, []any{alSym("imm-i"), alWrap((span - 1))}}, sb)
			return xaAirH2lEmitFresh(
				"b1",
				"l.ult",
				[]any{[]any{alSym("var"), alHead(last)}, []any{alSym("var"), alHead(lr)}},
				alTail(last),
			)
		}
	}()
	__th_1 := alTail(bndr)
	__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(bndr), fblk, nil, sblk, nil, src), __th_1)
	return xaAirH2lOpenBlk(fblk, nil, nil, __th_2)
}

// Selects the float string load `call.rt` sites lowered inline by xa-air-h2l-word-emit-f64 (two tagged arguments);
// the H-to-L box-elision scan uses the same test, since every such site joins an unboxed f64.
func xaAirH2lWordF64P(cname any, args any, valtbl any) any {
	return alAnd(
		xaWordRtF64P(cname),
		func() any {
			return ((xaListLen(args) == 3) &&
				alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
				alEqual(xaAirVOpType(nth(2, args), valtbl), "val"))
		},
	)
}

// Load the float at raw index ui-op (constant offset ck when known) as `(f64-var . state)`: one unaligned f64 load,
// an f32 load widened by `l.cvt.f64.f32` (exact), or a byte-swapped i64 bitcast to f64 for the big-endian load.
func xaAirH2lWordF64Load(cname any, sOp any, uiOp any, ck any, st any) any {
	mty := func() any {
		if alEqual(cname, "rt_b_bytes_f64_at") {
			return "f64"
		} else if alEqual(cname, "rt_b_bytes_f32_at") {
			return "f32"
		} else {
			return "i64"
		}
	}()
	lr := func() any {
		if (ck == nil) {
			return xaAirH2lEmitFresh(
				mty,
				"l.loadx",
				[]any{
					[]any{alSym("imm-type"), mty},
					sOp,
					uiOp,
					[]any{alSym("imm-i"), 1},
					[]any{alSym("imm-i"), 14},
				},
				st,
			)
		} else {
			return xaAirH2lEmitFresh(
				mty,
				"l.load",
				[]any{[]any{alSym("imm-type"), mty}, sOp, []any{alSym("imm-i"), (14 + ck)}},
				st,
			)
		}
	}()
	if alEqual(mty, "f64") {
		return lr
	} else if alEqual(mty, "f32") {
		return xaAirH2lEmitFresh("f64", "l.cvt.f64.f32", []any{[]any{alSym("var"), alHead(lr)}}, alTail(lr))
	} else {
		sw := xaAirH2lEmitFresh("i64", "l.bswap", []any{[]any{alSym("var"), alHead(lr)}}, alTail(lr))
		return xaAirH2lEmitFresh(
			"f64",
			"l.bitcast",
			[]any{[]any{alSym("imm-type"), "f64"}, []any{alSym("var"), alHead(sw)}},
			alTail(sw),
		)
	}
}

// Lowers a float string load inline: string tag and fixnum index guards (each skipped when proven), the unsigned
// bounds check, one load converted to an unboxed f64 and its box, which an f64 consumer elides. A failed check
// calls the runtime routine (cold) for the error, whose boxed result the join unboxes.
func xaAirH2lWordEmitF64(cname any, args any, origArgs any, ak1 any, ak2 any, kmap any, valtbl any, blocks any, dst any, facts any, attrs any, st any) any {
	sOp := nth(1, args)
	idxOp := nth(2, args)
	ck := xaAirH2lConstNonnegIdx(idxOp, nil, xaAirH2lConstFixnum(idxOp, valtbl, blocks), 268435450)
	kf := alOr(
		(!(ck == nil)),
		func() any {
			return alOr(
				alEqual(ak2, "fix"),
				func() any {
					return alOr(
						xaAirH2lOpIsKindP(idxOp, kmap, "fix"),
						func() any {
							return xaAirH2lOpKnownFixP(idxOp, valtbl, blocks)
						},
					)
				},
			)
		},
	)
	src := xaAirH2lStSrc(st)
	brf := xaAirH2lFreshBlk(st)
	brs := xaAirH2lFreshBlk(alTail(brf))
	sblk := alHead(brs)
	brj := xaAirH2lFreshBlk(alTail(brs))
	jblk := alHead(brj)
	st4 := xaAirH2lWordStrGuards(
		sOp,
		idxOp,
		xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "string"),
		kf,
		sblk,
		src,
		alTail(brj),
	)
	uir := xaAirH2lWordRawIdx(idxOp, nil, ck, st4)
	st6 := xaAirH2lWordBounds(
		sOp,
		alHead(uir),
		func() any { if alEqual(cname, "rt_b_bytes_f32_at") { return 4 }; return 8 }(),
		alHead(brf),
		sblk,
		src,
		alTail(uir),
	)
	fr := xaAirH2lWordF64Load(cname, sOp, alHead(uir), ck, st6)
	st7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fr)}, src), alTail(fr))
	st8 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st7)
	svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), cname}, sOp, idxOp}, st8)
	uvr := xaAirH2lEmitFresh(
		"f64",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_f64_unbox"}, []any{alSym("var"), alHead(svr)}},
		alTail(svr),
	)
	st9 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(uvr)}, src), alTail(uvr))
	fvr := xaAirH2lFreshVal(st9)
	st10 := xaAirH2lOpenBlk(jblk, []any{[]any{alHead(fvr), "f64", nil}}, nil, alTail(fvr))
	return alTail(xaAirH2lBoxF64To(alHead(fvr), dst, facts, attrs, st10))
}

// Selects the `rt_b_f64_to_bits` sites lowered inline (one tagged argument and a destination). The H-to-L
// box-elision scan applies the same test, since such a site reads its operand from `f64-unbox-map` when the
// producer's box was elided.
func xaAirH2lWordF2bP(cname any, args any, valtbl any, dst any) any {
	return (alEqual(cname, "rt_b_f64_to_bits") &&
		(xaListLen(args) == 2) &&
		(!(dst == nil)) &&
		alEqual(xaAirVOpType(nth(1, args), valtbl), "val"))
}

// Lowers `(f64->bits x)` inline: the unboxed f64 (an elided box's value, a proven f64's payload or a checked box),
// its raw bits by `l.bitcast`, tagged in place when the top four bits are clear. Anything but an f64 (the runtime
// raises) and a pattern from 2^60 up (the runtime returns the exact BigInt) join from a cold `rt_b_f64_to_bits`
// call, which re-boxes an elided operand.
func xaAirH2lWordEmitF2b(xOp any, kf any, dst any, st any) any {
	uv := xaAirH2lLookupUnboxedF64(xOp, st)
	src := xaAirH2lStSrc(st)
	brs := xaAirH2lFreshBlk(st)
	sblk := alHead(brs)
	brj := xaAirH2lFreshBlk(alTail(brs))
	jblk := alHead(brj)
	fr := xaAirH2lUnboxF64Chk(xOp, kf, sblk, src, alTail(brj))
	br := xaAirH2lEmitFresh(
		"i64",
		"l.bitcast",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(fr)}},
		alTail(fr),
	)
	st1 := xaAirH2lWordFixCheck("u64", alHead(br), nil, sblk, src, alTail(br))
	shr := xaAirH2lEmitFresh(
		"i64",
		"l.shl",
		[]any{[]any{alSym("var"), alHead(br)}, []any{alSym("imm-i"), 3}},
		st1,
	)
	fwr := xaAirH2lEmitFreshAttrs(
		"val",
		"l.fix.word",
		[]any{[]any{alSym("var"), alHead(shr)}},
		[]any{[]any{"tag0", true}},
		alTail(shr),
	)
	st2 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr)}, src), alTail(fwr))
	st3 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st2)
	ar := func() any {
		if (uv == nil) {
			return alCons(xOp, st3)
		} else {
			bx := xaAirH2lBoxF64To(uv, nil, nil, nil, st3)
			return alCons([]any{alSym("var"), alHead(bx)}, alTail(bx))
		}
	}()
	cr := xaAirH2lEmitFresh(
		"val",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_b_f64_to_bits"}, alHead(ar)},
		alTail(ar),
	)
	st4 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(cr)}, src), alTail(cr))
	return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st4)
}

// Selects the `rt_b_bits_to_f64` sites lowered inline (one tagged argument). The H-to-L box-elision scan uses the
// same test, since every such site joins an unboxed f64 under its (elidable) box.
func xaAirH2lWordB2fP(cname any, args any, valtbl any) any {
	return (alEqual(cname, "rt_b_bits_to_f64") &&
		(xaListLen(args) == 2) &&
		alEqual(xaAirVOpType(nth(1, args), valtbl), "val"))
}

// The BigInt half of the inline `bits->f64`, from its own block: a two-limb BigInt with a non-negative sign (the
// canonical form of every pattern from 2^60 up) is the pattern itself, one 64-bit load of its limbs; any other value
// branches to `sblk`. Returns `(f64-var . state)`.
func xaAirH2lWordB2fBig(xOp any, w any, sblk any, src any, st any) any {
	tg := xaAirH2lEmitFresh("i64", "l.and", []any{[]any{alSym("var"), w}, []any{alSym("imm-i"), 7}}, st)
	st1 := xaAirH2lWordGuard(
		"l.eq",
		[]any{[]any{alSym("var"), alHead(tg)}, []any{alSym("imm-i"), 6}},
		sblk,
		src,
		alTail(tg),
	)
	nl := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), 10}},
		st1,
	)
	st2 := xaAirH2lWordGuard(
		"l.eq",
		[]any{[]any{alSym("var"), alHead(nl)}, []any{alSym("imm-i"), 2}},
		sblk,
		src,
		alTail(nl),
	)
	sg := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), 2}},
		st2,
	)
	sh := xaAirH2lEmitFresh(
		"i64",
		"l.shr",
		[]any{[]any{alSym("var"), alHead(sg)}, []any{alSym("imm-i"), 63}},
		alTail(sg),
	)
	st3 := xaAirH2lWordGuard(
		"l.eq",
		[]any{[]any{alSym("var"), alHead(sh)}, []any{alSym("imm-i"), 0}},
		sblk,
		src,
		alTail(sh),
	)
	lr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), 18}},
		st3,
	)
	return xaAirH2lEmitFresh(
		"f64",
		"l.bitcast",
		[]any{[]any{alSym("imm-type"), "f64"}, []any{alSym("var"), alHead(lr)}},
		alTail(lr),
	)
}

// Lowers `(bits->f64 u)` inline: a non-negative fixnum (one test of its tag and sign bits; the sign alone when `kf`
// proves a fixnum) untags to the pattern, a canonical BigInt (xa-air-h2l-word-b2f-big) loads it, and either bitcasts
// to the unboxed f64 its box wraps (elided for an f64 consumer). A negative, oversized or non-integer value joins from
// the cold `rt_b_bits_to_f64` call, which owns the exact range check and the errors.
func xaAirH2lWordEmitB2f(xOp any, kf any, dst any, facts any, attrs any, st any) any {
	src := xaAirH2lStSrc(st)
	brs := xaAirH2lFreshBlk(st)
	sblk := alHead(brs)
	brb := func() any { if alTruthy(kf) { return alCons(sblk, alTail(brs)) }; return xaAirH2lFreshBlk(alTail(brs)) }()
	bblk := alHead(brb)
	brj := xaAirH2lFreshBlk(alTail(brb))
	jblk := alHead(brj)
	wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, alTail(brj))
	sg := xaAirH2lEmitFresh(
		"i64",
		"l.shr",
		[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 63}},
		alTail(wr),
	)
	tr := func() any {
		if alTruthy(kf) {
			return alCons(alHead(sg), alTail(sg))
		} else {
			tg := xaAirH2lEmitFresh(
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
				alTail(sg),
			)
			return xaAirH2lEmitFresh(
				"i64",
				"l.or",
				[]any{[]any{alSym("var"), alHead(tg)}, []any{alSym("var"), alHead(sg)}},
				alTail(tg),
			)
		}
	}()
	st1 := xaAirH2lWordGuard(
		"l.eq",
		[]any{[]any{alSym("var"), alHead(tr)}, []any{alSym("imm-i"), 0}},
		bblk,
		src,
		alTail(tr),
	)
	rr := xaAirH2lEmitFresh(
		"i64",
		"l.sar",
		[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 3}},
		st1,
	)
	fr := xaAirH2lEmitFresh(
		"f64",
		"l.bitcast",
		[]any{[]any{alSym("imm-type"), "f64"}, []any{alSym("var"), alHead(rr)}},
		alTail(rr),
	)
	st2 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fr)}, src), alTail(fr))
	st3 := func() any {
		if alTruthy(kf) {
			return st2
		} else {
			gr := xaAirH2lWordB2fBig(xOp, alHead(wr), sblk, src, xaAirH2lOpenBlk(bblk, nil, nil, st2))
			return xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(gr)}, src), alTail(gr))
		}
	}()
	st4 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st3)
	svr := xaAirH2lEmitFresh(
		"val",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_b_bits_to_f64"}, xOp},
		st4,
	)
	uvr := xaAirH2lEmitFresh(
		"f64",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_f64_unbox"}, []any{alSym("var"), alHead(svr)}},
		alTail(svr),
	)
	st5 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(uvr)}, src), alTail(uvr))
	fvr := xaAirH2lFreshVal(st5)
	st6 := xaAirH2lOpenBlk(jblk, []any{[]any{alHead(fvr), "f64", nil}}, nil, alTail(fvr))
	return alTail(xaAirH2lBoxF64To(alHead(fvr), dst, facts, attrs, st6))
}

// Selects the `rt_b_i64_{popcnt,ctz,clz}` sites lowered inline (one tagged argument and a destination).
func xaAirH2lWordBitopP(cname any, args any, valtbl any, dst any) any {
	return alAnd(
		xaWordRtBitopP(cname),
		func() any {
			return ((xaListLen(args) == 2) &&
				(!(dst == nil)) &&
				alEqual(xaAirVOpType(nth(1, args), valtbl), "val"))
		},
	)
}

// Lowers `(i64-popcnt x)` / `(i64-ctz x)` / `(i64-clz x)` inline to native `l.popcnt`/`l.ctz`/`l.clz`.
// Proven fixnums emit zero branches and zero calls; unproven values guard tag 0 and delegate BigInt/errors cold.
func xaAirH2lWordEmitBitop(cname any, xOp any, kf any, dst any, st any) any {
	lop := xaWordBitopLop(cname)
	if alTruthy(kf) {
		wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, st)
		ur := xaAirH2lEmitFresh(
			"i64",
			"l.sar",
			[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 3}},
			alTail(wr),
		)
		br := xaAirH2lEmitFresh("i64", lop, []any{[]any{alSym("var"), alHead(ur)}}, alTail(ur))
		sr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(br)}, []any{alSym("imm-i"), 3}},
			alTail(br),
		)
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(sr)}},
			[]any{[]any{"tag0", true}},
			alTail(sr),
		)
	} else {
		src := xaAirH2lStSrc(st)
		brs := xaAirH2lFreshBlk(st)
		sblk := alHead(brs)
		brj := xaAirH2lFreshBlk(alTail(brs))
		jblk := alHead(brj)
		wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, alTail(brj))
		tg := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
			alTail(wr),
		)
		st1 := xaAirH2lWordGuard(
			"l.eq",
			[]any{[]any{alSym("var"), alHead(tg)}, []any{alSym("imm-i"), 0}},
			sblk,
			src,
			alTail(tg),
		)
		ur := xaAirH2lEmitFresh(
			"i64",
			"l.sar",
			[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 3}},
			st1,
		)
		br := xaAirH2lEmitFresh("i64", lop, []any{[]any{alSym("var"), alHead(ur)}}, alTail(ur))
		sr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(br)}, []any{alSym("imm-i"), 3}},
			alTail(br),
		)
		fwr := xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(sr)}},
			[]any{[]any{"tag0", true}},
			alTail(sr),
		)
		st2 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr)}, src), alTail(fwr))
		st3 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st2)
		cr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), cname}, xOp}, st3)
		st4 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(cr)}, src), alTail(cr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st4)
	}
}

// Emit exact little-endian load of `width` (2, 4, or 7) bytes from u8-vec `v-op` at raw index `ui-op` or constant
// `const-k`; width 7 composes i32 + i16 + i8 so byte `off + 7` is never read. Returns `(i64-var . state)`.
func xaAirH2lWordU8loadRaw(vOp any, uiOp any, constK any, width any, st any) any {
	hasCk := (!(constK == nil))
	if (width == 2) {
		lr := func() any {
			if alTruthy(hasCk) {
				return xaAirH2lEmitFresh(
					"i16",
					"l.load",
					[]any{[]any{alSym("imm-type"), "i16"}, vOp, []any{alSym("imm-i"), (11 + constK)}},
					st,
				)
			} else {
				return xaAirH2lEmitFresh(
					"i16",
					"l.loadx",
					[]any{
						[]any{alSym("imm-type"), "i16"},
						vOp,
						uiOp,
						[]any{alSym("imm-i"), 1},
						[]any{alSym("imm-i"), 11},
					},
					st,
				)
			}
		}()
		return xaAirH2lEmitFresh(
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(lr)}},
			alTail(lr),
		)
	} else if (width == 4) {
		lr := func() any {
			if alTruthy(hasCk) {
				return xaAirH2lEmitFresh(
					"i32",
					"l.load",
					[]any{[]any{alSym("imm-type"), "i32"}, vOp, []any{alSym("imm-i"), (11 + constK)}},
					st,
				)
			} else {
				return xaAirH2lEmitFresh(
					"i32",
					"l.loadx",
					[]any{
						[]any{alSym("imm-type"), "i32"},
						vOp,
						uiOp,
						[]any{alSym("imm-i"), 1},
						[]any{alSym("imm-i"), 11},
					},
					st,
				)
			}
		}()
		return xaAirH2lEmitFresh(
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(lr)}},
			alTail(lr),
		)
	} else {
		l0 := func() any {
			if alTruthy(hasCk) {
				return xaAirH2lEmitFresh(
					"i32",
					"l.load",
					[]any{[]any{alSym("imm-type"), "i32"}, vOp, []any{alSym("imm-i"), (11 + constK)}},
					st,
				)
			} else {
				return xaAirH2lEmitFresh(
					"i32",
					"l.loadx",
					[]any{
						[]any{alSym("imm-type"), "i32"},
						vOp,
						uiOp,
						[]any{alSym("imm-i"), 1},
						[]any{alSym("imm-i"), 11},
					},
					st,
				)
			}
		}()
		z0 := xaAirH2lEmitFresh(
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(l0)}},
			alTail(l0),
		)
		l1 := func() any {
			if alTruthy(hasCk) {
				return xaAirH2lEmitFresh(
					"i16",
					"l.load",
					[]any{[]any{alSym("imm-type"), "i16"}, vOp, []any{alSym("imm-i"), (15 + constK)}},
					alTail(z0),
				)
			} else {
				return xaAirH2lEmitFresh(
					"i16",
					"l.loadx",
					[]any{
						[]any{alSym("imm-type"), "i16"},
						vOp,
						uiOp,
						[]any{alSym("imm-i"), 1},
						[]any{alSym("imm-i"), 15},
					},
					alTail(z0),
				)
			}
		}()
		z1 := xaAirH2lEmitFresh(
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(l1)}},
			alTail(l1),
		)
		s1 := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(z1)}, []any{alSym("imm-i"), 32}},
			alTail(z1),
		)
		o1 := xaAirH2lEmitFresh(
			"i64",
			"l.or",
			[]any{[]any{alSym("var"), alHead(z0)}, []any{alSym("var"), alHead(s1)}},
			alTail(s1),
		)
		l2 := func() any {
			if alTruthy(hasCk) {
				return xaAirH2lEmitFresh(
					"i8",
					"l.load",
					[]any{[]any{alSym("imm-type"), "i8"}, vOp, []any{alSym("imm-i"), (17 + constK)}},
					alTail(o1),
				)
			} else {
				return xaAirH2lEmitFresh(
					"i8",
					"l.loadx",
					[]any{
						[]any{alSym("imm-type"), "i8"},
						vOp,
						uiOp,
						[]any{alSym("imm-i"), 1},
						[]any{alSym("imm-i"), 17},
					},
					alTail(o1),
				)
			}
		}()
		z2 := xaAirH2lEmitFresh(
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(l2)}},
			alTail(l2),
		)
		s2 := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(z2)}, []any{alSym("imm-i"), 48}},
			alTail(z2),
		)
		return xaAirH2lEmitFresh(
			"i64",
			"l.or",
			[]any{[]any{alSym("var"), alHead(o1)}, []any{alSym("var"), alHead(s2)}},
			alTail(s2),
		)
	}
}

// Checked inline u8-vec little-endian word read (`u8-vec-u{16,32,56}-at`) into fixnum `dst`: bad offsets hit the
// shared `bounds` trap and wrong receivers delegate cold to `rtn`, keeping zero calls and zero joins on the hot path.
func xaAirH2lWordEmitU8load(vOp any, idxOp any, knownV any, knownFix any, constK any, width any, rtn any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	hasCk := (!(constK == nil))
	brg := func() any { if alTruthy(knownV) { return alCons(nil, st) }; return xaAirH2lFreshBlk(st) }()
	brt := xaAirH2lEnsureTypeTrapBlk("bounds", src, alTail(brg))
	tblk := alHead(brt)
	st1 := func() any { if alTruthy(knownV) { return alTail(brt) }; return xaAirH2lEmitSubtagGuard(vOp, 248, alHead(brg), src, alTail(brt)) }()
	st2 := func() any { if (alTruthy(hasCk) || alTruthy(knownFix)) { return st1 }; return xaAirH2lEmitFixGuard(idxOp, tblk, src, st1) }()
	uir := xaAirH2lWordRawIdx(idxOp, nil, constK, st2)
	lr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, vOp, []any{alSym("imm-i"), 3}},
		alTail(uir),
	)
	cr := func() any {
		if alTruthy(hasCk) {
			c1 := xaAirH2lEmitFresh(
				"b1",
				"l.ult",
				[]any{[]any{alSym("imm-i"), (constK + (width - 1))}, []any{alSym("var"), alHead(lr)}},
				alTail(lr),
			)
			brl := xaAirH2lFreshBlk(alTail(c1))
			return alCons(alHead(brl), alCons(nil, xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(c1), alHead(brl), nil, tblk, nil, src), alTail(brl))))
		} else {
			return xaAirH2lWordBoundsTr(alHead(uir), alHead(lr), width, nil, tblk, src, alTail(lr))
		}
	}()
	st5 := xaAirH2lFinishLocalTrapBlk("bounds", tblk, src, alTail(alTail(cr)))
	st6 := func() any {
		if alTruthy(knownV) {
			return st5
		} else {
			return xaAirH2lCloseTrapCall(
				rtn,
				vOp,
				idxOp,
				src,
				xaAirH2lOpenBlk(alHead(brg), nil, []any{"cold"}, st5),
			)
		}
	}()
	st7 := xaAirH2lOpenBlk(alHead(cr), nil, nil, st6)
	zr := xaAirH2lWordU8loadRaw(vOp, alHead(uir), constK, width, st7)
	shr := xaAirH2lEmitFresh(
		"i64",
		"l.shl",
		[]any{[]any{alSym("var"), alHead(zr)}, []any{alSym("imm-i"), 3}},
		alTail(zr),
	)
	return xaAirH2lEmitDst(
		dst,
		"val",
		"l.fix.word",
		[]any{[]any{alSym("var"), alHead(shr)}},
		[]any{[]any{"tag0", true}},
		alTail(shr),
	)
}

// Emit exact little-endian store of the low `width` (2, 4, or 7) bytes of `raw-op` into u8-vec `v-op` at raw index
// `ui-op` or constant `const-k`; width 7 uses exact 4+2+1 stores so byte `off + 7` is never touched.
func xaAirH2lWordU8setStore(vOp any, uiOp any, constK any, rawOp any, width any, st any) any {
	hasCk := (!(constK == nil))
	if (width == 2) {
		t16 := xaAirH2lEmitFresh("i16", "l.trunc", []any{[]any{alSym("imm-type"), "i16"}, rawOp}, st)
		if alTruthy(hasCk) {
			return xaAirH2lEmitFacts(
				nil,
				"l.store",
				[]any{
					[]any{alSym("imm-type"), "i16"},
					vOp,
					[]any{alSym("imm-i"), (11 + constK)},
					[]any{alSym("var"), alHead(t16)},
				},
				nil,
				nil,
				alTail(t16),
			)
		} else {
			return xaAirH2lEmitFacts(
				nil,
				"l.storex",
				[]any{
					[]any{alSym("imm-type"), "i16"},
					vOp,
					uiOp,
					[]any{alSym("imm-i"), 1},
					[]any{alSym("imm-i"), 11},
					[]any{alSym("var"), alHead(t16)},
				},
				nil,
				nil,
				alTail(t16),
			)
		}
	} else if (width == 4) {
		t32 := xaAirH2lEmitFresh("i32", "l.trunc", []any{[]any{alSym("imm-type"), "i32"}, rawOp}, st)
		if alTruthy(hasCk) {
			return xaAirH2lEmitFacts(
				nil,
				"l.store",
				[]any{
					[]any{alSym("imm-type"), "i32"},
					vOp,
					[]any{alSym("imm-i"), (11 + constK)},
					[]any{alSym("var"), alHead(t32)},
				},
				nil,
				nil,
				alTail(t32),
			)
		} else {
			return xaAirH2lEmitFacts(
				nil,
				"l.storex",
				[]any{
					[]any{alSym("imm-type"), "i32"},
					vOp,
					uiOp,
					[]any{alSym("imm-i"), 1},
					[]any{alSym("imm-i"), 11},
					[]any{alSym("var"), alHead(t32)},
				},
				nil,
				nil,
				alTail(t32),
			)
		}
	} else {
		t32 := xaAirH2lEmitFresh("i32", "l.trunc", []any{[]any{alSym("imm-type"), "i32"}, rawOp}, st)
		s1 := func() any {
			if alTruthy(hasCk) {
				return xaAirH2lEmitFacts(
					nil,
					"l.store",
					[]any{
						[]any{alSym("imm-type"), "i32"},
						vOp,
						[]any{alSym("imm-i"), (11 + constK)},
						[]any{alSym("var"), alHead(t32)},
					},
					nil,
					nil,
					alTail(t32),
				)
			} else {
				return xaAirH2lEmitFacts(
					nil,
					"l.storex",
					[]any{
						[]any{alSym("imm-type"), "i32"},
						vOp,
						uiOp,
						[]any{alSym("imm-i"), 1},
						[]any{alSym("imm-i"), 11},
						[]any{alSym("var"), alHead(t32)},
					},
					nil,
					nil,
					alTail(t32),
				)
			}
		}()
		r32 := xaAirH2lEmitFresh("i64", "l.shr", []any{rawOp, []any{alSym("imm-i"), 32}}, s1)
		t16 := xaAirH2lEmitFresh(
			"i16",
			"l.trunc",
			[]any{[]any{alSym("imm-type"), "i16"}, []any{alSym("var"), alHead(r32)}},
			alTail(r32),
		)
		s2 := func() any {
			if alTruthy(hasCk) {
				return xaAirH2lEmitFacts(
					nil,
					"l.store",
					[]any{
						[]any{alSym("imm-type"), "i16"},
						vOp,
						[]any{alSym("imm-i"), (15 + constK)},
						[]any{alSym("var"), alHead(t16)},
					},
					nil,
					nil,
					alTail(t16),
				)
			} else {
				return xaAirH2lEmitFacts(
					nil,
					"l.storex",
					[]any{
						[]any{alSym("imm-type"), "i16"},
						vOp,
						uiOp,
						[]any{alSym("imm-i"), 1},
						[]any{alSym("imm-i"), 15},
						[]any{alSym("var"), alHead(t16)},
					},
					nil,
					nil,
					alTail(t16),
				)
			}
		}()
		r48 := xaAirH2lEmitFresh("i64", "l.shr", []any{rawOp, []any{alSym("imm-i"), 48}}, s2)
		t8 := xaAirH2lEmitFresh(
			"i8",
			"l.trunc",
			[]any{[]any{alSym("imm-type"), "i8"}, []any{alSym("var"), alHead(r48)}},
			alTail(r48),
		)
		if alTruthy(hasCk) {
			return xaAirH2lEmitFacts(
				nil,
				"l.store",
				[]any{
					[]any{alSym("imm-type"), "i8"},
					vOp,
					[]any{alSym("imm-i"), (17 + constK)},
					[]any{alSym("var"), alHead(t8)},
				},
				nil,
				nil,
				alTail(t8),
			)
		} else {
			return xaAirH2lEmitFacts(
				nil,
				"l.storex",
				[]any{
					[]any{alSym("imm-type"), "i8"},
					vOp,
					uiOp,
					[]any{alSym("imm-i"), 1},
					[]any{alSym("imm-i"), 17},
					[]any{alSym("var"), alHead(t8)},
				},
				nil,
				nil,
				alTail(t8),
			)
		}
	}
}

// Inline affine FBIP u8-vec word store (`rt_fbip_u8_vec_set_u{16,32,56}`), structured for `xa-air-opt-pwf` writable-flag
// threading: checks sandbox != 2, subtag 248 (when unproven), `rt_w1d_vec_writable`, overflow-safe bounds, and fixnum
// value BEFORE any byte store; non-writable, sandboxed, or invalid calls delegate cold to the runtime entry.
func xaAirH2lWordEmitU8set(width any, args any, knownV any, knownI any, knownX any, constK any, dst any, st any) any {
	v := nth(1, args)
	idx := nth(2, args)
	x := nth(3, args)
	hasCk := (!(constK == nil))
	src := xaAirH2lStSrc(st)
	slow := xaAirH2lFreshBlk(st)
	fail := alHead(slow)
	join := xaAirH2lFreshBlk(alTail(slow))
	sbm := xaAirH2lEmitFresh(
		"i64",
		"l.tc.load",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("imm-sym"), "sandbox"}},
		alTail(join),
	)
	s0 := xaAirH2lWordGuard(
		"l.ne",
		[]any{[]any{alSym("var"), alHead(sbm)}, []any{alSym("imm-i"), 2}},
		fail,
		src,
		alTail(sbm),
	)
	s1 := func() any { if alTruthy(knownV) { return s0 }; return xaAirH2lEmitSubtagGuard(v, 248, fail, src, s0) }()
	s3 := xaAirH2lWordOwnerGuard(v, fail, src, s1)
	s4 := func() any { if (alTruthy(hasCk) || alTruthy(knownI)) { return s3 }; return xaAirH2lEmitFixGuard(idx, fail, src, s3) }()
	lenr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, v, []any{alSym("imm-i"), 3}},
		s4,
	)
	br := func() any {
		if alTruthy(hasCk) {
			return alCons(nil, xaAirH2lWordGuard(
				"l.ult",
				[]any{[]any{alSym("imm-i"), (constK + (width - 1))}, []any{alSym("var"), alHead(lenr)}},
				fail,
				src,
				alTail(lenr),
			))
		} else {
			iw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idx}, alTail(lenr))
			ui := xaAirH2lEmitFresh(
				"i64",
				"l.sar",
				[]any{[]any{alSym("var"), alHead(iw)}, []any{alSym("imm-i"), 3}},
				alTail(iw),
			)
			sb1 := xaAirH2lWordGuard(
				"l.ult",
				[]any{[]any{alSym("var"), alHead(ui)}, []any{alSym("var"), alHead(lenr)}},
				fail,
				src,
				alTail(ui),
			)
			lst := xaAirH2lEmitFresh(
				"i64",
				"l.add",
				[]any{[]any{alSym("var"), alHead(ui)}, []any{alSym("imm-i"), (width - 1)}},
				sb1,
			)
			return alCons([]any{alSym("var"), alHead(ui)}, xaAirH2lWordGuard(
				"l.ult",
				[]any{[]any{alSym("var"), alHead(lst)}, []any{alSym("var"), alHead(lenr)}},
				fail,
				src,
				alTail(lst),
			))
		}
	}()
	s6 := func() any { if alTruthy(knownX) { return alTail(br) }; return xaAirH2lEmitFixGuard(x, fail, src, alTail(br)) }()
	xw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{x}, s6)
	raw := xaAirH2lEmitFresh(
		"i64",
		"l.sar",
		[]any{[]any{alSym("var"), alHead(xw)}, []any{alSym("imm-i"), 3}},
		alTail(xw),
	)
	s7 := xaAirH2lWordU8setStore(
		v,
		alHead(br),
		constK,
		[]any{alSym("var"), alHead(raw)},
		width,
		alTail(raw),
	)
	s8 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(join), []any{xaAirVOpArg1(v)}, src), s7)
	s9 := xaAirH2lOpenBlk(fail, nil, []any{"cold"}, s8)
	ret := xaAirH2lEmitFresh("val", "call.rt", args, s9)
	s10 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(join), []any{alHead(ret)}, src), alTail(ret))
	return xaAirH2lOpenBlk(alHead(join), []any{[]any{dst, "val", nil}}, nil, s10)
}

