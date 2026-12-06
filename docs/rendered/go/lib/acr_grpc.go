// [Alien pure view (go) | 189 fns, 28 structs | 113 effectful]
// effects: spawn=12
package acr_grpc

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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alList(xs ...any) []any { return xs }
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
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }

// module acr_grpc

// export: grpc-ok, grpc-cancelled, grpc-unknown, grpc-invalid-argument, grpc-deadline-exceeded, grpc-not-found, grpc-already-exists, grpc-permission-denied, grpc-resource-exhausted, grpc-failed-precondition, grpc-aborted, grpc-out-of-range, grpc-unimplemented, grpc-internal, grpc-unavailable, grpc-data-loss, grpc-unauthenticated, grpc-status-name, grpc-code, grpctlsctl, grpctlskeyupdate, grpctlslink, make-grpctlslink, grpctlslink-transport, grpctlslink-ctl, grpctlslink-cipher, grpctlslink-alpn, grpctlslink-peer-cert, grpcreply, make-grpcreply, grpcreply-payload, grpcreply-status, grpcreply-message, grpcreply-trailers, grpcstatus, make-grpcstatus, grpcstatus-status, grpcstatus-message, grpcstatus-trailers, grpcunaryfn, grpcstreamfn, grpcemitter, grpc-emit, grpcroutes, make-grpcroutes, grpcroutes-unary, grpcroutes-stream, grpcunaryfnof, grpcstreamfnof, grpcroutesof, make-grpcroutesof, grpcroutesof-unary, grpcroutesof-stream, grpcunarym, make-grpcunarym, grpcunarym-f, grpcstreamm, make-grpcstreamm, grpcstreamm-f, grpcresponse, make-grpcresponse, grpcresponse-status, grpcresponse-message, grpcresponse-payload, grpcresponse-headers, grpcresponse-trailers, grpcstreamresponse, make-grpcstreamresponse, grpcstreamresponse-status, grpcstreamresponse-message, grpcstreamresponse-messages, grpcstreamresponse-headers, grpcstreamresponse-trailers, grpcserveropts, make-grpcserveropts, grpcserveropts-max-recv, grpcserveropts-max-send, grpcserveropts-max-streams, grpcserveropts-max-handler-ms, grpcserveropts-acceptors, grpcserveropts-handshake-ms, grpcserveropts-idle-ms, grpc-max-message, grpcclient, grpcclient-h2, grpcclient-transport, grpcclient-ctl, grpcclient-authority, grpcclient-cipher, grpcclient-alpn, grpcclient-peer-cert, grpcserver, grpcserver-port, grpc-reply-full, grpc-ok, grpc-error, grpc-status-ok, grpc-status-error, grpc-new-routes, grpc-route-unary, grpc-route-stream, grpc-default-server-opts, grpc-pct-encode, grpc-pct-decode, grpc-base64-encode, grpc-base64-decode, grpc-binary-metadata-values, grpc-parse-timeout, grpc-format-timeout, grpc-http-status-to-code, grpc-h2-tls-transport, grpc-h2-start-tls, grpc-h2-connect-tls, grpc-h2-tls-rekey, grpc-server-start, grpc-server-start-opts, grpc-server-start-tls, grpc-server-start-tls-opts, gsmsg, gsdispatchof, grpc-dispatch-unary, grpc-dispatch-stream, grpc-server-start-dispatch-opts, grpc-server-start-dispatch-tls-opts, grpc-server-port, grpc-server-stop, grpc-connect, grpc-connect-tls, grpc-call, grpc-call-stream, grpc-call-raw, grpc-rekey, grpc-close

// import acr_net as net

// import acr_h2 as h2

// import acr_tls as tls

// import acr_proto as pb

// import acr_supervisor as sup

// import result

// import acr_grpc_codec as gc

// import acr_grpc_tls as gt

// gRPC status 0: the call completed successfully.
func grpcOk() int64 {
	return 0
}

// gRPC status 1: the call was cancelled (typically by the caller).
func grpcCancelled() int64 {
	return 1
}

// gRPC status 2: unknown error (also used for unmapped HTTP statuses and crashed handlers).
func grpcUnknown() int64 {
	return 2
}

// gRPC status 3: the client supplied an invalid argument.
func grpcInvalidArgument() int64 {
	return 3
}

// gRPC status 4: the deadline expired before the call completed.
func grpcDeadlineExceeded() int64 {
	return 4
}

// gRPC status 5: a requested entity was not found.
func grpcNotFound() int64 {
	return 5
}

// gRPC status 6: the entity the client tried to create already exists.
func grpcAlreadyExists() int64 {
	return 6
}

// gRPC status 7: the caller lacks permission for the operation.
func grpcPermissionDenied() int64 {
	return 7
}

// gRPC status 8: a resource (such as the message size bound) was exhausted.
func grpcResourceExhausted() int64 {
	return 8
}

// gRPC status 9: the system is not in a state required for the operation.
func grpcFailedPrecondition() int64 {
	return 9
}

// gRPC status 10: the operation was aborted (concurrency conflict).
func grpcAborted() int64 {
	return 10
}

// gRPC status 11: the operation was attempted past the valid range.
func grpcOutOfRange() int64 {
	return 11
}

// gRPC status 12: the method is not implemented or not registered.
func grpcUnimplemented() int64 {
	return 12
}

// gRPC status 13: an internal invariant (including wire framing) was broken.
func grpcInternal() int64 {
	return 13
}

// gRPC status 14: the service is unavailable (transport failure, refused stream, GOAWAY).
func grpcUnavailable() int64 {
	return 14
}

// gRPC status 15: unrecoverable data loss or corruption.
func grpcDataLoss() int64 {
	return 15
}

// gRPC status 16: the request lacks valid authentication credentials.
func grpcUnauthenticated() int64 {
	return 16
}

// Canonical upper-case name of a gRPC status code, or "CODE_<n>" for codes outside 0..16.
func grpcStatusName(code int64) string {
	names := []any{
		"OK",
		"CANCELLED",
		"UNKNOWN",
		"INVALID_ARGUMENT",
		"DEADLINE_EXCEEDED",
		"NOT_FOUND",
		"ALREADY_EXISTS",
		"PERMISSION_DENIED",
		"RESOURCE_EXHAUSTED",
		"FAILED_PRECONDITION",
		"ABORTED",
		"OUT_OF_RANGE",
		"UNIMPLEMENTED",
		"INTERNAL",
		"UNAVAILABLE",
		"DATA_LOSS",
		"UNAUTHENTICATED",
	}
	if ((code >= 0) && (code <= 16)) {
		return nth(code, names)
	} else {
		return alCat("CODE_", alStr(code))
	}
}

// Status code for a lowercase symbol name ('ok, 'cancelled, 'unknown, 'invalid-argument,
// 'deadline-exceeded, 'not-found, ..., 'unauthenticated), or -1 for an unknown name.
func grpcCode(name AlSym) int64 {
	names := []any{
		alSym("ok"),
		alSym("cancelled"),
		alSym("unknown"),
		alSym("invalid-argument"),
		alSym("deadline-exceeded"),
		alSym("not-found"),
		alSym("already-exists"),
		alSym("permission-denied"),
		alSym("resource-exhausted"),
		alSym("failed-precondition"),
		alSym("aborted"),
		alSym("out-of-range"),
		alSym("unimplemented"),
		alSym("internal"),
		alSym("unavailable"),
		alSym("data-loss"),
		alSym("unauthenticated"),
	}
	return codeIndex(names, name, 0)
}

// Position of name in names from i, or -1.
// local
func codeIndex(names []AlSym, name AlSym, i int64) int64 {
	if (names == nil) {
		return -1
	} else if alEq(alHead(names), name) {
		return i
	} else {
		return codeIndex(alTail(names), name, alWrap((i + 1)))
	}
}

// Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol.
type GrpcTlsCtl interface {
	isGrpcTlsCtl()
}

type GrpcTlsKeyUpdate struct {
	RequestPeer bool
}

func (GrpcTlsKeyUpdate) isGrpcTlsCtl() {}

type GrpcTlsPeerUpdated struct{}

func (GrpcTlsPeerUpdated) isGrpcTlsCtl() {}

// An established TLS 1.3 ALPN h2 link: the actor-backed H2 transport, the writer's control handle,
// and the negotiated cipher suite, ALPN protocol and peer certificate (DER, "" when none).
type GrpcTlsLink struct {
	Transport h2.H2transport
	Ctl AlPid[GrpcTlsCtl]
	Cipher int64
	Alpn string
	PeerCert string
}

func makeGrpctlslink(transport h2.H2transport, ctl AlPid[GrpcTlsCtl], cipher int64, alpn string, peerCert string) GrpcTlsLink {
	return GrpcTlsLink{Transport: transport, Ctl: ctl, Cipher: cipher, Alpn: alpn, PeerCert: peerCert}
}

// Unary handler result: response message bytes (sent only when status is GRPC-OK), status code,
// status message, and custom trailing metadata.
type GrpcReply struct {
	Payload string
	Status int64
	Message string
	Trailers map[string]string
}

func makeGrpcreply(payload string, status int64, message string, trailers map[string]string) GrpcReply {
	return GrpcReply{Payload: payload, Status: status, Message: message, Trailers: trailers}
}

// Final status of a server-streaming handler (its messages were already sent by emit).
type GrpcStatus struct {
	Status int64
	Message string
	Trailers map[string]string
}

func makeGrpcstatus(status int64, message string, trailers map[string]string) GrpcStatus {
	return GrpcStatus{Status: status, Message: message, Trailers: trailers}
}

// Unary method implementation: (request bytes, metadata) -> GrpcReply, publishing its own effects !e.
type GrpcUnaryFnOf = func(string, map[string]string) GrpcReply

// Unary handler at the default ACR handler effects, for callers naming the type without an !e.
type GrpcUnaryFn = GrpcUnaryFnOf

// One registered unary method; the nominal wrapper keeps route maps free of raw callback containers.
type GrpcUnaryM struct {
	F GrpcUnaryFnOf
}

func makeGrpcunarym(f GrpcUnaryFnOf) GrpcUnaryM {
	return GrpcUnaryM{F: f}
}

// Handle given to a server-streaming handler for sending response messages with grpc-emit.
type GrpcEmitter struct {
	Coord AlPid[GsMsg]
	Sid int64
	Me AlPid[GsAck]
}

func makeGrpcemitter(coord AlPid[GsMsg], sid int64, me AlPid[GsAck]) GrpcEmitter {
	return GrpcEmitter{Coord: coord, Sid: sid, Me: me}
}

// Server-streaming method implementation: (request, metadata, emitter) -> GrpcStatus, effects !e.
type GrpcStreamFnOf = func(string, map[string]string, GrpcEmitter) GrpcStatus

// Server-streaming handler at the default ACR handler effects.
type GrpcStreamFn = GrpcStreamFnOf

// One registered server-streaming method, wrapped like GrpcUnaryM.
type GrpcStreamM struct {
	F GrpcStreamFnOf
}

func makeGrpcstreamm(f GrpcStreamFnOf) GrpcStreamM {
	return GrpcStreamM{F: f}
}

// Route tables keyed by "/<service>/<method>"; the covariant !e publishes every handler's effects,
// so one table may mix pure and effectful methods and the server dispatches them statically.
type GrpcRoutesOf struct {
	Unary map[string]GrpcUnaryM
	Stream map[string]GrpcStreamM
}

func makeGrpcroutesof(unary map[string]GrpcUnaryM, stream map[string]GrpcStreamM) GrpcRoutesOf {
	return GrpcRoutesOf{Unary: unary, Stream: stream}
}

// Route table at the default ACR handler effects.
type GrpcRoutes = GrpcRoutesOf

// Outcome of a unary call: status code, decoded grpc-message, response message bytes ("" unless OK),
// initial response headers, and trailers (empty for trailers-only responses).
type GrpcResponse struct {
	Status int64
	Message string
	Payload string
	Headers map[string]string
	Trailers map[string]string
}

func makeGrpcresponse(status int64, message string, payload string, headers map[string]string, trailers map[string]string) GrpcResponse {
	return GrpcResponse{Status: status, Message: message, Payload: payload, Headers: headers, Trailers: trailers}
}

// Outcome of a server-streaming call: like GrpcResponse but with every received message in order.
type GrpcStreamResponse struct {
	Status int64
	Message string
	Messages []string
	Headers map[string]string
	Trailers map[string]string
}

func makeGrpcstreamresponse(status int64, message string, messages []string, headers map[string]string, trailers map[string]string) GrpcStreamResponse {
	return GrpcStreamResponse{Status: status, Message: message, Messages: messages, Headers: headers, Trailers: trailers}
}

// Server bounds: message sizes (clamped to the 16 MiB framing limit), streams per connection, RPC
// lifetime (0 = only grpc-timeout), acceptors (compatibility only), handshake timeout, and the idle
// budget after which a connection with no progress is closed with GOAWAY. 256 connections per server.
type GrpcServerOpts struct {
	MaxRecv int64
	MaxSend int64
	MaxStreams int64
	MaxHandlerMs int64
	Acceptors int64
	HandshakeMs int64
	IdleMs int64
}

func makeGrpcserveropts(maxRecv int64, maxSend int64, maxStreams int64, maxHandlerMs int64, acceptors int64, handshakeMs int64, idleMs int64) GrpcServerOpts {
	return GrpcServerOpts{MaxRecv: maxRecv, MaxSend: maxSend, MaxStreams: maxStreams, MaxHandlerMs: maxHandlerMs, Acceptors: acceptors, HandshakeMs: handshakeMs, IdleMs: idleMs}
}

// A connected gRPC client: the multiplexed HTTP/2 client, its transport, the TLS control handle (nil
// for h2c), and the negotiated TLS metadata (cipher 0 and "" fields for h2c).
type GrpcClient struct {
	H2 h2.H2client
	Transport h2.H2transport
	Ctl *AlPid[GrpcTlsCtl]
	Authority string
	Cipher int64
	Alpn string
	PeerCert string
}

func makeGrpcclient(h2 h2.H2client, transport h2.H2transport, ctl *AlPid[GrpcTlsCtl], authority string, cipher int64, alpn string, peerCert string) GrpcClient {
	return GrpcClient{H2: h2, Transport: transport, Ctl: ctl, Authority: authority, Cipher: cipher, Alpn: alpn, PeerCert: peerCert}
}

// Running gRPC server handle.
type GrpcServer struct {
	Lfd int64
	Port int64
	Mgr AlPid[GsMgrMsg]
}

func makeGrpcserver(lfd int64, port int64, mgr AlPid[GsMgrMsg]) GrpcServer {
	return GrpcServer{Lfd: lfd, Port: port, Mgr: mgr}
}

// Messages handled by a server connection coordinator: frames and end-of-input from its reader,
// streamed messages and final statuses from handler actors, and the stop signal.
type GsMsg interface {
	isGsMsg()
}

type GsInFrame struct {
	Frame h2.H2frame
	AtNs int64
}

func (GsInFrame) isGsMsg() {}

type GsInEnd struct {
	Code int64
	Detail string
}

func (GsInEnd) isGsMsg() {}

type GsEmit struct {
	Sid int64
	Data string
	ReplyTo AlPid[GsAck]
	Token int64
}

func (GsEmit) isGsMsg() {}

type GsEmitCancel struct {
	Sid int64
	Token int64
}

func (GsEmitCancel) isGsMsg() {}

type GsFinish struct {
	Sid int64
	Status int64
	Message string
	Payload string
	Unary bool
	Trailers map[string]string
}

func (GsFinish) isGsMsg() {}

type GsStop struct{}

func (GsStop) isGsMsg() {}

// Acknowledgement to a streaming handler's emit: t once the message is queued within the bound.
type GsAck interface {
	isGsAck()
}

type GsAckOk struct {
	Token int64
	Ok bool
}

func (GsAckOk) isGsAck() {}

// The coordinator admits just one frame at a time from the reader.
type GsReadAck interface {
	isGsReadAck()
}

type GsReadNext struct{}

func (GsReadNext) isGsReadAck() {}

// Messages to a handler watcher: the handler finished, or the stream was cancelled.
type GsWatchMsg interface {
	isGsWatchMsg()
}

type GsHandlerFin struct{}

func (GsHandlerFin) isGsWatchMsg() {}

type GsWatchCancel struct{}

func (GsWatchCancel) isGsWatchMsg() {}

// Messages handled by the server manager actor that owns every live connection.
type GsMgrMsg interface {
	isGsMgrMsg()
}

type GsMgrAccept struct {
	Tr h2.H2transport
	PeerCert string
	Acceptor AlPid[GsAcceptAck]
	Deadline int64
}

func (GsMgrAccept) isGsMgrMsg() {}

type GsMgrAcceptorDone struct{}

func (GsMgrAcceptorDone) isGsMgrMsg() {}

type GsMgrStop struct {
	ReplyTo AlPid[GsMgrReply]
}

func (GsMgrStop) isGsMgrMsg() {}

// Report from a TLS handshake actor to its accept loop: its socket is no longer the loop's to close.
type GsPoolMsg interface {
	isGsPoolMsg()
}

type GsHsDone struct {
	Acceptor AlPid[GsAcceptAck]
}

func (GsHsDone) isGsPoolMsg() {}

// Acknowledgement transfers transport ownership; the acceptor closes on refusal or timeout.
type GsAcceptAck interface {
	isGsAcceptAck()
}

type GsAcceptAcked struct {
	Deadline int64
	Owned bool
}

func (GsAcceptAcked) isGsAcceptAck() {}

// Reply from the server manager once shutdown completed.
type GsMgrReply interface {
	isGsMgrReply()
}

type GsMgrStopped struct {
	Ok bool
}

func (GsMgrStopped) isGsMgrReply() {}

// Per-stream server state: path, headers and body chunks, receive and send window accounting, queued
// response bytes, pending trailers, an emit waiter, the RPC deadline, and the last request-byte time.
type GsStream struct {
	Path string
	Headers map[string]string
	Chunks []string
	RecvBytes int64
	RecvWin int64
	Unacked int64
	RemoteClosed bool
	Watcher *AlPid[GsWatchMsg]
	SendWin int64
	RespStarted bool
	Out []string
	OutOff int64
	OutBytes int64
	Trailers *[]struct{ Head string; Tail string }
	Finished bool
	Waiter *struct{ Head AlPid[GsAck]; Tail int64 }
	Deadline int64
	RxAt int64
}

func makeGsstream(path string, headers map[string]string, chunks []string, recvBytes int64, recvWin int64, unacked int64, remoteClosed bool, watcher *AlPid[GsWatchMsg], sendWin int64, respStarted bool, out []string, outOff int64, outBytes int64, trailers *[]struct{ Head string; Tail string }, finished bool, waiter *struct{ Head AlPid[GsAck]; Tail int64 }, deadline int64, rxAt int64) GsStream {
	return GsStream{Path: path, Headers: headers, Chunks: chunks, RecvBytes: recvBytes, RecvWin: recvWin, Unacked: unacked, RemoteClosed: remoteClosed, Watcher: watcher, SendWin: sendWin, RespStarted: respStarted, Out: out, OutOff: outOff, OutBytes: outBytes, Trailers: trailers, Finished: finished, Waiter: waiter, Deadline: deadline, RxAt: rxAt}
}

// Dispatch thunk of a running server: starts the method registered at path for one stream, in the
// handler actor itself. Its !e publishes the handler capabilities, so no dispatch here is dynamic.
type GsDispatchOf = func(AlPid[GsMsg], int64, string, string, map[string]string) bool

// What a running server dispatches through: a caller-supplied thunk or a route table (use-routes
// selects). Both publish their handlers' effects as the covariant !e, so no call here is dynamic.
type GsDisp struct {
	Thunk GsDispatchOf
	Routes GrpcRoutesOf
	UseRoutes bool
}

func makeGsdisp(thunk GsDispatchOf, routes GrpcRoutesOf, useRoutes bool) GsDisp {
	return GsDisp{Thunk: thunk, Routes: routes, UseRoutes: useRoutes}
}

// Server connection coordinator state threaded through its actor loop; wbuf holds wire bytes (newest
// first), progress-at the last progress event, activity its count, rx-progress the body bytes since
// the last unit, and watchers every live handler watcher, cancelled ones included.
type GsConn struct {
	Tr h2.H2transport
	Dec h2.Hpackctx
	Enc h2.Hpackctx
	Streams map[int64]GsStream
	LastSid int64
	ContSid int64
	ContChunks []string
	ContEs bool
	ConnRecvWin int64
	ConnUnacked int64
	ConnSendWin int64
	PeerInitWin int64
	PeerMaxFrame int64
	GotSettings bool
	GoawayIn bool
	Wbuf []string
	RoutesDispatch GsDisp
	RoutesPaths map[string]bool
	Opts GrpcServerOpts
	PeerCert string
	PrefaceUntil int64
	ContAt int64
	ProgressAt int64
	Activity int64
	RxProgress int64
	Watchers map[AlPid[GsWatchMsg]]bool
}

func makeGsconn(tr h2.H2transport, dec h2.Hpackctx, enc h2.Hpackctx, streams map[int64]GsStream, lastSid int64, contSid int64, contChunks []string, contEs bool, connRecvWin int64, connUnacked int64, connSendWin int64, peerInitWin int64, peerMaxFrame int64, gotSettings bool, goawayIn bool, wbuf []string, routesDispatch GsDisp, routesPaths map[string]bool, opts GrpcServerOpts, peerCert string, prefaceUntil int64, contAt int64, progressAt int64, activity int64, rxProgress int64, watchers map[AlPid[GsWatchMsg]]bool) GsConn {
	return GsConn{Tr: tr, Dec: dec, Enc: enc, Streams: streams, LastSid: lastSid, ContSid: contSid, ContChunks: contChunks, ContEs: contEs, ConnRecvWin: connRecvWin, ConnUnacked: connUnacked, ConnSendWin: connSendWin, PeerInitWin: peerInitWin, PeerMaxFrame: peerMaxFrame, GotSettings: gotSettings, GoawayIn: goawayIn, Wbuf: wbuf, RoutesDispatch: routesDispatch, RoutesPaths: routesPaths, Opts: opts, PeerCert: peerCert, PrefaceUntil: prefaceUntil, ContAt: contAt, ProgressAt: progressAt, Activity: activity, RxProgress: rxProgress, Watchers: watchers}
}

// Result of applying a SETTINGS payload: err is 0 or an HTTP/2 error code.
type GsSet struct {
	Err int64
	St GsConn
}

func makeGsset(err int64, st GsConn) GsSet {
	return GsSet{Err: err, St: st}
}

// Result of one round-robin DATA drain pass.
type GsPass struct {
	St GsConn
	Progressed bool
}

func makeGspass(st GsConn, progressed bool) GsPass {
	return GsPass{St: st, Progressed: progressed}
}

// Percent-encode a status message for the grpc-message header.
func grpcPctEncode(s string) string {
	return gc.grpcPctEncode(s)
}

// Decode a percent-encoded grpc-message value.
func grpcPctDecode(s string) string {
	return gc.grpcPctDecode(s)
}

// Base64-encode binary metadata ("-bin" header values).
func grpcBase64Encode(s string) string {
	return gc.grpcBase64Encode(s)
}

// Decode padded or unpadded Base64 (gRPC binary metadata); nil when malformed.
func grpcBase64Decode(s string) *string {
	return gc.grpcBase64Decode(s)
}

// Read all decoded occurrences of a binary metadata key, in wire order.
// The ordinary metadata lookup still returns the first occurrence for compatibility.
func grpcBinaryMetadataValues(md map[string]string, k string) []string {
	return gc.grpcBinaryMetadataValues(md, k)
}

// Parse a grpc-timeout value (1..8 ASCII digits plus unit H, M, S, m, u or n) into milliseconds,
// rounding sub-millisecond units up; -1 when malformed.
func grpcParseTimeout(s string) int64 {
	return gc.grpcParseTimeout(s)
}

// Format a millisecond deadline as grpc-timeout ("250m", or whole seconds when too large).
func grpcFormatTimeout(ms int64) string {
	return gc.grpcFormatTimeout(ms)
}

// Map a non-200 HTTP status to a gRPC code (gRPC HTTP-to-gRPC status mapping).
func grpcHttpStatusToCode(status int64) int64 {
	return gc.grpcHttpStatusToCode(status)
}

// Build a unary handler reply.
func grpcReplyFull(payload string, status int64, message string, trailers map[string]string) GrpcReply {
	return makeGrpcreply(payload, status, message, trailers)
}

// Successful unary reply carrying payload and no custom trailers.
func grpcOk(payload string) GrpcReply {
	return makeGrpcreply(payload, 0, "", map[any]any{})
}

// Failed unary reply (sent as a trailers-only response).
func grpcError(status int64, message string) GrpcReply {
	return makeGrpcreply("", status, message, map[any]any{})
}

// Successful final status for a server-streaming handler.
func grpcStatusOk() GrpcStatus {
	return makeGrpcstatus(0, "", map[any]any{})
}

// Failed final status for a server-streaming handler.
func grpcStatusError(status int64, message string) GrpcStatus {
	return makeGrpcstatus(status, message, map[any]any{})
}

// An empty route table. It is pure, so covariance widens it into whatever effects its methods use.
func grpcNewRoutes() GrpcRoutesOf {
	var u map[string]GrpcUnaryM = map[any]any{}
	var s map[string]GrpcStreamM = map[any]any{}
	return makeGrpcroutesof(u, s)
}

// Build a route table from its unary and server-streaming method maps (back-compat constructor).
// !caps: !e
func makeGrpcroutes(unary map[string]GrpcUnaryM, stream map[string]GrpcStreamM) GrpcRoutesOf {
	return makeGrpcroutesof(unary, stream)
}

// Unary method map of a route table (back-compat accessor).
// !caps: !e
func grpcroutesUnary(routes GrpcRoutesOf) map[string]GrpcUnaryM {
	return grpcroutesofUnary(routes)
}

// Server-streaming method map of a route table (back-compat accessor).
// !caps: !e
func grpcroutesStream(routes GrpcRoutesOf) map[string]GrpcStreamM {
	return grpcroutesofStream(routes)
}

// Register a unary method under /<service>/<method> (replacing any method at that path).
// !caps: !e
func grpcRouteUnary(routes GrpcRoutesOf, service string, method string, f GrpcUnaryFnOf) GrpcRoutesOf {
	path := alCat("/", service, "/", method)
	return makeGrpcroutesof(
		alPut(grpcroutesofUnary(routes), path, makeGrpcunarym(f)),
		alDel(grpcroutesofStream(routes), path),
	)
}

// Register a server-streaming method under /<service>/<method> (replacing any method at that path).
// !caps: !e
func grpcRouteStream(routes GrpcRoutesOf, service string, method string, f GrpcStreamFnOf) GrpcRoutesOf {
	path := alCat("/", service, "/", method)
	return makeGrpcroutesof(
		alDel(grpcroutesofUnary(routes), path),
		alPut(grpcroutesofStream(routes), path, makeGrpcstreamm(f)),
	)
}

// Add every key of a method map to a path set.
// local
func pathSetAdd(ks []string, acc map[string]bool) map[string]bool {
	if (ks == nil) {
		return acc
	} else {
		return pathSetAdd(alTail(ks), alPut(acc, alHead(ks), true))
	}
}

// Registered method paths of a route table. The connection engine answers unknown methods from
// this set, so it never has to hold the handlers themselves to know a path exists.
// local
// !caps: !e
func routePaths(routes GrpcRoutesOf) map[string]bool {
	return pathSetAdd(
		mapKeys(grpcroutesofUnary(routes)),
		pathSetAdd(mapKeys(grpcroutesofStream(routes)), map[any]any{}),
	)
}

// Default server bounds: 4 MiB messages, 100 streams, no extra handler limit, acceptors 4 (unused),
// 10 s TLS handshakes, 15 s idle budget.
func grpcDefaultServerOpts() GrpcServerOpts {
	return makeGrpcserveropts(4194304, 4194304, 100, 0, 4, 10000, 15000)
}

// Largest gRPC message the 5-byte framing carries (16 MiB); max-recv and max-send are clamped to it.
func grpcMaxMessage() int64 {
	return 16777216
}

// Clamp v into [lo, hi], replacing a non-positive value with dflt first.
// local
func clampOpt(v int64, dflt int64, lo int64, hi int64) int64 {
	x := func() any { if (v > 0) { return v }; return dflt }()
	if (x < lo) {
		return lo
	} else if (x > hi) {
		return hi
	} else {
		return x
	}
}

// Normalize server bounds once at start: message limits within the framing limit, at least one
// stream, acceptors within 1..256, and positive handshake and idle budgets.
// local
func gsNormOpts(o GrpcServerOpts) GrpcServerOpts {
	return makeGrpcserveropts(
		clampOpt(grpcserveroptsMaxRecv(o), 4194304, 1, grpcMaxMessage()),
		clampOpt(grpcserveroptsMaxSend(o), 4194304, 1, grpcMaxMessage()),
		clampOpt(grpcserveroptsMaxStreams(o), 100, 1, 2147483647),
		func() any { if (grpcserveroptsMaxHandlerMs(o) > 0) { return gc.imin(grpcserveroptsMaxHandlerMs(o), 1000000000) }; return 0 }(),
		clampOpt(grpcserveroptsAcceptors(o), 4, 1, 256),
		clampOpt(grpcserveroptsHandshakeMs(o), 10000, 1, 86400000),
		clampOpt(grpcserveroptsIdleMs(o), 15000, 1, 86400000),
	)
}

// Give each authenticated requested KeyUpdate priority over the next application record.
// local
// !caps: (!io !actors)
func tlsWriteOwed(fd int64, d gt.Grpctlsdir, until int64) *gt.Grpctlsdir {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return d
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if _, ok := __xar_m.(GrpcTlsPeerUpdated); ok {
			next := gt.tlsWriteUpdate(fd, d, nil, until)
			if (next == nil) {
				return nil
			} else {
				return tlsWriteOwed(fd, next, until)
			}
		}
		panic("non-exhaustive")
	}
}

// Chunk a transport write into TLS records, sharing the same deadline throughout.
// local
// !caps: (!io !actors)
func tlsWriteData(fd int64, d gt.Grpctlsdir, data string, off int64, until int64) *gt.Grpctlsdir {
	if (off == alLen(data)) {
		return d
	} else {
		end := gc.imin(alLen(data), alWrap((off + 16384)))
		ready := tlsWriteOwed(fd, d, until)
		if ((!(ready == nil)) && alTruthy(gt.tlsRecordWrite(fd, ready, 23, alSub(data, off, end), until))) {
			return tlsWriteData(fd, gt.tlsDirNext(ready), data, end, until)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Serialize all writes and close_notify. A failed or partial record write closes the socket
// without attempting another encrypted record at that record number.
// local
// !caps: (!io !actors !try)
func tlsWriterLoop(fd int64, d *gt.Grpctlsdir, closed bool) AlSym {
	me := self()
	__xar_msg := alRecv() // recv-match
	if false {
		next := func() any { if (d == nil) { return nil }; return tlsWriteData(fd, d, data, 0, gt.tlsUntil(ms)) }()
		done := func() any { if ((d == nil) || (!(next == nil))) { return closed }; return net.acrTcpClose(fd) }()
		if alTruthy(gt.grpcSend(
			reply,
			h2.h2trwriteres(me, func() any { if (next == nil) { return nil }; return alLen(data) }()),
		)) {
			return tlsWriterLoop(fd, next, done)
		} else {
			if (next == nil) {
				_ = nil
			} else {
				net.acrTcpClose(fd)
			}
			return alSym("reply-failed")
		}
	}
	if __xar_v, ok := __xar_msg.(GrpcTlsKeyUpdate); ok {
		request := __xar_v.RequestPeer
		_ = request
		return tlsWriterUpdate(fd, d, closed, request)
	}
	if _, ok := __xar_msg.(GrpcTlsPeerUpdated); ok {
		return tlsWriterUpdate(fd, d, closed, nil)
	}
	if false {
		gt.grpcSend(reply, h2.h2trreadres(me, nil))
		return tlsWriterLoop(fd, d, closed)
	}
	if false {
		done := func() any {
			if (d == nil) {
				return closed
			} else {
				gt.tlsRecordWrite(fd, d, 21, gc.u16Be(256), gt.tlsUntil(500))
				return net.acrTcpClose(fd)
			}
		}()
		gt.grpcSend(reply, h2.h2trcloseres(me, done))
		if alTruthy(done) {
			return alSym("closed")
		} else {
			panic("TLS socket close unconfirmed")
		}
	}
	return tlsWriterLoop(fd, d, closed)
}

// An explicit or peer-requested update follows the same failure-to-close rule as application writes.
// local
// !caps: (!io !actors !try)
func tlsWriterUpdate(fd int64, d *gt.Grpctlsdir, closed bool, request bool) AlSym {
	if (d == nil) {
		return tlsWriterLoop(fd, nil, closed)
	} else {
		next := gt.tlsWriteUpdate(fd, d, request, gt.tlsUntil(1500))
		return tlsWriterLoop(
			fd,
			next,
			func() any { if (next == nil) { return net.acrTcpClose(fd) }; return nil }(),
		)
	}
}

// Consume post-handshake messages in order. KeyUpdate changes read epochs immediately and
// queues exactly one write notification for each update_requested, never for an unrequested update.
// local
// !caps: (!actors !try)
func tlsPostRead(d gt.Grpctlsdir, body string, off int64, p gt.Grpctlspost, client bool, writer AlPid[GrpcTlsCtl]) P {
	result_2 := func() P {
		if (off == alLen(body)) {
			return alCons(d, p)
		} else {
			have := gt.grpctlspostHave(p)
			need := gt.grpctlspostNeed(p)
			n := gc.imin(alWrap((need - have)), alWrap((alLen(body) - off)))
			end := alWrap((off + n))
			parts := alCons(alSub(body, off, end), gt.grpctlspostParts(p))
			total := alWrap((have + n))
			if (total < need) {
				return alCons(d, gt.makeGrpctlspost(parts, total, need))
			} else if (need == 4) {
				hdr := bytesConcat(reverse(parts))
				typ := alAt(hdr, 0)
				size := alWrap((4 + (gc.rdU32(hdr, 0) & 16777215)))
				if ((alTruthy(client) && (typ == 4) && (size >= 17) && (size <= 131850)) ||
					((typ == 24) && (size == 5))) {
					return tlsPostRead(d, body, end, gt.makeGrpctlspost([]any{hdr}, 4, size), client, writer)
				} else {
					panic("non-exhaustive")
				}
			} else {
				msg := bytesConcat(reverse(parts))
				empty := gt.makeGrpctlspost(nil, 0, 4)
				if (alAt(msg, 0) == 4) {
					if alTruthy(gt.tlsTicketOk(msg)) {
						return tlsPostRead(d, body, end, empty, client, writer)
					} else {
						panic("non-exhaustive")
					}
				} else {
					request := alAt(msg, 4)
					if ((end == alLen(body)) &&
						(request <= 1) &&
						((request == 0) || alTruthy(gt.grpcSend(writer, GrpcTlsPeerUpdated{})))) {
						return alCons(gt.tlsDirRotate(d), empty)
					} else {
						panic("non-exhaustive")
					}
				}
			}
		}
	}()
	alAssert(alTruthy(pair(gt.grpctlsdir, gt.grpctlspost)), "ensures")
	return result_2
}

// Read through post-handshake records while reporting updates immediately, even without HTTP/2 data.
// local
// !caps: (!io !actors !try)
func tlsReadData(fd int64, d gt.Grpctlsdir, client bool, writer AlPid[GrpcTlsCtl], until int64, p gt.Grpctlspost, budget int64) P {
	result_2 := func() P {
		r := func() any { if (budget > 0) { return gt.tlsRecordRead(fd, d, until) }; return nil }()
		if (r == nil) {
			return nil
		} else {
			next := gt.tlsDirNext(d)
			typ := alHead(r)
			body := alTail(r)
			if (typ == 22) {
				up := tlsPostRead(next, body, 0, p, client, writer)
				if (up == nil) {
					return nil
				} else {
					return tlsReadData(fd, alHead(up), client, writer, until, alTail(up), alWrap((budget - 1)))
				}
			} else if (!(gt.grpctlspostHave(p) == 0)) {
				return nil
			} else if ((typ == 23) && (alLen(body) > 0)) {
				return alCons(next, body)
			} else if (typ == 23) {
				return tlsReadData(fd, next, client, writer, until, p, alWrap((budget - 1)))
			} else if alEqual(body, gc.u16Be(256)) {
				return alCons(next, "")
			} else {
				return nil
			}
		}
	}()
	alAssert(alTruthy(pair(gt.grpctlsdir, str)), "ensures")
	return result_2
}

// Read for the H2 consumer; terminal reads end the actor, which the consumer can monitor.
// local
// !caps: (!io !actors !try)
func tlsReaderLoop(fd int64, d gt.Grpctlsdir, buf string, client bool, writer AlPid[GrpcTlsCtl]) AlSym {
	me := self()
	__xar_msg := alRecv() // recv-match
	if false {
		r := func() any { if (alLen(buf) > 0) { return alCons(d, buf) }; return tlsReadData(fd, d, client, writer, gt.tlsUntil(ms), gt.makeGrpctlspost(nil, 0, 4), 32) }()
		if ((r == nil) || (alLen(alTail(r)) == 0)) {
			gt.grpcSend(reply, h2.h2trreadres(me, func() any { if (r == nil) { return nil }; return "" }()))
			return alSym("input-ended")
		} else {
			data := alTail(r)
			n := alLen(data)
			take := func() any { if (maxBytes > 0) { return gc.imin(n, maxBytes) }; return n }()
			if alTruthy(gt.grpcSend(reply, h2.h2trreadres(me, alSub(data, 0, take)))) {
				return tlsReaderLoop(fd, alHead(r), alSub(data, take, n), client, writer)
			} else {
				return alSym("reply-failed")
			}
		}
	}
	if false {
		gt.grpcSend(reply, h2.h2trcloseres(me, true))
		return alSym("closed")
	}
	if false {
		gt.grpcSend(reply, h2.h2trwriteres(me, nil))
		return tlsReaderLoop(fd, d, buf, client, writer)
	}
	return tlsReaderLoop(fd, d, buf, client, writer)
}

// Split a handshaken connection into disjoint read/write state. TLSConnection carries two Word64
// structs with the high and low lanes at slots 1 and 2; preserve both if the caller has used TLS I/O.
// local
// !caps: (!io !actors !try)
func tlsSplit(conn tls.Tlsconnection) struct{ Head h2.H2transport; Tail AlPid[GrpcTlsCtl] } {
	_ = conn
	if false {
		c := gt.makeGrpctlsdir(cs, ck, ci, alAt(cq, 1), alAt(cq, 2))
		s := gt.makeGrpctlsdir(ss, sk, si, alAt(sq, 1), alAt(sq, 2))
		out := func() any { if alTruthy(client) { return c }; return s }()
		in := func() any { if alTruthy(client) { return s }; return c }()
		wp := spawn(
			func() any {
				return tlsWriterLoop(fd, out, nil)
			},
			nil,
		)
		var wCmd AlPid[h2.H2transportcmd] = wp
		var wCtl AlPid[GrpcTlsCtl] = wp
		var rCmd AlPid[h2.H2transportcmd] = spawn(
			func() any {
				return tlsReaderLoop(fd, in, "", client, wCtl)
			},
			nil,
		)
		return alCons(h2.h2actortransport(rCmd, wCmd), wCtl)
	}
	panic("non-exhaustive")
}

// Consume an h2 TLS state with no outstanding write obligation. The immutable TLSConnection
// cannot enforce affine ownership: never reuse it for TLS I/O or call this function twice on it.
// !caps: (!io !actors !try)
func grpcH2TlsTransport(conn tls.Tlsconnection) *h2.H2transport {
	if (alEqual(tls.acrTlsAlpn(conn), "h2") && (!alTruthy(tls.acrTlsUpdateOwed(conn)))) {
		return alHead(tlsSplit(conn))
	} else {
		_ = conn
		if false {
			net.acrTcpClose(fd)
			return nil
		}
		panic("non-exhaustive")
	}
}

// Build a GrpcTlsLink from a handshaken connection, failing closed (closing the socket) unless the
// negotiated ALPN protocol is exactly "h2".
// local
// !caps: (!io !actors !try)
func tlsLink(conn *tls.Tlsconnection) *GrpcTlsLink {
	if (conn == nil) {
		return nil
	} else if (!(alEqual(tls.acrTlsAlpn(conn), "h2"))) {
		tls.acrTlsClose(conn)
		return nil
	} else {
		sp := tlsSplit(conn)
		return makeGrpctlslink(
			alHead(sp),
			alTail(sp),
			tls.acrTlsCipher(conn),
			tls.acrTlsAlpn(conn),
			tls.acrTlsPeerCert(conn),
		)
	}
}

// Accept one TLS 1.3 connection on listener lfd with ALPN forced to "h2" (every other
// acr-tls-accept-opts option applies); nil on timeout, handshake failure, or no negotiated ALPN.
// !caps: (!io !fs-ro !actors !try)
func grpcH2StartTls(lfd int64, certDer string, key string, opts map[AlSym]string) *GrpcTlsLink {
	return tlsLink(tls.acrTlsAcceptOpts(lfd, certDer, key, alPut(opts, alSym("alpn"), "h2")))
}

// Connect TLS 1.3 to host:port offering only ALPN "h2" (other acr-tls-connect-opts options such as
// 'ca-pem, 'pin, 'cipher-pref and the mTLS client identity apply); nil unless "h2" was negotiated.
// !caps: (!io !fs-ro !actors !try)
func grpcH2ConnectTls(host string, port int64, sni string, opts map[AlSym]string) *GrpcTlsLink {
	return tlsLink(tls.acrTlsConnectOpts(host, port, sni, alPut(opts, alSym("alpn"), "h2")))
}

// Ask a TLS link's writer to send a KeyUpdate (request-peer also asks the peer to rotate its keys).
// !caps: !actors
func grpcH2TlsRekey(ctl AlPid[GrpcTlsCtl], requestPeer bool) bool {
	send(ctl, GrpcTlsKeyUpdate{RequestPeer: requestPeer})
	return true
}

// Decode frames, preserving the stream ID of a zero WINDOW_UPDATE for scoped validation.
// local
func gsDecodeFrame(buf string) h2.H2framedecoderes {
	if ((alLen(buf) >= 13) &&
		(alAt(buf, 0) == 0) &&
		(gc.rdU16(buf, 1) == 4) &&
		(alAt(buf, 3) == 8) &&
		((gc.rdU32(buf, 9) & 2147483647) == 0)) {
		return h2.h2frameok(
			h2.makeH2frame(8, alAt(buf, 4), (gc.rdU32(buf, 5) & 2147483647), alSub(buf, 9, 13)),
			alSub(buf, 13, alLen(buf)),
		)
	} else {
		return h2.acrH2DecodeFrame(buf, 16384)
	}
}

// If a mailbox cannot take the terminal message, kill the coordinator so the manager's monitor closes
// the transport exactly once (avoiding double-close on raw TCP fds).
// local
// !caps: (!actors !try)
func gsReaderAbort(coord AlPid[GsMsg]) AlSym {
	sup.exitActor(coord, alSym("kill"))
	return alSym("coord-unavailable")
}

// Forward EOF or a protocol error, with an out-of-band teardown on mailbox failure.
// local
// !caps: (!actors !try)
func gsReaderEnd(coord AlPid[GsMsg], code int64, detail string) AlSym {
	if alTruthy(gt.grpcSend(coord, GsInEnd{Code: code, Detail: detail})) {
		return alSym("input-ended")
	} else {
		return gsReaderAbort(coord)
	}
}

// Deliver one frame at a time, aborting when the coordinator cannot keep up.
// local
// !caps: (!io !actors !try)
func gsReaderLoop(tr h2.H2transport, buf string, coord AlPid[GsMsg]) AlSym {
	__xar_m := gsDecodeFrame(buf)
	if false {
		if (!(alTruthy(gt.grpcSend(coord, GsInFrame{Frame: frame, AtNs: net.acrMonotonicNs()})))) {
			return gsReaderAbort(coord)
		} else {
			__xar_msg := alRecvTimeout(20000) // recv-match
			if __xar_msg == nil {
				return gsReaderAbort(coord)
			} else {
				__xar_m_2 := alAt(__xar_msg, 1)
				if _, ok := __xar_m_2.(GsReadNext); ok {
					return gsReaderLoop(tr, rest, coord)
				}
				if (alIsPair(__xar_m_2) &&
					(alHead(__xar_m_2) == alSym("down")) &&
					(alIsPair(alTail(__xar_m_2)) &&
						(alIsPair(alTail(alTail(__xar_m_2))) && (alTail(alTail(alTail(__xar_m_2))) == nil)))) {
					p := alHead(alTail(__xar_m_2))
					_ = p
					if alEqual(p, coord) {
						return alSym("coord-down")
					}
				}
				panic("non-exhaustive")
			}
		}
	}
	if false {
		return gsReaderEnd(coord, code, detail)
	}
	if false {
		chunk := gt.trRead(tr, 65536)
		if ((chunk == nil) || (alLen(chunk) == 0)) {
			return gsReaderEnd(coord, 0, "eof")
		} else {
			return gsReaderLoop(tr, alCat(buf, chunk), coord)
		}
	}
	panic("non-exhaustive")
}

// Read and verify the 24-byte client connection preface, failing fast on the first mismatching byte.
// local
// !caps: (!io !actors !try)
func gsReaderPreface(tr h2.H2transport, buf string, coord AlPid[GsMsg]) AlSym {
	pre := h2.acrH2Preface()
	n := gc.imin(alLen(buf), 24)
	if (!(alEqual(alSub(buf, 0, n), alSub(pre, 0, n)))) {
		return gsReaderEnd(coord, 1, "invalid connection preface")
	} else if (alLen(buf) >= 24) {
		return gsReaderLoop(tr, alSub(buf, 24, alLen(buf)), coord)
	} else {
		chunk := gt.trRead(tr, 65536)
		if ((chunk == nil) || (alLen(chunk) == 0)) {
			return gsReaderEnd(coord, 0, "eof")
		} else {
			return gsReaderPreface(tr, alCat(buf, chunk), coord)
		}
	}
}

// Per-stream initial receive window advertised in our SETTINGS.
// local
func gsStreamWindow() int64 {
	return 1048576
}

// Connection receive window after our initial WINDOW_UPDATE.
// local
func gsConnWindow() int64 {
	return 16777216
}

// Queued response bytes above which a streaming handler's emit waits for the peer.
// local
func gsEmitBound() int64 {
	return 1048576
}

// Append wire bytes to the connection's output buffer.
// local
// !caps: !e
func gsPush(st GsConn, wire string) GsConn {
	return gsconnWithWbuf(st, alCons(wire, gsconnWbuf(st)))
}

// Split an HPACK block into HEADERS + CONTINUATION frames no larger than max-frame.
// local
func gsHeaderFrames(sid int64, block string, off int64, maxFrame int64, es bool, first bool, acc []string) string {
	n := alLen(block)
	take := gc.imin(alWrap((n - off)), maxFrame)
	last := (alWrap((off + take)) >= n)
	flags := (func() any { if (alTruthy(first) && alTruthy(es)) { return 1 }; return 0 }() | func() any { if alTruthy(last) { return 4 }; return 0 }())
	frame := h2.acrH2EncodeFrame(
		func() any { if alTruthy(first) { return 1 }; return 9 }(),
		flags,
		sid,
		alSub(block, off, alWrap((off + take))),
	)
	acc1 := alCons(frame, acc)
	if alTruthy(last) {
		return bytesConcat(reverse(acc1))
	} else {
		return gsHeaderFrames(sid, block, alWrap((off + take)), maxFrame, es, nil, acc1)
	}
}

// HPACK-encode pairs (advancing the encoder state in wire order) and queue the header frames.
// local
// !caps: !e
func gsEmitHeaders(st GsConn, sid int64, pairs []struct{ Head string; Tail string }, es bool) GsConn {
	enc := h2.acrH2HpackEncode(gsconnEnc(st), pairs, true)
	return gsPush(
		gsconnWithEnc(st, alTail(enc)),
		gsHeaderFrames(sid, alHead(enc), 0, gsconnPeerMaxFrame(st), es, true, nil),
	)
}

// Validated custom trailer pairs from handler metadata (same rules as client metadata).
// local
func gsCustomPairs(md map[string]string) []struct{ Head string; Tail string } {
	return gc.mdToWire(md, mapKeys(md), nil)
}

// Trailer pairs carrying grpc-status, an optional percent-encoded grpc-message, and custom metadata.
// local
func gsStatusPairs(status int64, message string, md map[string]string) []struct{ Head string; Tail string } {
	base := func() any { if (alLen(message) == 0) { return []any{alCons("grpc-status", alStr(status))} }; return []any{alCons("grpc-status", alStr(status)), alCons("grpc-message", grpcPctEncode(message))} }()
	return append(base, gsCustomPairs(md))
}

// Initial response header pairs for a gRPC response.
// local
func gsRespPairs() []struct{ Head string; Tail string } {
	return []any{
		alCons(":status", "200"),
		alCons("content-type", "application/grpc"),
		alCons("grpc-accept-encoding", "identity"),
	}
}

// Tell a waiting streaming handler whether its emit succeeded.
// local
// !caps: !actors
func gsAck(w *struct{ Head AlPid[GsAck]; Tail int64 }, ok bool) bool {
	if (w == nil) {
		_ = nil
	} else {
		send(alHead(w), GsAckOk{Token: alTail(w), Ok: ok})
	}
	return true
}

// Forget stream sid: cancel its handler watcher and release any waiting emit.
// local
// !caps: (!actors !e)
func gsDrop(st GsConn, sid int64) GsConn {
	ss := gsconnStreams(st)
	if (!(alHas(ss, sid))) {
		return st
	} else {
		s := alGet(ss, sid)
		w := gsstreamWatcher(s)
		if (w == nil) {
			_ = nil
		} else {
			send(w, GsWatchCancel{})
		}
		gsAck(gsstreamWaiter(s), nil)
		return gsconnWithStreams(st, alDel(ss, sid))
	}
}

// Reset stream sid with err-code and forget it.
// local
// !caps: (!actors !e)
func gsReset(st GsConn, sid int64, errCode int64) GsConn {
	return gsDrop(gsPush(st, h2.acrH2FrameRstStream(sid, errCode)), sid)
}

// Send an HTTP-level error response (no gRPC status) and end the stream.
// local
// !caps: !e
func gsHttpError(st GsConn, sid int64, status int64) GsConn {
	return gsEmitHeaders(
		st,
		sid,
		[]any{alCons(":status", alStr(status)), alCons("content-type", "text/plain")},
		true,
	)
}

// Send a trailers-only gRPC response (HEADERS with :status 200, grpc-status and END_STREAM).
// local
// !caps: !e
func gsTrailersOnly(st GsConn, sid int64, status int64, message string, md map[string]string) GsConn {
	return gsEmitHeaders(st, sid, append(gsRespPairs(), gsStatusPairs(status, message, md)), true)
}

// Reject a new stream before its body: answer with a trailers-only status, and when the client is
// still sending, reset with NO_ERROR so it stops (the stream is then forgotten).
// local
// !caps: (!actors !e)
func gsReject(st GsConn, sid int64, es bool, status int64, message string) GsConn {
	st1 := gsTrailersOnly(st, sid, status, message, map[any]any{})
	return gsDrop(
		func() any { if alTruthy(es) { return st1 }; return gsPush(st1, h2.acrH2FrameRstStream(sid, 0)) }(),
		sid,
	)
}

// Reject with an HTTP status (405, 415) in the same way.
// local
// !caps: (!actors !e)
func gsRejectHttp(st GsConn, sid int64, es bool, status int64) GsConn {
	st1 := gsHttpError(st, sid, status)
	return gsDrop(
		func() any { if alTruthy(es) { return st1 }; return gsPush(st1, h2.acrH2FrameRstStream(sid, 0)) }(),
		sid,
	)
}

// Store an updated stream record.
// local
// !caps: !e
func gsPut(st GsConn, sid int64, s GsStream) GsConn {
	return gsconnWithStreams(st, alPut(gsconnStreams(st), sid, s))
}

// Largest DATA payload sent per frame, whatever SETTINGS_MAX_FRAME_SIZE the peer allows, so one frame
// can never overshoot the per-iteration drain cap.
// local
func gsDataFrameMax() int64 {
	return 16384
}

// Send one DATA frame for stream s when windows allow, returning the updated connection and stream.
// local
// !caps: !e
func gsSendOne(st GsConn, sid int64, s GsStream) GsPass {
	out := gsstreamOut(s)
	if (out == nil) {
		return makeGspass(st, nil)
	} else {
		head := alHead(out)
		off := gsstreamOutOff(s)
		rem := alWrap((alLen(head) - off))
		avail := gc.imin(
			gc.imin(gsconnConnSendWin(st), gsstreamSendWin(s)),
			gc.imin(gc.imin(gsconnPeerMaxFrame(st), gsDataFrameMax()), rem),
		)
		if (avail <= 0) {
			return makeGspass(st, nil)
		} else {
			noff := alWrap((off + avail))
			done := (noff >= alLen(head))
			s1 := makeGsstream(
				gsstreamPath(s),
				gsstreamHeaders(s),
				gsstreamChunks(s),
				gsstreamRecvBytes(s),
				gsstreamRecvWin(s),
				gsstreamUnacked(s),
				gsstreamRemoteClosed(s),
				gsstreamWatcher(s),
				alWrap((gsstreamSendWin(s) - avail)),
				gsstreamRespStarted(s),
				func() any { if alTruthy(done) { return alTail(out) }; return out }(),
				func() any { if alTruthy(done) { return 0 }; return noff }(),
				alWrap((gsstreamOutBytes(s) - avail)),
				gsstreamTrailers(s),
				gsstreamFinished(s),
				gsstreamWaiter(s),
				gsstreamDeadline(s),
				gsstreamRxAt(s),
			)
			st1 := gsPush(
				gsBump(gsconnWithConnSendWin(st, alWrap((gsconnConnSendWin(st) - avail)))),
				h2.acrH2EncodeFrame(0, 0, sid, alSub(head, off, noff)),
			)
			return makeGspass(gsPut(st1, sid, s1), true)
		}
	}
}

// After DATA progress: release an emit waiter below the bound, and once all bytes are out send
// the pending trailers with END_STREAM and forget the (now closed) stream.
// local
// !caps: (!actors !e)
func gsStreamTail(st GsConn, sid int64) GsConn {
	ss := gsconnStreams(st)
	if (!(alHas(ss, sid))) {
		return st
	} else {
		s := alGet(ss, sid)
		w := gsstreamWaiter(s)
		s1 := func() any {
			if ((!(w == nil)) && (gsstreamOutBytes(s) < gsEmitBound())) {
				gsAck(w, true)
				return gsstreamWithWaiter(s, nil)
			} else {
				return s
			}
		}()
		st1 := gsPut(st, sid, s1)
		trl := gsstreamTrailers(s1)
		if ((gsstreamOut(s1) == nil) && (!(trl == nil))) {
			return gsDrop(gsEmitHeaders(st1, sid, trl, true), sid)
		} else {
			return st1
		}
	}
}

// One round-robin pass sending at most one DATA frame per stream in sids.
// local
// !caps: (!actors !e)
func gsDrainPass(st GsConn, sids []int64, progressed bool) GsPass {
	if (sids == nil) {
		return makeGspass(st, progressed)
	} else {
		sid := alHead(sids)
		ss := gsconnStreams(st)
		if (!(alHas(ss, sid))) {
			return gsDrainPass(st, alTail(sids), progressed)
		} else {
			r := gsSendOne(st, sid, alGet(ss, sid))
			st1 := gsStreamTail(gspassSt(r), sid)
			return gsDrainPass(st1, alTail(sids), alOr(progressed, func() any { return gspassProgressed(r) }))
		}
	}
}

// Most response DATA bytes queued by one drain, so the coordinator returns to its loop (deadlines,
// resets, window updates) between socket writes to a slow reader.
// local
func gsDrainCap() int64 {
	return 1048576
}

// Drain passes until nothing progresses or gs-drain-cap bytes left the connection window since win0.
// local
// !caps: (!actors !e)
func gsDrainFrom(st GsConn, win0 int64) GsConn {
	r := gsDrainPass(st, mapKeys(gsconnStreams(st)), nil)
	if (alTruthy(gspassProgressed(r)) &&
		(alWrap((win0 - gsconnConnSendWin(gspassSt(r)))) < gsDrainCap())) {
		return gsDrainFrom(gspassSt(r), win0)
	} else {
		return gspassSt(r)
	}
}

// Send queued DATA round-robin until everything is out, the windows block, or the drain cap is hit.
// local
// !caps: (!actors !e)
func gsDrain(st GsConn) GsConn {
	return gsDrainFrom(st, gsconnConnSendWin(st))
}

// True when some stream still has queued DATA the current windows allow sending.
// local
// !caps: !e
func gsSendableP(st GsConn, ks []int64) bool {
	if ((ks == nil) || (gsconnConnSendWin(st) <= 0)) {
		return nil
	} else if alTruthy(func() any {
		s := alGet(gsconnStreams(st), alHead(ks))
		return ((!(gsstreamOut(s) == nil)) && (gsstreamSendWin(s) > 0))
	}()) {
		return true
	} else {
		return gsSendableP(st, alTail(ks))
	}
}

// Queue one encoded gRPC message on stream sid, sending the response HEADERS first if needed.
// local
// !caps: !e
func gsQueueMsg(st GsConn, sid int64, s GsStream, wire string) GsConn {
	st1 := func() any { if alTruthy(gsstreamRespStarted(s)) { return st }; return gsEmitHeaders(st, sid, gsRespPairs(), nil) }()
	s1 := makeGsstream(
		gsstreamPath(s),
		gsstreamHeaders(s),
		gsstreamChunks(s),
		gsstreamRecvBytes(s),
		gsstreamRecvWin(s),
		gsstreamUnacked(s),
		gsstreamRemoteClosed(s),
		gsstreamWatcher(s),
		gsstreamSendWin(s),
		true,
		append(gsstreamOut(s), []any{wire}),
		gsstreamOutOff(s),
		alWrap((gsstreamOutBytes(s) + alLen(wire))),
		gsstreamTrailers(s),
		gsstreamFinished(s),
		gsstreamWaiter(s),
		gsstreamDeadline(s),
		gsstreamRxAt(s),
	)
	return gsPut(st1, sid, s1)
}

// Handle a streamed message from a server-streaming handler.
// local
// !caps: (!actors !e)
func gsOnEmit(st GsConn, sid int64, data string, replyTo AlPid[GsAck], token int64) GsConn {
	ss := gsconnStreams(st)
	waiter := alCons(replyTo, token)
	if ((!(alHas(ss, sid))) ||
		alTruthy(gsstreamFinished(alGet(ss, sid))) ||
		(!(gsstreamWaiter(alGet(ss, sid)) == nil))) {
		gsAck(waiter, nil)
		return st
	} else if (alLen(data) > grpcserveroptsMaxSend(gsconnOpts(st))) {
		gsAck(waiter, nil)
		return gsOnFinish(st, sid, 8, "response message exceeds max send message size", "", nil, map[any]any{})
	} else {
		_ = pb.grpcEncodeFrame(nil, data)
		if false {
			gsAck(waiter, nil)
			return gsOnFinish(st, sid, 8, "response message exceeds gRPC framing limit", "", nil, map[any]any{})
		}
		if false {
			st1 := gsQueueMsg(st, sid, alGet(ss, sid), wire)
			s1 := alGet(gsconnStreams(st1), sid)
			st2 := gsPut(st1, sid, gsstreamWithWaiter(s1, waiter))
			return gsDrain(st2)
		}
		panic("non-exhaustive")
	}
}

// Handle a handler's final status: the first one wins; unary success sends HEADERS + DATA + trailers,
// and any status before response headers becomes a trailers-only response.
// local
// !caps: (!actors !e)
func gsOnFinish(st GsConn, sid int64, status int64, message string, payload string, unary bool, md map[string]string) GsConn {
	ss := gsconnStreams(st)
	if ((!(alHas(ss, sid))) || alTruthy(gsstreamFinished(alGet(ss, sid)))) {
		return st
	} else {
		tooBig := alAnd(
			unary,
			func() any {
				return ((status == 0) && (alLen(payload) > grpcserveroptsMaxSend(gsconnOpts(st))))
			},
		)
		framed := func() any {
			if (alTruthy(unary) && (status == 0) && (!alTruthy(tooBig))) {
				_ = pb.grpcEncodeFrame(nil, payload)
				if false {
					return w
				}
				if false {
					return nil
				}
				return nil
			} else {
				return ""
			}
		}()
		status1 := func() any { if (alTruthy(tooBig) || (framed == nil)) { return 8 }; return status }()
		message1 := func() any {
			if alTruthy(tooBig) {
				return "response exceeds max send message size"
			} else if (framed == nil) {
				return "response exceeds gRPC framing limit"
			} else {
				return message
			}
		}()
		wire := func() any { if (framed == nil) { return "" }; return framed }()
		st1 := gsBump(func() any { if (alLen(wire) > 0) { return gsQueueMsg(st, sid, alGet(ss, sid), wire) }; return st }())
		s1 := alGet(gsconnStreams(st1), sid)
		if ((!alTruthy(gsstreamRespStarted(s1))) && (gsstreamOut(s1) == nil)) {
			return gsDrop(gsTrailersOnly(st1, sid, status1, message1, md), sid)
		} else {
			return gsDrain(
				gsPut(
					st1,
					sid,
					gsstreamWithFinished(gsstreamWithTrailers(s1, gsStatusPairs(status1, message1, md)), true),
				),
			)
		}
	}
}

// Run a unary handler in its actor and report its final status and payload.
// local
// !caps: (!io !actors !e)
func gsRunUnary(coord AlPid[GsMsg], sid int64, f func(string, map[string]string) GrpcReply, req string, md map[string]string) bool {
	r := f(req, md)
	send(
		coord,
		GsFinish{Sid: sid, Status: grpcreplyStatus(r), Message: grpcreplyMessage(r), Payload: grpcreplyPayload(r), Unary: true, Trailers: grpcreplyTrailers(r)},
	)
	return true
}

// Run a server-streaming handler in its actor with a synchronous emit, then report its final status.
// local
// !caps: (!io !actors !e)
func gsRunStream(coord AlPid[GsMsg], sid int64, f func(string, map[string]string, GrpcEmitter) GrpcStatus, req string, md map[string]string) bool {
	var me AlPid[GsAck] = self()
	r := f(req, md, makeGrpcemitter(coord, sid, me))
	send(
		coord,
		GsFinish{Sid: sid, Status: grpcstatusStatus(r), Message: grpcstatusMessage(r), Payload: "", Unary: nil, Trailers: grpcstatusTrailers(r)},
	)
	return true
}

// Run a typed unary handler for stream sid, for a GsDispatchOf thunk: !e publishes the handler's
// capabilities, so a typed server dispatches its methods with no dynamic call at all.
// !caps: (!io !actors !e)
func grpcDispatchUnary(coord AlPid[GsMsg], sid int64, f func(string, map[string]string) GrpcReply, req string, md map[string]string) bool {
	return gsRunUnary(coord, sid, f, req, md)
}

// Run a typed server-streaming handler for stream sid, for a GsDispatchOf thunk.
// !caps: (!io !actors !e)
func grpcDispatchStream(coord AlPid[GsMsg], sid int64, f func(string, map[string]string, GrpcEmitter) GrpcStatus, req string, md map[string]string) bool {
	return gsRunStream(coord, sid, f, req, md)
}

// Discard acknowledgements from earlier emits without extending the current wait.
// local
// !caps: (!io !actors)
func gsAwaitEmit(coord AlPid[GsMsg], sid int64, token int64, until int64) bool {
	left := gc.msUntil(until, net.acrMonotonicNs())
	if (left == 0) {
		send(coord, GsEmitCancel{Sid: sid, Token: token})
		return nil
	} else {
		__xar_msg := alRecvTimeout(left) // recv-match
		if __xar_msg == nil {
			send(coord, GsEmitCancel{Sid: sid, Token: token})
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(GsAckOk); ok {
				tok := __xar_v.Token
				_ = tok
				ok := __xar_v.Ok
				_ = ok
				if (tok == token) {
					return ok
				}
			}
			if _, ok := __xar_m.(GsAckOk); ok {
				return gsAwaitEmit(coord, sid, token, until)
			}
			panic("non-exhaustive")
		}
	}
}

// Wait for this emit only. Timeout retracts its waiter by terminating the stream if still pending.
// !caps: (!io !actors)
func grpcEmit(em GrpcEmitter, msg string) bool {
	coord := grpcemitterCoord(em)
	sid := grpcemitterSid(em)
	token := net.acrMonotonicNs()
	send(coord, GsEmit{Sid: sid, Data: msg, ReplyTo: grpcemitterMe(em), Token: token})
	return gsAwaitEmit(coord, sid, token, alWrap((token + 60000000000)))
}

// Run the method registered at path (unary or server-streaming) for stream sid. The route table
// publishes its handlers' effects through !e, so the call is statically checked and never dynamic.
// local
// !caps: (!io !actors !e)
func gsRunHandler(coord AlPid[GsMsg], sid int64, routes GrpcRoutesOf, path string, req string, md map[string]string) bool {
	if alHas(grpcroutesofUnary(routes), path) {
		return gsRunUnary(coord, sid, grpcunarymF(alGet(grpcroutesofUnary(routes), path)), req, md)
	} else {
		return gsRunStream(coord, sid, grpcstreammF(alGet(grpcroutesofStream(routes), path)), req, md)
	}
}

// Placeholder thunk stored by a route-table dispatch source; it is never called.
// local
// !caps: !e
func gsNoDispatch(coord AlPid[GsMsg], sid int64, path string, req string, md map[string]string) bool {
	return nil
}

// Start the method a dispatch source names for stream sid, in the handler actor itself.
// local
// !caps: (!io !actors !e)
func gsRunDisp(disp GsDisp, coord AlPid[GsMsg], sid int64, path string, req string, md map[string]string) bool {
	if alTruthy(gsdispUseRoutes(disp)) {
		return gsRunHandler(coord, sid, gsdispRoutes(disp), path, req, md)
	} else {
		return gsdispThunk(disp)(coord, sid, path, req, md)
	}
}

// Kill the handler and exit only once it is really gone (a handler in dirty I/O dies late), so the
// watcher's exit, which frees the coordinator's in-flight slot, never precedes the handler's.
// local
// !caps: (!actors !try)
func gsKillHandler(hp AlPid[GsAck]) AlSym {
	sup.exitActor(hp, alSym("kill"))
	__xar_msg := alRecv() // recv-match
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		p := alHead(alTail(__xar_msg))
		_ = p
		if alEqual(p, hp) {
			return alSym("cancelled")
		}
	}
	panic("non-exhaustive")
}

// Translate handler crashes and cancel the handler if its stream or coordinator goes away.
// local
// !caps: (!actors !try)
func gsWatch(coord AlPid[GsMsg], sid int64, hp AlPid[GsAck]) AlSym {
	__xar_msg := alRecv() // recv-match
	if _, ok := __xar_msg.(GsHandlerFin); ok {
		return alSym("done")
	}
	if _, ok := __xar_msg.(GsWatchCancel); ok {
		return gsKillHandler(hp)
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		p := alHead(alTail(__xar_msg))
		_ = p
		if alEqual(p, coord) {
			return gsKillHandler(hp)
		}
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		p := alHead(alTail(__xar_msg))
		_ = p
		if alEqual(p, hp) {
			if alTruthy(gt.grpcSend(
				coord,
				GsFinish{Sid: sid, Status: 2, Message: "handler crashed", Payload: "", Unary: nil, Trailers: map[any]any{}},
			)) {
				_ = nil
			} else {
				sup.exitActor(coord, alSym("kill"))
			}
			return alSym("crashed")
		}
	}
	panic("non-exhaustive")
}

// Spawn a watcher that spawns, monitors and supervises the handler actor for stream sid.
// local
// !caps: (!io !actors !e !try)
func gsSpawnHandler(coord AlPid[GsMsg], sid int64, dispatch GsDisp, path string, req string, md map[string]string) AlPid[GsWatchMsg] {
	return spawn(
		func() any {
			var wme AlPid[GsWatchMsg] = self()
			var hp AlPid[GsAck] = spawn(
				func() any {
					gsRunDisp(dispatch, coord, sid, path, req, md)
					send(wme, GsHandlerFin{})
					return alSym("done")
				},
				nil,
			)
			monitor(hp)
			monitor(coord)
			return gsWatch(coord, sid, hp)
		},
		nil,
	)
}

// Handler metadata: request headers with "-bin" values decoded, client-sent grpc-peer-cert-bin
// removed, and the verified mTLS client certificate (DER) added under grpc-peer-cert-bin.
// local
// !caps: !e
func gsHandlerMd(st GsConn, hdrs map[string]string) map[string]string {
	md := gc.mdDecode(alDel(alDel(hdrs, "grpc-peer-cert-bin"), "grpc-peer-cert"))
	if (alLen(gsconnPeerCert(st)) == 0) {
		return md
	} else {
		return alPut(md, "grpc-peer-cert-bin", gsconnPeerCert(st))
	}
}

// Calculate one RPC deadline from the first HEADERS, including the configured server cap.
// Clamps effective duration to 1_000_000_000 ms (~11.5 days) so ns conversion never wraps i64.
// local
// !caps: !e
func gsDeadline(st GsConn, hdrs map[string]string, atNs int64) int64 {
	cap_2 := grpcserveroptsMaxHandlerMs(gsconnOpts(st))
	tmo := func() any { if alHas(hdrs, "grpc-timeout") { return grpcParseTimeout(alGet(hdrs, "grpc-timeout")) }; return -1 }()
	eff0 := func() any {
		if (tmo < 0) {
			if (cap_2 > 0) {
				return cap_2
			} else {
				return -1
			}
		} else if (cap_2 > 0) {
			return gc.imin(cap_2, tmo)
		} else {
			return tmo
		}
	}()
	eff := func() any { if (eff0 > 1000000000) { return 1000000000 }; return eff0 }()
	if (eff < 0) {
		return 0
	} else {
		return alWrap((atNs + alWrap((eff * 1000000))))
	}
}

// Detect expiration without treating the zero sentinel as an elapsed deadline.
// local
func gsExpiredP(s GsStream, now int64) bool {
	return ((gsstreamDeadline(s) > 0) && (gsstreamDeadline(s) <= now))
}

// Drop unsent DATA at expiration. Reset if sending trailers would leave a partial gRPC message.
// local
// !caps: (!actors !e)
func gsExpire(st GsConn, sid int64, s GsStream) GsConn {
	if (!alTruthy(gsstreamRespStarted(s))) {
		return gsReject(st, sid, gsstreamRemoteClosed(s), 4, "deadline exceeded")
	} else if (gsstreamOutOff(s) > 0) {
		return gsReset(st, sid, 8)
	} else {
		return gsDrop(gsEmitHeaders(st, sid, gsStatusPairs(4, "deadline exceeded", map[any]any{}), true), sid)
	}
}

// Validate a complete request body (exactly one uncompressed message within max-recv, else INTERNAL or
// RESOURCE_EXHAUSTED), then start the handler actor unless max-streams handlers are already live.
// local
// !caps: (!io !actors !e !try)
func gsDispatchBody(st GsConn, sid int64, s0 GsStream, body string) GsConn {
	_ = pb.grpcDecodeStream(body)
	if false {
		return gsDrop(
			gsTrailersOnly(st, sid, 13, alCat("malformed grpc request frame: ", e), map[any]any{}),
			sid,
		)
	}
	if false {
		if (!(alLen(frames) == 1)) {
			return gsDrop(
				gsTrailersOnly(
					st,
					sid,
					13,
					alCat("unary request must carry exactly one message, got ", alStr(alLen(frames))),
					map[any]any{},
				),
				sid,
			)
		} else if alTruthy(pb.grpcframeCompressed(alHead(frames))) {
			return gsDrop(
				gsTrailersOnly(st, sid, 13, "compressed message without grpc-encoding", map[any]any{}),
				sid,
			)
		} else if (alLen(pb.grpcframePayload(alHead(frames))) > grpcserveroptsMaxRecv(gsconnOpts(st))) {
			return gsDrop(
				gsTrailersOnly(st, sid, 8, "request exceeds max receive message size", map[any]any{}),
				sid,
			)
		} else if (alLen(gsconnWatchers(st)) >= grpcserveroptsMaxStreams(gsconnOpts(st))) {
			return gsDrop(gsTrailersOnly(st, sid, 14, "too many in-flight handlers", map[any]any{}), sid)
		} else {
			md := gsHandlerMd(st, gsstreamHeaders(s0))
			if alTruthy(gsExpiredP(s0, net.acrMonotonicNs())) {
				return gsExpire(st, sid, s0)
			} else {
				w := gsSpawnHandler(
					self(),
					sid,
					gsconnRoutesDispatch(st),
					gsstreamPath(s0),
					pb.grpcframePayload(alHead(frames)),
					md,
				)
				monitor(w)
				return gsPut(
					gsBump(gsconnWithWatchers(st, alPut(gsconnWatchers(st), w, true))),
					sid,
					gsstreamWithWatcher(s0, w),
				)
			}
		}
	}
	panic("non-exhaustive")
}

// Dispatch a stream whose request is complete; only a started handler counts as idle-budget progress,
// so malformed or empty requests cannot keep a connection alive.
// local
// !caps: (!io !actors !e !try)
func gsDispatch(st GsConn, sid int64, s GsStream) GsConn {
	if alTruthy(gsExpiredP(s, net.acrMonotonicNs())) {
		return gsExpire(st, sid, s)
	} else {
		return gsDispatchBody(st, sid, gsstreamWithChunks(s, nil), bytesConcat(reverse(gsstreamChunks(s))))
	}
}

// Open a validated new stream: answer HTTP and gRPC protocol errors at once, otherwise record it
// (dispatching immediately when the HEADERS already ended the stream).
// local
// !caps: (!io !actors !e !try)
func gsOpenStream(st GsConn, sid int64, pairs []struct{ Head string; Tail string }, es bool, atNs int64) GsConn {
	r := gc.gsReqHdrs(pairs)
	ps := gc.gsreqhdrsPseudo(r)
	hs := gc.gsreqhdrsHeaders(r)
	path := alMapGetOr(ps, ":path", "")
	tmoS := alMapGetOr(hs, "grpc-timeout", "")
	enc := alMapGetOr(hs, "grpc-encoding", "identity")
	if (!(alEqual(gc.gsreqhdrsErr(r), ""))) {
		return gsPush(st, h2.acrH2FrameRstStream(sid, 1))
	} else if (!(alEqual(alGet(ps, ":method"), "POST"))) {
		return gsRejectHttp(st, sid, es, 405)
	} else if (!(alTruthy(gc.grpcContentTypeP(alMapGetOr(hs, "content-type", ""))))) {
		return gsRejectHttp(st, sid, es, 415)
	} else if (!(alEqual(alMapGetOr(hs, "te", ""), "trailers"))) {
		return gsReject(st, sid, es, 13, "te: trailers required")
	} else if (!(alEqual(enc, "identity"))) {
		return gsReject(st, sid, es, 12, alCat("unsupported grpc-encoding ", enc))
	} else if (alHas(hs, "grpc-timeout") && (grpcParseTimeout(tmoS) < 0)) {
		return gsReject(st, sid, es, 13, "malformed grpc-timeout")
	} else if (!(alHas(gsconnRoutesPaths(st), path))) {
		return gsReject(st, sid, es, 12, alCat("unknown method ", path))
	} else {
		s := makeGsstream(
			path,
			hs,
			nil,
			0,
			gsStreamWindow(),
			0,
			es,
			nil,
			gsconnPeerInitWin(st),
			nil,
			nil,
			0,
			0,
			nil,
			nil,
			nil,
			gsDeadline(st, hs, atNs),
			atNs,
		)
		st1 := gsPut(st, sid, s)
		if alTruthy(gsExpiredP(s, net.acrMonotonicNs())) {
			return gsExpire(st1, sid, s)
		} else if alTruthy(es) {
			return gsDispatch(st1, sid, s)
		} else {
			return st1
		}
	}
}

// Decode before admitting the stream, since all header blocks share a dynamic table.
// local
// !caps: (!io !actors !e !try)
func gsFinishHeaders(st GsConn, sid int64, block string, es bool, atNs int64) *GsConn {
	_ = gc.gsHpackDecode(gsconnDec(st), block, 0, 0, 0, 0, nil)
	if false {
		return gsFatal(st, 9, detail)
	}
	if false {
		st1 := gsconnWithDec(st, dec1)
		ss := gsconnStreams(st1)
		if alHas(ss, sid) {
			s := alGet(ss, sid)
			if alTruthy(gsstreamRemoteClosed(s)) {
				return gsReset(st1, sid, 5)
			} else if (!alTruthy(es)) {
				return gsReset(st1, sid, 1)
			} else if (!(alEqual(gc.gsreqhdrsErr(
				gc.gsParseHdrs(
					pairs,
					true,
					nil,
					gc.makeGsreqhdrs("", map[any]any{}, map[any]any{}),
					map[any]any{},
				),
			), ""))) {
				return gsReset(st1, sid, 1)
			} else {
				s1 := gsstreamWithRemoteClosed(s, true)
				return gsDispatch(gsPut(st1, sid, s1), sid, s1)
			}
		} else if ((sid & 1) == 0) {
			return gsFatal(st1, 1, "even stream id from client")
		} else if (sid <= gsconnLastSid(st1)) {
			return gsPush(st1, h2.acrH2FrameRstStream(sid, 5))
		} else {
			st2 := gsconnWithLastSid(st1, sid)
			if alTruthy(gsconnGoawayIn(st2)) {
				return gsPush(st2, h2.acrH2FrameRstStream(sid, 7))
			} else if ((alLen(gsconnStreams(st2)) >= grpcserveroptsMaxStreams(gsconnOpts(st2))) ||
				(alLen(gsconnWatchers(st2)) >= grpcserveroptsMaxStreams(gsconnOpts(st2)))) {
				return gsPush(st2, h2.acrH2FrameRstStream(sid, 7))
			} else {
				return gsOpenStream(st2, sid, pairs, es, atNs)
			}
		}
	}
	panic("non-exhaustive")
}

// Handle HEADERS: start a CONTINUATION sequence or finish the block now.
// local
// !caps: (!io !actors !e !try)
func gsOnHeaders(st GsConn, frame h2.H2frame, atNs int64) *GsConn {
	flags := h2.h2frameFlags(frame)
	sid := h2.h2frameStreamId(frame)
	es := (!((flags & 1) == 0))
	block := gc.stripHeaders(flags, h2.h2framePayload(frame))
	if ((flags & 4) == 0) {
		return gsconnWithContAt(
			gsconnWithContEs(gsconnWithContChunks(gsconnWithContSid(st, sid), []any{block}), es),
			atNs,
		)
	} else {
		return gsFinishHeaders(st, sid, block, es, atNs)
	}
}

// Handle a frame while a header block is open: only CONTINUATION on the same stream is legal, and
// blocks over 64 frames or 256 KiB are refused (ENHANCE_YOUR_CALM).
// local
// !caps: (!io !actors !e !try)
func gsOnContinuation(st GsConn, frame h2.H2frame) *GsConn {
	sid := gsconnContSid(st)
	if ((!(h2.h2frameFtype(frame) == 9)) || (!(h2.h2frameStreamId(frame) == sid))) {
		return gsFatal(st, 1, "expected CONTINUATION")
	} else {
		chunks := alCons(h2.h2framePayload(frame), gsconnContChunks(st))
		if ((alLen(chunks) > 64) || (gc.chunksLen(chunks, 0) > 262144)) {
			return gsFatal(st, 11, "header block too large")
		} else if ((h2.h2frameFlags(frame) & 4) == 0) {
			return gsconnWithContChunks(st, chunks)
		} else {
			es := gsconnContEs(st)
			return gsFinishHeaders(
				gsconnWithContEs(gsconnWithContChunks(gsconnWithContSid(st, 0), nil), nil),
				sid,
				bytesConcat(reverse(chunks)),
				es,
				gsconnContAt(st),
			)
		}
	}
}

// Credit the connection receive window once a quarter of it has been consumed.
// local
// !caps: !e
func gsCreditConn(st GsConn, n int64) GsConn {
	un := alWrap((gsconnConnUnacked(st) + n))
	if (un >= alWrap(alDiv(gsConnWindow(), 4))) {
		return gsPush(
			gsconnWithConnUnacked(gsconnWithConnRecvWin(st, alWrap((gsconnConnRecvWin(st) + un))), 0),
			h2.acrH2FrameWindowUpdate(0, un),
		)
	} else {
		return gsconnWithConnUnacked(st, un)
	}
}

// Request body bytes that count as one unit of idle-budget progress, so a 1-byte trickle cannot
// keep an otherwise idle connection alive.
// local
func gsRxUnit() int64 {
	return 16384
}

// Record one progress event (first SETTINGS, handler start or finish, response DATA, request body).
// local
// !caps: !e
func gsBump(st GsConn) GsConn {
	return gsconnWithActivity(st, alWrap((gsconnActivity(st) + 1)))
}

// Count accepted request body bytes, recording progress once per gs-rx-unit bytes.
// local
// !caps: !e
func gsRxCredit(st GsConn, n int64) GsConn {
	total := alWrap((gsconnRxProgress(st) + n))
	if (total >= gsRxUnit()) {
		return gsBump(gsconnWithRxProgress(st, 0))
	} else {
		return gsconnWithRxProgress(st, total)
	}
}

// Handle DATA: enforce connection and stream receive windows, the request size bound and stream
// state, buffer the body, return window credit, and dispatch on END_STREAM.
// local
// !caps: (!io !actors !e !try)
func gsOnData(st GsConn, frame h2.H2frame, atNs int64) *GsConn {
	sid := h2.h2frameStreamId(frame)
	flags := h2.h2frameFlags(frame)
	payload := h2.h2framePayload(frame)
	n := alLen(payload)
	es := (!((flags & 1) == 0))
	cwin := alWrap((gsconnConnRecvWin(st) - n))
	if (cwin < 0) {
		return gsFatal(st, 3, "connection receive window exceeded")
	} else {
		st0 := gsCreditConn(gsconnWithConnRecvWin(st, cwin), n)
		ss := gsconnStreams(st0)
		if ((!(alHas(ss, sid))) && alTruthy(gsIdleSidP(st0, sid))) {
			return gsFatal(st0, 1, "DATA on idle stream")
		} else if (!(alHas(ss, sid))) {
			return st0
		} else if alTruthy(gsstreamRemoteClosed(alGet(ss, sid))) {
			return gsReset(st0, sid, 5)
		} else if (alWrap((gsstreamRecvWin(alGet(ss, sid)) - n)) < 0) {
			return gsReset(st0, sid, 3)
		} else {
			s := alGet(ss, sid)
			data := gc.stripData(flags, payload)
			total := alWrap((gsstreamRecvBytes(s) + alLen(data)))
			if (total > alWrap((grpcserveroptsMaxRecv(gsconnOpts(st0)) + 5))) {
				return gsReject(st0, sid, es, 8, "request exceeds max receive message size")
			} else {
				un := alWrap((gsstreamUnacked(s) + n))
				credit := ((!alTruthy(es)) && (un >= alWrap(alDiv(gsStreamWindow(), 4))))
				s1 := makeGsstream(
					gsstreamPath(s),
					gsstreamHeaders(s),
					func() any { if (alLen(data) > 0) { return alCons(data, gsstreamChunks(s)) }; return gsstreamChunks(s) }(),
					total,
					alWrap((alWrap((gsstreamRecvWin(s) - n)) + func() any { if alTruthy(credit) { return un }; return 0 }())),
					func() any { if alTruthy(credit) { return 0 }; return un }(),
					es,
					gsstreamWatcher(s),
					gsstreamSendWin(s),
					gsstreamRespStarted(s),
					gsstreamOut(s),
					gsstreamOutOff(s),
					gsstreamOutBytes(s),
					gsstreamTrailers(s),
					gsstreamFinished(s),
					gsstreamWaiter(s),
					gsstreamDeadline(s),
					func() any { if (alLen(data) > 0) { return atNs }; return gsstreamRxAt(s) }(),
				)
				st1 := gsPut(
					gsRxCredit(
						func() any { if alTruthy(credit) { return gsPush(st0, h2.acrH2FrameWindowUpdate(sid, un)) }; return st0 }(),
						alLen(data),
					),
					sid,
					s1,
				)
				if alTruthy(es) {
					return gsDispatch(st1, sid, s1)
				} else {
					return st1
				}
			}
		}
	}
}

// Add delta to every stream send window, reporting whether any exceeds 2^31 - 1.
// local
func gsAdjustWins(ss map[int64]GsStream, ks []int64, delta int64, over bool) struct{ Head map[int64]GsStream; Tail bool } {
	if (ks == nil) {
		return alCons(ss, over)
	} else {
		s := alGet(ss, alHead(ks))
		nw := alWrap((gsstreamSendWin(s) + delta))
		return gsAdjustWins(
			alPut(ss, alHead(ks), gsstreamWithSendWin(s, nw)),
			alTail(ks),
			delta,
			alOr(over, func() any { return (nw > 2147483647) }),
		)
	}
}

// Apply SETTINGS entries from off (RFC 9113 Section 6.5.2), returning the first error code or 0.
// local
// !caps: !e
func gsSettingsLoop(st GsConn, p string, off int64) GsSet {
	if (off >= alLen(p)) {
		return makeGsset(0, st)
	} else {
		id := gc.rdU16(p, off)
		v := gc.rdU32(p, alWrap((off + 2)))
		next := alWrap((off + 6))
		if (id == 1) {
			return gsSettingsLoop(gsconnWithEnc(st, h2.acrH2HpackSetProtoMax(gsconnEnc(st), v)), p, next)
		} else if ((id == 2) && (v > 1)) {
			return makeGsset(1, st)
		} else if (id == 4) {
			if (v > 2147483647) {
				return makeGsset(3, st)
			} else {
				delta := alWrap((v - gsconnPeerInitWin(st)))
				ss := gsconnStreams(st)
				adj := gsAdjustWins(ss, mapKeys(ss), delta, nil)
				if alTruthy(alTail(adj)) {
					return makeGsset(3, st)
				} else {
					return gsSettingsLoop(gsconnWithPeerInitWin(gsconnWithStreams(st, alHead(adj)), v), p, next)
				}
			}
		} else if (id == 5) {
			if ((v < 16384) || (v > 16777215)) {
				return makeGsset(1, st)
			} else {
				return gsSettingsLoop(gsconnWithPeerMaxFrame(st, v), p, next)
			}
		} else {
			return gsSettingsLoop(st, p, next)
		}
	}
}

// True for a stream ID that is still idle: every even ID (the server never pushes) and every odd ID
// above the highest one the client opened (RFC 9113 Sections 5.1 and 5.1.1).
// local
// !caps: !e
func gsIdleSidP(st GsConn, sid int64) bool {
	return (((sid & 1) == 0) || (sid > gsconnLastSid(st)))
}

// Handle WINDOW_UPDATE for the connection or one stream, then send any DATA it unblocked.
// local
// !caps: (!io !actors !try !e)
func gsOnWindowUpdate(st GsConn, sid int64, inc int64) *GsConn {
	ss := gsconnStreams(st)
	if ((inc == 0) && (sid == 0)) {
		return gsFatal(st, 1, "zero connection WINDOW_UPDATE")
	} else if ((inc == 0) && (!(alHas(ss, sid))) && alTruthy(gsIdleSidP(st, sid))) {
		return gsFatal(st, 1, "WINDOW_UPDATE on idle stream")
	} else if (inc == 0) {
		return gsReset(st, sid, 1)
	} else if (sid == 0) {
		nw := alWrap((gsconnConnSendWin(st) + inc))
		if (nw > 2147483647) {
			return gsFatal(st, 3, "connection window overflow")
		} else {
			return gsDrain(gsconnWithConnSendWin(st, nw))
		}
	} else if alHas(ss, sid) {
		nw := alWrap((gsstreamSendWin(alGet(ss, sid)) + inc))
		if (nw > 2147483647) {
			return gsReset(st, sid, 3)
		} else {
			return gsDrain(gsPut(st, sid, gsstreamWithSendWin(alGet(ss, sid), nw)))
		}
	} else if alTruthy(gsIdleSidP(st, sid)) {
		return gsFatal(st, 1, "WINDOW_UPDATE on idle stream")
	} else {
		return st
	}
}

// Dispatch one validated frame by type; nil means the connection was torn down.
// local
// !caps: (!io !actors !e !try)
func gsOnFrame(st GsConn, frame h2.H2frame, atNs int64) *GsConn {
	ftype := h2.h2frameFtype(frame)
	flags := h2.h2frameFlags(frame)
	sid := h2.h2frameStreamId(frame)
	payload := h2.h2framePayload(frame)
	if (!(gsconnContSid(st) == 0)) {
		return gsOnContinuation(st, frame)
	} else if ((!alTruthy(gsconnGotSettings(st))) && (!((ftype == 4) && ((flags & 1) == 0)))) {
		return gsFatal(st, 1, "first frame must be SETTINGS")
	} else if (ftype == 0) {
		return gsOnData(st, frame, atNs)
	} else if (ftype == 1) {
		return gsOnHeaders(st, frame, atNs)
	} else if (ftype == 3) {
		if ((!(alHas(gsconnStreams(st), sid))) && alTruthy(gsIdleSidP(st, sid))) {
			return gsFatal(st, 1, "RST_STREAM on idle stream")
		} else {
			return gsDrop(st, sid)
		}
	} else if (ftype == 4) {
		if (!((flags & 1) == 0)) {
			return st
		} else {
			r := gsSettingsLoop(
				func() any { if alTruthy(gsconnGotSettings(st)) { return st }; return gsBump(gsconnWithGotSettings(st, true)) }(),
				payload,
				0,
			)
			if (gssetErr(r) == 0) {
				return gsDrain(gsPush(gssetSt(r), h2.acrH2FrameSettingsAck()))
			} else {
				return gsFatal(st, gssetErr(r), "invalid SETTINGS")
			}
		}
	} else if (ftype == 5) {
		return gsFatal(st, 1, "PUSH_PROMISE from client")
	} else if (ftype == 6) {
		if ((flags & 1) == 0) {
			return gsPush(st, h2.acrH2FramePing(payload, true))
		} else {
			return st
		}
	} else if (ftype == 7) {
		return gsconnWithGoawayIn(st, true)
	} else if (ftype == 8) {
		return gsOnWindowUpdate(st, sid, (gc.rdU32(payload, 0) & 2147483647))
	} else if (ftype == 9) {
		return gsFatal(st, 1, "unexpected CONTINUATION")
	} else {
		return st
	}
}

// Cancel every live handler watcher and release every waiting emit.
// local
// !caps: (!actors !e)
func gsCancelAll(st GsConn, ks []int64) bool {
	if (ks == nil) {
		return true
	} else {
		gsDrop(st, alHead(ks))
		return gsCancelAll(st, alTail(ks))
	}
}

// Socket writes are split into chunks of this size so the write budget bounds progress, not volume.
// local
func gsWriteChunk() int64 {
	return 262144
}

// Connection write budget per chunk once SETTINGS arrived: a peer that accepts no bytes for 10 s is
// dead. It never depends on any stream's RPC deadline; expired RPCs are ended per stream instead.
// local
func gsWriteMs() int64 {
	return 10000
}

// Write data from off in gs-write-chunk pieces, each under its own ms budget.
// local
// !caps: (!io !actors !try)
func gsWriteLoop(tr h2.H2transport, data string, off int64, ms int64) bool {
	if (off >= alLen(data)) {
		return true
	} else {
		end := gc.imin(alLen(data), alWrap((off + gsWriteChunk())))
		return (alTruthy(gt.trWriteAll(tr, alSub(data, off, end), ms)) &&
			alTruthy(gsWriteLoop(tr, data, end, ms)))
	}
}

// Flush the output buffer under budget ms (at least 1).
// local
// !caps: (!io !actors !try !e)
func gsWriteOutMs(st GsConn, ms int64) bool {
	wb := gsconnWbuf(st)
	if (wb == nil) {
		return true
	} else {
		return gsWriteLoop(
			gsconnTr(st),
			bytesConcat(reverse(wb)),
			0,
			func() any { if (ms < 1) { return 1 }; return ms }(),
		)
	}
}

// Flush the output buffer: bounded by the preface deadline until SETTINGS arrived, then by the
// per-chunk connection write budget.
// local
// !caps: (!io !actors !try !e)
func gsWriteOut(st GsConn) bool {
	return gsWriteOutMs(
		st,
		func() any { if alTruthy(gsconnGotSettings(st)) { return gsWriteMs() }; return gc.msUntil(gsconnPrefaceUntil(st), net.acrMonotonicNs()) }(),
	)
}

// Tear the connection down: cancel handlers and close the transport exactly once.
// local
// !caps: (!io !actors !try !e)
func gsShutdown(st GsConn) bool {
	gsCancelAll(st, mapKeys(gsconnStreams(st)))
	return gt.trClose(gsconnTr(st))
}

// Connection error: queue GOAWAY with code and detail, write it (1 s budget: the peer may be the
// reason the connection is going away), and tear down (always nil).
// local
// !caps: (!io !actors !try !e)
func gsFatal(st GsConn, code int64, detail string) *GsConn {
	st1 := gsPush(st, h2.acrH2FrameGoaway(gsconnLastSid(st), code, detail))
	gsWriteOutMs(st1, 1000)
	gsShutdown(st1)
	return nil
}

// Idle budget of a connection in nanoseconds.
// local
// !caps: !e
func gsIdleNs(st GsConn) int64 {
	return alWrap((grpcserveroptsIdleMs(gsconnOpts(st)) * 1000000))
}

// True for a stream still waiting for its request (no END_STREAM yet, so no handler).
// local
func gsAwaitingP(s GsStream) bool {
	return ((!alTruthy(gsstreamRemoteClosed(s))) && (gsstreamWatcher(s) == nil))
}

// True for an incomplete request that received no bytes for the idle budget.
// local
func gsStalledP(s GsStream, now int64, idleNs int64) bool {
	return (alTruthy(gsAwaitingP(s)) && (alWrap((gsstreamRxAt(s) + idleNs)) <= now))
}

// Expire all due RPCs and cancel stalled requests before processing another frame or handler output.
// local
// !caps: (!actors !e)
func gsExpireDue(st GsConn, keys []int64, now int64) GsConn {
	if (keys == nil) {
		return st
	} else {
		sid := alHead(keys)
		s := alGet(gsconnStreams(st), sid)
		return gsExpireDue(
			func() any {
				if alTruthy(gsExpiredP(s, now)) {
					return gsExpire(st, sid, s)
				} else if alTruthy(gsStalledP(s, now, gsIdleNs(st))) {
					return gsReject(st, sid, nil, 1, "request idle timeout")
				} else {
					return st
				}
			}(),
			alTail(keys),
			now,
		)
	}
}

// Recheck expiry after a blocking receive, before accepting new work for any stream.
// local
// !caps: (!io !actors !e)
func gsCheckDeadlines(st GsConn) GsConn {
	return gsExpireDue(st, mapKeys(gsconnStreams(st)), net.acrMonotonicNs())
}

// Bound the next blocking operation by the earliest RPC deadline or stalled-request cutoff.
// local
func gsNextDeadline(streams map[int64]GsStream, keys []int64, until int64, idleNs int64) int64 {
	if (keys == nil) {
		return until
	} else {
		s := alGet(streams, alHead(keys))
		d := gsstreamDeadline(s)
		u1 := func() any { if (d > 0) { return gc.imin(until, d) }; return until }()
		u2 := func() any { if alTruthy(gsAwaitingP(s)) { return gc.imin(u1, alWrap((gsstreamRxAt(s) + idleNs))) }; return u1 }()
		return gsNextDeadline(streams, alTail(keys), u2, idleNs)
	}
}

// True when some stream's handler is still running: the connection then never counts as idle.
// local
func gsBusyP(streams map[int64]GsStream, keys []int64) bool {
	if (keys == nil) {
		return nil
	} else if alTruthy(func() any {
		s := alGet(streams, alHead(keys))
		return ((!(gsstreamWatcher(s) == nil)) && (!alTruthy(gsstreamFinished(s))))
	}()) {
		return true
	} else {
		return gsBusyP(streams, alTail(keys))
	}
}

// Retract a timed-out emit, leaving a later emit's waiter untouched.
// local
// !caps: (!actors !e)
func gsCancelEmit(st GsConn, sid int64, token int64) GsConn {
	s := alMapGetOr(gsconnStreams(st), sid, nil)
	if (s == nil) {
		return st
	} else {
		w := gsstreamWaiter(s)
		if ((!(w == nil)) && (alTail(w) == token)) {
			return gsReset(st, sid, 8)
		} else {
			return st
		}
	}
}

// Forget a handler watcher that exited, freeing its in-flight handler slot.
// local
// !caps: !e
func gsWatcherDown(st GsConn, w AlPid[GsWatchMsg]) GsConn {
	return gsconnWithWatchers(st, alDel(gsconnWatchers(st), w))
}

// Handle protocol input, actor exits and timers while the coordinator owns the transport. seen is the
// activity count at the last progress mark; an idle connection is closed with GOAWAY(NO_ERROR), and a
// header block left unfinished (CONTINUATION pending) for 2 s is GOAWAY(PROTOCOL_ERROR).
// local
// !caps: (!io !actors !e !try)
func gsLoop(st GsConn, reader AlPid[GsReadAck], seen int64) AlSym {
	now := net.acrMonotonicNs()
	init := (!alTruthy(gsconnGotSettings(st)))
	inCont := (!(gsconnContSid(st) == 0))
	contUntil := func() any { if alTruthy(inCont) { return alWrap((gsconnContAt(st) + 2000000000)) }; return 0 }()
	s0 := gsDrain(gsExpireDue(st, mapKeys(gsconnStreams(st)), now))
	busy := gsBusyP(gsconnStreams(s0), mapKeys(gsconnStreams(s0)))
	s := func() any { if (alTruthy(busy) || (!(gsconnActivity(s0) == seen))) { return gsconnWithProgressAt(s0, now) }; return s0 }()
	ss := gsconnStreams(s)
	idleNs := gsIdleNs(s)
	idleAt := alWrap((gsconnProgressAt(s) + idleNs))
	baseUntil := func() any { if alTruthy(init) { return gsconnPrefaceUntil(s) }; return idleAt }()
	until := func() any {
		if alTruthy(gsSendableP(s, mapKeys(ss))) {
			return now
		} else {
			return gsNextDeadline(
				ss,
				mapKeys(ss),
				func() any { if alTruthy(inCont) { return gc.imin(baseUntil, contUntil) }; return baseUntil }(),
				idleNs,
			)
		}
	}()
	if (alTruthy(init) && (now >= gsconnPrefaceUntil(s))) {
		gsShutdown(s)
		return alSym("preface-timeout")
	} else if (alTruthy(inCont) && (now >= contUntil)) {
		gsFatal(s, 1, "header block timeout")
		return alSym("header-timeout")
	} else if ((!alTruthy(init)) && (!alTruthy(busy)) && (now >= idleAt)) {
		gsFatal(s, 0, "idle timeout")
		return alSym("idle-timeout")
	} else if (!alTruthy(gsWriteOut(s))) {
		gsShutdown(s)
		return alSym("write-failed")
	} else {
		s1 := gsconnWithWbuf(s, nil)
		r := func() any {
			__xar_msg := alRecvTimeout(gc.msUntil(until, net.acrMonotonicNs())) // recv-match
			if __xar_msg == nil {
				return s1
			} else {
				__xar_m := alAt(__xar_msg, 1)
				if __xar_v, ok := __xar_m.(GsInFrame); ok {
					frame := __xar_v.Frame
					_ = frame
					atNs := __xar_v.AtNs
					_ = atNs
					if alTruthy(gt.grpcSend(reader, GsReadNext{})) {
						return gsOnFrame(gsCheckDeadlines(s1), frame, atNs)
					} else {
						gsShutdown(s1)
						return nil
					}
				}
				if __xar_v, ok := __xar_m.(GsInEnd); ok {
					code := __xar_v.Code
					_ = code
					detail := __xar_v.Detail
					_ = detail
					if (code == 0) {
						gsShutdown(s1)
						return nil
					} else {
						return gsFatal(s1, code, detail)
					}
				}
				if (alIsPair(__xar_m) &&
					(alHead(__xar_m) == alSym("down")) &&
					(alIsPair(alTail(__xar_m)) &&
						(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
					p := alHead(alTail(__xar_m))
					_ = p
					if alEqual(p, reader) {
						gsShutdown(s1)
						return nil
					}
				}
				if (alIsPair(__xar_m) &&
					(alHead(__xar_m) == alSym("down")) &&
					(alIsPair(alTail(__xar_m)) &&
						(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
					p := alHead(alTail(__xar_m))
					_ = p
					return gsWatcherDown(s1, p)
				}
				if __xar_v, ok := __xar_m.(GsEmit); ok {
					sid := __xar_v.Sid
					_ = sid
					data := __xar_v.Data
					_ = data
					replyTo := __xar_v.ReplyTo
					_ = replyTo
					token := __xar_v.Token
					_ = token
					return gsOnEmit(gsCheckDeadlines(s1), sid, data, replyTo, token)
				}
				if __xar_v, ok := __xar_m.(GsEmitCancel); ok {
					sid := __xar_v.Sid
					_ = sid
					token := __xar_v.Token
					_ = token
					return gsCancelEmit(s1, sid, token)
				}
				if __xar_v, ok := __xar_m.(GsFinish); ok {
					sid := __xar_v.Sid
					_ = sid
					status := __xar_v.Status
					_ = status
					message := __xar_v.Message
					_ = message
					payload := __xar_v.Payload
					_ = payload
					unary := __xar_v.Unary
					_ = unary
					md := __xar_v.Trailers
					_ = md
					return gsOnFinish(gsCheckDeadlines(s1), sid, status, message, payload, unary, md)
				}
				if _, ok := __xar_m.(GsStop); ok {
					return gsFatal(s1, 0, "server shutdown")
				}
				return nil
			}
		}()
		if (r == nil) {
			return alSym("closed")
		} else if (alTruthy(gsconnGoawayIn(r)) && (alLen(gsconnStreams(r)) == 0)) {
			gsWriteOutMs(r, 1000)
			gsShutdown(r)
			return alSym("goaway")
		} else {
			return gsLoop(r, reader, gsconnActivity(s))
		}
	}
}

// Run one server connection: spawn its frame reader, send SETTINGS and the connection window
// increment, then enter the coordinator loop.
// local
// !caps: (!io !actors !e !try)
func gsConnRun(tr h2.H2transport, dispatch GsDisp, paths map[string]bool, opts GrpcServerOpts, peerCert string) AlSym {
	var me AlPid[GsMsg] = self()
	now := net.acrMonotonicNs()
	until := alWrap((now + 2000000000))
	var reader AlPid[GsReadAck] = spawn(
		func() any {
			monitor(me)
			gt.trWatch(tr)
			return gsReaderPreface(tr, "", me)
		},
		nil,
	)
	init := alCat(h2.acrH2FrameSettings([]any{alCons(3, grpcserveroptsMaxStreams(opts)), alCons(4, gsStreamWindow()), alCons(6, 65536)}), h2.acrH2FrameWindowUpdate(0, alWrap((gsConnWindow() - 65535))))
	st := makeGsconn(
		tr,
		h2.acrH2HpackNew(4096),
		h2.acrH2HpackNew(4096),
		map[any]any{},
		0,
		0,
		nil,
		nil,
		gsConnWindow(),
		0,
		65535,
		65535,
		16384,
		nil,
		nil,
		[]any{init},
		dispatch,
		paths,
		opts,
		peerCert,
		until,
		0,
		now,
		0,
		0,
		map[any]any{},
	)
	monitor(reader)
	return gsLoop(st, reader, 0)
}

// Live connections: coordinator pid to its transport (closed by the manager if the coordinator crashes).
type GsConns = map[AlPid[GsMsg]]h2.H2transport

// Server manager state: routes, bounds, live connections, and the count of acceptor loops (the h2c
// accept loop or the TLS handshake pool) that have not reported done.
type GsMgr struct {
	RoutesDispatch GsDisp
	RoutesPaths map[string]bool
	Opts GrpcServerOpts
	Conns GsConns
	Loops int64
}

func makeGsmgr(routesDispatch GsDisp, routesPaths map[string]bool, opts GrpcServerOpts, conns GsConns, loops int64) GsMgr {
	return GsMgr{RoutesDispatch: routesDispatch, RoutesPaths: routesPaths, Opts: opts, Conns: conns, Loops: loops}
}

// Live connections per server.
// local
func gsConnCap() int64 {
	return 256
}

// Ask every connection coordinator to stop.
// local
// !caps: (!actors !try)
func gsStopConns(ks []AlPid[GsMsg]) bool {
	if (ks == nil) {
		return true
	} else {
		if alTruthy(gt.grpcSend(alHead(ks), GsStop{})) {
			_ = nil
		} else {
			sup.exitActor(alHead(ks), alSym("kill"))
		}
		return gsStopConns(alTail(ks))
	}
}

// Forget a coordinator that went down; one that did not exit normally may not have closed its
// transport, so a helper actor closes it (without blocking the manager on an unresponsive transport).
// local
// !caps: (!io !actors !try)
func gsConnDown(conns GsConns, p AlPid[GsMsg], reason AlSym) GsConns {
	if (!(alHas(conns, p))) {
		return conns
	} else {
		tr := alGet(conns, p)
		if alEq(reason, alSym("normal")) {
			_ = nil
		} else {
			spawn(
				func() any {
					return gt.trClose(tr)
				},
				nil,
			)
		}
		return alDel(conns, p)
	}
}

// Drain after stop: refuse late-accepted transports and wait (bounded by deadline-ns) until every
// acceptor loop reported done and every connection is down.
// local
// !caps: (!io !actors !try !e)
func gsMgrDrain(m GsMgr, deadlineNs int64) bool {
	left := alWrap(alDiv(alWrap((deadlineNs - net.acrMonotonicNs())), 1000000))
	done := ((alLen(gsmgrConns(m)) == 0) && (gsmgrLoops(m) <= 0))
	if (alTruthy(done) || (left <= 0)) {
		return done
	} else {
		__xar_msg := alRecvTimeout(left) // recv-match
		if __xar_msg == nil {
			return gsMgrDrain(m, deadlineNs)
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(GsMgrAccept); ok {
				acceptor := __xar_v.Acceptor
				_ = acceptor
				deadline := __xar_v.Deadline
				_ = deadline
				gt.grpcSend(acceptor, GsAcceptAcked{Deadline: deadline, Owned: nil})
				return gsMgrDrain(m, deadlineNs)
			}
			if _, ok := __xar_m.(GsMgrAcceptorDone); ok {
				return gsMgrDrain(gsmgrWithLoops(m, alWrap((gsmgrLoops(m) - 1))), deadlineNs)
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				reason := alHead(alTail(alTail(__xar_m)))
				_ = reason
				return gsMgrDrain(gsmgrWithConns(m, gsConnDown(gsmgrConns(m), p, reason)), deadlineNs)
			}
			panic("non-exhaustive")
		}
	}
}

// Admit one handed-off transport: spawn and monitor its coordinator unless the server is at its
// connection cap or the offer already expired; the acceptor closes the transport when not owned.
// local
// !caps: (!io !actors !e !try)
func gsMgrAdmit(m GsMgr, tr h2.H2transport, pc string, acceptor AlPid[GsAcceptAck], deadline int64) GsMgr {
	if ((!(net.acrMonotonicNs() < deadline)) || (alLen(gsmgrConns(m)) >= gsConnCap())) {
		gt.grpcSend(acceptor, GsAcceptAcked{Deadline: deadline, Owned: nil})
		return m
	} else {
		dispatch := gsmgrRoutesDispatch(m)
		paths := gsmgrRoutesPaths(m)
		opts := gsmgrOpts(m)
		var c AlPid[GsMsg] = spawn(
			func() any {
				return gsConnRun(tr, dispatch, paths, opts, pc)
			},
			nil,
		)
		monitor(c)
		if alTruthy(gt.grpcSend(acceptor, GsAcceptAcked{Deadline: deadline, Owned: true})) {
			_ = nil
		} else if alTruthy(gt.grpcSend(c, GsStop{})) {
			_ = nil
		} else {
			sup.exitActor(c, alSym("kill"))
		}
		return gsmgrWithConns(m, alPut(gsmgrConns(m), c, tr))
	}
}

// Manager loop: spawns and monitors one coordinator per accepted transport and stops them all on
// GsMgrStop, replying once draining completes.
// local
// !caps: (!io !actors !e !try)
func gsMgrLoop(m GsMgr) AlSym {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(GsMgrAccept); ok {
		tr := __xar_v.Tr
		_ = tr
		pc := __xar_v.PeerCert
		_ = pc
		acceptor := __xar_v.Acceptor
		_ = acceptor
		deadline := __xar_v.Deadline
		_ = deadline
		return gsMgrLoop(gsMgrAdmit(m, tr, pc, acceptor, deadline))
	}
	if _, ok := __xar_msg.(GsMgrAcceptorDone); ok {
		return gsMgrLoop(gsmgrWithLoops(m, alWrap((gsmgrLoops(m) - 1))))
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		p := alHead(alTail(__xar_msg))
		_ = p
		reason := alHead(alTail(alTail(__xar_msg)))
		_ = reason
		return gsMgrLoop(gsmgrWithConns(m, gsConnDown(gsmgrConns(m), p, reason)))
	}
	if __xar_v, ok := __xar_msg.(GsMgrStop); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		gsStopConns(mapKeys(gsmgrConns(m)))
		ok := gsMgrDrain(
			m,
			alWrap((net.acrMonotonicNs() + alWrap((alWrap((grpcserveroptsHandshakeMs(gsmgrOpts(m)) + 3000)) * 1000000)))),
		)
		gt.grpcSend(replyTo, GsMgrStopped{Ok: ok})
		return alSym("stopped")
	}
	panic("non-exhaustive")
}

// Most TLS handshakes in flight at once, matching the live-connection cap; sockets accepted beyond
// it are closed at once.
// local
func gsHsCap() int64 {
	return 256
}

// In-flight TLS handshakes: handshake actor to the accepted socket the loop still owns.
type GsHs = map[AlPid[GsAcceptAck]]int64

// One TLS handshake actor: run the parsed server profile (ALPN h2 enforced) on one accepted socket,
// release it from the accept loop, then hand the link to the manager.
// local
// !caps: (!io !fs-ro !actors !try)
func gsTlsHsOne(fd int64, cfg tls.Tlsservercfg, tmo int64, mgr AlPid[GsMgrMsg], lp AlPid[GsPoolMsg]) AlSym {
	link := tlsLink(tls.acrTlsAcceptFdOpts(fd, cfg, tmo))
	var me AlPid[GsAcceptAck] = self()
	gt.grpcSend(lp, GsHsDone{Acceptor: me})
	if (link == nil) {
		return alSym("failed")
	} else {
		gsHandoff(mgr, grpctlslinkTransport(link), grpctlslinkPeerCert(link))
		return alSym("accepted")
	}
}

// Forget finished handshakes whose reports already arrived, without blocking. A handshake actor that
// died without reporting may still own its socket, which is closed here.
// local
// !caps: (!io !actors)
func gsHsReap(hs GsHs) GsHs {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return hs
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(GsHsDone); ok {
			a := __xar_v.Acceptor
			_ = a
			return gsHsReap(alDel(hs, a))
		}
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			a := alHead(alTail(__xar_m))
			_ = a
			if alHas(hs, a) {
				net.acrTcpClose(alGet(hs, a))
			}
			return gsHsReap(alDel(hs, a))
		}
		panic("non-exhaustive")
	}
}

// Close every in-flight handshake socket so a stopping server never waits for slow clients.
// local
// !caps: !io
func gsHsCancel(hs GsHs, ks []AlPid[GsAcceptAck]) bool {
	if (ks == nil) {
		return true
	} else {
		net.acrTcpClose(alGet(hs, alHead(ks)))
		return gsHsCancel(hs, alTail(ks))
	}
}

// Wait (bounded by until) for cancelled handshake actors to report or exit.
// local
// !caps: (!io !actors)
func gsHsDrain(hs GsHs, until int64) bool {
	left := gc.msUntil(until, net.acrMonotonicNs())
	if ((alLen(hs) == 0) || (left == 0)) {
		return (alLen(hs) == 0)
	} else {
		__xar_msg := alRecvTimeout(left) // recv-match
		if __xar_msg == nil {
			return gsHsDrain(hs, until)
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(GsHsDone); ok {
				a := __xar_v.Acceptor
				_ = a
				return gsHsDrain(alDel(hs, a), until)
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				a := alHead(alTail(__xar_m))
				_ = a
				return gsHsDrain(alDel(hs, a), until)
			}
			panic("non-exhaustive")
		}
	}
}

// TLS accept loop: accept raw TCP sockets like h2c and give each its own handshake actor, at most
// gs-hs-cap at once (excess and, once the listener closes, in-flight handshake sockets are closed).
// local
// !caps: (!io !fs-ro !actors !try)
func gsTlsAcceptLoop(lfd int64, cfg tls.Tlsservercfg, tmo int64, mgr AlPid[GsMgrMsg], hs GsHs) AlSym {
	fd := net.acrTcpAcceptOpt(lfd, -1)
	hs1 := gsHsReap(hs)
	if (!(fd == nil)) {
		if (alLen(hs1) >= gsHsCap()) {
			net.acrTcpClose(fd)
			return gsTlsAcceptLoop(lfd, cfg, tmo, mgr, hs1)
		} else {
			var lp AlPid[GsPoolMsg] = self()
			var a AlPid[GsAcceptAck] = spawn(
				func() any {
					monitor(mgr)
					return gsTlsHsOne(fd, cfg, tmo, mgr, lp)
				},
				nil,
			)
			monitor(a)
			return gsTlsAcceptLoop(lfd, cfg, tmo, mgr, alPut(hs1, a, fd))
		}
	} else if (net.acrTcpReadOpt(lfd, 0, 0) == nil) {
		gsHsCancel(hs1, mapKeys(hs1))
		gsHsDrain(hs1, alWrap((net.acrMonotonicNs() + 2000000000)))
		gt.grpcSend(mgr, GsMgrAcceptorDone{})
		return alSym("stopped")
	} else {
		{
			__xar_msg := alRecvTimeout(20) // recv-match
			if __xar_msg == nil {
				_ = nil
			} else {
			}
		}
		return gsTlsAcceptLoop(lfd, cfg, tmo, mgr, hs1)
	}
}

// Transfer a transport only after acknowledged admission. The manager answers every offer, so waiting for
// that answer or its down notice keeps one owner: either a coordinator owns tr, or this acceptor closes it.
// local
// !caps: (!io !actors !try)
func gsHandoff(mgr AlPid[GsMgrMsg], tr h2.H2transport, pc string) bool {
	deadline := alWrap((net.acrMonotonicNs() + 1000000000))
	if (alTruthy(gt.grpcSend(mgr, GsMgrAccept{Tr: tr, PeerCert: pc, Acceptor: self(), Deadline: deadline})) &&
		alTruthy(func() any {
			__xar_msg := alRecv() // recv-match
			if __xar_v, ok := __xar_msg.(GsAcceptAcked); ok {
				d := __xar_v.Deadline
				_ = d
				owned := __xar_v.Owned
				_ = owned
				if (d == deadline) {
					return owned
				}
			}
			if (alIsPair(__xar_msg) &&
				(alHead(__xar_msg) == alSym("down")) &&
				(alIsPair(alTail(__xar_msg)) &&
					(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
				p := alHead(alTail(__xar_msg))
				_ = p
				if alEqual(p, mgr) {
					return nil
				}
			}
			return nil
		}())) {
		return true
	} else {
		gt.trClose(tr)
		return nil
	}
}

// Cleartext h2c accept loop: hand each accepted socket to the manager until the listener closes.
// local
// !caps: (!io !actors !try)
func gsTcpAcceptLoop(lfd int64, mgr AlPid[GsMgrMsg]) AlSym {
	fd := net.acrTcpAcceptOpt(lfd, -1)
	if (!(fd == nil)) {
		gsHandoff(mgr, h2.h2tcptransport(fd), "")
		return gsTcpAcceptLoop(lfd, mgr)
	} else if (net.acrTcpReadOpt(lfd, 0, 0) == nil) {
		gt.grpcSend(mgr, GsMgrAcceptorDone{})
		return alSym("stopped")
	} else {
		{
			__xar_msg := alRecvTimeout(20) // recv-match
			if __xar_msg == nil {
				_ = nil
			} else {
			}
		}
		return gsTcpAcceptLoop(lfd, mgr)
	}
}

// Spawn the server manager actor expecting loops acceptor-loop done reports.
// local
// !caps: (!io !actors !e !try)
func gsSpawnMgr(dispatch GsDisp, paths map[string]bool, opts GrpcServerOpts, loops int64) AlPid[GsMgrMsg] {
	return spawn(
		func() any {
			return gsMgrLoop(makeGsmgr(dispatch, paths, opts, map[any]any{}, loops))
		},
		nil,
	)
}

// Bind port (0 picks an ephemeral one) and run an h2c server over a dispatch source; nil when the
// port cannot be bound.
// local
// !caps: (!io !actors !e !try)
func gsStartH2c(port int64, disp GsDisp, paths map[string]bool, opts GrpcServerOpts) *GrpcServer {
	lr := net.acrTcpListenOpt(port)
	if (lr == nil) {
		return nil
	} else {
		lfd := alHead(lr)
		mgr := gsSpawnMgr(disp, paths, gsNormOpts(opts), 1)
		spawn(
			func() any {
				monitor(mgr)
				return gsTcpAcceptLoop(lfd, mgr)
			},
			nil,
		)
		return makeGrpcserver(lfd, alTail(lr), mgr)
	}
}

// Start a cleartext h2c gRPC server dispatching through a statically effect-checked thunk: paths
// names every method the server answers (anything else is UNIMPLEMENTED) and dispatch starts the
// method at path in its handler actor. No dynamic dispatch, whatever capabilities the handlers use.
// !caps: (!io !actors !e !try)
func grpcServerStartDispatchOpts(port int64, dispatch GsDispatchOf, paths map[string]bool, opts GrpcServerOpts) *GrpcServer {
	return gsStartH2c(port, makeGsdisp(dispatch, grpcNewRoutes(), nil), paths, opts)
}

// Start a cleartext h2c gRPC server on port (0 picks an ephemeral port) with explicit bounds.
// !caps: (!io !actors !e !try)
func grpcServerStartOpts(port int64, routes GrpcRoutesOf, opts GrpcServerOpts) *GrpcServer {
	return gsStartH2c(port, makeGsdisp(gsNoDispatch, routes, true), routePaths(routes), opts)
}

// Start a cleartext h2c gRPC server with default bounds.
// !caps: (!io !actors !e !try)
func grpcServerStart(port int64, routes GrpcRoutesOf) *GrpcServer {
	return grpcServerStartOpts(port, routes, grpcDefaultServerOpts())
}

// True for a TLS option value naming a supported key kind and cipher preference.
// local
func tlsOptsOk(key string, certDer string, topts map[AlSym]string) bool {
	kk := alMapGetOr(topts, alSym("key-kind"), "ed25519")
	cp := alMapGetOr(topts, alSym("cipher-pref"), "")
	return ((alLen(key) == 32) &&
		(alLen(certDer) > 0) &&
		(alEqual(kk, "ed25519") || alEqual(kk, "p256")) &&
		(alEqual(cp, "") || alEqual(cp, "aes128gcm") || alEqual(cp, "chacha20")))
}

// Handshake budget: a well-formed 'timeout-ms option (1..9 digits) or the server's handshake-ms;
// -1 when the option is malformed.
// local
func gsHsMs(topts map[AlSym]string, dflt int64) int64 {
	s := alMapGetOr(topts, alSym("timeout-ms"), "")
	if (!(alHas(topts, alSym("timeout-ms")))) {
		return dflt
	} else if ((alLen(s) == 0) || (alLen(s) > 9)) {
		return -1
	} else {
		return gc.parseDigits(s, 0, alLen(s), 0)
	}
}

// Bind port and run a TLS 1.3 ALPN h2 server over a dispatch source: the options are parsed once and
// one accept loop hands every socket to its own handshake actor. nil on invalid options or bind failure.
// local
// !caps: (!io !fs-ro !actors !e !try)
func gsStartTls(port int64, disp GsDisp, paths map[string]bool, certDer string, key string, topts map[AlSym]string, opts GrpcServerOpts) *GrpcServer {
	o := gsNormOpts(opts)
	tmo := gsHsMs(topts, grpcserveroptsHandshakeMs(o))
	cfg := func() any {
		if (alTruthy(tlsOptsOk(key, certDer, topts)) && (tmo > 0)) {
			r := xaTry(
				func() *tls.Tlsservercfg {
					return tls.acrTlsServerCfgOpts(certDer, key, alPut(topts, alSym("alpn"), "h2"))
				},
			)
			if (vecp(r) && alEq(alAt(r, 0), alSym("ok"))) {
				return alAt(r, 1)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}()
	if (cfg == nil) {
		return nil
	} else {
		lr := net.acrTcpListenOpt(port)
		if (lr == nil) {
			return nil
		} else {
			lfd := alHead(lr)
			mgr := gsSpawnMgr(disp, paths, o, 1)
			spawn(
				func() any {
					monitor(mgr)
					return gsTlsAcceptLoop(lfd, cfg, tmo, mgr, map[any]any{})
				},
				nil,
			)
			return makeGrpcserver(lfd, alTail(lr), mgr)
		}
	}
}

// Start a TLS 1.3 ALPN h2 gRPC server dispatching through a statically effect-checked thunk: cert-der
// and key (32-byte Ed25519 seed or P-256 scalar per 'key-kind) plus acr-tls-accept-opts options
// ('cipher-pref, 'client-ca-pem, 'require-client-cert for mTLS, 'timeout-ms); ALPN is always "h2".
// !caps: (!io !fs-ro !actors !e !try)
func grpcServerStartDispatchTlsOpts(port int64, dispatch GsDispatchOf, paths map[string]bool, certDer string, key string, topts map[AlSym]string, opts GrpcServerOpts) *GrpcServer {
	return gsStartTls(port, makeGsdisp(dispatch, grpcNewRoutes(), nil), paths, certDer, key, topts, opts)
}

// Start a TLS 1.3 ALPN h2 gRPC server from a route table, with explicit bounds.
// !caps: (!io !fs-ro !actors !e !try)
func grpcServerStartTlsOpts(port int64, routes GrpcRoutesOf, certDer string, key string, topts map[AlSym]string, opts GrpcServerOpts) *GrpcServer {
	return gsStartTls(
		port,
		makeGsdisp(gsNoDispatch, routes, true),
		routePaths(routes),
		certDer,
		key,
		topts,
		opts,
	)
}

// Start a TLS 1.3 ALPN h2 gRPC server with default bounds.
// !caps: (!io !fs-ro !actors !e !try)
func grpcServerStartTls(port int64, routes GrpcRoutesOf, certDer string, key string, topts map[AlSym]string) *GrpcServer {
	return grpcServerStartTlsOpts(port, routes, certDer, key, topts, grpcDefaultServerOpts())
}

// Bound port of a running server.
func grpcServerPort(srv GrpcServer) int64 {
	return grpcserverPort(srv)
}

// Stop a server: close the listener, GOAWAY and close every connection, and wait until acceptors and
// connections are gone; t on a timely shutdown. The caller's mailbox is left exactly as it was.
// !caps: (!io !actors)
func grpcServerStop(srv GrpcServer) bool {
	var me AlPid[GsMgrReply] = self()
	mgr := grpcserverMgr(srv)
	net.acrTcpClose(grpcserverLfd(srv))
	monitor(mgr)
	send(mgr, GsMgrStop{ReplyTo: me})
	__xar_msg := alRecvTimeout(30000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(GsMgrStopped); ok {
			ok := __xar_v.Ok
			_ = ok
			{
				__xar_msg_2 := alRecvTimeout(5000) // recv-match
				if __xar_msg_2 == nil {
					_ = nil
				} else {
					__xar_m_2 := alAt(__xar_msg_2, 1)
					if ((alIsPair(__xar_m_2) &&
							(alHead(__xar_m_2) == alSym("down")) &&
							(alIsPair(alTail(__xar_m_2)) &&
								(alIsPair(alTail(alTail(__xar_m_2))) && (alTail(alTail(alTail(__xar_m_2))) == nil)))) &&
						func() bool { p := alHead(alTail(__xar_m_2)); _ = p; return alEqual(p, mgr) }()) {
						p := alHead(alTail(__xar_m_2))
						_ = p
						_ = true
					}
				}
			}
			return ok
		}
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			if alEqual(p, mgr) {
				return nil
			}
		}
		panic("non-exhaustive")
	}
}

// Client response body bound (16 MiB plus framing).
// local
func grpcClientMaxBody() int64 {
	return 16777221
}

// Connect a cleartext h2c gRPC client to host:port; nil on failure.
// !caps: (!io !actors)
func grpcConnect(host string, port int64) *GrpcClient {
	fd := net.acrTcpConnectOpt(host, port, 10000)
	if (fd == nil) {
		return nil
	} else {
		tr := h2.h2tcptransport(fd)
		auth := alCat(host, ":", alStr(port))
		c := h2.acrH2ConnectTransportOpts(tr, auth, "http", grpcClientMaxBody())
		if (c == nil) {
			return nil
		} else {
			return makeGrpcclient(c, tr, nil, auth, 0, "", "")
		}
	}
}

// Connect a gRPC client over TLS 1.3 offering only ALPN "h2" (failing closed otherwise); opts are
// acr-tls-connect-opts options ('ca-pem or 'pin, 'cipher-pref, and the mTLS client identity).
// !caps: (!io !fs-ro !actors !try)
func grpcConnectTls(host string, port int64, sni string, opts map[AlSym]string) *GrpcClient {
	link := grpcH2ConnectTls(host, port, sni, opts)
	if (link == nil) {
		return nil
	} else {
		tr := grpctlslinkTransport(link)
		auth := alCat(func() any { if (alLen(sni) > 0) { return sni }; return host }(), ":", alStr(port))
		c := h2.acrH2ConnectTransportOpts(tr, auth, "https", grpcClientMaxBody())
		if (c == nil) {
			return nil
		} else {
			return makeGrpcclient(
				c,
				tr,
				grpctlslinkCtl(link),
				auth,
				grpctlslinkCipher(link),
				grpctlslinkAlpn(link),
				grpctlslinkPeerCert(link),
			)
		}
	}
}

// Request headers for a call: gRPC content-type, te: trailers, optional grpc-timeout, user agent,
// and validated custom metadata.
// local
func callHeaders(md map[string]string, timeoutMs int64) map[string]string {
	base := map[any]any{
		"content-type": "application/grpc",
		"te": "trailers",
		"user-agent": "alien-grpc/1.0",
	}
	b1 := func() any { if (timeoutMs > 0) { return alPut(base, "grpc-timeout", grpcFormatTimeout(timeoutMs)) }; return base }()
	return gc.pairsToMap(gc.mdToWire(md, mapKeys(md), nil), b1)
}

// Parse a grpc-status value: a decimal code, or -1 when malformed.
// local
func parseStatus(s string) int64 {
	if ((alLen(s) == 0) || (alLen(s) > 2)) {
		return -1
	} else {
		v := gc.parseDigits(s, 0, alLen(s), 0)
		if (v > 16) {
			return -1
		} else {
			return v
		}
	}
}

// Build a failed response for paths that have neither messages nor response metadata.
// macro
func grpcStreamError(code any, detail any) any {
	return alQuasiquote(alList(alSym("make-grpcstreamresponse"), alUnquote(code), alUnquote(detail), nil, alList(alSym("map")), alList(alSym("map"))))
}

// Interpret gRPC status and message framing. A valid terminal status takes precedence over HTTP
// fallback. H2Ok does not distinguish empty END_STREAM DATA from END_STREAM on initial headers.
// local
func interpret(res h2.H2result) GrpcStreamResponse {
	_ = res
	if false {
		headers := gc.mdDecode(hdrs)
		trailers := gc.mdDecode(trl)
		src := func() any { if ((alLen(trl) == 0) && (alLen(body) == 0)) { return hdrs }; return trl }()
		code := parseStatus(alMapGetOr(src, "grpc-status", ""))
		msg := grpcPctDecode(alMapGetOr(src, "grpc-message", ""))
		if ((!(status == 200)) && ((code < 0) || (code == 0))) {
			return makeGrpcstreamresponse(
				grpcHttpStatusToCode(status),
				alCat("HTTP status ", alStr(status)),
				nil,
				headers,
				trailers,
			)
		} else if ((!(alTruthy(gc.grpcContentTypeP(alMapGetOr(hdrs, "content-type", ""))))) &&
			((code < 0) || (code == 0))) {
			return makeGrpcstreamresponse(2, "invalid response content-type", nil, headers, trailers)
		} else if (code < 0) {
			return makeGrpcstreamresponse(13, "missing or malformed grpc-status", nil, headers, trailers)
		} else {
			_ = pb.grpcDecodeStream(body)
			if false {
				return makeGrpcstreamresponse(13, alCat("malformed grpc response frame: ", e), nil, headers, trailers)
			}
			if false {
				if alTruthy(framesCompressed(frames)) {
					return makeGrpcstreamresponse(13, "compressed message without grpc-encoding", nil, headers, trailers)
				} else {
					return makeGrpcstreamresponse(code, msg, framePayloads(frames, nil), headers, trailers)
				}
			}
			panic("non-exhaustive")
		}
	}
	if false {
		return grpcStreamError(
			func() any {
				if (code == 8) {
					return 1
				} else if (code == 7) {
					return 14
				} else {
					return 13
				}
			}(),
			alCat("stream reset (HTTP/2 error ", alStr(code), ")"),
		)
	}
	if false {
		return grpcStreamError(14, alCat("connection GOAWAY (HTTP/2 error ", alStr(code), ")"))
	}
	if false {
		if alEqual(detail, "request timeout") {
			return grpcStreamError(4, "deadline exceeded")
		} else {
			return grpcStreamError(14, detail)
		}
	}
	panic("non-exhaustive")
}

// True when any decoded frame sets the compressed flag.
// local
func framesCompressed(fs []pb.Grpcframe) bool {
	if (fs == nil) {
		return nil
	} else if alTruthy(pb.grpcframeCompressed(alHead(fs))) {
		return true
	} else {
		return framesCompressed(alTail(fs))
	}
}

// Payloads of decoded frames in order.
// local
func framePayloads(fs []pb.Grpcframe, acc []string) []string {
	if (fs == nil) {
		return reverse(acc)
	} else {
		return framePayloads(alTail(fs), alCons(pb.grpcframePayload(alHead(fs)), acc))
	}
}

// One-shot replies isolate late admission, completion and reset messages from the next call.
type GrpcCallReply interface {
	isGrpcCallReply()
}

type GrpcCallDone struct {
	From AlPid[GrpcCallReply]
	Res h2.H2result
}

func (GrpcCallDone) isGrpcCallReply() {}

// Use only the time left after H2 admission; every wait here ends by the deadline and a timed-out request
// is cancelled at once, so the proxy exits right after the deadline and its exit is always collectable.
// local
// !caps: (!io !actors)
func callH2(client h2.H2client, path string, body string, md map[string]string, timeoutP bool, until int64) h2.H2result {
	left := gc.msUntil(until, net.acrMonotonicNs())
	if (left == 0) {
		return h2.h2err("request timeout")
	} else {
		handle := h2.acrH2RequestAsyncWithin(
			client,
			"POST",
			path,
			callHeaders(md, func() any { if alTruthy(timeoutP) { return left }; return 0 }()),
			body,
			left,
		)
		remaining := gc.msUntil(until, net.acrMonotonicNs())
		r := func() any { if (remaining == 0) { return h2.h2err("request timeout") }; return h2.acrH2Await(handle, remaining) }()
		sid := h2.h2streamhandleStreamId(handle)
		{
			_ = r
			if false {
				if (alEqual(detail, "request timeout") && (sid >= 0)) {
					h2.acrH2CancelStream(client, sid)
				}
			} else {
				_ = nil
			}
		}
		return r
	}
}

// Check every byte of a request :path from i (visible non-space ASCII only, preventing header injection).
// local
func pathOkLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if alTruthy(func() any {
		c := alAt(s, i)
		return ((c >= 33) && (c <= 126))
	}()) {
		return pathOkLoop(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// True for a non-empty HTTP/2 :path beginning with '/' and holding only visible ASCII bytes.
// local
func grpcPathOk(path string) bool {
	return ((alLen(path) > 0) && (alAt(path, 0) == 47) && alTruthy(pathOkLoop(path, 0, alLen(path))))
}

// Upper bound on how long a call waits for its proxy's down notice after the reply or the deadline; the
// proxy exits right after replying, so this is reached only when the scheduler cannot run it for that long.
// local
func callReapMs() int64 {
	return 2000
}

// Consume the down notice of a proxy that is exiting, so no monitor message outlives the call.
// local
// !caps: !actors
func callReap(proxy AlPid[GrpcCallReply]) bool {
	__xar_msg := alRecvTimeout(callReapMs()) // recv-match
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

// After the caller's deadline: the proxy's own waits share it, so it now replies (a response that made the deadline
// by the proxy's clock is still returned) or exits without replying. Either way its down notice is consumed.
// local
// !caps: !actors
func callWindDown(proxy AlPid[GrpcCallReply]) h2.H2result {
	__xar_msg := alRecvTimeout(callReapMs()) // recv-match
	if __xar_msg == nil {
		return h2.h2err("request timeout")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(GrpcCallDone); ok {
			from := __xar_v.From
			_ = from
			r := __xar_v.Res
			_ = r
			if alEqual(from, proxy) {
				callReap(proxy)
				return r
			}
		}
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			if alEqual(p, proxy) {
				return h2.h2err("request timeout")
			}
		}
		panic("non-exhaustive")
	}
}

// Wait for the proxy's reply until the deadline, consuming its down notice on every path. A normal exit with
// no reply means the proxy saw the deadline first, so that is DEADLINE_EXCEEDED rather than a failure.
// local
// !caps: (!io !actors)
func callAwait(proxy AlPid[GrpcCallReply], until int64) h2.H2result {
	__xar_msg := alRecvTimeout(gc.msUntil(until, net.acrMonotonicNs())) // recv-match
	if __xar_msg == nil {
		return callWindDown(proxy)
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(GrpcCallDone); ok {
			from := __xar_v.From
			_ = from
			r := __xar_v.Res
			_ = r
			if alEqual(from, proxy) {
				callReap(proxy)
				return r
			}
		}
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			reason := alHead(alTail(alTail(__xar_m)))
			_ = reason
			if alEqual(p, proxy) {
				if alEq(reason, alSym("normal")) {
					return h2.h2err("request timeout")
				} else {
					return h2.h2err("request proxy failed")
				}
			}
		}
		panic("non-exhaustive")
	}
}

// Count admission and response time against one deadline in a monitored proxy actor, which absorbs every late H2
// reply and replies at most once, before the deadline. The caller's mailbox is left exactly as it was: the proxy's
// reply and down notice are both consumed.
// !caps: (!io !actors)
func grpcCallRaw(c GrpcClient, path string, body string, md map[string]string, timeoutMs int64) GrpcStreamResponse {
	if (!alTruthy(grpcPathOk(path))) {
		return grpcStreamError(3, "invalid grpc request path")
	} else {
		wait := func() any { if (timeoutMs > 0) { return gc.imin(timeoutMs, 86400000) }; return 3600000 }()
		until := alWrap((net.acrMonotonicNs() + alWrap((wait * 1000000))))
		var me AlPid[GrpcCallReply] = self()
		var proxy AlPid[GrpcCallReply] = spawn(
			func() any {
				r := callH2(grpcclientH2(c), path, body, md, (timeoutMs > 0), until)
				if (gc.msUntil(until, net.acrMonotonicNs()) > 0) {
					send(me, GrpcCallDone{From: self(), Res: r})
				}
				return alSym("done")
			},
			nil,
		)
		monitor(proxy)
		return interpret(callAwait(proxy, until))
	}
}

// Perform a server-streaming call returning every response message.
// !caps: (!io !actors)
func grpcCallStream(c GrpcClient, service string, method string, req string, md map[string]string, timeoutMs int64) GrpcStreamResponse {
	_ = pb.grpcEncodeFrame(nil, req)
	if false {
		return grpcStreamError(8, e)
	}
	if false {
		return grpcCallRaw(c, alCat("/", service, "/", method), wire, md, timeoutMs)
	}
	panic("non-exhaustive")
}

// Perform a unary call: a successful response must carry exactly one message.
// !caps: (!io !actors)
func grpcCall(c GrpcClient, service string, method string, req string, md map[string]string, timeoutMs int64) GrpcResponse {
	r := grpcCallStream(c, service, method, req, md, timeoutMs)
	msgs := grpcstreamresponseMessages(r)
	hs := grpcstreamresponseHeaders(r)
	ts := grpcstreamresponseTrailers(r)
	if (!(grpcstreamresponseStatus(r) == 0)) {
		return makeGrpcresponse(grpcstreamresponseStatus(r), grpcstreamresponseMessage(r), "", hs, ts)
	} else if (!(alLen(msgs) == 1)) {
		return makeGrpcresponse(
			13,
			alCat("unary response must carry exactly one message, got ", alStr(alLen(msgs))),
			"",
			hs,
			ts,
		)
	} else {
		return makeGrpcresponse(0, grpcstreamresponseMessage(r), alHead(msgs), hs, ts)
	}
}

// Rotate the client's TLS sending keys (asking the server to rotate too when request-peer); nil on h2c.
// !caps: !actors
func grpcRekey(c GrpcClient, requestPeer bool) bool {
	ctl := grpcclientCtl(c)
	if (ctl == nil) {
		return nil
	} else {
		return grpcH2TlsRekey(ctl, requestPeer)
	}
}

// Close a client, returning nil unless the transport has actually closed within the close budget.
// !caps: (!io !actors)
func grpcClose(c GrpcClient) bool {
	__xar_m := grpcclientTransport(c)
	if false {
		return h2.acrH2Close(grpcclientH2(c))
	}
	if false {
		until := gt.tlsUntil(5000)
		monitor(writer)
		ok := h2.acrH2Close(grpcclientH2(c))
		__xar_msg := alRecvTimeout(gt.tlsLeft(until)) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m_2 := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m_2) &&
				(alHead(__xar_m_2) == alSym("down")) &&
				(alIsPair(alTail(__xar_m_2)) &&
					(alIsPair(alTail(alTail(__xar_m_2))) && (alTail(alTail(alTail(__xar_m_2))) == nil)))) {
				p := alHead(alTail(__xar_m_2))
				_ = p
				reason := alHead(alTail(alTail(__xar_m_2)))
				_ = reason
				if alEqual(p, writer) {
					return (alTruthy(ok) && alEq(reason, alSym("normal")))
				}
			}
			panic("non-exhaustive")
		}
	}
	panic("non-exhaustive")
}

