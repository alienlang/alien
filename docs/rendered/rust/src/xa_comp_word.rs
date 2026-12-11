// [Alien pure view (rust) | 78 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Builtin table partition for the word builtins, consulted by xa-builtin-info-b, -fx and -st after their own
/// entries: `(arity direct-rt-label closure-rt-label)`, or nil for any other name.
pub fn xa_word_builtin_info(name: Val) -> Val {
    if (name == "bytes-u16-at") {
        vec![2, "rt_b_bytes_u16_at", "rt_clo_bytes_u16_at"]
    } else if (name == "bytes-u56-at") {
        vec![2, "rt_b_bytes_u56_at", "rt_clo_bytes_u56_at"]
    } else if (name == "bytes-u16be-at") {
        vec![2, "rt_b_bytes_u16be_at", "rt_clo_bytes_u16be_at"]
    } else if (name == "bytes-u32be-at") {
        vec![2, "rt_b_bytes_u32be_at", "rt_clo_bytes_u32be_at"]
    } else if (name == "fxmulhi") {
        vec![2, "rt_b_fxmulhi", "rt_clo_fxmulhi"]
    } else if (name == "strbuf-push-u16!") {
        vec![2, "rt_b_strbuf_push_u16", "rt_clo_strbuf_push_u16"]
    } else if (name == "strbuf-push-u32!") {
        vec![2, "rt_b_strbuf_push_u32", "rt_clo_strbuf_push_u32"]
    } else if (name == "strbuf-push-u56!") {
        vec![2, "rt_b_strbuf_push_u56", "rt_clo_strbuf_push_u56"]
    } else if (name == "strbuf-push-u64!") {
        vec![2, "rt_b_strbuf_push_u64", "rt_clo_strbuf_push_u64"]
    } else if (name == "bytes-f64-at") {
        vec![2, "rt_b_bytes_f64_at", "rt_clo_bytes_f64_at"]
    } else if (name == "bytes-f32-at") {
        vec![2, "rt_b_bytes_f32_at", "rt_clo_bytes_f32_at"]
    } else if (name == "bytes-f64be-at") {
        vec![2, "rt_b_bytes_f64be_at", "rt_clo_bytes_f64be_at"]
    } else if (name == "f64-vec-make") {
        vec![2, "rt_b_f64_vec_make", "rt_clo_f64_vec_make"]
    } else if (name == "vec-make") {
        vec![2, "rt_b_vec_make", "rt_clo_vec_make"]
    } else if (name == "bytes-ascii-upcase") {
        vec![1, "rt_b_bytes_ascii_upcase", "rt_clo_bytes_ascii_upcase"]
    } else if (name == "bytes-ascii-downcase") {
        vec![1, "rt_b_bytes_ascii_downcase", "rt_clo_bytes_ascii_downcase"]
    } else if (name == "bytes-xxh32") {
        vec![4, "rt_b_bytes_xxh32", "rt_clo_bytes_xxh32"]
    } else if (name == "bytes-xxh64") {
        vec![4, "rt_b_bytes_xxh64", "rt_clo_bytes_xxh64"]
    } else if (name == "bytes-xxh64-low") {
        vec![4, "rt_b_bytes_xxh64_low", "rt_clo_bytes_xxh64_low"]
    } else if (name == "strbuf-push-f64!") {
        vec![2, "rt_b_strbuf_push_f64", "rt_clo_strbuf_push_f64"]
    } else if (name == "strbuf-push-f32!") {
        vec![2, "rt_b_strbuf_push_f32", "rt_clo_strbuf_push_f32"]
    } else if (name == "bytes-aes128-ecb-block") {
        vec![2, "rt_b_bytes_aes128_ecb_block", "rt_clo_bytes_aes128_ecb_block"]
    } else if (name == "bytes-aes128-gcm-seal") {
        vec![4, "rt_b_bytes_aes128_gcm_seal", "rt_clo_bytes_aes128_gcm_seal"]
    } else if (name == "bytes-aes128-gcm-open") {
        vec![4, "rt_b_bytes_aes128_gcm_open", "rt_clo_bytes_aes128_gcm_open"]
    } else if (name == "bytes-aes256-gcm-seal") {
        vec![4, "rt_b_bytes_aes256_gcm_seal", "rt_clo_bytes_aes256_gcm_seal"]
    } else if (name == "bytes-aes256-gcm-open") {
        vec![4, "rt_b_bytes_aes256_gcm_open", "rt_clo_bytes_aes256_gcm_open"]
    } else if (name == "bytes-aes128-gcm-seal-iv") {
        vec![4, "rt_b_bytes_aes128_gcm_seal_iv", "rt_clo_bytes_aes128_gcm_seal_iv"]
    } else if (name == "bytes-aes128-gcm-open-iv") {
        vec![4, "rt_b_bytes_aes128_gcm_open_iv", "rt_clo_bytes_aes128_gcm_open_iv"]
    } else if (name == "bytes-aes256-gcm-seal-iv") {
        vec![4, "rt_b_bytes_aes256_gcm_seal_iv", "rt_clo_bytes_aes256_gcm_seal_iv"]
    } else if (name == "bytes-aes256-gcm-open-iv") {
        vec![4, "rt_b_bytes_aes256_gcm_open_iv", "rt_clo_bytes_aes256_gcm_open_iv"]
    } else if (name == "bytes-chacha20-poly1305-seal") {
        vec![4, "rt_b_bytes_chacha20_poly1305_seal", "rt_clo_bytes_chacha20_poly1305_seal"]
    } else if (name == "bytes-chacha20-poly1305-open") {
        vec![4, "rt_b_bytes_chacha20_poly1305_open", "rt_clo_bytes_chacha20_poly1305_open"]
    } else if (name == "bytes-aes256-gcm-siv-seal") {
        vec![4, "rt_b_bytes_aes256_gcm_siv_seal", "rt_clo_bytes_aes256_gcm_siv_seal"]
    } else if (name == "bytes-aes256-gcm-siv-open") {
        vec![4, "rt_b_bytes_aes256_gcm_siv_open", "rt_clo_bytes_aes256_gcm_siv_open"]
    } else if (name == "secret-slot-from-bytes") {
        vec![1, "rt_b_secret_slot_from_bytes", "rt_clo_secret_slot_from_bytes"]
    } else if (name == "secret-slot-random") {
        vec![1, "rt_b_secret_slot_random", "rt_clo_secret_slot_random"]
    } else if (name == "secret-slot-len") {
        vec![1, "rt_b_secret_slot_len", "rt_clo_secret_slot_len"]
    } else if (name == "secret-slot-live-p") {
        vec![1, "rt_b_secret_slot_live_p", "rt_clo_secret_slot_live_p"]
    } else if (name == "secret-slot-slice") {
        vec![3, "rt_b_secret_slot_slice", "rt_clo_secret_slot_slice"]
    } else if (name == "secret-slot-concat") {
        vec![2, "rt_b_secret_slot_concat", "rt_clo_secret_slot_concat"]
    } else if (name == "secret-slot-wipe!") {
        vec![1, "rt_b_secret_slot_wipe", "rt_clo_secret_slot_wipe"]
    } else if (name == "secret-slot-aead-seal") {
        vec![5, "rt_b_secret_slot_aead_seal", "rt_clo_secret_slot_aead_seal"]
    } else if (name == "secret-slot-aead-open") {
        vec![5, "rt_b_secret_slot_aead_open", "rt_clo_secret_slot_aead_open"]
    } else if (name == "secret-slot-aead-seal-into") {
        vec![7, "rt_b_secret_slot_aead_seal_into", "rt_clo_secret_slot_aead_seal_into"]
    } else if (name == "secret-slot-aead-open-into") {
        vec![7, "rt_b_secret_slot_aead_open_into", "rt_clo_secret_slot_aead_open_into"]
    } else if (name == "secret-slot-hmac-into") {
        vec![3, "rt_b_secret_slot_hmac_into", "rt_clo_secret_slot_hmac_into"]
    } else if (name == "secret-slot-hkdf-expand") {
        vec![4, "rt_b_secret_slot_hkdf_expand", "rt_clo_secret_slot_hkdf_expand"]
    } else if (name == "secret-slot-hkdf-iv12") {
        vec![3, "rt_b_secret_slot_hkdf_iv12", "rt_clo_secret_slot_hkdf_iv12"]
    } else if (name == "secret-slot-aes128-ecb") {
        vec![2, "rt_b_secret_slot_aes128_ecb", "rt_clo_secret_slot_aes128_ecb"]
    } else if (name == "secret-slot-ct-eq") {
        vec![2, "rt_b_secret_slot_ct_eq", "rt_clo_secret_slot_ct_eq"]
    } else if (name == "bytes-keccak-f1600") {
        vec![1, "rt_b_bytes_keccak_f1600", "rt_clo_bytes_keccak_f1600"]
    } else if (name == "bytes-sha512") {
        vec![1, "rt_b_bytes_sha512", "rt_clo_bytes_sha512"]
    } else if (name == "bytes-sha384") {
        vec![1, "rt_b_bytes_sha384", "rt_clo_bytes_sha384"]
    } else if (name == "bytes-sha1") {
        vec![1, "rt_b_bytes_sha1", "rt_clo_bytes_sha1"]
    } else if (name == "bytes-hmac-sha1") {
        vec![2, "rt_b_bytes_hmac_sha1", "rt_clo_bytes_hmac_sha1"]
    } else if (name == "bytes-hmac-sha256-init") {
        vec![1, "rt_b_bytes_hmac_sha256_init", "rt_clo_bytes_hmac_sha256_init"]
    } else if (name == "bytes-hmac-sha256-mac") {
        vec![2, "rt_b_bytes_hmac_sha256_mac", "rt_clo_bytes_hmac_sha256_mac"]
    } else if (name == "bytes-blake2b") {
        vec![3, "rt_b_bytes_blake2b", "rt_clo_bytes_blake2b"]
    } else if (name == "bytes-blake2b-param") {
        vec![5, "rt_b_bytes_blake2b_param", "rt_clo_bytes_blake2b_param"]
    } else if (name == "bytes-modexp-ct") {
        vec![3, "rt_b_bytes_modexp_ct", "rt_clo_bytes_modexp_ct"]
    } else if (name == "bytes-keccak-absorb") {
        vec![3, "rt_b_bytes_keccak_absorb", "rt_clo_bytes_keccak_absorb"]
    } else if (name == "bytes-keccak-sponge") {
        vec![4, "rt_b_bytes_keccak_sponge", "rt_clo_bytes_keccak_sponge"]
    } else if (name == "bytes-keccak-f1600-4x") {
        vec![1, "rt_b_bytes_keccak_f1600_4x", "rt_clo_bytes_keccak_f1600_4x"]
    } else if (name == "bytes-keccak-xof4x") {
        vec![4, "rt_b_bytes_keccak_xof4x", "rt_clo_bytes_keccak_xof4x"]
    } else if (name == "f64->bits") {
        vec![1, "rt_b_f64_to_bits", "rt_clo_f64_to_bits"]
    } else if (name == "bits->f64") {
        vec![1, "rt_b_bits_to_f64", "rt_clo_bits_to_f64"]
    } else if (name == "f16-bits->f32") {
        vec![1, "rt_b_f16_bits_to_f32", "rt_clo_f16_bits_to_f32"]
    } else if (name == "f32->f16-bits") {
        vec![1, "rt_b_f32_to_f16_bits", "rt_clo_f32_to_f16_bits"]
    } else if (name == "i64-popcnt") {
        vec![1, "rt_b_i64_popcnt", "rt_clo_i64_popcnt"]
    } else if (name == "i64-ctz") {
        vec![1, "rt_b_i64_ctz", "rt_clo_i64_ctz"]
    } else if (name == "i64-clz") {
        vec![1, "rt_b_i64_clz", "rt_clo_i64_clz"]
    } else if (name == "crc32-ieee-str") {
        vec![4, "rt_b_crc32_ieee_str", "rt_clo_crc32_ieee_str"]
    } else if (name == "crc32-ieee-u8-vec") {
        vec![4, "rt_b_crc32_ieee_u8_vec", "rt_clo_crc32_ieee_u8_vec"]
    } else if (name == "adler32-update") {
        vec![4, "rt_b_adler32_update", "rt_clo_adler32_update"]
    } else if (name == "adler32-combine") {
        vec![3, "rt_b_adler32_combine", "rt_clo_adler32_combine"]
    } else {
        None
    }
}

/// The strbuf integer appends: two arguments, builder first, returning the builder (an affine update for FBIP).
pub fn xa_word_push_p(hn: Val) -> Val {
    xa_str_in(hn, "strbuf-push-u16!", "strbuf-push-u32!", "strbuf-push-u56!", "strbuf-push-u64!")
}

/// The strbuf float appends, shaped like the integer ones: the 8 IEEE-754 bytes of a number as f64, or the 4 of its
/// single rounding.
pub fn xa_word_pushf_p(hn: Val) -> Val {
    xa_str_in(hn, "strbuf-push-f64!", "strbuf-push-f32!")
}

/// Pure two-argument word builtins (the existing `bytes-u32-at` included) that never allocate and always return a
/// fixnum (static type `i64`).
pub fn xa_word_pure2_p(hn: Val) -> Val {
    xa_str_in(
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
    )
}

/// The float string loads: little-endian f64, little-endian f32 widened to f64 and big-endian f64.
pub fn xa_word_f64load_p(hn: Val) -> Val {
    xa_str_in(hn, "bytes-f64-at", "bytes-f32-at", "bytes-f64be-at")
}

/// The ASCII case maps, each returning its argument itself when no byte changes.
pub fn xa_word_case_p(hn: Val) -> Val {
    xa_str_in(hn, "bytes-ascii-upcase", "bytes-ascii-downcase")
}

/// The range hashes `(s start end seed)`: XXH32, the exact XXH64 and the low 32 bits of the XXH64.
pub fn xa_word_xxh_p(hn: Val) -> Val {
    xa_str_in(hn, "bytes-xxh32", "bytes-xxh64", "bytes-xxh64-low")
}

/// The 4-argument AEAD seal/open builtins `(key nonce aad data)`.
pub fn xa_word_aead4_p(hn: Val) -> Val {
    xa_str_in(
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
    )
}

/// The Keccak builtins `(bytes-keccak-f1600 st)`, `(bytes-keccak-absorb msg rate ds)`,
/// `(bytes-keccak-sponge msg rate ds outlen)` and the 4-way `(bytes-keccak-f1600-4x st4)` and
/// `(bytes-keccak-xof4x msgs rate ds outlen)`, keyed by their exact arity.
pub fn xa_word_keccak_p(hn: Val, argc: Val) -> Val {
    if (hn == "bytes-keccak-f1600") {
        (argc == 1)
    } else if (hn == "bytes-keccak-absorb") {
        (argc == 3)
    } else if (hn == "bytes-keccak-sponge") {
        (argc == 4)
    } else if (hn == "bytes-keccak-f1600-4x") {
        (argc == 1)
    } else if (hn == "bytes-keccak-xof4x") {
        (argc == 4)
    } else {
        None
    }
}

/// The one-argument SHA-2 builtins `(bytes-sha512 s)` and `(bytes-sha384 s)`.
pub fn xa_word_sha512_p(hn: Val) -> Val {
    xa_str_in(hn, "bytes-sha512", "bytes-sha384")
}

/// The RFC 7693 BLAKE2b builtins `(bytes-blake2b data out-len key)` and `(bytes-blake2b-param data out-len key salt personal)`.
pub fn xa_word_blake2b_p(hn: Val, argc: Val) -> Val {
    if (hn == "bytes-blake2b") {
        (argc == 3)
    } else if (hn == "bytes-blake2b-param") {
        (argc == 5)
    } else {
        None
    }
}

/// The FIPS 180-4 SHA-1 and RFC 2104 HMAC-SHA1 builtins `(bytes-sha1 data)` and `(bytes-hmac-sha1 key msg)`.
pub fn xa_word_sha1_p(hn: Val, argc: Val) -> Val {
    if (hn == "bytes-sha1") {
        (argc == 1)
    } else if (hn == "bytes-hmac-sha1") {
        (argc == 2)
    } else {
        None
    }
}

/// The keyed HMAC-SHA256 midstate builtins `(bytes-hmac-sha256-init key)` and `(bytes-hmac-sha256-mac state64 msg)`.
pub fn xa_word_hmac_keyed_p(hn: Val, argc: Val) -> Val {
    if (hn == "bytes-hmac-sha256-init") {
        (argc == 1)
    } else if (hn == "bytes-hmac-sha256-mac") {
        (argc == 2)
    } else {
        None
    }
}

/// The constant-time Montgomery modular exponentiation builtin `(bytes-modexp-ct base exp mod)`.
pub fn xa_word_modexp_p(hn: Val, argc: Val) -> Val {
    ((hn == "bytes-modexp-ct") && (argc == 3))
}

/// Static return type of a wave-2 or wave-3 builtin call (0 when unknown): f64 for the float loads, an f64-vec for
/// f64-vec-make, a vec for vec-make, a string for the ASCII case maps and AEAD seals/ECB, a fixnum for XXH32 and the
/// XXH64 low word, an int for XXH64, and for the IEEE-754 bit casts an int (`f64->bits`, a BigInt from 2^60 up) or an
/// f64 (`bits->f64`).
pub fn xa_word_ret_type(hn: Val, argc: Val) -> Val {
    if ((argc == 2) && al_truthy(&(xa_word_f64load_p(hn)))) {
        "f64"
    } else if ((argc == 2) && (hn == "f64-vec-make")) {
        "f64-vec"
    } else if ((argc == 2) && (hn == "vec-make")) {
        "vec"
    } else if ((argc == 2) && (hn == "bytes-aes128-ecb-block")) {
        "str"
    } else if ((argc == 1) && al_truthy(&(xa_word_case_p(hn)))) {
        "str"
    } else if ((argc == 4) && al_truthy(&(xa_word_xxh_p(hn)))) {
        if (hn == "bytes-xxh64") {
            "int"
        } else {
            1
        }
    } else if ((argc == 4) &&
        al_truthy(&(xa_str_in(
            hn,
            "bytes-aes128-gcm-seal",
            "bytes-aes256-gcm-seal",
            "bytes-aes128-gcm-seal-iv",
            "bytes-aes256-gcm-seal-iv",
            "bytes-chacha20-poly1305-seal",
            "bytes-aes256-gcm-siv-seal"
        )))) {
        "str"
    } else if ((argc == 1) &&
        al_truthy(&(xa_str_in(hn, "secret-slot-from-bytes", "secret-slot-random", "secret-slot-len")))) {
        1
    } else if ((argc == 2) && (hn == "secret-slot-concat")) {
        1
    } else if ((argc == 3) && (hn == "secret-slot-slice")) {
        1
    } else if ((argc == 5) && (hn == "secret-slot-aead-seal")) {
        "str"
    } else if ((argc == 7) && (hn == "secret-slot-aead-seal-into")) {
        "u8-vec"
    } else if ((argc == 7) && (hn == "secret-slot-aead-open-into")) {
        "opt:u8-vec"
    } else if ((argc == 7) && (hn == "i32-vec-argon2-fill-block")) {
        "i32-vec"
    } else if ((argc == 3) && (hn == "secret-slot-hmac-into")) {
        1
    } else if ((argc == 4) && (hn == "secret-slot-hkdf-expand")) {
        1
    } else if ((argc == 3) && (hn == "secret-slot-hkdf-iv12")) {
        "str"
    } else if ((argc == 2) && (hn == "secret-slot-aes128-ecb")) {
        "str"
    } else if ((argc == 1) && (hn == "f64->bits")) {
        "int"
    } else if ((argc == 1) && al_truthy(&(xa_str_in(hn, "bits->f64", "f16-bits->f32")))) {
        "f64"
    } else if ((argc == 1) && (hn == "f32->f16-bits")) {
        1
    } else if ((argc == 3) && al_truthy(&(xa_str_in(hn, "f64-fma", "f32-fma")))) {
        "f64"
    } else if al_truthy(&(xa_word_keccak_p(hn, argc))) {
        "str"
    } else if ((argc == 1) && al_truthy(&(xa_word_sha512_p(hn)))) {
        "str"
    } else if al_truthy(&(xa_word_blake2b_p(hn, argc))) {
        "str"
    } else if al_truthy(&(xa_word_sha1_p(hn, argc))) {
        "str"
    } else if al_truthy(&(xa_word_hmac_keyed_p(hn, argc))) {
        "str"
    } else if al_truthy(&(xa_word_modexp_p(hn, argc))) {
        "str"
    } else if ((argc == 4) && al_truthy(&(xa_str_in(hn, "i64-vec-ntt", "i64-vec-pqmul", "i64-vec-ecc")))) {
        "i64-vec"
    } else if (((argc == 4) &&
            al_truthy(&(xa_str_in(hn, "crc32-ieee-str", "crc32-ieee-u8-vec", "adler32-update")))) ||
        ((argc == 3) && (hn == "adler32-combine"))) {
        1
    } else {
        0
    }
}

/// Static argument type of a wave-2 or wave-3 builtin call (0 = any): the loads take a string and an integer
/// offset, f64-vec-make an integer count and any number, vec-make an integer count and any fill, the ASCII case maps
/// and AEAD builtins take strings, the range hashes a string, two fixnum bounds and an exact integer seed, and
/// `bits->f64` an exact integer (`f64->bits` is typed with the other unary f64 builtins in xa_comp_types.aln).
pub fn xa_word_arg_type(hn: Val, argc: Val, idx: Val) -> Val {
    if ((argc == 2) && al_truthy(&(xa_word_f64load_p(hn)))) {
        if (idx == 0) {
            "str"
        } else {
            1
        }
    } else if ((argc == 2) && al_truthy(&(xa_str_in(hn, "f64-vec-make", "vec-make")))) {
        if (idx == 0) {
            1
        } else {
            0
        }
    } else if ((argc == 2) && (hn == "bytes-aes128-ecb-block")) {
        "str"
    } else if ((argc == 1) && al_truthy(&(xa_word_case_p(hn)))) {
        "str"
    } else if ((argc == 4) && al_truthy(&(xa_word_xxh_p(hn)))) {
        if (idx == 0) {
            "str"
        } else if (idx == 3) {
            "int"
        } else {
            1
        }
    } else if ((argc == 4) && al_truthy(&(xa_word_aead4_p(hn)))) {
        "str"
    } else if ((argc == 1) && (hn == "secret-slot-from-bytes")) {
        "str"
    } else if ((argc == 1) &&
        al_truthy(&(xa_str_in(hn, "secret-slot-random", "secret-slot-len", "secret-slot-live-p", "secret-slot-wipe!")))) {
        1
    } else if ((argc == 2) && (hn == "secret-slot-concat")) {
        1
    } else if ((argc == 3) && (hn == "secret-slot-slice")) {
        1
    } else if ((argc == 5) && al_truthy(&(xa_str_in(hn, "secret-slot-aead-seal", "secret-slot-aead-open")))) {
        if (idx < 2) {
            1
        } else {
            "str"
        }
    } else if ((argc == 7) &&
        al_truthy(&(xa_str_in(hn, "secret-slot-aead-seal-into", "secret-slot-aead-open-into")))) {
        if ((idx == 0) || (idx == 5)) {
            "u8-vec"
        } else if ((idx == 3) || (idx == 4)) {
            "str"
        } else {
            1
        }
    } else if ((argc == 7) && (hn == "i32-vec-argon2-fill-block")) {
        if (idx == 0) {
            "i32-vec"
        } else if ((idx == 2) || (idx == 4)) {
            0
        } else {
            1
        }
    } else if ((argc == 3) && al_truthy(&(xa_str_in(hn, "secret-slot-hmac-into", "secret-slot-hkdf-iv12")))) {
        if (idx < 2) {
            1
        } else {
            "str"
        }
    } else if ((argc == 4) && (hn == "secret-slot-hkdf-expand")) {
        if (idx == 2) {
            "str"
        } else {
            1
        }
    } else if ((argc == 2) && (hn == "secret-slot-aes128-ecb")) {
        if (idx == 0) {
            1
        } else {
            "str"
        }
    } else if ((argc == 2) && (hn == "secret-slot-ct-eq")) {
        1
    } else if ((argc == 1) && al_truthy(&(xa_str_in(hn, "bits->f64", "f16-bits->f32")))) {
        "int"
    } else if al_truthy(&(xa_word_keccak_p(hn, argc))) {
        if (idx == 0) {
            "str"
        } else {
            1
        }
    } else if ((argc == 1) && al_truthy(&(xa_word_sha512_p(hn)))) {
        "str"
    } else if al_truthy(&(xa_word_blake2b_p(hn, argc))) {
        if (idx == 1) {
            1
        } else {
            "str"
        }
    } else if al_truthy(&(xa_word_sha1_p(hn, argc))) {
        "str"
    } else if al_truthy(&(xa_word_hmac_keyed_p(hn, argc))) {
        "str"
    } else if al_truthy(&(xa_word_modexp_p(hn, argc))) {
        "str"
    } else if ((argc == 4) && (hn == "i64-vec-ntt")) {
        if (idx == 0) {
            "i64-vec"
        } else {
            1
        }
    } else if ((argc == 4) && (hn == "i64-vec-pqmul")) {
        if (idx < 3) {
            "i64-vec"
        } else {
            1
        }
    } else if ((argc == 4) && (hn == "i64-vec-ecc")) {
        if (idx == 0) {
            "i64-vec"
        } else if (idx == 1) {
            "str"
        } else {
            1
        }
    } else if ((argc == 4) && (hn == "crc32-ieee-str")) {
        if (idx == 1) {
            "str"
        } else {
            1
        }
    } else if ((argc == 4) && (hn == "crc32-ieee-u8-vec")) {
        if (idx == 1) {
            "u8-vec"
        } else {
            1
        }
    } else if ((argc == 4) && (hn == "adler32-update")) {
        if (idx == 1) {
            0
        } else {
            1
        }
    } else if ((argc == 3) && (hn == "adler32-combine")) {
        1
    } else {
        0
    }
}

/// Runtime labels of the float string loads: each returns a boxed f64 that the inline lowering keeps unboxed.
pub fn xa_word_rt_f64_p(rtn: Val) -> Val {
    xa_str_in(rtn, "rt_b_bytes_f64_at", "rt_b_bytes_f32_at", "rt_b_bytes_f64be_at")
}

/// Runtime labels of the 64-bit bit-manipulation builtins (`i64-popcnt`, `i64-ctz`, `i64-clz`).
pub fn xa_word_rt_bitop_p(rtn: Val) -> Val {
    xa_str_in(rtn, "rt_b_i64_popcnt", "rt_b_i64_ctz", "rt_b_i64_clz")
}

/// AIR-L opcode for a 64-bit bit-manipulation runtime label, or nil.
pub fn xa_word_bitop_lop(rtn: Val) -> Val {
    if (rtn == "rt_b_i64_popcnt") {
        "l.popcnt"
    } else if (rtn == "rt_b_i64_ctz") {
        "l.ctz"
    } else if (rtn == "rt_b_i64_clz") {
        "l.clz"
    } else {
        None
    }
}

/// Runtime labels of the IEEE-754 bit casts: `rt_b_f64_to_bits` (an exact integer) and `rt_b_bits_to_f64` (an f64).
pub fn xa_word_rt_bits_p(rtn: Val) -> Val {
    xa_str_in(rtn, "rt_b_f64_to_bits", "rt_b_bits_to_f64")
}

/// Proven result kind of a wave-2 or wave-3 runtime label for the AIR-H facts and the H-to-L kind map, or nil
/// (XXH32 and the XXH64 low word always return a fixnum or raise; `rt_b_bits_to_f64` an f64 or raises; a builder
/// routine returns a builder or raises).
pub fn xa_word_rt_kind(rtn: Val) -> Val {
    if (al_truthy(&(xa_word_rt_f64_p(rtn))) || (rtn == "rt_b_bits_to_f64")) {
        "f64"
    } else if (rtn == "rt_b_f64_vec_make") {
        "f64-vec"
    } else if ((rtn == "rt_b_vec_make") || (rtn == "rt_b_list_to_vec")) {
        "vec"
    } else if al_truthy(&(xa_str_in(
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
        "string"
    } else if (al_truthy(&(xa_word_rt_bitop_p(rtn))) ||
        al_truthy(&(xa_str_in(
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
        "fix"
    } else if al_truthy(&(xa_str_in(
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
        "u8-vec"
    } else if al_truthy(&(xa_str_in(
        rtn,
        "rt_b_u8_vec_resample_h",
        "rt_fbip_u8_vec_resample_h",
        "rt_b_i32_vec_argon2_fill_block",
        "rt_fbip_i32_vec_argon2_fill_block"
    ))) {
        "i32-vec"
    } else if al_truthy(&(xa_word_strbuf_rt_p(rtn))) {
        "strbuf"
    } else {
        None
    }
}

/// Runtime labels whose every normal return is a string builder: `strbuf-new` and the shared and affine appends and
/// clears, each of which validates its builder (or allocates a fresh one) before returning it and raises otherwise.
pub fn xa_word_strbuf_rt_p(rtn: Val) -> Val {
    if stringp(rtn) {
        al_or(
            string_eq_at(rtn, 0, "rt_b_strbuf_push_"),
            || al_or(
                string_eq_at(rtn, 0, "rt_fbip_strbuf_push_"),
                || xa_str_in(rtn, "rt_b_strbuf_new", "rt_b_strbuf_clear", "rt_fbip_strbuf_clear")
            )
        )
    } else {
        None
    }
}

/// AIR-H proven `kind` fact of a heap result that xa-air-opt-h-rt-proven-fact does not list itself (vec-make's
/// fresh boxed vector, a string builder, or a u8-vec word/copy/fill update), else nil.
pub fn xa_word_rt_kind_fact(rtn: Val) -> Val {
    let k = xa_word_rt_kind(rtn);
    if ((k == "vec") || (k == "strbuf") || (k == "u8-vec") || (k == "i32-vec")) {
        vec!["kind", k]
    } else {
        None
    }
}

/// Runtime labels of the pure word builtins: they return a fixnum, never allocate and never reach a safepoint.
pub fn xa_word_rt_fix_p(rtn: Val) -> Val {
    xa_str_in(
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
    )
}

/// Runtime labels whose result is always a fixnum (the AIR-H `fix` fact): the pure word builtins, plus the wave-3
/// labels of proven kind `fix` (XXH32 and the XXH64 low word, which raise rather than return anything else).
pub fn xa_word_rt_fixres_p(rtn: Val) -> Val {
    al_or(xa_word_rt_fix_p(rtn), || (xa_word_rt_kind(rtn) == "fix"))
}

/// Runtime calls the word lowering emits that never allocate or reach a safepoint: the pure word builtins, the
/// 64-bit bitops, the in-place writability probe of the inline appends, and the hand-assembled AEAD hardware leaves.
pub fn xa_word_rt_nogc_p(rtn: Val) -> Val {
    al_or(
        xa_word_rt_fix_p(rtn),
        || al_or(
            xa_word_rt_bitop_p(rtn),
            || if (rtn == "rt_b_i64_bit_raw") {
                true
            } else {
                xa_str_in(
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
            }
        )
    )
}

/// Runtime labels of the word builtins, their integer and float appends, the float loads, f64-vec-make, vec-make and
/// AES-ECB, all of fixed arity two (backend ABI descriptors).
pub fn xa_word_rt_arity2_p(rtn: Val) -> Val {
    al_or(
        xa_word_rt_fix_p(rtn),
        || if (xa_word_push_rt_width(rtn) > 0) {
            true
        } else {
            if (xa_word_pushf_rt_width(rtn) > 0) {
                true
            } else {
                al_or(
                    xa_word_rt_f64_p(rtn),
                    || al_or(
                        xa_str_in(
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
                        || ((rtn == "rt_keccak4x_hw") || ((rtn == "rt_keccak1x_hw") || (rtn == "rt_keccak1x_avx512")))
                    )
                )
            }
        }
    )
}

/// Runtime labels taking exactly one argument for the backend ABI descriptors: the ASCII case maps, the IEEE-754 bit
/// casts, the 64-bit bitops, the inline FBIP ownership probes (AArch64 calls them; x86-64 expands `rt_w1d_in_nursery`
/// and `rt_w1d_vec_writable` inline), the AEAD hardware leaf entrypoints, the SHA-2 builtins and the SHA-512 HW probe.
pub fn xa_word_rt_arity1_p(rtn: Val) -> Val {
    al_or(
        xa_word_rt_bits_p(rtn),
        || al_or(
            xa_word_rt_bitop_p(rtn),
            || if (rtn == "rt_b_i64_bit_raw") {
                true
            } else {
                xa_str_in(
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
            }
        )
    )
}

/// The `i64-vec-ntt`, `i64-vec-pqmul` and `i64-vec-ecc` runtime labels: the copying `rt_b_` forms and the in-place `rt_fbip_`
/// forms, each returning an i64-vec or raising.
pub fn xa_word_ntt_rt_p(rtn: Val) -> Val {
    xa_str_in(
        rtn,
        "rt_b_i64_vec_ntt",
        "rt_fbip_i64_vec_ntt",
        "rt_b_i64_vec_pqmul",
        "rt_fbip_i64_vec_pqmul",
        "rt_b_i64_vec_ecc",
        "rt_fbip_i64_vec_ecc"
    )
}

/// Runtime labels taking exactly three arguments for the backend ABI descriptors: Keccak absorb, BLAKE2b, modexp,
/// SecretSlot HMAC/IV12, Adler-32 combine, the IEEE CRC-32 HW leaf, and u8-vec LE word stores.
pub fn xa_word_rt_arity3_p(rtn: Val) -> Val {
    xa_str_in(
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
    )
}

/// Runtime labels taking exactly five arguments for the backend ABI descriptors: parameterized BLAKE2b, SecretSlot AEAD,
/// u8-vec-copy, and R4 5-arg hardware leaves.
pub fn xa_word_rt_arity5_p(rtn: Val) -> Val {
    xa_str_in(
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
    )
}

/// Runtime labels taking exactly six arguments for the backend ABI descriptors: R4 6-arg builtins and HW leaves.
pub fn xa_word_rt_arity6_p(rtn: Val) -> Val {
    xa_str_in(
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
    )
}

/// Runtime labels taking exactly seven arguments for the backend ABI descriptors: R4 deinterleave/interleave.
pub fn xa_word_rt_arity7_p(rtn: Val) -> Val {
    xa_str_in(
        rtn,
        "rt_b_u8_vec_deinterleave",
        "rt_fbip_u8_vec_deinterleave",
        "rt_b_u8_vec_interleave",
        "rt_fbip_u8_vec_interleave",
        "rt_b_i32_vec_argon2_fill_block",
        "rt_fbip_i32_vec_argon2_fill_block"
    )
}

/// Runtime labels taking exactly eight arguments for the backend ABI descriptors: R4 8-arg builtins.
pub fn xa_word_rt_arity8_p(rtn: Val) -> Val {
    xa_str_in(
        rtn,
        "rt_b_u8_vec_byte_op",
        "rt_fbip_u8_vec_byte_op",
        "rt_b_u8_vec_macc_u8",
        "rt_fbip_u8_vec_macc_u8",
        "rt_b_u8_vec_resample_h",
        "rt_fbip_u8_vec_resample_h",
        "rt_b_u8_vec_resample_v16",
        "rt_fbip_u8_vec_resample_v16"
    )
}

/// Runtime labels taking exactly four arguments for the backend ABI descriptors: the range hashes, AEAD seal/open, the
/// Keccak sponge, the NTT, the SHA-512 hardware compressor, IEEE CRC-32 / Adler-32 checksums, and u8-vec-fill.
pub fn xa_word_rt_arity4_p(rtn: Val) -> Val {
    xa_str_in(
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
    )
}

/// True when both backend kits give runtime label `rtn` the fixed arity `n`.
pub fn xa_word_abi_arity_ok_p(rtn: Val, n: Val) -> Val {
    ((xa_be_x64_rt_fixed_arity_1(rtn) == n) && (xa_be_a64_rt_fixed_arity_1(rtn) == n))
}

/// Backend ABI regression check run by xa-be-x64-selftest: both kits give the range hashes arity 4, the float
/// appends arity 2 and the IEEE-754 bit casts arity 1; raises on any mismatch.
pub fn xa_word_abi_selftest() -> Val {
    if (al_truthy(&(xa_word_abi_arity_ok_p("rt_b_bytes_xxh32", 4))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_bytes_xxh64", 4))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_bytes_xxh64_low", 4))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_strbuf_push_f64", 2))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_fbip_strbuf_push_f32", 2))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_f64_to_bits", 1))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_bits_to_f64", 1))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_i64_popcnt", 1))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_i64_ctz", 1))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_i64_clz", 1))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_i64_bit_raw", 1))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_bytes_blake2b", 3))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_bytes_blake2b_param", 5))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_bytes_sha1", 1))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_bytes_hmac_sha1", 2))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_bytes_hmac_sha256_init", 1))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_bytes_hmac_sha256_mac", 2))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_bytes_modexp_ct", 3))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_crc32_ieee_str", 4))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_crc32_ieee_u8_vec", 4))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_adler32_update", 4))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_adler32_combine", 3))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_u8_vec_u16_at", 2))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_u8_vec_u32_at", 2))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_u8_vec_u56_at", 2))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_u8_vec_set_u16", 3))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_set_u16", 3))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_u8_vec_set_u32", 3))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_set_u32", 3))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_u8_vec_set_u56", 3))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_set_u56", 3))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_u8_vec_copy", 5))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_copy", 5))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_u8_vec_fill", 4))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_fill", 4))) &&
        al_truthy(&(xa_word_abi_arity_ok_p("rt_b_u8_vec_eq_range", 5)))) {
        true
    } else {
        panic!("{}", "x64 selftest: word builtin runtime arity regression (range hashes 4, float appends 2, bit casts 1)");
    }
}

/// Byte width of an append routine (`rt_b_` or `rt_fbip_strbuf_push_uN`), or 0 for any other label.
pub fn xa_word_push_rt_width(rtn: Val) -> Val {
    if al_truthy(&(xa_str_in(rtn, "rt_b_strbuf_push_u16", "rt_fbip_strbuf_push_u16"))) {
        2
    } else if al_truthy(&(xa_str_in(rtn, "rt_b_strbuf_push_u32", "rt_fbip_strbuf_push_u32"))) {
        4
    } else if al_truthy(&(xa_str_in(rtn, "rt_b_strbuf_push_u56", "rt_fbip_strbuf_push_u56"))) {
        7
    } else if al_truthy(&(xa_str_in(rtn, "rt_b_strbuf_push_u64", "rt_fbip_strbuf_push_u64"))) {
        8
    } else {
        0
    }
}

/// Byte width of a float append routine (`rt_b_` or `rt_fbip_strbuf_push_f64` / `_f32`), or 0 for any other label.
pub fn xa_word_pushf_rt_width(rtn: Val) -> Val {
    if al_truthy(&(xa_str_in(rtn, "rt_b_strbuf_push_f64", "rt_fbip_strbuf_push_f64"))) {
        8
    } else if al_truthy(&(xa_str_in(rtn, "rt_b_strbuf_push_f32", "rt_fbip_strbuf_push_f32"))) {
        4
    } else {
        0
    }
}

/// Byte width of an inline u8-vec little-endian word load (`rt_b_u8_vec_u{16,32,56}_at`), or 0.
pub fn xa_word_u8load_width(rtn: Val) -> Val {
    if (rtn == "rt_b_u8_vec_u16_at") {
        2
    } else if (rtn == "rt_b_u8_vec_u32_at") {
        4
    } else if (rtn == "rt_b_u8_vec_u56_at") {
        7
    } else {
        0
    }
}

/// Byte width of an affine inline u8-vec little-endian word store (`rt_fbip_u8_vec_set_u{16,32,56}`), or 0.
pub fn xa_word_u8set_width(rtn: Val) -> Val {
    if (rtn == "rt_fbip_u8_vec_set_u16") {
        2
    } else if (rtn == "rt_fbip_u8_vec_set_u32") {
        4
    } else if (rtn == "rt_fbip_u8_vec_set_u56") {
        7
    } else {
        0
    }
}

/// Load kind of a string word read routine for xa-air-h2l-emit-str-word, or nil for any other label. The 64-bit
/// loads (`i64s` signed, `u64` unsigned) return a BigInt for a word outside the fixnum range.
pub fn xa_word_load_rt_kind(rtn: Val) -> Val {
    if (rtn == "rt_b_bytes_u32_at") {
        "i32"
    } else if (rtn == "rt_b_bytes_u16_at") {
        "i16"
    } else if (rtn == "rt_b_bytes_u56_at") {
        "u56"
    } else if (rtn == "rt_b_bytes_u16be_at") {
        "be16"
    } else if (rtn == "rt_b_bytes_u32be_at") {
        "be32"
    } else if (rtn == "rt_b_bytes_i64_at") {
        "i64s"
    } else if (rtn == "rt_b_bytes_u64_at") {
        "u64"
    } else {
        None
    }
}

/// Selects the word builtin `call.rt` sites lowered inline by xa-air-h2l-word-emit: a word load on a proven string,
/// a u8-vec LE word load, an affine integer or float append (`rt_fbip_strbuf_push_uN`, `_f64`, `_f32`) and `fxmulhi`,
/// each with two tagged `val` arguments.
pub fn xa_air_h2l_word_p(cname: Val, args: Val, orig_args: Val, ak1: Val, kmap: Val, valtbl: Val, dst: Val) -> Val {
    if (xa_list_len(args) == 3) {
        if (xa_air_v_op_type(nth(1, args), valtbl) == "val") {
            if (xa_air_v_op_type(nth(2, args), valtbl) == "val") {
                (if (!xa_word_load_rt_kind(cname).is_none()) { xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "string") } else { (if (xa_word_u8load_width(cname) > 0) { ((!dst.is_none()) && al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))) } else { (if (cname == "rt_b_fxmulhi") { (!dst.is_none()) } else { (if (xa_word_push_rt_width(cname) > 0) { if al_truthy(&(string_eq_at(cname, 0, "rt_fbip_"))) {
                    ((!dst.is_none()) && al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")))
                } else {
                    None
                } } else { (if (xa_word_pushf_rt_width(cname) > 0) { xa_air_h2l_word_pushf_p(cname, args, valtbl, dst) } else { None }) }) }) }) })
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Selects the affine float appends lowered inline (`rt_fbip_strbuf_push_f64` / `_f32` on a named builder, with two
/// tagged arguments and a destination). The H-to-L box-elision scan applies the same test, since such a site reads
/// its value from `f64-unbox-map` when the producer's box was elided.
pub fn xa_air_h2l_word_pushf_p(cname: Val, args: Val, valtbl: Val, dst: Val) -> Val {
    if al_truthy(&(string_eq_at(cname, 0, "rt_fbip_"))) {
        (
            (xa_word_pushf_rt_width(cname) > 0) &&
            (
                (xa_list_len(args) == 3) &&
                (
                    (!dst.is_none()) &&
                    (
                        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
                        (
                            (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
                            (xa_air_v_op_type(nth(2, args), valtbl) == "val")
                        )
                    )
                )
            )
        )
    } else {
        None
    }
}

/// Lowers a call accepted by xa-air-h2l-word-p. A constant or proven-fixnum operand drops its tag check.
pub fn xa_air_h2l_word_emit(cname: Val, args: Val, orig_args: Val, ak1: Val, ak2: Val, kmap: Val, valtbl: Val, blocks: Val, dst: Val, st: Val) -> Val {
    let a1 = nth(1, args);
    let a2 = nth(2, args);
    let c2 = xa_air_h2l_const_fixnum(a2, valtbl, blocks);
    let kf2 = if (ak2 == "fix") {
        true
    } else {
        al_or(
            xa_air_h2l_op_is_kind_p(a2, kmap, "fix"),
            || xa_air_h2l_op_known_fix_p(a2, valtbl, blocks)
        )
    };
    let lk = xa_word_load_rt_kind(cname);
    let u8w = xa_word_u8load_width(cname);
    if (!lk.is_none()) {
        let ck = xa_air_h2l_const_nonneg_idx(a2, None, c2, 268435450);
        xa_air_h2l_emit_str_word(a1, a2, None, true, kf2, ck, lk, cname, dst, st)
    } else if (u8w > 0) {
        let ck = xa_air_h2l_const_nonneg_idx(a2, None, c2, 268435450);
        let kv = xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "u8-vec");
        xa_air_h2l_word_emit_u8load(a1, a2, kv, kf2, ck, u8w, cname, dst, st)
    } else if (cname == "rt_b_fxmulhi") {
        let c1 = xa_air_h2l_const_fixnum(a1, valtbl, blocks);
        xa_air_h2l_word_emit_mulhi(a1, a2, if (!c1.is_none()) {
            true
        } else {
            xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)
        }, (if (!c2.is_none()) { true } else { kf2 }), c1, c2, dst, st)
    } else if (xa_word_pushf_rt_width(cname) > 0) {
        xa_air_h2l_word_emit_push(args, xa_word_pushf_rt_width(cname), xa_air_h2l_arg_kind_p(2, ak2, orig_args, args, kmap, "f64"), true, xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "strbuf"), dst, st)
    } else {
        xa_air_h2l_word_emit_push(args, xa_word_push_rt_width(cname), kf2, None, xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "strbuf"), dst, st)
    }
}

/// `fxmulhi`: the signed high word of the tagged product is floor(a * b / 2^58); doubling it and clearing the low
/// three bits gives the tagged floor(a * b / 2^60), wrapping only for a = b = -2^60. The final `and -8` (not the
/// equal `(H & -4) << 1`) lets alien-ir-verify prove a tagged fixnum live across safepoints. Non-fixnums trap.
pub fn xa_air_h2l_word_emit_mulhi(a_op: Val, b_op: Val, a_fix: Val, b_fix: Val, a_const: Val, b_const: Val, dst: Val, st: Val) -> Val {
    let gr = xa_air_h2l_guard_fx2(a_op, b_op, a_fix, b_fix, a_const, b_const, st);
    let hr = xa_air_h2l_emit_fresh("i64", "l.mulh", vec![nth(0, gr), nth(1, gr)], nth(2, gr));
    let sr = xa_air_h2l_emit_fresh(
        "i64",
        "l.shl",
        vec![vec![sym("var"), head(hr)], vec![sym("imm-i"), 1]],
        tail(hr)
    );
    let mr = xa_air_h2l_emit_fresh(
        "i64",
        "l.and",
        vec![vec![sym("var"), head(sr)], vec![sym("imm-i"), -8]],
        tail(sr)
    );
    xa_air_h2l_emit_dst(
        dst,
        "val",
        "l.fix.word",
        vec![vec![sym("var"), head(mr)]],
        vec![vec!["tag0", true]],
        tail(mr)
    )
}

/// Continue in a fresh block when the `b1` comparison `cmp` holds, else branch to `fail`.
pub fn xa_air_h2l_word_guard(cmp: Val, args: Val, fail: Val, src: Val, st: Val) -> Val {
    let test = xa_air_h2l_emit_fresh("b1", cmp, args, st);
    let next = xa_air_h2l_fresh_blk(tail(test));
    let __th_1 = tail(next);
    let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(test), head(next), None, fail, None, src), __th_1);
    xa_air_h2l_open_blk(head(next), None, None, __th_2)
}

/// In-place ownership guard of the inline FBIP fast paths for a tagged heap object `v-op` (a string builder; the
/// packed-vector setters emit the same probe): `rt_w1d_vec_writable` on its base address, the nursery or current
/// arena, or old space outside arenas and the sandbox, exactly the test the runtime FBIP routines and
/// `rt_w1d_strbuf_writable` apply, so large builders stay inline (x86-64 expands the probe without a call). Returns
/// the state in the block where `v-op` may be updated in place; a frozen, arena-foreign or sandboxed object
/// branches to `fail`.
pub fn xa_air_h2l_word_owner_guard(v_op: Val, fail: Val, src: Val, st: Val) -> Val {
    let vw = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![v_op], st);
    let obj = xa_air_h2l_emit_fresh(
        "i64",
        "l.sub",
        vec![vec![sym("var"), head(vw)], vec![sym("imm-i"), 5]],
        tail(vw)
    );
    let own = xa_air_h2l_emit_fresh(
        "i64",
        "call.rt",
        vec![vec![sym("imm-sym"), "rt_w1d_vec_writable"], vec![sym("var"), head(obj)]],
        tail(obj)
    );
    xa_air_h2l_word_guard("l.ne", vec![vec![sym("var"), head(own)], vec![sym("imm-i"), 0]], fail, src, tail(own))
}

/// Store the low `k` bytes of raw word `raw` at the builder's length `n`: one exact-width store for 2, 4 or 8 bytes,
/// one 8-byte store for 7 (the guard reserved 8 bytes; the extra byte lies past the new length and is never read).
pub fn xa_air_h2l_word_push_store(sb_op: Val, n_op: Val, raw_op: Val, k: Val, st: Val) -> Val {
    let sty = (if (k == 2) { "i16" } else { (if (k == 4) { "i32" } else { "i64" }) });
    let vr = if (sty == "i64") {
        cons(raw_op, st)
    } else {
        {
            let tr = xa_air_h2l_emit_fresh(sty, "l.trunc", vec![vec![sym("imm-type"), sty], raw_op], st);
            cons(vec![sym("var"), head(tr)], tail(tr))
        }
    };
    xa_air_h2l_emit_facts(
        None,
        "l.storex",
        vec![
            vec![sym("imm-type"), sty],
            sb_op,
            n_op,
            vec![sym("imm-i"), 1],
            vec![sym("imm-i"), 19],
            head(vr)
        ],
        None,
        None,
        tail(vr)
    )
}

/// Inline an affine strbuf integer or float append into a writable builder with room for the store
/// (xa-air-h2l-word-owner-guard: the nursery or current arena, or old space outside arenas, so large builders stay
/// inline): length and capacity loads, the store and a length bump. Sandbox mode 2, a non-builder, a frozen or short
/// builder and a value outside the inline case (a non-fixnum for the integer appends, BigInts included; anything but
/// an f64 for the float appends, integers included) branch to the cold `rt_fbip_strbuf_push_*` routine, which owns
/// those cases. `kf` proves the value a fixnum (integer) or an f64 (`float`), and `ksb` the builder (its tag and
/// subtag guards are skipped). The value check comes first, so the sandbox check heads the checks the writable-flag
/// pass (xa-air-opt-pwf-fn) elides.
pub fn xa_air_h2l_word_emit_push(args: Val, k: Val, kf: Val, float_2: Val, ksb: Val, dst: Val, st: Val) -> Val {
    let sb_op = nth(1, args);
    let x_op = nth(2, args);
    let uv = (if al_truthy(&(float_2)) { xa_air_h2l_lookup_unboxed_f64(x_op, st) } else { None });
    let src = xa_air_h2l_st_src(st);
    let slow = xa_air_h2l_fresh_blk(st);
    let fail = head(slow);
    let join = xa_air_h2l_fresh_blk(tail(slow));
    let xr = xa_air_h2l_word_push_val(x_op, float_2, kf, fail, src, tail(join));
    let sbm = xa_air_h2l_emit_fresh(
        "i64",
        "l.tc.load",
        vec![vec![sym("imm-type"), "i64"], vec![sym("imm-sym"), "sandbox"]],
        tail(xr)
    );
    let s0 = xa_air_h2l_word_guard("l.ne", vec![vec![sym("var"), head(sbm)], vec![sym("imm-i"), 2]], fail, src, tail(sbm));
    let s1 = (if al_truthy(&(ksb)) { s0 } else { xa_air_h2l_emit_subtag_guard(sb_op, 208, fail, src, s0) });
    let s3 = xa_air_h2l_word_owner_guard(sb_op, fail, src, s1);
    let nr = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], sb_op, vec![sym("imm-i"), 3]],
        s3
    );
    let capr = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], sb_op, vec![sym("imm-i"), 11]],
        tail(nr)
    );
    let endr = xa_air_h2l_emit_fresh(
        "i64",
        "l.add",
        vec![vec![sym("var"), head(nr)], vec![sym("imm-i"), (if (k == 7) { 8 } else { k })]],
        tail(capr)
    );
    let s4 = xa_air_h2l_word_guard("l.ule", vec![vec![sym("var"), head(endr)], vec![sym("var"), head(capr)]], fail, src, tail(endr));
    let rw = xa_air_h2l_word_push_raw(x_op, (if al_truthy(&(float_2)) { k } else { 0 }), head(xr), s4);
    let s5 = xa_air_h2l_word_push_store(sb_op, vec![sym("var"), head(nr)], head(rw), k, tail(rw));
    let n1 = xa_air_h2l_emit_fresh("i64", "l.add", vec![vec![sym("var"), head(nr)], vec![sym("imm-i"), k]], s5);
    let s6 = xa_air_h2l_emit_facts(
        None,
        "l.store",
        vec![vec![sym("imm-type"), "i64"], sb_op, vec![sym("imm-i"), 3], vec![sym("var"), head(n1)]],
        None,
        None,
        tail(n1)
    );
    let s7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), vec![xa_air_v_op_arg1(sb_op)], src), s6);
    let s8 = xa_air_h2l_open_blk(fail, None, vec!["cold"], s7);
    let ret = xa_air_h2l_word_push_cold(args, uv, s8);
    let s9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), vec![head(ret)], src), tail(ret));
    xa_air_h2l_open_blk(head(join), vec![vec![dst, "val", None]], None, s9)
}

/// Value check of an inline append, as `(f64-var . state)`: the fixnum tag guard of an integer append (skipped when
/// `kf` proves it; no f64), or the unboxed f64 of a float append (the elided box's value, a proven f64's payload or a
/// checked f64 box; anything else, an integer included, branches to `fail`).
pub fn xa_air_h2l_word_push_val(x_op: Val, float_2: Val, kf: Val, fail: Val, src: Val, st: Val) -> Val {
    if al_truthy(&(float_2)) {
        xa_air_h2l_unbox_f64_chk(x_op, kf, fail, src, st)
    } else if al_truthy(&(kf)) {
        cons(None, st)
    } else {
        cons(None, xa_air_h2l_emit_fix_guard(x_op, fail, src, st))
    }
}

/// Raw little-endian word an inline append stores, as `(operand . state)`: the untagged fixnum `x-op` (`fk` 0), the
/// bits of the f64 `fv` (`fk` 8), or the zero-extended bits of its single rounding (`fk` 4, like f32-vec-set).
pub fn xa_air_h2l_word_push_raw(x_op: Val, fk: Val, fv: Val, st: Val) -> Val {
    if (fk == 8) {
        let b = xa_air_h2l_emit_fresh(
            "i64",
            "l.bitcast",
            vec![vec![sym("imm-type"), "i64"], vec![sym("var"), fv]],
            st
        );
        cons(vec![sym("var"), head(b)], tail(b))
    } else if (fk == 4) {
        let c = xa_air_h2l_emit_fresh("f32", "l.cvt.f32.f64", vec![vec![sym("var"), fv]], st);
        let b = xa_air_h2l_emit_fresh(
            "i32",
            "l.bitcast",
            vec![vec![sym("imm-type"), "i32"], vec![sym("var"), head(c)]],
            tail(c)
        );
        let z = xa_air_h2l_emit_fresh(
            "i64",
            "l.zext",
            vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(b)]],
            tail(b)
        );
        cons(vec![sym("var"), head(z)], tail(z))
    } else {
        let xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], st);
        let raw = xa_air_h2l_emit_fresh(
            "i64",
            "l.sar",
            vec![vec![sym("var"), head(xw)], vec![sym("imm-i"), 3]],
            tail(xw)
        );
        cons(vec![sym("var"), head(raw)], tail(raw))
    }
}

/// Cold call of an inline append: the original runtime call, re-boxing an elided f64 operand from its unboxed value
/// `uv` (nil when the operand is an ordinary tagged value).
pub fn xa_air_h2l_word_push_cold(args: Val, uv: Val, st: Val) -> Val {
    if uv.is_none() {
        xa_air_h2l_emit_fresh("val", "call.rt", args, st)
    } else {
        let bx = xa_air_h2l_box_f64_to(uv, None, None, None, st);
        xa_air_h2l_emit_fresh(
            "val",
            "call.rt",
            vec![nth(0, args), nth(1, args), vec![sym("var"), head(bx)]],
            tail(bx)
        )
    }
}

/// Bytes spanned by a string word load kind (see xa-air-h2l-emit-str-word).
pub fn xa_air_h2l_word_span(ty: Val) -> Val {
    if (ty == "i8") {
        1
    } else if al_truthy(&(xa_str_in(ty, "i16", "be16"))) {
        2
    } else if (ty == "u56") {
        7
    } else if al_truthy(&(xa_str_in(ty, "i64s", "u64"))) {
        8
    } else {
        4
    }
}

/// `(memory-type . payload-displacement)` of a string word load kind. The payload starts at +14 from the tagged
/// pointer; `be16` reads the 32-bit word ending at offset + 2 and `u56` the 64-bit word ending at offset + 7, so
/// neither touches a byte past the string (both stay inside the length word at offset 0).
pub fn xa_air_h2l_word_mem(ty: Val) -> Val {
    if (ty == "u56") {
        cons("i64", 13)
    } else if (ty == "be16") {
        cons("i32", 12)
    } else if (ty == "be32") {
        cons("i32", 14)
    } else if al_truthy(&(xa_str_in(ty, "i64s", "u64"))) {
        cons("i64", 14)
    } else {
        cons(ty, 14)
    }
}

/// Turn the loaded `mty` word `wv` into the zero-extended unsigned value of load kind `ty` (the 64-bit kinds keep
/// the whole word): `(var . state)`.
pub fn xa_air_h2l_word_value(ty: Val, mty: Val, wv: Val, st: Val) -> Val {
    if al_truthy(&(xa_str_in(ty, "i64s", "u64"))) {
        cons(wv, st)
    } else if (ty == "u56") {
        xa_air_h2l_emit_fresh("i64", "l.shr", vec![vec![sym("var"), wv], vec![sym("imm-i"), 8]], st)
    } else if al_truthy(&(xa_str_in(ty, "be16", "be32"))) {
        let sw = xa_air_h2l_emit_fresh(mty, "l.bswap", vec![vec![sym("var"), wv]], st);
        let zr = xa_air_h2l_emit_fresh(
            "i64",
            "l.zext",
            vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(sw)]],
            tail(sw)
        );
        if (ty == "be32") {
            zr
        } else {
            xa_air_h2l_emit_fresh(
                "i64",
                "l.and",
                vec![vec![sym("var"), head(zr)], vec![sym("imm-i"), 65535]],
                tail(zr)
            )
        }
    } else {
        xa_air_h2l_emit_fresh("i64", "l.zext", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), wv]], st)
    }
}

/// Emit the string tag and fixnum index checks of a word load (each skipped when proven) and return the state
/// positioned in the block where both passed; a failed check branches to `sblk`.
pub fn xa_air_h2l_word_str_guards(s_op: Val, idx_op: Val, known_str: Val, idx_known: Val, sblk: Val, src: Val, st1: Val) -> Val {
    if (al_truthy(&(known_str)) && al_truthy(&(idx_known))) {
        st1
    } else if al_truthy(&(known_str)) {
        let brl = xa_air_h2l_fresh_blk(st1);
        let lblk = head(brl);
        let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![idx_op], tail(brl));
        let itr = xa_air_h2l_emit_fresh(
            "i64",
            "l.and",
            vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 7]],
            tail(wir)
        );
        let ifr = xa_air_h2l_emit_fresh(
            "b1",
            "l.eq",
            vec![vec![sym("var"), head(itr)], vec![sym("imm-i"), 0]],
            tail(itr)
        );
        let s0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr));
        xa_air_h2l_open_blk(lblk, None, None, s0)
    } else {
        let brl = xa_air_h2l_fresh_blk(st1);
        let lblk = head(brl);
        let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![s_op], tail(brl));
        let tgr = xa_air_h2l_emit_fresh(
            "i64",
            "l.and",
            vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]],
            tail(wr)
        );
        let i2r = xa_air_h2l_emit_fresh(
            "b1",
            "l.eq",
            vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 2]],
            tail(tgr)
        );
        let s0 = if al_truthy(&(idx_known)) {
            xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i2r), lblk, None, sblk, None, src), tail(i2r))
        } else {
            {
                let brix = xa_air_h2l_fresh_blk(tail(i2r));
                let ixblk = head(brix);
                let s0a = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i2r), ixblk, None, sblk, None, src), tail(brix));
                let s0b = xa_air_h2l_open_blk(ixblk, None, None, s0a);
                let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![idx_op], s0b);
                let itr = xa_air_h2l_emit_fresh(
                    "i64",
                    "l.and",
                    vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 7]],
                    tail(wir)
                );
                let ifr = xa_air_h2l_emit_fresh(
                    "b1",
                    "l.eq",
                    vec![vec![sym("var"), head(itr)], vec![sym("imm-i"), 0]],
                    tail(itr)
                );
                xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr))
            }
        };
        xa_air_h2l_open_blk(lblk, None, None, s0)
    }
}

/// The 64-bit loads keep only fixnum-range words inline, `raw` being the loaded word and `sh` its tagged shift:
/// `i64s` when shifting the tag back out restores the signed word, `u64` when the top four bits are clear. Any other
/// word branches to `sblk`, whose runtime call boxes the exact BigInt. Every narrower kind fits and passes `st` on.
pub fn xa_air_h2l_word_fix_check(ty: Val, raw: Val, sh: Val, sblk: Val, src: Val, st: Val) -> Val {
    if (ty == "i64s") {
        let back = xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), sh], vec![sym("imm-i"), 3]], st);
        xa_air_h2l_word_guard("l.eq", vec![vec![sym("var"), head(back)], vec![sym("var"), raw]], sblk, src, tail(back))
    } else if (ty == "u64") {
        let top = xa_air_h2l_emit_fresh("i64", "l.shr", vec![vec![sym("var"), raw], vec![sym("imm-i"), 60]], st);
        xa_air_h2l_word_guard("l.eq", vec![vec![sym("var"), head(top)], vec![sym("imm-i"), 0]], sblk, src, tail(top))
    } else {
        st
    }
}

/// Checked inline string read (`ty` "i8" for `byte`/`char-code-at`, else a word load) into a fixnum `dst`: a bad index
/// reaches the shared `bounds` trap and a failed guard re-runs `rtn`, so the hot path keeps no call and no join (a
/// 64-bit word outside the fixnum range joins from a cold `rtn` call that returns the exact BigInt).
pub fn xa_air_h2l_emit_str_word(s_op: Val, idx_op: Val, is_i64_idx: Val, known_str: Val, known_fix_idx: Val, const_k: Val, ty: Val, rtn: Val, dst: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let has_const_k = (!const_k.is_none());
    let span = xa_air_h2l_word_span(ty);
    let mem = xa_air_h2l_word_mem(ty);
    let idx_known = if al_truthy(&(is_i64_idx)) {
        is_i64_idx
    } else {
        (if al_truthy(&(known_fix_idx)) { known_fix_idx } else { has_const_k })
    };
    let brg = xa_air_h2l_fresh_blk(st);
    let brt = xa_air_h2l_ensure_type_trap_blk("bounds", src, tail(brg));
    let st4 = xa_air_h2l_word_str_guards(s_op, idx_op, known_str, idx_known, head(brg), src, tail(brt));
    let uir = xa_air_h2l_word_raw_idx(idx_op, is_i64_idx, const_k, st4);
    let lr = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], s_op, vec![sym("imm-i"), 6]],
        tail(uir)
    );
    let cr = xa_air_h2l_word_bounds_tr(head(uir), head(lr), span, ((span == 1) && (!al_truthy(&(has_const_k)))), head(brt), src, tail(lr));
    let st5 = {
        let __th_1 = tail(tail(cr));
        let __th_2 = xa_air_h2l_finish_local_trap_blk("bounds", head(brt), src, __th_1);
        xa_air_h2l_word_guard_trap((if al_truthy(&(known_str)) { idx_known } else { None }), head(brg), s_op, idx_op, is_i64_idx, rtn, src, __th_2)
    };
    let st6 = xa_air_h2l_open_blk(
        head(cr),
        (if (nth(1, cr)).is_none() { None } else { vec![vec![nth(1, cr), "i64", None]] }),
        None,
        st5
    );
    let ui_op = (if (nth(1, cr)).is_none() { head(uir) } else { vec![sym("var"), nth(1, cr)] });
    let b8r = if al_truthy(&(has_const_k)) {
        xa_air_h2l_emit_fresh(
            head(mem),
            "l.load",
            vec![vec![sym("imm-type"), head(mem)], s_op, vec![sym("imm-i"), (tail(mem) + const_k)]],
            st6
        )
    } else {
        xa_air_h2l_emit_fresh(
            head(mem),
            "l.loadx",
            vec![
                vec![sym("imm-type"), head(mem)],
                s_op,
                ui_op,
                vec![sym("imm-i"), 1],
                vec![sym("imm-i"), tail(mem)]
            ],
            st6
        )
    };
    let zr = xa_air_h2l_word_value(ty, head(mem), head(b8r), tail(b8r));
    let shr = xa_air_h2l_emit_fresh(
        "i64",
        "l.shl",
        vec![vec![sym("var"), head(zr)], vec![sym("imm-i"), 3]],
        tail(zr)
    );
    if al_truthy(&(xa_str_in(ty, "i64s", "u64"))) {
        xa_air_h2l_word_emit_wide(ty, head(zr), head(shr), s_op, idx_op, is_i64_idx, rtn, dst, src, tail(shr))
    } else {
        xa_air_h2l_emit_dst(
            dst,
            "val",
            "l.fix.word",
            vec![vec![sym("var"), head(shr)]],
            vec![vec!["tag0", true]],
            tail(shr)
        )
    }
}

/// Tags the 64-bit word `raw` (tagged shift `sh`) into `dst` when it fits a fixnum (xa-air-h2l-word-fix-check); any
/// other word joins from a cold `rtn` call on the original operands, which returns the exact BigInt.
pub fn xa_air_h2l_word_emit_wide(ty: Val, raw: Val, sh: Val, s_op: Val, idx_op: Val, is_i64_idx: Val, rtn: Val, dst: Val, src: Val, st: Val) -> Val {
    let brs = xa_air_h2l_fresh_blk(st);
    let sblk = head(brs);
    let brj = xa_air_h2l_fresh_blk(tail(brs));
    let jblk = head(brj);
    let stf = xa_air_h2l_word_fix_check(ty, raw, sh, sblk, src, tail(brj));
    let fwr = xa_air_h2l_emit_fresh_attrs(
        "val",
        "l.fix.word",
        vec![vec![sym("var"), sh]],
        vec![vec!["tag0", true]],
        stf
    );
    let st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr)], src), tail(fwr));
    let st8 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st7);
    let boxr = (if al_truthy(&(is_i64_idx)) { xa_air_h2l_box_i64_idx(idx_op, st8) } else { cons(idx_op, st8) });
    let svr = xa_air_h2l_emit_fresh(
        "val",
        "call.rt",
        vec![vec![sym("imm-sym"), rtn], s_op, head(boxr)],
        tail(boxr)
    );
    let st9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
    xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st9)
}

/// Check untagged `ui-op` (first byte, then a word's last) against length `n` into a fresh load block, else `tblk`;
/// `rebase` re-enters a negative index plus `n` from a cold block. Returns `(load-blk index-param-or-nil . st)`.
pub fn xa_air_h2l_word_bounds_tr(ui_op: Val, n: Val, span: Val, rebase: Val, tblk: Val, src: Val, st: Val) -> Val {
    let brl = xa_air_h2l_fresh_blk(st);
    let pr = (if al_truthy(&(rebase)) { xa_air_h2l_fresh_val(tail(brl)) } else { cons(None, tail(brl)) });
    let st1 = (if (al_truthy(&(rebase)) && (!(al_eq(xa_air_v_op_tag(ui_op), sym("var"))))) { {
        let ar = xa_air_h2l_emit_fresh("i64", "l.add", vec![vec![sym("var"), n], ui_op], tail(pr));
        let c2 = xa_air_h2l_emit_fresh(
            "b1",
            "l.ult",
            vec![vec![sym("var"), head(ar)], vec![sym("var"), n]],
            tail(ar)
        );
        xa_air_h2l_close_blk(
            xa_air_h2l_br_term(head(c2), head(brl), vec![head(ar)], tblk, None, src),
            tail(c2)
        )
    } } else { (if al_truthy(&(rebase)) { {
        let c1 = xa_air_h2l_emit_fresh("b1", "l.ult", vec![ui_op, vec![sym("var"), n]], tail(pr));
        let brn = xa_air_h2l_fresh_blk(tail(c1));
        let s0 = {
            let __th_1 = tail(brn);
            let __th_2 = xa_air_h2l_close_blk(
                xa_air_h2l_br_term(head(c1), head(brl), vec![xa_air_v_op_arg1(ui_op)], head(brn), None, src),
                __th_1
            );
            xa_air_h2l_open_blk(head(brn), None, vec!["cold"], __th_2)
        };
        let ar = xa_air_h2l_emit_fresh("i64", "l.add", vec![ui_op, vec![sym("var"), n]], s0);
        let c2 = xa_air_h2l_emit_fresh(
            "b1",
            "l.ult",
            vec![vec![sym("var"), head(ar)], vec![sym("var"), n]],
            tail(ar)
        );
        xa_air_h2l_close_blk(
            xa_air_h2l_br_term(head(c2), head(brl), vec![head(ar)], tblk, None, src),
            tail(c2)
        )
    } } else { {
        let c1 = xa_air_h2l_emit_fresh("b1", "l.ult", vec![ui_op, vec![sym("var"), n]], tail(pr));
        let more = xa_air_h2l_fresh_blk(tail(c1));
        let c2 = if (span == 1) {
            cons(head(c1), tail(more))
        } else {
            {
                let s0 = {
                    let __th_1 = tail(more);
                    let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(c1), head(more), None, tblk, None, src), __th_1);
                    xa_air_h2l_open_blk(head(more), None, None, __th_2)
                };
                let last = xa_air_h2l_emit_fresh("i64", "l.add", vec![ui_op, vec![sym("imm-i"), al_wrap((span - 1))]], s0);
                xa_air_h2l_emit_fresh(
                    "b1",
                    "l.ult",
                    vec![vec![sym("var"), head(last)], vec![sym("var"), n]],
                    tail(last)
                )
            }
        };
        xa_air_h2l_close_blk(xa_air_h2l_br_term(head(c2), head(brl), None, tblk, None, src), tail(c2))
    } }) });
    cons(head(brl), cons(head(pr), st1))
}

/// Unless `skip`, emit the cold block `gblk` of a failed string or index guard: `rtn` on the original operands (a raw
/// i64 index boxed, saturating) raises the exact error.
pub fn xa_air_h2l_word_guard_trap(skip: Val, gblk: Val, s_op: Val, idx_op: Val, is_i64_idx: Val, rtn: Val, src: Val, st: Val) -> Val {
    if al_truthy(&(skip)) {
        st
    } else {
        let st1 = xa_air_h2l_open_blk(gblk, None, vec!["cold"], st);
        let boxr = (if al_truthy(&(is_i64_idx)) { xa_air_h2l_box_i64_idx(idx_op, st1) } else { cons(idx_op, st1) });
        xa_air_h2l_close_trap_call(rtn, s_op, head(boxr), src, tail(boxr))
    }
}

/// Raw string index operand of a checked read: the constant offset, the raw i64 index, or the untagged fixnum
/// index, as `(operand . state)`.
pub fn xa_air_h2l_word_raw_idx(idx_op: Val, is_i64_idx: Val, const_k: Val, st: Val) -> Val {
    if (!const_k.is_none()) {
        cons(vec![sym("imm-i"), const_k], st)
    } else if al_truthy(&(is_i64_idx)) {
        cons(idx_op, st)
    } else {
        let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![idx_op], st);
        let sr = xa_air_h2l_emit_fresh(
            "i64",
            "l.sar",
            vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 3]],
            tail(wir)
        );
        cons(vec![sym("var"), head(sr)], tail(sr))
    }
}

/// Unsigned bounds check of a span-byte string read at raw index ui-op against the length at +6: the first byte,
/// then (span > 1) the last one, since adding span - 1 to an index below the length cannot wrap. Returns the state
/// opened in `fblk`, where both held; a failure branches to `sblk`.
pub fn xa_air_h2l_word_bounds(s_op: Val, ui_op: Val, span: Val, fblk: Val, sblk: Val, src: Val, st: Val) -> Val {
    let lr = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], s_op, vec![sym("imm-i"), 6]],
        st
    );
    let bndr = if (span == 1) {
        xa_air_h2l_emit_fresh("b1", "l.ult", vec![ui_op, vec![sym("var"), head(lr)]], tail(lr))
    } else {
        {
            let first = xa_air_h2l_emit_fresh("b1", "l.ult", vec![ui_op, vec![sym("var"), head(lr)]], tail(lr));
            let more = xa_air_h2l_fresh_blk(tail(first));
            let sb = {
                let __th_1 = tail(more);
                let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(first), head(more), None, sblk, None, src), __th_1);
                xa_air_h2l_open_blk(head(more), None, None, __th_2)
            };
            let last = xa_air_h2l_emit_fresh("i64", "l.add", vec![ui_op, vec![sym("imm-i"), al_wrap((span - 1))]], sb);
            xa_air_h2l_emit_fresh(
                "b1",
                "l.ult",
                vec![vec![sym("var"), head(last)], vec![sym("var"), head(lr)]],
                tail(last)
            )
        }
    };
    let __th_1 = tail(bndr);
    let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), fblk, None, sblk, None, src), __th_1);
    xa_air_h2l_open_blk(fblk, None, None, __th_2)
}

/// Selects the float string load `call.rt` sites lowered inline by xa-air-h2l-word-emit-f64 (two tagged arguments);
/// the H-to-L box-elision scan uses the same test, since every such site joins an unboxed f64.
pub fn xa_air_h2l_word_f64_p(cname: Val, args: Val, valtbl: Val) -> Val {
    if al_truthy(&(xa_word_rt_f64_p(cname))) {
        (
            (xa_list_len(args) == 3) &&
            (
                (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
                (xa_air_v_op_type(nth(2, args), valtbl) == "val")
            )
        )
    } else {
        None
    }
}

/// Load the float at raw index ui-op (constant offset ck when known) as `(f64-var . state)`: one unaligned f64 load,
/// an f32 load widened by `l.cvt.f64.f32` (exact), or a byte-swapped i64 bitcast to f64 for the big-endian load.
pub fn xa_air_h2l_word_f64_load(cname: Val, s_op: Val, ui_op: Val, ck: Val, st: Val) -> Val {
    let mty = (if (cname == "rt_b_bytes_f64_at") { "f64" } else { (if (cname == "rt_b_bytes_f32_at") { "f32" } else { "i64" }) });
    let lr = if ck.is_none() {
        xa_air_h2l_emit_fresh(
            mty,
            "l.loadx",
            vec![vec![sym("imm-type"), mty], s_op, ui_op, vec![sym("imm-i"), 1], vec![sym("imm-i"), 14]],
            st
        )
    } else {
        xa_air_h2l_emit_fresh(
            mty,
            "l.load",
            vec![vec![sym("imm-type"), mty], s_op, vec![sym("imm-i"), (14 + ck)]],
            st
        )
    };
    if (mty == "f64") {
        lr
    } else if (mty == "f32") {
        xa_air_h2l_emit_fresh("f64", "l.cvt.f64.f32", vec![vec![sym("var"), head(lr)]], tail(lr))
    } else {
        let sw = xa_air_h2l_emit_fresh("i64", "l.bswap", vec![vec![sym("var"), head(lr)]], tail(lr));
        xa_air_h2l_emit_fresh(
            "f64",
            "l.bitcast",
            vec![vec![sym("imm-type"), "f64"], vec![sym("var"), head(sw)]],
            tail(sw)
        )
    }
}

/// Lowers a float string load inline: string tag and fixnum index guards (each skipped when proven), the unsigned
/// bounds check, one load converted to an unboxed f64 and its box, which an f64 consumer elides. A failed check
/// calls the runtime routine (cold) for the error, whose boxed result the join unboxes.
pub fn xa_air_h2l_word_emit_f64(cname: Val, args: Val, orig_args: Val, ak1: Val, ak2: Val, kmap: Val, valtbl: Val, blocks: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    let s_op = nth(1, args);
    let idx_op = nth(2, args);
    let ck = xa_air_h2l_const_nonneg_idx(
        idx_op,
        None,
        xa_air_h2l_const_fixnum(idx_op, valtbl, blocks),
        268435450
    );
    let kf = if (!ck.is_none()) {
        true
    } else {
        if (ak2 == "fix") {
            true
        } else {
            al_or(
                xa_air_h2l_op_is_kind_p(idx_op, kmap, "fix"),
                || xa_air_h2l_op_known_fix_p(idx_op, valtbl, blocks)
            )
        }
    };
    let src = xa_air_h2l_st_src(st);
    let brf = xa_air_h2l_fresh_blk(st);
    let brs = xa_air_h2l_fresh_blk(tail(brf));
    let sblk = head(brs);
    let brj = xa_air_h2l_fresh_blk(tail(brs));
    let jblk = head(brj);
    let st4 = xa_air_h2l_word_str_guards(s_op, idx_op, xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "string"), kf, sblk, src, tail(brj));
    let uir = xa_air_h2l_word_raw_idx(idx_op, None, ck, st4);
    let st6 = xa_air_h2l_word_bounds(s_op, head(uir), (if (cname == "rt_b_bytes_f32_at") { 4 } else { 8 }), head(brf), sblk, src, tail(uir));
    let fr = xa_air_h2l_word_f64_load(cname, s_op, head(uir), ck, st6);
    let st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fr)], src), tail(fr));
    let st8 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st7);
    let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), cname], s_op, idx_op], st8);
    let uvr = xa_air_h2l_emit_fresh(
        "f64",
        "call.rt",
        vec![vec![sym("imm-sym"), "rt_f64_unbox"], vec![sym("var"), head(svr)]],
        tail(svr)
    );
    let st9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(uvr)], src), tail(uvr));
    let fvr = xa_air_h2l_fresh_val(st9);
    let st10 = xa_air_h2l_open_blk(jblk, vec![vec![head(fvr), "f64", None]], None, tail(fvr));
    tail(xa_air_h2l_box_f64_to(head(fvr), dst, facts, attrs, st10))
}

/// Selects the `rt_b_f64_to_bits` sites lowered inline (one tagged argument and a destination). The H-to-L
/// box-elision scan applies the same test, since such a site reads its operand from `f64-unbox-map` when the
/// producer's box was elided.
pub fn xa_air_h2l_word_f2b_p(cname: Val, args: Val, valtbl: Val, dst: Val) -> Val {
    (
        (cname == "rt_b_f64_to_bits") &&
        (
            (xa_list_len(args) == 2) &&
            ((!dst.is_none()) && (xa_air_v_op_type(nth(1, args), valtbl) == "val"))
        )
    )
}

/// Lowers `(f64->bits x)` inline: the unboxed f64 (an elided box's value, a proven f64's payload or a checked box),
/// its raw bits by `l.bitcast`, tagged in place when the top four bits are clear. Anything but an f64 (the runtime
/// raises) and a pattern from 2^60 up (the runtime returns the exact BigInt) join from a cold `rt_b_f64_to_bits`
/// call, which re-boxes an elided operand.
pub fn xa_air_h2l_word_emit_f2b(x_op: Val, kf: Val, dst: Val, st: Val) -> Val {
    let uv = xa_air_h2l_lookup_unboxed_f64(x_op, st);
    let src = xa_air_h2l_st_src(st);
    let brs = xa_air_h2l_fresh_blk(st);
    let sblk = head(brs);
    let brj = xa_air_h2l_fresh_blk(tail(brs));
    let jblk = head(brj);
    let fr = xa_air_h2l_unbox_f64_chk(x_op, kf, sblk, src, tail(brj));
    let br = xa_air_h2l_emit_fresh(
        "i64",
        "l.bitcast",
        vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(fr)]],
        tail(fr)
    );
    let st1 = xa_air_h2l_word_fix_check("u64", head(br), None, sblk, src, tail(br));
    let shr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("var"), head(br)], vec![sym("imm-i"), 3]], st1);
    let fwr = xa_air_h2l_emit_fresh_attrs(
        "val",
        "l.fix.word",
        vec![vec![sym("var"), head(shr)]],
        vec![vec!["tag0", true]],
        tail(shr)
    );
    let st2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr)], src), tail(fwr));
    let st3 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st2);
    let ar = if uv.is_none() {
        cons(x_op, st3)
    } else {
        {
            let bx = xa_air_h2l_box_f64_to(uv, None, None, None, st3);
            cons(vec![sym("var"), head(bx)], tail(bx))
        }
    };
    let cr = xa_air_h2l_emit_fresh(
        "val",
        "call.rt",
        vec![vec![sym("imm-sym"), "rt_b_f64_to_bits"], head(ar)],
        tail(ar)
    );
    let st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(cr)], src), tail(cr));
    xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st4)
}

/// Selects the `rt_b_bits_to_f64` sites lowered inline (one tagged argument). The H-to-L box-elision scan uses the
/// same test, since every such site joins an unboxed f64 under its (elidable) box.
pub fn xa_air_h2l_word_b2f_p(cname: Val, args: Val, valtbl: Val) -> Val {
    (
        (cname == "rt_b_bits_to_f64") &&
        ((xa_list_len(args) == 2) && (xa_air_v_op_type(nth(1, args), valtbl) == "val"))
    )
}

/// The BigInt half of the inline `bits->f64`, from its own block: a two-limb BigInt with a non-negative sign (the
/// canonical form of every pattern from 2^60 up) is the pattern itself, one 64-bit load of its limbs; any other value
/// branches to `sblk`. Returns `(f64-var . state)`.
pub fn xa_air_h2l_word_b2f_big(x_op: Val, w: Val, sblk: Val, src: Val, st: Val) -> Val {
    let tg = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), w], vec![sym("imm-i"), 7]], st);
    let st1 = xa_air_h2l_word_guard("l.eq", vec![vec![sym("var"), head(tg)], vec![sym("imm-i"), 6]], sblk, src, tail(tg));
    let nl = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), 10]],
        st1
    );
    let st2 = xa_air_h2l_word_guard("l.eq", vec![vec![sym("var"), head(nl)], vec![sym("imm-i"), 2]], sblk, src, tail(nl));
    let sg = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), 2]],
        st2
    );
    let sh = xa_air_h2l_emit_fresh(
        "i64",
        "l.shr",
        vec![vec![sym("var"), head(sg)], vec![sym("imm-i"), 63]],
        tail(sg)
    );
    let st3 = xa_air_h2l_word_guard("l.eq", vec![vec![sym("var"), head(sh)], vec![sym("imm-i"), 0]], sblk, src, tail(sh));
    let lr = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), 18]],
        st3
    );
    xa_air_h2l_emit_fresh(
        "f64",
        "l.bitcast",
        vec![vec![sym("imm-type"), "f64"], vec![sym("var"), head(lr)]],
        tail(lr)
    )
}

/// Lowers `(bits->f64 u)` inline: a non-negative fixnum (one test of its tag and sign bits; the sign alone when `kf`
/// proves a fixnum) untags to the pattern, a canonical BigInt (xa-air-h2l-word-b2f-big) loads it, and either bitcasts
/// to the unboxed f64 its box wraps (elided for an f64 consumer). A negative, oversized or non-integer value joins from
/// the cold `rt_b_bits_to_f64` call, which owns the exact range check and the errors.
pub fn xa_air_h2l_word_emit_b2f(x_op: Val, kf: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let brs = xa_air_h2l_fresh_blk(st);
    let sblk = head(brs);
    let brb = (if al_truthy(&(kf)) { cons(sblk, tail(brs)) } else { xa_air_h2l_fresh_blk(tail(brs)) });
    let bblk = head(brb);
    let brj = xa_air_h2l_fresh_blk(tail(brb));
    let jblk = head(brj);
    let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], tail(brj));
    let sg = xa_air_h2l_emit_fresh(
        "i64",
        "l.shr",
        vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 63]],
        tail(wr)
    );
    let tr = if al_truthy(&(kf)) {
        cons(head(sg), tail(sg))
    } else {
        {
            let tg = xa_air_h2l_emit_fresh(
                "i64",
                "l.and",
                vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]],
                tail(sg)
            );
            xa_air_h2l_emit_fresh(
                "i64",
                "l.or",
                vec![vec![sym("var"), head(tg)], vec![sym("var"), head(sg)]],
                tail(tg)
            )
        }
    };
    let st1 = xa_air_h2l_word_guard("l.eq", vec![vec![sym("var"), head(tr)], vec![sym("imm-i"), 0]], bblk, src, tail(tr));
    let rr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 3]], st1);
    let fr = xa_air_h2l_emit_fresh(
        "f64",
        "l.bitcast",
        vec![vec![sym("imm-type"), "f64"], vec![sym("var"), head(rr)]],
        tail(rr)
    );
    let st2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fr)], src), tail(fr));
    let st3 = if al_truthy(&(kf)) {
        st2
    } else {
        {
            let gr = xa_air_h2l_word_b2f_big(x_op, head(wr), sblk, src, xa_air_h2l_open_blk(bblk, None, None, st2));
            xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(gr)], src), tail(gr))
        }
    };
    let st4 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st3);
    let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_bits_to_f64"], x_op], st4);
    let uvr = xa_air_h2l_emit_fresh(
        "f64",
        "call.rt",
        vec![vec![sym("imm-sym"), "rt_f64_unbox"], vec![sym("var"), head(svr)]],
        tail(svr)
    );
    let st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(uvr)], src), tail(uvr));
    let fvr = xa_air_h2l_fresh_val(st5);
    let st6 = xa_air_h2l_open_blk(jblk, vec![vec![head(fvr), "f64", None]], None, tail(fvr));
    tail(xa_air_h2l_box_f64_to(head(fvr), dst, facts, attrs, st6))
}

/// Selects the `rt_b_i64_{popcnt,ctz,clz}` sites lowered inline (one tagged argument and a destination).
pub fn xa_air_h2l_word_bitop_p(cname: Val, args: Val, valtbl: Val, dst: Val) -> Val {
    if al_truthy(&(xa_word_rt_bitop_p(cname))) {
        (
            (xa_list_len(args) == 2) &&
            ((!dst.is_none()) && (xa_air_v_op_type(nth(1, args), valtbl) == "val"))
        )
    } else {
        None
    }
}

/// Lowers `(i64-popcnt x)` / `(i64-ctz x)` / `(i64-clz x)` inline to native `l.popcnt`/`l.ctz`/`l.clz`.
/// Proven fixnums emit zero branches and zero calls; unproven values guard tag 0 and delegate BigInt/errors cold.
pub fn xa_air_h2l_word_emit_bitop(cname: Val, x_op: Val, kf: Val, dst: Val, st: Val) -> Val {
    let lop = xa_word_bitop_lop(cname);
    if al_truthy(&(kf)) {
        let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], st);
        let ur = xa_air_h2l_emit_fresh(
            "i64",
            "l.sar",
            vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 3]],
            tail(wr)
        );
        let br = xa_air_h2l_emit_fresh("i64", lop, vec![vec![sym("var"), head(ur)]], tail(ur));
        let sr = xa_air_h2l_emit_fresh(
            "i64",
            "l.shl",
            vec![vec![sym("var"), head(br)], vec![sym("imm-i"), 3]],
            tail(br)
        );
        xa_air_h2l_emit_dst(
            dst,
            "val",
            "l.fix.word",
            vec![vec![sym("var"), head(sr)]],
            vec![vec!["tag0", true]],
            tail(sr)
        )
    } else {
        let src = xa_air_h2l_st_src(st);
        let brs = xa_air_h2l_fresh_blk(st);
        let sblk = head(brs);
        let brj = xa_air_h2l_fresh_blk(tail(brs));
        let jblk = head(brj);
        let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], tail(brj));
        let tg = xa_air_h2l_emit_fresh(
            "i64",
            "l.and",
            vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]],
            tail(wr)
        );
        let st1 = xa_air_h2l_word_guard("l.eq", vec![vec![sym("var"), head(tg)], vec![sym("imm-i"), 0]], sblk, src, tail(tg));
        let ur = xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 3]], st1);
        let br = xa_air_h2l_emit_fresh("i64", lop, vec![vec![sym("var"), head(ur)]], tail(ur));
        let sr = xa_air_h2l_emit_fresh(
            "i64",
            "l.shl",
            vec![vec![sym("var"), head(br)], vec![sym("imm-i"), 3]],
            tail(br)
        );
        let fwr = xa_air_h2l_emit_fresh_attrs(
            "val",
            "l.fix.word",
            vec![vec![sym("var"), head(sr)]],
            vec![vec!["tag0", true]],
            tail(sr)
        );
        let st2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr)], src), tail(fwr));
        let st3 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st2);
        let cr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), cname], x_op], st3);
        let st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(cr)], src), tail(cr));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st4)
    }
}

/// Emit exact little-endian load of `width` (2, 4, or 7) bytes from u8-vec `v-op` at raw index `ui-op` or constant
/// `const-k`; width 7 composes i32 + i16 + i8 so byte `off + 7` is never read. Returns `(i64-var . state)`.
pub fn xa_air_h2l_word_u8load_raw(v_op: Val, ui_op: Val, const_k: Val, width: Val, st: Val) -> Val {
    let has_ck = (!const_k.is_none());
    if (width == 2) {
        let lr = if al_truthy(&(has_ck)) {
            xa_air_h2l_emit_fresh(
                "i16",
                "l.load",
                vec![vec![sym("imm-type"), "i16"], v_op, vec![sym("imm-i"), (11 + const_k)]],
                st
            )
        } else {
            xa_air_h2l_emit_fresh(
                "i16",
                "l.loadx",
                vec![vec![sym("imm-type"), "i16"], v_op, ui_op, vec![sym("imm-i"), 1], vec![sym("imm-i"), 11]],
                st
            )
        };
        xa_air_h2l_emit_fresh(
            "i64",
            "l.zext",
            vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(lr)]],
            tail(lr)
        )
    } else if (width == 4) {
        let lr = if al_truthy(&(has_ck)) {
            xa_air_h2l_emit_fresh(
                "i32",
                "l.load",
                vec![vec![sym("imm-type"), "i32"], v_op, vec![sym("imm-i"), (11 + const_k)]],
                st
            )
        } else {
            xa_air_h2l_emit_fresh(
                "i32",
                "l.loadx",
                vec![vec![sym("imm-type"), "i32"], v_op, ui_op, vec![sym("imm-i"), 1], vec![sym("imm-i"), 11]],
                st
            )
        };
        xa_air_h2l_emit_fresh(
            "i64",
            "l.zext",
            vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(lr)]],
            tail(lr)
        )
    } else {
        let l0 = if al_truthy(&(has_ck)) {
            xa_air_h2l_emit_fresh(
                "i32",
                "l.load",
                vec![vec![sym("imm-type"), "i32"], v_op, vec![sym("imm-i"), (11 + const_k)]],
                st
            )
        } else {
            xa_air_h2l_emit_fresh(
                "i32",
                "l.loadx",
                vec![vec![sym("imm-type"), "i32"], v_op, ui_op, vec![sym("imm-i"), 1], vec![sym("imm-i"), 11]],
                st
            )
        };
        let z0 = xa_air_h2l_emit_fresh(
            "i64",
            "l.zext",
            vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(l0)]],
            tail(l0)
        );
        let l1 = if al_truthy(&(has_ck)) {
            xa_air_h2l_emit_fresh(
                "i16",
                "l.load",
                vec![vec![sym("imm-type"), "i16"], v_op, vec![sym("imm-i"), (15 + const_k)]],
                tail(z0)
            )
        } else {
            xa_air_h2l_emit_fresh(
                "i16",
                "l.loadx",
                vec![vec![sym("imm-type"), "i16"], v_op, ui_op, vec![sym("imm-i"), 1], vec![sym("imm-i"), 15]],
                tail(z0)
            )
        };
        let z1 = xa_air_h2l_emit_fresh(
            "i64",
            "l.zext",
            vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(l1)]],
            tail(l1)
        );
        let s1 = xa_air_h2l_emit_fresh(
            "i64",
            "l.shl",
            vec![vec![sym("var"), head(z1)], vec![sym("imm-i"), 32]],
            tail(z1)
        );
        let o1 = xa_air_h2l_emit_fresh(
            "i64",
            "l.or",
            vec![vec![sym("var"), head(z0)], vec![sym("var"), head(s1)]],
            tail(s1)
        );
        let l2 = if al_truthy(&(has_ck)) {
            xa_air_h2l_emit_fresh(
                "i8",
                "l.load",
                vec![vec![sym("imm-type"), "i8"], v_op, vec![sym("imm-i"), (17 + const_k)]],
                tail(o1)
            )
        } else {
            xa_air_h2l_emit_fresh(
                "i8",
                "l.loadx",
                vec![vec![sym("imm-type"), "i8"], v_op, ui_op, vec![sym("imm-i"), 1], vec![sym("imm-i"), 17]],
                tail(o1)
            )
        };
        let z2 = xa_air_h2l_emit_fresh(
            "i64",
            "l.zext",
            vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(l2)]],
            tail(l2)
        );
        let s2 = xa_air_h2l_emit_fresh(
            "i64",
            "l.shl",
            vec![vec![sym("var"), head(z2)], vec![sym("imm-i"), 48]],
            tail(z2)
        );
        xa_air_h2l_emit_fresh(
            "i64",
            "l.or",
            vec![vec![sym("var"), head(o1)], vec![sym("var"), head(s2)]],
            tail(s2)
        )
    }
}

/// Checked inline u8-vec little-endian word read (`u8-vec-u{16,32,56}-at`) into fixnum `dst`: bad offsets hit the
/// shared `bounds` trap and wrong receivers delegate cold to `rtn`, keeping zero calls and zero joins on the hot path.
pub fn xa_air_h2l_word_emit_u8load(v_op: Val, idx_op: Val, known_v: Val, known_fix: Val, const_k: Val, width: Val, rtn: Val, dst: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let has_ck = (!const_k.is_none());
    let brg = (if al_truthy(&(known_v)) { cons(None, st) } else { xa_air_h2l_fresh_blk(st) });
    let brt = xa_air_h2l_ensure_type_trap_blk("bounds", src, tail(brg));
    let tblk = head(brt);
    let st1 = if al_truthy(&(known_v)) {
        tail(brt)
    } else {
        xa_air_h2l_emit_subtag_guard(v_op, 248, head(brg), src, tail(brt))
    };
    let st2 = if (al_truthy(&(has_ck)) || al_truthy(&(known_fix))) {
        st1
    } else {
        xa_air_h2l_emit_fix_guard(idx_op, tblk, src, st1)
    };
    let uir = xa_air_h2l_word_raw_idx(idx_op, None, const_k, st2);
    let lr = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], v_op, vec![sym("imm-i"), 3]],
        tail(uir)
    );
    let cr = if al_truthy(&(has_ck)) {
        {
            let c1 = xa_air_h2l_emit_fresh(
                "b1",
                "l.ult",
                vec![vec![sym("imm-i"), (const_k + (width - 1))], vec![sym("var"), head(lr)]],
                tail(lr)
            );
            let brl = xa_air_h2l_fresh_blk(tail(c1));
            cons(
                head(brl),
                cons(
                    None,
                    xa_air_h2l_close_blk(xa_air_h2l_br_term(head(c1), head(brl), None, tblk, None, src), tail(brl))
                )
            )
        }
    } else {
        xa_air_h2l_word_bounds_tr(head(uir), head(lr), width, None, tblk, src, tail(lr))
    };
    let st5 = xa_air_h2l_finish_local_trap_blk("bounds", tblk, src, tail(tail(cr)));
    let st6 = if al_truthy(&(known_v)) {
        st5
    } else {
        xa_air_h2l_close_trap_call(
            rtn,
            v_op,
            idx_op,
            src,
            xa_air_h2l_open_blk(head(brg), None, vec!["cold"], st5)
        )
    };
    let st7 = xa_air_h2l_open_blk(head(cr), None, None, st6);
    let zr = xa_air_h2l_word_u8load_raw(v_op, head(uir), const_k, width, st7);
    let shr = xa_air_h2l_emit_fresh(
        "i64",
        "l.shl",
        vec![vec![sym("var"), head(zr)], vec![sym("imm-i"), 3]],
        tail(zr)
    );
    xa_air_h2l_emit_dst(
        dst,
        "val",
        "l.fix.word",
        vec![vec![sym("var"), head(shr)]],
        vec![vec!["tag0", true]],
        tail(shr)
    )
}

/// Emit exact little-endian store of the low `width` (2, 4, or 7) bytes of `raw-op` into u8-vec `v-op` at raw index
/// `ui-op` or constant `const-k`; width 7 uses exact 4+2+1 stores so byte `off + 7` is never touched.
pub fn xa_air_h2l_word_u8set_store(v_op: Val, ui_op: Val, const_k: Val, raw_op: Val, width: Val, st: Val) -> Val {
    let has_ck = (!const_k.is_none());
    if (width == 2) {
        let t16 = xa_air_h2l_emit_fresh("i16", "l.trunc", vec![vec![sym("imm-type"), "i16"], raw_op], st);
        if al_truthy(&(has_ck)) {
            xa_air_h2l_emit_facts(
                None,
                "l.store",
                vec![
                    vec![sym("imm-type"), "i16"],
                    v_op,
                    vec![sym("imm-i"), (11 + const_k)],
                    vec![sym("var"), head(t16)]
                ],
                None,
                None,
                tail(t16)
            )
        } else {
            xa_air_h2l_emit_facts(
                None,
                "l.storex",
                vec![
                    vec![sym("imm-type"), "i16"],
                    v_op,
                    ui_op,
                    vec![sym("imm-i"), 1],
                    vec![sym("imm-i"), 11],
                    vec![sym("var"), head(t16)]
                ],
                None,
                None,
                tail(t16)
            )
        }
    } else if (width == 4) {
        let t32 = xa_air_h2l_emit_fresh("i32", "l.trunc", vec![vec![sym("imm-type"), "i32"], raw_op], st);
        if al_truthy(&(has_ck)) {
            xa_air_h2l_emit_facts(
                None,
                "l.store",
                vec![
                    vec![sym("imm-type"), "i32"],
                    v_op,
                    vec![sym("imm-i"), (11 + const_k)],
                    vec![sym("var"), head(t32)]
                ],
                None,
                None,
                tail(t32)
            )
        } else {
            xa_air_h2l_emit_facts(
                None,
                "l.storex",
                vec![
                    vec![sym("imm-type"), "i32"],
                    v_op,
                    ui_op,
                    vec![sym("imm-i"), 1],
                    vec![sym("imm-i"), 11],
                    vec![sym("var"), head(t32)]
                ],
                None,
                None,
                tail(t32)
            )
        }
    } else {
        let t32 = xa_air_h2l_emit_fresh("i32", "l.trunc", vec![vec![sym("imm-type"), "i32"], raw_op], st);
        let s1 = if al_truthy(&(has_ck)) {
            xa_air_h2l_emit_facts(
                None,
                "l.store",
                vec![
                    vec![sym("imm-type"), "i32"],
                    v_op,
                    vec![sym("imm-i"), (11 + const_k)],
                    vec![sym("var"), head(t32)]
                ],
                None,
                None,
                tail(t32)
            )
        } else {
            xa_air_h2l_emit_facts(
                None,
                "l.storex",
                vec![
                    vec![sym("imm-type"), "i32"],
                    v_op,
                    ui_op,
                    vec![sym("imm-i"), 1],
                    vec![sym("imm-i"), 11],
                    vec![sym("var"), head(t32)]
                ],
                None,
                None,
                tail(t32)
            )
        };
        let r32 = xa_air_h2l_emit_fresh("i64", "l.shr", vec![raw_op, vec![sym("imm-i"), 32]], s1);
        let t16 = xa_air_h2l_emit_fresh(
            "i16",
            "l.trunc",
            vec![vec![sym("imm-type"), "i16"], vec![sym("var"), head(r32)]],
            tail(r32)
        );
        let s2 = if al_truthy(&(has_ck)) {
            xa_air_h2l_emit_facts(
                None,
                "l.store",
                vec![
                    vec![sym("imm-type"), "i16"],
                    v_op,
                    vec![sym("imm-i"), (15 + const_k)],
                    vec![sym("var"), head(t16)]
                ],
                None,
                None,
                tail(t16)
            )
        } else {
            xa_air_h2l_emit_facts(
                None,
                "l.storex",
                vec![
                    vec![sym("imm-type"), "i16"],
                    v_op,
                    ui_op,
                    vec![sym("imm-i"), 1],
                    vec![sym("imm-i"), 15],
                    vec![sym("var"), head(t16)]
                ],
                None,
                None,
                tail(t16)
            )
        };
        let r48 = xa_air_h2l_emit_fresh("i64", "l.shr", vec![raw_op, vec![sym("imm-i"), 48]], s2);
        let t8 = xa_air_h2l_emit_fresh(
            "i8",
            "l.trunc",
            vec![vec![sym("imm-type"), "i8"], vec![sym("var"), head(r48)]],
            tail(r48)
        );
        if al_truthy(&(has_ck)) {
            xa_air_h2l_emit_facts(
                None,
                "l.store",
                vec![
                    vec![sym("imm-type"), "i8"],
                    v_op,
                    vec![sym("imm-i"), (17 + const_k)],
                    vec![sym("var"), head(t8)]
                ],
                None,
                None,
                tail(t8)
            )
        } else {
            xa_air_h2l_emit_facts(
                None,
                "l.storex",
                vec![
                    vec![sym("imm-type"), "i8"],
                    v_op,
                    ui_op,
                    vec![sym("imm-i"), 1],
                    vec![sym("imm-i"), 17],
                    vec![sym("var"), head(t8)]
                ],
                None,
                None,
                tail(t8)
            )
        }
    }
}

/// Inline affine FBIP u8-vec word store (`rt_fbip_u8_vec_set_u{16,32,56}`), structured for `xa-air-opt-pwf` writable-flag
/// threading: checks sandbox != 2, subtag 248 (when unproven), `rt_w1d_vec_writable`, overflow-safe bounds, and fixnum
/// value BEFORE any byte store; non-writable, sandboxed, or invalid calls delegate cold to the runtime entry.
pub fn xa_air_h2l_word_emit_u8set(width: Val, args: Val, known_v: Val, known_i: Val, known_x: Val, const_k: Val, dst: Val, st: Val) -> Val {
    let v = nth(1, args);
    let idx = nth(2, args);
    let x = nth(3, args);
    let has_ck = (!const_k.is_none());
    let src = xa_air_h2l_st_src(st);
    let slow = xa_air_h2l_fresh_blk(st);
    let fail = head(slow);
    let join = xa_air_h2l_fresh_blk(tail(slow));
    let sbm = xa_air_h2l_emit_fresh(
        "i64",
        "l.tc.load",
        vec![vec![sym("imm-type"), "i64"], vec![sym("imm-sym"), "sandbox"]],
        tail(join)
    );
    let s0 = xa_air_h2l_word_guard("l.ne", vec![vec![sym("var"), head(sbm)], vec![sym("imm-i"), 2]], fail, src, tail(sbm));
    let s1 = (if al_truthy(&(known_v)) { s0 } else { xa_air_h2l_emit_subtag_guard(v, 248, fail, src, s0) });
    let s3 = xa_air_h2l_word_owner_guard(v, fail, src, s1);
    let s4 = if (al_truthy(&(has_ck)) || al_truthy(&(known_i))) {
        s3
    } else {
        xa_air_h2l_emit_fix_guard(idx, fail, src, s3)
    };
    let lenr = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], v, vec![sym("imm-i"), 3]],
        s4
    );
    let br = if al_truthy(&(has_ck)) {
        cons(
            None,
            xa_air_h2l_word_guard("l.ult", vec![vec![sym("imm-i"), (const_k + (width - 1))], vec![sym("var"), head(lenr)]], fail, src, tail(lenr))
        )
    } else {
        {
            let iw = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![idx], tail(lenr));
            let ui = xa_air_h2l_emit_fresh(
                "i64",
                "l.sar",
                vec![vec![sym("var"), head(iw)], vec![sym("imm-i"), 3]],
                tail(iw)
            );
            let sb1 = xa_air_h2l_word_guard("l.ult", vec![vec![sym("var"), head(ui)], vec![sym("var"), head(lenr)]], fail, src, tail(ui));
            let lst = xa_air_h2l_emit_fresh(
                "i64",
                "l.add",
                vec![vec![sym("var"), head(ui)], vec![sym("imm-i"), (width - 1)]],
                sb1
            );
            cons(
                vec![sym("var"), head(ui)],
                xa_air_h2l_word_guard("l.ult", vec![vec![sym("var"), head(lst)], vec![sym("var"), head(lenr)]], fail, src, tail(lst))
            )
        }
    };
    let s6 = if al_truthy(&(known_x)) {
        tail(br)
    } else {
        xa_air_h2l_emit_fix_guard(x, fail, src, tail(br))
    };
    let xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x], s6);
    let raw = xa_air_h2l_emit_fresh(
        "i64",
        "l.sar",
        vec![vec![sym("var"), head(xw)], vec![sym("imm-i"), 3]],
        tail(xw)
    );
    let s7 = xa_air_h2l_word_u8set_store(v, head(br), const_k, vec![sym("var"), head(raw)], width, tail(raw));
    let s8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), vec![xa_air_v_op_arg1(v)], src), s7);
    let s9 = xa_air_h2l_open_blk(fail, None, vec!["cold"], s8);
    let ret = xa_air_h2l_emit_fresh("val", "call.rt", args, s9);
    let s10 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), vec![head(ret)], src), tail(ret));
    xa_air_h2l_open_blk(head(join), vec![vec![dst, "val", None]], None, s10)
}

