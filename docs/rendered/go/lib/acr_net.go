// [Alien pure view (go) | 125 fns, 0 structs | 74 effectful]
package acr_net

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
}
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alList(xs ...any) []any { return xs }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }

// module acr_net

// export: acr-tcp-listen, acr-tcp-accept, acr-tcp-connect, acr-tcp-read, acr-tcp-write, acr-tcp-close, acr-tcp-peer-addr, acr-signal-arm, acr-signal-wait, acr-tcp6-listen, acr-tcp6-connect, acr-net-sendfile, acr-net-sendfile-with-head, acr-net-sendfile-status, acr-udp-bind, acr-udp-send-to, acr-udp-recv-from, acr-udp-close, acr-net-splice, acr-net-uring-probe, acr-net-uring-shards, acr-tcp-listen-opt, acr-tcp-accept-opt, acr-tcp-connect-opt, acr-tcp-read-opt, acr-tcp-write-opt, acr-tcp-listen-reuseport, acr-tcp-listen-reuseport-opt, acr-tcp6-listen-opt, acr-tcp6-connect-opt, acr-tcp6-listen-reuseport, acr-tcp6-listen-reuseport-opt, acr-udp-bind-opt, acr-udp-send-to-opt, acr-udp-recv-from-opt, udp-recv-batch, udp-send-batch, acr-udp-set-gro, acr-udp-send-gso, acr-udp-recv-gro, acr-dns-query-server, acr-dns-resolve, acr-monotonic-ns, acr-tcp-owner-cas

// Bound socket descriptor and port pair returned by TCP/UDP listen and bind calls.
type FdPort = struct{ Head int64; Tail int64 }

// UDP datagram list carrying payload string, peer IP string, and peer port integer.
type UdpDatagram = struct{ Head string; Tail struct{ Head string; Tail []int64 } }

// Numeric scanner result pairing next byte offset (or run start) with parsed value (or run length).
type ParsePosVal = struct{ Head int64; Tail int64 }

// Parsed RFC-1035 DNS answer section pairing next byte offset with resolved IP strings.
type DnsAnswersRes = struct{ Head int64; Tail []string }

// Parsed RFC-1035 DNS response pairing status symbol 'ok with resolved IP strings.
type DnsParsedResp = struct{ Head AlSym; Tail []string }

// Expand to the exact gradual `compat` wrapper body for one hook call, preserving its dead branch.
// macro
func acrNetCompat(call any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("v#"), alList(alSym("if"), alList(alSym("fx="), 0, 1), alList(alSym("quote"), alSym("compat")), alUnquote(call)))), alSym("v#")))
}

// Expand to the exact `if` hook stub body, adding the caller's extra nil condition when given.
// Splicing sys-time-ns dynamically keeps the builtin name unqualified in the expanded AST.
// macro
func acrNetHookIf(extra any, success any) any {
	if (extra == nil) {
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("_t#"), alList(alUnquote(alSym("sys-time-ns"))))), alList(alSym("if"), alList(alSym("fx="), alSym("_t#"), 0), nil, alUnquote(success))))
	} else {
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("_t#"), alList(alUnquote(alSym("sys-time-ns"))))), alList(alSym("if"), alList(alSym("or"), alList(alSym("fx="), alSym("_t#"), 0), alUnquote(extra)), nil, alUnquote(success))))
	}
}

// Expand to the exact `cond` hook stub body, guarding the success value and falling back otherwise.
// Splicing sys-time-ns dynamically keeps the builtin name unqualified in the expanded AST.
// macro
func acrNetHookCond(guard any, success any, failure any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("_t#"), alList(alUnquote(alSym("sys-time-ns"))))), alList(alSym("cond"), alList(alList(alSym("fx="), alSym("_t#"), 0), nil), alList(alUnquote(guard), alUnquote(success)), alList(true, alUnquote(failure)))))
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp_listen(port int64) *FdPort {
	return acrNetHookIf(nil, alCons(port, 0))
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_accept) lfd timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp_accept(lfd int64, timeoutMs int64) *int64 {
	return acrNetHookCond((timeoutMs < 0), lfd, 0)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_connect) host port timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp_connect(host string, port int64, timeoutMs int64) *int64 {
	return acrNetHookCond((stringp(host) && (timeoutMs >= -1)), port, 0)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_read) fd max-bytes timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp_read(fd int64, maxBytes int64, timeoutMs int64) *string {
	return acrNetHookCond(((fd >= 0) && (maxBytes >= 0) && (timeoutMs >= -1)), "", nil)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_write) fd data timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp_write(fd int64, data any /* string | XferSpec */, timeoutMs int64) *int64 {
	return acrNetHookCond(((fd >= 0) && stringp(data) && (timeoutMs >= -1)), 0, nil)
}

// Non-inlinable file transfer hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_sendfile) fd
// spec timeout-ms). It opens paths, so acr-pass requires it (and so every caller) to hold !io and !fs-ro.
// local
// !caps: (!io !fs-ro)
func __acr_rt_tcp_sendfile(fd int64, spec XferSpec, timeoutMs int64) *int64 {
	return acrNetHookCond(((fd >= 0) && (alAt(spec, 0) == 1) && (timeoutMs >= -1)), 0, nil)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp_close(fd int64) bool {
	return acrNetHookIf(nil, (fd >= 0))
}

// Late-bound address lookup. Keep the effectful call site available to ACR; stock fails closed.
// local
// !caps: !io
func __acr_rt_tcp_peer_addr(_fd int64) *string {
	_clock := sysTimeNs()
	return nil
}

// Late-bound opt-in signal handling. Stock never changes process signal dispositions.
// local
// !caps: !io
func __acr_rt_signal_arm() bool {
	_clock := sysTimeNs()
	return nil
}

// Late-bound cooperative wait. Stock has no ACR timer and returns nil without waiting.
// local
// !caps: !io
func __acr_rt_signal_wait(_timeoutMs int64) *int64 {
	_clock := sysTimeNs()
	return nil
}

// Non-inlinable runtime hook. Without ACR it fails closed rather than claiming an unchecked owner epoch.
// local
// !caps: !io
func __acr_rt_tcp_owner_cas(fd int64, lane int64, expect int64, new_2 int64) bool {
	return acrNetHookCond(((fd < -1) && (lane == 9) && (expect == new_2)), true, nil)
}

// Non-inlinable clock hook rewritten to the ACR CLOCK_MONOTONIC runtime routine.
// local
// !caps: !io
func __acr_rt_monotonic_ns(unused int64) int64 {
	return alWrap((sysTimeNs() + unused))
}

// Returns monotonic nanoseconds for idle expiry and deadlines, never wall-clock time.
// !caps: !io
func acrMonotonicNs() int64 {
	return __acr_rt_monotonic_ns(0)
}

// Return the remote IP and port of a live ACR TCP handle, or nil if no IP peer is available.
// !caps: !io
func acrTcpPeerAddr(fd int64) *string {
	return __acr_rt_tcp_peer_addr(fd)
}

// Opt in process-wide to collecting SIGINT and SIGTERM until process exit. Call before advertising readiness.
// !caps: !io
func acrSignalArm() bool {
	return __acr_rt_signal_arm()
}

// Consume a pending SIGINT (2) or SIGTERM (15), waiting cooperatively if needed.
// Negative waits indefinitely, zero polls, and expiration or error returns nil.
// !caps: !io
func acrSignalWait(timeoutMs int64) *int64 {
	return __acr_rt_signal_wait(timeoutMs)
}

// Non-inlinable hook stub for SO_REUSEPORT IPv4 TCP listen.
// local
// !caps: !io
func __acr_rt_tcp_listen_reuseport(port int64) *FdPort {
	return acrNetHookIf(nil, alCons(port, 0))
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_listen) port).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp6_listen(port int64) *FdPort {
	return acrNetHookIf(nil, alCons(port, 0))
}

// Non-inlinable hook stub for SO_REUSEPORT IPv6 TCP listen.
// local
// !caps: !io
func __acr_rt_tcp6_listen_reuseport(port int64) *FdPort {
	return acrNetHookIf(nil, alCons(port, 0))
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_connect) host port timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_tcp6_connect(host string, port int64, timeoutMs int64) *int64 {
	return acrNetHookCond((stringp(host) && (timeoutMs >= -1)), port, 0)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_bind) host port).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_udp_bind(host string, port int64) *FdPort {
	return acrNetHookIf((!stringp(host)), alCons(port, 0))
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_to) fd host port data timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_udp_send_to(fd int64, host string, port int64, data string, timeoutMs int64) *int64 {
	return acrNetHookCond(
		((fd >= 0) && stringp(host) && (port > 0) && stringp(data) && (timeoutMs >= -1)),
		0,
		nil,
	)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_from) fd max-bytes timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_udp_recv_from(fd int64, maxBytes int64, timeoutMs int64) *UdpDatagram {
	return acrNetHookCond(
		((fd >= 0) && (maxBytes >= 0) && (timeoutMs >= -1)),
		alCons("", alCons("", alCons(0, nil))),
		nil,
	)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_batch) fd max-bytes max-count timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_udp_recv_batch(fd int64, maxBytes int64, maxCount int64, timeoutMs int64) []UdpDatagram {
	return acrNetHookCond(
		((fd >= 0) && (maxBytes >= 0) && (maxCount > 0) && (timeoutMs >= -1)),
		alCons(alCons("", alCons("", alCons(0, nil))), nil),
		nil,
	)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_batch) fd host port pkts timeout-ms).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_udp_send_batch(fd int64, host string, port int64, pkts []string, timeoutMs int64) int64 {
	_t := sysTimeNs()
	if ((_t == 0) || (fd < 0) || (!stringp(host)) || (port <= 0) || (timeoutMs < -1)) {
		return -1
	} else if (pkts == nil) {
		return 0
	} else {
		return 1
	}
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_set_gro) fd enable).
// local
// !caps: !io
func __acr_rt_udp_set_gro(fd int64, enable bool) bool {
	return acrNetHookIf(enable, (fd >= 0))
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_gso) fd host port data seg-size timeout-ms).
// local
// !caps: !io
func __acr_rt_udp_send_gso(fd int64, host string, port int64, data string, segSize int64, timeoutMs int64) int64 {
	_t := sysTimeNs()
	if ((_t == 0) ||
		(fd < 0) ||
		(!stringp(host)) ||
		(port <= 0) ||
		(!stringp(data)) ||
		(segSize <= 0) ||
		(timeoutMs < -1)) {
		return -22
	} else {
		return alLen(data)
	}
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_gro) fd max-bytes timeout-ms).
// local
// !caps: !io
func __acr_rt_udp_recv_gro(fd int64, maxBytes int64, timeoutMs int64) []UdpDatagram {
	return acrNetHookCond(
		((fd >= 0) && (maxBytes > 0) && (timeoutMs >= -1)),
		alCons(alCons("", alCons("", alCons(0, nil))), nil),
		nil,
	)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_close) fd).
// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !io
func __acr_rt_udp_close(fd int64) bool {
	return acrNetHookIf(nil, (fd >= 0))
}

// Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
// Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
// !caps: !io
func acrTcpListenOpt(port int64) *FdPort {
	return __acr_rt_tcp_listen(port)
}

// Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
// Strict Wave-T7 nullable variant returning (? i64).
// !caps: !io
func acrTcpAcceptOpt(lfd int64, timeoutMs int64) *int64 {
	return __acr_rt_tcp_accept(lfd, timeoutMs)
}

// Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
// Strict Wave-T7 nullable variant returning (? i64).
// !caps: !io
func acrTcpConnectOpt(host string, port int64, timeoutMs int64) *int64 {
	return __acr_rt_tcp_connect(host, port, timeoutMs)
}

// Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
// Strict Wave-T7 nullable variant returning (? str) ("" on EOF, nil on timeout/error).
// !caps: !io
func acrTcpReadOpt(fd int64, maxBytes int64, timeoutMs int64) *string {
	return __acr_rt_tcp_read(fd, maxBytes, timeoutMs)
}

// Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
// Strict Wave-T7 nullable variant returning (? i64).
// !caps: !io
func acrTcpWriteOpt(fd int64, data string, timeoutMs int64) *int64 {
	return __acr_rt_tcp_write(fd, data, timeoutMs)
}

// Listen on IPv4 TCP with SO_REUSEPORT, allowing multiple sockets on the same port.
// Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
// !caps: !io
func acrTcpListenReuseportOpt(port int64) *FdPort {
	return __acr_rt_tcp_listen_reuseport(port)
}

// Listen on IPv4 TCP with SO_REUSEPORT (gradual result).
// !caps: !io
func acrTcpListenReuseport[R any](port int64) R {
	return acrNetCompat(__acr_rt_tcp_listen_reuseport(port))
}

// Listen on IPv6 TCP [::1]:port (or [::]:abs(port) when port < 0; 0 picks an ephemeral port).
// Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
// !caps: !io
func acrTcp6ListenOpt(port int64) *FdPort {
	return __acr_rt_tcp6_listen(port)
}

// Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
// Strict Wave-T7 nullable variant returning (? i64).
// !caps: !io
func acrTcp6ConnectOpt(host string, port int64, timeoutMs int64) *int64 {
	return __acr_rt_tcp6_connect(host, port, timeoutMs)
}

// Listen on IPv6 TCP with SO_REUSEPORT, allowing multiple sockets on the same port.
// Strict Wave-T7 nullable variant.
// !caps: !io
func acrTcp6ListenReuseportOpt(port int64) *FdPort {
	return __acr_rt_tcp6_listen_reuseport(port)
}

// Listen on IPv6 TCP with SO_REUSEPORT (gradual result).
// !caps: !io
func acrTcp6ListenReuseport[R any](port int64) R {
	return acrNetCompat(__acr_rt_tcp6_listen_reuseport(port))
}

// Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
// Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
// !caps: !io
func acrUdpBindOpt(host string, port int64) *FdPort {
	return __acr_rt_udp_bind(host, port)
}

// Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
// Strict Wave-T7 nullable variant returning (? i64).
// !caps: !io
func acrUdpSendToOpt(fd int64, host string, port int64, data string, timeoutMs int64) *int64 {
	return __acr_rt_udp_send_to(fd, host, port, data, timeoutMs)
}

// Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
// Strict Wave-T7 nullable variant returning (? (pair str (pair str (list i64)))).
// !caps: !io
func acrUdpRecvFromOpt(fd int64, maxBytes int64, timeoutMs int64) *UdpDatagram {
	return __acr_rt_udp_recv_from(fd, maxBytes, timeoutMs)
}

// Receive up to max-count (1..64) UDP datagrams in one recvmmsg(2) syscall (recvfrom fallback on non-Linux).
// Returns datagrams in arrival order as (list (list payload peer-ip peer-port)), or nil on timeout/error.
// !caps: !io
func udpRecvBatch(fd int64, maxBytes int64, maxCount int64, timeoutMs int64) []UdpDatagram {
	return __acr_rt_udp_recv_batch(fd, maxBytes, maxCount, timeoutMs)
}

// Send a list of UDP datagram payloads to host:port via sendmmsg(2) (sendto fallback on non-Linux).
// Returns the count of datagrams transmitted (>= 0), or -1 on invalid socket/address.
// !caps: !io
func udpSendBatch(fd int64, host string, port int64, pkts []string, timeoutMs int64) int64 {
	return __acr_rt_udp_send_batch(fd, host, port, pkts, timeoutMs)
}

// Enable or disable Linux UDP_GRO (SOL_UDP=17, UDP_GRO=104) on socket fd; nil when unsupported.
// !caps: !io
func acrUdpSetGro(fd int64, enable bool) bool {
	return __acr_rt_udp_set_gro(fd, enable)
}

// Send a coalesced UDP GSO payload via sendmsg(2) with UDP_SEGMENT=seg-size; returns bytes sent or negative errno.
// !caps: !io
func acrUdpSendGso(fd int64, host string, port int64, data string, segSize int64, timeoutMs int64) int64 {
	return __acr_rt_udp_send_gso(fd, host, port, data, segSize, timeoutMs)
}

// Receive one UDP datagram or coalesced UDP_GRO super-datagram, splitting segments into arrival-order UdpDatagrams.
// !caps: !io
func acrUdpRecvGro(fd int64, maxBytes int64, timeoutMs int64) []UdpDatagram {
	return __acr_rt_udp_recv_gro(fd, maxBytes, timeoutMs)
}

// Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
// Returns (cons listener-fd bound-port) on success, or nil on error.
// !caps: !io
func acrTcpListen[R any](port int64) R {
	return acrNetCompat(__acr_rt_tcp_listen(port))
}

// Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
// Returns client fd on success, or nil on timeout/error.
// !caps: !io
func acrTcpAccept[R any](lfd int64, timeoutMs int64) R {
	return acrNetCompat(__acr_rt_tcp_accept(lfd, timeoutMs))
}

// Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
// Returns connected client fd on success, or nil on timeout/error.
// !caps: !io
func acrTcpConnect[R any](host string, port int64, timeoutMs int64) R {
	return acrNetCompat(__acr_rt_tcp_connect(host, port, timeoutMs))
}

// Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
// Returns a string ("" on EOF), or nil on timeout/error.
// !caps: !io
func acrTcpRead[R any](fd int64, maxBytes int64, timeoutMs int64) R {
	return acrNetCompat(__acr_rt_tcp_read(fd, maxBytes, timeoutMs))
}

// Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
// Returns total bytes written on success, or nil on timeout/error.
// !caps: !io
func acrTcpWrite[R any](fd int64, data string, timeoutMs int64) R {
	return acrNetCompat(__acr_rt_tcp_write(fd, data, timeoutMs))
}

// Atomically claim, split or retire the socket epoch. Lane 0 is the original owner; lanes 1 (TX) and 2 (RX)
// are reserved for owners after a duplex handoff. Stale or invalid transitions return nil.
// !caps: !io
func acrTcpOwnerCas(fd int64, lane int64, expect int64, new_2 int64) bool {
	return __acr_rt_tcp_owner_cas(fd, lane, expect, new_2)
}

// Remove TCP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
// !caps: !io
func acrTcpClose(fd int64) bool {
	return __acr_rt_tcp_close(fd)
}

// Listen on IPv6 TCP [::1]:port (or [::]:abs(port) when port < 0; 0 picks an ephemeral port).
// Returns (cons listener-fd bound-port) on success, or nil on error.
// !caps: !io
func acrTcp6Listen[R any](port int64) R {
	return acrNetCompat(__acr_rt_tcp6_listen(port))
}

// Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
// Returns connected client fd on success, or nil on timeout/error.
// !caps: !io
func acrTcp6Connect[R any](host string, port int64, timeoutMs int64) R {
	return acrNetCompat(__acr_rt_tcp6_connect(host, port, timeoutMs))
}

// Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
// Returns (cons fd bound-port) on success, or nil on error.
// !caps: !io
func acrUdpBind[R any](host string, port int64) R {
	return acrNetCompat(__acr_rt_udp_bind(host, port))
}

// Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
// Returns bytes sent on success, or nil on timeout/error.
// !caps: !io
func acrUdpSendTo[R any](fd int64, host string, port int64, data string, timeoutMs int64) R {
	return acrNetCompat(__acr_rt_udp_send_to(fd, host, port, data, timeoutMs))
}

// Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
// Returns (list payload-str peer-ip-str peer-port) on success, or nil on timeout/error.
// !caps: !io
func acrUdpRecvFrom[R any](fd int64, maxBytes int64, timeoutMs int64) R {
	return acrNetCompat(__acr_rt_udp_recv_from(fd, maxBytes, timeoutMs))
}

// Remove UDP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
// !caps: !io
func acrUdpClose(fd int64) bool {
	return __acr_rt_udp_close(fd)
}

// Scan dotted-decimal IPv4 octets in s[pos..end) without allocating intermediate pairs.
// local
func ipv4LitScan(s string, pos int64, end int64, oct int64, acc int64, nd int64) bool {
	if (pos >= end) {
		return ((oct == 3) && (nd > 0))
	} else {
		c := alAt(s, pos)
		if ((c >= 48) && (c <= 57)) {
			nv := alWrap((alWrap((acc * 10)) + alWrap((c - 48))))
			if ((nv > 255) || (nd >= 3)) {
				return nil
			} else {
				return ipv4LitScan(s, alWrap((pos + 1)), end, oct, nv, alWrap((nd + 1)))
			}
		} else if ((c == 46) && (nd > 0) && (oct < 3)) {
			return ipv4LitScan(s, alWrap((pos + 1)), end, alWrap((oct + 1)), 0, 0)
		} else {
			return nil
		}
	}
}

// Return t iff s[start..end) is a valid dotted-decimal IPv4 literal without allocating substrings.
// local
func ipv4LitRangeP(s string, start int64, end int64) bool {
	n := alWrap((end - start))
	if ((n < 7) || (n > 15)) {
		return nil
	} else {
		return ipv4LitScan(s, start, end, 0, 0, 0)
	}
}

// Return t iff already-validated IPv4 literal s has no leading zeros in any octet (already canonical).
// local
func ipv4CanonicalP(s string, pos int64, n int64, atStart bool) bool {
	if (pos >= n) {
		return true
	} else {
		c := alAt(s, pos)
		if (c == 46) {
			return ipv4CanonicalP(s, alWrap((pos + 1)), n, true)
		} else if (alTruthy(atStart) &&
			(c == 48) &&
			(alWrap((pos + 1)) < n) &&
			(!(alAt(s, alWrap((pos + 1))) == 46))) {
			return nil
		} else {
			return ipv4CanonicalP(s, alWrap((pos + 1)), n, nil)
		}
	}
}

// Return t iff s contains any ASCII uppercase letter A..Z.
// local
func dnsHasUpperP(s string, pos int64, n int64) bool {
	if (pos >= n) {
		return nil
	} else {
		c := alAt(s, pos)
		if ((c >= 65) && (c <= 90)) {
			return true
		} else {
			return dnsHasUpperP(s, alWrap((pos + 1)), n)
		}
	}
}

// Return t iff s is a valid dotted-decimal IPv4 literal (e.g. "127.0.0.1").
// local
func ipv4LiteralP(s string) bool {
	return ipv4LitRangeP(s, 0, alLen(s))
}

// Parse one decimal IPv4 octet starting at pos, returning (cons next-pos val) or nil.
// local
func ipv4ParseOct(s string, pos int64, n int64, acc int64, nd int64) *ParsePosVal {
	if (pos >= n) {
		if (nd > 0) {
			return alCons(pos, acc)
		} else {
			panic("non-exhaustive")
		}
	} else {
		c := alAt(s, pos)
		if ((c >= 48) && (c <= 57)) {
			nv := alWrap((alWrap((acc * 10)) + alWrap((c - 48))))
			if ((nv > 255) || (nd >= 3)) {
				return nil
			} else {
				return ipv4ParseOct(s, alWrap((pos + 1)), n, nv, alWrap((nd + 1)))
			}
		} else if (nd > 0) {
			return alCons(pos, acc)
		} else {
			return nil
		}
	}
}

// Return t iff byte c is an ASCII hexadecimal digit.
// local
func hexDigitP(c int64) bool {
	return (((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 102)) || ((c >= 65) && (c <= 70)))
}

// Scan 1..4 ASCII hex digits in s[pos..end), returning the next byte offset or -1 if invalid.
// local
func ipv6ScanHexEnd(s string, pos int64, end int64, nd int64) int64 {
	if (pos >= end) {
		if (nd > 0) {
			return pos
		} else {
			return -1
		}
	} else if alTruthy(hexDigitP(alAt(s, pos))) {
		if (nd >= 4) {
			return -1
		} else {
			return ipv6ScanHexEnd(s, alWrap((pos + 1)), end, alWrap((nd + 1)))
		}
	} else if (nd > 0) {
		return pos
	} else {
		return -1
	}
}

// Validate IPv6 groups in s[pos..end) with ng groups seen and has-dc tracking "::", zero allocations.
// local
func ipv6LitLoop(s string, pos int64, end int64, ng int64, hasDc bool) bool {
	if (pos >= end) {
		if alTruthy(hasDc) {
			return (ng < 8)
		} else {
			return (ng == 8)
		}
	} else if (ng >= 8) {
		return nil
	} else {
		npos := ipv6ScanHexEnd(s, pos, end, 0)
		if (npos < 0) {
			return nil
		} else if ((npos < end) && (alAt(s, npos) == 46)) {
			return (((ng > 0) || alTruthy(hasDc)) &&
				(ng <= 6) &&
				alTruthy(ipv4LitRangeP(s, pos, end)) &&
				alTruthy(func() any { if alTruthy(hasDc) { return (alWrap((ng + 2)) < 8) }; return (alWrap((ng + 2)) == 8) }()))
		} else if (npos == end) {
			if alTruthy(hasDc) {
				return (alWrap((ng + 1)) < 8)
			} else {
				return (alWrap((ng + 1)) == 8)
			}
		} else if (!(alAt(s, npos) == 58)) {
			return nil
		} else if (alWrap((npos + 1)) == end) {
			return nil
		} else if (alAt(s, alWrap((npos + 1))) == 58) {
			if alTruthy(hasDc) {
				return nil
			} else {
				return ipv6LitLoop(s, alWrap((npos + 2)), end, alWrap((ng + 1)), true)
			}
		} else {
			return ipv6LitLoop(s, alWrap((npos + 1)), end, alWrap((ng + 1)), hasDc)
		}
	}
}

// Return t iff s[start..end) is a valid IPv6 literal without allocating substrings.
// local
func ipv6LitRangeP(s string, start int64, end int64) bool {
	n := alWrap((end - start))
	if ((n < 2) || (n > 45)) {
		return nil
	} else if (alAt(s, start) == 58) {
		if (alAt(s, alWrap((start + 1))) == 58) {
			return ipv6LitLoop(s, alWrap((start + 2)), end, 0, true)
		} else {
			panic("non-exhaustive")
		}
	} else {
		return ipv6LitLoop(s, start, end, 0, nil)
	}
}

// Return t iff s is a valid IPv6 literal (full, compressed ::, or IPv4-mapped).
// local
func ipv6LiteralP(s string) bool {
	return ipv6LitRangeP(s, 0, alLen(s))
}

// Collect the decimal octet values of a validated dotted-decimal IPv4 literal s[pos..n).
// local
func ipv4Octets(s string, pos int64, n int64, acc []int64) []int64 {
	r := ipv4ParseOct(s, pos, n, 0, 0)
	if (r == nil) {
		return reverse(acc)
	} else {
		npos := alHead(r)
		acc1 := alCons(alTail(r), acc)
		if (npos < n) {
			return ipv4Octets(s, alWrap((npos + 1)), n, acc1)
		} else {
			return reverse(acc1)
		}
	}
}

// Safely read a file via ACR dirty-pool read-file, returning "" on I/O error.
// local
// !caps: (!fs-ro !try)
func dnsReadFileSafe(path string) string {
	r := xaTry(
		func() string {
			return readFile(path)
		},
	)
	if (vecp(r) && alEq(alAt(r, 0), alSym("ok")) && stringp(alAt(r, 1))) {
		return alAt(r, 1)
	} else {
		return ""
	}
}

// Return t iff byte c is horizontal whitespace (space, tab, or CR).
// local
func dnsWsP(c int64) bool {
	return ((c == 32) || (c == 9) || (c == 13))
}

// Skip horizontal whitespace in s[pos..end).
// local
func dnsSkipWs(s string, pos int64, end int64) int64 {
	if ((pos >= end) || (!(alTruthy(dnsWsP(alAt(s, pos)))))) {
		return pos
	} else {
		return dnsSkipWs(s, alWrap((pos + 1)), end)
	}
}

// Scan one non-whitespace token in s[pos..end).
// local
func dnsScanTok(s string, pos int64, end int64) int64 {
	if ((pos >= end) || alTruthy(dnsWsP(alAt(s, pos)))) {
		return pos
	} else {
		return dnsScanTok(s, alWrap((pos + 1)), end)
	}
}

// Find the comment cutoff (# or optionally ;) within s[pos..end).
// local
func dnsStripComment(s string, pos int64, end int64, semiP bool) int64 {
	if (pos >= end) {
		return end
	} else {
		c := alAt(s, pos)
		if ((c == 35) || (alTruthy(semiP) && (c == 59))) {
			return pos
		} else {
			return dnsStripComment(s, alWrap((pos + 1)), end, semiP)
		}
	}
}

// Find the next newline byte (10) in s[pos..n), returning n if none.
// local
func dnsFindNl(s string, pos int64, n int64) int64 {
	idx := bytesFindByte(s, pos, 10)
	if (idx < 0) {
		return n
	} else {
		return idx
	}
}

// Return t iff string x already appears in xs.
// local
func dnsStrMemP(x string, xs []string) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(x, alHead(xs)) {
		return true
	} else {
		return dnsStrMemP(x, alTail(xs))
	}
}

// Return t iff s[pos..pos+tlen) equals already-lowercased target-lc ASCII case-insensitively.
// local
func dnsAsciiEqLcP(s string, pos int64, targetLc string, ti int64, tlen int64) bool {
	if (ti >= tlen) {
		return true
	} else {
		c0 := alAt(s, alWrap((pos + ti)))
		c := func() any { if ((c0 >= 65) && (c0 <= 90)) { return alWrap((c0 + 32)) }; return c0 }()
		if (c == alAt(targetLc, ti)) {
			return dnsAsciiEqLcP(s, pos, targetLc, alWrap((ti + 1)), tlen)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Scan whitespace-separated hostname tokens in txt[pos..lim) for an ASCII case-insensitive match to target-lc.
// local
func dnsHostsLineMatchP(txt string, pos int64, lim int64, targetLc string, tlen int64) bool {
	p0 := dnsSkipWs(txt, pos, lim)
	if (p0 >= lim) {
		return nil
	} else {
		p1 := dnsScanTok(txt, p0, lim)
		if ((alWrap((p1 - p0)) == tlen) && alTruthy(dnsAsciiEqLcP(txt, p0, targetLc, 0, tlen))) {
			return true
		} else {
			return dnsHostsLineMatchP(txt, p1, lim, targetLc, tlen)
		}
	}
}

// Scan /etc/hosts lines collecting all IP addresses matching target-lc without allocating on skipped lines.
// local
func dnsHostsLoop(txt string, pos int64, n int64, targetLc string, tlen int64, acc []string) []string {
	if (pos >= n) {
		return reverse(acc)
	} else {
		nl := dnsFindNl(txt, pos, n)
		lim := dnsStripComment(txt, pos, nl, nil)
		nextPos := func() any { if (nl < n) { return alWrap((nl + 1)) }; return n }()
		ip0 := dnsSkipWs(txt, pos, lim)
		if (ip0 >= lim) {
			return dnsHostsLoop(txt, nextPos, n, targetLc, tlen, acc)
		} else {
			ip1 := dnsScanTok(txt, ip0, lim)
			if ((ip1 < lim) &&
				alTruthy(dnsHostsLineMatchP(txt, ip1, lim, targetLc, tlen)) &&
				(alTruthy(ipv4LitRangeP(txt, ip0, ip1)) || alTruthy(ipv6LitRangeP(txt, ip0, ip1)))) {
				ip := alSub(txt, ip0, ip1)
				if alTruthy(dnsStrMemP(ip, acc)) {
					return dnsHostsLoop(txt, nextPos, n, targetLc, tlen, acc)
				} else {
					return dnsHostsLoop(txt, nextPos, n, targetLc, tlen, alCons(ip, acc))
				}
			} else {
				return dnsHostsLoop(txt, nextPos, n, targetLc, tlen, acc)
			}
		}
	}
}

// Look up host in /etc/hosts via ACR dirty read-file, returning matching IP strings or nil.
// local
// !caps: (!fs-ro !try)
func dnsLookupHosts(host string) []string {
	txt := dnsReadFileSafe("/etc/hosts")
	if (alLen(txt) == 0) {
		return nil
	} else {
		hlen := alLen(host)
		lc := func() any { if alTruthy(dnsHasUpperP(host, 0, hlen)) { return stringDowncase(host) }; return host }()
		return dnsHostsLoop(txt, 0, alLen(txt), lc, hlen, nil)
	}
}

// Scan /etc/resolv.conf lines collecting valid nameserver IP strings without allocating on skipped lines.
// local
func dnsResolvLoop(txt string, pos int64, n int64, acc []string) []string {
	if (pos >= n) {
		return reverse(acc)
	} else {
		nl := dnsFindNl(txt, pos, n)
		lim := dnsStripComment(txt, pos, nl, true)
		nextPos := func() any { if (nl < n) { return alWrap((nl + 1)) }; return n }()
		k0 := dnsSkipWs(txt, pos, lim)
		if (k0 >= lim) {
			return dnsResolvLoop(txt, nextPos, n, acc)
		} else {
			k1 := dnsScanTok(txt, k0, lim)
			if ((alWrap((k1 - k0)) == 10) && alTruthy(stringEqAt(txt, k0, "nameserver"))) {
				v0 := dnsSkipWs(txt, k1, lim)
				if (v0 >= lim) {
					return dnsResolvLoop(txt, nextPos, n, acc)
				} else {
					v1 := dnsScanTok(txt, v0, lim)
					if (alTruthy(ipv4LitRangeP(txt, v0, v1)) || alTruthy(ipv6LitRangeP(txt, v0, v1))) {
						ip := alSub(txt, v0, v1)
						if alTruthy(dnsStrMemP(ip, acc)) {
							return dnsResolvLoop(txt, nextPos, n, acc)
						} else {
							return dnsResolvLoop(txt, nextPos, n, alCons(ip, acc))
						}
					} else {
						return dnsResolvLoop(txt, nextPos, n, acc)
					}
				}
			} else {
				return dnsResolvLoop(txt, nextPos, n, acc)
			}
		}
	}
}

// Parse nameserver IPs from /etc/resolv.conf via ACR dirty read-file.
// local
// !caps: (!fs-ro !try)
func dnsParseResolvConf() []string {
	txt := dnsReadFileSafe("/etc/resolv.conf")
	if (alLen(txt) == 0) {
		return nil
	} else {
		return dnsResolvLoop(txt, 0, alLen(txt), nil)
	}
}

// Read an unsigned 16-bit big-endian integer from pkt at byte offset off.
// local
func dnsReadU16(pkt string, off int64) int64 {
	return (alWrap(alShl(alAt(pkt, off), 8)) | alAt(pkt, alWrap((off + 1))))
}

// Return t iff s[pos..end) contains no NUL, ASCII control characters, whitespace, or DEL.
// local
func dnsBytesCleanP(s string, pos int64, end int64) bool {
	if (pos >= end) {
		return true
	} else {
		c := alAt(s, pos)
		if ((c <= 32) || (c == 127)) {
			return nil
		} else {
			return dnsBytesCleanP(s, alWrap((pos + 1)), end)
		}
	}
}

// Encode dot-separated hostname labels into RFC-1035 wire QNAME chunks, rejecting empty or control bytes.
// local
func dnsEncodeLabels(s string, pos int64, n int64, acc []string) *string {
	if (pos >= n) {
		return bytesConcat(reverse(alCons(bytesByte(0), acc)))
	} else {
		dot0 := bytesFindByte(s, pos, 46)
		dot := func() any { if ((dot0 >= 0) && (dot0 < n)) { return dot0 }; return -1 }()
		end := func() any { if (dot < 0) { return n }; return dot }()
		llen := alWrap((end - pos))
		if ((llen <= 0) || (llen > 63) || (!(alTruthy(dnsBytesCleanP(s, pos, end))))) {
			return nil
		} else {
			acc1 := alCons(alSub(s, pos, end), alCons(bytesByte(llen), acc))
			if (dot < 0) {
				return bytesConcat(reverse(alCons(bytesByte(0), acc1)))
			} else {
				return dnsEncodeLabels(s, alWrap((dot + 1)), n, acc1)
			}
		}
	}
}

// Encode host into an RFC-1035 wire QNAME, returning nil on invalid hostname, empty labels, or control bytes.
// local
func dnsEncodeQname(host string) *string {
	n0 := alLen(host)
	n := func() any { if ((n0 > 0) && (alAt(host, alWrap((n0 - 1))) == 46)) { return alWrap((n0 - 1)) }; return n0 }()
	if ((n <= 0) || (n > 253) || (alAt(host, alWrap((n - 1))) == 46)) {
		return nil
	} else {
		return dnsEncodeLabels(host, 0, n, nil)
	}
}

// Build a complete RFC-1035 standard recursive DNS query packet (RD=1, QDCOUNT=1) from an encoded qname.
// local
func dnsBuildQueryQname(txid int64, qname string, qtype int64) string {
	hdr0 := bytesU32(((alShr(txid, 8) & 255) | (alWrap(alShl((txid & 255), 8)) | 65536)))
	hdr1 := bytesU64(256)
	tail := bytesU32(((alShr(qtype, 8) & 255) | (alWrap(alShl((qtype & 255), 8)) | 16777216)))
	return alCat(hdr0, hdr1, qname, tail)
}

// Validate a DNS name chain at off with segment lower bound base, cumulative wire length nlen <= 255,
// and strictly backward compression pointers (12 <= ptr < base, max 16 hops) preventing loops and forward jumps.
// local
func dnsValidateName(pkt string, off int64, base int64, plen int64, nlen int64, jumps int64) bool {
	if ((off < 12) || (off >= plen) || (jumps > 16)) {
		return nil
	} else {
		b := alAt(pkt, off)
		if (b == 0) {
			return (alWrap((nlen + 1)) <= 255)
		} else if ((b & 192) == 192) {
			if (alWrap((off + 1)) >= plen) {
				return nil
			} else {
				ptr := (alWrap(alShl((b & 63), 8)) | alAt(pkt, alWrap((off + 1))))
				if ((ptr < 12) || (ptr >= base)) {
					return nil
				} else {
					return dnsValidateName(pkt, ptr, ptr, plen, nlen, alWrap((jumps + 1)))
				}
			}
		} else if ((b & 192) == 0) {
			nlen1 := alWrap((alWrap((nlen + 1)) + b))
			next := alWrap((alWrap((off + 1)) + b))
			if ((nlen1 > 254) || (next >= plen)) {
				return nil
			} else {
				return dnsValidateName(pkt, next, base, plen, nlen1, jumps)
			}
		} else {
			return nil
		}
	}
}

// Skip an RFC-1035 domain name starting at off (segment start base, cumulative wire length nlen <= 255),
// rejecting forward/header/looping compression pointers and truncated labels. Returns next offset or -1.
// local
func dnsSkipName(pkt string, off int64, base int64, plen int64, nlen int64) int64 {
	if ((off < 12) || (off >= plen)) {
		return -1
	} else {
		b := alAt(pkt, off)
		if (b == 0) {
			if (alWrap((nlen + 1)) <= 255) {
				return alWrap((off + 1))
			} else {
				return -1
			}
		} else if ((b & 192) == 192) {
			if (alWrap((off + 1)) >= plen) {
				return -1
			} else {
				ptr := (alWrap(alShl((b & 63), 8)) | alAt(pkt, alWrap((off + 1))))
				if ((ptr < 12) || (ptr >= base)) {
					return -1
				} else if alTruthy(dnsValidateName(pkt, ptr, ptr, plen, nlen, 1)) {
					return alWrap((off + 2))
				} else {
					return -1
				}
			}
		} else if ((b & 192) == 0) {
			nlen1 := alWrap((alWrap((nlen + 1)) + b))
			next := alWrap((alWrap((off + 1)) + b))
			if ((nlen1 > 254) || (next >= plen)) {
				return -1
			} else {
				return dnsSkipName(pkt, next, base, plen, nlen1)
			}
		} else {
			return -1
		}
	}
}

// Compare rem label bytes in pkt[po..) and qname[qo..) ASCII case-insensitively.
// local
func dnsLabelEqCiP(pkt string, po int64, qname string, qo int64, rem int64) bool {
	if (rem <= 0) {
		return true
	} else {
		a0 := alAt(pkt, po)
		b0 := alAt(qname, qo)
		a := func() any { if ((a0 >= 65) && (a0 <= 90)) { return alWrap((a0 + 32)) }; return a0 }()
		b := func() any { if ((b0 >= 65) && (b0 <= 90)) { return alWrap((b0 + 32)) }; return b0 }()
		if (a == b) {
			return dnsLabelEqCiP(pkt, alWrap((po + 1)), qname, alWrap((qo + 1)), alWrap((rem - 1)))
		} else {
			panic("non-exhaustive")
		}
	}
}

// Verify that the uncompressed Question QNAME at pkt[off..plen) matches wire qname case-insensitively.
// Returns the byte offset immediately after the Question QNAME, or -1 on mismatch or truncation.
// local
func dnsMatchQname(pkt string, off int64, plen int64, qname string, qoff int64, qlen int64) int64 {
	if ((qoff >= qlen) || (off >= plen)) {
		return -1
	} else {
		qb := alAt(qname, qoff)
		pb := alAt(pkt, off)
		if (!(qb == pb)) {
			return -1
		} else if (qb == 0) {
			if (alWrap((qoff + 1)) == qlen) {
				return alWrap((off + 1))
			} else {
				return -1
			}
		} else if ((alWrap((alWrap((qoff + 1)) + qb)) > qlen) || (alWrap((alWrap((off + 1)) + pb)) >= plen)) {
			return -1
		} else if (!(alTruthy(dnsLabelEqCiP(pkt, alWrap((off + 1)), qname, alWrap((qoff + 1)), qb)))) {
			return -1
		} else {
			return dnsMatchQname(
				pkt,
				alWrap((alWrap((off + 1)) + pb)),
				plen,
				qname,
				alWrap((alWrap((qoff + 1)) + qb)),
				qlen,
			)
		}
	}
}

// Format 4 bytes of A-record RDATA at pkt[off..off+4) as dotted-decimal IPv4 string.
// local
func dnsFmtIpv4Rdata(pkt string, off int64) string {
	return alCat(alStr(alAt(pkt, off)), ".", alStr(alAt(pkt, alWrap((off + 1)))), ".", alStr(alAt(pkt, alWrap((off + 2)))), ".", alStr(alAt(pkt, alWrap((off + 3)))))
}

// Map a 4-bit nibble 0..15 to its lowercase ASCII hex byte code.
// local
func dnsHexNib(nib int64) int64 {
	if (nib < 10) {
		return alWrap((48 + nib))
	} else {
		return alWrap((87 + nib))
	}
}

// Format a 16-bit integer v in lowercase hexadecimal without leading zeros using at most one slice.
// local
func dnsHex16(v int64) string {
	if (v < 16) {
		return bytesByte(dnsHexNib(v))
	} else {
		c0 := dnsHexNib((alShr(v, 12) & 15))
		c1 := dnsHexNib((alShr(v, 8) & 15))
		c2 := dnsHexNib((alShr(v, 4) & 15))
		c3 := dnsHexNib((v & 15))
		w4 := bytesU32((c0 | (alWrap(alShl(c1, 8)) | (alWrap(alShl(c2, 16)) | alWrap(alShl(c3, 24))))))
		if (v >= 4096) {
			return w4
		} else if (v >= 256) {
			return alSub(w4, 1, 4)
		} else {
			return alSub(w4, 2, 4)
		}
	}
}

// Drop k leading elements from a list of 16-bit words.
// local
func dnsDropWords(ws []int64, k int64) []int64 {
	if ((k <= 0) || (ws == nil)) {
		return ws
	} else {
		return dnsDropWords(alTail(ws), alWrap((k - 1)))
	}
}

// Extract the 8 big-endian 16-bit groups of an AAAA record at pkt[off..off+16).
// local
func dnsIpv6Words(pkt string, off int64, i int64, acc []int64) []int64 {
	if (i >= 8) {
		return reverse(acc)
	} else {
		return dnsIpv6Words(
			pkt,
			off,
			alWrap((i + 1)),
			alCons(dnsReadU16(pkt, alWrap((off + alWrap((i * 2))))), acc),
		)
	}
}

// Find the longest zero-word run of length >= 2 in ws, returning (cons best-pos best-len).
// local
func dnsIpv6BestRun(ws []int64, i int64, curPos int64, curLen int64, bestPos int64, bestLen int64) ParsePosVal {
	if (ws == nil) {
		return alCons(bestPos, bestLen)
	} else if (alHead(ws) == 0) {
		cp := func() any { if (curPos < 0) { return i }; return curPos }()
		cl := alWrap((curLen + 1))
		better := ((cl >= 2) && (cl > bestLen))
		return dnsIpv6BestRun(
			alTail(ws),
			alWrap((i + 1)),
			cp,
			cl,
			func() any { if alTruthy(better) { return cp }; return bestPos }(),
			func() any { if alTruthy(better) { return cl }; return bestLen }(),
		)
	} else {
		return dnsIpv6BestRun(alTail(ws), alWrap((i + 1)), -1, 0, bestPos, bestLen)
	}
}

// Emit canonical RFC-5952 IPv6 text chunks from remaining 16-bit groups starting at index i.
// local
func dnsFmtIpv6Loop(ws []int64, i int64, bpos int64, blen int64, acc []string) string {
	if ((i >= 8) || (ws == nil)) {
		return bytesConcat(reverse(acc))
	} else if ((blen >= 2) && (i == bpos)) {
		return dnsFmtIpv6Loop(dnsDropWords(ws, blen), alWrap((i + blen)), bpos, blen, alCons("::", acc))
	} else {
		needSep := ((i > 0) && (!((blen >= 2) && (i == alWrap((bpos + blen))))))
		grp := dnsHex16(alHead(ws))
		acc1 := func() any { if alTruthy(needSep) { return alCons(grp, alCons(":", acc)) }; return alCons(grp, acc) }()
		return dnsFmtIpv6Loop(alTail(ws), alWrap((i + 1)), bpos, blen, acc1)
	}
}

// Format 16 bytes of AAAA-record RDATA at pkt[off..off+16) as a canonical IPv6 string.
// local
func dnsFmtIpv6Rdata(pkt string, off int64) string {
	ws := dnsIpv6Words(pkt, off, 0, nil)
	br := dnsIpv6BestRun(ws, 0, -1, 0, -1, 0)
	return dnsFmtIpv6Loop(ws, 0, alHead(br), alTail(br), nil)
}

// Skip and validate rem Authority/Additional RRs starting at off, returning next offset or -1 on error.
// local
func dnsSkipRrs(pkt string, off int64, plen int64, rem int64) int64 {
	if (rem <= 0) {
		return off
	} else {
		off1 := dnsSkipName(pkt, off, off, plen, 0)
		if ((off1 < 0) || (alWrap((off1 + 10)) > plen)) {
			return -1
		} else {
			rdlen := dnsReadU16(pkt, alWrap((off1 + 8)))
			next := alWrap((alWrap((off1 + 10)) + rdlen))
			if (next > plen) {
				return -1
			} else {
				return dnsSkipRrs(pkt, next, plen, alWrap((rem - 1)))
			}
		}
	}
}

// Parse rem DNS answer RRs starting at off, returning (cons next-off ips) or nil on any malformed RR.
// Rejects truncated RRs, bad names, and IN A / AAAA records with invalid RDLENGTH.
// local
func dnsParseAnswers(pkt string, off int64, plen int64, rem int64, wantQtype int64, acc []string) *DnsAnswersRes {
	if (rem <= 0) {
		return alCons(off, reverse(acc))
	} else {
		off1 := dnsSkipName(pkt, off, off, plen, 0)
		if ((off1 < 0) || (alWrap((off1 + 10)) > plen)) {
			return nil
		} else {
			rtype := dnsReadU16(pkt, off1)
			rclass := dnsReadU16(pkt, alWrap((off1 + 2)))
			rdlen := dnsReadU16(pkt, alWrap((off1 + 8)))
			rdata := alWrap((off1 + 10))
			next := alWrap((rdata + rdlen))
			if (next > plen) {
				return nil
			} else if ((rclass == 1) && (rtype == 1) && (!(rdlen == 4))) {
				return nil
			} else if ((rclass == 1) && (rtype == 28) && (!(rdlen == 16))) {
				return nil
			} else {
				acc1 := func() any {
					if ((rclass == 1) && (rtype == 1) && ((wantQtype == 0) || (wantQtype == 1))) {
						ip := dnsFmtIpv4Rdata(pkt, rdata)
						if alTruthy(dnsStrMemP(ip, acc)) {
							return acc
						} else {
							return alCons(ip, acc)
						}
					} else if ((rclass == 1) && (rtype == 28) && ((wantQtype == 0) || (wantQtype == 28))) {
						ip := dnsFmtIpv6Rdata(pkt, rdata)
						if alTruthy(dnsStrMemP(ip, acc)) {
							return acc
						} else {
							return alCons(ip, acc)
						}
					} else {
						return acc
					}
				}()
				return dnsParseAnswers(pkt, next, plen, alWrap((rem - 1)), wantQtype, acc1)
			}
		}
	}
}

// Parse an RFC-1035 DNS response packet, returning (cons 'ok ips) on matching txid or nil on mismatch.
// Rejects non-zero OPCODE/RCODE, TC=1, QDCOUNT > 1, mismatched questions, impossible header counts,
// and truncated or malformed Answer, Authority, or Additional RRs.
// local
func dnsParseResponse(pkt string, expectedTxid int64, expectedQname string, wantQtype int64) *DnsParsedResp {
	plen := alLen(pkt)
	if (plen < 12) {
		return nil
	} else {
		txid := dnsReadU16(pkt, 0)
		flags := dnsReadU16(pkt, 2)
		if ((!(txid == expectedTxid)) || ((flags & 32768) == 0)) {
			return nil
		} else if ((!((flags & 30720) == 0)) || (!((flags & 15) == 0)) || (!((flags & 512) == 0))) {
			return alCons(alSym("ok"), nil)
		} else {
			qdcount := dnsReadU16(pkt, 4)
			ancount := dnsReadU16(pkt, 6)
			nscount := dnsReadU16(pkt, 8)
			arcount := dnsReadU16(pkt, 10)
			aoff := func() any {
				if (qdcount == 0) {
					return 12
				} else if (qdcount == 1) {
					qend := dnsMatchQname(pkt, 12, plen, expectedQname, 0, alLen(expectedQname))
					if ((qend < 0) || (alWrap((qend + 4)) > plen)) {
						return -1
					} else {
						qtype := dnsReadU16(pkt, qend)
						qclass := dnsReadU16(pkt, alWrap((qend + 2)))
						if ((qclass == 1) && ((wantQtype == 0) || (qtype == wantQtype))) {
							return alWrap((qend + 4))
						} else {
							return -1
						}
					}
				} else {
					return -1
				}
			}()
			totalRrs := alWrap((ancount + alWrap((nscount + arcount))))
			if ((aoff < 0) || (alWrap((totalRrs * 11)) > alWrap((plen - aoff)))) {
				return alCons(alSym("ok"), nil)
			} else {
				ans := dnsParseAnswers(pkt, aoff, plen, ancount, wantQtype, nil)
				if (ans == nil) {
					return alCons(alSym("ok"), nil)
				} else if (dnsSkipRrs(pkt, alHead(ans), plen, alWrap((nscount + arcount))) < 0) {
					return alCons(alSym("ok"), nil)
				} else {
					return alCons(alSym("ok"), alTail(ans))
				}
			}
		}
	}
}

// Parse one hexadecimal value in s[pos..end) into an i64.
// local
func dnsParseHexVal(s string, pos int64, end int64, acc int64) int64 {
	if (pos >= end) {
		return acc
	} else {
		c := alAt(s, pos)
		d := func() any {
			if ((c >= 48) && (c <= 57)) {
				return alWrap((c - 48))
			} else if ((c >= 97) && (c <= 102)) {
				return alWrap((c - 87))
			} else {
				return alWrap((c - 55))
			}
		}()
		return dnsParseHexVal(s, alWrap((pos + 1)), end, (alWrap(alShl(acc, 4)) | d))
	}
}

// Prepend n zero 16-bit words onto acc.
// local
func dnsPrependZeros(n int64, acc []int64) []int64 {
	if (n <= 0) {
		return acc
	} else {
		return dnsPrependZeros(alWrap((n - 1)), alCons(0, acc))
	}
}

// Parse a dotted-decimal IPv4 tail starting at pos into two 16-bit big-endian words.
// local
func dnsParseIpv4Words(s string, pos int64, n int64) []int64 {
	r0 := ipv4ParseOct(s, pos, n, 0, 0)
	if (r0 == nil) {
		return []any{0, 0}
	} else {
		r1 := ipv4ParseOct(s, alWrap((alHead(r0) + 1)), n, 0, 0)
		if (r1 == nil) {
			return []any{0, 0}
		} else {
			r2 := ipv4ParseOct(s, alWrap((alHead(r1) + 1)), n, 0, 0)
			if (r2 == nil) {
				return []any{0, 0}
			} else {
				r3 := ipv4ParseOct(s, alWrap((alHead(r2) + 1)), n, 0, 0)
				if (r3 == nil) {
					return []any{0, 0}
				} else {
					return []any{(alWrap(alShl(alTail(r0), 8)) | alTail(r1)), (alWrap(alShl(alTail(r2), 8)) | alTail(r3))}
				}
			}
		}
	}
}

// Parse colon-separated IPv6 groups in s[pos..n) into (cons head-words-rev tail-words-rev).
// local
func dnsParseIpv6Groups(s string, pos int64, n int64, inTail bool, head []int64, tail []int64) struct{ Head []int64; Tail []int64 } {
	if (pos >= n) {
		return struct{ Head []int64; Tail []int64 }{Head: head, Tail: tail}
	} else {
		npos := ipv6ScanHexEnd(s, pos, n, 0)
		if (npos < 0) {
			return struct{ Head []int64; Tail []int64 }{Head: head, Tail: tail}
		} else if ((npos < n) && (alAt(s, npos) == 46)) {
			ws := dnsParseIpv4Words(s, pos, n)
			w0 := nth(0, ws)
			w1 := nth(1, ws)
			if alTruthy(inTail) {
				return struct{ Head []int64; Tail []int64 }{Head: head, Tail: alCons(w1, alCons(w0, tail))}
			} else {
				return struct{ Head []int64; Tail []int64 }{Head: alCons(w1, alCons(w0, head)), Tail: tail}
			}
		} else {
			w := dnsParseHexVal(s, pos, npos, 0)
			head1 := func() any { if alTruthy(inTail) { return head }; return alCons(w, head) }()
			tail1 := func() any { if alTruthy(inTail) { return alCons(w, tail) }; return tail }()
			if (npos >= n) {
				return struct{ Head []int64; Tail []int64 }{Head: head1, Tail: tail1}
			} else if ((alWrap((npos + 1)) < n) && (alAt(s, alWrap((npos + 1))) == 58)) {
				return dnsParseIpv6Groups(s, alWrap((npos + 2)), n, true, head1, tail1)
			} else {
				return dnsParseIpv6Groups(s, alWrap((npos + 1)), n, inTail, head1, tail1)
			}
		}
	}
}

// Canonicalize a validated nameserver literal into rt_acr_fmt_ipv4 / rt_acr_fmt_ipv6 form
// without re-validating or allocating when already canonical (e.g. "127.0.0.1", "::1", "::").
// local
func dnsCanonicalIp(ip string, isV4 bool, isV6 bool) string {
	if alEqual(ip, "localhost") {
		return "127.0.0.1"
	} else if alTruthy(isV4) {
		n := alLen(ip)
		if alTruthy(ipv4CanonicalP(ip, 0, n, true)) {
			return ip
		} else {
			os := ipv4Octets(ip, 0, n, nil)
			return alCat(alStr(nth(0, os)), ".", alStr(nth(1, os)), ".", alStr(nth(2, os)), ".", alStr(nth(3, os)))
		}
	} else if (!alTruthy(isV6)) {
		return ip
	} else if (alEqual(ip, "::1") || alEqual(ip, "::")) {
		return ip
	} else {
		n := alLen(ip)
		startsDc := ((n >= 2) && (alAt(ip, 0) == 58) && (alAt(ip, 1) == 58))
		parsed := func() any { if alTruthy(startsDc) { return dnsParseIpv6Groups(ip, 2, n, true, nil, nil) }; return dnsParseIpv6Groups(ip, 0, n, nil, nil, nil) }()
		head := reverse(alHead(parsed))
		tail := reverse(alTail(parsed))
		zcnt := alWrap((8 - alWrap((alLen(head) + alLen(tail)))))
		ws := append(head, dnsPrependZeros(zcnt, tail))
		br := dnsIpv6BestRun(ws, 0, -1, 0, -1, 0)
		return dnsFmtIpv6Loop(ws, 0, alHead(br), alTail(br), nil)
	}
}

// Clamp a positive millisecond timeout to [1, 86400000] (24h) so ns conversion never overflows 61-bit fixnums.
// local
func dnsClampTimeout(timeoutMs int64, defaultMs int64) int64 {
	if (timeoutMs <= 0) {
		return defaultMs
	} else if (timeoutMs > 86400000) {
		return 86400000
	} else {
		return timeoutMs
	}
}

// Receive loop on UDP fd waiting for a matching DNS response before deadline-ns.
// Accepts only datagrams from server-ip:server-port; counts skips-left only on bad packets from
// the queried server so spoofed traffic from unrelated ports cannot abort the query early.
// local
// !caps: !io
func dnsRecvLoop(fd int64, txid int64, qname string, qtype int64, serverIp string, serverPort int64, deadlineNs int64, skipsLeft int64) []string {
	now := sysTimeNs()
	remNs := alWrap((deadlineNs - now))
	if ((remNs <= 0) || (skipsLeft <= 0)) {
		return nil
	} else {
		remMs0 := alWrap(alDiv(alWrap((remNs + 999999)), 1000000))
		remMs := func() any { if (remMs0 < 1) { return 1 }; return remMs0 }()
		rec := acrUdpRecvFromOpt(fd, 4096, remMs)
		if (rec == nil) {
			return nil
		} else {
			peerIp := nth(1, rec)
			peerPort := nth(2, rec)
			if ((!(alEqual(peerIp, serverIp))) || (!(peerPort == serverPort))) {
				return dnsRecvLoop(fd, txid, qname, qtype, serverIp, serverPort, deadlineNs, skipsLeft)
			} else {
				parsed := dnsParseResponse(alHead(rec), txid, qname, qtype)
				if pairp(parsed) {
					return alTail(parsed)
				} else {
					return dnsRecvLoop(fd, txid, qname, qtype, serverIp, serverPort, deadlineNs, alWrap((skipsLeft - 1)))
				}
			}
		}
	}
}

// Send one non-blocking RFC-1035 DNS query (qtype 1=A, 28=AAAA) to server-ip:server-port over UDP.
// Returns a list of resolved IP strings, or nil on timeout/NXDOMAIN/malformed input or response.
// !caps: !io
func acrDnsQueryServer(host string, serverIp string, serverPort int64, qtype int64, timeoutMs int64) []string {
	if ((serverPort < 1) || (serverPort > 65535) || (qtype < 0) || (qtype > 65535)) {
		return nil
	} else {
		isV4 := ipv4LiteralP(serverIp)
		isV6 := func() any { if alTruthy(isV4) { return nil }; return ipv6LiteralP(serverIp) }()
		srvOk := alOr(
			isV4,
			func() any {
				return alOr(isV6, func() any { return alEqual(serverIp, "localhost") })
			},
		)
		if (!alTruthy(srvOk)) {
			return nil
		} else {
			qname := dnsEncodeQname(host)
			if (qname == nil) {
				return nil
			} else {
				tmo := dnsClampTimeout(timeoutMs, 2000)
				now := sysTimeNs()
				txid0 := ((alShr(now, 4) | alShr(now, 20)) & 65535)
				txid := func() any { if (txid0 == 0) { return 1 }; return txid0 }()
				pkt := dnsBuildQueryQname(txid, qname, qtype)
				canonSrv := dnsCanonicalIp(serverIp, isV4, isV6)
				bindHost := func() any { if alTruthy(isV6) { return "::" }; return "0.0.0.0" }()
				bp := acrUdpBindOpt(bindHost, 0)
				if (bp == nil) {
					return nil
				} else {
					fd := alHead(bp)
					sent := acrUdpSendToOpt(fd, canonSrv, serverPort, pkt, tmo)
					if ((sent == nil) || (!(sent == alLen(pkt)))) {
						acrUdpClose(fd)
						return nil
					} else {
						res := dnsRecvLoop(
							fd,
							txid,
							qname,
							qtype,
							canonSrv,
							serverPort,
							alWrap((sysTimeNs() + alWrap((tmo * 1000000)))),
							256,
						)
						acrUdpClose(fd)
						return res
					}
				}
			}
		}
	}
}

// Collect elements of ys not present in xs or acc (in reverse order).
// local
func dnsMergeFilter(xs []string, ys []string, acc []string) []string {
	if (ys == nil) {
		return reverse(acc)
	} else if (alTruthy(dnsStrMemP(alHead(ys), xs)) || alTruthy(dnsStrMemP(alHead(ys), acc))) {
		return dnsMergeFilter(xs, alTail(ys), acc)
	} else {
		return dnsMergeFilter(xs, alTail(ys), alCons(alHead(ys), acc))
	}
}

// Append elements of ys not already in xs (preserving order in linear time).
// local
func dnsMergeIps(xs []string, ys []string) []string {
	if (ys == nil) {
		return xs
	} else if (xs == nil) {
		return dnsMergeFilter(nil, ys, nil)
	} else {
		extra := dnsMergeFilter(xs, ys, nil)
		if (extra == nil) {
			return xs
		} else {
			return append(xs, extra)
		}
	}
}

// Split remaining budget rem-ns evenly across slots without overflowing 61-bit fixnums.
// local
func dnsSlotTimeoutMs(remNs int64, slots int64) int64 {
	remMs := alWrap(alDiv(alWrap((remNs + 999999)), 1000000))
	s := func() any { if (slots < 1) { return 1 }; return slots }()
	per := alWrap(alDiv(alWrap((remMs + alWrap((s - 1)))), s))
	if (per < 1) {
		return 1
	} else {
		return per
	}
}

// Query a list of /etc/resolv.conf nameservers for A and AAAA records until one succeeds,
// splitting the remaining timeout budget across all remaining servers so failover can proceed.
// local
// !caps: !io
func dnsTryServers(host string, servers []string, deadlineNs int64) []string {
	if (servers == nil) {
		return nil
	} else {
		remNs := alWrap((deadlineNs - sysTimeNs()))
		if (remNs <= 0) {
			return nil
		} else {
			nsrv := alLen(servers)
			slots4 := alWrap((nsrv * 2))
			perMs := dnsSlotTimeoutMs(remNs, slots4)
			srv := alHead(servers)
			ips4 := acrDnsQueryServer(host, srv, 53, 1, perMs)
			rem2Ns := alWrap((deadlineNs - sysTimeNs()))
			slots6 := alWrap((slots4 - 1))
			ips6 := func() any { if (rem2Ns > 0) { return acrDnsQueryServer(host, srv, 53, 28, dnsSlotTimeoutMs(rem2Ns, slots6)) }; return nil }()
			merged := dnsMergeIps(ips4, ips6)
			if pairp(merged) {
				return merged
			} else {
				return dnsTryServers(host, alTail(servers), deadlineNs)
			}
		}
	}
}

// Resolve host to a list of IPv4/IPv6 address strings without blocking OS worker threads.
// Checks: (1) direct IPv4/IPv6 literal, (2) /etc/hosts, (3) RFC-1035 UDP queries to /etc/resolv.conf.
// !caps: (!io !fs-ro !try)
func acrDnsResolve(host string, timeoutMs int64) []string {
	hlen := alLen(host)
	if ((hlen <= 0) || (hlen > 254) || (!(alTruthy(dnsBytesCleanP(host, 0, hlen))))) {
		return nil
	} else if (alTruthy(ipv4LiteralP(host)) || alTruthy(ipv6LiteralP(host))) {
		return []any{host}
	} else {
		fromHosts := dnsLookupHosts(host)
		if pairp(fromHosts) {
			return fromHosts
		} else {
			servers := dnsParseResolvConf()
			if (servers == nil) {
				return nil
			} else {
				tmo := dnsClampTimeout(timeoutMs, 3000)
				return dnsTryServers(host, servers, alWrap((sysTimeNs() + alWrap((tmo * 1000000)))))
			}
		}
	}
}

// Zero-copy transfer spec #(op path a b head): __acr_rt_tcp_sendfile takes op 1 (write head, then
// sendfile b bytes of path from offset a); __acr_rt_tcp_write accepts op 2 (splice b bytes from TCP
// handle a) and op 3 (probe io_uring) in place of bytes.
type XferSpec = []any

// Zero-copy send of count bytes (count < 0 = to EOF) of regular file path from byte offset onto TCP
// socket fd via sendfile(2), with one timeout-ms deadline for the whole transfer (< 0 infinite).
// Returns bytes sent (fewer only if the file shrank meanwhile), or nil when path cannot be opened as a
// regular file holding count bytes past offset (nothing is sent then), or the socket fails, times
// out or the actor is killed. FIFOs and devices are rejected without blocking; cold files may still
// block the worker on disk reads, as with any sendfile(2) server.
// !caps: (!io !fs-ro)
func acrNetSendfile(fd int64, path string, offset int64, count int64, timeoutMs int64) *int64 {
	return acrNetSendfileWithHead(fd, "", path, offset, count, timeoutMs)
}

// Like acr-net-sendfile, but first writes head (e.g. HTTP response headers) corked with MSG_MORE so
// it shares packets with the file bytes. head is only written once path proved to be a regular file
// holding count bytes past offset. Returns head length plus file bytes sent, or nil.
// !caps: (!io !fs-ro)
func acrNetSendfileWithHead(fd int64, head string, path string, offset int64, count int64, timeoutMs int64) *int64 {
	r := acrNetSendfileStatus(fd, head, path, offset, count, timeoutMs)
	if ((!(r == nil)) && (r < 0)) {
		return nil
	} else {
		return r
	}
}

// Like acr-net-sendfile-with-head, but tells a file that cannot be served apart from a socket failure:
// returns head length plus file bytes sent, -1 when path is not a regular file holding count bytes past
// offset (or the total would not fit a fixnum) and nothing was written, so the caller may still send an
// error response, or nil when the socket fails, times out or the actor is killed.
// !caps: (!io !fs-ro)
func acrNetSendfileStatus(fd int64, head string, path string, offset int64, count int64, timeoutMs int64) *int64 {
	if ((offset < 0) || (alLen(path) == 0)) {
		return -1
	} else {
		return __acr_rt_tcp_sendfile(fd, []any{1, path, offset, count, head}, timeoutMs)
	}
}

// Zero-copy relay of up to count bytes (count < 0 = until EOF) from TCP socket src-fd onto TCP socket
// dst-fd through a kernel pipe via splice(2), with one timeout-ms deadline for the whole relay (< 0
// infinite). Closing either socket ends the relay. Returns bytes delivered (fewer when src-fd reached
// EOF first), or nil on error, timeout or a kill of the relaying actor.
// !caps: !io
func acrNetSplice(srcFd int64, dstFd int64, count int64, timeoutMs int64) *int64 {
	if (srcFd == dstFd) {
		return nil
	} else {
		return __acr_rt_tcp_write(dstFd, []any{2, "", srcFd, count, ""}, timeoutMs)
	}
}

// Probe whether the kernel grants io_uring rings to this process: 1 when it does, else the negative
// errno io_uring_setup(2) returned (-38 ENOSYS, -1 EPERM under a sysctl/seccomp policy, ...).
// This does not select the backend; use acr-net-uring-shards to check what is running.
// !caps: !io
func acrNetUringProbe() int64 {
	r := __acr_rt_tcp_write(0, []any{3, "", 0, 0, ""}, 0)
	if (r == nil) {
		return -38
	} else {
		return r
	}
}

// Count active io_uring shards without initializing the reactor (0 = inactive or all epoll).
// !caps: !io
func acrNetUringShards() int64 {
	r := __acr_rt_tcp_write(0, []any{4, "", 0, 0, ""}, 0)
	if (r == nil) {
		return 0
	} else {
		return r
	}
}

