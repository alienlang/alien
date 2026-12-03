// [Alien pure view (go) | 12 fns, 0 structs | 12 effectful]
package acr_net

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }

// module acr_net

// export: acr-tcp-listen, acr-tcp-accept, acr-tcp-connect, acr-tcp-read, acr-tcp-write, acr-tcp-close

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp_listen(port any) any {
	_t := sysTimeNs()
	if (_t == 0) {
		return nil
	} else {
		return alCons(port, 0)
	}
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_accept) lfd timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp_accept(lfd any, timeoutMs any) any {
	_t := sysTimeNs()
	if (_t == 0) {
		return nil
	} else if (timeoutMs < 0) {
		return lfd
	} else {
		return 0
	}
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_connect) host port timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp_connect(host any, port any, timeoutMs any) any {
	_t := sysTimeNs()
	if (_t == 0) {
		return nil
	} else if (stringp(host) && (timeoutMs >= -1)) {
		return port
	} else {
		return 0
	}
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_read) fd max-bytes timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp_read(fd any, maxBytes any, timeoutMs any) any {
	_t := sysTimeNs()
	if (_t == 0) {
		return nil
	} else if ((fd >= 0) && (maxBytes >= 0) && (timeoutMs >= -1)) {
		return ""
	} else {
		return nil
	}
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_write) fd data timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp_write(fd any, data any, timeoutMs any) any {
	_t := sysTimeNs()
	if (_t == 0) {
		return nil
	} else if ((fd >= 0) && stringp(data) && (timeoutMs >= -1)) {
		return 0
	} else {
		return nil
	}
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp_close(fd any) any {
	_t := sysTimeNs()
	if (_t == 0) {
		return nil
	} else {
		return (fd >= 0)
	}
}

// Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
// Returns (cons listener-fd bound-port) on success, or nil on error.
// !caps: !io
func acrTcpListen(port int64) any {
	return __acr_rt_tcp_listen(port)
}

// Accept one IPv4 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
// Returns client fd on success, or nil on timeout/error.
// !caps: !io
func acrTcpAccept(lfd int64, timeoutMs int64) any {
	return __acr_rt_tcp_accept(lfd, timeoutMs)
}

// Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
// Returns connected client fd on success, or nil on timeout/error.
// !caps: !io
func acrTcpConnect(host string, port int64, timeoutMs int64) any {
	return __acr_rt_tcp_connect(host, port, timeoutMs)
}

// Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
// Returns a string ("" on EOF), or nil on timeout/error.
// !caps: !io
func acrTcpRead(fd int64, maxBytes int64, timeoutMs int64) any {
	return __acr_rt_tcp_read(fd, maxBytes, timeoutMs)
}

// Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
// Returns total bytes written on success, or nil on timeout/error.
// !caps: !io
func acrTcpWrite(fd int64, data string, timeoutMs int64) any {
	return __acr_rt_tcp_write(fd, data, timeoutMs)
}

// Remove TCP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
// !caps: !io
func acrTcpClose(fd int64) any {
	return __acr_rt_tcp_close(fd)
}

