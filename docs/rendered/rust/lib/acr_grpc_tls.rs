// [Alien pure view (rust) | 34 fns, 3 structs | 21 effectful]
// effects: spawn=2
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

pub mod acr_grpc_tls {
    // export: grpc-send, grpctlsdir, make-grpctlsdir, grpctlsdir-secret, grpctlsdir-key, grpctlsdir-iv, grpctlsdir-seq-hi, grpctlsdir-seq-lo, grpctlspost, make-grpctlspost, grpctlspost-parts, grpctlspost-have, grpctlspost-need, tls-until, tls-left, tls-dir-live, tls-dir-next, tls-dir-rotate, tls-record-write, tls-write-update, tls-record-read, tls-ticket-ok, tr-watch, tr-read, tr-write-all, tr-close, grpctlsctl, grpctlskeyupdate, grpctlspeerupdated, tls-split

    use acr_net as net;

    use acr_h2 as h2;

    use acr_tls as tls;

    use acr_tls_pqc as tpq;

    use acr_grpc_codec as gc;

    use acr_supervisor as sup;

    /// Catch mailbox-full errors on control paths that must still release ownership.
    // !caps: (!actors !try)
    pub fn grpc_send<M>(to: Pid<M>, msg: M) -> bool {
        let r = xa_try(
            (|| -> bool {
                send(to, msg);
                true
            })
        );
        (vecp(r) && al_eq(al_at(r, 0), sym("ok")))
    }

    /// A single TLS application direction; each actor owns its non-moving SecretSlots (zero GC key copies) and sequence.
    pub struct GrpcTlsDir {
        pub secret: String,
        pub key: String,
        pub iv: String,
        pub seq_hi: i64,
        pub seq_lo: i64,
        pub cipher: i64,
        pub key_slot: i64,
        pub sec_slot: i64,
    }

    pub fn make_grpctlsdir(secret: String, key: String, iv: String, seq_hi: i64, seq_lo: i64, cipher: i64, key_slot: i64, sec_slot: i64) -> GrpcTlsDir {
        GrpcTlsDir { secret, key, iv, seq_hi, seq_lo, cipher, key_slot, sec_slot }
    }

    /// Create an I/O deadline once, not once per record or TCP wait.
    // !caps: !io
    pub fn tls_until(ms: i64) -> i64 {
        if (ms < 0) {
            -1
        } else {
            al_wrap((net::acr_monotonic_ns() + al_wrap((gc::imin(ms, 86400000) * 1000000))))
        }
    }

    /// Get the remaining budget for a record-layer socket operation.
    // !caps: !io
    pub fn tls_left(until: i64) -> i64 {
        if (until < 0) {
            -1
        } else {
            gc::ms_until(until, net::acr_monotonic_ns())
        }
    }

    /// Reserve the final record number to detect exhaustion before nonce reuse.
    pub fn tls_dir_live(d: GrpcTlsDir) -> bool {
        (!((grpctlsdir_seq_hi(d) == 4294967295) && (grpctlsdir_seq_lo(d) == 4294967295)))
    }

    /// Compare sequence limbs directly so an out-of-budget count cannot wrap a fixnum.
    // local
    fn tls_dir_count_ge(d: GrpcTlsDir, n: i64) -> bool {
        let hi = (n >> 32);
        (
            (grpctlsdir_seq_hi(d) > hi) ||
            ((grpctlsdir_seq_hi(d) == hi) && (grpctlsdir_seq_lo(d) >= (n & 4294967295)))
        )
    }

    /// Effective key-length tag of a direction for RFC 8446 5.5 record budgets.
    // local
    fn tls_dir_klen(d: GrpcTlsDir) -> i64 {
        if (grpctlsdir_key_slot(d) > 0) {
            tpq::tls_slot_klen_tag(grpctlsdir_cipher(d))
        } else {
            grpctlsdir_key(d).len()
        }
    }

    /// Wipe a direction's SecretSlots deterministically on actor exit/teardown.
    // local
    fn tls_dir_wipe_bang(d: GrpcTlsDir) -> bool {
        tpq::tls_slot_wipe_all_bang(grpctlsdir_key_slot(d), grpctlsdir_sec_slot(d), 0, 0)
    }

    /// The next record of a sending direction must be a KeyUpdate (RFC 8446 5.5 budget of tls/acr-tls-record-limit).
    // local
    fn tls_dir_tx_full(d: GrpcTlsDir) -> bool {
        tls_dir_count_ge(d, al_wrap((tls::acr_tls_record_limit(tls_dir_klen(d), None) - 1)))
    }

    /// Advance after exactly one successfully authenticated or transmitted record.
    pub fn tls_dir_next(d: GrpcTlsDir) -> GrpcTlsDir {
        let lo = al_wrap((grpctlsdir_seq_lo(d) + 1));
        if (lo > 4294967295) {
            grpctlsdir_with_seq_hi(grpctlsdir_with_seq_lo(d, 0), al_wrap((grpctlsdir_seq_hi(d) + 1)))
        } else {
            grpctlsdir_with_seq_lo(d, lo)
        }
    }

    /// KeyUpdate installs the next traffic secret directly SecretSlot -> SecretSlot (wiping old slots) and restarts at seq 0.
    pub fn tls_dir_rotate(d: GrpcTlsDir) -> GrpcTlsDir {
        if (grpctlsdir_sec_slot(d) > 0) {
            let nx = tpq::tls_slot_next_traffic(grpctlsdir_cipher(d), grpctlsdir_sec_slot(d), grpctlsdir_key_slot(d));
            make_grpctlsdir("", "", al_at(nx, 2), 0, 0, grpctlsdir_cipher(d), al_at(nx, 1), al_at(nx, 0))
        } else {
            let nx = tpq::tls_next_traffic(grpctlsdir_secret(d), grpctlsdir_key(d));
            make_grpctlsdir(al_at(nx, 0), al_at(nx, 1), al_at(nx, 2), 0, 0, grpctlsdir_cipher(d), 0, 0)
        }
    }

    /// XOR the TLS static IV and padded sequence number into sb without secret-indexed table lookups.
    // local
    // !unique: sb: !strbuf
    fn tls_nonce_xor(iv: String, seq: String, i: i64, sb: Strbuf) -> String {
        if (i >= 12) {
            strbuf_to_str(sb)
        } else {
            tls_nonce_xor(iv, seq, al_wrap((i + 1)), strbuf_push_byte_bang(sb, (al_at(iv, i) ^ al_at(seq, i))))
        }
    }

    /// Derive the nonce from the current direction's record sequence.
    // local
    fn tls_dir_nonce(d: GrpcTlsDir) -> String {
        tls_nonce_xor(grpctlsdir_iv(d), concat(gc::u32_be(0), gc::u32_be(grpctlsdir_seq_hi(d)), gc::u32_be(grpctlsdir_seq_lo(d))), 0, strbuf_new(12))
    }

    /// Encrypt one TLSInnerPlaintext using the negotiated cipher's SecretSlot (or legacy key) and outer header as AAD.
    // !caps: !io
    pub fn tls_record_write(fd: i64, d: GrpcTlsDir, typ: i64, body: String, until: i64) -> bool {
        if ((!al_truthy(&(tls_dir_live(d)))) ||
            al_truthy(&(tls_dir_count_ge(d, tls::acr_tls_record_limit(tls_dir_klen(d), None))))) {
            None
        } else {
            let nonce = tls_dir_nonce(d);
            let header = concat(bytes_byte(23), gc::u16_be(771), gc::u16_be(al_wrap((body.len() + 17))));
            let inner = concat(body, bytes_byte(typ));
            let ct = if (grpctlsdir_key_slot(d) > 0) {
                tpq::tls_slot_seal(grpctlsdir_cipher(d), grpctlsdir_key_slot(d), nonce, header, inner)
            } else {
                tpq::tls_record_seal(grpctlsdir_key(d), nonce, header, inner)
            };
            let wire = concat(header, ct);
            let left = tls_left(until);
            ((!(left == 0)) && (net::acr_tcp_write_opt(fd, wire, left) == wire.len()))
        }
    }

    /// Emit one KeyUpdate under the old key; return the next write epoch only on success.
    // !caps: !io
    pub fn tls_write_update(fd: i64, d: GrpcTlsDir, request: bool, until: i64) -> Option<GrpcTlsDir> {
        if al_truthy(&(tls_record_write(fd, d, 22, concat(bytes_byte(24), gc::u32_be((if al_truthy(&(request)) { 257 } else { 256 }))), until))) {
            tls_dir_rotate(d)
        } else {
            None
        }
    }

    /// Read-ahead chunk: the largest read acr-tcp-read serves from its stack buffer (larger reads map and unmap a
    /// temporary buffer every call).
    // local
    fn tls_read_chunk() -> i64 {
        4096
    }

    /// Read chunks under one absolute deadline until have + the chunks (newest first) reach n bytes, then join them
    /// once; nil on EOF, error or deadline.
    // local
    // !caps: !io
    fn tls_fill_loop(fd: i64, have: i64, n: i64, until: i64, acc: Vec<String>) -> Option<String> {
        if (have >= n) {
            bytes_concat(reverse(acc))
        } else {
            let left = tls_left(until);
            let c = (if (left == 0) { None } else { net::acr_tcp_read_opt(fd, tls_read_chunk(), left) });
            if (c.is_none() || (c.len() == 0)) {
                None
            } else {
                tls_fill_loop(fd, al_wrap((have + c.len())), n, until, cons(c, acc))
            }
        }
    }

    /// Buffered input raw extended to at least n bytes. Each socket read asks for a whole chunk, so a small record
    /// (or several queued ones) costs one read instead of two.
    // local
    // !caps: !io
    fn tls_fill(fd: i64, raw: String, n: i64, until: i64) -> Option<String> {
        if (raw.len() >= n) {
            raw
        } else {
            tls_fill_loop(fd, raw.len(), n, until, vec![raw])
        }
    }

    /// Remove authenticated padding and reject invalid inner types or oversized content.
    // local
    fn tls_inner(s: String, i: i64) -> Option<(i64, String)> {
        if (i < 0) {
            None
        } else {
            let typ = al_at(s, i);
            if (typ == 0) {
                tls_inner(s, al_wrap((i - 1)))
            } else if ((i <= 16384) && ((typ == 23) || ((i > 0) && ((typ == 21) || (typ == 22))))) {
                cons(typ, (&s[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            } else {
                None
            }
        }
    }

    /// Authenticate exactly one encrypted application-epoch record from buffered input raw (read ahead as
    /// needed), returning its (type . content) and the unconsumed input, or nil.
    // !caps: !io
    pub fn tls_record_read(fd: i64, d: GrpcTlsDir, raw: String, until: i64) -> Option<((i64, String), String)> {
        let buf = if (al_truthy(&(tls_dir_live(d))) &&
                (!(al_truthy(&(tls_dir_count_ge(d, tls::acr_tls_record_limit(tls_dir_klen(d), true))))))) {
            tls_fill(fd, raw, 5, until)
        } else {
            None
        };
        if (buf.is_none() || (!(al_at(buf, 0) == 23)) || (!(gc::rd_u16(buf, 1) == 771))) {
            None
        } else {
            let n = gc::rd_u16(buf, 3);
            let all = (if ((n >= 17) && (n <= 16640)) { tls_fill(fd, buf, al_wrap((5 + n)), until) } else { None });
            if all.is_none() {
                None
            } else {
                let header = (&all[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let wire = (&all[5..al_wrap((5 + n))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let nonce = tls_dir_nonce(d);
                let inner = if (grpctlsdir_key_slot(d) > 0) {
                    tpq::tls_slot_open(grpctlsdir_cipher(d), grpctlsdir_key_slot(d), nonce, header, wire)
                } else {
                    tpq::tls_record_open(grpctlsdir_key(d), nonce, header, wire)
                };
                let rec = (if inner.is_none() { None } else { tls_inner(inner, al_wrap((inner.len() - 1))) });
                if rec.is_none() {
                    None
                } else {
                    cons(
                        rec,
                        (&all[al_wrap((5 + n))..all.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    )
                }
            }
        }
    }

    /// Skip length-prefixed NewSessionTicket extensions, rejecting any truncated extension.
    // local
    fn tls_ticket_extensions(msg: String, off: i64, end: i64) -> bool {
        if (off == end) {
            true
        } else if (al_wrap((off + 4)) > end) {
            None
        } else {
            tls_ticket_extensions(msg, al_wrap((al_wrap((off + 4)) + gc::rd_u16(msg, al_wrap((off + 2))))), end)
        }
    }

    /// Tickets are deliberately not cached, but must still have well-formed vectors.
    pub fn tls_ticket_ok(msg: String) -> bool {
        let end = msg.len();
        if (end >= 17) {
            {
                let ticket = al_wrap((13 + al_at(msg, 12)));
                if (al_wrap((ticket + 2)) <= end) {
                    {
                        let n = gc::rd_u16(msg, ticket);
                        let ext = al_wrap((al_wrap((ticket + 2)) + n));
                        if (n > 0) {
                            if (al_wrap((ext + 2)) <= end) {
                                if (al_wrap((al_wrap((ext + 2)) + gc::rd_u16(msg, ext))) == end) {
                                    tls_ticket_extensions(msg, al_wrap((ext + 2)), end)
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
            }
        } else {
            None
        }
    }

    /// A bounded in-progress post-handshake message, with fragments held newest first.
    pub struct GrpcTlsPost {
        pub parts: Vec<String>,
        pub have: i64,
        pub need: i64,
    }

    pub fn make_grpctlspost(parts: Vec<String>, have: i64, need: i64) -> GrpcTlsPost {
        GrpcTlsPost { parts, have, need }
    }

    /// Monitor an actor-backed transport's reader so a blocked read wakes if it exits.
    // !caps: !actors
    pub fn tr_watch(tr: h2::H2transport) -> bool {
        let __xar_m = tr;
        if false {
            monitor(reader);
            true
        } else {
            None
        }
    }

    /// Read up to max-bytes from tr waiting indefinitely; "" on EOF and nil on error.
    // !caps: (!io !actors)
    pub fn tr_read(tr: h2::H2transport, max_bytes: i64) -> Option<String> {
        let __xar_m = tr;
        if false {
            net::acr_tcp_read_opt(fd, max_bytes, -1)
        } else if false {
            let me: Pid<h2::H2transportreply> = self_();
            send(reader, h2::h2trread(me, max_bytes, -1));
            let __xar_msg = recv(); // recv-match
            if (false && (from == reader)) {
                data
            } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
                (|p| (p == reader))(head(tail(__xar_msg)))) {
                let p = head(tail(__xar_msg));
                None
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Write all bytes under one budget, treating a full writer mailbox as a transport failure.
    // !caps: (!io !actors !try)
    pub fn tr_write_all(tr: h2::H2transport, data: String, tmo: i64) -> bool {
        let __xar_m = tr;
        if false {
            let w = net::acr_tcp_write_opt(fd, data, tmo);
            ((!w.is_none()) && (w >= data.len()))
        } else if false {
            let me: Pid<h2::H2transportreply> = self_();
            if al_truthy(&(grpc_send(writer, h2::h2trwrite(me, data, tmo)))) {
                {
                    let w = {
                        let __xar_msg = recv_timeout(tmo); // recv-match
                        match __xar_msg {
                            None => {
                                None
                            }
                            Some(__xar_m_2) => {
                                if (false && (from == writer)) {
                                    wrote
                                } else {
                                    None
                                }
                            }
                        }
                    };
                    ((!w.is_none()) && (w >= data.len()))
                }
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Close the transport and report success only when its socket closure is confirmed.
    // !caps: (!io !actors !try)
    pub fn tr_close(tr: h2::H2transport) -> bool {
        let __xar_m = tr;
        if false {
            net::acr_tcp_close(fd)
        } else if false {
            let me: Pid<h2::H2transportreply> = self_();
            let ok = if al_truthy(&(grpc_send(writer, h2::h2trclose(me)))) {
                {
                    let __xar_msg = recv_timeout(5000); // recv-match
                    match __xar_msg {
                        None => {
                            None
                        }
                        Some(__xar_m_2) => {
                            if (false && (from == writer)) {
                                res
                            } else {
                                None
                            }
                        }
                    }
                }
            } else {
                None
            };
            grpc_send(reader, h2::h2trclose(me));
            ok
        } else {
            None
        }
    }

    /// Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol: an explicit
    /// KeyUpdate, or the reader's report that the peer requested one.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GrpcTlsCtl {
        GrpcTlsKeyUpdate(bool),
        GrpcTlsPeerUpdated,
    }

    /// Give each authenticated requested KeyUpdate priority over the next application record.
    // local
    // !caps: (!io !actors)
    fn tls_write_owed(fd: i64, d: GrpcTlsDir, until: i64) -> Option<GrpcTlsDir> {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                d
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_grpc_tls::GrpcTlsCtl::GrpcTlsPeerUpdated => {
                        let next = tls_write_update(fd, d, None, until);
                        let res = (if next.is_none() { None } else { tls_write_owed(fd, next, until) });
                        if ((!next.is_none()) && res.is_none()) {
                            tls_dir_wipe_bang(next);
                        }
                        res
                    }
                }
            }
        }
    }

    /// Chunk a transport write into TLS records, sharing the same deadline throughout, and rotate with an unrequested
    /// KeyUpdate before a key reaches its record budget; wipe any rotated slots before returning nil on failure.
    // local
    // !caps: (!io !actors)
    fn tls_write_data(fd: i64, d: GrpcTlsDir, data: String, off: i64, until: i64) -> Option<GrpcTlsDir> {
        if (off == data.len()) {
            d
        } else {
            let end = gc::imin(data.len(), al_wrap((off + 16384)));
            let owed = tls_write_owed(fd, d, until);
            let ready = if (owed.is_none() || (!al_truthy(&(tls_dir_tx_full(owed))))) {
                owed
            } else {
                {
                    let r = tls_write_update(fd, owed, None, until);
                    if r.is_none() {
                        tls_dir_wipe_bang(owed);
                        None
                    } else {
                        r
                    }
                }
            };
            if ready.is_none() {
                None
            } else if (!(al_truthy(&(tls_record_write(fd, ready, 23, (&data[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), until))))) {
                tls_dir_wipe_bang(ready);
                None
            } else {
                let res = tls_write_data(fd, tls_dir_next(ready), data, end, until);
                if res.is_none() {
                    tls_dir_wipe_bang(ready);
                    None
                } else {
                    res
                }
            }
        }
    }

    /// Serialize all writes and close_notify. A failed or partial record write closes the socket
    /// without attempting another encrypted record at that record number.
    // local
    // !caps: (!io !actors !try)
    fn tls_writer_loop(fd: i64, d: Option<GrpcTlsDir>, closed: bool) -> Symbol {
        let me = self_();
        let __xar_msg = recv(); // recv-match
        if false {
            let next = (if d.is_none() { None } else { tls_write_data(fd, d, data, 0, tls_until(ms)) });
            let _w = (if ((!d.is_none()) && next.is_none()) { tls_dir_wipe_bang(d) } else { None });
            let done = (if (d.is_none() || (!next.is_none())) { closed } else { net::acr_tcp_close(fd) });
            if al_truthy(&(grpc_send(reply, h2::h2trwriteres(me, (if next.is_none() { None } else { data.len() }))))) {
                tls_writer_loop(fd, next, done)
            } else {
                if next.is_none() {
                    None;
                } else {
                    tls_dir_wipe_bang(next);
                    net::acr_tcp_close(fd);
                }
                sym("reply-failed")
            }
        } else if matches!(__xar_msg, acr_grpc_tls::GrpcTlsCtl::GrpcTlsKeyUpdate(..)) {
            let request = __xar_msg.request_peer;
            tls_writer_update(fd, d, closed, request)
        } else if matches!(__xar_msg, acr_grpc_tls::GrpcTlsCtl::GrpcTlsPeerUpdated) {
            tls_writer_update(fd, d, closed, None)
        } else if false {
            grpc_send(reply, h2::h2trreadres(me, None));
            tls_writer_loop(fd, d, closed)
        } else if false {
            let done = if d.is_none() {
                closed
            } else {
                {
                    tls_record_write(fd, d, 21, gc::u16_be(256), tls_until(500));
                    tls_dir_wipe_bang(d);
                    net::acr_tcp_close(fd)
                }
            };
            grpc_send(reply, h2::h2trcloseres(me, done));
            if al_truthy(&(done)) {
                sym("closed")
            } else {
                panic!("{}", "TLS socket close unconfirmed");
            }
        } else {
            tls_writer_loop(fd, d, closed)
        }
    }

    /// An explicit or peer-requested update follows the same failure-to-close rule as application writes.
    // local
    // !caps: (!io !actors !try)
    fn tls_writer_update(fd: i64, d: Option<GrpcTlsDir>, closed: bool, request: bool) -> Symbol {
        if d.is_none() {
            tls_writer_loop(fd, None, closed)
        } else {
            let next = tls_write_update(fd, d, request, tls_until(1500));
            if next.is_none() {
                tls_dir_wipe_bang(d);
            }
            tls_writer_loop(fd, next, (if next.is_none() { net::acr_tcp_close(fd) } else { None }))
        }
    }

    /// Consume post-handshake messages in order. KeyUpdate changes read epochs immediately and
    /// queues exactly one write notification for each update_requested, never for an unrequested update.
    // local
    // !caps: (!actors !try)
    fn tls_post_read(d: GrpcTlsDir, body: String, off: i64, p: GrpcTlsPost, client: bool, writer: Pid<GrpcTlsCtl>) -> Option<(GrpcTlsDir, GrpcTlsPost)> {
        if (off == body.len()) {
            cons(d, p)
        } else {
            let have = grpctlspost_have(p);
            let need = grpctlspost_need(p);
            let n = gc::imin(al_wrap((need - have)), al_wrap((body.len() - off)));
            let end = al_wrap((off + n));
            let parts = cons(
                (&body[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                grpctlspost_parts(p)
            );
            let total = al_wrap((have + n));
            if (total < need) {
                cons(d, make_grpctlspost(parts, total, need))
            } else if (need == 4) {
                let hdr = bytes_concat(reverse(parts));
                let typ = al_at(hdr, 0);
                let size = al_wrap((4 + (gc::rd_u32(hdr, 0) & 16777215)));
                if ((al_truthy(&(client)) && (typ == 4) && (size >= 17) && (size <= 131850)) ||
                    ((typ == 24) && (size == 5))) {
                    tls_post_read(d, body, end, make_grpctlspost(vec![hdr], 4, size), client, writer)
                } else {
                    None
                }
            } else {
                let msg = bytes_concat(reverse(parts));
                let empty = make_grpctlspost(None, 0, 4);
                if (al_at(msg, 0) == 4) {
                    if al_truthy(&(tls_ticket_ok(msg))) {
                        tls_post_read(d, body, end, empty, client, writer)
                    } else {
                        None
                    }
                } else {
                    let request = al_at(msg, 4);
                    if ((end == body.len()) &&
                        (request <= 1) &&
                        ((request == 0) ||
                            al_truthy(&(grpc_send(writer, acr_grpc_tls::GrpcTlsCtl::GrpcTlsPeerUpdated))))) {
                        cons(tls_dir_rotate(d), empty)
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Read through post-handshake records while reporting updates immediately, even without HTTP/2 data.
    /// Returns the next read epoch, the application data and the input read ahead past it.
    // local
    // !caps: (!io !actors !try)
    fn tls_read_data(fd: i64, d: GrpcTlsDir, raw: String, client: bool, writer: Pid<GrpcTlsCtl>, until: i64, p: GrpcTlsPost, budget: i64) -> Option<(GrpcTlsDir, String, String)> {
        let rr = (if (budget > 0) { tls_record_read(fd, d, raw, until) } else { None });
        if rr.is_none() {
            None
        } else {
            let next = tls_dir_next(d);
            let typ = head(head(rr));
            let body = tail(head(rr));
            let rest = tail(rr);
            if (typ == 22) {
                let up = tls_post_read(next, body, 0, p, client, writer);
                if up.is_none() {
                    None
                } else {
                    let r2 = tls_read_data(fd, head(up), rest, client, writer, until, tail(up), al_wrap((budget - 1)));
                    if r2.is_none() {
                        tls_dir_wipe_bang(head(up));
                        None
                    } else {
                        r2
                    }
                }
            } else if (!(grpctlspost_have(p) == 0)) {
                None
            } else if ((typ == 23) && (body.len() > 0)) {
                vec![next, body, rest]
            } else if (typ == 23) {
                tls_read_data(fd, next, rest, client, writer, until, p, al_wrap((budget - 1)))
            } else if (body == gc::u16_be(256)) {
                vec![next, "", rest]
            } else {
                None
            }
        }
    }

    /// Read for the H2 consumer; terminal reads end the actor, which the consumer can monitor. buf holds
    /// decrypted bytes not yet delivered, raw the ciphertext read ahead.
    // local
    // !caps: (!io !actors !try)
    fn tls_reader_loop(fd: i64, d: GrpcTlsDir, buf: String, raw: String, client: bool, writer: Pid<GrpcTlsCtl>) -> Symbol {
        let me = self_();
        let __xar_msg = recv(); // recv-match
        if false {
            let r = if (buf.len() > 0) {
                vec![d, buf, raw]
            } else {
                tls_read_data(fd, d, raw, client, writer, tls_until(ms), make_grpctlspost(None, 0, 4), 32)
            };
            if (r.is_none() || ((al_at(r, 1)).len() == 0)) {
                tls_dir_wipe_bang(d);
                if r.is_none() {
                    net::acr_tcp_close(fd);
                }
                grpc_send(reply, h2::h2trreadres(me, (if r.is_none() { None } else { "" })));
                sym("input-ended")
            } else {
                let data = al_at(r, 1);
                let n = data.len();
                let take = (if (max_bytes > 0) { gc::imin(n, max_bytes) } else { n });
                if al_truthy(&(grpc_send(reply, h2::h2trreadres(
                    me,
                    (&data[0..take] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                )))) {
                    tls_reader_loop(fd, al_at(r, 0), (&data[take..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), al_at(r, 2), client, writer)
                } else {
                    tls_dir_wipe_bang(al_at(r, 0));
                    sym("reply-failed")
                }
            }
        } else if false {
            tls_dir_wipe_bang(d);
            grpc_send(reply, h2::h2trcloseres(me, true));
            sym("closed")
        } else if false {
            grpc_send(reply, h2::h2trwriteres(me, None));
            tls_reader_loop(fd, d, buf, raw, client, writer)
        } else {
            tls_reader_loop(fd, d, buf, raw, client, writer)
        }
    }

    /// Publish a transport only after both actors have started. Partial startup closes the owned socket and
    /// terminates the unpublished writer, which cannot have received a write request yet.
    // local
    // !caps: (!io !actors !try)
    fn tls_start_split(fd: i64, out: GrpcTlsDir, in_: GrpcTlsDir, raw: String, client: bool) -> P {
        let result = {
            let w = xa_try(
                (|| {
                    spawn(
                        (|| {
                            tls_writer_loop(fd, out, None)
                        }),
                        None
                    )
                })
            );
            if (!(vecp(w) && al_eq(al_at(w, 0), sym("ok")))) {
                tls_dir_wipe_bang(out);
                tls_dir_wipe_bang(in_);
                net::acr_tcp_close(fd);
                None
            } else {
                let w_ctl: Pid<GrpcTlsCtl> = al_at(w, 1);
                let w_cmd: Pid<h2::H2transportcmd> = al_at(w, 1);
                let r = xa_try(
                    (|| {
                        spawn(
                            (|| {
                                tls_reader_loop(fd, in_, "", raw, client, w_ctl)
                            }),
                            None
                        )
                    })
                );
                if (!(vecp(r) && al_eq(al_at(r, 0), sym("ok")))) {
                    tls_dir_wipe_bang(out);
                    tls_dir_wipe_bang(in_);
                    net::acr_tcp_close(fd);
                    sup::exit_actor(w_cmd, sym("kill"));
                    None
                } else {
                    cons(h2::h2actortransport(al_at(r, 1), w_cmd), w_ctl)
                }
            }
        };
        debug_assert!(al_truthy(&(pair(h2::h2transport, pid(grpctlsctl)))));
        result
    }

    /// Split a handshaken connection into disjoint read/write state, consuming it through the one-shot
    /// acr-tls-handoff: afterwards neither conn nor any copy of it can read or write, and a second split of the same
    /// connection returns nil. The reader starts with the ciphertext conn had already read ahead. TLSConnection carries
    /// two Word64 structs with the high and low lanes at slots 1 and 2; preserve both if the caller has used TLS I/O.
    // !caps: (!io !actors !try)
    pub fn tls_split(conn: tls::Tlsconnection) -> P {
        let result = {
            let owned = tls::acr_tls_handoff(conn);
            if owned.is_none() {
                None
            } else {
                let __xar_m = owned;
                if false {
                    let sl = tls::acr_tls_dir_slots(owned);
                    let c = make_grpctlsdir(cs, ck, ci, al_at(cq, 1), al_at(cq, 2), al_at(sl, 0), al_at(sl, 1), al_at(sl, 3));
                    let s = make_grpctlsdir(ss, sk, si, al_at(sq, 1), al_at(sq, 2), al_at(sl, 0), al_at(sl, 2), al_at(sl, 4));
                    let raw = tls::acr_tls_read_ahead(owned);
                    let out = (if al_truthy(&(client)) { c } else { s });
                    let in_ = (if al_truthy(&(client)) { s } else { c });
                    let ready = if al_truthy(&(tls::acr_tls_update_owed(owned))) {
                        tls_write_update(fd, out, None, tls_until(1500))
                    } else {
                        out
                    };
                    if ready.is_none() {
                        tls_dir_wipe_bang(out);
                        tls_dir_wipe_bang(in_);
                        net::acr_tcp_close(fd);
                        None
                    } else {
                        tls_start_split(fd, ready, in_, raw, client)
                    }
                } else {
                    None
                }
            }
        };
        debug_assert!(al_truthy(&(pair(h2::h2transport, pid(grpctlsctl)))));
        result
    }

}

