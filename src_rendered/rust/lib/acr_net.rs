// [Alien pure view (rust) | 12 fns, 0 structs | 12 effectful]

pub mod acr_net {
    // export: acr-tcp-listen, acr-tcp-accept, acr-tcp-connect, acr-tcp-read, acr-tcp-write, acr-tcp-close

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_listen(port: Val) -> Val {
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
    fn __acr_rt_tcp_accept(lfd: Val, timeout_ms: Val) -> Val {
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
    fn __acr_rt_tcp_connect(host: Val, port: Val, timeout_ms: Val) -> Val {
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
    fn __acr_rt_tcp_read(fd: Val, max_bytes: Val, timeout_ms: Val) -> Val {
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
    fn __acr_rt_tcp_write(fd: Val, data: Val, timeout_ms: Val) -> Val {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else if ((fd >= 0) && stringp(data) && (timeout_ms >= -1)) {
            0
        } else {
            None
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
    /// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !io
    fn __acr_rt_tcp_close(fd: Val) -> Val {
        let _t = sys_time_ns();
        if (_t == 0) {
            None
        } else {
            (fd >= 0)
        }
    }

    /// Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
    /// Returns (cons listener-fd bound-port) on success, or nil on error.
    // !caps: !io
    pub fn acr_tcp_listen(port: i64) -> Val {
        __acr_rt_tcp_listen(port)
    }

    /// Accept one IPv4 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
    /// Returns client fd on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp_accept(lfd: i64, timeout_ms: i64) -> Val {
        __acr_rt_tcp_accept(lfd, timeout_ms)
    }

    /// Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
    /// Returns connected client fd on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp_connect(host: String, port: i64, timeout_ms: i64) -> Val {
        __acr_rt_tcp_connect(host, port, timeout_ms)
    }

    /// Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
    /// Returns a string ("" on EOF), or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp_read(fd: i64, max_bytes: i64, timeout_ms: i64) -> Val {
        __acr_rt_tcp_read(fd, max_bytes, timeout_ms)
    }

    /// Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
    /// Returns total bytes written on success, or nil on timeout/error.
    // !caps: !io
    pub fn acr_tcp_write(fd: i64, data: String, timeout_ms: i64) -> Val {
        __acr_rt_tcp_write(fd, data, timeout_ms)
    }

    /// Remove TCP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
    // !caps: !io
    pub fn acr_tcp_close(fd: i64) -> Val {
        __acr_rt_tcp_close(fd)
    }

}

