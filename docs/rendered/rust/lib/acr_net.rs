// [Alien pure view (rust) | 95 fns, 0 structs | 55 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_net {
    // export: acr-tcp-listen, acr-tcp-accept, acr-tcp-connect, acr-tcp-read, acr-tcp-write, acr-tcp-close, acr-tcp6-listen, acr-tcp6-connect, acr-net-sendfile, acr-net-sendfile-with-head, acr-net-sendfile-status, acr-udp-bind, acr-udp-send-to, acr-udp-recv-from, acr-udp-close, acr-net-splice, acr-net-uring-probe, acr-tcp-listen-opt, acr-tcp-accept-opt, acr-tcp-connect-opt, acr-tcp-read-opt, acr-tcp-write-opt, acr-tcp-listen-reuseport, acr-tcp-listen-reuseport-opt, acr-tcp6-listen-opt, acr-tcp6-connect-opt, acr-tcp6-listen-reuseport, acr-tcp6-listen-reuseport-opt, acr-udp-bind-opt, acr-udp-send-to-opt, acr-udp-recv-from-opt, acr-dns-query-server, acr-dns-resolve, acr-monotonic-ns

    /// Bound socket descriptor and port pair returned by TCP/UDP listen and bind calls.
    pub type FdPort = (i64, i64);

    /// UDP datagram list carrying payload string, peer IP string, and peer port integer.
    pub type UdpDatagram = (String, (String, Vec<i64>));

    /// Numeric scanner result pairing next byte offset (or run start) with parsed value (or run length).
    pub type ParsePosVal = (i64, i64);

    /// Parsed RFC-1035 DNS response pairing status symbol 'ok with resolved IP strings.
    pub type DnsParsedResp = (Symbol, Vec<String>);

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_listen(port: i64) -> Option<FdPort> {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else {
            cons(port, 0)
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_accept) lfd timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_accept(lfd: i64, timeout_ms: i64) -> Option<i64> {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else if (timeout_ms < 0) {
            lfd
        } else {
            0
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_connect) host port timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_connect(host: String, port: i64, timeout_ms: i64) -> Option<i64> {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else if (stringp(host) && (timeout_ms >= -1)) {
            port
        } else {
            0
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_read) fd max-bytes timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_read(fd: i64, max_bytes: i64, timeout_ms: i64) -> Option<String> {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else if ((fd >= 0) && (max_bytes >= 0) && (timeout_ms >= -1)) {
            ""
        } else {
            None
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_write) fd data timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_write(fd: i64, data: AlienVal<(String, XferSpec)>, timeout_ms: i64) -> Option<i64> {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else if ((fd >= 0) && stringp(data) && (timeout_ms >= -1)) {
            0
        } else {
            None
        }
    }

    /// Non-inlinable file transfer hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_sendfile) fd
    /// spec timeout-ms). It opens paths, so acr-pass requires it (and so every caller) to hold !io and !fs-ro.
    // local
    // !caps: (!io !fs-ro)
    fn __acr_rt_tcp_sendfile(fd: i64, spec: XferSpec, timeout_ms: i64) -> Option<i64> {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else if ((fd >= 0) && (al_at(spec, 0) == 1) && (timeout_ms >= -1)) {
            0
        } else {
            None
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_close(fd: i64) -> bool {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else {
            (fd >= 0)
        }
    }

    /// Non-inlinable clock hook rewritten to the ACR CLOCK_MONOTONIC runtime routine.
    // local
    // !caps: !io
    fn __acr_rt_monotonic_ns(unused: i64) -> i64 {
        al_wrap((sys_time_ns() + unused))
    }

    /// Returns monotonic nanoseconds for idle expiry and deadlines, never wall-clock time.
    // !caps: !io
    pub fn acr_monotonic_ns() -> i64 {
        __acr_rt_monotonic_ns(0)
    }

    /// Non-inlinable hook stub for SO_REUSEPORT IPv4 TCP listen.
    // local
    // !caps: !io
    fn __acr_rt_tcp_listen_reuseport(port: i64) -> Option<FdPort> {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else {
            cons(port, 0)
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_listen) port).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp6_listen(port: i64) -> Option<FdPort> {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else {
            cons(port, 0)
        }
    }

    /// Non-inlinable hook stub for SO_REUSEPORT IPv6 TCP listen.
    // local
    // !caps: !io
    fn __acr_rt_tcp6_listen_reuseport(port: i64) -> Option<FdPort> {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else {
            cons(port, 0)
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_connect) host port timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp6_connect(host: String, port: i64, timeout_ms: i64) -> Option<i64> {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else if (stringp(host) && (timeout_ms >= -1)) {
            port
        } else {
            0
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_bind) host port).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_udp_bind(host: String, port: i64) -> Option<FdPort> {
        let _t = sys_time_ns();
        if ((_t == 0) || (!stringp(host))) {
            None
        } else {
            cons(port, 0)
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_to) fd host port data timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_udp_send_to(fd: i64, host: String, port: i64, data: String, timeout_ms: i64) -> Option<i64> {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else if ((fd >= 0) && stringp(host) && (port > 0) && stringp(data) && (timeout_ms >= -1)) {
            0
        } else {
            None
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_from) fd max-bytes timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_udp_recv_from(fd: i64, max_bytes: i64, timeout_ms: i64) -> Option<UdpDatagram> {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else if ((fd >= 0) && (max_bytes >= 0) && (timeout_ms >= -1)) {
            cons("", cons("", cons(0, None)))
        } else {
            None
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_close) fd).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_udp_close(fd: i64) -> bool {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else {
            (fd >= 0)
        }
    }

    /// Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
    /// Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
    // !caps: !io
    pub fn acr_tcp_listen_opt(port: i64) -> Option<FdPort> {
        __acr_rt_tcp_listen(port)
    }

    /// Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
    /// Strict Wave-T7 nullable variant returning (? i64).
    // !caps: !io
    pub fn acr_tcp_accept_opt(lfd: i64, timeout_ms: i64) -> Option<i64> {
        __acr_rt_tcp_accept(lfd, timeout_ms)
    }

    /// Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
    /// Strict Wave-T7 nullable variant returning (? i64).
    // !caps: !io
    pub fn acr_tcp_connect_opt(host: String, port: i64, timeout_ms: i64) -> Option<i64> {
        __acr_rt_tcp_connect(host, port, timeout_ms)
    }

    /// Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
    /// Strict Wave-T7 nullable variant returning (? str) ("" on EOF, nil on timeout/error).
    // !caps: !io
    pub fn acr_tcp_read_opt(fd: i64, max_bytes: i64, timeout_ms: i64) -> Option<String> {
        __acr_rt_tcp_read(fd, max_bytes, timeout_ms)
    }

    /// Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
    /// Strict Wave-T7 nullable variant returning (? i64).
    // !caps: !io
    pub fn acr_tcp_write_opt(fd: i64, data: String, timeout_ms: i64) -> Option<i64> {
        __acr_rt_tcp_write(fd, data, timeout_ms)
    }

    /// Listen on IPv4 TCP with SO_REUSEPORT, allowing multiple sockets on the same port.
    /// Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
    // !caps: !io
    pub fn acr_tcp_listen_reuseport_opt(port: i64) -> Option<FdPort> {
        __acr_rt_tcp_listen_reuseport(port)
    }

    /// Listen on IPv4 TCP with SO_REUSEPORT (gradual result).
    // !caps: !io
    pub fn acr_tcp_listen_reuseport<R>(port: i64) -> R {
        let v = (if (0 == 1) { sym("compat") } else { __acr_rt_tcp_listen_reuseport(port) });
        v
    }

    /// Listen on IPv6 TCP [::1]:port (or [::]:abs(port) when port < 0; 0 picks an ephemeral port).
    /// Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
    // !caps: !io
    pub fn acr_tcp6_listen_opt(port: i64) -> Option<FdPort> {
        __acr_rt_tcp6_listen(port)
    }

    /// Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
    /// Strict Wave-T7 nullable variant returning (? i64).
    // !caps: !io
    pub fn acr_tcp6_connect_opt(host: String, port: i64, timeout_ms: i64) -> Option<i64> {
        __acr_rt_tcp6_connect(host, port, timeout_ms)
    }

    /// Listen on IPv6 TCP with SO_REUSEPORT, allowing multiple sockets on the same port.
    /// Strict Wave-T7 nullable variant.
    // !caps: !io
    pub fn acr_tcp6_listen_reuseport_opt(port: i64) -> Option<FdPort> {
        __acr_rt_tcp6_listen_reuseport(port)
    }

    /// Listen on IPv6 TCP with SO_REUSEPORT (gradual result).
    // !caps: !io
    pub fn acr_tcp6_listen_reuseport<R>(port: i64) -> R {
        let v = (if (0 == 1) { sym("compat") } else { __acr_rt_tcp6_listen_reuseport(port) });
        v
    }

    /// Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
    /// Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
    // !caps: !io
    pub fn acr_udp_bind_opt(host: String, port: i64) -> Option<FdPort> {
        __acr_rt_udp_bind(host, port)
    }

    /// Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
    /// Strict Wave-T7 nullable variant returning (? i64).
    // !caps: !io
    pub fn acr_udp_send_to_opt(fd: i64, host: String, port: i64, data: String, timeout_ms: i64) -> Option<i64> {
        __acr_rt_udp_send_to(fd, host, port, data, timeout_ms)
    }

    /// Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
    /// Strict Wave-T7 nullable variant returning (? (pair str (pair str (list i64)))).
    // !caps: !io
    pub fn acr_udp_recv_from_opt(fd: i64, max_bytes: i64, timeout_ms: i64) -> Option<UdpDatagram> {
        __acr_rt_udp_recv_from(fd, max_bytes, timeout_ms)
    }

    /// Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
    /// Returns (cons listener-fd bound-port) on success, or nil on error.
    // !caps: !io
    pub fn acr_tcp_listen<R>(port: i64) -> R {
        let v = (if (0 == 1) { sym("compat") } else { __acr_rt_tcp_listen(port) });
        v
    }

    /// Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
    /// Returns client fd on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp_accept<R>(lfd: i64, timeout_ms: i64) -> R {
        let v = (if (0 == 1) { sym("compat") } else { __acr_rt_tcp_accept(lfd, timeout_ms) });
        v
    }

    /// Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
    /// Returns connected client fd on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp_connect<R>(host: String, port: i64, timeout_ms: i64) -> R {
        let v = (if (0 == 1) { sym("compat") } else { __acr_rt_tcp_connect(host, port, timeout_ms) });
        v
    }

    /// Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
    /// Returns a string ("" on EOF), or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp_read<R>(fd: i64, max_bytes: i64, timeout_ms: i64) -> R {
        let v = (if (0 == 1) { sym("compat") } else { __acr_rt_tcp_read(fd, max_bytes, timeout_ms) });
        v
    }

    /// Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
    /// Returns total bytes written on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp_write<R>(fd: i64, data: String, timeout_ms: i64) -> R {
        let v = (if (0 == 1) { sym("compat") } else { __acr_rt_tcp_write(fd, data, timeout_ms) });
        v
    }

    /// Remove TCP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
    // !caps: !io
    pub fn acr_tcp_close(fd: i64) -> bool {
        __acr_rt_tcp_close(fd)
    }

    /// Listen on IPv6 TCP [::1]:port (or [::]:abs(port) when port < 0; 0 picks an ephemeral port).
    /// Returns (cons listener-fd bound-port) on success, or nil on error.
    // !caps: !io
    pub fn acr_tcp6_listen<R>(port: i64) -> R {
        let v = (if (0 == 1) { sym("compat") } else { __acr_rt_tcp6_listen(port) });
        v
    }

    /// Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
    /// Returns connected client fd on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp6_connect<R>(host: String, port: i64, timeout_ms: i64) -> R {
        let v = (if (0 == 1) { sym("compat") } else { __acr_rt_tcp6_connect(host, port, timeout_ms) });
        v
    }

    /// Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
    /// Returns (cons fd bound-port) on success, or nil on error.
    // !caps: !io
    pub fn acr_udp_bind<R>(host: String, port: i64) -> R {
        let v = (if (0 == 1) { sym("compat") } else { __acr_rt_udp_bind(host, port) });
        v
    }

    /// Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
    /// Returns bytes sent on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_udp_send_to<R>(fd: i64, host: String, port: i64, data: String, timeout_ms: i64) -> R {
        let v = (if (0 == 1) { sym("compat") } else { __acr_rt_udp_send_to(fd, host, port, data, timeout_ms) });
        v
    }

    /// Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
    /// Returns (list payload-str peer-ip-str peer-port) on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_udp_recv_from<R>(fd: i64, max_bytes: i64, timeout_ms: i64) -> R {
        let v = (if (0 == 1) { sym("compat") } else { __acr_rt_udp_recv_from(fd, max_bytes, timeout_ms) });
        v
    }

    /// Remove UDP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
    // !caps: !io
    pub fn acr_udp_close(fd: i64) -> bool {
        __acr_rt_udp_close(fd)
    }

    /// Parse one decimal IPv4 octet starting at pos, returning (cons next-pos val) or nil.
    // local
    fn ipv4_parse_oct(s: String, pos: i64, n: i64, acc: i64, nd: i64) -> Option<ParsePosVal> {
        if (pos >= n) {
            if (nd > 0) {
                cons(pos, acc)
            } else {
                None
            }
        } else {
            let c = al_at(s, pos);
            if ((c >= 48) && (c <= 57)) {
                let nv = al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48))));
                if ((nv > 255) || (nd >= 3)) {
                    None
                } else {
                    ipv4_parse_oct(s, al_wrap((pos + 1)), n, nv, al_wrap((nd + 1)))
                }
            } else if (nd > 0) {
                cons(pos, acc)
            } else {
                None
            }
        }
    }

    /// Check whether s[pos..n) consists of rem remaining dotted-decimal IPv4 octets.
    // local
    fn ipv4_lit_loop(s: String, pos: i64, n: i64, oct: i64) -> bool {
        let r = ipv4_parse_oct(s, pos, n, 0, 0);
        if r.is_none() {
            None
        } else {
            let npos = head(r);
            if (oct == 3) {
                (npos == n)
            } else if ((npos < n) && (al_at(s, npos) == 46)) {
                ipv4_lit_loop(s, al_wrap((npos + 1)), n, al_wrap((oct + 1)))
            } else {
                None
            }
        }
    }

    /// Return t iff s is a valid dotted-decimal IPv4 literal (e.g. "127.0.0.1").
    // local
    fn ipv4_literal_p(s: String) -> bool {
        let n = s.len();
        if ((n < 7) || (n > 15)) {
            None
        } else {
            ipv4_lit_loop(s, 0, n, 0)
        }
    }

    /// Return t iff byte c is an ASCII hexadecimal digit.
    // local
    fn hex_digit_p(c: i64) -> bool {
        (((c >= 48) && (c <= 57)) || (((c >= 97) && (c <= 102)) || ((c >= 65) && (c <= 70))))
    }

    /// Scan 1..4 hex digits starting at pos, returning (cons next-pos count) or nil if > 4 digits.
    // local
    fn ipv6_scan_hex(s: String, pos: i64, n: i64, nd: i64) -> Option<ParsePosVal> {
        if (pos >= n) {
            if (nd > 0) {
                cons(pos, nd)
            } else {
                None
            }
        } else if al_truthy(hex_digit_p(al_at(s, pos))) {
            if (nd >= 4) {
                None
            } else {
                ipv6_scan_hex(s, al_wrap((pos + 1)), n, al_wrap((nd + 1)))
            }
        } else if (nd > 0) {
            cons(pos, nd)
        } else {
            None
        }
    }

    /// Validate IPv6 groups starting at pos with ng groups seen and has-dc tracking "::".
    // local
    fn ipv6_lit_loop(s: String, pos: i64, n: i64, ng: i64, has_dc: bool) -> bool {
        if (pos >= n) {
            if al_truthy(has_dc) {
                (ng < 8)
            } else {
                (ng == 8)
            }
        } else if (ng >= 8) {
            None
        } else {
            let r = ipv6_scan_hex(s, pos, n, 0);
            if r.is_none() {
                None
            } else {
                let npos = head(r);
                if ((npos < n) && (al_at(s, npos) == 46)) {
                    if al_truthy((if (ng > 0) { true } else { has_dc })) {
                        if (ng <= 6) {
                            if al_truthy(ipv4_literal_p((&s[pos..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) {
                                (if al_truthy(has_dc) { (al_wrap((ng + 2)) < 8) } else { (al_wrap((ng + 2)) == 8) })
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else if (npos == n) {
                    if al_truthy(has_dc) {
                        (al_wrap((ng + 1)) < 8)
                    } else {
                        (al_wrap((ng + 1)) == 8)
                    }
                } else if (!(al_at(s, npos) == 58)) {
                    None
                } else if (al_wrap((npos + 1)) == n) {
                    None
                } else if (al_at(s, al_wrap((npos + 1))) == 58) {
                    if al_truthy(has_dc) {
                        None
                    } else {
                        ipv6_lit_loop(s, al_wrap((npos + 2)), n, al_wrap((ng + 1)), true)
                    }
                } else {
                    ipv6_lit_loop(s, al_wrap((npos + 1)), n, al_wrap((ng + 1)), has_dc)
                }
            }
        }
    }

    /// Return t iff s is a valid IPv6 literal (full, compressed ::, or IPv4-mapped).
    // local
    fn ipv6_literal_p(s: String) -> bool {
        let n = s.len();
        if ((n < 2) || (n > 45)) {
            None
        } else if (al_at(s, 0) == 58) {
            if (al_at(s, 1) == 58) {
                ipv6_lit_loop(s, 2, n, 0, true)
            } else {
                None
            }
        } else {
            ipv6_lit_loop(s, 0, n, 0, None)
        }
    }

    /// Collect the decimal octet values of a validated dotted-decimal IPv4 literal s[pos..n).
    // local
    fn ipv4_octets(s: String, pos: i64, n: i64, acc: Vec<i64>) -> Vec<i64> {
        let r = ipv4_parse_oct(s, pos, n, 0, 0);
        if r.is_none() {
            reverse(acc)
        } else {
            let npos = head(r);
            let acc1 = cons(tail(r), acc);
            if (npos < n) {
                ipv4_octets(s, al_wrap((npos + 1)), n, acc1)
            } else {
                reverse(acc1)
            }
        }
    }

    /// Safely read a file via ACR dirty-pool read-file, returning "" on I/O error.
    // local
    // !caps: (!fs-ro !try)
    fn dns_read_file_safe(path: String) -> String {
        let r = xa_try(
            (|| -> String {
                read_file(path)
            })
        );
        if (vecp(r) && al_eq(al_at(r, 0), sym("ok")) && stringp(al_at(r, 1))) {
            al_at(r, 1)
        } else {
            ""
        }
    }

    /// Return t iff byte c is horizontal whitespace (space, tab, or CR).
    // local
    fn dns_ws_p(c: i64) -> bool {
        ((c == 32) || ((c == 9) || (c == 13)))
    }

    /// Skip horizontal whitespace in s[pos..end).
    // local
    fn dns_skip_ws(s: String, pos: i64, end: i64) -> i64 {
        if ((pos >= end) || (!(al_truthy(dns_ws_p(al_at(s, pos)))))) {
            pos
        } else {
            dns_skip_ws(s, al_wrap((pos + 1)), end)
        }
    }

    /// Scan one non-whitespace token in s[pos..end).
    // local
    fn dns_scan_tok(s: String, pos: i64, end: i64) -> i64 {
        if ((pos >= end) || al_truthy(dns_ws_p(al_at(s, pos)))) {
            pos
        } else {
            dns_scan_tok(s, al_wrap((pos + 1)), end)
        }
    }

    /// Find the comment cutoff (# or optionally ;) within s[pos..end).
    // local
    fn dns_strip_comment(s: String, pos: i64, end: i64, semi_p: bool) -> i64 {
        if (pos >= end) {
            end
        } else {
            let c = al_at(s, pos);
            if ((c == 35) || (al_truthy(semi_p) && (c == 59))) {
                pos
            } else {
                dns_strip_comment(s, al_wrap((pos + 1)), end, semi_p)
            }
        }
    }

    /// Split s[pos..end) on horizontal whitespace into a list of non-empty tokens.
    // local
    fn dns_split_ws(s: String, pos: i64, end: i64, acc: Vec<String>) -> Vec<String> {
        let p0 = dns_skip_ws(s, pos, end);
        if (p0 >= end) {
            reverse(acc)
        } else {
            let p1 = dns_scan_tok(s, p0, end);
            dns_split_ws(s, p1, end, cons((&s[p0..p1] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        }
    }

    /// Find the next newline byte (10) in s[pos..n), returning n if none.
    // local
    fn dns_find_nl(s: String, pos: i64, n: i64) -> i64 {
        let idx = bytes_find_byte(s, pos, 10);
        if (idx < 0) {
            n
        } else {
            idx
        }
    }

    /// Return t iff string x already appears in xs.
    // local
    fn dns_str_mem_p(x: String, xs: Vec<String>) -> bool {
        if xs.is_none() {
            None
        } else if (x == head(xs)) {
            true
        } else {
            dns_str_mem_p(x, tail(xs))
        }
    }

    /// Return t iff any hostname token in names matches target-lc case-insensitively.
    // local
    fn dns_host_match_p(target_lc: String, names: Vec<String>) -> bool {
        if names.is_none() {
            None
        } else if (target_lc == string_downcase(head(names))) {
            true
        } else {
            dns_host_match_p(target_lc, tail(names))
        }
    }

    /// Scan /etc/hosts lines collecting all IP addresses matching target-lc.
    // local
    fn dns_hosts_loop(txt: String, pos: i64, n: i64, target_lc: String, acc: Vec<String>) -> Vec<String> {
        if (pos >= n) {
            reverse(acc)
        } else {
            let nl = dns_find_nl(txt, pos, n);
            let lim = dns_strip_comment(txt, pos, nl, None);
            let toks = dns_split_ws(txt, pos, lim, None);
            let next_pos = (if (nl < n) { al_wrap((nl + 1)) } else { n });
            if (pairp(toks) &&
                pairp(tail(toks)) &&
                (al_truthy(ipv4_literal_p(head(toks))) || al_truthy(ipv6_literal_p(head(toks)))) &&
                al_truthy(dns_host_match_p(target_lc, tail(toks))) &&
                (!(al_truthy(dns_str_mem_p(head(toks), acc))))) {
                dns_hosts_loop(txt, next_pos, n, target_lc, cons(head(toks), acc))
            } else {
                dns_hosts_loop(txt, next_pos, n, target_lc, acc)
            }
        }
    }

    /// Look up host in /etc/hosts via ACR dirty read-file, returning matching IP strings or nil.
    // local
    // !caps: (!fs-ro !try)
    fn dns_lookup_hosts(host: String) -> Vec<String> {
        let txt = dns_read_file_safe("/etc/hosts");
        if (txt.len() == 0) {
            None
        } else {
            dns_hosts_loop(txt, 0, txt.len(), string_downcase(host), None)
        }
    }

    /// Scan /etc/resolv.conf lines collecting valid nameserver IP strings.
    // local
    fn dns_resolv_loop(txt: String, pos: i64, n: i64, acc: Vec<String>) -> Vec<String> {
        if (pos >= n) {
            reverse(acc)
        } else {
            let nl = dns_find_nl(txt, pos, n);
            let lim = dns_strip_comment(txt, pos, nl, true);
            let toks = dns_split_ws(txt, pos, lim, None);
            let next_pos = (if (nl < n) { al_wrap((nl + 1)) } else { n });
            if (pairp(toks) &&
                pairp(tail(toks)) &&
                (head(toks) == "nameserver") &&
                (al_truthy(ipv4_literal_p(nth(1, toks))) || al_truthy(ipv6_literal_p(nth(1, toks)))) &&
                (!(al_truthy(dns_str_mem_p(nth(1, toks), acc))))) {
                dns_resolv_loop(txt, next_pos, n, cons(nth(1, toks), acc))
            } else {
                dns_resolv_loop(txt, next_pos, n, acc)
            }
        }
    }

    /// Parse nameserver IPs from /etc/resolv.conf via ACR dirty read-file.
    // local
    // !caps: (!fs-ro !try)
    fn dns_parse_resolv_conf() -> Vec<String> {
        let txt = dns_read_file_safe("/etc/resolv.conf");
        if (txt.len() == 0) {
            None
        } else {
            dns_resolv_loop(txt, 0, txt.len(), None)
        }
    }

    /// Encode an unsigned 16-bit integer as a 2-byte big-endian string.
    // local
    fn dns_u16_bytes(v: i64) -> String {
        bytes_concat(vec![bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255))])
    }

    /// Read an unsigned 16-bit big-endian integer from pkt at byte offset off.
    // local
    fn dns_read_u16(pkt: String, off: i64) -> i64 {
        (al_wrap((al_at(pkt, off) << 8)) | al_at(pkt, al_wrap((off + 1))))
    }

    /// Encode dot-separated hostname labels into RFC-1035 wire QNAME chunks.
    // local
    fn dns_encode_labels(s: String, pos: i64, n: i64, acc: Vec<String>) -> Option<String> {
        if (pos >= n) {
            bytes_concat(reverse(cons(bytes_byte(0), acc)))
        } else {
            let dot0 = bytes_find_byte(s, pos, 46);
            let dot = (if ((dot0 >= 0) && (dot0 < n)) { dot0 } else { -1 });
            let end = (if (dot < 0) { n } else { dot });
            let llen = al_wrap((end - pos));
            if ((llen <= 0) || (llen > 63)) {
                None
            } else {
                let acc1 = cons(
                    (&s[pos..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    cons(bytes_byte(llen), acc)
                );
                if (dot < 0) {
                    bytes_concat(reverse(cons(bytes_byte(0), acc1)))
                } else {
                    dns_encode_labels(s, al_wrap((dot + 1)), n, acc1)
                }
            }
        }
    }

    /// Encode host into an RFC-1035 wire QNAME, returning nil on invalid hostname or empty labels.
    // local
    fn dns_encode_qname(host: String) -> Option<String> {
        let n0 = host.len();
        let n = (if ((n0 > 0) && (al_at(host, al_wrap((n0 - 1))) == 46)) { al_wrap((n0 - 1)) } else { n0 });
        if ((n <= 0) || (n > 253) || (al_at(host, al_wrap((n - 1))) == 46)) {
            None
        } else {
            dns_encode_labels(host, 0, n, None)
        }
    }

    /// Build a complete RFC-1035 standard recursive DNS query packet (RD=1, QDCOUNT=1).
    // local
    fn dns_build_query(txid: i64, host: String, qtype: i64) -> Option<String> {
        let qname = dns_encode_qname(host);
        if qname.is_none() {
            None
        } else {
            bytes_concat(
                vec![
                    dns_u16_bytes(txid),
                    dns_u16_bytes(256),
                    dns_u16_bytes(1),
                    dns_u16_bytes(0),
                    dns_u16_bytes(0),
                    dns_u16_bytes(0),
                    qname,
                    dns_u16_bytes(qtype),
                    dns_u16_bytes(1)
                ]
            )
        }
    }

    /// Validate a DNS name chain at off (>= 12, outside header) with bounded compression jumps (max 16).
    // local
    fn dns_validate_name(pkt: String, off: i64, plen: i64, jumps: i64) -> bool {
        if ((off < 12) || (off >= plen) || (jumps > 16)) {
            None
        } else {
            let b = al_at(pkt, off);
            if (b == 0) {
                true
            } else if ((b & 192) == 192) {
                if (al_wrap((off + 1)) >= plen) {
                    None
                } else {
                    let ptr = (al_wrap(((b & 63) << 8)) | al_at(pkt, al_wrap((off + 1))));
                    dns_validate_name(pkt, ptr, plen, al_wrap((jumps + 1)))
                }
            } else if ((b & 192) == 0) {
                let next = al_wrap((al_wrap((off + 1)) + b));
                if (next > plen) {
                    None
                } else {
                    dns_validate_name(pkt, next, plen, jumps)
                }
            } else {
                None
            }
        }
    }

    /// Skip an RFC-1035 domain name (handling 0xC0 compression pointers safely), returning next offset or -1.
    // local
    fn dns_skip_name(pkt: String, off: i64, plen: i64, jumps: i64) -> i64 {
        if ((off < 12) || (off >= plen) || (jumps > 16)) {
            -1
        } else {
            let b = al_at(pkt, off);
            if (b == 0) {
                al_wrap((off + 1))
            } else if ((b & 192) == 192) {
                if (al_wrap((off + 1)) >= plen) {
                    -1
                } else {
                    let ptr = (al_wrap(((b & 63) << 8)) | al_at(pkt, al_wrap((off + 1))));
                    if al_truthy(dns_validate_name(pkt, ptr, plen, al_wrap((jumps + 1)))) {
                        al_wrap((off + 2))
                    } else {
                        -1
                    }
                }
            } else if ((b & 192) == 0) {
                let next = al_wrap((al_wrap((off + 1)) + b));
                if (next > plen) {
                    -1
                } else {
                    dns_skip_name(pkt, next, plen, jumps)
                }
            } else {
                -1
            }
        }
    }

    /// Skip rem DNS question entries starting at off, returning next offset or -1 on error.
    // local
    fn dns_skip_questions(pkt: String, off: i64, plen: i64, rem: i64) -> i64 {
        if (rem <= 0) {
            off
        } else {
            let off1 = dns_skip_name(pkt, off, plen, 0);
            if ((off1 < 0) || (al_wrap((off1 + 4)) > plen)) {
                -1
            } else {
                dns_skip_questions(pkt, al_wrap((off1 + 4)), plen, al_wrap((rem - 1)))
            }
        }
    }

    /// Format 4 bytes of A-record RDATA at pkt[off..off+4) as dotted-decimal IPv4 string.
    // local
    fn dns_fmt_ipv4_rdata(pkt: String, off: i64) -> String {
        concat((al_at(pkt, off)).to_string(), ".", (al_at(pkt, al_wrap((off + 1)))).to_string(), ".", (al_at(pkt, al_wrap((off + 2)))).to_string(), ".", (al_at(pkt, al_wrap((off + 3)))).to_string())
    }

    /// Format a 16-bit integer v in lowercase hexadecimal without leading zeros.
    // local
    fn dns_hex16_loop(v: i64, sh: i64, started: bool, acc: Vec<String>) -> String {
        if (sh < 0) {
            bytes_concat(reverse(acc))
        } else {
            let nib = ((v >> (sh & 63)) & 15);
            if ((!(nib == 0)) || al_truthy(started) || (sh == 0)) {
                let ch = (if (nib < 10) { al_wrap((48 + nib)) } else { al_wrap((87 + nib)) });
                dns_hex16_loop(v, al_wrap((sh - 4)), true, cons(bytes_byte(ch), acc))
            } else {
                dns_hex16_loop(v, al_wrap((sh - 4)), None, acc)
            }
        }
    }

    /// Extract the 8 big-endian 16-bit groups of an AAAA record at pkt[off..off+16).
    // local
    fn dns_ipv6_words(pkt: String, off: i64, i: i64, acc: Vec<i64>) -> Vec<i64> {
        if (i >= 8) {
            reverse(acc)
        } else {
            dns_ipv6_words(pkt, off, al_wrap((i + 1)), cons(dns_read_u16(pkt, al_wrap((off + al_wrap((i * 2))))), acc))
        }
    }

    /// Find the longest zero-word run of length >= 2 in ws, returning (cons best-pos best-len).
    // local
    fn dns_ipv6_best_run(ws: Vec<i64>, i: i64, cur_pos: i64, cur_len: i64, best_pos: i64, best_len: i64) -> ParsePosVal {
        if ws.is_none() {
            cons(best_pos, best_len)
        } else if (head(ws) == 0) {
            let cp = (if (cur_pos < 0) { i } else { cur_pos });
            let cl = al_wrap((cur_len + 1));
            let better = ((cl >= 2) && (cl > best_len));
            dns_ipv6_best_run(tail(ws), al_wrap((i + 1)), cp, cl, (if al_truthy(better) { cp } else { best_pos }), (if al_truthy(better) { cl } else { best_len }))
        } else {
            dns_ipv6_best_run(tail(ws), al_wrap((i + 1)), -1, 0, best_pos, best_len)
        }
    }

    /// Emit canonical RFC-5952 IPv6 text chunks from 8 16-bit groups.
    // local
    fn dns_fmt_ipv6_loop(ws: Vec<i64>, i: i64, bpos: i64, blen: i64, acc: Vec<String>) -> String {
        if (i >= 8) {
            bytes_concat(reverse(acc))
        } else if ((blen >= 2) && (i == bpos)) {
            dns_fmt_ipv6_loop(ws, al_wrap((i + blen)), bpos, blen, cons("::", acc))
        } else {
            let sep = (if ((i > 0) && (!((blen >= 2) && (i == al_wrap((bpos + blen)))))) { ":" } else { "" });
            let grp = dns_hex16_loop(nth(i, ws), 12, None, None);
            let acc1 = (if (sep.len() > 0) { cons(grp, cons(sep, acc)) } else { cons(grp, acc) });
            dns_fmt_ipv6_loop(ws, al_wrap((i + 1)), bpos, blen, acc1)
        }
    }

    /// Format 16 bytes of AAAA-record RDATA at pkt[off..off+16) as a canonical IPv6 string.
    // local
    fn dns_fmt_ipv6_rdata(pkt: String, off: i64) -> String {
        let ws = dns_ipv6_words(pkt, off, 0, None);
        let br = dns_ipv6_best_run(ws, 0, -1, 0, -1, 0);
        dns_fmt_ipv6_loop(ws, 0, head(br), tail(br), None)
    }

    /// Parse rem DNS answer RRs starting at off, collecting matching A/AAAA IP strings.
    /// Rejects the whole response (returns nil) if any answer RR is truncated or malformed.
    // local
    fn dns_parse_answers(pkt: String, off: i64, plen: i64, rem: i64, want_qtype: i64, acc: Vec<String>) -> Vec<String> {
        if (rem <= 0) {
            reverse(acc)
        } else {
            let off1 = dns_skip_name(pkt, off, plen, 0);
            if ((off1 < 0) || (al_wrap((off1 + 10)) > plen)) {
                None
            } else {
                let rtype = dns_read_u16(pkt, off1);
                let rclass = dns_read_u16(pkt, al_wrap((off1 + 2)));
                let rdlen = dns_read_u16(pkt, al_wrap((off1 + 8)));
                let rdata = al_wrap((off1 + 10));
                let next = al_wrap((rdata + rdlen));
                if (next > plen) {
                    None
                } else {
                    let acc1 = (if ((rclass == 1) && (rtype == 1) && (rdlen == 4) && ((want_qtype == 0) || (want_qtype == 1))) { {
                        let ip = dns_fmt_ipv4_rdata(pkt, rdata);
                        if al_truthy(dns_str_mem_p(ip, acc)) {
                            acc
                        } else {
                            cons(ip, acc)
                        }
                    } } else { (if ((rclass == 1) && (rtype == 28) && (rdlen == 16) && ((want_qtype == 0) || (want_qtype == 28))) { {
                        let ip = dns_fmt_ipv6_rdata(pkt, rdata);
                        if al_truthy(dns_str_mem_p(ip, acc)) {
                            acc
                        } else {
                            cons(ip, acc)
                        }
                    } } else { acc }) });
                    dns_parse_answers(pkt, next, plen, al_wrap((rem - 1)), want_qtype, acc1)
                }
            }
        }
    }

    /// Parse an RFC-1035 DNS response packet, returning (cons 'ok ips) on matching txid or nil on mismatch.
    /// Rejects truncated (TC=1) and error (RCODE != 0) packets with empty result.
    // local
    fn dns_parse_response(pkt: String, expected_txid: i64, want_qtype: i64) -> Option<DnsParsedResp> {
        let plen = pkt.len();
        if (plen < 12) {
            None
        } else {
            let txid = dns_read_u16(pkt, 0);
            let flags = dns_read_u16(pkt, 2);
            if ((!(txid == expected_txid)) || ((flags & 32768) == 0)) {
                None
            } else if ((!((flags & 15) == 0)) || (!((flags & 512) == 0))) {
                cons(sym("ok"), None)
            } else {
                let qdcount = dns_read_u16(pkt, 4);
                let ancount = dns_read_u16(pkt, 6);
                let aoff = dns_skip_questions(pkt, 12, plen, qdcount);
                if (aoff < 0) {
                    cons(sym("ok"), None)
                } else {
                    cons(sym("ok"), dns_parse_answers(pkt, aoff, plen, ancount, want_qtype, None))
                }
            }
        }
    }

    /// Parse one hexadecimal value in s[pos..end) into an i64.
    // local
    fn dns_parse_hex_val(s: String, pos: i64, end: i64, acc: i64) -> i64 {
        if (pos >= end) {
            acc
        } else {
            let c = al_at(s, pos);
            let d = (if ((c >= 48) && (c <= 57)) { al_wrap((c - 48)) } else { (if ((c >= 97) && (c <= 102)) { al_wrap((c - 87)) } else { al_wrap((c - 55)) }) });
            dns_parse_hex_val(s, al_wrap((pos + 1)), end, (al_wrap((acc << 4)) | d))
        }
    }

    /// Prepend n zero 16-bit words onto acc.
    // local
    fn dns_prepend_zeros(n: i64, acc: Vec<i64>) -> Vec<i64> {
        if (n <= 0) {
            acc
        } else {
            dns_prepend_zeros(al_wrap((n - 1)), cons(0, acc))
        }
    }

    /// Parse a dotted-decimal IPv4 tail starting at pos into two 16-bit big-endian words.
    // local
    fn dns_parse_ipv4_words(s: String, pos: i64, n: i64) -> Vec<i64> {
        let r0 = ipv4_parse_oct(s, pos, n, 0, 0);
        if r0.is_none() {
            vec![0, 0]
        } else {
            let r1 = ipv4_parse_oct(s, al_wrap((head(r0) + 1)), n, 0, 0);
            if r1.is_none() {
                vec![0, 0]
            } else {
                let r2 = ipv4_parse_oct(s, al_wrap((head(r1) + 1)), n, 0, 0);
                if r2.is_none() {
                    vec![0, 0]
                } else {
                    let r3 = ipv4_parse_oct(s, al_wrap((head(r2) + 1)), n, 0, 0);
                    if r3.is_none() {
                        vec![0, 0]
                    } else {
                        vec![(al_wrap((tail(r0) << 8)) | tail(r1)), (al_wrap((tail(r2) << 8)) | tail(r3))]
                    }
                }
            }
        }
    }

    /// Parse colon-separated IPv6 groups in s[pos..n) into (cons head-words-rev tail-words-rev).
    // local
    fn dns_parse_ipv6_groups(s: String, pos: i64, n: i64, in_tail: bool, head_2: Vec<i64>, tail_2: Vec<i64>) -> (Vec<i64>, Vec<i64>) {
        if (pos >= n) {
            cons(head_2, tail_2)
        } else {
            let r = ipv6_scan_hex(s, pos, n, 0);
            if r.is_none() {
                cons(head_2, tail_2)
            } else {
                let npos = head(r);
                if ((npos < n) && (al_at(s, npos) == 46)) {
                    let ws = dns_parse_ipv4_words(s, pos, n);
                    let w0 = nth(0, ws);
                    let w1 = nth(1, ws);
                    if al_truthy(in_tail) {
                        cons(head_2, cons(w1, cons(w0, tail_2)))
                    } else {
                        cons(cons(w1, cons(w0, head_2)), tail_2)
                    }
                } else {
                    let w = dns_parse_hex_val(s, pos, npos, 0);
                    let head1 = (if al_truthy(in_tail) { head_2 } else { cons(w, head_2) });
                    let tail1 = (if al_truthy(in_tail) { cons(w, tail_2) } else { tail_2 });
                    if (npos >= n) {
                        cons(head1, tail1)
                    } else if ((al_wrap((npos + 1)) < n) && (al_at(s, al_wrap((npos + 1))) == 58)) {
                        dns_parse_ipv6_groups(s, al_wrap((npos + 2)), n, true, head1, tail1)
                    } else {
                        dns_parse_ipv6_groups(s, al_wrap((npos + 1)), n, in_tail, head1, tail1)
                    }
                }
            }
        }
    }

    /// Canonicalize a nameserver literal into the text rt_acr_fmt_ipv4 / rt_acr_fmt_ipv6 report for its
    /// replies: dotted decimal without leading zeros for IPv4 ("localhost" as 127.0.0.1) and RFC-5952
    /// lowercase form for IPv6. Non-literals are returned unchanged.
    // local
    fn dns_canonical_ip(ip: String) -> String {
        if (ip == "localhost") {
            "127.0.0.1"
        } else if al_truthy(ipv4_literal_p(ip)) {
            let os = ipv4_octets(ip, 0, ip.len(), None);
            concat((nth(0, os)).to_string(), ".", (nth(1, os)).to_string(), ".", (nth(2, os)).to_string(), ".", (nth(3, os)).to_string())
        } else if (!al_truthy(ipv6_literal_p(ip))) {
            ip
        } else {
            let n = ip.len();
            let starts_dc = ((n >= 2) && ((al_at(ip, 0) == 58) && (al_at(ip, 1) == 58)));
            let parsed = if al_truthy(starts_dc) {
                dns_parse_ipv6_groups(ip, 2, n, true, None, None)
            } else {
                dns_parse_ipv6_groups(ip, 0, n, None, None, None)
            };
            let head_2 = reverse(head(parsed));
            let tail_2 = reverse(tail(parsed));
            let zcnt = al_wrap((8 - al_wrap((head_2.len() + tail_2.len()))));
            let ws = append(head_2, dns_prepend_zeros(zcnt, tail_2));
            let br = dns_ipv6_best_run(ws, 0, -1, 0, -1, 0);
            dns_fmt_ipv6_loop(ws, 0, head(br), tail(br), None)
        }
    }

    /// Receive loop on UDP fd waiting for a matching DNS response before deadline-ns.
    /// Accepts only datagrams whose peer equals server-ip (already canonicalized) and server-port.
    // local
    // !caps: !io
    fn dns_recv_loop(fd: i64, txid: i64, qtype: i64, server_ip: String, server_port: i64, deadline_ns: i64) -> Vec<String> {
        let now = sys_time_ns();
        let rem_ns = al_wrap((deadline_ns - now));
        if (rem_ns <= 0) {
            None
        } else {
            let rem_ms0 = al_wrap(al_div(al_wrap((rem_ns + 999999)), 1000000));
            let rem_ms = (if (rem_ms0 < 1) { 1 } else { rem_ms0 });
            let rec = acr_udp_recv_from_opt(fd, 4096, rem_ms);
            if rec.is_none() {
                None
            } else {
                let peer_ip = nth(1, rec);
                let peer_port = nth(2, rec);
                if ((!(peer_ip == server_ip)) || (!(peer_port == server_port))) {
                    dns_recv_loop(fd, txid, qtype, server_ip, server_port, deadline_ns)
                } else {
                    let parsed = dns_parse_response(head(rec), txid, qtype);
                    if pairp(parsed) {
                        tail(parsed)
                    } else {
                        dns_recv_loop(fd, txid, qtype, server_ip, server_port, deadline_ns)
                    }
                }
            }
        }
    }

    /// Send one non-blocking RFC-1035 DNS query (qtype 1=A, 28=AAAA) to server-ip:server-port over UDP.
    /// Returns a list of resolved IP strings, or nil on timeout/NXDOMAIN/error.
    // !caps: !io
    pub fn acr_dns_query_server(host: String, server_ip: String, server_port: i64, qtype: i64, timeout_ms: i64) -> Vec<String> {
        let tmo = (if (timeout_ms <= 0) { 2000 } else { timeout_ms });
        let now = sys_time_ns();
        let txid0 = ((now >> 4) & 65535);
        let txid = (if (txid0 == 0) { 1 } else { txid0 });
        let pkt = dns_build_query(txid, host, qtype);
        if pkt.is_none() {
            None
        } else {
            let canon_srv = dns_canonical_ip(server_ip);
            let bind_host = (if al_truthy(ipv6_literal_p(server_ip)) { "::" } else { "0.0.0.0" });
            let bp = acr_udp_bind_opt(bind_host, 0);
            if bp.is_none() {
                None
            } else {
                let fd = head(bp);
                let sent = acr_udp_send_to_opt(fd, server_ip, server_port, pkt, tmo);
                if sent.is_none() {
                    acr_udp_close(fd);
                    None
                } else {
                    let res = dns_recv_loop(fd, txid, qtype, canon_srv, server_port, al_wrap((sys_time_ns() + al_wrap((tmo * 1000000)))));
                    acr_udp_close(fd);
                    res
                }
            }
        }
    }

    /// Append elements of ys not already in xs (preserving order).
    // local
    fn dns_merge_ips(xs: Vec<String>, ys: Vec<String>) -> Vec<String> {
        if ys.is_none() {
            xs
        } else if al_truthy(dns_str_mem_p(head(ys), xs)) {
            dns_merge_ips(xs, tail(ys))
        } else {
            dns_merge_ips(append(xs, vec![head(ys)]), tail(ys))
        }
    }

    /// Query a list of /etc/resolv.conf nameservers for A and AAAA records until one succeeds,
    /// splitting the remaining timeout budget across all remaining servers so failover can proceed.
    // local
    // !caps: !io
    fn dns_try_servers(host: String, servers: Vec<String>, deadline_ns: i64) -> Vec<String> {
        if servers.is_none() {
            None
        } else {
            let rem_ns = al_wrap((deadline_ns - sys_time_ns()));
            if (rem_ns <= 0) {
                None
            } else {
                let nsrv = servers.len();
                let slots4 = al_wrap((nsrv * 2));
                let per_ms0 = al_wrap(al_div(al_wrap((rem_ns + al_wrap((al_wrap((slots4 * 1000000)) - 1)))), al_wrap((slots4 * 1000000))));
                let per_ms = (if (per_ms0 < 1) { 1 } else { per_ms0 });
                let srv = head(servers);
                let ips4 = acr_dns_query_server(host, srv, 53, 1, per_ms);
                let rem2_ns = al_wrap((deadline_ns - sys_time_ns()));
                let slots6 = al_wrap((slots4 - 1));
                let ips6 = if (rem2_ns > 0) {
                    {
                        let m2 = al_wrap(al_div(al_wrap((rem2_ns + al_wrap((al_wrap((slots6 * 1000000)) - 1)))), al_wrap((slots6 * 1000000))));
                        let t2 = (if (m2 < 1) { 1 } else { m2 });
                        acr_dns_query_server(host, srv, 53, 28, t2)
                    }
                } else {
                    None
                };
                let merged = dns_merge_ips(ips4, ips6);
                if pairp(merged) {
                    merged
                } else {
                    dns_try_servers(host, tail(servers), deadline_ns)
                }
            }
        }
    }

    /// Resolve host to a list of IPv4/IPv6 address strings without blocking OS worker threads.
    /// Checks: (1) direct IPv4/IPv6 literal, (2) /etc/hosts, (3) RFC-1035 UDP queries to /etc/resolv.conf.
    // !caps: (!io !fs-ro !try)
    pub fn acr_dns_resolve(host: String, timeout_ms: i64) -> Vec<String> {
        if (al_truthy(ipv4_literal_p(host)) || al_truthy(ipv6_literal_p(host))) {
            vec![host]
        } else {
            let from_hosts = dns_lookup_hosts(host);
            if pairp(from_hosts) {
                from_hosts
            } else {
                let servers = dns_parse_resolv_conf();
                if servers.is_none() {
                    None
                } else {
                    let tmo = (if (timeout_ms <= 0) { 3000 } else { timeout_ms });
                    dns_try_servers(host, servers, al_wrap((sys_time_ns() + al_wrap((tmo * 1000000)))))
                }
            }
        }
    }

    /// Zero-copy transfer spec #(op path a b head): __acr_rt_tcp_sendfile takes op 1 (write head, then
    /// sendfile b bytes of path from offset a); __acr_rt_tcp_write accepts op 2 (splice b bytes from TCP
    /// handle a) and op 3 (probe io_uring) in place of bytes.
    pub type XferSpec = (i64, String, i64, i64, String);

    /// Zero-copy send of count bytes (count < 0 = to EOF) of regular file path from byte offset onto TCP
    /// socket fd via sendfile(2), with one timeout-ms deadline for the whole transfer (< 0 infinite).
    /// Returns bytes sent (fewer only if the file shrank meanwhile), or nil when path cannot be opened as a
    /// regular file holding count bytes past offset (nothing is sent then), or the socket fails, times
    /// out or the actor is killed. FIFOs and devices are rejected without blocking; cold files may still
    /// block the worker on disk reads, as with any sendfile(2) server.
    // !caps: (!io !fs-ro)
    pub fn acr_net_sendfile(fd: i64, path: String, offset: i64, count: i64, timeout_ms: i64) -> Option<i64> {
        acr_net_sendfile_with_head(fd, "", path, offset, count, timeout_ms)
    }

    /// Like acr-net-sendfile, but first writes head (e.g. HTTP response headers) corked with MSG_MORE so
    /// it shares packets with the file bytes. head is only written once path proved to be a regular file
    /// holding count bytes past offset. Returns head length plus file bytes sent, or nil.
    // !caps: (!io !fs-ro)
    pub fn acr_net_sendfile_with_head(fd: i64, head_2: String, path: String, offset: i64, count: i64, timeout_ms: i64) -> Option<i64> {
        let r = acr_net_sendfile_status(fd, head_2, path, offset, count, timeout_ms);
        if ((!r.is_none()) && (r < 0)) {
            None
        } else {
            r
        }
    }

    /// Like acr-net-sendfile-with-head, but tells a file that cannot be served apart from a socket failure:
    /// returns head length plus file bytes sent, -1 when path is not a regular file holding count bytes past
    /// offset (or the total would not fit a fixnum) and nothing was written, so the caller may still send an
    /// error response, or nil when the socket fails, times out or the actor is killed.
    // !caps: (!io !fs-ro)
    pub fn acr_net_sendfile_status(fd: i64, head_2: String, path: String, offset: i64, count: i64, timeout_ms: i64) -> Option<i64> {
        if ((offset < 0) || (path.len() == 0)) {
            -1
        } else {
            __acr_rt_tcp_sendfile(fd, vec![1, path, offset, count, head_2], timeout_ms)
        }
    }

    /// Zero-copy relay of up to count bytes (count < 0 = until EOF) from TCP socket src-fd onto TCP socket
    /// dst-fd through a kernel pipe via splice(2), with one timeout-ms deadline for the whole relay (< 0
    /// infinite). Closing either socket ends the relay. Returns bytes delivered (fewer when src-fd reached
    /// EOF first), or nil on error, timeout or a kill of the relaying actor.
    // !caps: !io
    pub fn acr_net_splice(src_fd: i64, dst_fd: i64, count: i64, timeout_ms: i64) -> Option<i64> {
        if (src_fd == dst_fd) {
            None
        } else {
            __acr_rt_tcp_write(dst_fd, vec![2, "", src_fd, count, ""], timeout_ms)
        }
    }

    /// Probe whether the kernel grants io_uring rings to this process: 1 when it does, else the negative
    /// errno io_uring_setup(2) returned (-38 ENOSYS, -1 EPERM under a sysctl/seccomp policy, ...).
    /// The ACR reactor always uses epoll, so this is informational and needs no fallback.
    // !caps: !io
    pub fn acr_net_uring_probe() -> i64 {
        let r = __acr_rt_tcp_write(0, vec![3, "", 0, 0, ""], 0);
        if r.is_none() {
            -38
        } else {
            r
        }
    }

}

