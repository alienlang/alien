// [Alien pure view (rust) | 117 fns, 8 structs | 0 effectful]
// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and
// panics past the i128 range, and an integer literal outside it is a compile error.
pub type AlienInt = i128;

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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_tls_sansio_core {
    // export: sansio-cs-aes128-gcm, sansio-cs-aes256-gcm, sansio-cs-chacha20, sansio-suite-gcm, sansio-suite-chacha, sansio-limit-gcm, sansio-limit-chacha, sansio-stage-ch-sent, sansio-stage-sh-done, sansio-stage-ee-done, sansio-stage-cert-done, sansio-stage-cv-done, sansio-stage-ready, sansiocfg, make-sansiocfg, sansiocfg-p, sansiocfg-tls-mode, sansiocfg-kex-policy, sansiocfg-sni, sansiocfg-alpn, sansiocfg-ca-ders, sansiocfg-pins, sansiocfg-tx-record-limit, sansiopeerinfo, make-sansiopeerinfo, sansiopeerinfo-p, sansiopeerinfo-leaf-pubkey, sansiopeerinfo-cert-verify-pubkey, sansiopeerinfo-san-dns, sansiopeerinfo-san-ip, sansiopeerinfo-san-ok, sansiopeerinfo-chain-ok, sansiopeerinfo-pin-ok, sansiopeerinfo-kex-hybrid, sansiopeerinfo-alpn, sansiopeerinfo-not-before-ms, sansiopeerinfo-not-after-ms, sansiopeerinfo-cert-count, sansiopeerinfo-cert-chain-bytes, sansiopeerinfo-cert-bounds, sansiopeerinfo-aead-limit, sansiocorectx, make-sansiocorectx, sansiocorectx-p, sansiocorectx-ctx-id, sansiocorectx-epoch, sansiocorectx-tx-seq, sansiocorectx-rx-seq, sansiocorectx-aead-limit, sansiocorectx-suite-id, sansiocorectx-wiped, sansiocorectx-slot-handle, sansiocorectx-hs-state, sansioappev, sansevnone, sansevplaintext, sansevclosenotify, sansevkeyupdate, sansevfatalalert, sansiostep, sansstepok, sansstepdone, sansstepretry, sansstepfatal, sansio-wipe-ctx-slots!, sansio-ctx-slots-live-p, sansio-init-ch, sansio-on-hs-record, sansio-open-app, sansio-seal-app, sansio-seal-key-update, sansio-seal-close-notify, sansio-scrub-ctx!, sansio-x509-pubkey-pin, sansio-build-server-flight, sansio-self-test-fixture, sansio-build-record, sansio-tls-nonce, sansio-hkdf-label

    use result as r;

    use acr_tls_crypto as tc;

    use acr_tls_pqc as pqc;

    use crypto as c;

    use crypto_mlkem as kem;

    use x509 as x509;

    use x509_ext as xext;

    use x509_verify as xver;

    use x509_crypto as xc;

    use x509_pqc as xpqc;

    /// IANA TLS 1.3 cipher suite identifiers.
    pub fn sansio_cs_aes128_gcm() -> i64 {
        4865
    }

    /// IANA TLS_AES_256_GCM_SHA384 (0x1302).
    pub fn sansio_cs_aes256_gcm() -> i64 {
        4866
    }

    /// IANA TLS_CHACHA20_POLY1305_SHA256 (0x1303).
    pub fn sansio_cs_chacha20() -> i64 {
        4867
    }

    /// OsNet cipher-suite-id constants (1 = AES-GCM, 2 = ChaCha20-Poly1305).
    pub fn sansio_suite_gcm() -> i64 {
        1
    }

    /// OsNet cipher-suite-id for ChaCha20-Poly1305.
    pub fn sansio_suite_chacha() -> i64 {
        2
    }

    /// Per-key AEAD sequence ceilings matching os_net_tls_access (2^23 GCM, 2^48 - 1 ChaCha20).
    pub fn sansio_limit_gcm() -> i64 {
        8388608
    }

    /// Per-key AEAD sequence ceiling for ChaCha20-Poly1305 (2^48 - 1).
    pub fn sansio_limit_chacha() -> i64 {
        281474976710655
    }

    /// Handshake progression stages encoded in hs-state.
    pub fn sansio_stage_ch_sent() -> i64 {
        1
    }

    /// ServerHello verified; handshake secrets installed in SecretSlots.
    pub fn sansio_stage_sh_done() -> i64 {
        2
    }

    /// EncryptedExtensions verified.
    pub fn sansio_stage_ee_done() -> i64 {
        3
    }

    /// Server Certificate message parsed.
    pub fn sansio_stage_cert_done() -> i64 {
        4
    }

    /// Server CertificateVerify signature verified against leaf key.
    pub fn sansio_stage_cv_done() -> i64 {
        5
    }

    /// Handshake complete; application SecretSlots installed.
    pub fn sansio_stage_ready() -> i64 {
        6
    }

    /// Hard resource caps aligned with RFC 8446 and os_net_tls_native.
    // local
    fn max_plaintext() -> i64 {
        16384
    }

    // local
    fn max_ciphertext() -> i64 {
        16640
    }

    // local
    fn max_transcript() -> i64 {
        24576
    }

    // local
    fn max_hs_frag() -> i64 {
        16384
    }

    // local
    fn max_cert_chain_bytes() -> i64 {
        12288
    }

    // local
    fn max_classical_certs() -> i64 {
        4
    }

    // local
    fn max_pqc_certs() -> i64 {
        2
    }

    /// TLS NamedGroup identifiers (RFC 8446 & draft-ietf-tls-ecdhe-mlkem).
    // local
    fn grp_x25519() -> i64 {
        29
    }

    // local
    fn grp_x25519_mlkem768() -> i64 {
        4588
    }

    /// Client configuration projected from TlsSansIoConfig.
    pub struct SansIoCfg {
        pub tls_mode: i64,
        pub kex_policy: i64,
        pub sni: String,
        pub alpn: String,
        pub ca_ders: Vec<String>,
        pub pins: Vec<String>,
        pub tx_record_limit: i64,
    }

    pub fn make_sansiocfg(tls_mode: i64, kex_policy: i64, sni: String, alpn: String, ca_ders: Vec<String>, pins: Vec<String>, tx_record_limit: i64) -> SansIoCfg {
        SansIoCfg { tls_mode, kex_policy, sni, alpn, ca_ders, pins, tx_record_limit }
    }

    /// Authenticated server certificate and session facts produced on HANDSHAKE_DONE.
    pub struct SansIoPeerInfo {
        pub leaf_pubkey: String,
        pub cert_verify_pubkey: String,
        pub san_dns: Vec<String>,
        pub san_ip: Vec<String>,
        pub san_ok: bool,
        pub chain_ok: bool,
        pub pin_ok: bool,
        pub kex_hybrid: bool,
        pub alpn: String,
        pub not_before_ms: i64,
        pub not_after_ms: i64,
        pub cert_count: i64,
        pub cert_chain_bytes: i64,
        pub cert_bounds: Vec<(i64, i64)>,
        pub aead_limit: i64,
    }

    pub fn make_sansiopeerinfo(leaf_pubkey: String, cert_verify_pubkey: String, san_dns: Vec<String>, san_ip: Vec<String>, san_ok: bool, chain_ok: bool, pin_ok: bool, kex_hybrid: bool, alpn: String, not_before_ms: i64, not_after_ms: i64, cert_count: i64, cert_chain_bytes: i64, cert_bounds: Vec<(i64, i64)>, aead_limit: i64) -> SansIoPeerInfo {
        SansIoPeerInfo { leaf_pubkey, cert_verify_pubkey, san_dns, san_ip, san_ok, chain_ok, pin_ok, kex_hybrid, alpn, not_before_ms, not_after_ms, cert_count, cert_chain_bytes, cert_bounds, aead_limit }
    }

    /// Core affine session context mirroring TlsCryptoCtx + opaque non-secret hs-state.
    pub struct SansIoCoreCtx {
        pub ctx_id: i64,
        pub epoch: i64,
        pub tx_seq: i64,
        pub rx_seq: i64,
        pub aead_limit: i64,
        pub suite_id: i64,
        pub wiped: bool,
        pub slot_handle: i64,
        pub hs_state: String,
    }

    pub fn make_sansiocorectx(ctx_id: i64, epoch: i64, tx_seq: i64, rx_seq: i64, aead_limit: i64, suite_id: i64, wiped: bool, slot_handle: i64, hs_state: String) -> SansIoCoreCtx {
        SansIoCoreCtx { ctx_id, epoch, tx_seq, rx_seq, aead_limit, suite_id, wiped, slot_handle, hs_state }
    }

    /// Decrypted post-handshake application/control event emitted ONLY post-AEAD.
    #[derive(Debug, Clone, PartialEq)]
    pub enum SansIoAppEv {
        SansEvNone,
        SansEvPlaintext(String),
        SansEvCloseNotify,
        SansEvKeyUpdate(bool),
        SansEvFatalAlert(i64),
    }

    /// Disjoint affine outcome for every core operation.
    #[derive(Debug, Clone, PartialEq)]
    pub enum SansIoStep {
        SansStepOk(SansIoCoreCtx, String, SansIoAppEv),
        SansStepDone(SansIoCoreCtx, String, SansIoPeerInfo),
        SansStepRetry(SansIoCoreCtx, String),
        SansStepFatal(i64, String),
    }

    /// Internal unpacked handshake progress blob (zero plaintext secret keys).
    pub struct HsState {
        pub stage: i64,
        pub kex_hybrid: bool,
        pub hs_rx_seq: i64,
        pub wrapped_sec: String,
        pub transcript: String,
        pub frag_buf: String,
        pub alpn: String,
        pub cert_ders: Vec<String>,
        pub cv_pubkey: String,
    }

    pub fn make_hsstate(stage: i64, kex_hybrid: bool, hs_rx_seq: i64, wrapped_sec: String, transcript: String, frag_buf: String, alpn: String, cert_ders: Vec<String>, cv_pubkey: String) -> HsState {
        HsState { stage, kex_hybrid, hs_rx_seq, wrapped_sec, transcript, frag_buf, alpn, cert_ders, cv_pubkey }
    }

    /// Unpacked 4-slot SecretSlot handle bag + 2-bit cipher tag (zero secret bytes).
    pub struct SlotBag {
        pub ctag: i64,
        pub s0: i64,
        pub s1: i64,
        pub s2: i64,
        pub s3: i64,
    }

    pub fn make_slotbag(ctag: i64, s0: i64, s1: i64, s2: i64, s3: i64) -> SlotBag {
        SlotBag { ctag, s0, s1, s2, s3 }
    }

    /// Append a 16-bit big-endian unsigned integer to an affine strbuf.
    // local
    // !unique: sb: !strbuf, -> !strbuf
    fn push_u16_be(sb: Strbuf, v: i64) -> Strbuf {
        let s1: Strbuf = strbuf_push_byte_bang(sb, ((v >> 8) & 255)); // !unique
        strbuf_push_byte_bang(s1, (v & 255))
    }

    /// Append a 24-bit big-endian unsigned integer to an affine strbuf.
    // local
    // !unique: sb: !strbuf, -> !strbuf
    fn push_u24_be(sb: Strbuf, v: i64) -> Strbuf {
        let s1: Strbuf = strbuf_push_byte_bang(sb, ((v >> 16) & 255)); // !unique
        let s2: Strbuf = strbuf_push_byte_bang(s1, ((v >> 8) & 255)); // !unique
        strbuf_push_byte_bang(s2, (v & 255))
    }

    /// Append a 32-bit big-endian unsigned integer to an affine strbuf.
    // local
    // !unique: sb: !strbuf, -> !strbuf
    fn push_u32_be(sb: Strbuf, v: i64) -> Strbuf {
        let s1: Strbuf = strbuf_push_byte_bang(sb, ((v >> 24) & 255)); // !unique
        let s2: Strbuf = strbuf_push_byte_bang(s1, ((v >> 16) & 255)); // !unique
        let s3: Strbuf = strbuf_push_byte_bang(s2, ((v >> 8) & 255)); // !unique
        strbuf_push_byte_bang(s3, (v & 255))
    }

    /// Append a 16-bit little-endian unsigned integer to an affine strbuf.
    // local
    // !unique: sb: !strbuf, -> !strbuf
    fn push_u16_le(sb: Strbuf, v: i64) -> Strbuf {
        let s1: Strbuf = strbuf_push_byte_bang(sb, (v & 255)); // !unique
        strbuf_push_byte_bang(s1, ((v >> 8) & 255))
    }

    /// Append a 64-bit little-endian unsigned integer to an affine strbuf.
    // local
    // !unique: sb: !strbuf, -> !strbuf
    fn push_u64_le(sb: Strbuf, v: i64) -> Strbuf {
        let s1: Strbuf = strbuf_push_byte_bang(sb, (v & 255)); // !unique
        let s2: Strbuf = strbuf_push_byte_bang(s1, ((v >> 8) & 255)); // !unique
        let s3: Strbuf = strbuf_push_byte_bang(s2, ((v >> 16) & 255)); // !unique
        let s4: Strbuf = strbuf_push_byte_bang(s3, ((v >> 24) & 255)); // !unique
        let s5: Strbuf = strbuf_push_byte_bang(s4, ((v >> 32) & 255)); // !unique
        let s6: Strbuf = strbuf_push_byte_bang(s5, ((v >> 40) & 255)); // !unique
        let s7: Strbuf = strbuf_push_byte_bang(s6, ((v >> 48) & 255)); // !unique
        strbuf_push_byte_bang(s7, ((v >> 56) & 255))
    }

    /// Decode an unsigned 32-bit big-endian integer from s at offset i.
    // local
    fn u32_be_at(s: String, i: i64) -> i64 {
        (al_wrap((al_at(s, i) << 24)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 16)) | (al_wrap((al_at(s, al_wrap((i + 2))) << 8)) | al_at(s, al_wrap((i + 3))))))
    }

    /// Append a 32-bit length-prefixed byte string to an affine strbuf.
    // local
    // !unique: sb: !strbuf, -> !strbuf
    fn push_lv32(sb: Strbuf, s: String) -> Strbuf {
        let s1: Strbuf = push_u32_be(sb, s.len()); // !unique
        strbuf_push_str_bang(s1, s)
    }

    /// Read one 32-bit length-prefixed byte string from blob at off, returning (value . next-off).
    // local
    fn read_lv32(blob: String, off: i64) -> Option<(String, i64)> {
        let n = blob.len();
        if (al_wrap((off + 4)) > n) {
            None
        } else {
            let l = u32_be_at(blob, off);
            let st = al_wrap((off + 4));
            let en = al_wrap((st + l));
            if ((l < 0) || (en > n)) {
                None
            } else {
                cons((&blob[st..en] /* approximate: byte-string sub, panics off a UTF-8 boundary */), en)
            }
        }
    }

    /// Append a 64-bit big-endian integer (56-bit SecretSlot handle) to an affine strbuf.
    // local
    // !unique: sb: !strbuf, -> !strbuf
    fn push_u64_be(sb: Strbuf, v: i64) -> Strbuf {
        let s1: Strbuf = strbuf_push_byte_bang(sb, ((v >> 56) & 255)); // !unique
        let s2: Strbuf = strbuf_push_byte_bang(s1, ((v >> 48) & 255)); // !unique
        let s3: Strbuf = strbuf_push_byte_bang(s2, ((v >> 40) & 255)); // !unique
        let s4: Strbuf = strbuf_push_byte_bang(s3, ((v >> 32) & 255)); // !unique
        let s5: Strbuf = strbuf_push_byte_bang(s4, ((v >> 24) & 255)); // !unique
        let s6: Strbuf = strbuf_push_byte_bang(s5, ((v >> 16) & 255)); // !unique
        let s7: Strbuf = strbuf_push_byte_bang(s6, ((v >> 8) & 255)); // !unique
        strbuf_push_byte_bang(s7, (v & 255))
    }

    /// Decode an unsigned 64-bit big-endian integer (56-bit SecretSlot handle) from s at offset i.
    // local
    fn u64_be_at(s: String, i: i64) -> i64 {
        let hi = u32_be_at(s, i);
        let lo = u32_be_at(s, al_wrap((i + 4)));
        (al_wrap((hi << 32)) | lo)
    }

    /// Encode a 34-byte SlotBag header ('R' = READY or 'H' = handshake || ctag || 4 x u64_be handles).
    // local
    fn encode_slot_bag(tag_byte: i64, b: SlotBag) -> String {
        let sb: Strbuf = strbuf_new(34); // !unique
        let sb_2: Strbuf = strbuf_push_byte_bang(sb, tag_byte); // !unique
        let sb_3: Strbuf = strbuf_push_byte_bang(sb_2, (slotbag_ctag(b) & 3)); // !unique
        let sb_4: Strbuf = push_u64_be(sb_3, slotbag_s0(b)); // !unique
        let sb_5: Strbuf = push_u64_be(sb_4, slotbag_s1(b)); // !unique
        let sb_6: Strbuf = push_u64_be(sb_5, slotbag_s2(b)); // !unique
        let sb_7: Strbuf = push_u64_be(sb_6, slotbag_s3(b)); // !unique
        strbuf_to_str(sb_7)
    }

    /// Decode the 34-byte SlotBag prefix from hs-state when matching expected tag-byte (0 = accept 'R' or 'H').
    // local
    fn decode_slot_bag(s: String, want_tag: i64) -> Option<SlotBag> {
        if (s.len() < 34) {
            None
        } else {
            let tb = al_at(s, 0);
            let ct = al_at(s, 1);
            if ((ct > 3) ||
                ((want_tag == 0) && (!((tb == 82) || (tb == 72)))) ||
                ((want_tag > 0) && (!(tb == want_tag)))) {
                None
            } else {
                make_slotbag(ct, u64_be_at(s, 2), u64_be_at(s, 10), u64_be_at(s, 18), u64_be_at(s, 26))
            }
        }
    }

    /// Map 2-bit cipher tag (1..3) to IANA TLS 1.3 cipher suite ID (4865..4867), else 0.
    // local
    fn ctag_to_cipher(ctag: i64) -> i64 {
        if (ctag == 1) {
            sansio_cs_aes128_gcm()
        } else if (ctag == 2) {
            sansio_cs_aes256_gcm()
        } else if (ctag == 3) {
            sansio_cs_chacha20()
        } else {
            0
        }
    }

    /// Map IANA TLS 1.3 cipher suite ID (4865..4867) to 2-bit cipher tag (1..3), else 0.
    // local
    fn cipher_to_ctag(cipher: i64) -> i64 {
        if (cipher == sansio_cs_aes128_gcm()) {
            1
        } else if (cipher == sansio_cs_aes256_gcm()) {
            2
        } else if (cipher == sansio_cs_chacha20()) {
            3
        } else {
            0
        }
    }

    /// Map IANA cipher suite ID to SecretSlot HKDF hash algorithm ID (1=SHA-256, 2=SHA-384).
    // local
    fn cipher_to_halg(cipher: i64) -> i64 {
        if (cipher == sansio_cs_aes256_gcm()) {
            2
        } else {
            1
        }
    }

    /// Map IANA cipher suite ID to OsNet suite-id (1=GCM, 2=ChaCha20).
    // local
    fn cipher_to_suite_id(cipher: i64) -> i64 {
        if (cipher == sansio_cs_chacha20()) {
            sansio_suite_chacha()
        } else {
            sansio_suite_gcm()
        }
    }

    /// Map IANA cipher suite ID to its per-key AEAD sequence ceiling.
    // local
    fn cipher_to_aead_limit(cipher: i64) -> i64 {
        if (cipher == sansio_cs_chacha20()) {
            sansio_limit_chacha()
        } else {
            sansio_limit_gcm()
        }
    }

    /// Deterministically wipe all four SecretSlot handles in a SlotBag (idempotent on 0/already-wiped).
    // local
    fn wipe_slot_bag_bang(b: SlotBag) -> bool {
        pqc::tls_slot_wipe_all_bang(slotbag_s0(b), slotbag_s1(b), slotbag_s2(b), slotbag_s3(b))
    }

    /// Deterministically wipe every SecretSlot referenced by ctx (bag handles plus primary slot-handle).
    pub fn sansio_wipe_ctx_slots_bang(ctx: SansIoCoreCtx) -> bool {
        let sh = sansiocorectx_slot_handle(ctx);
        let bag = decode_slot_bag(sansiocorectx_hs_state(ctx), 0);
        let _w1 = (if (!bag.is_none()) { wipe_slot_bag_bang(bag) } else { true });
        let _w2 = (if (sh > 0) { secret_slot_wipe_bang(sh) } else { None });
        true
    }

    /// Resolve IANA TLS 1.3 cipher suite ID from (suite-id, pair-slot-len) in READY mode (0 if invalid).
    // local
    fn ready_slot_cipher(suite_id: i64, pair_len: i64) -> i64 {
        if ((suite_id == sansio_suite_gcm()) && (pair_len == 64)) {
            sansio_cs_aes128_gcm()
        } else if ((suite_id == sansio_suite_gcm()) && (pair_len == 96)) {
            sansio_cs_aes256_gcm()
        } else if ((suite_id == sansio_suite_chacha()) && (pair_len == 64)) {
            sansio_cs_chacha20()
        } else {
            0
        }
    }

    /// True iff ctx is live, post-Ready (epoch >= 1), hs-state == "", and its paired SecretSlot is live.
    pub fn sansio_ctx_slots_live_p(ctx: SansIoCoreCtx) -> bool {
        let sh = sansiocorectx_slot_handle(ctx);
        if (!al_truthy(&(sansiocorectx_wiped(ctx)))) {
            if (sansiocorectx_epoch(ctx) >= 1) {
                if (sansiocorectx_hs_state(ctx) == "") {
                    if (sh > 0) {
                        if al_truthy(&(secret_slot_live_p(sh))) {
                            (ready_slot_cipher(sansiocorectx_suite_id(ctx), secret_slot_len(sh)) > 0)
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

    /// Build a 5-byte RFC 8446 record header + payload (legacy_record_version = 0x0303 or 0x0301 for CH).
    pub fn sansio_build_record(rec_type: i64, ver_lo: i64, payload: String) -> String {
        let plen = payload.len();
        let sb: Strbuf = strbuf_new(al_wrap((5 + plen))); // !unique
        let sb_2: Strbuf = strbuf_push_byte_bang(sb, (rec_type & 255)); // !unique
        let sb_3: Strbuf = strbuf_push_byte_bang(sb_2, 3); // !unique
        let sb_4: Strbuf = strbuf_push_byte_bang(sb_3, (ver_lo & 255)); // !unique
        let sb_5: Strbuf = push_u16_be(sb_4, plen); // !unique
        let sb_6: Strbuf = strbuf_push_str_bang(sb_5, payload); // !unique
        strbuf_to_str(sb_6)
    }

    /// Build an RFC 8446 Section 7.1 HkdfLabel wire info string for secret-slot-hkdf-expand / -iv12.
    pub fn sansio_hkdf_label(out_len: i64, label: String, context: String) -> String {
        let full = concat("tls13 ", label);
        let sb: Strbuf = strbuf_new(al_wrap((4 + al_wrap((full.len() + context.len()))))); // !unique
        let sb_2: Strbuf = push_u16_be(sb, out_len); // !unique
        let sb_3: Strbuf = strbuf_push_byte_bang(sb_2, full.len()); // !unique
        let sb_4: Strbuf = strbuf_push_str_bang(sb_3, full); // !unique
        let sb_5: Strbuf = strbuf_push_byte_bang(sb_4, context.len()); // !unique
        let sb_6: Strbuf = strbuf_push_str_bang(sb_5, context); // !unique
        strbuf_to_str(sb_6)
    }

    /// Compute the 12-byte RFC 8446 Section 5.3 per-record AEAD nonce = iv XOR (0^4 || u64_be(seq)).
    pub fn sansio_tls_nonce(iv: String, seq: i64) -> String {
        let sb: Strbuf = strbuf_new(12); // !unique
        let sb_2: Strbuf = strbuf_push_byte_bang(sb, al_at(iv, 0)); // !unique
        let sb_3: Strbuf = strbuf_push_byte_bang(sb_2, al_at(iv, 1)); // !unique
        let sb_4: Strbuf = strbuf_push_byte_bang(sb_3, al_at(iv, 2)); // !unique
        let sb_5: Strbuf = strbuf_push_byte_bang(sb_4, al_at(iv, 3)); // !unique
        let sb_6: Strbuf = strbuf_push_byte_bang(sb_5, (al_at(iv, 4) ^ ((seq >> 56) & 255))); // !unique
        let sb_7: Strbuf = strbuf_push_byte_bang(sb_6, (al_at(iv, 5) ^ ((seq >> 48) & 255))); // !unique
        let sb_8: Strbuf = strbuf_push_byte_bang(sb_7, (al_at(iv, 6) ^ ((seq >> 40) & 255))); // !unique
        let sb_9: Strbuf = strbuf_push_byte_bang(sb_8, (al_at(iv, 7) ^ ((seq >> 32) & 255))); // !unique
        let sb_10: Strbuf = strbuf_push_byte_bang(sb_9, (al_at(iv, 8) ^ ((seq >> 24) & 255))); // !unique
        let sb_11: Strbuf = strbuf_push_byte_bang(sb_10, (al_at(iv, 9) ^ ((seq >> 16) & 255))); // !unique
        let sb_12: Strbuf = strbuf_push_byte_bang(sb_11, (al_at(iv, 10) ^ ((seq >> 8) & 255))); // !unique
        let sb_13: Strbuf = strbuf_push_byte_bang(sb_12, (al_at(iv, 11) ^ (seq & 255))); // !unique
        strbuf_to_str(sb_13)
    }

    /// Strip RFC 8446 Section 5.4 trailing zero padding from decrypted TLSInnerPlaintext; returns (ct . body).
    // local
    fn strip_inner_loop(inner: String, i: i64) -> Option<(i64, String)> {
        if (i < 0) {
            None
        } else if (al_at(inner, i) == 0) {
            strip_inner_loop(inner, al_wrap((i - 1)))
        } else {
            cons(
                al_at(inner, i),
                (&inner[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        }
    }

    /// Parse decrypted TLSInnerPlaintext into (content-type . body) or nil if empty/all-zero.
    // local
    fn strip_inner(inner: String) -> Option<(i64, String)> {
        if (inner.len() == 0) {
            None
        } else {
            strip_inner_loop(inner, al_wrap((inner.len() - 1)))
        }
    }

    /// Derive a deterministic positive 52-bit session ctx-id from seed32 (zero secret exposure).
    // local
    fn seed_to_ctx_id(seed32: String) -> i64 {
        let d = sha256(concat("AOS-TLS13-CTXID-V1", seed32));
        let lo = u32_be_at(d, 0);
        let hi = (u32_be_at(d, 4) & 1048575);
        let v = (al_wrap((hi << 32)) | lo);
        if (v <= 0) {
            1
        } else {
            v
        }
    }

    /// Serialize list of certificate DER blobs as u16_be(count) || lv32(der_0) || ...
    // local
    // !unique: sb: !strbuf
    fn encode_der_list_loop(ders: Vec<String>, sb: Strbuf) -> String {
        if ders.is_none() {
            strbuf_to_str(sb)
        } else {
            encode_der_list_loop(tail(ders), push_lv32(sb, head(ders)))
        }
    }

    /// Serialize list of certificate DER blobs into one length-prefixed binary blob.
    // local
    fn encode_der_list(ders: Vec<String>) -> String {
        encode_der_list_loop(ders, push_u16_be(strbuf_new(64), ders.len()))
    }

    /// Decode count length-prefixed DER blobs from blob starting at off.
    // local
    fn decode_der_list_loop(blob: String, off: i64, rem: i64, acc: Vec<String>) -> r::Result<Vec<String>, String> {
        if (rem <= 0) {
            if (off == blob.len()) {
                r::ok(reverse(acc))
            } else {
                r::err("ERR_STATE")
            }
        } else {
            let pr = read_lv32(blob, off);
            if pr.is_none() {
                r::err("ERR_STATE")
            } else {
                decode_der_list_loop(blob, tail(pr), al_wrap((rem - 1)), cons(head(pr), acc))
            }
        }
    }

    /// Decode an encoded DER certificate list blob.
    // local
    fn decode_der_list(blob: String) -> r::Result<Vec<String>, String> {
        if (blob.len() < 2) {
            r::err("ERR_STATE")
        } else {
            decode_der_list_loop(blob, 2, tc::u16_be_at(blob, 0), None)
        }
    }

    /// Encode non-secret HsState into an opaque binary string stored on TlsCryptoCtx during handshake.
    // local
    fn encode_hs_state(hs: HsState) -> String {
        let cd_blob = encode_der_list(hsstate_cert_ders(hs));
        let sb: Strbuf = strbuf_new(256); // !unique
        let sb_2: Strbuf = strbuf_push_byte_bang(sb, hsstate_stage(hs)); // !unique
        let sb_3: Strbuf = strbuf_push_byte_bang(sb_2, (if al_truthy(&(hsstate_kex_hybrid(hs))) { 1 } else { 0 })); // !unique
        let sb_4: Strbuf = push_u32_be(sb_3, hsstate_hs_rx_seq(hs)); // !unique
        let sb_5: Strbuf = push_lv32(sb_4, hsstate_wrapped_sec(hs)); // !unique
        let sb_6: Strbuf = push_lv32(sb_5, hsstate_transcript(hs)); // !unique
        let sb_7: Strbuf = push_lv32(sb_6, hsstate_frag_buf(hs)); // !unique
        let sb_8: Strbuf = push_lv32(sb_7, hsstate_alpn(hs)); // !unique
        let sb_9: Strbuf = push_lv32(sb_8, cd_blob); // !unique
        let sb_10: Strbuf = push_lv32(sb_9, hsstate_cv_pubkey(hs)); // !unique
        strbuf_to_str(sb_10)
    }

    /// Encode 34-byte 'H' SlotBag + non-secret HsState into opaque hs-state string.
    // local
    fn encode_hs_blob(bag: SlotBag, hs: HsState) -> String {
        concat(encode_slot_bag(72, bag), encode_hs_state(hs))
    }

    /// Decode opaque binary HsState string; returns nil on any truncation or framing error.
    // local
    fn decode_hs_state(s: String) -> Option<HsState> {
        if (s.len() < 6) {
            None
        } else {
            let stage = al_at(s, 0);
            let hyb = (al_at(s, 1) == 1);
            let rx_seq = u32_be_at(s, 2);
            let p1 = read_lv32(s, 6);
            if p1.is_none() {
                None
            } else {
                let p2 = read_lv32(s, tail(p1));
                if p2.is_none() {
                    None
                } else {
                    let p3 = read_lv32(s, tail(p2));
                    if p3.is_none() {
                        None
                    } else {
                        let p4 = read_lv32(s, tail(p3));
                        if p4.is_none() {
                            None
                        } else {
                            let p5 = read_lv32(s, tail(p4));
                            if p5.is_none() {
                                None
                            } else {
                                let p6 = read_lv32(s, tail(p5));
                                if (p6.is_none() || (!(tail(p6) == s.len()))) {
                                    None
                                } else {
                                    let __xar_m = decode_der_list(head(p5));
                                    if false {
                                        None
                                    } else if false {
                                        make_hsstate(stage, hyb, rx_seq, head(p1), head(p2), head(p3), head(p4), ders, head(p6))
                                    } else {
                                        None
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// Decode 34-byte 'H' SlotBag + HsState from ctx.hs-state; returns nil on any error.
    // local
    fn decode_hs_blob(s: String) -> Option<(SlotBag, HsState)> {
        let bag = decode_slot_bag(s, 72);
        if bag.is_none() {
            None
        } else {
            let hs = decode_hs_state((&s[34..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if hs.is_none() {
                None
            } else {
                cons(bag, hs)
            }
        }
    }

    /// Wrap a 4-byte RFC 8446 Handshake header (msg_type || u24_be(len)) around body.
    // local
    fn hs_msg(typ: i64, body: String) -> String {
        let sb: Strbuf = strbuf_new(al_wrap((4 + body.len()))); // !unique
        let sb_2: Strbuf = strbuf_push_byte_bang(sb, (typ & 255)); // !unique
        let sb_3: Strbuf = push_u24_be(sb_2, body.len()); // !unique
        let sb_4: Strbuf = strbuf_push_str_bang(sb_3, body); // !unique
        strbuf_to_str(sb_4)
    }

    /// Encode one TLS extension (u16_be(ext_type) || u16_be(len(body)) || body).
    // local
    fn tls_ext(typ: i64, body: String) -> String {
        let sb: Strbuf = strbuf_new(al_wrap((4 + body.len()))); // !unique
        let sb_2: Strbuf = push_u16_be(sb, typ); // !unique
        let sb_3: Strbuf = push_u16_be(sb_2, body.len()); // !unique
        let sb_4: Strbuf = strbuf_push_str_bang(sb_3, body); // !unique
        strbuf_to_str(sb_4)
    }

    /// True iff sni is non-empty and is a DNS hostname (not an IPv4/IPv6 literal, RFC 6066 §3).
    // local
    fn sni_is_dns_p(sni: String) -> bool {
        if (sni.len() == 0) {
            None
        } else {
            let __xar_m = xext::x509_parse_ip_bytes(sni);
            if false {
                None
            } else if false {
                true
            } else {
                None
            }
        }
    }

    /// Build server_name (0x0000) extension for DNS hostname sni, or "" for empty/IP literal.
    // local
    fn build_sni_ext(sni: String) -> String {
        if (!al_truthy(&(sni_is_dns_p(sni)))) {
            ""
        } else {
            let hl = sni.len();
            let sb: Strbuf = strbuf_new(al_wrap((5 + hl))); // !unique
            let sb_2: Strbuf = push_u16_be(sb, al_wrap((3 + hl))); // !unique
            let sb_3: Strbuf = strbuf_push_byte_bang(sb_2, 0); // !unique
            let sb_4: Strbuf = push_u16_be(sb_3, hl); // !unique
            let sb_5: Strbuf = strbuf_push_str_bang(sb_4, sni); // !unique
            tls_ext(0, strbuf_to_str(sb_5))
        }
    }

    /// Build ALPN (0x0010) extension offering one protocol name, or "" when alpn is empty.
    // local
    fn build_alpn_ext(alpn: String) -> String {
        let al = alpn.len();
        if ((al <= 0) || (al > 255)) {
            ""
        } else {
            let sb: Strbuf = strbuf_new(al_wrap((3 + al))); // !unique
            let sb_2: Strbuf = push_u16_be(sb, al_wrap((1 + al))); // !unique
            let sb_3: Strbuf = strbuf_push_byte_bang(sb_2, al); // !unique
            let sb_4: Strbuf = strbuf_push_str_bang(sb_3, alpn); // !unique
            tls_ext(16, strbuf_to_str(sb_4))
        }
    }

    /// Build signature_algorithms (0x000d) extension covering Ed25519, ECDSA, RSA-PSS, and ML-DSA.
    // local
    fn build_sigalgs_ext() -> String {
        let sb: Strbuf = strbuf_new(22); // !unique
        let sb_2: Strbuf = push_u16_be(sb, 20); // !unique
        let sb_3: Strbuf = push_u16_be(sb_2, 2055); // !unique
        let sb_4: Strbuf = push_u16_be(sb_3, 1027); // !unique
        let sb_5: Strbuf = push_u16_be(sb_4, 1283); // !unique
        let sb_6: Strbuf = push_u16_be(sb_5, 1539); // !unique
        let sb_7: Strbuf = push_u16_be(sb_6, 2052); // !unique
        let sb_8: Strbuf = push_u16_be(sb_7, 2053); // !unique
        let sb_9: Strbuf = push_u16_be(sb_8, 2054); // !unique
        let sb_10: Strbuf = push_u16_be(sb_9, 2308); // !unique
        let sb_11: Strbuf = push_u16_be(sb_10, 2309); // !unique
        let sb_12: Strbuf = push_u16_be(sb_11, 2310); // !unique
        tls_ext(13, strbuf_to_str(sb_12))
    }

    /// Encode one KeyShareEntry (u16_be(group) || u16_be(len) || key_exchange).
    // local
    fn encode_key_share_entry(grp: i64, share: String) -> String {
        let sb: Strbuf = strbuf_new(al_wrap((4 + share.len()))); // !unique
        let sb_2: Strbuf = push_u16_be(sb, grp); // !unique
        let sb_3: Strbuf = push_u16_be(sb_2, share.len()); // !unique
        let sb_4: Strbuf = strbuf_push_str_bang(sb_3, share); // !unique
        strbuf_to_str(sb_4)
    }

    /// Build an RFC 8446 ClientHello handshake message offering TLS 1.3 only, X25519MLKEM768 (+ X25519 if classic allowed).
    // local
    fn build_client_hello(ch_rand: String, hyb_share: String, x_share: String, kex_policy: i64, sni: String, alpn: String) -> String {
        let groups_body = if (kex_policy == 1) {
            {
                let sb: Strbuf = strbuf_new(4); // !unique
                let sb_2: Strbuf = push_u16_be(sb, 2); // !unique
                let sb_3: Strbuf = push_u16_be(sb_2, grp_x25519_mlkem768()); // !unique
                strbuf_to_str(sb_3)
            }
        } else {
            {
                let sb: Strbuf = strbuf_new(6); // !unique
                let sb_2: Strbuf = push_u16_be(sb, 4); // !unique
                let sb_3: Strbuf = push_u16_be(sb_2, grp_x25519_mlkem768()); // !unique
                let sb_4: Strbuf = push_u16_be(sb_3, grp_x25519()); // !unique
                strbuf_to_str(sb_4)
            }
        };
        let ks_entries = if (kex_policy == 1) {
            encode_key_share_entry(grp_x25519_mlkem768(), hyb_share)
        } else {
            concat(encode_key_share_entry(grp_x25519_mlkem768(), hyb_share), encode_key_share_entry(grp_x25519(), x_share))
        };
        let ks_body = {
            let sb: Strbuf = strbuf_new(al_wrap((2 + ks_entries.len()))); // !unique
            let sb_2: Strbuf = push_u16_be(sb, ks_entries.len()); // !unique
            let sb_3: Strbuf = strbuf_push_str_bang(sb_2, ks_entries); // !unique
            strbuf_to_str(sb_3)
        };
        let sv_body = {
            let sb: Strbuf = strbuf_new(3); // !unique
            let sb_2: Strbuf = strbuf_push_byte_bang(sb, 2); // !unique
            let sb_3: Strbuf = strbuf_push_byte_bang(sb_2, 3); // !unique
            let sb_4: Strbuf = strbuf_push_byte_bang(sb_3, 4); // !unique
            strbuf_to_str(sb_4)
        };
        let exts = concat(build_sni_ext(sni), concat(tls_ext(43, sv_body), concat(tls_ext(10, groups_body), concat(tls_ext(51, ks_body), concat(build_sigalgs_ext(), build_alpn_ext(alpn))))));
        let sb: Strbuf = strbuf_new(al_wrap((64 + exts.len()))); // !unique
        let sb_2: Strbuf = strbuf_push_byte_bang(sb, 3); // !unique
        let sb_3: Strbuf = strbuf_push_byte_bang(sb_2, 3); // !unique
        let sb_4: Strbuf = strbuf_push_str_bang(sb_3, ch_rand); // !unique
        let sb_5: Strbuf = strbuf_push_byte_bang(sb_4, 0); // !unique
        let sb_6: Strbuf = push_u16_be(sb_5, 6); // !unique
        let sb_7: Strbuf = push_u16_be(sb_6, sansio_cs_aes128_gcm()); // !unique
        let sb_8: Strbuf = push_u16_be(sb_7, sansio_cs_aes256_gcm()); // !unique
        let sb_9: Strbuf = push_u16_be(sb_8, sansio_cs_chacha20()); // !unique
        let sb_10: Strbuf = strbuf_push_byte_bang(sb_9, 1); // !unique
        let sb_11: Strbuf = strbuf_push_byte_bang(sb_10, 0); // !unique
        let sb_12: Strbuf = push_u16_be(sb_11, exts.len()); // !unique
        let sb_13: Strbuf = strbuf_push_str_bang(sb_12, exts); // !unique
        hs_msg(1, strbuf_to_str(sb_13))
    }

    /// Parse a length-prefixed TLS extension block starting at off into a map (rejects duplicates/truncation).
    // local
    fn parse_exts_loop(s: String, pos: i64, end: i64, acc: HashMap<i64, String>) -> Option<HashMap<i64, String>> {
        if (pos == end) {
            acc
        } else if (al_wrap((pos + 4)) > end) {
            None
        } else {
            let et = tc::u16_be_at(s, pos);
            let el = tc::u16_be_at(s, al_wrap((pos + 2)));
            let vs = al_wrap((pos + 4));
            let ve = al_wrap((vs + el));
            if ((ve > end) || acc.contains_key(et)) {
                None
            } else {
                parse_exts_loop(s, ve, end, map_put(acc, et, (&s[vs..ve] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
            }
        }
    }

    /// Parse u16_be(ext_len) || extensions filling exact remainder of s from off to len(s).
    // local
    fn parse_exts_exact(s: String, off: i64) -> Option<HashMap<i64, String>> {
        let n = s.len();
        if (al_wrap((off + 2)) > n) {
            None
        } else {
            let el = tc::u16_be_at(s, off);
            let st = al_wrap((off + 2));
            let en = al_wrap((st + el));
            if (!(en == n)) {
                None
            } else {
                parse_exts_loop(s, st, en, HashMap::new())
            }
        }
    }

    /// RFC 8446 Section 4.1.3 HelloRetryRequest special server_random sentinel (32 bytes).
    // local
    fn hrr_magic_random() -> String {
        let sb: Strbuf = strbuf_new(32); // !unique
        let sb_2: Strbuf = push_u32_be(sb, 3475090804); // !unique
        let sb_3: Strbuf = push_u32_be(sb_2, 3852067089); // !unique
        let sb_4: Strbuf = push_u32_be(sb_3, 3189574658); // !unique
        let sb_5: Strbuf = push_u32_be(sb_4, 510048401); // !unique
        let sb_6: Strbuf = push_u32_be(sb_5, 3265368342); // !unique
        let sb_7: Strbuf = push_u32_be(sb_6, 2060159582); // !unique
        let sb_8: Strbuf = push_u32_be(sb_7, 127797730); // !unique
        let sb_9: Strbuf = push_u32_be(sb_8, 3366466460); // !unique
        strbuf_to_str(sb_9)
    }

    /// True iff server_random carries RFC 8446 Section 4.1.3 HRR magic or TLS 1.1/1.2 downgrade sentinel.
    // local
    fn server_random_bad_p(rnd: String) -> bool {
        (
            (!(rnd.len() == 32)) ||
            (
                (rnd == hrr_magic_random()) ||
                (
                    ((&rnd[24..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "DOWNGRD") &&
                    ((al_at(rnd, 31) == 0) || (al_at(rnd, 31) == 1))
                )
            )
        )
    }

    /// Parsed ServerHello fields (cipher, named-group, peer key_exchange bytes).
    pub struct ParsedSH {
        pub cipher: i64,
        pub group: i64,
        pub share: String,
    }

    pub fn make_parsedsh(cipher: i64, group: i64, share: String) -> ParsedSH {
        ParsedSH { cipher, group, share }
    }

    /// Parse and strictly validate an RFC 8446 ServerHello handshake message against kex-policy.
    // local
    fn parse_server_hello(msg: String, kex_policy: i64) -> Option<ParsedSH> {
        let n = msg.len();
        if ((n < 42) ||
            (!(al_at(msg, 0) == 2)) ||
            (!(al_wrap((4 + tc::u24_be_at(msg, 1))) == n)) ||
            (!(al_at(msg, 4) == 3)) ||
            (!(al_at(msg, 5) == 3))) {
            None
        } else {
            let rnd = (&msg[6..38] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let sid_len = al_at(msg, 38);
            let cs_off = al_wrap((39 + sid_len));
            if (al_truthy(&(server_random_bad_p(rnd))) || (!(sid_len == 0)) || (al_wrap((cs_off + 3)) > n)) {
                None
            } else {
                let cipher = tc::u16_be_at(msg, cs_off);
                let comp = al_at(msg, al_wrap((cs_off + 2)));
                let exts = parse_exts_exact(msg, al_wrap((cs_off + 3)));
                if ((!(comp == 0)) ||
                    (cipher_to_ctag(cipher) == 0) ||
                    exts.is_none() ||
                    (!(exts.len() == 2)) ||
                    (!exts.contains_key(43)) ||
                    (!exts.contains_key(51))) {
                    None
                } else {
                    let sv = exts.get(43);
                    let ks = exts.get(51);
                    if ((!(sv.len() == 2)) || (!(al_at(sv, 0) == 3)) || (!(al_at(sv, 1) == 4)) || (ks.len() < 4)) {
                        None
                    } else {
                        let grp = tc::u16_be_at(ks, 0);
                        let klen = tc::u16_be_at(ks, 2);
                        let share = if (al_wrap((4 + klen)) == ks.len()) {
                            (&ks[4..ks.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        } else {
                            ""
                        };
                        if ((grp == grp_x25519_mlkem768()) && (klen == 1120) && (share.len() == 1120)) {
                            make_parsedsh(cipher, grp, share)
                        } else if ((kex_policy == 0) && (grp == grp_x25519()) && (klen == 32) && (share.len() == 32)) {
                            make_parsedsh(cipher, grp, share)
                        } else {
                            None
                        }
                    }
                }
            }
        }
    }

    /// Parse EncryptedExtensions (msg_type = 8), returning selected ALPN ("" when absent) or nil on violation.
    // local
    fn parse_encrypted_exts(msg: String, offered_alpn: String) -> Option<String> {
        let n = msg.len();
        if ((n < 6) || (!(al_at(msg, 0) == 8)) || (!(al_wrap((4 + tc::u24_be_at(msg, 1))) == n))) {
            None
        } else {
            let exts = parse_exts_exact(msg, 4);
            if exts.is_none() {
                None
            } else {
                let has_sni = exts.contains_key(0);
                let has_grp = exts.contains_key(10);
                let has_alpn = exts.contains_key(16);
                let expected_n = al_wrap(((if al_truthy(&(has_sni)) { 1 } else { 0 }) + al_wrap(((if al_truthy(&(has_grp)) { 1 } else { 0 }) + (if al_truthy(&(has_alpn)) { 1 } else { 0 })))));
                let sni_ok = ((!al_truthy(&(has_sni))) || (exts.get(0) == ""));
                let grp_ok = if (!al_truthy(&(has_grp))) {
                    true
                } else {
                    {
                        let g = exts.get(10);
                        let gl = g.len();
                        ((gl >= 4) && (((gl & 1) == 0) && (tc::u16_be_at(g, 0) == al_wrap((gl - 2)))))
                    }
                };
                if ((!(exts.len() == expected_n)) || (!al_truthy(&(sni_ok))) || (!al_truthy(&(grp_ok)))) {
                    None
                } else if (!al_truthy(&(has_alpn))) {
                    ""
                } else {
                    let ab = exts.get(16);
                    let an = ab.len();
                    if ((an < 4) || (!(tc::u16_be_at(ab, 0) == al_wrap((an - 2))))) {
                        None
                    } else {
                        let nl = al_at(ab, 2);
                        if ((nl <= 0) || (!(al_wrap((3 + nl)) == an))) {
                            None
                        } else {
                            let sel = (&ab[3..an] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                            if ((offered_alpn.len() > 0) && (sel == offered_alpn)) {
                                sel
                            } else {
                                None
                            }
                        }
                    }
                }
            }
        }
    }

    /// Parse RFC 8446 Section 4.4.2 certificate_list entries, enforcing count, byte cap, and empty cert exts.
    // local
    fn parse_cert_entries(s: String, pos: i64, end: i64, cnt: i64, tot: i64, acc: Vec<String>) -> Option<Vec<String>> {
        if (pos == end) {
            if acc.is_none() {
                None
            } else {
                reverse(acc)
            }
        } else if ((cnt >= max_classical_certs()) || (al_wrap((pos + 3)) > end)) {
            None
        } else {
            let clen = tc::u24_be_at(s, pos);
            let cs = al_wrap((pos + 3));
            let ce = al_wrap((cs + clen));
            if ((clen <= 0) || (al_wrap((ce + 2)) > end) || (al_wrap((tot + clen)) > max_cert_chain_bytes())) {
                None
            } else {
                let ext_len = tc::u16_be_at(s, ce);
                if (!(ext_len == 0)) {
                    None
                } else {
                    parse_cert_entries(s, al_wrap((ce + 2)), end, al_wrap((cnt + 1)), al_wrap((tot + clen)), cons((&s[cs..ce] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
                }
            }
        }
    }

    /// Parse an RFC 8446 Certificate message (msg_type = 11), returning non-empty DER list or nil.
    // local
    fn parse_cert_msg(msg: String) -> Option<Vec<String>> {
        let n = msg.len();
        if ((n < 8) ||
            (!(al_at(msg, 0) == 11)) ||
            (!(al_wrap((4 + tc::u24_be_at(msg, 1))) == n)) ||
            (!(al_at(msg, 4) == 0))) {
            None
        } else {
            let list_len = tc::u24_be_at(msg, 5);
            if ((list_len <= 0) || (!(al_wrap((8 + list_len)) == n))) {
                None
            } else {
                parse_cert_entries(msg, 8, n, 0, 0, None)
            }
        }
    }

    /// Parse an RFC 8446 CertificateVerify message (msg_type = 15), returning (scheme . sig) or nil.
    // local
    fn parse_cert_verify_msg(msg: String) -> Option<(i64, String)> {
        let n = msg.len();
        if ((n < 8) || (!(al_at(msg, 0) == 15)) || (!(al_wrap((4 + tc::u24_be_at(msg, 1))) == n))) {
            None
        } else {
            let scheme = tc::u16_be_at(msg, 4);
            let slen = tc::u16_be_at(msg, 6);
            if ((slen <= 0) || (!(al_wrap((8 + slen)) == n))) {
                None
            } else {
                cons(scheme, (&msg[8..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        }
    }

    /// Convert a positive BigInt RSA modulus to canonical big-endian bytes of exact width ceil(bits/8).
    // local
    fn rsa_modulus_bytes(n: AlienInt, bits: i64) -> Option<String> {
        let w = (al_wrap((bits + 7)) >> 3);
        if (w <= 0) {
            None
        } else {
            let __xar_m = xc::uint_to_bytes_be(n, w);
            if false {
                b
            } else if false {
                None
            } else {
                None
            }
        }
    }

    /// Extract canonical AOSN1-PK-V1 (kind-str, raw-key-bytes, exponent) from an X509PublicKey.
    // local
    fn spki_pin_tuple(pub_: xext::X509publickey) -> Option<(String, String, i64)> {
        let __xar_m = pub_;
        if false {
            if (k.len() == 32) {
                vec!["ed25519", k, 0]
            } else {
                None
            }
        } else if false {
            if (al_eq(curve, sym("p256")) && (pt.len() == 65)) {
                vec!["p256", pt, 0]
            } else {
                None
            }
        } else if false {
            if ((e < 3) || (e > 4294967295)) {
                None
            } else {
                let ei = f64_to_int(f64(e));
                let nb = rsa_modulus_bytes(n, bits);
                if (nb.is_none() || ((ei & 1) == 0)) {
                    None
                } else {
                    vec!["rsa", nb, ei]
                }
            }
        } else if false {
            if ((e < 3) || (e > 4294967295)) {
                None
            } else {
                let ei = f64_to_int(f64(e));
                let nb = rsa_modulus_bytes(n, bits);
                if (nb.is_none() || ((ei & 1) == 0)) {
                    None
                } else {
                    vec!["rsa", nb, ei]
                }
            }
        } else if false {
            let ks = (if (lvl == 44) { "mldsa44" } else { (if (lvl == 65) { "mldsa65" } else { (if (lvl == 87) { "mldsa87" } else { "" }) }) });
            if ((ks.len() > 0) && (k.len() == xpqc::mldsa_pk_len(lvl))) {
                vec![ks, k, 0]
            } else {
                None
            }
        } else if false {
            None
        } else {
            None
        }
    }

    /// Compute exact AOSN1-PK-V1 32-byte key pin matching os_net_tls_host:
    /// SHA-256("AOSN1-PK-V1" || u16_le(len(kind)) || kind || u16_le(len(key)) || key || u64_le(exp)).
    pub fn sansio_x509_pubkey_pin(pub_: xext::X509publickey) -> r::Result<String, String> {
        let tup = spki_pin_tuple(pub_);
        if tup.is_none() {
            r::err("ERR_ARG")
        } else {
            let ks = al_at(tup, 0);
            let kb = al_at(tup, 1);
            let exp = al_at(tup, 2);
            let sb: Strbuf = strbuf_new(al_wrap((23 + al_wrap((ks.len() + kb.len()))))); // !unique
            let sb_2: Strbuf = strbuf_push_str_bang(sb, "AOSN1-PK-V1"); // !unique
            let sb_3: Strbuf = push_u16_le(sb_2, ks.len()); // !unique
            let sb_4: Strbuf = strbuf_push_str_bang(sb_3, ks); // !unique
            let sb_5: Strbuf = push_u16_le(sb_4, kb.len()); // !unique
            let sb_6: Strbuf = strbuf_push_str_bang(sb_5, kb); // !unique
            let sb_7: Strbuf = push_u64_le(sb_6, exp); // !unique
            r::ok(sha256(strbuf_to_str(sb_7)))
        }
    }

    /// Return non-empty canonical leaf public key bytes for K15 consistency checks.
    // local
    fn spki_canonical_bytes(pub_: xext::X509publickey) -> String {
        let __xar_m = pub_;
        if false {
            k
        } else if false {
            pt
        } else if false {
            let nb = rsa_modulus_bytes(n, bits);
            if nb.is_none() {
                ""
            } else {
                nb
            }
        } else if false {
            let nb = rsa_modulus_bytes(n, bits);
            if nb.is_none() {
                ""
            } else {
                nb
            }
        } else if false {
            k
        } else if false {
            ""
        } else {
            None
        }
    }

    /// Check whether 32-byte pin matches any 32-byte entry in pins using constant-time equality.
    // local
    fn pin_matches_any_p(pin: String, pins: Vec<String>) -> bool {
        if pins.is_none() {
            None
        } else if ((pin.len() == 32) &&
            (head(pins).len() == 32) &&
            al_truthy(&(tc::bytes_ct_eq(pin, head(pins))))) {
            true
        } else {
            pin_matches_any_p(pin, tail(pins))
        }
    }

    /// Verify RFC 8446 Section 4.4.3 server CertificateVerify signature with strict key-type & curve binding.
    // local
    fn verify_server_cv(scheme: i64, sig: String, pub_: xext::X509publickey, th_cert: String) -> bool {
        let cv_msg = concat("                                                                ", concat("TLS 1.3, server CertificateVerify", concat(bytes_byte(0), th_cert)));
        let salg = (if (scheme == 2055) { xext::make_sigalg("", sym("ed25519"), None) } else { (if (scheme == 1027) { xext::make_sigalg("", sym("ecdsa-sha256"), None) } else { (if (scheme == 1283) { xext::make_sigalg("", sym("ecdsa-sha384"), None) } else { (if (scheme == 1539) { xext::make_sigalg("", sym("ecdsa-sha512"), None) } else { (if (scheme == 2052) { xext::make_sigalg("", sym("rsa-pss"), xext::make_pssparams(sym("sha256"), sym("sha256"), 32)) } else { (if (scheme == 2053) { xext::make_sigalg("", sym("rsa-pss"), xext::make_pssparams(sym("sha384"), sym("sha384"), 48)) } else { (if (scheme == 2054) { xext::make_sigalg("", sym("rsa-pss"), xext::make_pssparams(sym("sha512"), sym("sha512"), 64)) } else { (if (scheme == 2308) { xext::make_sigalg("", sym("mldsa44"), None) } else { (if (scheme == 2309) { xext::make_sigalg("", sym("mldsa65"), None) } else { (if (scheme == 2310) { xext::make_sigalg("", sym("mldsa87"), None) } else { None }) }) }) }) }) }) }) }) }) });
        let curve_ok = {
            let __xar_m = pub_;
            if false {
                if (scheme == 1027) {
                    al_eq(curve, sym("p256"))
                } else if (scheme == 1283) {
                    al_eq(curve, sym("p384"))
                } else if (scheme == 1539) {
                    al_eq(curve, sym("p521"))
                } else {
                    None
                }
            } else {
                true
            }
        };
        if (salg.is_none() || (!al_truthy(&(curve_ok)))) {
            None
        } else {
            let __xar_m = xver::x509_verify_signature(cv_msg, salg, sig, pub_, 2048, None);
            if false {
                ok
            } else if false {
                None
            } else {
                None
            }
        }
    }

    /// Parse a list of raw DER certificates strictly via lib/x509.aln, capping Unix timestamps at RFC 5280 year 9999.
    // local
    fn parse_der_certs_loop(ders: Vec<String>, acc: Vec<xext::X509cert>) -> P {
        let result = if ders.is_none() {
            reverse(acc)
        } else {
            {
                let __xar_m = x509::x509_parse_der(head(ders));
                if false {
                    None
                } else if false {
                    let nb = xext::x509cert_not_before_unix(cert);
                    let na = xext::x509cert_not_after_unix(cert);
                    if ((nb < 0) || (na < 0) || (nb > na) || (nb > 253402300799) || (na > 253402300799)) {
                        None
                    } else {
                        parse_der_certs_loop(tail(ders), cons(cert, acc))
                    }
                } else {
                    None
                }
            }
        };
        debug_assert!(al_truthy(&(vec![xext::x509cert])));
        result
    }

    /// True iff any certificate in cs uses an ML-DSA public key (triggers 2-cert PQC chain cap).
    // local
    fn any_mldsa_cert_p(cs: Vec<xext::X509cert>) -> bool {
        if cs.is_none() {
            None
        } else {
            let is_pq = {
                let __xar_m = xext::x509cert_spki(head(cs));
                if false {
                    true
                } else {
                    None
                }
            };
            if al_truthy(&(is_pq)) {
                true
            } else {
                any_mldsa_cert_p(tail(cs))
            }
        }
    }

    /// Sum raw DER byte lengths across a list of DER strings.
    // local
    fn sum_der_bytes(ders: Vec<String>, acc: i64) -> i64 {
        if ders.is_none() {
            acc
        } else {
            sum_der_bytes(tail(ders), al_wrap((acc + head(ders).len())))
        }
    }

    /// Project (not-before-ms . not-after-ms) bounds for every certificate in a list.
    // local
    fn certs_to_bounds_ms(cs: Vec<xext::X509cert>, acc: Vec<(i64, i64)>) -> Vec<(i64, i64)> {
        if cs.is_none() {
            reverse(acc)
        } else {
            let c0 = head(cs);
            let nb = al_wrap((xext::x509cert_not_before_unix(c0) * 1000));
            let na = al_wrap((xext::x509cert_not_after_unix(c0) * 1000));
            certs_to_bounds_ms(tail(cs), cons(cons(nb, na), acc))
        }
    }

    /// Verify that whole interval [lo-ms, hi-ms] lies inside [nb-ms, na-ms] for every pair in bounds.
    // local
    fn bounds_cover_interval_p(bounds: Vec<(i64, i64)>, lo_ms: i64, hi_ms: i64) -> bool {
        if bounds.is_none() {
            true
        } else if ((lo_ms < head(head(bounds))) || (hi_ms > tail(head(bounds)))) {
            None
        } else {
            bounds_cover_interval_p(tail(bounds), lo_ms, hi_ms)
        }
    }

    /// Evaluate full peer certificate, SAN, PIN, and whole-interval [lo-ms, hi-ms] CA chain verification.
    // local
    fn evaluate_peer_info(cfg: SansIoCfg, hs: HsState, cipher: i64, tq: i64, lo_ms: i64, hi_ms: i64) -> r::Result<SansIoPeerInfo, String> {
        let ders = hsstate_cert_ders(hs);
        let certs = parse_der_certs_loop(ders, None);
        if (certs.is_none() || (al_truthy(&(any_mldsa_cert_p(certs))) && (certs.len() > max_pqc_certs()))) {
            r::err("ERR_NET_PROTO")
        } else {
            let leaf = head(certs);
            let inters = tail(certs);
            let pub_ = xext::x509cert_spki(leaf);
            let leaf_pk = spki_canonical_bytes(pub_);
            let cv_pk = hsstate_cv_pubkey(hs);
            let san = xext::x509extensions_san(xext::x509cert_extensions(leaf));
            let sni = sansiocfg_sni(cfg);
            let san_ok = if (sni.len() > 0) {
                {
                    let __xar_m = xext::x509_verify_host(leaf, sni, true);
                    if false {
                        b
                    } else if false {
                        None
                    } else {
                        None
                    }
                }
            } else {
                None
            };
            let pin_ok = {
                let __xar_m = sansio_x509_pubkey_pin(pub_);
                if false {
                    pin_matches_any_p(lpin, sansiocfg_pins(cfg))
                } else if false {
                    None
                } else {
                    None
                }
            };
            let mode = sansiocfg_tls_mode(cfg);
            let tot_bytes = sum_der_bytes(ders, 0);
            let aead_lim = cipher_to_aead_limit(cipher);
            if ((leaf_pk.len() == 0) || (!(leaf_pk == cv_pk))) {
                r::err("ERR_NET_PROTO")
            } else if (mode == 3) {
                if (!al_truthy(&(pin_ok))) {
                    r::err("ERR_NET_PROTO")
                } else {
                    let cbounds = certs_to_bounds_ms(certs, None);
                    r::ok(
                        make_sansiopeerinfo(
                            leaf_pk,
                            cv_pk,
                            xext::subjectaltname_dns_names(san),
                            xext::subjectaltname_ip_strings(san),
                            san_ok,
                            None,
                            true,
                            hsstate_kex_hybrid(hs),
                            hsstate_alpn(hs),
                            al_wrap((xext::x509cert_not_before_unix(leaf) * 1000)),
                            al_wrap((xext::x509cert_not_after_unix(leaf) * 1000)),
                            certs.len(),
                            tot_bytes,
                            cbounds,
                            aead_lim
                        )
                    )
                }
            } else if ((mode == 1) || (mode == 2)) {
                if ((!(tq == 3)) || (lo_ms < 0) || (lo_ms > hi_ms)) {
                    r::err("ERR_STATE")
                } else {
                    let roots = parse_der_certs_loop(sansiocfg_ca_ders(cfg), None);
                    if roots.is_none() {
                        r::err("ERR_ARG")
                    } else {
                        let lo_s = al_wrap(al_div(lo_ms, 1000));
                        let hi_s = al_wrap(al_div(al_wrap((hi_ms + 999)), 1000));
                        let h_opt = (if (sni.len() > 0) { sni } else { None });
                        let opts_lo = xver::verifyopts_with_min_rsa_bits(
                            xver::verifyopts_with_strict_san(
                                xver::verifyopts_with_eku(
                                    xver::verifyopts_with_hostname(xver::x509_verify_opts(lo_s), h_opt),
                                    xext::oid_eku_server_auth()
                                ),
                                true
                            ),
                            2048
                        );
                        let opts_hi = xver::verifyopts_with_min_rsa_bits(
                            xver::verifyopts_with_strict_san(
                                xver::verifyopts_with_eku(
                                    xver::verifyopts_with_hostname(xver::x509_verify_opts(hi_s), h_opt),
                                    xext::oid_eku_server_auth()
                                ),
                                true
                            ),
                            2048
                        );
                        let r_lo = xver::x509_verify_chain(leaf, inters, roots, opts_lo);
                        let r_hi = xver::x509_verify_chain(leaf, inters, roots, opts_hi);
                        let __xar_m = r_lo;
                        if false {
                            r::err("ERR_NET_PROTO")
                        } else if false {
                            let __xar_m_2 = r_hi;
                            if false {
                                r::err("ERR_NET_PROTO")
                            } else if false {
                                let vchain = xver::verifyresult_chain(vr_lo);
                                let vbounds = certs_to_bounds_ms(vchain, None);
                                if (!(al_truthy(&(bounds_cover_interval_p(vbounds, lo_ms, hi_ms))))) {
                                    r::err("ERR_STATE")
                                } else if ((mode == 2) && (!al_truthy(&(pin_ok)))) {
                                    r::err("ERR_NET_PROTO")
                                } else if (!al_truthy(&(san_ok))) {
                                    r::err("ERR_NET_PROTO")
                                } else {
                                    r::ok(
                                        make_sansiopeerinfo(
                                            leaf_pk,
                                            cv_pk,
                                            xext::subjectaltname_dns_names(san),
                                            xext::subjectaltname_ip_strings(san),
                                            true,
                                            true,
                                            pin_ok,
                                            hsstate_kex_hybrid(hs),
                                            hsstate_alpn(hs),
                                            al_wrap((xext::x509cert_not_before_unix(leaf) * 1000)),
                                            al_wrap((xext::x509cert_not_after_unix(leaf) * 1000)),
                                            vchain.len(),
                                            tot_bytes,
                                            vbounds,
                                            aead_lim
                                        )
                                    )
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    }
                }
            } else {
                r::err("ERR_ARG")
            }
        }
    }

    /// Constant domain-separated 12-byte nonce for single-use ephemeral seed wrapping in SecretSlot.
    // local
    fn eph_wrap_nonce() -> String {
        "AOS-EPH-N12!"
    }

    /// Constant domain-separated AAD for single-use ephemeral seed wrapping in SecretSlot.
    // local
    fn eph_wrap_aad() -> String {
        "AOS-TLS13-EPH-SEED-V1"
    }

    /// Constant domain-separated 12-byte nonce for single-use c_hs_traffic wrapping in SecretSlot.
    // local
    fn cf_wrap_nonce() -> String {
        "AOS-CFW-N12!"
    }

    /// Constant domain-separated AAD for single-use c_hs_traffic wrapping in SecretSlot.
    // local
    fn cf_wrap_aad() -> String {
        "AOS-TLS13-CF-WRAP-V1"
    }

    /// Derive ephemeral X25519 scalar (32 B), ML-KEM-768 seed (64 B), and CH random (32 B) from seed32.
    // local
    fn derive_eph_materials(seed32: String) -> (String, String, String) {
        vec![
            tc::hkdf_expand_label_h(32, seed32, "alien x25519 sk", "", 32),
            tc::hkdf_expand_label_h(32, seed32, "alien mlkem seed", "", 64),
            tc::hkdf_expand_label_h(32, seed32, "alien ch random", "", 32)
        ]
    }

    /// Initialize a new sans-I/O client context from cfg and 32 B seed32, returning (ctx . ch-wire-record).
    /// Wraps seed32 under a fresh locked SecretSlot key so zero plaintext secrets reside in hs-state.
    pub fn sansio_init_ch(cfg: SansIoCfg, seed32: String, out_cap: i64) -> r::Result<(SansIoCoreCtx, String), String> {
        if (!(seed32.len() == 32)) {
            r::err("ERR_ENTROPY")
        } else {
            let mats = derive_eph_materials(seed32);
            let x_sk = al_at(mats, 0);
            let ml_seed = al_at(mats, 1);
            let ch_rand = al_at(mats, 2);
            let kex_pol = sansiocfg_kex_policy(cfg);
            let hyb_r = kem::x25519_mlkem768_client_share(ml_seed, x_sk);
            let x_r = c::x25519_base(x_sk);
            let __xar_m = hyb_r;
            if false {
                r::err("ERR_STATE")
            } else if false {
                let __xar_m_2 = x_r;
                if false {
                    r::err("ERR_STATE")
                } else if false {
                    let ch_msg = build_client_hello(ch_rand, hyb_share, x_pub, kex_pol, sansiocfg_sni(cfg), sansiocfg_alpn(cfg));
                    let ch_rec = sansio_build_record(22, 1, ch_msg);
                    if (out_cap < ch_rec.len()) {
                        r::err("ERR_SIZE")
                    } else {
                        let wrap_key = sha256(concat("AOS-TLS13-SANSIO-EPH-WRAP-V1", seed32));
                        let eph_slot = secret_slot_from_bytes(wrap_key);
                        let wrapped = if (eph_slot > 0) {
                            secret_slot_aead_seal(3, eph_slot, eph_wrap_nonce(), eph_wrap_aad(), seed32)
                        } else {
                            ""
                        };
                        if ((eph_slot <= 0) || (!(wrapped.len() == 48))) {
                            if (eph_slot > 0) {
                                secret_slot_wipe_bang(eph_slot);
                            }
                            r::err("ERR_STATE")
                        } else {
                            let cid = seed_to_ctx_id(seed32);
                            let bag0 = make_slotbag(0, eph_slot, 0, 0, 0);
                            let hs0 = make_hsstate(sansio_stage_ch_sent(), None, 0, wrapped, ch_msg, "", "", None, "");
                            let ctx0 = make_sansiocorectx(
                                cid,
                                0,
                                0,
                                0,
                                sansio_limit_gcm(),
                                sansio_suite_gcm(),
                                None,
                                eph_slot,
                                encode_hs_blob(bag0, hs0)
                            );
                            r::ok(cons(ctx0, ch_rec))
                        }
                    }
                } else {
                    None
                }
            } else {
                None
            }
        }
    }

    /// Compute KEX shared secret (X25519MLKEM768 or X25519) from unwrapped seed32 and ServerHello share.
    // local
    fn compute_kex_shared(seed32: String, grp: i64, peer_share: String) -> r::Result<String, String> {
        {
            // with-arena
            let mats = derive_eph_materials(seed32);
            let x_sk = al_at(mats, 0);
            let ml_seed = al_at(mats, 1);
            if (grp == grp_x25519_mlkem768()) {
                kem::x25519_mlkem768_client_decaps(ml_seed, x_sk, peer_share)
            } else {
                c::x25519(x_sk, peer_share)
            }
        }
    }

    /// Process a plaintext ServerHello record (type 22) in stage CH_SENT, installing handshake SecretSlots.
    // local
    fn step_server_hello(ctx: SansIoCoreCtx, cfg: SansIoCfg, bag0: SlotBag, hs: HsState, rec: String) -> SansIoStep {
        let cid = sansiocorectx_ctx_id(ctx);
        let eph_slot = slotbag_s0(bag0);
        let fail_bang = (|code: String| -> SansIoStep {
            wipe_slot_bag_bang(bag0);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, code)
        });
        if ((rec.len() < 5) ||
            (!(al_at(rec, 0) == 22)) ||
            (!(al_at(rec, 1) == 3)) ||
            (!(al_at(rec, 2) == 3)) ||
            (!(al_wrap((5 + tc::u16_be_at(rec, 3))) == rec.len())) ||
            (eph_slot <= 0) ||
            (!al_truthy(&(secret_slot_live_p(eph_slot)))) ||
            (!(hsstate_wrapped_sec(hs).len() == 48))) {
            fail_bang("ERR_NET_PROTO")
        } else {
            let sh_msg = (&rec[5..rec.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let psh = parse_server_hello(sh_msg, sansiocfg_kex_policy(cfg));
            if psh.is_none() {
                fail_bang("ERR_NET_PROTO")
            } else {
                let seed_opt = secret_slot_aead_open(3, eph_slot, eph_wrap_nonce(), eph_wrap_aad(), hsstate_wrapped_sec(hs));
                secret_slot_wipe_bang(eph_slot);
                if (seed_opt.is_none() || (!(seed_opt.len() == 32))) {
                    acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_STATE")
                } else {
                    let __xar_m = compute_kex_shared(seed_opt, parsedsh_group(psh), parsedsh_share(psh));
                    if false {
                        acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_NET_PROTO")
                    } else if false {
                        let cipher = parsedsh_cipher(psh);
                        let ctag = cipher_to_ctag(cipher);
                        let hl = tc::tls_cipher_hash_len(cipher);
                        let halg = cipher_to_halg(cipher);
                        let kl = (if (cipher == sansio_cs_aes128_gcm()) { 16 } else { 32 });
                        let tr1 = concat(hsstate_transcript(hs), sh_msg);
                        let slots_and_wrap = {
                            let th_sh = tc::tls_hash(hl, tr1);
                            let empty_h = tc::tls_hash(hl, "");
                            let z = tc::zero_bytes(hl);
                            let early = tc::hkdf_extract_h(hl, z, z);
                            let d_early = tc::hkdf_expand_label_h(hl, early, "derived", empty_h, hl);
                            let hs_sec = tc::hkdf_extract_h(hl, d_early, shared);
                            let c_hs = tc::hkdf_expand_label_h(hl, hs_sec, "c hs traffic", th_sh, hl);
                            let s_hs = tc::hkdf_expand_label_h(hl, hs_sec, "s hs traffic", th_sh, hl);
                            let d_hs = tc::hkdf_expand_label_h(hl, hs_sec, "derived", empty_h, hl);
                            let master = tc::hkdf_extract_h(hl, d_hs, z);
                            let cf_wrap_k = tc::hkdf_expand_label_h(hl, c_hs, "alien cf wrap", "", 32);
                            let s_master = secret_slot_from_bytes(master);
                            let s_cfw = secret_slot_from_bytes(cf_wrap_k);
                            let s_shs = secret_slot_from_bytes(s_hs);
                            let s_shk = if (s_shs > 0) {
                                secret_slot_hkdf_expand(halg, s_shs, sansio_hkdf_label(kl, "key", ""), kl)
                            } else {
                                0
                            };
                            let wchs = if (s_cfw > 0) {
                                secret_slot_aead_seal(3, s_cfw, cf_wrap_nonce(), cf_wrap_aad(), c_hs)
                            } else {
                                ""
                            };
                            cons(make_slotbag(ctag, s_master, s_cfw, s_shs, s_shk), wchs)
                        };
                        let bag1 = head(slots_and_wrap);
                        let wrapped_chs = tail(slots_and_wrap);
                        if ((slotbag_s0(bag1) <= 0) ||
                            (slotbag_s1(bag1) <= 0) ||
                            (slotbag_s2(bag1) <= 0) ||
                            (slotbag_s3(bag1) <= 0) ||
                            (!(wrapped_chs.len() == al_wrap((hl + 16))))) {
                            wipe_slot_bag_bang(bag1);
                            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_STATE")
                        } else {
                            let hs1 = make_hsstate(
                                sansio_stage_sh_done(),
                                (parsedsh_group(psh) == grp_x25519_mlkem768()),
                                0,
                                wrapped_chs,
                                tr1,
                                "",
                                "",
                                None,
                                ""
                            );
                            let ctx1 = make_sansiocorectx(
                                cid,
                                0,
                                0,
                                0,
                                cipher_to_aead_limit(cipher),
                                cipher_to_suite_id(cipher),
                                None,
                                slotbag_s3(bag1),
                                encode_hs_blob(bag1, hs1)
                            );
                            acr_tls_sansio_core::SansIoStep::SansStepOk(ctx1, "", acr_tls_sansio_core::SansIoAppEv::SansEvNone)
                        }
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Verify server Finished verify_data in constant time directly inside SecretSlots.
    // local
    fn verify_server_finished_slot(cipher: i64, s_shs: i64, th_cv: String, verify_data: String) -> bool {
        let hl = tc::tls_cipher_hash_len(cipher);
        let halg = cipher_to_halg(cipher);
        if ((!(verify_data.len() == hl)) || (s_shs <= 0) || (!al_truthy(&(secret_slot_live_p(s_shs))))) {
            None
        } else {
            let fk_sl = secret_slot_hkdf_expand(halg, s_shs, sansio_hkdf_label(hl, "finished", ""), hl);
            let mac_sl = (if (fk_sl > 0) { secret_slot_hmac_into(halg, fk_sl, th_cv) } else { 0 });
            let got_sl = (if (mac_sl > 0) { secret_slot_from_bytes(verify_data) } else { 0 });
            let ok = (if (got_sl > 0) { secret_slot_ct_eq(mac_sl, got_sl) } else { None });
            let _w = pqc::tls_slot_wipe_all_bang(fk_sl, mac_sl, got_sl, 0);
            ok
        }
    }

    /// Build encrypted Client Finished record (type 23) from unwrapped c_hs_traffic and th_sf.
    // local
    fn build_client_finished_rec(cipher: i64, c_hs: String, th_sf: String) -> Option<String> {
        let hl = tc::tls_cipher_hash_len(cipher);
        let fk = tc::hkdf_expand_label_h(hl, c_hs, "finished", "", hl);
        let vd = tc::tls_hmac(hl, fk, th_sf);
        let fin_msg = hs_msg(20, vd);
        let inner = concat(fin_msg, bytes_byte(22));
        let ckey_sl = pqc::tls_slot_from_key(tc::tls_traffic_key(cipher, c_hs));
        let civ = tc::tls_traffic_iv(cipher, c_hs);
        let hdr = sansio_build_record(23, 3, tc::zero_bytes(0));
        let aad = concat((&hdr[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */), tc::bytes_u16_be(al_wrap((inner.len() + 16))));
        if ((ckey_sl <= 0) || (!(civ.len() == 12))) {
            if (ckey_sl > 0) {
                secret_slot_wipe_bang(ckey_sl);
            }
            None
        } else {
            let ct = pqc::tls_slot_seal(cipher, ckey_sl, sansio_tls_nonce(civ, 0), aad, inner);
            let _w = secret_slot_wipe_bang(ckey_sl);
            if (!(ct.len() == al_wrap((inner.len() + 16)))) {
                None
            } else {
                concat(aad, ct)
            }
        }
    }

    /// Complete handshake at Server Finished: verify MAC & identity, derive app SecretSlots, build Client Finished.
    // local
    fn finish_handshake(ctx: SansIoCoreCtx, cfg: SansIoCfg, bag0: SlotBag, hs: HsState, fin_msg: String, tq: i64, lo_ms: i64, hi_ms: i64, out_cap: i64) -> SansIoStep {
        let cid = sansiocorectx_ctx_id(ctx);
        let s_master = slotbag_s0(bag0);
        let s_cfw = slotbag_s1(bag0);
        let s_shs = slotbag_s2(bag0);
        let ctag = slotbag_ctag(bag0);
        let cipher = ctag_to_cipher(ctag);
        let hl = tc::tls_cipher_hash_len(cipher);
        let halg = cipher_to_halg(cipher);
        let kl = (if (cipher == sansio_cs_aes128_gcm()) { 16 } else { 32 });
        let fail_bang = (|code: String| -> SansIoStep {
            wipe_slot_bag_bang(bag0);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, code)
        });
        if ((!(fin_msg.len() == al_wrap((4 + hl)))) ||
            (!(al_at(fin_msg, 0) == 20)) ||
            (!(tc::u24_be_at(fin_msg, 1) == hl))) {
            fail_bang("ERR_NET_PROTO")
        } else {
            let th_cv = tc::tls_hash(hl, hsstate_transcript(hs));
            let vd = (&fin_msg[4..al_wrap((4 + hl))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if (!(al_truthy(&(verify_server_finished_slot(cipher, s_shs, th_cv, vd))))) {
                fail_bang("ERR_TLS_BAD_RECORD_MAC")
            } else {
                let __xar_m = evaluate_peer_info(cfg, hs, cipher, tq, lo_ms, hi_ms);
                if false {
                    fail_bang(e)
                } else if false {
                    let need_out = al_wrap((26 + hl));
                    if (out_cap < need_out) {
                        acr_tls_sansio_core::SansIoStep::SansStepRetry(ctx, "ERR_SIZE")
                    } else {
                        let tr_sf = concat(hsstate_transcript(hs), fin_msg);
                        let th_sf = tc::tls_hash(hl, tr_sf);
                        let chs_opt = secret_slot_aead_open(3, s_cfw, cf_wrap_nonce(), cf_wrap_aad(), hsstate_wrapped_sec(hs));
                        let cfin_rec = if ((!chs_opt.is_none()) && (chs_opt.len() == hl)) {
                            build_client_finished_rec(cipher, chs_opt, th_sf)
                        } else {
                            None
                        };
                        if cfin_rec.is_none() {
                            fail_bang("ERR_STATE")
                        } else {
                            let c_ap_sec = secret_slot_hkdf_expand(halg, s_master, sansio_hkdf_label(hl, "c ap traffic", th_sf), hl);
                            let s_ap_sec = if (c_ap_sec > 0) {
                                secret_slot_hkdf_expand(halg, s_master, sansio_hkdf_label(hl, "s ap traffic", th_sf), hl)
                            } else {
                                0
                            };
                            let pair_sl = (if ((c_ap_sec > 0) && (s_ap_sec > 0)) { secret_slot_concat(c_ap_sec, s_ap_sec) } else { 0 });
                            let _wt = pqc::tls_slot_wipe_all_bang(c_ap_sec, s_ap_sec, 0, 0);
                            wipe_slot_bag_bang(bag0);
                            if (pair_sl <= 0) {
                                acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_STATE")
                            } else {
                                let ctx_rdy = make_sansiocorectx(
                                    cid,
                                    1,
                                    0,
                                    0,
                                    cipher_to_aead_limit(cipher),
                                    cipher_to_suite_id(cipher),
                                    None,
                                    pair_sl,
                                    ""
                                );
                                acr_tls_sansio_core::SansIoStep::SansStepDone(ctx_rdy, cfin_rec, pinfo)
                            }
                        }
                    }
                } else {
                    None
                }
            }
        }
    }

    /// Consume one complete 4-byte-framed encrypted handshake message in strict RFC 8446 order.
    // local
    fn apply_enc_hs_msg(ctx: SansIoCoreCtx, cfg: SansIoCfg, bag0: SlotBag, hs: HsState, msg: String, rest_frag: String, tq: i64, lo_ms: i64, hi_ms: i64, out_cap: i64) -> r::Result<(HsState, r::Option<SansIoStep>), String> {
        let stage = hsstate_stage(hs);
        let typ = al_at(msg, 0);
        let tr0 = hsstate_transcript(hs);
        let tr1 = concat(tr0, msg);
        if (tr1.len() > max_transcript()) {
            r::err("ERR_SIZE")
        } else if ((stage == sansio_stage_sh_done()) && (typ == 8)) {
            let alpn = parse_encrypted_exts(msg, sansiocfg_alpn(cfg));
            if alpn.is_none() {
                r::err("ERR_NET_PROTO")
            } else {
                r::ok(
                    cons(
                        make_hsstate(
                            sansio_stage_ee_done(),
                            hsstate_kex_hybrid(hs),
                            hsstate_hs_rx_seq(hs),
                            hsstate_wrapped_sec(hs),
                            tr1,
                            rest_frag,
                            alpn,
                            None,
                            ""
                        ),
                        r::none()
                    )
                )
            }
        } else if ((stage == sansio_stage_ee_done()) && (typ == 11)) {
            let ders = parse_cert_msg(msg);
            if ders.is_none() {
                r::err("ERR_NET_PROTO")
            } else {
                r::ok(
                    cons(
                        make_hsstate(
                            sansio_stage_cert_done(),
                            hsstate_kex_hybrid(hs),
                            hsstate_hs_rx_seq(hs),
                            hsstate_wrapped_sec(hs),
                            tr1,
                            rest_frag,
                            hsstate_alpn(hs),
                            ders,
                            ""
                        ),
                        r::none()
                    )
                )
            }
        } else if ((stage == sansio_stage_cert_done()) && (typ == 15)) {
            let cv = parse_cert_verify_msg(msg);
            let ders = hsstate_cert_ders(hs);
            let hl = tc::tls_cipher_hash_len(ctag_to_cipher(slotbag_ctag(bag0)));
            if (cv.is_none() || ders.is_none()) {
                r::err("ERR_NET_PROTO")
            } else {
                let __xar_m = x509::x509_parse_der(head(ders));
                if false {
                    r::err("ERR_NET_PROTO")
                } else if false {
                    let pub_ = xext::x509cert_spki(leaf);
                    let th_cert = tc::tls_hash(hl, tr0);
                    if (!(al_truthy(&(verify_server_cv(head(cv), tail(cv), pub_, th_cert))))) {
                        r::err("ERR_NET_PROTO")
                    } else {
                        r::ok(
                            cons(
                                make_hsstate(
                                    sansio_stage_cv_done(),
                                    hsstate_kex_hybrid(hs),
                                    hsstate_hs_rx_seq(hs),
                                    hsstate_wrapped_sec(hs),
                                    tr1,
                                    rest_frag,
                                    hsstate_alpn(hs),
                                    ders,
                                    spki_canonical_bytes(pub_)
                                ),
                                r::none()
                            )
                        )
                    }
                } else {
                    None
                }
            }
        } else if ((stage == sansio_stage_cv_done()) && (typ == 20)) {
            if (rest_frag.len() > 0) {
                r::err("ERR_NET_PROTO")
            } else {
                r::ok(cons(hs, r::some(finish_handshake(ctx, cfg, bag0, hs, msg, tq, lo_ms, hi_ms, out_cap))))
            }
        } else {
            r::err("ERR_NET_PROTO")
        }
    }

    /// Drain all complete 4-byte-framed handshake messages currently buffered in hs.frag-buf.
    // local
    fn drain_enc_hs_msgs(ctx: SansIoCoreCtx, cfg: SansIoCfg, bag0: SlotBag, hs: HsState, tq: i64, lo_ms: i64, hi_ms: i64, out_cap: i64) -> SansIoStep {
        let fb = hsstate_frag_buf(hs);
        let fl = fb.len();
        let cid = sansiocorectx_ctx_id(ctx);
        let sh = sansiocorectx_slot_handle(ctx);
        if (fl < 4) {
            let ctx1 = make_sansiocorectx(
                cid,
                0,
                0,
                0,
                sansiocorectx_aead_limit(ctx),
                sansiocorectx_suite_id(ctx),
                None,
                sh,
                encode_hs_blob(bag0, hs)
            );
            acr_tls_sansio_core::SansIoStep::SansStepOk(ctx1, "", acr_tls_sansio_core::SansIoAppEv::SansEvNone)
        } else {
            let mlen = al_wrap((4 + tc::u24_be_at(fb, 1)));
            if (mlen > max_hs_frag()) {
                wipe_slot_bag_bang(bag0);
                acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_SIZE")
            } else if (fl < mlen) {
                let ctx1 = make_sansiocorectx(
                    cid,
                    0,
                    0,
                    0,
                    sansiocorectx_aead_limit(ctx),
                    sansiocorectx_suite_id(ctx),
                    None,
                    sh,
                    encode_hs_blob(bag0, hs)
                );
                acr_tls_sansio_core::SansIoStep::SansStepOk(ctx1, "", acr_tls_sansio_core::SansIoAppEv::SansEvNone)
            } else {
                let msg = (&fb[0..mlen] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let rest = (&fb[mlen..fl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let __xar_m = apply_enc_hs_msg(ctx, cfg, bag0, hs, msg, rest, tq, lo_ms, hi_ms, out_cap);
                if false {
                    wipe_slot_bag_bang(bag0);
                    acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, e)
                } else if false {
                    let __xar_m_2 = tail(pr);
                    if false {
                        done
                    } else if false {
                        drain_enc_hs_msgs(ctx, cfg, bag0, head(pr), tq, lo_ms, hi_ms, out_cap)
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        }
    }

    /// Decrypt one encrypted server handshake record (type 23) and feed its inner HS bytes to the reassembler.
    // local
    fn step_enc_hs_record(ctx: SansIoCoreCtx, cfg: SansIoCfg, bag0: SlotBag, hs: HsState, rec: String, tq: i64, lo_ms: i64, hi_ms: i64, out_cap: i64) -> SansIoStep {
        let cid = sansiocorectx_ctx_id(ctx);
        let ctag = slotbag_ctag(bag0);
        let cipher = ctag_to_cipher(ctag);
        let halg = cipher_to_halg(cipher);
        let s_shs = slotbag_s2(bag0);
        let s_shk = slotbag_s3(bag0);
        let fail_bang = (|code: String| -> SansIoStep {
            wipe_slot_bag_bang(bag0);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, code)
        });
        if ((rec.len() < 22) ||
            (!(al_at(rec, 0) == 23)) ||
            (!(al_at(rec, 1) == 3)) ||
            (!(al_at(rec, 2) == 3)) ||
            (!(al_wrap((5 + tc::u16_be_at(rec, 3))) == rec.len())) ||
            (tc::u16_be_at(rec, 3) > max_ciphertext()) ||
            (cipher <= 0) ||
            (s_shs <= 0) ||
            (s_shk <= 0) ||
            (!al_truthy(&(secret_slot_live_p(s_shs)))) ||
            (!al_truthy(&(secret_slot_live_p(s_shk))))) {
            fail_bang("ERR_NET_PROTO")
        } else if (hsstate_hs_rx_seq(hs) >= 64) {
            fail_bang("ERR_LIMIT")
        } else {
            let hdr = (&rec[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let ct = (&rec[5..rec.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let iv = secret_slot_hkdf_iv12(halg, s_shs, sansio_hkdf_label(12, "iv", ""));
            let seq = hsstate_hs_rx_seq(hs);
            let inner = if (iv.len() == 12) {
                pqc::tls_slot_open(cipher, s_shk, sansio_tls_nonce(iv, seq), hdr, ct)
            } else {
                None
            };
            if inner.is_none() {
                fail_bang("ERR_TLS_BAD_RECORD_MAC")
            } else {
                let sp = strip_inner(inner);
                if sp.is_none() {
                    fail_bang("ERR_NET_PROTO")
                } else if (!(head(sp) == 22)) {
                    fail_bang("ERR_NET_PROTO")
                } else if ((tail(sp).len() == 0) || (tail(sp).len() > max_plaintext())) {
                    fail_bang("ERR_NET_PROTO")
                } else if (al_wrap((hsstate_frag_buf(hs).len() + tail(sp).len())) > max_hs_frag()) {
                    fail_bang("ERR_SIZE")
                } else {
                    let hs1 = make_hsstate(
                        hsstate_stage(hs),
                        hsstate_kex_hybrid(hs),
                        al_wrap((seq + 1)),
                        hsstate_wrapped_sec(hs),
                        hsstate_transcript(hs),
                        concat(hsstate_frag_buf(hs), tail(sp)),
                        hsstate_alpn(hs),
                        hsstate_cert_ders(hs),
                        hsstate_cv_pubkey(hs)
                    );
                    drain_enc_hs_msgs(ctx, cfg, bag0, hs1, tq, lo_ms, hi_ms, out_cap)
                }
            }
        }
    }

    /// Process one 5-byte-framed wire record during handshake (ignoring middlebox CCS type 20).
    // local
    fn step_single_hs_rec(ctx: SansIoCoreCtx, cfg: SansIoCfg, rec: String, tq: i64, lo_ms: i64, hi_ms: i64, out_cap: i64) -> SansIoStep {
        let cid = sansiocorectx_ctx_id(ctx);
        if (al_truthy(&(sansiocorectx_wiped(ctx))) ||
            (sansiocorectx_epoch(ctx) > 0) ||
            (sansiocorectx_slot_handle(ctx) <= 0)) {
            sansio_wipe_ctx_slots_bang(ctx);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_STATE")
        } else if ((rec.len() == 6) &&
            (al_at(rec, 0) == 20) &&
            (al_at(rec, 1) == 3) &&
            (al_at(rec, 2) == 3) &&
            (al_at(rec, 3) == 0) &&
            (al_at(rec, 4) == 1) &&
            (al_at(rec, 5) == 1)) {
            acr_tls_sansio_core::SansIoStep::SansStepOk(ctx, "", acr_tls_sansio_core::SansIoAppEv::SansEvNone)
        } else {
            let dec = decode_hs_blob(sansiocorectx_hs_state(ctx));
            if dec.is_none() {
                sansio_wipe_ctx_slots_bang(ctx);
                acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_STATE")
            } else {
                let bag0 = head(dec);
                let hs = tail(dec);
                if (hsstate_stage(hs) == sansio_stage_ch_sent()) {
                    step_server_hello(ctx, cfg, bag0, hs, rec)
                } else {
                    step_enc_hs_record(ctx, cfg, bag0, hs, rec, tq, lo_ms, hi_ms, out_cap)
                }
            }
        }
    }

    /// Loop over one or more concatenated 5-byte-framed handshake records (supports single-record wire
    /// feeding AND concatenated multi-record flights such as tls-sans-io-port-self-test-p).
    // local
    fn on_hs_records_loop(ctx: SansIoCoreCtx, cfg: SansIoCfg, buf: String, off: i64, tq: i64, lo_ms: i64, hi_ms: i64, out_cap: i64) -> SansIoStep {
        let n = buf.len();
        let cid = sansiocorectx_ctx_id(ctx);
        if (off == n) {
            acr_tls_sansio_core::SansIoStep::SansStepOk(ctx, "", acr_tls_sansio_core::SansIoAppEv::SansEvNone)
        } else if (al_wrap((off + 5)) > n) {
            sansio_wipe_ctx_slots_bang(ctx);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_NET_PROTO")
        } else {
            let plen = tc::u16_be_at(buf, al_wrap((off + 3)));
            let end = al_wrap((al_wrap((off + 5)) + plen));
            if ((plen > max_ciphertext()) || (end > n)) {
                sansio_wipe_ctx_slots_bang(ctx);
                acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_NET_PROTO")
            } else {
                let rec = (&buf[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                match step_single_hs_rec(ctx, cfg, rec, tq, lo_ms, hi_ms, out_cap) {
                    acr_tls_sansio_core::SansIoStep::SansStepOk(ctx1, _, _) => {
                        if (end == n) {
                            acr_tls_sansio_core::SansIoStep::SansStepOk(ctx1, "", acr_tls_sansio_core::SansIoAppEv::SansEvNone)
                        } else {
                            on_hs_records_loop(ctx1, cfg, buf, end, tq, lo_ms, hi_ms, out_cap)
                        }
                    }
                    acr_tls_sansio_core::SansIoStep::SansStepDone(ctx_rdy, cfin, pinfo) => {
                        if (end == n) {
                            acr_tls_sansio_core::SansIoStep::SansStepDone(ctx_rdy, cfin, pinfo)
                        } else {
                            sansio_wipe_ctx_slots_bang(ctx_rdy);
                            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_NET_PROTO")
                        }
                    }
                    acr_tls_sansio_core::SansIoStep::SansStepRetry(ctx_r, code) => {
                        acr_tls_sansio_core::SansIoStep::SansStepRetry(ctx_r, code)
                    }
                    acr_tls_sansio_core::SansIoStep::SansStepFatal(fid, code) => {
                        acr_tls_sansio_core::SansIoStep::SansStepFatal(fid, code)
                    }
                }
            }
        }
    }

    /// Advance the sans-I/O TLS 1.3 handshake by one record (or a concatenated multi-record flight).
    pub fn sansio_on_hs_record(ctx: SansIoCoreCtx, cfg: SansIoCfg, rec_bytes: String, tq: i64, lo_ms: i64, hi_ms: i64, out_cap: i64) -> SansIoStep {
        if (rec_bytes.len() <= 0) {
            sansio_wipe_ctx_slots_bang(ctx);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(sansiocorectx_ctx_id(ctx), "ERR_NET_PROTO")
        } else {
            let multi = ((rec_bytes.len() >= 5) && (al_wrap((5 + tc::u16_be_at(rec_bytes, 3))) < rec_bytes.len()));
            if (al_truthy(&(multi)) && (out_cap < 80)) {
                acr_tls_sansio_core::SansIoStep::SansStepRetry(ctx, "ERR_SIZE")
            } else {
                on_hs_records_loop(ctx, cfg, rec_bytes, 0, tq, lo_ms, hi_ms, out_cap)
            }
        }
    }

    /// Validate one or more coalesced RFC 8446 Section 4.6.1 NewSessionTicket messages in body.
    // local
    fn valid_nst_loop(body: String, off: i64, n: i64, cnt: i64) -> bool {
        if (off == n) {
            (cnt > 0)
        } else if ((cnt >= 8) || (al_wrap((off + 17)) > n) || (!(al_at(body, off) == 4))) {
            None
        } else {
            let mlen = al_wrap((4 + tc::u24_be_at(body, al_wrap((off + 1)))));
            let end = al_wrap((off + mlen));
            if ((mlen < 17) || (end > n)) {
                None
            } else {
                let msg = (&body[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let t_off = al_wrap((13 + al_at(msg, 12)));
                if (al_wrap((t_off + 2)) > mlen) {
                    None
                } else {
                    let tlen = tc::u16_be_at(msg, t_off);
                    if ((tlen <= 0) || (parse_exts_exact(msg, al_wrap((al_wrap((t_off + 2)) + tlen)))).is_none()) {
                        None
                    } else {
                        valid_nst_loop(body, end, n, al_wrap((cnt + 1)))
                    }
                }
            }
        }
    }

    /// True iff body consists of 1..8 valid RFC 8446 NewSessionTicket handshake messages (discarded cleanly).
    // local
    fn valid_nst_p(body: String) -> bool {
        valid_nst_loop(body, 0, body.len(), 0)
    }

    /// Decrypt and authenticate one post-handshake ApplicationData record (type 23) via SecretSlot.
    /// Advances rx-seq (or rotates RX half of pair-slot on authenticated KeyUpdate); wipes slot on fatal error/alert.
    pub fn sansio_open_app(ctx: SansIoCoreCtx, rec_bytes: String, out_cap: i64) -> SansIoStep {
        let cid = sansiocorectx_ctx_id(ctx);
        let pair_sl = sansiocorectx_slot_handle(ctx);
        let fail_bang = (|code: String| -> SansIoStep {
            sansio_wipe_ctx_slots_bang(ctx);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, code)
        });
        if (!al_truthy(&(sansio_ctx_slots_live_p(ctx)))) {
            fail_bang("ERR_STATE")
        } else if ((sansiocorectx_rx_seq(ctx) < 0) ||
            (sansiocorectx_rx_seq(ctx) >= sansiocorectx_aead_limit(ctx))) {
            fail_bang("ERR_LIMIT")
        } else if ((rec_bytes.len() < 22) ||
            (!(al_at(rec_bytes, 0) == 23)) ||
            (!(al_at(rec_bytes, 1) == 3)) ||
            (!(al_at(rec_bytes, 2) == 3)) ||
            (!(al_wrap((5 + tc::u16_be_at(rec_bytes, 3))) == rec_bytes.len())) ||
            (tc::u16_be_at(rec_bytes, 3) > max_ciphertext())) {
            fail_bang("ERR_NET_PROTO")
        } else {
            let plen = secret_slot_len(pair_sl);
            let cipher = ready_slot_cipher(sansiocorectx_suite_id(ctx), plen);
            let hl = tc::tls_cipher_hash_len(cipher);
            let halg = cipher_to_halg(cipher);
            let kl = (if (cipher == sansio_cs_aes128_gcm()) { 16 } else { 32 });
            let rx_sec = secret_slot_slice(pair_sl, hl, hl);
            let rx_key = if (rx_sec > 0) {
                secret_slot_hkdf_expand(halg, rx_sec, sansio_hkdf_label(kl, "key", ""), kl)
            } else {
                0
            };
            let iv = if (rx_sec > 0) {
                secret_slot_hkdf_iv12(halg, rx_sec, sansio_hkdf_label(12, "iv", ""))
            } else {
                ""
            };
            let hdr = (&rec_bytes[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let ct = (&rec_bytes[5..rec_bytes.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if ((rx_sec <= 0) || (rx_key <= 0) || (!(iv.len() == 12))) {
                pqc::tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0);
                fail_bang("ERR_STATE")
            } else {
                let inner = pqc::tls_slot_open(cipher, rx_key, sansio_tls_nonce(iv, sansiocorectx_rx_seq(ctx)), hdr, ct);
                if inner.is_none() {
                    pqc::tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0);
                    fail_bang("ERR_TLS_BAD_RECORD_MAC")
                } else {
                    let sp = strip_inner(inner);
                    if sp.is_none() {
                        pqc::tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0);
                        fail_bang("ERR_NET_PROTO")
                    } else {
                        let ict = head(sp);
                        let body = tail(sp);
                        let ctx_next = make_sansiocorectx(
                            cid,
                            sansiocorectx_epoch(ctx),
                            sansiocorectx_tx_seq(ctx),
                            al_wrap((sansiocorectx_rx_seq(ctx) + 1)),
                            sansiocorectx_aead_limit(ctx),
                            sansiocorectx_suite_id(ctx),
                            None,
                            pair_sl,
                            ""
                        );
                        if (ict == 23) {
                            pqc::tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0);
                            if (body.len() > max_plaintext()) {
                                fail_bang("ERR_NET_PROTO")
                            } else if (body.len() > out_cap) {
                                acr_tls_sansio_core::SansIoStep::SansStepRetry(ctx, "ERR_SIZE")
                            } else {
                                acr_tls_sansio_core::SansIoStep::SansStepOk(
                                    ctx_next,
                                    body,
                                    acr_tls_sansio_core::SansIoAppEv::SansEvPlaintext(body)
                                )
                            }
                        } else if (ict == 21) {
                            pqc::tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0);
                            if (!(body.len() == 2)) {
                                fail_bang("ERR_NET_PROTO")
                            } else {
                                let lvl = al_at(body, 0);
                                let desc = al_at(body, 1);
                                if (!((lvl == 1) || (lvl == 2))) {
                                    fail_bang("ERR_NET_PROTO")
                                } else if (desc == 0) {
                                    acr_tls_sansio_core::SansIoStep::SansStepOk(
                                        ctx_next,
                                        "",
                                        acr_tls_sansio_core::SansIoAppEv::SansEvCloseNotify
                                    )
                                } else if ((lvl == 1) && (desc == 90)) {
                                    acr_tls_sansio_core::SansIoStep::SansStepOk(
                                        ctx_next,
                                        "",
                                        acr_tls_sansio_core::SansIoAppEv::SansEvNone
                                    )
                                } else {
                                    let ctx_w = sansio_scrub_ctx_bang(ctx_next);
                                    acr_tls_sansio_core::SansIoStep::SansStepOk(
                                        ctx_w,
                                        "",
                                        acr_tls_sansio_core::SansIoAppEv::SansEvFatalAlert(desc)
                                    )
                                }
                            }
                        } else if (ict == 22) {
                            if ((body.len() == 5) &&
                                (al_at(body, 0) == 24) &&
                                (tc::u24_be_at(body, 1) == 1) &&
                                (al_at(body, 4) <= 1)) {
                                let req = (al_at(body, 4) == 1);
                                let tx_sec = secret_slot_slice(pair_sl, 0, hl);
                                let nrx_sec = secret_slot_hkdf_expand(halg, rx_sec, sansio_hkdf_label(hl, "traffic upd", ""), hl);
                                let new_pair = (if ((tx_sec > 0) && (nrx_sec > 0)) { secret_slot_concat(tx_sec, nrx_sec) } else { 0 });
                                let _w = pqc::tls_slot_wipe_all_bang(rx_sec, rx_key, tx_sec, nrx_sec);
                                if (new_pair <= 0) {
                                    fail_bang("ERR_STATE")
                                } else {
                                    secret_slot_wipe_bang(pair_sl);
                                    let ctx_ku = make_sansiocorectx(
                                        cid,
                                        al_wrap((sansiocorectx_epoch(ctx) + 1)),
                                        sansiocorectx_tx_seq(ctx),
                                        0,
                                        sansiocorectx_aead_limit(ctx),
                                        sansiocorectx_suite_id(ctx),
                                        None,
                                        new_pair,
                                        ""
                                    );
                                    acr_tls_sansio_core::SansIoStep::SansStepOk(
                                        ctx_ku,
                                        "",
                                        acr_tls_sansio_core::SansIoAppEv::SansEvKeyUpdate(req)
                                    )
                                }
                            } else if al_truthy(&(valid_nst_p(body))) {
                                pqc::tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0);
                                acr_tls_sansio_core::SansIoStep::SansStepOk(
                                    ctx_next,
                                    "",
                                    acr_tls_sansio_core::SansIoAppEv::SansEvNone
                                )
                            } else {
                                pqc::tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0);
                                fail_bang("ERR_NET_PROTO")
                            }
                        } else {
                            pqc::tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0);
                            fail_bang("ERR_NET_PROTO")
                        }
                    }
                }
            }
        }
    }

    /// Seal an inner plaintext with content type ict using TX half of pair-slot at tx-seq.
    // local
    fn seal_inner_record(ctx: SansIoCoreCtx, ict: i64, body: String, out_cap: i64) -> SansIoStep {
        let cid = sansiocorectx_ctx_id(ctx);
        let pair_sl = sansiocorectx_slot_handle(ctx);
        let need = al_wrap((22 + body.len()));
        if (al_truthy(&(sansiocorectx_wiped(ctx))) || (pair_sl <= 0)) {
            sansio_wipe_ctx_slots_bang(ctx);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_STATE")
        } else if (sansiocorectx_epoch(ctx) < 1) {
            acr_tls_sansio_core::SansIoStep::SansStepRetry(ctx, "ERR_STATE")
        } else if (!al_truthy(&(sansio_ctx_slots_live_p(ctx)))) {
            sansio_wipe_ctx_slots_bang(ctx);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_STATE")
        } else if ((sansiocorectx_tx_seq(ctx) < 0) ||
            (sansiocorectx_tx_seq(ctx) >= sansiocorectx_aead_limit(ctx))) {
            sansio_wipe_ctx_slots_bang(ctx);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_LIMIT")
        } else if (body.len() > max_plaintext()) {
            sansio_wipe_ctx_slots_bang(ctx);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_SIZE")
        } else if (out_cap < need) {
            acr_tls_sansio_core::SansIoStep::SansStepRetry(ctx, "ERR_SIZE")
        } else {
            let plen = secret_slot_len(pair_sl);
            let cipher = ready_slot_cipher(sansiocorectx_suite_id(ctx), plen);
            let hl = tc::tls_cipher_hash_len(cipher);
            let halg = cipher_to_halg(cipher);
            let kl = (if (cipher == sansio_cs_aes128_gcm()) { 16 } else { 32 });
            let tx_sec = secret_slot_slice(pair_sl, 0, hl);
            let tx_key = if (tx_sec > 0) {
                secret_slot_hkdf_expand(halg, tx_sec, sansio_hkdf_label(kl, "key", ""), kl)
            } else {
                0
            };
            let iv = if (tx_sec > 0) {
                secret_slot_hkdf_iv12(halg, tx_sec, sansio_hkdf_label(12, "iv", ""))
            } else {
                ""
            };
            if ((tx_sec <= 0) || (tx_key <= 0) || (!(iv.len() == 12))) {
                pqc::tls_slot_wipe_all_bang(tx_sec, tx_key, 0, 0);
                sansio_wipe_ctx_slots_bang(ctx);
                acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_STATE")
            } else {
                let inner = concat(body, bytes_byte(ict));
                let aad = concat(bytes_byte(23), concat(bytes_byte(3), concat(bytes_byte(3), tc::bytes_u16_be(al_wrap((inner.len() + 16))))));
                let ct = pqc::tls_slot_seal(cipher, tx_key, sansio_tls_nonce(iv, sansiocorectx_tx_seq(ctx)), aad, inner);
                let _w = pqc::tls_slot_wipe_all_bang(tx_sec, tx_key, 0, 0);
                if (!(ct.len() == al_wrap((inner.len() + 16)))) {
                    sansio_wipe_ctx_slots_bang(ctx);
                    acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_STATE")
                } else {
                    let wire = concat(aad, ct);
                    let ctx1 = make_sansiocorectx(
                        cid,
                        sansiocorectx_epoch(ctx),
                        al_wrap((sansiocorectx_tx_seq(ctx) + 1)),
                        sansiocorectx_rx_seq(ctx),
                        sansiocorectx_aead_limit(ctx),
                        sansiocorectx_suite_id(ctx),
                        None,
                        pair_sl,
                        ""
                    );
                    acr_tls_sansio_core::SansIoStep::SansStepOk(
                        ctx1,
                        wire,
                        acr_tls_sansio_core::SansIoAppEv::SansEvNone
                    )
                }
            }
        }
    }

    /// Seal one application plaintext record (type 23) enforcing pre-Ready refusal, AEAD limits, and out-cap.
    pub fn sansio_seal_app(ctx: SansIoCoreCtx, pt: String, out_cap: i64) -> SansIoStep {
        seal_inner_record(ctx, 23, pt, out_cap)
    }

    /// Seal a TLS 1.3 KeyUpdate record under the current TX key, then advance TX half of pair-slot strictly after sealing.
    pub fn sansio_seal_key_update(ctx: SansIoCoreCtx, update_req: bool, out_cap: i64) -> SansIoStep {
        let cid = sansiocorectx_ctx_id(ctx);
        let pair_sl = sansiocorectx_slot_handle(ctx);
        let ku_body = hs_msg(24, bytes_byte((if al_truthy(&(update_req)) { 1 } else { 0 })));
        if (!al_truthy(&(sansio_ctx_slots_live_p(ctx)))) {
            sansio_wipe_ctx_slots_bang(ctx);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_STATE")
        } else if (out_cap < 27) {
            acr_tls_sansio_core::SansIoStep::SansStepRetry(ctx, "ERR_SIZE")
        } else {
            match seal_inner_record(ctx, 22, ku_body, out_cap) {
                acr_tls_sansio_core::SansIoStep::SansStepOk(_, wire, _) => {
                    let plen = secret_slot_len(pair_sl);
                    let cipher = ready_slot_cipher(sansiocorectx_suite_id(ctx), plen);
                    let hl = tc::tls_cipher_hash_len(cipher);
                    let halg = cipher_to_halg(cipher);
                    let tx_sec = secret_slot_slice(pair_sl, 0, hl);
                    let rx_sec = secret_slot_slice(pair_sl, hl, hl);
                    let ntx_sec = if (tx_sec > 0) {
                        secret_slot_hkdf_expand(halg, tx_sec, sansio_hkdf_label(hl, "traffic upd", ""), hl)
                    } else {
                        0
                    };
                    let new_pair = (if ((ntx_sec > 0) && (rx_sec > 0)) { secret_slot_concat(ntx_sec, rx_sec) } else { 0 });
                    let _w = pqc::tls_slot_wipe_all_bang(tx_sec, rx_sec, ntx_sec, 0);
                    if (new_pair <= 0) {
                        sansio_wipe_ctx_slots_bang(ctx);
                        acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_STATE")
                    } else {
                        secret_slot_wipe_bang(pair_sl);
                        let ctx1 = make_sansiocorectx(
                            cid,
                            al_wrap((sansiocorectx_epoch(ctx) + 1)),
                            0,
                            sansiocorectx_rx_seq(ctx),
                            sansiocorectx_aead_limit(ctx),
                            sansiocorectx_suite_id(ctx),
                            None,
                            new_pair,
                            ""
                        );
                        acr_tls_sansio_core::SansIoStep::SansStepOk(
                            ctx1,
                            wire,
                            acr_tls_sansio_core::SansIoAppEv::SansEvNone
                        )
                    }
                }
                acr_tls_sansio_core::SansIoStep::SansStepRetry(ctx_r, code) => {
                    acr_tls_sansio_core::SansIoStep::SansStepRetry(ctx_r, code)
                }
                acr_tls_sansio_core::SansIoStep::SansStepFatal(fid, code) => {
                    acr_tls_sansio_core::SansIoStep::SansStepFatal(fid, code)
                }
                acr_tls_sansio_core::SansIoStep::SansStepDone(_, _, _) => {
                    sansio_wipe_ctx_slots_bang(ctx);
                    acr_tls_sansio_core::SansIoStep::SansStepFatal(cid, "ERR_STATE")
                }
            }
        }
    }

    /// Seal a TLS 1.3 authenticated close_notify alert (level=1 warning, desc=0) under the current TX key.
    pub fn sansio_seal_close_notify(ctx: SansIoCoreCtx, out_cap: i64) -> SansIoStep {
        if (!al_truthy(&(sansio_ctx_slots_live_p(ctx)))) {
            sansio_wipe_ctx_slots_bang(ctx);
            acr_tls_sansio_core::SansIoStep::SansStepFatal(sansiocorectx_ctx_id(ctx), "ERR_STATE")
        } else {
            seal_inner_record(ctx, 21, concat(bytes_byte(1), bytes_byte(0)), out_cap)
        }
    }

    /// Unconditionally wipe every SecretSlot referenced by ctx and return an idempotently scrubbed ctx.
    pub fn sansio_scrub_ctx_bang(ctx: SansIoCoreCtx) -> SansIoCoreCtx {
        let _w = sansio_wipe_ctx_slots_bang(ctx);
        make_sansiocorectx(
            sansiocorectx_ctx_id(ctx),
            sansiocorectx_epoch(ctx),
            sansiocorectx_tx_seq(ctx),
            sansiocorectx_rx_seq(ctx),
            sansiocorectx_aead_limit(ctx),
            sansiocorectx_suite_id(ctx),
            true,
            0,
            ""
        )
    }

    /// Build an RFC 8446 ServerHello handshake message for (sh-rand, cipher, group, server-share).
    // local
    fn build_server_hello_msg(sh_rand: String, cipher: i64, grp: i64, share: String) -> String {
        let sv_ext = tls_ext(43, concat(bytes_byte(3), bytes_byte(4)));
        let ks_ext = tls_ext(51, encode_key_share_entry(grp, share));
        let exts = concat(sv_ext, ks_ext);
        let sb: Strbuf = strbuf_new(al_wrap((48 + exts.len()))); // !unique
        let sb_2: Strbuf = strbuf_push_byte_bang(sb, 3); // !unique
        let sb_3: Strbuf = strbuf_push_byte_bang(sb_2, 3); // !unique
        let sb_4: Strbuf = strbuf_push_str_bang(sb_3, sh_rand); // !unique
        let sb_5: Strbuf = strbuf_push_byte_bang(sb_4, 0); // !unique
        let sb_6: Strbuf = push_u16_be(sb_5, cipher); // !unique
        let sb_7: Strbuf = strbuf_push_byte_bang(sb_6, 0); // !unique
        let sb_8: Strbuf = push_u16_be(sb_7, exts.len()); // !unique
        let sb_9: Strbuf = strbuf_push_str_bang(sb_8, exts); // !unique
        hs_msg(2, strbuf_to_str(sb_9))
    }

    /// Build an RFC 8446 Certificate handshake message from DER cert list.
    // local
    // !unique: sb: !strbuf
    fn build_cert_entries_loop(ders: Vec<String>, sb: Strbuf) -> String {
        if ders.is_none() {
            strbuf_to_str(sb)
        } else {
            let d = head(ders);
            let s1: Strbuf = push_u24_be(sb, d.len()); // !unique
            let s2: Strbuf = strbuf_push_str_bang(s1, d); // !unique
            let s3: Strbuf = push_u16_be(s2, 0); // !unique
            build_cert_entries_loop(tail(ders), s3)
        }
    }

    /// Encode an RFC 8446 Certificate handshake message with empty context.
    // local
    fn build_cert_msg(ders: Vec<String>) -> String {
        let entries = build_cert_entries_loop(ders, strbuf_new(256));
        let sb: Strbuf = strbuf_new(al_wrap((4 + entries.len()))); // !unique
        let sb_2: Strbuf = strbuf_push_byte_bang(sb, 0); // !unique
        let sb_3: Strbuf = push_u24_be(sb_2, entries.len()); // !unique
        let sb_4: Strbuf = strbuf_push_str_bang(sb_3, entries); // !unique
        hs_msg(11, strbuf_to_str(sb_4))
    }

    /// Parse ClientHello record header & first key_share entry with full bounds checks.
    // local
    fn extract_ch_first_kex(ch_rec: String) -> r::Result<(String, i64, String), String> {
        if ((ch_rec.len() < 50) ||
            (!(al_at(ch_rec, 0) == 22)) ||
            (!(al_wrap((5 + tc::u16_be_at(ch_rec, 3))) == ch_rec.len()))) {
            r::err("ERR_NET_PROTO")
        } else {
            let ch_msg = (&ch_rec[5..ch_rec.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let clen = ch_msg.len();
            if ((clen < 42) ||
                (!(al_at(ch_msg, 0) == 1)) ||
                (!(al_wrap((4 + tc::u24_be_at(ch_msg, 1))) == clen))) {
                r::err("ERR_NET_PROTO")
            } else {
                let sid_len = al_at(ch_msg, 38);
                let cs_off = al_wrap((39 + sid_len));
                if (al_wrap((cs_off + 2)) > clen) {
                    r::err("ERR_NET_PROTO")
                } else {
                    let cs_len = tc::u16_be_at(ch_msg, cs_off);
                    let comp_off = al_wrap((al_wrap((cs_off + 2)) + cs_len));
                    if (al_wrap((comp_off + 1)) > clen) {
                        r::err("ERR_NET_PROTO")
                    } else {
                        let comp_len = al_at(ch_msg, comp_off);
                        let ext_off = al_wrap((al_wrap((comp_off + 1)) + comp_len));
                        if (ext_off > clen) {
                            r::err("ERR_NET_PROTO")
                        } else {
                            let exts = parse_exts_exact(ch_msg, ext_off);
                            if (exts.is_none() || (!exts.contains_key(51))) {
                                r::err("ERR_NET_PROTO")
                            } else {
                                let ks = exts.get(51);
                                if (ks.len() < 6) {
                                    r::err("ERR_NET_PROTO")
                                } else {
                                    let grp = tc::u16_be_at(ks, 2);
                                    let klen = tc::u16_be_at(ks, 4);
                                    if ((klen <= 0) || (al_wrap((6 + klen)) > ks.len())) {
                                        r::err("ERR_NET_PROTO")
                                    } else {
                                        r::ok(
                                            vec![
                                                ch_msg,
                                                grp,
                                                (&ks[6..al_wrap((6 + klen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                                            ]
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// Build a complete RFC 8446 + X25519MLKEM768 server flight (ServerHello rec || Encrypted EE+Cert+CV+Fin rec)
    /// answering a ClientHello record, returning (flight-wire . (s-ap-sec . c-ap-sec)) for self-tests and peer tests.
    pub fn sansio_build_server_flight(ch_rec: String, cipher: i64, alpn: String, cert_ders: Vec<String>, ed25519_seed32: String, srv_seed32: String) -> r::Result<(String, (String, String)), String> {
        if ((!(ed25519_seed32.len() == 32)) || (!(srv_seed32.len() == 32)) || cert_ders.is_none()) {
            r::err("ERR_ARG")
        } else {
            let __xar_m = extract_ch_first_kex(ch_rec);
            if false {
                r::err(e)
            } else if false {
                let ch_msg = al_at(parsed, 0);
                let grp = al_at(parsed, 1);
                let c_share = al_at(parsed, 2);
                let sh_rand = tc::hkdf_expand_label_h(32, srv_seed32, "srv sh rand", "", 32);
                let sx_sk = tc::hkdf_expand_label_h(32, srv_seed32, "srv x25519 sk", "", 32);
                let ml_m = tc::hkdf_expand_label_h(32, srv_seed32, "srv mlkem m", "", 32);
                let kex_r = if (grp == grp_x25519_mlkem768()) {
                    {
                        let __xar_m_2 = kem::x25519_mlkem768_server_encaps(c_share, ml_m, sx_sk);
                        if false {
                            r::err(e)
                        } else if false {
                            r::ok(cons(kem::kemenc_ct(enc), kem::kemenc_ss(enc)))
                        } else {
                            None
                        }
                    }
                } else {
                    {
                        let __xar_m_2 = c::x25519_base(sx_sk);
                        if false {
                            r::err(e)
                        } else if false {
                            let __xar_m_3 = c::x25519(sx_sk, c_share);
                            if false {
                                r::err(e)
                            } else if false {
                                r::ok(cons(spub, sh))
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    }
                };
                let __xar_m_2 = kex_r;
                if false {
                    r::err("ERR_STATE")
                } else if false {
                    let s_share = head(kpr);
                    let shared = tail(kpr);
                    let sh_msg = build_server_hello_msg(sh_rand, cipher, grp, s_share);
                    let hl = tc::tls_cipher_hash_len(cipher);
                    let z = tc::zero_bytes(hl);
                    let empty_h = tc::tls_hash(hl, "");
                    let early = tc::hkdf_extract_h(hl, z, z);
                    let d_early = tc::hkdf_expand_label_h(hl, early, "derived", empty_h, hl);
                    let hs_sec = tc::hkdf_extract_h(hl, d_early, shared);
                    let tr_sh = concat(ch_msg, sh_msg);
                    let th_sh = tc::tls_hash(hl, tr_sh);
                    let s_hs = tc::hkdf_expand_label_h(hl, hs_sec, "s hs traffic", th_sh, hl);
                    let d_hs = tc::hkdf_expand_label_h(hl, hs_sec, "derived", empty_h, hl);
                    let master = tc::hkdf_extract_h(hl, d_hs, z);
                    let ee_exts = build_alpn_ext(alpn);
                    let ee_msg = hs_msg(8, concat(tc::bytes_u16_be(ee_exts.len()), ee_exts));
                    let cert_msg = build_cert_msg(cert_ders);
                    let tr_cert = concat(tr_sh, concat(ee_msg, cert_msg));
                    let th_cert = tc::tls_hash(hl, tr_cert);
                    let cv_input = concat("                                                                ", concat("TLS 1.3, server CertificateVerify", concat(bytes_byte(0), th_cert)));
                    let __xar_m_3 = c::ed25519_sign(ed25519_seed32, cv_input);
                    if false {
                        r::err("ERR_STATE")
                    } else if false {
                        let cv_msg = hs_msg(15, concat(tc::bytes_u16_be(2055), concat(tc::bytes_u16_be(cv_sig.len()), cv_sig)));
                        let tr_cv = concat(tr_cert, cv_msg);
                        let th_cv = tc::tls_hash(hl, tr_cv);
                        let sfk = tc::hkdf_expand_label_h(hl, s_hs, "finished", "", hl);
                        let sfin_msg = hs_msg(20, tc::tls_hmac(hl, sfk, th_cv));
                        let tr_sf = concat(tr_cv, sfin_msg);
                        let th_sf = tc::tls_hash(hl, tr_sf);
                        let s_ap = tc::hkdf_expand_label_h(hl, master, "s ap traffic", th_sf, hl);
                        let c_ap = tc::hkdf_expand_label_h(hl, master, "c ap traffic", th_sf, hl);
                        let inner = concat(ee_msg, concat(cert_msg, concat(cv_msg, concat(sfin_msg, bytes_byte(22)))));
                        let skey_sl = pqc::tls_slot_from_key(tc::tls_traffic_key(cipher, s_hs));
                        let siv = tc::tls_traffic_iv(cipher, s_hs);
                        let aad = concat(bytes_byte(23), concat(bytes_byte(3), concat(bytes_byte(3), tc::bytes_u16_be(al_wrap((inner.len() + 16))))));
                        if ((skey_sl <= 0) || (!(siv.len() == 12))) {
                            if (skey_sl > 0) {
                                secret_slot_wipe_bang(skey_sl);
                            }
                            r::err("ERR_STATE")
                        } else {
                            let ct = pqc::tls_slot_seal(cipher, skey_sl, sansio_tls_nonce(siv, 0), aad, inner);
                            let _w = secret_slot_wipe_bang(skey_sl);
                            if (!(ct.len() == al_wrap((inner.len() + 16)))) {
                                r::err("ERR_STATE")
                            } else {
                                let sh_rec = sansio_build_record(22, 3, sh_msg);
                                let flight = concat(sh_rec, concat(aad, ct));
                                r::ok(cons(flight, cons(s_ap, c_ap)))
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
        }
    }

    /// Build the deterministic RFC 8446 + X25519MLKEM768 boot self-test fixture matching
    /// os_net_tls_native/tls-sans-io-port-self-test-p (sni="selftest.lan", alpn="http/1.1", seed32).
    /// Returns (self-test-pin32 . self-test-flight-wire).
    pub fn sansio_self_test_fixture() -> (String, String) {
        let srv_ed_seed = concat("SelftestEd25519K", "eySeed0123456789");
        let srv_kex_seed = concat("SelftestKexSeed!", "9876543210fedcba");
        let cli_seed32 = concat("0123456789abcdef", "fedcba9876543210");
        let ed_pub = {
            let __xar_m = c::ed25519_public_key(srv_ed_seed);
            if false {
                p
            } else if false {
                ""
            } else {
                None
            }
        };
        let spec = x509::make_certbuildspec(
            1,
            vec![cons("CN", "selftest.lan")],
            vec![cons("CN", "selftest.lan")],
            1700000000,
            1700000500,
            None,
            None,
            0,
            xext::ku_digital_signature(),
            vec![xext::oid_eku_server_auth()],
            vec!["selftest.lan"],
            None,
            None,
            None,
            None,
            None,
            None,
            None
        );
        let cert_der = {
            let __xar_m = x509::x509_build_self_signed(spec, x509::prived25519(srv_ed_seed, ed_pub));
            if false {
                d
            } else if false {
                ""
            } else {
                None
            }
        };
        let pin32 = {
            let __xar_m = sansio_x509_pubkey_pin(xext::pked25519(ed_pub));
            if false {
                p
            } else if false {
                ""
            } else {
                None
            }
        };
        let cfg = make_sansiocfg(3, 1, "selftest.lan", "http/1.1", None, vec![pin32], 100);
        let __xar_m = sansio_init_ch(cfg, cli_seed32, 4096);
        if false {
            cons("", "")
        } else if false {
            let ctx0 = head(init_pr);
            let ch_rec = tail(init_pr);
            let _w = sansio_scrub_ctx_bang(ctx0);
            let __xar_m_2 = sansio_build_server_flight(ch_rec, sansio_cs_aes128_gcm(), "http/1.1", vec![cert_der], srv_ed_seed, srv_kex_seed);
            if false {
                cons("", "")
            } else if false {
                cons(pin32, head(tup))
            } else {
                None
            }
        } else {
            None
        }
    }

}

