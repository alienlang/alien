// [Alien pure view (go) | 189 fns, 9 structs | 105 effectful]
// effects: spawn=10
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
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alGet(m map[any]any, k any) any { return m[k] }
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
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alApply(fn any, args any) any { _ = args; return fn }
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_http

// export: acr-http-start, acr-http-listen, acr-http-serve, acr-http-serve-multi, acr-http-stop, acr-http-port, acr-http-response, acr-http-json, acr-http-text, acr-http-stream-start, acr-http-stream-chunk, acr-http-stream-end, acr-http-send-file, acr-http-router, acr-http-router-typed, acr-http-route, acr-http-route-prefix, route, acr-http-request, acr-http-get, acr-http-post, acr-http-pool-start, acr-http-pool-request, acr-http-pool-stats, acr-http-pool-stop, httppoolcmd, httpssession, acr-https-serve, acr-https-serve-opts, acr-https-serve-routes, acr-https-serve-routes-opts, acr-https-fetch-pinned, acr-https-connect-pinned, acr-https-session-request, acr-https-session-close

// import acr_net as net

// import acr_supervisor as sup

// import acr_tls as tls

// Reader result #(tag value rest): tag is 'ok or an error tag, value the bytes read (or the error
// detail), and rest the bytes already buffered past them.
type RdRes = []any

// Parsed request line #(tag method path query version); an 'err result carries its detail as method.
type ReqLine = []any

// Parsed status line #(tag version status reason); an 'err result carries its detail as version.
type StatusLine = []any

// Header serialization state #(reversed-chunks has-content-length has-connection has-te has-host).
type HdrState = []any

// Result of reading an HTTP header block over TLS 1.3 (threading latest TLSConnection).
type TlsHdrRes interface {
	isTlsHdrRes()
}

type TlsHdrOk struct {
	Conn tls.Tlsconnection
	Block string
	Rest string
}

func (TlsHdrOk) isTlsHdrRes() {}

type TlsHdrErr struct {
	Conn tls.Tlsconnection
	Tag AlSym
	Detail string
}

func (TlsHdrErr) isTlsHdrRes() {}

// Result of reading a body/chunked body/line over TLS 1.3 (threading latest TLSConnection).
type TlsBufRes interface {
	isTlsBufRes()
}

type TlsBufOk struct {
	Conn tls.Tlsconnection
	Data string
	Rest string
}

func (TlsBufOk) isTlsBufRes() {}

type TlsBufTooLarge struct {
	Conn tls.Tlsconnection
	Detail string
}

func (TlsBufTooLarge) isTlsBufRes() {}

type TlsBufErr struct {
	Conn tls.Tlsconnection
	Detail string
}

func (TlsBufErr) isTlsBufRes() {}

// Messages sent to the per-stream TLS writer actor backing chunked/SSE responses over HTTPS.
type TlsStreamCmd interface {
	isTlsStreamCmd()
}

type TlsStreamWrite struct {
	ReplyTo AlPid[TlsStreamAns]
	Wire string
}

func (TlsStreamWrite) isTlsStreamCmd() {}

type TlsStreamFinish struct {
	ReplyTo AlPid[TlsStreamAns]
	Wire string
}

func (TlsStreamFinish) isTlsStreamCmd() {}

type TlsStreamFinishAck struct{}

func (TlsStreamFinishAck) isTlsStreamCmd() {}

type TlsStreamCancel struct{}

func (TlsStreamCancel) isTlsStreamCmd() {}

// Replies from the per-stream TLS writer actor, plus the marker acr-http-stream-start leaves in its
// caller's mailbox the moment it hands that connection's TLSConnection to a stream writer actor.
// From then on the caller's own copy of the TLS state is stale: encrypting with it would reuse an
// AEAD sequence number, so https-conn-serve-loop checks for this marker before writing a response.
// TlsStreamGone is the self-addressed stand-in for the stream writer's one down notice (the writer is monitored
// once, at stream start), left by whichever stream wait consumed that notice. TlsStreamProxyWrite and
// TlsStreamProxyFinish carry replies from the one-shot linked proxy used by non-starter callers.
type TlsStreamAns interface {
	isTlsStreamAns()
}

type TlsStreamWriteRes struct {
	From AlPid[TlsStreamCmd]
	Ok bool
}

func (TlsStreamWriteRes) isTlsStreamAns() {}

type TlsStreamFinishRes struct {
	From AlPid[TlsStreamCmd]
	Ok bool
	Conn *tls.Tlsconnection
}

func (TlsStreamFinishRes) isTlsStreamAns() {}

type TlsStreamTaken struct {
	Writer AlPid[TlsStreamCmd]
}

func (TlsStreamTaken) isTlsStreamAns() {}

type TlsStreamGone struct {
	Writer AlPid[TlsStreamCmd]
}

func (TlsStreamGone) isTlsStreamAns() {}

type TlsStreamProxyWrite struct {
	From AlPid[TlsStreamAns]
	Ok bool
}

func (TlsStreamProxyWrite) isTlsStreamAns() {}

type TlsStreamProxyFinish struct {
	From AlPid[TlsStreamAns]
	Ok bool
	Conn *tls.Tlsconnection
}

func (TlsStreamProxyFinish) isTlsStreamAns() {}

// Mailbox protocol of a per-connection HTTP/HTTPS actor: the reaper only monitors and kills it, so no
// module message is ever sent to the handle. The marker names that empty protocol and closes the reaper
// alias chain; no value of it is built or sent.
type HttpConnMsg interface {
	isHttpConnMsg()
}

type HttpConnUnmodelled struct{}

func (HttpConnUnmodelled) isHttpConnMsg() {}

// Handles the HTTPS reaper tracks in its active map: per-connection actors and the per-stream TLS
// writers registered by 'track-writer, which it likewise only monitors and kills.
type HttpsTracked = any /* HttpConnMsg | TlsStreamCmd */

// Messages accepted by the HTTPS reaper: (list 'accept-fd client-fd), (list 'track-writer wpid),
// (list 'closed conn-pid), (list 'drained acceptor), (list 'drain n reply-to) and (list 'stop reply-to).
// The accept loop hands over a raw accepted socket; its TLS handshake runs inside the per-connection actor
// the reaper spawns.
type HttpsReaperMsg = []any /* AlSym | int64 | AlPid[HttpsTracked] | AlPid[TlsStreamCmd] | AlPid[sup.Supnotice] | sup.Suppid */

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

// Returns t if ASCII byte b is HTTP optional whitespace (SP, HTAB, CR, LF).
// local
func owsByteP(b int64) bool {
	return ((b == 32) || (b == 9) || (b == 13) || (b == 10))
}

// Scans forward from i to find the first uppercase ASCII letter 'A'..'Z', or returns n.
// local
func findUpperLoop(s string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else if alTruthy(func() any {
		b := alAt(s, i)
		return ((b >= 65) && (b <= 90))
	}()) {
		return i
	} else {
		return findUpperLoop(s, alWrap((i + 1)), n)
	}
}

// Builds lowercased byte chunks for s[i..n), copying unchanged runs as slices.
// local
func lowerChunksLoop(s string, i int64, n int64, acc []string) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		u := findUpperLoop(s, i, n)
		if (u >= n) {
			return bytesConcat(reverse(func() any { if (n > i) { return alCons(alSub(s, i, n), acc) }; return acc }()))
		} else {
			acc1 := func() any { if (u > i) { return alCons(alSub(s, i, u), acc) }; return acc }()
			lb := bytesByte(alWrap((alAt(s, u) + 32)))
			return lowerChunksLoop(s, alWrap((u + 1)), n, alCons(lb, acc1))
		}
	}
}

// Converts ASCII uppercase letters in s to lowercase, returning s zero-copy if already lowercase.
// local
func asciiLower(s string) string {
	n := alLen(s)
	u := findUpperLoop(s, 0, n)
	if (u >= n) {
		return s
	} else {
		return lowerChunksLoop(s, 0, n, nil)
	}
}

// Advances index i past leading HTTP optional whitespace.
// local
func trimLeftIdx(s string, i int64, n int64) int64 {
	if ((i >= n) || (!(alTruthy(owsByteP(alAt(s, i)))))) {
		return i
	} else {
		return trimLeftIdx(s, alWrap((i + 1)), n)
	}
}

// Retreats index hi past trailing HTTP optional whitespace.
// local
func trimRightIdx(s string, lo int64, hi int64) int64 {
	if ((hi <= lo) || (!(alTruthy(owsByteP(alAt(s, alWrap((hi - 1)))))))) {
		return hi
	} else {
		return trimRightIdx(s, lo, alWrap((hi - 1)))
	}
}

// Trims leading and trailing HTTP optional whitespace from s.
// local
func trimOws(s string) string {
	n := alLen(s)
	lo := trimLeftIdx(s, 0, n)
	hi := trimRightIdx(s, lo, n)
	if ((lo == 0) && (hi == n)) {
		return s
	} else {
		return alSub(s, lo, hi)
	}
}

// Parses non-empty ASCII decimal digits into a non-negative i64, or returns -1 on error.
// Rejects any value above the 61-bit fixnum maximum 1152921504606846975 instead of wrapping.
// local
func parseUintLoop(s string, i int64, n int64, acc int64) int64 {
	if (i >= n) {
		return acc
	} else {
		b := alAt(s, i)
		if ((b < 48) || (b > 57)) {
			return -1
		} else {
			d := alWrap((b - 48))
			if ((acc > 115292150460684697) || ((acc == 115292150460684697) && (d > 5))) {
				return -1
			} else {
				return parseUintLoop(s, alWrap((i + 1)), n, alWrap((alWrap((acc * 10)) + d)))
			}
		}
	}
}

// Parses a trimmed non-negative decimal integer string, returning -1 on invalid input.
// local
func parseNonnegInt(raw string) int64 {
	s := trimOws(raw)
	n := alLen(s)
	if (n == 0) {
		return -1
	} else {
		return parseUintLoop(s, 0, n, 0)
	}
}

// Converts an ASCII hex digit byte to 0..15, or returns -1 if not a hex digit.
// local
func hexDigitVal(b int64) int64 {
	if ((b >= 48) && (b <= 57)) {
		return alWrap((b - 48))
	} else if ((b >= 97) && (b <= 102)) {
		return alWrap((b - 87))
	} else if ((b >= 65) && (b <= 70)) {
		return alWrap((b - 55))
	} else {
		return -1
	}
}

// Returns t if byte b is a control byte other than HTAB (never valid in field values or chunk extensions).
// local
func ctlByteP(b int64) bool {
	return (((b < 32) && (!(b == 9))) || (b == 127))
}

// Fast-path four visible ASCII bytes at once; anything else goes through the exact CTL check.
// With all input high bits clear, neither subtracting 0x20 after setting the high bits nor
// adding 1 can carry between byte lanes. The two tests require each lane to be in [32, 126].
// local
func visibleAsciiWordP(w int64) bool {
	high := 2155905152
	return (((w & high) == 0) &&
		((alWrap(((w | high) - 538976288)) & high) == high) &&
		((alWrap((w + 16843009)) & high) == 0))
}

// Returns t if s[i..n) holds no control bytes other than HTAB (obs-text remains valid).
// local
func noCtlLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if ((alWrap((i + 4)) <= n) && alTruthy(visibleAsciiWordP(bytesU32At(s, i)))) {
		return noCtlLoop(s, alWrap((i + 4)), n)
	} else if alTruthy(ctlByteP(alAt(s, i))) {
		return nil
	} else {
		return noCtlLoop(s, alWrap((i + 1)), n)
	}
}

// Validates the text after chunk-size digits: end of line, or optional SP/HTAB then a ';' extension.
// Trailing whitespace without an extension and any junk byte are rejected (RFC 9112 7.1).
// local
func chunkExtOkP(s string, i int64, n int64, sawWs bool) bool {
	if (i >= n) {
		return (!alTruthy(sawWs))
	} else {
		b := alAt(s, i)
		if ((b == 32) || (b == 9)) {
			return chunkExtOkP(s, alWrap((i + 1)), n, true)
		} else if (b == 59) {
			return noCtlLoop(s, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// Parses leading ASCII hex digits of a chunk-size line, returning -1 on invalid framing or a size
// above 2^60-1 so a lenient front end and this parser can never disagree on chunk boundaries.
// local
func parseHexLoop(s string, i int64, n int64, acc int64, digits int64) int64 {
	if (i >= n) {
		if (digits > 0) {
			return acc
		} else {
			return -1
		}
	} else {
		v := hexDigitVal(alAt(s, i))
		if (v >= 0) {
			if (acc > 72057594037927935) {
				return -1
			} else {
				return parseHexLoop(s, alWrap((i + 1)), n, alWrap((alWrap((acc * 16)) + v)), alWrap((digits + 1)))
			}
		} else if ((digits > 0) && alTruthy(chunkExtOkP(s, i, n, nil))) {
			return acc
		} else {
			return -1
		}
	}
}

// Parses an HTTP/1.1 chunk-size line strictly (1*HEXDIG with an optional ';ext'), returning -1 on error.
// local
func parseHexInt(s string) int64 {
	n := alLen(s)
	if (n == 0) {
		return -1
	} else {
		return parseHexLoop(s, 0, n, 0, 0)
	}
}

// Encodes a single 0..15 nibble into its lowercase ASCII hex byte string.
// local
func nibbleToHex(d int64) string {
	return bytesByte(func() any { if (d < 10) { return alWrap((48 + d)) }; return alWrap((87 + d)) }())
}

// Builds reversed lowercase hex digit chunks for positive integer n.
// local
func intToHexLoop(n int64, acc []string) string {
	if (n == 0) {
		return bytesConcat(acc)
	} else {
		return intToHexLoop(alDiv(n, 16), alCons(nibbleToHex(alMod(n, 16)), acc))
	}
}

// Formats a non-negative integer as a lowercase hexadecimal string.
// local
func intToHex(n int64) string {
	if (n <= 0) {
		return "0"
	} else {
		return intToHexLoop(n, nil)
	}
}

// Returns t if string s begins with prefix.
// local
func startsWithP(s string, prefix string) bool {
	ns := alLen(s)
	np := alLen(prefix)
	return alAnd((np <= ns), func() any { return stringEqAt(s, 0, prefix) })
}

// Returns the standard HTTP/1.1 reason phrase for status code.
// local
func statusReason(code int64) string {
	__xar_case_k := code
	switch __xar_case_k {
	case 200:
		return "OK"
	case 201:
		return "Created"
	case 202:
		return "Accepted"
	case 204:
		return "No Content"
	case 301:
		return "Moved Permanently"
	case 302:
		return "Found"
	case 304:
		return "Not Modified"
	case 307:
		return "Temporary Redirect"
	case 308:
		return "Permanent Redirect"
	case 400:
		return "Bad Request"
	case 401:
		return "Unauthorized"
	case 403:
		return "Forbidden"
	case 404:
		return "Not Found"
	case 405:
		return "Method Not Allowed"
	case 408:
		return "Request Timeout"
	case 409:
		return "Conflict"
	case 413:
		return "Content Too Large"
	case 422:
		return "Unprocessable Content"
	case 429:
		return "Too Many Requests"
	case 431:
		return "Request Header Fields Too Large"
	case 500:
		return "Internal Server Error"
	case 501:
		return "Not Implemented"
	case 502:
		return "Bad Gateway"
	case 503:
		return "Service Unavailable"
	case 504:
		return "Gateway Timeout"
	default:
		return "OK"
	}
}

// Returns a pre-formatted HTTP/1.1 status line for common status codes, or formats one on demand.
// local
func formatStatusLine(code int64) string {
	__xar_case_k := code
	switch __xar_case_k {
	case 200:
		return "HTTP/1.1 200 OK\r\n"
	case 201:
		return "HTTP/1.1 201 Created\r\n"
	case 202:
		return "HTTP/1.1 202 Accepted\r\n"
	case 204:
		return "HTTP/1.1 204 No Content\r\n"
	case 301:
		return "HTTP/1.1 301 Moved Permanently\r\n"
	case 302:
		return "HTTP/1.1 302 Found\r\n"
	case 304:
		return "HTTP/1.1 304 Not Modified\r\n"
	case 400:
		return "HTTP/1.1 400 Bad Request\r\n"
	case 401:
		return "HTTP/1.1 401 Unauthorized\r\n"
	case 403:
		return "HTTP/1.1 403 Forbidden\r\n"
	case 404:
		return "HTTP/1.1 404 Not Found\r\n"
	case 405:
		return "HTTP/1.1 405 Method Not Allowed\r\n"
	case 413:
		return "HTTP/1.1 413 Content Too Large\r\n"
	case 431:
		return "HTTP/1.1 431 Request Header Fields Too Large\r\n"
	case 500:
		return "HTTP/1.1 500 Internal Server Error\r\n"
	case 503:
		return "HTTP/1.1 503 Service Unavailable\r\n"
	default:
		return alCat("HTTP/1.1 ", alStr(code), " ", statusReason(code), "\r\n")
	}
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

// Case-insensitive ASCII equality check of raw[lo..hi) against lowercase literal target.
// local
func eqCiSliceLoop(raw string, lo int64, target string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else {
		b0 := alAt(raw, alWrap((lo + i)))
		b := func() any { if ((b0 >= 65) && (b0 <= 90)) { return alWrap((b0 + 32)) }; return b0 }()
		if (b == alAt(target, i)) {
			return eqCiSliceLoop(raw, lo, target, alWrap((i + 1)), n)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Returns t if raw[lo..hi) equals lowercase ASCII string target case-insensitively.
// local
func eqCiSliceP(raw string, lo int64, hi int64, target string) bool {
	n := alLen(target)
	return alAnd(
		(alWrap((hi - lo)) == n),
		func() any {
			return alOr(stringEqAt(raw, lo, target), func() any { return eqCiSliceLoop(raw, lo, target, 0, n) })
		},
	)
}

// Canonicalizes common HTTP header names from raw[lo..hi) without allocating lowercase copies.
// local
func internHeaderName(raw string, lo int64, hi int64) string {
	n := alWrap((hi - lo))
	if (n == 4) {
		if alTruthy(eqCiSliceP(raw, lo, hi, "host")) {
			return "host"
		} else {
			return asciiLower(alSub(raw, lo, hi))
		}
	} else if (n == 6) {
		if alTruthy(eqCiSliceP(raw, lo, hi, "accept")) {
			return "accept"
		} else {
			return asciiLower(alSub(raw, lo, hi))
		}
	} else if (n == 10) {
		if alTruthy(eqCiSliceP(raw, lo, hi, "connection")) {
			return "connection"
		} else if alTruthy(eqCiSliceP(raw, lo, hi, "user-agent")) {
			return "user-agent"
		} else if alTruthy(eqCiSliceP(raw, lo, hi, "set-cookie")) {
			return "set-cookie"
		} else {
			return asciiLower(alSub(raw, lo, hi))
		}
	} else if (n == 12) {
		if alTruthy(eqCiSliceP(raw, lo, hi, "content-type")) {
			return "content-type"
		} else {
			return asciiLower(alSub(raw, lo, hi))
		}
	} else if (n == 14) {
		if alTruthy(eqCiSliceP(raw, lo, hi, "content-length")) {
			return "content-length"
		} else {
			return asciiLower(alSub(raw, lo, hi))
		}
	} else if (n == 15) {
		if alTruthy(eqCiSliceP(raw, lo, hi, "accept-encoding")) {
			return "accept-encoding"
		} else {
			return asciiLower(alSub(raw, lo, hi))
		}
	} else if (n == 17) {
		if alTruthy(eqCiSliceP(raw, lo, hi, "transfer-encoding")) {
			return "transfer-encoding"
		} else {
			return asciiLower(alSub(raw, lo, hi))
		}
	} else {
		return asciiLower(alSub(raw, lo, hi))
	}
}

// Returns t if byte b is an RFC 9110 tchar (field-name and method token constituent).
// local
func tcharP(b int64) bool {
	return (((b >= 97) && (b <= 122)) ||
		((b >= 65) && (b <= 90)) ||
		((b >= 48) && (b <= 57)) ||
		(b == 45) ||
		(b == 95) ||
		(b == 46) ||
		(b == 33) ||
		(b == 35) ||
		(b == 36) ||
		(b == 37) ||
		(b == 38) ||
		(b == 39) ||
		(b == 42) ||
		(b == 43) ||
		(b == 94) ||
		(b == 96) ||
		(b == 124) ||
		(b == 126))
}

// Returns t if every byte of s[i..n) is a tchar.
// local
func tokenLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if alTruthy(tcharP(alAt(s, i))) {
		return tokenLoop(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Returns t if s[lo..hi) is a non-empty RFC 9110 token.
// local
func tokenRangeP(s string, lo int64, hi int64) bool {
	return alAnd((lo < hi), func() any { return tokenLoop(s, lo, hi) })
}

// Returns t if s[i..n) has no byte that could split a request line (SP, HTAB, CTL, or DEL).
// local
func atomLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if alTruthy(func() any {
		b := alAt(s, i)
		return ((b <= 32) || (b == 127))
	}()) {
		return nil
	} else {
		return atomLoop(s, alWrap((i + 1)), n)
	}
}

// Returns t if s is non-empty and safe to place between spaces of an HTTP request line or in Host.
// local
func wireAtomP(s string) bool {
	return alAnd(
		stringp(s),
		func() any {
			return alAnd((alLen(s) > 0), func() any { return atomLoop(s, 0, alLen(s)) })
		},
	)
}

// Returns t if every LF found in s at or after pos is directly preceded by CR.
// local
func lfPairedLoop(s string, pos int64) bool {
	i := bytesFindByte(s, pos, 10)
	if (i < 0) {
		return true
	} else if ((i == 0) || (!(alAt(s, alWrap((i - 1))) == 13))) {
		return nil
	} else {
		return lfPairedLoop(s, alWrap((i + 1)))
	}
}

// Returns t if every CR found in s[pos..n) is directly followed by LF.
// local
func crPairedLoop(s string, pos int64, n int64) bool {
	i := bytesFindByte(s, pos, 13)
	if (i < 0) {
		return true
	} else if ((alWrap((i + 1)) >= n) || (!(alAt(s, alWrap((i + 1))) == 10))) {
		return nil
	} else {
		return crPairedLoop(s, alWrap((i + 1)), n)
	}
}

// Returns t if a request head has no NUL byte and no bare CR or bare LF, so every recipient that
// honors bare LF line ends or NUL truncation sees exactly the same field lines as this parser.
// local
func headFramingOkP(blk string) bool {
	return alAnd(
		(bytesFindByte(blk, 0, 0) < 0),
		func() any {
			return alAnd(crPairedLoop(blk, 0, alLen(blk)), func() any { return lfPairedLoop(blk, 0) })
		},
	)
}

// Prefixes ", " separators onto duplicate field values given newest-first, yielding arrival order.
// local
func dupChunksLoop(revExtras []string, acc []string) []string {
	if (revExtras == nil) {
		return acc
	} else {
		return dupChunksLoop(alTail(revExtras), alCons(", ", alCons(alHead(revExtras), acc)))
	}
}

// Rewrites each duplicated field in acc to its values joined by ", " in arrival order; Set-Cookie becomes
// a list instead, since a cookie's Expires attribute holds a comma (RFC 9110 5.3).
// local
func mergeDupsLoop[V any](acc0 map[string]V, dups map[string][]string, keys []string) map[string]V {
	acc := func() any { if (0 == 1) { return alSym("acc") }; return acc0 }()
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		nv := func() any { if alEqual(k, "set-cookie") { return alCons(alGet(acc, k), reverse(alGet(dups, k))) }; return bytesConcat(alCons(alGet(acc, k), dupChunksLoop(alGet(dups, k), nil))) }()
		return mergeDupsLoop(alPut(acc, k, nv), dups, alTail(keys))
	}
}

// Parses header lines from raw[pos..n) into a map keyed by interned lowercase names, joining repeated
// fields as merge-dups-loop does (repeats are buffered newest-first in dups so joining stays linear).
// Strict mode (requests) returns nil on obs-fold, a missing colon, a non-token name (including
// whitespace before the colon), a control byte in a value, or duplicate Host; lenient mode
// (client responses) skips lines without a colon and trims whitespace around names.
// local
func parseHeadersLoop(raw string, pos int64, n int64, acc map[string]string, dups map[string][]string, ndups int64, strict bool) *map[string]string {
	if (pos >= n) {
		if (ndups == 0) {
			return acc
		} else {
			return mergeDupsLoop(acc, dups, mapKeys(dups))
		}
	} else {
		crlf := stringFind(raw, "\r\n", pos)
		eol := func() any { if (crlf >= 0) { return crlf }; return n }()
		nextPos := func() any { if (crlf >= 0) { return alWrap((crlf + 2)) }; return n }()
		if (eol == pos) {
			return parseHeadersLoop(raw, nextPos, n, acc, dups, ndups, strict)
		} else {
			colon := bytesFindByte(raw, pos, 58)
			if (alTruthy(strict) &&
				((colon < 0) ||
					(colon >= eol) ||
					(!(alTruthy(tokenRangeP(raw, pos, colon)))) ||
					(!(alTruthy(noCtlLoop(raw, alWrap((colon + 1)), eol)))))) {
				return nil
			} else if ((colon < 0) || (colon >= eol)) {
				return parseHeadersLoop(raw, nextPos, n, acc, dups, ndups, strict)
			} else {
				klo := func() any { if alTruthy(strict) { return pos }; return trimLeftIdx(raw, pos, colon) }()
				khi := func() any { if alTruthy(strict) { return colon }; return trimRightIdx(raw, klo, colon) }()
				if (khi <= klo) {
					return parseHeadersLoop(raw, nextPos, n, acc, dups, ndups, strict)
				} else {
					k := internHeaderName(raw, klo, khi)
					vlo := trimLeftIdx(raw, alWrap((colon + 1)), eol)
					vhi := trimRightIdx(raw, vlo, eol)
					v := func() any { if (vlo < vhi) { return alSub(raw, vlo, vhi) }; return "" }()
					if alHas(acc, k) {
						if (alTruthy(strict) && alEqual(k, "host")) {
							return nil
						} else {
							return parseHeadersLoop(
								raw,
								nextPos,
								n,
								acc,
								alPut(dups, k, alCons(v, func() any { if alHas(dups, k) { return alGet(dups, k) }; return nil }())),
								alWrap((ndups + 1)),
								strict,
							)
						}
					} else {
						return parseHeadersLoop(raw, nextPos, n, alPut(acc, k, v), dups, ndups, strict)
					}
				}
			}
		}
	}
}

// Returns a canonical static method string when raw[lo..hi) matches a common HTTP method.
// local
func internMethod(raw string, lo int64, hi int64) string {
	n := alWrap((hi - lo))
	if ((n == 3) && alTruthy(stringEqAt(raw, lo, "GET"))) {
		return "GET"
	} else if ((n == 4) && alTruthy(stringEqAt(raw, lo, "POST"))) {
		return "POST"
	} else if ((n == 4) && alTruthy(stringEqAt(raw, lo, "HEAD"))) {
		return "HEAD"
	} else if ((n == 3) && alTruthy(stringEqAt(raw, lo, "PUT"))) {
		return "PUT"
	} else if ((n == 6) && alTruthy(stringEqAt(raw, lo, "DELETE"))) {
		return "DELETE"
	} else {
		return alSub(raw, lo, hi)
	}
}

// Returns a canonical static HTTP version string when raw[lo..hi) matches HTTP/1.1 or HTTP/1.0.
// local
func internVersion(raw string, lo int64, hi int64) string {
	n := alWrap((hi - lo))
	if ((n == 8) && alTruthy(stringEqAt(raw, lo, "HTTP/1.1"))) {
		return "HTTP/1.1"
	} else if ((n == 8) && alTruthy(stringEqAt(raw, lo, "HTTP/1.0"))) {
		return "HTTP/1.0"
	} else {
		return alSub(raw, lo, hi)
	}
}

// Returns t if raw[lo..hi) is "HTTP/1." followed by a single minor-version digit.
// local
func http1VersionRangeP(raw string, lo int64, hi int64) bool {
	return alAnd(
		(alWrap((hi - lo)) == 8),
		func() any {
			return alAnd(
				stringEqAt(raw, lo, "HTTP/1."),
				func() any {
					return func() any {
						d := alAt(raw, alWrap((lo + 7)))
						return ((d >= 48) && (d <= 57))
					}()
				},
			)
		},
	)
}

// Parses a request line in place, recognizing literal GET/HEAD without scanning their method token.
// Other methods still require a token, and all targets and versions receive the same checks.
// local
func parseRequestLineRange(raw string, start int64, n int64) ReqLine {
	known := func() any {
		if alTruthy(stringEqAt(raw, start, "GET ")) {
			return "GET"
		} else if alTruthy(stringEqAt(raw, start, "HEAD ")) {
			return "HEAD"
		} else {
			return nil
		}
	}()
	sp1 := func() any { if (known == nil) { return bytesFindByte(raw, start, 32) }; return alWrap((start + alLen(known))) }()
	if ((sp1 <= start) || (sp1 >= n)) {
		return []any{alSym("err"), "bad request line", "", "", ""}
	} else {
		sp2 := bytesFindByte(raw, alWrap((sp1 + 1)), 32)
		if ((sp2 <= alWrap((sp1 + 1))) || (alWrap((sp2 + 1)) >= n)) {
			return []any{alSym("err"), "bad request line", "", "", ""}
		} else {
			tlo := alWrap((sp1 + 1))
			if (!(((!(known == nil)) || alTruthy(tokenRangeP(raw, start, sp1))) &&
				alTruthy(atomLoop(raw, tlo, sp2)) &&
				alTruthy(http1VersionRangeP(raw, alWrap((sp2 + 1)), n)))) {
				return []any{alSym("err"), "bad request line", "", "", ""}
			} else {
				method := func() any { if (known == nil) { return internMethod(raw, start, sp1) }; return known }()
				qidx := bytesFindByte(raw, tlo, 63)
				hasQ := ((qidx >= tlo) && (qidx < sp2))
				path := func() any { if alTruthy(hasQ) { return alSub(raw, tlo, qidx) }; return alSub(raw, tlo, sp2) }()
				query := func() any { if alTruthy(hasQ) { return alSub(raw, alWrap((qidx + 1)), sp2) }; return "" }()
				version := internVersion(raw, alWrap((sp2 + 1)), n)
				return []any{alSym("ok"), method, path, query, version}
			}
		}
	}
}

// Parses an HTTP/1.1 status line into #('ok version status reason) or #('err detail 0 "").
// local
func parseStatusLine(line string) StatusLine {
	n := alLen(line)
	sp1 := bytesFindByte(line, 0, 32)
	if (sp1 <= 0) {
		return []any{alSym("err"), "bad status line", 0, ""}
	} else {
		version := alSub(line, 0, sp1)
		sp2 := bytesFindByte(line, alWrap((sp1 + 1)), 32)
		codeStr := func() any { if (sp2 >= 0) { return alSub(line, alWrap((sp1 + 1)), sp2) }; return alSub(line, alWrap((sp1 + 1)), n) }()
		reason := func() any { if ((sp2 >= 0) && (alWrap((sp2 + 1)) < n)) { return alSub(line, alWrap((sp2 + 1)), n) }; return "" }()
		code := parseNonnegInt(codeStr)
		if ((code < 100) || (code > 999)) {
			return []any{alSym("err"), "invalid status code", 0, ""}
		} else {
			return []any{alSym("ok"), version, code, reason}
		}
	}
}

// Scans comma-separated HTTP header tokens in val[pos..n) for an exact case-insensitive match to target-lower.
// local
func headerHasTokenCiLoop(val string, pos int64, n int64, targetLower string) bool {
	if (pos >= n) {
		return nil
	} else {
		comma := bytesFindByte(val, pos, 44)
		segEnd := func() any { if (comma >= 0) { return comma }; return n }()
		lo := trimLeftIdx(val, pos, segEnd)
		hi := trimRightIdx(val, lo, segEnd)
		if alTruthy(eqCiSliceP(val, lo, hi, targetLower)) {
			return true
		} else if (comma < 0) {
			return nil
		} else {
			return headerHasTokenCiLoop(val, alWrap((comma + 1)), n, targetLower)
		}
	}
}

// Returns t if comma-separated HTTP header value val contains exact token target-lower (case-insensitive).
// local
func headerHasTokenCiP(val string, targetLower string) bool {
	return headerHasTokenCiLoop(val, 0, alLen(val), targetLower)
}

// Determines whether an HTTP connection should be kept alive given version and lowercased headers.
// local
func shouldKeepAliveP(version string, headers map[string]string) bool {
	conn := func() any { if alHas(headers, "connection") { return alGet(headers, "connection") }; return "" }()
	if (alLen(conn) == 0) {
		return (!(alEqual(version, "HTTP/1.0")))
	} else if (alEqual(conn, "keep-alive") || alEqual(conn, "Keep-Alive")) {
		return true
	} else if (alEqual(conn, "close") || alEqual(conn, "Close")) {
		return nil
	} else if alTruthy(headerHasTokenCiP(conn, "close")) {
		return nil
	} else if alEqual(version, "HTTP/1.0") {
		return headerHasTokenCiP(conn, "keep-alive")
	} else {
		return true
	}
}

// Accepts URI unreserved and sub-delimiter bytes; duplicate Host lines are rejected separately.
// local
func hostNameByteP(b int64) bool {
	return (((b >= 65) && (b <= 90)) ||
		((b >= 97) && (b <= 122)) ||
		((b >= 48) && (b <= 57)) ||
		(b == 45) ||
		(b == 46) ||
		(b == 95) ||
		(b == 126) ||
		(b == 33) ||
		(b == 36) ||
		(b == 38) ||
		(b == 39) ||
		(b == 40) ||
		(b == 41) ||
		(b == 42) ||
		(b == 43) ||
		(b == 44) ||
		(b == 59) ||
		(b == 61))
}

// Validates a URI registered name in place, including well-formed percent escapes.
// local
func hostNameLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else {
		b := alAt(s, i)
		if alTruthy(hostNameByteP(b)) {
			return hostNameLoop(s, alWrap((i + 1)), n)
		} else if (b == 37) {
			return alAnd(
				(alWrap((i + 2)) < n),
				func() any {
					return alAnd(
						(hexDigitVal(alAt(s, alWrap((i + 1)))) >= 0),
						func() any {
							return alAnd(
								(hexDigitVal(alAt(s, alWrap((i + 2)))) >= 0),
								func() any {
									return hostNameLoop(s, alWrap((i + 3)), n)
								},
							)
						},
					)
				},
			)
		} else {
			return nil
		}
	}
}

// Checks a URI port's decimal syntax without imposing a machine-integer limit on the grammar.
// local
func hostPortLoop(s string, i int64, n int64) bool {
	return alOr(
		(i >= n),
		func() any {
			return func() any {
				b := alAt(s, i)
				return alAnd(
					(b >= 48),
					func() any {
						return alAnd((b <= 57), func() any { return hostPortLoop(s, alWrap((i + 1)), n) })
					},
				)
			}()
		},
	)
}

// Checks the nonempty address suffix of an IPvFuture literal.
// local
func hostFutureAddressLoop(s string, i int64, end int64) bool {
	return alOr(
		(i >= end),
		func() any {
			return func() any {
				b := alAt(s, i)
				return alAnd(
					alOr(hostNameByteP(b), func() any { return (b == 58) }),
					func() any {
						return hostFutureAddressLoop(s, alWrap((i + 1)), end)
					},
				)
			}()
		},
	)
}

// Checks the hex version before the separating dot in a bracketed IPvFuture literal.
// local
func hostFutureVersionLoop(s string, i int64, end int64) bool {
	return alAnd(
		(i < end),
		func() any {
			return func() any {
				b := alAt(s, i)
				if (hexDigitVal(b) >= 0) {
					return hostFutureVersionLoop(s, alWrap((i + 1)), end)
				} else if (b == 46) {
					return alAnd(
						(i > 2),
						func() any {
							return alAnd(
								(alWrap((i + 1)) < end),
								func() any {
									return hostFutureAddressLoop(s, alWrap((i + 1)), end)
								},
							)
						},
					)
				} else {
					return nil
				}
			}()
		},
	)
}

// Reuses TLS's IPv6 parser via exact IP identity matching rather than accepting malformed literals.
// local
func hostIpLiteralP(s string, end int64) bool {
	first := alAt(s, 1)
	if ((first == 86) || (first == 118)) {
		return hostFutureVersionLoop(s, 2, end)
	} else {
		literal := alSub(s, 0, alWrap((end + 1)))
		return alAnd(
			(bytesFindByte(literal, 1, 58) >= 0),
			func() any {
				return tls.acrTlsHostnameMatch(literal, []any{literal}, "", true)
			},
		)
	}
}

// Detects an explicit target authority, for which an empty Host field is not valid.
// local
func targetAuthorityP(method string, path string) bool {
	return alOr(
		alEqual(method, "CONNECT"),
		func() any {
			return alAnd(
				(!(alTruthy(startsWithP(path, "/")))),
				func() any {
					return func() any {
						colon := bytesFindByte(path, 0, 58)
						first := alWrap((colon + 3))
						return alAnd(
							(colon > 0),
							func() any {
								return alAnd(
									stringEqAt(path, colon, "://"),
									func() any {
										return ((first < alLen(path)) && (!(alAt(path, first) == 47)))
									},
								)
							},
						)
					}()
				},
			)
		},
	)
}

// Validates the single Host field. HTTP/1.0 may omit it, and a target with no authority
// may carry an explicitly empty value. The header parser has already removed outer OWS.
// local
func requestHostOkP(version string, method string, path string, headers map[string]string) bool {
	host := alGet(headers, "host")
	if (host == nil) {
		return alEqual(version, "HTTP/1.0")
	} else {
		n := alLen(host)
		if (n == 0) {
			return (!(alTruthy(targetAuthorityP(method, path))))
		} else if (alAt(host, 0) == 91) {
			end := bytesFindByte(host, 1, 93)
			after := alWrap((end + 1))
			return alAnd(
				(end > 1),
				func() any {
					return alAnd(
						hostIpLiteralP(host, end),
						func() any {
							return alOr(
								(after == n),
								func() any {
									return alAnd(
										(alAt(host, after) == 58),
										func() any {
											return hostPortLoop(host, alWrap((after + 1)), n)
										},
									)
								},
							)
						},
					)
				},
			)
		} else {
			colon := bytesFindByte(host, 0, 58)
			end := func() any { if (colon < 0) { return n }; return colon }()
			return alAnd(
				(end > 0),
				func() any {
					return alAnd(
						hostNameLoop(host, 0, end),
						func() any {
							return alOr((end == n), func() any { return hostPortLoop(host, alWrap((end + 1)), n) })
						},
					)
				},
			)
		}
	}
}

// Finds the delimiter from a pipeline cursor without copying the head. The returned start belongs
// to the returned buffer: a split read compacts the unread suffix before appending new bytes.
// local
// !caps: !io
func readHeaderRange(fd int64, buf string, start int64, maxBytes int64, timeoutMs int64, scanFrom int64) []any {
	blen := alLen(buf)
	pending := alWrap((blen - start))
	idx := func() any { if (pending == 0) { return -1 }; return stringFind(buf, "\r\n\r\n", scanFrom) }()
	if (idx >= 0) {
		if (alWrap((idx - start)) > maxBytes) {
			return []any{alSym("too-large"), "header too large", 0, 0}
		} else {
			return []any{alSym("ok"), buf, idx, start}
		}
	} else if (pending >= alWrap((maxBytes + 4))) {
		return []any{alSym("too-large"), "header too large", 0, 0}
	} else {
		rem := alWrap((alWrap((maxBytes + 4)) - pending))
		want := func() any { if (rem < 4096) { return rem }; return 4096 }()
		chunk := net.acrTcpReadOpt(fd, want, timeoutMs)
		if (chunk == nil) {
			return []any{alSym("timeout"), "header read timeout", 0, 0}
		} else if (alLen(chunk) == 0) {
			if (pending == 0) {
				return []any{alSym("eof"), "clean eof", 0, 0}
			} else {
				return []any{alSym("eof-partial"), "unexpected eof in headers", 0, 0}
			}
		} else if (pending == 0) {
			return readHeaderRange(fd, chunk, 0, maxBytes, timeoutMs, 0)
		} else {
			nextBuf := alCat(func() any { if (start == 0) { return buf }; return alSub(buf, start, blen) }(), chunk)
			nextScan := func() any { if (pending > 3) { return alWrap((pending - 3)) }; return 0 }()
			return readHeaderRange(fd, nextBuf, 0, maxBytes, timeoutMs, nextScan)
		}
	}
}

// Extracts the body or pipeline bytes after the delimiter, sharing the empty string when possible.
// local
func afterHeader(buf string, idx int64) string {
	start := alWrap((idx + 4))
	n := alLen(buf)
	if (start == n) {
		return ""
	} else {
		return alSub(buf, start, n)
	}
}

// Materializes both parts for consumers that need an independent header string.
// local
// !caps: !io
func readHeaderBlock(fd int64, buf string, maxBytes int64, timeoutMs int64, scanFrom int64) RdRes {
	hr := readHeaderRange(fd, buf, 0, maxBytes, timeoutMs, scanFrom)
	if alEq(alAt(hr, 0), alSym("ok")) {
		return []any{alSym("ok"), alSub(alAt(hr, 1), 0, alAt(hr, 2)), afterHeader(alAt(hr, 1), alAt(hr, 2))}
	} else {
		return []any{alAt(hr, 0), alAt(hr, 1), ""}
	}
}

// Reads remaining bytes into reversed chunk list until exactly want bytes are collected.
// local
// !caps: !io
func readExactLoop(fd int64, want int64, got int64, timeoutMs int64, chunks []string) RdRes {
	if (got >= want) {
		return []any{alSym("ok"), bytesConcat(reverse(chunks)), ""}
	} else {
		rem := alWrap((want - got))
		ask := func() any { if (rem < 16384) { return rem }; return 16384 }()
		chunk := net.acrTcpReadOpt(fd, ask, timeoutMs)
		if ((chunk == nil) || (alLen(chunk) == 0)) {
			return []any{alSym("err"), "unexpected eof or timeout reading body", ""}
		} else {
			return readExactLoop(fd, want, alWrap((got + alLen(chunk))), timeoutMs, alCons(chunk, chunks))
		}
	}
}

// Reads exactly want bytes starting from buf then fd, returning #('ok body rest-buf) or #('err detail "").
// local
// !caps: !io
func readExactBody(fd int64, buf string, want int64, timeoutMs int64) RdRes {
	blen := alLen(buf)
	if (want <= 0) {
		return []any{alSym("ok"), "", buf}
	} else if (blen >= want) {
		return []any{alSym("ok"), alSub(buf, 0, want), alSub(buf, want, blen)}
	} else if (blen == 0) {
		return readExactLoop(fd, want, 0, timeoutMs, nil)
	} else {
		return readExactLoop(fd, want, blen, timeoutMs, []any{buf})
	}
}

// Reads bytes until "\r\n" (bounded by max-line), returning #('ok line rest-buf) or #('err detail "").
// local
// !caps: !io
func readLineCrlf(fd int64, buf string, maxLine int64, timeoutMs int64, scanFrom int64) RdRes {
	idx := stringFind(buf, "\r\n", scanFrom)
	if (idx >= 0) {
		if (idx > maxLine) {
			return []any{alSym("err"), "line too long", ""}
		} else {
			return []any{alSym("ok"), alSub(buf, 0, idx), alSub(buf, alWrap((idx + 2)), alLen(buf))}
		}
	} else {
		blen := alLen(buf)
		if (blen >= alWrap((maxLine + 2))) {
			return []any{alSym("err"), "line too long", ""}
		} else {
			rem := alWrap((alWrap((maxLine + 2)) - blen))
			want := func() any { if (rem < 1024) { return rem }; return 1024 }()
			chunk := net.acrTcpReadOpt(fd, want, timeoutMs)
			if ((chunk == nil) || (alLen(chunk) == 0)) {
				return []any{alSym("err"), "unexpected eof or timeout reading line", ""}
			} else {
				nextBuf := func() any { if (blen == 0) { return chunk }; return alCat(buf, chunk) }()
				nextScan := func() any { if (blen > 1) { return alWrap((blen - 1)) }; return 0 }()
				return readLineCrlf(fd, nextBuf, maxLine, timeoutMs, nextScan)
			}
		}
	}
}

// Consumes trailing chunked headers until an empty CRLF line, returning #('ok "" rest-buf) or #('err detail "").
// Trailer lines holding control bytes (a bare CR or LF line end) are rejected so the trailer section
// cannot end at a different offset for a recipient that honors bare LF.
// local
// !caps: !io
func consumeTrailers(fd int64, buf string, timeoutMs int64, maxLines int64) RdRes {
	if (maxLines <= 0) {
		return []any{alSym("err"), "too many trailer lines", ""}
	} else {
		lr := readLineCrlf(fd, buf, 8192, timeoutMs, 0)
		if (!(alEq(alAt(lr, 0), alSym("ok")))) {
			return lr
		} else {
			line := alAt(lr, 1)
			rest := alAt(lr, 2)
			if (alLen(line) == 0) {
				return []any{alSym("ok"), "", rest}
			} else if (!(alTruthy(noCtlLoop(line, 0, alLen(line))))) {
				return []any{alSym("err"), "invalid trailer line", ""}
			} else {
				return consumeTrailers(fd, rest, timeoutMs, alWrap((maxLines - 1)))
			}
		}
	}
}

// Reads HTTP/1.1 chunked transfer-encoded body chunks, returning #('ok body rest-buf),
// #('body-too-large detail ""), or #('err detail ""). Checks 61-bit sum wrap before max-body - total.
// local
// !caps: !io
func readChunkedLoop(fd int64, buf string, maxBody int64, timeoutMs int64, total int64, parts []string) RdRes {
	lr := readLineCrlf(fd, buf, 1024, timeoutMs, 0)
	if (!(alEq(alAt(lr, 0), alSym("ok")))) {
		return lr
	} else {
		szLine := alAt(lr, 1)
		buf1 := alAt(lr, 2)
		sz := parseHexInt(szLine)
		if (sz < 0) {
			return []any{alSym("err"), "invalid chunk size", ""}
		} else if (sz == 0) {
			tr := consumeTrailers(fd, buf1, timeoutMs, 64)
			if (!(alEq(alAt(tr, 0), alSym("ok")))) {
				return tr
			} else {
				return []any{alSym("ok"), bytesConcat(reverse(parts)), alAt(tr, 2)}
			}
		} else if (sz > alWrap((1152921504606846975 - total))) {
			return []any{alSym("err"), "chunk size overflow", ""}
		} else if (sz > alWrap((maxBody - total))) {
			return []any{alSym("body-too-large"), "chunked body too large", ""}
		} else {
			br := readExactBody(fd, buf1, sz, timeoutMs)
			if (!(alEq(alAt(br, 0), alSym("ok")))) {
				return br
			} else {
				chunkData := alAt(br, 1)
				buf2 := alAt(br, 2)
				cr := readExactBody(fd, buf2, 2, timeoutMs)
				if (!(alEq(alAt(cr, 0), alSym("ok")))) {
					return cr
				} else if (!(alEqual(alAt(cr, 1), "\r\n"))) {
					return []any{alSym("err"), "missing chunk CRLF", ""}
				} else {
					return readChunkedLoop(
						fd,
						alAt(cr, 2),
						maxBody,
						timeoutMs,
						alWrap((total + sz)),
						alCons(chunkData, parts),
					)
				}
			}
		}
	}
}

// Reads all remaining bytes from fd until clean EOF, bounded by max-body.
// local
// !caps: !io
func readUntilEofLoop(fd int64, maxBody int64, timeoutMs int64, total int64, chunks []string) RdRes {
	if (total >= maxBody) {
		return []any{alSym("err"), "body too large", ""}
	} else {
		rem := alWrap((maxBody - total))
		ask := func() any { if (rem < 16384) { return rem }; return 16384 }()
		chunk := net.acrTcpReadOpt(fd, ask, timeoutMs)
		if (chunk == nil) {
			return []any{alSym("err"), "timeout reading body", ""}
		} else if (alLen(chunk) == 0) {
			return []any{alSym("ok"), bytesConcat(reverse(chunks)), ""}
		} else {
			return readUntilEofLoop(fd, maxBody, timeoutMs, alWrap((total + alLen(chunk))), alCons(chunk, chunks))
		}
	}
}

// Absolute monotonic deadline for a timeout in milliseconds (a negative timeout waits indefinitely).
// local
// !caps: !io
func tlsChunkDeadline(timeoutMs int64) int64 {
	if (timeoutMs < 0) {
		return -1
	} else {
		return alWrap((sysTimeNs() + alWrap((func() any { if (timeoutMs > 86400000) { return 86400000 }; return timeoutMs }() * 1000000))))
	}
}

// Milliseconds left before deadline-ns: -1 waits forever, 0 once it has expired.
// local
// !caps: !io
func tlsChunkMsLeft(deadlineNs int64) int64 {
	if (deadlineNs < 0) {
		return -1
	} else {
		left := alWrap((deadlineNs - sysTimeNs()))
		if (left <= 0) {
			return 0
		} else {
			return alWrap((alWrap(alDiv(left, 1000000)) + 1))
		}
	}
}

// Reads decrypted TLS application data, skipping up to rem-empty zero-length application-data records
// inside one deadline. RFC 8446 5.1 permits an empty fragment: it carries no data and is NOT end of
// stream, so it must keep the reader going rather than close the request like an authenticated
// close_notify would.
// local
// !caps: !io
func tlsReadChunkLoop(conn tls.Tlsconnection, deadlineNs int64, remEmpty int64) P {
	result := func() P {
		rd := tls.acrTlsRead(conn, tlsChunkMsLeft(deadlineNs))
		if (rd == nil) {
			return nil
		} else if alEq(alTail(rd), alSym("eof")) {
			return alCons(alHead(rd), "")
		} else if (!stringp(alTail(rd))) {
			return nil
		} else if (alLen(alTail(rd)) == 0) {
			if (remEmpty <= 0) {
				return nil
			} else {
				return tlsReadChunkLoop(alHead(rd), deadlineNs, alWrap((remEmpty - 1)))
			}
		} else {
			return alCons(alHead(rd), alTail(rd))
		}
	}()
	alAssert(alTruthy(pair(tls.tlsconnection, str)), "ensures")
	return result
}

// Reads one decrypted TLS application data chunk, returning (? (pair TLSConnection str)) where ""
// means authenticated close_notify EOF (never an empty record).
// local
// !caps: !io
func tlsReadChunk(conn tls.Tlsconnection, timeoutMs int64) P {
	result := tlsReadChunkLoop(conn, tlsChunkDeadline(timeoutMs), 16)
	alAssert(alTruthy(pair(tls.tlsconnection, str)), "ensures")
	return result
}

// Reads bytes over TLS until "\r\n\r\n" is found (bounded by max-bytes), returning TlsHdrRes.
// local
// !caps: !io
func tlsReadHeaderBlock(conn tls.Tlsconnection, buf string, maxBytes int64, timeoutMs int64, scanFrom int64) TlsHdrRes {
	blen := alLen(buf)
	if (blen == 0) {
		rd := tlsReadChunk(conn, timeoutMs)
		if (rd == nil) {
			return TlsHdrErr{Conn: conn, Tag: alSym("timeout"), Detail: "header read timeout"}
		} else if (alLen(alTail(rd)) == 0) {
			return TlsHdrErr{Conn: alHead(rd), Tag: alSym("eof"), Detail: "clean eof"}
		} else {
			return tlsReadHeaderBlock(alHead(rd), alTail(rd), maxBytes, timeoutMs, 0)
		}
	} else {
		idx := stringFind(buf, "\r\n\r\n", scanFrom)
		if (idx >= 0) {
			if (idx > maxBytes) {
				return TlsHdrErr{Conn: conn, Tag: alSym("too-large"), Detail: "header too large"}
			} else {
				after := alWrap((idx + 4))
				return TlsHdrOk{Conn: conn, Block: alSub(buf, 0, idx), Rest: func() any { if (after == blen) { return "" }; return alSub(buf, after, blen) }()}
			}
		} else if (blen >= alWrap((maxBytes + 4))) {
			return TlsHdrErr{Conn: conn, Tag: alSym("too-large"), Detail: "header too large"}
		} else {
			rd := tlsReadChunk(conn, timeoutMs)
			if (rd == nil) {
				return TlsHdrErr{Conn: conn, Tag: alSym("timeout"), Detail: "header read timeout"}
			} else if (alLen(alTail(rd)) == 0) {
				return TlsHdrErr{Conn: alHead(rd), Tag: alSym("eof-partial"), Detail: "unexpected eof in headers"}
			} else {
				nextBuf := alCat(buf, alTail(rd))
				nextScan := func() any { if (blen > 3) { return alWrap((blen - 3)) }; return 0 }()
				return tlsReadHeaderBlock(alHead(rd), nextBuf, maxBytes, timeoutMs, nextScan)
			}
		}
	}
}

// Reads remaining TLS bytes into reversed chunk list until at least want bytes are collected.
// local
// !caps: !io
func tlsReadExactLoop(conn tls.Tlsconnection, want int64, got int64, timeoutMs int64, chunks []string) TlsBufRes {
	if (got >= want) {
		joined := bytesConcat(reverse(chunks))
		jlen := alLen(joined)
		return TlsBufOk{Conn: conn, Data: alSub(joined, 0, want), Rest: func() any { if (jlen == want) { return "" }; return alSub(joined, want, jlen) }()}
	} else {
		rd := tlsReadChunk(conn, timeoutMs)
		if (rd == nil) {
			return TlsBufErr{Conn: conn, Detail: "unexpected eof or timeout reading body"}
		} else if (alLen(alTail(rd)) == 0) {
			return TlsBufErr{Conn: alHead(rd), Detail: "unexpected eof reading body"}
		} else {
			return tlsReadExactLoop(
				alHead(rd),
				want,
				alWrap((got + alLen(alTail(rd)))),
				timeoutMs,
				alCons(alTail(rd), chunks),
			)
		}
	}
}

// Reads exactly want bytes starting from buf then TLS connection conn, preserving excess bytes.
// local
// !caps: !io
func tlsReadExactBody(conn tls.Tlsconnection, buf string, want int64, timeoutMs int64) TlsBufRes {
	blen := alLen(buf)
	if (want <= 0) {
		return TlsBufOk{Conn: conn, Data: "", Rest: buf}
	} else if (blen >= want) {
		return TlsBufOk{Conn: conn, Data: alSub(buf, 0, want), Rest: alSub(buf, want, blen)}
	} else if (blen == 0) {
		return tlsReadExactLoop(conn, want, 0, timeoutMs, nil)
	} else {
		return tlsReadExactLoop(conn, want, blen, timeoutMs, []any{buf})
	}
}

// Reads bytes over TLS until "\r\n" (bounded by max-line), returning TlsBufRes.
// local
// !caps: !io
func tlsReadLineCrlf(conn tls.Tlsconnection, buf string, maxLine int64, timeoutMs int64, scanFrom int64) TlsBufRes {
	idx := stringFind(buf, "\r\n", scanFrom)
	if (idx >= 0) {
		if (idx > maxLine) {
			return TlsBufErr{Conn: conn, Detail: "line too long"}
		} else {
			return TlsBufOk{Conn: conn, Data: alSub(buf, 0, idx), Rest: alSub(buf, alWrap((idx + 2)), alLen(buf))}
		}
	} else {
		blen := alLen(buf)
		if (blen >= alWrap((maxLine + 2))) {
			return TlsBufErr{Conn: conn, Detail: "line too long"}
		} else {
			rd := tlsReadChunk(conn, timeoutMs)
			if (rd == nil) {
				return TlsBufErr{Conn: conn, Detail: "unexpected eof or timeout reading line"}
			} else if (alLen(alTail(rd)) == 0) {
				return TlsBufErr{Conn: alHead(rd), Detail: "unexpected eof reading line"}
			} else {
				nextBuf := func() any { if (blen == 0) { return alTail(rd) }; return alCat(buf, alTail(rd)) }()
				nextScan := func() any { if (blen > 1) { return alWrap((blen - 1)) }; return 0 }()
				return tlsReadLineCrlf(alHead(rd), nextBuf, maxLine, timeoutMs, nextScan)
			}
		}
	}
}

// Consumes trailing chunked headers over TLS until an empty CRLF line.
// local
// !caps: !io
func tlsConsumeTrailers(conn tls.Tlsconnection, buf string, timeoutMs int64, maxLines int64) TlsBufRes {
	if (maxLines <= 0) {
		return TlsBufErr{Conn: conn, Detail: "too many trailer lines"}
	} else {
		__xar_m := tlsReadLineCrlf(conn, buf, 8192, timeoutMs, 0)
		if __xar_v, ok := __xar_m.(TlsBufErr); ok {
			c1 := __xar_v.Conn
			_ = c1
			msg := __xar_v.Detail
			_ = msg
			return TlsBufErr{Conn: c1, Detail: msg}
		}
		if __xar_v, ok := __xar_m.(TlsBufTooLarge); ok {
			c1 := __xar_v.Conn
			_ = c1
			msg := __xar_v.Detail
			_ = msg
			return TlsBufTooLarge{Conn: c1, Detail: msg}
		}
		if __xar_v, ok := __xar_m.(TlsBufOk); ok {
			c1 := __xar_v.Conn
			_ = c1
			line := __xar_v.Data
			_ = line
			rest := __xar_v.Rest
			_ = rest
			if (alLen(line) == 0) {
				return TlsBufOk{Conn: c1, Data: "", Rest: rest}
			} else if (!(alTruthy(noCtlLoop(line, 0, alLen(line))))) {
				return TlsBufErr{Conn: c1, Detail: "invalid trailer line"}
			} else {
				return tlsConsumeTrailers(c1, rest, timeoutMs, alWrap((maxLines - 1)))
			}
		}
		panic("non-exhaustive")
	}
}

// Reads HTTP/1.1 chunked transfer-encoded body chunks over TLS 1.3.
// Checks 61-bit sum wrap before max-body - total and distinguishes body-too-large (413) from parse errors.
// local
// !caps: !io
func tlsReadChunkedLoop(conn tls.Tlsconnection, buf string, maxBody int64, timeoutMs int64, total int64, parts []string) TlsBufRes {
	__xar_m := tlsReadLineCrlf(conn, buf, 1024, timeoutMs, 0)
	if __xar_v, ok := __xar_m.(TlsBufErr); ok {
		c1 := __xar_v.Conn
		_ = c1
		msg := __xar_v.Detail
		_ = msg
		return TlsBufErr{Conn: c1, Detail: msg}
	}
	if __xar_v, ok := __xar_m.(TlsBufTooLarge); ok {
		c1 := __xar_v.Conn
		_ = c1
		msg := __xar_v.Detail
		_ = msg
		return TlsBufTooLarge{Conn: c1, Detail: msg}
	}
	if __xar_v, ok := __xar_m.(TlsBufOk); ok {
		c1 := __xar_v.Conn
		_ = c1
		szLine := __xar_v.Data
		_ = szLine
		buf1 := __xar_v.Rest
		_ = buf1
		sz := parseHexInt(szLine)
		if (sz < 0) {
			return TlsBufErr{Conn: c1, Detail: "invalid chunk size"}
		} else if (sz == 0) {
			__xar_m_2 := tlsConsumeTrailers(c1, buf1, timeoutMs, 64)
			if __xar_v_2, ok := __xar_m_2.(TlsBufErr); ok {
				c2 := __xar_v_2.Conn
				_ = c2
				msg := __xar_v_2.Detail
				_ = msg
				return TlsBufErr{Conn: c2, Detail: msg}
			}
			if __xar_v_2, ok := __xar_m_2.(TlsBufTooLarge); ok {
				c2 := __xar_v_2.Conn
				_ = c2
				msg := __xar_v_2.Detail
				_ = msg
				return TlsBufTooLarge{Conn: c2, Detail: msg}
			}
			if __xar_v_2, ok := __xar_m_2.(TlsBufOk); ok {
				c2 := __xar_v_2.Conn
				_ = c2
				rest := __xar_v_2.Rest
				_ = rest
				return TlsBufOk{Conn: c2, Data: bytesConcat(reverse(parts)), Rest: rest}
			}
			panic("non-exhaustive")
		} else if (sz > alWrap((1152921504606846975 - total))) {
			return TlsBufErr{Conn: c1, Detail: "chunk size overflow"}
		} else if (sz > alWrap((maxBody - total))) {
			return TlsBufTooLarge{Conn: c1, Detail: "chunked body too large"}
		} else {
			__xar_m_2 := tlsReadExactBody(c1, buf1, sz, timeoutMs)
			if __xar_v_2, ok := __xar_m_2.(TlsBufErr); ok {
				c2 := __xar_v_2.Conn
				_ = c2
				msg := __xar_v_2.Detail
				_ = msg
				return TlsBufErr{Conn: c2, Detail: msg}
			}
			if __xar_v_2, ok := __xar_m_2.(TlsBufTooLarge); ok {
				c2 := __xar_v_2.Conn
				_ = c2
				msg := __xar_v_2.Detail
				_ = msg
				return TlsBufTooLarge{Conn: c2, Detail: msg}
			}
			if __xar_v_2, ok := __xar_m_2.(TlsBufOk); ok {
				c2 := __xar_v_2.Conn
				_ = c2
				chunkData := __xar_v_2.Data
				_ = chunkData
				buf2 := __xar_v_2.Rest
				_ = buf2
				__xar_m_3 := tlsReadExactBody(c2, buf2, 2, timeoutMs)
				if __xar_v_3, ok := __xar_m_3.(TlsBufErr); ok {
					c3 := __xar_v_3.Conn
					_ = c3
					msg := __xar_v_3.Detail
					_ = msg
					return TlsBufErr{Conn: c3, Detail: msg}
				}
				if __xar_v_3, ok := __xar_m_3.(TlsBufTooLarge); ok {
					c3 := __xar_v_3.Conn
					_ = c3
					msg := __xar_v_3.Detail
					_ = msg
					return TlsBufTooLarge{Conn: c3, Detail: msg}
				}
				if __xar_v_3, ok := __xar_m_3.(TlsBufOk); ok {
					c3 := __xar_v_3.Conn
					_ = c3
					crlf := __xar_v_3.Data
					_ = crlf
					buf3 := __xar_v_3.Rest
					_ = buf3
					if (!(alEqual(crlf, "\r\n"))) {
						return TlsBufErr{Conn: c3, Detail: "missing chunk CRLF"}
					} else {
						return tlsReadChunkedLoop(c3, buf3, maxBody, timeoutMs, alWrap((total + sz)), alCons(chunkData, parts))
					}
				}
				panic("non-exhaustive")
			}
			panic("non-exhaustive")
		}
	}
	panic("non-exhaustive")
}

// Reads all remaining TLS application data until authenticated close_notify EOF, bounded by max-body.
// local
// !caps: !io
func tlsReadUntilEofLoop(conn tls.Tlsconnection, maxBody int64, timeoutMs int64, total int64, chunks []string) TlsBufRes {
	if (total >= maxBody) {
		return TlsBufTooLarge{Conn: conn, Detail: "body too large"}
	} else {
		rd := tlsReadChunk(conn, timeoutMs)
		if (rd == nil) {
			return TlsBufErr{Conn: conn, Detail: "timeout reading body"}
		} else if (alLen(alTail(rd)) == 0) {
			return TlsBufOk{Conn: alHead(rd), Data: bytesConcat(reverse(chunks)), Rest: ""}
		} else {
			c1 := alHead(rd)
			d1 := alTail(rd)
			if (alWrap((total + alLen(d1))) > maxBody) {
				return TlsBufTooLarge{Conn: c1, Detail: "body too large"}
			} else {
				return tlsReadUntilEofLoop(c1, maxBody, timeoutMs, alWrap((total + alLen(d1))), alCons(d1, chunks))
			}
		}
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

// Strip CR/LF/NUL bytes from header names/values to prevent HTTP response splitting / CRLF injection.
// local
func stripCrlfLoop(s string, i int64, n int64, acc []string) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		c := alAt(s, i)
		if ((c == 13) || (c == 10) || (c == 0)) {
			return stripCrlfLoop(s, alWrap((i + 1)), n, acc)
		} else {
			return stripCrlfLoop(s, alWrap((i + 1)), n, alCons(bytesByte(c), acc))
		}
	}
}

// Sanitize a header token or value string by removing any CR, LF, or NUL bytes (zero-copy when clean).
// bytes-find-byte takes (s start byte): each probe scans the whole string from index 0.
// local
func sanitizeHdrStr(s string) string {
	if ((bytesFindByte(s, 0, 13) < 0) && (bytesFindByte(s, 0, 10) < 0) && (bytesFindByte(s, 0, 0) < 0)) {
		return s
	} else {
		return stripCrlfLoop(s, 0, alLen(s), nil)
	}
}

// Serializes one reversed "Name: cookie" line per element of cookies (none for an empty list), because a
// cookie's Expires attribute holds a comma and repeated Set-Cookie fields cannot be joined.
// local
func formatCookiesLoop[C any](ks string, cookies0 C, acc []string) []string {
	cookies := func() any { if (0 == 1) { return alSym("cs") }; return cookies0 }()
	if pairp(cookies) {
		return formatCookiesLoop(
			ks,
			alTail(cookies),
			alCons(alCat(ks, ": ", sanitizeHdrStr(alStr(alHead(cookies))), "\r\n"), acc),
		)
	} else {
		return acc
	}
}

// Emit only valid field names, and use the same OWS-trimmed spelling for wire output and framing.
// Return #(chunks has-cl has-conn has-te has-host), with at most one caller-supplied Content-Length.
// local
func formatHeadersTracked[K any, U any](hdrs map[K]U, keys []K, acc []string, hasCl bool, hasConn bool, hasTe bool, hasHost bool, dropCl bool, dropTe bool) HdrState {
	if (keys == nil) {
		return []any{acc, hasCl, hasConn, hasTe, hasHost}
	} else {
		k0 := alHead(keys)
		name := trimOws(alStr(k0))
		n := alLen(name)
		cl := alAnd((n == 14), func() any { return eqCiSliceP(name, 0, 14, "content-length") })
		te := alAnd((n == 17), func() any { return eqCiSliceP(name, 0, 17, "transfer-encoding") })
		if ((alTruthy(cl) && (alTruthy(dropCl) || alTruthy(hasCl))) ||
			(alTruthy(te) && alTruthy(dropTe)) ||
			(!(alTruthy(tokenRangeP(name, 0, n))))) {
			return formatHeadersTracked(hdrs, alTail(keys), acc, hasCl, hasConn, hasTe, hasHost, dropCl, dropTe)
		} else {
			v := func() any { if (0 == 1) { return alSym("v") }; return alGet(hdrs, k0) }()
			lines := func() any { if ((n == 10) && alTruthy(eqCiSliceP(name, 0, 10, "set-cookie")) && ((v == nil) || pairp(v))) { return formatCookiesLoop(name, v, acc) }; return alCons(alCat(name, ": ", sanitizeHdrStr(alStr(v)), "\r\n"), acc) }()
			return formatHeadersTracked(
				hdrs,
				alTail(keys),
				lines,
				alOr(hasCl, func() any { return cl }),
				alOr(
					hasConn,
					func() any {
						return alAnd((n == 10), func() any { return eqCiSliceP(name, 0, 10, "connection") })
					},
				),
				alOr(hasTe, func() any { return te }),
				alOr(
					hasHost,
					func() any {
						return alAnd((n == 4), func() any { return eqCiSliceP(name, 0, 4, "host") })
					},
				),
				dropCl,
				dropTe,
			)
		}
	}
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
		name := trimOws(alStr(k0))
		if ((alLen(name) == 10) &&
			alTruthy(eqCiSliceP(name, 0, 10, "connection")) &&
			alTruthy(headerHasTokenCiP(sanitizeHdrStr(alStr(alGet(hdrs, k0))), "close"))) {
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
	return alAnd(
		mapp(hdrs),
		func() any {
			return alAnd(
				(alLen(hdrs) > 0),
				func() any {
					return alAnd(
						(!((alLen(hdrs) == 1) && alHas(hdrs, "content-type"))),
						func() any {
							return headersClosesConnP(hdrs)
						},
					)
				},
			)
		},
	)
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

// Close a TLSConnection's underlying TCP fd directly without emitting a TLS record.
// local
// !caps: !io
func tlsCloseRawFd(conn *tls.Tlsconnection) bool {
	if (!(conn == nil)) {
		return net.acrTcpClose(tlsConnFd(conn))
	} else {
		return true
	}
}

// Per-stream TLS writer actor advancing TLSConnection sequence numbers across chunked/SSE writes.
// Monitors owner and honors TlsStreamCancel so timeouts or orphaned streams never leak an open TLS socket.
// When reaper-owned is nil, closes the raw fd on any owner exit (normal or crash); when reaper-owned is t,
// closes on normal exit while the HTTPS reaper owns crash cleanup so the fd is closed exactly once.
// local
// !caps: (!io !actors)
func tlsStreamWriterLoop(conn *tls.Tlsconnection, owner AlPid[TlsStreamAns], reaperOwned bool) AlSym {
	wself := self()
	__xar_msg := alRecv() // recv-match
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		p := alHead(alTail(__xar_msg))
		_ = p
		reason := alHead(alTail(alTail(__xar_msg)))
		_ = reason
		if alEqual(p, owner) {
			if ((!alTruthy(reaperOwned)) || alEq(reason, alSym("normal"))) {
				tlsCloseRawFd(conn)
			}
			return alSym("owner-down")
		}
	}
	if _, ok := __xar_msg.(TlsStreamCancel); ok {
		tlsCloseRawFd(conn)
		return alSym("cancelled")
	}
	if __xar_v, ok := __xar_msg.(TlsStreamWrite); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		wire := __xar_v.Wire
		_ = wire
		if (conn == nil) {
			send(replyTo, TlsStreamWriteRes{From: wself, Ok: nil})
			return tlsStreamWriterLoop(nil, owner, reaperOwned)
		} else {
			c2 := tls.acrTlsWrite(conn, wire)
			send(replyTo, TlsStreamWriteRes{From: wself, Ok: (!(c2 == nil))})
			return tlsStreamWriterLoop(c2, owner, reaperOwned)
		}
	}
	if __xar_v, ok := __xar_msg.(TlsStreamFinish); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		wire := __xar_v.Wire
		_ = wire
		c2 := func() any {
			if (conn == nil) {
				return nil
			} else if (alLen(wire) == 0) {
				return conn
			} else {
				return tls.acrTlsWrite(conn, wire)
			}
		}()
		if (c2 == nil) {
			send(replyTo, TlsStreamFinishRes{From: wself, Ok: nil, Conn: nil})
			return alSym("done")
		} else {
			send(replyTo, TlsStreamFinishRes{From: wself, Ok: true, Conn: c2})
			__xar_msg_2 := alRecv() // recv-match
			if _, ok := __xar_msg_2.(TlsStreamFinishAck); ok {
				return alSym("done")
			}
			if _, ok := __xar_msg_2.(TlsStreamCancel); ok {
				tlsCloseRawFd(c2)
				return alSym("cancelled")
			}
			if (alIsPair(__xar_msg_2) &&
				(alHead(__xar_msg_2) == alSym("down")) &&
				(alIsPair(alTail(__xar_msg_2)) &&
					(alIsPair(alTail(alTail(__xar_msg_2))) && (alTail(alTail(alTail(__xar_msg_2))) == nil)))) {
				p := alHead(alTail(__xar_msg_2))
				_ = p
				reason := alHead(alTail(alTail(__xar_msg_2)))
				_ = reason
				if alEqual(p, owner) {
					if ((!alTruthy(reaperOwned)) || alEq(reason, alSym("normal"))) {
						tlsCloseRawFd(c2)
					}
					return alSym("owner-down")
				}
			}
			panic("non-exhaustive")
		}
	}
	return tlsStreamWriterLoop(conn, owner, reaperOwned)
}

// A stream wait consumed writer wpid's one down notice: leave a TlsStreamGone marker in its place so every later
// wait on this stream fails at once instead of timing out, and fail this one (nil).
// local
// !caps: !actors
func tlsWriterGone(me AlPid[TlsStreamAns], wpid AlPid[TlsStreamCmd]) bool {
	send(me, TlsStreamGone{Writer: wpid})
	return nil
}

// Consume writer wpid's down notice (or the TlsStreamGone marker standing in for it) once the writer is exiting,
// so a finished or cancelled stream leaves nothing behind in the connection actor's mailbox.
// local
// !caps: !actors
func tlsWriterReap(wpid AlPid[TlsStreamCmd]) bool {
	__xar_msg := alRecvTimeout(2000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			if alEqual(p, wpid) {
				return true
			}
		}
		if __xar_v, ok := __xar_m.(TlsStreamGone); ok {
			w := __xar_v.Writer
			_ = w
			if alEqual(w, wpid) {
				return true
			}
		}
		panic("non-exhaustive")
	}
}

// Consume a one-shot non-starter stream proxy's single down notice once it has replied.
// local
// !caps: !actors
func tlsProxyReap(proxy AlPid[TlsStreamAns]) bool {
	__xar_msg := alRecvTimeout(2000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			if alEqual(p, proxy) {
				return true
			}
		}
		panic("non-exhaustive")
	}
}

// Wait for a linked stream writer's exit signal once it has been finished or cancelled.
// local
// !caps: !actors
func tlsProxyAwaitExit(wpid AlPid[TlsStreamCmd]) bool {
	__xar_msg := alRecvTimeout(2000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("exit")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			if alEqual(p, wpid) {
				return true
			}
		}
		panic("non-exhaustive")
	}
}

// One-shot proxy for a non-starter actor's HTTPS stream chunk write: links wpid while trapping exits
// so writer death wakes immediately, then unlinks before exiting so neither wpid's link/monitor list
// nor the caller's mailbox accumulates state across chunks.
// local
// !caps: !actors
func tlsStreamProxyWrite(wpid AlPid[TlsStreamCmd], caller AlPid[TlsStreamAns], waitMs int64) AlSym {
	sup.trapExit(true)
	sup.link(wpid)
	var pself AlPid[TlsStreamAns] = self()
	ok := func() any {
		__xar_msg := alRecvTimeout(waitMs) // recv-match
		if __xar_msg == nil {
			send(wpid, TlsStreamCancel{})
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(TlsStreamWriteRes); ok {
				from := __xar_v.From
				_ = from
				wok := __xar_v.Ok
				_ = wok
				if alEqual(from, wpid) {
					if alTruthy(wok) {
						return true
					} else {
						send(wpid, TlsStreamCancel{})
						return nil
					}
				}
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("exit")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if alEqual(p, wpid) {
					return nil
				}
			}
			return nil
		}
	}()
	sup.unlink(wpid)
	send(caller, TlsStreamProxyWrite{From: pself, Ok: ok})
	return alSym("done")
}

// One-shot proxy for a non-starter actor's HTTPS stream finish (or cancel when cancel-only is set),
// waiting for wpid to exit before unlinking and replying so FD cleanup and keep-alive handoff stay prompt.
// local
// !caps: !actors
func tlsStreamProxyFinish(wpid AlPid[TlsStreamCmd], caller AlPid[TlsStreamAns], waitMs int64, cancelOnly bool) AlSym {
	sup.trapExit(true)
	sup.link(wpid)
	var pself AlPid[TlsStreamAns] = self()
	if alTruthy(cancelOnly) {
		send(wpid, TlsStreamCancel{})
		tlsProxyAwaitExit(wpid)
		sup.unlink(wpid)
		send(caller, TlsStreamProxyFinish{From: pself, Ok: nil, Conn: nil})
		return alSym("done")
	} else {
		__xar_msg := alRecvTimeout(waitMs) // recv-match
		if __xar_msg == nil {
			send(wpid, TlsStreamCancel{})
			tlsProxyAwaitExit(wpid)
			sup.unlink(wpid)
			send(caller, TlsStreamProxyFinish{From: pself, Ok: nil, Conn: nil})
			return alSym("done")
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(TlsStreamFinishRes); ok {
				from := __xar_v.From
				_ = from
				ok := __xar_v.Ok
				_ = ok
				finalConn := __xar_v.Conn
				_ = finalConn
				if alEqual(from, wpid) {
					if (!(finalConn == nil)) {
						send(wpid, TlsStreamFinishAck{})
					}
					tlsProxyAwaitExit(wpid)
					sup.unlink(wpid)
					send(caller, TlsStreamProxyFinish{From: pself, Ok: ok, Conn: finalConn})
					return alSym("done")
				}
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("exit")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if alEqual(p, wpid) {
					sup.unlink(wpid)
					send(caller, TlsStreamProxyFinish{From: pself, Ok: nil, Conn: nil})
					return alSym("done")
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Start a chunked/SSE response, or a header-only response when the method or status forbids a body.
// Handler framing fields are replaced; an informational status never keeps the connection alive.
// For HTTPS requests, only the connection actor may call acr-http-stream-start, passing the unmodified
// map of the current request (missing or mismatched :tls-owner is refused fail-closed without writing);
// the returned stream handle may then be written and ended from another actor.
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
		var me AlPid[TlsStreamAns] = self()
		if ((!(alHas(rq, alSym(":tls-owner")))) || (!(alEqual(me, alGet(rq, alSym(":tls-owner")))))) {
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
			prior := func() any {
				__xar_msg := alRecvTimeout(0) // recv-match
				if __xar_msg == nil {
					return nil
				} else {
					__xar_m := alAt(__xar_msg, 1)
					if __xar_v, ok := __xar_m.(TlsStreamTaken); ok {
						w := __xar_v.Writer
						_ = w
						return w
					}
					return nil
				}
			}()
			if (!(prior == nil)) {
				send(me, TlsStreamTaken{Writer: prior})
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
				tlsConn := alGet(rq, alSym(":tls-conn"))
				reaperOpt := func() any { if (alHas(rq, alSym(":tls-reaper")) && alTruthy(pidp(alGet(rq, alSym(":tls-reaper"))))) { return alGet(rq, alSym(":tls-reaper")) }; return nil }()
				reaperOwned := (!(reaperOpt == nil))
				waitMs := func() any { if (tmo > 0) { return tmo }; return 15000 }()
				wpid := spawn(
					func() any {
						monitor(me)
						return tlsStreamWriterLoop(tlsConn, me, reaperOwned)
					},
					nil,
				)
				_reg := func() any { if alTruthy(reaperOwned) { return send(reaperOpt, []any{alSym("track-writer"), wpid}) }; return nil }()
				_m := monitor(wpid)
				_taken := send(me, TlsStreamTaken{Writer: wpid})
				_s := send(wpid, TlsStreamWrite{ReplyTo: me, Wire: wire})
				ok := func() any {
					__xar_msg := alRecvTimeout(waitMs) // recv-match
					if __xar_msg == nil {
						send(wpid, TlsStreamCancel{})
						return nil
					} else {
						__xar_m := alAt(__xar_msg, 1)
						if __xar_v, ok := __xar_m.(TlsStreamWriteRes); ok {
							from := __xar_v.From
							_ = from
							wok := __xar_v.Ok
							_ = wok
							if alEqual(from, wpid) {
								if alTruthy(wok) {
									return true
								} else {
									send(wpid, TlsStreamCancel{})
									return nil
								}
							}
						}
						if (alIsPair(__xar_m) &&
							(alHead(__xar_m) == alSym("down")) &&
							(alIsPair(alTail(__xar_m)) &&
								(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
							p := alHead(alTail(__xar_m))
							_ = p
							if alEqual(p, wpid) {
								return tlsWriterGone(me, wpid)
							}
						}
						return nil
					}
				}()
				return hrec(
					map[any]any{
						alSym(":fd"): fd,
						alSym(":keep-alive"): kaEff,
						alSym(":timeout-ms"): tmo,
						alSym(":ok"): ok,
						alSym(":no-body"): noBody,
						alSym(":raw"): raw,
						alSym(":tls-writer"): wpid,
						alSym(":tls-starter"): me,
					},
				)
			}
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
			if alHas(st, alSym(":tls-writer")) {
				var me AlPid[TlsStreamAns] = self()
				wpid := alGet(st, alSym(":tls-writer"))
				own := (alHas(st, alSym(":tls-starter")) && alEqual(me, alGet(st, alSym(":tls-starter"))))
				waitMs := func() any { if (tmo > 0) { return tmo }; return 15000 }()
				if alTruthy(own) {
					send(wpid, TlsStreamWrite{ReplyTo: me, Wire: frame})
					__xar_msg := alRecvTimeout(waitMs) // recv-match
					if __xar_msg == nil {
						send(wpid, TlsStreamCancel{})
						return nil
					} else {
						__xar_m := alAt(__xar_msg, 1)
						if __xar_v, ok := __xar_m.(TlsStreamWriteRes); ok {
							from := __xar_v.From
							_ = from
							wok := __xar_v.Ok
							_ = wok
							if alEqual(from, wpid) {
								if alTruthy(wok) {
									return true
								} else {
									send(wpid, TlsStreamCancel{})
									return nil
								}
							}
						}
						if (alIsPair(__xar_m) &&
							(alHead(__xar_m) == alSym("down")) &&
							(alIsPair(alTail(__xar_m)) &&
								(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
							p := alHead(alTail(__xar_m))
							_ = p
							if alEqual(p, wpid) {
								return tlsWriterGone(me, wpid)
							}
						}
						if __xar_v, ok := __xar_m.(TlsStreamGone); ok {
							w := __xar_v.Writer
							_ = w
							if alEqual(w, wpid) {
								return tlsWriterGone(me, wpid)
							}
						}
						panic("non-exhaustive")
					}
				} else {
					var proxy AlPid[TlsStreamAns] = spawn(
						func() any {
							return tlsStreamProxyWrite(wpid, me, waitMs)
						},
						nil,
					)
					_m := monitor(proxy)
					send(wpid, TlsStreamWrite{ReplyTo: proxy, Wire: frame})
					__xar_msg := alRecv() // recv-match
					if __xar_v, ok := __xar_msg.(TlsStreamProxyWrite); ok {
						from := __xar_v.From
						_ = from
						wok := __xar_v.Ok
						_ = wok
						if alEqual(from, proxy) {
							tlsProxyReap(proxy)
							return wok
						}
					}
					if (alIsPair(__xar_msg) &&
						(alHead(__xar_msg) == alSym("down")) &&
						(alIsPair(alTail(__xar_msg)) &&
							(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
						p := alHead(alTail(__xar_msg))
						_ = p
						if alEqual(p, proxy) {
							return nil
						}
					}
					panic("non-exhaustive")
				}
			} else {
				fd := alGet(st, alSym(":fd"))
				nw := net.acrTcpWriteOpt(fd, frame, tmo)
				return ((!(nw == nil)) && (nw == alLen(frame)))
			}
		}
	}
}

// Finish a chunked stream (no terminator on header-only or HTTP/1.0 :raw responses, whose close ends the
// body) and hand back any TLS state. Returns a streamed completion marker map so handlers can return it directly.
// !caps: (!io !actors)
func acrHttpStreamEnd[U any, V any](st0 map[AlSym]U) map[AlSym]V {
	st := func() any { if (0 == 1) { return alSym("stream") }; return st0 }()
	if alHas(st, alSym(":tls-writer")) {
		var me AlPid[TlsStreamAns] = self()
		wpid := alGet(st, alSym(":tls-writer"))
		own := (alHas(st, alSym(":tls-starter")) && alEqual(me, alGet(st, alSym(":tls-starter"))))
		tmo := alGet(st, alSym(":timeout-ms"))
		if (alTruthy(own) && (!(alTruthy(alGet(st, alSym(":ok")))))) {
			send(wpid, TlsStreamCancel{})
			tlsWriterReap(wpid)
			return hrec(
				map[any]any{
					alSym(":streamed"): true,
					alSym(":keep-alive"): nil,
					alSym(":ok"): nil,
					alSym(":tls-conn"): nil,
				},
			)
		} else if alTruthy(own) {
			waitMs := func() any { if (tmo > 0) { return tmo }; return 15000 }()
			send(
				wpid,
				TlsStreamFinish{ReplyTo: me, Wire: func() any { if (alTruthy(alGet(st, alSym(":no-body"))) || alTruthy(alGet(st, alSym(":raw")))) { return "" }; return "0\r\n\r\n" }()},
			)
			__xar_msg := alRecvTimeout(waitMs) // recv-match
			if __xar_msg == nil {
				send(wpid, TlsStreamCancel{})
				tlsWriterReap(wpid)
				return hrec(
					map[any]any{
						alSym(":streamed"): true,
						alSym(":keep-alive"): nil,
						alSym(":ok"): nil,
						alSym(":tls-conn"): nil,
					},
				)
			} else {
				__xar_m := alAt(__xar_msg, 1)
				if __xar_v, ok := __xar_m.(TlsStreamFinishRes); ok {
					from := __xar_v.From
					_ = from
					ok := __xar_v.Ok
					_ = ok
					finalConn := __xar_v.Conn
					_ = finalConn
					if alEqual(from, wpid) {
						if (!(finalConn == nil)) {
							send(wpid, TlsStreamFinishAck{})
						}
						tlsWriterReap(wpid)
						return hrec(
							map[any]any{
								alSym(":streamed"): true,
								alSym(":keep-alive"): alAnd(ok, func() any { return alGet(st, alSym(":keep-alive")) }),
								alSym(":ok"): ok,
								alSym(":tls-conn"): finalConn,
								alSym(":tls-reaped"): true,
							},
						)
					}
				}
				if (alIsPair(__xar_m) &&
					(alHead(__xar_m) == alSym("down")) &&
					(alIsPair(alTail(__xar_m)) &&
						(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
					p := alHead(alTail(__xar_m))
					_ = p
					if alEqual(p, wpid) {
						return hrec(
							map[any]any{
								alSym(":streamed"): true,
								alSym(":keep-alive"): nil,
								alSym(":ok"): nil,
								alSym(":tls-conn"): nil,
							},
						)
					}
				}
				if __xar_v, ok := __xar_m.(TlsStreamGone); ok {
					w := __xar_v.Writer
					_ = w
					if alEqual(w, wpid) {
						return hrec(
							map[any]any{
								alSym(":streamed"): true,
								alSym(":keep-alive"): nil,
								alSym(":ok"): nil,
								alSym(":tls-conn"): nil,
							},
						)
					}
				}
				panic("non-exhaustive")
			}
		} else if (!(alTruthy(alGet(st, alSym(":ok"))))) {
			var proxy AlPid[TlsStreamAns] = spawn(
				func() any {
					return tlsStreamProxyFinish(wpid, me, 0, true)
				},
				nil,
			)
			_m := monitor(proxy)
			__xar_msg := alRecv() // recv-match
			if __xar_v, ok := __xar_msg.(TlsStreamProxyFinish); ok {
				from := __xar_v.From
				_ = from
				_ok_2 := __xar_v.Ok
				_ = _ok_2
				_fc := __xar_v.Conn
				_ = _fc
				if alEqual(from, proxy) {
					tlsProxyReap(proxy)
					return hrec(
						map[any]any{
							alSym(":streamed"): true,
							alSym(":keep-alive"): nil,
							alSym(":ok"): nil,
							alSym(":tls-conn"): nil,
						},
					)
				}
			}
			if (alIsPair(__xar_msg) &&
				(alHead(__xar_msg) == alSym("down")) &&
				(alIsPair(alTail(__xar_msg)) &&
					(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
				p := alHead(alTail(__xar_msg))
				_ = p
				if alEqual(p, proxy) {
					return hrec(
						map[any]any{
							alSym(":streamed"): true,
							alSym(":keep-alive"): nil,
							alSym(":ok"): nil,
							alSym(":tls-conn"): nil,
						},
					)
				}
			}
			panic("non-exhaustive")
		} else {
			waitMs := func() any { if (tmo > 0) { return tmo }; return 15000 }()
			var proxy AlPid[TlsStreamAns] = spawn(
				func() any {
					return tlsStreamProxyFinish(wpid, me, waitMs, nil)
				},
				nil,
			)
			_m := monitor(proxy)
			send(
				wpid,
				TlsStreamFinish{ReplyTo: proxy, Wire: func() any { if (alTruthy(alGet(st, alSym(":no-body"))) || alTruthy(alGet(st, alSym(":raw")))) { return "" }; return "0\r\n\r\n" }()},
			)
			__xar_msg := alRecv() // recv-match
			if __xar_v, ok := __xar_msg.(TlsStreamProxyFinish); ok {
				from := __xar_v.From
				_ = from
				ok := __xar_v.Ok
				_ = ok
				finalConn := __xar_v.Conn
				_ = finalConn
				if alEqual(from, proxy) {
					tlsProxyReap(proxy)
					return hrec(
						map[any]any{
							alSym(":streamed"): true,
							alSym(":keep-alive"): alAnd(ok, func() any { return alGet(st, alSym(":keep-alive")) }),
							alSym(":ok"): ok,
							alSym(":tls-conn"): finalConn,
							alSym(":tls-reaped"): nil,
						},
					)
				}
			}
			if (alIsPair(__xar_msg) &&
				(alHead(__xar_msg) == alSym("down")) &&
				(alIsPair(alTail(__xar_msg)) &&
					(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
				p := alHead(alTail(__xar_msg))
				_ = p
				if alEqual(p, proxy) {
					return hrec(
						map[any]any{
							alSym(":streamed"): true,
							alSym(":keep-alive"): nil,
							alSym(":ok"): nil,
							alSym(":tls-conn"): nil,
						},
					)
				}
			}
			panic("non-exhaustive")
		}
	} else if (!(alTruthy(alGet(st, alSym(":ok"))))) {
		return hrec(map[any]any{alSym(":streamed"): true, alSym(":keep-alive"): nil, alSym(":ok"): nil})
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
		name := trimOws(alStr(k0))
		n := alLen(name)
		drop := alOr(
			alAnd((n == 14), func() any { return eqCiSliceP(name, 0, 14, "content-length") }),
			func() any {
				return alOr(
					alAnd((n == 17), func() any { return eqCiSliceP(name, 0, 17, "transfer-encoding") }),
					func() any {
						return alAnd((n == 10), func() any { return eqCiSliceP(name, 0, 10, "connection") })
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
		return copyStrHeaders(hdrs, alTail(keys), alPut(acc, alStr(k0), alStr(alGet(hdrs, k0))))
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
		return alCons(exact, reverse(dynamic))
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

// Request result carries a cursor into the unread buffer and whether the complete head can be reused.
type TcpReq[V any] = []any

// Reports a framing failure without retaining the rejected input.
// local
func tcpReqError[V any](tag AlSym, detail string) TcpReq[V] {
	return []any{tag, detail, nil, "", 0, nil}
}

// Resolves framing before reading a request body. An empty field still counts as present.
// local
// !caps: !io
func readTcpRequestBody(fd int64, rest string, te *string, cl *string, maxBody int64, timeoutMs int64) RdRes {
	if ((!(te == nil)) && (!(cl == nil))) {
		return []any{alSym("bad-request"), "conflicting transfer-encoding and content-length", ""}
	} else if (!(te == nil)) {
		if alEqual(asciiLower(trimOws(te)), "chunked") {
			return readChunkedLoop(fd, rest, maxBody, timeoutMs, 0, nil)
		} else {
			return []any{alSym("bad-request"), "unsupported transfer-encoding", ""}
		}
	} else if (!(cl == nil)) {
		size := parseNonnegInt(cl)
		if (size < 0) {
			return []any{alSym("bad-request"), "invalid content-length", ""}
		} else if (size > maxBody) {
			return []any{alSym("body-too-large"), "body too large", ""}
		} else {
			return readExactBody(fd, rest, size, timeoutMs)
		}
	} else {
		return []any{alSym("ok"), "", rest}
	}
}

// Validates a delimited head and copies the unread suffix only for a framed body.
// local
// !caps: !io
func parseTcpRequest[V any](fd int64, raw string, base int64, end int64, rdTmo int64, cfg map[AlSym]int64) TcpReq[V] {
	rlineEnd := stringFind(raw, "\r\n", base)
	rl := parseRequestLineRange(raw, base, rlineEnd)
	headers := func() any { if alEq(alAt(rl, 0), alSym("ok")) { return parseHeadersLoop(raw, alWrap((rlineEnd + 2)), end, map[any]any{}, map[any]any{}, 0, true) }; return nil }()
	if (!(alEq(alAt(rl, 0), alSym("ok")))) {
		return tcpReqError(alSym("bad-request"), alAt(rl, 1))
	} else if (headers == nil) {
		return tcpReqError(alSym("bad-request"), "invalid header field")
	} else if (!(alTruthy(requestHostOkP(alAt(rl, 4), alAt(rl, 1), alAt(rl, 2), headers)))) {
		return tcpReqError(alSym("bad-request"), "missing or invalid Host")
	} else {
		method := alAt(rl, 1)
		version := alAt(rl, 4)
		te := alGet(headers, "transfer-encoding")
		hasTe := (!(te == nil))
		ka := func() any { if (alTruthy(hasTe) && alEqual(version, "HTTP/1.0")) { return nil }; return shouldKeepAliveP(version, headers) }()
		cl := alGet(headers, "content-length")
		framed := alOr(hasTe, func() any { return (!(cl == nil)) })
		next := alWrap((end + 4))
		br := func() any {
			if alTruthy(framed) {
				return readTcpRequestBody(
					fd,
					afterHeader(raw, end),
					te,
					cl,
					alGet(cfg, alSym(":max-body-bytes")),
					rdTmo,
				)
			} else {
				return nil
			}
		}()
		if ((!(br == nil)) && (!(alEq(alAt(br, 0), alSym("ok"))))) {
			return tcpReqError(
				func() any { if alEq(alAt(br, 0), alSym("body-too-large")) { return alSym("body-too-large") }; return alSym("bad-request") }(),
				alAt(br, 1),
			)
		} else {
			return []any{
				alSym("ok"),
				"",
				hrec(
					map[any]any{
						alSym(":method"): method,
						alSym(":path"): alAt(rl, 2),
						alSym(":query"): alAt(rl, 3),
						alSym(":version"): version,
						alSym(":headers"): headers,
						alSym(":body"): func() any { if (br == nil) { return "" }; return alAt(br, 1) }(),
						alSym(":fd"): fd,
						alSym(":keep-alive"): ka,
						alSym(":write-timeout-ms"): alGet(cfg, alSym(":write-timeout-ms")),
					},
				),
				func() any { if (br == nil) { return raw }; return alAt(br, 2) }(),
				func() any { if (br == nil) { return next }; return 0 }(),
				alAnd(
					(!alTruthy(framed)),
					func() any {
						return alAnd(
							ka,
							func() any {
								return ((base == 0) &&
									(next <= 256) &&
									(next == alLen(raw)) &&
									alEqual(version, "HTTP/1.1") &&
									(alEqual(method, "GET") || alEqual(method, "HEAD")))
							},
						)
					},
				),
			}
		}
	}
}

// Delimits the current request and dispatches it to the strict parser without copying the head.
// local
// !caps: !io
func readHttpRequest[V any](fd int64, buf string, start int64, cfg map[AlSym]int64) TcpReq[V] {
	rdTmo := alGet(cfg, alSym(":read-timeout-ms"))
	hr := readHeaderRange(fd, buf, start, alGet(cfg, alSym(":max-header-bytes")), rdTmo, start)
	if alEq(alAt(hr, 0), alSym("ok")) {
		return parseTcpRequest(fd, alAt(hr, 1), alAt(hr, 3), alAt(hr, 2), rdTmo, cfg)
	} else {
		return tcpReqError(alAt(hr, 0), alAt(hr, 1))
	}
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
			return alAnd(writeHttpWire(fd, wire, wrTmo), func() any { return ka })
		} else {
			keep := alAnd(
				ka,
				func() any {
					return ((!alTruthy(statusInterimP(status))) && (!alTruthy(respClosesConnP(resp))))
				},
			)
			return alAnd(writeHttpResponse(fd, resp, keep, wrTmo, headP), func() any { return keep })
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
			wrTmo := alGet(cfg, alSym(":write-timeout-ms"))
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
			wrTmo := alGet(cfg, alSym(":write-timeout-ms"))
			headP := alEqual(alGet(req, alSym(":method")), "HEAD")
			if (!(alTruthy(serveTcpRequest(fd, handler, req, ka, headP, wrTmo)))) {
				return alSym("done")
			} else if alTruthy(alAt(rr, 5)) {
				lim := alWrap((alGet(cfg, alSym(":max-header-bytes")) + 4))
				return connServeRepeated(
					fd,
					handler,
					cfg,
					alWrap((remReqs - 1)),
					nextBuf,
					req,
					headP,
					func() any { if (lim < 4096) { return lim }; return 4096 }(),
					alGet(cfg, alSym(":read-timeout-ms")),
					wrTmo,
					emptyWireCache(),
				)
			} else {
				return connServeLoop(fd, nextBuf, nextStart, handler, cfg, alWrap((remReqs - 1)))
			}
		}
	}
}

// Per-connection green actor: serves requests, closes fd cleanly, and notifies reaper before exiting.
// local
// !caps: (!io !actors !e)
func connActor[V any, W any](fd int64, handler func(map[AlSym]V) map[AlSym]W, cfg map[AlSym]int64, reaper AlPid[HttpReaperMsg]) AlSym {
	connServeLoop(fd, "", 0, handler, cfg, alGet(cfg, alSym(":max-keep-alive-requests")))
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
		cfd := alGet(active, cpid)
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
// exits and stream writers are tracked as usual. Other requests are set aside for reaper-drain-finish.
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
					cfd := alGet(active, cpid)
					if ((!(alEq(nth(2, msg), alSym("normal")))) && (cfd >= 0)) {
						net.acrTcpClose(cfd)
					}
					return reaperDrain(alDel(active, cpid), pending, acked, deadlineNs, held)
				} else {
					return reaperDrain(active, pending, acked, deadlineNs, held)
				}
			} else if (pairp(msg) && alEq(alHead(msg), alSym("track-writer"))) {
				wpid := nth(1, msg)
				monitor(wpid)
				return reaperDrain(alPut(active, wpid, -1), pending, acked, deadlineNs, held)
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
				net.acrTcpClose(alGet(active, cpid))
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
	return alGet(h, alSym(":port"))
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

// Parses one complete HTTP/1.1 request over TLS 1.3, returning #('ok "" req next-buf conn1)
// or #(err-tag detail nil "" conn1). Enforces identical strict RFC 9112 validation as plain HTTP.
// local
// !caps: !io
func tlsReadHttpRequest[V any](conn tls.Tlsconnection, buf string, cfg map[AlSym]int64) []any {
	maxHdr := alGet(cfg, alSym(":max-header-bytes"))
	maxBody := alGet(cfg, alSym(":max-body-bytes"))
	rdTmo := alGet(cfg, alSym(":read-timeout-ms"))
	wrTmo := alGet(cfg, alSym(":write-timeout-ms"))
	__xar_m := tlsReadHeaderBlock(conn, buf, maxHdr, rdTmo, 0)
	if __xar_v, ok := __xar_m.(TlsHdrErr); ok {
		c1 := __xar_v.Conn
		_ = c1
		tag := __xar_v.Tag
		_ = tag
		detail := __xar_v.Detail
		_ = detail
		return []any{tag, detail, nil, "", c1}
	}
	if __xar_v, ok := __xar_m.(TlsHdrOk); ok {
		c1 := __xar_v.Conn
		_ = c1
		hdrBlock := __xar_v.Block
		_ = hdrBlock
		rest0 := __xar_v.Rest
		_ = rest0
		hblen := alLen(hdrBlock)
		firstCrlf := stringFind(hdrBlock, "\r\n", 0)
		rlineEnd := func() any { if (firstCrlf >= 0) { return firstCrlf }; return hblen }()
		hdrStart := func() any { if (firstCrlf >= 0) { return alWrap((firstCrlf + 2)) }; return hblen }()
		rl := func() any { if alTruthy(headFramingOkP(hdrBlock)) { return parseRequestLineRange(hdrBlock, 0, rlineEnd) }; return []any{alSym("err"), "invalid header framing", "", "", ""} }()
		headers := func() any { if alEq(alAt(rl, 0), alSym("ok")) { return parseHeadersLoop(hdrBlock, hdrStart, hblen, map[any]any{}, map[any]any{}, 0, true) }; return nil }()
		if (!(alEq(alAt(rl, 0), alSym("ok")))) {
			return []any{alSym("bad-request"), alAt(rl, 1), nil, "", c1}
		} else if (headers == nil) {
			return []any{alSym("bad-request"), "invalid header field", nil, "", c1}
		} else if (!(alTruthy(requestHostOkP(alAt(rl, 4), alAt(rl, 1), alAt(rl, 2), headers)))) {
			return []any{alSym("bad-request"), "missing or invalid Host", nil, "", c1}
		} else {
			method := alAt(rl, 1)
			path := alAt(rl, 2)
			query := alAt(rl, 3)
			version := alAt(rl, 4)
			hasTe := alHas(headers, "transfer-encoding")
			ka := func() any { if (alTruthy(hasTe) && alEqual(version, "HTTP/1.0")) { return nil }; return shouldKeepAliveP(version, headers) }()
			te := func() any { if alTruthy(hasTe) { return alGet(headers, "transfer-encoding") }; return "" }()
			hasCl := alHas(headers, "content-length")
			if (alTruthy(hasTe) && alTruthy(hasCl)) {
				return []any{alSym("bad-request"), "conflicting transfer-encoding and content-length", nil, "", c1}
			} else if alTruthy(hasTe) {
				if (!(alEqual(asciiLower(trimOws(te)), "chunked"))) {
					return []any{alSym("bad-request"), "unsupported transfer-encoding", nil, "", c1}
				} else {
					__xar_m_2 := tlsReadChunkedLoop(c1, rest0, maxBody, rdTmo, 0, nil)
					if __xar_v_2, ok := __xar_m_2.(TlsBufTooLarge); ok {
						c2 := __xar_v_2.Conn
						_ = c2
						msg := __xar_v_2.Detail
						_ = msg
						return []any{alSym("body-too-large"), msg, nil, "", c2}
					}
					if __xar_v_2, ok := __xar_m_2.(TlsBufErr); ok {
						c2 := __xar_v_2.Conn
						_ = c2
						msg := __xar_v_2.Detail
						_ = msg
						return []any{alSym("bad-request"), msg, nil, "", c2}
					}
					if __xar_v_2, ok := __xar_m_2.(TlsBufOk); ok {
						c2 := __xar_v_2.Conn
						_ = c2
						body := __xar_v_2.Data
						_ = body
						rest1 := __xar_v_2.Rest
						_ = rest1
						return []any{
							alSym("ok"),
							"",
							hrec(
								map[any]any{
									alSym(":method"): method,
									alSym(":path"): path,
									alSym(":query"): query,
									alSym(":version"): version,
									alSym(":headers"): headers,
									alSym(":body"): body,
									alSym(":fd"): -1,
									alSym(":tls-conn"): c2,
									alSym(":keep-alive"): ka,
									alSym(":write-timeout-ms"): wrTmo,
								},
							),
							rest1,
							c2,
						}
					}
					panic("non-exhaustive")
				}
			} else if alTruthy(hasCl) {
				cl := parseNonnegInt(alGet(headers, "content-length"))
				if (cl < 0) {
					return []any{alSym("bad-request"), "invalid content-length", nil, "", c1}
				} else if (cl > maxBody) {
					return []any{alSym("body-too-large"), "body too large", nil, "", c1}
				} else {
					__xar_m_2 := tlsReadExactBody(c1, rest0, cl, rdTmo)
					if __xar_v_2, ok := __xar_m_2.(TlsBufTooLarge); ok {
						c2 := __xar_v_2.Conn
						_ = c2
						msg := __xar_v_2.Detail
						_ = msg
						return []any{alSym("body-too-large"), msg, nil, "", c2}
					}
					if __xar_v_2, ok := __xar_m_2.(TlsBufErr); ok {
						c2 := __xar_v_2.Conn
						_ = c2
						msg := __xar_v_2.Detail
						_ = msg
						return []any{alSym("bad-request"), msg, nil, "", c2}
					}
					if __xar_v_2, ok := __xar_m_2.(TlsBufOk); ok {
						c2 := __xar_v_2.Conn
						_ = c2
						body := __xar_v_2.Data
						_ = body
						rest1 := __xar_v_2.Rest
						_ = rest1
						return []any{
							alSym("ok"),
							"",
							hrec(
								map[any]any{
									alSym(":method"): method,
									alSym(":path"): path,
									alSym(":query"): query,
									alSym(":version"): version,
									alSym(":headers"): headers,
									alSym(":body"): body,
									alSym(":fd"): -1,
									alSym(":tls-conn"): c2,
									alSym(":keep-alive"): ka,
									alSym(":write-timeout-ms"): wrTmo,
								},
							),
							rest1,
							c2,
						}
					}
					panic("non-exhaustive")
				}
			} else {
				return []any{
					alSym("ok"),
					"",
					hrec(
						map[any]any{
							alSym(":method"): method,
							alSym(":path"): path,
							alSym(":query"): query,
							alSym(":version"): version,
							alSym(":headers"): headers,
							alSym(":body"): "",
							alSym(":fd"): -1,
							alSym(":tls-conn"): c1,
							alSym(":keep-alive"): ka,
							alSym(":write-timeout-ms"): wrTmo,
						},
					),
					rest0,
					c1,
				}
			}
		}
	}
	panic("non-exhaustive")
}

// Drain every TlsStreamTaken marker acr-http-stream-start left in this actor's mailbox, returning the
// most recent stream writer that took over the connection's TLS state (nil when none did). The serve
// loop's own TLSConnection is stale from that moment on: reusing it would repeat an AES-GCM nonce.
// local
// !caps: !actors
func tlsDrainTaken(last *AlPid[TlsStreamCmd]) *AlPid[TlsStreamCmd] {
	w := func() any {
		__xar_msg := alRecvTimeout(0) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(TlsStreamTaken); ok {
				wpid := __xar_v.Writer
				_ = wpid
				return wpid
			}
			return nil
		}
	}()
	if (w == nil) {
		return last
	} else {
		return tlsDrainTaken(w)
	}
}

// Serves sequential HTTP/1.1 keep-alive requests over one accepted TLS 1.3 connection.
// Returns the latest usable TLSConnection for authenticated close_notify, or nil if already closed.
// local
// !caps: (!io !actors !e)
func httpsConnServeLoop[V any, W any](conn tls.Tlsconnection, buf string, handler func(map[AlSym]V) map[AlSym]W, cfg map[AlSym]int64, remReqs int64, reaper AlPid[HttpsReaperMsg]) *tls.Tlsconnection {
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
			req1 := func() any { if (0 == 1) { return alSym("req") }; return req0 }()
			nextBuf := alAt(rr, 3)
			ka := alAnd(alGet(req1, alSym(":keep-alive")), func() any { return (remReqs > 1) })
			req2 := func() any { if alEq(alGet(req1, alSym(":keep-alive")), ka) { return req1 }; return alPut(req1, alSym(":keep-alive"), ka) }()
			req := alPut(alPut(req2, alSym(":tls-reaper"), reaper), alSym(":tls-owner"), self())
			headP := alEqual(alGet(req, alSym(":method")), "HEAD")
			resp := func() any { if (0 == 1) { return alSym("resp") }; return handler(req) }()
			taken := tlsDrainTaken(nil)
			if (mapp(resp) && alTruthy(alGet(resp, alSym(":streamed")))) {
				c2 := func() any { if alHas(resp, alSym(":tls-conn")) { return alGet(resp, alSym(":tls-conn")) }; return nil }()
				if (alTruthy(ka) && alTruthy(alGet(resp, alSym(":keep-alive"))) && (!(c2 == nil))) {
					if ((!(taken == nil)) &&
						(!(alHas(resp, alSym(":tls-reaped")) && alTruthy(alGet(resp, alSym(":tls-reaped")))))) {
						tlsWriterReap(taken)
					}
					return httpsConnServeLoop(c2, nextBuf, handler, cfg, alWrap((remReqs - 1)), reaper)
				} else if (!(c2 == nil)) {
					return c2
				} else {
					if (!(taken == nil)) {
						send(taken, TlsStreamCancel{})
					}
					return nil
				}
			} else if (!(taken == nil)) {
				send(taken, TlsStreamCancel{})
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
					return httpsConnServeLoop(c2, nextBuf, handler, cfg, alWrap((remReqs - 1)), reaper)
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
// keep-alive requests, sends close_notify, and notifies the reaper.
// local
// !caps: (!io !fs-ro !actors !e)
func httpsConnActor[V any, W any](cfd int64, certDer string, privSeed string, handler func(map[AlSym]V) map[AlSym]W, cfg map[AlSym]int64, reaper AlPid[HttpsReaperMsg]) AlSym {
	conn := tls.acrTlsAcceptFd(cfd, certDer, privSeed, alGet(cfg, alSym(":handshake-timeout-ms")))
	if (conn == nil) {
		net.acrTcpClose(cfd)
		send(reaper, alCons(alSym("closed"), alCons(self(), nil)))
		return alSym("bad-handshake")
	} else {
		finalConn := httpsConnServeLoop(
			conn,
			"",
			handler,
			cfg,
			alGet(cfg, alSym(":max-keep-alive-requests")),
			reaper,
		)
		if (!(finalConn == nil)) {
			tls.acrTlsClose(finalConn)
		} else {
			net.acrTcpClose(cfd)
		}
		send(reaper, alCons(alSym("closed"), alCons(self(), nil)))
		return alSym("ok")
	}
}

// Wait for 'down from every killed HTTPS connection actor (or deadline), closing any late accepted sockets.
// local
// !caps: (!io !actors)
func httpsReaperAwaitDowns(active map[AlPid[HttpsTracked]]int64, deadlineNs int64) bool {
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

// Connection spawner & crash-cleanup reaper for HTTPS connections.
// Tracks only raw TCP fds (never stale TLSConnection seq state) so crash/stop cleanup cannot reuse an AEAD nonce.
// local
// !caps: (!io !fs-ro !actors !e)
func httpsReaperLoop[V any, W any](certDer string, privSeed string, handler func(map[AlSym]V) map[AlSym]W, cfg map[AlSym]int64, reaperSelf AlPid[HttpsReaperMsg], active map[AlPid[HttpsTracked]]int64) AlSym {
	msg := recv()
	if (pairp(msg) && alEq(alHead(msg), alSym("accept-fd"))) {
		cfd := nth(1, msg)
		cpid := spawn(
			func() any {
				return httpsConnActor(cfd, certDer, privSeed, handler, cfg, reaperSelf)
			},
			nil,
		)
		monitor(cpid)
		return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, alPut(active, cpid, cfd))
	} else if (pairp(msg) && alEq(alHead(msg), alSym("track-writer"))) {
		wpid := nth(1, msg)
		monitor(wpid)
		return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, alPut(active, wpid, -1))
	} else if (pairp(msg) && alEq(alHead(msg), alSym("closed"))) {
		cpid := nth(1, msg)
		nextActive := func() any { if alHas(active, cpid) { return alDel(active, cpid) }; return active }()
		return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, nextActive)
	} else if (pairp(msg) && alEq(alHead(msg), alSym("down"))) {
		cpid := nth(1, msg)
		reason := nth(2, msg)
		if alHas(active, cpid) {
			cfd := alGet(active, cpid)
			if ((!(alEq(reason, alSym("normal")))) && (cfd >= 0)) {
				net.acrTcpClose(cfd)
			}
			return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, alDel(active, cpid))
		} else {
			return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, active)
		}
	} else if (pairp(msg) && alEq(alHead(msg), alSym("drain"))) {
		nextActive := reaperDrain(active, nth(1, msg), nil, (sysTimeNs() + 3000000000), nil)
		send(nth(2, msg), []any{alSym("reaper-drained"), reaperSelf})
		return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, nextActive)
	} else if (pairp(msg) && alEq(alHead(msg), alSym("stop"))) {
		reaperKillAll(active, mapKeys(active))
		httpsReaperAwaitDowns(active, (sysTimeNs() + 2000000000))
		send(nth(1, msg), []any{alSym("reaper-stopped"), reaperSelf})
		return alSym("stopped")
	} else {
		return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, active)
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
		reaper := spawn(
			func() any {
				return httpsReaperLoop(certDer, privSeed, handler, cfg, self(), map[any]any{})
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

// Formats a validated HTTP/1.1 request wire message with sanitized headers, Host, Connection, and Content-Length.
// Suppresses Content-Length when Transfer-Encoding is already supplied.
// local
func formatHttpRequestWire[K any, U any](host string, port int64, method string, reqPath string, headers *map[K]U, body string, keepAlive bool) string {
	hdrs := func() any { if mapp(headers) { return headers }; return map[any]any{} }()
	reqBody := func() any { if stringp(body) { return body }; return "" }()
	reqLine := alCat(method, " ", reqPath, " HTTP/1.1\r\n")
	ft := formatHeadersTracked(hdrs, mapKeys(hdrs), []any{reqLine}, nil, nil, nil, nil, true, nil)
	h1 := alAt(ft, 0)
	hasCl := alAt(ft, 1)
	hasConn := alAt(ft, 2)
	hasTe := alAt(ft, 3)
	hasHost := alAt(ft, 4)
	h2 := func() any { if alTruthy(hasHost) { return h1 }; return alCons(alCat("Host: ", host, ":", alStr(port), "\r\n"), h1) }()
	h3 := func() any { if alTruthy(hasConn) { return h2 }; return alCons(func() any { if alTruthy(keepAlive) { return "Connection: keep-alive\r\n" }; return "Connection: close\r\n" }(), h2) }()
	h4 := func() any {
		if (alTruthy(hasCl) ||
			alTruthy(hasTe) ||
			((alLen(reqBody) == 0) && (alEqual(method, "GET") || alEqual(method, "HEAD")))) {
			return h3
		} else {
			return alCons(alCat("Content-Length: ", alStr(alLen(reqBody)), "\r\n"), h3)
		}
	}()
	parts := func() any { if (alLen(reqBody) > 0) { return alCons(reqBody, alCons("\r\n", h4)) }; return alCons("\r\n", h4) }()
	return bytesConcat(reverse(parts))
}

// Reads and parses an HTTP/1.1 response from connected socket fd, skipping bounded 1xx interim
// responses (other than 101 Switching Protocols) per RFC 9110/9112 before parsing the final response.
// local
// !caps: !io
func readHttpResponseLoop[V any](fd int64, buf string, method string, timeoutMs int64, rem1xx int64) struct{ Head *map[AlSym]V; Tail bool } {
	hr := readHeaderBlock(fd, buf, 65536, timeoutMs, 0)
	if (!(alEq(alAt(hr, 0), alSym("ok")))) {
		return alCons(nil, nil)
	} else {
		hdrBlock := alAt(hr, 1)
		rest0 := alAt(hr, 2)
		hblen := alLen(hdrBlock)
		firstCrlf := stringFind(hdrBlock, "\r\n", 0)
		sline := func() any { if (firstCrlf >= 0) { return alSub(hdrBlock, 0, firstCrlf) }; return hdrBlock }()
		hdrStart := func() any { if (firstCrlf >= 0) { return alWrap((firstCrlf + 2)) }; return hblen }()
		sl := parseStatusLine(sline)
		if (!(alEq(alAt(sl, 0), alSym("ok")))) {
			return alCons(nil, nil)
		} else {
			version := alAt(sl, 1)
			status := alAt(sl, 2)
			reason := alAt(sl, 3)
			headers0 := parseHeadersLoop(hdrBlock, hdrStart, hblen, map[any]any{}, map[any]any{}, 0, nil)
			headers := func() any { if (headers0 == nil) { return map[any]any{} }; return headers0 }()
			hasTe := alHas(headers, "transfer-encoding")
			te := func() any { if alTruthy(hasTe) { return alGet(headers, "transfer-encoding") }; return "" }()
			hasCl := alHas(headers, "content-length")
			isInterim := ((status >= 100) && (status < 200) && (!(status == 101)))
			upgrade := ((status == 101) || (alEqual(method, "CONNECT") && (status >= 200) && (status < 300)))
			noBody := alOr(
				upgrade,
				func() any {
					return (alEqual(method, "HEAD") || (status == 204) || (status == 304))
				},
			)
			if alTruthy(isInterim) {
				if (rem1xx <= 0) {
					return alCons(nil, nil)
				} else {
					return readHttpResponseLoop(fd, rest0, method, timeoutMs, alWrap((rem1xx - 1)))
				}
			} else if (headers0 == nil) {
				return alCons(nil, nil)
			} else if alTruthy(noBody) {
				return alCons(hrec(
					map[any]any{
						alSym(":status"): status,
						alSym(":reason"): reason,
						alSym(":version"): version,
						alSym(":headers"): headers,
						alSym(":body"): "",
					},
				), nil)
			} else if (alTruthy(hasTe) && alTruthy(hasCl)) {
				return alCons(nil, nil)
			} else {
				cl := func() any { if alTruthy(hasCl) { return parseNonnegInt(alGet(headers, "content-length")) }; return -1 }()
				br := func() any {
					if alTruthy(hasTe) {
						if alEqual(asciiLower(trimOws(te)), "chunked") {
							return readChunkedLoop(fd, rest0, 16777216, timeoutMs, 0, nil)
						} else {
							return []any{alSym("err"), "unsupported transfer encoding", ""}
						}
					} else if alTruthy(hasCl) {
						if ((cl >= 0) && (cl <= 16777216)) {
							return readExactBody(fd, rest0, cl, timeoutMs)
						} else {
							return []any{alSym("err"), "invalid content length", ""}
						}
					} else if (alLen(rest0) > 0) {
						return readUntilEofLoop(fd, 16777216, timeoutMs, alLen(rest0), []any{rest0})
					} else {
						return readUntilEofLoop(fd, 16777216, timeoutMs, 0, nil)
					}
				}()
				if (!(alEq(alAt(br, 0), alSym("ok")))) {
					return alCons(nil, nil)
				} else {
					return alCons(hrec(
						map[any]any{
							alSym(":status"): status,
							alSym(":reason"): reason,
							alSym(":version"): version,
							alSym(":headers"): headers,
							alSym(":body"): alAt(br, 1),
						},
					), alAnd(
						alOr(hasTe, func() any { return hasCl }),
						func() any {
							return alAnd(
								(alLen(alAt(br, 2)) == 0),
								func() any {
									return alAnd(
										(!(alTruthy(hasTe) && alEqual(version, "HTTP/1.0"))),
										func() any {
											return shouldKeepAliveP(version, headers)
										},
									)
								},
							)
						},
					))
				}
			}
		}
	}
}

// Reads and parses an HTTP/1.1 response from connected socket fd, returning response map or nil.
// local
// !caps: !io
func readHttpResponse[V any](fd int64, method string, timeoutMs int64) *map[AlSym]V {
	return alHead(readHttpResponseLoop(fd, "", method, timeoutMs, 16))
}

// Validates the request target and performs the request for acr-http-request, returning the response or nil.
// local
// !caps: !io
func httpRequestImpl[K any, U any, V any](host string, port int64, method string, path string, headers *map[K]U, body string, timeoutMs int64) *map[AlSym]V {
	reqPath := func() any { if (stringp(path) && (alLen(path) > 0)) { return path }; return "/" }()
	if (!(stringp(method) &&
		alTruthy(tokenRangeP(method, 0, alLen(method))) &&
		alTruthy(wireAtomP(reqPath)) &&
		alTruthy(wireAtomP(host)))) {
		return nil
	} else {
		return acrHttpSendRequest(host, port, method, reqPath, headers, body, timeoutMs)
	}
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

// Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request.
// local
// !caps: !io
func acrHttpSendRequest[K any, U any, V any](host string, port int64, method string, reqPath string, headers *map[K]U, body string, timeoutMs int64) *map[AlSym]V {
	fd := net.acrTcpConnectOpt(host, port, timeoutMs)
	if (fd == nil) {
		return nil
	} else {
		wire := formatHttpRequestWire(host, port, method, reqPath, headers, body, nil)
		nw := net.acrTcpWriteOpt(fd, wire, timeoutMs)
		if ((nw == nil) || (!(nw == alLen(wire)))) {
			net.acrTcpClose(fd)
			return nil
		} else {
			resp := readHttpResponse(fd, method, timeoutMs)
			net.acrTcpClose(fd)
			return resp
		}
	}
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

// Reads and parses an HTTP/1.1 response over TLS 1.3, skipping bounded 1xx interim responses
// (other than 101 Switching Protocols) per RFC 9110/9112. Returns #('ok resp-map next-buf conn1)
// or #('err nil "" conn1).
// local
// !caps: !io
func tlsReadHttpResponseLoop[V any](conn tls.Tlsconnection, buf string, method string, timeoutMs int64, rem1xx int64) []any {
	__xar_m := tlsReadHeaderBlock(conn, buf, 65536, timeoutMs, 0)
	if __xar_v, ok := __xar_m.(TlsHdrErr); ok {
		c1 := __xar_v.Conn
		_ = c1
		return []any{alSym("err"), nil, "", c1}
	}
	if __xar_v, ok := __xar_m.(TlsHdrOk); ok {
		c1 := __xar_v.Conn
		_ = c1
		hdrBlock := __xar_v.Block
		_ = hdrBlock
		rest0 := __xar_v.Rest
		_ = rest0
		hblen := alLen(hdrBlock)
		firstCrlf := stringFind(hdrBlock, "\r\n", 0)
		sline := func() any { if (firstCrlf >= 0) { return alSub(hdrBlock, 0, firstCrlf) }; return hdrBlock }()
		hdrStart := func() any { if (firstCrlf >= 0) { return alWrap((firstCrlf + 2)) }; return hblen }()
		sl := parseStatusLine(sline)
		if (!(alEq(alAt(sl, 0), alSym("ok")))) {
			return []any{alSym("err"), nil, "", c1}
		} else {
			version := alAt(sl, 1)
			status := alAt(sl, 2)
			reason := alAt(sl, 3)
			headers0 := parseHeadersLoop(hdrBlock, hdrStart, hblen, map[any]any{}, map[any]any{}, 0, nil)
			headers := func() any { if (headers0 == nil) { return map[any]any{} }; return headers0 }()
			hasTe := alHas(headers, "transfer-encoding")
			te := func() any { if alTruthy(hasTe) { return alGet(headers, "transfer-encoding") }; return "" }()
			hasCl := alHas(headers, "content-length")
			isInterim := ((status >= 100) && (status < 200) && (!(status == 101)))
			noBody := (alEqual(method, "HEAD") || (status == 101) || (status == 204) || (status == 304))
			if alTruthy(isInterim) {
				if (rem1xx <= 0) {
					return []any{alSym("err"), nil, "", c1}
				} else {
					return tlsReadHttpResponseLoop(c1, rest0, method, timeoutMs, alWrap((rem1xx - 1)))
				}
			} else if alTruthy(noBody) {
				return []any{
					alSym("ok"),
					hrec(
						map[any]any{
							alSym(":status"): status,
							alSym(":reason"): reason,
							alSym(":version"): version,
							alSym(":headers"): headers,
							alSym(":body"): "",
						},
					),
					rest0,
					c1,
				}
			} else if (alTruthy(hasTe) && alTruthy(hasCl)) {
				return []any{alSym("err"), nil, "", c1}
			} else if alTruthy(hasTe) {
				if (!(alEqual(asciiLower(trimOws(te)), "chunked"))) {
					return []any{alSym("err"), nil, "", c1}
				} else {
					__xar_m_2 := tlsReadChunkedLoop(c1, rest0, 16777216, timeoutMs, 0, nil)
					if __xar_v_2, ok := __xar_m_2.(TlsBufErr); ok {
						c2 := __xar_v_2.Conn
						_ = c2
						return []any{alSym("err"), nil, "", c2}
					}
					if __xar_v_2, ok := __xar_m_2.(TlsBufTooLarge); ok {
						c2 := __xar_v_2.Conn
						_ = c2
						return []any{alSym("err"), nil, "", c2}
					}
					if __xar_v_2, ok := __xar_m_2.(TlsBufOk); ok {
						c2 := __xar_v_2.Conn
						_ = c2
						body := __xar_v_2.Data
						_ = body
						rest1 := __xar_v_2.Rest
						_ = rest1
						return []any{
							alSym("ok"),
							hrec(
								map[any]any{
									alSym(":status"): status,
									alSym(":reason"): reason,
									alSym(":version"): version,
									alSym(":headers"): headers,
									alSym(":body"): body,
								},
							),
							rest1,
							c2,
						}
					}
					panic("non-exhaustive")
				}
			} else if alTruthy(hasCl) {
				cl := parseNonnegInt(alGet(headers, "content-length"))
				if ((cl < 0) || (cl > 16777216)) {
					return []any{alSym("err"), nil, "", c1}
				} else {
					__xar_m_2 := tlsReadExactBody(c1, rest0, cl, timeoutMs)
					if __xar_v_2, ok := __xar_m_2.(TlsBufErr); ok {
						c2 := __xar_v_2.Conn
						_ = c2
						return []any{alSym("err"), nil, "", c2}
					}
					if __xar_v_2, ok := __xar_m_2.(TlsBufTooLarge); ok {
						c2 := __xar_v_2.Conn
						_ = c2
						return []any{alSym("err"), nil, "", c2}
					}
					if __xar_v_2, ok := __xar_m_2.(TlsBufOk); ok {
						c2 := __xar_v_2.Conn
						_ = c2
						body := __xar_v_2.Data
						_ = body
						rest1 := __xar_v_2.Rest
						_ = rest1
						return []any{
							alSym("ok"),
							hrec(
								map[any]any{
									alSym(":status"): status,
									alSym(":reason"): reason,
									alSym(":version"): version,
									alSym(":headers"): headers,
									alSym(":body"): body,
								},
							),
							rest1,
							c2,
						}
					}
					panic("non-exhaustive")
				}
			} else {
				br := func() any { if (alLen(rest0) > 0) { return tlsReadUntilEofLoop(c1, 16777216, timeoutMs, alLen(rest0), []any{rest0}) }; return tlsReadUntilEofLoop(c1, 16777216, timeoutMs, 0, nil) }()
				__xar_m_2 := br
				if __xar_v_2, ok := __xar_m_2.(TlsBufErr); ok {
					c2 := __xar_v_2.Conn
					_ = c2
					return []any{alSym("err"), nil, "", c2}
				}
				if __xar_v_2, ok := __xar_m_2.(TlsBufTooLarge); ok {
					c2 := __xar_v_2.Conn
					_ = c2
					return []any{alSym("err"), nil, "", c2}
				}
				if __xar_v_2, ok := __xar_m_2.(TlsBufOk); ok {
					c2 := __xar_v_2.Conn
					_ = c2
					body := __xar_v_2.Data
					_ = body
					rest1 := __xar_v_2.Rest
					_ = rest1
					return []any{
						alSym("ok"),
						hrec(
							map[any]any{
								alSym(":status"): status,
								alSym(":reason"): reason,
								alSym(":version"): version,
								alSym(":headers"): headers,
								alSym(":body"): body,
							},
						),
						rest1,
						c2,
					}
				}
				panic("non-exhaustive")
			}
		}
	}
	panic("non-exhaustive")
}

// Internal implementation of acr-https-fetch-pinned returning (? (map sym v)).
// local
// !caps: (!io !fs-ro)
func httpsFetchPinnedImpl[K any, U any, V any](host string, port int64, method string, path string, headers *map[K]U, body string, expectedPub string, timeoutMs int64) *map[AlSym]V {
	reqPath := func() any { if (stringp(path) && (alLen(path) > 0)) { return path }; return "/" }()
	if (!(stringp(method) &&
		alTruthy(tokenRangeP(method, 0, alLen(method))) &&
		alTruthy(wireAtomP(reqPath)) &&
		alTruthy(wireAtomP(host)) &&
		(alLen(expectedPub) == 32))) {
		return nil
	} else {
		conn := tls.acrTlsConnectPinned(host, port, expectedPub, timeoutMs)
		if (conn == nil) {
			return nil
		} else {
			wire := formatHttpRequestWire(host, port, method, reqPath, headers, body, nil)
			c2 := tls.acrTlsWrite(conn, wire)
			if (c2 == nil) {
				return nil
			} else {
				rr := tlsReadHttpResponseLoop(c2, "", method, timeoutMs, 16)
				tls.acrTlsClose(alAt(rr, 3))
				if alEq(alAt(rr, 0), alSym("ok")) {
					return alAt(rr, 1)
				} else {
					panic("non-exhaustive")
				}
			}
		}
	}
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
		alTruthy(tokenRangeP(method, 0, alLen(method))) &&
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
		return alCons(nil, nil)
	} else if (alTail(alHead(entries)) <= now) {
		net.acrTcpClose(alHead(alHead(entries)))
		return poolPopLive(alTail(entries), now)
	} else {
		return alCons(alHead(alHead(entries)), alTail(entries))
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
				return alPut(idle, key, alCons(alCons(fd, alWrap((now + idleNs))), live))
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
		name := asciiLower(trimOws(alStr(alHead(keys))))
		return alAnd(
			(!(alEqual(name, "transfer-encoding") ||
				alEqual(name, "content-length") ||
				alEqual(name, "connection"))),
			func() any {
				return poolHeadersSafeP(headers, alTail(keys))
			},
		)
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
	return alAt(result, 0)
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
	if (!(alTruthy(tokenRangeP(method, 0, alLen(method))) &&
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
		return map[any]any{alSym("hits"): 0, alSym("misses"): 0, alSym("idle"): 0}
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

