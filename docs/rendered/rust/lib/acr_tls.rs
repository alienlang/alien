// [Alien pure view (rust) | 178 fns, 3 structs | 74 effectful]
// effects: spawn=3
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_tls {
    // export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-ecb-block, aes128-gcm-encrypt, aes128-gcm-decrypt, aes128-gcm-slot-seal, aes128-gcm-slot-open, aes256-gcm-slot-seal, aes256-gcm-slot-open, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-connect-insecure, acr-tls-handoff, acr-tls-handoff-duplex, acr-tls-read-duplex, acr-tls-read-ahead, acr-tls-record-limit, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-write-deadline, acr-tls-write-and-close-notify, acr-tls-close, acr-tls-close-notify, acr-tls-scrub, acr-tls-close-scrub, acr-tls-session-secrets, acr-tls-dir-slots, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-tls-resumed, acr-tls-take-ticket, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

    use acr_net::*;

    use acr_tls_crypto::*;

    use crypto_field25519::*;

    use crypto_scalar25519::*;

    use acr_tls_asn1::*;

    use acr_tls_msg::*;

    use acr_tls_psk::*;

    use acr_tls_pqc::*;

    /// Match a host against SAN identities, falling back to CN only when SAN is absent.
    pub fn acr_tls_hostname_match(host: String, san_names: Vec<String>, common_name: String, san_present: bool) -> bool {
        x509_hostname_match(host, san_names, common_name, san_present)
    }

    /// Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body.
    pub fn acr_tls_parse_pem(pem: String) -> Vec<String> {
        pem_parse_certs(pem)
    }

    /// Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
    // !caps: (!fs-ro !try)
    pub fn acr_tls_load_system_ca() -> String {
        pem_load_system_ca()
    }

    /// 32 fresh bytes straight from the OS CSPRNG (getrandom / arc4random_buf / BCryptGenRandom via the runtime PAL),
    /// with no userspace pool to duplicate across fork; sys-random-bytes raises instead of returning short output.
    // local
    // !caps: !fs-ro
    fn random32() -> String {
        let r = sys_random_bytes(32);
        if (r.len() == 32) {
            r
        } else {
            panic!("{}", "acr_tls: OS CSPRNG returned short output");
        }
    }

    /// Independent handshake secrets expanded with HKDF from one seed (a fresh OS CSPRNG random32 unless eseed is a
    /// 32-byte single-use acr_tls_vault seed): key share, hello random, and 64-byte ML-KEM seed only when hybrid is used.
    // local
    // !caps: !fs-ro
    fn tls_rand_set(eseed: String, need_kem: bool) -> (String, String, String) {
        let seed = (if (eseed.len() == 32) { eseed } else { random32() });
        vec![
            hkdf_expand_label_impl(seed, "alien key share", "", 32),
            hkdf_expand_label_impl(seed, "alien hello random", "", 32),
            if al_truthy(&(need_kem)) {
                hkdf_expand_label_impl(seed, "alien mlkem seed", "", 64)
            } else {
                ""
            }
        ]
    }

    /// Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
    pub fn x25519_scalarmult(k: String, u: String) -> String {
        if ((!(k.len() == 32)) || (!(u.len() == 32))) {
            panic!("{}", "X25519 requires 32-byte inputs");
        } else {
            x25519_raw(k, u)
        }
    }

    /// X25519 base-point multiplication (u = 9) through the birationally equivalent Ed25519 base point: the flat-limb
    /// fixed-base comb gives [k]B and u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y), byte-identical to the ladder on u = 9.
    pub fn x25519_base(k: String) -> String {
        if (!(k.len() == 32)) {
            panic!("{}", "X25519 requires 32-byte inputs");
        } else {
            x25519_base_raw(k)
        }
    }

    /// Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter.
    // local
    fn chacha20_inputs_ok(key: String, ctr: i64, nonce: String, n: i64) -> bool {
        (
            (key.len() == 32) &&
            (
                (nonce.len() == 12) &&
                ((ctr >= 0) && ((ctr <= 4294967295) && (n <= ((4294967296 - ctr) * 64))))
            )
        )
    }

    /// Produce one 64-byte ChaCha20 block (`bytes-chacha20-block` SIMD fast path); reject invalid inputs before dispatch.
    pub fn chacha20_block(key: String, counter: i64, nonce: String) -> String {
        if al_truthy(&(chacha20_inputs_ok(key, counter, nonce, 64))) {
            bytes_chacha20_block(key, counter, nonce)
        } else {
            panic!("{}", "Invalid ChaCha20 key, nonce or counter");
        }
    }

    /// Encrypt/decrypt a stream without ever reusing block counter zero on overflow (`bytes-chacha20-xor` SIMD fast path).
    pub fn chacha20_encrypt(key: String, counter: i64, nonce: String, plaintext: String) -> String {
        if al_truthy(&(chacha20_inputs_ok(key, counter, nonce, plaintext.len()))) {
            bytes_chacha20_xor(key, counter, nonce, plaintext)
        } else {
            panic!("{}", "Invalid ChaCha20 key, nonce or counter range");
        }
    }

    /// Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s.
    // local
    fn poly1305_finish(key: String, h0: i64, h1: i64, h2: i64, h3: i64, h4: i64) -> String {
        let mask = 67108863;
        let h2_2 = al_wrap((h2 + (h1 >> 26)));
        let h1_2 = (h1 & mask);
        let h3_2 = al_wrap((h3 + (h2_2 >> 26)));
        let h2_3 = (h2_2 & mask);
        let h4_2 = al_wrap((h4 + (h3_2 >> 26)));
        let h3_3 = (h3_2 & mask);
        let h0_2 = al_wrap((h0 + al_wrap(((h4_2 >> 26) * 5))));
        let h4_3 = (h4_2 & mask);
        let h1_3 = al_wrap((h1_2 + (h0_2 >> 26)));
        let h0_3 = (h0_2 & mask);
        let g0 = al_wrap((h0_3 + 5));
        let g1 = al_wrap((h1_3 + (g0 >> 26)));
        let g2 = al_wrap((h2_3 + (g1 >> 26)));
        let g3 = al_wrap((h3_3 + (g2 >> 26)));
        let g4 = al_wrap((al_wrap((h4_3 + (g3 >> 26))) - 67108864));
        let keep = (g4 >> 26);
        let reduce = (keep ^ -1);
        let h0_4 = ((h0_3 & keep) | ((g0 & mask) & reduce));
        let h1_4 = ((h1_3 & keep) | ((g1 & mask) & reduce));
        let h2_4 = ((h2_3 & keep) | ((g2 & mask) & reduce));
        let h3_4 = ((h3_3 & keep) | ((g3 & mask) & reduce));
        let h4_4 = ((h4_3 & keep) | (g4 & reduce));
        let f0 = al_wrap((u32((h0_4 | al_wrap((h1_4 << 26)))) + bytes_u32_at(key, 16)));
        let f1 = al_wrap((al_wrap((u32(((h1_4 >> 6) | al_wrap((h2_4 << 20)))) + bytes_u32_at(key, 20))) + (f0 >> 32)));
        let f2 = al_wrap((al_wrap((u32(((h2_4 >> 12) | al_wrap((h3_4 << 14)))) + bytes_u32_at(key, 24))) + (f1 >> 32)));
        let f3 = al_wrap((al_wrap((u32(((h3_4 >> 18) | al_wrap((h4_4 << 8)))) + bytes_u32_at(key, 28))) + (f2 >> 32)));
        concat(bytes_u32(f0), bytes_u32(f1), bytes_u32(f2), bytes_u32(f3))
    }

    /// Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. Absorbs msg[i..n),
    /// then each (bytes . end) segment, reading full blocks in place. A short final block gets the 0x01
    /// terminator, or in padded mode (the RFC 8439 AEAD layout) zero fill as a full 16-byte block.
    // local
    fn poly1305_loop(key: String, msg: String, i: i64, n: i64, segs: Vec<(String, i64)>, padded: bool, r0: i64, r1: i64, r2: i64, r3: i64, r4: i64, h0: i64, h1: i64, h2: i64, h3: i64, h4: i64) -> String {
        let remaining = al_wrap((n - i));
        if (remaining > 0) {
            let mask = 67108863;
            let full = (if al_truthy(&(padded)) { padded } else { (remaining >= 16) });
            let block = (if (remaining >= 16) { msg } else { (if al_truthy(&(padded)) { concat((&msg[i..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), zero_bytes(16)) } else { concat((&msg[i..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_u64(1), bytes_u64(0)) }) });
            let off = (if (remaining >= 16) { i } else { 0 });
            let hibit = (if al_truthy(&(full)) { 16777216 } else { 0 });
            let h0_2 = al_wrap((h0 + (bytes_u32_at(block, off) & mask)));
            let h1_2 = al_wrap((h1 + ((bytes_u32_at(block, al_wrap((off + 3))) >> 2) & mask)));
            let h2_2 = al_wrap((h2 + ((bytes_u32_at(block, al_wrap((off + 6))) >> 4) & mask)));
            let h3_2 = al_wrap((h3 + ((bytes_u32_at(block, al_wrap((off + 9))) >> 6) & mask)));
            let h4_2 = al_wrap((h4 + al_wrap(((bytes_u32_at(block, al_wrap((off + 12))) >> 8) + hibit))));
            let s1 = al_wrap((r1 * 5));
            let s2 = al_wrap((r2 * 5));
            let s3 = al_wrap((r3 * 5));
            let s4 = al_wrap((r4 * 5));
            let d0 = al_wrap((al_wrap((al_wrap((h0_2 * r0)) + al_wrap((h1_2 * s4)))) + al_wrap((al_wrap((h2_2 * s3)) + al_wrap((al_wrap((h3_2 * s2)) + al_wrap((h4_2 * s1))))))));
            let d1 = al_wrap((al_wrap((al_wrap((h0_2 * r1)) + al_wrap((h1_2 * r0)))) + al_wrap((al_wrap((h2_2 * s4)) + al_wrap((al_wrap((h3_2 * s3)) + al_wrap((h4_2 * s2))))))));
            let d2 = al_wrap((al_wrap((al_wrap((h0_2 * r2)) + al_wrap((h1_2 * r1)))) + al_wrap((al_wrap((h2_2 * r0)) + al_wrap((al_wrap((h3_2 * s4)) + al_wrap((h4_2 * s3))))))));
            let d3 = al_wrap((al_wrap((al_wrap((h0_2 * r3)) + al_wrap((h1_2 * r2)))) + al_wrap((al_wrap((h2_2 * r1)) + al_wrap((al_wrap((h3_2 * r0)) + al_wrap((h4_2 * s4))))))));
            let d4 = al_wrap((al_wrap((al_wrap((h0_2 * r4)) + al_wrap((h1_2 * r3)))) + al_wrap((al_wrap((h2_2 * r2)) + al_wrap((al_wrap((h3_2 * r1)) + al_wrap((h4_2 * r0))))))));
            let d1_2 = al_wrap((d1 + (d0 >> 26)));
            let d2_2 = al_wrap((d2 + (d1_2 >> 26)));
            let d3_2 = al_wrap((d3 + (d2_2 >> 26)));
            let d4_2 = al_wrap((d4 + (d3_2 >> 26)));
            let a0 = al_wrap(((d0 & mask) + al_wrap(((d4_2 >> 26) * 5))));
            poly1305_loop(key, msg, al_wrap((i + 16)), n, segs, padded, r0, r1, r2, r3, r4, (a0 & mask), al_wrap(((d1_2 & mask) + (a0 >> 26))), (d2_2 & mask), (d3_2 & mask), (d4_2 & mask))
        } else if segs.is_none() {
            poly1305_finish(key, h0, h1, h2, h3, h4)
        } else {
            let seg = head(segs);
            poly1305_loop(key, head(seg), 0, tail(seg), tail(segs), padded, r0, r1, r2, r3, r4, h0, h1, h2, h3, h4)
        }
    }

    /// Clamp r from a 32-byte one-time key and authenticate msg[0..n) followed by segs.
    // local
    fn poly1305_run(key: String, msg: String, n: i64, segs: Vec<(String, i64)>, padded: bool) -> String {
        poly1305_loop(key, msg, 0, n, segs, padded, (bytes_u32_at(key, 0) & 67108863), ((bytes_u32_at(key, 3) >> 2) & 67108611), ((bytes_u32_at(key, 6) >> 4) & 67092735), ((bytes_u32_at(key, 9) >> 6) & 66076671), ((bytes_u32_at(key, 12) >> 8) & 1048575), 0, 0, 0, 0, 0)
    }

    /// Clamp r as five limbs and authenticate msg with a 32-byte one-time key.
    pub fn poly1305_mac(key: String, msg: String) -> String {
        if (!(key.len() == 32)) {
            panic!("{}", "Poly1305 requires a 32-byte key");
        } else {
            poly1305_run(key, msg, msg.len(), None, None)
        }
    }

    /// AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag (HW AVX2 + native Poly1305).
    pub fn aead_encrypt(key: String, nonce: String, aad: String, plaintext: String) -> String {
        if (!(al_truthy(&(chacha20_inputs_ok(key, 1, nonce, plaintext.len()))))) {
            panic!("{}", "ChaCha20-Poly1305 requires a 32-byte key and a 12-byte nonce");
        } else {
            bytes_chacha20_poly1305_seal(key, nonce, aad, plaintext)
        }
    }

    /// AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on malformed input or tag mismatch.
    pub fn aead_decrypt(key: String, nonce: String, aad: String, ciphertext_tag: String) -> Option<String> {
        let total = ciphertext_tag.len();
        if ((total < 16) || (!(al_truthy(&(chacha20_inputs_ok(key, 1, nonce, al_wrap((total - 16)))))))) {
            None
        } else {
            bytes_chacha20_poly1305_open(key, nonce, aad, ciphertext_tag)
        }
    }

    /// Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks.
    // local
    fn aes_gcm_inputs_ok(key: String, nonce: String, n: i64) -> bool {
        ((key.len() == 16) && ((nonce.len() == 12) && ((n >= 0) && (n <= 68719476704))))
    }

    /// FIPS 197 AES-128 single-block encrypt (16-byte key, 16-byte block -> 16-byte output; QUIC header protection).
    pub fn aes128_ecb_block(key: String, block: String) -> String {
        if ((!(key.len() == 16)) || (!(block.len() == 16))) {
            panic!("{}", "AES-128-ECB requires 16-byte key and block");
        } else {
            bytes_aes128_ecb_block(key, block)
        }
    }

    /// AES-128-GCM encrypt: returns ciphertext || 16-byte tag (HW AES-NI + PCLMULQDQ when available).
    pub fn aes128_gcm_encrypt(key: String, nonce: String, aad: String, plaintext: String) -> String {
        if (!(al_truthy(&(aes_gcm_inputs_ok(key, nonce, plaintext.len()))))) {
            panic!("{}", "AES-128-GCM requires a 16-byte key and a 12-byte nonce");
        } else {
            bytes_aes128_gcm_seal(key, nonce, aad, plaintext)
        }
    }

    /// AES-128-GCM decrypt: returns plaintext, or nil on malformed input or tag mismatch.
    pub fn aes128_gcm_decrypt(key: String, nonce: String, aad: String, ciphertext_tag: String) -> Option<String> {
        let total = ciphertext_tag.len();
        if ((total < 16) || (!(al_truthy(&(aes_gcm_inputs_ok(key, nonce, al_wrap((total - 16)))))))) {
            None
        } else {
            bytes_aes128_gcm_open(key, nonce, aad, ciphertext_tag)
        }
    }

    /// Pre-expanded SecretSlot AES-128-GCM seal returning `ct || tag(16)` with zero GC key copy.
    pub fn aes128_gcm_slot_seal(key_slot: i64, nonce: String, aad: String, plaintext: String) -> String {
        secret_slot_aead_seal(1, key_slot, nonce, aad, plaintext)
    }

    /// Pre-expanded SecretSlot AES-128-GCM open returning plaintext or nil on auth failure.
    pub fn aes128_gcm_slot_open(key_slot: i64, nonce: String, aad: String, ct_tag: String) -> Option<String> {
        secret_slot_aead_open(1, key_slot, nonce, aad, ct_tag)
    }

    /// Pre-expanded SecretSlot AES-256-GCM seal returning `ct || tag(16)` with zero GC key copy.
    pub fn aes256_gcm_slot_seal(key_slot: i64, nonce: String, aad: String, plaintext: String) -> String {
        secret_slot_aead_seal(2, key_slot, nonce, aad, plaintext)
    }

    /// Pre-expanded SecretSlot AES-256-GCM open returning plaintext or nil on auth failure.
    pub fn aes256_gcm_slot_open(key_slot: i64, nonce: String, aad: String, ct_tag: String) -> Option<String> {
        secret_slot_aead_open(2, key_slot, nonce, aad, ct_tag)
    }

    /// Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305 and
    /// 33-byte (suite-tagged) keys AES-256-GCM.
    // local
    fn tls_aead_encrypt(key: String, nonce: String, aad: String, plaintext: String) -> String {
        tls_record_seal(key, nonce, aad, plaintext)
    }

    /// Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure.
    // local
    fn tls_aead_decrypt(key: String, nonce: String, aad: String, ct: String) -> Option<String> {
        tls_record_open(key, nonce, aad, ct)
    }

    /// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
    pub fn hkdf_extract(salt: String, ikm: String) -> String {
        hkdf_extract_impl(salt, ikm)
    }

    /// Expand up to 255 SHA-256 blocks as required by RFC 5869.
    pub fn hkdf_expand(prk: String, info: String, length: i64) -> String {
        hkdf_expand_impl(prk, info, length)
    }

    /// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
    pub fn hkdf_expand_label(secret: String, label: String, context: String, length: i64) -> String {
        hkdf_expand_label_impl(secret, label, context, length)
    }

    /// Derive-Secret for TLS 1.3 key schedule.
    pub fn derive_secret(secret: String, label: String, messages: String) -> String {
        derive_secret_impl(secret, label, messages)
    }

    /// Compute the raw, 64-byte SHA-512 digest.
    pub fn sha512(msg: String) -> String {
        sha512_impl(msg)
    }

    /// The fixed-base comb and flat-limb Straus verifier must agree, including [L]B = identity and non-zero k.
    // local
    fn ed_window_self_check() -> bool {
        let k = concat(bytes_u64(-1), bytes_u64(81985529216486895), zero_bytes(15), bytes_byte(15));
        let lb = decimal_to_le32("7237005577332262213973186563042994240857116359379907606001950938285454250989");
        let id_enc = concat(bytes_byte(1), zero_bytes(31));
        let one = concat(bytes_byte(1), zero_bytes(31));
        let b_enc = ed_base_encode5(one);
        let kb_enc = ed_base_encode5(k);
        let b_pt = ed_decode_valid5(b_enc);
        let kb_pt = ed_decode_valid5(kb_enc);
        if (!b_pt.is_none()) {
            if (!kb_pt.is_none()) {
                if (ed_base_encode5(lb) == id_enc) {
                    if al_truthy(&(ed_verify_flat5(kb_pt, b_pt, k, zero_bytes(32)))) {
                        ed_verify_flat5(b_pt, kb_pt, concat(bytes_byte(1), zero_bytes(31)), zero_bytes(32))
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

    /// ed-point-status5 accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
    /// y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
    /// or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
    // local
    fn ed_decode_self_check() -> bool {
        (
            (!(al_eq(ed_point_status5(concat(bytes_byte(3), zero_bytes(31))), sym("invalid")))) &&
            al_eq(ed_point_status5(decimal_to_le32("57896044618658097711785492504343953926634992332820282019728792003956564819952")), sym("invalid"))
        )
    }

    /// Compute Ed25519 public key from seed with the constant-time flat-limb base-point multiplication.
    // local
    fn ed25519_pubkey(seed: String) -> String {
        let expanded = ed_expand_secret(seed);
        let a = head(expanded);
        ed_base_encode5(a)
    }

    /// Sign a message with Ed25519 (returns 64-byte signature) from a 32-byte seed.
    pub fn ed25519_sign(seed: String, msg: String) -> String {
        if (!(seed.len() == 32)) {
            panic!("{}", "Ed25519 requires a 32-byte seed");
        } else {
            ed_sign_core(seed, None, msg)
        }
    }

    /// Ed25519 signature with the public key derived from seed here (pub nil) or once per server configuration
    /// (pub given), which saves one of the two secret scalar multiplications per signature. Both use the flat-limb
    /// masked radix-16 comb, so no table read depends on a key bit; S = r + k*a mod L uses the
    /// constant-time fixed-limb crypto_scalar25519 arithmetic (no BigInt, no secret branches).
    // local
    fn ed_sign_core(seed: String, pub_: Option<String>, msg: String) -> String {
        let expanded = ed_expand_secret(seed);
        let a = head(expanded);
        let prefix = tail(expanded);
        let pub__2 = (if pub_.is_none() { ed_base_encode5(a) } else { pub_ });
        let r_hash = sha512(concat(prefix, msg));
        let r_sc = ed_hash_to_scalar(r_hash);
        let r_enc = ed_base_encode5(r_sc);
        let k_hash = sha512(concat(r_enc, pub__2, msg));
        let k = ed_hash_to_scalar(k_hash);
        let sv = ed_scalar_muladd_ct(r_sc, k, a);
        concat(r_enc, sv)
    }

    /// Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points.
    pub fn ed25519_verify(pub_: String, msg: String, sig: String) -> bool {
        if ((!(pub_.len() == 32)) || (!(sig.len() == 64))) {
            None
        } else {
            let sv = (&sig[32..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if (!al_truthy(&(ed_scalar_lt_l_ct(sv)))) {
                None
            } else {
                let r_bytes = (&sig[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let r = ed_decode_valid5(r_bytes);
                let a = ed_decode_valid5(pub_);
                if (r.is_none() || a.is_none()) {
                    None
                } else {
                    let k = ed_hash_to_scalar(sha512(concat(r_bytes, pub_, msg)));
                    ed_verify_flat5(r, a, sv, k)
                }
            }
        }
    }

    /// Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
    pub fn ecdsa_p256_verify(public_key: String, msg: String, signature: String) -> bool {
        ecdsa_p256_verify_impl(public_key, msg, signature)
    }

    /// Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
    pub fn ecdsa_p256_public_key(private_key: String) -> Option<String> {
        ecdsa_p256_public_key_impl(private_key)
    }

    /// Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
    /// outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
    pub fn ecdsa_p256_sign(private_key: String, msg: String) -> Option<String> {
        ecdsa_p256_sign_impl(private_key, msg)
    }

    /// Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
    /// (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
    pub fn acr_tls_parse_ec_key(pem: String) -> Option<(Symbol, String)> {
        pem_parse_ec_key(pem)
    }

    /// Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
    pub fn rsa_pss_sha256_verify(modulus: String, exponent: i64, msg: String, signature: String) -> bool {
        rsa_pss_sha256_verify_impl(modulus, exponent, msg, signature)
    }

    /// Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
    pub fn rsa_pkcs1_sha256_verify(modulus: String, exponent: i64, msg: String, signature: String) -> bool {
        rsa_pkcs1_sha256_verify_impl(modulus, exponent, msg, signature)
    }

    /// Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
    // !caps: !fs-ro
    pub fn acr_tls_self_signed_cert() -> (String, String) {
        let seed = random32();
        let pub_ = ed25519_pubkey(seed);
        let version = der_wrap(160, der_wrap(2, bytes_byte(2)));
        let serial = der_wrap(2, bytes_byte(1));
        let sig_alg = der_seq(ed25519_oid());
        let cn_oid = concat(bytes_byte(85), bytes_byte(4), bytes_byte(3));
        let issuer = der_seq(der_wrap(49, der_seq(concat(der_wrap(6, cn_oid), der_wrap(12, "alien")))));
        let validity = der_seq(concat(der_wrap(23, "240101000000Z"), der_wrap(23, "340101000000Z")));
        let spki = der_seq(concat(der_seq(ed25519_oid()), der_bitstring(pub_)));
        let tbs = der_seq(concat(version, serial, sig_alg, issuer, validity, issuer, spki));
        let sig = ed25519_sign(seed, tbs);
        let cert = der_seq(concat(tbs, sig_alg, der_bitstring(sig)));
        cons(cert, seed)
    }

    /// Per-connection metadata: KeyUpdate owed, negotiated suite, ALPN, peer leaf DER, read-ahead buffer/offset,
    /// single-owner epoch/lane, and PSK resumption state (resumed flag, resumption_master_secret, latest ticket,
    /// scope, and anchored wall-clock second + monotonic nanosecond base).
    pub struct TLSConnMeta {
        pub update_owed: bool,
        pub cipher: i64,
        pub alpn: String,
        pub peer_cert: String,
        pub rbuf: String,
        pub roff: i64,
        pub epoch: i64,
        pub lane: i64,
        pub resumed: bool,
        pub res_secret: String,
        pub ticket: String,
        pub ticket_scope: String,
        pub ticket_epoch: i64,
        pub ticket_base_ns: i64,
        pub c_key_slot: i64,
        pub s_key_slot: i64,
        pub c_sec_slot: i64,
        pub s_sec_slot: i64,
    }

    pub fn make_tlsconnmeta(update_owed: bool, cipher: i64, alpn: String, peer_cert: String, rbuf: String, roff: i64, epoch: i64, lane: i64, resumed: bool, res_secret: String, ticket: String, ticket_scope: String, ticket_epoch: i64, ticket_base_ns: i64, c_key_slot: i64, s_key_slot: i64, c_sec_slot: i64, s_sec_slot: i64) -> TLSConnMeta {
        TLSConnMeta { update_owed, cipher, alpn, peer_cert, rbuf, roff, epoch, lane, resumed, res_secret, ticket, ticket_scope, ticket_epoch, ticket_base_ns, c_key_slot, s_key_slot, c_sec_slot, s_sec_slot }
    }

    /// Single-owner application traffic state: acquiring the socket epoch spends the previous state. It keeps
    /// both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
    /// interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
    /// The handshake reads through the same 4 KiB read-ahead buffer as acr-tls-read and carries any unread ciphertext
    /// into the connection metadata (rbuf, roff). lib/acr_grpc_tls.aln splits a connection only through the one-shot
    /// acr-tls-handoff and carries acr-tls-read-ahead into its reader.
    pub struct TLSConnection {
        pub fd: i64,
        pub client: bool,
        pub c_key: String,
        pub c_iv: String,
        pub s_key: String,
        pub s_iv: String,
        pub c_seq: Word64,
        pub s_seq: Word64,
        pub c_secret: String,
        pub s_secret: String,
        pub meta: TLSConnMeta,
    }

    pub fn make_tlsconnection(fd: i64, client: bool, c_key: String, c_iv: String, s_key: String, s_iv: String, c_seq: Word64, s_seq: Word64, c_secret: String, s_secret: String, meta: TLSConnMeta) -> TLSConnection {
        TLSConnection { fd, client, c_key, c_iv, s_key, s_iv, c_seq, s_seq, c_secret, s_secret, meta }
    }

    /// Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
    /// server preference order, client trust anchors (non-empty requests a client certificate), whether a
    /// client certificate is mandatory, optional single permitted suite, enabled key exchange groups
    /// (X25519MLKEM768 then X25519 by default), and optional session ticket key/lifetime.
    /// The private constructor pre-encodes the Certificate (the only stored chain representation)
    /// and ALPN messages. Callers cannot install or mutate individual cache entries.
    pub struct TLSServerCfg {
        pub cert_msg: String,
        pub key: String,
        pub key_kind: Symbol,
        pub alpn: Vec<String>,
        pub client_roots: Vec<X509certificate>,
        pub require_client: bool,
        pub cipher_pref: i64,
        pub groups: Vec<i64>,
        pub ticket_key: String,
        pub ticket_lifetime: i64,
        pub cert_request_msg: String,
        pub ee_cache: Vec<(String, String)>,
    }

    pub fn make_tlsservercfg(cert_msg: String, key: String, key_kind: Symbol, alpn: Vec<String>, client_roots: Vec<X509certificate>, require_client: bool, cipher_pref: i64, groups: Vec<i64>, ticket_key: String, ticket_lifetime: i64, cert_request_msg: String, ee_cache: Vec<(String, String)>) -> TLSServerCfg {
        TLSServerCfg { cert_msg, key, key_kind, alpn, client_roots, require_client, cipher_pref, groups, ticket_key, ticket_lifetime, cert_request_msg, ee_cache }
    }

    /// Seal one bounded TLSInnerPlaintext using a non-moving SecretSlot (zero GC-heap key copy).
    // local
    fn tls_seal_slot(cipher: i64, slot: i64, iv: String, seq: Word64, ct: i64, body: String) -> Option<String> {
        if ((!al_truthy(&(tls_seq_ok(seq)))) || (body.len() > 16384)) {
            None
        } else {
            let inner = concat(body, bytes_byte(ct));
            let aad = tls_header(23, al_wrap((inner.len() + 16)));
            concat(aad, tls_slot_seal(cipher, slot, tls_nonce(iv, seq), aad, inner))
        }
    }

    /// Authenticate and decode one encrypted record using a non-moving SecretSlot (zero GC-heap key copy).
    // local
    fn tls_decrypt_record_slot(rec: Tlsrecord, cipher: i64, slot: i64, iv: String, seq: Word64) -> Option<(i64, String)> {
        if ((!(al_at(rec, 0) == 23)) || (!al_truthy(&(tls_seq_ok(seq))))) {
            None
        } else {
            let inner = tls_slot_open(cipher, slot, tls_nonce(iv, seq), al_at(rec, 1), al_at(rec, 2));
            if (inner.is_none() || (inner.len() > 16624)) {
                None
            } else {
                tls_strip_inner(inner, al_wrap((inner.len() - 1)))
            }
        }
    }

    /// Seal one bounded TLSInnerPlaintext under (key, iv XOR seq), authenticating the exact outer header; nil once seq
    /// is exhausted or body exceeds 16 KiB. Sealing is pure: the owner of seq writes the record at most once.
    // local
    fn tls_seal(key: String, iv: String, seq: Word64, ct: i64, body: String) -> Option<String> {
        if ((!al_truthy(&(tls_seq_ok(seq)))) || (body.len() > 16384)) {
            None
        } else {
            let inner = concat(body, bytes_byte(ct));
            let aad = tls_header(23, al_wrap((inner.len() + 16)));
            concat(aad, tls_aead_encrypt(key, tls_nonce(iv, seq), aad, inner))
        }
    }

    /// Seal and write one handshake-epoch record.
    // local
    // !caps: !io
    fn tls_write_enc(fd: i64, key: String, iv: String, seq: Word64, ct: i64, body: String) -> Option<i64> {
        let rec = tls_seal(key, iv, seq, ct, body);
        if rec.is_none() {
            None
        } else {
            acr_tcp_write(fd, rec, 10000)
        }
    }

    /// Authenticate and decode one encrypted record, including its exact wire header.
    /// Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
    /// tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
    // local
    fn tls_decrypt_record(rec: Tlsrecord, key: String, iv: String, seq: Word64) -> Option<(i64, String)> {
        if ((!(al_at(rec, 0) == 23)) || (!al_truthy(&(tls_seq_ok(seq))))) {
            None
        } else {
            let inner = tls_aead_decrypt(key, tls_nonce(iv, seq), al_at(rec, 1), al_at(rec, 2));
            if (inner.is_none() || (inner.len() > 16624)) {
                None
            } else {
                tls_strip_inner(inner, al_wrap((inner.len() - 1)))
            }
        }
    }

    /// Reassembled handshake message with trailing handshake fragment, next sequence, and buffered socket read-ahead.
    pub type TLSBufHs = (String, String, Word64, String, i64);

    /// Read one handshake fragment through the 4 KiB read-ahead buffer under the current traffic keys (empty key means
    /// plaintext). When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
    // local
    // !caps: !io
    fn tls_read_hs_fragment(fd: i64, deadline: i64, key: String, iv: String, seq: Word64, allow_ccs: bool, rbuf: String, roff: i64) -> P {
        let result = {
            let rr = tls_buf_record(fd, rbuf, roff, deadline);
            if rr.is_none() {
                None
            } else {
                let rec = al_at(rr, 0);
                let nb = al_at(rr, 1);
                let no = al_at(rr, 2);
                if (al_truthy(&(allow_ccs)) && al_truthy(&(tls_dummy_ccs(rec)))) {
                    tls_read_hs_fragment(fd, deadline, key, iv, seq, None, nb, no)
                } else if (key == "") {
                    if (al_at(rec, 0) == 22) {
                        vec![seq, al_at(rec, 2), nb, no]
                    } else {
                        None
                    }
                } else {
                    let dec = tls_decrypt_record(rec, key, iv, seq);
                    if ((!dec.is_none()) && (head(dec) == 22)) {
                        vec![tls_seq_next(seq), tail(dec), nb, no]
                    } else {
                        None
                    }
                }
            }
        };
        debug_assert!(al_truthy(&(tuple(word64, str, str, i64))));
        result
    }

    /// Gather a known-length handshake body, copying all fragments only once at completion (no interleaved CCS).
    // local
    // !caps: !io
    fn tls_gather_hs(fd: i64, deadline: i64, key: String, iv: String, seq: Word64, want: i64, acc: Vec<String>, rbuf: String, roff: i64) -> Option<TLSBufHs> {
        let part = tls_read_hs_fragment(fd, deadline, key, iv, seq, None, rbuf, roff);
        if part.is_none() {
            None
        } else {
            let seq_2 = al_at(part, 0);
            let body = al_at(part, 1);
            let nb = al_at(part, 2);
            let no = al_at(part, 3);
            let n = body.len();
            if (n < want) {
                tls_gather_hs(fd, deadline, key, iv, seq_2, al_wrap((want - n)), cons(body, acc), nb, no)
            } else {
                vec![
                    bytes_concat(reverse(cons((&body[0..want] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))),
                    (&body[want..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    seq_2,
                    nb,
                    no
                ]
            }
        }
    }

    /// Reassemble one expected message across record boundaries before deadline (256 KiB cap; optional leading CCS).
    // local
    // !caps: !io
    fn tls_read_hs(fd: i64, deadline: i64, key: String, iv: String, seq: Word64, buf: String, expected_type: i64, allow_ccs: bool, rbuf: String, roff: i64) -> Option<TLSBufHs> {
        let n = buf.len();
        if ((n > 0) && (!(al_truthy(&(tls_hs_type_ok(al_at(buf, 0), expected_type)))))) {
            None
        } else if (n < 4) {
            let part = tls_read_hs_fragment(fd, deadline, key, iv, seq, (if al_truthy(&(allow_ccs)) { (n == 0) } else { None }), rbuf, roff);
            if part.is_none() {
                None
            } else {
                tls_read_hs(fd, deadline, key, iv, al_at(part, 0), concat(buf, al_at(part, 1)), expected_type, None, al_at(part, 2), al_at(part, 3))
            }
        } else {
            let end = al_wrap((4 + u24_be_at(buf, 1)));
            if (end > 262144) {
                None
            } else if (n >= end) {
                vec![
                    (&buf[0..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    (&buf[end..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    seq,
                    rbuf,
                    roff
                ]
            } else {
                tls_gather_hs(fd, deadline, key, iv, seq, al_wrap((end - n)), vec![buf], rbuf, roff)
            }
        }
    }

    /// Send a handshake message in one or more encrypted TLS records, returning the next sequence.
    // local
    // !caps: !io
    fn tls_write_hs(fd: i64, key: String, iv: String, seq: Word64, msg: String, off: i64) -> Option<Word64> {
        if (off == msg.len()) {
            seq
        } else {
            let end = tls_chunk_end(msg, off);
            if (tls_write_enc(fd, key, iv, seq, 22, (&msg[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))).is_none() {
                None
            } else {
                tls_write_hs(fd, key, iv, tls_seq_next(seq), msg, end)
            }
        }
    }

    /// Seal a handshake suffix into 16 KiB records, newest first, advancing the sequence once per record.
    /// Start before transcript end so nil means sealing failed, never an empty flight.
    // local
    fn tls_seal_hs_chunks(key: String, iv: String, seq: Word64, tr: String, off: i64, acc: Vec<String>) -> Vec<String> {
        let end = tls_chunk_end(tr, off);
        let rec = tls_seal(key, iv, seq, 22, (&tr[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if rec.is_none() {
            None
        } else if (end == tr.len()) {
            cons(rec, acc)
        } else {
            tls_seal_hs_chunks(key, iv, tls_seq_next(seq), tr, end, cons(rec, acc))
        }
    }

    /// RFC 8446 §5.1 allows consecutive handshake messages under the same key to share a record.
    /// Seal only the suffix after ServerHello, ending at Finished (the key change remains on a record boundary).
    /// Nil means an empty flight or failed sealing; callers must abort rather than writing a partial flight.
    // local
    fn tls_seal_server_flight(hk: HashMap<Symbol, String>, tr: String, start: i64) -> Option<String> {
        if (start >= tr.len()) {
            None
        } else {
            let rev = tls_seal_hs_chunks(hk.get(sym("s-key")), hk.get(sym("s-iv")), tls_seq_zero(), tr, start, None);
            if rev.is_none() {
                None
            } else if tail(rev).is_none() {
                head(rev)
            } else {
                bytes_concat(reverse(rev))
            }
        }
    }

    /// Send preframed handshake bytes within the remaining deadline (10 s if none is set).
    /// A short write must abort; resending an already transmitted prefix corrupts the stream.
    // local
    // !caps: !io
    fn tls_write_server_flight(fd: i64, deadline: i64, wire: String) -> bool {
        let left = tls_ms_left(deadline);
        (
            (!(left == 0)) &&
            (acr_tcp_write_opt(fd, wire, (if (left < 0) { 10000 } else { left })) == wire.len())
        )
    }

    /// Build a checked ServerHello or HelloRetryRequest record with the optional compatibility CCS.
    // local
    fn tls_frame_server_plain(hello: String, send_ccs: bool) -> Option<String> {
        let sh = tls_plain_record(22, hello);
        if sh.is_none() {
            None
        } else if al_truthy(&(send_ccs)) {
            concat(sh, tls_header(20, 1), bytes_byte(1))
        } else {
            sh
        }
    }

    /// Send a checked ServerHello or HelloRetryRequest with the optional compatibility CCS in one write.
    // local
    // !caps: !io
    fn tls_write_server_plain(fd: i64, deadline: i64, hello: String, send_ccs: bool) -> bool {
        let wire = tls_frame_server_plain(hello, send_ccs);
        (if (!wire.is_none()) { tls_write_server_flight(fd, deadline, wire) } else { None })
    }

    /// Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes.
    // local
    fn tls_shared_secret(priv_: String, peer: String) -> Option<String> {
        let shared = x25519_scalarmult(priv_, peer);
        if al_truthy(&(bytes_ct_eq(shared, zero_key()))) {
            None
        } else {
            shared
        }
    }

    /// Check coalescing across a record boundary: exclude the prefix and use consecutive nonces.
    // local
    fn tls_server_flight_self_check() -> bool {
        let key = zero_key();
        let iv = zero_bytes(12);
        let hk = HashMap::from([(sym("s-key"), key), (sym("s-iv"), iv)]);
        let first = zero_bytes(16384);
        let tr = concat("prefix", first, "end");
        let wire = tls_seal_server_flight(hk, tr, 6);
        let split = 16406;
        let seq = tls_seq_zero();
        (
            (tls_plain_record(22, "")).is_none() &&
            (
                (tls_plain_record(22, concat(first, "x"))).is_none() &&
                (
                    (tls_plain_record(22, first) == concat(tls_header(22, 16384), first)) &&
                    (
                        (tls_seal_server_flight(hk, tr, tr.len())).is_none() &&
                        (
                            (!wire.is_none()) &&
                            (
                                (wire.len() == al_wrap((split + 25))) &&
                                (
                                    (tls_decrypt_record(vec![
                                        23,
                                        (&wire[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                                        (&wire[5..split] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                                    ], key, iv, seq) == cons(22, first)) &&
                                    (tls_decrypt_record(vec![
                                        23,
                                        (&wire[split..al_wrap((split + 5))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                                        (&wire[al_wrap((split + 5))..wire.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                                    ], key, iv, tls_seq_next(seq)) == cons(22, "end"))
                                )
                            )
                        )
                    )
                )
            )
        )
    }

    /// Check profile invariants without sockets, random inputs, or unreproducible sequence counts.
    /// Also covers the HelloRetryRequest random, maximal padded records, the masked Ed25519 window,
    /// post-handshake reassembly, the HTTP reader and validators, CertificateEntry extensions, strict
    /// X.509 extension DER, identity matching and the certificate validity window.
    pub fn acr_tls_self_check() -> bool {
        let last = make_word64(4294967295, 4294967294);
        let spent = tls_seq_next(last);
        let carry = tls_seq_next(make_word64(0, 4294967295));
        let pad = concat(bytes_byte(0), "abc", bytes_byte(23), zero_bytes(5));
        let inner = tls_strip_inner(pad, al_wrap((pad.len() - 1)));
        let full = tls_strip_inner(concat(zero_bytes(16384), bytes_byte(23), zero_bytes(239)), 16623);
        let priv_ = concat("abcd", zero_bytes(28));
        if al_truthy(&(tls_record_header_ok(tls_header(22, 16384)))) {
            if (!(al_truthy(&(tls_record_header_ok(tls_header(22, 16385)))))) {
                if al_truthy(&(tls_record_header_ok(tls_header(23, 16640)))) {
                    if (!(al_truthy(&(tls_record_header_ok(tls_header(23, 16641)))))) {
                        if (!(al_truthy(&(tls_record_header_ok(tls_header(23, 16)))))) {
                            if al_truthy(&(tls_seq_ok(last))) {
                                if (!al_truthy(&(tls_seq_ok(spent)))) {
                                    if (word64_be(carry) == concat(bytes_u32_be(1), bytes_u32_be(0))) {
                                        if (!inner.is_none()) {
                                            if (head(inner) == 23) {
                                                if (tail(inner) == concat(bytes_byte(0), "abc")) {
                                                    if (tls_strip_inner(zero_bytes(16), 15)).is_none() {
                                                        if (tls_strip_inner(bytes_byte(20), 0)).is_none() {
                                                            if (!full.is_none()) {
                                                                if (head(full) == 23) {
                                                                    if (tail(full).len() == 16384) {
                                                                        if (tls_strip_inner(concat(zero_bytes(16385), bytes_byte(23)), 16385)).is_none() {
                                                                            if (tls_shared_secret(priv_, zero_key())).is_none() {
                                                                                if (tls_shared_secret(priv_, concat(bytes_byte(1), zero_bytes(31)))).is_none() {
                                                                                    if (tls_hrr_random() == sha256("HelloRetryRequest")) {
                                                                                        if al_truthy(&(ed_window_self_check())) {
                                                                                            if al_truthy(&(ed_decode_self_check())) {
                                                                                                if al_truthy(&(tls_post_hs_self_check())) {
                                                                                                    if al_truthy(&(https_self_check())) {
                                                                                                        if al_truthy(&(tls_cert_msg_self_check())) {
                                                                                                            if al_truthy(&(tls_aes_alpn_self_check())) {
                                                                                                                if al_truthy(&(x509_self_check())) {
                                                                                                                    if al_truthy(&(tls_kex_self_check())) {
                                                                                                                        if (sha256_empty() == sha256("")) {
                                                                                                                            if (tls_groups_sha256(vec![29]) == sha256("(29)")) {
                                                                                                                                if (tls_groups_sha256(vec![4588, 29]) == sha256("(4588 29)")) {
                                                                                                                                    if al_truthy(&(tls_limit_self_check())) {
                                                                                                                                        (if al_truthy(&(tls_server_flight_self_check())) { tls_pqc_self_check() } else { None })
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
            } else {
                None
            }
        } else {
            None
        }
    }

    /// NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules.
    // local
    fn tls_aes_alpn_self_check() -> bool {
        let k = zero_bytes(16);
        let iv = zero_bytes(12);
        let tc1 = aes128_gcm_encrypt(k, iv, "", "");
        let tc2 = aes128_gcm_encrypt(k, iv, "", zero_bytes(16));
        let bad = concat((&tc2[0..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte((al_at(tc2, 31) ^ 1)));
        let wire = tls_alpn_wire(vec!["h2", "http/1.1"], None);
        if (tc1 == be_words(1491270862, 4202573921, 914300247, 2766619994)) {
            if (tc2 == concat(be_words(59300558, 1622582162, 4079534777, 1907555960), be_words(2876131284, 753669053, 4114245554, 307740127))) {
                if (aes128_gcm_decrypt(k, iv, "", tc2) == zero_bytes(16)) {
                    if (aes128_gcm_decrypt(k, iv, "", bad)).is_none() {
                        if (aes128_gcm_decrypt(k, iv, "x", tc2)).is_none() {
                            if al_truthy(&(tls_alpn_csv_ok("", 0))) {
                                if al_truthy(&(tls_alpn_csv_ok("h2,http/1.1", 0))) {
                                    if (!(al_truthy(&(tls_alpn_csv_ok(",h2", 0))))) {
                                        if (!(al_truthy(&(tls_alpn_csv_ok("h2,", 0))))) {
                                            if (!(al_truthy(&(tls_alpn_csv_ok("a,,b", 0))))) {
                                                if (tls_alpn_csv("h2,http/1.1", 0, None) == vec!["h2", "http/1.1"]) {
                                                    if (tls_alpn_parse(concat(bytes_u16_be(wire.len()), wire)) == vec!["h2", "http/1.1"]) {
                                                        if (tls_alpn_parse(concat(bytes_u16_be(3), bytes_byte(0), "h2"))).is_none() {
                                                            if (tls_alpn_parse(concat(bytes_u16_be(3), bytes_byte(3), "h2"))).is_none() {
                                                                if tls_alpn_parse(bytes_u16_be(0)).is_none() {
                                                                    if (tls_alpn_select(vec!["h2", "http/1.1"], vec!["http/1.1", "h2"]) == "h2") {
                                                                        if (tls_alpn_select(vec!["h2"], vec!["http/1.1"]) == "") {
                                                                            tls_negotiation_self_check()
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
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519, ECDSA-P256-SHA256
    /// or hedged ML-DSA (32-byte seed, fresh rnd, empty context); nil when the signing key is unusable.
    // local
    fn tls_build_cv(key: String, kind: Symbol, th: String, client: bool, rnd: String) -> Option<String> {
        let ctx = tls_cv_context(th, client);
        let sig = (if al_eq(kind, sym("p256")) { ecdsa_p256_sign(key, ctx) } else { (if (tls_mldsa_level(kind) > 0) { tls_mldsa_sign(kind, key, ctx, rnd) } else { (if (key.len() == 32) { ed25519_sign(key, ctx) } else { (if (key.len() == 64) { ed_sign_core((&key[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&key[32..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */), ctx) } else { None }) }) }) });
        if sig.is_none() {
            None
        } else {
            let body = concat(bytes_u16_be(tls_key_scheme(kind)), bytes_u16_be(sig.len()), sig);
            concat(bytes_byte(15), bytes_u24_be(body.len()), body)
        }
    }

    /// Precomputed SHA-256 of "" (avoiding redundant empty-field hashes in tls-client-ticket-scope).
    // local
    fn sha256_empty() -> String {
        concat(be_words(3820012610, 2566659092, 2600203464, 2574235940), be_words(665731556, 1687917388, 2761267483, 2018687061))
    }

    /// Hash s with SHA-256, returning the precomputed digest directly when s is empty.
    // local
    fn sha256_opt(s: String) -> String {
        if (s.len() == 0) {
            sha256_empty()
        } else {
            sha256(s)
        }
    }

    /// Precomputed SHA-256 for common group lists, empty Certificate, and http/1.1 ALPN wire bytes.
    // local
    fn tls_groups_sha256(gs: Vec<i64>) -> String {
        if ((!gs.is_none()) && (head(gs) == 29) && tail(gs).is_none()) {
            concat(be_words(2820446952, 3338239987, 3334830544, 3058523977), be_words(3266737940, 30045977, 3633815009, 607328057))
        } else if ((!gs.is_none()) &&
            (head(gs) == 4588) &&
            (!tail(gs).is_none()) &&
            (head(tail(gs)) == 29) &&
            tail(tail(gs)).is_none()) {
            concat(be_words(446172575, 3322722340, 3649674263, 1771018011), be_words(3706215358, 4264442888, 3269774010, 330700410))
        } else {
            sha256(format_sexp(gs))
        }
    }

    /// Bind cached tickets to the endpoint, reference identity, groups, and credentials.
    // local
    fn tls_client_ticket_scope(host: String, port: i64, cfg: Tlsclientcfg) -> String {
        let sni = tlsclientcfg_sni(cfg);
        let h_host = sha256_opt(host);
        let alpn = tlsclientcfg_alpn(cfg);
        let h_alpn = (if alpn.is_none() { sha256_empty() } else { (if ((head(alpn) == "http/1.1") && tail(alpn).is_none()) { concat(be_words(495643369, 3992681254, 3858476197, 406955127), be_words(2039264337, 2467217574, 1943359659, 21589699)) } else { sha256(tls_alpn_wire(alpn, None)) }) });
        let h_cert = if tlsclientcfg_cert_chain(cfg).is_none() {
            concat(be_words(3760840687, 254815751, 1291246213, 710397459), be_words(2317027767, 4183239369, 393377298, 816458675))
        } else {
            sha256(tls_build_cert(tlsclientcfg_cert_chain(cfg)))
        };
        let h_insec = if al_truthy(&(tlsclientcfg_insecure(cfg))) {
            concat(be_words(1803989619, 4281662689, 2641068110, 4284104535), be_words(1202562282, 2720996681, 3223212765, 3079101259))
        } else {
            concat(be_words(1609362278, 4291325752, 3646060652, 1835625593), be_words(3269182009, 3712913844, 1730795322, 670783465))
        };
        sha256(concat("alien-tls13-client-scope-v1", h_host, sha256(port.to_string()), (if (sni == host) { h_host } else { sha256_opt(sni) }), sha256_opt(tlsclientcfg_pin(cfg)), sha256_opt(tlsclientcfg_ca_pem(cfg)), sha256_opt(tlsclientcfg_key(cfg)), h_alpn, h_cert, h_insec, tls_groups_sha256(tlsclientcfg_groups(cfg))))
    }

    /// Advance an anchored wall-clock second base by whole elapsed monotonic seconds without phase-rollover skew:
    /// floor(W0) + floor(t1 - t0) <= floor(W0 + (t1 - t0)) = floor(W1) always holds for monotonic wall clocks.
    // local
    fn tls_anchored_now_sec(base_sec: i64, base_ns: i64, now_ns: i64) -> i64 {
        if (base_sec <= 0) {
            0
        } else {
            let dt = al_wrap((now_ns - base_ns));
            al_wrap((base_sec + (if (dt < 0) { 0 } else { al_wrap(al_div(dt, 1000000000)) })))
        }
    }

    /// Install the wall-clock anchor once, leaving application reads in the !io capability.
    // local
    fn tls_client_install_ticket_context(c: TLSConnection, scope: String, base_sec: i64, base_ns: i64) -> TLSConnection {
        let m1 = tlsconnmeta_with_ticket_scope(tlsconnection_meta(c), scope);
        let m2 = tlsconnmeta_with_ticket_epoch(m1, base_sec);
        tlsconnection_with_meta(c, tlsconnmeta_with_ticket_base_ns(m2, base_ns))
    }

    /// One key share per configured group, reusing X25519 scalar priv inside X25519MLKEM768; nil if a share fails.
    // local
    fn tls_client_shares(groups: Vec<i64>, priv_: String, kseed: String, acc: Vec<(i64, String)>) -> Option<Vec<(i64, String)>> {
        if groups.is_none() {
            reverse(acc)
        } else {
            let share = if (head(groups) == tls_group_hybrid()) {
                tls_kem_client_share(kseed, priv_)
            } else {
                x25519_base(priv_)
            };
            if share.is_none() {
                None
            } else {
                tls_client_shares(tail(groups), priv_, kseed, cons(cons(head(groups), share), acc))
            }
        }
    }

    /// Client handshake shared secret for the group ServerHello selected, or nil (all-zero X25519 / bad ct).
    // local
    fn tls_client_shared(group: i64, priv_: String, kseed: String, share: String) -> Option<String> {
        if (group == tls_group_hybrid()) {
            tls_kem_client_decaps(kseed, priv_, share)
        } else {
            tls_shared_secret(priv_, share)
        }
    }

    /// Connect with optional RFC 8446 session ticket and configured key-exchange groups (X25519MLKEM768 / X25519).
    /// Fails closed before connecting unless tls-client-trust-ok holds.
    // local
    // !caps: (!io !fs-ro)
    fn tls_connect_psk_impl(host: String, port: i64, cfg: Tlsclientcfg, timeout_ms: i64, tkt: Option<Tlsclientticket>, scope: String, base_sec: i64, base_ns: i64, eseed: String) -> Option<TLSConnection> {
        if (!al_truthy(&(tls_client_trust_ok(cfg)))) {
            None
        } else {
            let deadline = tls_deadline(timeout_ms);
            let fd = acr_tcp_connect(host, port, timeout_ms);
            if fd.is_none() {
                None
            } else {
                let groups = tlsclientcfg_groups(cfg);
                let rnd = tls_rand_set(eseed, i64_member(tls_group_hybrid(), groups));
                let priv_ = al_at(rnd, 0);
                let kseed = al_at(rnd, 2);
                let shares = tls_client_shares(groups, priv_, kseed, None);
                let ch0 = if shares.is_none() {
                    ""
                } else {
                    tls_build_client_hello(
                        al_at(rnd, 1),
                        shares,
                        tlsclientcfg_sni(cfg),
                        tlsclientcfg_ciphers(cfg),
                        tlsclientcfg_alpn(cfg)
                    )
                };
                let now = tls_anchored_now_sec(base_sec, base_ns, sys_time_ns());
                let ch = if ((!shares.is_none()) &&
                        (!tkt.is_none()) &&
                        (now > 0) &&
                        al_truthy(&(tls_psk_client_fresh_p(tkt, now))) &&
                        al_truthy(&(i64_member(tlsclientticket_cipher(tkt), tlsclientcfg_ciphers(cfg))))) {
                    tls_psk_append_ch_ext(ch0, tkt, now, "")
                } else {
                    ch0
                };
                let use_tkt = (ch.len() > ch0.len());
                let wr = (if shares.is_none() { None } else { tls_write_record(fd, 22, ch) });
                let rec = if wr.is_none() {
                    None
                } else {
                    tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 2, None, "", 0)
                };
                if (rec.is_none() || (!(al_at(rec, 1) == ""))) {
                    tls_abort(fd)
                } else {
                    let sh = al_at(rec, 0);
                    let parsed = tls_parse_server_hello_psk(sh, tlsclientcfg_ciphers(cfg), groups, use_tkt);
                    let shared = if parsed.is_none() {
                        None
                    } else {
                        tls_client_shared(al_at(parsed, 1), priv_, kseed, al_at(parsed, 2))
                    };
                    if (parsed.is_none() || shared.is_none()) {
                        tls_abort(fd)
                    } else {
                        let cipher = al_at(parsed, 0);
                        let resumed = (if al_truthy(&(al_at(parsed, 3))) { (!tkt.is_none()) } else { None });
                        let tkt_cipher = (if tkt.is_none() { 0 } else { tlsclientticket_cipher(tkt) });
                        let tkt_psk = (if tkt.is_none() { "" } else { tlsclientticket_psk(tkt) });
                        let tkt_peer = (if tkt.is_none() { "" } else { tlsclientticket_peer_cert(tkt) });
                        let tkt_alpn = (if tkt.is_none() { "" } else { tlsclientticket_alpn(tkt) });
                        if (al_truthy(&(resumed)) && (!(cipher == tkt_cipher))) {
                            tls_abort(fd)
                        } else {
                            let tr = concat(ch, sh);
                            let psk = (if al_truthy(&(resumed)) { tkt_psk } else { "" });
                            let hk = tls_psk_derive_hs_secrets(psk, shared, tls_th(cipher, tr), cipher);
                            let peer0 = (if al_truthy(&(resumed)) { tkt_peer } else { "" });
                            let conn = tls_client_process_hs(fd, hk, tr, cfg, deadline, cipher, resumed, peer0, tkt_alpn, al_at(rec, 3), al_at(rec, 4));
                            if conn.is_none() {
                                None
                            } else {
                                tls_client_install_ticket_context(conn, scope, base_sec, base_ns)
                            }
                        }
                    }
                }
            }
        }
    }

    /// Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
    // local
    // !caps: (!io !fs-ro)
    fn tls_connect_impl(host: String, port: i64, cfg: Tlsclientcfg, timeout_ms: i64) -> Option<TLSConnection> {
        tls_connect_psk_impl(host, port, cfg, timeout_ms, None, "", 0, 0, "")
    }

    /// Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
    /// Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect_pinned(host: String, port: i64, expected_pub: String, timeout_ms: i64) -> Option<TLSConnection> {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            tls_connect_impl(host, port, tls_client_cfg(host, expected_pub, "", None), timeout_ms)
        }
    }

    /// Establish TLS 1.3 authenticated by the system CA bundle (acr-tls-load-system-ca paths) with RFC 6125 host
    /// identity checks against host (a DNS name or IP literal); fails closed when no system trust store is usable.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect(host: String, port: i64, timeout_ms: i64) -> Option<TLSConnection> {
        if (!al_truthy(&(https_wire_atom_p(host)))) {
            None
        } else {
            tls_connect_impl(host, port, tls_client_cfg(host, "", tls_system_ca_pem(), true), timeout_ms)
        }
    }

    /// Explicitly UNAUTHENTICATED TLS 1.3: verifies CertificateVerify + Finished against whatever key the server
    /// presents but trusts no CA or pin, so an active attacker can impersonate the server. For tests and lab use only.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect_insecure(host: String, port: i64, timeout_ms: i64) -> Option<TLSConnection> {
        tls_connect_impl(host, port, tlsclientcfg_with_insecure(tls_client_cfg(host, "", "", None), true), timeout_ms)
    }

    /// Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
    /// Always fails closed when the CA bundle is empty or contains no usable trust anchors.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect_ca(host: String, port: i64, sni: String, ca_pem_or_path: String) -> Option<TLSConnection> {
        if (!al_truthy(&(https_wire_atom_p(sni)))) {
            None
        } else {
            let pem = x509_load_ca_argument(ca_pem_or_path);
            tls_connect_impl(host, port, tls_client_cfg(sni, "", pem, true), 15000)
        }
    }

    /// Connect with an options map (all values strings): 'ca-pem (PEM or path; the server chain must then reach it
    /// and match the RFC 6125 identity sni, or host when sni is ""), 'pin (32-byte Ed25519 key), 'alpn
    /// ("h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20"), 'groups ("x25519mlkem768,x25519"
    /// default, sending both shares; "x25519" or "x25519mlkem768" alone), 'timeout-ms, the client identity options of tls-client-identity, and
    /// 'insecure-skip-verify ("true" explicitly accepts an unauthenticated server when no 'ca-pem or 'pin is set), and
    /// 'ephemeral-seed (32 bytes, single use: the key-share / hello-random / ML-KEM seed, see acr-tls-connect-vault).
    /// Without 'ca-pem, 'pin or that opt-in, and for any invalid option, it returns nil before connecting.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect_opts(host: String, port: i64, sni: String, opts: HashMap<Symbol, String>) -> Option<TLSConnection> {
        let ca_arg = al_map_get_or(opts, sym("ca-pem"), "");
        let pin = al_map_get_or(opts, sym("pin"), "");
        let alpn_s = al_map_get_or(opts, sym("alpn"), "");
        let suites = tls_client_suites(al_map_get_or(opts, sym("cipher-pref"), ""));
        let groups = tls_groups_opt(al_map_get_or(opts, sym("groups"), ""), tls_client_groups_default());
        let timeout = tls_opt_ms(opts, sym("timeout-ms"), 15000);
        let verify_opt = al_map_get_or(opts, sym("insecure-skip-verify"), "false");
        let insecure = (verify_opt == "true");
        let ident = tls_client_identity(opts);
        let id_name = (if (!(sni == "")) { sni } else { (if al_truthy(&(https_wire_atom_p(host))) { host } else { "" }) });
        if (suites.is_none() ||
            groups.is_none() ||
            ident.is_none() ||
            (timeout < 0) ||
            (!(al_truthy(&(tls_alpn_csv_ok(alpn_s, 0))))) ||
            (!((pin == "") || (pin.len() == 32))) ||
            (!(al_truthy(&(member((al_map_get_or(opts, sym("ephemeral-seed"), "")).len(), vec![0, 32]))))) ||
            (!(al_truthy(&(insecure)) || (verify_opt == "false"))) ||
            ((ca_arg == "") && (pin == "") && (!al_truthy(&(insecure)))) ||
            ((!(ca_arg == "")) && (!al_truthy(&(https_wire_atom_p(id_name)))))) {
            None
        } else {
            let pem = (if (ca_arg == "") { "" } else { x509_load_ca_argument(ca_arg) });
            let has_id = (!(al_eq(head(head(ident)), sym("none"))));
            let tkt_raw = al_map_get_or(opts, sym("session-ticket"), "");
            let cfg = make_tlsclientcfg(
                id_name,
                pin,
                pem,
                (!(ca_arg == "")),
                suites,
                tls_alpn_csv(alpn_s, 0, None),
                (if al_truthy(&(has_id)) { tail(ident) } else { None }),
                (if al_truthy(&(has_id)) { tail(head(ident)) } else { "" }),
                (if al_truthy(&(has_id)) { head(head(ident)) } else { sym("none") }),
                groups,
                insecure
            );
            let scope = tls_client_ticket_scope(host, port, cfg);
            let now = x509_now_seconds();
            let base_ns = sys_time_ns();
            let base_sec = (if (now > 0) { now } else { 0 });
            let tkt = if ((base_sec > 0) &&
                    (tkt_raw.len() > 32) &&
                    al_truthy(&(bytes_ct_eq(
                        (&tkt_raw[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        scope
                    )))) {
                tls_psk_decode_client_ticket(
                    (&tkt_raw[32..tkt_raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    base_sec
                )
            } else {
                None
            };
            tls_connect_psk_impl(host, port, cfg, timeout, tkt, scope, base_sec, base_ns, al_map_get_or(opts, sym("ephemeral-seed"), ""))
        }
    }

    /// Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
    pub fn acr_tls_cert_pubkey(cert_der: String) -> Option<String> {
        x509_cert_pubkey(cert_der)
    }

    /// Verify one certificate signature with the issuer public key.
    // local
    fn x509_verify_signature(cert: X509certificate, issuer: X509certificate) -> bool {
        let key = x509certificate_public_key(issuer);
        let kind = x509certificate_sig_alg(cert);
        let msg = x509certificate_tbs(cert);
        let sig = x509certificate_signature(cert);
        if (al_eq(kind, sym("ed25519")) && al_eq(x509publickey_kind(key), sym("ed25519"))) {
            ed25519_verify(x509publickey_key(key), msg, sig)
        } else if (al_eq(kind, sym("ecdsa-sha256")) && al_eq(x509publickey_kind(key), sym("p256"))) {
            ecdsa_p256_verify(x509publickey_key(key), msg, sig)
        } else if (al_eq(kind, sym("rsa-sha256")) && al_eq(x509publickey_kind(key), sym("rsa"))) {
            rsa_pkcs1_sha256_verify(x509publickey_key(key), x509publickey_exponent(key), msg, sig)
        } else if (al_eq(kind, sym("rsa-pss-sha256")) && al_eq(x509publickey_kind(key), sym("rsa"))) {
            rsa_pss_sha256_verify(x509publickey_key(key), x509publickey_exponent(key), msg, sig)
        } else if ((tls_mldsa_level(kind) > 0) && al_eq(x509publickey_kind(key), kind)) {
            tls_mldsa_verify(kind, x509publickey_key(key), msg, sig)
        } else {
            None
        }
    }

    /// Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
    /// enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
    // local
    fn x509_try_roots(cert: X509certificate, roots: Vec<X509certificate>, now: i64, ca_below: i64, client_auth: bool, budget: i64) -> X509pathres {
        if roots.is_none() {
            make_x509pathres(None, budget)
        } else if (budget <= 0) {
            make_x509pathres(None, 0)
        } else if ((!(al_truthy(&(x509_eku_permits(head(roots), client_auth))))) ||
            (!(al_truthy(&(x509_issuer_eligible(cert, head(roots), now, ca_below)))))) {
            x509_try_roots(cert, tail(roots), now, ca_below, client_auth, budget)
        } else if al_truthy(&(x509_verify_signature(cert, head(roots)))) {
            make_x509pathres(true, al_wrap((budget - 1)))
        } else {
            x509_try_roots(cert, tail(roots), now, ca_below, client_auth, al_wrap((budget - 1)))
        }
    }

    /// Try every matching intermediate candidate in cands and continue path building toward roots; each
    /// intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
    /// from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
    /// is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
    /// rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
    /// or renewed intermediate sharing a subject and key with a rejected one is still tried.
    // local
    fn x509_try_intermediates(cert: X509certificate, cands: Vec<X509certificate>, all_inter: Vec<X509certificate>, roots: Vec<X509certificate>, now: i64, ca_below: i64, depth: i64, client_auth: bool, budget: i64) -> X509pathres {
        if cands.is_none() {
            make_x509pathres(None, budget)
        } else if (budget <= 0) {
            make_x509pathres(None, 0)
        } else {
            let cand = head(cands);
            if ((!(al_truthy(&(x509_eku_permits(cand, client_auth))))) ||
                (!(al_truthy(&(x509_issuer_eligible(cert, cand, now, ca_below)))))) {
                x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, budget)
            } else if (!(al_truthy(&(x509_verify_signature(cert, cand))))) {
                x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, al_wrap((budget - 1)))
            } else {
                let deeper = x509_validate_path_loop(cand, x509_without(all_inter, cand, None), roots, now, al_wrap((ca_below + 1)), al_wrap((depth + 1)), client_auth, al_wrap((budget - 1)));
                if al_truthy(&(x509pathres_ok(deeper))) {
                    deeper
                } else {
                    x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, x509pathres_budget(deeper))
                }
            }
        }
    }

    /// Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
    /// constraints, bounded by the depth limit and the shared signature-verification budget.
    // local
    fn x509_validate_path_loop(cert: X509certificate, intermediates: Vec<X509certificate>, roots: Vec<X509certificate>, now: i64, ca_below: i64, depth: i64, client_auth: bool, budget: i64) -> X509pathres {
        if ((depth > 16) || (budget <= 0)) {
            make_x509pathres(None, (if (budget <= 0) { 0 } else { budget }))
        } else {
            let r = x509_try_roots(cert, roots, now, ca_below, client_auth, budget);
            if al_truthy(&(x509pathres_ok(r))) {
                r
            } else {
                x509_try_intermediates(cert, intermediates, intermediates, roots, now, ca_below, depth, client_auth, x509pathres_budget(r))
            }
        }
    }

    /// Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
    /// spending at most x509-max-sig-checks signature verifications on the whole search.
    // local
    fn x509_validate_chain(chain: Vec<X509certificate>, roots: Vec<X509certificate>, hostname: String, now: i64) -> bool {
        if (!chain.is_none()) {
            if (!roots.is_none()) {
                if (now >= 0) {
                    if (chain.len() <= tls_max_peer_chain()) {
                        {
                            let leaf = head(chain);
                            if al_truthy(&(x509_time_valid(leaf, now))) {
                                if al_truthy(&(x509_leaf_usage_ok(leaf, None))) {
                                    if al_truthy(&(x509certificate_san_present(leaf))) {
                                        if al_truthy(&(x509_endpoint_match(
                                                hostname,
                                                x509certificate_san_dns_names(leaf),
                                                x509certificate_san_ip_names(leaf),
                                                "",
                                                true
                                            ))) {
                                            x509pathres_ok(x509_validate_path_loop(leaf, tail(chain), roots, now, 0, 0, None, x509_max_sig_checks()))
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

    /// Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
    /// and a path to one client trust anchor whose intermediates also permit clientAuth.
    // local
    fn x509_validate_client_chain(chain: Vec<X509certificate>, roots: Vec<X509certificate>, now: i64) -> bool {
        if (!chain.is_none()) {
            if (!roots.is_none()) {
                if (now >= 0) {
                    if (chain.len() <= tls_max_peer_chain()) {
                        {
                            let leaf = head(chain);
                            if al_truthy(&(x509_time_valid(leaf, now))) {
                                if al_truthy(&(x509_leaf_usage_ok(leaf, true))) {
                                    x509pathres_ok(x509_validate_path_loop(leaf, tail(chain), roots, now, 0, 0, true, x509_max_sig_checks()))
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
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

    /// Parse and verify a supported TLS 1.3 CertificateVerify signature over the cipher's transcript hash, using
    /// the client context when client is true (mTLS) and the server context otherwise. An ML-DSA scheme must match
    /// the certificate's parameter set exactly.
    // local
    fn tls_verify_cv(msg: String, cert_pub: X509publickey, transcript: String, client: bool, cipher: i64) -> bool {
        if (msg.len() < 8) {
            None
        } else {
            let scheme = u16_be_at(msg, 4);
            let sig_len = u16_be_at(msg, 6);
            if (!(msg.len() == al_wrap((8 + sig_len)))) {
                None
            } else {
                let sig = (&msg[8..al_wrap((8 + sig_len))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let ctx = tls_cv_context(tls_th(cipher, transcript), client);
                let mk = tls_mldsa_scheme_kind(scheme);
                if (!(al_eq(mk, sym("none")))) {
                    if al_eq(x509publickey_kind(cert_pub), mk) {
                        tls_mldsa_verify(mk, x509publickey_key(cert_pub), ctx, sig)
                    } else {
                        None
                    }
                } else if ((scheme == 2055) && al_eq(x509publickey_kind(cert_pub), sym("ed25519")) && (sig_len == 64)) {
                    ed25519_verify(x509publickey_key(cert_pub), ctx, sig)
                } else if ((scheme == 1027) && al_eq(x509publickey_kind(cert_pub), sym("p256"))) {
                    ecdsa_p256_verify(x509publickey_key(cert_pub), ctx, sig)
                } else if ((scheme == 2052) && al_eq(x509publickey_kind(cert_pub), sym("rsa"))) {
                    rsa_pss_sha256_verify(x509publickey_key(cert_pub), x509publickey_exponent(cert_pub), ctx, sig)
                } else {
                    None
                }
            }
        }
    }

    /// Read EncryptedExtensions, an optional CertificateRequest, Certificate, CertificateVerify and Finished
    /// in exactly that order (1311 admits CertificateRequest or Certificate right after EncryptedExtensions).
    /// Each complete message is hashed once, regardless of where records split or coalesce it.
    /// Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
    /// alpn is the accepted ALPN protocol, creq the requested signature_algorithms ("" without a request)
    /// and peer the server leaf DER.
    // local
    // !caps: (!io !fs-ro)
    fn tls_client_flight(fd: i64, hk: HashMap<Symbol, String>, tr: String, cfg: Tlsclientcfg, deadline: i64, expected: i64, seq: Word64, buf: String, pub_: X509publickey, cipher: i64, alpn: String, creq: String, peer: String, resumed: bool, rbuf: String, roff: i64) -> Option<TLSConnection> {
        let allow_ccs = ((expected == 8) && ((word64_hi(seq) == 0) && ((word64_lo(seq) == 0) && (buf == ""))));
        let part = tls_read_hs(fd, deadline, hk.get(sym("s-key")), hk.get(sym("s-iv")), seq, buf, expected, allow_ccs, rbuf, roff);
        if part.is_none() {
            tls_abort(fd)
        } else {
            let msg = al_at(part, 0);
            let rest = al_at(part, 1);
            let next = al_at(part, 2);
            let nb = al_at(part, 3);
            let no = al_at(part, 4);
            if (expected == 8) {
                let ext = tls_ext_at(msg, 4);
                let sel = (if ext.is_none() { None } else { tls_ee_alpn(ext, tlsclientcfg_alpn(cfg)) });
                if (sel.is_none() || (al_truthy(&(resumed)) && (!(sel == alpn)))) {
                    tls_abort(fd)
                } else {
                    tls_client_flight(fd, hk, concat(tr, msg), cfg, deadline, (if al_truthy(&(resumed)) { 20 } else { 1311 }), next, rest, pub_, cipher, sel, creq, peer, resumed, nb, no)
                }
            } else if (al_at(msg, 0) == 13) {
                let algs = tls_parse_cert_request(msg);
                if algs.is_none() {
                    tls_abort(fd)
                } else {
                    tls_client_flight(fd, hk, concat(tr, msg), cfg, deadline, 11, next, rest, pub_, cipher, alpn, algs, peer, resumed, nb, no)
                }
            } else if (al_at(msg, 0) == 11) {
                let require_ca = tlsclientcfg_require_ca(cfg);
                let pin = tlsclientcfg_pin(cfg);
                let ders0 = tls_extract_cert_chain(msg);
                let ders = (if (ders0.is_none() || (ders0.len() > tls_max_peer_chain())) { None } else { ders0 });
                let ed_key = (if ders.is_none() { None } else { tls_extract_cert_ed25519_pub(head(ders)) });
                let fast_key = (if ed_key.is_none() { None } else { make_x509publickey(sym("ed25519"), ed_key, 0) });
                let chain = if (al_truthy(&(require_ca)) || fast_key.is_none()) {
                    (if ders.is_none() { None } else { x509_parse_list(ders, None) })
                } else {
                    None
                };
                let leaf = (if chain.is_none() { None } else { head(chain) });
                let key = if fast_key.is_none() {
                    (if leaf.is_none() { None } else { x509certificate_public_key(leaf) })
                } else {
                    fast_key
                };
                let roots = if (!al_truthy(&(require_ca))) {
                    None
                } else {
                    x509_parse_roots(acr_tls_parse_pem(tlsclientcfg_ca_pem(cfg)), None)
                };
                let trusted = if (!al_truthy(&(require_ca))) {
                    true
                } else {
                    if (!roots.is_none()) {
                        x509_validate_chain(chain, roots, tlsclientcfg_sni(cfg), x509_now_seconds())
                    } else {
                        None
                    }
                };
                let pinned = if (pin == "") {
                    true
                } else {
                    if (!key.is_none()) {
                        if al_eq(x509publickey_kind(key), sym("ed25519")) {
                            bytes_ct_eq(x509publickey_key(key), pin)
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                };
                if (key.is_none() || (!al_truthy(&(trusted))) || (!al_truthy(&(pinned)))) {
                    tls_abort(fd)
                } else {
                    tls_client_flight(fd, hk, concat(tr, msg), cfg, deadline, 15, next, rest, key, cipher, alpn, creq, head(ders), resumed, nb, no)
                }
            } else if (expected == 15) {
                if al_truthy(&(tls_verify_cv(msg, pub_, tr, None, cipher))) {
                    tls_client_flight(fd, hk, concat(tr, msg), cfg, deadline, 20, next, rest, pub_, cipher, alpn, creq, peer, resumed, nb, no)
                } else {
                    tls_abort(fd)
                }
            } else if (expected == 20) {
                if ((rest == "") && al_truthy(&(tls_finished_ok(msg, hk.get(sym("s-hs")), tls_th(cipher, tr))))) {
                    tls_client_send_finished(fd, hk, cfg, concat(tr, msg), cipher, alpn, creq, peer, resumed, nb, no)
                } else {
                    tls_abort(fd)
                }
            } else {
                tls_abort(fd)
            }
        }
    }

    /// Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
    // local
    // !caps: (!io !fs-ro)
    fn tls_client_process_hs(fd: i64, hk: HashMap<Symbol, String>, tr: String, cfg: Tlsclientcfg, deadline: i64, cipher: i64, resumed: bool, peer: String, ticket_alpn: String, rbuf: String, roff: i64) -> Option<TLSConnection> {
        tls_client_flight(fd, hk, tr, cfg, deadline, 8, tls_seq_zero(), "", make_x509publickey(sym("none"), "", 0), cipher, ticket_alpn, "", peer, resumed, rbuf, roff)
    }

    /// Install application traffic keys and secrets in non-moving SecretSlots only after expected Finished is verified.
    /// Live traffic keys (c-key, s-key) are cleared to "" on TLSConnection so zero GC copies of active AEAD keys persist.
    // local
    fn tls_app_connection(fd: i64, ak: HashMap<Symbol, String>, client: bool, cipher: i64, alpn: String, peer: String, resumed: bool, res_secret: String, rbuf: String, roff: i64) -> TLSConnection {
        let cks = tls_slot_from_key(ak.get(sym("c-key")));
        let sks = tls_slot_from_key(ak.get(sym("s-key")));
        let css = secret_slot_from_bytes(ak.get(sym("c-ap")));
        let sss = secret_slot_from_bytes(ak.get(sym("s-ap")));
        make_tlsconnection(
            fd,
            client,
            "",
            ak.get(sym("c-iv")),
            "",
            ak.get(sym("s-iv")),
            tls_seq_zero(),
            tls_seq_zero(),
            ak.get(sym("c-ap")),
            ak.get(sym("s-ap")),
            make_tlsconnmeta(
                None,
                cipher,
                alpn,
                peer,
                rbuf,
                roff,
                0,
                0,
                resumed,
                res_secret,
                "",
                "",
                0,
                0,
                cks,
                sks,
                css,
                sss
            )
        )
    }

    /// Send the client's second flight, then install application keys derived from the transcript through
    /// server Finished (tr) and resumption_master_secret through client Finished.
    // local
    // !caps: (!io !fs-ro)
    fn tls_client_send_finished(fd: i64, hk: HashMap<Symbol, String>, cfg: Tlsclientcfg, tr: String, cipher: i64, alpn: String, creq: String, peer: String, resumed: bool, rbuf: String, roff: i64) -> Option<TLSConnection> {
        let kind = tlsclientcfg_key_kind(cfg);
        let asked = (!(creq == ""));
        let use_cert = if al_truthy(&(asked)) {
            if (!tlsclientcfg_cert_chain(cfg).is_none()) {
                tls_id_offered(creq, 2, tls_key_scheme(kind))
            } else {
                None
            }
        } else {
            None
        };
        let cert_msg = (if (!al_truthy(&(asked))) { "" } else { (if al_truthy(&(use_cert)) { tls_build_cert(tlsclientcfg_cert_chain(cfg)) } else { tls_build_cert(None) }) });
        let tr2 = (if al_truthy(&(asked)) { concat(tr, cert_msg) } else { tr });
        let tr_hash = tls_th(cipher, tr);
        let cv = if al_truthy(&(use_cert)) {
            tls_build_cv(tlsclientcfg_key(cfg), kind, tls_th(cipher, tr2), true, sys_random_bytes(32))
        } else {
            ""
        };
        if cv.is_none() {
            tls_abort(fd)
        } else {
            let ck = hk.get(sym("c-key"));
            let civ = hk.get(sym("c-iv"));
            let fin_tr = (if al_truthy(&(use_cert)) { concat(tr2, cv) } else { tr2 });
            let fin_hash = (if al_truthy(&(asked)) { tls_th(cipher, fin_tr) } else { tr_hash });
            let fin = tls_build_finished(hk.get(sym("c-hs")), fin_hash);
            let s1 = tls_write_hs(fd, ck, civ, tls_seq_zero(), cert_msg, 0);
            let s2 = (if s1.is_none() { None } else { tls_write_hs(fd, ck, civ, s1, cv, 0) });
            let s3 = (if s2.is_none() { None } else { tls_write_hs(fd, ck, civ, s2, fin, 0) });
            if s3.is_none() {
                tls_abort(fd)
            } else {
                let hs = hk.get(sym("hs-secret"));
                let ak = tls13_derive_app_secrets(hs, tr_hash, cipher);
                let rms = tls_psk_resumption_master(hs, tls_th(cipher, concat(fin_tr, fin)));
                tls_app_connection(fd, ak, true, cipher, alpn, peer, resumed, rms, rbuf, roff)
            }
        }
    }

    /// Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order.
    // local
    fn tls_server_cfg(cert_der: String, seed: String) -> TLSServerCfg {
        make_tlsservercfg(
            tls_build_cert(vec![cert_der]),
            seed,
            sym("ed25519"),
            None,
            None,
            None,
            0,
            tls_server_groups_default(),
            "",
            0,
            "",
            tls_ee_cache(None)
        )
    }

    /// Server key exchange preference: X25519MLKEM768 whenever the client offers it, else X25519.
    // local
    fn tls_server_groups_default() -> Vec<i64> {
        vec![tls_group_hybrid(), tls_group_x25519()]
    }

    /// Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
    /// timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept(lfd: i64, cert_der: String, priv_seed: String, timeout_ms: i64) -> Option<TLSConnection> {
        let fd = acr_tcp_accept(lfd, timeout_ms);
        if fd.is_none() {
            None
        } else {
            tls_server_hs(fd, tls_server_cfg(cert_der, priv_seed), tls_deadline(timeout_ms))
        }
    }

    /// Accept with an options map (all values strings): 'key-kind ("ed25519" default, "p256" with a 32-byte
    /// scalar, or "mldsa44"/"mldsa65"/"mldsa87" with a 32-byte ML-DSA seed, as acr-tls-parse-ec-key returns them),
    /// 'alpn (server preference, "h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20" to permit
    /// only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
    /// CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
    /// clients without a certificate; needs 'client-ca-pem) and 'groups (enabled key exchange groups in preference
    /// order, default "x25519mlkem768,x25519"). Invalid options return nil without accepting.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept_opts(lfd: i64, cert_der: String, key: String, opts: HashMap<Symbol, String>) -> Option<TLSConnection> {
        let cfg = acr_tls_server_cfg_opts(cert_der, key, opts);
        let timeout = tls_opt_ms(opts, sym("timeout-ms"), 10000);
        if (cfg.is_none() || (timeout < 0)) {
            None
        } else {
            let fd = acr_tcp_accept(lfd, timeout);
            if fd.is_none() {
                None
            } else {
                tls_server_hs(fd, cfg, tls_deadline(timeout))
            }
        }
    }

    /// Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
    /// client CA roots, required client certificate, optional session ticket key/lifetime, and 'timeout-ms)
    /// for reuse across many acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_server_cfg_opts(cert_der: String, key: String, opts: HashMap<Symbol, String>) -> Option<TLSServerCfg> {
        let kind = tls_key_kind_opt(al_map_get_or(opts, sym("key-kind"), "ed25519"));
        let alpn_s = al_map_get_or(opts, sym("alpn"), "");
        let ca_arg = al_map_get_or(opts, sym("client-ca-pem"), "");
        let roots = if (ca_arg == "") {
            None
        } else {
            x509_parse_roots(acr_tls_parse_pem(x509_load_ca_argument(ca_arg)), None)
        };
        let required = tls_opt_flag(opts, sym("require-client-cert"));
        let pref = tls_server_suite(al_map_get_or(opts, sym("cipher-pref"), ""));
        let groups = tls_groups_opt(al_map_get_or(opts, sym("groups"), ""), tls_server_groups_default());
        let timeout = tls_opt_ms(opts, sym("timeout-ms"), 10000);
        let tk_raw = al_map_get_or(opts, sym("ticket-key"), "");
        let tk_on = (if (!(tk_raw == "")) { true } else { tls_opt_flag(opts, sym("session-tickets")) });
        let tlife = tls_opt_ms(opts, sym("ticket-lifetime"), 3600);
        if (al_eq(kind, sym("none")) ||
            (!(key.len() == 32)) ||
            (al_eq(kind, sym("p256")) && (!al_truthy(&(p256_scalar_ok(key))))) ||
            (cert_der == "") ||
            (!(al_truthy(&(tls_alpn_csv_ok(alpn_s, 0))))) ||
            (pref < 0) ||
            (timeout < 0) ||
            groups.is_none() ||
            ((!(ca_arg == "")) && roots.is_none()) ||
            (al_truthy(&(required)) && roots.is_none()) ||
            (al_truthy(&(tk_on)) && ((tlife <= 0) || (tlife > 604800)))) {
            None
        } else {
            let tkey = (if ((!al_truthy(&(tk_on))) || (!roots.is_none())) { "" } else { (if (!(tk_raw == "")) { hmac_sha256(
                tls_psk_ticket_key_32(tk_raw),
                concat("alien-tls13-server-scope-v2", bytes_u32_be(tlife), cert_der)
            ) } else { sys_random_bytes(32) }) });
            let alpn_list = tls_alpn_csv(alpn_s, 0, None);
            make_tlsservercfg(
                tls_build_cert(vec![cert_der]),
                (if al_eq(kind, sym("ed25519")) { concat(key, ed25519_pubkey(key)) } else { key }),
                kind,
                alpn_list,
                roots,
                required,
                pref,
                groups,
                tkey,
                tlife,
                (if roots.is_none() { "" } else { tls_build_cert_request() }),
                tls_ee_cache(alpn_list)
            )
        }
    }

    /// A server key is a 32-byte Ed25519 seed or P-256 scalar, or an Ed25519 seed followed by its public key as
    /// acr-tls-server-cfg-opts stores it, so each handshake signs with one scalar multiplication.
    // local
    fn tls_server_key_ok(cfg: TLSServerCfg) -> bool {
        let n = tlsservercfg_key(cfg).len();
        ((n == 32) || ((n == 64) && al_eq(tlsservercfg_key_kind(cfg), sym("ed25519"))))
    }

    /// Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
    /// accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
    /// A nonnegative timeout-ms is shared by handshake reads and the ServerHello and encrypted flight writes.
    /// With no handshake deadline (negative timeout-ms), each of those writes uses a 10 s timeout.
    /// On failure the socket is closed and nil returned.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept_fd_opts(fd: i64, cfg: TLSServerCfg, timeout_ms: i64) -> Option<TLSConnection> {
        tls_server_hs(fd, cfg, tls_deadline(timeout_ms))
    }

    /// Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
    /// configured one if offered), provided it offers this key's signature scheme and, when both sides list
    /// ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
    // local
    fn tls_server_pick(hello: Tlshello, cfg: TLSServerCfg) -> i64 {
        let suites = al_at(hello, 2);
        let pref = tlsservercfg_cipher_pref(cfg);
        let cipher = (if (pref == 0) { head(suites) } else { (if al_truthy(&(i64_member(pref, suites))) { pref } else { 0 }) });
        let salpn = tlsservercfg_alpn(cfg);
        let calpn = al_at(hello, 3);
        if ((cipher == 0) ||
            (!(al_truthy(&(tls_id_offered(al_at(hello, 4), 2, tls_key_scheme(tlsservercfg_key_kind(cfg)))))))) {
            0
        } else if ((!salpn.is_none()) && (!calpn.is_none()) && (tls_alpn_select(salpn, calpn) == "")) {
            0
        } else {
            cipher
        }
    }

    /// Run the TLS 1.3 server handshake on an already-accepted socket the caller owns until it returns,
    /// so the accept loop never blocks on a slow client. timeout-ms bounds the whole handshake; on failure
    /// the socket is closed and nil returned.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept_fd(fd: i64, cert_der: String, priv_seed: String, timeout_ms: i64) -> Option<TLSConnection> {
        tls_server_hs(fd, tls_server_cfg(cert_der, priv_seed), tls_deadline(timeout_ms))
    }

    /// Reassemble and validate ClientHello before deriving keys or writing the server flight. Picks the first
    /// enabled group with a client share (or sends one HelloRetryRequest) and enforces RFC 8446 §4.2.11 PSK rules.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_hs(fd: i64, cfg: TLSServerCfg, deadline: i64) -> Option<TLSConnection> {
        let rec = tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 1, None, "", 0);
        if (rec.is_none() ||
            (!(al_at(rec, 1) == "")) ||
            (tlsservercfg_cert_msg(cfg).len() > 262144) ||
            (!al_truthy(&(tls_server_key_ok(cfg))))) {
            tls_abort(fd)
        } else {
            let ch = al_at(rec, 0);
            let nb = al_at(rec, 3);
            let no = al_at(rec, 4);
            let hello = tls_parse_client_hello(ch);
            if hello.is_none() {
                tls_abort(fd)
            } else {
                let cipher = tls_server_pick(hello, cfg);
                let kx = tls_group_with_share(hello, tlsservercfg_groups(cfg));
                let retry = (if kx.is_none() { tls_group_supported(hello, tlsservercfg_groups(cfg)) } else { None });
                let rgroup = (if retry.is_none() { 0 } else { head(retry) });
                if ((cipher == 0) || (kx.is_none() && (rgroup == 0))) {
                    tls_abort(fd)
                } else if kx.is_none() {
                    tls_server_retry(fd, cfg, deadline, ch, hello, cipher, rgroup, nb, no)
                } else {
                    tls_server_hello(fd, cfg, deadline, "", ch, hello, cipher, None, kx, nb, no)
                }
            }
        }
    }

    /// Send HelloRetryRequest for group (plus compatibility CCS), then require second ClientHello to carry its share.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_retry(fd: i64, cfg: TLSServerCfg, deadline: i64, ch1: String, hello1: Tlshello, cipher: i64, group: i64, rbuf: String, roff: i64) -> Option<TLSConnection> {
        let sid = al_at(hello1, 1);
        let hrr = tls_build_hrr(sid, cipher, group);
        let sent = tls_write_server_plain(fd, deadline, hrr, (!(sid == "")));
        let rec = if al_truthy(&(sent)) {
            tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 1, true, rbuf, roff)
        } else {
            None
        };
        if (rec.is_none() || (!(al_at(rec, 1) == ""))) {
            tls_abort(fd)
        } else {
            let ch2 = al_at(rec, 0);
            let hello = tls_parse_client_hello(ch2);
            if hello.is_none() {
                tls_abort(fd)
            } else if ((tls_hello_share(hello, group) == "") ||
                (!(al_at(hello, 1) == sid)) ||
                (tls_server_pick(hello, cfg) == 0) ||
                (!(al_truthy(&(i64_member(cipher, al_at(hello, 2))))))) {
                tls_abort(fd)
            } else {
                tls_server_hello(fd, cfg, deadline, concat(bytes_byte(254), bytes_u24_be(tls_cipher_hash_len(cipher)), tls_th(cipher, ch1), hrr), ch2, hello, cipher, true, cons(group, tls_hello_share(hello, group)), al_at(rec, 3), al_at(rec, 4))
            }
        }
    }

    /// Server (share . shared-secret) for (group . client-share): X25519 or X25519MLKEM768; nil on invalid share.
    // local
    fn tls_server_kex(kx: (i64, String), priv_: String, kem_rnd: String) -> Option<(String, String)> {
        if (kx.0 == tls_group_hybrid()) {
            tls_kem_server_encaps(
                kx.1,
                (&kem_rnd[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                priv_
            )
        } else {
            let shared = tls_shared_secret(priv_, kx.1);
            if shared.is_none() {
                None
            } else {
                cons(x25519_base(priv_), shared)
            }
        }
    }

    /// Validate and select a PSK identity from ClientHello; nil for full handshake, (cons idx ticket) on match, idx<0 on bad binder.
    // local
    // !caps: !io
    fn tls_server_try_psk(cfg: TLSServerCfg, hrr_pfx: String, ch: String, cipher: i64, alpn: String) -> P {
        let result = {
            let tkey = tlsservercfg_ticket_key(cfg);
            if (tkey == "") {
                None
            } else {
                let info = tls_ch_psk_info(ch);
                if ((!al_truthy(&(head(info)))) || (tail(info) == "")) {
                    None
                } else {
                    let ch_psk = tls_psk_parse_ch_ext(ch, tail(info));
                    if ch_psk.is_none() {
                        None
                    } else {
                        tls_psk_select_identity(
                            ch_psk,
                            ch,
                            hrr_pfx,
                            tkey,
                            cipher,
                            alpn,
                            tlsservercfg_require_client(cfg),
                            x509_now_seconds()
                        )
                    }
                }
            }
        };
        debug_assert!(al_truthy(&(pair(i64, tlsserverticket))));
        result
    }

    /// Extend the transcript through EncryptedExtensions and the server identity messages, when not resuming.
    /// Certificate and other static messages are cached in the profile. Nil when signing fails.
    // local
    // !caps: !fs-ro
    fn tls_server_auth_transcript(cfg: TLSServerCfg, tr: String, cipher: i64, alpn: String, resumed: bool) -> Option<String> {
        let ee = tls_ee_cache_get(tlsservercfg_ee_cache(cfg), alpn);
        if al_truthy(&(resumed)) {
            concat(tr, ee)
        } else {
            let tr1 = concat(tr, ee, tlsservercfg_cert_request_msg(cfg), tlsservercfg_cert_msg(cfg));
            let cv = tls_build_cv(tlsservercfg_key(cfg), tlsservercfg_key_kind(cfg), tls_th(cipher, tr1), None, sys_random_bytes(32));
            if cv.is_none() {
                None
            } else {
                concat(tr1, cv)
            }
        }
    }

    /// Validate the PSK binder before sending ServerHello (+ CCS, unless already sent after HRR).
    /// On full handshakes, write ServerHello before signing so client key exchange overlaps server signing;
    /// on PSK resumptions (no signing), coalesce ServerHello + EncryptedExtensions + Finished into one socket write.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_hello(fd: i64, cfg: TLSServerCfg, deadline: i64, hrr_pfx: String, ch: String, hello: Tlshello, cipher: i64, ccs_sent: bool, kx: (i64, String), rbuf: String, roff: i64) -> Option<TLSConnection> {
        let rnd = tls_rand_set("", (kx.0 == tls_group_hybrid()));
        let ks = tls_server_kex(kx, al_at(rnd, 0), al_at(rnd, 2));
        let sid = al_at(hello, 1);
        if ks.is_none() {
            tls_abort(fd)
        } else {
            let alpn = tls_alpn_select(tlsservercfg_alpn(cfg), al_at(hello, 3));
            let psk_sel = tls_server_try_psk(cfg, hrr_pfx, ch, cipher, alpn);
            let psk_idx = (if psk_sel.is_none() { -1 } else { head(psk_sel) });
            if ((!psk_sel.is_none()) && (psk_idx < 0)) {
                tls_abort(fd)
            } else {
                let sh = tls_build_server_hello_psk(al_at(rnd, 1), kx.0, head(ks), sid, cipher, psk_idx);
                let sh_wire = tls_frame_server_plain(sh, ((!al_truthy(&(ccs_sent))) && (!(sid == ""))));
                if sh_wire.is_none() {
                    tls_abort(fd)
                } else if (!psk_sel.is_none()) {
                    tls_server_encrypted_flight(fd, cfg, deadline, concat(hrr_pfx, ch, sh), tail(ks), cipher, alpn, psk_sel, sh_wire, rbuf, roff)
                } else if (!(al_truthy(&(tls_write_server_flight(fd, deadline, sh_wire))))) {
                    tls_abort(fd)
                } else {
                    tls_server_encrypted_flight(fd, cfg, deadline, concat(hrr_pfx, ch, sh), tail(ks), cipher, alpn, None, "", rbuf, roff)
                }
            }
        }
    }

    /// Seal the full or resumed flight before writing (coalescing sh-pfx on PSK resumption), then read the peer's flight.
    /// Signing, sealing or a short write fails closed without retrying any encrypted sequence number.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_encrypted_flight(fd: i64, cfg: TLSServerCfg, deadline: i64, tr: String, shared: String, cipher: i64, alpn: String, psk_sel: Option<(i64, Tlsserverticket)>, sh_pfx: String, rbuf: String, roff: i64) -> Option<TLSConnection> {
        let psk = (if psk_sel.is_none() { "" } else { tlsserverticket_psk(tail(psk_sel)) });
        let hk = tls_psk_derive_hs_secrets(psk, shared, tls_th(cipher, tr), cipher);
        let auth = tls_server_auth_transcript(cfg, tr, cipher, alpn, (!psk_sel.is_none()));
        if auth.is_none() {
            tls_abort(fd)
        } else {
            let tr_fin = concat(auth, tls_build_finished(hk.get(sym("s-hs")), tls_th(cipher, auth)));
            let wire0 = tls_seal_server_flight(hk, tr_fin, tr.len());
            let wire = (if wire0.is_none() { None } else { (if (sh_pfx.len() == 0) { wire0 } else { concat(sh_pfx, wire0) }) });
            if (wire.is_none() || (!(al_truthy(&(tls_write_server_flight(fd, deadline, wire)))))) {
                tls_abort(fd)
            } else if psk_sel.is_none() {
                tls_server_read_fin(fd, cfg, hk, tr_fin, deadline, cipher, alpn, rbuf, roff)
            } else {
                tls_server_client_fin(fd, cfg, hk, tr_fin, tr_fin, deadline, tls_seq_zero(), "", true, cipher, alpn, tlsserverticket_peer_cert(tail(psk_sel)), true, rbuf, roff)
            }
        }
    }

    /// Read the client's second flight. Without client authentication only Finished is expected; otherwise
    /// Certificate comes first, and an empty one is accepted only when a client certificate is optional.
    /// tr runs through server Finished and keys the application secrets.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_read_fin(fd: i64, cfg: TLSServerCfg, hk: HashMap<Symbol, String>, tr: String, deadline: i64, cipher: i64, alpn: String, rbuf: String, roff: i64) -> Option<TLSConnection> {
        if tlsservercfg_client_roots(cfg).is_none() {
            tls_server_client_fin(fd, cfg, hk, tr, tr, deadline, tls_seq_zero(), "", true, cipher, alpn, "", None, rbuf, roff)
        } else {
            let cm = tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), tls_seq_zero(), "", 11, true, rbuf, roff);
            if cm.is_none() {
                tls_abort(fd)
            } else if al_truthy(&(tls_empty_cert_msg(al_at(cm, 0)))) {
                if al_truthy(&(tlsservercfg_require_client(cfg))) {
                    tls_abort(fd)
                } else {
                    tls_server_client_fin(fd, cfg, hk, tr, concat(tr, al_at(cm, 0)), deadline, al_at(cm, 2), al_at(cm, 1), None, cipher, alpn, "", None, al_at(cm, 3), al_at(cm, 4))
                }
            } else {
                tls_server_client_cert(fd, cfg, hk, tr, deadline, cm, cipher, alpn)
            }
        }
    }

    /// Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
    /// CertificateVerify must sign the transcript through that Certificate with the client context.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_client_cert(fd: i64, cfg: TLSServerCfg, hk: HashMap<Symbol, String>, tr: String, deadline: i64, cm: TLSBufHs, cipher: i64, alpn: String) -> Option<TLSConnection> {
        let msg = al_at(cm, 0);
        let ders = tls_extract_cert_chain(msg);
        let chain = if (ders.is_none() || (ders.len() > tls_max_client_chain())) {
            None
        } else {
            x509_parse_list(ders, None)
        };
        let trusted = if (!chain.is_none()) {
            x509_validate_client_chain(chain, tlsservercfg_client_roots(cfg), x509_now_seconds())
        } else {
            None
        };
        if (!al_truthy(&(trusted))) {
            tls_abort(fd)
        } else {
            let tr2 = concat(tr, msg);
            let cv = tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), al_at(cm, 2), al_at(cm, 1), 15, None, al_at(cm, 3), al_at(cm, 4));
            if (cv.is_none() ||
                (!(al_truthy(&(tls_verify_cv(al_at(cv, 0), x509certificate_public_key(head(chain)), tr2, true, cipher)))))) {
                tls_abort(fd)
            } else {
                tls_server_client_fin(fd, cfg, hk, tr, concat(tr2, al_at(cv, 0)), deadline, al_at(cv, 2), al_at(cv, 1), None, cipher, alpn, head(ders), None, al_at(cv, 3), al_at(cv, 4))
            }
        }
    }

    /// Emit an encrypted post-handshake NewSessionTicket (RFC 8446 §4.6.1) under server app keys when enabled.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_emit_ticket(conn: TLSConnection, cfg: TLSServerCfg, rms: String, cipher: i64, alpn: String, peer: String) -> Option<TLSConnection> {
        let tkey = tlsservercfg_ticket_key(cfg);
        if (tkey == "") {
            conn
        } else {
            let rnd = sys_random_bytes(24);
            let tnonce = (&rnd[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let age_add = bytes_u32be_at(rnd, 8);
            let nonce12 = (&rnd[12..24] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let life = tlsservercfg_ticket_lifetime(cfg);
            let psk = tls_psk_from_nonce(rms, tnonce);
            let stkt = make_tlsserverticket(cipher, x509_now_seconds(), life, age_add, psk, alpn, peer);
            let blob = tls_psk_seal_server_ticket(tkey, nonce12, stkt);
            let nst = tls_psk_build_nst(life, age_add, tnonce, blob);
            let rec = tls_seal_tx(conn, 22, nst);
            let ok = (if rec.is_none() { None } else { acr_tcp_write(tlsconnection_fd(conn), rec, 10000) });
            if ok.is_none() {
                tls_abort_conn_bang(conn)
            } else {
                tls_update_seq(conn, None, tls_seq_next(tlsconnection_s_seq(conn)))
            }
        }
    }

    /// Verify the reassembled client Finished over ftr (the transcript through the client's last message),
    /// then derive application keys from tr (through server Finished) and emit NewSessionTicket if configured.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_client_fin(fd: i64, cfg: TLSServerCfg, hk: HashMap<Symbol, String>, tr: String, ftr: String, deadline: i64, seq: Word64, buf: String, allow_ccs: bool, cipher: i64, alpn: String, peer: String, resumed: bool, rbuf: String, roff: i64) -> Option<TLSConnection> {
        let fin = tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), seq, buf, 20, allow_ccs, rbuf, roff);
        if (fin.is_none() || (!(al_at(fin, 1) == ""))) {
            tls_abort(fd)
        } else {
            let fin_hash = tls_th(cipher, ftr);
            if (!(al_truthy(&(tls_finished_ok(al_at(fin, 0), hk.get(sym("c-hs")), fin_hash))))) {
                tls_abort(fd)
            } else {
                let hs = hk.get(sym("hs-secret"));
                let app_hash = (if al_eq(tr, ftr) { fin_hash } else { tls_th(cipher, tr) });
                let ak = tls13_derive_app_secrets(hs, app_hash, cipher);
                let rms = tls_psk_resumption_master(hs, tls_th(cipher, concat(ftr, al_at(fin, 0))));
                let conn = tls_app_connection(fd, ak, None, cipher, alpn, peer, resumed, rms, al_at(fin, 3), al_at(fin, 4));
                tls_server_emit_ticket(conn, cfg, rms, cipher, alpn, peer)
            }
        }
    }

    /// Whether this side still owes the peer its own KeyUpdate.
    // local
    fn tls_update_owed(c: TLSConnection) -> bool {
        tlsconnmeta_update_owed(tlsconnection_meta(c))
    }

    /// Copy the state with one direction's traffic secret, key, IV and sequence replaced.
    // local
    fn tls_set_dir(c: TLSConnection, client_dir: bool, secret: String, key: String, iv: String, seq: Word64, owed: bool) -> TLSConnection {
        make_tlsconnection(
            tlsconnection_fd(c),
            tlsconnection_client(c),
            (if al_truthy(&(client_dir)) { key } else { tlsconnection_c_key(c) }),
            (if al_truthy(&(client_dir)) { iv } else { tlsconnection_c_iv(c) }),
            (if al_truthy(&(client_dir)) { tlsconnection_s_key(c) } else { key }),
            (if al_truthy(&(client_dir)) { tlsconnection_s_iv(c) } else { iv }),
            (if al_truthy(&(client_dir)) { seq } else { tlsconnection_c_seq(c) }),
            (if al_truthy(&(client_dir)) { tlsconnection_s_seq(c) } else { seq }),
            (if al_truthy(&(client_dir)) { secret } else { tlsconnection_c_secret(c) }),
            (if al_truthy(&(client_dir)) { tlsconnection_s_secret(c) } else { secret }),
            tlsconnmeta_with_update_owed(tlsconnection_meta(c), owed)
        )
    }

    /// Copy the state with one current direction's record sequence advanced.
    // local
    fn tls_update_seq(c: TLSConnection, client_dir: bool, seq: Word64) -> TLSConnection {
        tls_set_dir(c, client_dir, (if al_truthy(&(client_dir)) { tlsconnection_c_secret(c) } else { tlsconnection_s_secret(c) }), (if al_truthy(&(client_dir)) { tlsconnection_c_key(c) } else { tlsconnection_s_key(c) }), (if al_truthy(&(client_dir)) { tlsconnection_c_iv(c) } else { tlsconnection_s_iv(c) }), seq, tls_update_owed(c))
    }

    /// RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor under the suite hash,
    /// restart its sequence at zero, and record whether this side now owes the peer a KeyUpdate.
    /// When live SecretSlots are installed, derives next secret/key/IV SecretSlot -> SecretSlot and wipes old slots.
    // local
    fn tls_rotate(c: TLSConnection, client_dir: bool, owed: bool) -> TLSConnection {
        let m = tlsconnection_meta(c);
        let ks = (if al_truthy(&(client_dir)) { tlsconnmeta_c_key_slot(m) } else { tlsconnmeta_s_key_slot(m) });
        let ss = (if al_truthy(&(client_dir)) { tlsconnmeta_c_sec_slot(m) } else { tlsconnmeta_s_sec_slot(m) });
        if (ss > 0) {
            let nx = tls_slot_next_traffic(tlsconnmeta_cipher(m), ss, ks);
            let m1 = tlsconnmeta_with_update_owed(m, owed);
            let m2 = if al_truthy(&(client_dir)) {
                tlsconnmeta_with_c_sec_slot(tlsconnmeta_with_c_key_slot(m1, al_at(nx, 1)), al_at(nx, 0))
            } else {
                tlsconnmeta_with_s_sec_slot(tlsconnmeta_with_s_key_slot(m1, al_at(nx, 1)), al_at(nx, 0))
            };
            make_tlsconnection(
                tlsconnection_fd(c),
                tlsconnection_client(c),
                (if al_truthy(&(client_dir)) { "" } else { tlsconnection_c_key(c) }),
                (if al_truthy(&(client_dir)) { al_at(nx, 2) } else { tlsconnection_c_iv(c) }),
                (if al_truthy(&(client_dir)) { tlsconnection_s_key(c) } else { "" }),
                (if al_truthy(&(client_dir)) { tlsconnection_s_iv(c) } else { al_at(nx, 2) }),
                (if al_truthy(&(client_dir)) { tls_seq_zero() } else { tlsconnection_c_seq(c) }),
                (if al_truthy(&(client_dir)) { tlsconnection_s_seq(c) } else { tls_seq_zero() }),
                (if al_truthy(&(client_dir)) { "" } else { tlsconnection_c_secret(c) }),
                (if al_truthy(&(client_dir)) { tlsconnection_s_secret(c) } else { "" }),
                m2
            )
        } else {
            let nx = tls_next_traffic(
                (if al_truthy(&(client_dir)) { tlsconnection_c_secret(c) } else { tlsconnection_s_secret(c) }),
                (if al_truthy(&(client_dir)) { tlsconnection_c_key(c) } else { tlsconnection_s_key(c) })
            );
            tls_set_dir(c, client_dir, al_at(nx, 0), al_at(nx, 1), al_at(nx, 2), tls_seq_zero(), owed)
        }
    }

    /// This endpoint's write sequence (the client direction for a client).
    // local
    fn tls_write_seq(c: TLSConnection) -> Word64 {
        if al_truthy(&(tlsconnection_client(c))) {
            tlsconnection_c_seq(c)
        } else {
            tlsconnection_s_seq(c)
        }
    }

    /// Spend the complete original state before any key use, or the matching direction after duplex handoff.
    /// No consumed epoch is rolled back, even if the operation does not return to its caller.
    // local
    // !caps: !io
    fn tls_claim(c: TLSConnection, dir: i64, retire: bool) -> Option<TLSConnection> {
        let m = tlsconnection_meta(c);
        let e = tlsconnmeta_epoch(m);
        let lane = tlsconnmeta_lane(m);
        let next = (if (al_truthy(&(retire)) || (e == 1152921504606846975) || (e == -1152921504606846976)) { -1 } else { (if (lane == 1) { al_wrap((e - 1)) } else { al_wrap((e + 1)) }) });
        if (((!(lane == 0)) && (!(lane == dir))) ||
            (!(al_truthy(&(acr_tcp_owner_cas(tlsconnection_fd(c), lane, e, next)))))) {
            None
        } else if ((!al_truthy(&(retire))) && (next == -1)) {
            tls_abort_conn_bang(c)
        } else {
            tlsconnection_with_meta(c, tlsconnmeta_with_epoch(m, next))
        }
    }

    /// Effective key-length tag for record budget checks (16 AES-128, 33 AES-256, 32 ChaCha20).
    // local
    fn tls_dir_klen(c: TLSConnection, client_dir: bool) -> i64 {
        let m = tlsconnection_meta(c);
        let sl = (if al_truthy(&(client_dir)) { tlsconnmeta_c_key_slot(m) } else { tlsconnmeta_s_key_slot(m) });
        if (sl > 0) {
            tls_slot_klen_tag(tlsconnmeta_cipher(m))
        } else {
            (if al_truthy(&(client_dir)) { tlsconnection_c_key(c) } else { tlsconnection_s_key(c) }).len()
        }
    }

    /// Seal one record of content type ct under this endpoint's current transmit key and sequence (nil when exhausted).
    // local
    fn tls_seal_tx(c: TLSConnection, ct: i64, body: String) -> Option<String> {
        let client = tlsconnection_client(c);
        let m = tlsconnection_meta(c);
        let sl = (if al_truthy(&(client)) { tlsconnmeta_c_key_slot(m) } else { tlsconnmeta_s_key_slot(m) });
        let seq = tls_write_seq(c);
        let iv = (if al_truthy(&(client)) { tlsconnection_c_iv(c) } else { tlsconnection_s_iv(c) });
        if (tls_seq_count(seq) >= tls_record_limit(tls_dir_klen(c, client), None)) {
            None
        } else if (sl > 0) {
            tls_seal_slot(tlsconnmeta_cipher(m), sl, iv, seq, ct, body)
        } else {
            tls_seal((if al_truthy(&(client)) { tlsconnection_c_key(c) } else { tlsconnection_s_key(c) }), iv, seq, ct, body)
        }
    }

    /// True once the next transmit record must be a KeyUpdate to keep the key within its RFC 8446 5.5 record budget.
    // local
    fn tls_tx_at_limit(c: TLSConnection) -> bool {
        (tls_seq_count(tls_write_seq(c)) >= al_wrap((tls_record_limit(tls_dir_klen(c, tlsconnection_client(c)), None) - 1)))
    }

    /// Seal a KeyUpdate under the current transmit key, then switch this side's sending keys (RFC 8446 4.6.3),
    /// returning (next state . sealed record); sending it settles any owed update.
    // local
    fn tls_seal_ku(c: TLSConnection, request: bool) -> Option<(TLSConnection, String)> {
        let rec = tls_seal_tx(c, 22, concat(bytes_byte(24), bytes_u24_be(1), bytes_byte((if al_truthy(&(request)) { 1 } else { 0 }))));
        if rec.is_none() {
            None
        } else {
            cons(tls_rotate(c, tlsconnection_client(c), None), rec)
        }
    }

    /// Flush the already sealed pending batch before deadline (absolute monotonic ns, or < 0 for the default
    /// 10 s per-batch budget). ACR resumes short sends from the exact offset in this string; nil means the
    /// offset is no longer available to TLS and this batch must never be retried.
    // local
    // !caps: !io
    fn tls_flush(c: TLSConnection, acc: Vec<String>, deadline: i64) -> bool {
        if acc.is_none() {
            true
        } else {
            {
                let left = tls_ms_left(deadline);
                if (!(left == 0)) {
                    {
                        let pending = (if tail(acc).is_none() { head(acc) } else { bytes_concat(reverse(acc)) });
                        (acr_tcp_write_opt(tlsconnection_fd(c), pending, (if (left < 0) { 10000 } else { left })) == pending.len())
                    }
                } else {
                    None
                }
            }
        }
    }

    /// Pure sealing step of acr-tls-write: seal any owed or budget KeyUpdate and then data from off in records of at
    /// most 16 KiB, at most 4 records per batch, as (state off sealed-records-newest-first); nil once a sequence is
    /// exhausted. Rotation happens before a key would protect its record budget, so no key exceeds it.
    // local
    fn tls_seal_batch(c: TLSConnection, data: String, off: i64, acc: Vec<String>, n: i64) -> Option<(TLSConnection, i64, Vec<String>)> {
        if (n >= 4) {
            vec![c, off, acc]
        } else if (al_truthy(&(tls_update_owed(c))) || ((off < data.len()) && al_truthy(&(tls_tx_at_limit(c))))) {
            let ku = tls_seal_ku(c, None);
            if ku.is_none() {
                None
            } else {
                tls_seal_batch(head(ku), data, off, cons(tail(ku), acc), al_wrap((n + 1)))
            }
        } else if (off < data.len()) {
            let end = tls_chunk_end(data, off);
            let rec = tls_seal_tx(c, 23, (&data[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if rec.is_none() {
                None
            } else {
                tls_seal_batch(tls_update_seq(c, tlsconnection_client(c), tls_seq_next(tls_write_seq(c))), data, end, cons(rec, acc), al_wrap((n + 1)))
            }
        } else {
            vec![c, off, acc]
        }
    }

    /// Seal and write batches until data is sent. The transmit lane is already claimed, so only this call can seal
    /// these sequence numbers; a failed write is terminal (wiping all slots on c and any rotated successor before closing).
    // local
    // !caps: !io
    fn tls_write_loop(c: TLSConnection, data: String, off: i64, deadline: i64) -> Option<TLSConnection> {
        let b = tls_seal_batch(c, data, off, None, 0);
        if b.is_none() {
            tls_abort_conn_bang(c)
        } else if (!(al_truthy(&(tls_flush(c, al_at(b, 2), deadline))))) {
            tls_wipe_conn_slots_bang(al_at(b, 0));
            tls_abort_conn_bang(c)
        } else if (al_at(b, 1) >= data.len()) {
            al_at(b, 0)
        } else {
            tls_write_loop(al_at(b, 0), data, al_at(b, 1), deadline)
        }
    }

    /// Write application data, first sending any KeyUpdate the peer requested and rotating before a key reaches its
    /// record limit (2^23 AES-128-GCM, 2^36 ChaCha20-Poly1305). Use only the returned state: nil for a stale or
    /// handed-off state (the socket is left to its owner), and otherwise nil is terminal and closes the socket.
    // !caps: !io
    pub fn acr_tls_write(conn: TLSConnection, data: String) -> Option<TLSConnection> {
        let c = tls_claim(conn, 1, None);
        if c.is_none() {
            None
        } else {
            tls_write_loop(c, data, 0, -1)
        }
    }

    /// Write application data bounded by one absolute monotonic deadline (sys-time-ns / acr-monotonic-ns); a
    /// deadline <= 0 or already reached fails closed instead of waiting indefinitely. Use only the returned state:
    /// nil for a stale or handed-off state leaves the socket alone, otherwise nil is terminal and closes the socket.
    // !caps: !io
    pub fn acr_tls_write_deadline(conn: TLSConnection, data: String, deadline_ns: i64) -> Option<TLSConnection> {
        let c = tls_claim(conn, 1, None);
        if c.is_none() {
            None
        } else if ((deadline_ns <= 0) || (tls_ms_left(deadline_ns) == 0)) {
            tls_abort_conn_bang(c)
        } else {
            tls_write_loop(c, data, 0, deadline_ns)
        }
    }

    /// Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
    /// Use only the returned state; nil as for acr-tls-write.
    // !caps: !io
    pub fn acr_tls_key_update(conn: TLSConnection, request_peer: bool) -> Option<TLSConnection> {
        let c = tls_claim(conn, 1, None);
        if c.is_none() {
            None
        } else {
            let ku = tls_seal_ku(c, request_peer);
            if ku.is_none() {
                tls_abort_conn_bang(c)
            } else if al_truthy(&(tls_flush(c, vec![tail(ku)], -1))) {
                head(ku)
            } else {
                tls_wipe_conn_slots_bang(head(ku));
                tls_abort_conn_bang(c)
            }
        }
    }

    /// Atomically retire both directions of the original socket owner. A stale handoff has no side effects.
    // !caps: !io
    pub fn acr_tls_handoff(conn: TLSConnection) -> Option<TLSConnection> {
        tls_claim(conn, 0, true)
    }

    /// Consume the original state and create write-only and read-only owners for the WSS actor pair.
    /// One CAS retires the original epoch and enables both lanes without losing buffered input or sequences.
    /// Each lane receives strictly its own direction's SecretSlots (zeroing the peer lane's slots) so wipes never race.
    // !caps: !io
    pub fn acr_tls_handoff_duplex(conn: TLSConnection) -> Option<(TLSConnection, TLSConnection)> {
        let m = tlsconnection_meta(conn);
        if ((tlsconnmeta_lane(m) == 0) &&
            al_truthy(&(acr_tcp_owner_cas(tlsconnection_fd(conn), 0, tlsconnmeta_epoch(m), -2)))) {
            let cli = tlsconnection_client(conn);
            let m_tx0 = if al_truthy(&(cli)) {
                tlsconnmeta_with_s_sec_slot(tlsconnmeta_with_s_key_slot(m, 0), 0)
            } else {
                tlsconnmeta_with_c_sec_slot(tlsconnmeta_with_c_key_slot(m, 0), 0)
            };
            let m_rx0 = if al_truthy(&(cli)) {
                tlsconnmeta_with_c_sec_slot(tlsconnmeta_with_c_key_slot(m, 0), 0)
            } else {
                tlsconnmeta_with_s_sec_slot(tlsconnmeta_with_s_key_slot(m, 0), 0)
            };
            cons(
                tlsconnection_with_meta(conn, tlsconnmeta_with_epoch(tlsconnmeta_with_lane(m_tx0, 1), -2)),
                tlsconnection_with_meta(
                    conn,
                    tlsconnmeta_with_update_owed(tlsconnmeta_with_epoch(tlsconnmeta_with_lane(m_rx0, 2), 0), None)
                )
            )
        } else {
            None
        }
    }

    /// Whether a record with sequence seq may still be opened under receive key rkey (RFC 8446 5.5 receive budget).
    // local
    fn tls_rx_budget_ok(seq: Word64, rkey: String) -> bool {
        if al_truthy(&(tls_seq_ok(seq))) {
            (tls_seq_count(seq) < tls_record_limit(rkey.len(), true))
        } else {
            None
        }
    }

    /// One record short of the AES-128-GCM budget, a write seals a KeyUpdate under the old key before any data and the
    /// data at sequence 0 of the rotated key; one record earlier nothing rotates. ChaCha20 rotates only at 2^36 - 1,
    /// and a receive sequence at its budget is refused.
    // local
    fn tls_limit_self_check() -> bool {
        let k = zero_bytes(16);
        let iv = zero_bytes(12);
        let sec = zero_bytes(32);
        let lim = tls_record_limit(16, None);
        let seq = make_word64(0, al_wrap((lim - 1)));
        let conn = make_tlsconnection(
            -1,
            true,
            k,
            iv,
            k,
            iv,
            seq,
            tls_seq_zero(),
            sec,
            sec,
            make_tlsconnmeta(None, 4865, "", "", "", 0, 0, 0, None, "", "", "", 0, 0, 0, 0, 0, 0)
        );
        let b = tls_seal_batch(conn, "hi", 0, None, 0);
        let recs = (if b.is_none() { None } else { reverse(al_at(b, 2)) });
        let ku = if recs.is_none() {
            None
        } else {
            tls_aead_decrypt(k, tls_nonce(iv, seq), (&head(recs)[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&head(recs)[5..head(recs).len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        };
        let b2 = tls_seal_batch(tls_update_seq(conn, true, make_word64(0, al_wrap((lim - 2)))), "hi", 0, None, 0);
        let ck = zero_bytes(32);
        let cc = make_tlsconnection(
            -1,
            true,
            ck,
            iv,
            ck,
            iv,
            make_word64(15, 4294967294),
            tls_seq_zero(),
            sec,
            sec,
            make_tlsconnmeta(None, 4867, "", "", "", 0, 0, 0, None, "", "", "", 0, 0, 0, 0, 0, 0)
        );
        if (!b.is_none()) {
            if (recs.len() == 2) {
                if (ku == concat(bytes_byte(24), bytes_u24_be(1), bytes_byte(0), bytes_byte(22))) {
                    if (tlsconnection_c_secret(al_at(b, 0)) == hkdf_expand_label(sec, "traffic upd", "", 32)) {
                        if (word64_be(tlsconnection_c_seq(al_at(b, 0))) == word64_be(make_word64(0, 1))) {
                            if (!b2.is_none()) {
                                if ((al_at(b2, 2)).len() == 1) {
                                    if al_truthy(&(tls_scrubbed_p(acr_tls_scrub(conn)))) {
                                        if (!al_truthy(&(tls_tx_at_limit(cc)))) {
                                            if al_truthy(&(tls_tx_at_limit(tls_update_seq(cc, true, make_word64(15, 4294967295))))) {
                                                if al_truthy(&(tls_rx_budget_ok(make_word64(0, al_wrap((tls_record_limit(16, true) - 1))), k))) {
                                                    (
                                                        (!(al_truthy(&(tls_rx_budget_ok(make_word64(0, tls_record_limit(16, true)), k))))) &&
                                                        (!(al_truthy(&(tls_rx_budget_ok(make_word64(16, 0), ck)))))
                                                    )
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
        } else {
            None
        }
    }

    /// Ciphertext already read past the last record of conn (to carry into a split reader after acr-tls-handoff).
    pub fn acr_tls_read_ahead(conn: TLSConnection) -> String {
        let m = tlsconnection_meta(conn);
        let b = tlsconnmeta_rbuf(m);
        (&b[tlsconnmeta_roff(m)..b.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }

    /// RFC 8446 5.5 per-key record budget for a key of key-len bytes: the transmit rotation point (rx nil) or the
    /// receive rejection point (rx t), shared with the split-direction actors of lib/acr_grpc_tls.aln.
    pub fn acr_tls_record_limit(key_len: i64, rx: bool) -> i64 {
        tls_record_limit(key_len, rx)
    }

    /// Capture a validated NewSessionTicket into client connection metadata (rejecting lifetime > 604800).
    // local
    fn tls_ph_capture_ticket(c: TLSConnection, m: String, now_ns: i64) -> Option<TLSConnection> {
        if (!al_truthy(&(tls_ticket_ok(m)))) {
            None
        } else {
            let life = bytes_u32be_at(m, 4);
            if (life > tls_psk_max_lifetime()) {
                None
            } else {
                let meta = tlsconnection_meta(c);
                let rms = tlsconnmeta_res_secret(meta);
                let recv_sec = tls_anchored_now_sec(tlsconnmeta_ticket_epoch(meta), tlsconnmeta_ticket_base_ns(meta), now_ns);
                if ((rms == "") || (recv_sec <= 0)) {
                    c
                } else {
                    let tkt = tls_psk_parse_nst(
                        m,
                        rms,
                        tlsconnmeta_cipher(meta),
                        tlsconnmeta_alpn(meta),
                        tlsconnmeta_peer_cert(meta),
                        recv_sec
                    );
                    if tkt.is_none() {
                        c
                    } else {
                        tlsconnection_with_meta(
                            c,
                            tlsconnmeta_with_ticket(
                                meta,
                                concat(tlsconnmeta_ticket_scope(meta), tls_psk_encode_client_ticket(tkt))
                            )
                        )
                    }
                }
            }
        }
    }

    /// Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
    /// with nothing held (it changes keys); NewSessionTicket is validated and captured for PSK resumption.
    // local
    fn tls_ph_apply(c: TLSConnection, msgs: Vec<String>, aligned: bool, now_ns: i64) -> Option<TLSConnection> {
        if msgs.is_none() {
            c
        } else {
            let m = head(msgs);
            if (al_at(m, 0) == 4) {
                let c1 = tls_ph_capture_ticket(c, m, now_ns);
                if c1.is_none() {
                    None
                } else {
                    tls_ph_apply(c1, tail(msgs), aligned, now_ns)
                }
            } else if ((al_at(m, 0) == 24) && al_truthy(&(aligned)) && tail(msgs).is_none() && (al_at(m, 4) <= 1)) {
                tls_rotate(c, (!al_truthy(&(tlsconnection_client(c)))), al_or(tls_update_owed(c), || (al_at(m, 4) == 1)))
            } else {
                None
            }
        }
    }

    /// Consume application records, authenticated warning close_notify, NewSessionTicket and KeyUpdate;
    /// reject invalid alert levels and other alerts. One call shares a single deadline and accepts at most
    /// budget post-handshake records, so ticket or KeyUpdate floods cannot pin it.
    // local
    // !caps: (!io !e)
    fn tls_read_loop<R>(conn: TLSConnection, deadline: i64, pend: Vec<String>, have: i64, want: i64, budget: i64, notify: impl Fn() -> bool) -> Option<(TLSConnection, R)> {
        let client = tlsconnection_client(conn);
        let m = tlsconnection_meta(conn);
        let seq = (if al_truthy(&(client)) { tlsconnection_s_seq(conn) } else { tlsconnection_c_seq(conn) });
        let rslot = (if al_truthy(&(client)) { tlsconnmeta_s_key_slot(m) } else { tlsconnmeta_c_key_slot(m) });
        let rkey = (if al_truthy(&(client)) { tlsconnection_s_key(conn) } else { tlsconnection_c_key(conn) });
        let rklen = tls_dir_klen(conn, (!al_truthy(&(client))));
        if ((budget <= 0) ||
            (!(al_truthy(&(tls_seq_ok(seq))) && (tls_seq_count(seq) < tls_record_limit(rklen, true))))) {
            None
        } else {
            let rr = tls_buf_record(tlsconnection_fd(conn), tlsconnmeta_rbuf(m), tlsconnmeta_roff(m), deadline);
            let rec = (if rr.is_none() { None } else { al_at(rr, 0) });
            let riv = (if al_truthy(&(client)) { tlsconnection_s_iv(conn) } else { tlsconnection_c_iv(conn) });
            let dec = (if rec.is_none() { None } else { (if (rslot > 0) { tls_decrypt_record_slot(rec, tlsconnmeta_cipher(m), rslot, riv, seq) } else { tls_decrypt_record(rec, rkey, riv, seq) }) });
            if dec.is_none() {
                None
            } else {
                let ct = head(dec);
                let body = tail(dec);
                let c1 = tls_update_seq(conn, (!al_truthy(&(client))), tls_seq_next(seq));
                let m1 = tlsconnmeta_with_rbuf(tlsconnection_meta(c1), (if rr.is_none() { "" } else { al_at(rr, 1) }));
                let next = tlsconnection_with_meta(
                    c1,
                    tlsconnmeta_with_roff(m1, (if rr.is_none() { 0 } else { al_at(rr, 2) }))
                );
                if (ct == 22) {
                    let sp = tls_ph_split(body, 0, pend, have, want, None, client);
                    if sp.is_none() {
                        None
                    } else {
                        let c2 = tls_ph_apply(next, al_at(sp, 0), (al_at(sp, 2) == 0), sys_time_ns());
                        if c2.is_none() {
                            None
                        } else {
                            let m2 = tlsconnection_meta(c2);
                            let signal = (if (tlsconnmeta_lane(m2) == 2) { tlsconnmeta_update_owed(m2) } else { None });
                            let ready = if al_truthy(&(signal)) {
                                tlsconnection_with_meta(c2, tlsconnmeta_with_update_owed(m2, None))
                            } else {
                                c2
                            };
                            if (al_truthy(&(signal)) && (!al_truthy(&(notify())))) {
                                tls_wipe_conn_slots_bang(ready);
                                None
                            } else {
                                let res = tls_read_loop(ready, deadline, al_at(sp, 1), al_at(sp, 2), al_at(sp, 3), al_wrap((budget - 1)), notify);
                                if res.is_none() {
                                    tls_wipe_conn_slots_bang(ready);
                                    None
                                } else {
                                    res
                                }
                            }
                        }
                    }
                } else if (!(have == 0)) {
                    None
                } else if ((ct == 23) ||
                    ((ct == 21) && (body.len() == 2) && (al_at(body, 0) == 1) && (al_at(body, 1) == 0))) {
                    if ((!(ct == 23)) && (tlsconnmeta_lane(tlsconnection_meta(next)) == 2)) {
                        tls_wipe_conn_slots_bang(next);
                    }
                    cons(next, (if (ct == 23) { body } else { sym("eof") }))
                } else {
                    None
                }
            }
        }
    }

    /// Join socket reads (newest first in acc) until have reaches need, sharing one deadline; nil on EOF, error or
    /// timeout (acr-tls-read's nil is terminal, so bytes read before it are dropped as the exact reader dropped them).
    /// A read asks for 4 KiB, the runtime's stack-buffer size, or for the missing bytes plus 4 KiB.
    // local
    // !caps: !io
    fn tls_fill_loop(fd: i64, have: i64, need: i64, deadline: i64, acc: Vec<String>) -> Option<String> {
        if (have >= need) {
            if tail(acc).is_none() {
                head(acc)
            } else {
                bytes_concat(reverse(acc))
            }
        } else {
            let miss = al_wrap((need - have));
            let c = acr_tcp_read_opt(
                fd,
                (if (miss > 4096) { al_wrap((miss + 4096)) } else { 4096 }),
                tls_ms_left(deadline)
            );
            if (c.is_none() || (c.len() == 0)) {
                None
            } else {
                tls_fill_loop(fd, al_wrap((have + c.len())), need, deadline, cons(c, acc))
            }
        }
    }

    /// Read-ahead buffer buf extended to at least need bytes.
    // local
    // !caps: !io
    fn tls_fill(fd: i64, buf: String, need: i64, deadline: i64) -> Option<String> {
        if (buf.len() >= need) {
            buf
        } else if (buf.len() == 0) {
            tls_fill_loop(fd, 0, need, deadline, None)
        } else {
            tls_fill_loop(fd, buf.len(), need, deadline, vec![buf])
        }
    }

    /// The read-ahead bytes buf[off..] extended to at least need bytes (from offset 0 once anything is read).
    // local
    // !caps: !io
    fn tls_fill_at(fd: i64, buf: String, off: i64, need: i64, deadline: i64) -> Option<String> {
        tls_fill(fd, if (off == 0) {
            buf
        } else {
            (&buf[off..buf.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }, need, deadline)
    }

    /// Slice one bounded record out of the read-ahead bytes buf[off..], reading only what is missing, and return it with
    /// the buffer and offset of the bytes after it: queued small records cost one socket read between them instead of
    /// two per record, and slicing never copies the unread tail.
    // local
    // !caps: !io
    fn tls_buf_record(fd: i64, buf: String, off: i64, deadline: i64) -> P {
        let result = {
            let ok5 = (al_wrap((buf.len() - off)) >= 5);
            let b0 = (if al_truthy(&(ok5)) { buf } else { tls_fill_at(fd, buf, off, 5, deadline) });
            let b: String = (if b0.is_none() { "" } else { b0 });
            let o = (if al_truthy(&(ok5)) { off } else { 0 });
            let hdr = if b0.is_none() {
                ""
            } else {
                (&b[o..al_wrap((o + 5))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            };
            if (!al_truthy(&(tls_record_header_ok(hdr)))) {
                None
            } else {
                let n = al_wrap((5 + u16_be_at(hdr, 3)));
                let okb = (al_wrap((b.len() - o)) >= n);
                let all = (if al_truthy(&(okb)) { b } else { tls_fill_at(fd, b, o, n, deadline) });
                let o2 = (if al_truthy(&(okb)) { o } else { 0 });
                let end = al_wrap((o2 + n));
                if all.is_none() {
                    None
                } else if (end == all.len()) {
                    vec![
                        vec![
                            al_at(hdr, 0),
                            hdr,
                            (&all[al_wrap((o2 + 5))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        ],
                        "",
                        0
                    ]
                } else {
                    vec![
                        vec![
                            al_at(hdr, 0),
                            hdr,
                            (&all[al_wrap((o2 + 5))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        ],
                        all,
                        end
                    ]
                }
            }
        };
        debug_assert!(al_truthy(&(tuple(tlsrecord, str, i64))));
        result
    }

    /// Coalesced and fragmented NewSessionTicket/KeyUpdate records reassemble; a KeyUpdate that is not last in
    /// its record, an unknown request value, a server-bound ticket or an unexpected type are all rejected.
    // local
    fn tls_post_hs_self_check() -> bool {
        let sec = zero_bytes(32);
        let iv = zero_bytes(12);
        let conn = make_tlsconnection(
            -1,
            true,
            sec,
            iv,
            sec,
            iv,
            tls_seq_zero(),
            make_word64(0, 7),
            sec,
            sec,
            make_tlsconnmeta(None, 4867, "", "", "", 0, 0, 0, None, "", "", "", 0, 0, 0, 0, 0, 0)
        );
        let ku = concat(bytes_byte(24), bytes_u24_be(1), bytes_byte(1));
        let nst = concat(bytes_byte(4), bytes_u24_be(15), bytes_u32_be(3600), bytes_u32_be(0), bytes_byte(1), "a", bytes_u16_be(1), "b", bytes_u16_be(0));
        let both = tls_ph_split(concat(nst, ku), 0, None, 0, -1, None, true);
        let rot = if both.is_none() {
            None
        } else {
            tls_ph_apply(conn, al_at(both, 0), (al_at(both, 2) == 0), 0)
        };
        let half = tls_ph_split(
            (&ku[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            0,
            None,
            0,
            -1,
            None,
            true
        );
        let rest = if half.is_none() {
            None
        } else {
            tls_ph_split(
                (&ku[2..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                0,
                al_at(half, 1),
                al_at(half, 2),
                al_at(half, 3),
                None,
                true
            )
        };
        let late = tls_ph_split(concat(ku, nst), 0, None, 0, -1, None, true);
        let anc = tls_client_install_ticket_context(make_tlsconnection(
            -1,
            true,
            sec,
            iv,
            sec,
            iv,
            tls_seq_zero(),
            tls_seq_zero(),
            sec,
            sec,
            make_tlsconnmeta(None, 4867, "", "", "", 0, 0, 0, None, sec, "", "", 0, 0, 0, 0, 0, 0)
        ), sec, 1796577727, 27842997000000);
        let cap0 = tls_ph_apply(anc, vec![nst], true, 27843017000000);
        let tkt0 = (if cap0.is_none() { "" } else { acr_tls_take_ticket(cap0) });
        let cap1 = tls_ph_apply(anc, vec![nst], true, 27844017000000);
        let tkt1 = (if cap1.is_none() { "" } else { acr_tls_take_ticket(cap1) });
        if (!rot.is_none()) {
            if al_truthy(&(tls_update_owed(rot))) {
                (
                    (tlsconnection_s_secret(rot) == hkdf_expand_label(sec, "traffic upd", "", 32)) &&
                    (
                        (word64_be(tlsconnection_s_seq(rot)) == word64_be(tls_seq_zero())) &&
                        (
                            (tlsconnection_c_secret(rot) == sec) &&
                            (
                                (tkt0.len() > 32) &&
                                (
                                    (!((tls_psk_decode_client_ticket(
                                        (&tkt0[32..tkt0.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                                        1796577727
                                    )).is_none())) &&
                                    (
                                        (tkt1.len() > 32) &&
                                        (
                                            (tls_psk_decode_client_ticket(
                                                (&tkt1[32..tkt1.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                                                1796577727
                                            )).is_none() &&
                                            (
                                                (!((tls_psk_decode_client_ticket(
                                                    (&tkt1[32..tkt1.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                                                    1796577728
                                                )).is_none())) &&
                                                (
                                                    (!half.is_none()) &&
                                                    (
                                                        (al_at(half, 0)).is_none() &&
                                                        (
                                                            (al_at(half, 2) == 2) &&
                                                            (
                                                                (!rest.is_none()) &&
                                                                (
                                                                    ((al_at(rest, 0)).len() == 1) &&
                                                                    (
                                                                        (al_at(rest, 2) == 0) &&
                                                                        (
                                                                            (!late.is_none()) &&
                                                                            (
                                                                                (tls_ph_apply(conn, al_at(late, 0), true, 0)).is_none() &&
                                                                                (
                                                                                    (tls_ph_apply(conn, vec![concat(bytes_byte(24), bytes_u24_be(1), bytes_byte(2))], true, 0)).is_none() &&
                                                                                    (
                                                                                        (tls_ph_split(nst, 0, None, 0, -1, None, None)).is_none() &&
                                                                                        (
                                                                                            (tls_ph_split(concat(bytes_byte(13), bytes_u24_be(1), bytes_byte(0)), 0, None, 0, -1, None, true)).is_none() &&
                                                                                            (tls_ph_split(concat(bytes_byte(24), bytes_u24_be(2), bytes_u16_be(0)), 0, None, 0, -1, None, true)).is_none()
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
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Spend the RX state before opening records. Failed claimed reads wipe slots & close; rejected claims leave socket alone.
    // local
    // !caps: (!io !e)
    fn tls_read_owned<R>(conn: TLSConnection, timeout_ms: i64, notify: impl Fn() -> bool) -> Option<(TLSConnection, R)> {
        let c = tls_claim(conn, 2, None);
        if c.is_none() {
            None
        } else {
            let result = tls_read_loop(c, tls_deadline(timeout_ms), None, 0, -1, 32, notify);
            if result.is_none() {
                tls_abort_conn_bang(c)
            } else {
                result
            }
        }
    }

    /// Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
    /// Unsplittable or stale state leaves the socket untouched; a claimed failed read closes it.
    // !caps: !io
    pub fn acr_tls_read<R>(conn: TLSConnection, timeout_ms: i64) -> Option<(TLSConnection, R)> {
        if (tlsconnmeta_lane(tlsconnection_meta(conn)) == 0) {
            tls_read_owned(conn, timeout_ms, (|| {
                true
            }))
        } else {
            None
        }
    }

    /// Read only from a duplex RX owner, notifying the writer as soon as an authenticated update is requested.
    // !caps: (!io !e)
    pub fn acr_tls_read_duplex<R>(conn: TLSConnection, timeout_ms: i64, notify: impl Fn() -> bool) -> Option<(TLSConnection, R)> {
        if (tlsconnmeta_lane(tlsconnection_meta(conn)) == 2) {
            tls_read_owned(conn, timeout_ms, notify)
        } else {
            None
        }
    }

    /// Seal and flush the terminal alert from a state whose epoch has already been retired.
    // local
    // !caps: !io
    fn tls_send_close(c: TLSConnection) -> bool {
        let rec = tls_seal_tx(c, 21, bytes_u16_be(256));
        (if (!rec.is_none()) { tls_flush(c, vec![rec], -1) } else { None })
    }

    /// Wipe all live SecretSlots on conn (idempotent no-op for already-wiped or 0 slots).
    // local
    fn tls_wipe_conn_slots_bang(c: TLSConnection) -> bool {
        let m = tlsconnection_meta(c);
        tls_slot_wipe_all_bang(
            tlsconnmeta_c_key_slot(m),
            tlsconnmeta_s_key_slot(m),
            tlsconnmeta_c_sec_slot(m),
            tlsconnmeta_s_sec_slot(m)
        )
    }

    /// Wipe all live SecretSlots on conn and abort the underlying socket, returning nil.
    // local
    // !caps: !io
    fn tls_abort_conn_bang<A>(c: TLSConnection) -> Option<A> {
        tls_wipe_conn_slots_bang(c);
        tls_abort(tlsconnection_fd(c))
    }

    /// Export cipher and live SecretSlot handles #(cipher c-key-slot s-key-slot c-sec-slot s-sec-slot) for acr_grpc_tls.
    pub fn acr_tls_dir_slots(conn: TLSConnection) -> (i64, i64, i64, i64, i64) {
        let m = tlsconnection_meta(conn);
        vec![
            tlsconnmeta_cipher(m),
            tlsconnmeta_c_key_slot(m),
            tlsconnmeta_s_key_slot(m),
            tlsconnmeta_c_sec_slot(m),
            tlsconnmeta_s_sec_slot(m)
        ]
    }

    /// Wipe all live SecretSlots on c1 only when a rotation allocated distinct slot handles from c0.
    // local
    fn tls_wipe_if_rotated_bang(c1: TLSConnection, c0: TLSConnection) -> bool {
        let m1 = tlsconnection_meta(c1);
        let m0 = tlsconnection_meta(c0);
        if ((tlsconnmeta_c_key_slot(m1) == tlsconnmeta_c_key_slot(m0)) &&
            (tlsconnmeta_s_key_slot(m1) == tlsconnmeta_s_key_slot(m0)) &&
            (tlsconnmeta_c_sec_slot(m1) == tlsconnmeta_c_sec_slot(m0)) &&
            (tlsconnmeta_s_sec_slot(m1) == tlsconnmeta_s_sec_slot(m0))) {
            true
        } else {
            tls_wipe_conn_slots_bang(c1)
        }
    }

    /// Seal and write data batches, coalescing close_notify into the final socket write, then wipe all live SecretSlots.
    // local
    // !caps: !io
    fn tls_write_close_loop(c: TLSConnection, data: String, off: i64) -> bool {
        let b = tls_seal_batch(c, data, off, None, 0);
        if b.is_none() {
            tls_abort_conn_bang(c);
            None
        } else {
            let c1 = al_at(b, 0);
            let next_off = al_at(b, 1);
            let recs = al_at(b, 2);
            if (next_off < data.len()) {
                if al_truthy(&(tls_flush(c, recs, -1))) {
                    tls_write_close_loop(c1, data, next_off)
                } else {
                    tls_wipe_if_rotated_bang(c1, c);
                    tls_abort_conn_bang(c);
                    None
                }
            } else {
                let rot = tls_tx_at_limit(c1);
                let ku = (if al_truthy(&(rot)) { tls_seal_ku(c1, None) } else { None });
                let c3 = (if al_truthy(&(rot)) { (if ku.is_none() { None } else { head(ku) }) } else { c1 });
                let recs1 = if al_truthy(&(rot)) {
                    (if ku.is_none() { None } else { cons(tail(ku), recs) })
                } else {
                    recs
                };
                let cn = (if c3.is_none() { None } else { tls_seal_tx(c3, 21, bytes_u16_be(256)) });
                let ok = (if (!cn.is_none()) { tls_flush(c, cons(cn, recs1), -1) } else { None });
                tls_wipe_conn_slots_bang(c);
                tls_wipe_if_rotated_bang(c1, c);
                if (al_truthy(&(rot)) && (!c3.is_none())) {
                    tls_wipe_if_rotated_bang(c3, c1);
                }
                if al_truthy(&(ok)) {
                    true
                } else {
                    tls_abort(tlsconnection_fd(c));
                    None
                }
            }
        }
    }

    /// Atomically retire TLS state, write data and close_notify in one flush, and deterministically wipe all SecretSlots.
    /// Returns nil without touching the socket if conn was already spent by a stream or handoff.
    // !caps: !io
    pub fn acr_tls_write_and_close_notify(conn: TLSConnection, data: String) -> bool {
        let c = tls_claim(conn, 1, true);
        if c.is_none() {
            None
        } else {
            tls_write_close_loop(c, data, 0)
        }
    }

    /// Consume TLS state, send close_notify, and deterministically wipe all live SecretSlots.
    // !caps: !io
    pub fn acr_tls_close_notify(conn: TLSConnection) -> bool {
        let c = tls_claim(conn, 1, true);
        if c.is_none() {
            None
        } else {
            let ok = tls_send_close(c);
            tls_wipe_conn_slots_bang(c);
            if al_truthy(&(ok)) {
                true
            } else {
                tls_abort(tlsconnection_fd(c));
                None
            }
        }
    }

    /// Consume the live state, send close_notify when possible, wipe all live SecretSlots, and release the socket once.
    // !caps: !io
    pub fn acr_tls_close(conn: TLSConnection) -> bool {
        let c = tls_claim(conn, 1, true);
        if c.is_none() {
            None
        } else {
            tls_send_close(c);
            tls_wipe_conn_slots_bang(c);
            acr_tcp_close(tlsconnection_fd(c))
        }
    }

    /// Deterministically wipe all SecretSlots and return a scrubbed handle with empty strings and retired fd/epoch.
    pub fn acr_tls_scrub(conn: TLSConnection) -> TLSConnection {
        let _w = tls_wipe_conn_slots_bang(conn);
        let m = tlsconnection_meta(conn);
        make_tlsconnection(
            -1,
            tlsconnection_client(conn),
            "",
            "",
            "",
            "",
            tls_seq_zero(),
            tls_seq_zero(),
            "",
            "",
            make_tlsconnmeta(
                None,
                tlsconnmeta_cipher(m),
                tlsconnmeta_alpn(m),
                tlsconnmeta_peer_cert(m),
                "",
                0,
                -1,
                0,
                tlsconnmeta_resumed(m),
                "",
                "",
                "",
                0,
                0,
                0,
                0,
                0,
                0
            )
        )
    }

    /// True when an acr-tls-scrub result holds no key, IV, secret, ticket or read-ahead and a retired fd and epoch.
    // local
    fn tls_scrubbed_p(c: TLSConnection) -> bool {
        let m = tlsconnection_meta(c);
        (
            (tlsconnection_fd(c) == -1) &&
            (
                (tlsconnmeta_epoch(m) == -1) &&
                (concat(tlsconnection_c_key(c), tlsconnection_c_iv(c), tlsconnection_s_key(c), tlsconnection_s_iv(c), tlsconnection_c_secret(c), tlsconnection_s_secret(c), tlsconnmeta_res_secret(m), tlsconnmeta_ticket(m), tlsconnmeta_rbuf(m)) == "")
            )
        )
    }

    /// Live client and server application traffic secrets and resumption secret, concatenated (for SecretBuf vaults).
    pub fn acr_tls_session_secrets(conn: TLSConnection) -> String {
        concat(tlsconnection_c_secret(conn), tlsconnection_s_secret(conn), tlsconnmeta_res_secret(tlsconnection_meta(conn)))
    }

    /// acr-tls-close, then return the scrubbed handle for the caller to rebind (the close result is not kept).
    // !caps: !io
    pub fn acr_tls_close_scrub(conn: TLSConnection) -> TLSConnection {
        let _c = acr_tls_close(conn);
        acr_tls_scrub(conn)
    }

    /// Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256), 4866 (TLS_AES_256_GCM_SHA384) or
    /// 4867 (TLS_CHACHA20_POLY1305_SHA256).
    pub fn acr_tls_cipher(conn: TLSConnection) -> i64 {
        tlsconnmeta_cipher(tlsconnection_meta(conn))
    }

    /// Negotiated ALPN protocol, or "" when none was agreed.
    pub fn acr_tls_alpn(conn: TLSConnection) -> String {
        tlsconnmeta_alpn(tlsconnection_meta(conn))
    }

    /// Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response.
    pub fn acr_tls_update_owed(conn: TLSConnection) -> bool {
        tls_update_owed(conn)
    }

    /// DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
    /// verified client certificate on an mTLS server connection, or "" when the peer sent none.
    pub fn acr_tls_peer_cert(conn: TLSConnection) -> String {
        tlsconnmeta_peer_cert(tlsconnection_meta(conn))
    }

    /// Whether this connection was resumed via RFC 8446 TLS 1.3 PSK (psk_dhe_ke).
    pub fn acr_tls_resumed(conn: TLSConnection) -> bool {
        tlsconnmeta_resumed(tlsconnection_meta(conn))
    }

    /// Latest serialized NewSessionTicket and its resumption secret, or "" if absent.
    /// Keep it in trusted confidential storage and reuse only via 'session-ticket.
    pub fn acr_tls_take_ticket(conn: TLSConnection) -> String {
        tlsconnmeta_ticket(tlsconnection_meta(conn))
    }

    /// Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn https_conn_actor<R>(fd: i64, cert_der: String, priv_seed: String, handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>, reaper: Pid<Tlshttpsreapermsg>) -> bool {
        acr_https_handle_conn(fd, cert_der, priv_seed, handler);
        {
            let me: Pid<Httpsworkermsg> = self_();
            send(reaper, cons(sym("closed"), cons(me, None)));
        }
        true
    }

    /// Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
    /// killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
    /// After 'stop it exits once every worker has finished.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn https_reaper<R>(cert_der: String, priv_seed: String, handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>, active: HashMap<Pid<Httpsworkermsg>, i64>, stopping: bool) -> bool {
        if (al_truthy(&(stopping)) && (active.len() == 0)) {
            true
        } else {
            let msg = recv();
            if (pairp(msg) && al_eq(head(msg), sym("accept"))) {
                let fd = nth(1, msg);
                let me: Pid<Tlshttpsreapermsg> = self_();
                let w: Pid<Httpsworkermsg> = spawn(
                    (|| {
                        https_conn_actor(fd, cert_der, priv_seed, handler, me)
                    }),
                    None
                );
                monitor(w);
                https_reaper(cert_der, priv_seed, handler, map_put(active, w, fd), stopping)
            } else if (pairp(msg) &&
                (al_eq(head(msg), sym("closed")) || al_eq(head(msg), sym("down"))) &&
                active.contains_key(nth(1, msg))) {
                if al_eq(head(msg), sym("down")) {
                    acr_tcp_close(active.get(nth(1, msg)));
                }
                https_reaper(cert_der, priv_seed, handler, map_del(active, nth(1, msg)), stopping)
            } else if al_eq(msg, sym("stop")) {
                https_reaper(cert_der, priv_seed, handler, active, true)
            } else {
                https_reaper(cert_der, priv_seed, handler, active, stopping)
            }
        }
    }

    /// Start HTTPS with a handler receiving :method, :path, :query and :body strings.
    /// The returned listener handle supplies the bound port and supports stop.
    // !caps: (!io !fs-ro !actors !e)
    pub fn acr_https_start<R>(port: i64, handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>, cert_der: String, priv_seed: String) -> HashMap<Symbol, i64> {
        let lr = acr_tcp_listen(port);
        if lr.is_none() {
            panic!("{}", "acr-https-start: cannot listen");
        } else {
            let lfd = head(lr);
            let actual_port = tail(lr);
            let parent = self_();
            let reaper = spawn(
                (|| {
                    https_reaper(cert_der, priv_seed, handler, HashMap::new(), None)
                }),
                None
            );
            let srv_pid = spawn(
                (|| {
                    send(parent, vec![sym("ready"), actual_port]);
                    acr_https_accept_loop(lfd, reaper)
                }),
                None
            );
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    panic!("{}", "acr-https-start timeout");
                }
                Some(__xar_m) => {
                    if (is_pair(__xar_m) && (head(__xar_m) == sym("ready")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) {
                        let p = head(tail(__xar_m));
                        HashMap::from([(sym("lfd"), lfd), (sym("port"), p)])
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Get HTTPS server port.
    pub fn acr_https_port(handle: HashMap<Symbol, i64>) -> i64 {
        handle.get(sym("port"))
    }

    /// Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper.
    // !caps: (!io !actors)
    pub fn acr_https_stop(handle: HashMap<Symbol, i64>) -> bool {
        acr_tcp_close(handle.get(sym("lfd")));
        true
    }

    /// Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
    /// Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
    /// Application Data records are tolerated, so an empty-record peer fails fast.
    // local
    // !caps: !io
    fn acr_https_read_req_loop(conn: TLSConnection, deadline: i64, acc: Httpacc, max_len: i64, rem_empty: i64) -> Option<(TLSConnection, String)> {
        if (httpacc_want(acc) == -2) {
            cons(conn, http_acc_bytes(acc))
        } else if ((httpacc_want(acc) >= 0) && (httpacc_total(acc) >= httpacc_want(acc))) {
            cons(
                conn,
                (&http_acc_bytes(acc)[0..httpacc_want(acc)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else {
            let rd = acr_tls_read(conn, tls_ms_left(deadline));
            if (rd.is_none() || al_eq(tail(rd), sym("eof"))) {
                None
            } else if (tail(rd).len() == 0) {
                if (rem_empty <= 0) {
                    None
                } else {
                    acr_https_read_req_loop(head(rd), deadline, acc, max_len, al_wrap((rem_empty - 1)))
                }
            } else {
                let next = http_acc_push(acc, tail(rd), max_len);
                if next.is_none() {
                    None
                } else {
                    acr_https_read_req_loop(head(rd), deadline, next, max_len, 16)
                }
            }
        }
    }

    /// Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn acr_https_handle_conn<R>(fd: i64, cert_der: String, priv_seed: String, handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>) -> bool {
        let conn = tls_server_hs(fd, tls_server_cfg(cert_der, priv_seed), tls_deadline(10000));
        if conn.is_none() {
            None
        } else {
            let rd = acr_https_read_req_loop(conn, tls_deadline(30000), http_acc_new(), 4194304, 16);
            if rd.is_none() {
                acr_tcp_close(tlsconnection_fd(conn))
            } else {
                let conn2 = head(rd);
                let resp_wire = build_http_resp(call_http_handler(handler, tail(rd)));
                let conn3 = acr_tls_write(conn2, resp_wire);
                if conn3.is_none() {
                    None
                } else {
                    acr_tls_close(conn3)
                }
            }
        }
    }

    /// Make an HTTPS GET request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
    // !caps: (!io !fs-ro)
    pub fn acr_https_get(host: String, port: i64, path: String) -> Option<String> {
        acr_https_request(host, port, "GET", path, "", 10000)
    }

    /// Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
    // !caps: (!io !fs-ro)
    pub fn acr_https_get_pinned(host: String, port: i64, path: String, expected_pub: String) -> Option<String> {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            acr_https_request_impl(host, port, "GET", path, "", expected_pub, 10000)
        }
    }

    /// Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity.
    // !caps: (!io !fs-ro)
    pub fn acr_https_get_ca(host: String, port: i64, path: String, ca_pem_or_path: String) -> Option<String> {
        acr_https_request_ca(host, port, host, "GET", path, "", ca_pem_or_path, 10000)
    }

    /// Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
    /// linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
    // local
    // !caps: !io
    fn acr_https_read_loop(conn: TLSConnection, deadline: i64, acc: Httpacc, max_len: i64, rem_empty: i64) -> Option<(TLSConnection, String)> {
        if ((httpacc_want(acc) >= 0) && (httpacc_total(acc) >= httpacc_want(acc))) {
            cons(conn, http_acc_bytes(acc))
        } else {
            let rd = acr_tls_read(conn, tls_ms_left(deadline));
            if rd.is_none() {
                None
            } else if al_eq(tail(rd), sym("eof")) {
                cons(head(rd), http_acc_bytes(acc))
            } else if (tail(rd).len() == 0) {
                if (rem_empty <= 0) {
                    None
                } else {
                    acr_https_read_loop(head(rd), deadline, acc, max_len, al_wrap((rem_empty - 1)))
                }
            } else {
                let next = http_acc_push(acc, tail(rd), max_len);
                if next.is_none() {
                    None
                } else {
                    acr_https_read_loop(head(rd), deadline, next, max_len, 16)
                }
            }
        }
    }

    /// Internal HTTPS request implementation: Ed25519 pubkey pinning, else system CA trust. timeout-ms bounds the
    /// whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
    // local
    // !caps: (!io !fs-ro)
    fn acr_https_request_impl(host: String, port: i64, method: String, path: String, body: String, pin_pub: String, timeout_ms: i64) -> Option<String> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        if (!(al_truthy(&(https_wire_atom_p(host))) &&
            al_truthy(&(https_wire_atom_p(method))) &&
            al_truthy(&(https_wire_atom_p(req_path))))) {
            None
        } else {
            let deadline = tls_deadline(timeout_ms);
            let conn = if (pin_pub.len() > 0) {
                acr_tls_connect_pinned(host, port, pin_pub, timeout_ms)
            } else {
                acr_tls_connect(host, port, timeout_ms)
            };
            acr_https_request_connection(conn, host, method, req_path, body, deadline)
        }
    }

    /// Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline.
    // local
    // !caps: !io
    fn acr_https_request_connection(conn: Option<TLSConnection>, host: String, method: String, path: String, body: String, deadline: i64) -> Option<String> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        if (conn.is_none() ||
            (!(al_truthy(&(https_wire_atom_p(host))) &&
                al_truthy(&(https_wire_atom_p(method))) &&
                al_truthy(&(https_wire_atom_p(req_path)))))) {
            if conn.is_none() {
                None
            } else {
                let _ = acr_tcp_close(tlsconnection_fd(conn));
                None
            }
        } else {
            let req = concat(method, " ", req_path, " HTTP/1.1\r\n", "Host: ", host, "\r\n", "Content-Length: ", number_to_string(body.len()), "\r\n", "Connection: close\r\n\r\n", body);
            let conn2 = acr_tls_write(conn, req);
            if conn2.is_none() {
                None
            } else {
                let rd_result = acr_https_read_loop(conn2, deadline, http_acc_new(), 4194304, 16);
                if rd_result.is_none() {
                    let _ = acr_tcp_close(tlsconnection_fd(conn2));
                    None
                } else {
                    let conn3 = head(rd_result);
                    let resp = tail(rd_result);
                    acr_tls_close(conn3);
                    let bs = find_http_body_start(resp, 0);
                    if (bs < 0) {
                        None
                    } else {
                        let cl = parse_http_content_length(resp, 0, bs, -2);
                        let got_body = (&resp[bs..resp.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                        if (cl == -1) {
                            None
                        } else if ((cl >= 0) && (!(got_body.len() == cl))) {
                            None
                        } else {
                            got_body
                        }
                    }
                }
            }
        }
    }

    /// Make an HTTPS request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
    /// Returns the verified response body or nil.
    // !caps: (!io !fs-ro)
    pub fn acr_https_request(host: String, port: i64, method: String, path: String, body: String, timeout_ms: i64) -> Option<String> {
        acr_https_request_impl(host, port, method, path, body, "", timeout_ms)
    }

    /// Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
    // !caps: (!io !fs-ro)
    pub fn acr_https_request_pinned(host: String, port: i64, method: String, path: String, body: String, expected_pub: String, timeout_ms: i64) -> Option<String> {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            acr_https_request_impl(host, port, method, path, body, expected_pub, timeout_ms)
        }
    }

    /// Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
    /// Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
    // !caps: (!io !fs-ro)
    pub fn acr_https_request_ca(host: String, port: i64, sni: String, method: String, path: String, body: String, ca_pem_or_path: String, timeout_ms: i64) -> Option<String> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        if (!(al_truthy(&(https_wire_atom_p(host))) &&
            al_truthy(&(https_wire_atom_p(sni))) &&
            al_truthy(&(https_wire_atom_p(method))) &&
            al_truthy(&(https_wire_atom_p(req_path))))) {
            None
        } else {
            let deadline = tls_deadline(timeout_ms);
            let pem = x509_load_ca_argument(ca_pem_or_path);
            acr_https_request_connection(tls_connect_impl(host, port, tls_client_cfg(sni, "", pem, true), timeout_ms), https_host_header(sni), method, req_path, body, deadline)
        }
    }

}

