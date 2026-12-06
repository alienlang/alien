// [Alien pure view (rust) | 119 fns, 9 structs | 2 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_quic_wire {
    // export: b1, be32, rd24, rd32, be-int, zeros, xor-bytes, ct-eq, imin, imax, hex-loop, unhex, hexc, vlq-ceiling, vlq-encode, vlq, vlq-size-at, vlq-ok, vlq-at, vlq-decode, vlqs, pn-bytes, enc-ack, max-stream-count, zero-run, stream-count-at, dec-ack-ranges, dec-lenbytes, pn-nonce, hp-mask, pad-min, reserved-set, qsent, make-qsent, qsent-pn, qsent-time, qsent-size, qsent-frames, chunktree, cktip, senttree, sntip, qstream, make-qstream, qstream-id, qstream-tx-buf, qstream-tx-off, qstream-tx-fin, qstream-tx-fin-sent, qstream-tx-max, qstream-tx-reset, qstream-rx-chunks, qstream-rx-off, qstream-rx-ready, qstream-rx-ready-len, qstream-rx-fin, qstream-rx-high, qstream-rx-max, qstream-rx-read, qstream-rx-reset, qstream-fin-delivered, qstream-with-tx-buf, qstream-with-tx-off, qstream-with-tx-fin, qstream-with-tx-fin-sent, qstream-with-tx-max, qstream-with-tx-reset, qstream-with-rx-chunks, qstream-with-rx-ready, qstream-with-rx-ready-len, qstream-with-rx-fin, qstream-with-rx-max, qstream-with-rx-read, qstream-with-rx-reset, qstream-with-fin-delivered, qcong, make-qcong, qcong-cwnd, qcong-ssthresh, qcong-bif, qcong-srtt, qcong-pto-count, qcong-probes, qcong-with-bif, qcong-with-pto-count, qcong-with-probes, qflow, make-qflow, qflow-peer-max-data, qflow-tx-data, qflow-rx-max-data, qflow-rx-data, qflow-rx-read, qflow-peer-sd-bl, qflow-peer-sd-br, qflow-peer-sd-uni, qflow-peer-max-bidi, qflow-peer-max-uni, qflow-next-bidi, qflow-next-uni, qflow-peer-bidi-count, qflow-peer-uni-count, qflow-our-max-bidi, qflow-our-max-uni, qflow-peer-bidi-closed, qflow-peer-uni-closed, qflow-with-peer-max-data, qflow-with-tx-data, qflow-with-rx-max-data, qflow-with-rx-data, qflow-with-rx-read, qflow-with-peer-max-bidi, qflow-with-peer-max-uni, qflow-with-next-bidi, qflow-with-next-uni, qflow-with-peer-bidi-count, qflow-with-peer-uni-count, qflow-with-our-max-bidi, qflow-with-our-max-uni, qflow-with-peer-bidi-closed, qflow-with-peer-uni-closed, qcnt, make-qcnt, qcnt-sent, qcnt-recv, qcnt-lost, qcnt-retx, qcnt-dropped, qcnt-app-elic, qcnt-with-sent, qcnt-with-recv, qcnt-with-lost, qcnt-with-retx, qcnt-with-dropped, qcnt-with-app-elic, qhs, make-qhs, qhs-priv, qhs-pub, qhs-random, qhs-transcript, qhs-hs-secret, qhs-c-hs, qhs-s-hs, qhs-peer-key, qhs-step, qhs-with-transcript, qhs-with-hs-secret, qhs-with-c-hs, qhs-with-s-hs, qhs-with-peer-key, qhs-with-step, new-stream, seed-bytes, random-seed, sent-bytes, take-ranges, ranges-add-loop, drop-ranges, ranges-has, rxins, rxins-chunks, rxins-off, rxins-data, rxins-ok, stream-chunk-cap, crypto-chunk-cap, ck-count, ck-bytes, reasm-insert, chunks-len, rev-onto, tp-int, tp-bytes, decode-tp, peer-tp-flow, hs-wrap, hs-secrets, ap-secrets, finished-mac, cv-content, alpn-bytes, sn-count, sn-tmax, sn-put, sn-get, sn-min, sn-drop-min, sn-del, sn-range-desc, sn-all, loss-delay, pto-period, rtt-update, cc-on-ack, cc-on-loss, acked-packets, lost-packets, loss-deadline-loop, dl-min, uni-sid, stream-sendable, drop-sid, max-path-resps, pn-sum, max-pkt, deadline-after, max-server-conns, dgram-dcid, call-tag

    use acr_tls as tls;

    /// Encode the low 8 bits of v as one byte.
    pub fn b1(v: i64) -> String {
        bytes_byte((v & 255))
    }

    /// Encode the low 16 bits of v big-endian.
    // local
    fn be16(v: i64) -> String {
        concat(b1((v >> 8)), b1(v))
    }

    /// Encode the low 24 bits of v big-endian (handshake message lengths).
    // local
    fn be24(v: i64) -> String {
        concat(b1((v >> 16)), b1((v >> 8)), b1(v))
    }

    /// Encode the low 32 bits of v big-endian.
    pub fn be32(v: i64) -> String {
        concat(be16((v >> 16)), be16(v))
    }

    /// Encode a non-negative fixnum as 8 big-endian bytes (AEAD nonce packet number).
    // local
    fn be64(v: i64) -> String {
        concat(be32((v >> 32)), be32(v))
    }

    /// Read a big-endian 24-bit integer at offset i.
    pub fn rd24(s: String, i: i64) -> i64 {
        (al_wrap((al_at(s, i) << 16)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | al_at(s, al_wrap((i + 2)))))
    }

    /// Read a big-endian 32-bit integer at offset i.
    pub fn rd32(s: String, i: i64) -> i64 {
        (al_wrap((rd24(s, i) << 8)) | al_at(s, al_wrap((i + 3))))
    }

    /// Fold a bounded big-endian byte span into an integer for packet numbers and varints.
    pub fn be_int(s: String, i: i64, end: i64, acc: i64) -> i64 {
        if (i >= end) {
            acc
        } else {
            be_int(s, al_wrap((i + 1)), end, (al_wrap((acc << 8)) | al_at(s, i)))
        }
    }

    /// Accumulate n copies of byte b into chunk list acc.
    // local
    fn rep_loop(n: i64, b: String, acc: Vec<String>) -> String {
        if (n <= 0) {
            bytes_concat(acc)
        } else {
            rep_loop(al_wrap((n - 1)), b, cons(b, acc))
        }
    }

    /// Build n zero bytes for padding, nonces and HKDF inputs.
    pub fn zeros(n: i64) -> String {
        if (n <= 0) {
            ""
        } else {
            zeros_pos(n)
        }
    }

    /// n > 0 zero bytes built from 8-byte chunks.
    // local
    fn zeros_pos(n: i64) -> String {
        rep_loop((n >> 3), bytes_u64(0), vec![(&bytes_u64(0)[0..(n & 7)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)])
    }

    /// XOR two byte strings over the length of a, building the result back to front.
    // local
    fn xor_loop(a: String, b: String, i: i64, acc: Vec<String>) -> String {
        if (i < 0) {
            bytes_concat(acc)
        } else {
            xor_loop(a, b, al_wrap((i - 1)), cons(b1((al_at(a, i) ^ al_at(b, i))), acc))
        }
    }

    /// XOR equal-length byte strings (nonce construction and header protection masks).
    pub fn xor_bytes(a: String, b: String) -> String {
        xor_loop(a, b, al_wrap((a.len() - 1)), None)
    }

    /// Accumulate byte differences so the comparison time depends only on the length.
    // local
    fn ct_eq_loop(a: String, b: String, i: i64, d: i64) -> bool {
        if (i >= a.len()) {
            (d == 0)
        } else {
            ct_eq_loop(a, b, al_wrap((i + 1)), (d | (al_at(a, i) ^ al_at(b, i))))
        }
    }

    /// Constant-time equality for Finished verification.
    pub fn ct_eq(a: String, b: String) -> bool {
        (if (a.len() == b.len()) { ct_eq_loop(a, b, 0, 0) } else { None })
    }

    /// Smaller of two fixnums.
    pub fn imin(a: i64, b: i64) -> i64 {
        if (a < b) {
            a
        } else {
            b
        }
    }

    /// Larger of two fixnums.
    pub fn imax(a: i64, b: i64) -> i64 {
        if (a > b) {
            a
        } else {
            b
        }
    }

    /// Lowercase hex digit for a nibble.
    // local
    fn hex_nib(v: i64) -> String {
        bytes_byte((if (v < 10) { al_wrap((48 + v)) } else { al_wrap((87 + v)) }))
    }

    /// Hex-encode s from the end so the chunk list comes out in order.
    pub fn hex_loop(s: String, i: i64, acc: Vec<String>) -> String {
        if (i < 0) {
            bytes_concat(acc)
        } else {
            hex_loop(s, al_wrap((i - 1)), cons(hex_nib((al_at(s, i) >> 4)), cons(hex_nib((al_at(s, i) & 15)), acc)))
        }
    }

    /// Decode one hex digit to 0..15, or -1 when invalid.
    // local
    fn unhex_val(c: i64) -> i64 {
        if ((c >= 48) && (c <= 57)) {
            al_wrap((c - 48))
        } else if ((c >= 97) && (c <= 102)) {
            al_wrap((c - 87))
        } else if ((c >= 65) && (c <= 70)) {
            al_wrap((c - 55))
        } else {
            -1
        }
    }

    /// Decode hex pairs from offset i, failing on any invalid digit.
    // local
    fn unhex_loop(s: String, i: i64, acc: Vec<String>) -> Option<String> {
        if (i >= s.len()) {
            bytes_concat(reverse(acc))
        } else {
            let h = unhex_val(al_at(s, i));
            let l = unhex_val(al_at(s, al_wrap((i + 1))));
            if ((h < 0) || (l < 0)) {
                None
            } else {
                unhex_loop(s, al_wrap((i + 2)), cons(b1((al_wrap((h << 4)) | l)), acc))
            }
        }
    }

    /// Decode a hex string to bytes, or nil for odd length or invalid digits.
    pub fn unhex(s: String) -> Option<String> {
        if ((s.len() & 1) == 1) {
            None
        } else {
            unhex_loop(s, 0, None)
        }
    }

    /// Decode a trusted constant hex string, failing loudly on a typo.
    pub fn hexc(s: String) -> String {
        let r = unhex(s);
        if r.is_none() {
            panic!("{}", "acr_quic: bad hex constant");
        } else {
            r
        }
    }

    /// Largest varint this implementation represents (fixnum ceiling 2^60-1, below the RFC's 2^62-1).
    pub fn vlq_ceiling() -> i64 {
        1152921504606846975
    }

    /// Minimal varint encoding of v, or nil when v is negative or above the fixnum ceiling.
    pub fn vlq_encode(v: i64) -> Option<String> {
        if ((v < 0) || (v > vlq_ceiling())) {
            None
        } else if (v < 64) {
            b1(v)
        } else if (v < 16384) {
            be16((v | 16384))
        } else if (v < 1073741824) {
            be32((v | 2147483648))
        } else {
            concat(be32(((v >> 32) | 3221225472)), be32(v))
        }
    }

    /// Encode a varint the implementation produced itself; an out-of-range value is a bug.
    pub fn vlq(v: i64) -> String {
        let e = vlq_encode(v);
        if e.is_none() {
            panic!("{}", "acr_quic: varint out of range");
        } else {
            e
        }
    }

    /// Encoded size announced by the two high bits of the first byte.
    pub fn vlq_size_at(s: String, off: i64) -> i64 {
        al_wrap((1 << ((al_at(s, off) >> 6) & 63)))
    }

    /// True when a complete varint fits before end and its value stays within the fixnum ceiling.
    pub fn vlq_ok(s: String, off: i64, end: i64) -> bool {
        (
            (off >= 0) &&
            (
                (off < end) &&
                (
                    (al_wrap((off + vlq_size_at(s, off))) <= end) &&
                    ((al_at(s, off) < 192) || ((al_at(s, off) & 63) < 16))
                )
            )
        )
    }

    /// Value of the varint at off (caller has checked vlq-ok).
    pub fn vlq_at(s: String, off: i64) -> i64 {
        be_int(s, al_wrap((off + 1)), al_wrap((off + vlq_size_at(s, off))), (al_at(s, off) & 63))
    }

    /// Decode a varint at off as (value . next-offset), or nil when truncated or overflowing.
    pub fn vlq_decode(s: String, off: i64) -> Option<(i64, i64)> {
        if al_truthy(&(vlq_ok(s, off, s.len()))) {
            cons(vlq_at(s, off), al_wrap((off + vlq_size_at(s, off))))
        } else {
            None
        }
    }

    /// Read n consecutive varints before end as (values . next-offset), or nil when malformed.
    pub fn vlqs(s: String, off: i64, end: i64, n: i64, acc: Vec<i64>) -> Option<(Vec<i64>, i64)> {
        if (n <= 0) {
            cons(reverse(acc), off)
        } else if al_truthy(&(vlq_ok(s, off, end))) {
            vlqs(s, al_wrap((off + vlq_size_at(s, off))), end, al_wrap((n - 1)), cons(vlq_at(s, off), acc))
        } else {
            None
        }
    }

    /// Low n bytes of pn, big-endian.
    pub fn pn_bytes(pn: i64, n: i64) -> String {
        (&be32(pn)[al_wrap((4 - n))..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }

    /// Encode the additional ACK ranges as gap/length varint pairs after the first range.
    // local
    fn enc_ack_ranges(prev_lo: i64, rs: Vec<(i64, i64)>, acc: Vec<String>) -> String {
        if rs.is_none() {
            bytes_concat(reverse(acc))
        } else {
            let hi = head(head(rs));
            let lo = tail(head(rs));
            enc_ack_ranges(lo, tail(rs), cons(concat(vlq(al_wrap((al_wrap((prev_lo - hi)) - 2))), vlq(al_wrap((hi - lo)))), acc))
        }
    }

    /// Encode an ACK frame (type 0x02) from descending ranges.
    pub fn enc_ack(delay: i64, rs: Vec<(i64, i64)>) -> String {
        let hi = head(head(rs));
        let lo = tail(head(rs));
        concat(b1(2), vlq(hi), vlq(delay), vlq(al_wrap((rs.len() - 1))), vlq(al_wrap((hi - lo))), enc_ack_ranges(lo, tail(rs), None))
    }

    /// Largest stream count we open or grant (index n has ID 4n+3, so more would pass the fixnum ceiling 2^60-1);
    /// received counts up to the RFC 9000 maximum 2^60 are legal and are clamped to it.
    pub fn max_stream_count() -> i64 {
        288230376151711744
    }

    /// Count a run of zero bytes (consecutive PADDING frames).
    pub fn zero_run(s: String, i: i64, end: i64) -> i64 {
        if ((i < end) && (al_at(s, i) == 0)) {
            zero_run(s, al_wrap((i + 1)), end)
        } else {
            i
        }
    }

    /// Stream count at off as (count . next-offset), nil when truncated or above the RFC 9000 maximum 2^60 (Sections
    /// 4.6, 18.2, 19.11, 19.14); 2^60's only encoding (d0 00 .. 00) exceeds the fixnum ceiling and reads as 2^60-1.
    pub fn stream_count_at(s: String, off: i64, end: i64) -> Option<(i64, i64)> {
        if al_truthy(&(vlq_ok(s, off, end))) {
            cons(vlq_at(s, off), al_wrap((off + vlq_size_at(s, off))))
        } else if ((off >= 0) &&
            (al_wrap((off + 8)) <= end) &&
            (al_at(s, off) == 208) &&
            (zero_run(s, al_wrap((off + 1)), al_wrap((off + 8))) == al_wrap((off + 8)))) {
            cons(vlq_ceiling(), al_wrap((off + 8)))
        } else {
            None
        }
    }

    /// Decode additional ACK ranges, rejecting any that would go below packet number zero.
    pub fn dec_ack_ranges(s: String, p: i64, end: i64, n: i64, prev_lo: i64, acc: Vec<(i64, i64)>) -> Option<(Vec<(i64, i64)>, i64)> {
        if (n <= 0) {
            cons(reverse(acc), p)
        } else {
            let r = vlqs(s, p, end, 2, None);
            if r.is_none() {
                None
            } else {
                let gap = nth(0, head(r));
                let rl = nth(1, head(r));
                if ((gap < 0) || (prev_lo < 2) || (gap > al_wrap((prev_lo - 2)))) {
                    None
                } else {
                    let hi = al_wrap((al_wrap((prev_lo - gap)) - 2));
                    if ((rl < 0) || (rl > hi)) {
                        None
                    } else {
                        dec_ack_ranges(s, tail(r), end, al_wrap((n - 1)), al_wrap((hi - rl)), cons(cons(hi, al_wrap((hi - rl))), acc))
                    }
                }
            }
        }
    }

    /// Decode a varint length followed by that many bytes as (bytes . next), or nil.
    pub fn dec_lenbytes(s: String, p: i64, end: i64) -> Option<(String, i64)> {
        if (!(al_truthy(&(vlq_ok(s, p, end))))) {
            None
        } else {
            let n = vlq_at(s, p);
            let q = al_wrap((p + vlq_size_at(s, p)));
            if ((n < 0) || (n > al_wrap((end - q)))) {
                None
            } else {
                cons(
                    (&s[q..al_wrap((q + n))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    al_wrap((q + n))
                )
            }
        }
    }

    /// Per-packet AEAD nonce: the IV XORed with the left-padded packet number.
    pub fn pn_nonce(iv: String, pn: i64) -> String {
        xor_bytes(iv, concat(zeros(4), be64(pn)))
    }

    /// ChaCha20 header protection mask (RFC 9001 Section 5.4.4): counter and nonce come from the sample.
    pub fn hp_mask(hp: String, sample: String) -> String {
        (&(tls::chacha20_block(
            hp,
            bytes_u32_at(sample, 0),
            (&sample[4..16] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        ))[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }

    /// Append zero bytes (PADDING frames) until payload has at least n bytes.
    pub fn pad_min(payload: String, n: i64) -> String {
        if (payload.len() >= n) {
            payload
        } else {
            concat(payload, zeros(al_wrap((n - payload.len()))))
        }
    }

    /// True when the reserved bits of an unmasked first byte are set (long 0x0c, short 0x18).
    pub fn reserved_set(long: bool, b0: i64) -> bool {
        (!((b0 & (if al_truthy(&(long)) { 12 } else { 24 })) == 0))
    }

    /// One sent ack-eliciting packet awaiting acknowledgement.
    pub struct QSent<F> {
        pub pn: i64,
        pub time: i64,
        pub size: i64,
        pub frames: Vec<F>,
    }

    pub fn make_qsent<F>(pn: i64, time: i64, size: i64, frames: Vec<F>) -> QSent<F> {
        QSent { pn, time, size, frames }
    }

    /// Out-of-order reassembly chunks of one CRYPTO or STREAM receive side, ordered by start offset: an AVL
    /// tree whose nodes cache their height and chunk count (CkTip is the empty tree).
    #[derive(Debug, Clone, PartialEq)]
    pub enum ChunkTree {
        CkTip,
        CkNode(Box<ChunkTree>, i64, String, Box<ChunkTree>, i64, i64),
    }

    /// In-flight packets of one packet number space, ordered by packet number: an AVL tree whose nodes cache
    /// their height, packet count and latest send time (SnTip is the empty tree).
    #[derive(Debug, Clone, PartialEq)]
    pub enum SentTree<F> {
        SnTip,
        SnNode(Box<SentTree<F>>, QSent<F>, Box<SentTree<F>>, i64, i64, i64),
    }

    /// One stream: send buffer/offset/FIN/peer limit/reset, and receive reassembly, readable queue
    /// (reversed), final size, highest offset, advertised limit, bytes read and reset code.
    pub struct QStream {
        pub id: i64,
        pub tx_buf: String,
        pub tx_off: i64,
        pub tx_fin: bool,
        pub tx_fin_sent: bool,
        pub tx_max: i64,
        pub tx_reset: bool,
        pub rx_chunks: ChunkTree,
        pub rx_off: i64,
        pub rx_ready: Vec<String>,
        pub rx_ready_len: i64,
        pub rx_fin: i64,
        pub rx_high: i64,
        pub rx_max: i64,
        pub rx_read: i64,
        pub rx_reset: i64,
        pub fin_delivered: bool,
    }

    pub fn make_qstream(id: i64, tx_buf: String, tx_off: i64, tx_fin: bool, tx_fin_sent: bool, tx_max: i64, tx_reset: bool, rx_chunks: ChunkTree, rx_off: i64, rx_ready: Vec<String>, rx_ready_len: i64, rx_fin: i64, rx_high: i64, rx_max: i64, rx_read: i64, rx_reset: i64, fin_delivered: bool) -> QStream {
        QStream { id, tx_buf, tx_off, tx_fin, tx_fin_sent, tx_max, tx_reset, rx_chunks, rx_off, rx_ready, rx_ready_len, rx_fin, rx_high, rx_max, rx_read, rx_reset, fin_delivered }
    }

    /// RFC 9002 congestion and RTT state (nanoseconds).
    pub struct QCong {
        pub cwnd: i64,
        pub ssthresh: i64,
        pub bif: i64,
        pub recovery: i64,
        pub srtt: i64,
        pub rttvar: i64,
        pub latest: i64,
        pub pto_count: i64,
        pub probes: i64,
    }

    pub fn make_qcong(cwnd: i64, ssthresh: i64, bif: i64, recovery: i64, srtt: i64, rttvar: i64, latest: i64, pto_count: i64, probes: i64) -> QCong {
        QCong { cwnd, ssthresh, bif, recovery, srtt, rttvar, latest, pto_count, probes }
    }

    /// Connection flow control and stream accounting.
    pub struct QFlow {
        pub peer_max_data: i64,
        pub tx_data: i64,
        pub rx_max_data: i64,
        pub rx_data: i64,
        pub rx_read: i64,
        pub peer_sd_bl: i64,
        pub peer_sd_br: i64,
        pub peer_sd_uni: i64,
        pub peer_max_bidi: i64,
        pub peer_max_uni: i64,
        pub next_bidi: i64,
        pub next_uni: i64,
        pub peer_bidi_count: i64,
        pub peer_uni_count: i64,
        pub our_max_bidi: i64,
        pub our_max_uni: i64,
        pub peer_bidi_closed: i64,
        pub peer_uni_closed: i64,
    }

    pub fn make_qflow(peer_max_data: i64, tx_data: i64, rx_max_data: i64, rx_data: i64, rx_read: i64, peer_sd_bl: i64, peer_sd_br: i64, peer_sd_uni: i64, peer_max_bidi: i64, peer_max_uni: i64, next_bidi: i64, next_uni: i64, peer_bidi_count: i64, peer_uni_count: i64, our_max_bidi: i64, our_max_uni: i64, peer_bidi_closed: i64, peer_uni_closed: i64) -> QFlow {
        QFlow { peer_max_data, tx_data, rx_max_data, rx_data, rx_read, peer_sd_bl, peer_sd_br, peer_sd_uni, peer_max_bidi, peer_max_uni, next_bidi, next_uni, peer_bidi_count, peer_uni_count, our_max_bidi, our_max_uni, peer_bidi_closed, peer_uni_closed }
    }

    /// Packet counters.
    pub struct QCnt {
        pub sent: i64,
        pub recv: i64,
        pub lost: i64,
        pub retx: i64,
        pub dropped: i64,
        pub app_elic: i64,
    }

    pub fn make_qcnt(sent: i64, recv: i64, lost: i64, retx: i64, dropped: i64, app_elic: i64) -> QCnt {
        QCnt { sent, recv, lost, retx, dropped, app_elic }
    }

    /// Handshake secrets and progress (client steps 0..5, server steps 10..12).
    pub struct QHs {
        pub priv_: String,
        pub pub_: String,
        pub random: String,
        pub transcript: String,
        pub hs_secret: String,
        pub c_hs: String,
        pub s_hs: String,
        pub peer_key: String,
        pub step: i64,
    }

    pub fn make_qhs(priv_: String, pub_: String, random: String, transcript: String, hs_secret: String, c_hs: String, s_hs: String, peer_key: String, step: i64) -> QHs {
        QHs { priv_, pub_, random, transcript, hs_secret, c_hs, s_hs, peer_key, step }
    }

    /// Fresh stream with the given send and receive limits.
    pub fn new_stream(sid: i64, tx_max: i64, rx_max: i64) -> QStream {
        make_qstream(
            sid,
            "",
            0,
            None,
            None,
            tx_max,
            None,
            acr_quic_wire::ChunkTree::CkTip,
            0,
            None,
            0,
            -1,
            0,
            rx_max,
            0,
            -1,
            None
        )
    }

    /// Derive 32 independent bytes for purpose label from a connection seed.
    pub fn seed_bytes(seed: String, label: String) -> String {
        hmac_sha256(seed, label)
    }

    /// 32-byte seed from three kernel CSPRNG UUIDs.
    // !caps: !fs-ro
    pub fn random_seed() -> String {
        sha256(concat(read_file("/proc/sys/kernel/random/uuid"), read_file("/proc/sys/kernel/random/uuid"), read_file("/proc/sys/kernel/random/uuid")))
    }

    /// Sum the in-flight bytes of sent packets.
    pub fn sent_bytes<F>(ps: Vec<QSent<F>>, acc: i64) -> i64 {
        if ps.is_none() {
            acc
        } else {
            sent_bytes(tail(ps), al_wrap((acc + qsent_size(head(ps)))))
        }
    }

    /// Keep at most n leading ranges.
    pub fn take_ranges(rs: Vec<(i64, i64)>, n: i64, acc: Vec<(i64, i64)>) -> Vec<(i64, i64)> {
        if (rs.is_none() || (n <= 0)) {
            reverse(acc)
        } else {
            take_ranges(tail(rs), al_wrap((n - 1)), cons(head(rs), acc))
        }
    }

    /// Insert pn into descending disjoint ranges, merging neighbours; prefix holds ranges already passed.
    pub fn ranges_add_loop(rs: Vec<(i64, i64)>, pn: i64, prefix: Vec<(i64, i64)>) -> Vec<(i64, i64)> {
        if rs.is_none() {
            append(reverse(prefix), vec![cons(pn, pn)])
        } else {
            let hi = head(head(rs));
            let lo = tail(head(rs));
            if (pn > al_wrap((hi + 1))) {
                append(reverse(prefix), cons(cons(pn, pn), rs))
            } else if (pn == al_wrap((hi + 1))) {
                append(reverse(prefix), cons(cons(pn, lo), tail(rs)))
            } else if (pn >= lo) {
                append(reverse(prefix), rs)
            } else if (pn == al_wrap((lo - 1))) {
                let rest = tail(rs);
                if ((!rest.is_none()) && (head(head(rest)) == al_wrap((pn - 1)))) {
                    append(reverse(prefix), cons(cons(hi, tail(head(rest))), tail(rest)))
                } else {
                    append(reverse(prefix), cons(cons(hi, pn), rest))
                }
            } else {
                ranges_add_loop(tail(rs), pn, cons(head(rs), prefix))
            }
        }
    }

    /// Ranges after the first n (the ones take-ranges drops).
    pub fn drop_ranges(rs: Vec<(i64, i64)>, n: i64) -> Vec<(i64, i64)> {
        if (rs.is_none() || (n <= 0)) {
            rs
        } else {
            drop_ranges(tail(rs), al_wrap((n - 1)))
        }
    }

    /// True when pn was already received (duplicate suppression).
    pub fn ranges_has(rs: Vec<(i64, i64)>, pn: i64) -> bool {
        if rs.is_none() {
            None
        } else if ((pn <= head(head(rs))) && (pn >= tail(head(rs)))) {
            true
        } else {
            ranges_has(tail(rs), pn)
        }
    }

    /// True when pn lies in one of the acknowledged ranges.
    // local
    fn in_ranges(rs: Vec<(i64, i64)>, pn: i64) -> bool {
        ranges_has(rs, pn)
    }

    /// Reassembly outcome: remaining out-of-order chunks (disjoint, all above off), new contiguous offset,
    /// newly contiguous data, and ok nil when the insert would exceed the chunk-count cap.
    pub struct RxIns {
        pub chunks: ChunkTree,
        pub off: i64,
        pub data: Vec<String>,
        pub ok: bool,
    }

    pub fn make_rxins(chunks: ChunkTree, off: i64, data: Vec<String>, ok: bool) -> RxIns {
        RxIns { chunks, off, data, ok }
    }

    /// Most out-of-order chunks buffered per stream (legitimate 1000-byte framing of a 256 KiB window
    /// needs about 262).
    pub fn stream_chunk_cap() -> i64 {
        1024
    }

    /// Most out-of-order CRYPTO chunks buffered per packet number space (a 64 KiB window of 900-byte
    /// frames needs about 73).
    pub fn crypto_chunk_cap() -> i64 {
        256
    }

    /// Height of a chunk tree (0 when empty).
    // local
    fn ck_height(ck: ChunkTree) -> i64 {
        match ck {
            acr_quic_wire::ChunkTree::CkNode(_, _, _, _, h, _) => {
                h
            }
            _ => {
                0
            }
        }
    }

    /// Number of chunks in a chunk tree, cached in every node so the chunk-cap check is O(1).
    pub fn ck_count(ck: ChunkTree) -> i64 {
        match ck {
            acr_quic_wire::ChunkTree::CkNode(_, _, _, _, _, n) => {
                n
            }
            _ => {
                0
            }
        }
    }

    /// Node over two subtrees with its cached height and chunk count.
    // local
    fn ck_node(l: ChunkTree, k: i64, v: String, r: ChunkTree) -> ChunkTree {
        acr_quic_wire::ChunkTree::CkNode(
            Box::new(l),
            k,
            v,
            Box::new(r),
            al_wrap((1 + imax(ck_height(l), ck_height(r)))),
            al_wrap((1 + al_wrap((ck_count(l) + ck_count(r)))))
        )
    }

    /// Node over subtrees whose heights differ by at most 2, rotated back into AVL balance.
    // local
    fn ck_balance(l: ChunkTree, k: i64, v: String, r: ChunkTree) -> ChunkTree {
        let hl = ck_height(l);
        let hr = ck_height(r);
        if (hl > al_wrap((hr + 1))) {
            match l {
                acr_quic_wire::ChunkTree::CkNode(ll, lk, lv, lr, _, _) => {
                    if (ck_height(ll) >= ck_height(lr)) {
                        ck_node(ll, lk, lv, ck_node(lr, k, v, r))
                    } else {
                        match lr {
                            acr_quic_wire::ChunkTree::CkNode(ml, mk, mv, mr, _, _) => {
                                ck_node(ck_node(ll, lk, lv, ml), mk, mv, ck_node(mr, k, v, r))
                            }
                            _ => {
                                ck_node(l, k, v, r)
                            }
                        }
                    }
                }
                _ => {
                    ck_node(l, k, v, r)
                }
            }
        } else if (hr > al_wrap((hl + 1))) {
            match r {
                acr_quic_wire::ChunkTree::CkNode(rl, rk, rv, rr, _, _) => {
                    if (ck_height(rr) >= ck_height(rl)) {
                        ck_node(ck_node(l, k, v, rl), rk, rv, rr)
                    } else {
                        match rl {
                            acr_quic_wire::ChunkTree::CkNode(ml, mk, mv, mr, _, _) => {
                                ck_node(ck_node(l, k, v, ml), mk, mv, ck_node(mr, rk, rv, rr))
                            }
                            _ => {
                                ck_node(l, k, v, r)
                            }
                        }
                    }
                }
                _ => {
                    ck_node(l, k, v, r)
                }
            }
        } else {
            ck_node(l, k, v, r)
        }
    }

    /// Insert the chunk v starting at k (replacing a chunk with an equal start).
    // local
    fn ck_put(ck: ChunkTree, k: i64, v: String) -> ChunkTree {
        match ck {
            acr_quic_wire::ChunkTree::CkNode(l, k0, v0, r, _, _) => {
                if (k < k0) {
                    ck_balance(ck_put(l, k, v), k0, v0, r)
                } else if (k > k0) {
                    ck_balance(l, k0, v0, ck_put(r, k, v))
                } else {
                    ck_node(l, k, v, r)
                }
            }
            _ => {
                ck_node(acr_quic_wire::ChunkTree::CkTip, k, v, acr_quic_wire::ChunkTree::CkTip)
            }
        }
    }

    /// Lowest chunk as (start . data), or nil when the tree is empty.
    // local
    fn ck_min(ck: ChunkTree) -> Option<(i64, String)> {
        match ck {
            acr_quic_wire::ChunkTree::CkNode(l, k, v, _, _, _) => {
                if (ck_count(l) == 0) {
                    cons(k, v)
                } else {
                    ck_min(l)
                }
            }
            _ => {
                None
            }
        }
    }

    /// Tree without its lowest chunk.
    // local
    fn ck_drop_min(ck: ChunkTree) -> ChunkTree {
        match ck {
            acr_quic_wire::ChunkTree::CkNode(l, k, v, r, _, _) => {
                if (ck_count(l) == 0) {
                    r
                } else {
                    ck_balance(ck_drop_min(l), k, v, r)
                }
            }
            _ => {
                ck
            }
        }
    }

    /// Chunk with the greatest start at or below x as (start . data), else best.
    // local
    fn ck_floor(ck: ChunkTree, x: i64, best: Option<(i64, String)>) -> Option<(i64, String)> {
        match ck {
            acr_quic_wire::ChunkTree::CkNode(l, k, v, r, _, _) => {
                if (k == x) {
                    cons(k, v)
                } else if (k < x) {
                    ck_floor(r, x, cons(k, v))
                } else {
                    ck_floor(l, x, best)
                }
            }
            _ => {
                best
            }
        }
    }

    /// Chunks starting in [lo, hi) as (start . data) in ascending start order, prepended to acc.
    // local
    fn ck_range(ck: ChunkTree, lo: i64, hi: i64, acc: Vec<(i64, String)>) -> Vec<(i64, String)> {
        match ck {
            acr_quic_wire::ChunkTree::CkNode(l, k, v, r, _, _) => {
                let acc1 = (if (al_wrap((k + 1)) < hi) { ck_range(r, lo, hi, acc) } else { acc });
                let acc2 = (if ((k >= lo) && (k < hi)) { cons(cons(k, v), acc1) } else { acc1 });
                if (k > lo) {
                    ck_range(l, lo, hi, acc2)
                } else {
                    acc2
                }
            }
            _ => {
                acc
            }
        }
    }

    /// Total bytes buffered in a chunk tree.
    pub fn ck_bytes(ck: ChunkTree) -> i64 {
        match ck {
            acr_quic_wire::ChunkTree::CkNode(l, _, v, r, _, _) => {
                al_wrap((v.len() + al_wrap((ck_bytes(l) + ck_bytes(r)))))
            }
            _ => {
                0
            }
        }
    }

    /// Maximal sub-ranges of d (placed at off, ending at end) that the ascending buffered chunks cs leave
    /// uncovered from a onward, prepended to acc.
    // local
    fn gap_pieces(d: String, off: i64, end: i64, a: i64, cs: Vec<(i64, String)>, acc: Vec<(i64, String)>) -> Vec<(i64, String)> {
        if cs.is_none() {
            if (a < end) {
                cons(
                    cons(
                        a,
                        (&d[al_wrap((a - off))..al_wrap((end - off))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    ),
                    acc
                )
            } else {
                acc
            }
        } else {
            let k = head(head(cs));
            let acc1 = if (a < k) {
                cons(
                    cons(
                        a,
                        (&d[al_wrap((a - off))..al_wrap((k - off))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    ),
                    acc
                )
            } else {
                acc
            };
            gap_pieces(d, off, end, imax(a, al_wrap((k + tail(head(cs)).len()))), tail(cs), acc1)
        }
    }

    /// Pieces of d at off that no buffered chunk covers yet. Only the chunk starting at or below off and the
    /// chunks starting inside the frame can overlap it, so this costs O(log n) plus the overlapped chunks.
    // local
    fn uncovered_pieces(ck: ChunkTree, off: i64, d: String) -> Vec<(i64, String)> {
        let end = al_wrap((off + d.len()));
        let p = ck_floor(ck, off, None);
        let a = (if p.is_none() { off } else { imax(off, al_wrap((head(p) + tail(p).len()))) });
        gap_pieces(d, off, end, a, ck_range(ck, al_wrap((off + 1)), end, None), None)
    }

    /// Store disjoint pieces in the chunk tree.
    // local
    fn put_pieces(ck: ChunkTree, ps: Vec<(i64, String)>) -> ChunkTree {
        if ps.is_none() {
            ck
        } else {
            put_pieces(ck_put(ck, head(head(ps)), tail(head(ps))), tail(ps))
        }
    }

    /// Drop buffered chunks that start below end (newly covered by contiguous data), lowest first, returning
    /// (chunks . tail) where tail is the part of the one chunk that may straddle end.
    // local
    fn absorb(ck: ChunkTree, end: i64, tail_2: String) -> (ChunkTree, String) {
        let m = ck_min(ck);
        if m.is_none() {
            cons(ck, tail_2)
        } else {
            let k = head(m);
            let x = tail(m);
            if (k >= end) {
                cons(ck, tail_2)
            } else {
                absorb(ck_drop_min(ck), end, if (al_wrap((k + x.len())) > end) {
                    (&x[al_wrap((end - k))..x.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    tail_2
                })
            }
        }
    }

    /// Pull buffered chunks that start exactly at the contiguous offset rxo (chunks are disjoint and above rxo).
    // local
    fn reasm_drain(ck: ChunkTree, rxo: i64, acc: Vec<String>) -> RxIns {
        let m = ck_min(ck);
        if m.is_none() {
            make_rxins(ck, rxo, reverse(acc), true)
        } else if (!(head(m) == rxo)) {
            make_rxins(ck, rxo, reverse(acc), true)
        } else {
            reasm_drain(ck_drop_min(ck), al_wrap((rxo + tail(m).len())), cons(tail(m), acc))
        }
    }

    /// Insert data at off into a reassembly buffer whose contiguous prefix ends at rxo. Overlaps are
    /// trimmed on insert so buffered bytes never exceed the receive window, and at most cap chunks are
    /// held (ok nil when an insert would exceed it); empty data is a no-op so it never replaces a
    /// buffered chunk or spends the chunk cap. The ordered chunk tree keeps every frame, duplicates
    /// included, at O(log n) plus the chunks it overlaps, never a pass over every buffered chunk.
    pub fn reasm_insert(chunks: ChunkTree, rxo: i64, off: i64, d: String, cap: i64) -> RxIns {
        let end = al_wrap((off + d.len()));
        if ((d.len() == 0) || (end <= rxo)) {
            make_rxins(chunks, rxo, None, true)
        } else if (off <= rxo) {
            let head_2 = (&d[al_wrap((rxo - off))..d.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let ab = absorb(chunks, end, "");
            let first = (if (tail(ab).len() == 0) { vec![head_2] } else { vec![tail(ab), head_2] });
            reasm_drain(head(ab), al_wrap((end + tail(ab).len())), first)
        } else {
            let ps = uncovered_pieces(chunks, off, d);
            if ps.is_none() {
                make_rxins(chunks, rxo, None, true)
            } else if (al_wrap((ck_count(chunks) + ps.len())) > cap) {
                make_rxins(chunks, rxo, None, None)
            } else {
                make_rxins(put_pieces(chunks, ps), rxo, None, true)
            }
        }
    }

    /// Total length of byte chunks.
    pub fn chunks_len(xs: Vec<String>, acc: i64) -> i64 {
        if xs.is_none() {
            acc
        } else {
            chunks_len(tail(xs), al_wrap((acc + head(xs).len())))
        }
    }

    /// Prepend xs onto acc in reverse (pushes in-order chunks onto a reversed queue).
    pub fn rev_onto(xs: Vec<String>, acc: Vec<String>) -> Vec<String> {
        if xs.is_none() {
            acc
        } else {
            rev_onto(tail(xs), cons(head(xs), acc))
        }
    }

    /// Encode one integer transport parameter.
    pub fn tp_int(id: i64, v: i64) -> String {
        let e = vlq(v);
        concat(vlq(id), vlq(e.len()), e)
    }

    /// Encode one byte-string transport parameter.
    pub fn tp_bytes(id: i64, b: String) -> String {
        concat(vlq(id), vlq(b.len()), b)
    }

    /// Decode transport parameters into id -> raw value, rejecting duplicates and truncation.
    pub fn decode_tp(s: String, off: i64, acc: HashMap<i64, String>) -> Option<HashMap<i64, String>> {
        if (off >= s.len()) {
            acc
        } else if (!(al_truthy(&(vlq_ok(s, off, s.len()))))) {
            None
        } else {
            let id = vlq_at(s, off);
            let rs = dec_lenbytes(s, al_wrap((off + vlq_size_at(s, off))), s.len());
            if (rs.is_none() || acc.contains_key(id)) {
                None
            } else {
                decode_tp(s, tail(rs), map_put(acc, id, head(rs)))
            }
        }
    }

    /// Integer transport parameter id, dflt when absent, or -1 when malformed.
    // local
    fn tp_get(m: HashMap<i64, String>, id: i64, dflt: i64) -> i64 {
        if (!m.contains_key(id)) {
            dflt
        } else {
            let raw = m.get(id);
            let r = vlq_decode(raw, 0);
            if ((!r.is_none()) && (tail(r) == raw.len())) {
                head(r)
            } else {
                -1
            }
        }
    }

    /// Stream-count transport parameter (initial_max_streams_bidi/uni) clamped to max-stream-count, dflt when
    /// absent, or -1 when malformed or above the RFC 9000 Section 18.2 maximum 2^60.
    // local
    fn tp_stream_count(m: HashMap<i64, String>, id: i64, dflt: i64) -> i64 {
        if (!m.contains_key(id)) {
            dflt
        } else {
            let raw = m.get(id);
            let r = stream_count_at(raw, 0, raw.len());
            if ((!r.is_none()) && (tail(r) == raw.len())) {
                imin(head(r), max_stream_count())
            } else {
                -1
            }
        }
    }

    /// Authenticate the peer's transport parameters (RFC 9000 Sections 7.3, 18.2) and fold its limits into fl,
    /// or nil on any violation: a client must not send server-only parameters (0x00, 0x02, 0x0d, 0x10) and,
    /// without Retry, neither side sends 0x10.
    pub fn peer_tp_flow(m: HashMap<i64, String>, fl: QFlow, client: bool, dcid: String, odcid: String) -> Option<QFlow> {
        let idle = tp_get(m, 1, 0);
        let udp = tp_get(m, 3, 65527);
        let md = tp_get(m, 4, 0);
        let bl = tp_get(m, 5, 0);
        let br = tp_get(m, 6, 0);
        let uni = tp_get(m, 7, 0);
        let mb = tp_stream_count(m, 8, 0);
        let mu = tp_stream_count(m, 9, 0);
        let ade = tp_get(m, 10, 3);
        let mad = tp_get(m, 11, 25);
        let acl = tp_get(m, 14, 2);
        let mig_bad = (m.contains_key(12) && (!(m.get(12).len() == 0)));
        let cid_ok = (m.contains_key(15) && (m.get(15) == dcid));
        let odcid_ok = ((!al_truthy(&(client))) || (m.contains_key(0) && (m.get(0) == odcid)));
        let role_ok = if al_truthy(&(client)) {
            (!m.contains_key(16))
        } else {
            (!(m.contains_key(0) || m.contains_key(2) || m.contains_key(13) || m.contains_key(16)))
        };
        let bad = if al_truthy(&(mig_bad)) {
            mig_bad
        } else {
            (
                (idle < 0) ||
                (
                    (udp < 1200) ||
                    (
                        (md < 0) ||
                        (
                            (bl < 0) ||
                            (
                                (br < 0) ||
                                (
                                    (uni < 0) ||
                                    (
                                        (mb < 0) ||
                                        ((mu < 0) || ((ade < 0) || ((ade > 20) || ((mad < 0) || ((mad >= 16384) || (acl < 2))))))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        };
        if (al_truthy(&(bad)) ||
            (!al_truthy(&(cid_ok))) ||
            (!al_truthy(&(odcid_ok))) ||
            (!al_truthy(&(role_ok)))) {
            None
        } else {
            qflow_with_peer_max_uni(
                qflow_with_peer_max_bidi(
                    qflow_with_peer_sd_uni(
                        qflow_with_peer_sd_br(qflow_with_peer_sd_bl(qflow_with_peer_max_data(fl, md), bl), br),
                        uni
                    ),
                    mb
                ),
                mu
            )
        }
    }

    /// Frame one handshake message as type, 24-bit length and body.
    pub fn hs_wrap(mt: i64, body: String) -> String {
        concat(b1(mt), be24(body.len()), body)
    }

    /// TLS 1.3 handshake secrets (hs-secret c-hs s-hs) from the X25519 secret and hello transcript hash.
    pub fn hs_secrets(shared: String, th: String) -> Vec<String> {
        let z = zeros(32);
        let early = tls::hkdf_extract(z, z);
        let hs = tls::hkdf_extract(tls::derive_secret(early, "derived", ""), shared);
        vec![
            hs,
            tls::hkdf_expand_label(hs, "c hs traffic", th, 32),
            tls::hkdf_expand_label(hs, "s hs traffic", th, 32)
        ]
    }

    /// TLS 1.3 application secrets (c-ap . s-ap) from the handshake secret and full transcript hash.
    pub fn ap_secrets(hs: String, th: String) -> (String, String) {
        let master = tls::hkdf_extract(tls::derive_secret(hs, "derived", ""), zeros(32));
        cons(
            tls::hkdf_expand_label(master, "c ap traffic", th, 32),
            tls::hkdf_expand_label(master, "s ap traffic", th, 32)
        )
    }

    /// Finished verify_data: HMAC of the transcript hash under the finished key of base.
    pub fn finished_mac(base: String, th: String) -> String {
        hmac_sha256(tls::hkdf_expand_label(base, "finished", "", 32), th)
    }

    /// TLS 1.3 CertificateVerify signed content for the server.
    pub fn cv_content(th: String) -> String {
        concat(rep_loop(64, " ", None), "TLS 1.3, server CertificateVerify", b1(0), th)
    }

    /// Encode ALPN as a one-byte length prefix and the protocol name.
    pub fn alpn_bytes(alpn: String) -> String {
        concat(b1(alpn.len()), alpn)
    }

    /// Height of a sent-packet tree (0 when empty).
    // local
    fn sn_height<F>(st: SentTree<F>) -> i64 {
        match st {
            acr_quic_wire::SentTree::SnNode(_, _, _, h, _, _) => {
                h
            }
            _ => {
                0
            }
        }
    }

    /// Number of in-flight packets in a sent-packet tree, cached in every node.
    pub fn sn_count<F>(st: SentTree<F>) -> i64 {
        match st {
            acr_quic_wire::SentTree::SnNode(_, _, _, _, n, _) => {
                n
            }
            _ => {
                0
            }
        }
    }

    /// Latest send time in a sent-packet tree, cached in every node; never below -1, the empty tree's value.
    pub fn sn_tmax<F>(st: SentTree<F>) -> i64 {
        match st {
            acr_quic_wire::SentTree::SnNode(_, _, _, _, _, tm) => {
                tm
            }
            _ => {
                -1
            }
        }
    }

    /// Node over two subtrees with its cached height, packet count and latest send time.
    // local
    fn sn_node<F>(l: SentTree<F>, p: QSent<F>, r: SentTree<F>) -> SentTree<F> {
        acr_quic_wire::SentTree::SnNode(
            Box::new(l),
            p,
            Box::new(r),
            al_wrap((1 + imax(sn_height(l), sn_height(r)))),
            al_wrap((1 + al_wrap((sn_count(l) + sn_count(r))))),
            imax(qsent_time(p), imax(sn_tmax(l), sn_tmax(r)))
        )
    }

    /// Node over subtrees whose heights differ by at most 2, rotated back into AVL balance.
    // local
    fn sn_balance<F>(l: SentTree<F>, p: QSent<F>, r: SentTree<F>) -> SentTree<F> {
        let hl = sn_height(l);
        let hr = sn_height(r);
        if (hl > al_wrap((hr + 1))) {
            match l {
                acr_quic_wire::SentTree::SnNode(ll, lp, lr, _, _, _) => {
                    if (sn_height(ll) >= sn_height(lr)) {
                        sn_node(ll, lp, sn_node(lr, p, r))
                    } else {
                        match lr {
                            acr_quic_wire::SentTree::SnNode(ml, mp, mr, _, _, _) => {
                                sn_node(sn_node(ll, lp, ml), mp, sn_node(mr, p, r))
                            }
                            _ => {
                                sn_node(l, p, r)
                            }
                        }
                    }
                }
                _ => {
                    sn_node(l, p, r)
                }
            }
        } else if (hr > al_wrap((hl + 1))) {
            match r {
                acr_quic_wire::SentTree::SnNode(rl, rp, rr, _, _, _) => {
                    if (sn_height(rr) >= sn_height(rl)) {
                        sn_node(sn_node(l, p, rl), rp, rr)
                    } else {
                        match rl {
                            acr_quic_wire::SentTree::SnNode(ml, mp, mr, _, _, _) => {
                                sn_node(sn_node(l, p, ml), mp, sn_node(mr, rp, rr))
                            }
                            _ => {
                                sn_node(l, p, r)
                            }
                        }
                    }
                }
                _ => {
                    sn_node(l, p, r)
                }
            }
        } else {
            sn_node(l, p, r)
        }
    }

    /// Insert packet p (replacing an entry with the same packet number).
    pub fn sn_put<F>(st: SentTree<F>, p: QSent<F>) -> SentTree<F> {
        match st {
            acr_quic_wire::SentTree::SnNode(l, q, r, _, _, _) => {
                if (qsent_pn(p) < qsent_pn(q)) {
                    sn_balance(sn_put(l, p), q, r)
                } else if (qsent_pn(p) > qsent_pn(q)) {
                    sn_balance(l, q, sn_put(r, p))
                } else {
                    sn_node(l, p, r)
                }
            }
            _ => {
                sn_node(acr_quic_wire::SentTree::SnTip, p, acr_quic_wire::SentTree::SnTip)
            }
        }
    }

    /// In-flight packet pn, or nil.
    pub fn sn_get<F>(st: SentTree<F>, pn: i64) -> Option<QSent<F>> {
        match st {
            acr_quic_wire::SentTree::SnNode(l, q, r, _, _, _) => {
                if (pn < qsent_pn(q)) {
                    sn_get(l, pn)
                } else if (pn > qsent_pn(q)) {
                    sn_get(r, pn)
                } else {
                    q
                }
            }
            _ => {
                None
            }
        }
    }

    /// Oldest (lowest numbered) in-flight packet, or nil when the tree is empty.
    pub fn sn_min<F>(st: SentTree<F>) -> Option<QSent<F>> {
        match st {
            acr_quic_wire::SentTree::SnNode(l, q, _, _, _, _) => {
                if (sn_count(l) == 0) {
                    q
                } else {
                    sn_min(l)
                }
            }
            _ => {
                None
            }
        }
    }

    /// Tree without its lowest numbered packet.
    pub fn sn_drop_min<F>(st: SentTree<F>) -> SentTree<F> {
        match st {
            acr_quic_wire::SentTree::SnNode(l, q, r, _, _, _) => {
                if (sn_count(l) == 0) {
                    r
                } else {
                    sn_balance(sn_drop_min(l), q, r)
                }
            }
            _ => {
                st
            }
        }
    }

    /// Tree without packet pn (unchanged when pn is not in flight).
    pub fn sn_del<F>(st: SentTree<F>, pn: i64) -> SentTree<F> {
        match st {
            acr_quic_wire::SentTree::SnNode(l, q, r, _, _, _) => {
                if (pn < qsent_pn(q)) {
                    sn_balance(sn_del(l, pn), q, r)
                } else if (pn > qsent_pn(q)) {
                    sn_balance(l, q, sn_del(r, pn))
                } else {
                    let m = sn_min(r);
                    if m.is_none() {
                        l
                    } else {
                        sn_balance(l, m, sn_drop_min(r))
                    }
                }
            }
            _ => {
                st
            }
        }
    }

    /// Packets numbered in [lo, hi] in descending packet number order, prepended to acc: O(log n) plus the
    /// packets returned.
    pub fn sn_range_desc<F>(st: SentTree<F>, lo: i64, hi: i64, acc: Vec<QSent<F>>) -> Vec<QSent<F>> {
        match st {
            acr_quic_wire::SentTree::SnNode(l, q, r, _, _, _) => {
                let k = qsent_pn(q);
                let acc1 = (if (k > lo) { sn_range_desc(l, lo, hi, acc) } else { acc });
                let acc2 = (if ((k >= lo) && (k <= hi)) { cons(q, acc1) } else { acc1 });
                if (k < hi) {
                    sn_range_desc(r, lo, hi, acc2)
                } else {
                    acc2
                }
            }
            _ => {
                acc
            }
        }
    }

    /// Every in-flight packet in descending packet number order, prepended to acc.
    pub fn sn_all<F>(st: SentTree<F>, acc: Vec<QSent<F>>) -> Vec<QSent<F>> {
        match st {
            acr_quic_wire::SentTree::SnNode(l, q, r, _, _, _) => {
                sn_all(r, cons(q, sn_all(l, acc)))
            }
            _ => {
                acc
            }
        }
    }

    /// Time-threshold loss delay: 9/8 of the larger RTT estimate, at least 1 ms.
    pub fn loss_delay(cc: QCong) -> i64 {
        imax(1000000, al_wrap(al_div(al_wrap((9 * imax(qcong_srtt(cc), qcong_latest(cc)))), 8)))
    }

    /// Probe timeout period for space i, before exponential backoff.
    pub fn pto_period(cc: QCong, i: i64) -> i64 {
        al_wrap((qcong_srtt(cc) + al_wrap((imax(al_wrap((4 * qcong_rttvar(cc))), 1000000) + (if (i == 2) { 5000000 } else { 0 })))))
    }

    /// Fold an RTT sample into the smoothed estimates (RFC 9002 Section 5.3).
    pub fn rtt_update(cc: QCong, sample: i64) -> QCong {
        let s = imax(sample, 1000);
        if (qcong_latest(cc) == 0) {
            qcong_with_latest(qcong_with_rttvar(qcong_with_srtt(cc, s), al_wrap(al_div(s, 2))), s)
        } else {
            let var = al_wrap((al_wrap(al_div(al_wrap((3 * qcong_rttvar(cc))), 4)) + al_wrap(al_div(imax(al_wrap((qcong_srtt(cc) - s)), al_wrap((s - qcong_srtt(cc)))), 4))));
            qcong_with_latest(
                qcong_with_rttvar(
                    qcong_with_srtt(
                        cc,
                        al_wrap((al_wrap(al_div(al_wrap((7 * qcong_srtt(cc))), 8)) + al_wrap(al_div(s, 8))))
                    ),
                    var
                ),
                s
            )
        }
    }

    /// NewReno growth for one acknowledged packet: slow start below ssthresh, else congestion avoidance.
    pub fn cc_on_ack<F>(cc: QCong, p: QSent<F>) -> QCong {
        let bif = qcong_with_bif(cc, imax(0, al_wrap((qcong_bif(cc) - qsent_size(p)))));
        if (qsent_time(p) <= qcong_recovery(cc)) {
            bif
        } else if (qcong_cwnd(cc) < qcong_ssthresh(cc)) {
            qcong_with_cwnd(bif, al_wrap((qcong_cwnd(cc) + qsent_size(p))))
        } else {
            qcong_with_cwnd(
                bif,
                al_wrap((qcong_cwnd(cc) + imax(1, al_wrap(al_div(al_wrap((1200 * qsent_size(p))), qcong_cwnd(cc))))))
            )
        }
    }

    /// NewReno congestion event: halve the window once per recovery period.
    pub fn cc_on_loss(cc: QCong, sent_time: i64, now: i64) -> QCong {
        if (sent_time <= qcong_recovery(cc)) {
            cc
        } else {
            let half = imax(2400, al_wrap(al_div(qcong_cwnd(cc), 2)));
            qcong_with_cwnd(qcong_with_ssthresh(qcong_with_recovery(cc, now), half), half)
        }
    }

    /// True when every range of rs is non-empty and lies strictly below the range before it, as in every
    /// decoded ACK frame, so no packet number falls in two ranges.
    // local
    fn ranges_descending(rs: Vec<(i64, i64)>) -> bool {
        if rs.is_none() {
            true
        } else {
            ranges_desc_loop(tail(rs), head(rs))
        }
    }

    /// ranges-descending step: prev is the range before rs.
    // local
    fn ranges_desc_loop(rs: Vec<(i64, i64)>, prev: (i64, i64)) -> bool {
        if (tail(prev) > head(prev)) {
            None
        } else if rs.is_none() {
            true
        } else if (head(head(rs)) >= tail(prev)) {
            None
        } else {
            ranges_desc_loop(tail(rs), head(rs))
        }
    }

    /// In-flight packets of ps (ascending) inside any range of rs, prepended to acc (so in descending order).
    // local
    fn acked_scan<F>(ps: Vec<QSent<F>>, rs: Vec<(i64, i64)>, acc: Vec<QSent<F>>) -> Vec<QSent<F>> {
        if ps.is_none() {
            acc
        } else {
            acked_scan(tail(ps), rs, (if al_truthy(&(in_ranges(rs, qsent_pn(head(ps))))) { cons(head(ps), acc) } else { acc }))
        }
    }

    /// In-flight packets of the ascending disjoint ranges rs, each range prepended to acc in descending order.
    // local
    fn acked_ranges_loop<F>(sent: SentTree<F>, rs: Vec<(i64, i64)>, acc: Vec<QSent<F>>) -> Vec<QSent<F>> {
        if rs.is_none() {
            acc
        } else {
            acked_ranges_loop(sent, tail(rs), sn_range_desc(sent, tail(head(rs)), head(head(rs)), acc))
        }
    }

    /// In-flight packets the ACK ranges cover, in descending packet number order. Decoded ranges are disjoint
    /// and descending, so each costs one O(log n) range query plus the packets it acknowledges, never a pass
    /// over every packet in flight; any other range list (built only by local callers) is scanned in full.
    pub fn acked_packets<F>(sent: SentTree<F>, rs: Vec<(i64, i64)>) -> Vec<QSent<F>> {
        if al_truthy(&(ranges_descending(rs))) {
            acked_ranges_loop(sent, reverse(rs), None)
        } else {
            acked_scan(reverse(sn_all(sent, None)), rs, None)
        }
    }

    /// Packets of ps (in flight, numbered below la, descending) that cross the packet or time threshold, in
    /// the same order.
    pub fn lost_packets<F>(ps: Vec<QSent<F>>, la: i64, cutoff: i64, acc: Vec<QSent<F>>) -> Vec<QSent<F>> {
        if ps.is_none() {
            reverse(acc)
        } else {
            let p = head(ps);
            lost_packets(tail(ps), la, cutoff, if ((al_wrap((la - qsent_pn(p))) >= 3) || (qsent_time(p) <= cutoff)) {
                cons(p, acc)
            } else {
                acc
            })
        }
    }

    /// Earliest non-negative deadline of ps (send time plus delay), else best.
    pub fn loss_deadline_loop<F>(ps: Vec<QSent<F>>, delay: i64, best: i64) -> i64 {
        if ps.is_none() {
            best
        } else {
            let dl = al_wrap((qsent_time(head(ps)) + delay));
            loss_deadline_loop(tail(ps), delay, (if ((dl >= 0) && ((best < 0) || (dl < best))) { dl } else { best }))
        }
    }

    /// Minimum of two deadlines where -1 means none.
    pub fn dl_min(a: i64, b: i64) -> i64 {
        if (a < 0) {
            b
        } else if (b < 0) {
            a
        } else if (a < b) {
            a
        } else {
            b
        }
    }

    /// True for unidirectional stream ids.
    pub fn uni_sid(sid: i64) -> bool {
        ((sid & 2) == 2)
    }

    /// True when a stream has bytes or a FIN waiting to be sent.
    pub fn stream_sendable(st: QStream) -> bool {
        if (!al_truthy(&(qstream_tx_reset(st)))) {
            if (qstream_tx_buf(st).len() > 0) {
                true
            } else {
                (if al_truthy(&(qstream_tx_fin(st))) { (!al_truthy(&(qstream_tx_fin_sent(st)))) } else { None })
            }
        } else {
            None
        }
    }

    /// Remove sid from a pending accept queue, so a collected stream never stays queued and the queue
    /// stays bounded by the live stream map (itself bounded by MAX_STREAMS).
    pub fn drop_sid(xs: Vec<i64>, sid: i64, acc: Vec<i64>) -> Vec<i64> {
        if xs.is_none() {
            reverse(acc)
        } else if (head(xs) == sid) {
            drop_sid(tail(xs), sid, acc)
        } else {
            drop_sid(tail(xs), sid, cons(head(xs), acc))
        }
    }

    /// Most PATH_RESPONSE frames queued at once; further PATH_CHALLENGEs are dropped until one is sent.
    pub fn max_path_resps() -> i64 {
        8
    }

    /// Sum of the packet numbers of ps.
    pub fn pn_sum<F>(ps: Vec<QSent<F>>, acc: i64) -> i64 {
        if ps.is_none() {
            acc
        } else {
            pn_sum(tail(ps), al_wrap((acc + qsent_pn(head(ps)))))
        }
    }

    /// Largest protected packet the send path builds (padded Initial with a 20-byte DCID), used to keep
    /// the anti-amplification check conservative.
    pub fn max_pkt() -> i64 {
        1300
    }

    /// Absolute deadline tmo milliseconds after now.
    pub fn deadline_after(now: i64, tmo: i64) -> i64 {
        al_wrap((now + al_wrap((imax(0, tmo) * 1000000))))
    }

    /// Most concurrently live server connections per listener.
    pub fn max_server_conns() -> i64 {
        512
    }

    /// Destination connection ID of a datagram's first packet, or "".
    pub fn dgram_dcid(d: String) -> String {
        if (d.len() < 9) {
            ""
        } else if ((al_at(d, 0) & 128) == 0) {
            (&d[1..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else if (al_wrap((6 + al_at(d, 5))) > d.len()) {
            ""
        } else {
            (&d[6..al_wrap((6 + al_at(d, 5)))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Unique tag for correlating one call with its reply.
    // !caps: !io
    pub fn call_tag() -> i64 {
        sys_time_ns()
    }

}

