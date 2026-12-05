// [Alien pure view (rust) | 19 fns, 2 structs | 11 effectful]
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

pub mod acr_grpc_tls {
    // export: grpc-send, grpctlsdir, make-grpctlsdir, grpctlsdir-secret, grpctlsdir-key, grpctlsdir-iv, grpctlsdir-seq-hi, grpctlsdir-seq-lo, grpctlspost, make-grpctlspost, grpctlspost-parts, grpctlspost-have, grpctlspost-need, tls-until, tls-left, tls-dir-live, tls-dir-next, tls-dir-rotate, tls-record-write, tls-write-update, tls-record-read, tls-ticket-ok, tr-watch, tr-read, tr-write-all, tr-close

    use acr_net as net;

    use acr_h2 as h2;

    use acr_tls as tls;

    use acr_grpc_codec as gc;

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

    /// A single TLS application direction; each actor owns only its own record keys and sequence.
    pub struct GrpcTlsDir {
        pub secret: String,
        pub key: String,
        pub iv: String,
        pub seq_hi: i64,
        pub seq_lo: i64,
    }

    pub fn make_grpctlsdir(secret: String, key: String, iv: String, seq_hi: i64, seq_lo: i64) -> GrpcTlsDir {
        GrpcTlsDir { secret, key, iv, seq_hi, seq_lo }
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

    /// Advance after exactly one successfully authenticated or transmitted record.
    pub fn tls_dir_next(d: GrpcTlsDir) -> GrpcTlsDir {
        let lo = al_wrap((grpctlsdir_seq_lo(d) + 1));
        if (lo > 4294967295) {
            grpctlsdir_with_seq_hi(grpctlsdir_with_seq_lo(d, 0), al_wrap((grpctlsdir_seq_hi(d) + 1)))
        } else {
            grpctlsdir_with_seq_lo(d, lo)
        }
    }

    /// KeyUpdate installs the next traffic secret and restarts this direction at sequence zero.
    pub fn tls_dir_rotate(d: GrpcTlsDir) -> GrpcTlsDir {
        let sec = tls::hkdf_expand_label(grpctlsdir_secret(d), "traffic upd", "", 32);
        make_grpctlsdir(
            sec,
            tls::hkdf_expand_label(sec, "key", "", grpctlsdir_key(d).len()),
            tls::hkdf_expand_label(sec, "iv", "", 12),
            0,
            0
        )
    }

    /// XOR the TLS static IV and padded sequence number, both exactly twelve bytes.
    // local
    fn tls_nonce_xor(iv: String, seq: String, i: i64, acc: Vec<String>) -> String {
        if (i < 0) {
            bytes_concat(acc)
        } else {
            tls_nonce_xor(iv, seq, al_wrap((i - 1)), cons(bytes_byte((al_at(iv, i) ^ al_at(seq, i))), acc))
        }
    }

    /// Derive the nonce from the current direction's record sequence.
    // local
    fn tls_dir_nonce(d: GrpcTlsDir) -> String {
        tls_nonce_xor(grpctlsdir_iv(d), concat(gc::u32_be(0), gc::u32_be(grpctlsdir_seq_hi(d)), gc::u32_be(grpctlsdir_seq_lo(d))), 11, None)
    }

    /// Encrypt one TLSInnerPlaintext using the negotiated cipher's key and the exact outer header as AAD.
    // !caps: !io
    pub fn tls_record_write(fd: i64, d: GrpcTlsDir, typ: i64, body: String, until: i64) -> bool {
        if (!al_truthy(&(tls_dir_live(d)))) {
            None
        } else {
            let key = grpctlsdir_key(d);
            let nonce = tls_dir_nonce(d);
            let header = concat(bytes_byte(23), gc::u16_be(771), gc::u16_be(al_wrap((body.len() + 17))));
            let inner = concat(body, bytes_byte(typ));
            let wire = concat(header, if (key.len() == 16) {
                tls::aes128_gcm_encrypt(key, nonce, header, inner)
            } else {
                tls::aead_encrypt(key, nonce, header, inner)
            });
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

    /// Read exact record bytes under one absolute deadline, even if bytes arrive a little at a time.
    // local
    // !caps: !io
    fn tls_read_exact(fd: i64, n: i64, until: i64, acc: Vec<String>) -> Option<String> {
        if (n == 0) {
            bytes_concat(reverse(acc))
        } else {
            let left = tls_left(until);
            let c = (if (left == 0) { None } else { net::acr_tcp_read_opt(fd, n, left) });
            if (c.is_none() || (c.len() == 0)) {
                None
            } else {
                tls_read_exact(fd, al_wrap((n - c.len())), until, cons(c, acc))
            }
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

    /// Authenticate exactly one encrypted application-epoch record, keeping its type visible.
    // !caps: !io
    pub fn tls_record_read(fd: i64, d: GrpcTlsDir, until: i64) -> Option<(i64, String)> {
        let header = (if al_truthy(&(tls_dir_live(d))) { tls_read_exact(fd, 5, until, None) } else { None });
        if (header.is_none() || (!(al_at(header, 0) == 23)) || (!(gc::rd_u16(header, 1) == 771))) {
            None
        } else {
            let n = gc::rd_u16(header, 3);
            let wire = (if ((n >= 17) && (n <= 16640)) { tls_read_exact(fd, n, until, None) } else { None });
            let key = grpctlsdir_key(d);
            let nonce = tls_dir_nonce(d);
            let inner = (if wire.is_none() { None } else { (if (key.len() == 16) { tls::aes128_gcm_decrypt(key, nonce, header, wire) } else { tls::aead_decrypt(key, nonce, header, wire) }) });
            if inner.is_none() {
                None
            } else {
                tls_inner(inner, al_wrap((inner.len() - 1)))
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

}

