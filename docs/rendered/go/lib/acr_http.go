// [Alien pure view (go) | 103 fns, 7 structs | 77 effectful]
// effects: spawn=7
package acr_http

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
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
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alApply(fn any, args any) any { _ = args; return fn }
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }
func alNarrow[T any](x any) T {
	var zero T
	if x == nil { return zero }
	if v, ok := x.(T); ok { return v }
	switch any(zero).(type) {
	case int64:
		if n, ok := x.(int); ok { return any(int64(n)).(T) }
		if p, ok := x.(*int64); ok && p != nil { return any(*p).(T) }
	case *int64:
		switch n := x.(type) {
		case int64: return any(&n).(T)
		case int: v := int64(n); return any(&v).(T)
		}
	case *string:
		if s, ok := x.(string); ok { return any(&s).(T) }
	case *bool:
		if b, ok := x.(bool); ok { return any(&b).(T) }
	case *float64:
		if f, ok := x.(float64); ok { return any(&f).(T) }
	}
	return x.(T)
}

// module acr_http

// export: acr-http-start, acr-http-listen, acr-http-serve, acr-http-serve-multi, acr-http-stop, acr-http-port, acr-http-response, acr-http-json, acr-http-text, acr-http-stream-start, acr-http-stream-chunk, acr-http-stream-end, acr-http-send-file, acr-http-router, acr-http-router-typed, acr-http-route, acr-http-route-prefix, route, acr-http-request, acr-http-get, acr-http-post, acr-http-pool-start, acr-http-pool-request, acr-http-pool-stats, acr-http-pool-stop, httppoolcmd, httpssession, acr-https-serve, acr-https-serve-opts, acr-https-serve-routes, acr-https-serve-routes-opts, acr-https-fetch-pinned, acr-https-connect-pinned, acr-https-session-request, acr-https-session-close

// import acr_net as net

// import acr_supervisor as sup

// import acr_tls as tls

// import acr_http_parse

// import acr_http_client

// Commands to a connection's TLS stream gate, the only encrypter of streamed HTTPS records: Claim hands over the
// request's TLSConnection and head for one epoch, Write sends a chunk (or the terminator) of stream sid, Close
// ends the epoch. Claim and Close come only from the connection actor; each command gets one keyed reply.
type TlsGateCmd interface {
	isTlsGateCmd()
}

type TlsGateClaim struct {
	ReplyTo AlPid[TlsGateAns]
	Epoch int64
	Nonce int64
	Conn tls.Tlsconnection
	Wire string
	Ka bool
}

func (TlsGateClaim) isTlsGateCmd() {}

type TlsGateWrite struct {
	ReplyTo AlPid[TlsGateAns]
	Sid int64
	Nonce int64
	Wire string
	Finish bool
}

func (TlsGateWrite) isTlsGateCmd() {}

type TlsGateClose struct {
	ReplyTo AlPid[TlsGateAns]
	Epoch int64
	Nonce int64
}

func (TlsGateClose) isTlsGateCmd() {}

// Gate replies: 'ok or 'fail for Claim and Write; for Close 'free (no stream, the connection's own state is
// current), 'done (finished: continue with conn) or 'abort (close without another record).
type TlsGateAns interface {
	isTlsGateAns()
}

type TlsGateReply struct {
	From AlPid[TlsGateCmd]
	Key int64
	Nonce int64
	Outcome AlSym
	Conn *tls.Tlsconnection
	Ka bool
}

func (TlsGateReply) isTlsGateAns() {}

// A waited gate reply #(outcome conn ka); outcome is also 'gone (the gate is dead) or 'timeout.
type GateRes = []any

// Mailbox protocol of a per-connection HTTP/HTTPS actor as the reaper sees it: the reaper only monitors and
// kills it, so it never sends a module message through this handle. The marker names that empty protocol and
// closes the reaper alias chain; no value of it is built or sent.
type HttpConnMsg interface {
	isHttpConnMsg()
}

type HttpConnUnmodelled struct{}

func (HttpConnUnmodelled) isHttpConnMsg() {}

// Messages accepted by the HTTPS reaper: (list 'accept-fd client-fd), (list 'closed conn-pid), (list 'drained
// acceptor), (list 'drain n reply-to) and (list 'stop reply-to). The accept loop hands over a raw accepted
// socket; its TLS handshake runs inside the per-connection actor the reaper spawns.
type HttpsReaperMsg = []any /* AlSym | int64 | AlPid[HttpConnMsg] | AlPid[sup.Supnotice] | sup.Suppid */

// Messages accepted by the plain-HTTP connection reaper: a bare accepted client fd, or one of the
// list commands (list 'accept fd), (list 'closed conn-pid), (list 'drained acceptor), (list 'drain n reply-to)
// and (list 'stop reply-to). Typed senders build those commands with cons so the wire list keeps one
// closed-union element type.
type HttpReaperMsg = any /* int64 | []any */

// The manager transfers idle sockets; callers perform all connect/write/read operations.
type HttpPoolCmd interface {
	isHttpPoolCmd()
}

type HttpPoolCheckout struct {
	ReplyTo AlPid[HttpPoolReply]
	Nonce int64
	Key string
	Deadline int64
}

func (HttpPoolCheckout) isHttpPoolCmd() {}

type HttpPoolClaim struct {
	ReplyTo AlPid[HttpPoolReply]
	ClaimNonce int64
}

func (HttpPoolClaim) isHttpPoolCmd() {}

type HttpPoolRelease struct {
	ReplyTo AlPid[HttpPoolReply]
	ClaimNonce int64
}

func (HttpPoolRelease) isHttpPoolCmd() {}

type HttpPoolCheckin struct {
	ReplyTo AlPid[HttpPoolReply]
	Nonce int64
	Key string
	Fd *int64
	Hit bool
	Miss bool
}

func (HttpPoolCheckin) isHttpPoolCmd() {}

type HttpPoolStats struct {
	ReplyTo AlPid[HttpPoolReply]
	Nonce int64
}

func (HttpPoolStats) isHttpPoolCmd() {}

type HttpPoolStop struct {
	ReplyTo AlPid[HttpPoolReply]
	Nonce int64
}

func (HttpPoolStop) isHttpPoolCmd() {}

// A client response has textual fields, a numeric status, and normalized response headers.
type HttpResponseValue = any /* string | int64 | map[string]any */

// Replies are correlated with the pool PID so independent pools can share a caller mailbox.
type HttpPoolReply interface {
	isHttpPoolReply()
}

type HttpPoolSocket struct {
	From AlPid[HttpPoolCmd]
	Nonce int64
	ClaimNonce int64
	Fd *int64
}

func (HttpPoolSocket) isHttpPoolReply() {}

type HttpPoolReturned struct {
	From AlPid[HttpPoolCmd]
	Nonce int64
}

func (HttpPoolReturned) isHttpPoolReply() {}

type HttpPoolCounts struct {
	From AlPid[HttpPoolCmd]
	Nonce int64
	Counts map[AlSym]int64
}

func (HttpPoolCounts) isHttpPoolReply() {}

type HttpPoolStopped struct {
	From AlPid[HttpPoolCmd]
	Nonce int64
}

func (HttpPoolStopped) isHttpPoolReply() {}

// Persistent keep-alive pinned HTTPS client session (thread latest returned value per request).
type HttpsSession struct {
	Conn tls.Tlsconnection
	Host string
	Port int64
	Buf string
}

func makeHttpssession(conn tls.Tlsconnection, host string, port int64, buf string) HttpsSession {
	return HttpsSession{Conn: conn, Host: host, Port: port, Buf: buf}
}

// Extract the underlying raw TCP file descriptor from an opaque TLSConnection without touching acr_tls.
// The pattern lists every TLSConnection field (fd first, then keys, sequences, traffic secrets, KeyUpdate flag).
// local
func tlsConnFd(conn tls.Tlsconnection) int64 {
	_ = conn
	if false {
		return fd
	}
	panic("non-exhaustive")
}

// Request, response, stream and server records are heterogeneous maps keyed by symbols. Under
// --strict-types their value type is a type parameter: a record is built as a mixed literal, then
// widened here at zero cost (the constant-false join only steers the type checker).
// local
func hrec[U any, V any](m map[AlSym]U) map[AlSym]V {
	e := func() any { if (0 == 1) { return alSym("hrec") }; return m }()
	return e
}

// Extracts an integer option from opts map or returns default-val (non-integer values fall back too).
// local
func optI64[U any](opts *map[AlSym]U, key AlSym, defaultVal int64) int64 {
	if (mapp(opts) && alHas(opts, key)) {
		v := func() any { if (0 == 1) { return alSym("opt") }; return alGet(opts, key) }()
		if (numberp(v) && (!f64p(v))) {
			return v
		} else {
			return defaultVal
		}
	} else {
		return defaultVal
	}
}

// Builds an HTTP response map with :status, :headers, and :body fields.
func acrHttpResponse[K any, U any, V any](status int64, headers *map[K]U, body string) map[AlSym]V {
	return hrec(
		map[any]any{
			alSym(":status"): status,
			alSym(":headers"): func() any { if mapp(headers) { return headers }; return map[any]any{} }(),
			alSym(":body"): func() any { if stringp(body) { return body }; return "" }(),
		},
	)
}

// Builds a JSON HTTP response with Content-Type: application/json; charset=utf-8.
func acrHttpJson[V any](status int64, body string) map[AlSym]V {
	return acrHttpResponse(status, map[any]any{"content-type": "application/json; charset=utf-8"}, body)
}

// Builds a plain-text HTTP response with Content-Type: text/plain; charset=utf-8.
func acrHttpText[V any](status int64, body string) map[AlSym]V {
	return acrHttpResponse(status, map[any]any{"content-type": "text/plain; charset=utf-8"}, body)
}

// Returns t if status forbids a response body and an implied Content-Length (1xx, 204, 304).
// local
func statusNoBodyP[A any](status A) bool {
	s := func() any { if (0 == 1) { return alSym("status") }; return status }()
	return (numberp(s) && (!f64p(s)) && (((s >= 100) && (s < 200)) || (s == 204) || (s == 304)))
}

// Returns t if status is informational (1xx), which a client never takes as the final response to a request.
// local
func statusInterimP[A any](status A) bool {
	s := func() any { if (0 == 1) { return alSym("status") }; return status }()
	return (numberp(s) && (!f64p(s)) && (s >= 100) && (s < 200))
}

// Returns t if any header entry in hdrs specifies Connection containing exact token "close".
// local
func headersCloseLoop[K any, U any](hdrs map[K]U, keys []K) bool {
	if (keys == nil) {
		return nil
	} else {
		k0 := alHead(keys)
		name := httpTrimOws(alStr(k0))
		if ((alLen(name) == 10) &&
			alTruthy(httpEqCiSliceP(name, 0, 10, "connection")) &&
			alTruthy(httpHeaderHasTokenCiP(sanitizeHdrStr(alStr(hdrs[k0])), "close"))) {
			return true
		} else {
			return headersCloseLoop(hdrs, alTail(keys))
		}
	}
}

// Returns t if headers map hdrs explicitly sets a Connection header with exact token "close".
// local
func headersClosesConnP[K any, U any](hdrs map[K]U) bool {
	return headersCloseLoop(hdrs, mapKeys(hdrs))
}

// Returns t if response map resp explicitly sets a Connection header with exact token "close".
// local
func respClosesConnP[V any](resp0 map[AlSym]V) bool {
	resp := func() any { if (0 == 1) { return alSym("resp") }; return resp0 }()
	hdrs := alGet(resp, alSym(":headers"))
	return (mapp(hdrs) &&
		(alLen(hdrs) > 0) &&
		(!((alLen(hdrs) == 1) && alHas(hdrs, "content-type"))) &&
		alTruthy(headersClosesConnP(hdrs)))
}

// Returns a complete wire line for either built-in media type without converting or sanitizing it.
// local
func canonicalContentTypeLine[U any](ct U) *string {
	if alEqual(ct, "application/json; charset=utf-8") {
		return "content-type: application/json; charset=utf-8\r\n"
	} else if alEqual(ct, "text/plain; charset=utf-8") {
		return "content-type: text/plain; charset=utf-8\r\n"
	} else {
		return nil
	}
}

// Small responses can reuse decimal length strings instead of allocating a conversion per write.
// local
func bodyLengthText(size int64) string {
	if (size < 100) {
		return alAt([]any{
			"0",
			"1",
			"2",
			"3",
			"4",
			"5",
			"6",
			"7",
			"8",
			"9",
			"10",
			"11",
			"12",
			"13",
			"14",
			"15",
			"16",
			"17",
			"18",
			"19",
			"20",
			"21",
			"22",
			"23",
			"24",
			"25",
			"26",
			"27",
			"28",
			"29",
			"30",
			"31",
			"32",
			"33",
			"34",
			"35",
			"36",
			"37",
			"38",
			"39",
			"40",
			"41",
			"42",
			"43",
			"44",
			"45",
			"46",
			"47",
			"48",
			"49",
			"50",
			"51",
			"52",
			"53",
			"54",
			"55",
			"56",
			"57",
			"58",
			"59",
			"60",
			"61",
			"62",
			"63",
			"64",
			"65",
			"66",
			"67",
			"68",
			"69",
			"70",
			"71",
			"72",
			"73",
			"74",
			"75",
			"76",
			"77",
			"78",
			"79",
			"80",
			"81",
			"82",
			"83",
			"84",
			"85",
			"86",
			"87",
			"88",
			"89",
			"90",
			"91",
			"92",
			"93",
			"94",
			"95",
			"96",
			"97",
			"98",
			"99",
		}, size)
	} else {
		return alStr(size)
	}
}

// Emits default framing and a canonical Content-Type (or no type) directly into one buffer.
// local
func formatSimpleResponse(statusLine string, typeLine string, connLine string, body string, bodySize int64, noBody bool) string {
	if alTruthy(noBody) {
		return alCat(statusLine, typeLine, connLine)
	} else {
		return alCat(statusLine, typeLine, "content-length: ", bodyLengthText(bodySize), "\r\n", connLine, body)
	}
}

// Serializes a complete non-chunked HTTP/1.1 response map into a single wire string. For HEAD
// requests (head-p) the body is omitted while Content-Length still reports its size; 1xx/204/304 never
// carry a body or an implied Content-Length, so a keep-alive peer cannot read body bytes as the next
// response; a handler's Transfer-Encoding (and Content-Length, except on HEAD and 304) is dropped.
// local
func formatHttpResponseWire[V any](resp0 map[AlSym]V, keepAlive bool, headP bool) string {
	resp := func() any { if (0 == 1) { return alSym("resp") }; return resp0 }()
	status0 := alGet(resp, alSym(":status"))
	status := func() any { if ((status0 == nil) && (!(alHas(resp, alSym(":status"))))) { return 200 }; return status0 }()
	hdrs := alGet(resp, alSym(":headers"))
	rawBody := alGet(resp, alSym(":body"))
	body0 := func() any { if stringp(rawBody) { return rawBody }; return "" }()
	noBody := statusNoBodyP(status)
	body := func() any { if (alTruthy(headP) || alTruthy(noBody)) { return "" }; return body0 }()
	statusLine := formatStatusLine(status)
	hlen := func() any { if mapp(hdrs) { return alLen(hdrs) }; return 0 }()
	connHdr := func() any { if alTruthy(keepAlive) { return "connection: keep-alive\r\n\r\n" }; return "connection: close\r\n\r\n" }()
	if (hlen == 0) {
		return formatSimpleResponse(statusLine, "", connHdr, body, alLen(body0), noBody)
	} else if ((hlen == 1) && alHas(hdrs, "content-type")) {
		ct := alGet(hdrs, "content-type")
		line := canonicalContentTypeLine(ct)
		return formatSimpleResponse(
			statusLine,
			func() any { if (line == nil) { return alCat("content-type: ", sanitizeHdrStr(alStr(ct)), "\r\n") }; return line }(),
			connHdr,
			body,
			alLen(body0),
			noBody,
		)
	} else {
		keepCl := alOr(
			alAnd(headP, func() any { return (!alTruthy(noBody)) }),
			func() any {
				return (numberp(status) && (!f64p(status)) && (status == 304))
			},
		)
		ft := formatHeadersTracked(
			hdrs,
			mapKeys(hdrs),
			[]any{statusLine},
			nil,
			nil,
			nil,
			nil,
			(!alTruthy(keepCl)),
			true,
		)
		h1 := alAt(ft, 0)
		hasCl := alAt(ft, 1)
		hasConn := alAt(ft, 2)
		hasTe := alAt(ft, 3)
		h2 := func() any { if (alTruthy(noBody) || alTruthy(hasCl) || alTruthy(hasTe)) { return h1 }; return alCons(alCat("content-length: ", alStr(alLen(body0)), "\r\n"), h1) }()
		h3 := func() any { if alTruthy(hasConn) { return h2 }; return alCons(func() any { if alTruthy(keepAlive) { return "connection: keep-alive\r\n" }; return "connection: close\r\n" }(), h2) }()
		parts := func() any { if (alLen(body) > 0) { return alCons(body, alCons("\r\n", h3)) }; return alCons("\r\n", h3) }()
		return bytesConcat(reverse(parts))
	}
}

// Writes an already framed response, checking that no partial write is reported as success.
// local
// !caps: !io
func writeHttpWire(fd int64, wire string, timeoutMs int64) bool {
	nw := net.acrTcpWriteOpt(fd, wire, timeoutMs)
	return ((!(nw == nil)) && (nw == alLen(wire)))
}

// Serializes and writes a complete non-chunked HTTP/1.1 response to fd in a single write.
// local
// !caps: !io
func writeHttpResponse[V any](fd int64, resp0 map[AlSym]V, keepAlive bool, timeoutMs int64, headP bool) bool {
	return writeHttpWire(fd, formatHttpResponseWire(resp0, keepAlive, headP), timeoutMs)
}

// Serializes and writes a complete non-chunked HTTP/1.1 response over TLS 1.3, returning updated TLSConnection or nil.
// local
// !caps: !io
func tlsWriteHttpResponse[V any](conn tls.Tlsconnection, resp0 map[AlSym]V, keepAlive bool, headP bool) *tls.Tlsconnection {
	wire := formatHttpResponseWire(resp0, keepAlive, headP)
	return tls.acrTlsWrite(conn, wire)
}

// Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_pid_alive) p): whether a
// local pid names a live actor, with no monitor, spawn or allocation. Calls (self) so stock -O2 leaf inlining
// never eliminates the direct call site.
// local
// !caps: !actors
func __acr_rt_pid_alive[M any](p AlPid[M]) bool {
	_s := self()
	if alEq(p, _s) {
		return true
	} else {
		return pidp(p)
	}
}

// Connection-scoped TLS stream gate. Holding the stream's TLSConnection here, not as a marker in the handler's
// mailbox, means no drain (recv, recv-timeout, wildcard recv-match) or ALIEN_ACR_MAX_MBOX can hide a hand-off:
// one Claim per epoch, and Close tells the connection actor whether its own state is still current.
// st: 'idle, 'open (streaming), 'done (conn kept for Close) or 'dead; used: some stream was ever granted.
// local
// !caps: (!io !actors)
func tlsGateLoop(owner AlPid[TlsGateAns], epoch int64, st AlSym, conn *tls.Tlsconnection, ka bool, used bool) AlSym {
	var me AlPid[TlsGateCmd] = self()
	if (!alTruthy(__acr_rt_pid_alive(owner))) {
		return tlsGateOwnerDown(me, used)
	} else {
		__xar_msg := alRecv() // recv-match
		if __xar_v, ok := __xar_msg.(TlsGateClaim); ok {
			r := __xar_v.ReplyTo
			_ = r
			e := __xar_v.Epoch
			_ = e
			n := __xar_v.Nonce
			_ = n
			c := __xar_v.Conn
			_ = c
			wire := __xar_v.Wire
			_ = wire
			k := __xar_v.Ka
			_ = k
			if (alEq(st, alSym("idle")) && (e == epoch) && alEqual(r, owner)) {
				c2 := tls.acrTlsWrite(c, wire)
				send(
					r,
					TlsGateReply{From: me, Key: e, Nonce: n, Outcome: func() any { if (c2 == nil) { return alSym("fail") }; return alSym("ok") }(), Conn: nil, Ka: nil},
				)
				return tlsGateLoop(
					owner,
					epoch,
					func() any { if (c2 == nil) { return alSym("dead") }; return alSym("open") }(),
					c2,
					k,
					true,
				)
			} else {
				send(r, TlsGateReply{From: me, Key: e, Nonce: n, Outcome: alSym("fail"), Conn: nil, Ka: nil})
				return tlsGateLoop(owner, epoch, st, conn, ka, used)
			}
		}
		if __xar_v, ok := __xar_msg.(TlsGateWrite); ok {
			r := __xar_v.ReplyTo
			_ = r
			sid := __xar_v.Sid
			_ = sid
			n := __xar_v.Nonce
			_ = n
			wire := __xar_v.Wire
			_ = wire
			fin := __xar_v.Finish
			_ = fin
			if (alEq(st, alSym("open")) && (sid == epoch) && (!(conn == nil))) {
				c2 := func() any { if (alLen(wire) == 0) { return conn }; return tls.acrTlsWrite(conn, wire) }()
				send(
					r,
					TlsGateReply{From: me, Key: sid, Nonce: n, Outcome: func() any { if (c2 == nil) { return alSym("fail") }; return alSym("ok") }(), Conn: nil, Ka: nil},
				)
				return tlsGateLoop(
					owner,
					epoch,
					func() any {
						if (c2 == nil) {
							return alSym("dead")
						} else if alTruthy(fin) {
							return alSym("done")
						} else {
							return alSym("open")
						}
					}(),
					c2,
					ka,
					used,
				)
			} else {
				send(r, TlsGateReply{From: me, Key: sid, Nonce: n, Outcome: alSym("fail"), Conn: nil, Ka: nil})
				return tlsGateLoop(owner, epoch, st, conn, ka, used)
			}
		}
		if __xar_v, ok := __xar_msg.(TlsGateClose); ok {
			r := __xar_v.ReplyTo
			_ = r
			e := __xar_v.Epoch
			_ = e
			n := __xar_v.Nonce
			_ = n
			if (!(alEqual(r, owner) && (e == epoch))) {
				send(r, TlsGateReply{From: me, Key: e, Nonce: n, Outcome: alSym("abort"), Conn: nil, Ka: nil})
				return tlsGateLoop(owner, epoch, st, conn, ka, used)
			} else if alEq(st, alSym("idle")) {
				send(r, TlsGateReply{From: me, Key: e, Nonce: n, Outcome: alSym("free"), Conn: nil, Ka: nil})
				return tlsGateLoop(owner, alWrap((epoch + 1)), alSym("idle"), nil, nil, used)
			} else if alEq(st, alSym("done")) {
				send(r, TlsGateReply{From: me, Key: e, Nonce: n, Outcome: alSym("done"), Conn: conn, Ka: ka})
				return tlsGateLoop(owner, alWrap((epoch + 1)), alSym("idle"), nil, nil, used)
			} else {
				send(r, TlsGateReply{From: me, Key: e, Nonce: n, Outcome: alSym("abort"), Conn: nil, Ka: nil})
				return tlsGateLoop(owner, epoch, alSym("dead"), nil, nil, used)
			}
		}
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("down")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			p := alHead(alTail(__xar_msg))
			_ = p
			if alEqual(p, owner) {
				return tlsGateOwnerDown(me, used)
			}
		}
		return tlsGateLoop(owner, epoch, st, conn, ka, used)
	}
}

// The gate's connection actor exited: a gate that never streamed exits at once (no producer can hold one of
// its handles); one that streamed lingers 500 ms first.
// local
// !caps: (!io !actors)
func tlsGateOwnerDown(me AlPid[TlsGateCmd], used bool) AlSym {
	if alTruthy(used) {
		return tlsGateLinger(me, alWrap((sysTimeNs() + 500000000)))
	} else {
		return alSym("owner-down")
	}
}

// Linger until deadline-ns, failing every command (queued ones first) so a late producer returns at once; the
// deadline is checked before each receive, so continuous producer traffic cannot extend it. Later callers find
// the gate dead through the runtime's liveness check.
// local
// !caps: (!io !actors)
func tlsGateLinger(me AlPid[TlsGateCmd], deadlineNs int64) AlSym {
	leftMs := alWrap(alDiv(alWrap((deadlineNs - sysTimeNs())), 1000000))
	if (leftMs <= 0) {
		return alSym("owner-down")
	} else {
		__xar_msg := alRecvTimeout(leftMs) // recv-match
		if __xar_msg == nil {
			return alSym("owner-down")
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(TlsGateWrite); ok {
				r := __xar_v.ReplyTo
				_ = r
				sid := __xar_v.Sid
				_ = sid
				n := __xar_v.Nonce
				_ = n
				_w := __xar_v.Wire
				_ = _w
				_f := __xar_v.Finish
				_ = _f
				send(r, TlsGateReply{From: me, Key: sid, Nonce: n, Outcome: alSym("fail"), Conn: nil, Ka: nil})
				return tlsGateLinger(me, deadlineNs)
			}
			if __xar_v, ok := __xar_m.(TlsGateClaim); ok {
				r := __xar_v.ReplyTo
				_ = r
				e := __xar_v.Epoch
				_ = e
				n := __xar_v.Nonce
				_ = n
				_c := __xar_v.Conn
				_ = _c
				_w := __xar_v.Wire
				_ = _w
				_k := __xar_v.Ka
				_ = _k
				send(r, TlsGateReply{From: me, Key: e, Nonce: n, Outcome: alSym("fail"), Conn: nil, Ka: nil})
				return tlsGateLinger(me, deadlineNs)
			}
			if __xar_v, ok := __xar_m.(TlsGateClose); ok {
				r := __xar_v.ReplyTo
				_ = r
				e := __xar_v.Epoch
				_ = e
				n := __xar_v.Nonce
				_ = n
				send(r, TlsGateReply{From: me, Key: e, Nonce: n, Outcome: alSym("abort"), Conn: nil, Ka: nil})
				return tlsGateLinger(me, deadlineNs)
			}
			return tlsGateLinger(me, deadlineNs)
		}
	}
}

// Spawn the gate for connection actor owner; it exits with owner (after the grace period if it streamed).
// local
// !caps: (!io !actors)
func tlsGateSpawn(owner AlPid[TlsGateAns]) AlPid[TlsGateCmd] {
	return spawn(
		func() any {
			monitor(owner)
			return tlsGateLoop(owner, 1, alSym("idle"), nil, nil, nil)
		},
		nil,
	)
}

// Build a GateRes; the typed signature carries the tuple type out of recv-match clauses.
// local
func gateRes(outcome AlSym, conn *tls.Tlsconnection, ka bool) GateRes {
	return []any{outcome, conn, ka}
}

// Wait for the gate's reply to (key, nonce) without monitoring it: after each silent slice (doubling to 1 s) ask
// the runtime whether the gate still lives. Returns the reply, 'gone (gate dead) or 'timeout at deadline-ns.
// local
// !caps: (!io !actors)
func tlsGateAwait(gate AlPid[TlsGateCmd], key int64, nonce int64, sliceMs int64, deadlineNs int64) GateRes {
	leftMs := alWrap(alDiv(alWrap((deadlineNs - sysTimeNs())), 1000000))
	last := (leftMs <= sliceMs)
	waitMs := func() any {
		if (!alTruthy(last)) {
			return sliceMs
		} else if (leftMs > 0) {
			return leftMs
		} else {
			return 0
		}
	}()
	var res GateRes = func() any {
		__xar_msg := alRecvTimeout(waitMs) // recv-match
		if __xar_msg == nil {
			return gateRes(
				func() any { if alTruthy(last) { return alSym("timeout") }; return alSym("slow") }(),
				nil,
				nil,
			)
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(TlsGateReply); ok {
				from := __xar_v.From
				_ = from
				k := __xar_v.Key
				_ = k
				n := __xar_v.Nonce
				_ = n
				outcome := __xar_v.Outcome
				_ = outcome
				conn := __xar_v.Conn
				_ = conn
				ka := __xar_v.Ka
				_ = ka
				if (alEqual(from, gate) && (k == key) && (n == nonce)) {
					return gateRes(outcome, conn, ka)
				}
			}
			return nil
		}
	}()
	if (!(alEq(alAt(res, 0), alSym("slow")))) {
		return res
	} else if alTruthy(__acr_rt_pid_alive(gate)) {
		return tlsGateAwait(
			gate,
			key,
			nonce,
			func() any { if (sliceMs < 500) { return alWrap((sliceMs * 2)) }; return 1000 }(),
			deadlineNs,
		)
	} else {
		__xar_msg := alRecvTimeout(0) // recv-match
		if __xar_msg == nil {
			return gateRes(alSym("gone"), nil, nil)
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(TlsGateReply); ok {
				from := __xar_v.From
				_ = from
				k := __xar_v.Key
				_ = k
				n := __xar_v.Nonce
				_ = n
				outcome := __xar_v.Outcome
				_ = outcome
				conn := __xar_v.Conn
				_ = conn
				ka := __xar_v.Ka
				_ = ka
				if (alEqual(from, gate) && (k == key) && (n == nonce)) {
					return gateRes(outcome, conn, ka)
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Send cmd, keyed by key and nonce, to gate and wait up to wait-ms (1 ms to one day) for its reply; a gate that
// already exited answers 'gone at once. A timeout aborts the connection by closing raw-fd, which fails any
// blocked gate write at once, then collects that late reply.
// local
// !caps: (!io !actors)
func tlsGateRequest(gate AlPid[TlsGateCmd], cmd TlsGateCmd, key int64, nonce int64, waitMs int64, rawFd int64) GateRes {
	if (!alTruthy(__acr_rt_pid_alive(gate))) {
		return gateRes(alSym("gone"), nil, nil)
	} else {
		ms := func() any {
			if (waitMs > 86400000) {
				return 86400000
			} else if (waitMs < 1) {
				return 1
			} else {
				return waitMs
			}
		}()
		_s := send(gate, cmd)
		res := tlsGateAwait(gate, key, nonce, 1, alWrap((sysTimeNs() + alWrap((ms * 1000000)))))
		if alEq(alAt(res, 0), alSym("timeout")) {
			net.acrTcpClose(rawFd)
			tlsGateAwait(gate, key, nonce, 1, alWrap((sysTimeNs() + 1000000000)))
			return res
		} else {
			return res
		}
	}
}

// Write one chunk (finish nil) or the terminator (finish t) of HTTPS stream st through its gate, from the
// connection actor or any other actor, returning whether the gate encrypted and sent it.
// local
// !caps: (!io !actors)
func tlsGateCall[V any](st map[AlSym]V, wire string, finish bool) bool {
	var me AlPid[TlsGateAns] = self()
	sid := st[alSym(":tls-sid")]
	tmo := st[alSym(":timeout-ms")]
	nonce := sysTimeNs()
	res := tlsGateRequest(
		st[alSym(":tls-gate")],
		TlsGateWrite{ReplyTo: me, Sid: sid, Nonce: nonce, Wire: wire, Finish: finish},
		sid,
		nonce,
		func() any { if (tmo > 0) { return tmo }; return 15000 }(),
		st[alSym(":tls-fd")],
	)
	return alEq(alAt(res, 0), alSym("ok"))
}

// Start a chunked/SSE response, or a header-only response when the method or status forbids a body.
// Handler framing fields are replaced; an informational status never keeps the connection alive. Over HTTPS
// only the connection actor may start, with the unmodified current request map (anything else is refused
// without writing); its TLS gate grants one stream per request, whose handle any actor may write and end.
// RFC 9112 Section 6.1: an HTTP/1.0 request never gets Transfer-Encoding, so its body streams raw and the
// connection closes to delimit it (:raw), while HTTP/1.1 (and any bare fd) keeps chunked framing.
// !caps: (!io !actors)
func acrHttpStreamStart[A any, K any, U any, V any](reqOrFd A, status int64, headers *map[K]U) map[AlSym]V {
	rq := func() any { if (0 == 1) { return alSym("req") }; return reqOrFd }()
	isReq := mapp(rq)
	fd := func() any { if alTruthy(isReq) { return alGet(rq, alSym(":fd")) }; return rq }()
	noBody := alOr(
		statusNoBodyP(status),
		func() any {
			return alAnd(isReq, func() any { return alEqual(alGet(rq, alSym(":method")), "HEAD") })
		},
	)
	raw := alAnd(
		isReq,
		func() any {
			return ((!alTruthy(noBody)) && alEqual(alGet(rq, alSym(":version")), "HTTP/1.0"))
		},
	)
	ka := func() any { if (alTruthy(isReq) && alHas(rq, alSym(":keep-alive")) && (!alTruthy(statusInterimP(status)))) { return alGet(rq, alSym(":keep-alive")) }; return nil }()
	tmo := func() any { if (alTruthy(isReq) && alHas(rq, alSym(":write-timeout-ms"))) { return alGet(rq, alSym(":write-timeout-ms")) }; return 15000 }()
	hdrs := func() any { if mapp(headers) { return headers }; return map[any]any{} }()
	kaEff := alAnd(ka, func() any { return ((!alTruthy(raw)) && (!alTruthy(headersClosesConnP(hdrs)))) })
	statusLine := formatStatusLine(status)
	hdrsOut := func() any { if alTruthy(raw) { return stripFramingLoop(hdrs, mapKeys(hdrs)) }; return hdrs }()
	ft := formatHeadersTracked(
		hdrsOut,
		mapKeys(hdrsOut),
		[]any{statusLine},
		nil,
		nil,
		nil,
		nil,
		true,
		true,
	)
	h1 := alAt(ft, 0)
	hasConn := alAt(ft, 2)
	h2 := func() any { if (alTruthy(noBody) || alTruthy(raw)) { return h1 }; return alCons("transfer-encoding: chunked\r\n", h1) }()
	h3 := func() any { if alTruthy(hasConn) { return h2 }; return alCons(func() any { if alTruthy(kaEff) { return "connection: keep-alive\r\n" }; return "connection: close\r\n" }(), h2) }()
	wire := bytesConcat(reverse(alCons("\r\n", h3)))
	if (alTruthy(isReq) && alHas(rq, alSym(":tls-conn"))) {
		var me AlPid[TlsGateAns] = self()
		if ((!(alHas(rq, alSym(":tls-owner")))) ||
			(!(alEqual(me, alGet(rq, alSym(":tls-owner"))))) ||
			(!(alTruthy(pidp(alGet(rq, alSym(":tls-gate")))))) ||
			(!(numberp(alGet(rq, alSym(":tls-epoch"))))) ||
			f64p(alGet(rq, alSym(":tls-epoch")))) {
			return hrec(
				map[any]any{
					alSym(":fd"): fd,
					alSym(":keep-alive"): nil,
					alSym(":timeout-ms"): tmo,
					alSym(":ok"): nil,
					alSym(":no-body"): noBody,
				},
			)
		} else {
			gate := alGet(rq, alSym(":tls-gate"))
			epoch := alGet(rq, alSym(":tls-epoch"))
			tlsConn := alGet(rq, alSym(":tls-conn"))
			rawFd := tlsConnFd(tlsConn)
			nonce := sysTimeNs()
			res := tlsGateRequest(
				gate,
				TlsGateClaim{ReplyTo: me, Epoch: epoch, Nonce: nonce, Conn: tlsConn, Wire: wire, Ka: kaEff},
				epoch,
				nonce,
				func() any { if (tmo > 0) { return tmo }; return 15000 }(),
				rawFd,
			)
			return hrec(
				map[any]any{
					alSym(":fd"): fd,
					alSym(":keep-alive"): kaEff,
					alSym(":timeout-ms"): tmo,
					alSym(":ok"): alEq(alAt(res, 0), alSym("ok")),
					alSym(":no-body"): noBody,
					alSym(":raw"): raw,
					alSym(":tls-gate"): gate,
					alSym(":tls-sid"): epoch,
					alSym(":tls-fd"): rawFd,
					alSym(":tls-starter"): me,
				},
			)
		}
	} else {
		nw := net.acrTcpWriteOpt(fd, wire, tmo)
		ok := ((!(nw == nil)) && (nw == alLen(wire)))
		return hrec(
			map[any]any{
				alSym(":fd"): fd,
				alSym(":keep-alive"): kaEff,
				alSym(":timeout-ms"): tmo,
				alSym(":ok"): ok,
				alSym(":no-body"): noBody,
				alSym(":raw"): raw,
			},
		)
	}
}

// Writes one HTTP/1.1 chunked transfer-encoding frame (raw bytes for an HTTP/1.0 :raw stream) to stream
// handle st (HTTP or HTTPS), returning t on success.
// !caps: (!io !actors)
func acrHttpStreamChunk[V any](st0 map[AlSym]V, data string) bool {
	st := func() any { if (0 == 1) { return alSym("stream") }; return st0 }()
	if (!(alTruthy(alGet(st, alSym(":ok"))))) {
		return nil
	} else {
		n := alLen(data)
		if (alTruthy(alGet(st, alSym(":no-body"))) || (n == 0)) {
			return true
		} else {
			tmo := alGet(st, alSym(":timeout-ms"))
			frame := func() any { if alTruthy(alGet(st, alSym(":raw"))) { return data }; return alCat(intToHex(n), "\r\n", data, "\r\n") }()
			if alHas(st, alSym(":tls-gate")) {
				return tlsGateCall(st, frame, nil)
			} else {
				fd := alGet(st, alSym(":fd"))
				nw := net.acrTcpWriteOpt(fd, frame, tmo)
				return ((!(nw == nil)) && (nw == alLen(frame)))
			}
		}
	}
}

// Finish a chunked stream (no terminator on header-only or HTTP/1.0 :raw responses, whose close ends the body),
// returning a streamed completion marker map handlers can return directly; HTTPS final state stays at the gate.
// !caps: (!io !actors)
func acrHttpStreamEnd[U any, V any](st0 map[AlSym]U) map[AlSym]V {
	st := func() any { if (0 == 1) { return alSym("stream") }; return st0 }()
	if (!(alTruthy(alGet(st, alSym(":ok"))))) {
		return hrec(map[any]any{alSym(":streamed"): true, alSym(":keep-alive"): nil, alSym(":ok"): nil})
	} else if alHas(st, alSym(":tls-gate")) {
		ok := tlsGateCall(
			st,
			func() any { if (alTruthy(alGet(st, alSym(":no-body"))) || alTruthy(alGet(st, alSym(":raw")))) { return "" }; return "0\r\n\r\n" }(),
			true,
		)
		return hrec(
			map[any]any{
				alSym(":streamed"): true,
				alSym(":keep-alive"): alAnd(ok, func() any { return alGet(st, alSym(":keep-alive")) }),
				alSym(":ok"): ok,
			},
		)
	} else if (alTruthy(alGet(st, alSym(":no-body"))) || alTruthy(alGet(st, alSym(":raw")))) {
		return hrec(
			map[any]any{
				alSym(":streamed"): true,
				alSym(":keep-alive"): alGet(st, alSym(":keep-alive")),
				alSym(":ok"): true,
			},
		)
	} else {
		fd := alGet(st, alSym(":fd"))
		tmo := alGet(st, alSym(":timeout-ms"))
		nw := net.acrTcpWriteOpt(fd, "0\r\n\r\n", tmo)
		ok := ((!(nw == nil)) && (nw == 5))
		return hrec(
			map[any]any{
				alSym(":streamed"): true,
				alSym(":keep-alive"): alAnd(ok, func() any { return alGet(st, alSym(":keep-alive")) }),
				alSym(":ok"): ok,
			},
		)
	}
}

// Drops Content-Length, Transfer-Encoding and every Connection header variant from handler headers
// hdrs, so a send-file response emits one canonical Connection value across plain TCP and HTTPS.
// local
func stripFramingLoop[K any, U any](hdrs map[K]U, keys []K) map[K]U {
	if (keys == nil) {
		return hdrs
	} else {
		k0 := alHead(keys)
		name := httpTrimOws(alStr(k0))
		n := alLen(name)
		drop := alOr(
			alAnd((n == 14), func() any { return httpEqCiSliceP(name, 0, 14, "content-length") }),
			func() any {
				return alOr(
					alAnd((n == 17), func() any { return httpEqCiSliceP(name, 0, 17, "transfer-encoding") }),
					func() any {
						return alAnd((n == 10), func() any { return httpEqCiSliceP(name, 0, 10, "connection") })
					},
				)
			},
		)
		return stripFramingLoop(
			func() any { if alTruthy(drop) { return alDel(hdrs, k0) }; return hdrs }(),
			alTail(keys),
		)
	}
}

// Copy headers into a canonical (map str str) so HTTPS fallback can attach canonical framing headers.
// local
func copyStrHeaders[K any, U any](hdrs map[K]U, keys []K, acc map[string]string) map[string]string {
	if (keys == nil) {
		return acc
	} else {
		k0 := alHead(keys)
		return copyStrHeaders(hdrs, alTail(keys), alPut(acc, alStr(k0), alStr(hdrs[k0])))
	}
}

// Serves regular file path as a complete response from inside a handler. Handler Content-Length,
// Transfer-Encoding and Connection entries are normalized (one canonical Connection: close is emitted
// if closing), on both transports. Over plain TCP (including HEAD/304) the runtime reopens path
// non-blocking and validates regular-file mode & size before writing headers + zero-copy body; over
// HTTPS the fallback catches open/read failures cleanly as 404. A missing, unreadable, or non-regular
// path (directory, FIFO, socket, device) yields a 404 map; a size beyond the fixnum range yields 500.
// !caps: (!io !actors !fs-ro !try)
func acrHttpSendFile[K any, U any, V any](req map[AlSym]V, status int64, headers *map[K]U, path string) map[AlSym]V {
	rq := func() any { if (0 == 1) { return alSym("req") }; return req }()
	st := sysStat(path)
	hdrs0 := func() any { if mapp(headers) { return headers }; return map[any]any{} }()
	closes := headersClosesConnP(hdrs0)
	hdrs := stripFramingLoop(hdrs0, mapKeys(hdrs0))
	if ((st == nil) || (!((nth(2, st) & 61440) == 32768))) {
		return acrHttpText(404, "Not Found")
	} else if (alHead(st) > 1152921504606846975) {
		return acrHttpText(500, "Internal Server Error")
	} else if (alHas(rq, alSym(":tls-conn")) || (!(alHas(rq, alSym(":fd"))))) {
		rd := xaTry(
			func() string {
				return readFile(path)
			},
		)
		hdrsTls := copyStrHeaders(
			hdrs,
			mapKeys(hdrs),
			func() any { if alTruthy(closes) { return map[any]any{"connection": "close"} }; return map[any]any{} }(),
		)
		if (vecp(rd) && alEq(alAt(rd, 0), alSym("ok")) && stringp(alAt(rd, 1))) {
			return acrHttpResponse(status, hdrsTls, alAt(rd, 1))
		} else {
			return acrHttpText(404, "Not Found")
		}
	} else {
		size := alHead(st)
		fd := alGet(rq, alSym(":fd"))
		bodyless := alOr(statusNoBodyP(status), func() any { return alEqual(alGet(rq, alSym(":method")), "HEAD") })
		ka := func() any { if (alHas(rq, alSym(":keep-alive")) && (!alTruthy(statusInterimP(status)))) { return alGet(rq, alSym(":keep-alive")) }; return nil }()
		tmo := func() any { if alHas(rq, alSym(":write-timeout-ms")) { return alGet(rq, alSym(":write-timeout-ms")) }; return 15000 }()
		kaEff := alAnd(ka, func() any { return (!alTruthy(closes)) })
		ft := formatHeadersTracked(
			hdrs,
			mapKeys(hdrs),
			[]any{formatStatusLine(status)},
			nil,
			nil,
			nil,
			nil,
			true,
			true,
		)
		h1 := alAt(ft, 0)
		h2 := func() any { if alTruthy(statusNoBodyP(status)) { return h1 }; return alCons(alCat("content-length: ", alStr(size), "\r\n"), h1) }()
		h3 := alCons(func() any { if alTruthy(kaEff) { return "connection: keep-alive\r\n" }; return "connection: close\r\n" }(), h2)
		wire := bytesConcat(reverse(alCons("\r\n", h3)))
		bodyCnt := func() any { if alTruthy(bodyless) { return 0 }; return size }()
		if ((bodyCnt + alLen(wire)) > 1152921504606846975) {
			return acrHttpText(500, "Internal Server Error")
		} else {
			nw := net.acrNetSendfileStatus(fd, wire, path, 0, bodyCnt, tmo)
			if ((!(nw == nil)) && (nw < 0)) {
				return acrHttpText(404, "Not Found")
			} else {
				ok := ((!(nw == nil)) && (nw == alWrap((alLen(wire) + bodyCnt))))
				return hrec(
					map[any]any{
						alSym(":streamed"): true,
						alSym(":keep-alive"): alAnd(ok, func() any { return kaEff }),
						alSym(":ok"): ok,
					},
				)
			}
		}
	}
}

// Checks whether route method matches request method ("*" matches any method).
// local
func routeMethodOkP(routeMethod string, reqMethod string) bool {
	return (alEqual(routeMethod, "*") || alEqual(routeMethod, reqMethod))
}

// One dispatch entry: its method ("*" matches any), match path, prefix flag and request handler.
// The !e parameter publishes the handler's capabilities, so dispatch needs no dynamic call.
type Route[V any, W any] struct {
	Method string
	Path string
	Prefix bool
	Handler func(map[AlSym]V) map[AlSym]W
}

func makeRoute[V any, W any](method string, path string, prefix bool, handler func(map[AlSym]V) map[AlSym]W) Route[V, W] {
	return Route[V, W]{Method: method, Path: path, Prefix: prefix, Handler: handler}
}

// Builds an exact-path route for acr-http-router-typed ("*" as the method matches every method).
// !caps: !e
func acrHttpRoute[V any, W any](method string, path string, handler func(map[AlSym]V) map[AlSym]W) Route[V, W] {
	return makeRoute(method, path, nil, handler)
}

// Builds a prefix route matching every request path that starts with path.
// !caps: !e
func acrHttpRoutePrefix[V any, W any](method string, path string, handler func(map[AlSym]V) map[AlSym]W) Route[V, W] {
	return makeRoute(method, path, true, handler)
}

// The rank lets earlier prefix and wildcard routes retain precedence over an exact hit.
type ExactRoutes = map[string]map[string]int64

// Index exact routes once, retaining the first declaration for each method/path pair.
// Two map levels avoid allocating a composite string at dispatch or conflating keys with spaces.
// local
// !caps: !e
func indexRoutes[V any, W any](routes []Route[V, W], rank int64, exact ExactRoutes, dynamic []int64) struct{ Head ExactRoutes; Tail []int64 } {
	if (routes == nil) {
		return struct{ Head ExactRoutes; Tail []int64 }{Head: exact, Tail: reverse(dynamic)}
	} else {
		r := alHead(routes)
		method := routeMethod(r)
		path := routePath(r)
		if (alTruthy(routePrefix(r)) || alEqual(method, "*")) {
			return indexRoutes(alTail(routes), alWrap((rank + 1)), exact, alCons(rank, dynamic))
		} else {
			old := alGet(exact, method)
			paths := func() any { if (old == nil) { return map[any]any{} }; return old }()
			return indexRoutes(
				alTail(routes),
				alWrap((rank + 1)),
				func() any { if alHas(paths, path) { return exact }; return alPut(exact, method, alPut(paths, path, rank)) }(),
				dynamic,
			)
		}
	}
}

// Only prefix or wildcard routes declared before an exact match can override it.
// local
// !caps: (!io !actors !e)
func routeDispatchLoop[V any, W any](routes []Route[V, W], dynamic []int64, req map[AlSym]V, method string, path string, exact *int64) map[AlSym]W {
	if ((dynamic == nil) || ((!(exact == nil)) && (alHead(dynamic) >= exact))) {
		if (exact == nil) {
			return acrHttpText(404, "Not Found")
		} else {
			return (routeHandler(alAt(routes, exact)))(req)
		}
	} else {
		r := alAt(routes, alHead(dynamic))
		if (alTruthy(routeMethodOkP(routeMethod(r), method)) &&
			alTruthy(func() any { if alTruthy(routePrefix(r)) { return startsWithP(path, routePath(r)) }; return alEqual(path, routePath(r)) }())) {
			return routeHandler(r)(req)
		} else {
			return routeDispatchLoop(routes, alTail(dynamic), req, method, path, exact)
		}
	}
}

// Builds a typed handler with constant-time exact lookup and declaration-order fallback.
// !caps: (!io !actors !e)
func acrHttpRouterTyped[V any, W any](routes []Route[V, W]) func(map[AlSym]V) map[AlSym]W {
	if ((!(routes == nil)) && (alTail(routes) == nil) && (!alTruthy(routePrefix(alHead(routes))))) {
		r := alHead(routes)
		method := routeMethod(r)
		path := routePath(r)
		action := routeHandler(r)
		anyMethod := alEqual(method, "*")
		return func(req map[AlSym]V) map[AlSym]W {
			rq := func() any { if (0 == 1) { return alSym("req") }; return req }()
			if ((alTruthy(anyMethod) || alEqual(method, alGet(rq, alSym(":method")))) &&
				alEqual(path, alGet(rq, alSym(":path")))) {
				return action(req)
			} else {
				return acrHttpText(404, "Not Found")
			}
		}
	} else {
		table := indexRoutes(routes, 0, map[any]any{}, nil)
		exact := alHead(table)
		dynamic := alTail(table)
		var entries []Route[V, W] = alApply(vec, routes)
		return func(req map[AlSym]V) map[AlSym]W {
			rq := func() any { if (0 == 1) { return alSym("req") }; return req }()
			method := alGet(rq, alSym(":method"))
			path := alGet(rq, alSym(":path"))
			byPath := alGet(exact, method)
			hit := func() any { if (byPath == nil) { return nil }; return alGet(byPath, path) }()
			return routeDispatchLoop(entries, dynamic, req, method, path, hit)
		}
	}
}

// Route table built from a legacy untyped route list: its handlers publish no effects, so the
// table is instantiated at !dyn and only the legacy adapter below pays for dynamic dispatch.
type LegacyRoute[V any, W any] = Route[V, W]

// Keeps a legacy route's method/path typed: a non-string field can never match a request.
// local
func routeFieldStr[A any](field0 A) string {
	field := func() any { if (0 == 1) { return alSym("field") }; return field0 }()
	if stringp(field) {
		return field
	} else {
		return ""
	}
}

// Converts one legacy (method path handler) or ('prefix method path handler) list into a Route,
// normalizing a trailing-star pattern to a prefix match; nil for a malformed entry.
// local
// !caps: !dyn
func legacyRoute[R any, V any, W any](route0 R) *LegacyRoute[V, W] {
	route := func() any { if (0 == 1) { return alSym("route") }; return route0 }()
	if (!pairp(route)) {
		return nil
	} else if alEq(alHead(route), alSym("prefix")) {
		return makeRoute(routeFieldStr(nth(1, route)), routeFieldStr(nth(2, route)), true, nth(3, route))
	} else {
		pattern := routeFieldStr(nth(1, route))
		n := alLen(pattern)
		if ((n > 0) && (alAt(pattern, alWrap((n - 1))) == 42)) {
			return makeRoute(routeFieldStr(nth(0, route)), alSub(pattern, 0, alWrap((n - 1))), true, nth(2, route))
		} else {
			return makeRoute(routeFieldStr(nth(0, route)), pattern, nil, nth(2, route))
		}
	}
}

// Builds the typed route table of a legacy route list, preserving declaration order and
// skipping malformed entries exactly as the untyped dispatcher used to skip them.
// local
// !caps: !dyn
func legacyRoutes[R any, V any, W any](routes []R, acc []LegacyRoute[V, W]) []LegacyRoute[V, W] {
	if (routes == nil) {
		return reverse(acc)
	} else {
		rt := legacyRoute(alHead(routes))
		return legacyRoutes(
			alTail(routes),
			func() any { if (rt == nil) { return acc }; return alCons(rt, acc) }(),
		)
	}
}

// Builds an HTTP request handler closure dispatching exact and prefix routes with 404 fallback.
// Legacy route lists carry untyped handlers, so their effects stay dynamic; acr-http-router-typed
// takes the same tables statically.
// !caps: (!io !actors !dyn)
func acrHttpRouter[R any, V any, W any](routes []R) func(map[AlSym]V) map[AlSym]W {
	return acrHttpRouterTyped(legacyRoutes(routes, nil))
}

// Invokes the handler on every request, including cache hits, and reports whether to read again.
// local
// !caps: (!io !actors !e)
func serveTcpRequest[V any, W any](fd int64, handler func(map[AlSym]V) map[AlSym]W, req map[AlSym]V, ka bool, headP bool, wrTmo int64) bool {
	return serveResponse(
		fd,
		func() any { if (0 == 1) { return alSym("resp") }; return handler(req) }(),
		ka,
		headP,
		wrTmo,
	)
}

// Writes one handler response and reports whether to read again.
// An informational response ends the connection: it cannot be followed by another final response.
// local
// !caps: !io
func serveResponse[W any](fd int64, resp0 map[AlSym]W, ka bool, headP bool, wrTmo int64) bool {
	resp := func() any { if (0 == 1) { return alSym("resp") }; return resp0 }()
	if (!mapp(resp)) {
		writeHttpResponse(fd, acrHttpText(500, "Invalid Handler Response"), nil, wrTmo, nil)
		return nil
	} else if alTruthy(alGet(resp, alSym(":streamed"))) {
		if (alTruthy(ka) && alTruthy(alGet(resp, alSym(":keep-alive")))) {
			return true
		} else {
			panic("non-exhaustive")
		}
	} else {
		status := alGet(resp, alSym(":status"))
		line := func() any {
			if alEq(status, 200) {
				return "HTTP/1.1 200 OK\r\n"
			} else if alEq(status, 404) {
				return "HTTP/1.1 404 Not Found\r\n"
			} else {
				return nil
			}
		}()
		hdrs := alGet(resp, alSym(":headers"))
		typeLine := func() any { if ((!(line == nil)) && mapp(hdrs) && (alLen(hdrs) == 1)) { return canonicalContentTypeLine(alGet(hdrs, "content-type")) }; return nil }()
		if ((!(typeLine == nil)) && (!(line == nil))) {
			body0 := alGet(resp, alSym(":body"))
			body := func() any { if stringp(body0) { return body0 }; return "" }()
			conn := func() any { if alTruthy(ka) { return "connection: keep-alive\r\n\r\n" }; return "connection: close\r\n\r\n" }()
			wire := formatSimpleResponse(
				line,
				typeLine,
				conn,
				func() any { if alTruthy(headP) { return "" }; return body }(),
				alLen(body),
				nil,
			)
			return (alTruthy(writeHttpWire(fd, wire, wrTmo)) && alTruthy(ka))
		} else {
			keep := alAnd(
				ka,
				func() any {
					return ((!alTruthy(statusInterimP(status))) && (!alTruthy(respClosesConnP(resp))))
				},
			)
			return (alTruthy(writeHttpResponse(fd, resp, keep, wrTmo, headP)) && alTruthy(keep))
		}
	}
}

// Last canonical keep-alive response of a repeated request: #(status body content-type wire), where body and
// content-type are the exact string objects the handler returned and wire their framed bytes ("" = none).
type WireCache = []any

// Placeholder cache that never matches: an empty wire marks it unused.
// local
func emptyWireCache() WireCache {
	return []any{0, "", "", ""}
}

// Runs the handler for a repeated keep-alive request (every request still reaches it) and writes the response.
// A response with the identical status, body string and content-type objects as the cached one reuses its wire
// bytes: strings are immutable, so the framing is byte-identical. Returns the next cache, or nil to stop.
// local
// !caps: (!io !actors !e)
func serveRepeatRequest[V any, W any](fd int64, handler func(map[AlSym]V) map[AlSym]W, req map[AlSym]V, headP bool, wrTmo int64, cache WireCache) *WireCache {
	resp := func() any { if (0 == 1) { return alSym("resp") }; return handler(req) }()
	if ((!mapp(resp)) || alTruthy(alGet(resp, alSym(":streamed")))) {
		if alTruthy(serveResponse(fd, resp, true, headP, wrTmo)) {
			return cache
		} else {
			panic("non-exhaustive")
		}
	} else {
		status := alGet(resp, alSym(":status"))
		hdrs := alGet(resp, alSym(":headers"))
		body0 := alGet(resp, alSym(":body"))
		ct := func() any { if (mapp(hdrs) && (alLen(hdrs) == 1)) { return alGet(hdrs, "content-type") }; return nil }()
		if ((alLen(alAt(cache, 3)) > 0) &&
			alEq(status, alAt(cache, 0)) &&
			alEq(body0, alAt(cache, 1)) &&
			alEq(ct, alAt(cache, 2))) {
			if alTruthy(writeHttpWire(fd, alAt(cache, 3), wrTmo)) {
				return cache
			} else {
				panic("non-exhaustive")
			}
		} else {
			line := func() any {
				if alEq(status, 200) {
					return "HTTP/1.1 200 OK\r\n"
				} else if alEq(status, 404) {
					return "HTTP/1.1 404 Not Found\r\n"
				} else {
					return nil
				}
			}()
			typeLine := func() any { if ((!(line == nil)) && (!(ct == nil))) { return canonicalContentTypeLine(ct) }; return nil }()
			if ((!(line == nil)) && (!(typeLine == nil)) && stringp(body0) && stringp(ct)) {
				wire := formatSimpleResponse(
					line,
					typeLine,
					"connection: keep-alive\r\n\r\n",
					func() any { if alTruthy(headP) { return "" }; return body0 }(),
					alLen(body0),
					nil,
				)
				if alTruthy(writeHttpWire(fd, wire, wrTmo)) {
					return []any{func() any { if alEq(status, 200) { return 200 }; return 404 }(), body0, ct, wire}
				} else {
					panic("non-exhaustive")
				}
			} else if alTruthy(serveResponse(fd, resp, true, headP, wrTmo)) {
				return cache
			} else {
				return nil
			}
		}
	}
}

// Byte-identical, standalone GET/HEAD heads need no reparsing. On a miss the entire read falls
// back to the cursor loop, including pipelined requests and partial headers, without discarding bytes.
// local
// !caps: (!io !actors !e)
func connServeRepeated[V any, W any](fd int64, handler func(map[AlSym]V) map[AlSym]W, cfg map[AlSym]int64, remReqs int64, wire string, req map[AlSym]V, headP bool, want int64, rdTmo int64, wrTmo int64, cache WireCache) AlSym {
	chunk := net.acrTcpReadOpt(fd, want, rdTmo)
	if (chunk == nil) {
		return alSym("timeout")
	} else if (alLen(chunk) == 0) {
		return alSym("eof")
	} else if ((remReqs > 1) && alEqual(chunk, wire)) {
		next := serveRepeatRequest(fd, handler, req, headP, wrTmo, cache)
		if (next == nil) {
			return alSym("done")
		} else {
			return connServeRepeated(
				fd,
				handler,
				cfg,
				alWrap((remReqs - 1)),
				wire,
				req,
				headP,
				want,
				rdTmo,
				wrTmo,
				next,
			)
		}
	} else {
		return connServeLoop(fd, chunk, 0, handler, cfg, remReqs)
	}
}

// Serves sequential requests, retaining an unread pipeline suffix via its cursor.
// local
// !caps: (!io !actors !e)
func connServeLoop[V any, W any](fd int64, buf string, start int64, handler func(map[AlSym]V) map[AlSym]W, cfg map[AlSym]int64, remReqs int64) AlSym {
	if (remReqs <= 0) {
		return alSym("max-requests")
	} else {
		rr := readHttpRequest(fd, buf, start, cfg)
		req0 := alAt(rr, 2)
		if ((!(alEq(alAt(rr, 0), alSym("ok")))) || (req0 == nil)) {
			tag := alAt(rr, 0)
			wrTmo := cfg[alSym(":write-timeout-ms")]
			if alEq(tag, alSym("too-large")) {
				writeHttpResponse(fd, acrHttpText(431, "Request Header Fields Too Large"), nil, wrTmo, nil)
			} else if alEq(tag, alSym("body-too-large")) {
				writeHttpResponse(fd, acrHttpText(413, "Content Too Large"), nil, wrTmo, nil)
			} else if alEq(tag, alSym("bad-request")) {
				writeHttpResponse(fd, acrHttpText(400, "Bad Request"), nil, wrTmo, nil)
			} else {
				_ = nil
			}
			return tag
		} else {
			req1 := func() any { if (0 == 1) { return alSym("req") }; return req0 }()
			nextBuf := alAt(rr, 3)
			nextStart := alAt(rr, 4)
			reqKa := alGet(req1, alSym(":keep-alive"))
			ka := alAnd(reqKa, func() any { return (remReqs > 1) })
			req := func() any { if alEq(reqKa, ka) { return req1 }; return alPut(req1, alSym(":keep-alive"), ka) }()
			wrTmo := cfg[alSym(":write-timeout-ms")]
			headP := alEqual(alGet(req, alSym(":method")), "HEAD")
			if (!(alTruthy(serveTcpRequest(fd, handler, req, ka, headP, wrTmo)))) {
				return alSym("done")
			} else if alTruthy(alAt(rr, 5)) {
				lim := alWrap((cfg[alSym(":max-header-bytes")] + 4))
				return connServeRepeated(
					fd,
					handler,
					cfg,
					alWrap((remReqs - 1)),
					nextBuf,
					req,
					headP,
					func() any { if (lim < 4096) { return lim }; return 4096 }(),
					cfg[alSym(":read-timeout-ms")],
					wrTmo,
					emptyWireCache(),
				)
			} else {
				return connServeLoop(fd, nextBuf, nextStart, handler, cfg, alWrap((remReqs - 1)))
			}
		}
	}
}

// RFC 9112 9.6: closing a socket that still holds unread input makes the kernel reset the connection, which drops
// response bytes still queued for the client. Wait up to first-ms for input (0 only takes what is pending); once
// some arrives, discard input until the client closes or goes quiet for 100 ms (1 s at most) so the caller's close
// is graceful. Returns nil only when that budget ran out.
// local
// !caps: !io
func lingerDrain(fd int64, firstMs int64) bool {
	first := net.acrTcpReadOpt(fd, 65536, firstMs)
	if ((first == nil) || (alLen(first) == 0)) {
		return true
	} else {
		return lingerDrainLoop(fd, alWrap((sysTimeNs() + 1000000000)))
	}
}

// Discard input in 64 KiB reads until EOF, an error, a 100 ms lull or deadline-ns.
// local
// !caps: !io
func lingerDrainLoop(fd int64, deadlineNs int64) bool {
	leftMs := alWrap(alDiv(alWrap((deadlineNs - sysTimeNs())), 1000000))
	if (leftMs <= 0) {
		return nil
	} else {
		chunk := net.acrTcpReadOpt(fd, 65536, func() any { if (leftMs < 100) { return leftMs }; return 100 }())
		if ((chunk == nil) || (alLen(chunk) == 0)) {
			return true
		} else {
			return lingerDrainLoop(fd, deadlineNs)
		}
	}
}

// Per-connection green actor: serves requests, closes fd cleanly (draining pipelined input the server will not
// answer unless the client already closed), and notifies reaper before exiting.
// local
// !caps: (!io !actors !e)
func connActor[V any, W any](fd int64, handler func(map[AlSym]V) map[AlSym]W, cfg map[AlSym]int64, reaper AlPid[HttpReaperMsg]) AlSym {
	{
		tag := connServeLoop(fd, "", 0, handler, cfg, cfg[alSym(":max-keep-alive-requests")])
		if (alEq(tag, alSym("eof")) || alEq(tag, alSym("eof-partial"))) {
			_ = nil
		} else {
			lingerDrain(fd, 0)
		}
	}
	net.acrTcpClose(fd)
	send(reaper, alCons(alSym("closed"), alCons(self(), nil)))
	return alSym("ok")
}

// Close every active connection socket (when fd >= 0) and forcefully kill its actor during server shutdown.
// local
// !caps: (!io !actors)
func reaperKillAll[M any](active map[AlPid[M]]int64, pids []AlPid[M]) bool {
	if (pids == nil) {
		return true
	} else {
		cpid := alHead(pids)
		cfd := active[cpid]
		if (cfd >= 0) {
			net.acrTcpClose(cfd)
		}
		sup.exitActor(cpid, alSym("kill"))
		return reaperKillAll(active, alTail(pids))
	}
}

// Wait for 'down from every killed plain-HTTP connection actor (or deadline), closing any late accepted sockets.
// local
// !caps: (!io !actors)
func reaperAwaitDowns(active map[AlPid[HttpConnMsg]]int64, deadlineNs int64) bool {
	if (alLen(active) == 0) {
		return true
	} else {
		remMs := alDiv((deadlineNs - sysTimeNs()), 1000000)
		if (remMs <= 0) {
			return nil
		} else {
			got := recvTimeout(remMs)
			if (got == nil) {
				return nil
			} else {
				msg := alTail(got)
				if (pairp(msg) && alEq(alHead(msg), alSym("down"))) {
					cpid := nth(1, msg)
					return reaperAwaitDowns(
						func() any { if (alTruthy(pidp(cpid)) && alHas(active, cpid)) { return alDel(active, cpid) }; return active }(),
						deadlineNs,
					)
				} else if (numberp(msg) && (!f64p(msg))) {
					net.acrTcpClose(msg)
					return reaperAwaitDowns(active, deadlineNs)
				} else if (pairp(msg) && alEq(alHead(msg), alSym("accept"))) {
					net.acrTcpClose(nth(1, msg))
					return reaperAwaitDowns(active, deadlineNs)
				} else {
					return reaperAwaitDowns(active, deadlineNs)
				}
			}
		}
	}
}

// Ends a reaper drain: in their original order, every request set aside while draining is re-queued, except
// that a concurrent stop's own drain request is answered at once (this drain has just covered it).
// local
// !caps: !actors
func reaperDrainFinish[H any](held []H) bool {
	if (held == nil) {
		return true
	} else {
		msg := func() any { if (0 == 1) { return alSym("held") }; return alHead(held) }()
		if (pairp(msg) && alEq(alHead(msg), alSym("drain"))) {
			send(nth(2, msg), []any{alSym("reaper-drained"), self()})
		} else {
			send(self(), msg)
		}
		return reaperDrainFinish(alTail(held))
	}
}

// Stop-time drain of a plain or HTTPS reaper (acr-http-stop): until pending distinct acceptors have reported
// 'drained (each after handing over its last accepted fd; acked lists them, so a repeated report never counts
// twice) or deadline-ns passes, every accepted socket still arriving is closed instead of served, and connection
// exits are tracked as usual. Other requests are set aside for reaper-drain-finish.
// Returns the updated active map.
// local
// !caps: (!io !actors)
func reaperDrain[M any, A any, H any](active map[AlPid[M]]int64, pending int64, acked []A, deadlineNs int64, held []H) map[AlPid[M]]int64 {
	remMs := alDiv((deadlineNs - sysTimeNs()), 1000000)
	if ((pending <= 0) || (remMs <= 0)) {
		reaperDrainFinish(reverse(held))
		return active
	} else {
		got := recvTimeout(remMs)
		if (got == nil) {
			reaperDrainFinish(reverse(held))
			return active
		} else {
			msg := alTail(got)
			if (numberp(msg) && (!f64p(msg))) {
				net.acrTcpClose(msg)
				return reaperDrain(active, pending, acked, deadlineNs, held)
			} else if (pairp(msg) && (alEq(alHead(msg), alSym("accept")) || alEq(alHead(msg), alSym("accept-fd")))) {
				net.acrTcpClose(nth(1, msg))
				return reaperDrain(active, pending, acked, deadlineNs, held)
			} else if (pairp(msg) && alEq(alHead(msg), alSym("drained"))) {
				from := nth(1, msg)
				if alTruthy(member(from, acked)) {
					return reaperDrain(active, pending, acked, deadlineNs, held)
				} else {
					return reaperDrain(active, alWrap((pending - 1)), alCons(from, acked), deadlineNs, held)
				}
			} else if (pairp(msg) && alEq(alHead(msg), alSym("closed"))) {
				cpid := nth(1, msg)
				return reaperDrain(
					func() any { if alHas(active, cpid) { return alDel(active, cpid) }; return active }(),
					pending,
					acked,
					deadlineNs,
					held,
				)
			} else if (pairp(msg) && alEq(alHead(msg), alSym("down"))) {
				cpid := nth(1, msg)
				if alHas(active, cpid) {
					cfd := active[cpid]
					if ((!(alEq(nth(2, msg), alSym("normal")))) && (cfd >= 0)) {
						net.acrTcpClose(cfd)
					}
					return reaperDrain(alDel(active, cpid), pending, acked, deadlineNs, held)
				} else {
					return reaperDrain(active, pending, acked, deadlineNs, held)
				}
			} else {
				return reaperDrain(active, pending, acked, deadlineNs, alCons(msg, held))
			}
		}
	}
}

// Connection spawner & crash-cleanup reaper: spawns unlinked connection actors, monitors them,
// and immediately closes any client fd whose connection actor crashed before normal cleanup.
// local
// !caps: (!io !actors !e)
func connReaperLoop[V any, W any](handler func(map[AlSym]V) map[AlSym]W, cfg map[AlSym]int64, reaperSelf AlPid[HttpReaperMsg], active map[AlPid[HttpConnMsg]]int64) AlSym {
	msg := recv()
	if (numberp(msg) && (!f64p(msg))) {
		cfd := msg
		cpid := spawn(
			func() any {
				return connActor(cfd, handler, cfg, reaperSelf)
			},
			nil,
		)
		monitor(cpid)
		return connReaperLoop(handler, cfg, reaperSelf, alPut(active, cpid, cfd))
	} else if (pairp(msg) && alEq(alHead(msg), alSym("accept"))) {
		cfd := nth(1, msg)
		cpid := spawn(
			func() any {
				return connActor(cfd, handler, cfg, reaperSelf)
			},
			nil,
		)
		monitor(cpid)
		return connReaperLoop(handler, cfg, reaperSelf, alPut(active, cpid, cfd))
	} else if (pairp(msg) && alEq(alHead(msg), alSym("closed"))) {
		cpid := nth(1, msg)
		nextActive := func() any { if alHas(active, cpid) { return alDel(active, cpid) }; return active }()
		return connReaperLoop(handler, cfg, reaperSelf, nextActive)
	} else if (pairp(msg) && alEq(alHead(msg), alSym("down"))) {
		cpid := nth(1, msg)
		reason := nth(2, msg)
		if alHas(active, cpid) {
			if (!(alEq(reason, alSym("normal")))) {
				net.acrTcpClose(active[cpid])
			}
			return connReaperLoop(handler, cfg, reaperSelf, alDel(active, cpid))
		} else {
			return connReaperLoop(handler, cfg, reaperSelf, active)
		}
	} else if (pairp(msg) && alEq(alHead(msg), alSym("drain"))) {
		nextActive := reaperDrain(active, nth(1, msg), nil, (sysTimeNs() + 3000000000), nil)
		send(nth(2, msg), []any{alSym("reaper-drained"), reaperSelf})
		return connReaperLoop(handler, cfg, reaperSelf, nextActive)
	} else if (pairp(msg) && alEq(alHead(msg), alSym("stop"))) {
		reaperKillAll(active, mapKeys(active))
		reaperAwaitDowns(active, (sysTimeNs() + 2000000000))
		send(nth(1, msg), []any{alSym("reaper-stopped"), reaperSelf})
		return alSym("stopped")
	} else {
		return connReaperLoop(handler, cfg, reaperSelf, active)
	}
}

// True once listener handle lfd has been closed (acr-http-stop closes every listener before its acceptors drain).
// A zero-byte read only borrows the handle, never touching the socket: "" while it is open, nil once closed.
// local
// !caps: !io
func listenerClosedP(lfd int64) bool {
	return (net.acrTcpReadOpt(lfd, 0, 0) == nil)
}

// A drained acceptor holds no socket and only waits for the supervisor to terminate it.
// local
// !caps: !actors
func acceptorPark() AlSym {
	_m := recv()
	return acceptorPark()
}

// Supervised TCP accept loop forwarding each accepted client fd to the connection reaper. It drains on its own
// once its listener is closed: every fd it accepted has then been handed over, so it reports (drained self) to
// the reaper behind its last fd and parks, and the supervisor's stop never kills it while it holds a socket.
// local
// !caps: (!io !actors)
func acceptLoopActor(lfd int64, reaper AlPid[HttpReaperMsg], pollMs int64) AlSym {
	cfd := net.acrTcpAcceptOpt(lfd, pollMs)
	if (!(cfd == nil)) {
		send(reaper, cfd)
		return acceptLoopActor(lfd, reaper, pollMs)
	} else if alTruthy(listenerClosedP(lfd)) {
		send(reaper, alCons(alSym("drained"), alCons(self(), nil)))
		return acceptorPark()
	} else {
		return acceptLoopActor(lfd, reaper, pollMs)
	}
}

// Closes every listener acquired by this server, including partial groups on bind failure.
// local
// !caps: !io
func closeHttpListeners(listeners []int64) bool {
	if (listeners == nil) {
		return true
	} else {
		net.acrTcpClose(alHead(listeners))
		return closeHttpListeners(alTail(listeners))
	}
}

// Binds the rest of a reuseport group to the first socket's address and actual port.
// local
// !caps: !io
func bindHttpListeners(port int64, remaining int64, listeners []int64) []int64 {
	if (remaining <= 0) {
		return reverse(listeners)
	} else {
		lp := net.acrTcpListenReuseportOpt(port)
		if (lp == nil) {
			closeHttpListeners(listeners)
			return nil
		} else {
			return bindHttpListeners(port, alWrap((remaining - 1)), alCons(alHead(lp), listeners))
		}
	}
}

// Repeats a shared listener for concurrent accept actors without binding the port again.
// local
func httpSharedListeners(fd int64, n int64) []int64 {
	if (n <= 0) {
		return nil
	} else {
		return alCons(fd, httpSharedListeners(fd, alWrap((n - 1))))
	}
}

// Builds supervisor specs for all listeners so shutdown covers the entire group; each listener child gets a
// distinct id (http-listener-<i>) because the supervisor rejects duplicate child ids.
// Each spec carries the listener's accept-actor thunk, so the supervisor starts it statically.
// local
// !caps: (!io !actors !e)
func httpListenerSpecs(listeners []int64, reaper AlPid[HttpReaperMsg], pollMs int64, idx int64) []any {
	result := func() []any {
		if (listeners == nil) {
			return nil
		} else {
			return alCons(sup.acrChildSpec(
				alSym(alCat("http-listener-", alStr(idx))),
				func() any {
					return acceptLoopActor(alHead(listeners), reaper, pollMs)
				},
			), httpListenerSpecs(alTail(listeners), reaper, pollMs, alWrap((idx + 1))))
		}
	}()
	alAssert(alTruthy(sup.childspec(sym, sym, Bange)), "ensures")
	return result
}

// Acquires all listeners before starting actors, returning nil if any bind fails.
// local
// !caps: (!io !actors !e)
func httpStartImpl[U any, V any, W any, X any](port int64, handler func(map[AlSym]V) map[AlSym]W, opts *map[AlSym]U, n int64, reuseport bool) *map[AlSym]X {
	lp := func() any { if alTruthy(reuseport) { return net.acrTcpListenReuseportOpt(port) }; return net.acrTcpListenOpt(port) }()
	if (lp == nil) {
		return nil
	} else {
		lfd := alHead(lp)
		boundPort := alTail(lp)
		listeners := func() any {
			if alTruthy(reuseport) {
				return bindHttpListeners(
					func() any { if (port < 0) { return alWrap((0 - boundPort)) }; return boundPort }(),
					alWrap((n - 1)),
					[]any{lfd},
				)
			} else {
				return []any{lfd}
			}
		}()
		acceptListeners := func() any { if alTruthy(reuseport) { return listeners }; return httpSharedListeners(lfd, n) }()
		if (listeners == nil) {
			return nil
		} else {
			cfg := map[any]any{
				alSym(":read-timeout-ms"): optI64(opts, alSym(":read-timeout-ms"), 15000),
				alSym(":write-timeout-ms"): optI64(opts, alSym(":write-timeout-ms"), 15000),
				alSym(":max-header-bytes"): optI64(opts, alSym(":max-header-bytes"), 65536),
				alSym(":max-body-bytes"): optI64(opts, alSym(":max-body-bytes"), 16777216),
				alSym(":max-keep-alive-requests"): optI64(opts, alSym(":max-keep-alive-requests"), 1000),
			}
			pollMs := optI64(opts, alSym(":accept-poll-ms"), 200)
			reaper := spawn(
				func() any {
					return connReaperLoop(handler, cfg, self(), map[any]any{})
				},
				nil,
			)
			specs := httpListenerSpecs(acceptListeners, reaper, pollMs, 0)
			supPid := sup.startSupervisorTypedOpts(alSym("one-for-one"), specs, 100, 60)
			handle := hrec(
				map[any]any{
					alSym(":lfd"): lfd,
					alSym(":listeners"): listeners,
					alSym(":port"): boundPort,
					alSym(":sup"): supPid,
					alSym(":reaper"): reaper,
					alSym(":acceptors"): alLen(acceptListeners),
				},
			)
			__xar_msg := alRecvTimeout(5000) // recv-match
			if __xar_msg == nil {
				acrHttpStop(handle)
				return nil
			} else {
				__xar_m := alAt(__xar_msg, 1)
				if (alIsPair(__xar_m) &&
					(alHead(__xar_m) == alSym("sup-ready")) &&
					(alIsPair(alTail(__xar_m)) &&
						(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
					p := alHead(alTail(__xar_m))
					_ = p
					if alEqual(p, supPid) {
						return handle
					}
				}
				panic("non-exhaustive")
			}
		}
	}
}

// Starts an exclusive HTTP server with concurrent acceptors sharing one listener by default.
// :reuseport t explicitly permits kernel port sharing; :acceptors sets the count (1..16).
// !caps: (!io !actors !e)
func acrHttpStart[U any, V any, W any, R any](port int64, handler func(map[AlSym]V) map[AlSym]W, opts *map[AlSym]U) R {
	n := optI64(opts, alSym(":acceptors"), func() any { if (port < 0) { return 1 }; return 4 }())
	reuseport := (mapp(opts) && alHas(opts, alSym(":reuseport")) && (!(alGet(opts, alSym(":reuseport")) == nil)))
	srv := func() any {
		if (0 == 1) {
			return alSym("server")
		} else {
			return httpStartImpl(
				port,
				handler,
				opts,
				func() any { if (n < 1) { return 1 }; return func() any { if (n > 16) { return 16 }; return n }() }(),
				reuseport,
			)
		}
	}()
	return srv
}

// Starts a green-actor HTTP/1.1 server on port with default options, returning a server handle map.
// !caps: (!io !actors !e)
func acrHttpListen[V any, W any, R any](port int64, handler func(map[AlSym]V) map[AlSym]W) R {
	return acrHttpStart(port, handler, map[any]any{})
}

// Alias for acr-http-listen starting a green-actor HTTP/1.1 server on port with default options.
// !caps: (!io !actors !e)
func acrHttpServe[V any, W any, R any](port int64, handler func(map[AlSym]V) map[AlSym]W) R {
	return acrHttpStart(port, handler, map[any]any{})
}

// Returns the bound TCP port number of a running HTTP server handle.
func acrHttpPort[V any](handle map[AlSym]V) int64 {
	h := func() any { if (0 == 1) { return alSym("handle") }; return handle }()
	return alNarrow[int64](alGet(h, alSym(":port")))
}

// Drains the acceptors, then requests supervisor/reaper shutdown, returning t after bounded acknowledgement waits.
// Every accepted socket reaches the reaper (which closes the late ones) before any acceptor is killed: the reaper
// learns how many 'drained reports to await before the listeners close, closing them wakes acceptors parked in
// accept and makes each drain (accept-loop-actor), and the supervisor's kill follows the reaper's acknowledgement.
// !caps: (!io !actors)
func acrHttpStop[V any](handle0 map[AlSym]V) bool {
	handle := func() any { if (0 == 1) { return alSym("handle") }; return handle0 }()
	supPid := alGet(handle, alSym(":sup"))
	lfd := alGet(handle, alSym(":lfd"))
	reaper := alGet(handle, alSym(":reaper"))
	me := self()
	send(
		reaper,
		[]any{
			alSym("drain"),
			func() any { if alHas(handle, alSym(":acceptors")) { return alGet(handle, alSym(":acceptors")) }; return 1 }(),
			me,
		},
	)
	if alHas(handle, alSym(":listeners")) {
		closeHttpListeners(alGet(handle, alSym(":listeners")))
	} else {
		net.acrTcpClose(lfd)
	}
	{
		__xar_msg := alRecvTimeout(5000) // recv-match
		if __xar_msg == nil {
			_ = nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if ((alIsPair(__xar_m) &&
					(alHead(__xar_m) == alSym("reaper-drained")) &&
					(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) &&
				func() bool { p := alHead(alTail(__xar_m)); _ = p; return alEqual(p, reaper) }()) {
				p := alHead(alTail(__xar_m))
				_ = p
				_ = true
			}
		}
	}
	send(supPid, []any{alSym("stop"), me})
	acceptorsStopped := func() any {
		__xar_msg := alRecvTimeout(5000) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("sup-stopped")) &&
				(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if alEqual(p, supPid) {
					return true
				}
			}
			return nil
		}
	}()
	send(reaper, []any{alSym("stop"), me})
	reaperStopped := func() any {
		__xar_msg := alRecvTimeout(5000) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("reaper-stopped")) &&
				(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if alEqual(p, reaper) {
					return true
				}
			}
			return nil
		}
	}()
	return true
}

// Serves sequential keep-alive requests over one TLS 1.3 connection, closing each request's epoch at the
// connection's TLS gate (spawned with the first request) before writing: its own state only on 'free, the
// gate's final state on 'done, nothing otherwise. Returns the TLSConnection for close_notify, or nil.
// local
// !caps: (!io !actors !e)
func httpsConnServeLoop[V any, W any](conn tls.Tlsconnection, buf string, handler func(map[AlSym]V) map[AlSym]W, cfg map[AlSym]int64, remReqs int64, gate0 *AlPid[TlsGateCmd], epoch int64) *tls.Tlsconnection {
	if (remReqs <= 0) {
		return conn
	} else {
		rr := tlsReadHttpRequest(conn, buf, cfg)
		req0 := alAt(rr, 2)
		c1 := alAt(rr, 4)
		if ((!(alEq(alAt(rr, 0), alSym("ok")))) || (req0 == nil)) {
			tag := alAt(rr, 0)
			if alEq(tag, alSym("too-large")) {
				return tlsWriteHttpResponse(c1, acrHttpText(431, "Request Header Fields Too Large"), nil, nil)
			} else if alEq(tag, alSym("body-too-large")) {
				return tlsWriteHttpResponse(c1, acrHttpText(413, "Content Too Large"), nil, nil)
			} else if alEq(tag, alSym("bad-request")) {
				return tlsWriteHttpResponse(c1, acrHttpText(400, "Bad Request"), nil, nil)
			} else {
				return c1
			}
		} else {
			var me AlPid[TlsGateAns] = self()
			gate := func() any { if (gate0 == nil) { return tlsGateSpawn(me) }; return gate0 }()
			req1 := func() any { if (0 == 1) { return alSym("req") }; return req0 }()
			nextBuf := alAt(rr, 3)
			ka := alAnd(alGet(req1, alSym(":keep-alive")), func() any { return (remReqs > 1) })
			req2 := func() any { if alEq(alGet(req1, alSym(":keep-alive")), ka) { return req1 }; return alPut(req1, alSym(":keep-alive"), ka) }()
			req := alPut(alPut(alPut(req2, alSym(":tls-owner"), me), alSym(":tls-gate"), gate), alSym(":tls-epoch"), epoch)
			headP := alEqual(alGet(req, alSym(":method")), "HEAD")
			resp := func() any { if (0 == 1) { return alSym("resp") }; return handler(req) }()
			tmo := cfg[alSym(":write-timeout-ms")]
			nonce := sysTimeNs()
			closed := tlsGateRequest(
				gate,
				TlsGateClose{ReplyTo: me, Epoch: epoch, Nonce: nonce},
				epoch,
				nonce,
				func() any { if (tmo > 0) { return tmo }; return 15000 }(),
				tlsConnFd(c1),
			)
			outcome := alAt(closed, 0)
			if alEq(outcome, alSym("done")) {
				cf := alAt(closed, 1)
				if (cf == nil) {
					return nil
				} else if (alTruthy(ka) &&
					alTruthy(alAt(closed, 2)) &&
					mapp(resp) &&
					alTruthy(alGet(resp, alSym(":streamed"))) &&
					alTruthy(alGet(resp, alSym(":keep-alive")))) {
					return httpsConnServeLoop(cf, nextBuf, handler, cfg, alWrap((remReqs - 1)), gate, alWrap((epoch + 1)))
				} else {
					return cf
				}
			} else if (!(alEq(outcome, alSym("free")))) {
				return nil
			} else if (mapp(resp) && alTruthy(alGet(resp, alSym(":streamed")))) {
				return nil
			} else if mapp(resp) {
				ka2 := alAnd(
					ka,
					func() any {
						return ((!(alTruthy(statusInterimP(alGet(resp, alSym(":status")))))) &&
							(!alTruthy(respClosesConnP(resp))))
					},
				)
				c2 := tlsWriteHttpResponse(c1, resp, ka2, headP)
				if (c2 == nil) {
					return nil
				} else if alTruthy(ka2) {
					return httpsConnServeLoop(c2, nextBuf, handler, cfg, alWrap((remReqs - 1)), gate, alWrap((epoch + 1)))
				} else {
					return c2
				}
			} else {
				return tlsWriteHttpResponse(c1, acrHttpText(500, "Invalid Handler Response"), nil, nil)
			}
		}
	}
}

// Per-connection green actor for HTTPS: runs the TLS 1.3 handshake on the raw socket the reaper
// already tracks (so one slow or idle client blocks only itself, never the accept loop), then serves
// keep-alive requests, sends close_notify, lingers over unanswered input, closes, and notifies the reaper.
// local
// !caps: (!io !fs-ro !actors !e)
func httpsConnActor[V any, W any](cfd int64, tcfg *tls.Tlsservercfg, handler func(map[AlSym]V) map[AlSym]W, cfg map[AlSym]int64, reaper AlPid[HttpsReaperMsg]) AlSym {
	conn := func() any { if (tcfg == nil) { return nil }; return tls.acrTlsAcceptFdOpts(cfd, tcfg, cfg[alSym(":handshake-timeout-ms")]) }()
	if (conn == nil) {
		net.acrTcpClose(cfd)
		send(reaper, alCons(alSym("closed"), alCons(self(), nil)))
		return alSym("bad-handshake")
	} else {
		finalConn := httpsConnServeLoop(conn, "", handler, cfg, cfg[alSym(":max-keep-alive-requests")], nil, 1)
		if (!(finalConn == nil)) {
			tls.acrTlsCloseNotify(finalConn)
			lingerDrain(cfd, 20)
		}
		net.acrTcpClose(cfd)
		send(reaper, alCons(alSym("closed"), alCons(self(), nil)))
		return alSym("ok")
	}
}

// Wait for 'down from every killed HTTPS connection actor (or deadline), closing any late accepted sockets.
// local
// !caps: (!io !actors)
func httpsReaperAwaitDowns(active map[AlPid[HttpConnMsg]]int64, deadlineNs int64) bool {
	if (alLen(active) == 0) {
		return true
	} else {
		remMs := alDiv((deadlineNs - sysTimeNs()), 1000000)
		if (remMs <= 0) {
			return nil
		} else {
			got := recvTimeout(remMs)
			if (got == nil) {
				return nil
			} else {
				msg := alTail(got)
				if (pairp(msg) && alEq(alHead(msg), alSym("down"))) {
					cpid := nth(1, msg)
					return httpsReaperAwaitDowns(
						func() any { if (alTruthy(pidp(cpid)) && alHas(active, cpid)) { return alDel(active, cpid) }; return active }(),
						deadlineNs,
					)
				} else if (pairp(msg) && alEq(alHead(msg), alSym("accept-fd"))) {
					net.acrTcpClose(nth(1, msg))
					return httpsReaperAwaitDowns(active, deadlineNs)
				} else {
					return httpsReaperAwaitDowns(active, deadlineNs)
				}
			}
		}
	}
}

// Connection spawner & crash-cleanup reaper for HTTPS connections. Tracks only raw TCP fds (never TLS seq state),
// so cleanup cannot reuse an AEAD nonce; each TLS gate monitors its connection actor and ends with it.
// local
// !caps: (!io !fs-ro !actors !e)
func httpsReaperLoop[V any, W any](tcfg *tls.Tlsservercfg, handler func(map[AlSym]V) map[AlSym]W, cfg map[AlSym]int64, reaperSelf AlPid[HttpsReaperMsg], active map[AlPid[HttpConnMsg]]int64) AlSym {
	msg := recv()
	if (pairp(msg) && alEq(alHead(msg), alSym("accept-fd"))) {
		cfd := nth(1, msg)
		cpid := spawn(
			func() any {
				return httpsConnActor(cfd, tcfg, handler, cfg, reaperSelf)
			},
			nil,
		)
		monitor(cpid)
		return httpsReaperLoop(tcfg, handler, cfg, reaperSelf, alPut(active, cpid, cfd))
	} else if (pairp(msg) && alEq(alHead(msg), alSym("closed"))) {
		cpid := nth(1, msg)
		nextActive := func() any { if alHas(active, cpid) { return alDel(active, cpid) }; return active }()
		return httpsReaperLoop(tcfg, handler, cfg, reaperSelf, nextActive)
	} else if (pairp(msg) && alEq(alHead(msg), alSym("down"))) {
		cpid := nth(1, msg)
		reason := nth(2, msg)
		if alHas(active, cpid) {
			if (!(alEq(reason, alSym("normal")))) {
				net.acrTcpClose(active[cpid])
			}
			return httpsReaperLoop(tcfg, handler, cfg, reaperSelf, alDel(active, cpid))
		} else {
			return httpsReaperLoop(tcfg, handler, cfg, reaperSelf, active)
		}
	} else if (pairp(msg) && alEq(alHead(msg), alSym("drain"))) {
		nextActive := reaperDrain(active, nth(1, msg), nil, (sysTimeNs() + 3000000000), nil)
		send(nth(2, msg), []any{alSym("reaper-drained"), reaperSelf})
		return httpsReaperLoop(tcfg, handler, cfg, reaperSelf, nextActive)
	} else if (pairp(msg) && alEq(alHead(msg), alSym("stop"))) {
		reaperKillAll(active, mapKeys(active))
		httpsReaperAwaitDowns(active, (sysTimeNs() + 2000000000))
		send(nth(1, msg), []any{alSym("reaper-stopped"), reaperSelf})
		return alSym("stopped")
	} else {
		return httpsReaperLoop(tcfg, handler, cfg, reaperSelf, active)
	}
}

// Supervised TCP accept loop handing each accepted socket to the HTTPS reaper. Only the raw accept
// happens here: the TLS handshake runs in the per-connection actor, so an idle or stalled client
// cannot hold up every other connection for the handshake timeout. Drains like accept-loop-actor.
// local
// !caps: (!io !actors)
func httpsAcceptLoopActor(lfd int64, reaper AlPid[HttpsReaperMsg], pollMs int64) AlSym {
	cfd := net.acrTcpAcceptOpt(lfd, pollMs)
	if (!(cfd == nil)) {
		send(reaper, alCons(alSym("accept-fd"), alCons(cfd, nil)))
		return httpsAcceptLoopActor(lfd, reaper, pollMs)
	} else if alTruthy(listenerClosedP(lfd)) {
		send(reaper, alCons(alSym("drained"), alCons(self(), nil)))
		return acceptorPark()
	} else {
		return httpsAcceptLoopActor(lfd, reaper, pollMs)
	}
}

// Binds, supervises and wires the server actors for acr-https-serve-opts, returning handle map or nil.
// local
// !caps: (!io !fs-ro !actors !e)
func httpsStartImpl[U any, V any, W any, X any](port int64, handler func(map[AlSym]V) map[AlSym]W, certDer string, privSeed string, opts *map[AlSym]U) *map[AlSym]X {
	lp := net.acrTcpListenOpt(port)
	if (lp == nil) {
		return nil
	} else {
		lfd := alHead(lp)
		boundPort := alTail(lp)
		rdTmo := optI64(opts, alSym(":read-timeout-ms"), 15000)
		cfg := map[any]any{
			alSym(":read-timeout-ms"): rdTmo,
			alSym(":write-timeout-ms"): optI64(opts, alSym(":write-timeout-ms"), 15000),
			alSym(":max-header-bytes"): optI64(opts, alSym(":max-header-bytes"), 65536),
			alSym(":max-body-bytes"): optI64(opts, alSym(":max-body-bytes"), 16777216),
			alSym(":max-keep-alive-requests"): optI64(opts, alSym(":max-keep-alive-requests"), 1000),
			alSym(":handshake-timeout-ms"): optI64(opts, alSym(":handshake-timeout-ms"), rdTmo),
		}
		pollMs := optI64(opts, alSym(":accept-poll-ms"), 200)
		tcfg := tls.acrTlsServerCfgOpts(certDer, privSeed, map[any]any{})
		reaper := spawn(
			func() any {
				return httpsReaperLoop(tcfg, handler, cfg, self(), map[any]any{})
			},
			nil,
		)
		specs := []any{
			sup.acrChildSpec(
				alSym("https-listener"),
				func() any {
					return httpsAcceptLoopActor(lfd, reaper, pollMs)
				},
			),
		}
		supPid := sup.startSupervisorTypedOpts(alSym("one-for-one"), specs, 100, 60)
		_ready := func() any {
			__xar_msg := alRecvTimeout(5000) // recv-match
			if __xar_msg == nil {
				return alSym("timeout")
			} else {
				__xar_m := alAt(__xar_msg, 1)
				if (alIsPair(__xar_m) &&
					(alHead(__xar_m) == alSym("sup-ready")) &&
					(alIsPair(alTail(__xar_m)) &&
						(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
					p := alHead(alTail(__xar_m))
					_ = p
					if alEqual(p, supPid) {
						return alSym("ok")
					}
				}
				return nil
			}
		}()
		return hrec(
			map[any]any{
				alSym(":lfd"): lfd,
				alSym(":port"): boundPort,
				alSym(":sup"): supPid,
				alSym(":reaper"): reaper,
				alSym(":acceptors"): 1,
			},
		)
	}
}

// Starts a supervised green-actor HTTPS (TLS 1.3) server on port with handler, Ed25519 cert/seed, and opts.
// Returned server handle works with acr-http-port and acr-http-stop.
// !caps: (!io !fs-ro !actors !e)
func acrHttpsServeOpts[U any, V any, W any, R any](port int64, handler func(map[AlSym]V) map[AlSym]W, certDer string, privSeed string, opts *map[AlSym]U) R {
	srv := func() any { if (0 == 1) { return alSym("server") }; return httpsStartImpl(port, handler, certDer, privSeed, opts) }()
	return srv
}

// Starts a supervised green-actor HTTPS (TLS 1.3) server on port with default options.
// !caps: (!io !fs-ro !actors !e)
func acrHttpsServe[V any, W any, R any](port int64, handler func(map[AlSym]V) map[AlSym]W, certDer string, privSeed string) R {
	return acrHttpsServeOpts(port, handler, certDer, privSeed, map[any]any{})
}

// Starts a supervised HTTPS server dispatching routes via acr-http-router with custom options.
// !caps: (!io !fs-ro !actors !dyn)
func acrHttpsServeRoutesOpts[E any, U any, R any](port int64, routes []E, certDer string, privSeed string, opts *map[AlSym]U) R {
	return acrHttpsServeOpts(port, acrHttpRouter(routes), certDer, privSeed, opts)
}

// Starts a supervised HTTPS server dispatching routes via acr-http-router with default options.
// !caps: (!io !fs-ro !actors !dyn)
func acrHttpsServeRoutes[E any, R any](port int64, routes []E, certDer string, privSeed string) R {
	return acrHttpsServeOpts(port, acrHttpRouter(routes), certDer, privSeed, map[any]any{})
}

// Performs an HTTP/1.1 request to host:port with method, path, headers map, body, and timeout-ms.
// Supports Content-Length and Transfer-Encoding: chunked responses; returns response map or nil
// (a gradual result, like acr_net's compat API, so callers keep using it without a nil check).
// Returns nil without connecting when method is not a token or path/host hold SP, CTL, or DEL bytes,
// so caller-supplied strings can never inject extra header lines or a second pipelined request.
// !caps: !io
func acrHttpRequest[K any, U any, R any](host string, port int64, method string, path string, headers *map[K]U, body string, timeoutMs int64) R {
	resp := func() any { if (0 == 1) { return alSym("resp") }; return httpRequestImpl(host, port, method, path, headers, body, timeoutMs) }()
	return resp
}

// Convenience HTTP/1.1 GET client returning response map or nil on error.
// !caps: !io
func acrHttpGet[R any](host string, port int64, path string) R {
	return acrHttpRequest(host, port, "GET", path, map[any]any{}, "", 10000)
}

// Convenience HTTP/1.1 POST client returning response map or nil on error.
// !caps: !io
func acrHttpPost[K any, U any, R any](host string, port int64, path string, headers *map[K]U, body string) R {
	return acrHttpRequest(host, port, "POST", path, headers, body, 10000)
}

// Performs a one-shot pinned HTTPS/1.1 request returning the full HTTP response map or nil.
// Pins server identity to the 32-byte Ed25519 public key expected-pub and validates request inputs.
// !caps: (!io !fs-ro)
func acrHttpsFetchPinned[K any, U any, R any](host string, port int64, method string, path string, headers *map[K]U, body string, expectedPub string, timeoutMs int64) R {
	resp := func() any { if (0 == 1) { return alSym("resp") }; return httpsFetchPinnedImpl(host, port, method, path, headers, body, expectedPub, timeoutMs) }()
	return resp
}

// Opens a persistent pinned TLS 1.3 HTTPS keep-alive session to host:port.
// !caps: (!io !fs-ro)
func acrHttpsConnectPinned(host string, port int64, expectedPub string, timeoutMs int64) *HttpsSession {
	if (!(alTruthy(wireAtomP(host)) && (alLen(expectedPub) == 32))) {
		return nil
	} else {
		conn := tls.acrTlsConnectPinned(host, port, expectedPub, timeoutMs)
		if (conn == nil) {
			return nil
		} else {
			return makeHttpssession(conn, host, port, "")
		}
	}
}

// Internal implementation of acr-https-session-request returning (? (pair HttpsSession (map sym v))).
// Always closes the session TLS connection on invalid inputs or framing/read error before returning nil.
// local
// !caps: !io
func httpsSessionRequestImpl[K any, U any, V any](sess HttpsSession, method string, path string, headers *map[K]U, body string, timeoutMs int64) *struct{ Head HttpsSession; Tail map[AlSym]V } {
	reqPath := func() any { if (stringp(path) && (alLen(path) > 0)) { return path }; return "/" }()
	if (!(stringp(method) &&
		alTruthy(httpTokenRangeP(method, 0, alLen(method))) &&
		alTruthy(wireAtomP(reqPath)))) {
		tls.acrTlsClose(httpssessionConn(sess))
		return nil
	} else {
		conn := httpssessionConn(sess)
		host := httpssessionHost(sess)
		port := httpssessionPort(sess)
		buf := httpssessionBuf(sess)
		wire := formatHttpRequestWire(host, port, method, reqPath, headers, body, true)
		c2 := tls.acrTlsWrite(conn, wire)
		if (c2 == nil) {
			return nil
		} else {
			rr := tlsReadHttpResponseLoop(c2, buf, method, timeoutMs, 16)
			resp := alAt(rr, 1)
			if (alEq(alAt(rr, 0), alSym("ok")) && (!(resp == nil))) {
				return alCons(makeHttpssession(alAt(rr, 3), host, port, alAt(rr, 2)), resp)
			} else {
				tls.acrTlsClose(alAt(rr, 3))
				return nil
			}
		}
	}
}

// Sends one HTTP/1.1 keep-alive request on an open pinned HttpsSession.
// Returns (cons updated-session response-map) on success, or nil on error (closing the session socket).
// !caps: !io
func acrHttpsSessionRequest[K any, U any, R any](sess HttpsSession, method string, path string, headers *map[K]U, body string, timeoutMs int64) R {
	res := func() any { if (0 == 1) { return alSym("res") }; return httpsSessionRequestImpl(sess, method, path, headers, body, timeoutMs) }()
	return res
}

// Cleanly closes a persistent pinned HttpsSession with authenticated TLS 1.3 close_notify.
// !caps: !io
func acrHttpsSessionClose(sess HttpsSession) bool {
	return tls.acrTlsClose(httpssessionConn(sess))
}

// Starts a supervised HTTP/1.1 server with 1..16 listeners on the same bind address.
// !caps: (!io !actors !e)
func acrHttpServeMulti[U any, V any, W any, R any](port int64, handler func(map[AlSym]V) map[AlSym]W, nAcceptors int64, opts *map[AlSym]U) R {
	srv := func() any {
		if (0 == 1) {
			return alSym("server")
		} else {
			return httpStartImpl(
				port,
				handler,
				opts,
				func() any { if (nAcceptors < 1) { return 1 }; return func() any { if (nAcceptors > 16) { return 16 }; return nAcceptors }() }(),
				true,
			)
		}
	}()
	return srv
}

// Each origin has a bounded list of truly idle sockets with monotonic expiries.
type HttpPoolIdle = map[string][]struct{ Head int64; Tail int64 }

// Closes expired entries without probing TCP or waiting for network activity.
// local
// !caps: !io
func poolExpireEntries(entries []struct{ Head int64; Tail int64 }, now int64, stop bool) []struct{ Head int64; Tail int64 } {
	if (entries == nil) {
		return nil
	} else if (alTruthy(stop) || (alTail(alHead(entries)) <= now)) {
		net.acrTcpClose(alHead(alHead(entries)))
		return poolExpireEntries(alTail(entries), now, stop)
	} else {
		return alCons(alHead(entries), poolExpireEntries(alTail(entries), now, stop))
	}
}

// Unclaimed checkouts are retained until reconciliation, release, or sweep expiry.
// Each pending entry stores #(fd deadline claim-nonce) keyed by caller PID.
type HttpPoolPending = map[AlPid[HttpPoolReply]][]any

// Sweeps unclaimed checkouts 30 s after their deadline so queued claims have time to land.
// Checkout reconciliation, explicit release and graceful stop still close immediately.
// local
// !caps: !io
func poolExpirePending(pending HttpPoolPending, keys []AlPid[HttpPoolReply], now int64, stop bool) HttpPoolPending {
	if (keys == nil) {
		return pending
	} else {
		entry := alGet(pending, alHead(keys))
		if (alTruthy(stop) || (alWrap((alAt(entry, 1) + 30000000000)) <= now)) {
			net.acrTcpClose(alAt(entry, 0))
			return poolExpirePending(alDel(pending, alHead(keys)), alTail(keys), now, stop)
		} else {
			return poolExpirePending(pending, alTail(keys), now, stop)
		}
	}
}

// Counts sockets rather than origins for the public idle statistic.
// local
func poolIdleCount(idle HttpPoolIdle, keys []string) int64 {
	if (keys == nil) {
		return 0
	} else {
		return alWrap((alLen(alGet(idle, alHead(keys))) + poolIdleCount(idle, alTail(keys))))
	}
}

// Releases expired sockets during a sweep, or all sockets on graceful stop.
// local
// !caps: !io
func poolExpireIdle(idle HttpPoolIdle, keys []string, nowNs int64, stop bool) HttpPoolIdle {
	if (keys == nil) {
		return idle
	} else {
		key := alHead(keys)
		entries := poolExpireEntries(alGet(idle, key), nowNs, stop)
		return poolExpireIdle(
			func() any { if (entries == nil) { return alDel(idle, key) }; return alPut(idle, key, entries) }(),
			alTail(keys),
			nowNs,
			stop,
		)
	}
}

// Reports write completion separately so stale-cache failures are not counted as hits.
// local
// !caps: !io
func poolExchange(fd int64, wire string, method string, timeoutMs int64) []any {
	nw := net.acrTcpWriteOpt(fd, wire, timeoutMs)
	if ((!(nw == nil)) && (nw == alLen(wire))) {
		result := func() any { if (0 == 1) { return alSym("response") }; return readHttpResponseLoop(fd, "", method, timeoutMs, 16) }()
		return []any{alHead(result), alTail(result), true}
	} else {
		return []any{nil, nil, nil}
	}
}

// Pops the first non-expired idle socket for an origin, closing any expired entries found.
// local
// !caps: !io
func poolPopLive(entries []struct{ Head int64; Tail int64 }, now int64) struct{ Head *int64; Tail []struct{ Head int64; Tail int64 } } {
	if (entries == nil) {
		return struct{ Head *int64; Tail []struct{ Head int64; Tail int64 } }{Head: nil, Tail: nil}
	} else if (alTail(alHead(entries)) <= now) {
		net.acrTcpClose(alHead(alHead(entries)))
		return poolPopLive(alTail(entries), now)
	} else {
		return struct{ Head *int64; Tail []struct{ Head int64; Tail int64 } }{Head: alHead(alHead(entries)), Tail: alTail(entries)}
	}
}

// Only manages idle ownership and statistics; no connect/read/write can stall other callers.
// Full map sweeps run on idle timeout, every 64 messages, or on stats/stop; checkout and
// full-origin checkin still enforce exact per-entry expiry and pending reconciliation immediately.
// local
// !caps: (!io !actors)
func poolActorLoop(limit int64, idleNs int64, oldIdle HttpPoolIdle, oldPending HttpPoolPending, hits int64, misses int64, sweepCnt int64, seq int64) AlSym {
	got := recvTimeout(1000)
	now := net.acrMonotonicNs()
	sweepDue := ((got == nil) || (sweepCnt >= 63))
	nextSweep := func() any { if alTruthy(sweepDue) { return 0 }; return alWrap((sweepCnt + 1)) }()
	idle := func() any { if (alTruthy(sweepDue) && (alLen(oldIdle) > 0)) { return poolExpireIdle(oldIdle, mapKeys(oldIdle), now, nil) }; return oldIdle }()
	pending := func() any { if (alTruthy(sweepDue) && (alLen(oldPending) > 0)) { return poolExpirePending(oldPending, mapKeys(oldPending), now, nil) }; return oldPending }()
	__xar_m := func() any { if (got == nil) { return nil }; return alTail(got) }()
	if __xar_v, ok := __xar_m.(HttpPoolCheckout); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		nonce := __xar_v.Nonce
		_ = nonce
		key := __xar_v.Key
		_ = key
		deadline := __xar_v.Deadline
		_ = deadline
		entries := alMapGetOr(idle, key, nil)
		popped := func() any { if ((entries == nil) || (now >= deadline)) { return alCons(nil, entries) }; return poolPopLive(entries, now) }()
		cached := alHead(popped)
		remEntries := alTail(popped)
		rest := func() any {
			if (entries == nil) {
				return idle
			} else if (remEntries == nil) {
				return alDel(idle, key)
			} else if ((cached == nil) && (now >= deadline)) {
				return idle
			} else {
				return alPut(idle, key, remEntries)
			}
		}()
		prevPend := alMapGetOr(pending, replyTo, nil)
		pending1 := func() any {
			if (prevPend == nil) {
				return pending
			} else {
				net.acrTcpClose(alAt(prevPend, 0))
				return alDel(pending, replyTo)
			}
		}()
		nextSeq := func() any { if (cached == nil) { return seq }; return alWrap((seq + 1)) }()
		nextPending := func() any { if (cached == nil) { return pending1 }; return alPut(pending1, replyTo, []any{cached, deadline, nextSeq}) }()
		send(
			replyTo,
			HttpPoolSocket{From: self(), Nonce: nonce, ClaimNonce: func() any { if (cached == nil) { return 0 }; return nextSeq }(), Fd: cached},
		)
		return poolActorLoop(limit, idleNs, rest, nextPending, hits, misses, nextSweep, nextSeq)
	}
	if __xar_v, ok := __xar_m.(HttpPoolClaim); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		claimNonce := __xar_v.ClaimNonce
		_ = claimNonce
		cur := alMapGetOr(pending, replyTo, nil)
		return poolActorLoop(
			limit,
			idleNs,
			idle,
			func() any { if ((!(cur == nil)) && (alAt(cur, 2) == claimNonce)) { return alDel(pending, replyTo) }; return pending }(),
			hits,
			misses,
			nextSweep,
			seq,
		)
	}
	if __xar_v, ok := __xar_m.(HttpPoolRelease); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		claimNonce := __xar_v.ClaimNonce
		_ = claimNonce
		cur := alMapGetOr(pending, replyTo, nil)
		if ((!(cur == nil)) && (alAt(cur, 2) == claimNonce)) {
			net.acrTcpClose(alAt(cur, 0))
			return poolActorLoop(limit, idleNs, idle, alDel(pending, replyTo), hits, misses, nextSweep, seq)
		} else {
			return poolActorLoop(limit, idleNs, idle, pending, hits, misses, nextSweep, seq)
		}
	}
	if __xar_v, ok := __xar_m.(HttpPoolCheckin); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		nonce := __xar_v.Nonce
		_ = nonce
		key := __xar_v.Key
		_ = key
		fd := __xar_v.Fd
		_ = fd
		hit := __xar_v.Hit
		_ = hit
		miss := __xar_v.Miss
		_ = miss
		entries := alMapGetOr(idle, key, nil)
		live := func() any { if ((!(fd == nil)) && (idleNs > 0) && (alLen(entries) >= limit)) { return poolExpireEntries(entries, now, nil) }; return entries }()
		retain := ((!(fd == nil)) && (idleNs > 0) && (alLen(live) < limit))
		nextIdle := func() any {
			if alTruthy(retain) {
				if (fd == nil) {
					return idle
				} else {
					return alPut(idle, key, alCons(alCons(fd, alWrap((now + idleNs))), live))
				}
			} else if ((!(entries == nil)) && (live == nil)) {
				return alDel(idle, key)
			} else if ((!(entries == nil)) && (alLen(live) < alLen(entries))) {
				return alPut(idle, key, live)
			} else {
				return idle
			}
		}()
		if ((!(fd == nil)) && (!alTruthy(retain))) {
			net.acrTcpClose(fd)
		}
		send(replyTo, HttpPoolReturned{From: self(), Nonce: nonce})
		return poolActorLoop(
			limit,
			idleNs,
			nextIdle,
			pending,
			func() any { if alTruthy(hit) { return alWrap((hits + 1)) }; return hits }(),
			func() any { if alTruthy(miss) { return alWrap((misses + 1)) }; return misses }(),
			nextSweep,
			seq,
		)
	}
	if __xar_v, ok := __xar_m.(HttpPoolStats); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		nonce := __xar_v.Nonce
		_ = nonce
		sIdle := func() any { if ((!alTruthy(sweepDue)) && (alLen(idle) > 0)) { return poolExpireIdle(idle, mapKeys(idle), now, nil) }; return idle }()
		sPending := func() any { if ((!alTruthy(sweepDue)) && (alLen(pending) > 0)) { return poolExpirePending(pending, mapKeys(pending), now, nil) }; return pending }()
		send(
			replyTo,
			HttpPoolCounts{From: self(), Nonce: nonce, Counts: map[any]any{
				alSym("hits"): hits,
				alSym("misses"): misses,
				alSym("idle"): poolIdleCount(sIdle, mapKeys(sIdle)),
			}},
		)
		return poolActorLoop(limit, idleNs, sIdle, sPending, hits, misses, 0, seq)
	}
	if __xar_v, ok := __xar_m.(HttpPoolStop); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		nonce := __xar_v.Nonce
		_ = nonce
		poolExpireIdle(idle, mapKeys(idle), now, true)
		poolExpirePending(pending, mapKeys(pending), now, true)
		send(replyTo, HttpPoolStopped{From: self(), Nonce: nonce})
		return alSym("stopped")
	}
	return poolActorLoop(limit, idleNs, idle, pending, hits, misses, nextSweep, seq)
}

// Rejects caller-controlled framing and connection headers, including case aliases and lists.
// local
func poolHeadersSafeP[K any, U any](headers map[K]U, keys []K) bool {
	if (keys == nil) {
		return true
	} else {
		name := httpAsciiLower(httpTrimOws(alStr(alHead(keys))))
		return ((!(alEqual(name, "transfer-encoding") ||
				alEqual(name, "content-length") ||
				alEqual(name, "connection"))) &&
			alTruthy(poolHeadersSafeP(headers, alTail(keys))))
	}
}

// Runs caller-owned I/O and retries a failed cached exchange once, only for GET/HEAD/OPTIONS.
// local
// !caps: (!io !actors)
func poolCallerExchange(pool AlPid[HttpPoolCmd], key string, cached *int64, host string, port int64, method string, wire string, timeoutMs int64) *map[AlSym]HttpResponseValue {
	clean := ((!(cached == nil)) && (net.acrTcpReadOpt(cached, 1, 0) == nil))
	fd := func() any {
		if alTruthy(clean) {
			return cached
		} else {
			if (!(cached == nil)) {
				net.acrTcpClose(cached)
			}
			return net.acrTcpConnectOpt(host, port, timeoutMs)
		}
	}()
	first := func() any { if (fd == nil) { return []any{nil, nil, nil} }; return poolExchange(fd, wire, method, timeoutMs) }()
	retry := alAnd(
		clean,
		func() any {
			return (((!(alTruthy(alAt(first, 2)))) || (alAt(first, 0) == nil)) &&
				(alEqual(method, "GET") || alEqual(method, "HEAD") || alEqual(method, "OPTIONS")))
		},
	)
	fresh := func() any {
		if alTruthy(retry) {
			if (!(fd == nil)) {
				net.acrTcpClose(fd)
			}
			return net.acrTcpConnectOpt(host, port, timeoutMs)
		} else {
			return fd
		}
	}()
	result := func() any { if alTruthy(retry) { return func() any { if (fresh == nil) { return []any{nil, nil, nil} }; return poolExchange(fresh, wire, method, timeoutMs) }() }; return first }()
	retain := alAnd((!(fresh == nil)), func() any { return alAt(result, 1) })
	hit := alAnd(
		clean,
		func() any {
			return alAnd(alAt(first, 2), func() any { return (!(alAt(first, 0) == nil)) })
		},
	)
	if ((!(fresh == nil)) && (!alTruthy(retain))) {
		net.acrTcpClose(fresh)
	}
	{
		nonce := net.acrMonotonicNs()
		send(
			pool,
			HttpPoolCheckin{ReplyTo: self(), Nonce: nonce, Key: key, Fd: func() any { if alTruthy(retain) { return fresh }; return nil }(), Hit: hit, Miss: alOr((!alTruthy(clean)), func() any { return retry })},
		)
		__xar_msg := alRecvTimeout(2000) // recv-match
		if __xar_msg == nil {
			if (alTruthy(retain) && (!(fresh == nil))) {
				net.acrTcpClose(fresh)
			}
			_ = nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (func() bool { _, ok := __xar_m.(HttpPoolReturned); return ok }() &&
				func() bool { from := __xar_m.(HttpPoolReturned).From; _ = from; tag := __xar_m.(HttpPoolReturned).Nonce; _ = tag; return (alEqual(from, pool) && (tag == nonce)) }()) {
				from := __xar_m.(HttpPoolReturned).From
				_ = from
				tag := __xar_m.(HttpPoolReturned).Nonce
				_ = tag
				_ = true
			}
		}
	}
	return alNarrow[*map[AlSym]HttpResponseValue](alAt(result, 0))
}

// Starts a bounded per-origin idle pool; caller actors perform exchanges concurrently.
// !caps: (!io !actors)
func acrHttpPoolStart(maxIdlePerHost int64, idleTimeoutMs int64) AlPid[HttpPoolCmd] {
	idleMs := func() any {
		if ((maxIdlePerHost <= 0) || (idleTimeoutMs < 0)) {
			return 0
		} else if (idleTimeoutMs > 86400000) {
			return 86400000
		} else {
			return idleTimeoutMs
		}
	}()
	return spawn(
		func() any {
			return poolActorLoop(
				maxIdlePerHost,
				alWrap((idleMs * 1000000)),
				map[any]any{},
				map[any]any{},
				0,
				0,
				0,
				0,
			)
		},
		nil,
	)
}

// Validates framing, checks out an idle socket, then performs TCP I/O in the caller.
// local
// !caps: (!io !actors)
func poolRequestImpl[K any, U any](pool AlPid[HttpPoolCmd], host string, port int64, method string, path string, headers *map[K]U, body string, timeoutMs int64) *map[AlSym]HttpResponseValue {
	reqPath := func() any { if (alLen(path) > 0) { return path }; return "/" }()
	if (!(alTruthy(httpTokenRangeP(method, 0, alLen(method))) &&
		alTruthy(wireAtomP(reqPath)) &&
		alTruthy(wireAtomP(host)) &&
		((headers == nil) || alTruthy(poolHeadersSafeP(headers, mapKeys(headers)))))) {
		return nil
	} else {
		wire := formatHttpRequestWire(host, port, method, reqPath, headers, body, true)
		nonce := net.acrMonotonicNs()
		key := alCat(host, ":", alStr(port))
		ioMs := func() any {
			if (timeoutMs < 0) {
				return 15000
			} else if (timeoutMs > 86400000) {
				return 86400000
			} else {
				return timeoutMs
			}
		}()
		deadline := alWrap((nonce + 2000000000))
		send(pool, HttpPoolCheckout{ReplyTo: self(), Nonce: nonce, Key: key, Deadline: deadline})
		__xar_msg := alRecvTimeout(2000) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(HttpPoolSocket); ok {
				from := __xar_v.From
				_ = from
				tag := __xar_v.Nonce
				_ = tag
				claimNonce := __xar_v.ClaimNonce
				_ = claimNonce
				fd := __xar_v.Fd
				_ = fd
				if (alEqual(from, pool) && (tag == nonce)) {
					if (net.acrMonotonicNs() >= alWrap((deadline - 50000000))) {
						if (!(fd == nil)) {
							send(pool, HttpPoolRelease{ReplyTo: self(), ClaimNonce: claimNonce})
						}
						return nil
					} else {
						if (!(fd == nil)) {
							send(pool, HttpPoolClaim{ReplyTo: self(), ClaimNonce: claimNonce})
						}
						return poolCallerExchange(pool, key, fd, host, port, method, wire, ioMs)
					}
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Returns the response or nil; rejects caller Transfer-Encoding, Content-Length and Connection headers.
// !caps: (!io !actors)
func acrHttpPoolRequest[K any, U any, R any](pool AlPid[HttpPoolCmd], host string, port int64, method string, path string, headers *map[K]U, body string, timeoutMs int64) R {
	response := func() any { if (0 == 1) { return alSym("response") }; return poolRequestImpl(pool, host, port, method, path, headers, body, timeoutMs) }()
	return response
}

// Returns counts of reused, newly opened, and currently cached sockets.
// !caps: (!io !actors)
func acrHttpPoolStats(pool AlPid[HttpPoolCmd]) map[AlSym]int64 {
	nonce := sysTimeNs()
	send(pool, HttpPoolStats{ReplyTo: self(), Nonce: nonce})
	__xar_msg := alRecvTimeout(2000) // recv-match
	if __xar_msg == nil {
		return map[AlSym]int64{alSym("hits"): 0, alSym("misses"): 0, alSym("idle"): 0}
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(HttpPoolCounts); ok {
			from := __xar_v.From
			_ = from
			tag := __xar_v.Nonce
			_ = tag
			counts := __xar_v.Counts
			_ = counts
			if (alEqual(from, pool) && (tag == nonce)) {
				return counts
			}
		}
		panic("non-exhaustive")
	}
}

// Stops the pool, releasing idle sockets before acknowledging completion.
// !caps: (!io !actors)
func acrHttpPoolStop(pool AlPid[HttpPoolCmd]) bool {
	nonce := sysTimeNs()
	send(pool, HttpPoolStop{ReplyTo: self(), Nonce: nonce})
	__xar_msg := alRecvTimeout(2000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(HttpPoolStopped); ok {
			from := __xar_v.From
			_ = from
			tag := __xar_v.Nonce
			_ = tag
			if (alEqual(from, pool) && (tag == nonce)) {
				return true
			}
		}
		panic("non-exhaustive")
	}
}

