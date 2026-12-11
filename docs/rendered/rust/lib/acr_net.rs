// [Alien pure view (rust) | 125 fns, 0 structs | 74 effectful]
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

pub mod acr_net {
    // export: acr-tcp-listen, acr-tcp-accept, acr-tcp-connect, acr-tcp-read, acr-tcp-write, acr-tcp-close, acr-tcp-peer-addr, acr-signal-arm, acr-signal-wait, acr-tcp6-listen, acr-tcp6-connect, acr-net-sendfile, acr-net-sendfile-with-head, acr-net-sendfile-status, acr-udp-bind, acr-udp-send-to, acr-udp-recv-from, acr-udp-close, acr-net-splice, acr-net-uring-probe, acr-net-uring-shards, acr-tcp-listen-opt, acr-tcp-accept-opt, acr-tcp-connect-opt, acr-tcp-read-opt, acr-tcp-write-opt, acr-tcp-listen-reuseport, acr-tcp-listen-reuseport-opt, acr-tcp6-listen-opt, acr-tcp6-connect-opt, acr-tcp6-listen-reuseport, acr-tcp6-listen-reuseport-opt, acr-udp-bind-opt, acr-udp-send-to-opt, acr-udp-recv-from-opt, udp-recv-batch, udp-send-batch, acr-udp-set-gro, acr-udp-send-gso, acr-udp-recv-gro, acr-dns-query-server, acr-dns-resolve, acr-monotonic-ns, acr-tcp-owner-cas

    /// Bound socket descriptor and port pair returned by TCP/UDP listen and bind calls.
    pub type FdPort = (i64, i64);

    /// UDP datagram list carrying payload string, peer IP string, and peer port integer.
    pub type UdpDatagram = (String, (String, Vec<i64>));

    /// Numeric scanner result pairing next byte offset (or run start) with parsed value (or run length).
    pub type ParsePosVal = (i64, i64);

    /// Parsed RFC-1035 DNS answer section pairing next byte offset with resolved IP strings.
    pub type DnsAnswersRes = (i64, Vec<String>);

    /// Parsed RFC-1035 DNS response pairing status symbol 'ok with resolved IP strings.
    pub type DnsParsedResp = (Symbol, Vec<String>);

    /// Expand to the exact gradual `compat` wrapper body for one hook call, preserving its dead branch.
    // macro
    pub fn acr_net_compat(call: Val) -> Val {
        vec![sym("let"), vec![vec![sym("v#"), vec![sym("if"), vec![sym("fx="), 0, 1], vec![sym("quote"), sym("compat")], call]]], sym("v#")]
    }

    /// Expand to the exact `if` hook stub body, adding the caller's extra nil condition when given.
    /// Splicing sys-time-ns dynamically keeps the builtin name unqualified in the expanded AST.
    // macro
    pub fn acr_net_hook_if(extra: Val, success: Val) -> Val {
        if extra.is_none() {
            vec![sym("let"), vec![vec![sym("_t#"), vec![string_to_symbol("sys-time-ns")]]], vec![sym("if"), vec![sym("fx="), sym("_t#"), 0], None, success]]
        } else {
            vec![sym("let"), vec![vec![sym("_t#"), vec![string_to_symbol("sys-time-ns")]]], vec![sym("if"), vec![sym("or"), vec![sym("fx="), sym("_t#"), 0], extra], None, success]]
        }
    }

    /// Expand to the exact `cond` hook stub body, guarding the success value and falling back otherwise.
    /// Splicing sys-time-ns dynamically keeps the builtin name unqualified in the expanded AST.
    // macro
    pub fn acr_net_hook_cond(guard: Val, success: Val, failure: Val) -> Val {
        vec![sym("let"), vec![vec![sym("_t#"), vec![string_to_symbol("sys-time-ns")]]], vec![sym("cond"), vec![vec![sym("fx="), sym("_t#"), 0], None], vec![guard, success], vec![true, failure]]]
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_listen(port: i64) -> Option<FdPort> {
        acr_net_hook_if(None, cons(port, 0))
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_accept) lfd timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_accept(lfd: i64, timeout_ms: i64) -> Option<i64> {
        acr_net_hook_cond((timeout_ms < 0), lfd, 0)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_connect) host port timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_connect(host: String, port: i64, timeout_ms: i64) -> Option<i64> {
        acr_net_hook_cond((stringp(host) && (timeout_ms >= -1)), port, 0)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_read) fd max-bytes timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_read(fd: i64, max_bytes: i64, timeout_ms: i64) -> Option<String> {
        acr_net_hook_cond(((fd >= 0) && ((max_bytes >= 0) && (timeout_ms >= -1))), "", None)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_write) fd data timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_write(fd: i64, data: AlienVal<(String, XferSpec)>, timeout_ms: i64) -> Option<i64> {
        acr_net_hook_cond(((fd >= 0) && (stringp(data) && (timeout_ms >= -1))), 0, None)
    }

    /// Non-inlinable file transfer hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_sendfile) fd
    /// spec timeout-ms). It opens paths, so acr-pass requires it (and so every caller) to hold !io and !fs-ro.
    // local
    // !caps: (!io !fs-ro)
    fn __acr_rt_tcp_sendfile(fd: i64, spec: XferSpec, timeout_ms: i64) -> Option<i64> {
        acr_net_hook_cond(((fd >= 0) && ((al_at(spec, 0) == 1) && (timeout_ms >= -1))), 0, None)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_close(fd: i64) -> bool {
        acr_net_hook_if(None, (fd >= 0))
    }

    /// Late-bound address lookup. Keep the effectful call site available to ACR; stock fails closed.
    // local
    // !caps: !io
    fn __acr_rt_tcp_peer_addr(_fd: i64) -> Option<String> {
        let _clock = sys_time_ns();
        None
    }

    /// Late-bound opt-in signal handling. Stock never changes process signal dispositions.
    // local
    // !caps: !io
    fn __acr_rt_signal_arm() -> bool {
        let _clock = sys_time_ns();
        None
    }

    /// Late-bound cooperative wait. Stock has no ACR timer and returns nil without waiting.
    // local
    // !caps: !io
    fn __acr_rt_signal_wait(_timeout_ms: i64) -> Option<i64> {
        let _clock = sys_time_ns();
        None
    }

    /// Non-inlinable runtime hook. Without ACR it fails closed rather than claiming an unchecked owner epoch.
    // local
    // !caps: !io
    fn __acr_rt_tcp_owner_cas(fd: i64, lane: i64, expect: i64, new: i64) -> bool {
        acr_net_hook_cond(((fd < -1) && ((lane == 9) && (expect == new))), true, None)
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

    /// Return the remote IP and port of a live ACR TCP handle, or nil if no IP peer is available.
    // !caps: !io
    pub fn acr_tcp_peer_addr(fd: i64) -> Option<String> {
        __acr_rt_tcp_peer_addr(fd)
    }

    /// Opt in process-wide to collecting SIGINT and SIGTERM until process exit. Call before advertising readiness.
    // !caps: !io
    pub fn acr_signal_arm() -> bool {
        __acr_rt_signal_arm()
    }

    /// Consume a pending SIGINT (2) or SIGTERM (15), waiting cooperatively if needed.
    /// Negative waits indefinitely, zero polls, and expiration or error returns nil.
    // !caps: !io
    pub fn acr_signal_wait(timeout_ms: i64) -> Option<i64> {
        __acr_rt_signal_wait(timeout_ms)
    }

    /// Non-inlinable hook stub for SO_REUSEPORT IPv4 TCP listen.
    // local
    // !caps: !io
    fn __acr_rt_tcp_listen_reuseport(port: i64) -> Option<FdPort> {
        acr_net_hook_if(None, cons(port, 0))
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_listen) port).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp6_listen(port: i64) -> Option<FdPort> {
        acr_net_hook_if(None, cons(port, 0))
    }

    /// Non-inlinable hook stub for SO_REUSEPORT IPv6 TCP listen.
    // local
    // !caps: !io
    fn __acr_rt_tcp6_listen_reuseport(port: i64) -> Option<FdPort> {
        acr_net_hook_if(None, cons(port, 0))
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_connect) host port timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp6_connect(host: String, port: i64, timeout_ms: i64) -> Option<i64> {
        acr_net_hook_cond((stringp(host) && (timeout_ms >= -1)), port, 0)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_bind) host port).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_udp_bind(host: String, port: i64) -> Option<FdPort> {
        acr_net_hook_if((!stringp(host)), cons(port, 0))
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_to) fd host port data timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_udp_send_to(fd: i64, host: String, port: i64, data: String, timeout_ms: i64) -> Option<i64> {
        acr_net_hook_cond(((fd >= 0) && (stringp(host) && ((port > 0) && (stringp(data) && (timeout_ms >= -1))))), 0, None)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_from) fd max-bytes timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_udp_recv_from(fd: i64, max_bytes: i64, timeout_ms: i64) -> Option<UdpDatagram> {
        acr_net_hook_cond(((fd >= 0) && ((max_bytes >= 0) && (timeout_ms >= -1))), cons("", cons("", cons(0, None))), None)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_batch) fd max-bytes max-count timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_udp_recv_batch(fd: i64, max_bytes: i64, max_count: i64, timeout_ms: i64) -> Vec<UdpDatagram> {
        acr_net_hook_cond(((fd >= 0) && ((max_bytes >= 0) && ((max_count > 0) && (timeout_ms >= -1)))), cons(cons("", cons("", cons(0, None))), None), None)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_batch) fd host port pkts timeout-ms).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_udp_send_batch(fd: i64, host: String, port: i64, pkts: Vec<String>, timeout_ms: i64) -> i64 {
        let _t = sys_time_ns();
        if ((_t == 0) || (fd < 0) || (!stringp(host)) || (port <= 0) || (timeout_ms < -1)) {
            -1
        } else if pkts.is_none() {
            0
        } else {
            1
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_set_gro) fd enable).
    // local
    // !caps: !io
    fn __acr_rt_udp_set_gro(fd: i64, enable: bool) -> bool {
        acr_net_hook_if(enable, (fd >= 0))
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_gso) fd host port data seg-size timeout-ms).
    // local
    // !caps: !io
    fn __acr_rt_udp_send_gso(fd: i64, host: String, port: i64, data: String, seg_size: i64, timeout_ms: i64) -> i64 {
        let _t = sys_time_ns();
        if ((_t == 0) ||
            (fd < 0) ||
            (!stringp(host)) ||
            (port <= 0) ||
            (!stringp(data)) ||
            (seg_size <= 0) ||
            (timeout_ms < -1)) {
            -22
        } else {
            data.len()
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_gro) fd max-bytes timeout-ms).
    // local
    // !caps: !io
    fn __acr_rt_udp_recv_gro(fd: i64, max_bytes: i64, timeout_ms: i64) -> Vec<UdpDatagram> {
        acr_net_hook_cond(((fd >= 0) && ((max_bytes > 0) && (timeout_ms >= -1))), cons(cons("", cons("", cons(0, None))), None), None)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_close) fd).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_udp_close(fd: i64) -> bool {
        acr_net_hook_if(None, (fd >= 0))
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
        acr_net_compat(__acr_rt_tcp_listen_reuseport(port))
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
        acr_net_compat(__acr_rt_tcp6_listen_reuseport(port))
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

    /// Receive up to max-count (1..64) UDP datagrams in one recvmmsg(2) syscall (recvfrom fallback on non-Linux).
    /// Returns datagrams in arrival order as (list (list payload peer-ip peer-port)), or nil on timeout/error.
    // !caps: !io
    pub fn udp_recv_batch(fd: i64, max_bytes: i64, max_count: i64, timeout_ms: i64) -> Vec<UdpDatagram> {
        __acr_rt_udp_recv_batch(fd, max_bytes, max_count, timeout_ms)
    }

    /// Send a list of UDP datagram payloads to host:port via sendmmsg(2) (sendto fallback on non-Linux).
    /// Returns the count of datagrams transmitted (>= 0), or -1 on invalid socket/address.
    // !caps: !io
    pub fn udp_send_batch(fd: i64, host: String, port: i64, pkts: Vec<String>, timeout_ms: i64) -> i64 {
        __acr_rt_udp_send_batch(fd, host, port, pkts, timeout_ms)
    }

    /// Enable or disable Linux UDP_GRO (SOL_UDP=17, UDP_GRO=104) on socket fd; nil when unsupported.
    // !caps: !io
    pub fn acr_udp_set_gro(fd: i64, enable: bool) -> bool {
        __acr_rt_udp_set_gro(fd, enable)
    }

    /// Send a coalesced UDP GSO payload via sendmsg(2) with UDP_SEGMENT=seg-size; returns bytes sent or negative errno.
    // !caps: !io
    pub fn acr_udp_send_gso(fd: i64, host: String, port: i64, data: String, seg_size: i64, timeout_ms: i64) -> i64 {
        __acr_rt_udp_send_gso(fd, host, port, data, seg_size, timeout_ms)
    }

    /// Receive one UDP datagram or coalesced UDP_GRO super-datagram, splitting segments into arrival-order UdpDatagrams.
    // !caps: !io
    pub fn acr_udp_recv_gro(fd: i64, max_bytes: i64, timeout_ms: i64) -> Vec<UdpDatagram> {
        __acr_rt_udp_recv_gro(fd, max_bytes, timeout_ms)
    }

    /// Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
    /// Returns (cons listener-fd bound-port) on success, or nil on error.
    // !caps: !io
    pub fn acr_tcp_listen<R>(port: i64) -> R {
        acr_net_compat(__acr_rt_tcp_listen(port))
    }

    /// Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
    /// Returns client fd on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp_accept<R>(lfd: i64, timeout_ms: i64) -> R {
        acr_net_compat(__acr_rt_tcp_accept(lfd, timeout_ms))
    }

    /// Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
    /// Returns connected client fd on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp_connect<R>(host: String, port: i64, timeout_ms: i64) -> R {
        acr_net_compat(__acr_rt_tcp_connect(host, port, timeout_ms))
    }

    /// Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
    /// Returns a string ("" on EOF), or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp_read<R>(fd: i64, max_bytes: i64, timeout_ms: i64) -> R {
        acr_net_compat(__acr_rt_tcp_read(fd, max_bytes, timeout_ms))
    }

    /// Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
    /// Returns total bytes written on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp_write<R>(fd: i64, data: String, timeout_ms: i64) -> R {
        acr_net_compat(__acr_rt_tcp_write(fd, data, timeout_ms))
    }

    /// Atomically claim, split or retire the socket epoch. Lane 0 is the original owner; lanes 1 (TX) and 2 (RX)
    /// are reserved for owners after a duplex handoff. Stale or invalid transitions return nil.
    // !caps: !io
    pub fn acr_tcp_owner_cas(fd: i64, lane: i64, expect: i64, new: i64) -> bool {
        __acr_rt_tcp_owner_cas(fd, lane, expect, new)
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
        acr_net_compat(__acr_rt_tcp6_listen(port))
    }

    /// Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
    /// Returns connected client fd on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp6_connect<R>(host: String, port: i64, timeout_ms: i64) -> R {
        acr_net_compat(__acr_rt_tcp6_connect(host, port, timeout_ms))
    }

    /// Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
    /// Returns (cons fd bound-port) on success, or nil on error.
    // !caps: !io
    pub fn acr_udp_bind<R>(host: String, port: i64) -> R {
        acr_net_compat(__acr_rt_udp_bind(host, port))
    }

    /// Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
    /// Returns bytes sent on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_udp_send_to<R>(fd: i64, host: String, port: i64, data: String, timeout_ms: i64) -> R {
        acr_net_compat(__acr_rt_udp_send_to(fd, host, port, data, timeout_ms))
    }

    /// Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
    /// Returns (list payload-str peer-ip-str peer-port) on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_udp_recv_from<R>(fd: i64, max_bytes: i64, timeout_ms: i64) -> R {
        acr_net_compat(__acr_rt_udp_recv_from(fd, max_bytes, timeout_ms))
    }

    /// Remove UDP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
    // !caps: !io
    pub fn acr_udp_close(fd: i64) -> bool {
        __acr_rt_udp_close(fd)
    }

    /// Scan dotted-decimal IPv4 octets in s[pos..end) without allocating intermediate pairs.
    // local
    fn ipv4_lit_scan(s: String, pos: i64, end: i64, oct: i64, acc: i64, nd: i64) -> bool {
        if (pos >= end) {
            ((oct == 3) && (nd > 0))
        } else {
            let c = al_at(s, pos);
            if ((c >= 48) && (c <= 57)) {
                let nv = al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48))));
                if ((nv > 255) || (nd >= 3)) {
                    None
                } else {
                    ipv4_lit_scan(s, al_wrap((pos + 1)), end, oct, nv, al_wrap((nd + 1)))
                }
            } else if ((c == 46) && (nd > 0) && (oct < 3)) {
                ipv4_lit_scan(s, al_wrap((pos + 1)), end, al_wrap((oct + 1)), 0, 0)
            } else {
                None
            }
        }
    }

    /// Return t iff s[start..end) is a valid dotted-decimal IPv4 literal without allocating substrings.
    // local
    fn ipv4_lit_range_p(s: String, start: i64, end: i64) -> bool {
        let n = al_wrap((end - start));
        if ((n < 7) || (n > 15)) {
            None
        } else {
            ipv4_lit_scan(s, start, end, 0, 0, 0)
        }
    }

    /// Return t iff already-validated IPv4 literal s has no leading zeros in any octet (already canonical).
    // local
    fn ipv4_canonical_p(s: String, pos: i64, n: i64, at_start: bool) -> bool {
        if (pos >= n) {
            true
        } else {
            let c = al_at(s, pos);
            if (c == 46) {
                ipv4_canonical_p(s, al_wrap((pos + 1)), n, true)
            } else if (al_truthy(&(at_start)) &&
                (c == 48) &&
                (al_wrap((pos + 1)) < n) &&
                (!(al_at(s, al_wrap((pos + 1))) == 46))) {
                None
            } else {
                ipv4_canonical_p(s, al_wrap((pos + 1)), n, None)
            }
        }
    }

    /// Return t iff s contains any ASCII uppercase letter A..Z.
    // local
    fn dns_has_upper_p(s: String, pos: i64, n: i64) -> bool {
        if (pos >= n) {
            None
        } else {
            let c = al_at(s, pos);
            if ((c >= 65) && (c <= 90)) {
                true
            } else {
                dns_has_upper_p(s, al_wrap((pos + 1)), n)
            }
        }
    }

    /// Return t iff s is a valid dotted-decimal IPv4 literal (e.g. "127.0.0.1").
    // local
    fn ipv4_literal_p(s: String) -> bool {
        ipv4_lit_range_p(s, 0, s.len())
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

    /// Return t iff byte c is an ASCII hexadecimal digit.
    // local
    fn hex_digit_p(c: i64) -> bool {
        (((c >= 48) && (c <= 57)) || (((c >= 97) && (c <= 102)) || ((c >= 65) && (c <= 70))))
    }

    /// Scan 1..4 ASCII hex digits in s[pos..end), returning the next byte offset or -1 if invalid.
    // local
    fn ipv6_scan_hex_end(s: String, pos: i64, end: i64, nd: i64) -> i64 {
        if (pos >= end) {
            if (nd > 0) {
                pos
            } else {
                -1
            }
        } else if al_truthy(&(hex_digit_p(al_at(s, pos)))) {
            if (nd >= 4) {
                -1
            } else {
                ipv6_scan_hex_end(s, al_wrap((pos + 1)), end, al_wrap((nd + 1)))
            }
        } else if (nd > 0) {
            pos
        } else {
            -1
        }
    }

    /// Validate IPv6 groups in s[pos..end) with ng groups seen and has-dc tracking "::", zero allocations.
    // local
    fn ipv6_lit_loop(s: String, pos: i64, end: i64, ng: i64, has_dc: bool) -> bool {
        if (pos >= end) {
            if al_truthy(&(has_dc)) {
                (ng < 8)
            } else {
                (ng == 8)
            }
        } else if (ng >= 8) {
            None
        } else {
            let npos = ipv6_scan_hex_end(s, pos, end, 0);
            if (npos < 0) {
                None
            } else if ((npos < end) && (al_at(s, npos) == 46)) {
                if al_truthy(&((if (ng > 0) { true } else { has_dc }))) {
                    if (ng <= 6) {
                        if al_truthy(&(ipv4_lit_range_p(s, pos, end))) {
                            (if al_truthy(&(has_dc)) { (al_wrap((ng + 2)) < 8) } else { (al_wrap((ng + 2)) == 8) })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else if (npos == end) {
                if al_truthy(&(has_dc)) {
                    (al_wrap((ng + 1)) < 8)
                } else {
                    (al_wrap((ng + 1)) == 8)
                }
            } else if (!(al_at(s, npos) == 58)) {
                None
            } else if (al_wrap((npos + 1)) == end) {
                None
            } else if (al_at(s, al_wrap((npos + 1))) == 58) {
                if al_truthy(&(has_dc)) {
                    None
                } else {
                    ipv6_lit_loop(s, al_wrap((npos + 2)), end, al_wrap((ng + 1)), true)
                }
            } else {
                ipv6_lit_loop(s, al_wrap((npos + 1)), end, al_wrap((ng + 1)), has_dc)
            }
        }
    }

    /// Return t iff s[start..end) is a valid IPv6 literal without allocating substrings.
    // local
    fn ipv6_lit_range_p(s: String, start: i64, end: i64) -> bool {
        let n = al_wrap((end - start));
        if ((n < 2) || (n > 45)) {
            None
        } else if (al_at(s, start) == 58) {
            if (al_at(s, al_wrap((start + 1))) == 58) {
                ipv6_lit_loop(s, al_wrap((start + 2)), end, 0, true)
            } else {
                None
            }
        } else {
            ipv6_lit_loop(s, start, end, 0, None)
        }
    }

    /// Return t iff s is a valid IPv6 literal (full, compressed ::, or IPv4-mapped).
    // local
    fn ipv6_literal_p(s: String) -> bool {
        ipv6_lit_range_p(s, 0, s.len())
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
        if ((pos >= end) || (!(al_truthy(&(dns_ws_p(al_at(s, pos))))))) {
            pos
        } else {
            dns_skip_ws(s, al_wrap((pos + 1)), end)
        }
    }

    /// Scan one non-whitespace token in s[pos..end).
    // local
    fn dns_scan_tok(s: String, pos: i64, end: i64) -> i64 {
        if ((pos >= end) || al_truthy(&(dns_ws_p(al_at(s, pos))))) {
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
            if ((c == 35) || (al_truthy(&(semi_p)) && (c == 59))) {
                pos
            } else {
                dns_strip_comment(s, al_wrap((pos + 1)), end, semi_p)
            }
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

    /// Return t iff s[pos..pos+tlen) equals already-lowercased target-lc ASCII case-insensitively.
    // local
    fn dns_ascii_eq_lc_p(s: String, pos: i64, target_lc: String, ti: i64, tlen: i64) -> bool {
        if (ti >= tlen) {
            true
        } else {
            let c0 = al_at(s, al_wrap((pos + ti)));
            let c = (if ((c0 >= 65) && (c0 <= 90)) { al_wrap((c0 + 32)) } else { c0 });
            if (c == al_at(target_lc, ti)) {
                dns_ascii_eq_lc_p(s, pos, target_lc, al_wrap((ti + 1)), tlen)
            } else {
                None
            }
        }
    }

    /// Scan whitespace-separated hostname tokens in txt[pos..lim) for an ASCII case-insensitive match to target-lc.
    // local
    fn dns_hosts_line_match_p(txt: String, pos: i64, lim: i64, target_lc: String, tlen: i64) -> bool {
        let p0 = dns_skip_ws(txt, pos, lim);
        if (p0 >= lim) {
            None
        } else {
            let p1 = dns_scan_tok(txt, p0, lim);
            if ((al_wrap((p1 - p0)) == tlen) && al_truthy(&(dns_ascii_eq_lc_p(txt, p0, target_lc, 0, tlen)))) {
                true
            } else {
                dns_hosts_line_match_p(txt, p1, lim, target_lc, tlen)
            }
        }
    }

    /// Scan /etc/hosts lines collecting all IP addresses matching target-lc without allocating on skipped lines.
    // local
    fn dns_hosts_loop(txt: String, pos: i64, n: i64, target_lc: String, tlen: i64, acc: Vec<String>) -> Vec<String> {
        if (pos >= n) {
            reverse(acc)
        } else {
            let nl = dns_find_nl(txt, pos, n);
            let lim = dns_strip_comment(txt, pos, nl, None);
            let next_pos = (if (nl < n) { al_wrap((nl + 1)) } else { n });
            let ip0 = dns_skip_ws(txt, pos, lim);
            if (ip0 >= lim) {
                dns_hosts_loop(txt, next_pos, n, target_lc, tlen, acc)
            } else {
                let ip1 = dns_scan_tok(txt, ip0, lim);
                if ((ip1 < lim) &&
                    al_truthy(&(dns_hosts_line_match_p(txt, ip1, lim, target_lc, tlen))) &&
                    (al_truthy(&(ipv4_lit_range_p(txt, ip0, ip1))) || al_truthy(&(ipv6_lit_range_p(txt, ip0, ip1))))) {
                    let ip = (&txt[ip0..ip1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    if al_truthy(&(dns_str_mem_p(ip, acc))) {
                        dns_hosts_loop(txt, next_pos, n, target_lc, tlen, acc)
                    } else {
                        dns_hosts_loop(txt, next_pos, n, target_lc, tlen, cons(ip, acc))
                    }
                } else {
                    dns_hosts_loop(txt, next_pos, n, target_lc, tlen, acc)
                }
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
            let hlen = host.len();
            let lc = (if al_truthy(&(dns_has_upper_p(host, 0, hlen))) { string_downcase(host) } else { host });
            dns_hosts_loop(txt, 0, txt.len(), lc, hlen, None)
        }
    }

    /// Scan /etc/resolv.conf lines collecting valid nameserver IP strings without allocating on skipped lines.
    // local
    fn dns_resolv_loop(txt: String, pos: i64, n: i64, acc: Vec<String>) -> Vec<String> {
        if (pos >= n) {
            reverse(acc)
        } else {
            let nl = dns_find_nl(txt, pos, n);
            let lim = dns_strip_comment(txt, pos, nl, true);
            let next_pos = (if (nl < n) { al_wrap((nl + 1)) } else { n });
            let k0 = dns_skip_ws(txt, pos, lim);
            if (k0 >= lim) {
                dns_resolv_loop(txt, next_pos, n, acc)
            } else {
                let k1 = dns_scan_tok(txt, k0, lim);
                if ((al_wrap((k1 - k0)) == 10) && al_truthy(&(string_eq_at(txt, k0, "nameserver")))) {
                    let v0 = dns_skip_ws(txt, k1, lim);
                    if (v0 >= lim) {
                        dns_resolv_loop(txt, next_pos, n, acc)
                    } else {
                        let v1 = dns_scan_tok(txt, v0, lim);
                        if (al_truthy(&(ipv4_lit_range_p(txt, v0, v1))) || al_truthy(&(ipv6_lit_range_p(txt, v0, v1)))) {
                            let ip = (&txt[v0..v1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                            if al_truthy(&(dns_str_mem_p(ip, acc))) {
                                dns_resolv_loop(txt, next_pos, n, acc)
                            } else {
                                dns_resolv_loop(txt, next_pos, n, cons(ip, acc))
                            }
                        } else {
                            dns_resolv_loop(txt, next_pos, n, acc)
                        }
                    }
                } else {
                    dns_resolv_loop(txt, next_pos, n, acc)
                }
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

    /// Read an unsigned 16-bit big-endian integer from pkt at byte offset off.
    // local
    fn dns_read_u16(pkt: String, off: i64) -> i64 {
        (al_wrap((al_at(pkt, off) << 8)) | al_at(pkt, al_wrap((off + 1))))
    }

    /// Return t iff s[pos..end) contains no NUL, ASCII control characters, whitespace, or DEL.
    // local
    fn dns_bytes_clean_p(s: String, pos: i64, end: i64) -> bool {
        if (pos >= end) {
            true
        } else {
            let c = al_at(s, pos);
            if ((c <= 32) || (c == 127)) {
                None
            } else {
                dns_bytes_clean_p(s, al_wrap((pos + 1)), end)
            }
        }
    }

    /// Encode dot-separated hostname labels into RFC-1035 wire QNAME chunks, rejecting empty or control bytes.
    // local
    fn dns_encode_labels(s: String, pos: i64, n: i64, acc: Vec<String>) -> Option<String> {
        if (pos >= n) {
            bytes_concat(reverse(cons(bytes_byte(0), acc)))
        } else {
            let dot0 = bytes_find_byte(s, pos, 46);
            let dot = (if ((dot0 >= 0) && (dot0 < n)) { dot0 } else { -1 });
            let end = (if (dot < 0) { n } else { dot });
            let llen = al_wrap((end - pos));
            if ((llen <= 0) || (llen > 63) || (!(al_truthy(&(dns_bytes_clean_p(s, pos, end)))))) {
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

    /// Encode host into an RFC-1035 wire QNAME, returning nil on invalid hostname, empty labels, or control bytes.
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

    /// Build a complete RFC-1035 standard recursive DNS query packet (RD=1, QDCOUNT=1) from an encoded qname.
    // local
    fn dns_build_query_qname(txid: i64, qname: String, qtype: i64) -> String {
        let hdr0 = bytes_u32((((txid >> 8) & 255) | (al_wrap(((txid & 255) << 8)) | 65536)));
        let hdr1 = bytes_u64(256);
        let tail_2 = bytes_u32((((qtype >> 8) & 255) | (al_wrap(((qtype & 255) << 8)) | 16777216)));
        concat(hdr0, hdr1, qname, tail_2)
    }

    /// Validate a DNS name chain at off with segment lower bound base, cumulative wire length nlen <= 255,
    /// and strictly backward compression pointers (12 <= ptr < base, max 16 hops) preventing loops and forward jumps.
    // local
    fn dns_validate_name(pkt: String, off: i64, base: i64, plen: i64, nlen: i64, jumps: i64) -> bool {
        if ((off < 12) || (off >= plen) || (jumps > 16)) {
            None
        } else {
            let b = al_at(pkt, off);
            if (b == 0) {
                (al_wrap((nlen + 1)) <= 255)
            } else if ((b & 192) == 192) {
                if (al_wrap((off + 1)) >= plen) {
                    None
                } else {
                    let ptr = (al_wrap(((b & 63) << 8)) | al_at(pkt, al_wrap((off + 1))));
                    if ((ptr < 12) || (ptr >= base)) {
                        None
                    } else {
                        dns_validate_name(pkt, ptr, ptr, plen, nlen, al_wrap((jumps + 1)))
                    }
                }
            } else if ((b & 192) == 0) {
                let nlen1 = al_wrap((al_wrap((nlen + 1)) + b));
                let next = al_wrap((al_wrap((off + 1)) + b));
                if ((nlen1 > 254) || (next >= plen)) {
                    None
                } else {
                    dns_validate_name(pkt, next, base, plen, nlen1, jumps)
                }
            } else {
                None
            }
        }
    }

    /// Skip an RFC-1035 domain name starting at off (segment start base, cumulative wire length nlen <= 255),
    /// rejecting forward/header/looping compression pointers and truncated labels. Returns next offset or -1.
    // local
    fn dns_skip_name(pkt: String, off: i64, base: i64, plen: i64, nlen: i64) -> i64 {
        if ((off < 12) || (off >= plen)) {
            -1
        } else {
            let b = al_at(pkt, off);
            if (b == 0) {
                if (al_wrap((nlen + 1)) <= 255) {
                    al_wrap((off + 1))
                } else {
                    -1
                }
            } else if ((b & 192) == 192) {
                if (al_wrap((off + 1)) >= plen) {
                    -1
                } else {
                    let ptr = (al_wrap(((b & 63) << 8)) | al_at(pkt, al_wrap((off + 1))));
                    if ((ptr < 12) || (ptr >= base)) {
                        -1
                    } else if al_truthy(&(dns_validate_name(pkt, ptr, ptr, plen, nlen, 1))) {
                        al_wrap((off + 2))
                    } else {
                        -1
                    }
                }
            } else if ((b & 192) == 0) {
                let nlen1 = al_wrap((al_wrap((nlen + 1)) + b));
                let next = al_wrap((al_wrap((off + 1)) + b));
                if ((nlen1 > 254) || (next >= plen)) {
                    -1
                } else {
                    dns_skip_name(pkt, next, base, plen, nlen1)
                }
            } else {
                -1
            }
        }
    }

    /// Compare rem label bytes in pkt[po..) and qname[qo..) ASCII case-insensitively.
    // local
    fn dns_label_eq_ci_p(pkt: String, po: i64, qname: String, qo: i64, rem: i64) -> bool {
        if (rem <= 0) {
            true
        } else {
            let a0 = al_at(pkt, po);
            let b0 = al_at(qname, qo);
            let a = (if ((a0 >= 65) && (a0 <= 90)) { al_wrap((a0 + 32)) } else { a0 });
            let b = (if ((b0 >= 65) && (b0 <= 90)) { al_wrap((b0 + 32)) } else { b0 });
            if (a == b) {
                dns_label_eq_ci_p(pkt, al_wrap((po + 1)), qname, al_wrap((qo + 1)), al_wrap((rem - 1)))
            } else {
                None
            }
        }
    }

    /// Verify that the uncompressed Question QNAME at pkt[off..plen) matches wire qname case-insensitively.
    /// Returns the byte offset immediately after the Question QNAME, or -1 on mismatch or truncation.
    // local
    fn dns_match_qname(pkt: String, off: i64, plen: i64, qname: String, qoff: i64, qlen: i64) -> i64 {
        if ((qoff >= qlen) || (off >= plen)) {
            -1
        } else {
            let qb = al_at(qname, qoff);
            let pb = al_at(pkt, off);
            if (!(qb == pb)) {
                -1
            } else if (qb == 0) {
                if (al_wrap((qoff + 1)) == qlen) {
                    al_wrap((off + 1))
                } else {
                    -1
                }
            } else if ((al_wrap((al_wrap((qoff + 1)) + qb)) > qlen) || (al_wrap((al_wrap((off + 1)) + pb)) >= plen)) {
                -1
            } else if (!(al_truthy(&(dns_label_eq_ci_p(pkt, al_wrap((off + 1)), qname, al_wrap((qoff + 1)), qb))))) {
                -1
            } else {
                dns_match_qname(pkt, al_wrap((al_wrap((off + 1)) + pb)), plen, qname, al_wrap((al_wrap((qoff + 1)) + qb)), qlen)
            }
        }
    }

    /// Format 4 bytes of A-record RDATA at pkt[off..off+4) as dotted-decimal IPv4 string.
    // local
    fn dns_fmt_ipv4_rdata(pkt: String, off: i64) -> String {
        concat((al_at(pkt, off)).to_string(), ".", (al_at(pkt, al_wrap((off + 1)))).to_string(), ".", (al_at(pkt, al_wrap((off + 2)))).to_string(), ".", (al_at(pkt, al_wrap((off + 3)))).to_string())
    }

    /// Map a 4-bit nibble 0..15 to its lowercase ASCII hex byte code.
    // local
    fn dns_hex_nib(nib: i64) -> i64 {
        if (nib < 10) {
            al_wrap((48 + nib))
        } else {
            al_wrap((87 + nib))
        }
    }

    /// Format a 16-bit integer v in lowercase hexadecimal without leading zeros using at most one slice.
    // local
    fn dns_hex16(v: i64) -> String {
        if (v < 16) {
            bytes_byte(dns_hex_nib(v))
        } else {
            let c0 = dns_hex_nib(((v >> 12) & 15));
            let c1 = dns_hex_nib(((v >> 8) & 15));
            let c2 = dns_hex_nib(((v >> 4) & 15));
            let c3 = dns_hex_nib((v & 15));
            let w4 = bytes_u32((c0 | (al_wrap((c1 << 8)) | (al_wrap((c2 << 16)) | al_wrap((c3 << 24))))));
            if (v >= 4096) {
                w4
            } else if (v >= 256) {
                (&w4[1..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                (&w4[2..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            }
        }
    }

    /// Drop k leading elements from a list of 16-bit words.
    // local
    fn dns_drop_words(ws: Vec<i64>, k: i64) -> Vec<i64> {
        if ((k <= 0) || ws.is_none()) {
            ws
        } else {
            dns_drop_words(tail(ws), al_wrap((k - 1)))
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
            dns_ipv6_best_run(tail(ws), al_wrap((i + 1)), cp, cl, (if al_truthy(&(better)) { cp } else { best_pos }), (if al_truthy(&(better)) { cl } else { best_len }))
        } else {
            dns_ipv6_best_run(tail(ws), al_wrap((i + 1)), -1, 0, best_pos, best_len)
        }
    }

    /// Emit canonical RFC-5952 IPv6 text chunks from remaining 16-bit groups starting at index i.
    // local
    fn dns_fmt_ipv6_loop(ws: Vec<i64>, i: i64, bpos: i64, blen: i64, acc: Vec<String>) -> String {
        if ((i >= 8) || ws.is_none()) {
            bytes_concat(reverse(acc))
        } else if ((blen >= 2) && (i == bpos)) {
            dns_fmt_ipv6_loop(dns_drop_words(ws, blen), al_wrap((i + blen)), bpos, blen, cons("::", acc))
        } else {
            let need_sep = ((i > 0) && (!((blen >= 2) && (i == al_wrap((bpos + blen))))));
            let grp = dns_hex16(head(ws));
            let acc1 = (if al_truthy(&(need_sep)) { cons(grp, cons(":", acc)) } else { cons(grp, acc) });
            dns_fmt_ipv6_loop(tail(ws), al_wrap((i + 1)), bpos, blen, acc1)
        }
    }

    /// Format 16 bytes of AAAA-record RDATA at pkt[off..off+16) as a canonical IPv6 string.
    // local
    fn dns_fmt_ipv6_rdata(pkt: String, off: i64) -> String {
        let ws = dns_ipv6_words(pkt, off, 0, None);
        let br = dns_ipv6_best_run(ws, 0, -1, 0, -1, 0);
        dns_fmt_ipv6_loop(ws, 0, head(br), tail(br), None)
    }

    /// Skip and validate rem Authority/Additional RRs starting at off, returning next offset or -1 on error.
    // local
    fn dns_skip_rrs(pkt: String, off: i64, plen: i64, rem: i64) -> i64 {
        if (rem <= 0) {
            off
        } else {
            let off1 = dns_skip_name(pkt, off, off, plen, 0);
            if ((off1 < 0) || (al_wrap((off1 + 10)) > plen)) {
                -1
            } else {
                let rdlen = dns_read_u16(pkt, al_wrap((off1 + 8)));
                let next = al_wrap((al_wrap((off1 + 10)) + rdlen));
                if (next > plen) {
                    -1
                } else {
                    dns_skip_rrs(pkt, next, plen, al_wrap((rem - 1)))
                }
            }
        }
    }

    /// Parse rem DNS answer RRs starting at off, returning (cons next-off ips) or nil on any malformed RR.
    /// Rejects truncated RRs, bad names, and IN A / AAAA records with invalid RDLENGTH.
    // local
    fn dns_parse_answers(pkt: String, off: i64, plen: i64, rem: i64, want_qtype: i64, acc: Vec<String>) -> Option<DnsAnswersRes> {
        if (rem <= 0) {
            cons(off, reverse(acc))
        } else {
            let off1 = dns_skip_name(pkt, off, off, plen, 0);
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
                } else if ((rclass == 1) && (rtype == 1) && (!(rdlen == 4))) {
                    None
                } else if ((rclass == 1) && (rtype == 28) && (!(rdlen == 16))) {
                    None
                } else {
                    let acc1 = (if ((rclass == 1) && (rtype == 1) && ((want_qtype == 0) || (want_qtype == 1))) { {
                        let ip = dns_fmt_ipv4_rdata(pkt, rdata);
                        if al_truthy(&(dns_str_mem_p(ip, acc))) {
                            acc
                        } else {
                            cons(ip, acc)
                        }
                    } } else { (if ((rclass == 1) && (rtype == 28) && ((want_qtype == 0) || (want_qtype == 28))) { {
                        let ip = dns_fmt_ipv6_rdata(pkt, rdata);
                        if al_truthy(&(dns_str_mem_p(ip, acc))) {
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
    /// Rejects non-zero OPCODE/RCODE, TC=1, QDCOUNT > 1, mismatched questions, impossible header counts,
    /// and truncated or malformed Answer, Authority, or Additional RRs.
    // local
    fn dns_parse_response(pkt: String, expected_txid: i64, expected_qname: String, want_qtype: i64) -> Option<DnsParsedResp> {
        let plen = pkt.len();
        if (plen < 12) {
            None
        } else {
            let txid = dns_read_u16(pkt, 0);
            let flags = dns_read_u16(pkt, 2);
            if ((!(txid == expected_txid)) || ((flags & 32768) == 0)) {
                None
            } else if ((!((flags & 30720) == 0)) || (!((flags & 15) == 0)) || (!((flags & 512) == 0))) {
                cons(sym("ok"), None)
            } else {
                let qdcount = dns_read_u16(pkt, 4);
                let ancount = dns_read_u16(pkt, 6);
                let nscount = dns_read_u16(pkt, 8);
                let arcount = dns_read_u16(pkt, 10);
                let aoff = if (qdcount == 1) {
                    {
                        let qend = dns_match_qname(pkt, 12, plen, expected_qname, 0, expected_qname.len());
                        if ((qend < 0) || (al_wrap((qend + 4)) > plen)) {
                            -1
                        } else {
                            let qtype = dns_read_u16(pkt, qend);
                            let qclass = dns_read_u16(pkt, al_wrap((qend + 2)));
                            if ((qclass == 1) && ((want_qtype == 0) || (qtype == want_qtype))) {
                                al_wrap((qend + 4))
                            } else {
                                -1
                            }
                        }
                    }
                } else {
                    -1
                };
                let total_rrs = al_wrap((ancount + al_wrap((nscount + arcount))));
                if ((aoff < 0) || (al_wrap((total_rrs * 11)) > al_wrap((plen - aoff)))) {
                    cons(sym("ok"), None)
                } else {
                    let ans = dns_parse_answers(pkt, aoff, plen, ancount, want_qtype, None);
                    if ans.is_none() {
                        cons(sym("ok"), None)
                    } else if (dns_skip_rrs(pkt, head(ans), plen, al_wrap((nscount + arcount))) < 0) {
                        cons(sym("ok"), None)
                    } else {
                        cons(sym("ok"), tail(ans))
                    }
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
            let npos = ipv6_scan_hex_end(s, pos, n, 0);
            if (npos < 0) {
                cons(head_2, tail_2)
            } else if ((npos < n) && (al_at(s, npos) == 46)) {
                let ws = dns_parse_ipv4_words(s, pos, n);
                let w0 = nth(0, ws);
                let w1 = nth(1, ws);
                if al_truthy(&(in_tail)) {
                    cons(head_2, cons(w1, cons(w0, tail_2)))
                } else {
                    cons(cons(w1, cons(w0, head_2)), tail_2)
                }
            } else {
                let w = dns_parse_hex_val(s, pos, npos, 0);
                let head1 = (if al_truthy(&(in_tail)) { head_2 } else { cons(w, head_2) });
                let tail1 = (if al_truthy(&(in_tail)) { cons(w, tail_2) } else { tail_2 });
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

    /// Canonicalize a validated nameserver literal into rt_acr_fmt_ipv4 / rt_acr_fmt_ipv6 form
    /// without re-validating or allocating when already canonical (e.g. "127.0.0.1", "::1", "::").
    // local
    fn dns_canonical_ip(ip: String, is_v4: bool, is_v6: bool) -> String {
        if (ip == "localhost") {
            "127.0.0.1"
        } else if al_truthy(&(is_v4)) {
            let n = ip.len();
            if al_truthy(&(ipv4_canonical_p(ip, 0, n, true))) {
                ip
            } else {
                let os = ipv4_octets(ip, 0, n, None);
                concat((nth(0, os)).to_string(), ".", (nth(1, os)).to_string(), ".", (nth(2, os)).to_string(), ".", (nth(3, os)).to_string())
            }
        } else if (!al_truthy(&(is_v6))) {
            ip
        } else if ((ip == "::1") || (ip == "::")) {
            ip
        } else {
            let n = ip.len();
            let starts_dc = ((n >= 2) && ((al_at(ip, 0) == 58) && (al_at(ip, 1) == 58)));
            let parsed = if al_truthy(&(starts_dc)) {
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

    /// Clamp a positive millisecond timeout to [1, 86400000] (24h) so ns conversion never overflows 61-bit fixnums.
    // local
    fn dns_clamp_timeout(timeout_ms: i64, default_ms: i64) -> i64 {
        if (timeout_ms <= 0) {
            default_ms
        } else if (timeout_ms > 86400000) {
            86400000
        } else {
            timeout_ms
        }
    }

    /// Receive loop on UDP fd waiting for a matching DNS response before deadline-ns.
    /// Accepts only datagrams from server-ip:server-port; counts skips-left only on bad packets from
    /// the queried server so spoofed traffic from unrelated ports cannot abort the query early.
    // local
    // !caps: !io
    fn dns_recv_loop(fd: i64, txid: i64, qname: String, qtype: i64, server_ip: String, server_port: i64, deadline_ns: i64, skips_left: i64) -> Vec<String> {
        let now = sys_time_ns();
        let rem_ns = al_wrap((deadline_ns - now));
        if ((rem_ns <= 0) || (skips_left <= 0)) {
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
                    dns_recv_loop(fd, txid, qname, qtype, server_ip, server_port, deadline_ns, skips_left)
                } else {
                    let parsed = dns_parse_response(head(rec), txid, qname, qtype);
                    if pairp(parsed) {
                        tail(parsed)
                    } else {
                        dns_recv_loop(fd, txid, qname, qtype, server_ip, server_port, deadline_ns, al_wrap((skips_left - 1)))
                    }
                }
            }
        }
    }

    /// Send one non-blocking RFC-1035 DNS query (qtype 1=A, 28=AAAA) to server-ip:server-port over UDP.
    /// Returns a list of resolved IP strings, or nil on timeout/NXDOMAIN/malformed input or response.
    // !caps: !io
    pub fn acr_dns_query_server(host: String, server_ip: String, server_port: i64, qtype: i64, timeout_ms: i64) -> Vec<String> {
        if ((server_port < 1) || (server_port > 65535) || (qtype < 0) || (qtype > 65535)) {
            None
        } else {
            let is_v4 = ipv4_literal_p(server_ip);
            let is_v6 = (if al_truthy(&(is_v4)) { None } else { ipv6_literal_p(server_ip) });
            let srv_ok = if al_truthy(&(is_v4)) {
                is_v4
            } else {
                (if al_truthy(&(is_v6)) { is_v6 } else { (server_ip == "localhost") })
            };
            if (!al_truthy(&(srv_ok))) {
                None
            } else {
                let qname = dns_encode_qname(host);
                if qname.is_none() {
                    None
                } else {
                    let tmo = dns_clamp_timeout(timeout_ms, 2000);
                    let now = sys_time_ns();
                    let txid0 = (((now >> 4) | (now >> 20)) & 65535);
                    let txid = (if (txid0 == 0) { 1 } else { txid0 });
                    let pkt = dns_build_query_qname(txid, qname, qtype);
                    let canon_srv = dns_canonical_ip(server_ip, is_v4, is_v6);
                    let bind_host = (if al_truthy(&(is_v6)) { "::" } else { "0.0.0.0" });
                    let bp = acr_udp_bind_opt(bind_host, 0);
                    if bp.is_none() {
                        None
                    } else {
                        let fd = head(bp);
                        let sent = acr_udp_send_to_opt(fd, canon_srv, server_port, pkt, tmo);
                        if (sent.is_none() || (!(sent == pkt.len()))) {
                            acr_udp_close(fd);
                            None
                        } else {
                            let res = dns_recv_loop(fd, txid, qname, qtype, canon_srv, server_port, al_wrap((sys_time_ns() + al_wrap((tmo * 1000000)))), 256);
                            acr_udp_close(fd);
                            res
                        }
                    }
                }
            }
        }
    }

    /// Collect elements of ys not present in xs or acc (in reverse order).
    // local
    fn dns_merge_filter(xs: Vec<String>, ys: Vec<String>, acc: Vec<String>) -> Vec<String> {
        if ys.is_none() {
            reverse(acc)
        } else if (al_truthy(&(dns_str_mem_p(head(ys), xs))) || al_truthy(&(dns_str_mem_p(head(ys), acc)))) {
            dns_merge_filter(xs, tail(ys), acc)
        } else {
            dns_merge_filter(xs, tail(ys), cons(head(ys), acc))
        }
    }

    /// Append elements of ys not already in xs (preserving order in linear time).
    // local
    fn dns_merge_ips(xs: Vec<String>, ys: Vec<String>) -> Vec<String> {
        if ys.is_none() {
            xs
        } else if xs.is_none() {
            dns_merge_filter(None, ys, None)
        } else {
            let extra = dns_merge_filter(xs, ys, None);
            if extra.is_none() {
                xs
            } else {
                append(xs, extra)
            }
        }
    }

    /// Split remaining budget rem-ns evenly across slots without overflowing 61-bit fixnums.
    // local
    fn dns_slot_timeout_ms(rem_ns: i64, slots: i64) -> i64 {
        let rem_ms = al_wrap(al_div(al_wrap((rem_ns + 999999)), 1000000));
        let s = (if (slots < 1) { 1 } else { slots });
        let per = al_wrap(al_div(al_wrap((rem_ms + al_wrap((s - 1)))), s));
        if (per < 1) {
            1
        } else {
            per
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
                let per_ms = dns_slot_timeout_ms(rem_ns, slots4);
                let srv = head(servers);
                let ips4 = acr_dns_query_server(host, srv, 53, 1, per_ms);
                let rem2_ns = al_wrap((deadline_ns - sys_time_ns()));
                let slots6 = al_wrap((slots4 - 1));
                let ips6 = if (rem2_ns > 0) {
                    acr_dns_query_server(host, srv, 53, 28, dns_slot_timeout_ms(rem2_ns, slots6))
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
        let hlen = host.len();
        if ((hlen <= 0) || (hlen > 254) || (!(al_truthy(&(dns_bytes_clean_p(host, 0, hlen)))))) {
            None
        } else if (al_truthy(&(ipv4_literal_p(host))) || al_truthy(&(ipv6_literal_p(host)))) {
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
                    let tmo = dns_clamp_timeout(timeout_ms, 3000);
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
    /// This does not select the backend; use acr-net-uring-shards to check what is running.
    // !caps: !io
    pub fn acr_net_uring_probe() -> i64 {
        let r = __acr_rt_tcp_write(0, vec![3, "", 0, 0, ""], 0);
        if r.is_none() {
            -38
        } else {
            r
        }
    }

    /// Count active io_uring shards without initializing the reactor (0 = inactive or all epoll).
    // !caps: !io
    pub fn acr_net_uring_shards() -> i64 {
        let r = __acr_rt_tcp_write(0, vec![4, "", 0, 0, ""], 0);
        if r.is_none() {
            0
        } else {
            r
        }
    }

}

