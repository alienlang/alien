// [Alien pure view (rust) | 70 fns, 2 structs | 0 effectful]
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

fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_tls_crypto {
    // export: bytes-ct-eq, ascii-lower-byte, bytes-xor, bytes-u16-be, bytes-u24-be, bytes-u32-be, word64, make-word64, word64-hi, word64-lo, word64-be, u16-be-at, u24-be-at, decimal-to-le32, le32-decimal, u32, zero-bytes, tls-cipher-key-len, tls-cipher-hash-len, tls-hash, tls-th, tls-hmac, tls-traffic-key, tls-traffic-iv, tls-key-cipher, hkdf-extract-impl, hkdf-expand-impl, hkdf-expand-label-impl, derive-secret-impl, zero-key, hkdf-extract-h, hkdf-expand-label-h, derive-secret-h, sha384-impl, hmac-sha384-impl, tls13-derive-hs-secrets, tls13-derive-app-secrets, tls13-finished-verify, word64-add, sha512-impl, ed-expand-secret, ed-hash-to-scalar, p256-decode-public, ecdsa-p256-verify-impl, p256-scalar-ok, ecdsa-p256-public-key-impl, ecdsa-p256-sign-impl, mgf1-h, mgf1-sha256, rsa-pss-sha256-verify-impl, rsa-pkcs1-sha256-verify-impl, der-wrap, der-seq, der-bitstring, ed25519-oid, p256point

    use crypto_scalar25519::*;

    use result as r;

    use x509_crypto as x509c;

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

    /// XOR equal-length byte strings into sb without secret-indexed table lookups.
    // local
    // !unique: sb: !strbuf
    fn bytes_xor_loop(a: String, b: String, i: i64, n: i64, sb: Strbuf) -> String {
        if (i >= n) {
            strbuf_to_str(sb)
        } else {
            bytes_xor_loop(a, b, al_wrap((i + 1)), n, strbuf_push_byte_bang(sb, (al_at(a, i) ^ al_at(b, i))))
        }
    }

    /// XOR equal-length byte strings for the per-record nonce.
    pub fn bytes_xor(a: String, b: String) -> String {
        let n = a.len();
        bytes_xor_loop(a, b, 0, n, strbuf_new(n))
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
        bytes_u16be_at(s, i)
    }

    /// Read 24-bit big-endian from string.
    pub fn u24_be_at(s: String, i: i64) -> i64 {
        (al_wrap((al_at(s, i) << 16)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | al_at(s, al_wrap((i + 2)))))
    }

    /// Encode the exact integer written in decimal text as 32 little-endian bytes, for public constants in self-checks
    /// (strict typing has no BigInt type; secret Ed25519 scalars use crypto_scalar25519 instead).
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

    /// Fill n zero bytes into an exact-sized affine strbuf (CT-clean, zero bytes-u64 or sub calls).
    // local
    // !unique: sb: !strbuf
    fn zero_bytes_loop(n: i64, sb: Strbuf) -> String {
        if (n <= 0) {
            strbuf_to_str(sb)
        } else if (n >= 4) {
            zero_bytes_loop(al_wrap((n - 4)), strbuf_push_u32_bang(sb, 0))
        } else {
            zero_bytes_loop(al_wrap((n - 1)), strbuf_push_byte_bang(sb, 0))
        }
    }

    /// Build the zero padding bytes needed by HKDF, SHA-512 and AEAD.
    pub fn zero_bytes(n: i64) -> String {
        if (n <= 0) {
            ""
        } else {
            zero_bytes_loop(n, strbuf_new(n))
        }
    }

    /// AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32
    /// (TLS_AES_256_GCM_SHA384 0x1302 and TLS_CHACHA20_POLY1305_SHA256 0x1303).
    pub fn tls_cipher_key_len(cipher: i64) -> i64 {
        if (cipher == 4865) {
            16
        } else {
            32
        }
    }

    /// Hash.length of a suite's transcript hash and HKDF: 48 for TLS_AES_256_GCM_SHA384 (0x1302), else 32.
    pub fn tls_cipher_hash_len(cipher: i64) -> i64 {
        if (cipher == 4866) {
            48
        } else {
            32
        }
    }

    /// Hash msg with SHA-384 when hl is 48 and SHA-256 otherwise.
    pub fn tls_hash(hl: i64, msg: String) -> String {
        if (hl == 48) {
            sha384_impl(msg)
        } else {
            sha256(msg)
        }
    }

    /// Transcript-Hash(msgs) under the negotiated suite's hash.
    pub fn tls_th(cipher: i64, msgs: String) -> String {
        tls_hash(tls_cipher_hash_len(cipher), msgs)
    }

    /// HMAC with SHA-384 when hl is 48 and SHA-256 otherwise.
    pub fn tls_hmac(hl: i64, key: String, msg: String) -> String {
        if (hl == 48) {
            hmac_sha384_impl(key, msg)
        } else {
            hmac_sha256(key, msg)
        }
    }

    /// Record protection key from a traffic secret. An AES-256-GCM key carries one trailing 0x02 suite byte
    /// (33 bytes), so record sealing and the RFC 8446 5.5 budget dispatch on key length alone:
    /// 16 AES-128-GCM, 32 ChaCha20-Poly1305, 33 AES-256-GCM.
    pub fn tls_traffic_key(cipher: i64, secret: String) -> String {
        let k = hkdf_expand_label_h(tls_cipher_hash_len(cipher), secret, "key", "", tls_cipher_key_len(cipher));
        if (cipher == 4866) {
            concat(k, bytes_byte(2))
        } else {
            k
        }
    }

    /// Record protection IV (12 bytes) from a traffic secret under the suite's hash.
    pub fn tls_traffic_iv(cipher: i64, secret: String) -> String {
        hkdf_expand_label_h(tls_cipher_hash_len(cipher), secret, "iv", "", 12)
    }

    /// Suite of a record key as tls-traffic-key builds it: 16 bytes 0x1301, 33 bytes 0x1302, else 0x1303.
    pub fn tls_key_cipher(key: String) -> i64 {
        if (key.len() == 16) {
            4865
        } else if (key.len() == 33) {
            4866
        } else {
            4867
        }
    }

    /// HKDF-Extract(salt, ikm) = HMAC-Hash(salt, ikm) with the hl-byte hash.
    pub fn hkdf_extract_h(hl: i64, salt: String, ikm: String) -> String {
        tls_hmac(hl, salt, ikm)
    }

    /// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
    pub fn hkdf_extract_impl(salt: String, ikm: String) -> String {
        hmac_sha256(salt, ikm)
    }

    /// Derive HKDF blocks with a one-byte counter into an exact-sized affine strbuf (zero 1-byte sub interning).
    // local
    // !unique: sb: !strbuf
    fn hkdf_expand_loop(hl: i64, bsz: i64, prk: String, info: String, n: i64, done: i64, i: i64, prev: String, sb: Strbuf) -> String {
        if (done >= n) {
            strbuf_to_str(sb)
        } else {
            let mb: Strbuf = strbuf_new(al_wrap((al_wrap((prev.len() + info.len())) + 1))); // !unique
            let mb_2: Strbuf = strbuf_push_str_bang(mb, prev); // !unique
            let mb_3: Strbuf = strbuf_push_str_bang(mb_2, info); // !unique
            let mb_4: Strbuf = strbuf_push_byte_bang(mb_3, i); // !unique
            let block = tls_hmac(hl, prk, strbuf_to_str(mb_4));
            let rem = al_wrap((n - done));
            if (rem >= bsz) {
                let sb1: Strbuf = strbuf_push_str_bang(sb, block); // !unique
                hkdf_expand_loop(hl, bsz, prk, info, n, al_wrap((done + bsz)), al_wrap((i + 1)), block, sb1)
            } else {
                let sb1: Strbuf = strbuf_push_slice_bang(sb, block, 0, rem); // !unique
                strbuf_to_str(sb1)
            }
        }
    }

    /// Expand up to 255 hash blocks as required by RFC 5869 (stack-only native path for SHA-256, CT strbuf for SHA-384).
    // local
    fn hkdf_expand_h(hl: i64, prk: String, info: String, length: i64) -> String {
        if (!((hl == 32) || (hl == 48))) {
            panic!("{}", "Invalid HKDF hash length");
        } else if ((length < 0) || (length > al_wrap((255 * hl)))) {
            panic!("{}", "Invalid HKDF output length");
        } else if (hl == 32) {
            bytes_hkdf_sha256_expand(prk, info, length)
        } else {
            hkdf_expand_loop(hl, hl, prk, info, length, 0, 1, "", strbuf_new(length))
        }
    }

    /// Expand up to 255 SHA-256 blocks as required by RFC 5869 (stack-only native kernel).
    pub fn hkdf_expand_impl(prk: String, info: String, length: i64) -> String {
        if ((length < 0) || (length > 8160)) {
            panic!("{}", "Invalid HKDF output length");
        } else {
            bytes_hkdf_sha256_expand(prk, info, length)
        }
    }

    /// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding, with the hl-byte hash.
    pub fn hkdf_expand_label_h(hl: i64, secret: String, label: String, context: String, length: i64) -> String {
        if (!((hl == 32) || (hl == 48))) {
            panic!("{}", "Invalid HKDF hash length");
        } else if ((label == "") ||
            (label.len() > 249) ||
            (context.len() > 255) ||
            (length < 0) ||
            (length > al_wrap((255 * hl)))) {
            panic!("{}", "Invalid TLS HKDF label or length");
        } else if (hl == 32) {
            bytes_hkdf_sha256_expand_label(secret, label, context, length)
        } else {
            let tls_label = concat("tls13 ", label);
            let ib: Strbuf = strbuf_new(al_wrap((4 + al_wrap((tls_label.len() + context.len()))))); // !unique
            let ib_2: Strbuf = strbuf_push_byte_bang(ib, ((length >> 8) & 255)); // !unique
            let ib_3: Strbuf = strbuf_push_byte_bang(ib_2, (length & 255)); // !unique
            let ib_4: Strbuf = strbuf_push_byte_bang(ib_3, tls_label.len()); // !unique
            let ib_5: Strbuf = strbuf_push_str_bang(ib_4, tls_label); // !unique
            let ib_6: Strbuf = strbuf_push_byte_bang(ib_5, context.len()); // !unique
            let ib_7: Strbuf = strbuf_push_str_bang(ib_6, context); // !unique
            hkdf_expand_h(hl, secret, strbuf_to_str(ib_7), length)
        }
    }

    /// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding (SHA-256, zero intermediate allocs).
    pub fn hkdf_expand_label_impl(secret: String, label: String, context: String, length: i64) -> String {
        if ((label == "") ||
            (label.len() > 249) ||
            (context.len() > 255) ||
            (length < 0) ||
            (length > 8160)) {
            panic!("{}", "Invalid TLS HKDF label or length");
        } else {
            bytes_hkdf_sha256_expand_label(secret, label, context, length)
        }
    }

    /// Derive-Secret(secret, label, messages) for the hl-byte hash.
    pub fn derive_secret_h(hl: i64, secret: String, label: String, messages: String) -> String {
        hkdf_expand_label_h(hl, secret, label, tls_hash(hl, messages), hl)
    }

    /// Derive-Secret for TLS 1.3 key schedule.
    pub fn derive_secret_impl(secret: String, label: String, messages: String) -> String {
        derive_secret_h(32, secret, label, messages)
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

    /// Derive TLS 1.3 application secrets and record keys of cipher from the hash through server Finished.
    pub fn tls13_derive_app_secrets(hs_secret: String, full_hash: String, cipher: i64) -> HashMap<Symbol, String> {
        let hl = tls_cipher_hash_len(cipher);
        let derived = derive_secret_h(hl, hs_secret, "derived", "");
        let master = hkdf_extract_h(hl, derived, zero_bytes(hl));
        let c_ap = hkdf_expand_label_h(hl, master, "c ap traffic", full_hash, hl);
        let s_ap = hkdf_expand_label_h(hl, master, "s ap traffic", full_hash, hl);
        HashMap::from([
            (sym("c-key"), tls_traffic_key(cipher, c_ap)),
            (sym("c-iv"), tls_traffic_iv(cipher, c_ap)),
            (sym("s-key"), tls_traffic_key(cipher, s_ap)),
            (sym("s-iv"), tls_traffic_iv(cipher, s_ap)),
            (sym("c-ap"), c_ap),
            (sym("s-ap"), s_ap)
        ])
    }

    /// Compute Finished verify_data; a 48-byte base key is a SHA-384 traffic secret, any other a SHA-256 one.
    pub fn tls13_finished_verify(base_key: String, th: String) -> String {
        let hl = (if (base_key.len() == 48) { 48 } else { 32 });
        let fk = hkdf_expand_label_h(hl, base_key, "finished", "", hl);
        tls_hmac(hl, fk, th)
    }

    /// Add two SHA-512 words, propagating the low-lane carry before truncating.
    pub fn word64_add(a: Word64, b: Word64) -> Word64 {
        let lo = al_wrap((word64_lo(a) + word64_lo(b)));
        make_word64(u32(al_wrap((al_wrap((word64_hi(a) + word64_hi(b))) + (lo >> 32)))), u32(lo))
    }

    /// Compute the raw, 64-byte SHA-512 digest (`bytes-sha512` runtime builtin).
    pub fn sha512_impl(msg: String) -> String {
        bytes_sha512(msg)
    }

    /// Compute the raw, 48-byte SHA-384 digest (`bytes-sha384` runtime builtin).
    pub fn sha384_impl(msg: String) -> String {
        bytes_sha384(msg)
    }

    /// XOR every byte of s[0..n) with the constant c without secret-indexed table lookups.
    // local
    // !unique: sb: !strbuf
    fn xor_const_bytes(s: String, c: i64, i: i64, n: i64, sb: Strbuf) -> String {
        if (i >= n) {
            strbuf_to_str(sb)
        } else {
            xor_const_bytes(s, c, al_wrap((i + 1)), n, strbuf_push_byte_bang(sb, (al_at(s, i) ^ c)))
        }
    }

    /// RFC 2104 / RFC 4231 HMAC-SHA384 (128-byte block; longer keys are hashed first).
    pub fn hmac_sha384_impl(key: String, msg: String) -> String {
        let k = (if (key.len() > 128) { sha384_impl(key) } else { key });
        let kb = concat(k, zero_bytes(al_wrap((128 - k.len()))));
        sha384_impl(concat(xor_const_bytes(kb, 92, 0, 128, strbuf_new(128)), sha384_impl(concat(xor_const_bytes(kb, 54, 0, 128, strbuf_new(128)), msg))))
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

    /// Reduce the 64-byte little-endian hash modulo the group order with the constant-time fixed-limb
    /// crypto_scalar25519 reduction (no BigInt or decimal-string conversion of secret nonces).
    pub fn ed_hash_to_scalar(h: String) -> String {
        ed_reduce64_ct(h)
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
                let r_2 = al_mod((s2 - s1), pp);
                let hh = al_mod((h * h), pp);
                let hhh = al_mod((h * hh), pp);
                let v = al_mod((u1 * hh), pp);
                let nx = al_mod((((r_2 * r_2) - hhh) - (2 * v)), pp);
                let ny = al_mod(((r_2 * al_mod((v - nx), pp)) - (s1 * hhh)), pp);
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
        let zi = x509c::mod_pow(al_mod((p256point_z(p) as i64), pp), (pp - 2), pp);
        let zi2 = al_mod((zi * zi), pp);
        (al_mod(((p256point_x(p) as i64) * zi2), pp)).to_string()
    }

    /// Validate and decode an uncompressed SEC1 P-256 public point.
    pub fn p256_decode_public(wire: String) -> Option<P256Point> {
        if ((!(wire.len() == 65)) || (!(al_at(wire, 0) == 4))) {
            None
        } else {
            let pp = compile_error!("Alien integer literal 115792089210356248762697446949407573530086143415290314195533631308867097853951 exceeds the Rust view's i128 range");
            let x = x509c::bytes_to_uint((&wire[1..33] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let y = x509c::bytes_to_uint((&wire[33..65] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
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
                    (x509c::bytes_to_uint((&s[start..next] /* approximate: byte-string sub, panics off a UTF-8 boundary */))).to_string(),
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
            let r_2 = der_positive_integer(sig, 2, sig.len());
            if r_2.is_none() {
                None
            } else {
                let s = der_positive_integer(sig, tail(r_2), sig.len());
                if (s.is_none() || (!(tail(s) == sig.len()))) {
                    None
                } else {
                    cons(head(r_2), head(s))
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
            let r_2 = (head(rs) as i64);
            let s = (tail(rs) as i64);
            if ((r_2 <= 0) || (r_2 >= pn) || (s <= 0) || (s >= pn)) {
                None
            } else {
                let w = x509c::mod_pow(al_mod(s, pn), (pn - 2), pn);
                let z = x509c::bytes_to_uint(sha256(msg));
                let u1 = al_mod((z * w), pn);
                let u2 = al_mod((r_2 * w), pn);
                let g = make_p256point(
                    "48439561293906451759052585252797914202762949526041747995844080717082404635286",
                    "36134250956749795798585127919587881956611106672985015071877198253568414405109",
                    "1"
                );
                let rpoint = p256_add(p256_mul_loop(u1.to_string(), g, p256_infinity()), p256_mul_loop(u2.to_string(), q, p256_infinity()));
                ((!((p256point_z(rpoint) as i64) == 0)) && (al_mod((p256_affine_x(rpoint) as i64), pn) == r_2))
            }
        }
    }

    /// A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n, checked branch-free on fixed
    /// radix-2^52 limbs by x509_crypto (no BigInt conversion of the secret; only the accept bit is released).
    pub fn p256_scalar_ok(d: String) -> bool {
        x509c::p256_scalar_ok_p(d)
    }

    /// Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range,
    /// with the constant-time fixed-window Montgomery ladder of x509_crypto.
    pub fn ecdsa_p256_public_key_impl(private_key: String) -> Option<String> {
        let __xar_m = x509c::p256_public_key(private_key);
        if false {
            pub_
        } else if false {
            None
        } else {
            None
        }
    }

    /// Minimal positive DER INTEGER for a 32-byte unsigned big-endian public value (zero bytes stripped from i).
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

    /// Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key outside
    /// 1 <= d < n. The secret scalars d, k, k^-1 and s stay in x509_crypto fixed-limb Montgomery arithmetic.
    pub fn ecdsa_p256_sign_impl(private_key: String, msg: String) -> Option<String> {
        let __xar_m = x509c::p256_sign(private_key, msg);
        if false {
            der_seq(concat(der_uint32_bytes(head(rs), 0), der_uint32_bytes(tail(rs), 0)))
        } else if false {
            None
        } else {
            None
        }
    }

    /// Expand RFC 8017 MGF1 blocks (hl=32 SHA-256 or hl=48 SHA-384) into an exact-sized affine strbuf (zero sub interning).
    // local
    // !unique: sb: !strbuf
    fn mgf1_loop(hl: i64, seed: String, mask_len: i64, done: i64, counter: i64, sb: Strbuf) -> String {
        if (done >= mask_len) {
            strbuf_to_str(sb)
        } else {
            let mb: Strbuf = strbuf_new(al_wrap((seed.len() + 4))); // !unique
            let mb_2: Strbuf = strbuf_push_str_bang(mb, seed); // !unique
            let mb_3: Strbuf = strbuf_push_byte_bang(mb_2, ((counter >> 24) & 255)); // !unique
            let mb_4: Strbuf = strbuf_push_byte_bang(mb_3, ((counter >> 16) & 255)); // !unique
            let mb_5: Strbuf = strbuf_push_byte_bang(mb_4, ((counter >> 8) & 255)); // !unique
            let mb_6: Strbuf = strbuf_push_byte_bang(mb_5, (counter & 255)); // !unique
            let block = tls_hash(hl, strbuf_to_str(mb_6));
            let rem = al_wrap((mask_len - done));
            if (rem >= hl) {
                let sb1: Strbuf = strbuf_push_str_bang(sb, block); // !unique
                mgf1_loop(hl, seed, mask_len, al_wrap((done + hl)), al_wrap((counter + 1)), sb1)
            } else {
                let sb1: Strbuf = strbuf_push_slice_bang(sb, block, 0, rem); // !unique
                strbuf_to_str(sb1)
            }
        }
    }

    /// RFC 8017 MGF1 using SHA-256 (hl=32) or SHA-384 (hl=48) with exact pre-sized strbuf output.
    pub fn mgf1_h(hl: i64, seed: String, mask_len: i64) -> String {
        if (!((hl == 32) || (hl == 48))) {
            panic!("{}", "Invalid MGF1 hash length");
        } else if ((mask_len < 0) || (mask_len > al_wrap((4294967296 * hl)))) {
            panic!("{}", "Invalid MGF1 mask length");
        } else if (mask_len == 0) {
            ""
        } else {
            mgf1_loop(hl, seed, mask_len, 0, 0, strbuf_new(mask_len))
        }
    }

    /// MGF1 with SHA-256.
    pub fn mgf1_sha256(seed: String, mask_len: i64) -> String {
        mgf1_h(32, seed, mask_len)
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

    /// Recover a fixed-width RSA encoded message using binary BigInt arithmetic after checking lengths up front.
    // local
    fn rsa_recover(modulus: String, exponent: i64, signature: String) -> Option<String> {
        let k = modulus.len();
        if ((k < 256) ||
            (k > 512) ||
            (!(signature.len() == k)) ||
            (exponent <= 1) ||
            ((exponent & 1) == 0) ||
            (!((al_at(modulus, 0) & 128) == 128)) ||
            ((al_at(modulus, al_wrap((k - 1))) & 1) == 0)) {
            None
        } else {
            let n = x509c::bytes_to_uint(modulus);
            let s = x509c::bytes_to_uint(signature);
            if ((s >= n) || (n == 0)) {
                None
            } else {
                let __xar_m = x509c::uint_to_bytes_be(x509c::mod_pow(s, exponent, n), k);
                if false {
                    b
                } else if false {
                    None
                } else {
                    None
                }
            }
        }
    }

    /// Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
    pub fn rsa_pss_sha256_verify_impl(modulus: String, exponent: i64, msg: String, signature: String) -> bool {
        let em = rsa_recover(modulus, exponent, signature);
        if em.is_none() {
            None
        } else {
            let em_len = em.len();
            let em_bits = al_wrap((al_wrap((em_len * 8)) - 1));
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

