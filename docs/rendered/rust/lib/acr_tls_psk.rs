// [Alien pure view (rust) | 28 fns, 3 structs | 0 effectful]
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

pub mod acr_tls_psk {
    // export: tlsclientticket, make-tlsclientticket, tlsclientticket-cipher, tlsclientticket-psk, tlsclientticket-peer-cert, tlsclientticket-alpn, tlsserverticket, make-tlsserverticket, tlsserverticket-psk, tlsserverticket-peer-cert, tlschpsk, tls-psk-max-lifetime, tls-psk-len, tls-psk-derive-hs-secrets, tls-psk-resumption-master, tls-psk-from-nonce, tls-psk-binder-key, tls-psk-compute-binder, tls-psk-kex-modes-ext, tls-psk-seal-server-ticket, tls-psk-open-server-ticket, tls-psk-build-nst, tls-psk-parse-nst, tls-psk-encode-client-ticket, tls-psk-decode-client-ticket, tls-psk-client-fresh-p, tls-psk-append-ch-ext, tls-psk-parse-ch-ext, tls-psk-check-last-ext, tls-psk-select-identity, tls-psk-ticket-key-32

    use acr_tls_crypto::*;

    /// RFC 8446 §4.6.1 maximum ticket_lifetime: 7 days (604800 seconds).
    pub fn tls_psk_max_lifetime() -> i64 {
        604800
    }

    /// Client-side stored resumption ticket parsed from NewSessionTicket + handshake state.
    pub struct TLSClientTicket {
        pub cipher: i64,
        pub received_at: i64,
        pub lifetime: i64,
        pub age_add: i64,
        pub psk: String,
        pub alpn: String,
        pub ticket: String,
        pub peer_cert: String,
    }

    pub fn make_tlsclientticket(cipher: i64, received_at: i64, lifetime: i64, age_add: i64, psk: String, alpn: String, ticket: String, peer_cert: String) -> TLSClientTicket {
        TLSClientTicket { cipher, received_at, lifetime, age_add, psk, alpn, ticket, peer_cert }
    }

    /// Decrypted and authenticated server-side ticket payload.
    pub struct TLSServerTicket {
        pub cipher: i64,
        pub issued_at: i64,
        pub lifetime: i64,
        pub age_add: i64,
        pub psk: String,
        pub alpn: String,
        pub peer_cert: String,
    }

    pub fn make_tlsserverticket(cipher: i64, issued_at: i64, lifetime: i64, age_add: i64, psk: String, alpn: String, peer_cert: String) -> TLSServerTicket {
        TLSServerTicket { cipher, issued_at, lifetime, age_add, psk, alpn, peer_cert }
    }

    /// Parsed ClientHello pre_shared_key extension: identities (list of (identity . obfuscated-age)),
    /// binders (list of binder strings), and truncated ClientHello byte length for binder HMAC.
    pub struct TLSChPsk {
        pub identities: Vec<(String, i64)>,
        pub binders: Vec<String>,
        pub trunc_len: i64,
    }

    pub fn make_tlschpsk(identities: Vec<(String, i64)>, binders: Vec<String>, trunc_len: i64) -> TLSChPsk {
        TLSChPsk { identities, binders, trunc_len }
    }

    /// Encode an unsigned 64-bit non-negative integer as 8 big-endian bytes.
    // local
    fn u64_be(v: i64) -> String {
        concat(bytes_u32_be((v >> 32)), bytes_u32_be((v & 4294967295)))
    }

    /// Decode 8 big-endian bytes at offset off as a fixnum (valid for epoch timestamps).
    // local
    fn u64_be_at(s: String, off: i64) -> i64 {
        (al_wrap((bytes_u32be_at(s, off) << 32)) | bytes_u32be_at(s, al_wrap((off + 4))))
    }

    /// Derive a 32-byte server ticket encryption key from a raw 32-byte key or arbitrary passphrase.
    pub fn tls_psk_ticket_key_32(raw: String) -> String {
        if (raw.len() == 32) {
            raw
        } else {
            sha256(concat("alien-tls13-ticket-key:", raw))
        }
    }

    /// Resumption PSK length (the suite's Hash.length): 48 for TLS_AES_256_GCM_SHA384, else 32.
    pub fn tls_psk_len(cipher: i64) -> i64 {
        tls_cipher_hash_len(cipher)
    }

    /// Hash length of a secret: 48 for a SHA-384 secret, 32 for any other.
    // local
    fn secret_hl(secret: String) -> i64 {
        if (secret.len() == 48) {
            48
        } else {
            32
        }
    }

    /// Derive cipher's TLS 1.3 handshake secrets and record keys from a Hash.length PSK ("" for a full handshake,
    /// which uses the all-zero PSK) and the (EC)DHE shared secret (psk_dhe_ke forward secrecy).
    pub fn tls_psk_derive_hs_secrets(psk: String, shared: String, ch_sh_hash: String, cipher: i64) -> HashMap<Symbol, String> {
        let hl = tls_cipher_hash_len(cipher);
        let early = hkdf_extract_h(hl, zero_bytes(hl), (if (psk == "") { zero_bytes(hl) } else { psk }));
        let derived = derive_secret_h(hl, early, "derived", "");
        let hs = hkdf_extract_h(hl, derived, shared);
        let c_hs = hkdf_expand_label_h(hl, hs, "c hs traffic", ch_sh_hash, hl);
        let s_hs = hkdf_expand_label_h(hl, hs, "s hs traffic", ch_sh_hash, hl);
        HashMap::from([
            (sym("hs-secret"), hs),
            (sym("c-hs"), c_hs),
            (sym("s-hs"), s_hs),
            (sym("c-key"), tls_traffic_key(cipher, c_hs)),
            (sym("c-iv"), tls_traffic_iv(cipher, c_hs)),
            (sym("s-key"), tls_traffic_key(cipher, s_hs)),
            (sym("s-iv"), tls_traffic_iv(cipher, s_hs))
        ])
    }

    /// Derive resumption_master_secret from handshake_secret and transcript hash through client Finished.
    pub fn tls_psk_resumption_master(hs_secret: String, full_th: String) -> String {
        let hl = secret_hl(hs_secret);
        let derived = derive_secret_h(hl, hs_secret, "derived", "");
        let master = hkdf_extract_h(hl, derived, zero_bytes(hl));
        hkdf_expand_label_h(hl, master, "res master", full_th, hl)
    }

    /// Derive per-ticket resumption PSK: HKDF-Expand-Label(resumption_master_secret, "resumption", nonce, Hash.length).
    pub fn tls_psk_from_nonce(res_master: String, nonce: String) -> String {
        let hl = secret_hl(res_master);
        hkdf_expand_label_h(hl, res_master, "resumption", nonce, hl)
    }

    /// Derive the resumption PSK binder finished_key from a 32- or 48-byte PSK (RFC 8446 §4.2.11.2).
    pub fn tls_psk_binder_key(psk: String) -> String {
        let hl = secret_hl(psk);
        let early = hkdf_extract_h(hl, zero_bytes(hl), psk);
        let bkey = derive_secret_h(hl, early, "res binder", "");
        hkdf_expand_label_h(hl, bkey, "finished", "", hl)
    }

    /// Compute the Hash.length PSK binder HMAC over the truncated ClientHello transcript hash.
    pub fn tls_psk_compute_binder(psk: String, trunc_th: String) -> String {
        tls_hmac(secret_hl(psk), tls_psk_binder_key(psk), trunc_th)
    }

    /// Seal a server ticket blob with ChaCha20-Poly1305 under ticket-key and a 12-byte random nonce.
    pub fn tls_psk_seal_server_ticket(ticket_key: String, nonce12: String, tkt: TLSServerTicket) -> String {
        let alpn = tlsserverticket_alpn(tkt);
        let peer = tlsserverticket_peer_cert(tkt);
        let pt = concat("ATK1", bytes_u16_be(tlsserverticket_cipher(tkt)), u64_be(tlsserverticket_issued_at(tkt)), bytes_u32_be(tlsserverticket_lifetime(tkt)), bytes_u32_be(tlsserverticket_age_add(tkt)), tlsserverticket_psk(tkt), bytes_u16_be(alpn.len()), alpn, bytes_u32_be(peer.len()), peer);
        concat(nonce12, bytes_chacha20_poly1305_seal(ticket_key, nonce12, "alien-tls13-ticket-v1", pt))
    }

    /// Unseal and validate a server ticket blob; returns nil on tamper, wrong key, bad format, or expiry.
    pub fn tls_psk_open_server_ticket(ticket_key: String, blob: String, now_sec: i64) -> Option<TLSServerTicket> {
        if (blob.len() < 88) {
            None
        } else {
            let nonce = (&blob[0..12] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let ct = (&blob[12..blob.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let pt = bytes_chacha20_poly1305_open(ticket_key, nonce, "alien-tls13-ticket-v1", ct);
            let pl = (if (pt.is_none() || (pt.len() < 6)) { 32 } else { tls_psk_len(u16_be_at(pt, 4)) });
            if (pt.is_none() ||
                (pt.len() < al_wrap((28 + pl))) ||
                (!((&pt[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "ATK1"))) {
                None
            } else {
                let cipher = u16_be_at(pt, 4);
                let issued = u64_be_at(pt, 6);
                let life = bytes_u32be_at(pt, 14);
                let age_add = bytes_u32be_at(pt, 18);
                let psk = (&pt[22..al_wrap((22 + pl))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let alen = u16_be_at(pt, al_wrap((22 + pl)));
                let p_off = al_wrap((al_wrap((24 + pl)) + alen));
                if ((life > tls_psk_max_lifetime()) ||
                    (life <= 0) ||
                    (issued < 0) ||
                    (now_sec < issued) ||
                    (al_wrap((now_sec - issued)) >= life) ||
                    (al_wrap((p_off + 4)) > pt.len())) {
                    None
                } else {
                    let alpn = (&pt[al_wrap((24 + pl))..p_off] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    let plen = bytes_u32be_at(pt, p_off);
                    let p_end = al_wrap((al_wrap((p_off + 4)) + plen));
                    if (!(p_end == pt.len())) {
                        None
                    } else {
                        make_tlsserverticket(
                            cipher,
                            issued,
                            life,
                            age_add,
                            psk,
                            alpn,
                            (&pt[al_wrap((p_off + 4))..p_end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        )
                    }
                }
            }
        }
    }

    /// Build a RFC 8446 §4.6.1 NewSessionTicket handshake message (type 4).
    pub fn tls_psk_build_nst(lifetime: i64, age_add: i64, nonce: String, ticket: String) -> String {
        let life = (if (lifetime > tls_psk_max_lifetime()) { tls_psk_max_lifetime() } else { lifetime });
        let body = concat(bytes_u32_be(life), bytes_u32_be(age_add), bytes_byte(nonce.len()), nonce, bytes_u16_be(ticket.len()), ticket, bytes_u16_be(0));
        concat(bytes_byte(4), bytes_u24_be(body.len()), body)
    }

    /// Parse a validated NewSessionTicket handshake message (type 4) into a TLSClientTicket.
    /// Rejects lifetime == 0 or lifetime > 604800 (7 days, RFC 8446 §4.6.1).
    pub fn tls_psk_parse_nst(msg: String, res_master: String, cipher: i64, alpn: String, peer_cert: String, now_sec: i64) -> Option<TLSClientTicket> {
        let n = msg.len();
        if ((n < 17) || (!(al_at(msg, 0) == 4)) || (!(res_master.len() == tls_psk_len(cipher)))) {
            None
        } else {
            let life = bytes_u32be_at(msg, 4);
            let age_add = bytes_u32be_at(msg, 8);
            let nlen = al_at(msg, 12);
            let t_off = al_wrap((13 + nlen));
            if ((life <= 0) || (life > tls_psk_max_lifetime()) || (al_wrap((t_off + 2)) > n)) {
                None
            } else {
                let nonce = (&msg[13..t_off] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let tlen = u16_be_at(msg, t_off);
                let e_off = al_wrap((al_wrap((t_off + 2)) + tlen));
                if ((tlen == 0) || (al_wrap((e_off + 2)) > n)) {
                    None
                } else {
                    let psk = tls_psk_from_nonce(res_master, nonce);
                    let tkt = (&msg[al_wrap((t_off + 2))..e_off] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    make_tlsclientticket(cipher, now_sec, life, age_add, psk, alpn, tkt, peer_cert)
                }
            }
        }
    }

    /// Serialize a TLSClientTicket to an opaque binary string for caller storage.
    pub fn tls_psk_encode_client_ticket(tkt: TLSClientTicket) -> String {
        let alpn = tlsclientticket_alpn(tkt);
        let blob = tlsclientticket_ticket(tkt);
        let peer = tlsclientticket_peer_cert(tkt);
        concat("ACT1", bytes_u16_be(tlsclientticket_cipher(tkt)), u64_be(tlsclientticket_received_at(tkt)), bytes_u32_be(tlsclientticket_lifetime(tkt)), bytes_u32_be(tlsclientticket_age_add(tkt)), tlsclientticket_psk(tkt), bytes_u16_be(alpn.len()), alpn, bytes_u16_be(blob.len()), blob, bytes_u32_be(peer.len()), peer)
    }

    /// Keep cached tickets usable only inside their original wall-clock lifetime.
    pub fn tls_psk_client_fresh_p(tkt: TLSClientTicket, now_sec: i64) -> bool {
        let received = tlsclientticket_received_at(tkt);
        (
            (received >= 0) &&
            ((now_sec >= received) && (al_wrap((now_sec - received)) < tlsclientticket_lifetime(tkt)))
        )
    }

    /// Deserialize a TLSClientTicket from a binary string; returns nil if malformed or expired.
    pub fn tls_psk_decode_client_ticket(s: String, now_sec: i64) -> Option<TLSClientTicket> {
        if ((s.len() < 62) ||
            (!((&s[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "ACT1")) ||
            (s.len() < al_wrap((30 + tls_psk_len(u16_be_at(s, 4)))))) {
            None
        } else {
            let cipher = u16_be_at(s, 4);
            let pl = tls_psk_len(cipher);
            let recv_at = u64_be_at(s, 6);
            let life = bytes_u32be_at(s, 14);
            let age_add = bytes_u32be_at(s, 18);
            let psk = (&s[22..al_wrap((22 + pl))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let alen = u16_be_at(s, al_wrap((22 + pl)));
            let b_off = al_wrap((al_wrap((24 + pl)) + alen));
            if ((life <= 0) ||
                (life > tls_psk_max_lifetime()) ||
                (recv_at < 0) ||
                (now_sec < recv_at) ||
                (al_wrap((now_sec - recv_at)) >= life) ||
                (al_wrap((b_off + 2)) > s.len())) {
                None
            } else {
                let alpn = (&s[al_wrap((24 + pl))..b_off] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let blen = u16_be_at(s, b_off);
                let p_off = al_wrap((al_wrap((b_off + 2)) + blen));
                if ((blen == 0) || (al_wrap((p_off + 4)) > s.len())) {
                    None
                } else {
                    let blob = (&s[al_wrap((b_off + 2))..p_off] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    let plen = bytes_u32be_at(s, p_off);
                    let p_end = al_wrap((al_wrap((p_off + 4)) + plen));
                    if (!(p_end == s.len())) {
                        None
                    } else {
                        make_tlsclientticket(
                            cipher,
                            recv_at,
                            life,
                            age_add,
                            psk,
                            alpn,
                            blob,
                            (&s[al_wrap((p_off + 4))..p_end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        )
                    }
                }
            }
        }
    }

    /// Build psk_key_exchange_modes extension (45) offering only psk_dhe_ke (1).
    pub fn tls_psk_kex_modes_ext() -> String {
        concat(bytes_u16_be(45), bytes_u16_be(2), bytes_byte(1), bytes_byte(1))
    }

    /// Append psk_key_exchange_modes (45) + pre_shared_key (41, LAST extension!) to an existing ClientHello
    /// message and fill the exact binder HMAC over the truncated transcript (prefix || truncated ClientHello),
    /// hashed with the ticket suite's hash (binder length bl = Hash.length).
    pub fn tls_psk_append_ch_ext(ch_base: String, tkt: TLSClientTicket, now_sec: i64, transcript_pfx: String) -> String {
        let bl = tls_psk_len(tlsclientticket_cipher(tkt));
        let age_s = al_wrap((now_sec - tlsclientticket_received_at(tkt)));
        let age_ms = (if (age_s < 0) { 0 } else { al_wrap((age_s * 1000)) });
        let obf_age = (al_wrap((age_ms + tlsclientticket_age_add(tkt))) & 4294967295);
        let ident = tlsclientticket_ticket(tkt);
        let id_entry = concat(bytes_u16_be(ident.len()), ident, bytes_u32_be(obf_age));
        let psk_ext_len = al_wrap((al_wrap((2 + id_entry.len())) + al_wrap((3 + bl))));
        let psk_prefix = concat(tls_psk_kex_modes_ext(), bytes_u16_be(41), bytes_u16_be(psk_ext_len), bytes_u16_be(id_entry.len()), id_entry);
        let add_total = al_wrap((psk_prefix.len() + al_wrap((3 + bl))));
        let sid_len = al_at(ch_base, 38);
        let cs_off = al_wrap((39 + sid_len));
        let cs_len = u16_be_at(ch_base, cs_off);
        let comp_off = al_wrap((al_wrap((cs_off + 2)) + cs_len));
        let comp_len = al_at(ch_base, comp_off);
        let ext_len_off = al_wrap((al_wrap((comp_off + 1)) + comp_len));
        let old_ext_len = u16_be_at(ch_base, ext_len_off);
        let new_ext_len = al_wrap((old_ext_len + add_total));
        let old_body_len = u24_be_at(ch_base, 1);
        let new_body_len = al_wrap((old_body_len + add_total));
        if (new_ext_len > 65535) {
            ch_base
        } else {
            let trunc_ch = concat(bytes_byte(1), bytes_u24_be(new_body_len), (&ch_base[4..ext_len_off] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_u16_be(new_ext_len), (&ch_base[al_wrap((ext_len_off + 2))..ch_base.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), psk_prefix);
            let binder = tls_psk_compute_binder(tlsclientticket_psk(tkt), tls_hash(bl, concat(transcript_pfx, trunc_ch)));
            concat(trunc_ch, bytes_u16_be(al_wrap((1 + bl))), bytes_byte(bl), binder)
        }
    }

    /// Walk ClientHello extensions to verify extension 41 (if present) is strictly the LAST extension.
    // local
    fn tls_psk_last_ext_loop(ch: String, off: i64, end: i64, seen_psk: bool) -> bool {
        if (off == end) {
            true
        } else if al_truthy(&(seen_psk)) {
            None
        } else if (al_wrap((off + 4)) > end) {
            None
        } else {
            let etype = u16_be_at(ch, off);
            let elen = u16_be_at(ch, al_wrap((off + 2)));
            let nxt = al_wrap((al_wrap((off + 4)) + elen));
            if (nxt > end) {
                None
            } else {
                tls_psk_last_ext_loop(ch, nxt, end, (etype == 41))
            }
        }
    }

    /// Return true iff ClientHello extensions are well-formed and pre_shared_key (41), if present, is last.
    pub fn tls_psk_check_last_ext(ch: String) -> bool {
        if (ch.len() < 44) {
            None
        } else {
            let sid_len = al_at(ch, 38);
            let cs_off = al_wrap((39 + sid_len));
            if (al_wrap((cs_off + 2)) > ch.len()) {
                None
            } else {
                let cs_len = u16_be_at(ch, cs_off);
                let comp_off = al_wrap((al_wrap((cs_off + 2)) + cs_len));
                if (al_wrap((comp_off + 1)) > ch.len()) {
                    None
                } else {
                    let ext_off = al_wrap((al_wrap((comp_off + 1)) + al_at(ch, comp_off)));
                    if (al_wrap((ext_off + 2)) > ch.len()) {
                        None
                    } else {
                        let ext_end = al_wrap((al_wrap((ext_off + 2)) + u16_be_at(ch, ext_off)));
                        if (!(ext_end == ch.len())) {
                            None
                        } else {
                            tls_psk_last_ext_loop(ch, al_wrap((ext_off + 2)), ext_end, None)
                        }
                    }
                }
            }
        }
    }

    /// Parse PskIdentity list inside pre_shared_key extension body.
    // local
    fn tls_psk_parse_ids(body: String, off: i64, end: i64, acc: Vec<(String, i64)>) -> Option<Vec<(String, i64)>> {
        if (off == end) {
            reverse(acc)
        } else if (al_wrap((off + 6)) > end) {
            None
        } else {
            let ilen = u16_be_at(body, off);
            let a_off = al_wrap((al_wrap((off + 2)) + ilen));
            let nxt = al_wrap((a_off + 4));
            if ((ilen == 0) || (nxt > end)) {
                None
            } else {
                tls_psk_parse_ids(body, nxt, end, cons(
                    cons(
                        (&body[al_wrap((off + 2))..a_off] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        bytes_u32be_at(body, a_off)
                    ),
                    acc
                ))
            }
        }
    }

    /// Parse PskBinderEntry list inside pre_shared_key extension body.
    // local
    fn tls_psk_parse_binders(body: String, off: i64, end: i64, acc: Vec<String>) -> Option<Vec<String>> {
        if (off == end) {
            reverse(acc)
        } else if (off >= end) {
            None
        } else {
            let blen = al_at(body, off);
            let nxt = al_wrap((al_wrap((off + 1)) + blen));
            if ((blen < 32) || (nxt > end)) {
                None
            } else {
                tls_psk_parse_binders(body, nxt, end, cons(
                    (&body[al_wrap((off + 1))..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    acc
                ))
            }
        }
    }

    /// Parse ClientHello pre_shared_key extension body (verified to be the last extension in ch).
    pub fn tls_psk_parse_ch_ext(ch: String, body: String) -> Option<TLSChPsk> {
        let n = body.len();
        if (n < 6) {
            None
        } else {
            let ids_len = u16_be_at(body, 0);
            let b_off = al_wrap((2 + ids_len));
            if (al_wrap((b_off + 2)) > n) {
                None
            } else {
                let b_len = u16_be_at(body, b_off);
                let b_end = al_wrap((al_wrap((b_off + 2)) + b_len));
                if (!(b_end == n)) {
                    None
                } else {
                    let ids = tls_psk_parse_ids(body, 2, b_off, None);
                    let binders = tls_psk_parse_binders(body, al_wrap((b_off + 2)), b_end, None);
                    if (ids.is_none() || binders.is_none() || (!(ids.len() == binders.len()))) {
                        None
                    } else {
                        make_tlschpsk(ids, binders, al_wrap((ch.len() - al_wrap((2 + b_len)))))
                    }
                }
            }
        }
    }

    /// Unmask the uint32 wire age and compare with elapsed server time. Allow 10 seconds
    /// for ticket delivery, client/server clock granularity, and handshake transit.
    // local
    fn tls_psk_age_ok(tkt: TLSServerTicket, wire_age: i64, now_sec: i64) -> bool {
        let age_ms = (al_wrap((wire_age - tlsserverticket_age_add(tkt))) & 4294967295);
        let elapsed_ms = al_wrap((al_wrap((now_sec - tlsserverticket_issued_at(tkt))) * 1000));
        let delta = al_wrap((age_ms - elapsed_ms));
        ((delta >= -10000) && (delta <= 10000))
    }

    /// Walk offered PSK identities/binders to select the first valid, unexpired, suite/ALPN-matching ticket and
    /// verify its binder in constant time. Returns (cons index TLSServerTicket), (cons -1 ticket) when the selected
    /// ticket's binder fails (RFC 8446 4.2.11: the server MUST abort), or nil when no ticket is usable.
    // local
    fn tls_psk_select_loop(ids: Vec<(String, i64)>, binders: Vec<String>, idx: i64, ticket_key: String, trunc_th: String, cipher: i64, alpn: String, require_client: bool, now_sec: i64) -> Option<(i64, TLSServerTicket)> {
        if (ids.is_none() || binders.is_none()) {
            None
        } else {
            let blob = head(head(ids));
            let binder = head(binders);
            let tkt = tls_psk_open_server_ticket(ticket_key, blob, now_sec);
            if ((!tkt.is_none()) &&
                al_truthy(&(tls_psk_age_ok(tkt, tail(head(ids)), now_sec))) &&
                (tlsserverticket_cipher(tkt) == cipher) &&
                (tlsserverticket_alpn(tkt) == alpn) &&
                ((!al_truthy(&(require_client))) || (!(tlsserverticket_peer_cert(tkt) == "")))) {
                if al_truthy(&(bytes_ct_eq(binder, tls_psk_compute_binder(tlsserverticket_psk(tkt), trunc_th)))) {
                    cons(idx, tkt)
                } else {
                    cons(-1, tkt)
                }
            } else {
                tls_psk_select_loop(tail(ids), tail(binders), al_wrap((idx + 1)), ticket_key, trunc_th, cipher, alpn, require_client, now_sec)
            }
        }
    }

    /// Select a matching PSK identity from ClientHello pre_shared_key extension; nil falls back to full handshake
    /// and a negative index means the selected ticket's binder failed (abort the handshake).
    pub fn tls_psk_select_identity(ch_psk: TLSChPsk, ch: String, transcript_pfx: String, ticket_key: String, cipher: i64, alpn: String, require_client: bool, now_sec: i64) -> Option<(i64, TLSServerTicket)> {
        let trunc_th = tls_th(
            cipher,
            concat(transcript_pfx, (&ch[0..tlschpsk_trunc_len(ch_psk)] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        );
        tls_psk_select_loop(tlschpsk_identities(ch_psk), tlschpsk_binders(ch_psk), 0, ticket_key, trunc_th, cipher, alpn, require_client, now_sec)
    }

}

