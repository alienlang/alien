// [Alien pure view (rust) | 50 fns, 1 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_quic_crypto {
    // export: cipher-aes-128-gcm, cipher-chacha20-poly1305, aes128-ecb-block, aes128-hp-mask, quic-hp-mask, quic-aead-encrypt, quic-aead-decrypt, protect-short-raw, protect-long-raw, unprotect-raw, unprotect-raw-any, quic-ed25519-cert, tlschparsed, make-tlschparsed, tlschparsed-session-id, tlschparsed-cipher, tlschparsed-peer-pub, tlschparsed-alpn, tlschparsed-tp, tlschparsed-err, tls-build-ch, tls-parse-ch, tls-build-sh, tls-parse-sh, tls-build-ee, tls-parse-ee, tls-build-cert, tls-parse-cert, tls-build-cv, tls-parse-cv

    use acr_tls as tls;

    use acr_quic_wire as w;

    /// RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301).
    pub fn cipher_aes_128_gcm() -> i64 {
        4865
    }

    /// RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303).
    pub fn cipher_chacha20_poly1305() -> i64 {
        4867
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

    /// Build a 16-byte string from 16 byte values using two 64-bit little-endian words (2 chunks, not 16).
    // local
    fn b16(a0: i64, a1: i64, a2: i64, a3: i64, a4: i64, a5: i64, a6: i64, a7: i64, a8: i64, a9: i64, a10: i64, a11: i64, a12: i64, a13: i64, a14: i64, a15: i64) -> String {
        let lo = (a0 | (al_wrap((a1 << 8)) | (al_wrap((a2 << 16)) | (al_wrap((a3 << 24)) | (al_wrap((a4 << 32)) | (al_wrap((a5 << 40)) | al_wrap((a6 << 48))))))));
        let hi = (a8 | (al_wrap((a9 << 8)) | (al_wrap((a10 << 16)) | (al_wrap((a11 << 24)) | (al_wrap((a12 << 32)) | (al_wrap((a13 << 40)) | al_wrap((a14 << 48))))))));
        concat((&bytes_u64(lo)[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte(a7), (&bytes_u64(hi)[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte(a15))
    }

    /// FIPS 197 AES forward S-box as a 256-byte string.
    // local
    fn aes_sbox() -> String {
        bytes_concat(
            vec![
                b16(99, 124, 119, 123, 242, 107, 111, 197, 48, 1, 103, 43, 254, 215, 171, 118),
                b16(202, 130, 201, 125, 250, 89, 71, 240, 173, 212, 162, 175, 156, 164, 114, 192),
                b16(183, 253, 147, 38, 54, 63, 247, 204, 52, 165, 229, 241, 113, 216, 49, 21),
                b16(4, 199, 35, 195, 24, 150, 5, 154, 7, 18, 128, 226, 235, 39, 178, 117),
                b16(9, 131, 44, 26, 27, 110, 90, 160, 82, 59, 214, 179, 41, 227, 47, 132),
                b16(83, 209, 0, 237, 32, 252, 177, 91, 106, 203, 190, 57, 74, 76, 88, 207),
                b16(208, 239, 170, 251, 67, 77, 51, 133, 69, 249, 2, 127, 80, 60, 159, 168),
                b16(81, 163, 64, 143, 146, 157, 56, 245, 188, 182, 218, 33, 16, 255, 243, 210),
                b16(205, 12, 19, 236, 95, 151, 68, 23, 196, 167, 126, 61, 100, 93, 25, 115),
                b16(96, 129, 79, 220, 34, 42, 144, 136, 70, 238, 184, 20, 222, 94, 11, 219),
                b16(224, 50, 58, 10, 73, 6, 36, 92, 194, 211, 172, 98, 145, 149, 228, 121),
                b16(231, 200, 55, 109, 141, 213, 78, 169, 108, 86, 244, 234, 101, 122, 174, 8),
                b16(186, 120, 37, 46, 28, 166, 180, 198, 232, 221, 116, 31, 75, 189, 139, 138),
                b16(112, 62, 181, 102, 72, 3, 246, 14, 97, 53, 87, 185, 134, 193, 29, 158),
                b16(225, 248, 152, 17, 105, 217, 142, 148, 155, 30, 135, 233, 206, 85, 40, 223),
                b16(140, 161, 137, 13, 191, 230, 66, 104, 65, 153, 45, 15, 176, 84, 187, 22)
            ]
        )
    }

    /// AES round constant for rounds 1..10.
    // local
    fn aes_rcon(r: i64) -> i64 {
        if (r == 1) {
            1
        } else if (r == 2) {
            2
        } else if (r == 3) {
            4
        } else if (r == 4) {
            8
        } else if (r == 5) {
            16
        } else if (r == 6) {
            32
        } else if (r == 7) {
            64
        } else if (r == 8) {
            128
        } else if (r == 9) {
            27
        } else {
            54
        }
    }

    /// Multiply byte b by 2 in GF(2^8) modulo x^8 + x^4 + x^3 + x + 1 (0x11b), branch-free.
    // local
    fn xtime(b: i64) -> i64 {
        ((al_wrap((b << 1)) & 255) ^ (27 & al_wrap((0 - (b >> 7)))))
    }

    /// Apply SubWord(RotWord(w)) XOR (rcon << 24) for one AES-128 key schedule step.
    // local
    fn aes_key_core(sb: String, w: i64, r: i64) -> i64 {
        let b0 = al_at(sb, ((w >> 16) & 255));
        let b1 = al_at(sb, ((w >> 8) & 255));
        let b2 = al_at(sb, (w & 255));
        let b3 = al_at(sb, ((w >> 24) & 255));
        (al_wrap(((b0 ^ aes_rcon(r)) << 24)) | (al_wrap((b1 << 16)) | (al_wrap((b2 << 8)) | b3)))
    }

    /// SubBytes + ShiftRows + MixColumns for one 32-bit state column (rounds 1..9).
    // local
    fn aes_mix_col(sb: String, x0: i64, x1: i64, x2: i64, x3: i64) -> i64 {
        let a0 = al_at(sb, ((x0 >> 24) & 255));
        let a1 = al_at(sb, ((x1 >> 16) & 255));
        let a2 = al_at(sb, ((x2 >> 8) & 255));
        let a3 = al_at(sb, (x3 & 255));
        let t0 = ((a0 ^ a1) ^ (a2 ^ a3));
        let b0 = (a0 ^ (t0 ^ xtime((a0 ^ a1))));
        let b1 = (a1 ^ (t0 ^ xtime((a1 ^ a2))));
        let b2 = (a2 ^ (t0 ^ xtime((a2 ^ a3))));
        let b3 = (a3 ^ (t0 ^ xtime((a3 ^ a0))));
        (al_wrap((b0 << 24)) | (al_wrap((b1 << 16)) | (al_wrap((b2 << 8)) | b3)))
    }

    /// SubBytes + ShiftRows without MixColumns for one 32-bit column (final round 10).
    // local
    fn aes_fin_col(sb: String, x0: i64, x1: i64, x2: i64, x3: i64) -> i64 {
        let a0 = al_at(sb, ((x0 >> 24) & 255));
        let a1 = al_at(sb, ((x1 >> 16) & 255));
        let a2 = al_at(sb, ((x2 >> 8) & 255));
        let a3 = al_at(sb, (x3 & 255));
        (al_wrap((a0 << 24)) | (al_wrap((a1 << 16)) | (al_wrap((a2 << 8)) | a3)))
    }

    /// Tail-recursive 10-round AES-128 block encryption in register-sized 32-bit column words.
    // local
    fn aes_rounds(sb: String, r: i64, c0: i64, c1: i64, c2: i64, c3: i64, k0: i64, k1: i64, k2: i64, k3: i64) -> String {
        let nk0 = (k0 ^ aes_key_core(sb, k3, r));
        let nk1 = (k1 ^ nk0);
        let nk2 = (k2 ^ nk1);
        let nk3 = (k3 ^ nk2);
        if (r == 10) {
            concat(w::be32((aes_fin_col(sb, c0, c1, c2, c3) ^ nk0)), w::be32((aes_fin_col(sb, c1, c2, c3, c0) ^ nk1)), w::be32((aes_fin_col(sb, c2, c3, c0, c1) ^ nk2)), w::be32((aes_fin_col(sb, c3, c0, c1, c2) ^ nk3)))
        } else {
            aes_rounds(sb, al_wrap((r + 1)), (aes_mix_col(sb, c0, c1, c2, c3) ^ nk0), (aes_mix_col(sb, c1, c2, c3, c0) ^ nk1), (aes_mix_col(sb, c2, c3, c0, c1) ^ nk2), (aes_mix_col(sb, c3, c0, c1, c2) ^ nk3), nk0, nk1, nk2, nk3)
        }
    }

    /// Encrypt one 16-byte block under a 16-byte key using FIPS 197 AES-128-ECB.
    pub fn aes128_ecb_block(key: String, block: String) -> String {
        if ((!(key.len() == 16)) || (!(block.len() == 16))) {
            panic!("{}", "acr_quic_crypto: AES-128-ECB requires 16-byte key and block");
        } else {
            let sb = aes_sbox();
            let k0 = w::rd32(key, 0);
            let k1 = w::rd32(key, 4);
            let k2 = w::rd32(key, 8);
            let k3 = w::rd32(key, 12);
            aes_rounds(sb, 1, (w::rd32(block, 0) ^ k0), (w::rd32(block, 4) ^ k1), (w::rd32(block, 8) ^ k2), (w::rd32(block, 12) ^ k3), k0, k1, k2, k3)
        }
    }

    /// RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes).
    pub fn aes128_hp_mask(hp: String, sample: String) -> String {
        (&(aes128_ecb_block(hp, sample))[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }

    /// Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20.
    pub fn quic_hp_mask(hp: String, sample: String) -> String {
        if (hp.len() == 16) {
            aes128_hp_mask(hp, sample)
        } else {
            w::hp_mask(hp, sample)
        }
    }

    /// Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
    pub fn quic_aead_encrypt(key: String, nonce: String, aad: String, pt: String) -> String {
        if (key.len() == 16) {
            tls::aes128_gcm_encrypt(key, nonce, aad, pt)
        } else {
            tls::aead_encrypt(key, nonce, aad, pt)
        }
    }

    /// Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
    pub fn quic_aead_decrypt(key: String, nonce: String, aad: String, ct: String) -> Option<String> {
        if (key.len() == 16) {
            tls::aes128_gcm_decrypt(key, nonce, aad, ct)
        } else {
            tls::aead_decrypt(key, nonce, aad, ct)
        }
    }

    /// Encrypt payload under hdr and apply RFC 9001 header protection.
    // local
    fn protect_raw(hdr: String, pnoff: i64, pnlen: i64, pn: i64, payload: String, key: String, iv: String, hp: String, long: bool) -> String {
        let ct = quic_aead_encrypt(key, w::pn_nonce(iv, pn), hdr, payload);
        let soff = al_wrap((4 - pnlen));
        let mask = quic_hp_mask(hp, (&ct[soff..al_wrap((soff + 16))] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let b0 = (al_at(hdr, 0) ^ (al_at(mask, 0) & (if al_truthy(&(long)) { 15 } else { 31 })));
        let pnm = w::xor_bytes(
            (&hdr[pnoff..al_wrap((pnoff + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            (&mask[1..al_wrap((1 + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        );
        concat(w::b1(b0), (&hdr[1..pnoff] /* approximate: byte-string sub, panics off a UTF-8 boundary */), pnm, ct)
    }

    /// Build a protected 1-RTT short header packet.
    pub fn protect_short_raw(dcid: String, pn: i64, largest_acked: i64, payload: String, key: String, iv: String, hp: String) -> String {
        let pnlen = w::pn_encode_len(pn, largest_acked);
        let hdr = concat(w::b1((64 | al_wrap((pnlen - 1)))), dcid, w::pn_bytes(pn, pnlen));
        protect_raw(hdr, al_wrap((1 + dcid.len())), pnlen, pn, w::pad_min(payload, al_wrap((4 - pnlen))), key, iv, hp, None)
    }

    /// Build a protected long header packet (ptype 0 Initial, 2 Handshake).
    pub fn protect_long_raw(ptype: i64, dcid: String, scid: String, token: String, pn: i64, largest_acked: i64, payload: String, key: String, iv: String, hp: String) -> String {
        let pnlen = w::pn_encode_len(pn, largest_acked);
        let pl = w::pad_min(payload, al_wrap((4 - pnlen)));
        let h0 = concat(w::b1((192 | (al_wrap((ptype << 4)) | al_wrap((pnlen - 1))))), w::be32(1), w::b1(dcid.len()), dcid, w::b1(scid.len()), scid, (if (ptype == 0) { concat(w::vlq(token.len()), token) } else { "" }));
        let lenv = w::vlq(al_wrap((pnlen + al_wrap((pl.len() + 16)))));
        let hdr = concat(h0, lenv, w::pn_bytes(pn, pnlen));
        protect_raw(hdr, al_wrap((h0.len() + lenv.len())), pnlen, pn, pl, key, iv, hp, true)
    }

    /// Remove header protection and authenticate pkt without rejecting reserved header bits (for
    /// RFC 9000 Section 17.2 callers that raise PROTOCOL_VIOLATION only after AEAD authentication).
    pub fn unprotect_raw_any(pkt: String, pnoff: i64, end: i64, long: bool, key: String, iv: String, hp: String, largest: i64) -> Option<(i64, (String, i64))> {
        if (((!(key.len() == 16)) && (!(key.len() == 32))) ||
            (al_wrap((pnoff + 20)) > end) ||
            (end > pkt.len())) {
            None
        } else {
            let mask = quic_hp_mask(hp, (&pkt[al_wrap((pnoff + 4))..al_wrap((pnoff + 20))] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let b0 = (al_at(pkt, 0) ^ (al_at(mask, 0) & (if al_truthy(&(long)) { 15 } else { 31 })));
            let pnlen = al_wrap(((b0 & 3) + 1));
            let pnraw = w::xor_bytes(
                (&pkt[pnoff..al_wrap((pnoff + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&mask[1..al_wrap((1 + pnlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            );
            let pn = w::pn_decode(largest, w::be_int(pnraw, 0, pnraw.len(), 0), al_wrap((8 * pnlen)));
            if ((!al_truthy(&(long))) && ((b0 & 4) == 4)) {
                None
            } else {
                let hdr = concat(w::b1(b0), (&pkt[1..pnoff] /* approximate: byte-string sub, panics off a UTF-8 boundary */), pnraw);
                let pt = quic_aead_decrypt(key, w::pn_nonce(iv, pn), hdr, (&pkt[al_wrap((pnoff + pnlen))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                if pt.is_none() {
                    None
                } else {
                    cons(pn, cons(pt, b0))
                }
            }
        }
    }

    /// Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt.
    pub fn unprotect_raw(pkt: String, pnoff: i64, end: i64, long: bool, key: String, iv: String, hp: String, largest: i64) -> Option<(i64, (String, i64))> {
        let r = unprotect_raw_any(pkt, pnoff, end, long, key, iv, hp, largest);
        if r.is_none() {
            None
        } else {
            let b0 = tail(tail(r));
            if (!((b0 & 128) == 0)) {
                if (!((b0 & 12) == 0)) {
                    None
                } else {
                    r
                }
            } else if (!((b0 & 28) == 0)) {
                None
            } else {
                r
            }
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

    /// Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert).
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

    /// Build a standard RFC 8446 TLS 1.3 ClientHello carrying ALPN and quic_transport_parameters (0x0039).
    /// cipher-pref 0 offers AES-128-GCM then ChaCha20-Poly1305; 0x1301 or 0x1303 offers only that suite.
    pub fn tls_build_ch(random: String, pub_: String, alpn: String, tp: String, cipher_pref: i64) -> String {
        let suites = (if (cipher_pref == cipher_aes_128_gcm()) { u16be(cipher_aes_128_gcm()) } else { (if (cipher_pref == cipher_chacha20_poly1305()) { u16be(cipher_chacha20_poly1305()) } else { concat(u16be(cipher_aes_128_gcm()), u16be(cipher_chacha20_poly1305())) }) });
        let e_ver = tls_ext(43, concat(bytes_byte(2), u16be(772)));
        let e_grp = tls_ext(10, vec16(u16be(29)));
        let e_sig = tls_ext(13, vec16(u16be(2055)));
        let e_ks = tls_ext(51, vec16(concat(u16be(29), vec16(pub_))));
        let e_alpn = tls_ext(16, vec16(w::alpn_bytes(alpn)));
        let e_tp = tls_ext(57, tp);
        let body = concat(u16be(771), random, bytes_byte(0), vec16(suites), bytes_byte(1), bytes_byte(0), vec16(concat(e_ver, e_grp, e_sig, e_ks, e_alpn, e_tp)));
        w::hs_wrap(1, body)
    }

    /// Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list.
    // local
    fn pick_cipher(s: String, p: i64, end: i64, pref: i64, has_aes: bool, has_cc: bool) -> i64 {
        if (p >= end) {
            if (pref == cipher_aes_128_gcm()) {
                if al_truthy(&(has_aes)) {
                    cipher_aes_128_gcm()
                } else {
                    0
                }
            } else if (pref == cipher_chacha20_poly1305()) {
                if al_truthy(&(has_cc)) {
                    cipher_chacha20_poly1305()
                } else {
                    0
                }
            } else if al_truthy(&(has_cc)) {
                cipher_chacha20_poly1305()
            } else if al_truthy(&(has_aes)) {
                cipher_aes_128_gcm()
            } else {
                0
            }
        } else {
            let cs = rd16(s, p);
            pick_cipher(s, al_wrap((p + 2)), end, pref, (if al_truthy(&(has_aes)) { has_aes } else { (cs == cipher_aes_128_gcm()) }), (if al_truthy(&(has_cc)) { has_cc } else { (cs == cipher_chacha20_poly1305()) }))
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

    /// Scan client key_share entries for X25519 (group 0x001d, 32-byte key), returning the key or "".
    // local
    fn find_x25519_share(s: String, p: i64, end: i64) -> String {
        if (al_wrap((p + 4)) > end) {
            ""
        } else {
            let grp = rd16(s, p);
            let kl = rd16(s, al_wrap((p + 2)));
            let nxt = al_wrap((al_wrap((p + 4)) + kl));
            if (nxt > end) {
                ""
            } else if ((grp == 29) && (kl == 32)) {
                (&s[al_wrap((p + 4))..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                find_x25519_share(s, nxt, end)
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

    /// Walk ClientHello extensions extracting supported_versions, X25519 key_share, ALPN, sig_algs and QUIC TP.
    /// Rejects duplicate extension types (RFC 8446 Section 4.2), > 64 extensions (DoS cap), and missing Ed25519 sig_alg.
    // local
    fn scan_ch_exts(s: String, p: i64, end: i64, want_alpn: String, seen: HashMap<i64, bool>, cnt: i64, v13: bool, pub_: String, alpn: String, tp: String, got_tp: bool) -> Vec<String> {
        if (p >= end) {
            vec![
                (if al_truthy(&(v13)) { "1" } else { "0" }),
                pub_,
                alpn,
                tp,
                (if al_truthy(&(got_tp)) { "1" } else { "0" })
            ]
        } else if ((al_wrap((p + 4)) > end) || (cnt >= 64)) {
            vec!["E", "", "", "", "0"]
        } else {
            let et = rd16(s, p);
            let el = rd16(s, al_wrap((p + 2)));
            let b0 = al_wrap((p + 4));
            let nxt = al_wrap((b0 + el));
            if (nxt > end) {
                vec!["E", "", "", "", "0"]
            } else if seen.contains_key(et) {
                vec!["I", "", "", "", "0"]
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
                scan_ch_exts(s, nxt, end, want_alpn, map_put(seen, et, true), al_wrap((cnt + 1)), (if al_truthy(&(v13)) { v13 } else { ok }), pub_, alpn, tp, got_tp)
            } else if (et == 13) {
                if ((el < 4) || (!((el & 1) == 0)) || (!(al_wrap((2 + rd16(s, b0))) == el))) {
                    vec!["E", "", "", "", "0"]
                } else if (!(al_truthy(&(has_u16(s, al_wrap((b0 + 2)), nxt, 2055))))) {
                    vec!["S", "", "", "", "0"]
                } else {
                    scan_ch_exts(s, nxt, end, want_alpn, map_put(seen, et, true), al_wrap((cnt + 1)), v13, pub_, alpn, tp, got_tp)
                }
            } else if (et == 51) {
                let k = if ((el >= 2) && (al_wrap((2 + rd16(s, b0))) == el)) {
                    find_x25519_share(s, al_wrap((b0 + 2)), nxt)
                } else {
                    ""
                };
                scan_ch_exts(s, nxt, end, want_alpn, map_put(seen, et, true), al_wrap((cnt + 1)), v13, (if (k.len() == 32) { k } else { pub_ }), alpn, tp, got_tp)
            } else if (et == 16) {
                let a = if ((el >= 2) && (al_wrap((2 + rd16(s, b0))) == el)) {
                    find_alpn(s, al_wrap((b0 + 2)), nxt, want_alpn)
                } else {
                    ""
                };
                scan_ch_exts(s, nxt, end, want_alpn, map_put(seen, et, true), al_wrap((cnt + 1)), v13, pub_, (if (a.len() > 0) { a } else { alpn }), tp, got_tp)
            } else if (et == 57) {
                scan_ch_exts(s, nxt, end, want_alpn, map_put(seen, et, true), al_wrap((cnt + 1)), v13, pub_, alpn, (&s[b0..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */), true)
            } else {
                scan_ch_exts(s, nxt, end, want_alpn, map_put(seen, et, true), al_wrap((cnt + 1)), v13, pub_, alpn, tp, got_tp)
            }
        }
    }

    /// Parse a standard RFC 8446 TLS 1.3 ClientHello body; err != 0 carries the RFC 9001 CRYPTO_ERROR code.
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
                    let cipher = pick_cipher(body, al_wrap((p1 + 2)), p2, cipher_pref, None, None);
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
                            let ex = scan_ch_exts(body, e0, n, want_alpn, HashMap::new(), 0, None, "", "", "", None);
                            let v13 = nth(0, ex);
                            let pub_ = nth(1, ex);
                            let alpn = nth(2, ex);
                            let tp = nth(3, ex);
                            let got_tp = (nth(4, ex) == "1");
                            if (v13 == "E") {
                                make_tlschparsed("", 0, "", "", "", 306)
                            } else if (v13 == "I") {
                                make_tlschparsed("", 0, "", "", "", 303)
                            } else if (v13 == "S") {
                                make_tlschparsed("", 0, "", "", "", 296)
                            } else if (!(v13 == "1")) {
                                make_tlschparsed("", 0, "", "", "", 326)
                            } else if (cipher == 0) {
                                make_tlschparsed("", 0, "", "", "", 296)
                            } else if (!(pub_.len() == 32)) {
                                make_tlschparsed("", 0, "", "", "", 296)
                            } else if (!(alpn == want_alpn)) {
                                make_tlschparsed("", 0, "", "", "", 376)
                            } else if (!al_truthy(&(got_tp))) {
                                make_tlschparsed("", 0, "", "", "", 365)
                            } else {
                                make_tlschparsed(sid, cipher, pub_, alpn, tp, 0)
                            }
                        }
                    }
                }
            }
        }
    }

    /// Build a standard RFC 8446 TLS 1.3 ServerHello with supported_versions and X25519 key_share.
    pub fn tls_build_sh(random: String, session_id: String, cipher: i64, pub_: String) -> String {
        let e_ver = tls_ext(43, u16be(772));
        let e_ks = tls_ext(51, concat(u16be(29), vec16(pub_)));
        let body = concat(u16be(771), random, bytes_byte(session_id.len()), session_id, u16be(cipher), bytes_byte(0), vec16(concat(e_ver, e_ks)));
        w::hs_wrap(2, body)
    }

    /// Walk ServerHello extensions extracting supported_versions (0x0304) and X25519 key_share; rejects duplicates and > 64 extensions.
    // local
    fn scan_sh_exts(s: String, p: i64, end: i64, seen: HashMap<i64, bool>, cnt: i64, v13: bool, pub_: String) -> Option<String> {
        if (p >= end) {
            if (al_truthy(&(v13)) && (pub_.len() == 32)) {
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
                    scan_sh_exts(s, nxt, end, map_put(seen, et, true), al_wrap((cnt + 1)), true, pub_)
                } else {
                    None
                }
            } else if (et == 51) {
                if ((el == 36) && (rd16(s, b0) == 29) && (rd16(s, al_wrap((b0 + 2))) == 32)) {
                    scan_sh_exts(s, nxt, end, map_put(seen, et, true), al_wrap((cnt + 1)), v13, (&s[al_wrap((b0 + 4))..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                } else {
                    None
                }
            } else {
                scan_sh_exts(s, nxt, end, map_put(seen, et, true), al_wrap((cnt + 1)), v13, pub_)
            }
        }
    }

    /// RFC 8446 Section 4.1.3 HelloRetryRequest sentinel random (SHA-256("HelloRetryRequest")).
    // local
    fn hrr_random() -> String {
        w::hexc("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c")
    }

    /// Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-x25519-pub), or nil.
    /// Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
    pub fn tls_parse_sh(body: String, cipher_pref: i64) -> Option<(i64, String)> {
        let n = body.len();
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
                    ((cs == cipher_aes_128_gcm()) || (cs == cipher_chacha20_poly1305())) &&
                    ((cipher_pref == 0) || (cs == cipher_pref))
                );
                if ((!al_truthy(&(cs_ok))) || (!(comp == 0)) || (!(al_wrap((e0 + extl)) == n))) {
                    None
                } else {
                    let pub_ = scan_sh_exts(body, e0, n, HashMap::new(), 0, None, "");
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
                            tls::acr_tls_cert_pubkey((&body[c0..c1] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                        }
                    }
                }
            }
        }
    }

    /// Build a standard RFC 8446 CertificateVerify for Ed25519 (signature scheme 0x0807).
    pub fn tls_build_cv(sig: String) -> String {
        w::hs_wrap(15, concat(u16be(2055), vec16(sig)))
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

}

