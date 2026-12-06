// [Alien pure view (rust) | 197 fns, 16 structs | 54 effectful]
// effects: spawn=6
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_quic {
    // export: quicconfig, quicidentity, quicconn, quiclistener, quicstats, qkeys, qhdr, qpacket, qframe, fpadding, fping, fack, fresetstream, fstopsending, fcrypto, fnewtoken, fstream, fmaxdata, fmaxstreamdata, fmaxstreams, fblocked, fnewconnid, fretireconnid, fpathchallenge, fpathresponse, fconnclose, fhandshakedone, qmsg, qreply, qrbool, qrint, qrdata, qrconn, qrinfo, make-quicconfig, quicconfig-alpn, quicconfig-drop-every, quicconfig-pub, quicidentity-seed, quicidentity-pub, make-qkeys, qkeys-key, qkeys-iv, qkeys-hp, qhdr-long, qhdr-ptype, qhdr-dcid, qhdr-scid, qhdr-token, qhdr-pnoff, qhdr-end, qpacket-pn, qpacket-payload, make-quicconn, quicconn-pid, quicconn-client, quiclistener-port, quicstats-state, quicstats-cwnd, quicstats-ssthresh, quicstats-bif, quicstats-sent, quicstats-recv, quicstats-lost, quicstats-retx, quicstats-dropped, quicstats-srtt-us, quicstats-peer-code, quicstats-local-code, quicstats-streams, quicstats-dcid, quic-hex, quic-unhex, quic-vlq-len, quic-vlq-encode, quic-vlq-decode, quic-vlq-decode-min, quic-pn-encode-len, quic-pn-decode, quic-encode-frame, quic-encode-frames, quic-decode-frames, quic-initial-secrets, quic-derive-keys, quic-derive-aes128-keys, quic-derive-keys-for, quic-protect-long, quic-protect-short, quic-parse-header, quic-unprotect, quic-new-identity, quic-server-config, quic-client-config, quic-config-with-drop, quic-config-with-windows, quic-listen, quic-listen-cipher, quic-listen-no-mig, quic-listener-port, quic-listener-conns, quic-accept, quic-accept-async, quic-listener-close, quic-pn-window-add, quic-pn-window-dup, quic-debug-frames, quic-debug-dgrams, quic-debug-acks, quic-debug-mig, quic-connect, quic-connect-cipher, quic-migrate, quic-open-stream, quic-stream-send, quic-stream-recv, quic-stream-reset, quic-accept-stream, quic-accept-stream-async, quic-close, quic-stats

    use acr_net::*;

    use acr_tls as tls;

    use acr_supervisor as sup;

    use acr_quic_wire::*;

    use acr_quic_crypto as qc;

    use acr_quic_cc as qcc;

    /// Lowercase hex encoding of a byte string, used by tests and diagnostics.
    pub fn quic_hex(s: String) -> String {
        hex_loop(s, al_wrap((s.len() - 1)), None)
    }

    /// Decode a hex string to bytes, or nil for odd length or invalid digits.
    pub fn quic_unhex(s: String) -> Option<String> {
        unhex(s)
    }

    /// Minimal encoded size of v in bytes (1, 2, 4 or 8).
    pub fn quic_vlq_len(v: i64) -> i64 {
        vlq_len(v)
    }

    /// Minimal varint encoding of v, or nil when v is negative or above the fixnum ceiling.
    pub fn quic_vlq_encode(v: i64) -> Option<String> {
        vlq_encode(v)
    }

    /// Decode a varint at off as (value . next-offset), or nil when truncated or overflowing.
    pub fn quic_vlq_decode(s: String, off: i64) -> Option<(i64, i64)> {
        vlq_decode(s, off)
    }

    /// Like quic-vlq-decode but also rejects non-minimal encodings (required for frame types).
    pub fn quic_vlq_decode_min(s: String, off: i64) -> Option<(i64, i64)> {
        vlq_decode_min(s, off)
    }

    /// Bytes needed to encode pn so the peer can recover it given our largest acknowledged packet.
    pub fn quic_pn_encode_len(pn: i64, largest_acked: i64) -> i64 {
        pn_encode_len(pn, largest_acked)
    }

    /// Recover a full packet number from its truncated nbits encoding (RFC 9000 Appendix A.3).
    pub fn quic_pn_decode(largest: i64, truncated: i64, nbits: i64) -> i64 {
        pn_decode(largest, truncated, nbits)
    }

    /// QUIC frames; FAck ranges are descending (largest . smallest) pairs, FBlocked kind is the
    /// wire type 0x14..0x17 (DATA_BLOCKED, STREAM_DATA_BLOCKED, STREAMS_BLOCKED bidi/uni).
    #[derive(Debug, Clone, PartialEq)]
    pub enum QFrame {
        FPadding(i64),
        FPing,
        FAck(i64, Vec<(i64, i64)>),
        FResetStream(i64, i64, i64),
        FStopSending(i64, i64),
        FCrypto(i64, String),
        FNewToken(String),
        FStream(i64, i64, String, bool),
        FMaxData(i64),
        FMaxStreamData(i64, i64),
        FMaxStreams(bool, i64),
        FBlocked(i64, i64, i64),
        FNewConnId(i64, i64, String, String),
        FRetireConnId(i64),
        FPathChallenge(String),
        FPathResponse(String),
        FConnClose(bool, i64, i64, String),
        FHandshakeDone,
    }

    /// Wire encoding of one frame; STREAM frames always carry an explicit length.
    pub fn quic_encode_frame(f: QFrame) -> String {
        match f {
            acr_quic::QFrame::FPadding(n) => {
                zeros(n)
            }
            acr_quic::QFrame::FPing => {
                b1(1)
            }
            acr_quic::QFrame::FAck(delay, rs) => {
                enc_ack(delay, rs)
            }
            acr_quic::QFrame::FResetStream(sid, code, fin) => {
                concat(b1(4), vlq(sid), vlq(code), vlq(fin))
            }
            acr_quic::QFrame::FStopSending(sid, code) => {
                concat(b1(5), vlq(sid), vlq(code))
            }
            acr_quic::QFrame::FCrypto(off, d) => {
                concat(b1(6), vlq(off), vlq(d.len()), d)
            }
            acr_quic::QFrame::FNewToken(tk) => {
                concat(b1(7), vlq(tk.len()), tk)
            }
            acr_quic::QFrame::FStream(sid, off, d, fin) => {
                concat(b1((10 | ((if (off > 0) { 4 } else { 0 }) | (if al_truthy(&(fin)) { 1 } else { 0 })))), vlq(sid), (if (off > 0) { vlq(off) } else { "" }), vlq(d.len()), d)
            }
            acr_quic::QFrame::FMaxData(n) => {
                concat(b1(16), vlq(n))
            }
            acr_quic::QFrame::FMaxStreamData(sid, n) => {
                concat(b1(17), vlq(sid), vlq(n))
            }
            acr_quic::QFrame::FMaxStreams(bidi, n) => {
                concat(b1((if al_truthy(&(bidi)) { 18 } else { 19 })), vlq(n))
            }
            acr_quic::QFrame::FBlocked(kind, sid, n) => {
                if (kind == 21) {
                    concat(b1(21), vlq(sid), vlq(n))
                } else {
                    concat(b1(kind), vlq(n))
                }
            }
            acr_quic::QFrame::FNewConnId(seq, ret, cid, tok) => {
                concat(b1(24), vlq(seq), vlq(ret), b1(cid.len()), cid, tok)
            }
            acr_quic::QFrame::FRetireConnId(seq) => {
                concat(b1(25), vlq(seq))
            }
            acr_quic::QFrame::FPathChallenge(d) => {
                concat(b1(26), d)
            }
            acr_quic::QFrame::FPathResponse(d) => {
                concat(b1(27), d)
            }
            acr_quic::QFrame::FConnClose(app, code, ft, reason) => {
                if al_truthy(&(app)) {
                    concat(b1(29), vlq(code), vlq(reason.len()), reason)
                } else {
                    concat(b1(28), vlq(code), vlq(ft), vlq(reason.len()), reason)
                }
            }
            acr_quic::QFrame::FHandshakeDone => {
                b1(30)
            }
        }
    }

    /// Encode frames into chunks, preserving order.
    // local
    fn enc_frames_loop(fs: Vec<QFrame>, acc: Vec<String>) -> String {
        if fs.is_none() {
            bytes_concat(reverse(acc))
        } else {
            enc_frames_loop(tail(fs), cons(quic_encode_frame(head(fs)), acc))
        }
    }

    /// Concatenated wire encoding of a frame list (a packet payload).
    pub fn quic_encode_frames(fs: Vec<QFrame>) -> String {
        enc_frames_loop(fs, None)
    }

    /// Decode an ACK frame body (ECN counts are parsed and discarded for type 0x03).
    // local
    fn dec_ack(s: String, p: i64, end: i64, ecn: bool) -> Option<(QFrame, i64)> {
        let r = dec_ack_raw(s, p, end, ecn);
        if r.is_none() {
            None
        } else {
            cons(acr_quic::QFrame::FAck(head(head(r)), tail(head(r))), tail(r))
        }
    }

    /// Decode a STREAM frame body using the OFF/LEN/FIN bits of its type byte.
    // local
    fn dec_stream(s: String, p: i64, end: i64, ft: i64) -> Option<(QFrame, i64)> {
        let r = dec_stream_raw(s, p, end, ft);
        if r.is_none() {
            None
        } else {
            let meta = head(head(r));
            let body = tail(head(r));
            cons(acr_quic::QFrame::FStream(head(meta), tail(meta), head(body), tail(body)), tail(r))
        }
    }

    /// Decode a CONNECTION_CLOSE body (transport 0x1c carries the offending frame type).
    // local
    fn dec_close(s: String, p: i64, end: i64, app: bool) -> Option<(QFrame, i64)> {
        let r = dec_close_raw(s, p, end, app);
        if r.is_none() {
            None
        } else {
            let meta = head(head(r));
            cons(acr_quic::QFrame::FConnClose(app, head(meta), tail(meta), tail(head(r))), tail(r))
        }
    }

    /// Decode a frame whose body is n varints, building it with mk.
    // local
    fn dec_ints(s: String, p: i64, end: i64, n: i64, mk: impl Fn(Vec<i64>) -> QFrame) -> Option<(QFrame, i64)> {
        let r = vlqs(s, p, end, n, None);
        if r.is_none() {
            None
        } else {
            cons(mk(head(r)), tail(r))
        }
    }

    /// Decode the body of a non-PADDING frame of wire type ft starting at p.
    // local
    fn dec_frame(s: String, p: i64, end: i64, ft: i64) -> Option<(QFrame, i64)> {
        if (ft == 1) {
            cons(acr_quic::QFrame::FPing, p)
        } else if ((ft == 2) || (ft == 3)) {
            dec_ack(s, p, end, (ft == 3))
        } else if (ft == 4) {
            dec_ints(s, p, end, 3, (|v: Vec<i64>| -> QFrame {
                acr_quic::QFrame::FResetStream(nth(0, v), nth(1, v), nth(2, v))
            }))
        } else if (ft == 5) {
            dec_ints(s, p, end, 2, (|v: Vec<i64>| -> QFrame {
                acr_quic::QFrame::FStopSending(nth(0, v), nth(1, v))
            }))
        } else if (ft == 6) {
            if (!(al_truthy(&(vlq_ok(s, p, end))))) {
                None
            } else {
                let rs = dec_lenbytes(s, al_wrap((p + vlq_size_at(s, p))), end);
                if (rs.is_none() || (vlq_at(s, p) > al_wrap((vlq_ceiling() - head(rs).len())))) {
                    None
                } else {
                    cons(acr_quic::QFrame::FCrypto(vlq_at(s, p), head(rs)), tail(rs))
                }
            }
        } else if (ft == 7) {
            let rs = dec_lenbytes(s, p, end);
            if (rs.is_none() || (head(rs).len() == 0)) {
                None
            } else {
                cons(acr_quic::QFrame::FNewToken(head(rs)), tail(rs))
            }
        } else if ((ft >= 8) && (ft <= 15)) {
            dec_stream(s, p, end, ft)
        } else if (ft == 16) {
            dec_ints(s, p, end, 1, (|v: Vec<i64>| -> QFrame {
                acr_quic::QFrame::FMaxData(nth(0, v))
            }))
        } else if (ft == 17) {
            dec_ints(s, p, end, 2, (|v: Vec<i64>| -> QFrame {
                acr_quic::QFrame::FMaxStreamData(nth(0, v), nth(1, v))
            }))
        } else if ((ft == 18) || (ft == 19)) {
            let r = stream_count_at(s, p, end);
            if r.is_none() {
                None
            } else {
                cons(acr_quic::QFrame::FMaxStreams((ft == 18), head(r)), tail(r))
            }
        } else if (ft == 21) {
            dec_ints(s, p, end, 2, (|v: Vec<i64>| -> QFrame {
                acr_quic::QFrame::FBlocked(21, nth(0, v), nth(1, v))
            }))
        } else if (ft == 20) {
            dec_ints(s, p, end, 1, (|v: Vec<i64>| -> QFrame {
                acr_quic::QFrame::FBlocked(20, 0, nth(0, v))
            }))
        } else if ((ft == 22) || (ft == 23)) {
            let r = stream_count_at(s, p, end);
            if r.is_none() {
                None
            } else {
                cons(acr_quic::QFrame::FBlocked(ft, 0, head(r)), tail(r))
            }
        } else if (ft == 24) {
            let r = dec_new_cid_raw(s, p, end);
            if r.is_none() {
                None
            } else {
                cons(
                    acr_quic::QFrame::FNewConnId(head(head(r)), tail(head(r)), head(head(tail(r))), tail(head(tail(r)))),
                    tail(tail(r))
                )
            }
        } else if (ft == 25) {
            if (!(al_truthy(&(vlq_ok(s, p, end))))) {
                None
            } else {
                cons(acr_quic::QFrame::FRetireConnId(vlq_at(s, p)), al_wrap((p + vlq_size_at(s, p))))
            }
        } else if ((ft == 26) || (ft == 27)) {
            if (al_wrap((p + 8)) > end) {
                None
            } else {
                cons(
                    if (ft == 26) {
                        acr_quic::QFrame::FPathChallenge((&s[p..al_wrap((p + 8))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                    } else {
                        acr_quic::QFrame::FPathResponse((&s[p..al_wrap((p + 8))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                    },
                    al_wrap((p + 8))
                )
            }
        } else if ((ft == 28) || (ft == 29)) {
            dec_close(s, p, end, (ft == 29))
        } else if (ft == 30) {
            cons(acr_quic::QFrame::FHandshakeDone, p)
        } else {
            None
        }
    }

    /// Decode frames until end; frame types must be minimally encoded and fully present.
    // local
    fn dec_frames_loop(s: String, off: i64, end: i64, acc: Vec<QFrame>) -> Option<Vec<QFrame>> {
        if (off >= end) {
            reverse(acc)
        } else if (!(al_truthy(&(vlq_ok(s, off, end))))) {
            None
        } else {
            let ft = vlq_at(s, off);
            let sz = vlq_size_at(s, off);
            if (!(sz == quic_vlq_len(ft))) {
                None
            } else if (ft == 0) {
                let stop = zero_run(s, off, end);
                dec_frames_loop(s, stop, end, cons(acr_quic::QFrame::FPadding(al_wrap((stop - off))), acc))
            } else {
                let r = dec_frame(s, al_wrap((off + sz)), end, ft);
                if r.is_none() {
                    None
                } else {
                    dec_frames_loop(s, tail(r), end, cons(head(r), acc))
                }
            }
        }
    }

    /// Decode a packet payload into frames, or nil when empty or malformed (FRAME_ENCODING_ERROR).
    pub fn quic_decode_frames(payload: String) -> Option<Vec<QFrame>> {
        if (payload.len() == 0) {
            None
        } else {
            dec_frames_loop(payload, 0, payload.len(), None)
        }
    }

    /// True when a frame obliges the peer to acknowledge its packet.
    // local
    fn frame_eliciting(f: QFrame) -> bool {
        match f {
            acr_quic::QFrame::FPadding(_) => {
                None
            }
            acr_quic::QFrame::FAck(_, _) => {
                None
            }
            acr_quic::QFrame::FConnClose(_, _, _, _) => {
                None
            }
            _ => {
                true
            }
        }
    }

    /// True when any frame in fs is ack-eliciting.
    // local
    fn frames_eliciting(fs: Vec<QFrame>) -> bool {
        if fs.is_none() {
            None
        } else if al_truthy(&(frame_eliciting(head(fs)))) {
            true
        } else {
            frames_eliciting(tail(fs))
        }
    }

    /// Packet protection material for one direction of one packet number space ("" key = absent).
    pub struct QKeys {
        pub key: String,
        pub iv: String,
        pub hp: String,
    }

    pub fn make_qkeys(key: String, iv: String, hp: String) -> QKeys {
        QKeys { key, iv, hp }
    }

    /// Parsed but still protected packet header; pnoff and end are offsets into the packet bytes.
    pub struct QHdr {
        pub long: bool,
        pub ptype: i64,
        pub dcid: String,
        pub scid: String,
        pub token: String,
        pub pnoff: i64,
        pub end: i64,
    }

    pub fn make_qhdr(long: bool, ptype: i64, dcid: String, scid: String, token: String, pnoff: i64, end: i64) -> QHdr {
        QHdr { long, ptype, dcid, scid, token, pnoff, end }
    }

    /// Successfully authenticated packet: full packet number, plaintext payload, unmasked first byte.
    pub struct QPacket {
        pub pn: i64,
        pub payload: String,
        pub first: i64,
    }

    pub fn make_qpacket(pn: i64, payload: String, first: i64) -> QPacket {
        QPacket { pn, payload, first }
    }

    /// Absent key material for spaces whose keys are not yet derived or already discarded.
    // local
    fn no_keys() -> QKeys {
        make_qkeys("", "", "")
    }

    /// True when the keys can protect packets (16 B AES-128-GCM or 32 B ChaCha20-Poly1305).
    // local
    fn keys_ok(k: QKeys) -> bool {
        ((qkeys_key(k).len() == 16) || (qkeys_key(k).len() == 32))
    }

    /// Derive ChaCha20-Poly1305 packet keys from a traffic secret with the RFC 9001 labels.
    pub fn quic_derive_keys(secret: String) -> QKeys {
        make_qkeys(
            tls::hkdf_expand_label(secret, "quic key", "", 32),
            tls::hkdf_expand_label(secret, "quic iv", "", 12),
            tls::hkdf_expand_label(secret, "quic hp", "", 32)
        )
    }

    /// Derive RFC 9001 AES-128-GCM packet keys (16-byte key/hp, 12-byte iv) for Initial and TLS_AES_128_GCM_SHA256.
    pub fn quic_derive_aes128_keys(secret: String) -> QKeys {
        make_qkeys(
            tls::hkdf_expand_label(secret, "quic key", "", 16),
            tls::hkdf_expand_label(secret, "quic iv", "", 12),
            tls::hkdf_expand_label(secret, "quic hp", "", 16)
        )
    }

    /// Derive packet keys matching the negotiated TLS 1.3 cipher suite (0x1301 AES-128-GCM or 0x1303 ChaCha20).
    pub fn quic_derive_keys_for(cipher: i64, secret: String) -> QKeys {
        if (cipher == qc::cipher_chacha20_poly1305()) {
            quic_derive_keys(secret)
        } else {
            quic_derive_aes128_keys(secret)
        }
    }

    /// RFC 9001 Section 5.2 Initial secrets (client . server) for the client's original DCID.
    pub fn quic_initial_secrets(odcid: String) -> (String, String) {
        let init = tls::hkdf_extract(hexc("38762cf7f55934b34d179ae6a4c80cadccbb7f0a"), odcid);
        cons(
            tls::hkdf_expand_label(init, "client in", "", 32),
            tls::hkdf_expand_label(init, "server in", "", 32)
        )
    }

    /// Build a protected 1-RTT short header packet (spin and key phase bits zero).
    pub fn quic_protect_short(dcid: String, pn: i64, largest_acked: i64, payload: String, k: QKeys) -> String {
        qc::protect_short_raw(dcid, pn, largest_acked, payload, qkeys_key(k), qkeys_iv(k), qkeys_hp(k))
    }

    /// Build a protected long header packet; ptype 0 is Initial (with token) and 2 is Handshake.
    pub fn quic_protect_long(ptype: i64, dcid: String, scid: String, token: String, pn: i64, largest_acked: i64, payload: String, k: QKeys) -> String {
        qc::protect_long_raw(
            ptype,
            dcid,
            scid,
            token,
            pn,
            largest_acked,
            payload,
            qkeys_key(k),
            qkeys_iv(k),
            qkeys_hp(k)
        )
    }

    /// Parse the invariant and version 1 header fields of the first packet in s; short headers use
    /// short-dcid-len. Returns nil for malformed, Retry, 0-RTT-less version mismatches and truncation.
    pub fn quic_parse_header(s: String, short_dcid_len: i64) -> Option<QHdr> {
        let r = parse_hdr_raw(s, short_dcid_len);
        if r.is_none() {
            None
        } else {
            make_qhdr(
                hdrraw_long(r),
                hdrraw_ptype(r),
                hdrraw_dcid(r),
                hdrraw_scid(r),
                hdrraw_token(r),
                hdrraw_pnoff(r),
                hdrraw_end(r)
            )
        }
    }

    /// Remove header protection and authenticate the packet; nil on any failure, including nonzero
    /// reserved bits after unmasking and a short header Key Phase of 1 (key updates are not implemented).
    pub fn quic_unprotect(pkt: String, h: QHdr, k: QKeys, largest: i64) -> Option<QPacket> {
        let r = qc::unprotect_raw(
            pkt,
            qhdr_pnoff(h),
            qhdr_end(h),
            qhdr_long(h),
            qkeys_key(k),
            qkeys_iv(k),
            qkeys_hp(k),
            largest
        );
        if r.is_none() {
            None
        } else {
            make_qpacket(head(r), head(tail(r)), tail(tail(r)))
        }
    }

    /// Header protection removal and AEAD authentication leaving the reserved bits to the caller.
    // local
    fn unprotect_any(pkt: String, h: QHdr, k: QKeys, largest: i64) -> Option<QPacket> {
        let r = qc::unprotect_raw_any(
            pkt,
            qhdr_pnoff(h),
            qhdr_end(h),
            qhdr_long(h),
            qkeys_key(k),
            qkeys_iv(k),
            qkeys_hp(k),
            largest
        );
        if r.is_none() {
            None
        } else {
            make_qpacket(head(r), head(tail(r)), tail(tail(r)))
        }
    }

    /// Endpoint configuration: Ed25519 seed (server), server public key (server) or pinned key (client,
    /// "" accepts any key that proves possession), ALPN, simulated loss (drop every Nth outbound 1-RTT
    /// ack-eliciting packet, 0 = off), idle timeout, flow control windows and the peer stream limit.
    pub struct QuicConfig {
        pub seed: String,
        pub pub_: String,
        pub alpn: String,
        pub drop_every: i64,
        pub idle_ms: i64,
        pub max_data: i64,
        pub max_stream_data: i64,
        pub max_streams: i64,
    }

    pub fn make_quicconfig(seed: String, pub_: String, alpn: String, drop_every: i64, idle_ms: i64, max_data: i64, max_stream_data: i64, max_streams: i64) -> QuicConfig {
        QuicConfig { seed, pub_, alpn, drop_every, idle_ms, max_data, max_stream_data, max_streams }
    }

    /// Server Ed25519 identity: 32-byte private seed and raw public key.
    pub struct QuicIdentity {
        pub seed: String,
        pub pub_: String,
    }

    pub fn make_quicidentity(seed: String, pub_: String) -> QuicIdentity {
        QuicIdentity { seed, pub_ }
    }

    /// Snapshot of connection state: state 0 handshake, 1 established, 2 closing, 3 draining/closed;
    /// close codes are -1 until a CONNECTION_CLOSE is received (peer) or sent (local).
    pub struct QuicStats {
        pub state: i64,
        pub cwnd: i64,
        pub ssthresh: i64,
        pub bif: i64,
        pub sent: i64,
        pub recv: i64,
        pub lost: i64,
        pub retx: i64,
        pub dropped: i64,
        pub srtt_us: i64,
        pub peer_code: i64,
        pub local_code: i64,
        pub streams: i64,
        pub dcid: String,
    }

    pub fn make_quicstats(state: i64, cwnd: i64, ssthresh: i64, bif: i64, sent: i64, recv: i64, lost: i64, retx: i64, dropped: i64, srtt_us: i64, peer_code: i64, local_code: i64, streams: i64, dcid: String) -> QuicStats {
        QuicStats { state, cwnd, ssthresh, bif, sent, recv, lost, retx, dropped, srtt_us, peer_code, local_code, streams, dcid }
    }

    /// Mailbox protocol of the QUIC endpoint (listener) and connection actors.
    #[derive(Debug, Clone, PartialEq)]
    pub enum QMsg {
        QDgram(String, String, i64),
        QDgrams(Vec<(String, (String, Vec<i64>))>),
        QOpen(Pid<QReply>, i64, bool),
        QSend(Pid<QReply>, i64, i64, String, bool),
        QRecv(Pid<QReply>, i64, i64, i64),
        QReset(Pid<QReply>, i64, i64, i64),
        QAcceptStream(Pid<QReply>, i64, i64),
        QWaitReady(Pid<QReply>, i64, i64),
        QClose(Pid<QReply>, i64, i64, String),
        QMigrate(Pid<QReply>, i64),
        QInfo(Pid<QReply>, i64),
        QConnUp(Pid<QMsg>),
        QConnDown(Vec<String>),
        QRegCids(Pid<QMsg>, Vec<String>),
        QAccept(Pid<QReply>, i64, i64),
        QStop(Pid<QReply>, i64),
    }

    /// Replies to API callers, correlated by the caller's tag. QRData: ok nil means error/reset/closed,
    /// ok t with empty data and fin nil means the receive timed out.
    #[derive(Debug, Clone, PartialEq)]
    pub enum QReply {
        QRBool(i64, bool),
        QRInt(i64, i64),
        QRData(i64, String, bool, bool),
        QRConn(i64, Option<Pid<QMsg>>),
        QRInfo(i64, QuicStats),
    }

    /// Handle to a QUIC connection actor.
    pub struct QuicConn {
        pub pid: Pid<QMsg>,
        pub client: bool,
    }

    pub fn make_quicconn(pid: Pid<QMsg>, client: bool) -> QuicConn {
        QuicConn { pid, client }
    }

    /// Handle to a QUIC listener (endpoint actor, bound port and UDP socket handle).
    pub struct QuicListener {
        pub pid: Pid<QMsg>,
        pub port: i64,
        pub fd: i64,
    }

    pub fn make_quiclistener(pid: Pid<QMsg>, port: i64, fd: i64) -> QuicListener {
        QuicListener { pid, port, fd }
    }

    /// Create a fresh server identity from the kernel CSPRNG.
    // !caps: !fs-ro
    pub fn quic_new_identity() -> QuicIdentity {
        let cert = tls::acr_tls_self_signed_cert();
        let pub_ = tls::acr_tls_cert_pubkey(head(cert));
        if pub_.is_none() {
            panic!("{}", "acr_quic: identity generation failed");
        } else {
            make_quicidentity(tail(cert), pub_)
        }
    }

    /// Server configuration with defaults (30 s idle, 1 MiB connection / 256 KiB stream windows).
    pub fn quic_server_config(id: QuicIdentity, alpn: String) -> QuicConfig {
        make_quicconfig(quicidentity_seed(id), quicidentity_pub(id), alpn, 0, 30000, 1048576, 262144, 100)
    }

    /// Client configuration pinning the server Ed25519 key (pin "" accepts any authenticated key).
    pub fn quic_client_config(pin: String, alpn: String) -> QuicConfig {
        make_quicconfig("", pin, alpn, 0, 30000, 1048576, 262144, 100)
    }

    /// Enable deterministic simulated loss of every nth outbound 1-RTT ack-eliciting packet.
    pub fn quic_config_with_drop(c: QuicConfig, n: i64) -> QuicConfig {
        quicconfig_with_drop_every(c, n)
    }

    /// Override the advertised connection and per-stream receive windows.
    pub fn quic_config_with_windows(c: QuicConfig, max_data: i64, max_stream_data: i64) -> QuicConfig {
        quicconfig_with_max_stream_data(quicconfig_with_max_data(c, max_data), max_stream_data)
    }

    /// One packet number space: numbering, received ranges and replay floor, sent packets, queued frames, CRYPTO
    /// stream state (reassembly chunks, contiguous offset, unparsed handshake bytes) and keys.
    pub struct QSpace {
        pub next_pn: i64,
        pub largest_rx: i64,
        pub rx_ranges: Vec<(i64, i64)>,
        pub rx_floor: i64,
        pub ack_pending: bool,
        pub largest_acked: i64,
        pub sent: Senttree<QFrame>,
        pub pending: Vec<QFrame>,
        pub crypto_tx: i64,
        pub crypto_rx: Chunktree,
        pub crypto_rx_off: i64,
        pub crypto_buf: String,
        pub tx: QKeys,
        pub rx: QKeys,
    }

    pub fn make_qspace(next_pn: i64, largest_rx: i64, rx_ranges: Vec<(i64, i64)>, rx_floor: i64, ack_pending: bool, largest_acked: i64, sent: Senttree<QFrame>, pending: Vec<QFrame>, crypto_tx: i64, crypto_rx: Chunktree, crypto_rx_off: i64, crypto_buf: String, tx: QKeys, rx: QKeys) -> QSpace {
        QSpace { next_pn, largest_rx, rx_ranges, rx_floor, ack_pending, largest_acked, sent, pending, crypto_tx, crypto_rx, crypto_rx_off, crypto_buf, tx, rx }
    }

    /// A blocked API call waiting for data, a peer stream or handshake completion.
    pub struct QPend {
        pub reply: Pid<QReply>,
        pub tag: i64,
        pub sid: i64,
        pub deadline: i64,
    }

    pub fn make_qpend(reply: Pid<QReply>, tag: i64, sid: i64, deadline: i64) -> QPend {
        QPend { reply, tag, sid, deadline }
    }

    /// Complete connection actor state; born, rx-bytes, tx-bytes and validated drive the server
    /// handshake timeout and the RFC 9000 Section 8.1 anti-amplification limit, and path-resps counts
    /// queued PATH_RESPONSE frames so a PATH_CHALLENGE flood cannot grow the send queue.
    pub struct QConn {
        pub client: bool,
        pub fd: i64,
        pub ip: String,
        pub port: i64,
        pub dcid: String,
        pub scid: String,
        pub odcid: String,
        pub cfg: QuicConfig,
        pub state: i64,
        pub sp0: QSpace,
        pub sp1: QSpace,
        pub sp2: QSpace,
        pub streams: HashMap<i64, Qstream>,
        pub sendq: Vec<i64>,
        pub new_streams: Vec<i64>,
        pub flow: Qflow,
        pub cc: Qcong,
        pub cnt: Qcnt,
        pub hs: Qhs,
        pub reads: Vec<QPend>,
        pub accepts: Vec<QPend>,
        pub readys: Vec<QPend>,
        pub endpoint: Option<Pid<QMsg>>,
        pub early: Vec<String>,
        pub last_rx: i64,
        pub err_code: i64,
        pub err_reason: String,
        pub peer_code: i64,
        pub local_code: i64,
        pub close_req: Option<QPend>,
        pub close_code: i64,
        pub close_reason: String,
        pub close_dgram: String,
        pub close_resends: i64,
        pub close_due: bool,
        pub linger: i64,
        pub discard: i64,
        pub announced: bool,
        pub born: i64,
        pub rx_bytes: i64,
        pub tx_bytes: i64,
        pub validated: bool,
        pub path_resps: i64,
        pub path: qcc::Qpath,
        pub cids: qcc::Qcids,
        pub rd: Option<Pid<QMsg>>,
    }

    pub fn make_qconn(client: bool, fd: i64, ip: String, port: i64, dcid: String, scid: String, odcid: String, cfg: QuicConfig, state: i64, sp0: QSpace, sp1: QSpace, sp2: QSpace, streams: HashMap<i64, Qstream>, sendq: Vec<i64>, new_streams: Vec<i64>, flow: Qflow, cc: Qcong, cnt: Qcnt, hs: Qhs, reads: Vec<QPend>, accepts: Vec<QPend>, readys: Vec<QPend>, endpoint: Option<Pid<QMsg>>, early: Vec<String>, last_rx: i64, err_code: i64, err_reason: String, peer_code: i64, local_code: i64, close_req: Option<QPend>, close_code: i64, close_reason: String, close_dgram: String, close_resends: i64, close_due: bool, linger: i64, discard: i64, announced: bool, born: i64, rx_bytes: i64, tx_bytes: i64, validated: bool, path_resps: i64, path: qcc::Qpath, cids: qcc::Qcids, rd: Option<Pid<QMsg>>) -> QConn {
        QConn { client, fd, ip, port, dcid, scid, odcid, cfg, state, sp0, sp1, sp2, streams, sendq, new_streams, flow, cc, cnt, hs, reads, accepts, readys, endpoint, early, last_rx, err_code, err_reason, peer_code, local_code, close_req, close_code, close_reason, close_dgram, close_resends, close_due, linger, discard, announced, born, rx_bytes, tx_bytes, validated, path_resps, path, cids, rd }
    }

    /// Fresh packet number space with the given keys.
    // local
    fn new_space(tx: QKeys, rx: QKeys) -> QSpace {
        make_qspace(0, -1, None, 0, None, -1, sntip(), None, 0, cktip(), 0, "", tx, rx)
    }

    /// Build connection state; RFC 9001 Initial keys (AES-128-GCM) come from the client's original DCID.
    // local
    fn new_conn(client: bool, fd: i64, ip: String, port: i64, dcid: String, scid: String, odcid: String, cfg: QuicConfig, seed: String, now: i64, endpoint: Option<Pid<QMsg>>, cipher_pref: i64, no_mig: bool, rd: Option<Pid<QMsg>>) -> QConn {
        let secs = quic_initial_secrets(odcid);
        let ck = quic_derive_aes128_keys(head(secs));
        let sk = quic_derive_aes128_keys(tail(secs));
        let priv_ = seed_bytes(seed, "x25519");
        let ms = quicconfig_max_streams(cfg);
        let flow = make_qflow(
            0,
            0,
            quicconfig_max_data(cfg),
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            ms,
            ms,
            0,
            0,
            2,
            None,
            no_mig
        );
        let hs = make_qhs(
            priv_,
            tls::x25519_base(priv_),
            seed_bytes(seed, "random"),
            "",
            "",
            "",
            "",
            "",
            (if al_truthy(&(client)) { 0 } else { 10 }),
            qc::cipher_aes_128_gcm(),
            cipher_pref
        );
        make_qconn(
            client,
            fd,
            ip,
            port,
            dcid,
            scid,
            odcid,
            cfg,
            0,
            (if al_truthy(&(client)) { new_space(ck, sk) } else { new_space(sk, ck) }),
            new_space(no_keys(), no_keys()),
            new_space(no_keys(), no_keys()),
            HashMap::new(),
            None,
            None,
            flow,
            qcc::cubic_new_cong(),
            make_qcnt(0, 0, 0, 0, 0, 0),
            hs,
            None,
            None,
            None,
            endpoint,
            None,
            now,
            -1,
            "",
            -1,
            -1,
            None,
            0,
            "",
            "",
            0,
            None,
            0,
            0,
            None,
            now,
            0,
            0,
            client,
            0,
            qcc::empty_path(seed_bytes(seed, "path-secret")),
            qcc::cids_init(scid),
            rd
        )
    }

    /// Space i of the connection (0 Initial, 1 Handshake, 2 application).
    // local
    fn cspace(c: QConn, i: i64) -> QSpace {
        if (i == 0) {
            qconn_sp0(c)
        } else if (i == 1) {
            qconn_sp1(c)
        } else {
            qconn_sp2(c)
        }
    }

    /// Replace space i.
    // local
    fn cset(c: QConn, i: i64, sp: QSpace) -> QConn {
        if (i == 0) {
            qconn_with_sp0(c, sp)
        } else if (i == 1) {
            qconn_with_sp1(c, sp)
        } else {
            qconn_with_sp2(c, sp)
        }
    }

    /// Record the first fatal error; the connection step closes with this transport error code.
    // local
    fn fail(c: QConn, code: i64, reason: String) -> QConn {
        if (qconn_err_code(c) >= 0) {
            c
        } else {
            qconn_with_err_reason(qconn_with_err_code(c, code), reason)
        }
    }

    /// True once the connection stopped processing packets.
    // local
    fn conn_done(c: QConn) -> bool {
        ((qconn_err_code(c) >= 0) || (qconn_state(c) >= 2))
    }

    /// True when n more bytes may be sent: a server whose client address is not yet validated may send
    /// at most three times the bytes it received (RFC 9000 Section 8.1).
    // local
    fn amp_ok(c: QConn, n: i64) -> bool {
        al_or(
            qconn_validated(c),
            || (al_wrap((qconn_tx_bytes(c) + n)) <= al_wrap((3 * qconn_rx_bytes(c))))
        )
    }

    /// Account n transmitted bytes against the anti-amplification budget.
    // local
    fn add_tx(c: QConn, n: i64) -> QConn {
        qconn_with_tx_bytes(c, al_wrap((qconn_tx_bytes(c) + n)))
    }

    /// Server handshake deadline: an unestablished server connection is dropped after 5 s (or the idle
    /// timeout when shorter) so unauthenticated Initials cannot pin connection slots.
    // local
    fn hs_timeout_ns(c: QConn) -> i64 {
        al_wrap((imin(5000, quicconfig_idle_ms(qconn_cfg(c))) * 1000000))
    }

    /// Append a control frame to space i.
    // local
    fn queue_frame(c: QConn, i: i64, f: QFrame) -> QConn {
        let sp = cspace(c, i);
        cset(c, i, qspace_with_pending(sp, append(qspace_pending(sp), vec![f])))
    }

    /// Split handshake bytes into CRYPTO frames of at most 900 bytes.
    // local
    fn crypto_frames(data: String, off: i64, pos: i64, acc: Vec<QFrame>) -> Vec<QFrame> {
        if (pos >= data.len()) {
            reverse(acc)
        } else {
            let n = imin(900, al_wrap((data.len() - pos)));
            crypto_frames(data, off, al_wrap((pos + n)), cons(
                acr_quic::QFrame::FCrypto(
                    al_wrap((off + pos)),
                    (&data[pos..al_wrap((pos + n))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                ),
                acc
            ))
        }
    }

    /// Queue handshake bytes on the CRYPTO stream of space i.
    // local
    fn queue_crypto(c: QConn, i: i64, data: String) -> QConn {
        let sp = cspace(c, i);
        let fs = crypto_frames(data, qspace_crypto_tx(sp), 0, None);
        cset(c, i, qspace_with_crypto_tx(
            qspace_with_pending(sp, append(qspace_pending(sp), fs)),
            al_wrap((qspace_crypto_tx(sp) + data.len()))
        ))
    }

    /// Install traffic keys for space i.
    // local
    fn install_keys(c: QConn, i: i64, tx: QKeys, rx: QKeys) -> QConn {
        cset(c, i, qspace_with_rx(qspace_with_tx(cspace(c, i), tx), rx))
    }

    /// Discard space i (RFC 9001 Section 4.9): drop keys, queued frames and in-flight accounting.
    // local
    fn discard_space(c: QConn, i: i64) -> QConn {
        let sp = cspace(c, i);
        let sent = qspace_sent(sp);
        let cc = qconn_cc(c);
        let freed = sent_bytes(sn_all(sent, None), 0);
        qconn_with_cc(
            cset(c, i, qspace_with_ack_pending(
                qspace_with_pending(
                    qspace_with_sent(qspace_with_rx(qspace_with_tx(sp, no_keys()), no_keys()), sntip()),
                    None
                ),
                None
            )),
            qcong_with_bif(cc, imax(0, al_wrap((qcong_bif(cc) - freed))))
        )
    }

    /// Record pn in the received ranges (keeping the 32 most recent) and raise the replay floor past evicted ranges.
    pub fn quic_pn_window_add(rs: Vec<(i64, i64)>, floor: i64, pn: i64) -> (Vec<(i64, i64)>, i64) {
        pn_window_add(rs, floor, pn)
    }

    /// True when pn must be ignored: already received or below the replay floor (RFC 9000 Section 12.3).
    pub fn quic_pn_window_dup(rs: Vec<(i64, i64)>, floor: i64, pn: i64) -> bool {
        pn_window_dup(rs, floor, pn)
    }

    /// Our RFC 9000 Section 18 transport parameters (the server also echoes original_destination_connection_id).
    // local
    fn encode_tp(c: QConn) -> String {
        let cfg = qconn_cfg(c);
        encode_tp_raw(
            qconn_client(c),
            qconn_odcid(c),
            qconn_scid(c),
            quicconfig_idle_ms(cfg),
            quicconfig_max_data(cfg),
            quicconfig_max_stream_data(cfg),
            quicconfig_max_streams(cfg),
            qflow_local_no_mig(qconn_flow(c))
        )
    }

    /// Apply and authenticate the peer's transport parameters, failing the connection on any violation.
    // local
    fn apply_peer_tp(c: QConn, m: HashMap<i64, String>) -> QConn {
        let fl = peer_tp_flow(m, qconn_flow(c), qconn_client(c), qconn_dcid(c), qconn_odcid(c));
        if fl.is_none() {
            fail(c, 8, "transport parameter error")
        } else {
            qconn_with_flow(c, fl)
        }
    }

    /// Start the client handshake by queueing a standard RFC 8446 TLS 1.3 ClientHello in the Initial space.
    // local
    fn client_start(c: QConn) -> QConn {
        let hs = qconn_hs(c);
        let ch = qc::quic_build_ch(
            qhs_random(hs),
            qhs_priv(hs),
            quicconfig_alpn(qconn_cfg(c)),
            encode_tp(c),
            qhs_cipher_pref(hs)
        );
        queue_crypto(qconn_with_hs(c, qhs_with_transcript(hs, ch)), 0, ch)
    }

    /// Client: ServerHello -> cipher suite, X25519 or X25519MLKEM768 secret, handshake keys.
    // local
    fn cli_on_sh(c: QConn, body: String, raw: String) -> QConn {
        let hs = qconn_hs(c);
        let sh = qc::tls_parse_sh(body, qhs_cipher_pref(hs));
        if sh.is_none() {
            fail(c, 306, "bad ServerHello")
        } else {
            let cipher = head(sh);
            let shared = qc::quic_cli_kex(qhs_priv(hs), tail(sh));
            if (shared.len() == 0) {
                fail(c, 303, "degenerate key share")
            } else {
                let tr = concat(qhs_transcript(hs), raw);
                let sec = hs_secrets(shared, sha256(tr));
                let hs2 = qhs_with_cipher(
                    qhs_with_step(
                        qhs_with_s_hs(
                            qhs_with_c_hs(qhs_with_hs_secret(qhs_with_transcript(hs, tr), nth(0, sec)), nth(1, sec)),
                            nth(2, sec)
                        ),
                        1
                    ),
                    cipher
                );
                install_keys(qconn_with_hs(c, hs2), 1, quic_derive_keys_for(cipher, nth(1, sec)), quic_derive_keys_for(cipher, nth(2, sec)))
            }
        }
    }

    /// Client: EncryptedExtensions -> ALPN check and peer transport parameters.
    // local
    fn cli_on_ee(c: QConn, body: String, raw: String) -> QConn {
        let ee = qc::tls_parse_ee(body);
        if ee.is_none() {
            fail(c, 306, "bad EncryptedExtensions")
        } else {
            let alpn = head(ee);
            let tpm = decode_tp(tail(ee), 0, HashMap::new());
            let hs = qconn_hs(c);
            if (!(alpn == quicconfig_alpn(qconn_cfg(c)))) {
                fail(c, 376, "ALPN mismatch")
            } else if tpm.is_none() {
                fail(c, 8, "malformed transport parameters")
            } else {
                qconn_with_hs(
                    apply_peer_tp(c, tpm),
                    qhs_with_step(qhs_with_transcript(hs, concat(qhs_transcript(hs), raw)), 2)
                )
            }
        }
    }

    /// Client: Certificate (X.509 DER Ed25519) -> extract public key and verify pin.
    // local
    fn cli_on_cert(c: QConn, body: String, raw: String) -> QConn {
        let pin = quicconfig_pub(qconn_cfg(c));
        let pub_ = qc::tls_parse_cert(body);
        let hs = qconn_hs(c);
        if (pub_.is_none() || (!(pub_.len() == 32))) {
            fail(c, 298, "bad certificate")
        } else if ((pin.len() > 0) && (!(pin == pub_))) {
            fail(c, 298, "server key does not match pin")
        } else {
            qconn_with_hs(
                c,
                qhs_with_step(qhs_with_peer_key(qhs_with_transcript(hs, concat(qhs_transcript(hs), raw)), pub_), 3)
            )
        }
    }

    /// Client: CertificateVerify -> Ed25519 proof of possession over the transcript.
    // local
    fn cli_on_cv(c: QConn, body: String, raw: String) -> QConn {
        let hs = qconn_hs(c);
        let th = sha256(qhs_transcript(hs));
        let cv = qc::tls_parse_cv(body);
        if (cv.is_none() ||
            (!(head(cv) == 2055)) ||
            (!(tail(cv).len() == 64)) ||
            (!(al_truthy(&(tls::ed25519_verify(qhs_peer_key(hs), cv_content(th), tail(cv))))))) {
            fail(c, 307, "CertificateVerify failed")
        } else {
            qconn_with_hs(c, qhs_with_step(qhs_with_transcript(hs, concat(qhs_transcript(hs), raw)), 4))
        }
    }

    /// Client: server Finished -> 1-RTT keys, client Finished, Initial keys discarded after the flush.
    // local
    fn cli_on_fin(c: QConn, body: String, raw: String) -> QConn {
        let hs = qconn_hs(c);
        let expect = finished_mac(qhs_s_hs(hs), sha256(qhs_transcript(hs)));
        if (!(al_truthy(&(ct_eq(body, expect))))) {
            fail(c, 307, "server Finished mismatch")
        } else {
            let tr = concat(qhs_transcript(hs), raw);
            let th = sha256(tr);
            let aps = ap_secrets(qhs_hs_secret(hs), th);
            let cfin = hs_wrap(20, finished_mac(qhs_c_hs(hs), th));
            let cipher = qhs_cipher(hs);
            let c1 = queue_crypto(qconn_with_hs(c, qhs_with_step(qhs_with_transcript(hs, tr), 5)), 1, cfin);
            let c2 = install_keys(c1, 2, quic_derive_keys_for(cipher, head(aps)), quic_derive_keys_for(cipher, tail(aps)));
            qconn_with_discard(qconn_with_state(c2, 1), (qconn_discard(c2) | 1))
        }
    }

    /// Server: ClientHello -> ServerHello, full server flight, handshake and 1-RTT keys.
    // local
    fn srv_on_ch(c: QConn, body: String, raw: String) -> QConn {
        let cfg = qconn_cfg(c);
        let hs = qconn_hs(c);
        let ch = qc::tls_parse_ch(body, quicconfig_alpn(cfg), qhs_cipher_pref(hs));
        if (!(qc::tlschparsed_err(ch) == 0)) {
            fail(c, qc::tlschparsed_err(ch), "bad ClientHello")
        } else {
            let tpm = decode_tp(qc::tlschparsed_tp(ch), 0, HashMap::new());
            let kx = qc::quic_srv_kex(qhs_priv(hs), qc::tlschparsed_peer_pub(ch));
            if tpm.is_none() {
                fail(c, 8, "malformed transport parameters")
            } else if (tail(kx).len() == 0) {
                fail(c, 303, "degenerate key share")
            } else {
                srv_flight(apply_peer_tp(c, tpm), hs, kx, ch, raw)
            }
        }
    }

    /// Server flight after a valid ClientHello: ServerHello, EncryptedExtensions, Certificate,
    /// CertificateVerify and Finished with negotiated handshake and 1-RTT keys.
    // local
    fn srv_flight(c0: QConn, hs: Qhs, kx: (String, String), ch: qc::Tlschparsed, raw: String) -> QConn {
        if al_truthy(&(conn_done(c0))) {
            c0
        } else {
            let cfg = qconn_cfg(c0);
            let cipher = qc::tlschparsed_cipher(ch);
            let sh = qc::tls_build_sh(qhs_random(hs), qc::tlschparsed_session_id(ch), cipher, kx.0);
            let tr1 = concat(raw, sh);
            let sec = hs_secrets(kx.1, sha256(tr1));
            let ee = qc::tls_build_ee(qc::tlschparsed_alpn(ch), encode_tp(c0));
            let cert = qc::tls_build_cert(qc::quic_ed25519_cert(quicconfig_seed(cfg), quicconfig_pub(cfg)));
            let tr2 = concat(tr1, ee, cert);
            let cv = qc::tls_build_cv(tls::ed25519_sign(quicconfig_seed(cfg), cv_content(sha256(tr2))));
            let tr3 = concat(tr2, cv);
            let sfin = hs_wrap(20, finished_mac(nth(2, sec), sha256(tr3)));
            let tr4 = concat(tr3, sfin);
            let aps = ap_secrets(nth(0, sec), sha256(tr4));
            let hs2 = qhs_with_cipher(
                qhs_with_step(
                    qhs_with_s_hs(
                        qhs_with_c_hs(qhs_with_hs_secret(qhs_with_transcript(hs, tr4), nth(0, sec)), nth(1, sec)),
                        nth(2, sec)
                    ),
                    11
                ),
                cipher
            );
            let c1 = queue_crypto(qconn_with_hs(c0, hs2), 0, sh);
            let c2 = install_keys(c1, 1, quic_derive_keys_for(cipher, nth(2, sec)), quic_derive_keys_for(cipher, nth(1, sec)));
            let c3 = queue_crypto(c2, 1, concat(ee, cert, cv, sfin));
            install_keys(c3, 2, quic_derive_keys_for(cipher, tail(aps)), quic_derive_keys_for(cipher, head(aps)))
        }
    }

    /// Queue NEW_CONNECTION_ID frames for newly minted local spare CIDs.
    // local
    fn queue_new_cids(c: QConn, xs: Vec<(i64, (String, String))>) -> QConn {
        if xs.is_none() {
            c
        } else {
            let e = head(xs);
            queue_new_cids(queue_frame(c, 2, acr_quic::QFrame::FNewConnId(head(e), 0, head(tail(e)), tail(tail(e)))), tail(xs))
        }
    }

    /// Server: client Finished -> established; HANDSHAKE_DONE + spare NEW_CONNECTION_IDs queued.
    // local
    fn srv_on_fin(c: QConn, body: String, raw: String) -> QConn {
        let hs = qconn_hs(c);
        let expect = finished_mac(qhs_c_hs(hs), sha256(qhs_transcript(hs)));
        if (!(al_truthy(&(ct_eq(body, expect))))) {
            fail(c, 307, "client Finished mismatch")
        } else {
            let c1 = queue_frame(qconn_with_hs(c, qhs_with_step(hs, 12)), 2, acr_quic::QFrame::FHandshakeDone);
            let n = imin(2, imax(0, al_wrap((qflow_peer_acl(qconn_flow(c1)) - 1))));
            let r = qcc::cids_issue_local(qconn_cids(c1), qcc::qpath_secret(qconn_path(c1)), n);
            let c2 = queue_new_cids(qconn_with_cids(c1, head(r)), tail(r));
            qconn_with_discard(qconn_with_state(c2, 1), (qconn_discard(c2) | 2))
        }
    }

    /// Dispatch one complete handshake message by role, space and expected step.
    // local
    fn hs_msg(c: QConn, i: i64, mt: i64, body: String, raw: String) -> QConn {
        let step = qhs_step(qconn_hs(c));
        let cl = qconn_client(c);
        if (al_truthy(&(cl)) && (i == 0) && (mt == 2) && (step == 0)) {
            cli_on_sh(c, body, raw)
        } else if (al_truthy(&(cl)) && (i == 1) && (mt == 8) && (step == 1)) {
            cli_on_ee(c, body, raw)
        } else if (al_truthy(&(cl)) && (i == 1) && (mt == 11) && (step == 2)) {
            cli_on_cert(c, body, raw)
        } else if (al_truthy(&(cl)) && (i == 1) && (mt == 15) && (step == 3)) {
            cli_on_cv(c, body, raw)
        } else if (al_truthy(&(cl)) && (i == 1) && (mt == 20) && (step == 4)) {
            cli_on_fin(c, body, raw)
        } else if ((!al_truthy(&(cl))) && (i == 0) && (mt == 1) && (step == 10)) {
            srv_on_ch(c, body, raw)
        } else if ((!al_truthy(&(cl))) && (i == 1) && (mt == 20) && (step == 11)) {
            srv_on_fin(c, body, raw)
        } else {
            fail(c, 266, "unexpected handshake message")
        }
    }

    /// Parse and dispatch every complete handshake message buffered in space i.
    // local
    fn hs_drive(c: QConn, i: i64) -> QConn {
        let sp = cspace(c, i);
        let buf = qspace_crypto_buf(sp);
        if ((buf.len() < 4) || al_truthy(&(conn_done(c)))) {
            c
        } else {
            let mlen = rd24(buf, 1);
            if (mlen > 16384) {
                fail(c, 306, "handshake message too large")
            } else if (al_wrap((4 + mlen)) > buf.len()) {
                c
            } else {
                let raw = (&buf[0..al_wrap((4 + mlen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let c1 = cset(c, i, qspace_with_crypto_buf(
                    sp,
                    (&buf[al_wrap((4 + mlen))..buf.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                ));
                hs_drive(hs_msg(c1, i, al_at(raw, 0), (&raw[4..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), raw), i)
            }
        }
    }

    /// Reassemble CRYPTO data in space i and run the handshake on any newly contiguous bytes.
    // local
    fn on_crypto(c: QConn, i: i64, off: i64, d: String) -> QConn {
        let sp = cspace(c, i);
        let rxo = qspace_crypto_rx_off(sp);
        if (off < 0) {
            fail(c, 7, "negative CRYPTO offset")
        } else if (off > al_wrap((al_wrap((rxo + 65536)) - d.len()))) {
            fail(c, 13, "CRYPTO buffer exceeded")
        } else if (off <= al_wrap((rxo - d.len()))) {
            c
        } else {
            let ins = reasm_insert(qspace_crypto_rx(sp), rxo, off, d, crypto_chunk_cap());
            if (!al_truthy(&(rxins_ok(ins)))) {
                fail(c, 13, "too many CRYPTO fragments")
            } else {
                let sp2 = qspace_with_crypto_buf(
                    qspace_with_crypto_rx_off(qspace_with_crypto_rx(sp, rxins_chunks(ins)), rxins_off(ins)),
                    bytes_concat(cons(qspace_crypto_buf(sp), rxins_data(ins)))
                );
                hs_drive(cset(c, i, sp2), i)
            }
        }
    }

    /// Keep only frames worth retransmitting (ACK, PADDING, CLOSE and PATH_RESPONSE are regenerated).
    // local
    fn retx_frames(fs: Vec<QFrame>, acc: Vec<QFrame>) -> Vec<QFrame> {
        if fs.is_none() {
            reverse(acc)
        } else {
            let f = head(fs);
            match f {
                acr_quic::QFrame::FAck(_, _) => {
                    retx_frames(tail(fs), acc)
                }
                acr_quic::QFrame::FPadding(_) => {
                    retx_frames(tail(fs), acc)
                }
                acr_quic::QFrame::FConnClose(_, _, _, _) => {
                    retx_frames(tail(fs), acc)
                }
                acr_quic::QFrame::FPathResponse(_) => {
                    retx_frames(tail(fs), acc)
                }
                _ => {
                    retx_frames(tail(fs), cons(f, acc))
                }
            }
        }
    }

    /// Drop retransmissions of STREAM data for streams that were reset or garbage collected after FIN.
    // local
    fn live_frames(c: QConn, fs: Vec<QFrame>, acc: Vec<QFrame>) -> Vec<QFrame> {
        if fs.is_none() {
            reverse(acc)
        } else {
            let f = head(fs);
            match f {
                acr_quic::QFrame::FStream(sid, _, _, _) => {
                    if (qconn_streams(c).contains_key(sid) &&
                        al_truthy(&(qstream_tx_reset(qconn_streams(c).get(sid))))) {
                        live_frames(c, tail(fs), acc)
                    } else {
                        live_frames(c, tail(fs), cons(f, acc))
                    }
                }
                _ => {
                    live_frames(c, tail(fs), cons(f, acc))
                }
            }
        }
    }

    /// Requeue the retransmittable frames of a lost packet ahead of other queued frames in space i.
    // local
    fn requeue(c: QConn, i: i64, p: Qsent<QFrame>) -> QConn {
        let fs = live_frames(c, retx_frames(qsent_frames(p), None), None);
        let sp = cspace(c, i);
        let cnt = qconn_cnt(c);
        qconn_with_cnt(
            cset(c, i, qspace_with_pending(sp, append(fs, qspace_pending(sp)))),
            qcnt_with_retx(cnt, al_wrap((qcnt_retx(cnt) + fs.len())))
        )
    }

    /// Process each newly acknowledged packet of space i, in descending packet number order.
    // local
    fn ack_each(c: QConn, i: i64, ps: Vec<Qsent<QFrame>>, now: i64) -> QConn {
        if ps.is_none() {
            c
        } else {
            let sp = cspace(c, i);
            let p = head(ps);
            let c1 = cset(c, i, qspace_with_sent(sp, sn_del(qspace_sent(sp), qsent_pn(p))));
            ack_each(qconn_with_cc(c1, qcc::cubic_on_ack(qconn_cc(c1), p, now)), i, tail(ps), now)
        }
    }

    /// Declare packets lost: release in-flight bytes, requeue their frames and react once to congestion.
    // local
    fn declare_lost(c: QConn, i: i64, ps: Vec<Qsent<QFrame>>, latest: i64, now: i64) -> QConn {
        if ps.is_none() {
            qconn_with_cc(c, qcc::cubic_on_loss(qconn_cc(c), latest, now))
        } else {
            let sp = cspace(c, i);
            let p = head(ps);
            let c1 = cset(c, i, qspace_with_sent(sp, sn_del(qspace_sent(sp), qsent_pn(p))));
            let cc = qconn_cc(c1);
            let cnt = qconn_cnt(c1);
            let c2 = qconn_with_cnt(
                qconn_with_cc(c1, qcong_with_bif(cc, imax(0, al_wrap((qcong_bif(cc) - qsent_size(p)))))),
                qcnt_with_lost(cnt, al_wrap((qcnt_lost(cnt) + 1)))
            );
            declare_lost(requeue(c2, i, p), i, tail(ps), imax(latest, qsent_time(p)), now)
        }
    }

    /// In-flight packets of space i numbered below its largest acknowledged packet, descending: the only
    /// candidates for loss and time-threshold deadlines.
    // local
    fn below_largest_acked(sp: QSpace) -> Vec<Val> {
        let result = sn_range_desc(qspace_sent(sp), -1, al_wrap((qspace_largest_acked(sp) - 1)), None);
        debug_assert!(al_truthy(&(qsent(qframe))));
        result
    }

    /// Run packet- and time-threshold loss detection on space i.
    // local
    fn detect_loss(c: QConn, i: i64, now: i64) -> QConn {
        let sp = cspace(c, i);
        let la = qspace_largest_acked(sp);
        if (la < 0) {
            c
        } else {
            let lost = lost_packets(below_largest_acked(sp), la, al_wrap((now - loss_delay(qconn_cc(c)))), None);
            if lost.is_none() {
                c
            } else {
                declare_lost(c, i, lost, 0, now)
            }
        }
    }

    /// Handle an ACK frame for space i: release acked packets, sample RTT, then detect losses.
    // local
    fn on_ack(c: QConn, i: i64, rs: Vec<(i64, i64)>, now: i64) -> QConn {
        if rs.is_none() {
            fail(c, 7, "empty ACK ranges")
        } else {
            on_ack_ne(c, i, rs, now)
        }
    }

    /// on-ack body for a non-empty range list.
    // local
    fn on_ack_ne(c: QConn, i: i64, rs: Vec<(i64, i64)>, now: i64) -> QConn {
        let sp = cspace(c, i);
        let largest = head(head(rs));
        if (largest >= qspace_next_pn(sp)) {
            fail(c, 10, "ACK of unsent packet")
        } else {
            let sent = qspace_sent(sp);
            let acked = acked_packets(sent, rs);
            if acked.is_none() {
                c
            } else {
                let c1 = ack_each(c, i, acked, now);
                let lp = sn_get(sent, largest);
                let c2 = if lp.is_none() {
                    c1
                } else {
                    qconn_with_cc(c1, qcc::cubic_rtt_update(qconn_cc(c1), al_wrap((now - qsent_time(lp)))))
                };
                let sp2 = cspace(c2, i);
                let c3 = cset(c2, i, qspace_with_largest_acked(sp2, imax(largest, qspace_largest_acked(sp2))));
                let c4 = qconn_with_cc(c3, qcong_with_pto_count(qconn_cc(c3), 0));
                detect_loss(c4, i, now)
            }
        }
    }

    /// Earliest time-threshold loss deadline for space i, or -1.
    // local
    fn loss_deadline(c: QConn, i: i64) -> i64 {
        loss_deadline_loop(below_largest_acked(cspace(c, i)), loss_delay(qconn_cc(c)), -1)
    }

    /// PTO deadline for space i (backoff 2^pto-count), or -1 when nothing is in flight.
    // local
    fn pto_deadline(c: QConn, i: i64) -> i64 {
        let sp = cspace(c, i);
        let ls = sn_tmax(qspace_sent(sp));
        if ((ls < 0) || (!al_truthy(&(keys_ok(qspace_tx(sp)))))) {
            -1
        } else {
            al_wrap((ls + al_wrap((pto_period(qconn_cc(c), i) * al_wrap((1 << (imin(10, qcong_pto_count(qconn_cc(c))) & 63)))))))
        }
    }

    /// Earliest PTO deadline across spaces.
    // local
    fn pto_any(c: QConn) -> i64 {
        dl_min(pto_deadline(c, 0), dl_min(pto_deadline(c, 1), pto_deadline(c, 2)))
    }

    /// Requeue the oldest in-flight packet of space i as a probe (counted as lost, without a cwnd cut).
    // local
    fn probe_space(c: QConn, i: i64) -> QConn {
        let sp = cspace(c, i);
        let p = sn_min(qspace_sent(sp));
        if (p.is_none() || (!al_truthy(&(keys_ok(qspace_tx(sp)))))) {
            c
        } else {
            let c1 = cset(c, i, qspace_with_sent(sp, sn_drop_min(qspace_sent(sp))));
            let cc = qconn_cc(c1);
            requeue(qconn_with_cc(c1, qcong_with_bif(cc, imax(0, al_wrap((qcong_bif(cc) - qsent_size(p)))))), i, p)
        }
    }

    /// PTO expiry: back off and send up to two probe packets that bypass the congestion window.
    // local
    fn on_pto(c: QConn) -> QConn {
        let c1 = probe_space(probe_space(probe_space(c, 0), 1), 2);
        let cc = qconn_cc(c1);
        qconn_with_cc(
            c1,
            qcong_with_probes(qcong_with_pto_count(cc, al_wrap((qcong_pto_count(cc) + 1))), 2)
        )
    }

    /// True when sid was initiated by this endpoint.
    // local
    fn local_sid(c: QConn, sid: i64) -> bool {
        ((sid & 1) == (if al_truthy(&(qconn_client(c))) { 0 } else { 1 }))
    }

    /// Replace stream sid.
    // local
    fn put_stream(c: QConn, st: Qstream) -> QConn {
        qconn_with_streams(c, map_put(qconn_streams(c), qstream_id(st), st))
    }

    /// Append sid to the round-robin send queue unless already present.
    // local
    fn enqueue_send(c: QConn, sid: i64) -> QConn {
        if al_truthy(&(member(sid, qconn_sendq(c)))) {
            c
        } else {
            qconn_with_sendq(c, append(qconn_sendq(c), vec![sid]))
        }
    }

    /// Re-enqueue every stream with pending data (after a MAX_DATA credit increase).
    // local
    fn enqueue_all(c: QConn, ks: Vec<i64>) -> QConn {
        if ks.is_none() {
            c
        } else {
            enqueue_all(if al_truthy(&(stream_sendable(qconn_streams(c).get(head(ks))))) {
                enqueue_send(c, head(ks))
            } else {
                c
            }, tail(ks))
        }
    }

    /// Implicitly open peer streams of one type with indices from..to (RFC 9000 Section 3.2).
    // local
    fn open_peer_streams(c: QConn, uni: bool, from: i64, to: i64) -> QConn {
        if (from > to) {
            let fl = qconn_flow(c);
            qconn_with_flow(
                c,
                if al_truthy(&(uni)) {
                    qflow_with_peer_uni_count(fl, al_wrap((to + 1)))
                } else {
                    qflow_with_peer_bidi_count(fl, al_wrap((to + 1)))
                }
            )
        } else {
            let fl = qconn_flow(c);
            let sid = al_wrap((al_wrap((from * 4)) + al_wrap(((if al_truthy(&(qconn_client(c))) { 1 } else { 0 }) + (if al_truthy(&(uni)) { 2 } else { 0 })))));
            let st = new_stream(
                sid,
                (if al_truthy(&(uni)) { 0 } else { qflow_peer_sd_bl(fl) }),
                quicconfig_max_stream_data(qconn_cfg(c))
            );
            open_peer_streams(qconn_with_new_streams(put_stream(c, st), append(qconn_new_streams(c), vec![sid])), uni, al_wrap((from + 1)), to)
        }
    }

    /// Garbage collect a stream once both directions are finished; peer streams return MAX_STREAMS credit.
    // local
    fn maybe_gc(c: QConn, sid: i64) -> QConn {
        if (!qconn_streams(c).contains_key(sid)) {
            c
        } else {
            let st = qconn_streams(c).get(sid);
            let local = local_sid(c, sid);
            let uni = uni_sid(sid);
            let rx_done = al_or(
                (if al_truthy(&(uni)) { local } else { None }),
                || al_or(qstream_fin_delivered(st), || (qstream_rx_reset(st) >= 0))
            );
            let tx_done = al_or(
                (if al_truthy(&(uni)) { (!al_truthy(&(local))) } else { None }),
                || al_or(
                    qstream_tx_reset(st),
                    || (if al_truthy(&(qstream_tx_fin_sent(st))) { (qstream_tx_buf(st).len() == 0) } else { None })
                )
            );
            if (!(al_truthy(&(rx_done)) && al_truthy(&(tx_done)))) {
                c
            } else {
                let c1 = qconn_with_new_streams(
                    qconn_with_streams(c, map_del(qconn_streams(c), sid)),
                    drop_sid(qconn_new_streams(c), sid, None)
                );
                if al_truthy(&(local)) {
                    c1
                } else {
                    credit_streams(c1, uni)
                }
            }
        }
    }

    /// Count a closed peer stream and raise MAX_STREAMS when half the window has been used.
    // local
    fn credit_streams(c: QConn, uni: bool) -> QConn {
        let r = flow_credit_streams(qconn_flow(c), quicconfig_max_streams(qconn_cfg(c)), uni);
        let c1 = qconn_with_flow(c, head(r));
        if (tail(r) > 0) {
            queue_frame(c1, 2, acr_quic::QFrame::FMaxStreams((!al_truthy(&(uni))), tail(r)))
        } else {
            c1
        }
    }

    /// Accept STREAM data for an existing stream with flow control and final size checks.
    // local
    fn stream_rx(c: QConn, sid: i64, off: i64, d: String, fin: bool) -> QConn {
        let r = stream_rx_step(qconn_streams(c).get(sid), qconn_flow(c), off, d, fin);
        if (streamrxres_err(r) >= 0) {
            fail(c, streamrxres_err(r), streamrxres_msg(r))
        } else {
            qconn_with_flow(put_stream(c, streamrxres_st(r)), streamrxres_fl(r))
        }
    }

    /// Validate a receive-side stream frame (STREAM, RESET_STREAM, STREAM_DATA_BLOCKED), implicitly opening peer streams.
    // local
    fn recv_part_frame(c: QConn, sid: i64, what: String) -> QConn {
        let local = local_sid(c, sid);
        let uni = uni_sid(sid);
        let fl = qconn_flow(c);
        let idx = (sid >> 2);
        if (al_truthy(&(local)) && al_truthy(&(uni))) {
            fail(c, 5, concat(what, " on send-only stream"))
        } else if qconn_streams(c).contains_key(sid) {
            c
        } else if al_truthy(&(local)) {
            if (idx < qflow_next_bidi(fl)) {
                c
            } else {
                fail(c, 5, concat(what, " on unopened stream"))
            }
        } else {
            let cnt = (if al_truthy(&(uni)) { qflow_peer_uni_count(fl) } else { qflow_peer_bidi_count(fl) });
            let lim = (if al_truthy(&(uni)) { qflow_our_max_uni(fl) } else { qflow_our_max_bidi(fl) });
            if (idx < cnt) {
                c
            } else if (idx >= lim) {
                fail(c, 4, "stream limit exceeded")
            } else {
                open_peer_streams(c, uni, cnt, idx)
            }
        }
    }

    /// Route a STREAM frame, opening peer streams implicitly and enforcing direction and limits.
    // local
    fn on_stream(c: QConn, sid: i64, off: i64, d: String, fin: bool) -> QConn {
        let c1 = recv_part_frame(c, sid, "STREAM");
        if (al_truthy(&(conn_done(c1))) || (!qconn_streams(c1).contains_key(sid))) {
            c1
        } else {
            stream_rx(c1, sid, off, d, fin)
        }
    }

    /// RESET_STREAM from the peer: validate final size and flow limits (RFC 9000 Sections 4.5, 19.4),
    /// drop buffered data, return credit and collect the stream once both directions are done.
    // local
    fn on_reset(c: QConn, sid: i64, code: i64, final_: i64) -> QConn {
        let c1 = recv_part_frame(c, sid, "RESET_STREAM");
        if (al_truthy(&(conn_done(c1))) || (!qconn_streams(c1).contains_key(sid))) {
            c1
        } else {
            let r = stream_reset_step(qconn_streams(c1).get(sid), qconn_flow(c1), code, final_);
            if (streamresetres_err(r) >= 0) {
                fail(c1, streamresetres_err(r), streamresetres_msg(r))
            } else if (streamresetres_credit(r) < 0) {
                c1
            } else {
                let st2 = streamresetres_st(r);
                let c2 = qconn_with_flow(put_stream(c1, st2), streamresetres_fl(r));
                maybe_gc(consume_credit(c2, st2, streamresetres_credit(r)), sid)
            }
        }
    }

    /// Abandon sending on a stream with RESET_STREAM carrying the bytes already sent as final size.
    // local
    fn reset_local(c: QConn, sid: i64, code: i64) -> QConn {
        if (!qconn_streams(c).contains_key(sid)) {
            c
        } else {
            let st = qconn_streams(c).get(sid);
            if (al_truthy(&(qstream_tx_reset(st))) ||
                (al_truthy(&(uni_sid(sid))) && (!(al_truthy(&(local_sid(c, sid))))))) {
                c
            } else {
                maybe_gc(queue_frame(put_stream(c, qstream_with_tx_buf(qstream_with_tx_reset(st, true), "")), 2, acr_quic::QFrame::FResetStream(sid, code, qstream_tx_off(st))), sid)
            }
        }
    }

    /// Apply a MAX_STREAM_DATA credit and wake the stream's sender.
    // local
    fn on_max_stream_data(c: QConn, sid: i64, n: i64) -> QConn {
        if (!qconn_streams(c).contains_key(sid)) {
            c
        } else {
            let st = qconn_streams(c).get(sid);
            if (n <= qstream_tx_max(st)) {
                c
            } else {
                let c1 = put_stream(c, qstream_with_tx_max(st, n));
                if al_truthy(&(stream_sendable(st))) {
                    enqueue_send(c1, sid)
                } else {
                    c1
                }
            }
        }
    }

    /// Validate a STOP_SENDING or MAX_STREAM_DATA frame, both about our sending part of sid: a receive-only
    /// (peer unidirectional) stream or an unopened local stream is STREAM_STATE_ERROR (RFC 9000 Sections
    /// 19.5 and 19.10), and an unopened peer bidirectional stream is opened implicitly (Section 3.2).
    // local
    fn send_part_frame(c: QConn, sid: i64, what: String) -> QConn {
        let local = local_sid(c, sid);
        let uni = uni_sid(sid);
        let fl = qconn_flow(c);
        let idx = (sid >> 2);
        if (al_truthy(&(uni)) && (!al_truthy(&(local)))) {
            fail(c, 5, concat(what, " on receive-only stream"))
        } else if qconn_streams(c).contains_key(sid) {
            c
        } else if al_truthy(&(local)) {
            if (idx < (if al_truthy(&(uni)) { qflow_next_uni(fl) } else { qflow_next_bidi(fl) })) {
                c
            } else {
                fail(c, 5, concat(what, " on unopened stream"))
            }
        } else if (idx < qflow_peer_bidi_count(fl)) {
            c
        } else if (idx >= qflow_our_max_bidi(fl)) {
            fail(c, 4, "stream limit exceeded")
        } else {
            open_peer_streams(c, None, qflow_peer_bidi_count(fl), idx)
        }
    }

    /// Answer a PATH_CHALLENGE by prepending its PATH_RESPONSE (O(1), sent first) while fewer than
    /// max-path-resps responses are queued.
    // local
    fn on_path_challenge(c: QConn, d: String) -> QConn {
        if (qconn_path_resps(c) >= max_path_resps()) {
            c
        } else {
            let sp = cspace(c, 2);
            qconn_with_path_resps(
                cset(c, 2, qspace_with_pending(sp, cons(acr_quic::QFrame::FPathResponse(d), qspace_pending(sp)))),
                al_wrap((qconn_path_resps(c) + 1))
            )
        }
    }

    /// Number of PATH_RESPONSE frames among fs.
    // local
    fn count_path_resps(fs: Vec<QFrame>, acc: i64) -> i64 {
        if fs.is_none() {
            acc
        } else {
            count_path_resps(tail(fs), {
                match head(fs) {
                    acr_quic::QFrame::FPathResponse(_) => {
                        al_wrap((acc + 1))
                    }
                    _ => {
                        acc
                    }
                }
            })
        }
    }

    /// Validate DATA_BLOCKED, STREAM_DATA_BLOCKED and STREAMS_BLOCKED (RFC 9000 Sections 19.12..19.14).
    // local
    fn on_blocked(c: QConn, kind: i64, sid: i64) -> QConn {
        if (kind == 21) {
            recv_part_frame(c, sid, "STREAM_DATA_BLOCKED")
        } else {
            c
        }
    }

    /// Queue RETIRE_CONNECTION_ID frames for sequence numbers retired by retire_prior_to.
    // local
    fn queue_retires(c: QConn, seqs: Vec<i64>) -> QConn {
        if seqs.is_none() {
            c
        } else {
            queue_retires(queue_frame(c, 2, acr_quic::QFrame::FRetireConnId(head(seqs))), tail(seqs))
        }
    }

    /// Validate and apply a peer NEW_CONNECTION_ID frame (RFC 9000 Section 19.15).
    // local
    fn on_new_conn_id(c: QConn, seq: i64, ret: i64, cid: String, tok: String) -> QConn {
        if ((seq < 1) ||
            (ret < 0) ||
            (ret > seq) ||
            (cid.len() < 1) ||
            (cid.len() > 20) ||
            (!(tok.len() == 16))) {
            fail(c, 7, "invalid NEW_CONNECTION_ID")
        } else {
            let r = qcc::cids_on_peer_new(qconn_cids(c), qconn_dcid(c), seq, ret, cid, tok);
            let c1 = qconn_with_dcid(qconn_with_cids(c, head(r)), head(tail(r)));
            queue_retires(c1, tail(tail(r)))
        }
    }

    /// Process an application-space-only frame.
    // local
    fn on_app_frame(c: QConn, f: QFrame) -> QConn {
        match f {
            acr_quic::QFrame::FStream(sid, off, d, fin) => {
                on_stream(c, sid, off, d, fin)
            }
            acr_quic::QFrame::FResetStream(sid, code, final_) => {
                on_reset(c, sid, code, final_)
            }
            acr_quic::QFrame::FStopSending(sid, code) => {
                let c1 = send_part_frame(c, sid, "STOP_SENDING");
                if al_truthy(&(conn_done(c1))) {
                    c1
                } else {
                    reset_local(c1, sid, code)
                }
            }
            acr_quic::QFrame::FMaxData(n) => {
                let fl = qconn_flow(c);
                if (n <= qflow_peer_max_data(fl)) {
                    c
                } else {
                    enqueue_all(qconn_with_flow(c, qflow_with_peer_max_data(fl, n)), map_keys(qconn_streams(c)))
                }
            }
            acr_quic::QFrame::FMaxStreamData(sid, n) => {
                let c1 = send_part_frame(c, sid, "MAX_STREAM_DATA");
                if al_truthy(&(conn_done(c1))) {
                    c1
                } else {
                    on_max_stream_data(c1, sid, n)
                }
            }
            acr_quic::QFrame::FMaxStreams(bidi, n) => {
                let fl = qconn_flow(c);
                let lim = imin(n, max_stream_count());
                qconn_with_flow(
                    c,
                    if al_truthy(&(bidi)) {
                        qflow_with_peer_max_bidi(fl, imax(lim, qflow_peer_max_bidi(fl)))
                    } else {
                        qflow_with_peer_max_uni(fl, imax(lim, qflow_peer_max_uni(fl)))
                    }
                )
            }
            acr_quic::QFrame::FBlocked(kind, sid, _) => {
                on_blocked(c, kind, sid)
            }
            acr_quic::QFrame::FNewConnId(seq, ret, cid, tok) => {
                on_new_conn_id(c, seq, ret, cid, tok)
            }
            acr_quic::QFrame::FRetireConnId(seq) => {
                let r = qcc::cids_retire_local(qconn_cids(c), seq);
                if (!(tail(r) == 0)) {
                    fail(c, 10, "invalid RETIRE_CONNECTION_ID")
                } else {
                    qconn_with_cids(c, head(r))
                }
            }
            acr_quic::QFrame::FPathChallenge(d) => {
                on_path_challenge(c, d)
            }
            acr_quic::QFrame::FPathResponse(d) => {
                if ((qcc::qpath_challenge(qconn_path(c)).len() > 0) && (d == qcc::qpath_challenge(qconn_path(c)))) {
                    qconn_with_path(c, qcc::path_clear(qconn_path(c)))
                } else {
                    c
                }
            }
            acr_quic::QFrame::FNewToken(_) => {
                if al_truthy(&(qconn_client(c))) {
                    c
                } else {
                    fail(c, 10, "NEW_TOKEN from client")
                }
            }
            acr_quic::QFrame::FHandshakeDone => {
                if al_truthy(&(qconn_client(c))) {
                    qconn_with_discard(c, (qconn_discard(c) | 2))
                } else {
                    fail(c, 10, "HANDSHAKE_DONE from client")
                }
            }
            _ => {
                c
            }
        }
    }

    /// Process one frame from space i.
    // local
    fn on_frame(c: QConn, i: i64, f: QFrame, now: i64) -> QConn {
        match f {
            acr_quic::QFrame::FPadding(_) => {
                c
            }
            acr_quic::QFrame::FPing => {
                c
            }
            acr_quic::QFrame::FAck(_, rs) => {
                on_ack(c, i, rs, now)
            }
            acr_quic::QFrame::FCrypto(off, d) => {
                on_crypto(c, i, off, d)
            }
            acr_quic::QFrame::FConnClose(app, code, _, _) => {
                if (al_truthy(&(app)) && (i < 2)) {
                    fail(c, 10, "application CONNECTION_CLOSE in handshake space")
                } else {
                    qconn_with_peer_code(qconn_with_state(c, 3), code)
                }
            }
            _ => {
                if (i < 2) {
                    fail(c, 10, "frame not permitted in handshake space")
                } else {
                    on_app_frame(c, f)
                }
            }
        }
    }

    /// Process frames in order until an error or close.
    // local
    fn frames_loop(c: QConn, i: i64, fs: Vec<QFrame>, now: i64) -> QConn {
        if (fs.is_none() || al_truthy(&(conn_done(c)))) {
            c
        } else {
            frames_loop(on_frame(c, i, head(fs), now), i, tail(fs), now)
        }
    }

    /// Record an authenticated packet and process its frames; a server treats an authenticated Handshake
    /// packet as client address validation (RFC 9000 Section 8.1). Set reserved bits are PROTOCOL_VIOLATION
    /// and a duplicate is only re-acknowledged when it is ack-eliciting and not below the replay floor.
    // local
    fn accept_packet(c: QConn, i: i64, h: QHdr, up: QPacket, now: i64) -> QConn {
        let sp = cspace(c, i);
        let pn = qpacket_pn(up);
        let fs = quic_decode_frames(qpacket_payload(up));
        if al_truthy(&(reserved_set(qhdr_long(h), qpacket_first(up)))) {
            fail(c, 10, "reserved header bits set")
        } else if al_truthy(&(quic_pn_window_dup(qspace_rx_ranges(sp), qspace_rx_floor(sp), pn))) {
            if ((pn >= qspace_rx_floor(sp)) && (!fs.is_none()) && al_truthy(&(frames_eliciting(fs)))) {
                cset(c, i, qspace_with_ack_pending(sp, true))
            } else {
                c
            }
        } else if fs.is_none() {
            fail(c, 7, "frame encoding error")
        } else {
            let win = quic_pn_window_add(qspace_rx_ranges(sp), qspace_rx_floor(sp), pn);
            let sp2 = qspace_with_ack_pending(
                qspace_with_largest_rx(
                    qspace_with_rx_floor(qspace_with_rx_ranges(sp, head(win)), tail(win)),
                    imax(pn, qspace_largest_rx(sp))
                ),
                al_or(qspace_ack_pending(sp), || frames_eliciting(fs))
            );
            let c1 = cset(c, i, sp2);
            let c2 = if (al_truthy(&(qconn_client(c1))) && (i < 2) && (qconn_dcid(c1) == qconn_odcid(c1))) {
                qconn_with_dcid(c1, qhdr_scid(h))
            } else {
                c1
            };
            let cnt = qconn_cnt(c2);
            let c3 = qconn_with_last_rx(qconn_with_cnt(c2, qcnt_with_recv(cnt, al_wrap((qcnt_recv(cnt) + 1)))), now);
            let c3v = (if (i == 1) { qconn_with_validated(c3, true) } else { c3 });
            let c4 = frames_loop(c3v, i, fs, now);
            if ((!al_truthy(&(qconn_client(c4)))) &&
                (i == 1) &&
                al_truthy(&(keys_ok(qspace_tx(qconn_sp0(c4)))))) {
                discard_space(c4, 0)
            } else {
                c4
            }
        }
    }

    /// Decrypt and process one packet (pkt starts at the packet; h parsed from it); a client drops server
    /// Initials with a non-empty token (RFC 9000 Section 17.2.2).
    // local
    fn on_packet(c: QConn, pkt: String, h: QHdr, now: i64) -> QConn {
        let i = (if (!al_truthy(&(qhdr_long(h)))) { 2 } else { (if (qhdr_ptype(h) == 0) { 0 } else { (if (qhdr_ptype(h) == 2) { 1 } else { -1 }) }) });
        let dcid = qhdr_dcid(h);
        let dcid_ok = al_or(
            qcc::cids_has_local(qconn_cids(c), dcid),
            || ((!al_truthy(&(qconn_client(c)))) && ((i < 2) && (dcid == qconn_odcid(c))))
        );
        if ((i < 0) ||
            (!al_truthy(&(dcid_ok))) ||
            (al_truthy(&(qconn_client(c))) && (i == 0) && (qhdr_token(h).len() > 0))) {
            c
        } else {
            let sp = cspace(c, i);
            if ((i == 2) && (!al_truthy(&(qconn_client(c)))) && (qconn_state(c) == 0)) {
                if (qconn_early(c).len() < 16) {
                    qconn_with_early(c, append(qconn_early(c), vec![pkt]))
                } else {
                    c
                }
            } else if al_truthy(&(keys_ok(qspace_rx(sp)))) {
                let up = unprotect_any(pkt, h, qspace_rx(sp), qspace_largest_rx(sp));
                if up.is_none() {
                    c
                } else {
                    accept_packet(c, i, h, up, now)
                }
            } else {
                c
            }
        }
    }

    /// Server: 1-RTT packets that arrived before the handshake completed.
    // local
    fn replay_early(c: QConn, xs: Vec<String>, now: i64) -> QConn {
        if (xs.is_none() || al_truthy(&(conn_done(c)))) {
            c
        } else {
            let h = quic_parse_header(head(xs), 8);
            replay_early((if h.is_none() { c } else { on_packet(c, head(xs), h, now) }), tail(xs), now)
        }
    }

    /// Process every coalesced packet in a datagram; a packet that would not advance strictly past its
    /// packet number offset (or past the datagram) ends processing, so the loop always terminates.
    // local
    fn pkt_loop(c: QConn, d: String, now: i64) -> QConn {
        if ((d.len() == 0) || al_truthy(&(conn_done(c)))) {
            c
        } else {
            let h = quic_parse_header(d, 8);
            if h.is_none() {
                c
            } else {
                let end = qhdr_end(h);
                if ((end <= qhdr_pnoff(h)) || (end <= 0) || (end > d.len())) {
                    c
                } else {
                    pkt_loop(on_packet(c, (&d[0..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), h, now), (&d[end..d.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), now)
                }
            }
        }
    }

    /// Find a PATH_RESPONSE matching want in fs.
    // local
    fn has_path_resp(fs: Vec<QFrame>, want: String) -> bool {
        if fs.is_none() {
            None
        } else {
            match head(fs) {
                acr_quic::QFrame::FPathResponse(d) => {
                    if (d == want) {
                        true
                    } else {
                        has_path_resp(tail(fs), want)
                    }
                }
                _ => {
                    has_path_resp(tail(fs), want)
                }
            }
        }
    }

    /// Extract the first PATH_CHALLENGE token in fs, or "".
    // local
    fn first_path_chal(fs: Vec<QFrame>) -> String {
        if fs.is_none() {
            ""
        } else {
            match head(fs) {
                acr_quic::QFrame::FPathChallenge(d) => {
                    d
                }
                _ => {
                    first_path_chal(tail(fs))
                }
            }
        }
    }

    /// Handle an authenticated 1-RTT datagram from a new peer address (RFC 9000 Section 9):
    /// drop unauthenticated or replayed (duplicate PN) packets before touching candidate state, promote on
    /// matching PATH_RESPONSE (resetting CC/RTT on IP change per Section 9.4), else probe padded to 1200 B
    /// when the 3x anti-amplification budget allows (RFC 9000 Section 8.2.1).
    // local
    fn on_mig_dgram(c: QConn, d: String, ip: String, port: i64, now: i64) -> QConn {
        if (!(qconn_state(c) == 1)) {
            c
        } else {
            let h = quic_parse_header(d, 8);
            if (h.is_none() ||
                al_truthy(&(qhdr_long(h))) ||
                (!(al_truthy(&(qcc::cids_has_local(qconn_cids(c), qhdr_dcid(h)))))) ||
                (!al_truthy(&(keys_ok(qspace_rx(qconn_sp2(c))))))) {
                c
            } else {
                let sp2 = qconn_sp2(c);
                let up = quic_unprotect(d, h, qspace_rx(sp2), qspace_largest_rx(sp2));
                if (up.is_none() ||
                    al_truthy(&(quic_pn_window_dup(qspace_rx_ranges(sp2), qspace_rx_floor(sp2), qpacket_pn(up))))) {
                    c
                } else {
                    let fs = quic_decode_frames(qpacket_payload(up));
                    if fs.is_none() {
                        c
                    } else {
                        let p0 = qconn_path(c);
                        if ((ip == qcc::qpath_ip(p0)) &&
                            (port == qcc::qpath_port(p0)) &&
                            (qcc::qpath_challenge(p0).len() > 0) &&
                            al_truthy(&(has_path_resp(fs, qcc::qpath_challenge(p0))))) {
                            let c1 = qconn_with_cc(c, qcc::cubic_on_path_change(qconn_cc(c), qconn_ip(c), ip));
                            accept_packet(qconn_with_path(qconn_with_port(qconn_with_ip(c1, ip), port), qcc::path_clear(p0)), 2, h, up, now)
                        } else {
                            let p1 = qcc::path_start_probe(p0, ip, port, d.len(), now);
                            let chal = qcc::qpath_challenge(p1);
                            let rchal = first_path_chal(fs);
                            let pfs = if (rchal.len() > 0) {
                                vec![acr_quic::QFrame::FPathResponse(rchal), acr_quic::QFrame::FPathChallenge(chal)]
                            } else {
                                vec![acr_quic::QFrame::FPathChallenge(chal)]
                            };
                            let pn = qspace_next_pn(sp2);
                            let la = qspace_largest_acked(sp2);
                            let raw = quic_encode_frames(pfs);
                            let pl = if al_truthy(&(qcc::path_amp_ok(p1, 1200))) {
                                pad_short_1200(raw, qconn_dcid(c).len(), pn, la)
                            } else {
                                raw
                            };
                            let ppkt = quic_protect_short(qconn_dcid(c), pn, la, pl, qspace_tx(sp2));
                            let ok = qcc::path_amp_ok(p1, ppkt.len());
                            let p2 = if al_truthy(&(ok)) {
                                qcc::qpath_with_probe(qcc::path_add_tx(p1, ppkt.len()), ppkt)
                            } else {
                                p1
                            };
                            let c1 = (if al_truthy(&(ok)) { cset(c, 2, qspace_with_next_pn(sp2, al_wrap((pn + 1)))) } else { c });
                            accept_packet(qconn_with_path(c1, p2), 2, h, up, now)
                        }
                    }
                }
            }
        }
    }

    /// Entry point for a datagram from the network; closing connections answer with CONNECTION_CLOSE.
    // local
    fn on_dgram(c: QConn, d: String, ip: String, port: i64, now: i64) -> QConn {
        if (!((ip == qconn_ip(c)) && (port == qconn_port(c)))) {
            on_mig_dgram(c, d, ip, port, now)
        } else if (qconn_state(c) == 2) {
            let c1 = qconn_with_rx_bytes(c, al_wrap((qconn_rx_bytes(c) + d.len())));
            if (qconn_close_resends(c1) < 3) {
                qconn_with_close_due(c1, true)
            } else {
                c1
            }
        } else if (qconn_state(c) == 3) {
            c
        } else {
            let c1 = pkt_loop(qconn_with_rx_bytes(c, al_wrap((qconn_rx_bytes(c) + d.len()))), d, now);
            if ((qconn_state(c1) == 1) && (!al_truthy(&(qconn_client(c1)))) && (!qconn_early(c1).is_none())) {
                replay_early(qconn_with_early(c1, None), qconn_early(c1), now)
            } else {
                c1
            }
        }
    }

    /// Process a batch of datagrams returned by udp-recv-batch.
    // local
    fn on_dgrams(c: QConn, ds: Vec<(String, (String, Vec<i64>))>, now: i64) -> QConn {
        if ds.is_none() {
            c
        } else {
            let it = head(ds);
            on_dgrams(on_dgram(c, head(it), head(tail(it)), head(tail(tail(it))), now), tail(ds), now)
        }
    }

    /// Test hook: process frames as the payload of one packet in space i of a fresh connection (space 2
    /// starts established) and report (err-code close-space streams rx-data buffered-bytes chunks
    /// contiguous-offset accept-queue app-pending rx-max-data).
    pub fn quic_debug_frames(cfg: QuicConfig, client: bool, i: i64, fs: Vec<QFrame>) -> Vec<i64> {
        let c0 = new_conn(client, -1, "", 0, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0, None, 0, None, None);
        let c = frames_loop((if (i == 2) { qconn_with_state(c0, 1) } else { c0 }), i, fs, 0);
        let sp = cspace(c, i);
        let cr = qspace_crypto_rx(sp);
        let tot = stream_totals_map(qconn_streams(c), map_keys(qconn_streams(c)), 0, 0, 0);
        vec![
            qconn_err_code(c),
            close_space(c),
            qconn_streams(c).len(),
            qflow_rx_data(qconn_flow(c)),
            al_wrap((nth(0, tot) + ck_bytes(cr))),
            al_wrap((nth(1, tot) + ck_count(cr))),
            al_wrap((nth(2, tot) + qspace_crypto_rx_off(sp))),
            qconn_new_streams(c).len(),
            qspace_pending(qconn_sp2(c)).len(),
            qflow_rx_max_data(qconn_flow(c))
        ]
    }

    /// Feed datagrams into conn (from its peer address) one at a time, recording (err-code ack-pending recv)
    /// after each and clearing ack-pending as a flush would.
    // local
    fn debug_dgrams_loop(c: QConn, i: i64, ds: Vec<String>, acc: Vec<Vec<i64>>) -> Vec<Vec<i64>> {
        if ds.is_none() {
            reverse(acc)
        } else {
            let c1 = on_dgram(c, head(ds), qconn_ip(c), qconn_port(c), 0);
            let sp = cspace(c1, i);
            debug_dgrams_loop(cset(c1, i, qspace_with_ack_pending(sp, None)), i, tail(ds), cons(
                vec![
                    qconn_err_code(c1),
                    (if al_truthy(&(qspace_ack_pending(sp))) { 1 } else { 0 }),
                    qcnt_recv(qconn_cnt(c1))
                ],
                acc
            ))
        }
    }

    /// Test hook: run raw datagrams through the receive path of a fresh connection (scid "ourscid1",
    /// original DCID "origdcid", Initial keys only) and report (err-code ack-pending recv-count) of space i
    /// after each datagram.
    pub fn quic_debug_dgrams(cfg: QuicConfig, client: bool, i: i64, ds: Vec<String>) -> Vec<Vec<i64>> {
        debug_dgrams_loop(new_conn(client, -1, "", 0, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0, None, 0, None, None), i, ds, None)
    }

    /// Packets pn, pn+step, ... below hi added to st: packet pn has 1000 + 50 * (pn mod 5) bytes, was sent at
    /// time 10 + pn and carries MAX_DATA pn.
    // local
    fn debug_sent(pn: i64, hi: i64, step: i64, st: Senttree<QFrame>) -> Senttree<QFrame> {
        if (pn >= hi) {
            st
        } else {
            debug_sent(al_wrap((pn + step)), hi, step, sn_put(
                st,
                make_qsent(
                    pn,
                    al_wrap((10 + pn)),
                    al_wrap((1000 + al_wrap((50 * al_mod(pn, 5))))),
                    vec![acr_quic::QFrame::FMaxData(pn)]
                )
            ))
        }
    }

    /// Order-sensitive digest of queued MAX_DATA frames: the sum of (position + 1) * limit.
    // local
    fn pending_digest(fs: Vec<QFrame>, i: i64, acc: i64) -> i64 {
        if fs.is_none() {
            acc
        } else {
            pending_digest(tail(fs), al_wrap((i + 1)), {
                match head(fs) {
                    acr_quic::QFrame::FMaxData(v) => {
                        al_wrap((acc + al_wrap((al_wrap((i + 1)) * v))))
                    }
                    _ => {
                        acc
                    }
                }
            })
        }
    }

    /// Run k PTO expiries.
    // local
    fn debug_ptos(c: QConn, k: i64) -> QConn {
        if (k <= 0) {
            c
        } else {
            debug_ptos(on_pto(c), al_wrap((k - 1)))
        }
    }

    /// Test hook: an established connection with application keys whose application space has packets 0,
    /// step, 2*step, ... below n in flight (see debug-sent; the next packet number is n) processes frames as
    /// the payload of one packet at time now, then runs ptos PTO expiries. Reports (err-code in-flight
    /// bytes-in-flight largest-acked cwnd lost queued-frames pn-sum loss-deadline pto-deadline queued-digest)
    /// of that space, pn-sum being the sum of the packet numbers still in flight.
    pub fn quic_debug_acks(cfg: QuicConfig, n: i64, step: i64, fs: Vec<QFrame>, now: i64, ptos: i64) -> Vec<i64> {
        let k = quic_derive_keys(sha256("acr_quic debug acks"));
        let c0 = install_keys(qconn_with_state(
            new_conn(None, -1, "", 0, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0, None, 0, None, None),
            1
        ), 2, k, k);
        let sp = cspace(c0, 2);
        let sent = debug_sent(0, n, imax(step, 1), sntip());
        let c1 = qconn_with_cc(
            cset(c0, 2, qspace_with_next_pn(qspace_with_sent(sp, sent), n)),
            qcong_with_bif(qconn_cc(c0), sent_bytes(sn_all(sent, None), 0))
        );
        let c = debug_ptos(frames_loop(c1, 2, fs, now), ptos);
        let sp2 = cspace(c, 2);
        let left = sn_all(qspace_sent(sp2), None);
        vec![
            qconn_err_code(c),
            left.len(),
            qcong_bif(qconn_cc(c)),
            qspace_largest_acked(sp2),
            qcong_cwnd(qconn_cc(c)),
            qcnt_lost(qconn_cnt(c)),
            qspace_pending(sp2).len(),
            pn_sum(left, 0),
            loss_deadline(c, 2),
            pto_deadline(c, 2),
            pending_digest(qspace_pending(sp2), 0, 0)
        ]
    }

    /// Feed (dgram . (ip . port)) migration test datagrams into c.
    // local
    fn debug_mig_loop(c: QConn, ds: Vec<(String, (String, i64))>, now: i64) -> QConn {
        if ds.is_none() {
            c
        } else {
            let x = head(ds);
            debug_mig_loop(on_dgram(c, head(x), head(tail(x)), tail(tail(x)), now), tail(ds), al_wrap((now + 1000)))
        }
    }

    /// Test hook: run 1-RTT migration datagrams against an established connection seeded with seed
    /// (peer 10.0.0.1:4433, cwnd=60000, srtt=20ms) and return (ip port cwnd srtt challenge probe-len).
    pub fn quic_debug_mig(cfg: QuicConfig, seed: String, ds: Vec<(String, (String, i64))>) -> Vec<String> {
        let k = quic_derive_keys(sha256("acr_quic debug mig"));
        let cc0 = qcong_with_srtt(qcong_with_cwnd(qcc::cubic_new_cong(), 60000), 20000000);
        let c0 = qconn_with_cc(
            install_keys(qconn_with_state(
                new_conn(None, -1, "10.0.0.1", 4433, "peerscid", "ourscid1", "origdcid", cfg, seed, 0, None, 0, None, None),
                1
            ), 2, k, k),
            cc0
        );
        let c = debug_mig_loop(c0, ds, 1000);
        vec![
            qconn_ip(c),
            qconn_port(c).to_string(),
            qcong_cwnd(qconn_cc(c)).to_string(),
            qcong_srtt(qconn_cc(c)).to_string(),
            qcc::qpath_challenge(qconn_path(c)),
            qcc::qpath_probe(qconn_path(c)).len().to_string()
        ]
    }

    /// ACK frame for the received ranges of a space.
    // local
    fn make_ack(sp: QSpace) -> QFrame {
        acr_quic::QFrame::FAck(0, take_ranges(qspace_rx_ranges(sp), 16, None))
    }

    /// Take queued frames in order while they fit in room bytes; returns (taken-reversed . rest).
    // local
    fn take_pending(fs: Vec<QFrame>, room: i64, acc: Vec<QFrame>) -> (Vec<QFrame>, Vec<QFrame>) {
        if fs.is_none() {
            cons(acc, None)
        } else {
            let n = quic_encode_frame(head(fs)).len();
            if (n > room) {
                cons(acc, fs)
            } else {
                take_pending(tail(fs), al_wrap((room - n)), cons(head(fs), acc))
            }
        }
    }

    /// Fill room bytes with STREAM frames round-robin across streams, honouring stream and connection
    /// credit; flow-blocked streams leave the queue until a MAX_DATA or MAX_STREAM_DATA arrives.
    // local
    fn fill_streams(c: QConn, room: i64, acc: Vec<QFrame>, tries: i64) -> (QConn, Vec<QFrame>) {
        let q = qconn_sendq(c);
        if (q.is_none() || (room < 48) || (tries > 64)) {
            cons(c, acc)
        } else {
            let sid = head(q);
            let rest = tail(q);
            if (!qconn_streams(c).contains_key(sid)) {
                fill_streams(qconn_with_sendq(c, rest), room, acc, tries)
            } else {
                let st = qconn_streams(c).get(sid);
                let fl = qconn_flow(c);
                let buf = qstream_tx_buf(st);
                let blen = buf.len();
                let off = qstream_tx_off(st);
                let hdr = al_wrap((3 + al_wrap((quic_vlq_len(sid) + quic_vlq_len(off)))));
                let credit = imin(al_wrap((qstream_tx_max(st) - off)), al_wrap((qflow_peer_max_data(fl) - qflow_tx_data(fl))));
                let n = imax(0, imin(imin(blen, credit), imin(1000, al_wrap((room - hdr)))));
                let fin_now = if al_truthy(&(qstream_tx_fin(st))) {
                    ((!al_truthy(&(qstream_tx_fin_sent(st)))) && (n == blen))
                } else {
                    None
                };
                if (al_truthy(&(qstream_tx_reset(st))) || ((n == 0) && (!al_truthy(&(fin_now))))) {
                    fill_streams(qconn_with_sendq(c, rest), room, acc, al_wrap((tries + 1)))
                } else {
                    let st2 = qstream_with_tx_fin_sent(
                        qstream_with_tx_off(
                            qstream_with_tx_buf(
                                st,
                                (&buf[n..blen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                            ),
                            al_wrap((off + n))
                        ),
                        al_or(qstream_tx_fin_sent(st), || fin_now)
                    );
                    let more = stream_sendable(st2);
                    let c1 = qconn_with_flow(
                        qconn_with_sendq(
                            put_stream(c, st2),
                            (if al_truthy(&(more)) { append(rest, vec![sid]) } else { rest })
                        ),
                        qflow_with_tx_data(fl, al_wrap((qflow_tx_data(fl) + n)))
                    );
                    let c2 = (if al_truthy(&(fin_now)) { maybe_gc(c1, sid) } else { c1 });
                    fill_streams(c2, al_wrap((room - al_wrap((hdr + n)))), cons(
                        acr_quic::QFrame::FStream(
                            sid,
                            off,
                            (&buf[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                            fin_now
                        ),
                        acc
                    ), tries)
                }
            }
        }
    }

    /// Choose the frames of the next packet in space i: ACK first, then queued frames, then stream data,
    /// with ack-eliciting content limited by the congestion window unless PTO probes are owed.
    // local
    fn next_packet(c: QConn, i: i64) -> (QConn, Vec<QFrame>) {
        let sp = cspace(c, i);
        let cc = qconn_cc(c);
        let ack = (if al_truthy(&(qspace_ack_pending(sp))) { vec![make_ack(sp)] } else { None });
        let room = al_wrap(((if (i == 2) { 1140 } else { 1080 }) - (if ack.is_none() { 0 } else { quic_encode_frame(head(ack)).len() })));
        let can = ((qcong_probes(cc) > 0) || (al_wrap((qcong_bif(cc) + 1200)) <= qcong_cwnd(cc)));
        let sp1 = qspace_with_ack_pending(sp, None);
        if (!al_truthy(&(can))) {
            cons(cset(c, i, sp1), ack)
        } else {
            let tp = take_pending(qspace_pending(sp1), room, None);
            let taken = head(tp);
            let used = quic_encode_frames(taken).len();
            let c0 = cset(c, i, qspace_with_pending(sp1, tail(tp)));
            let c1 = qconn_with_path_resps(c0, imax(0, al_wrap((qconn_path_resps(c0) - count_path_resps(taken, 0)))));
            if ((i == 2) && (qconn_state(c) == 1)) {
                let fr = fill_streams(c1, al_wrap((room - used)), None, 0);
                cons(head(fr), append(ack, reverse(taken), reverse(tail(fr))))
            } else {
                cons(c1, append(ack, reverse(taken)))
            }
        }
    }

    /// True when fs contains PATH_CHALLENGE or PATH_RESPONSE (must be padded to 1200 B per RFC 9000 Section 8.2.1).
    // local
    fn has_path_frame(fs: Vec<QFrame>) -> bool {
        if fs.is_none() {
            None
        } else {
            match head(fs) {
                acr_quic::QFrame::FPathChallenge(_) => {
                    true
                }
                acr_quic::QFrame::FPathResponse(_) => {
                    true
                }
                _ => {
                    has_path_frame(tail(fs))
                }
            }
        }
    }

    /// Protect frames as the next packet of space i and return (updated-conn . wire-packet-or-empty-if-dropped).
    // local
    fn build_packet(c: QConn, i: i64, fs: Vec<QFrame>, now: i64) -> (QConn, String) {
        let sp = cspace(c, i);
        let pn = qspace_next_pn(sp);
        let la = qspace_largest_acked(sp);
        let elic = frames_eliciting(fs);
        let raw = quic_encode_frames(fs);
        let payload = (if (i == 0) { pad_min(raw, 1162) } else { (if ((i == 2) && al_truthy(&(has_path_frame(fs))) && al_truthy(&(amp_ok(c, 1200)))) { pad_short_1200(raw, qconn_dcid(c).len(), pn, la) } else { raw }) });
        let pkt = if (i == 2) {
            quic_protect_short(qconn_dcid(c), pn, la, payload, qspace_tx(sp))
        } else {
            quic_protect_long((if (i == 0) { 0 } else { 2 }), qconn_dcid(c), qconn_scid(c), "", pn, la, payload, qspace_tx(sp))
        };
        let cnt = qconn_cnt(c);
        let app = (if (i == 2) { elic } else { None });
        let every = quicconfig_drop_every(qconn_cfg(c));
        let drop = if al_truthy(&(app)) {
            ((every > 0) && (al_mod(qcnt_app_elic(cnt), every) == al_wrap((every - 1))))
        } else {
            None
        };
        let cc = qconn_cc(c);
        let sp2 = qspace_with_next_pn(
            if al_truthy(&(elic)) {
                qspace_with_sent(sp, sn_put(qspace_sent(sp), make_qsent(pn, now, pkt.len(), fs)))
            } else {
                sp
            },
            al_wrap((pn + 1))
        );
        let cc2 = if al_truthy(&(elic)) {
            qcong_with_probes(
                qcong_with_bif(cc, al_wrap((qcong_bif(cc) + pkt.len()))),
                imax(0, al_wrap((qcong_probes(cc) - 1)))
            )
        } else {
            cc
        };
        let cnt2 = qcnt_with_dropped(
            qcnt_with_app_elic(
                qcnt_with_sent(cnt, al_wrap((qcnt_sent(cnt) + 1))),
                al_wrap((qcnt_app_elic(cnt) + (if al_truthy(&(app)) { 1 } else { 0 })))
            ),
            al_wrap((qcnt_dropped(cnt) + (if al_truthy(&(drop)) { 1 } else { 0 })))
        );
        cons(
            add_tx(qconn_with_cnt(qconn_with_cc(cset(c, i, sp2), cc2), cnt2), pkt.len()),
            (if al_truthy(&(drop)) { "" } else { pkt })
        )
    }

    /// Transmit a reversed packet list: direct sendto for 1 packet, sendmmsg(2) batch for 2+.
    // local
    // !caps: !io
    fn tx_batch(c: QConn, acc: Vec<String>) -> i64 {
        if acc.is_none() {
            0
        } else if tail(acc).is_none() {
            acr_net::acr_udp_send_to_opt(qconn_fd(c), qconn_ip(c), qconn_port(c), head(acc), 0);
            1
        } else {
            acr_net::udp_send_batch(qconn_fd(c), qconn_ip(c), qconn_port(c), reverse(acc), 0)
        }
    }

    /// Collect packets for space i up to burst cap and transmit them via sendmmsg(2) batching.
    // local
    // !caps: !io
    fn flush_batch(c: QConn, i: i64, now: i64, n: i64, lim: i64, acc: Vec<String>) -> QConn {
        if ((n >= lim) ||
            (!(al_truthy(&(keys_ok(qspace_tx(cspace(c, i))))))) ||
            (!(al_truthy(&(amp_ok(c, max_pkt())))))) {
            tx_batch(c, acc);
            c
        } else {
            let r = next_packet(c, i);
            let fs = tail(r);
            if fs.is_none() {
                tx_batch(head(r), acc);
                head(r)
            } else {
                let bp = build_packet(head(r), i, fs, now);
                flush_batch(head(bp), i, now, al_wrap((n + 1)), lim, (if (tail(bp).len() > 0) { cons(tail(bp), acc) } else { acc }))
            }
        }
    }

    /// Send packets in space i honouring CUBIC paced burst cap and anti-amplification budget.
    // local
    // !caps: !io
    fn flush_space(c: QConn, i: i64, now: i64, n: i64) -> QConn {
        flush_batch(c, i, now, n, (if (i == 2) { qcc::cubic_burst_cap(qconn_cc(c)) } else { 16 }), None)
    }

    /// Send any pending migration PATH_CHALLENGE/PATH_RESPONSE probe to the candidate peer address.
    // local
    // !caps: !io
    fn flush_mig_probe(c: QConn) -> QConn {
        let p = qconn_path(c);
        let pkt = qcc::qpath_probe(p);
        if (pkt.len() == 0) {
            c
        } else {
            acr_net::acr_udp_send_to_opt(qconn_fd(c), qcc::qpath_ip(p), qcc::qpath_port(p), pkt, 0);
            qconn_with_path(c, qcc::qpath_with_probe(p, ""))
        }
    }

    /// Discard the spaces flagged by the handshake once their final ACKs went out.
    // local
    fn apply_discards(c: QConn) -> QConn {
        let d = qconn_discard(c);
        let c1 = (if ((d & 1) == 1) { discard_space(c, 0) } else { c });
        let c2 = (if ((d & 2) == 2) { discard_space(c1, 1) } else { c1 });
        qconn_with_discard(c2, 0)
    }

    /// Transmit everything that is ready in all spaces; closing connections only repeat their close.
    // local
    // !caps: !io
    fn flush(c: QConn, now: i64) -> QConn {
        if (qconn_state(c) == 3) {
            c
        } else if (qconn_state(c) == 2) {
            if (!al_truthy(&(qconn_close_due(c)))) {
                c
            } else if (!(al_truthy(&(amp_ok(c, qconn_close_dgram(c).len()))))) {
                qconn_with_close_due(c, None)
            } else {
                acr_net::acr_udp_send_to_opt(qconn_fd(c), qconn_ip(c), qconn_port(c), qconn_close_dgram(c), 0);
                add_tx(qconn_with_close_resends(qconn_with_close_due(c, None), al_wrap((qconn_close_resends(c) + 1))), qconn_close_dgram(c).len())
            }
        } else {
            apply_discards(flush_space(flush_space(flush_space(flush_mig_probe(c), 0, now, 0), 1, now, 0), 2, now, 0))
        }
    }

    /// Highest space with send keys, preferring 1-RTT for application closes.
    // local
    fn close_space(c: QConn) -> i64 {
        if al_truthy(&(keys_ok(qspace_tx(qconn_sp2(c))))) {
            if (qconn_state(c) == 1) {
                2
            } else if al_truthy(&(keys_ok(qspace_tx(qconn_sp1(c))))) {
                1
            } else {
                2
            }
        } else if al_truthy(&(keys_ok(qspace_tx(qconn_sp1(c))))) {
            1
        } else if al_truthy(&(keys_ok(qspace_tx(qconn_sp0(c))))) {
            0
        } else {
            -1
        }
    }

    /// Send CONNECTION_CLOSE immediately and enter the closing state; application errors are sent as
    /// APPLICATION_ERROR (0x0c) outside 1-RTT (RFC 9000 Section 10.2.3).
    // local
    // !caps: !io
    fn local_close(c: QConn, app: bool, code: i64, reason: String, now: i64) -> QConn {
        let i = close_space(c);
        let f = if (al_truthy(&(app)) && (i == 2)) {
            acr_quic::QFrame::FConnClose(true, code, 0, reason)
        } else {
            acr_quic::QFrame::FConnClose(None, (if al_truthy(&(app)) { 12 } else { code }), 0, reason)
        };
        let sp = (if (i < 0) { cspace(c, 0) } else { cspace(c, i) });
        let pn = qspace_next_pn(sp);
        let la = qspace_largest_acked(sp);
        let payload = (if (i == 0) { pad_min(quic_encode_frame(f), 1162) } else { quic_encode_frame(f) });
        let pkt = (if (i < 0) { "" } else { (if (i == 2) { quic_protect_short(qconn_dcid(c), pn, la, payload, qspace_tx(sp)) } else { quic_protect_long((if (i == 0) { 0 } else { 2 }), qconn_dcid(c), qconn_scid(c), "", pn, la, payload, qspace_tx(sp)) }) });
        let sendable = (if (pkt.len() > 0) { amp_ok(c, pkt.len()) } else { None });
        let _s = if al_truthy(&(sendable)) {
            acr_net::acr_udp_send_to_opt(qconn_fd(c), qconn_ip(c), qconn_port(c), pkt, 0)
        } else {
            None
        };
        add_tx(qconn_with_local_code(qconn_with_close_dgram(qconn_with_state(c, 2), pkt), code), (if al_truthy(&(sendable)) { pkt.len() } else { 0 }))
    }

    /// Result of a read attempt: status 0 nothing yet, 1 data/FIN delivered, 2 error.
    pub struct RdRes {
        pub c: QConn,
        pub status: i64,
        pub data: String,
        pub fin: bool,
    }

    pub fn make_rdres(c: QConn, status: i64, data: String, fin: bool) -> RdRes {
        RdRes { c, status, data, fin }
    }

    /// Raise the stream and connection receive windows after the application consumed n bytes.
    // local
    fn consume_credit(c: QConn, st: Qstream, n: i64) -> QConn {
        let cfg = qconn_cfg(c);
        let r = flow_consume_credit(st, qconn_flow(c), quicconfig_max_stream_data(cfg), quicconfig_max_data(cfg), n);
        let c1 = qconn_with_flow(put_stream(c, creditres_st(r)), creditres_fl(r));
        let c2 = if (creditres_smax(r) > 0) {
            queue_frame(c1, 2, acr_quic::QFrame::FMaxStreamData(qstream_id(st), creditres_smax(r)))
        } else {
            c1
        };
        if (creditres_cmax(r) > 0) {
            queue_frame(c2, 2, acr_quic::QFrame::FMaxData(creditres_cmax(r)))
        } else {
            c2
        }
    }

    /// Deliver everything readable on stream sid.
    // local
    fn read_ready(c: QConn, sid: i64) -> RdRes {
        if (!qconn_streams(c).contains_key(sid)) {
            make_rdres(c, 2, "", None)
        } else {
            let st = qconn_streams(c).get(sid);
            let fin = ((qstream_rx_fin(st) >= 0) && (qstream_rx_off(st) == qstream_rx_fin(st)));
            if (qstream_rx_reset(st) >= 0) {
                make_rdres(c, 2, "", None)
            } else if (qstream_rx_ready_len(st) > 0) {
                let n = qstream_rx_ready_len(st);
                let data = bytes_concat(reverse(qstream_rx_ready(st)));
                let st2 = qstream_with_fin_delivered(qstream_with_rx_ready_len(qstream_with_rx_ready(st, None), 0), fin);
                let c1 = consume_credit(c, st2, n);
                make_rdres((if al_truthy(&(fin)) { maybe_gc(c1, sid) } else { c1 }), 1, data, fin)
            } else if al_truthy(&(fin)) {
                make_rdres(maybe_gc(put_stream(c, qstream_with_fin_delivered(st, true)), sid), 1, "", true)
            } else if (qconn_state(c) >= 2) {
                make_rdres(c, 2, "", None)
            } else if (al_truthy(&(local_sid(c, sid))) && al_truthy(&(uni_sid(sid)))) {
                make_rdres(c, 2, "", None)
            } else {
                make_rdres(c, 0, "", None)
            }
        }
    }

    /// Answer or keep pending stream reads.
    // local
    // !caps: !actors
    fn service_reads(c: QConn, ps: Vec<QPend>, keep: Vec<QPend>, now: i64) -> QConn {
        if ps.is_none() {
            qconn_with_reads(c, reverse(keep))
        } else {
            let p = head(ps);
            let r = read_ready(c, qpend_sid(p));
            let st = rdres_status(r);
            if (st == 1) {
                send(qpend_reply(p), acr_quic::QReply::QRData(qpend_tag(p), rdres_data(r), rdres_fin(r), true));
                service_reads(rdres_c(r), tail(ps), keep, now)
            } else if (st == 2) {
                send(qpend_reply(p), acr_quic::QReply::QRData(qpend_tag(p), "", None, None));
                service_reads(rdres_c(r), tail(ps), keep, now)
            } else if (qpend_deadline(p) <= now) {
                send(qpend_reply(p), acr_quic::QReply::QRData(qpend_tag(p), "", None, true));
                service_reads(rdres_c(r), tail(ps), keep, now)
            } else {
                service_reads(rdres_c(r), tail(ps), cons(p, keep), now)
            }
        }
    }

    /// Hand newly opened peer streams to waiting accept-stream calls.
    // local
    // !caps: !actors
    fn service_accepts(c: QConn, ps: Vec<QPend>, keep: Vec<QPend>, now: i64) -> QConn {
        if ps.is_none() {
            qconn_with_accepts(c, reverse(keep))
        } else {
            let p = head(ps);
            let ns = qconn_new_streams(c);
            if (!ns.is_none()) {
                send(qpend_reply(p), acr_quic::QReply::QRInt(qpend_tag(p), head(ns)));
                service_accepts(qconn_with_new_streams(c, tail(ns)), tail(ps), keep, now)
            } else if ((qconn_state(c) >= 2) || (qpend_deadline(p) <= now)) {
                send(qpend_reply(p), acr_quic::QReply::QRInt(qpend_tag(p), -1));
                service_accepts(c, tail(ps), keep, now)
            } else {
                service_accepts(c, tail(ps), cons(p, keep), now)
            }
        }
    }

    /// Answer handshake completion waiters.
    // local
    // !caps: !actors
    fn service_readys(c: QConn, ps: Vec<QPend>, keep: Vec<QPend>, now: i64) -> QConn {
        if ps.is_none() {
            qconn_with_readys(c, reverse(keep))
        } else {
            let p = head(ps);
            if (qconn_state(c) == 1) {
                send(qpend_reply(p), acr_quic::QReply::QRBool(qpend_tag(p), true));
                service_readys(c, tail(ps), keep, now)
            } else if ((qconn_state(c) >= 2) || (qpend_deadline(p) <= now)) {
                send(qpend_reply(p), acr_quic::QReply::QRBool(qpend_tag(p), None));
                service_readys(c, tail(ps), keep, now)
            } else {
                service_readys(c, tail(ps), cons(p, keep), now)
            }
        }
    }

    /// Answer every kind of pending call.
    // local
    // !caps: !actors
    fn service(c: QConn, now: i64) -> QConn {
        let c1 = service_reads(c, qconn_reads(c), None, now);
        let c2 = service_accepts(c1, qconn_accepts(c1), None, now);
        service_readys(c2, qconn_readys(c2), None, now)
    }

    /// True when every byte queued on every stream was sent and acknowledged.
    // local
    fn all_acked(c: QConn) -> bool {
        (
            qconn_sendq(c).is_none() &&
            (qspace_pending(qconn_sp2(c)).is_none() && (sn_count(qspace_sent(qconn_sp2(c))) == 0))
        )
    }

    /// Number of open streams.
    // local
    fn stream_count(c: QConn) -> i64 {
        map_keys(qconn_streams(c)).len()
    }

    /// Snapshot connection statistics.
    // local
    fn stats_of(c: QConn) -> QuicStats {
        let cc = qconn_cc(c);
        let cnt = qconn_cnt(c);
        make_quicstats(
            qconn_state(c),
            qcong_cwnd(cc),
            imin(qcong_ssthresh(cc), 1000000000),
            qcong_bif(cc),
            qcnt_sent(cnt),
            qcnt_recv(cnt),
            qcnt_lost(cnt),
            qcnt_retx(cnt),
            qcnt_dropped(cnt),
            al_wrap(al_div(qcong_srtt(cc), 1000)),
            qconn_peer_code(c),
            qconn_local_code(c),
            stream_count(c),
            qconn_dcid(c)
        )
    }

    /// Open a local stream if the peer's stream limit allows; returns (conn . sid or -1).
    // local
    fn api_open(c: QConn, bidi: bool) -> (QConn, i64) {
        if (!(qconn_state(c) == 1)) {
            cons(c, -1)
        } else {
            let r = flow_open_stream(qconn_flow(c), qconn_client(c), bidi, quicconfig_max_stream_data(qconn_cfg(c)));
            if r.is_none() {
                cons(c, -1)
            } else {
                cons(qconn_with_flow(put_stream(c, tail(r)), head(r)), qstream_id(tail(r)))
            }
        }
    }

    /// Buffer application data (and FIN) on a stream we may send on.
    // local
    fn api_send(c: QConn, sid: i64, data: String, fin: bool) -> (QConn, bool) {
        if ((!qconn_streams(c).contains_key(sid)) || (!(qconn_state(c) == 1))) {
            cons(c, None)
        } else {
            let st = qconn_streams(c).get(sid);
            if (al_truthy(&(qstream_tx_fin(st))) ||
                al_truthy(&(qstream_tx_reset(st))) ||
                (al_truthy(&(uni_sid(sid))) && (!(al_truthy(&(local_sid(c, sid))))))) {
                cons(c, None)
            } else {
                cons(
                    enqueue_send(put_stream(c, qstream_with_tx_fin(qstream_with_tx_buf(st, concat(qstream_tx_buf(st), data)), fin)), sid),
                    true
                )
            }
        }
    }

    /// Earliest pending-call deadline.
    // local
    fn pend_deadline(ps: Vec<QPend>, best: i64) -> i64 {
        if ps.is_none() {
            best
        } else {
            pend_deadline(tail(ps), dl_min(best, qpend_deadline(head(ps))))
        }
    }

    /// Next timer deadline: loss, PTO, call deadlines, idle and handshake timeouts, close drain and linger.
    // local
    fn next_deadline(c: QConn) -> i64 {
        let calls = pend_deadline(qconn_reads(c), pend_deadline(qconn_accepts(c), pend_deadline(qconn_readys(c), -1)));
        let cr = qconn_close_req(c);
        let crd = (if cr.is_none() { -1 } else { qpend_deadline(cr) });
        if (qconn_state(c) >= 2) {
            dl_min(calls, qconn_linger(c))
        } else {
            dl_min(
                dl_min(calls, crd),
                dl_min(
                    if (al_truthy(&(qconn_client(c))) || (!(qconn_state(c) == 0))) {
                        -1
                    } else {
                        al_wrap((qconn_born(c) + hs_timeout_ns(c)))
                    },
                    dl_min(
                        al_wrap((qconn_last_rx(c) + al_wrap((quicconfig_idle_ms(qconn_cfg(c)) * 1000000)))),
                        dl_min(pto_any(c), dl_min(loss_deadline(c, 0), dl_min(loss_deadline(c, 1), loss_deadline(c, 2))))
                    )
                )
            )
        }
    }

    /// Timer expiry: time-threshold losses, PTO probes, idle timeout and the server handshake timeout.
    // local
    fn on_timer(c: QConn, now: i64) -> QConn {
        if (qconn_state(c) >= 2) {
            c
        } else {
            let c1 = detect_loss(detect_loss(detect_loss(c, 0, now), 1, now), 2, now);
            let pto = pto_any(c1);
            let c2 = (if ((pto >= 0) && (pto <= now)) { on_pto(c1) } else { c1 });
            if ((al_wrap((now - qconn_last_rx(c2))) >= al_wrap((quicconfig_idle_ms(qconn_cfg(c2)) * 1000000))) ||
                ((!al_truthy(&(qconn_client(c2)))) &&
                    (qconn_state(c2) == 0) &&
                    (al_wrap((now - qconn_born(c2))) >= hs_timeout_ns(c2)))) {
                qconn_with_state(c2, 3)
            } else {
                c2
            }
        }
    }

    /// Fail pending reads that can no longer complete and close requests once the connection closed.
    // local
    // !caps: !actors
    fn finish_close_req(c: QConn) -> QConn {
        let cr = qconn_close_req(c);
        if cr.is_none() {
            c
        } else {
            send(qpend_reply(cr), acr_quic::QReply::QRBool(qpend_tag(cr), true));
            qconn_with_close_req(c, None)
        }
    }

    /// Apply fatal errors and graceful close requests, notify the endpoint and set the linger deadline
    /// (1 s for server connections sharing the listener socket, 3 s for clients owning their socket).
    // local
    // !caps: (!io !actors)
    fn check_close(c: QConn, now: i64) -> QConn {
        let cr = qconn_close_req(c);
        let c1 = (if ((qconn_err_code(c) >= 0) && (qconn_state(c) < 2)) { local_close(c, None, qconn_err_code(c), qconn_err_reason(c), now) } else { (if ((!cr.is_none()) &&
            (qconn_state(c) < 2) &&
            ((qconn_state(c) == 0) || al_truthy(&(all_acked(c))) || (qpend_deadline(cr) <= now))) { local_close(c, true, qconn_close_code(c), qconn_close_reason(c), now) } else { c }) });
        let done = (qconn_state(c1) >= 2);
        let c2 = (if al_truthy(&(done)) { finish_close_req(c1) } else { c1 });
        let ep = qconn_endpoint(c2);
        if (al_truthy(&(done)) && (qconn_linger(c2) == 0)) {
            if ep.is_none() {
                None;
            } else {
                send(
                    ep,
                    acr_quic::QMsg::QConnDown(
                        if (qconn_state(c2) == 2) {
                            vec![qconn_odcid(c2)]
                        } else {
                            cons(qconn_odcid(c2), qcc::cids_local_list(qconn_cids(c2)))
                        }
                    )
                );
            }
            qconn_with_linger(
                c2,
                al_wrap((now + (if al_truthy(&(qconn_client(c2))) { 3000000000 } else { 1000000000 })))
            )
        } else {
            c2
        }
    }

    /// Tell the endpoint a server connection is ready to be accepted (once).
    // local
    // !caps: !actors
    fn announce(c: QConn) -> QConn {
        let ep = qconn_endpoint(c);
        if (al_truthy(&(qconn_announced(c))) || (!(qconn_state(c) == 1)) || ep.is_none()) {
            c
        } else {
            send(ep, acr_quic::QMsg::QConnUp(self_()));
            qconn_with_announced(c, true)
        }
    }

    /// Absorb further queued datagrams before flushing so one flush acknowledges a burst.
    // local
    // !caps: (!io !actors)
    fn drain_dgrams(c: QConn, n: i64) -> QConn {
        if (n >= 32) {
            c
        } else {
            let __xar_msg = recv_timeout(0); // recv-match
            match __xar_msg {
                None => {
                    c
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_quic::QMsg::QDgram(d, ip, port) => {
                            drain_dgrams(on_dgram(c, d, ip, port, sys_time_ns()), al_wrap((n + 1)))
                        }
                        acr_quic::QMsg::QDgrams(ds) => {
                            drain_dgrams(on_dgrams(c, ds, sys_time_ns()), al_wrap((n + ds.len())))
                        }
                    }
                }
            }
        }
    }

    /// Rebind the client UDP socket to a fresh ephemeral port and initiate RFC 9000 Section 9 active
    /// migration: refuse if peer sent disable_active_migration (0x0c) or no unused spare peer CID exists
    /// (Section 9.5), rotate DCID, retire the old CID, and send a padded PATH_CHALLENGE awaiting response.
    // local
    // !caps: (!io !actors)
    fn api_migrate(c: QConn) -> (QConn, bool) {
        if ((!al_truthy(&(qconn_client(c)))) ||
            (!(qconn_state(c) == 1)) ||
            al_truthy(&(qflow_peer_no_mig(qconn_flow(c))))) {
            cons(c, None)
        } else {
            let popped = qcc::cids_pop_peer(qconn_cids(c));
            if popped.is_none() {
                cons(c, None)
            } else {
                let v6 = (bytes_find_byte(qconn_ip(c), 0, 58) >= 0);
                let b = acr_net::acr_udp_bind_opt((if al_truthy(&(v6)) { "::" } else { "0.0.0.0" }), 0);
                if b.is_none() {
                    cons(c, None)
                } else {
                    let nfd = head(b);
                    let me = self_();
                    let nrd = spawn(
                        (|| {
                            reader_start(nfd, me)
                        }),
                        None
                    );
                    let _m = monitor(nrd);
                    let old_rd = qconn_rd(c);
                    let _cl = (if old_rd.is_none() { true } else { close_after_reader(old_rd, qconn_fd(c)) });
                    let nt = qcc::path_next_token(qconn_path(c), qconn_ip(c), qconn_port(c));
                    let p1 = qcc::path_record_client_chal(head(nt), tail(nt), sys_time_ns());
                    let c1 = qconn_with_dcid(
                        qconn_with_cids(qconn_with_path(qconn_with_rd(qconn_with_fd(c, nfd), nrd), p1), head(popped)),
                        tail(tail(popped))
                    );
                    let c2 = queue_frame(queue_frame(c1, 2, acr_quic::QFrame::FPathChallenge(tail(nt))), 2, acr_quic::QFrame::FRetireConnId(head(tail(popped))));
                    cons(c2, true)
                }
            }
        }
    }

    /// Synchronize newly issued or retired local CIDs with the endpoint's routing table before flushing.
    // local
    // !caps: !actors
    fn sync_ep_cids(c: QConn) -> QConn {
        let ep = qconn_endpoint(c);
        let cs = qconn_cids(c);
        if (ep.is_none() || (qcc::qcids_ep_reg(cs).is_none() && qcc::qcids_ep_unreg(cs).is_none())) {
            c
        } else {
            if qcc::qcids_ep_reg(cs).is_none() {
                None;
            } else {
                send(ep, acr_quic::QMsg::QRegCids(self_(), qcc::qcids_ep_reg(cs)));
            }
            if qcc::qcids_ep_unreg(cs).is_none() {
                None;
            } else {
                send(ep, acr_quic::QMsg::QConnDown(qcc::qcids_ep_unreg(cs)));
            }
            qconn_with_cids(c, qcc::cids_clear_ep(cs))
        }
    }

    /// Answer every pending call before the connection actor exits and close client reader/socket if owned.
    // local
    // !caps: (!io !actors)
    fn conn_exit(c: QConn) -> Symbol {
        service(c, al_wrap((sys_time_ns() + 1000000000000000)));
        {
            let rd = qconn_rd(c);
            if (al_truthy(&(qconn_client(c))) && (!rd.is_none())) {
                close_after_reader(rd, qconn_fd(c));
            }
        }
        sym("closed")
    }

    /// After any event: close handling, endpoint CID sync, transmission, call servicing, then wait.
    // local
    // !caps: (!io !actors)
    fn conn_step(c: QConn) -> Symbol {
        let now = sys_time_ns();
        let c1 = sync_ep_cids(check_close(c, now));
        let c2 = announce(flush(c1, now));
        let c3 = service(c2, now);
        if ((qconn_state(c3) >= 2) && (qconn_linger(c3) > 0) && (now >= qconn_linger(c3))) {
            conn_exit(c3)
        } else {
            conn_loop(c3)
        }
    }

    /// Connection actor event loop (tail-recursive recv-match); now only sizes the wait, and every arm
    /// reads the clock again after waking so receive times, RTT samples and call deadlines stay live.
    // local
    // !caps: (!io !actors)
    fn conn_loop(c: QConn) -> Symbol {
        let now = sys_time_ns();
        let dl = next_deadline(c);
        let ms = if (dl < 0) {
            60000
        } else {
            imax(0, imin(60000, al_wrap(al_div(al_wrap((al_wrap((dl - now)) + 999999)), 1000000))))
        };
        let __xar_msg = recv_timeout(ms); // recv-match
        match __xar_msg {
            None => {
                conn_step(on_timer(c, sys_time_ns()))
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_quic::QMsg::QDgram(d, ip, port) => {
                        conn_step(drain_dgrams(on_dgram(c, d, ip, port, sys_time_ns()), 0))
                    }
                    acr_quic::QMsg::QDgrams(ds) => {
                        conn_step(drain_dgrams(on_dgrams(c, ds, sys_time_ns()), 0))
                    }
                    acr_quic::QMsg::QOpen(reply, tag, bidi) => {
                        let r = api_open(c, bidi);
                        send(reply, acr_quic::QReply::QRInt(tag, tail(r)));
                        conn_step(head(r))
                    }
                    acr_quic::QMsg::QSend(reply, tag, sid, data, fin) => {
                        let r = api_send(c, sid, data, fin);
                        send(reply, acr_quic::QReply::QRBool(tag, tail(r)));
                        conn_step(head(r))
                    }
                    acr_quic::QMsg::QRecv(reply, tag, sid, tmo) => {
                        conn_step(qconn_with_reads(
                            c,
                            append(qconn_reads(c), vec![make_qpend(reply, tag, sid, deadline_after(sys_time_ns(), tmo))])
                        ))
                    }
                    acr_quic::QMsg::QReset(reply, tag, sid, code) => {
                        let ok = (
                            (qconn_state(c) == 1) &&
                            (
                                qconn_streams(c).contains_key(sid) &&
                                (!(al_truthy(&(uni_sid(sid))) && (!(al_truthy(&(local_sid(c, sid)))))))
                            )
                        );
                        send(reply, acr_quic::QReply::QRBool(tag, ok));
                        conn_step((if al_truthy(&(ok)) { reset_local(c, sid, code) } else { c }))
                    }
                    acr_quic::QMsg::QAcceptStream(reply, tag, tmo) => {
                        conn_step(qconn_with_accepts(
                            c,
                            append(qconn_accepts(c), vec![make_qpend(reply, tag, -1, deadline_after(sys_time_ns(), tmo))])
                        ))
                    }
                    acr_quic::QMsg::QWaitReady(reply, tag, tmo) => {
                        conn_step(qconn_with_readys(
                            c,
                            append(qconn_readys(c), vec![make_qpend(reply, tag, -1, deadline_after(sys_time_ns(), tmo))])
                        ))
                    }
                    acr_quic::QMsg::QClose(reply, tag, code, reason) => {
                        if ((qconn_state(c) >= 2) || (!qconn_close_req(c).is_none())) {
                            send(reply, acr_quic::QReply::QRBool(tag, true));
                            conn_step(c)
                        } else {
                            conn_step(qconn_with_close_reason(
                                qconn_with_close_code(
                                    qconn_with_close_req(c, make_qpend(reply, tag, -1, deadline_after(sys_time_ns(), 2000))),
                                    code
                                ),
                                reason
                            ))
                        }
                    }
                    acr_quic::QMsg::QMigrate(reply, tag) => {
                        let r = api_migrate(c);
                        send(reply, acr_quic::QReply::QRBool(tag, tail(r)));
                        conn_step(head(r))
                    }
                    acr_quic::QMsg::QInfo(reply, tag) => {
                        send(reply, acr_quic::QReply::QRInfo(tag, stats_of(c)));
                        conn_loop(c)
                    }
                    _ => {
                        conn_loop(c)
                    }
                }
            }
        }
    }

    /// Forward batched datagrams from the UDP socket via recvmmsg(2) until the owner exits or kills the reader.
    // local
    // !caps: (!io !actors)
    fn reader_loop(fd: i64, target: Pid<QMsg>) -> Symbol {
        let batch = acr_net::udp_recv_batch(fd, 4096, 16, 100);
        if batch.is_none() {
            None;
        } else if tail(batch).is_none() {
            let r = head(batch);
            send(target, acr_quic::QMsg::QDgram(head(r), head(tail(r)), head(tail(tail(r)))));
        } else {
            send(target, acr_quic::QMsg::QDgrams(batch));
        }
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                reader_loop(fd, target)
            }
            Some(__xar_m) => {
                if (is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                    sym("owner-down")
                } else {
                    None
                }
            }
        }
    }

    /// Reader actor entry: monitor the owner so the reader never outlives it.
    // local
    // !caps: (!io !actors)
    fn reader_start(fd: i64, target: Pid<QMsg>) -> Symbol {
        monitor(target);
        reader_loop(fd, target)
    }

    /// Kill a monitored socket reader and wait for its :DOWN notice, re-sending the kill up to tries
    /// times (2 s each); true only once the exit is confirmed, so callers close the socket only then.
    // local
    // !caps: (!io !actors)
    fn stop_reader(rd: Pid<QMsg>, tries: i64) -> bool {
        if (tries <= 0) {
            None
        } else {
            sup::exit_actor(rd, sym("kill"));
            let __xar_msg = recv_timeout(2000); // recv-match
            match __xar_msg {
                None => {
                    stop_reader(rd, al_wrap((tries - 1)))
                }
                Some(__xar_m) => {
                    if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (p == rd))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        true
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Close fd only after the reader's exit is confirmed; an unconfirmed reader leaks the socket
    /// rather than risk it reading a reused descriptor.
    // local
    // !caps: (!io !actors)
    fn close_after_reader(rd: Pid<QMsg>, fd: i64) -> bool {
        if al_truthy(&(stop_reader(rd, 10))) {
            acr_net::acr_udp_close(fd);
            true
        } else {
            None
        }
    }

    /// Client connection actor: own the UDP socket and reader, run the connection (conn-exit closes socket/reader).
    // local
    // !caps: (!io !actors)
    fn client_actor(fd: i64, ip: String, port: i64, cfg: QuicConfig, seed: String, cipher_pref: i64) -> Symbol {
        let me = self_();
        let rd = spawn(
            (|| {
                reader_start(fd, me)
            }),
            None
        );
        let _m = monitor(rd);
        let dcid = (&(seed_bytes(seed, "dcid"))[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let scid = (&(seed_bytes(seed, "scid"))[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let c = new_conn(true, fd, ip, port, dcid, scid, dcid, cfg, seed, sys_time_ns(), None, cipher_pref, None, rd);
        conn_step(client_start(c))
    }

    /// Server connection actor: created by the endpoint for a new client Initial.
    // local
    // !caps: (!io !actors)
    fn server_actor(fd: i64, ip: String, port: i64, peer_scid: String, odcid: String, scid: String, cfg: QuicConfig, seed: String, ep: Pid<QMsg>, cipher_pref: i64, no_mig: bool) -> Symbol {
        conn_loop(new_conn(None, fd, ip, port, peer_scid, scid, odcid, cfg, seed, sys_time_ns(), ep, cipher_pref, no_mig, None))
    }

    /// Listener state: socket, routing table DCID -> connection, monitored live server connection actors,
    /// accept queue, waiters, optional TLS 1.3 cipher preference and disable_active_migration flag.
    pub struct QEp {
        pub fd: i64,
        pub port: i64,
        pub cfg: QuicConfig,
        pub conns: HashMap<String, Pid<QMsg>>,
        pub live: HashMap<Pid<QMsg>, i64>,
        pub ready: Vec<Pid<QMsg>>,
        pub waiters: Vec<QPend>,
        pub stopping: Option<QPend>,
        pub kills: i64,
        pub cipher_pref: i64,
        pub no_mig: bool,
    }

    pub fn make_qep(fd: i64, port: i64, cfg: QuicConfig, conns: HashMap<String, Pid<QMsg>>, live: HashMap<Pid<QMsg>, i64>, ready: Vec<Pid<QMsg>>, waiters: Vec<QPend>, stopping: Option<QPend>, kills: i64, cipher_pref: i64, no_mig: bool) -> QEp {
        QEp { fd, port, cfg, conns, live, ready, waiters, stopping, kills, cipher_pref, no_mig }
    }

    /// True when any frame is a CRYPTO frame.
    // local
    fn has_crypto(fs: Vec<QFrame>) -> bool {
        if fs.is_none() {
            None
        } else {
            match head(fs) {
                acr_quic::QFrame::FCrypto(_, _) => {
                    true
                }
                _ => {
                    has_crypto(tail(fs))
                }
            }
        }
    }

    /// True when a new connection's first packet authenticates under RFC 9001 AES-128-GCM Initial keys
    /// of its DCID and carries CRYPTO data; checked before any actor or routing entry exists.
    // local
    fn initial_ok(d: String, h: QHdr) -> bool {
        let k = quic_derive_aes128_keys(head(quic_initial_secrets(qhdr_dcid(h))));
        let up = quic_unprotect(d, h, k, -1);
        let fs = (if up.is_none() { None } else { quic_decode_frames(qpacket_payload(up)) });
        (if (!fs.is_none()) { has_crypto(fs) } else { None })
    }

    /// Route a datagram to its connection, or create a server connection for a new Initial only after
    /// the packet authenticated (junk never allocates an actor or a routing entry).
    // local
    // !caps: (!io !actors !fs-ro)
    fn ep_route(ep: QEp, d: String, ip: String, port: i64) -> QEp {
        let dcid = dgram_dcid(d);
        let conns = qep_conns(ep);
        if conns.contains_key(dcid) {
            send(conns.get(dcid), acr_quic::QMsg::QDgram(d, ip, port));
            ep
        } else if ((!qep_stopping(ep).is_none()) ||
            (d.len() < 1200) ||
            (qep_live(ep).len() >= max_server_conns())) {
            ep
        } else {
            let h = quic_parse_header(d, 8);
            if (h.is_none() ||
                (!al_truthy(&(qhdr_long(h)))) ||
                (!(qhdr_ptype(h) == 0)) ||
                (qhdr_dcid(h).len() < 8) ||
                (!(al_truthy(&(initial_ok(d, h)))))) {
                ep
            } else {
                let seed = random_seed();
                let scid = (&(seed_bytes(seed, "scid"))[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let me = self_();
                let fd = qep_fd(ep);
                let cfg = qep_cfg(ep);
                let cp = qep_cipher_pref(ep);
                let nm = qep_no_mig(ep);
                let pscid = qhdr_scid(h);
                let pid = spawn(
                    (|| {
                        server_actor(fd, ip, port, pscid, dcid, scid, cfg, seed, me, cp, nm)
                    }),
                    None
                );
                monitor(pid);
                send(pid, acr_quic::QMsg::QDgram(d, ip, port));
                qep_with_live(
                    qep_with_conns(ep, map_put(map_put(conns, dcid, pid), scid, pid)),
                    map_put(qep_live(ep), pid, 1)
                )
            }
        }
    }

    /// Route a batch of datagrams returned by udp-recv-batch.
    // local
    // !caps: (!io !actors !fs-ro)
    fn ep_route_batch(ep: QEp, ds: Vec<(String, (String, Vec<i64>))>) -> QEp {
        if ds.is_none() {
            ep
        } else {
            let it = head(ds);
            ep_route_batch(ep_route(ep, head(it), head(tail(it)), head(tail(tail(it)))), tail(ds))
        }
    }

    /// A server connection actor exited: forget it, remove it from the ready queue and drop its routing keys.
    // local
    fn ep_down(ep: QEp, p: Pid<QMsg>) -> QEp {
        let conns = qep_conns(ep);
        let live = qep_live(ep);
        qep_with_ready(
            qep_with_live(
                qep_with_conns(ep, map_del_keys(conns, map_keys_for(conns, map_keys(conns), p, None))),
                (if live.contains_key(p) { map_del(live, p) } else { live })
            ),
            list_drop_eq(qep_ready(ep), p, None)
        )
    }

    /// Remove routing entries of a closed connection.
    // local
    fn ep_forget(conns: HashMap<String, Pid<QMsg>>, cids: Vec<String>) -> HashMap<String, Pid<QMsg>> {
        map_del_keys(conns, cids)
    }

    /// Match ready connections with accept waiters and expire waiters.
    // local
    // !caps: !actors
    fn ep_service(ep: QEp, ws: Vec<QPend>, keep: Vec<QPend>, now: i64) -> QEp {
        if ws.is_none() {
            qep_with_waiters(ep, reverse(keep))
        } else {
            let w = head(ws);
            let rd = qep_ready(ep);
            if (!rd.is_none()) {
                send(qpend_reply(w), acr_quic::QReply::QRConn(qpend_tag(w), head(rd)));
                ep_service(qep_with_ready(ep, tail(rd)), tail(ws), keep, now)
            } else if (qpend_deadline(w) <= now) {
                send(qpend_reply(w), acr_quic::QReply::QRConn(qpend_tag(w), None));
                ep_service(ep, tail(ws), keep, now)
            } else {
                ep_service(ep, tail(ws), cons(w, keep), now)
            }
        }
    }

    /// Force-kill every still-live server connection actor (their :DOWN notices drain qep-live).
    // local
    // !caps: !actors
    fn ep_kill_all(ps: Vec<Pid<QMsg>>) -> bool {
        if ps.is_none() {
            true
        } else {
            sup::exit_actor(head(ps), sym("kill"));
            ep_kill_all(tail(ps))
        }
    }

    /// Close every connection still routed by the endpoint.
    // local
    // !caps: !actors
    fn ep_close_all(ps: Vec<Pid<QMsg>>, seen: Vec<Pid<QMsg>>) -> bool {
        if ps.is_none() {
            true
        } else if al_truthy(&(member(head(ps), seen))) {
            ep_close_all(tail(ps), seen)
        } else {
            send(head(ps), acr_quic::QMsg::QClose(self_(), 0, 0, "listener closed"));
            ep_close_all(tail(ps), cons(head(ps), seen))
        }
    }

    /// Endpoint event loop (message arms re-read the clock after waking); after QStop it waits for every server connection actor to exit, force-killing
    /// lingering ones at each soft deadline (up to 10 rounds of 2 s), and closes the shared socket only
    /// once every connection actor and the reader confirmed their exit with :DOWN.
    // local
    // !caps: (!io !actors !fs-ro)
    fn ep_loop(ep: QEp, rd: Pid<QMsg>) -> Symbol {
        let now = sys_time_ns();
        let st = qep_stopping(ep);
        let dl = dl_min(pend_deadline(qep_waiters(ep), -1), (if st.is_none() { -1 } else { qpend_deadline(st) }));
        let ms = if (dl < 0) {
            60000
        } else {
            imax(0, imin(60000, al_wrap(al_div(al_wrap((al_wrap((dl - now)) + 999999)), 1000000))))
        };
        if ((!st.is_none()) &&
            ((qep_live(ep).len() == 0) || ((qpend_deadline(st) <= now) && (qep_kills(ep) >= 10)))) {
            let clean = (if (qep_live(ep).len() == 0) { stop_reader(rd, 10) } else { None });
            if al_truthy(&(clean)) {
                acr_net::acr_udp_close(qep_fd(ep));
            }
            ep_service(qep_with_ready(ep, None), qep_waiters(ep), None, al_wrap((now + 1000000000000000)));
            send(qpend_reply(st), acr_quic::QReply::QRBool(qpend_tag(st), clean));
            sym("stopped")
        } else if ((!st.is_none()) && (qpend_deadline(st) <= now)) {
            ep_kill_all(map_keys(qep_live(ep)));
            ep_loop(qep_with_kills(
                qep_with_stopping(ep, make_qpend(qpend_reply(st), qpend_tag(st), -1, deadline_after(now, 2000))),
                al_wrap((qep_kills(ep) + 1))
            ), rd)
        } else {
            let __xar_msg = recv_timeout(ms); // recv-match
            match __xar_msg {
                None => {
                    ep_loop(ep_service(ep, qep_waiters(ep), None, sys_time_ns()), rd)
                }
                Some(__xar_m) => {
                    if matches!(__xar_m, acr_quic::QMsg::QDgram(..)) {
                        let d = __xar_m.data;
                        let ip = __xar_m.ip;
                        let port = __xar_m.port;
                        ep_loop(ep_route(ep, d, ip, port), rd)
                    } else if matches!(__xar_m, acr_quic::QMsg::QDgrams(..)) {
                        let ds = __xar_m.items;
                        ep_loop(ep_route_batch(ep, ds), rd)
                    } else if matches!(__xar_m, acr_quic::QMsg::QConnUp(..)) {
                        let p = __xar_m.conn;
                        ep_loop(ep_service(qep_with_ready(ep, append(qep_ready(ep), vec![p])), qep_waiters(ep), None, sys_time_ns()), rd)
                    } else if matches!(__xar_m, acr_quic::QMsg::QConnDown(..)) {
                        let cids = __xar_m.cids;
                        ep_loop(qep_with_conns(ep, ep_forget(qep_conns(ep), cids)), rd)
                    } else if matches!(__xar_m, acr_quic::QMsg::QRegCids(..)) {
                        let p = __xar_m.conn;
                        let cids = __xar_m.cids;
                        ep_loop(if qep_live(ep).contains_key(p) {
                            qep_with_conns(ep, map_put_val(qep_conns(ep), cids, p))
                        } else {
                            ep
                        }, rd)
                    } else if (is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                        let p = head(tail(__xar_m));
                        ep_loop(ep_down(ep, p), rd)
                    } else if matches!(__xar_m, acr_quic::QMsg::QInfo(..)) {
                        let reply = __xar_m.reply;
                        let tag = __xar_m.tag;
                        send(reply, acr_quic::QReply::QRInt(tag, qep_live(ep).len()));
                        ep_loop(ep, rd)
                    } else if matches!(__xar_m, acr_quic::QMsg::QAccept(..)) {
                        let reply = __xar_m.reply;
                        let tag = __xar_m.tag;
                        let tmo = __xar_m.tmo;
                        let t1 = sys_time_ns();
                        ep_loop(ep_service(ep, append(qep_waiters(ep), vec![make_qpend(reply, tag, -1, deadline_after(t1, tmo))]), None, t1), rd)
                    } else if matches!(__xar_m, acr_quic::QMsg::QStop(..)) {
                        let reply = __xar_m.reply;
                        let tag = __xar_m.tag;
                        if (!qep_stopping(ep).is_none()) {
                            send(reply, acr_quic::QReply::QRBool(tag, None));
                            ep_loop(ep, rd)
                        } else {
                            ep_close_all(map_keys(qep_live(ep)), None);
                            ep_loop(qep_with_stopping(ep, make_qpend(reply, tag, -1, deadline_after(sys_time_ns(), 3000))), rd)
                        }
                    } else {
                        ep_loop(ep, rd)
                    }
                }
            }
        }
    }

    /// Endpoint actor entry: spawn the socket reader, then serve.
    // local
    // !caps: (!io !actors !fs-ro)
    fn ep_start(fd: i64, port: i64, cfg: QuicConfig, cipher_pref: i64, no_mig: bool) -> Symbol {
        let me = self_();
        let rd = spawn(
            (|| {
                reader_start(fd, me)
            }),
            None
        );
        monitor(rd);
        ep_loop(make_qep(fd, port, cfg, HashMap::new(), HashMap::new(), None, None, None, 0, cipher_pref, no_mig), rd)
    }

    /// Bind a UDP socket on host:port and start a QUIC listener with optional cipher preference and disable_active_migration.
    // local
    // !caps: (!io !actors !fs-ro)
    fn listen_opts(host: String, port: i64, cfg: QuicConfig, cipher_pref: i64, no_mig: bool) -> Option<QuicListener> {
        let b = acr_net::acr_udp_bind_opt(host, port);
        if b.is_none() {
            None
        } else {
            let fd = head(b);
            let p = tail(b);
            let pid = spawn(
                (|| {
                    ep_start(fd, p, cfg, cipher_pref, no_mig)
                }),
                None
            );
            make_quiclistener(pid, p, fd)
        }
    }

    /// Bind a UDP socket on host:port and start a QUIC listener with an optional cipher preference OR qc/kex-* bits.
    // !caps: (!io !actors !fs-ro)
    pub fn quic_listen_cipher(host: String, port: i64, cfg: QuicConfig, cipher_pref: i64) -> Option<QuicListener> {
        listen_opts(host, port, cfg, cipher_pref, None)
    }

    /// Bind a UDP socket on host:port and start a QUIC listener advertising disable_active_migration (0x0c).
    // !caps: (!io !actors !fs-ro)
    pub fn quic_listen_no_mig(host: String, port: i64, cfg: QuicConfig) -> Option<QuicListener> {
        listen_opts(host, port, cfg, 0, true)
    }

    /// Bind a UDP socket on host:port (port 0 picks an ephemeral port) and start a QUIC listener.
    // !caps: (!io !actors !fs-ro)
    pub fn quic_listen(host: String, port: i64, cfg: QuicConfig) -> Option<QuicListener> {
        quic_listen_cipher(host, port, cfg, 0)
    }

    /// Bound UDP port of a listener.
    pub fn quic_listener_port(l: QuicListener) -> i64 {
        quiclistener_port(l)
    }

    /// Ask the listener for the next established connection; the reply is (QRConn tag conn-or-nil).
    // !caps: !actors
    pub fn quic_accept_async(l: QuicListener, tag: i64, tmo: i64) -> bool {
        send(quiclistener_pid(l), acr_quic::QMsg::QAccept(self_(), tag, tmo))
    }

    /// Wait for a reply whose first field matches the request tag, or use the timeout result.
    // macro
    pub fn quic_await(tag: Val, wait: Val, reply: Val, result: Val, timed_out: Val) -> Val {
        vec![sym("recv-match"), vec![reply, sym(":when"), vec![sym("fx="), head(tail(reply)), tag], result], vec![vec![sym(":after"), wait], timed_out]]
    }

    /// Wait up to tmo ms for the next established server connection.
    // !caps: (!io !actors)
    pub fn quic_accept(l: QuicListener, tmo: i64) -> Option<QuicConn> {
        let tag = call_tag();
        quic_accept_async(l, tag, tmo);
        quic_await(tag, al_wrap((tmo + 5000)), acr_quic::QReply::QRConn(tg, p), (if al_truthy(&(pidp(p))) { make_quicconn(p, None) } else { None }), None)
    }

    /// Number of live server connection actors of a listener (handshaking, established or lingering),
    /// or -1 when the listener does not answer.
    // !caps: (!io !actors)
    pub fn quic_listener_conns(l: QuicListener) -> i64 {
        let tag = call_tag();
        send(quiclistener_pid(l), acr_quic::QMsg::QInfo(self_(), tag));
        quic_await(tag, 5000, acr_quic::QReply::QRInt(tg, v), v, -1)
    }

    /// Close every connection of the listener, stop it and release its socket; true only when every
    /// connection actor and the reader confirmed their exit before the socket was closed.
    // !caps: (!io !actors)
    pub fn quic_listener_close(l: QuicListener) -> bool {
        let tag = call_tag();
        send(quiclistener_pid(l), acr_quic::QMsg::QStop(self_(), tag));
        quic_await(tag, 60000, acr_quic::QReply::QRBool(tg, ok), ok, None)
    }

    /// Connect to host:port with an optional TLS 1.3 cipher preference (0, 0x1301 or 0x1303) OR qc/kex-* X25519MLKEM768 bits.
    // !caps: (!io !actors !fs-ro)
    pub fn quic_connect_cipher(host: String, port: i64, cfg: QuicConfig, tmo: i64, cipher_pref: i64) -> Option<QuicConn> {
        let ip = (if (host == "localhost") { "127.0.0.1" } else { host });
        let v6 = (bytes_find_byte(ip, 0, 58) >= 0);
        let b = acr_net::acr_udp_bind_opt((if al_truthy(&(v6)) { "::" } else { "0.0.0.0" }), 0);
        if b.is_none() {
            None
        } else {
            let fd = head(b);
            let seed = random_seed();
            let pid = spawn(
                (|| {
                    client_actor(fd, ip, port, cfg, seed, cipher_pref)
                }),
                None
            );
            let tag = call_tag();
            send(pid, acr_quic::QMsg::QWaitReady(self_(), tag, tmo));
            let ok = quic_await(tag, al_wrap((tmo + 5000)), acr_quic::QReply::QRBool(tg, ok), ok, None);
            if al_truthy(&(ok)) {
                make_quicconn(pid, true)
            } else {
                let ctag = call_tag();
                call_bool(make_quicconn(pid, true), acr_quic::QMsg::QClose(self_(), ctag, 0, "connect failed"), ctag, 3000);
                None
            }
        }
    }

    /// Connect to host:port (IP literal or "localhost") and complete the authenticated handshake.
    // !caps: (!io !actors !fs-ro)
    pub fn quic_connect(host: String, port: i64, cfg: QuicConfig, tmo: i64) -> Option<QuicConn> {
        quic_connect_cipher(host, port, cfg, tmo, 0)
    }

    /// Trigger RFC 9000 Section 9 active connection migration on a client connection (rebind UDP socket + PATH_CHALLENGE).
    // !caps: (!io !actors)
    pub fn quic_migrate(c: QuicConn) -> bool {
        let tag = call_tag();
        call_bool(c, acr_quic::QMsg::QMigrate(self_(), tag), tag, 10000)
    }

    /// Send a request and wait for its QRInt reply.
    // local
    // !caps: (!io !actors)
    fn call_int(c: QuicConn, msg: QMsg, tag: i64, wait: i64) -> i64 {
        send(quicconn_pid(c), msg);
        quic_await(tag, wait, acr_quic::QReply::QRInt(tg, v), v, -1)
    }

    /// Send a request and wait for its QRBool reply.
    // local
    // !caps: (!io !actors)
    fn call_bool(c: QuicConn, msg: QMsg, tag: i64, wait: i64) -> bool {
        send(quicconn_pid(c), msg);
        quic_await(tag, wait, acr_quic::QReply::QRBool(tg, v), v, None)
    }

    /// Open a bidirectional (bidi t) or unidirectional stream; returns its id or -1.
    // !caps: (!io !actors)
    pub fn quic_open_stream(c: QuicConn, bidi: bool) -> i64 {
        let tag = call_tag();
        call_int(c, acr_quic::QMsg::QOpen(self_(), tag, bidi), tag, 10000)
    }

    /// Queue data (and optionally FIN) on a stream; returns nil if the stream cannot send.
    // !caps: (!io !actors)
    pub fn quic_stream_send(c: QuicConn, sid: i64, data: String, fin: bool) -> bool {
        let tag = call_tag();
        call_bool(c, acr_quic::QMsg::QSend(self_(), tag, sid, data, fin), tag, 10000)
    }

    /// Receive available stream data: (data . fin), ("" . nil) on timeout, nil on reset/close/error.
    // !caps: (!io !actors)
    pub fn quic_stream_recv(c: QuicConn, sid: i64, tmo: i64) -> Option<(String, bool)> {
        let tag = call_tag();
        send(quicconn_pid(c), acr_quic::QMsg::QRecv(self_(), tag, sid, tmo));
        quic_await(tag, al_wrap((tmo + 5000)), acr_quic::QReply::QRData(tg, d, fin, ok), (if al_truthy(&(ok)) { cons(d, fin) } else { None }), None)
    }

    /// Abort sending on a stream with RESET_STREAM and an application error code.
    // !caps: (!io !actors)
    pub fn quic_stream_reset(c: QuicConn, sid: i64, code: i64) -> bool {
        let tag = call_tag();
        call_bool(c, acr_quic::QMsg::QReset(self_(), tag, sid, code), tag, 10000)
    }

    /// Ask for the next peer-initiated stream; the reply is (QRInt tag sid-or--1).
    // !caps: !actors
    pub fn quic_accept_stream_async(c: QuicConn, tag: i64, tmo: i64) -> bool {
        send(quicconn_pid(c), acr_quic::QMsg::QAcceptStream(self_(), tag, tmo))
    }

    /// Wait up to tmo ms for the next peer-initiated stream id, or -1.
    // !caps: (!io !actors)
    pub fn quic_accept_stream(c: QuicConn, tmo: i64) -> i64 {
        let tag = call_tag();
        call_int(c, acr_quic::QMsg::QAcceptStream(self_(), tag, tmo), tag, al_wrap((tmo + 5000)))
    }

    /// Gracefully close: wait (up to 2 s) for queued stream data to be acknowledged, then send an
    /// application CONNECTION_CLOSE with code and reason.
    // !caps: (!io !actors)
    pub fn quic_close(c: QuicConn, code: i64, reason: String) -> bool {
        let tag = call_tag();
        call_bool(c, acr_quic::QMsg::QClose(self_(), tag, code, reason), tag, 10000)
    }

    /// Snapshot of congestion, loss and close statistics, or nil if the connection actor is gone.
    // !caps: (!io !actors)
    pub fn quic_stats(c: QuicConn) -> Option<QuicStats> {
        let tag = call_tag();
        send(quicconn_pid(c), acr_quic::QMsg::QInfo(self_(), tag));
        quic_await(tag, 5000, acr_quic::QReply::QRInfo(tg, info), info, None)
    }

}

