// [Alien pure view (rust) | 20 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_tls_pqc {
    // export: tls-record-seal, tls-record-open, tls-next-traffic, tls-mldsa-level, tls-mldsa-scheme-kind, tls-mldsa-sign, tls-mldsa-verify, tls-pqc-self-check, tls-slot-alg, tls-slot-klen-tag, tls-slot-from-key, tls-slot-seal, tls-slot-open, tls-slot-next-traffic, tls-slot-wipe-all!

    use acr_tls_crypto::*;

    use result as r;

    use crypto_mldsa as mldsa;

    /// AEAD inputs inside the RFC 8446 / SP 800-38D limits for a record key: 12-byte nonce, plaintext under 2^32-2 blocks.
    // local
    fn record_inputs_ok(key: String, nonce: String, n: i64) -> bool {
        let kl = key.len();
        (
            ((kl == 16) || ((kl == 32) || ((kl == 33) && (al_at(key, 32) == 2)))) &&
            ((nonce.len() == 12) && ((n >= 0) && (n <= 68719476704)))
        )
    }

    /// Seal plaintext as ciphertext || 16-byte tag under the record key's suite: AES-128-GCM (16 bytes),
    /// ChaCha20-Poly1305 (32 bytes) or AES-256-GCM (32 key bytes plus the 0x02 suite byte); errors on invalid inputs.
    pub fn tls_record_seal(key: String, nonce: String, aad: String, plaintext: String) -> String {
        if (!(al_truthy(&(record_inputs_ok(key, nonce, plaintext.len()))))) {
            panic!("{}", "TLS record AEAD: invalid key or nonce");
        } else if (key.len() == 16) {
            bytes_aes128_gcm_seal(key, nonce, aad, plaintext)
        } else if (key.len() == 33) {
            bytes_aes256_gcm_seal(
                (&key[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                nonce,
                aad,
                plaintext
            )
        } else {
            bytes_chacha20_poly1305_seal(key, nonce, aad, plaintext)
        }
    }

    /// Open ciphertext || tag under the record key's suite; nil on malformed input or authentication failure.
    pub fn tls_record_open(key: String, nonce: String, aad: String, ct: String) -> Option<String> {
        if ((ct.len() < 16) || (!(al_truthy(&(record_inputs_ok(key, nonce, al_wrap((ct.len() - 16)))))))) {
            None
        } else if (key.len() == 16) {
            bytes_aes128_gcm_open(key, nonce, aad, ct)
        } else if (key.len() == 33) {
            bytes_aes256_gcm_open(
                (&key[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                nonce,
                aad,
                ct
            )
        } else {
            bytes_chacha20_poly1305_open(key, nonce, aad, ct)
        }
    }

    /// RFC 8446 7.2 KeyUpdate for the suite of record key key: the "traffic upd" successor of secret (Hash.length
    /// bytes) with its record key and IV, as #(secret key iv).
    pub fn tls_next_traffic(secret: String, key: String) -> (String, String, String) {
        let cipher = tls_key_cipher(key);
        let hl = tls_cipher_hash_len(cipher);
        let next = hkdf_expand_label_h(hl, secret, "traffic upd", "", hl);
        vec![next, tls_traffic_key(cipher, next), tls_traffic_iv(cipher, next)]
    }

    /// SecretSlot AEAD alg ID for a TLS 1.3 cipher suite: 4865->1 (AES-128-GCM), 4866->2 (AES-256-GCM), 4867->3 (ChaCha20).
    pub fn tls_slot_alg(cipher: i64) -> i64 {
        if (cipher == 4865) {
            1
        } else if (cipher == 4866) {
            2
        } else {
            3
        }
    }

    /// Tagged key length matching tls-record-limit: 16 (AES-128-GCM), 33 (AES-256-GCM), 32 (ChaCha20-Poly1305).
    pub fn tls_slot_klen_tag(cipher: i64) -> i64 {
        if (cipher == 4865) {
            16
        } else if (cipher == 4866) {
            33
        } else {
            32
        }
    }

    /// Build an RFC 8446 Section 7.1 HkdfLabel info string for secret-slot-hkdf-expand / -iv12.
    // local
    fn tls_hkdf_label_info(out_len: i64, label: String) -> String {
        let full = concat("tls13 ", label);
        concat(bytes_byte(((out_len >> 8) & 255)), bytes_byte((out_len & 255)), bytes_byte(full.len()), full, bytes_byte(0))
    }

    /// Move a TLS traffic key (16 B, 32 B, or 33 B tagged AES-256) into a non-moving SecretSlot (0 if empty).
    pub fn tls_slot_from_key(k: String) -> i64 {
        let n = k.len();
        if (n == 0) {
            0
        } else if (n == 33) {
            secret_slot_from_bytes((&k[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            secret_slot_from_bytes(k)
        }
    }

    /// Seal a TLS record reading the key directly from non-moving SecretSlot (zero GC-heap key copy).
    pub fn tls_slot_seal(cipher: i64, slot: i64, nonce: String, aad: String, plaintext: String) -> String {
        if ((slot <= 0) || (!(nonce.len() == 12)) || (plaintext.len() > 68719476704)) {
            panic!("{}", "TLS slot AEAD: invalid slot or nonce");
        } else {
            secret_slot_aead_seal(tls_slot_alg(cipher), slot, nonce, aad, plaintext)
        }
    }

    /// Open a TLS record reading the key directly from non-moving SecretSlot; nil on auth failure.
    pub fn tls_slot_open(cipher: i64, slot: i64, nonce: String, aad: String, ct: String) -> Option<String> {
        if ((slot <= 0) || (ct.len() < 16) || (!(nonce.len() == 12))) {
            None
        } else {
            secret_slot_aead_open(tls_slot_alg(cipher), slot, nonce, aad, ct)
        }
    }

    /// RFC 8446 Section 7.2 KeyUpdate directly SecretSlot -> SecretSlot: derives next traffic secret, key, and 12-B IV
    /// without materializing any secret or key on the GC heap, then deterministically wipes old sec-slot and key-slot.
    pub fn tls_slot_next_traffic(cipher: i64, sec_slot: i64, key_slot: i64) -> (i64, i64, String) {
        let halg = (if (cipher == 4866) { 2 } else { 1 });
        let hl = (if (cipher == 4866) { 48 } else { 32 });
        let kl = (if (cipher == 4865) { 16 } else { 32 });
        let nsec = secret_slot_hkdf_expand(halg, sec_slot, tls_hkdf_label_info(hl, "traffic upd"), hl);
        let nkey = secret_slot_hkdf_expand(halg, nsec, tls_hkdf_label_info(kl, "key"), kl);
        let niv = secret_slot_hkdf_iv12(halg, nsec, tls_hkdf_label_info(12, "iv"));
        let _w1 = (if (key_slot > 0) { secret_slot_wipe_bang(key_slot) } else { None });
        let _w2 = (if (sec_slot > 0) { secret_slot_wipe_bang(sec_slot) } else { None });
        vec![nsec, nkey, niv]
    }

    /// Deterministically wipe up to four SecretSlots (0 entries are no-ops).
    pub fn tls_slot_wipe_all_bang(s1: i64, s2: i64, s3: i64, s4: i64) -> bool {
        let _1 = (if (s1 > 0) { secret_slot_wipe_bang(s1) } else { None });
        let _2 = (if (s2 > 0) { secret_slot_wipe_bang(s2) } else { None });
        let _3 = (if (s3 > 0) { secret_slot_wipe_bang(s3) } else { None });
        let _4 = (if (s4 > 0) { secret_slot_wipe_bang(s4) } else { None });
        true
    }

    /// FIPS 204 parameter set of an ML-DSA key kind ('mldsa44, 'mldsa65, 'mldsa87), else 0.
    pub fn tls_mldsa_level(kind: Symbol) -> i64 {
        if al_eq(kind, sym("mldsa44")) {
            44
        } else if al_eq(kind, sym("mldsa65")) {
            65
        } else if al_eq(kind, sym("mldsa87")) {
            87
        } else {
            0
        }
    }

    /// Key kind of an ML-DSA SignatureScheme (0x0904, 0x0905, 0x0906), else 'none.
    pub fn tls_mldsa_scheme_kind(scheme: i64) -> Symbol {
        if (scheme == 2308) {
            sym("mldsa44")
        } else if (scheme == 2309) {
            sym("mldsa65")
        } else if (scheme == 2310) {
            sym("mldsa87")
        } else {
            sym("none")
        }
    }

    /// Hedged pure ML-DSA signature (empty context) over the RFC 8446 4.4.3 CertificateVerify content msg with the
    /// 32-byte seed xi and a fresh 32-byte rnd; nil for a non-ML-DSA kind or malformed key.
    pub fn tls_mldsa_sign(kind: Symbol, xi: String, msg: String, rnd: String) -> Option<String> {
        let lvl = tls_mldsa_level(kind);
        if ((lvl == 0) || (!(xi.len() == 32)) || (!(rnd.len() == 32))) {
            None
        } else {
            let __xar_m = mldsa::mldsa_sign(lvl, xi, msg, "", rnd);
            if false {
                sig
            } else if false {
                None
            } else {
                None
            }
        }
    }

    /// Verify a pure ML-DSA signature (empty context) of kind over msg with public key pk (strict FIPS 204 lengths).
    pub fn tls_mldsa_verify(kind: Symbol, pk: String, msg: String, sig: String) -> bool {
        let lvl = tls_mldsa_level(kind);
        (if (lvl > 0) { mldsa::mldsa_verify(lvl, pk, msg, "", sig) } else { None })
    }

    /// Value of one ASCII hex digit.
    // local
    fn hex_val(c: i64) -> i64 {
        if (c <= 57) {
            al_wrap((c - 48))
        } else {
            al_wrap((c - 87))
        }
    }

    /// Decode a lowercase hex fixture.
    // local
    fn unhex(s: String, i: i64, acc: Vec<String>) -> String {
        if (i >= s.len()) {
            bytes_concat(reverse(acc))
        } else {
            unhex(s, al_wrap((i + 2)), cons(bytes_byte((al_wrap((hex_val(al_at(s, i)) << 4)) | hex_val(al_at(s, al_wrap((i + 1)))))), acc))
        }
    }

    /// n copies of byte b.
    // local
    fn bytes_repeat_byte(b: i64, n: i64) -> String {
        if (n <= 0) {
            ""
        } else {
            concat(bytes_byte(b), bytes_repeat_byte(b, al_wrap((n - 1))))
        }
    }

    /// FIPS 180-4 SHA-384 "abc", RFC 4231 HMAC-SHA384 test cases 1 and 6, NIST GCM test cases 13 and 14 (AES-256),
    /// tagged-key tamper and untagged 33-byte key rejection, and the SHA-384 KeyUpdate successor lengths.
    pub fn tls_pqc_self_check() -> bool {
        let k = concat(zero_bytes(32), bytes_byte(2));
        let iv = zero_bytes(12);
        let tc13 = tls_record_seal(k, iv, "", "");
        let tc14 = tls_record_seal(k, iv, "", zero_bytes(16));
        let bad = concat((&tc14[0..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte((al_at(tc14, 31) ^ 1)));
        let sec = zero_bytes(48);
        let nx = tls_next_traffic(sec, k);
        (
            (sha384_impl("abc") == unhex(concat("cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed", "8086072ba1e7cc2358baeca134c825a7"), 0, None)) &&
            (
                (hmac_sha384_impl(unhex("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b", 0, None), "Hi There") == unhex(concat("afd03944d84895626b0825f4ab46907f15f9dadbe4101ec682aa034c7cebc59c", "faea9ea9076ede7f4af152e8b2fa9cb6"), 0, None)) &&
                (
                    (hmac_sha384_impl(
                        bytes_repeat_byte(170, 131),
                        "Test Using Larger Than Block-Size Key - Hash Key First"
                    ) == unhex(concat("4ece084485813e9088d2c63a041bc5b44f9ef1012a2b588f3cd11f05033ac4c6", "0c2ef6ab4030fe8296248df163f44952"), 0, None)) &&
                    (
                        (tc13 == unhex("530f8afbc74536b9a963b4f1c4cb738b", 0, None)) &&
                        (
                            (tc14 == unhex("cea7403d4d606b6e074ec5d3baf39d18d0d1c8a799996bf0265b98b5d48ab919", 0, None)) &&
                            (
                                (tls_record_open(k, iv, "", tc14) == zero_bytes(16)) &&
                                (
                                    (tls_record_open(k, iv, "", bad)).is_none() &&
                                    (
                                        (tls_record_open(k, iv, "x", tc14)).is_none() &&
                                        (
                                            (tls_record_open(concat(zero_bytes(32), bytes_byte(1)), iv, "", tc14)).is_none() &&
                                            (
                                                (tls_key_cipher(k) == 4866) &&
                                                (
                                                    ((al_at(nx, 0)).len() == 48) &&
                                                    (
                                                        ((al_at(nx, 1)).len() == 33) &&
                                                        (
                                                            ((al_at(nx, 2)).len() == 12) &&
                                                            (
                                                                (al_at(nx, 0) == hkdf_expand_label_h(48, sec, "traffic upd", "", 48)) &&
                                                                (
                                                                    (tls_mldsa_level(tls_mldsa_scheme_kind(2309)) == 65) &&
                                                                    al_eq(tls_mldsa_scheme_kind(2055), sym("none"))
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
    }

}

