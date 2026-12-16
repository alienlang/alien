// [Alien pure view (rust) | 119 fns, 3 structs | 0 effectful]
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

pub mod acr_quic_crypto {
    // export: cipher-aes-128-gcm, cipher-aes-256-gcm, cipher-chacha20-poly1305, group-x25519, group-x25519-mlkem768, kex-pq-flag, kex-pq-only-flag, kex-classic-flag, aes128-ecb-block, aes256-ecb-block, aes128-hp-mask, aes256-hp-mask, quic-hp-mask, quic-hp-mask-for, quic-aead-encrypt, quic-aead-decrypt, quic-aead-seal, quic-aead-open, quic-key-len, quic-packet-keys, quic-ku-secret, quic-next-app-secret, quic-aead-conf-limit, quic-aead-integ-limit, quic-hkdf-label, quic-suite-for-key, quic-secret-len-ok, quic-transcript-hash, unprotect-raw-any-for, qslotkeys, make-qslotkeys, qslotkeys-cipher, qslotkeys-sec-slot, qslotkeys-key-slot, qslotkeys-iv, qslotkeys-hp-slot, quic-slot-keys-from-secret, quic-slot-ku-next!, quic-slot-aead-seal, quic-slot-aead-open, quic-slot-aes128-hp, quic-slot-aes256-hp, quic-slot-aes128-hp-into, quic-slot-aes256-hp-into, quic-slot-aes128-hp-mask5, quic-slot-keys-wipe!, unmaskedshort, make-unmaskedshort, unmaskedshort-pn, unmaskedshort-hdr, unmaskedshort-ct-off, unmaskedshort-b0, unmask-short-cipher, open-short-unmasked, unmask-short-slot-cipher, open-short-slot-unmasked, protect-short-slot-cipher, protect-short-raw, protect-long-raw, unprotect-raw, unprotect-raw-any, protect-short-cipher, protect-long-cipher, unprotect-cipher, quic-hybrid-client-share, quic-srv-kex, quic-cli-kex, quic-build-ch, quic-ed25519-cert, quic-mldsa-cert, quic-mldsa-id-blob, quic-id-mldsa-level, quic-server-cert, quic-server-scheme, quic-server-cv, tlschparsed, make-tlschparsed, tlschparsed-session-id, tlschparsed-cipher, tlschparsed-peer-pub, tlschparsed-alpn, tlschparsed-tp, tlschparsed-err, tls-build-ch, tls-parse-ch, tls-build-sh, tls-parse-sh, tls-build-ee, tls-parse-ee, tls-build-cert, tls-parse-cert, tls-build-cv, tls-parse-cv, sig-ed25519, sig-mldsa-for-key, tls-parse-cert-key, tls-build-cv-scheme, tls-ch-sig-offered, quic-cv-verify

    use acr_tls as tls;

    use acr_tls_crypto as tc;

    use acr_tls_asn1 as asn1;

    use acr_tls_pqc as tpq;

    use acr_quic_wire as w;

    use result as res;

    use crypto_mlkem as kem;

    use crypto_aes_ct as aesct;

    use x509_pqc as pqc;

    /// RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301).
    pub fn cipher_aes_128_gcm() -> i64 {
        4865
    }

    /// RFC 8446 TLS_AES_256_GCM_SHA384 (0x1302): AES-256-GCM packets under the SHA-384 key schedule (48-byte secrets).
    pub fn cipher_aes_256_gcm() -> i64 {
        4866
    }

    /// RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303).
    pub fn cipher_chacha20_poly1305() -> i64 {
        4867
    }

    /// TLS 1.3 NamedGroup x25519 (0x001d).
    pub fn group_x25519() -> i64 {
        29
    }

    /// TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC): ML-KEM-768 share first, then X25519.
    pub fn group_x25519_mlkem768() -> i64 {
        4588
    }

    /// Preference bit OR-ed into cipher-pref: the client offers X25519MLKEM768 and X25519 key shares.
    pub fn kex_pq_flag() -> i64 {
        65536
    }

    /// Preference bit: the client offers only X25519MLKEM768 and the server accepts only X25519MLKEM768.
    pub fn kex_pq_only_flag() -> i64 {
        262144
    }

    /// Preference bit: X25519 only (the client offers X25519 alone, the server ignores hybrid shares).
    pub fn kex_classic_flag() -> i64 {
        131072
    }

    /// Cipher suite part of a combined cipher/key-exchange preference (0 = any).
    // local
    fn pref_cipher(pref: i64) -> i64 {
        (pref & 65535)
    }

    /// True when the preference is restricted to X25519.
    // local
    fn pref_classic(pref: i64) -> bool {
        ((pref & 131072) == 131072)
    }

    /// True when the preference is restricted to X25519MLKEM768 (and not overridden by the classic bit).
    // local
    fn pref_pq_only(pref: i64) -> bool {
        ((!al_truthy(&(pref_classic(pref)))) && ((pref & 262144) == 262144))
    }

    /// True when a client with this preference offers an X25519MLKEM768 key share.
    // local
    fn pref_offer_pq(pref: i64) -> bool {
        if (!al_truthy(&(pref_classic(pref)))) {
            al_or(pref_pq_only(pref), || ((pref & 65536) == 65536))
        } else {
            None
        }
    }

    /// Encode low 16 bits of v big-endian.
    // local
    fn u16be(v: i64) -> String {
        concat(w::b1((v >> 8)), w::b1(v))
    }

    /// Encode low 24 bits of v big-endian.
    // local
    fn u24be(v: i64) -> String {
        concat(w::b1((v >> 16)), w::b1((v >> 8)), w::b1(v))
    }

    /// Read big-endian 16-bit integer at offset i.
    // local
    fn rd16(s: String, i: i64) -> i64 {
        (al_wrap((al_at(s, i) << 8)) | al_at(s, al_wrap((i + 1))))
    }

    /// Length-prefixed 16-bit TLS vector.
    // local
    fn vec16(s: String) -> String {
        concat(u16be(s.len()), s)
    }

    /// Length-prefixed 24-bit TLS vector.
    // local
    fn vec24(s: String) -> String {
        concat(u24be(s.len()), s)
    }

    /// Length-prefixed TLS extension (2-byte type, 2-byte length, body).
    // local
    fn tls_ext(etype: i64, body: String) -> String {
        concat(u16be(etype), vec16(body))
    }

    /// AES-128 single block on the bytes-aes128-ecb-block builtin (AES-NI / AArch64 AESE, constant-time portable
    /// fallback under ALIEN_NO_HW_AEAD=1); other key or block lengths are fatal.
    pub fn aes128_ecb_block(key: String, block: String) -> String {
        if ((!(key.len() == 16)) || (!(block.len() == 16))) {
            panic!("{}", "acr_quic_crypto: AES-128-ECB requires 16-byte key and block");
        } else {
            bytes_aes128_ecb_block(key, block)
        }
    }

    /// AES-256 single block on the constant-time bitsliced crypto_aes_ct (no table lookups, no secret
    /// branches); other key or block lengths are fatal.
    pub fn aes256_ecb_block(key: String, block: String) -> String {
        if ((!(key.len() == 32)) || (!(block.len() == 16))) {
            panic!("{}", "acr_quic_crypto: AES-256-ECB requires 32-byte key and 16-byte block");
        } else {
            aesct::aes256_ct_block(key, block)
        }
    }

    /// RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes).
    pub fn aes128_hp_mask(hp: String, sample: String) -> String {
        (&(aes128_ecb_block(hp, sample))[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }

    /// RFC 9001 Section 5.4.3 AES-256-ECB header protection mask (5 bytes).
    pub fn aes256_hp_mask(hp: String, sample: String) -> String {
        (&(aes256_ecb_block(hp, sample))[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }

    /// Legacy key-length cipher inference used by callers without an explicit suite: 16 B is AES-128-GCM,
    /// anything else ChaCha20-Poly1305 (whose helpers reject non-32-byte keys).
    // local
    fn cipher_for_key(key: String) -> i64 {
        if (key.len() == 16) {
            cipher_aes_128_gcm()
        } else {
            cipher_chacha20_poly1305()
        }
    }

    /// Packet protection key length of a suite: 16 bytes for AES-128-GCM, 32 for AES-256-GCM and ChaCha20.
    pub fn quic_key_len(cipher: i64) -> i64 {
        if (cipher == cipher_aes_128_gcm()) {
            16
        } else {
            32
        }
    }

    /// Header protection mask for an explicit suite: AES-128-ECB, AES-256-ECB or the RFC 9001 Section 5.4.4
    /// ChaCha20 block; an unknown suite is fatal.
    pub fn quic_hp_mask_for(cipher: i64, hp: String, sample: String) -> String {
        if (cipher == cipher_aes_128_gcm()) {
            aes128_hp_mask(hp, sample)
        } else if (cipher == cipher_aes_256_gcm()) {
            aes256_hp_mask(hp, sample)
        } else if (cipher == cipher_chacha20_poly1305()) {
            w::hp_mask(hp, sample)
        } else {
            panic!("{}", "acr_quic_crypto: unsupported header protection suite");
        }
    }

    /// AEAD seal for an explicit suite on the hardware builtins, returning ciphertext || 16-byte tag; bad key or
    /// nonce lengths and unknown suites are fatal.
    pub fn quic_aead_seal(cipher: i64, key: String, nonce: String, aad: String, pt: String) -> String {
        if (cipher == cipher_aes_128_gcm()) {
            tls::aes128_gcm_encrypt(key, nonce, aad, pt)
        } else if (cipher == cipher_chacha20_poly1305()) {
            tls::aead_encrypt(key, nonce, aad, pt)
        } else if ((cipher == cipher_aes_256_gcm()) && (key.len() == 32) && (nonce.len() == 12)) {
            bytes_aes256_gcm_seal(key, nonce, aad, pt)
        } else {
            panic!("{}", "acr_quic_crypto: unsupported AEAD suite or bad key/nonce length");
        }
    }

    /// AEAD open for an explicit suite: the plaintext, or nil on authentication failure, malformed input or an
    /// unknown suite (the full tag is checked before any plaintext is released).
    pub fn quic_aead_open(cipher: i64, key: String, nonce: String, aad: String, ct: String) -> Option<String> {
        if (cipher == cipher_aes_128_gcm()) {
            tls::aes128_gcm_decrypt(key, nonce, aad, ct)
        } else if (cipher == cipher_chacha20_poly1305()) {
            tls::aead_decrypt(key, nonce, aad, ct)
        } else if ((cipher == cipher_aes_256_gcm()) &&
            (key.len() == 32) &&
            (nonce.len() == 12) &&
            (ct.len() >= 16)) {
            bytes_aes256_gcm_open(key, nonce, aad, ct)
        } else {
            None
        }
    }

    /// Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20.
    pub fn quic_hp_mask(hp: String, sample: String) -> String {
        quic_hp_mask_for(cipher_for_key(hp), hp, sample)
    }

    /// Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
    pub fn quic_aead_encrypt(key: String, nonce: String, aad: String, pt: String) -> String {
        quic_aead_seal(cipher_for_key(key), key, nonce, aad, pt)
    }

    /// Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
    pub fn quic_aead_decrypt(key: String, nonce: String, aad: String, ct: String) -> Option<String> {
        quic_aead_open(cipher_for_key(key), key, nonce, aad, ct)
    }

    /// HKDF-Expand-Label(secret, label, "", n) under the hash the secret came from: HKDF-SHA384 for a 48-byte
    /// TLS_AES_256_GCM_SHA384 traffic secret, HKDF-SHA256 for any other (RFC 9001 Section 5.1).
    pub fn quic_hkdf_label(secret: String, label: String, n: i64) -> String {
        tc::hkdf_expand_label_h((if (secret.len() == 48) { 48 } else { 32 }), secret, label, "", n)
    }

    /// True when secret has a 1-RTT traffic secret length this stack derives: 32 (SHA-256 suites) or 48 (SHA-384).
    pub fn quic_secret_len_ok(secret: String) -> bool {
        ((secret.len() == 32) || (secret.len() == 48))
    }

    /// TLS 1.3 Transcript-Hash of msgs under the suite's hash (SHA-384 for TLS_AES_256_GCM_SHA384, else SHA-256).
    pub fn quic_transcript_hash(cipher: i64, msgs: String) -> String {
        tc::tls_th(cipher, msgs)
    }

    /// Zero-GC-residue 1-RTT packet protection key set backed by non-moving SecretSlots (zero !ffi needed).
    pub struct QSlotKeys {
        pub cipher: i64,
        pub sec_slot: i64,
        pub key_slot: i64,
        pub iv: String,
        pub hp_slot: i64,
    }

    pub fn make_qslotkeys(cipher: i64, sec_slot: i64, key_slot: i64, iv: String, hp_slot: i64) -> QSlotKeys {
        QSlotKeys { cipher, sec_slot, key_slot, iv, hp_slot }
    }

    /// RFC 8446 / 9001 HkdfLabel wire encoding for secret-slot-hkdf-expand / -iv12.
    // local
    fn quic_slot_hkdf_info(out_len: i64, label: String) -> String {
        let full = concat("tls13 ", label);
        concat(bytes_byte(((out_len >> 8) & 255)), bytes_byte((out_len & 255)), bytes_byte(full.len()), full, bytes_byte(0))
    }

    /// SecretSlot AEAD alg ID matching a QUIC TLS 1.3 cipher suite.
    // local
    fn quic_slot_alg(cipher: i64) -> i64 {
        if (cipher == cipher_aes_128_gcm()) {
            1
        } else if (cipher == cipher_aes_256_gcm()) {
            2
        } else {
            3
        }
    }

    /// Derive 1-RTT QSlotKeys (sec-slot, key-slot, 12-B iv, hp-slot) directly into non-moving SecretSlots.
    pub fn quic_slot_keys_from_secret(cipher: i64, secret: String) -> QSlotKeys {
        let halg = (if (secret.len() == 48) { 2 } else { 1 });
        let kl = quic_key_len(cipher);
        let ss = secret_slot_from_bytes(secret);
        let ks = secret_slot_hkdf_expand(halg, ss, quic_slot_hkdf_info(kl, "quic key"), kl);
        let iv = secret_slot_hkdf_iv12(halg, ss, quic_slot_hkdf_info(12, "quic iv"));
        let hs = secret_slot_hkdf_expand(halg, ss, quic_slot_hkdf_info(kl, "quic hp"), kl);
        make_qslotkeys(cipher, ss, ks, iv, hs)
    }

    /// RFC 9001 Section 6.1 Key Update directly SecretSlot -> SecretSlot; wipes previous sec-slot and key-slot.
    pub fn quic_slot_ku_next_bang(sk: QSlotKeys) -> QSlotKeys {
        let cipher = qslotkeys_cipher(sk);
        let old_ss = qslotkeys_sec_slot(sk);
        let old_ks = qslotkeys_key_slot(sk);
        let hl = (if (cipher == cipher_aes_256_gcm()) { 48 } else { 32 });
        let halg = (if (hl == 48) { 2 } else { 1 });
        let kl = quic_key_len(cipher);
        let nss = secret_slot_hkdf_expand(halg, old_ss, quic_slot_hkdf_info(hl, "quic ku"), hl);
        let nks = secret_slot_hkdf_expand(halg, nss, quic_slot_hkdf_info(kl, "quic key"), kl);
        let niv = secret_slot_hkdf_iv12(halg, nss, quic_slot_hkdf_info(12, "quic iv"));
        let _w1 = (if (old_ks > 0) { secret_slot_wipe_bang(old_ks) } else { None });
        let _w2 = (if (old_ss > 0) { secret_slot_wipe_bang(old_ss) } else { None });
        make_qslotkeys(cipher, nss, nks, niv, qslotkeys_hp_slot(sk))
    }

    /// Seal a QUIC packet payload reading the AEAD key directly from QSlotKeys (zero GC key copy).
    pub fn quic_slot_aead_seal(sk: QSlotKeys, nonce: String, aad: String, pt: String) -> String {
        secret_slot_aead_seal(quic_slot_alg(qslotkeys_cipher(sk)), qslotkeys_key_slot(sk), nonce, aad, pt)
    }

    /// Open a QUIC packet payload reading the AEAD key directly from QSlotKeys; nil on auth failure.
    pub fn quic_slot_aead_open(sk: QSlotKeys, nonce: String, aad: String, ct: String) -> Option<String> {
        secret_slot_aead_open(quic_slot_alg(qslotkeys_cipher(sk)), qslotkeys_key_slot(sk), nonce, aad, ct)
    }

    /// Compute 5-byte AES-128-ECB QUIC header protection mask directly from QSlotKeys hp-slot.
    pub fn quic_slot_aes128_hp(sk: QSlotKeys, sample: String) -> String {
        (&(secret_slot_aes128_ecb(qslotkeys_hp_slot(sk), sample))[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }

    /// Compute 5-byte AES-256-ECB QUIC header protection mask directly from QSlotKeys hp-slot.
    pub fn quic_slot_aes256_hp(sk: QSlotKeys, sample: String) -> String {
        (&(secret_slot_aes256_ecb(qslotkeys_hp_slot(sk), sample))[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }

    /// Zero-allocation 40-bit QUIC header protection mask fixnum from `pkt[off..off+16)` via AES-128-ECB hp-slot.
    pub fn quic_slot_aes128_hp_mask5(sk: QSlotKeys, pkt: String, off: i64) -> i64 {
        secret_slot_aes128_hp_mask5(qslotkeys_hp_slot(sk), pkt, off)
    }

    /// Zero-allocation FBIP 5-byte AES-128-ECB QUIC header protection mask into `dst[0..5)`.
    // !unique: dst: !u8-vec, -> !u8-vec
    pub fn quic_slot_aes128_hp_into(sk: QSlotKeys, dst: Vec<u8>, sample: Vec<u8>) -> Vec<u8> {
        secret_slot_aes128_ecb_into(dst, qslotkeys_hp_slot(sk), sample, 5)
    }

    /// Zero-allocation FBIP 5-byte AES-256-ECB QUIC header protection mask into `dst[0..5)`.
    // !unique: dst: !u8-vec, -> !u8-vec
    pub fn quic_slot_aes256_hp_into(sk: QSlotKeys, dst: Vec<u8>, sample: Vec<u8>) -> Vec<u8> {
        secret_slot_aes256_ecb_into(dst, qslotkeys_hp_slot(sk), sample, 5)
    }

    /// Deterministically zeroize (store-rel + fence) all SecretSlots in QSlotKeys.
    pub fn quic_slot_keys_wipe_bang(sk: QSlotKeys) -> bool {
        let _1 = if (qslotkeys_key_slot(sk) > 0) {
            secret_slot_wipe_bang(qslotkeys_key_slot(sk))
        } else {
            None
        };
        let _2 = if (qslotkeys_sec_slot(sk) > 0) {
            secret_slot_wipe_bang(qslotkeys_sec_slot(sk))
        } else {
            None
        };
        let _3 = (if (qslotkeys_hp_slot(sk) > 0) { secret_slot_wipe_bang(qslotkeys_hp_slot(sk)) } else { None });
        true
    }

    /// Packet protection suite for keys of key's length negotiated as cipher: a 16-byte key is AES-128-GCM (Initial
    /// keys are always AES-128-GCM), a 32-byte key AES-256-GCM when that suite was negotiated, else ChaCha20-Poly1305.
    pub fn quic_suite_for_key(cipher: i64, key: String) -> i64 {
        if (key.len() == 16) {
            cipher_aes_128_gcm()
        } else if (cipher == cipher_aes_256_gcm()) {
            cipher_aes_256_gcm()
        } else {
            cipher_chacha20_poly1305()
        }
    }

    /// RFC 9001 Section 5.1 packet protection material (key iv hp) from a traffic secret; a 48-byte SHA-384 secret
    /// (TLS_AES_256_GCM_SHA384) uses HKDF-SHA384, any other the SHA-256 HKDF-Expand-Label schedule.
    pub fn quic_packet_keys(cipher: i64, secret: String) -> Vec<String> {
        let n = quic_key_len(cipher);
        vec![
            quic_hkdf_label(secret, "quic key", n),
            quic_hkdf_label(secret, "quic iv", 12),
            quic_hkdf_label(secret, "quic hp", n)
        ]
    }

    /// RFC 9001 Section 6.1 next-generation traffic secret of the same length and hash as secret (32-byte SHA-256 or
    /// 48-byte SHA-384); the header protection key is never updated.
    pub fn quic_ku_secret(secret: String) -> String {
        quic_hkdf_label(secret, "quic ku", (if (secret.len() == 48) { 48 } else { 32 }))
    }

    /// Alias of quic-ku-secret: RFC 9001 Section 6.1 next-generation 1-RTT application traffic secret.
    pub fn quic_next_app_secret(secret: String) -> String {
        quic_ku_secret(secret)
    }

    /// RFC 9001 Section 6.6 AEAD confidentiality packet-count limit per key phase (2^23 for AES-GCM, 2^53 cap for ChaCha20).
    pub fn quic_aead_conf_limit(cipher: i64) -> i64 {
        if (cipher == cipher_chacha20_poly1305()) {
            9007199254740991
        } else {
            8388608
        }
    }

    /// RFC 9001 Section 6.6 AEAD integrity failed-packet limit per connection (2^52 for AES-GCM, 2^36 for ChaCha20).
    pub fn quic_aead_integ_limit(cipher: i64) -> i64 {
        if (cipher == cipher_chacha20_poly1305()) {
            68719476736
        } else {
            4503599627370496
        }
    }

    /// Unmasked 1-RTT short header ready for AEAD verification under current, previous, or next-generation keys.
    pub struct UnmaskedShort {
        pub pn: i64,
        pub hdr: String,
        pub ct_off: i64,
        pub b0: i64,
    }

    pub fn make_unmaskedshort(pn: i64, hdr: String, ct_off: i64, b0: i64) -> UnmaskedShort {
        UnmaskedShort { pn, hdr, ct_off, b0 }
    }

    /// Remove RFC 9001 header protection from a 1-RTT short header once (hp key never rotates across key updates).
    pub fn unmask_short_cipher(cipher: i64, pkt: String, pnoff: i64, end: i64, hp: String, largest: i64) -> Option<UnmaskedShort> {
        let klen = quic_key_len(cipher);
        if ((!((cipher == cipher_aes_128_gcm()) ||
                (cipher == cipher_aes_256_gcm()) ||
                (cipher == cipher_chacha20_poly1305()))) ||
            (!(hp.len() == klen)) ||
            (pnoff < 1) ||
            (end > pkt.len()) ||
            (end < 20) ||
            (pnoff > al_wrap((end - 20))) ||
            (!((al_at(pkt, 0) & 128) == 0))) {
            None
        } else {
            let mask = quic_hp_mask_for(cipher, hp, (&pkt[al_wrap((pnoff + 4))..al_wrap((pnoff + 20))] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let b0 = (al_at(pkt, 0) ^ (al_at(mask, 0) & 31));
            let pnlen = al_wrap(((b0 & 3) + 1));
            let pnraw = w::xor_bytes(
                (&pkt[pnoff..al_wrap((pnoff + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&mask[1..al_wrap((1 + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            );
            let pn = w::pn_decode(largest, w::be_int(pnraw, 0, pnraw.len(), 0), al_wrap((8 * pnlen)));
            let hdr = concat(w::b1(b0), (&pkt[1..pnoff] /* approximate: byte-string sub, panics off a UTF-8 boundary */), pnraw);
            make_unmaskedshort(pn, hdr, al_wrap((pnoff + pnlen)), b0)
        }
    }

    /// Authenticate and decrypt a previously unmasked 1-RTT short header packet with candidate (key, iv).
    pub fn open_short_unmasked(cipher: i64, pkt: String, u: UnmaskedShort, end: i64, key: String, iv: String) -> Option<String> {
        let klen = quic_key_len(cipher);
        if ((!(key.len() == klen)) || (!(iv.len() == 12))) {
            None
        } else {
            quic_aead_open(cipher, key, w::pn_nonce(iv, unmaskedshort_pn(u)), unmaskedshort_hdr(u), (&pkt[unmaskedshort_ct_off(u)..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        }
    }

    /// Compute 5-byte QUIC HP mask using hp-slot (AES-128-ECB inside SecretSlot) when hp-slot > 0, else hp bytes.
    // local
    fn hp_mask_slot_or_bytes(cipher: i64, hp_slot: i64, hp: String, sample: String) -> Option<String> {
        if ((cipher == cipher_aes_128_gcm()) && (hp_slot > 0) && al_truthy(&(secret_slot_live_p(hp_slot)))) {
            (&(secret_slot_aes128_ecb(hp_slot, sample))[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else if ((cipher == cipher_aes_256_gcm()) && (hp_slot > 0) && al_truthy(&(secret_slot_live_p(hp_slot)))) {
            (&(secret_slot_aes256_ecb(hp_slot, sample))[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else if (hp.len() == quic_key_len(cipher)) {
            quic_hp_mask_for(cipher, hp, sample)
        } else {
            None
        }
    }

    /// Remove RFC 9001 header protection from a 1-RTT short header using SecretSlot hp-slot (AES-128/256) or hp bytes.
    pub fn unmask_short_slot_cipher(cipher: i64, pkt: String, pnoff: i64, end: i64, hp_slot: i64, hp: String, largest: i64) -> Option<UnmaskedShort> {
        if ((!((cipher == cipher_aes_128_gcm()) ||
                (cipher == cipher_aes_256_gcm()) ||
                (cipher == cipher_chacha20_poly1305()))) ||
            (pnoff < 1) ||
            (end > pkt.len()) ||
            (end < 20) ||
            (pnoff > al_wrap((end - 20))) ||
            (!((al_at(pkt, 0) & 128) == 0))) {
            None
        } else if ((cipher == cipher_aes_128_gcm()) && (hp_slot > 0) && al_truthy(&(secret_slot_live_p(hp_slot)))) {
            let m5 = secret_slot_aes128_hp_mask5(hp_slot, pkt, al_wrap((pnoff + 4)));
            let b0 = (al_at(pkt, 0) ^ (m5 & 31));
            let pnlen = al_wrap(((b0 & 3) + 1));
            let p0 = (al_at(pkt, pnoff) ^ ((m5 >> 8) & 255));
            let p1 = (if (pnlen >= 2) { (al_at(pkt, al_wrap((pnoff + 1))) ^ ((m5 >> 16) & 255)) } else { 0 });
            let p2 = (if (pnlen >= 3) { (al_at(pkt, al_wrap((pnoff + 2))) ^ ((m5 >> 24) & 255)) } else { 0 });
            let p3 = (if (pnlen >= 4) { (al_at(pkt, al_wrap((pnoff + 3))) ^ ((m5 >> 32) & 255)) } else { 0 });
            let pnraw = (if (pnlen == 1) { w::b1(p0) } else { (if (pnlen == 2) { concat(w::b1(p0), w::b1(p1)) } else { (if (pnlen == 3) { concat(w::b1(p0), w::b1(p1), w::b1(p2)) } else { concat(w::b1(p0), w::b1(p1), w::b1(p2), w::b1(p3)) }) }) });
            let pn_be = (if (pnlen == 1) { p0 } else { (if (pnlen == 2) { (al_wrap((p0 << 8)) | p1) } else { (if (pnlen == 3) { (al_wrap((p0 << 16)) | (al_wrap((p1 << 8)) | p2)) } else { (al_wrap((p0 << 24)) | (al_wrap((p1 << 16)) | (al_wrap((p2 << 8)) | p3))) }) }) });
            let pn = w::pn_decode(largest, pn_be, al_wrap((8 * pnlen)));
            let hdr = concat(w::b1(b0), (&pkt[1..pnoff] /* approximate: byte-string sub, panics off a UTF-8 boundary */), pnraw);
            make_unmaskedshort(pn, hdr, al_wrap((pnoff + pnlen)), b0)
        } else {
            let mask = hp_mask_slot_or_bytes(cipher, hp_slot, hp, (&pkt[al_wrap((pnoff + 4))..al_wrap((pnoff + 20))] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if mask.is_none() {
                None
            } else {
                let b0 = (al_at(pkt, 0) ^ (al_at(mask, 0) & 31));
                let pnlen = al_wrap(((b0 & 3) + 1));
                let pnraw = w::xor_bytes(
                    (&pkt[pnoff..al_wrap((pnoff + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    (&mask[1..al_wrap((1 + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                );
                let pn = w::pn_decode(largest, w::be_int(pnraw, 0, pnraw.len(), 0), al_wrap((8 * pnlen)));
                let hdr = concat(w::b1(b0), (&pkt[1..pnoff] /* approximate: byte-string sub, panics off a UTF-8 boundary */), pnraw);
                make_unmaskedshort(pn, hdr, al_wrap((pnoff + pnlen)), b0)
            }
        }
    }

    /// Authenticate and decrypt a previously unmasked 1-RTT packet reading the AEAD key directly from key-slot.
    pub fn open_short_slot_unmasked(cipher: i64, pkt: String, u: UnmaskedShort, end: i64, key_slot: i64, iv: String) -> Option<String> {
        if ((key_slot <= 0) || (!al_truthy(&(secret_slot_live_p(key_slot)))) || (!(iv.len() == 12))) {
            None
        } else {
            secret_slot_aead_open(
                quic_slot_alg(cipher),
                key_slot,
                w::pn_nonce(iv, unmaskedshort_pn(u)),
                unmaskedshort_hdr(u),
                (&pkt[unmaskedshort_ct_off(u)..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        }
    }

    /// Build a protected 1-RTT short header packet reading the AEAD key directly from key-slot (and AES-128 HP
    /// from hp-slot when > 0), with zero GC-heap AEAD key copy.
    pub fn protect_short_slot_cipher(cipher: i64, phase: i64, dcid: String, pn: i64, largest_acked: i64, payload: String, key_slot: i64, iv: String, hp_slot: i64, hp: String) -> String {
        let pnlen = w::pn_encode_len(pn, largest_acked);
        let hdr = concat(w::b1((64 | (al_wrap(((phase & 1) << 2)) | al_wrap((pnlen - 1))))), dcid, w::pn_bytes(pn, pnlen));
        let pnoff = al_wrap((1 + dcid.len()));
        let pl = w::pad_min(payload, al_wrap((4 - pnlen)));
        let ct = secret_slot_aead_seal(quic_slot_alg(cipher), key_slot, w::pn_nonce(iv, pn), hdr, pl);
        let soff = al_wrap((4 - pnlen));
        let mask = hp_mask_slot_or_bytes(cipher, hp_slot, hp, (&ct[soff..al_wrap((soff + 16))] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if mask.is_none() {
            ""
        } else {
            let b0 = (al_at(hdr, 0) ^ (al_at(mask, 0) & 31));
            let pnm = w::xor_bytes(
                (&hdr[pnoff..al_wrap((pnoff + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&mask[1..al_wrap((1 + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            );
            concat(w::b1(b0), (&hdr[1..pnoff] /* approximate: byte-string sub, panics off a UTF-8 boundary */), pnm, ct)
        }
    }

    /// Encrypt payload under hdr and apply RFC 9001 header protection with an explicit suite.
    // local
    fn protect_raw(cipher: i64, hdr: String, pnoff: i64, pnlen: i64, pn: i64, payload: String, key: String, iv: String, hp: String, long: bool) -> String {
        let ct = quic_aead_seal(cipher, key, w::pn_nonce(iv, pn), hdr, payload);
        let soff = al_wrap((4 - pnlen));
        let mask = quic_hp_mask_for(cipher, hp, (&ct[soff..al_wrap((soff + 16))] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let b0 = (al_at(hdr, 0) ^ (al_at(mask, 0) & (if al_truthy(&(long)) { 15 } else { 31 })));
        let pnm = w::xor_bytes(
            (&hdr[pnoff..al_wrap((pnoff + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            (&mask[1..al_wrap((1 + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        );
        concat(w::b1(b0), (&hdr[1..pnoff] /* approximate: byte-string sub, panics off a UTF-8 boundary */), pnm, ct)
    }

    /// Build a protected 1-RTT short header packet for an explicit suite; phase is the RFC 9001 Section 6
    /// Key Phase bit (0 or 1).
    pub fn protect_short_cipher(cipher: i64, phase: i64, dcid: String, pn: i64, largest_acked: i64, payload: String, key: String, iv: String, hp: String) -> String {
        let pnlen = w::pn_encode_len(pn, largest_acked);
        let hdr = concat(w::b1((64 | (al_wrap(((phase & 1) << 2)) | al_wrap((pnlen - 1))))), dcid, w::pn_bytes(pn, pnlen));
        protect_raw(cipher, hdr, al_wrap((1 + dcid.len())), pnlen, pn, w::pad_min(payload, al_wrap((4 - pnlen))), key, iv, hp, None)
    }

    /// Build a protected 1-RTT short header packet (Key Phase 0, suite inferred from the key length).
    pub fn protect_short_raw(dcid: String, pn: i64, largest_acked: i64, payload: String, key: String, iv: String, hp: String) -> String {
        protect_short_cipher(cipher_for_key(key), 0, dcid, pn, largest_acked, payload, key, iv, hp)
    }

    /// Build a protected long header packet (ptype 0 Initial, 2 Handshake) for an explicit suite.
    pub fn protect_long_cipher(cipher: i64, ptype: i64, dcid: String, scid: String, token: String, pn: i64, largest_acked: i64, payload: String, key: String, iv: String, hp: String) -> String {
        let pnlen = w::pn_encode_len(pn, largest_acked);
        let pl = w::pad_min(payload, al_wrap((4 - pnlen)));
        let h0 = concat(w::b1((192 | (al_wrap((ptype << 4)) | al_wrap((pnlen - 1))))), w::be32(1), w::b1(dcid.len()), dcid, w::b1(scid.len()), scid, (if (ptype == 0) { concat(w::vlq(token.len()), token) } else { "" }));
        let lenv = w::vlq(al_wrap((pnlen + al_wrap((pl.len() + 16)))));
        let hdr = concat(h0, lenv, w::pn_bytes(pn, pnlen));
        protect_raw(cipher, hdr, al_wrap((h0.len() + lenv.len())), pnlen, pn, pl, key, iv, hp, true)
    }

    /// Build a protected long header packet (suite inferred from the key length).
    pub fn protect_long_raw(ptype: i64, dcid: String, scid: String, token: String, pn: i64, largest_acked: i64, payload: String, key: String, iv: String, hp: String) -> String {
        protect_long_cipher(cipher_for_key(key), ptype, dcid, scid, token, pn, largest_acked, payload, key, iv, hp)
    }

    /// True when cipher is a supported QUIC suite, key/hp/iv lengths match it, the header form bit of pkt
    /// matches long, and pnoff/end bound a sample-sized protected region inside pkt (fail closed otherwise).
    // local
    fn unprotect_args_ok(cipher: i64, pkt: String, pnoff: i64, end: i64, long: bool, key: String, iv: String, hp: String) -> bool {
        let klen = quic_key_len(cipher);
        (
            (
                (cipher == cipher_aes_128_gcm()) ||
                ((cipher == cipher_aes_256_gcm()) || (cipher == cipher_chacha20_poly1305()))
            ) &&
            (
                (key.len() == klen) &&
                (
                    (hp.len() == klen) &&
                    (
                        (iv.len() == 12) &&
                        (
                            (pnoff >= 1) &&
                            (
                                (end <= pkt.len()) &&
                                (
                                    (end >= 20) &&
                                    ((pnoff <= al_wrap((end - 20))) && al_eq(long, (!((al_at(pkt, 0) & 128) == 0))))
                                )
                            )
                        )
                    )
                )
            )
        )
    }

    /// Remove header protection and authenticate pkt for an explicit suite as (pn . (plaintext . first-byte)), or
    /// nil; a short header Key Phase of 1 is accepted only when kp-ok, reserved bits are left to the caller.
    // local
    fn unprotect_core(cipher: i64, pkt: String, pnoff: i64, end: i64, long: bool, key: String, iv: String, hp: String, largest: i64, kp_ok: bool) -> Option<(i64, (String, i64))> {
        if (!(al_truthy(&(unprotect_args_ok(cipher, pkt, pnoff, end, long, key, iv, hp))))) {
            None
        } else {
            let mask = quic_hp_mask_for(cipher, hp, (&pkt[al_wrap((pnoff + 4))..al_wrap((pnoff + 20))] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let b0 = (al_at(pkt, 0) ^ (al_at(mask, 0) & (if al_truthy(&(long)) { 15 } else { 31 })));
            let pnlen = al_wrap(((b0 & 3) + 1));
            let pnraw = w::xor_bytes(
                (&pkt[pnoff..al_wrap((pnoff + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&mask[1..al_wrap((1 + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            );
            let pn = w::pn_decode(largest, w::be_int(pnraw, 0, pnraw.len(), 0), al_wrap((8 * pnlen)));
            if ((!al_truthy(&(long))) && (!al_truthy(&(kp_ok))) && ((b0 & 4) == 4)) {
                None
            } else {
                let hdr = concat(w::b1(b0), (&pkt[1..pnoff] /* approximate: byte-string sub, panics off a UTF-8 boundary */), pnraw);
                let pt = quic_aead_open(cipher, key, w::pn_nonce(iv, pn), hdr, (&pkt[al_wrap((pnoff + pnlen))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                if pt.is_none() {
                    None
                } else {
                    cons(pn, cons(pt, b0))
                }
            }
        }
    }

    /// True when the unmasked first byte has zero RFC 9001 Section 5.4.1 reserved bits (long 0x0c, short 0x18);
    /// strict additionally rejects a short header Key Phase of 1.
    // local
    fn reserved_ok(b0: i64, long: bool, strict: bool) -> bool {
        if al_truthy(&(long)) {
            ((b0 & 12) == 0)
        } else {
            ((b0 & (if al_truthy(&(strict)) { 28 } else { 24 })) == 0)
        }
    }

    /// Remove header protection and authenticate pkt without rejecting reserved header bits (for
    /// RFC 9000 Section 17.2 callers that raise PROTOCOL_VIOLATION only after AEAD authentication).
    pub fn unprotect_raw_any(pkt: String, pnoff: i64, end: i64, long: bool, key: String, iv: String, hp: String, largest: i64) -> Option<(i64, (String, i64))> {
        if ((!(key.len() == 16)) && (!(key.len() == 32))) {
            None
        } else {
            unprotect_core(cipher_for_key(key), pkt, pnoff, end, long, key, iv, hp, largest, None)
        }
    }

    /// unprotect-raw-any with the suite chosen by quic-suite-for-key from the negotiated cipher (Initial and Handshake
    /// spaces under AES-128-GCM, AES-256-GCM or ChaCha20-Poly1305 keys).
    pub fn unprotect_raw_any_for(cipher: i64, pkt: String, pnoff: i64, end: i64, long: bool, key: String, iv: String, hp: String, largest: i64) -> Option<(i64, (String, i64))> {
        if ((!(key.len() == 16)) && (!(key.len() == 32))) {
            None
        } else {
            unprotect_core(quic_suite_for_key(cipher, key), pkt, pnoff, end, long, key, iv, hp, largest, None)
        }
    }

    /// Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt.
    pub fn unprotect_raw(pkt: String, pnoff: i64, end: i64, long: bool, key: String, iv: String, hp: String, largest: i64) -> Option<(i64, (String, i64))> {
        let r = unprotect_raw_any(pkt, pnoff, end, long, key, iv, hp, largest);
        if (r.is_none() || (!(al_truthy(&(reserved_ok(tail(tail(r)), long, true)))))) {
            None
        } else {
            r
        }
    }

    /// Explicit-suite unprotect that accepts either Key Phase (bit 0x04 of the returned first byte, RFC 9001
    /// Section 6) and rejects non-zero reserved bits; nil on any failure.
    pub fn unprotect_cipher(cipher: i64, pkt: String, pnoff: i64, end: i64, long: bool, key: String, iv: String, hp: String, largest: i64) -> Option<(i64, (String, i64))> {
        let r = unprotect_core(cipher, pkt, pnoff, end, long, key, iv, hp, largest, true);
        if (r.is_none() || (!(al_truthy(&(reserved_ok(tail(tail(r)), long, None)))))) {
            None
        } else {
            r
        }
    }

    /// Encode a DER length field (short form < 128, 1-byte or 2-byte long form).
    // local
    fn der_len(n: i64) -> String {
        if (n < 128) {
            bytes_byte(n)
        } else if (n < 256) {
            concat(bytes_byte(129), bytes_byte(n))
        } else {
            concat(bytes_byte(130), u16be(n))
        }
    }

    /// Wrap DER content bytes with tag and DER length.
    // local
    fn der_wrap(tag: i64, body: String) -> String {
        concat(bytes_byte(tag), der_len(body.len()), body)
    }

    /// Wrap DER SEQUENCE (tag 0x30).
    // local
    fn der_seq(body: String) -> String {
        der_wrap(48, body)
    }

    /// Wrap DER BIT STRING (tag 0x03) with 0 unused trailing bits.
    // local
    fn der_bits(body: String) -> String {
        der_wrap(3, concat(bytes_byte(0), body))
    }

    /// Build a valid self-signed X.509 v3 Ed25519 DER certificate from (seed, pub) for TLS 1.3 Certificate.
    pub fn quic_ed25519_cert(seed: String, pub_: String) -> String {
        let ed_oid = w::hexc("06032b6570");
        let sig_alg = der_seq(ed_oid);
        let ver = der_wrap(160, der_wrap(2, bytes_byte(2)));
        let ser = der_wrap(2, bytes_byte(1));
        let cn_oid = w::hexc("550403");
        let name = der_seq(der_wrap(49, der_seq(concat(der_wrap(6, cn_oid), der_wrap(12, "localhost")))));
        let val = der_seq(concat(der_wrap(23, "240101000000Z"), der_wrap(23, "340101000000Z")));
        let spki = der_seq(concat(sig_alg, der_bits(pub_)));
        let tbs = der_seq(concat(ver, ser, sig_alg, name, val, name, spki));
        let sig = tls::ed25519_sign(seed, tbs);
        der_seq(concat(tbs, sig_alg, der_bits(sig)))
    }

    /// Self-signed X.509 v3 ML-DSA-level (44, 65, 87) certificate for the FIPS 204 seed xi (CN=localhost, pure
    /// ML-DSA signature with x509_pqc) as (cert-der . public-key), or nil for a bad level or seed.
    pub fn quic_mldsa_cert(level: i64, xi: String) -> Option<(String, String)> {
        let __xar_m = pqc::mldsa_key_from_seed(level, xi);
        if false {
            None
        } else if false {
            let __xar_m_2 = pqc::mldsa_spki_encode(level, pqc::mldsaprivkey_pk(k));
            if false {
                None
            } else if false {
                let alg = pqc::mldsa_alg_id_der(level);
                let name = der_seq(der_wrap(49, der_seq(concat(der_wrap(6, w::hexc("550403")), der_wrap(12, "localhost")))));
                let val = der_seq(concat(der_wrap(23, "240101000000Z"), der_wrap(23, "340101000000Z")));
                let tbs = der_seq(concat(der_wrap(160, der_wrap(2, bytes_byte(2))), der_wrap(2, bytes_byte(level)), alg, name, val, name, spki));
                let __xar_m_3 = pqc::mldsa_sign_tbs(k, tbs, "");
                if false {
                    cons(der_seq(concat(tbs, alg, der_bits(sig))), pqc::mldsaprivkey_pk(k))
                } else if false {
                    None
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

    /// QuicConfig seed of an ML-DSA server identity: "mldsa:", the level byte, the 32-byte seed xi, then the DER
    /// certificate (a plain 32-byte seed stays an Ed25519 identity).
    pub fn quic_mldsa_id_blob(level: i64, xi: String, cert: String) -> String {
        concat("mldsa:", bytes_byte(level), xi, cert)
    }

    /// ML-DSA level (44, 65 or 87) of a server identity seed made by quic-mldsa-id-blob, else 0 (Ed25519).
    pub fn quic_id_mldsa_level(seed: String) -> i64 {
        if ((seed.len() < 40) ||
            (!((&seed[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "mldsa:"))) {
            0
        } else {
            let l = al_at(seed, 6);
            if ((l == 44) || (l == 65) || (l == 87)) {
                l
            } else {
                0
            }
        }
    }

    /// Leaf certificate DER a server identity presents: the ML-DSA blob's certificate or the Ed25519 self-signed one.
    pub fn quic_server_cert(seed: String, pub_: String) -> String {
        if (quic_id_mldsa_level(seed) > 0) {
            (&seed[39..seed.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            quic_ed25519_cert(seed, pub_)
        }
    }

    /// SignatureScheme a server identity signs CertificateVerify with: ML-DSA for an ML-DSA blob, else Ed25519.
    pub fn quic_server_scheme(seed: String, pub_: String) -> i64 {
        if (quic_id_mldsa_level(seed) > 0) {
            sig_mldsa_for_key(pub_)
        } else {
            sig_ed25519()
        }
    }

    /// Server CertificateVerify message over transcript hash th: Ed25519, or hedged pure ML-DSA (empty context) with
    /// the 32-byte rnd; "" when signing fails.
    pub fn quic_server_cv(seed: String, pub_: String, th: String, rnd: String) -> String {
        let msg = w::cv_content(th);
        let scheme = quic_server_scheme(seed, pub_);
        if (scheme == sig_ed25519()) {
            tls_build_cv(tls::ed25519_sign(seed, msg))
        } else {
            let sig = tpq::tls_mldsa_sign(
                tpq::tls_mldsa_scheme_kind(scheme),
                (&seed[7..39] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                msg,
                rnd
            );
            if sig.is_none() {
                ""
            } else {
                tls_build_cv_scheme(scheme, sig)
            }
        }
    }

    /// Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert).
    /// peer-pub is the selected key share: a 32-byte X25519 key or a 1216-byte X25519MLKEM768 share.
    pub struct TlsChParsed {
        pub session_id: String,
        pub cipher: i64,
        pub peer_pub: String,
        pub alpn: String,
        pub tp: String,
        pub err: i64,
    }

    pub fn make_tlschparsed(session_id: String, cipher: i64, peer_pub: String, alpn: String, tp: String, err: i64) -> TlsChParsed {
        TlsChParsed { session_id, cipher, peer_pub, alpn, tp, err }
    }

    /// Assemble a TLS 1.3 ClientHello from key_share entries ks and the supported_groups list groups.
    // local
    fn build_ch(random: String, ks: String, groups: String, alpn: String, tp: String, cipher_pref: i64) -> String {
        let cp = pref_cipher(cipher_pref);
        let suites = (if (cp == cipher_aes_128_gcm()) { u16be(cipher_aes_128_gcm()) } else { (if (cp == cipher_aes_256_gcm()) { u16be(cipher_aes_256_gcm()) } else { (if (cp == cipher_chacha20_poly1305()) { u16be(cipher_chacha20_poly1305()) } else { concat(u16be(cipher_aes_128_gcm()), u16be(cipher_aes_256_gcm()), u16be(cipher_chacha20_poly1305())) }) }) });
        let e_ver = tls_ext(43, concat(bytes_byte(2), u16be(772)));
        let e_grp = tls_ext(10, vec16(groups));
        let e_sig = tls_ext(13, vec16(concat(u16be(2055), u16be(2308), u16be(2309), u16be(2310))));
        let e_ks = tls_ext(51, vec16(ks));
        let e_alpn = tls_ext(16, vec16(w::alpn_bytes(alpn)));
        let e_tp = tls_ext(57, tp);
        let body = concat(u16be(771), random, bytes_byte(0), vec16(suites), bytes_byte(1), bytes_byte(0), vec16(concat(e_ver, e_grp, e_sig, e_ks, e_alpn, e_tp)));
        w::hs_wrap(1, body)
    }

    /// Build a standard RFC 8446 TLS 1.3 ClientHello with one X25519 key share, ALPN and quic_transport_parameters,
    /// offering Ed25519 and ML-DSA-44/65/87 signatures. cipher-pref 0 offers AES-128-GCM, AES-256-GCM (SHA-384) and
    /// ChaCha20-Poly1305; 0x1301, 0x1302 or 0x1303 offers only that suite.
    pub fn tls_build_ch(random: String, pub_: String, alpn: String, tp: String, cipher_pref: i64) -> String {
        build_ch(random, concat(u16be(29), vec16(pub_)), u16be(29), alpn, tp, cipher_pref)
    }

    /// Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list: the pinned suite of
    /// a non-zero pref, else AES-128-GCM, then AES-256-GCM (SHA-384), then ChaCha20-Poly1305.
    // local
    fn pick_cipher(s: String, p: i64, end: i64, pref: i64, has_aes: bool, has_cc: bool, has_256: bool) -> i64 {
        if (p >= end) {
            if (pref == cipher_aes_128_gcm()) {
                if al_truthy(&(has_aes)) {
                    cipher_aes_128_gcm()
                } else {
                    0
                }
            } else if (pref == cipher_aes_256_gcm()) {
                if al_truthy(&(has_256)) {
                    cipher_aes_256_gcm()
                } else {
                    0
                }
            } else if (pref == cipher_chacha20_poly1305()) {
                if al_truthy(&(has_cc)) {
                    cipher_chacha20_poly1305()
                } else {
                    0
                }
            } else if al_truthy(&(has_aes)) {
                cipher_aes_128_gcm()
            } else if al_truthy(&(has_256)) {
                cipher_aes_256_gcm()
            } else if al_truthy(&(has_cc)) {
                cipher_chacha20_poly1305()
            } else {
                0
            }
        } else {
            let cs = rd16(s, p);
            pick_cipher(s, al_wrap((p + 2)), end, pref, (if al_truthy(&(has_aes)) { has_aes } else { (cs == cipher_aes_128_gcm()) }), (if al_truthy(&(has_cc)) { has_cc } else { (cs == cipher_chacha20_poly1305()) }), (if al_truthy(&(has_256)) { has_256 } else { (cs == cipher_aes_256_gcm()) }))
        }
    }

    /// Check whether a 2-byte big-endian list in s[p..end) contains want.
    // local
    fn has_u16(s: String, p: i64, end: i64, want: i64) -> bool {
        if (al_wrap((p + 2)) > end) {
            None
        } else if (rd16(s, p) == want) {
            true
        } else {
            has_u16(s, al_wrap((p + 2)), end, want)
        }
    }

    /// Scan client key_share entries for the X25519 (32 B) and X25519MLKEM768 (1216 B) shares as (x25519 hybrid ok);
    /// ok is "0" for truncation, a wrongly sized share of either group or a repeated group (RFC 8446 Section 4.2.8).
    // local
    fn find_shares(s: String, p: i64, end: i64, x: String, h: String) -> Vec<String> {
        if (p == end) {
            vec![x, h, "1"]
        } else if (al_wrap((p + 4)) > end) {
            vec!["", "", "0"]
        } else {
            let grp = rd16(s, p);
            let kl = rd16(s, al_wrap((p + 2)));
            let nxt = al_wrap((al_wrap((p + 4)) + kl));
            if (nxt > end) {
                vec!["", "", "0"]
            } else if (grp == 29) {
                if ((!(kl == 32)) || (x.len() > 0)) {
                    vec!["", "", "0"]
                } else {
                    find_shares(s, nxt, end, (&s[al_wrap((p + 4))..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */), h)
                }
            } else if (grp == 4588) {
                if ((!(kl == 1216)) || (h.len() > 0)) {
                    vec!["", "", "0"]
                } else {
                    find_shares(s, nxt, end, x, (&s[al_wrap((p + 4))..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                }
            } else {
                find_shares(s, nxt, end, x, h)
            }
        }
    }

    /// True when a signature_algorithms list in s[p..end) offers Ed25519 or any ML-DSA scheme this stack signs with.
    // local
    fn sig_any(s: String, p: i64, end: i64) -> bool {
        al_or(
            has_u16(s, p, end, sig_ed25519()),
            || al_or(has_u16(s, p, end, 2308), || al_or(has_u16(s, p, end, 2309), || has_u16(s, p, end, 2310)))
        )
    }

    /// Scan result for a ClientHello rejected with marker m (E decode, I duplicate, S sig_alg, P key share).
    // local
    fn ch_err(m: String) -> Vec<String> {
        vec![m, "", "", "", "0", "", "0"]
    }

    /// Walk ClientHello extensions extracting supported_versions, key shares, supported_groups, ALPN, sig_algs and
    /// QUIC TP as (v13 x25519 alpn tp got-tp hybrid hybrid-listed). Rejects duplicate extension types (RFC 8446
    /// Section 4.2), > 64 extensions (DoS cap), malformed key_share or supported_groups and a sig_alg list with
    /// neither Ed25519 nor ML-DSA (the server checks its own scheme with tls-ch-sig-offered).
    // local
    fn scan_ch_exts(s: String, p: i64, end: i64, want_alpn: String, seen: HashMap<i64, bool>, cnt: i64, v13: bool, pub_: String, alpn: String, tp: String, got_tp: bool, hyb: String, ghyb: bool) -> Vec<String> {
        if (p >= end) {
            vec![
                (if al_truthy(&(v13)) { "1" } else { "0" }),
                pub_,
                alpn,
                tp,
                (if al_truthy(&(got_tp)) { "1" } else { "0" }),
                hyb,
                (if al_truthy(&(ghyb)) { "1" } else { "0" })
            ]
        } else if ((al_wrap((p + 4)) > end) || (cnt >= 64)) {
            ch_err("E")
        } else {
            let et = rd16(s, p);
            let el = rd16(s, al_wrap((p + 2)));
            let b0 = al_wrap((p + 4));
            let nxt = al_wrap((b0 + el));
            let sn = map_put(seen, et, true);
            let c1 = al_wrap((cnt + 1));
            if (nxt > end) {
                ch_err("E")
            } else if seen.contains_key(et) {
                ch_err("I")
            } else if (et == 43) {
                let ok = if (el >= 3) {
                    if (al_wrap((1 + al_at(s, b0))) == el) {
                        has_u16(s, al_wrap((b0 + 1)), nxt, 772)
                    } else {
                        None
                    }
                } else {
                    None
                };
                scan_ch_exts(s, nxt, end, want_alpn, sn, c1, (if al_truthy(&(v13)) { v13 } else { ok }), pub_, alpn, tp, got_tp, hyb, ghyb)
            } else if (et == 13) {
                if ((el < 4) || (!((el & 1) == 0)) || (!(al_wrap((2 + rd16(s, b0))) == el))) {
                    ch_err("E")
                } else if (!(al_truthy(&(sig_any(s, al_wrap((b0 + 2)), nxt))))) {
                    ch_err("S")
                } else {
                    scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, pub_, alpn, tp, got_tp, hyb, ghyb)
                }
            } else if (et == 10) {
                if ((el < 4) || (!((el & 1) == 0)) || (!(al_wrap((2 + rd16(s, b0))) == el))) {
                    ch_err("E")
                } else {
                    scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, pub_, alpn, tp, got_tp, hyb, has_u16(s, al_wrap((b0 + 2)), nxt, 4588))
                }
            } else if (et == 51) {
                let k = if ((el >= 2) && (al_wrap((2 + rd16(s, b0))) == el)) {
                    find_shares(s, al_wrap((b0 + 2)), nxt, "", "")
                } else {
                    vec!["", "", "0"]
                };
                if (!(nth(2, k) == "1")) {
                    ch_err("P")
                } else {
                    scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, nth(0, k), alpn, tp, got_tp, nth(1, k), ghyb)
                }
            } else if (et == 16) {
                let a = if ((el >= 2) && (al_wrap((2 + rd16(s, b0))) == el)) {
                    find_alpn(s, al_wrap((b0 + 2)), nxt, want_alpn)
                } else {
                    ""
                };
                scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, pub_, (if (a.len() > 0) { a } else { alpn }), tp, got_tp, hyb, ghyb)
            } else if (et == 57) {
                scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, pub_, alpn, (&s[b0..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */), true, hyb, ghyb)
            } else {
                scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, pub_, alpn, tp, got_tp, hyb, ghyb)
            }
        }
    }

    /// Scan ALPN protocol_name_list for want-alpn, returning want-alpn on match or "".
    // local
    fn find_alpn(s: String, p: i64, end: i64, want: String) -> String {
        if (p >= end) {
            ""
        } else {
            let n = al_at(s, p);
            let nxt = al_wrap((al_wrap((p + 1)) + n));
            if ((n == 0) || (nxt > end)) {
                ""
            } else if ((&s[al_wrap((p + 1))..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == want) {
                want
            } else {
                find_alpn(s, nxt, end, want)
            }
        }
    }

    /// Choose the key share from a scanned ClientHello under the server preference: X25519MLKEM768 when offered
    /// (and listed in supported_groups) unless the preference is classic-only, else X25519; "" when none fits.
    // local
    fn select_share(xpub: String, hyb: String, pref: i64) -> String {
        if ((hyb.len() == 1216) && (!al_truthy(&(pref_classic(pref))))) {
            hyb
        } else if al_truthy(&(pref_pq_only(pref))) {
            ""
        } else {
            xpub
        }
    }

    /// Map a ClientHello extension scan to the parsed result, checking versions, cipher, key share, ALPN and TP.
    // local
    fn ch_from_scan(ex: Vec<String>, sid: String, cipher: i64, want_alpn: String, pref: i64) -> TlsChParsed {
        let v13 = nth(0, ex);
        let hyb = nth(5, ex);
        let share = select_share(nth(1, ex), hyb, pref);
        let alpn = nth(2, ex);
        if (v13 == "E") {
            make_tlschparsed("", 0, "", "", "", 306)
        } else if (v13 == "I") {
            make_tlschparsed("", 0, "", "", "", 303)
        } else if (v13 == "P") {
            make_tlschparsed("", 0, "", "", "", 303)
        } else if (v13 == "S") {
            make_tlschparsed("", 0, "", "", "", 296)
        } else if (!(v13 == "1")) {
            make_tlschparsed("", 0, "", "", "", 326)
        } else if ((hyb.len() > 0) && (!(nth(6, ex) == "1"))) {
            make_tlschparsed("", 0, "", "", "", 303)
        } else if (cipher == 0) {
            make_tlschparsed("", 0, "", "", "", 296)
        } else if (share.len() == 0) {
            make_tlschparsed("", 0, "", "", "", 296)
        } else if (!(alpn == want_alpn)) {
            make_tlschparsed("", 0, "", "", "", 376)
        } else if (!(nth(4, ex) == "1")) {
            make_tlschparsed("", 0, "", "", "", 365)
        } else {
            make_tlschparsed(sid, cipher, share, alpn, nth(3, ex), 0)
        }
    }

    /// Parse a standard RFC 8446 TLS 1.3 ClientHello body; err != 0 carries the RFC 9001 CRYPTO_ERROR code.
    /// cipher-pref may carry the kex-* preference bits selecting which offered key share the server accepts.
    pub fn tls_parse_ch(body: String, want_alpn: String, cipher_pref: i64) -> TlsChParsed {
        let n = body.len();
        if ((n < 39) || (!(rd16(body, 0) == 771))) {
            make_tlschparsed("", 0, "", "", "", 306)
        } else {
            let sidl = al_at(body, 34);
            let p1 = al_wrap((35 + sidl));
            if ((sidl > 32) || (al_wrap((p1 + 2)) > n)) {
                make_tlschparsed("", 0, "", "", "", 306)
            } else {
                let sid = (&body[35..p1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let csl = rd16(body, p1);
                let p2 = al_wrap((al_wrap((p1 + 2)) + csl));
                if ((csl < 2) || (!((csl & 1) == 0)) || (al_wrap((p2 + 1)) > n)) {
                    make_tlschparsed("", 0, "", "", "", 306)
                } else {
                    let cipher = pick_cipher(body, al_wrap((p1 + 2)), p2, pref_cipher(cipher_pref), None, None, None);
                    let cml = al_at(body, p2);
                    let p3 = al_wrap((al_wrap((p2 + 1)) + cml));
                    if ((!(cml == 1)) || (al_wrap((p3 + 2)) > n) || (!(al_at(body, al_wrap((p2 + 1))) == 0))) {
                        make_tlschparsed("", 0, "", "", "", 306)
                    } else {
                        let extl = rd16(body, p3);
                        let e0 = al_wrap((p3 + 2));
                        if (!(al_wrap((e0 + extl)) == n)) {
                            make_tlschparsed("", 0, "", "", "", 306)
                        } else {
                            ch_from_scan(scan_ch_exts(body, e0, n, want_alpn, HashMap::new(), 0, None, "", "", "", None, "", None), sid, cipher, want_alpn, cipher_pref)
                        }
                    }
                }
            }
        }
    }

    /// Build a standard RFC 8446 TLS 1.3 ServerHello with supported_versions and the selected key share: a
    /// 32-byte X25519 key or a 1120-byte X25519MLKEM768 share (ML-KEM-768 ciphertext || X25519 key).
    pub fn tls_build_sh(random: String, session_id: String, cipher: i64, pub_: String) -> String {
        let e_ver = tls_ext(43, u16be(772));
        let e_ks = tls_ext(51, concat(u16be((if (pub_.len() == 1120) { 4588 } else { 29 })), vec16(pub_)));
        let body = concat(u16be(771), random, bytes_byte(session_id.len()), session_id, u16be(cipher), bytes_byte(0), vec16(concat(e_ver, e_ks)));
        w::hs_wrap(2, body)
    }

    /// True when a ServerHello key_share body of el bytes at b0 is a group the client offered with its exact size.
    // local
    fn sh_share_ok(s: String, b0: i64, el: i64, pref: i64) -> bool {
        let grp = rd16(s, b0);
        let kl = rd16(s, al_wrap((b0 + 2)));
        if ((el == 36) && (grp == 29) && (kl == 32)) {
            (!al_truthy(&(pref_pq_only(pref))))
        } else if ((el == 1124) && (grp == 4588) && (kl == 1120)) {
            pref_offer_pq(pref)
        } else {
            None
        }
    }

    /// Walk ServerHello extensions extracting supported_versions (0x0304) and the key share; rejects duplicates,
    /// > 64 extensions and a group the client did not offer.
    // local
    fn scan_sh_exts(s: String, p: i64, end: i64, seen: HashMap<i64, bool>, cnt: i64, v13: bool, pub_: String, pref: i64) -> Option<String> {
        if (p >= end) {
            if (al_truthy(&(v13)) && (pub_.len() > 0)) {
                pub_
            } else {
                None
            }
        } else if ((al_wrap((p + 4)) > end) || (cnt >= 64)) {
            None
        } else {
            let et = rd16(s, p);
            let el = rd16(s, al_wrap((p + 2)));
            let b0 = al_wrap((p + 4));
            let nxt = al_wrap((b0 + el));
            if ((nxt > end) || seen.contains_key(et)) {
                None
            } else if (et == 43) {
                if ((el == 2) && (rd16(s, b0) == 772)) {
                    scan_sh_exts(s, nxt, end, map_put(seen, et, true), al_wrap((cnt + 1)), true, pub_, pref)
                } else {
                    None
                }
            } else if (et == 51) {
                if ((el >= 4) && al_truthy(&(sh_share_ok(s, b0, el, pref)))) {
                    scan_sh_exts(s, nxt, end, map_put(seen, et, true), al_wrap((cnt + 1)), v13, (&s[al_wrap((b0 + 4))..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */), pref)
                } else {
                    None
                }
            } else {
                scan_sh_exts(s, nxt, end, map_put(seen, et, true), al_wrap((cnt + 1)), v13, pub_, pref)
            }
        }
    }

    /// RFC 8446 Section 4.1.3 HelloRetryRequest sentinel random (SHA-256("HelloRetryRequest")).
    // local
    fn hrr_random() -> String {
        w::hexc("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c")
    }

    /// Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-share), or nil; the share is a 32-byte
    /// X25519 key or (only when cipher-pref offered it) a 1120-byte X25519MLKEM768 share.
    /// Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
    pub fn tls_parse_sh(body: String, cipher_pref: i64) -> Option<(i64, String)> {
        let n = body.len();
        let cp = pref_cipher(cipher_pref);
        if ((n < 40) ||
            (!(rd16(body, 0) == 771)) ||
            ((&body[2..34] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == hrr_random())) {
            None
        } else {
            let sidl = al_at(body, 34);
            let p1 = al_wrap((35 + sidl));
            if ((!(sidl == 0)) || (al_wrap((p1 + 5)) > n)) {
                None
            } else {
                let cs = rd16(body, p1);
                let comp = al_at(body, al_wrap((p1 + 2)));
                let extl = rd16(body, al_wrap((p1 + 3)));
                let e0 = al_wrap((p1 + 5));
                let cs_ok = (
                    (
                        (cs == cipher_aes_128_gcm()) ||
                        ((cs == cipher_aes_256_gcm()) || (cs == cipher_chacha20_poly1305()))
                    ) &&
                    ((cp == 0) || (cs == cp))
                );
                if ((!al_truthy(&(cs_ok))) || (!(comp == 0)) || (!(al_wrap((e0 + extl)) == n))) {
                    None
                } else {
                    let pub_ = scan_sh_exts(body, e0, n, HashMap::new(), 0, None, "", cipher_pref);
                    if pub_.is_none() {
                        None
                    } else {
                        cons(cs, pub_)
                    }
                }
            }
        }
    }

    /// Build a standard RFC 8446 EncryptedExtensions carrying ALPN and quic_transport_parameters (0x0039).
    pub fn tls_build_ee(alpn: String, tp: String) -> String {
        let exts = concat(tls_ext(16, vec16(w::alpn_bytes(alpn))), tls_ext(57, tp));
        w::hs_wrap(8, vec16(exts))
    }

    /// Walk EncryptedExtensions extracting ALPN and quic_transport_parameters; rejects duplicates and > 64 extensions.
    // local
    fn scan_ee_exts(s: String, p: i64, end: i64, seen: HashMap<i64, bool>, cnt: i64, alpn: String, tp: String, got_tp: bool) -> Option<(String, String)> {
        if (p >= end) {
            if al_truthy(&(got_tp)) {
                cons(alpn, tp)
            } else {
                None
            }
        } else if ((al_wrap((p + 4)) > end) || (cnt >= 64)) {
            None
        } else {
            let et = rd16(s, p);
            let el = rd16(s, al_wrap((p + 2)));
            let b0 = al_wrap((p + 4));
            let nxt = al_wrap((b0 + el));
            if ((nxt > end) || seen.contains_key(et)) {
                None
            } else if (et == 16) {
                if ((el < 4) || (!(al_wrap((2 + rd16(s, b0))) == el))) {
                    None
                } else {
                    let al = al_at(s, al_wrap((b0 + 2)));
                    if (!(al_wrap((al_wrap((b0 + 3)) + al)) == nxt)) {
                        None
                    } else {
                        scan_ee_exts(s, nxt, end, map_put(seen, et, true), al_wrap((cnt + 1)), (&s[al_wrap((b0 + 3))..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */), tp, got_tp)
                    }
                }
            } else if (et == 57) {
                scan_ee_exts(s, nxt, end, map_put(seen, et, true), al_wrap((cnt + 1)), alpn, (&s[b0..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */), true)
            } else {
                scan_ee_exts(s, nxt, end, map_put(seen, et, true), al_wrap((cnt + 1)), alpn, tp, got_tp)
            }
        }
    }

    /// Parse a standard RFC 8446 EncryptedExtensions body as (alpn . tp), or nil.
    pub fn tls_parse_ee(body: String) -> Option<(String, String)> {
        let n = body.len();
        if (n < 2) {
            None
        } else {
            let extl = rd16(body, 0);
            if (!(al_wrap((2 + extl)) == n)) {
                None
            } else {
                scan_ee_exts(body, 2, n, HashMap::new(), 0, "", "", None)
            }
        }
    }

    /// Build a standard RFC 8446 Certificate message containing one X.509 DER certificate.
    pub fn tls_build_cert(cert_der: String) -> String {
        let entry = concat(vec24(cert_der), u16be(0));
        w::hs_wrap(11, concat(bytes_byte(0), vec24(entry)))
    }

    /// Walk remaining RFC 8446 CertificateEntry items in body[p..end), verifying exact framing with no truncation.
    // local
    fn walk_cert_entries(body: String, p: i64, end: i64) -> bool {
        if (p == end) {
            true
        } else if (al_wrap((p + 5)) > end) {
            None
        } else {
            let clen = w::rd24(body, p);
            let c1 = al_wrap((al_wrap((p + 3)) + clen));
            if ((clen == 0) || (al_wrap((c1 + 2)) > end)) {
                None
            } else {
                let extl = rd16(body, c1);
                let nxt = al_wrap((al_wrap((c1 + 2)) + extl));
                if (nxt > end) {
                    None
                } else {
                    walk_cert_entries(body, nxt, end)
                }
            }
        }
    }

    /// Parse a standard RFC 8446 Certificate body and return the leaf certificate's Ed25519 public key, or nil.
    pub fn tls_parse_cert(body: String) -> Option<String> {
        let leaf = cert_leaf(body);
        if leaf.is_none() {
            None
        } else {
            tls::acr_tls_cert_pubkey(leaf)
        }
    }

    /// Leaf certificate DER of a strictly framed RFC 8446 Certificate body, or nil.
    // local
    fn cert_leaf(body: String) -> Option<String> {
        let n = body.len();
        if (n < 7) {
            None
        } else {
            let ctxl = al_at(body, 0);
            let p1 = al_wrap((1 + ctxl));
            if ((!(ctxl == 0)) || (al_wrap((p1 + 6)) > n)) {
                None
            } else {
                let listl = w::rd24(body, p1);
                let p2 = al_wrap((p1 + 3));
                if ((listl < 5) || (!(al_wrap((p2 + listl)) == n))) {
                    None
                } else {
                    let clen = w::rd24(body, p2);
                    let c0 = al_wrap((p2 + 3));
                    let c1 = al_wrap((c0 + clen));
                    if ((clen == 0) || (al_wrap((c1 + 2)) > n)) {
                        None
                    } else {
                        let extl = rd16(body, c1);
                        let nxt = al_wrap((al_wrap((c1 + 2)) + extl));
                        if ((nxt > n) || (!(al_truthy(&(walk_cert_entries(body, nxt, n)))))) {
                            None
                        } else {
                            (&body[c0..c1] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        }
                    }
                }
            }
        }
    }

    /// Leaf public key of a Certificate body as (kind . key): ('ed25519 . 32-byte key) for an Ed25519 leaf, or
    /// ('mldsa44 / 'mldsa65 / 'mldsa87 . FIPS 204 key) for an ML-DSA leaf parsed by lib/acr_tls_asn1.aln; nil otherwise.
    pub fn tls_parse_cert_key(body: String) -> Option<(Symbol, String)> {
        let leaf = cert_leaf(body);
        if leaf.is_none() {
            None
        } else {
            let ed = tls::acr_tls_cert_pubkey(leaf);
            if ((!ed.is_none()) && (ed.len() == 32)) {
                cons(sym("ed25519"), ed)
            } else {
                let cs = asn1::x509_parse_list(vec![leaf], None);
                if (cs.is_none() || head(cs).is_none()) {
                    None
                } else {
                    let pk = asn1::x509certificate_public_key(head(cs));
                    let kind = asn1::x509publickey_kind(pk);
                    if (tpq::tls_mldsa_level(kind) > 0) {
                        cons(kind, asn1::x509publickey_key(pk))
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Build a standard RFC 8446 CertificateVerify for Ed25519 (signature scheme 0x0807).
    pub fn tls_build_cv(sig: String) -> String {
        tls_build_cv_scheme(sig_ed25519(), sig)
    }

    /// Build a standard RFC 8446 CertificateVerify carrying sig under SignatureScheme scheme.
    pub fn tls_build_cv_scheme(scheme: i64, sig: String) -> String {
        w::hs_wrap(15, concat(u16be(scheme), vec16(sig)))
    }

    /// RFC 8032 Ed25519 SignatureScheme (0x0807).
    pub fn sig_ed25519() -> i64 {
        2055
    }

    /// ML-DSA SignatureScheme (0x0904 / 0x0905 / 0x0906) for a FIPS 204 public key of 1312 / 1952 / 2592 bytes, else 0.
    pub fn sig_mldsa_for_key(pk: String) -> i64 {
        if (pk.len() == 1312) {
            2308
        } else if (pk.len() == 1952) {
            2309
        } else if (pk.len() == 2592) {
            2310
        } else {
            0
        }
    }

    /// Verify a server CertificateVerify (scheme . sig) over the content for transcript hash th against the
    /// certificate key pk: Ed25519 (32-byte key, 0x0807) or the pure ML-DSA level matching pk's length (empty context).
    pub fn quic_cv_verify(pk: String, scheme: i64, sig: String, th: String) -> bool {
        let msg = w::cv_content(th);
        if ((scheme == sig_ed25519()) && (pk.len() == 32) && (sig.len() == 64)) {
            tls::ed25519_verify(pk, msg, sig)
        } else if ((scheme > 0) && (scheme == sig_mldsa_for_key(pk))) {
            tpq::tls_mldsa_verify(tpq::tls_mldsa_scheme_kind(scheme), pk, msg, sig)
        } else {
            None
        }
    }

    /// True when a ClientHello body that tls-parse-ch accepted lists scheme in signature_algorithms.
    pub fn tls_ch_sig_offered(body: String, scheme: i64) -> bool {
        let p1 = al_wrap((35 + al_at(body, 34)));
        let p2 = al_wrap((al_wrap((p1 + 2)) + rd16(body, p1)));
        let p3 = al_wrap((al_wrap((p2 + 1)) + al_at(body, p2)));
        ch_sig_scan(body, al_wrap((p3 + 2)), body.len(), scheme)
    }

    /// Walk ClientHello extensions in s[p..end) for signature_algorithms (13) and check it lists scheme.
    // local
    fn ch_sig_scan(s: String, p: i64, end: i64, scheme: i64) -> bool {
        if (al_wrap((p + 4)) > end) {
            None
        } else {
            let nxt = al_wrap((al_wrap((p + 4)) + rd16(s, al_wrap((p + 2)))));
            if (nxt > end) {
                None
            } else if ((rd16(s, p) == 13) && (al_wrap((nxt - p)) >= 6)) {
                has_u16(s, al_wrap((p + 6)), nxt, scheme)
            } else {
                ch_sig_scan(s, nxt, end, scheme)
            }
        }
    }

    /// Parse a standard RFC 8446 CertificateVerify body as (sig-scheme . sig-bytes), or nil.
    pub fn tls_parse_cv(body: String) -> Option<(i64, String)> {
        let n = body.len();
        if (n < 4) {
            None
        } else {
            let alg = rd16(body, 0);
            let sl = rd16(body, 2);
            if (!(al_wrap((4 + sl)) == n)) {
                None
            } else {
                cons(alg, (&body[4..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        }
    }

    /// Per-connection key material from the CSPRNG-derived X25519 private scalar under a distinct label, so
    /// the hybrid's ML-KEM seed, encapsulation message and X25519 scalar are independent of the classic share.
    // local
    fn kex_derive(priv_: String, label: String, n: i64) -> String {
        tls::hkdf_expand_label(priv_, label, "", n)
    }

    /// True when a 64-byte hybrid secret ss_mlkem768 || ss_x25519 has a non-zero X25519 half (checked in
    /// constant time; crypto already rejects low-order points, this guards the combined value too).
    // local
    fn hybrid_ss_ok(ss: String) -> bool {
        (
            (ss.len() == 64) &&
            (
                (!(al_truthy(&(w::ct_eq(
                    (&ss[32..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    w::zeros(32)
                ))))) &&
                (!(al_truthy(&(w::ct_eq((&ss[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */), w::zeros(32))))))
            )
        )
    }

    /// Client X25519MLKEM768 key share ek_mlkem768 (1184 B) || X25519 public key (32 B) for priv, or "".
    pub fn quic_hybrid_client_share(priv_: String) -> String {
        let __xar_m = kem::x25519_mlkem768_client_share(
        kex_derive(priv_, "quic mlkem seed", 64),
        kex_derive(priv_, "quic hybrid x25519", 32)
    );
        if false {
            s
        } else if false {
            ""
        } else {
            None
        }
    }

    /// Server key agreement on the selected client share as (server-share . shared-secret): a 32-byte X25519 key
    /// gives the classic share and secret, a 1216-byte hybrid share is validated (FIPS 203 Section 7.2 length and
    /// modulus check, non-zero X25519 output) and encapsulated into a 1120-byte share and 64-byte secret.
    /// Any failure returns ("" . "").
    pub fn quic_srv_kex(priv_: String, peer: String) -> (String, String) {
        if (peer.len() == 32) {
            let ss = tls::x25519_scalarmult(priv_, peer);
            if al_truthy(&(w::ct_eq(ss, w::zeros(32)))) {
                cons("", "")
            } else {
                cons(tls::x25519_base(priv_), ss)
            }
        } else if (peer.len() == 1216) {
            let __xar_m = kem::x25519_mlkem768_server_encaps(
        peer,
        kex_derive(priv_, "quic mlkem m", 32),
        kex_derive(priv_, "quic hybrid x25519", 32)
    );
            if false {
                if al_truthy(&(hybrid_ss_ok(kem::kemenc_ss(enc)))) {
                    cons(kem::kemenc_ct(enc), kem::kemenc_ss(enc))
                } else {
                    cons("", "")
                }
            } else if false {
                cons("", "")
            } else {
                None
            }
        } else {
            cons("", "")
        }
    }

    /// Client shared secret from the ServerHello share (32-byte X25519 or 1120-byte hybrid), or "" for a
    /// degenerate X25519 output or a malformed share; a tampered ML-KEM ciphertext yields the FIPS 203 implicit
    /// rejection secret, which then fails the server Finished check.
    pub fn quic_cli_kex(priv_: String, peer: String) -> String {
        if (peer.len() == 32) {
            let ss = tls::x25519_scalarmult(priv_, peer);
            if al_truthy(&(w::ct_eq(ss, w::zeros(32)))) {
                ""
            } else {
                ss
            }
        } else if (peer.len() == 1120) {
            let __xar_m = kem::x25519_mlkem768_client_decaps(
        kex_derive(priv_, "quic mlkem seed", 64),
        kex_derive(priv_, "quic hybrid x25519", 32),
        peer
    );
            if false {
                if al_truthy(&(hybrid_ss_ok(ss))) {
                    ss
                } else {
                    ""
                }
            } else if false {
                ""
            } else {
                None
            }
        } else {
            ""
        }
    }

    /// Build the QUIC ClientHello for the X25519 scalar priv under cipher-pref: X25519 alone by default, the
    /// X25519MLKEM768 share followed by X25519 with kex-pq-flag, or the hybrid share alone with kex-pq-only-flag.
    /// The hybrid ClientHello exceeds one 1200-byte Initial and is carried in several CRYPTO frames.
    pub fn quic_build_ch(random: String, priv_: String, alpn: String, tp: String, cipher_pref: i64) -> String {
        let xks = concat(u16be(29), vec16(tls::x25519_base(priv_)));
        let hyb = (if al_truthy(&(pref_offer_pq(cipher_pref))) { quic_hybrid_client_share(priv_) } else { "" });
        let hks = (if (hyb.len() == 1216) { concat(u16be(4588), vec16(hyb)) } else { "" });
        if (hks.len() == 0) {
            build_ch(random, xks, u16be(29), alpn, tp, cipher_pref)
        } else if al_truthy(&(pref_pq_only(cipher_pref))) {
            build_ch(random, hks, u16be(4588), alpn, tp, cipher_pref)
        } else {
            build_ch(random, concat(hks, xks), concat(u16be(4588), u16be(29)), alpn, tp, cipher_pref)
        }
    }

}

