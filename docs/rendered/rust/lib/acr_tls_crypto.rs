// [Alien pure view (rust) | 112 fns, 2 structs | 2 effectful]
// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and
// panics past the i128 range, and an integer literal outside it is a compile error.
pub type AlienInt = i128;
pub fn al_int_add(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_add(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_sub(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_sub(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_mul(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_mul(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
// Alien `num` is any number: an exact integer or an f64; mixing the two in arithmetic or a comparison panics,
// as Alien raises a type error.
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum AlienNum {
    Int(AlienInt),
    F64(f64),
}
impl From<i32> for AlienNum {
    fn from(x: i32) -> Self {
        AlienNum::Int(x as AlienInt)
    }
}
impl From<i64> for AlienNum {
    fn from(x: i64) -> Self {
        AlienNum::Int(x as AlienInt)
    }
}
impl From<i128> for AlienNum {
    fn from(x: i128) -> Self {
        AlienNum::Int(x)
    }
}
impl From<f64> for AlienNum {
    fn from(x: f64) -> Self {
        AlienNum::F64(x)
    }
}
impl PartialOrd for AlienNum {
    fn partial_cmp(&self, o: &Self) -> Option<std::cmp::Ordering> {
        match (self, o) {
            (AlienNum::Int(a), AlienNum::Int(b)) => a.partial_cmp(b),
            (AlienNum::F64(a), AlienNum::F64(b)) => a.partial_cmp(b),
            _ => panic!("Alien num comparison: cannot mix int and f64"),
        }
    }
}
impl std::fmt::Display for AlienNum {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            AlienNum::Int(v) => write!(f, "{}", v),
            AlienNum::F64(v) => write!(f, "{:?}", v),
        }
    }
}
pub fn al_num_from<T: Into<AlienNum>>(x: T) -> AlienNum {
    x.into()
}
pub fn al_num_arith(a: AlienNum, b: AlienNum, op: char) -> AlienNum {
    match (a, b) {
        (AlienNum::Int(x), AlienNum::Int(y)) => AlienNum::Int(match op { '+' => al_int_add(x, y), '-' => al_int_sub(x, y), _ => al_int_mul(x, y) }),
        (AlienNum::F64(x), AlienNum::F64(y)) => AlienNum::F64(match op { '+' => x + y, '-' => x - y, _ => x * y }),
        _ => panic!("Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)"),
    }
}
pub fn al_num_add(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '+')
}
impl std::ops::Add for AlienNum {
    type Output = AlienNum;
    fn add(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '+')
    }
}
pub fn al_num_sub(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '-')
}
impl std::ops::Sub for AlienNum {
    type Output = AlienNum;
    fn sub(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '-')
    }
}
pub fn al_num_mul(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '*')
}
impl std::ops::Mul for AlienNum {
    type Output = AlienNum;
    fn mul(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '*')
    }
}

// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_tls_crypto {
    // export: bytes-ct-eq, ascii-lower-byte, random32, bytes-xor, bytes-u16-be, bytes-u24-be, bytes-u32-be, word64, make-word64, word64-hi, word64-lo, word64-be, u16-be-at, u24-be-at, decimal-to-le32, le32-decimal, u32, zero-bytes, field, fp-small, fp-load, fp-to-bytes, fp-eq, fp-select-limb, scalar-bit, x25519-clamp-scalar, tls-cipher-key-len, hkdf-extract-impl, hkdf-expand-impl, hkdf-expand-label-impl, derive-secret-impl, zero-key, tls13-derive-hs-secrets, tls13-derive-app-secrets, tls13-finished-verify, word64-add, sha512-impl, ed-d2, ed-d, ed-by, ed-sqrt-minus-one, ed-bx, ed-identity, ed-table-store, ed-table-entry, ed-expand-secret, ed-hash-to-scalar, p256-decode-public, ecdsa-p256-verify-impl, p256-scalar-ok, ecdsa-p256-public-key-impl, ecdsa-p256-sign-impl, rsa-pss-sha256-verify-impl, rsa-pkcs1-sha256-verify-impl, der-wrap, der-seq, der-bitstring, ed25519-oid, p256point

    use acr_net::*;

    /// Accumulate differences in four lanes where possible; the trip count depends only on length.
    // local
    fn bytes_ct_eq_loop(a: String, b: String, i: i64, n: i64, diff: i64) -> bool {
        if (i >= n) {
            (diff == 0)
        } else if (al_wrap((i + 4)) <= n) {
            bytes_ct_eq_loop(a, b, al_wrap((i + 4)), n, (diff | (bytes_u32_at(a, i) ^ bytes_u32_at(b, i))))
        } else {
            bytes_ct_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))
        }
    }

    /// Constant-time byte-string equality comparison for MAC/Finished verification.
    pub fn bytes_ct_eq(a: String, b: String) -> bool {
        let na = a.len();
        let nb = b.len();
        if (!(na == nb)) {
            None
        } else {
            bytes_ct_eq_loop(a, b, 0, na, 0)
        }
    }

    /// Lowercase one ASCII byte while leaving nonletters unchanged.
    pub fn ascii_lower_byte(c: i64) -> i64 {
        if ((c >= 65) && (c <= 90)) {
            al_wrap((c + 32))
        } else {
            c
        }
    }

    /// Read a fresh Linux CSPRNG UUID; do not substitute a predictable fallback on failure.
    // local
    // !caps: !fs-ro
    fn random_uuid() -> String {
        let u = read_file("/proc/sys/kernel/random/uuid");
        if (u.len() == 37) {
            u
        } else {
            panic!("{}", "Could not read kernel random UUID");
        }
    }

    /// Hash independent kernel UUIDs so a 32-byte seed is not limited to one UUID's 122 random bits.
    // !caps: !fs-ro
    pub fn random32() -> String {
        sha256(concat(random_uuid(), random_uuid(), random_uuid()))
    }

    /// XOR equal-length byte strings from end to front to produce a forward byte list.
    // local
    fn bytes_xor_loop(a: String, b: String, i: i64, acc: Vec<String>) -> String {
        if (i < 0) {
            bytes_concat(acc)
        } else {
            bytes_xor_loop(a, b, al_wrap((i - 1)), cons(bytes_byte((al_at(a, i) ^ al_at(b, i))), acc))
        }
    }

    /// XOR equal-length byte strings for the per-record nonce.
    pub fn bytes_xor(a: String, b: String) -> String {
        bytes_xor_loop(a, b, al_wrap((a.len() - 1)), None)
    }

    /// Encode 16-bit big-endian.
    pub fn bytes_u16_be(v: i64) -> String {
        concat(bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255)))
    }

    /// Encode 24-bit big-endian.
    pub fn bytes_u24_be(v: i64) -> String {
        concat(bytes_byte(((v >> 16) & 255)), bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255)))
    }

    /// Serialize an unsigned 32-bit word without shifting BigInts.
    pub fn bytes_u32_be(v: i64) -> String {
        concat(bytes_byte((v >> 24)), bytes_byte((v >> 16)), bytes_byte((v >> 8)), bytes_byte(v))
    }

    /// Represent an unsigned 64-bit word as two independent fixnum lanes.
    pub struct Word64 {
        pub hi: i64,
        pub lo: i64,
    }

    pub fn make_word64(hi: i64, lo: i64) -> Word64 {
        Word64 { hi, lo }
    }

    /// Serialize the two lanes most-significant first, including values beyond the fixnum range.
    pub fn word64_be(v: Word64) -> String {
        concat(bytes_u32_be(word64_hi(v)), bytes_u32_be(word64_lo(v)))
    }

    /// Read 16-bit big-endian from string.
    pub fn u16_be_at(s: String, i: i64) -> i64 {
        (al_wrap((al_at(s, i) << 8)) | al_at(s, al_wrap((i + 1))))
    }

    /// Read 24-bit big-endian from string.
    pub fn u24_be_at(s: String, i: i64) -> i64 {
        (al_wrap((al_at(s, i) << 16)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | al_at(s, al_wrap((i + 2)))))
    }

    /// Encode the exact integer written in decimal text as 32 little-endian bytes. Ed25519 scalar reduction uses exact
    /// local arithmetic and crosses function boundaries as decimal text or bytes (strict typing has no BigInt type).
    pub fn decimal_to_le32(dec: String) -> String {
        let number = (dec as i64);
        let radix = 18446744073709551616i128;
        let hi = al_div(number, radix);
        let hi2 = al_div(hi, radix);
        concat(bytes_u64(al_mod(number, radix)), bytes_u64(al_mod(hi, radix)), bytes_u64(al_mod(hi2, radix)), bytes_u64(al_div(hi2, radix)))
    }

    /// Decode four exact little-endian words as decimal text, without introducing a fixnum guard on the value.
    pub fn le32_decimal(input: String) -> String {
        let radix = 18446744073709551616i128;
        (bytes_u64_at(input, 0) + (radix * (bytes_u64_at(input, 8) + (radix * (bytes_u64_at(input, 16) + (radix * bytes_u64_at(input, 24))))))).to_string()
    }

    /// Mask a fixnum to the low 32 bits.
    pub fn u32(x: i64) -> i64 {
        (x & 4294967295)
    }

    /// Build n zero bytes eight at a time; private so its recursion skips the exported entry checks.
    // local
    fn zero_bytes_run(n: i64) -> String {
        if (n <= 8) {
            (&bytes_u64(0)[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            concat(bytes_u64(0), zero_bytes_run(al_wrap((n - 8))))
        }
    }

    /// Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD.
    pub fn zero_bytes(n: i64) -> String {
        zero_bytes_run(n)
    }

    /// Ten limbs in radix 2^25.5 (26 bits for even limbs, 25 for odd) span exactly 255 bits; 2^255 folds to 19
    /// modulo p. Limbs are kept nonnegative.
    pub type Field = [i64; 10];

    /// Build the public field constants smaller than one limb.
    pub fn fp_small(x: i64) -> Field {
        map_put(vec![0; (10) as usize], 0, x)
    }

    /// Bit width of limb i.
    // local
    fn fp_width(i: i64) -> i64 {
        if ((i & 1) == 0) {
            26
        } else {
            25
        }
    }

    /// Load little-endian bytes into limbs i.. through a bit accumulator (always under 34 bits), ignoring bit 255.
    // local
    fn fp_load_bits(s: String, b: i64, acc: i64, nbits: i64, i: i64, v: [i64; 10]) -> Field {
        if (i == 10) {
            v
        } else if (nbits >= fp_width(i)) {
            let v_2: [i64; 10] = map_put(v, i, (acc & al_wrap((al_wrap((1 << (fp_width(i) & 63))) - 1))));
            fp_load_bits(s, b, (acc >> (fp_width(i) & 63)), al_wrap((nbits - fp_width(i))), al_wrap((i + 1)), v_2)
        } else {
            fp_load_bits(s, al_wrap((b + 1)), (acc | al_wrap((al_at(s, b) << (nbits & 63)))), al_wrap((nbits + 8)), i, v)
        }
    }

    /// Load a 32-byte little-endian field element, ignoring bit 255.
    pub fn fp_load(s: String) -> Field {
        fp_load_bits(s, 0, 0, 0, 0, vec![0; (10) as usize])
    }

    /// Copy limbs i.. of a into the unique vector v.
    // local
    fn fp_copy(a: Field, v: [i64; 10], i: i64) -> [i64; 10] {
        if (i == 10) {
            v
        } else {
            let v_2: [i64; 10] = map_put(v, i, al_vec_ref(a, i));
            fp_copy(a, v_2, al_wrap((i + 1)))
        }
    }

    /// One carry pass from limb i with incoming carry c, masking each limb to its width; the carry out of limb 9 is
    /// added back to limb 0 times fold (19, or 0 to drop bit 255).
    // local
    fn fp_norm_pass(v: [i64; 10], i: i64, c: i64, fold: i64) -> [i64; 10] {
        if (i == 10) {
            let x = al_wrap((v[0] + al_wrap((c * fold))));
            let v_2: [i64; 10] = map_put(v, 0, x);
            v_2
        } else {
            let x = al_wrap((al_vec_ref(v, i) + c));
            let v_2: [i64; 10] = map_put(v, i, (x & al_wrap((al_wrap((1 << (fp_width(i) & 63))) - 1))));
            fp_norm_pass(v_2, al_wrap((i + 1)), (x >> (fp_width(i) & 63)), fold)
        }
    }

    /// Two carry passes bring a reduced element (every limb within its width except limb 1, below 2^25 + 2^13) into
    /// [0, 2^255) with every limb within its width.
    // local
    fn fp_normalize(a: Field) -> Field {
        let v: [i64; 10] = fp_norm_pass(fp_copy(a, vec![0; (10) as usize], 0), 0, 0, 19);
        fp_norm_pass(v, 0, 0, 19)
    }

    /// Carry out of limb 9 when 19 is added to normalized limbs: 1 exactly when the value is at least p.
    // local
    fn fp_ge_p(v: Field, i: i64, c: i64) -> i64 {
        if (i == 10) {
            c
        } else {
            fp_ge_p(v, al_wrap((i + 1)), (al_wrap((al_vec_ref(v, i) + c)) >> (fp_width(i) & 63)))
        }
    }

    /// Pack normalized limbs i.. into little-endian bytes through a bit accumulator (always under 34 bits).
    // local
    fn fp_pack(v: Field, i: i64, acc: i64, nbits: i64, out: Vec<String>) -> String {
        if (nbits >= 8) {
            fp_pack(v, i, (acc >> 8), al_wrap((nbits - 8)), cons(bytes_byte((acc & 255)), out))
        } else if (i == 10) {
            bytes_concat(reverse(cons(bytes_byte(acc), out)))
        } else {
            fp_pack(v, al_wrap((i + 1)), (acc | al_wrap((al_vec_ref(v, i) << (nbits & 63)))), al_wrap((nbits + fp_width(i))), out)
        }
    }

    /// Canonical 32-byte encoding without data-dependent branches: after normalizing into [0, 2^255), p is subtracted
    /// (add 19, drop bit 255) exactly when the value is at least p.
    pub fn fp_to_bytes(a: Field) -> String {
        let n = fp_normalize(a);
        let x0 = al_wrap((n[0] + al_wrap((19 * fp_ge_p(n, 0, 19)))));
        let v: [i64; 10] = fp_copy(n, vec![0; (10) as usize], 0);
        let v_2: [i64; 10] = map_put(v, 0, x0);
        fp_pack(fp_norm_pass(v_2, 0, 0, 0), 0, 0, 0, None)
    }

    /// Public curve-point validation compares canonical field encodings.
    pub fn fp_eq(a: Field, b: Field) -> bool {
        (fp_to_bytes(a) == fp_to_bytes(b))
    }

    /// One limb of a masked coordinate selection.
    pub fn fp_select_limb(a: Field, b: Field, mask: i64, i: i64) -> i64 {
        let x = al_vec_ref(a, i);
        (x ^ (mask & (x ^ al_vec_ref(b, i))))
    }

    /// Read a scalar bit directly from a byte rather than repeatedly dividing a BigInt.
    pub fn scalar_bit(s: String, i: i64) -> i64 {
        ((al_at(s, (i >> 3)) >> ((i & 7) & 63)) & 1)
    }

    /// Clear the low three bits and top bit, then set bit 254 (RFC 7748).
    pub fn x25519_clamp_scalar(k: String) -> String {
        concat(bytes_byte((al_at(k, 0) & 248)), (&k[1..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte(((al_at(k, 31) & 127) | 64)))
    }

    /// AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32.
    pub fn tls_cipher_key_len(cipher: i64) -> i64 {
        if (cipher == 4865) {
            16
        } else {
            32
        }
    }

    /// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
    pub fn hkdf_extract_impl(salt: String, ikm: String) -> String {
        hmac_sha256(salt, ikm)
    }

    /// Derive HKDF blocks with a one-byte counter that terminates before it can wrap.
    // local
    fn hkdf_expand_loop(prk: String, info: String, n: i64, i: i64, prev: String, acc: String) -> String {
        if (acc.len() >= n) {
            (&acc[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            let block = hmac_sha256(prk, concat(prev, info, bytes_byte(i)));
            hkdf_expand_loop(prk, info, n, al_wrap((i + 1)), block, concat(acc, block))
        }
    }

    /// Expand up to 255 SHA-256 blocks as required by RFC 5869.
    pub fn hkdf_expand_impl(prk: String, info: String, length: i64) -> String {
        if ((length < 0) || (length > 8160)) {
            panic!("{}", "Invalid HKDF output length");
        } else {
            hkdf_expand_loop(prk, info, length, 1, "", "")
        }
    }

    /// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
    pub fn hkdf_expand_label_impl(secret: String, label: String, context: String, length: i64) -> String {
        let tls_label = concat("tls13 ", label);
        if ((label == "") ||
            (tls_label.len() > 255) ||
            (context.len() > 255) ||
            (length < 0) ||
            (length > 8160)) {
            panic!("{}", "Invalid TLS HKDF label or length");
        } else {
            hkdf_expand_impl(secret, concat(bytes_u16_be(length), bytes_byte(tls_label.len()), tls_label, bytes_byte(context.len()), context), length)
        }
    }

    /// Derive-Secret for TLS 1.3 key schedule.
    pub fn derive_secret_impl(secret: String, label: String, messages: String) -> String {
        hkdf_expand_label_impl(secret, label, sha256(messages), 32)
    }

    /// 32 zero bytes for HKDF inputs.
    pub fn zero_key() -> String {
        zero_bytes(32)
    }

    /// Derive TLS 1.3 handshake secrets; key-len is the suite AEAD key size (16 AES-128-GCM, 32 ChaCha20).
    pub fn tls13_derive_hs_secrets(shared_secret: String, hello_hash: String, key_len: i64) -> HashMap<Symbol, String> {
        let early_secret = hkdf_extract_impl(zero_key(), zero_key());
        let derived = derive_secret_impl(early_secret, "derived", "");
        let hs_secret = hkdf_extract_impl(derived, shared_secret);
        let c_hs = hkdf_expand_label_impl(hs_secret, "c hs traffic", hello_hash, 32);
        let s_hs = hkdf_expand_label_impl(hs_secret, "s hs traffic", hello_hash, 32);
        let c_key = hkdf_expand_label_impl(c_hs, "key", "", key_len);
        let c_iv = hkdf_expand_label_impl(c_hs, "iv", "", 12);
        let s_key = hkdf_expand_label_impl(s_hs, "key", "", key_len);
        let s_iv = hkdf_expand_label_impl(s_hs, "iv", "", 12);
        HashMap::from([
            (sym("hs-secret"), hs_secret),
            (sym("c-hs"), c_hs),
            (sym("s-hs"), s_hs),
            (sym("c-key"), c_key),
            (sym("c-iv"), c_iv),
            (sym("s-key"), s_key),
            (sym("s-iv"), s_iv)
        ])
    }

    /// Derive TLS 1.3 application secrets from the hash through server Finished, with suite key-len.
    pub fn tls13_derive_app_secrets(hs_secret: String, full_hash: String, key_len: i64) -> HashMap<Symbol, String> {
        let derived = derive_secret_impl(hs_secret, "derived", "");
        let master = hkdf_extract_impl(derived, zero_key());
        let c_ap = hkdf_expand_label_impl(master, "c ap traffic", full_hash, 32);
        let s_ap = hkdf_expand_label_impl(master, "s ap traffic", full_hash, 32);
        let c_key = hkdf_expand_label_impl(c_ap, "key", "", key_len);
        let c_iv = hkdf_expand_label_impl(c_ap, "iv", "", 12);
        let s_key = hkdf_expand_label_impl(s_ap, "key", "", key_len);
        let s_iv = hkdf_expand_label_impl(s_ap, "iv", "", 12);
        HashMap::from([
            (sym("c-key"), c_key),
            (sym("c-iv"), c_iv),
            (sym("s-key"), s_key),
            (sym("s-iv"), s_iv),
            (sym("c-ap"), c_ap),
            (sym("s-ap"), s_ap)
        ])
    }

    /// Compute finished verify data.
    pub fn tls13_finished_verify(base_key: String, th: String) -> String {
        let fk = hkdf_expand_label_impl(base_key, "finished", "", 32);
        hmac_sha256(fk, th)
    }

    /// Add two SHA-512 words, propagating the low-lane carry before truncating.
    pub fn word64_add(a: Word64, b: Word64) -> Word64 {
        let lo = al_wrap((word64_lo(a) + word64_lo(b)));
        make_word64(u32(al_wrap((al_wrap((word64_hi(a) + word64_hi(b))) + (lo >> 32)))), u32(lo))
    }

    /// Rotate right across the two lanes; SHA-512 never requests a multiple of 32.
    // local
    fn word64_rotr(v: Word64, n: i64) -> Word64 {
        let lo = word64_lo(v);
        let hi = word64_hi(v);
        let a = (if (n < 32) { hi } else { lo });
        let b = (if (n < 32) { lo } else { hi });
        let k = (n & 31);
        make_word64(
            u32(((a >> (k & 63)) | al_wrap((b << (al_wrap((32 - k)) & 63))))),
            u32(((b >> (k & 63)) | al_wrap((a << (al_wrap((32 - k)) & 63)))))
        )
    }

    /// Shift by the public schedule count, which is always strictly between zero and 32.
    // local
    fn word64_shr(v: Word64, n: i64) -> Word64 {
        make_word64(
            (word64_hi(v) >> (n & 63)),
            u32(((word64_lo(v) >> (n & 63)) | al_wrap((word64_hi(v) << (al_wrap((32 - n)) & 63)))))
        )
    }

    /// XOR the three outputs of a SHA-512 sigma function without extra intermediate words.
    // local
    fn word64_xor3(a: Word64, b: Word64, c: Word64) -> Word64 {
        make_word64(
            ((word64_hi(a) ^ word64_hi(b)) ^ word64_hi(c)),
            ((word64_lo(a) ^ word64_lo(b)) ^ word64_lo(c))
        )
    }

    /// Select y or z bitwise with x as the per-lane mask.
    // local
    fn choose32(x: i64, y: i64, z: i64) -> i64 {
        (z ^ (x & (y ^ z)))
    }

    /// Apply SHA-512's choose operation independently to the two lanes.
    // local
    fn sha512_ch(x: Word64, y: Word64, z: Word64) -> Word64 {
        make_word64(
            choose32(word64_hi(x), word64_hi(y), word64_hi(z)),
            choose32(word64_lo(x), word64_lo(y), word64_lo(z))
        )
    }

    /// Take the majority of three bits in parallel across a lane.
    // local
    fn majority32(x: i64, y: i64, z: i64) -> i64 {
        ((x & y) | ((x | y) & z))
    }

    /// Apply SHA-512's majority operation independently to the two lanes.
    // local
    fn sha512_maj(x: Word64, y: Word64, z: Word64) -> Word64 {
        make_word64(
            majority32(word64_hi(x), word64_hi(y), word64_hi(z)),
            majority32(word64_lo(x), word64_lo(y), word64_lo(z))
        )
    }

    /// SHA-512 lowercase sigma0 combines shifts used by the message schedule.
    // local
    fn sha512_s0(x: Word64) -> Word64 {
        word64_xor3(word64_rotr(x, 1), word64_rotr(x, 8), word64_shr(x, 7))
    }

    /// SHA-512 lowercase sigma1 combines shifts used by the message schedule.
    // local
    fn sha512_s1(x: Word64) -> Word64 {
        word64_xor3(word64_rotr(x, 19), word64_rotr(x, 61), word64_shr(x, 6))
    }

    /// SHA-512 uppercase Sigma0 mixes the a lane of the compressor.
    // local
    fn sha512_cap_s0(x: Word64) -> Word64 {
        word64_xor3(word64_rotr(x, 28), word64_rotr(x, 34), word64_rotr(x, 39))
    }

    /// SHA-512 uppercase Sigma1 mixes the e lane of the compressor.
    // local
    fn sha512_cap_s1(x: Word64) -> Word64 {
        word64_xor3(word64_rotr(x, 14), word64_rotr(x, 18), word64_rotr(x, 41))
    }

    /// Read a 32-bit word in SHA-512's big-endian wire order.
    // local
    fn u32_be_at(s: String, i: i64) -> i64 {
        (al_wrap((u16_be_at(s, i) << 16)) | u16_be_at(s, al_wrap((i + 2))))
    }

    /// Read a full packed word without needing an unsigned integer type.
    // local
    fn get_u64_be(s: String, i: i64) -> Word64 {
        make_word64(u32_be_at(s, i), u32_be_at(s, al_wrap((i + 4))))
    }

    /// SHA-512 round constants.
    // local
    fn sha512_k() -> [Word64; 80] {
        vec![
            make_word64(1116352408, 3609767458),
            make_word64(1899447441, 602891725),
            make_word64(3049323471, 3964484399),
            make_word64(3921009573, 2173295548),
            make_word64(961987163, 4081628472),
            make_word64(1508970993, 3053834265),
            make_word64(2453635748, 2937671579),
            make_word64(2870763221, 3664609560),
            make_word64(3624381080, 2734883394),
            make_word64(310598401, 1164996542),
            make_word64(607225278, 1323610764),
            make_word64(1426881987, 3590304994),
            make_word64(1925078388, 4068182383),
            make_word64(2162078206, 991336113),
            make_word64(2614888103, 633803317),
            make_word64(3248222580, 3479774868),
            make_word64(3835390401, 2666613458),
            make_word64(4022224774, 944711139),
            make_word64(264347078, 2341262773),
            make_word64(604807628, 2007800933),
            make_word64(770255983, 1495990901),
            make_word64(1249150122, 1856431235),
            make_word64(1555081692, 3175218132),
            make_word64(1996064986, 2198950837),
            make_word64(2554220882, 3999719339),
            make_word64(2821834349, 766784016),
            make_word64(2952996808, 2566594879),
            make_word64(3210313671, 3203337956),
            make_word64(3336571891, 1034457026),
            make_word64(3584528711, 2466948901),
            make_word64(113926993, 3758326383),
            make_word64(338241895, 168717936),
            make_word64(666307205, 1188179964),
            make_word64(773529912, 1546045734),
            make_word64(1294757372, 1522805485),
            make_word64(1396182291, 2643833823),
            make_word64(1695183700, 2343527390),
            make_word64(1986661051, 1014477480),
            make_word64(2177026350, 1206759142),
            make_word64(2456956037, 344077627),
            make_word64(2730485921, 1290863460),
            make_word64(2820302411, 3158454273),
            make_word64(3259730800, 3505952657),
            make_word64(3345764771, 106217008),
            make_word64(3516065817, 3606008344),
            make_word64(3600352804, 1432725776),
            make_word64(4094571909, 1467031594),
            make_word64(275423344, 851169720),
            make_word64(430227734, 3100823752),
            make_word64(506948616, 1363258195),
            make_word64(659060556, 3750685593),
            make_word64(883997877, 3785050280),
            make_word64(958139571, 3318307427),
            make_word64(1322822218, 3812723403),
            make_word64(1537002063, 2003034995),
            make_word64(1747873779, 3602036899),
            make_word64(1955562222, 1575990012),
            make_word64(2024104815, 1125592928),
            make_word64(2227730452, 2716904306),
            make_word64(2361852424, 442776044),
            make_word64(2428436474, 593698344),
            make_word64(2756734187, 3733110249),
            make_word64(3204031479, 2999351573),
            make_word64(3329325298, 3815920427),
            make_word64(3391569614, 3928383900),
            make_word64(3515267271, 566280711),
            make_word64(3940187606, 3454069534),
            make_word64(4118630271, 4000239992),
            make_word64(116418474, 1914138554),
            make_word64(174292421, 2731055270),
            make_word64(289380356, 3203993006),
            make_word64(460393269, 320620315),
            make_word64(685471733, 587496836),
            make_word64(852142971, 1086792851),
            make_word64(1017036298, 365543100),
            make_word64(1126000580, 2618297676),
            make_word64(1288033470, 3409855158),
            make_word64(1501505948, 4234509866),
            make_word64(1607167915, 987167468),
            make_word64(1816402316, 1246189591)
        ]
    }

    /// SHA-512 initial hash values.
    // local
    fn sha512_h0() -> [Word64; 8] {
        vec![
            make_word64(1779033703, 4089235720),
            make_word64(3144134277, 2227873595),
            make_word64(1013904242, 4271175723),
            make_word64(2773480762, 1595750129),
            make_word64(1359893119, 2917565137),
            make_word64(2600822924, 725511199),
            make_word64(528734635, 4215389547),
            make_word64(1541459225, 327033209)
        ]
    }

    /// Pad message for SHA-512.
    // local
    fn sha512_pad(msg: String) -> String {
        let ml = msg.len();
        let ml_bits = (ml * 8);
        let padded = concat(msg, bytes_byte(128));
        let pl = padded.len();
        let rem = al_mod(pl, 128);
        let zeros_needed = if ((rem as i64) > 112) {
            al_wrap((240 - (rem as i64)))
        } else {
            al_wrap((112 - (rem as i64)))
        };
        let padded_2 = concat(padded, zero_bytes(zeros_needed));
        let padded_3 = concat(padded_2, bytes_u64(0), bytes_u32_be(al_div(ml_bits, 4294967296)), bytes_u32_be(al_mod(ml_bits, 4294967296)));
        padded_3
    }

    /// Fill the 80-word message schedule, with the first 16 words loaded from the block.
    // local
    fn sha512_schedule(msg: String, off: i64, i: i64, w: [Word64; 80]) -> [Word64; 80] {
        if (i == 80) {
            w
        } else {
            let x = if (i < 16) {
                get_u64_be(msg, al_wrap((off + al_wrap((i * 8)))))
            } else {
                word64_add(word64_add(sha512_s1(al_at(w, al_wrap((i - 2)))), al_at(w, al_wrap((i - 7)))), word64_add(sha512_s0(al_at(w, al_wrap((i - 15)))), al_at(w, al_wrap((i - 16)))))
            };
            sha512_schedule(msg, off, al_wrap((i + 1)), map_put(w, i, x))
        }
    }

    /// Compress 80 rounds, then add the chaining state modulo 2^64.
    // local
    fn sha512_rounds(k: [Word64; 80], w: [Word64; 80], h: [Word64; 8], i: i64, a: Word64, b: Word64, c: Word64, d: Word64, e: Word64, f: Word64, g: Word64, hh: Word64) -> [Word64; 8] {
        if (i == 80) {
            vec![
                word64_add(al_at(h, 0), a),
                word64_add(al_at(h, 1), b),
                word64_add(al_at(h, 2), c),
                word64_add(al_at(h, 3), d),
                word64_add(al_at(h, 4), e),
                word64_add(al_at(h, 5), f),
                word64_add(al_at(h, 6), g),
                word64_add(al_at(h, 7), hh)
            ]
        } else {
            let t1 = word64_add(word64_add(word64_add(hh, sha512_cap_s1(e)), sha512_ch(e, f, g)), word64_add(al_at(k, i), al_at(w, i)));
            let t2 = word64_add(sha512_cap_s0(a), sha512_maj(a, b, c));
            sha512_rounds(k, w, h, al_wrap((i + 1)), word64_add(t1, t2), a, b, c, word64_add(d, t1), e, f, g)
        }
    }

    /// Walk SHA-512 blocks without copying a block or rebuilding round constants.
    // local
    fn sha512_loop(msg: String, off: i64, k: [Word64; 80], h: [Word64; 8]) -> String {
        if (off >= msg.len()) {
            concat(word64_be(al_at(h, 0)), word64_be(al_at(h, 1)), word64_be(al_at(h, 2)), word64_be(al_at(h, 3)), word64_be(al_at(h, 4)), word64_be(al_at(h, 5)), word64_be(al_at(h, 6)), word64_be(al_at(h, 7)))
        } else {
            let z = make_word64(0, 0);
            let w = sha512_schedule(msg, off, 0, vec![
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z
            ]);
            sha512_loop(msg, al_wrap((off + 128)), k, sha512_rounds(k, w, h, 0, al_at(h, 0), al_at(h, 1), al_at(h, 2), al_at(h, 3), al_at(h, 4), al_at(h, 5), al_at(h, 6), al_at(h, 7)))
        }
    }

    /// Compute the raw, 64-byte SHA-512 digest.
    pub fn sha512_impl(msg: String) -> String {
        sha512_loop(sha512_pad(msg), 0, sha512_k(), sha512_h0())
    }

    /// Twice the Edwards constant, used in the extended-coordinate addition formula.
    pub fn ed_d2() -> Field {
        (vec![
            45281625,
            27714825,
            36363642,
            13898781,
            229458,
            15978800,
            54557047,
            27058993,
            29715967,
            9444199
        ]).clone()
    }

    /// Ed25519 curve constant d = -121665 / 121666 mod p.
    pub fn ed_d() -> Field {
        (vec![
            56195235,
            13857412,
            51736253,
            6949390,
            114729,
            24766616,
            60832955,
            30306712,
            48412415,
            21499315
        ]).clone()
    }

    /// Ed25519 base point y coordinate (4/5 mod p).
    pub fn ed_by() -> Field {
        (vec![
            40265304,
            26843545,
            13421772,
            20132659,
            26843545,
            6710886,
            53687091,
            13421772,
            40265318,
            26843545
        ]).clone()
    }

    /// RFC 8032 square root of -1, used when the first root candidate has the opposite square.
    pub fn ed_sqrt_minus_one() -> Field {
        (vec![34513072, 25610706, 9377949, 3500415, 12389472, 33281959, 41962654, 31548777, 326685, 11406482]).clone()
    }

    /// Ed25519 base point x coordinate.
    pub fn ed_bx() -> Field {
        (vec![
            52811034,
            25909283,
            16144682,
            17082669,
            27570973,
            30858332,
            40966398,
            8378388,
            20764389,
            8758491
        ]).clone()
    }

    /// Ed25519 identity point.
    pub fn ed_identity() -> Vec<Field> {
        vec![fp_small(0), fp_small(1), fp_small(1), fp_small(0)]
    }

    /// Copy the four 10-limb coordinates of one point into its 40-limb slot of a flat table.
    pub fn ed_table_store(tbl: [i64; 640], pt: Vec<Field>, base: i64, i: i64) -> [i64; 640] {
        if (i == 40) {
            tbl
        } else {
            let tbl_2: [i64; 640] = map_put(tbl, al_wrap((base + i)), al_vec_ref(nth(al_wrap(al_div(i, 10)), pt), al_mod(i, 10)));
            ed_table_store(tbl_2, pt, base, al_wrap((i + 1)))
        }
    }

    /// Build all-ones/all-zero masks for a secret digit with arithmetic only, so no entry choice branches.
    // local
    fn ed_digit_masks(digit: i64, m: [i64; 16], j: i64) -> [i64; 16] {
        if (j == 16) {
            m
        } else {
            let m_2: [i64; 16] = map_put(m, j, al_wrap((0 - ((al_wrap(((j ^ digit) - 1)) >> 8) & 1))));
            ed_digit_masks(digit, m_2, al_wrap((j + 1)))
        }
    }

    /// OR one limb of every table entry under its mask; all sixteen entries are read for every digit.
    // local
    fn ed_table_limb(tbl: [i64; 640], masks: [i64; 16], off: i64, j: i64, acc: i64) -> i64 {
        if (j == 16) {
            acc
        } else {
            ed_table_limb(tbl, masks, al_wrap((off + 40)), al_wrap((j + 1)), (acc | (al_vec_ref(masks, j) & al_vec_ref(tbl, off))))
        }
    }

    /// Materialize coordinate c of the selected entry, either under masks or (masks nil) by direct index.
    // local
    fn ed_table_coord(tbl: [i64; 640], masks: Option<[i64; 16]>, digit: i64, c: i64, v: [i64; 10], i: i64) -> Field {
        if (i == 10) {
            v
        } else {
            let off = al_wrap((al_wrap((c * 10)) + i));
            let x = if masks.is_none() {
                al_vec_ref(tbl, al_wrap((al_wrap((digit * 40)) + off)))
            } else {
                ed_table_limb(tbl, masks, off, 0, 0)
            };
            let v_2: [i64; 10] = map_put(v, i, x);
            ed_table_coord(tbl, masks, digit, c, v_2, al_wrap((i + 1)))
        }
    }

    /// Read [digit]P; secret digits use the constant-time masked scan, public ones a direct index.
    pub fn ed_table_entry(tbl: [i64; 640], digit: i64, secret: bool) -> Vec<Field> {
        let masks = (if al_truthy(&(secret)) { ed_digit_masks(digit, vec![0; (16) as usize], 0) } else { None });
        vec![
            ed_table_coord(tbl, masks, digit, 0, vec![0; (10) as usize], 0),
            ed_table_coord(tbl, masks, digit, 1, vec![0; (10) as usize], 0),
            ed_table_coord(tbl, masks, digit, 2, vec![0; (10) as usize], 0),
            ed_table_coord(tbl, masks, digit, 3, vec![0; (10) as usize], 0)
        ]
    }

    /// Expand Ed25519 secret: returns (cons scalar prefix).
    pub fn ed_expand_secret(seed: String) -> (String, String) {
        let h = sha512_impl(seed);
        let a_bytes = (&h[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let b0 = (al_at(a_bytes, 0) & 248);
        let b31 = ((al_at(a_bytes, 31) & 63) | 64);
        let a = concat(bytes_byte(b0), (&a_bytes[1..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte(b31));
        cons(a, (&h[32..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }

    /// Reduce the 64-byte little-endian hash modulo the group order.
    pub fn ed_hash_to_scalar(h: String) -> String {
        decimal_to_le32((al_mod((((le32_decimal((&h[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) as i64) + (compile_error!("Alien integer literal 115792089237316195423570985008687907853269984665640564039457584007913129639936 exceeds the Rust view's i128 range") * ((le32_decimal((&h[32..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) as i64))), compile_error!("Alien integer literal 7237005577332262213973186563042994240857116359379907606001950938285454250989 exceeds the Rust view's i128 range"))).to_string())
    }

    /// Multiply a nonnegative decimal string by 256 and add one byte using fixnum digits.
    // local
    fn decimal_mul_byte_loop(s: String, i: i64, carry: i64, acc: String) -> String {
        if (i < 0) {
            if (carry == 0) {
                acc
            } else {
                concat(carry.to_string(), acc)
            }
        } else {
            let v = al_wrap((al_wrap((al_wrap((al_at(s, i) - 48)) * 256)) + carry));
            let digit = al_mod(v, 10);
            decimal_mul_byte_loop(s, al_wrap((i - 1)), al_wrap(al_div(v, 10)), concat(bytes_byte(al_wrap((48 + digit))), acc))
        }
    }

    /// Decode bytes to a decimal string so arbitrary integers never cross a typed boundary.
    // local
    fn be_to_decimal_loop(s: String, i: i64, v: String) -> String {
        if (i >= s.len()) {
            v
        } else {
            be_to_decimal_loop(s, al_wrap((i + 1)), decimal_mul_byte_loop(v, al_wrap((v.len() - 1)), al_at(s, i), ""))
        }
    }

    /// Emit fixed-width bytes while carrying the exact value as a decimal string.
    // local
    fn int_string_to_be_loop(v: String, n: i64, acc: Vec<String>) -> String {
        if (n == 0) {
            bytes_concat(acc)
        } else {
            let number = (v as i64);
            int_string_to_be_loop((al_div(number, 256)).to_string(), al_wrap((n - 1)), cons(bytes_byte(((al_mod(number, 256)) as i64)), acc))
        }
    }

    /// Count significant bits while carrying the exact value as decimal text.
    // local
    fn int_bit_length(v: String, n: i64) -> i64 {
        let number = (v as i64);
        if (number == 0) {
            n
        } else {
            int_bit_length((al_div(number, 2)).to_string(), al_wrap((n + 1)))
        }
    }

    /// Binary modular exponentiation with exact state serialized across recursive calls.
    // local
    fn mod_pow_loop(base_str: String, exp_str: String, m_str: String, acc_str: String) -> String {
        let base = (base_str as i64);
        let exp = (exp_str as i64);
        let m = (m_str as i64);
        let acc = (acc_str as i64);
        if (exp == 0) {
            acc_str
        } else {
            mod_pow_loop((al_mod((base * base), m)).to_string(), (al_div(exp, 2)).to_string(), m_str, (if (al_mod(exp, 2) == 1) { al_mod((acc * base), m) } else { acc }).to_string())
        }
    }

    /// Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields: each function parses the coordinates
    /// it needs into local exact integers and binds the field prime p (115792...) or the group order n locally.
    pub struct P256Point {
        pub x: String,
        pub y: String,
        pub z: String,
    }

    pub fn make_p256point(x: String, y: String, z: String) -> P256Point {
        P256Point { x, y, z }
    }

    /// Return the P-256 identity point.
    // local
    fn p256_infinity() -> P256Point {
        make_p256point("0", "1", "0")
    }

    /// Double a Jacobian point using the a=-3 formulas from SEC 1.
    // local
    fn p256_double(p: P256Point) -> P256Point {
        let y = (p256point_y(p) as i64);
        let z = (p256point_z(p) as i64);
        if ((z == 0) || (y == 0)) {
            p256_infinity()
        } else {
            let pp = compile_error!("Alien integer literal 115792089210356248762697446949407573530086143415290314195533631308867097853951 exceeds the Rust view's i128 range");
            let x = (p256point_x(p) as i64);
            let yy = al_mod((y * y), pp);
            let yyyy = al_mod((yy * yy), pp);
            let zz = al_mod((z * z), pp);
            let s = al_mod((4 * (x * yy)), pp);
            let m = al_mod((3 * (al_mod((x - zz), pp) * al_mod((x + zz), pp))), pp);
            let nx = al_mod(((m * m) - (2 * s)), pp);
            let ny = al_mod(((m * al_mod((s - nx), pp)) - (8 * yyyy)), pp);
            let nz = al_mod((2 * (y * z)), pp);
            make_p256point(nx.to_string(), ny.to_string(), nz.to_string())
        }
    }

    /// Add two Jacobian points, handling identity, equality and opposite points explicitly.
    // local
    fn p256_add(p: P256Point, q: P256Point) -> P256Point {
        let pz = (p256point_z(p) as i64);
        let qz = (p256point_z(q) as i64);
        if (pz == 0) {
            q
        } else if (qz == 0) {
            p
        } else {
            let pp = compile_error!("Alien integer literal 115792089210356248762697446949407573530086143415290314195533631308867097853951 exceeds the Rust view's i128 range");
            let z1z1 = al_mod((pz * pz), pp);
            let z2z2 = al_mod((qz * qz), pp);
            let u1 = al_mod(((p256point_x(p) as i64) * z2z2), pp);
            let u2 = al_mod(((p256point_x(q) as i64) * z1z1), pp);
            let s1 = al_mod(((p256point_y(p) as i64) * (qz * z2z2)), pp);
            let s2 = al_mod(((p256point_y(q) as i64) * (pz * z1z1)), pp);
            if (u1 == u2) {
                if (s1 == s2) {
                    p256_double(p)
                } else {
                    p256_infinity()
                }
            } else {
                let h = al_mod((u2 - u1), pp);
                let r = al_mod((s2 - s1), pp);
                let hh = al_mod((h * h), pp);
                let hhh = al_mod((h * hh), pp);
                let v = al_mod((u1 * hh), pp);
                let nx = al_mod((((r * r) - hhh) - (2 * v)), pp);
                let ny = al_mod(((r * al_mod((v - nx), pp)) - (s1 * hhh)), pp);
                let nz = al_mod((h * (pz * qz)), pp);
                make_p256point(nx.to_string(), ny.to_string(), nz.to_string())
            }
        }
    }

    /// Multiply a public P-256 point with double-and-add using a serialized scalar.
    // local
    fn p256_mul_loop(k_str: String, p: P256Point, acc: P256Point) -> P256Point {
        let k = (k_str as i64);
        if (k == 0) {
            acc
        } else {
            p256_mul_loop((al_div(k, 2)).to_string(), p256_double(p), (if (al_mod(k, 2) == 1) { p256_add(acc, p) } else { acc }))
        }
    }

    /// Convert a non-infinity Jacobian x coordinate to serialized affine form.
    // local
    fn p256_affine_x(p: P256Point) -> String {
        let pp = compile_error!("Alien integer literal 115792089210356248762697446949407573530086143415290314195533631308867097853951 exceeds the Rust view's i128 range");
        let zi = ((mod_pow_loop((al_mod((p256point_z(p) as i64), pp)).to_string(), (pp - 2).to_string(), pp.to_string(), "1")) as i64);
        let zi2 = al_mod((zi * zi), pp);
        (al_mod(((p256point_x(p) as i64) * zi2), pp)).to_string()
    }

    /// Validate and decode an uncompressed SEC1 P-256 public point.
    pub fn p256_decode_public(wire: String) -> Option<P256Point> {
        if ((!(wire.len() == 65)) || (!(al_at(wire, 0) == 4))) {
            None
        } else {
            let pp = compile_error!("Alien integer literal 115792089210356248762697446949407573530086143415290314195533631308867097853951 exceeds the Rust view's i128 range");
            let x = ((be_to_decimal_loop((&wire[1..33] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, "0")) as i64);
            let y = ((be_to_decimal_loop((&wire[33..65] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, "0")) as i64);
            if ((x >= pp) ||
                (y >= pp) ||
                (!(al_mod((y * y), pp) == al_mod(((((x * x) * x) - (3 * x)) + compile_error!("Alien integer literal 41058363725152142129326129780047268409114441015993725554835256314039467401291 exceeds the Rust view's i128 range")), pp)))) {
                None
            } else {
                make_p256point(x.to_string(), y.to_string(), "1")
            }
        }
    }

    /// Parse one canonical positive DER INTEGER and return its value and next offset.
    // local
    fn der_positive_integer(s: String, off: i64, end: i64) -> Option<(String, i64)> {
        if ((al_wrap((off + 2)) > end) || (!(al_at(s, off) == 2))) {
            None
        } else {
            let n = al_at(s, al_wrap((off + 1)));
            let start = al_wrap((off + 2));
            let next = al_wrap((start + n));
            if ((n == 0) ||
                (n >= 128) ||
                (next > end) ||
                (!((al_at(s, start) & 128) == 0)) ||
                ((n > 1) && (al_at(s, start) == 0) && ((al_at(s, al_wrap((start + 1))) & 128) == 0))) {
                None
            } else {
                cons(
                    ((be_to_decimal_loop((&s[start..next] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, "0")) as i64).to_string(),
                    next
                )
            }
        }
    }

    /// Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s.
    // local
    fn ecdsa_der_rs(sig: String) -> Option<(String, String)> {
        if ((sig.len() < 6) ||
            (!(al_at(sig, 0) == 48)) ||
            (!(al_at(sig, 1) == al_wrap((sig.len() - 2)))) ||
            (sig.len() >= 128)) {
            None
        } else {
            let r = der_positive_integer(sig, 2, sig.len());
            if r.is_none() {
                None
            } else {
                let s = der_positive_integer(sig, tail(r), sig.len());
                if (s.is_none() || (!(tail(s) == sig.len()))) {
                    None
                } else {
                    cons(head(r), head(s))
                }
            }
        }
    }

    /// Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
    pub fn ecdsa_p256_verify_impl(public_key: String, msg: String, signature: String) -> bool {
        let q = p256_decode_public(public_key);
        let rs = ecdsa_der_rs(signature);
        if (q.is_none() || rs.is_none()) {
            None
        } else {
            let pn = compile_error!("Alien integer literal 115792089210356248762697446949407573529996955224135760342422259061068512044369 exceeds the Rust view's i128 range");
            let r = (head(rs) as i64);
            let s = (tail(rs) as i64);
            if ((r <= 0) || (r >= pn) || (s <= 0) || (s >= pn)) {
                None
            } else {
                let w = ((mod_pow_loop((al_mod(s, pn)).to_string(), (pn - 2).to_string(), pn.to_string(), "1")) as i64);
                let z = ((be_to_decimal_loop(sha256(msg), 0, "0")) as i64);
                let u1 = al_mod((z * w), pn);
                let u2 = al_mod((r * w), pn);
                let g = make_p256point(
                    "48439561293906451759052585252797914202762949526041747995844080717082404635286",
                    "36134250956749795798585127919587881956611106672985015071877198253568414405109",
                    "1"
                );
                let rpoint = p256_add(p256_mul_loop(u1.to_string(), g, p256_infinity()), p256_mul_loop(u2.to_string(), q, p256_infinity()));
                ((!((p256point_z(rpoint) as i64) == 0)) && (al_mod((p256_affine_x(rpoint) as i64), pn) == r))
            }
        }
    }

    /// The NIST P-256 base point G in Jacobian form.
    // local
    fn p256_generator() -> P256Point {
        make_p256point(
            "48439561293906451759052585252797914202762949526041747995844080717082404635286",
            "36134250956749795798585127919587881956611106672985015071877198253568414405109",
            "1"
        )
    }

    /// Montgomery ladder over the 33-byte big-endian scalar kb from bit i down to 0, keeping r1 = r0 + G.
    /// Each step performs exactly one add and one double whatever the bit, so the step sequence is fixed.
    // local
    fn p256_ladder(kb: String, i: i64, r0: P256Point, r1: P256Point) -> P256Point {
        if (i < 0) {
            r0
        } else {
            let bit = ((al_at(kb, al_wrap((32 - (i >> 3)))) >> ((i & 7) & 63)) & 1);
            let sum_2 = p256_add(r0, r1);
            let dbl = p256_double((if (bit == 1) { r1 } else { r0 }));
            if (bit == 1) {
                p256_ladder(kb, al_wrap((i - 1)), sum_2, dbl)
            } else {
                p256_ladder(kb, al_wrap((i - 1)), dbl, sum_2)
            }
        }
    }

    /// Multiply G by a secret scalar 1 <= k < n given as 32 bytes. k + n (or k + 2n) lies in [2^256, 2^257) and is
    /// congruent to k, so every signature runs 257 ladder steps whatever the leading zero bits of k (n is the order).
    // local
    fn p256_mul_base_secret(kb: String) -> P256Point {
        let pn = compile_error!("Alien integer literal 115792089210356248762697446949407573529996955224135760342422259061068512044369 exceeds the Rust view's i128 range");
        let k1 = (((be_to_decimal_loop(kb, 0, "0")) as i64) + pn);
        let k2 = if (k1 < compile_error!("Alien integer literal 115792089237316195423570985008687907853269984665640564039457584007913129639936 exceeds the Rust view's i128 range")) {
            (k1 + pn)
        } else {
            k1
        };
        p256_ladder(int_string_to_be_loop(k2.to_string(), 33, None), 255, p256_generator(), p256_double(p256_generator()))
    }

    /// Encode a non-infinity Jacobian point as an uncompressed 65-byte SEC1 point (p is the field prime).
    // local
    fn p256_encode_affine(p: P256Point) -> String {
        let pp = compile_error!("Alien integer literal 115792089210356248762697446949407573530086143415290314195533631308867097853951 exceeds the Rust view's i128 range");
        let zi = ((mod_pow_loop((al_mod((p256point_z(p) as i64), pp)).to_string(), (pp - 2).to_string(), pp.to_string(), "1")) as i64);
        let zi2 = al_mod((zi * zi), pp);
        let zi3 = al_mod((zi2 * zi), pp);
        concat(bytes_byte(4), int_string_to_be_loop((al_mod(((p256point_x(p) as i64) * zi2), pp)).to_string(), 32, None), int_string_to_be_loop((al_mod(((p256point_y(p) as i64) * zi3), pp)).to_string(), 32, None))
    }

    /// A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n.
    pub fn p256_scalar_ok(d: String) -> bool {
        if (d.len() == 32) {
            {
                let v = ((be_to_decimal_loop(d, 0, "0")) as i64);
                (
                    (v > 0) &&
                    (v < compile_error!("Alien integer literal 115792089210356248762697446949407573529996955224135760342422259061068512044369 exceeds the Rust view's i128 range"))
                )
            }
        } else {
            None
        }
    }

    /// Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
    pub fn ecdsa_p256_public_key_impl(private_key: String) -> Option<String> {
        if (!al_truthy(&(p256_scalar_ok(private_key)))) {
            None
        } else {
            p256_encode_affine(p256_mul_base_secret(private_key))
        }
    }

    /// Minimal positive DER INTEGER for a 32-byte unsigned big-endian value (zero bytes stripped from i).
    // local
    fn der_uint32_bytes(v: String, i: i64) -> String {
        if ((i < 31) && (al_at(v, i) == 0)) {
            der_uint32_bytes(v, al_wrap((i + 1)))
        } else if (al_at(v, i) >= 128) {
            der_wrap(2, concat(bytes_byte(0), (&v[i..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
        } else {
            der_wrap(2, (&v[i..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        }
    }

    /// One ECDSA attempt with nonce bytes kb (1 <= k < n): DER ECDSA-Sig-Value, or nil if r or s is zero.
    // local
    fn ecdsa_p256_sign_with(d_bytes: String, z_bytes: String, kb: String) -> Option<String> {
        let pn = compile_error!("Alien integer literal 115792089210356248762697446949407573529996955224135760342422259061068512044369 exceeds the Rust view's i128 range");
        let d = ((be_to_decimal_loop(d_bytes, 0, "0")) as i64);
        let z = ((be_to_decimal_loop(z_bytes, 0, "0")) as i64);
        let k = ((be_to_decimal_loop(kb, 0, "0")) as i64);
        let r = al_mod((p256_affine_x(p256_mul_base_secret(kb)) as i64), pn);
        let s = al_mod((((mod_pow_loop((al_mod(k, pn)).to_string(), (pn - 2).to_string(), pn.to_string(), "1")) as i64) * (z + (r * d))), pn);
        if ((r == 0) || (s == 0)) {
            None
        } else {
            der_seq(concat(der_uint32_bytes(int_string_to_be_loop(r.to_string(), 32, None), 0), der_uint32_bytes(int_string_to_be_loop(s.to_string(), 32, None), 0)))
        }
    }

    /// RFC 6979 3.2 step h for qlen = hlen = 256: T = V = HMAC_K(V); sign when 1 <= T < n and r, s are
    /// nonzero, else K = HMAC_K(V || 0x00), V = HMAC_K(V) and retry (bounded; failure is astronomically rare).
    // local
    fn ecdsa_rfc6979_loop(d: String, z: String, kk: String, v0: String, tries: i64) -> Option<String> {
        if (tries <= 0) {
            None
        } else {
            let v = hmac_sha256(kk, v0);
            let sig = (if al_truthy(&(p256_scalar_ok(v))) { ecdsa_p256_sign_with(d, z, v) } else { None });
            if (!sig.is_none()) {
                sig
            } else {
                let kk2 = hmac_sha256(kk, concat(v, bytes_byte(0)));
                ecdsa_rfc6979_loop(d, z, kk2, hmac_sha256(kk2, v), al_wrap((tries - 1)))
            }
        }
    }

    /// Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
    /// outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
    pub fn ecdsa_p256_sign_impl(private_key: String, msg: String) -> Option<String> {
        if (!al_truthy(&(p256_scalar_ok(private_key)))) {
            None
        } else {
            let h1 = int_string_to_be_loop((al_mod(((be_to_decimal_loop(sha256(msg), 0, "0")) as i64), compile_error!("Alien integer literal 115792089210356248762697446949407573529996955224135760342422259061068512044369 exceeds the Rust view's i128 range"))).to_string(), 32, None);
            let one = bytes_u64(72340172838076673);
            let v0 = concat(one, one, one, one);
            let k1 = hmac_sha256(zero_bytes(32), concat(v0, bytes_byte(0), private_key, h1));
            let v1 = hmac_sha256(k1, v0);
            let k2 = hmac_sha256(k1, concat(v1, bytes_byte(1), private_key, h1));
            ecdsa_rfc6979_loop(private_key, h1, k2, hmac_sha256(k2, v1), 64)
        }
    }

    /// Expand MGF1-SHA256 blocks until exactly mask-len bytes have been produced.
    // local
    fn mgf1_loop(seed: String, mask_len: i64, counter: i64, acc: String) -> String {
        if (acc.len() >= mask_len) {
            (&acc[0..mask_len] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            mgf1_loop(seed, mask_len, al_wrap((counter + 1)), concat(acc, sha256(concat(seed, bytes_u32_be(counter)))))
        }
    }

    /// MGF1 with SHA-256.
    // local
    fn mgf1_sha256(seed: String, mask_len: i64) -> String {
        mgf1_loop(seed, mask_len, 0, "")
    }

    /// Require a run of zero bytes followed by the PSS 0x01 delimiter.
    // local
    fn pss_db_prefix_ok(db: String, i: i64, one: i64) -> bool {
        if (i == one) {
            (al_at(db, i) == 1)
        } else if (!(al_at(db, i) == 0)) {
            None
        } else {
            pss_db_prefix_ok(db, al_wrap((i + 1)), one)
        }
    }

    /// Recover a fixed-width RSA encoded message after checking signature range.
    // local
    fn rsa_recover(modulus: String, exponent: i64, signature: String) -> Option<String> {
        let n = ((be_to_decimal_loop(modulus, 0, "0")) as i64);
        let s = ((be_to_decimal_loop(signature, 0, "0")) as i64);
        let k = modulus.len();
        if ((k < 256) ||
            (k > 512) ||
            (!(signature.len() == k)) ||
            (exponent <= 1) ||
            ((exponent & 1) == 0) ||
            (s >= n) ||
            (n == 0) ||
            (al_mod(n, 2) == 0) ||
            (!((al_at(modulus, 0) & 128) == 128))) {
            None
        } else {
            int_string_to_be_loop(mod_pow_loop((al_mod(s, n)).to_string(), exponent.to_string(), n.to_string(), "1"), k, None)
        }
    }

    /// Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
    pub fn rsa_pss_sha256_verify_impl(modulus: String, exponent: i64, msg: String, signature: String) -> bool {
        let em = rsa_recover(modulus, exponent, signature);
        if em.is_none() {
            None
        } else {
            let em_len = em.len();
            let em_bits = al_wrap((int_bit_length(be_to_decimal_loop(modulus, 0, "0"), 0) - 1));
            let unused = al_wrap((al_wrap((em_len * 8)) - em_bits));
            let db_len = al_wrap((em_len - 33));
            if ((db_len <= 32) || (unused < 1) || (unused > 8) || (!(al_at(em, al_wrap((em_len - 1))) == 188))) {
                None
            } else {
                let masked = (&em[0..db_len] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let h = (&em[db_len..al_wrap((em_len - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let mask = mgf1_sha256(h, db_len);
                let db0 = bytes_xor(masked, mask);
                let top_mask = (255 >> (unused & 63));
                let db = concat(bytes_byte((al_at(db0, 0) & top_mask)), (&db0[1..db_len] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                let one = al_wrap((db_len - 33));
                let salt = (&db[al_wrap((db_len - 32))..db_len] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let hp = sha256(concat(zero_bytes(8), sha256(msg), salt));
                if ((al_at(masked, 0) & (top_mask ^ 255)) == 0) {
                    (if al_truthy(&(pss_db_prefix_ok(db, 0, one))) { bytes_ct_eq(h, hp) } else { None })
                } else {
                    None
                }
            }
        }
    }

    /// Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
    pub fn rsa_pkcs1_sha256_verify_impl(modulus: String, exponent: i64, msg: String, signature: String) -> bool {
        let em = rsa_recover(modulus, exponent, signature);
        let prefix = concat(bytes_byte(48), bytes_byte(49), bytes_byte(48), bytes_byte(13), bytes_byte(6), bytes_byte(9), bytes_byte(96), bytes_byte(134), bytes_byte(72), bytes_byte(1), bytes_byte(101), bytes_byte(3), bytes_byte(4), bytes_byte(2), bytes_byte(1), bytes_byte(5), bytes_byte(0), bytes_byte(4), bytes_byte(32));
        if em.is_none() {
            None
        } else {
            let tail_2 = concat(prefix, sha256(msg));
            let sep = al_wrap((em.len() - tail_2.len()));
            let ps_end = al_wrap((sep - 1));
            if (ps_end >= 10) {
                if (al_at(em, 0) == 0) {
                    if (al_at(em, 1) == 1) {
                        if al_truthy(&(rsa_pkcs_padding_ok(em, 2, ps_end))) {
                            if (al_at(em, ps_end) == 0) {
                                bytes_ct_eq((&em[sep..em.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), tail_2)
                            } else {
                                None
                            }
                        } else {
                            None
                        }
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
    }

    /// Check every PKCS1 v1.5 padding byte is 0xff.
    // local
    fn rsa_pkcs_padding_ok(em: String, i: i64, end: i64) -> bool {
        if (i >= end) {
            true
        } else {
            (if (al_at(em, i) == 255) { rsa_pkcs_padding_ok(em, al_wrap((i + 1)), end) } else { None })
        }
    }

    /// DER encode length.
    // local
    fn der_length(n: i64) -> String {
        if (n < 128) {
            bytes_byte(n)
        } else if (n < 256) {
            concat(bytes_byte(129), bytes_byte(n))
        } else {
            concat(bytes_byte(130), bytes_u16_be(n))
        }
    }

    /// DER wrap content with tag.
    pub fn der_wrap(tag: i64, content: String) -> String {
        concat(bytes_byte(tag), der_length(content.len()), content)
    }

    /// DER SEQUENCE.
    pub fn der_seq(content: String) -> String {
        der_wrap(48, content)
    }

    /// DER BIT STRING with 0 unused bits.
    pub fn der_bitstring(content: String) -> String {
        der_wrap(3, concat(bytes_byte(0), content))
    }

    /// Ed25519 OID: 1.3.101.112.
    pub fn ed25519_oid() -> String {
        concat(bytes_byte(6), bytes_byte(3), bytes_byte(43), bytes_byte(101), bytes_byte(112))
    }

}

