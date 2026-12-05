// [Alien pure view (go) | 228 fns, 39 structs | 98 effectful]
// effects: spawn=12
package acr_h2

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
func alVecRef(v any, i int64) any { return alAt(v, i) }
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
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }

// module acr_h2

// export: h2transport, h2tcptransport, h2actortransport, h2transportcmd, h2trread, h2trwrite, h2trclose, h2transportreply, h2trreadres, h2trwriteres, h2trcloseres, h2frame, h2framedecoderes, h2frameok, h2frameneedmore, h2frameerr, hpackintres, hpackintok, hpackinterr, hpackctx, hpackdecoderes, hpackok, hpackerr, h2val, h2vint, h2vstr, h2vhdrs, h2reqmap, h2respmap, h2result, h2ok, h2streamreset, h2goawayerr, h2err, h2client, h2streamhandle, h2server, make-h2frame, h2frame-ftype, h2frame-flags, h2frame-stream-id, h2frame-payload, h2streamhandle-stream-id, hpackctx-entries, hpackctx-size, hpackctx-max-size, acr-h2-preface, acr-h2-encode-frame, acr-h2-decode-frame, acr-h2-frame-settings, acr-h2-frame-settings-ack, acr-h2-frame-ping, acr-h2-frame-goaway, acr-h2-frame-rst-stream, acr-h2-frame-window-update, acr-h2-hpack-int-encode, acr-h2-hpack-int-decode, acr-h2-huffman-encode, acr-h2-huffman-decode, acr-h2-hpack-new, acr-h2-hpack-set-max-size, acr-h2-hpack-set-proto-max, acr-h2-hpack-encode, acr-h2-hpack-decode, acr-h2-tcp-transport, acr-h2-make-transport, acr-h2-response, acr-h2-req-method, acr-h2-req-path, acr-h2-req-scheme, acr-h2-req-authority, acr-h2-req-headers, acr-h2-req-body, acr-h2-req-trailers, acr-h2-default-max-body, acr-h2-max-header-list, acr-h2-max-conn-buffer, acr-h2-max-pending-ctl, acr-h2-max-ctl-frames, acr-h2-reader-window, acr-h2-resp-status, acr-h2-resp-headers, acr-h2-resp-body, acr-h2-serve-transport, acr-h2-serve-transport-opts, acr-h2-start, acr-h2-start-opts, acr-h2-serve, acr-h2-port, acr-h2-stop, acr-h2-connect-transport, acr-h2-connect-transport-opts, acr-h2-connect, acr-h2-connect-opts, acr-h2-request, acr-h2-request-timeout, acr-h2-request-async, acr-h2-request-async-within, acr-h2-await, acr-h2-reset-stream, acr-h2-cancel-stream, acr-h2-ping, acr-h2-close

// import acr_net as net

// Commands accepted by a pluggable custom transport actor (e.g. TLS 1.3 ALPN h2).
type H2TransportCmd interface {
	isH2TransportCmd()
}

type H2TrRead struct {
	ReplyTo AlPid[H2TransportReply]
	MaxBytes int64
	TimeoutMs int64
}

func (H2TrRead) isH2TransportCmd() {}

type H2TrWrite struct {
	ReplyTo AlPid[H2TransportReply]
	Data string
	TimeoutMs int64
}

func (H2TrWrite) isH2TransportCmd() {}

type H2TrClose struct {
	ReplyTo AlPid[H2TransportReply]
}

func (H2TrClose) isH2TransportCmd() {}

// Replies from a pluggable custom transport actor.
type H2TransportReply interface {
	isH2TransportReply()
}

type H2TrReadRes struct {
	From AlPid[H2TransportCmd]
	Data *string
}

func (H2TrReadRes) isH2TransportReply() {}

type H2TrWriteRes struct {
	From AlPid[H2TransportCmd]
	Wrote *int64
}

func (H2TrWriteRes) isH2TransportReply() {}

type H2TrCloseRes struct {
	From AlPid[H2TransportCmd]
	Ok bool
}

func (H2TrCloseRes) isH2TransportReply() {}

// Pluggable byte-stream transport (cleartext TCP h2c or full-duplex actor-backed TLS 1.3 ALPN h2).
type H2Transport interface {
	isH2Transport()
}

type H2TcpTransport struct {
	Fd int64
}

func (H2TcpTransport) isH2Transport() {}

type H2ActorTransport struct {
	Reader AlPid[H2TransportCmd]
	Writer AlPid[H2TransportCmd]
}

func (H2ActorTransport) isH2Transport() {}

// Decoded RFC 9113 HTTP/2 frame header and payload bytes.
type H2Frame struct {
	Ftype int64
	Flags int64
	StreamId int64
	Payload string
}

func makeH2frame(ftype int64, flags int64, streamId int64, payload string) H2Frame {
	return H2Frame{Ftype: ftype, Flags: flags, StreamId: streamId, Payload: payload}
}

// Result of decoding and validating one RFC 9113 frame from a byte buffer.
type H2FrameDecodeRes interface {
	isH2FrameDecodeRes()
}

type H2FrameOk struct {
	Frame H2Frame
	Rest string
}

func (H2FrameOk) isH2FrameDecodeRes() {}

type H2FrameNeedMore struct{}

func (H2FrameNeedMore) isH2FrameDecodeRes() {}

type H2FrameErr struct {
	Code int64
	Detail string
}

func (H2FrameErr) isH2FrameDecodeRes() {}

// Result of decoding an HPACK prefix-coded integer (value and next byte offset).
type HpackIntRes interface {
	isHpackIntRes()
}

type HpackIntOk struct {
	Val int64
	NextPos int64
}

func (HpackIntOk) isHpackIntRes() {}

type HpackIntErr struct {
	Detail string
}

func (HpackIntErr) isHpackIntRes() {}

// Result of decoding an HPACK string literal (value and next byte offset).
type HpackStrRes interface {
	isHpackStrRes()
}

type HpackStrOk struct {
	Val string
	NextPos int64
}

func (HpackStrOk) isHpackStrRes() {}

type HpackStrErr struct {
	Detail string
}

func (HpackStrErr) isHpackStrRes() {}

// RFC 7541 HPACK dynamic table state (newest entry at head of entries list) with cached Huffman table.
type HpackCtx struct {
	Entries []struct{ Head string; Tail string }
	Size int64
	MaxSize int64
	ProtoMaxSize int64
	Huff H2HuffTable
	PendingUpd int64
	StaticNames map[string]int64
}

func makeHpackctx(entries []struct{ Head string; Tail string }, size int64, maxSize int64, protoMaxSize int64, huff H2HuffTable, pendingUpd int64, staticNames map[string]int64) HpackCtx {
	return HpackCtx{Entries: entries, Size: size, MaxSize: maxSize, ProtoMaxSize: protoMaxSize, Huff: huff, PendingUpd: pendingUpd, StaticNames: staticNames}
}

// Result of decoding an HPACK header block.
type HpackDecodeRes interface {
	isHpackDecodeRes()
}

type HpackOk struct {
	Headers []struct{ Head string; Tail string }
	Ctx HpackCtx
}

func (HpackOk) isHpackDecodeRes() {}

type HpackErr struct {
	Detail string
}

func (HpackErr) isHpackDecodeRes() {}

// Tagged union of values stored in HTTP/2 request and response maps.
type H2Val interface {
	isH2Val()
}

type H2VInt struct {
	V int64
}

func (H2VInt) isH2Val() {}

type H2VStr struct {
	V string
}

func (H2VStr) isH2Val() {}

type H2VHdrs struct {
	V map[string]string
}

func (H2VHdrs) isH2Val() {}

// HTTP/2 request map containing :method, :path, :scheme, :authority, :headers, :trailers, :body.
type H2ReqMap = map[AlSym]H2Val

// HTTP/2 response map containing :status, :headers, :body.
type H2RespMap = map[AlSym]H2Val

// Outcome of an HTTP/2 client request; trailers are kept apart from the initial response headers.
type H2Result interface {
	isH2Result()
}

type H2Ok struct {
	Status int64
	Headers map[string]string
	Body string
	StreamId int64
	Trailers map[string]string
}

func (H2Ok) isH2Result() {}

type H2StreamReset struct {
	StreamId int64
	ErrCode int64
}

func (H2StreamReset) isH2Result() {}

type H2GoAwayErr struct {
	LastStreamId int64
	ErrCode int64
	Debug string
}

func (H2GoAwayErr) isH2Result() {}

type H2Err struct {
	Detail string
}

func (H2Err) isH2Result() {}

// Pending outbound DATA buffer for one stream awaiting connection or stream flow-control window.
type H2PendingData struct {
	Sid int64
	Data string
	Off int64
	EndStream bool
}

func makeH2pendingdata(sid int64, data string, off int64, endStream bool) H2PendingData {
	return H2PendingData{Sid: sid, Data: data, Off: off, EndStream: endStream}
}

// Commands accepted by a connection's dedicated writer actor.
type H2WriterCmd interface {
	isH2WriterCmd()
}

type H2WSendRaw struct {
	Wire string
}

func (H2WSendRaw) isH2WriterCmd() {}

type H2WSendCtl struct {
	Wire string
}

func (H2WSendCtl) isH2WriterCmd() {}

type H2WOpenStream struct {
	Sid int64
}

func (H2WOpenStream) isH2WriterCmd() {}

type H2WSendReq struct {
	Sid int64
	Method string
	Path string
	Scheme string
	Authority string
	Headers map[string]string
	Body string
}

func (H2WSendReq) isH2WriterCmd() {}

type H2WSendResp struct {
	Sid int64
	Status int64
	Headers map[string]string
	Body string
}

func (H2WSendResp) isH2WriterCmd() {}

type H2WWindowUpdate struct {
	Sid int64
	Inc int64
}

func (H2WWindowUpdate) isH2WriterCmd() {}

type H2WPeerSettings struct {
	MaxFrame int64
	InitWin int64
	HdrTbl int64
}

func (H2WPeerSettings) isH2WriterCmd() {}

type H2WCancelStream struct {
	Sid int64
}

func (H2WCancelStream) isH2WriterCmd() {}

type H2WCancelAndReset struct {
	Sid int64
	ErrCode int64
}

func (H2WCancelAndReset) isH2WriterCmd() {}

type H2WResetIfOpen struct {
	Sid int64
	ErrCode int64
}

func (H2WResetIfOpen) isH2WriterCmd() {}

type H2WGoAway struct {
	LastSid int64
	ErrCode int64
	Debug string
}

func (H2WGoAway) isH2WriterCmd() {}

type H2WGoAwayAndClose struct {
	LastSid int64
	ErrCode int64
	Debug string
	ReplyTo *AlPid[H2WriterAck]
}

func (H2WGoAwayAndClose) isH2WriterCmd() {}

type H2WStop struct {
	ReplyTo *AlPid[H2WriterAck]
}

func (H2WStop) isH2WriterCmd() {}

// Synchronous completion acknowledgement from the writer actor on shutdown.
type H2WriterAck interface {
	isH2WriterAck()
}

type H2WDone struct {
	From AlPid[H2WriterCmd]
}

func (H2WDone) isH2WriterAck() {}

// Replies sent from the client coordinator actor to callers.
type H2ClientReply interface {
	isH2ClientReply()
}

type H2StreamStarted struct {
	From AlPid[H2ClientCmd]
	Sid int64
}

func (H2StreamStarted) isH2ClientReply() {}

type H2StreamDone struct {
	From AlPid[H2ClientCmd]
	Sid int64
	Res H2Result
}

func (H2StreamDone) isH2ClientReply() {}

type H2PingStarted struct {
	From AlPid[H2ClientCmd]
	Token int64
}

func (H2PingStarted) isH2ClientReply() {}

type H2PingAns struct {
	From AlPid[H2ClientCmd]
	Token int64
	Opaque *string
}

func (H2PingAns) isH2ClientReply() {}

type H2ResetAns struct {
	From AlPid[H2ClientCmd]
	Ok bool
}

func (H2ResetAns) isH2ClientReply() {}

type H2CloseAns struct {
	From AlPid[H2ClientCmd]
	Ok bool
}

func (H2CloseAns) isH2ClientReply() {}

// Commands, writer events, and incoming frame events handled by the client coordinator actor.
type H2ClientCmd interface {
	isH2ClientCmd()
}

type H2CliReq struct {
	ReplyTo AlPid[H2ClientReply]
	Method string
	Path string
	Headers map[string]string
	Body string
}

func (H2CliReq) isH2ClientCmd() {}

type H2CliPing struct {
	ReplyTo AlPid[H2ClientReply]
	Opaque8 string
}

func (H2CliPing) isH2ClientCmd() {}

type H2CliPingCancel struct {
	Token int64
}

func (H2CliPingCancel) isH2ClientCmd() {}

type H2CliReset struct {
	ReplyTo AlPid[H2ClientReply]
	Sid int64
	ErrCode int64
}

func (H2CliReset) isH2ClientCmd() {}

type H2CliCancel struct {
	Sid int64
}

func (H2CliCancel) isH2ClientCmd() {}

type H2CliClose struct {
	ReplyTo AlPid[H2ClientReply]
}

func (H2CliClose) isH2ClientCmd() {}

type H2CliWriterEv struct {
	Sid int64
	Kind int64
}

func (H2CliWriterEv) isH2ClientCmd() {}

type H2CliCtlAck struct{}

func (H2CliCtlAck) isH2ClientCmd() {}

type H2CliInFrame struct {
	Frame H2Frame
}

func (H2CliInFrame) isH2ClientCmd() {}

type H2CliInErr struct {
	Code int64
	Detail string
}

func (H2CliInErr) isH2ClientCmd() {}

type H2CliInEof struct{}

func (H2CliInEof) isH2ClientCmd() {}

// Per-stream client receive assembly state (clen is -1 when no content-length was received).
type H2CliStream struct {
	ReplyTo AlPid[H2ClientReply]
	Method string
	Status int64
	Headers map[string]string
	BodyChunks []string
	RecvBytes int64
	Clen int64
	RecvWin int64
	RecvConsumed int64
	HeadersDone bool
}

func makeH2clistream(replyTo AlPid[H2ClientReply], method string, status int64, headers map[string]string, bodyChunks []string, recvBytes int64, clen int64, recvWin int64, recvConsumed int64, headersDone bool) H2CliStream {
	return H2CliStream{ReplyTo: replyTo, Method: method, Status: status, Headers: headers, BodyChunks: bodyChunks, RecvBytes: recvBytes, Clen: clen, RecvWin: recvWin, RecvConsumed: recvConsumed, HeadersDone: headersDone}
}

// A client request with an assigned stream ID waiting for a peer MAX_CONCURRENT_STREAMS slot.
type H2CliQueued struct {
	Sid int64
	ReplyTo AlPid[H2ClientReply]
	Method string
	Path string
	Headers map[string]string
	Body string
}

func makeH2cliqueued(sid int64, replyTo AlPid[H2ClientReply], method string, path string, headers map[string]string, body string) H2CliQueued {
	return H2CliQueued{Sid: sid, ReplyTo: replyTo, Method: method, Path: path, Headers: headers, Body: body}
}

// Outstanding client PING keyed by opaque payload; a nil reply-to marks a timed-out (stale) waiter.
type H2PingWait struct {
	Token int64
	ReplyTo *AlPid[H2ClientReply]
}

func makeH2pingwait(token int64, replyTo *AlPid[H2ClientReply]) H2PingWait {
	return H2PingWait{Token: token, ReplyTo: replyTo}
}

// Complete client coordinator state threaded through its actor loop; ctl-pending counts control
// replies handed to the writer but not yet flushed, ctl-recv counts PING/SETTINGS frames received,
// and rd-consumed counts frames awaiting a reader credit refill.
type H2CliState struct {
	Writer AlPid[H2WriterCmd]
	Reader AlPid[H2ReaderMsg]
	Authority string
	Scheme string
	NextSid int64
	LastSent int64
	Hpack HpackCtx
	Streams map[int64]H2CliStream
	Queue []H2CliQueued
	Pings map[string]H2PingWait
	PingSeq int64
	ContSid int64
	ContChunks []string
	ContEs bool
	ConnWin int64
	ConnConsumed int64
	PeerInitWin int64
	PeerMaxFrame int64
	PeerHdrTbl int64
	PeerMaxStreams int64
	GotSettings bool
	GoawayRecvd bool
	MaxBody int64
	CtlPending int64
	CtlRecv int64
	RdConsumed int64
}

func makeH2clistate(writer AlPid[H2WriterCmd], reader AlPid[H2ReaderMsg], authority string, scheme string, nextSid int64, lastSent int64, hpack HpackCtx, streams map[int64]H2CliStream, queue []H2CliQueued, pings map[string]H2PingWait, pingSeq int64, contSid int64, contChunks []string, contEs bool, connWin int64, connConsumed int64, peerInitWin int64, peerMaxFrame int64, peerHdrTbl int64, peerMaxStreams int64, gotSettings bool, goawayRecvd bool, maxBody int64, ctlPending int64, ctlRecv int64, rdConsumed int64) H2CliState {
	return H2CliState{Writer: writer, Reader: reader, Authority: authority, Scheme: scheme, NextSid: nextSid, LastSent: lastSent, Hpack: hpack, Streams: streams, Queue: queue, Pings: pings, PingSeq: pingSeq, ContSid: contSid, ContChunks: contChunks, ContEs: contEs, ConnWin: connWin, ConnConsumed: connConsumed, PeerInitWin: peerInitWin, PeerMaxFrame: peerMaxFrame, PeerHdrTbl: peerHdrTbl, PeerMaxStreams: peerMaxStreams, GotSettings: gotSettings, GoawayRecvd: goawayRecvd, MaxBody: maxBody, CtlPending: ctlPending, CtlRecv: ctlRecv, RdConsumed: rdConsumed}
}

// Handle to a multiplexed HTTP/2 client connection.
type H2Client struct {
	Coord AlPid[H2ClientCmd]
	Authority string
	Scheme string
}

func makeH2client(coord AlPid[H2ClientCmd], authority string, scheme string) H2Client {
	return H2Client{Coord: coord, Authority: authority, Scheme: scheme}
}

// Handle to an in-flight asynchronous HTTP/2 client stream.
type H2StreamHandle struct {
	StreamId int64
	Coord AlPid[H2ClientCmd]
}

func makeH2streamhandle(streamId int64, coord AlPid[H2ClientCmd]) H2StreamHandle {
	return H2StreamHandle{StreamId: streamId, Coord: coord}
}

// Per-stream server receive assembly state (clen is -1 when no content-length was received).
type H2SrvStream struct {
	Method string
	Path string
	Scheme string
	Authority string
	Headers map[string]string
	BodyChunks []string
	RecvBytes int64
	Clen int64
	RecvWin int64
	RecvConsumed int64
}

func makeH2srvstream(method string, path string, scheme string, authority string, headers map[string]string, bodyChunks []string, recvBytes int64, clen int64, recvWin int64, recvConsumed int64) H2SrvStream {
	return H2SrvStream{Method: method, Path: path, Scheme: scheme, Authority: authority, Headers: headers, BodyChunks: bodyChunks, RecvBytes: recvBytes, Clen: clen, RecvWin: recvWin, RecvConsumed: recvConsumed}
}

// Incoming frame events, writer/handler lifecycle events, and control signals for a server connection.
type H2SrvCoordMsg interface {
	isH2SrvCoordMsg()
}

type H2SrvInFrame struct {
	Frame H2Frame
}

func (H2SrvInFrame) isH2SrvCoordMsg() {}

type H2SrvInErr struct {
	Code int64
	Detail string
}

func (H2SrvInErr) isH2SrvCoordMsg() {}

type H2SrvInEof struct{}

func (H2SrvInEof) isH2SrvCoordMsg() {}

type H2SrvWriterEv struct {
	Sid int64
	Kind int64
}

func (H2SrvWriterEv) isH2SrvCoordMsg() {}

type H2SrvCtlAck struct{}

func (H2SrvCtlAck) isH2SrvCoordMsg() {}

type H2SrvHandlerDone struct {
	Sid int64
}

func (H2SrvHandlerDone) isH2SrvCoordMsg() {}

type H2SrvStopConn struct{}

func (H2SrvStopConn) isH2SrvCoordMsg() {}

// Receive credit a coordinator grants its frame reader actor, bounding frames in flight between them
// so a flood cannot grow the coordinator mailbox without limit.
type H2ReaderMsg interface {
	isH2ReaderMsg()
}

type H2RdCredit struct {
	N int64
}

func (H2RdCredit) isH2ReaderMsg() {}

type H2RdStop struct{}

func (H2RdStop) isH2ReaderMsg() {}

// Complete server connection coordinator state; active maps a stream ID to a bit set
// (1 = stream open until its response ends or it is reset, 2 = handler still running). buffered is
// the total request-body bytes held across live streams (bounded by buf-max), ctl-pending counts
// control replies handed to the writer but not yet flushed, ctl-recv counts PING/SETTINGS frames
// received on this connection, and rd-consumed counts frames awaiting a reader credit refill.
type H2SrvState struct {
	Writer AlPid[H2WriterCmd]
	Reader AlPid[H2ReaderMsg]
	Hpack HpackCtx
	Streams map[int64]H2SrvStream
	Active map[int64]int64
	ContSid int64
	ContChunks []string
	ContEs bool
	ConnWin int64
	ConnConsumed int64
	LastSid int64
	PeerInitWin int64
	PeerMaxFrame int64
	PeerHdrTbl int64
	GotSettings bool
	MaxBody int64
	MaxStreams int64
	Buffered int64
	BufMax int64
	CtlPending int64
	CtlRecv int64
	RdConsumed int64
}

func makeH2srvstate(writer AlPid[H2WriterCmd], reader AlPid[H2ReaderMsg], hpack HpackCtx, streams map[int64]H2SrvStream, active map[int64]int64, contSid int64, contChunks []string, contEs bool, connWin int64, connConsumed int64, lastSid int64, peerInitWin int64, peerMaxFrame int64, peerHdrTbl int64, gotSettings bool, maxBody int64, maxStreams int64, buffered int64, bufMax int64, ctlPending int64, ctlRecv int64, rdConsumed int64) H2SrvState {
	return H2SrvState{Writer: writer, Reader: reader, Hpack: hpack, Streams: streams, Active: active, ContSid: contSid, ContChunks: contChunks, ContEs: contEs, ConnWin: connWin, ConnConsumed: connConsumed, LastSid: lastSid, PeerInitWin: peerInitWin, PeerMaxFrame: peerMaxFrame, PeerHdrTbl: peerHdrTbl, GotSettings: gotSettings, MaxBody: maxBody, MaxStreams: maxStreams, Buffered: buffered, BufMax: bufMax, CtlPending: ctlPending, CtlRecv: ctlRecv, RdConsumed: rdConsumed}
}

// Signal from a handler actor to its watcher that the response was handed to the writer.
type H2HandlerWatchMsg interface {
	isH2HandlerWatchMsg()
}

type H2HandlerFin struct{}

func (H2HandlerFin) isH2HandlerWatchMsg() {}

// Messages handled by the server manager / connection tracker actor.
type H2SrvMgrMsg interface {
	isH2SrvMgrMsg()
}

type H2MgrAccept struct {
	Cfd int64
}

func (H2MgrAccept) isH2SrvMgrMsg() {}

type H2MgrAccepterDone struct{}

func (H2MgrAccepterDone) isH2SrvMgrMsg() {}

type H2MgrConnDone struct {
	Cpid AlPid[H2SrvCoordMsg]
}

func (H2MgrConnDone) isH2SrvMgrMsg() {}

type H2MgrStop struct {
	ReplyTo AlPid[H2SrvMgrReply]
}

func (H2MgrStop) isH2SrvMgrMsg() {}

// Reply from the server manager confirming shutdown.
type H2SrvMgrReply interface {
	isH2SrvMgrReply()
}

type H2MgrStopped struct {
	From AlPid[H2SrvMgrMsg]
}

func (H2MgrStopped) isH2SrvMgrReply() {}

// Running multiplexed HTTP/2 server handle.
type H2Server struct {
	Lfd int64
	Port int64
	Mgr AlPid[H2SrvMgrMsg]
}

func makeH2server(lfd int64, port int64, mgr AlPid[H2SrvMgrMsg]) H2Server {
	return H2Server{Lfd: lfd, Port: port, Mgr: mgr}
}

// Stop request for the server accept loop actor.
type H2AcceptMsg interface {
	isH2AcceptMsg()
}

type H2AcceptStop struct{}

func (H2AcceptStop) isH2AcceptMsg() {}

// Result of reading exact byte count from a transport with leftover buffer.
type H2ExactRes interface {
	isH2ExactRes()
}

type H2ExactOk struct {
	Data string
	Rest string
}

func (H2ExactOk) isH2ExactRes() {}

type H2ExactEof struct{}

func (H2ExactEof) isH2ExactRes() {}

// Validated RFC 9113 header block: err is "" when well-formed, status is -1 when absent,
// and clen is the declared content-length or -1.
type H2ParsedHeaders struct {
	Err string
	Method string
	Path string
	Scheme string
	Authority string
	Status int64
	Headers map[string]string
	Clen int64
}

func makeH2parsedheaders(err string, method string, path string, scheme string, authority string, status int64, headers map[string]string, clen int64) H2ParsedHeaders {
	return H2ParsedHeaders{Err: err, Method: method, Path: path, Scheme: scheme, Authority: authority, Status: status, Headers: headers, Clen: clen}
}

// Parsed SETTINGS frame values threaded across updates.
type H2SettingsVals struct {
	Ok bool
	ErrCode int64
	HdrTbl int64
	InitWin int64
	MaxFrame int64
	MaxStreams int64
}

func makeH2settingsvals(ok bool, errCode int64, hdrTbl int64, initWin int64, maxFrame int64, maxStreams int64) H2SettingsVals {
	return H2SettingsVals{Ok: ok, ErrCode: errCode, HdrTbl: hdrTbl, InitWin: initWin, MaxFrame: maxFrame, MaxStreams: maxStreams}
}

// Writer actor state: open-stream send windows (swins doubles as the set of streams the writer
// may still send on), pending DATA, and the coordinator to notify when a stream ends or resets.
type H2WState struct {
	Tr H2Transport
	Hpack HpackCtx
	ConnWin int64
	PeerInitWin int64
	MaxFrame int64
	Swins map[int64]int64
	Pending []H2PendingData
	Closed bool
	SrvOwner *AlPid[H2SrvCoordMsg]
	CliOwner *AlPid[H2ClientCmd]
}

func makeH2wstate(tr H2Transport, hpack HpackCtx, connWin int64, peerInitWin int64, maxFrame int64, swins map[int64]int64, pending []H2PendingData, closed bool, srvOwner *AlPid[H2SrvCoordMsg], cliOwner *AlPid[H2ClientCmd]) H2WState {
	return H2WState{Tr: tr, Hpack: hpack, ConnWin: connWin, PeerInitWin: peerInitWin, MaxFrame: maxFrame, Swins: swins, Pending: pending, Closed: closed, SrvOwner: srvOwner, CliOwner: cliOwner}
}

// Precomputed RFC 7541 Appendix B Huffman encode/decode tables.
type H2HuffTable struct {
	Codes []int64
	Lens []int64
	TrieLeft []int64
	TrieRight []int64
	TrieSym []int64
}

func makeH2hufftable(codes []int64, lens []int64, trieLeft []int64, trieRight []int64, trieSym []int64) H2HuffTable {
	return H2HuffTable{Codes: codes, Lens: lens, TrieLeft: trieLeft, TrieRight: trieRight, TrieSym: trieSym}
}

// State threaded while inserting symbols into the Huffman binary decode trie.
type HuffTrieAcc struct {
	Left []int64
	Right []int64
	Syms []int64
	Alloc int64
}

func makeHufftrieacc(left []int64, right []int64, syms []int64, alloc int64) HuffTrieAcc {
	return HuffTrieAcc{Left: left, Right: right, Syms: syms, Alloc: alloc}
}

// Result of one round-robin pass draining pending outbound DATA frames.
type DrainPassRes struct {
	Ws H2WState
	Progressed bool
}

func makeDrainpassres(ws H2WState, progressed bool) DrainPassRes {
	return DrainPassRes{Ws: ws, Progressed: progressed}
}

// Result of reading one full validated frame from a transport.
type ReadFrameRes struct {
	Tag AlSym
	Frame *H2Frame
	ErrCode int64
	ErrDetail string
	Rest string
}

func makeReadframeres(tag AlSym, frame *H2Frame, errCode int64, errDetail string, rest string) ReadFrameRes {
	return ReadFrameRes{Tag: tag, Frame: frame, ErrCode: errCode, ErrDetail: errDetail, Rest: rest}
}

// Return the 24-byte RFC 9113 client connection preface.
func acrH2Preface() string {
	return "PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n"
}

// Encode an unsigned 16-bit integer as 2 big-endian bytes.
// local
func u16Be(v int64) string {
	return bytesConcat([]any{bytesByte((alShr(v, 8) & 255)), bytesByte((v & 255))})
}

// Reverse an unsigned 32-bit word for network-order reads and writes.
// local
func swapU32(v int64) int64 {
	return (alWrap(alShl((v & 255), 24)) | (alWrap(alShl((v & 65280), 8)) | ((alShr(v, 8) & 65280) | (alShr(v, 24) & 255))))
}

// Encode an unsigned 32-bit integer as 4 big-endian bytes.
// local
func u32Be(v int64) string {
	return bytesU32(swapU32(v))
}

// Read an unsigned 16-bit big-endian integer from s at offset off.
// local
func readU16Be(s string, off int64) int64 {
	return (alWrap(alShl(alAt(s, off), 8)) | alAt(s, alWrap((off + 1))))
}

// Read an unsigned 24-bit big-endian integer from s at offset off.
// local
func readU24Be(s string, off int64) int64 {
	return (alWrap(alShl(alAt(s, off), 16)) | (alWrap(alShl(alAt(s, alWrap((off + 1))), 8)) | alAt(s, alWrap((off + 2)))))
}

// Read an unsigned 32-bit big-endian integer from s at offset off.
// local
func readU32Be(s string, off int64) int64 {
	return swapU32(bytesU32At(s, off))
}

// Read a 31-bit big-endian integer (masking the reserved MSB) from s at offset off.
// local
func readU31Be(s string, off int64) int64 {
	return (readU32Be(s, off) & 2147483647)
}

// Parse a non-negative ASCII decimal integer string, returning -1 on invalid input.
// local
func parseDecLoop(s string, i int64, n int64, acc int64) int64 {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		if ((c < 48) || (c > 57)) {
			return -1
		} else {
			return parseDecLoop(s, alWrap((i + 1)), n, alWrap((alWrap((acc * 10)) + alWrap((c - 48)))))
		}
	}
}

// Parse a non-empty ASCII decimal string into an integer, or -1 if malformed.
// local
func parseDec(s string) int64 {
	n := alLen(s)
	if ((n <= 0) || (n > 12)) {
		return -1
	} else {
		return parseDecLoop(s, 0, n, 0)
	}
}

// Return the smaller of two fixnums.
// local
func fxMin(a int64, b int64) int64 {
	if (a < b) {
		return a
	} else {
		return b
	}
}

// Return the larger of two fixnums.
// local
func fxMax(a int64, b int64) int64 {
	if (a > b) {
		return a
	} else {
		return b
	}
}

// Encode one RFC 9113 frame with 9-byte header (24-bit len, 8-bit type, 8-bit flags, 31-bit stream ID).
func acrH2EncodeFrame(ftype int64, flags int64, streamId int64, payload string) string {
	plen := alLen(payload)
	sid := (streamId & 2147483647)
	return alCat(u32Be((alWrap(alShl((plen & 16777215), 8)) | (ftype & 255))), bytesByte((flags & 255)), u32Be(sid), payload)
}

// Validate padding length inside a PADDED DATA or HEADERS payload, returning t if valid.
// local
func validatePaddedPayload(ftype int64, flags int64, payload string) bool {
	plen := alLen(payload)
	isPadded := (!((flags & 8) == 0))
	isPrio := ((ftype == 1) && (!((flags & 32) == 0)))
	prioBytes := func() any { if alTruthy(isPrio) { return 5 }; return 0 }()
	if (!alTruthy(isPadded)) {
		return (plen >= prioBytes)
	} else if (plen < alWrap((1 + prioBytes))) {
		return nil
	} else {
		padLen := alAt(payload, 0)
		return (alWrap((1 + alWrap((prioBytes + padLen)))) <= plen)
	}
}

// Validate RFC 9113 stream ID, length, and flag constraints for one decoded frame.
// local
func validateH2Frame(frame H2Frame) *struct{ Head int64; Tail string } {
	ftype := h2frameFtype(frame)
	flags := h2frameFlags(frame)
	sid := h2frameStreamId(frame)
	payload := h2framePayload(frame)
	plen := alLen(h2framePayload(frame))
	if (ftype == 0) {
		if (sid == 0) {
			return alCons(1, "DATA frame on stream 0")
		} else if (!(alTruthy(validatePaddedPayload(0, flags, payload)))) {
			return alCons(1, "DATA pad length exceeds payload")
		} else {
			return nil
		}
	} else if (ftype == 1) {
		if (sid == 0) {
			return alCons(1, "HEADERS frame on stream 0")
		} else if (!(alTruthy(validatePaddedPayload(1, flags, payload)))) {
			return alCons(1, "HEADERS pad/priority exceeds payload")
		} else {
			return nil
		}
	} else if (ftype == 2) {
		if (sid == 0) {
			return alCons(1, "PRIORITY frame on stream 0")
		} else if (!(plen == 5)) {
			return alCons(6, "PRIORITY frame length must be 5")
		} else {
			return nil
		}
	} else if (ftype == 3) {
		if (sid == 0) {
			return alCons(1, "RST_STREAM frame on stream 0")
		} else if (!(plen == 4)) {
			return alCons(6, "RST_STREAM frame length must be 4")
		} else {
			return nil
		}
	} else if (ftype == 4) {
		ack := (!((flags & 1) == 0))
		if (!(sid == 0)) {
			return alCons(1, "SETTINGS frame on non-zero stream")
		} else if (alTruthy(ack) && (!(plen == 0))) {
			return alCons(6, "SETTINGS ACK must have zero length")
		} else if (!(alMod(plen, 6) == 0)) {
			return alCons(6, "SETTINGS length must be a multiple of 6")
		} else {
			return nil
		}
	} else if (ftype == 5) {
		if (sid == 0) {
			return alCons(1, "PUSH_PROMISE frame on stream 0")
		} else {
			panic("non-exhaustive")
		}
	} else if (ftype == 6) {
		if (!(sid == 0)) {
			return alCons(1, "PING frame on non-zero stream")
		} else if (!(plen == 8)) {
			return alCons(6, "PING frame length must be 8")
		} else {
			return nil
		}
	} else if (ftype == 7) {
		if (!(sid == 0)) {
			return alCons(1, "GOAWAY frame on non-zero stream")
		} else if (plen < 8) {
			return alCons(6, "GOAWAY frame length must be >= 8")
		} else {
			return nil
		}
	} else if (ftype == 8) {
		if (!(plen == 4)) {
			return alCons(6, "WINDOW_UPDATE frame length must be 4")
		} else if (readU31Be(payload, 0) == 0) {
			return alCons(1, "WINDOW_UPDATE increment must be > 0")
		} else {
			return nil
		}
	} else if (ftype == 9) {
		if (sid == 0) {
			return alCons(1, "CONTINUATION frame on stream 0")
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Decode and validate one RFC 9113 frame from buf, enforcing max-frame-size.
func acrH2DecodeFrame(buf string, maxFrameSize int64) H2FrameDecodeRes {
	blen := alLen(buf)
	if (blen < 9) {
		return H2FrameNeedMore{}
	} else {
		plen := readU24Be(buf, 0)
		ftype := alAt(buf, 3)
		flags := alAt(buf, 4)
		sid := readU31Be(buf, 5)
		if (plen > maxFrameSize) {
			return H2FrameErr{Code: 6, Detail: "frame length exceeds SETTINGS_MAX_FRAME_SIZE"}
		} else if (blen < alWrap((9 + plen))) {
			return H2FrameNeedMore{}
		} else {
			payload := alSub(buf, 9, alWrap((9 + plen)))
			rest := func() any { if (blen == alWrap((9 + plen))) { return "" }; return alSub(buf, alWrap((9 + plen)), blen) }()
			frame := makeH2frame(ftype, flags, sid, payload)
			verr := validateH2Frame(frame)
			if (verr == nil) {
				return H2FrameOk{Frame: frame, Rest: rest}
			} else {
				return H2FrameErr{Code: alHead(verr), Detail: alTail(verr)}
			}
		}
	}
}

// Encode a list of (id . value) settings pairs into a SETTINGS frame payload.
// local
func encodeSettingsLoop(pairs []struct{ Head int64; Tail int64 }, acc []string) string {
	if (pairs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		p := alHead(pairs)
		chunk := alCat(u16Be(alHead(p)), u32Be(alTail(p)))
		return encodeSettingsLoop(alTail(pairs), alCons(chunk, acc))
	}
}

// Build a SETTINGS frame from a list of (setting-id . value) pairs.
func acrH2FrameSettings(pairs []struct{ Head int64; Tail int64 }) string {
	return acrH2EncodeFrame(4, 0, 0, encodeSettingsLoop(pairs, nil))
}

// Build an empty SETTINGS ACK frame.
func acrH2FrameSettingsAck() string {
	return acrH2EncodeFrame(4, 1, 0, "")
}

// Build a PING (ack=nil) or PING ACK (ack=t) frame with an 8-byte opaque payload.
func acrH2FramePing(opaque8 string, ack bool) string {
	n := alLen(opaque8)
	p8 := func() any {
		if (n == 8) {
			return opaque8
		} else if (n > 8) {
			return alSub(opaque8, 0, 8)
		} else {
			return alCat(opaque8, alSub("x00x00x00x00x00x00x00x00", 0, alWrap((8 - n))))
		}
	}()
	return acrH2EncodeFrame(6, func() any { if alTruthy(ack) { return 1 }; return 0 }(), 0, p8)
}

// Build a GOAWAY frame carrying last-stream-id, error-code, and optional debug bytes.
func acrH2FrameGoaway(lastSid int64, errCode int64, debug string) string {
	payload := alCat(u32Be((lastSid & 2147483647)), u32Be(errCode), debug)
	return acrH2EncodeFrame(7, 0, 0, payload)
}

// Build a RST_STREAM frame for stream-id with a 32-bit error code.
func acrH2FrameRstStream(sid int64, errCode int64) string {
	return acrH2EncodeFrame(3, 0, sid, u32Be(errCode))
}

// Build a WINDOW_UPDATE frame for stream-id (0 for connection) with a 31-bit increment.
func acrH2FrameWindowUpdate(sid int64, inc int64) string {
	return acrH2EncodeFrame(8, 0, sid, u32Be((inc & 2147483647)))
}

// Strip optional PADDED bytes from a validated DATA frame payload.
// local
func stripDataPadding(flags int64, payload string) string {
	if ((flags & 8) == 0) {
		return payload
	} else {
		padLen := alAt(payload, 0)
		plen := alLen(payload)
		return alSub(payload, 1, alWrap((plen - padLen)))
	}
}

// Strip optional PADDED and PRIORITY fields from a validated HEADERS frame payload.
// local
func stripHeadersEnvelope(flags int64, payload string) string {
	isPadded := (!((flags & 8) == 0))
	isPrio := (!((flags & 32) == 0))
	padLen := func() any { if alTruthy(isPadded) { return alAt(payload, 0) }; return 0 }()
	start := alWrap((func() any { if alTruthy(isPadded) { return 1 }; return 0 }() + func() any { if alTruthy(isPrio) { return 5 }; return 0 }()))
	end := alWrap((alLen(payload) - padLen))
	return alSub(payload, start, end)
}

// Parse and validate a SETTINGS payload into H2SettingsVals (RFC 9113 Section 6.5.2).
// local
func parseSettingsLoop(payload string, off int64, plen int64, st H2SettingsVals) H2SettingsVals {
	if (off >= plen) {
		return st
	} else {
		id := readU16Be(payload, off)
		val := readU32Be(payload, alWrap((off + 2)))
		next := alWrap((off + 6))
		if (id == 1) {
			return parseSettingsLoop(payload, next, plen, h2settingsvalsWithHdrTbl(st, val))
		} else if (id == 2) {
			if ((val == 0) || (val == 1)) {
				return parseSettingsLoop(payload, next, plen, st)
			} else {
				return makeH2settingsvals(nil, 1, 0, 0, 0, 0)
			}
		} else if (id == 3) {
			return parseSettingsLoop(payload, next, plen, h2settingsvalsWithMaxStreams(st, val))
		} else if (id == 4) {
			if (val > 2147483647) {
				return makeH2settingsvals(nil, 3, 0, 0, 0, 0)
			} else {
				return parseSettingsLoop(payload, next, plen, h2settingsvalsWithInitWin(st, val))
			}
		} else if (id == 5) {
			if ((val < 16384) || (val > 16777215)) {
				return makeH2settingsvals(nil, 1, 0, 0, 0, 0)
			} else {
				return parseSettingsLoop(payload, next, plen, h2settingsvalsWithMaxFrame(st, val))
			}
		} else {
			return parseSettingsLoop(payload, next, plen, st)
		}
	}
}

// Encode continuation octets of a multi-byte HPACK integer after the prefix byte.
// local
func hpackIntContLoop(rem int64, acc []string) string {
	if (rem < 128) {
		return bytesConcat(reverse(alCons(bytesByte(rem), acc)))
	} else {
		return hpackIntContLoop(alShr(rem, 7), alCons(bytesByte(((rem & 127) | 128)), acc))
	}
}

// Encode non-negative integer val using RFC 7541 N-bit prefix coding ORed with prefix-bits.
func acrH2HpackIntEncode(val int64, prefixBits int64, n int64) string {
	maxP := alWrap((alWrap(alShl(1, n)) - 1))
	if (val < maxP) {
		return bytesByte((prefixBits | val))
	} else {
		return hpackIntContLoop(alWrap((val - maxP)), []any{bytesByte((prefixBits | maxP))})
	}
}

// Decode continuation octets of a multi-byte HPACK integer with 31-bit overflow protection.
// local
func hpackIntDecLoop(s string, pos int64, end int64, acc int64, shift int64) HpackIntRes {
	if (pos >= end) {
		return HpackIntErr{Detail: "truncated HPACK integer"}
	} else {
		b := alAt(s, pos)
		low7 := (b & 127)
		if ((shift > 28) || ((shift == 28) && (low7 > 7))) {
			return HpackIntErr{Detail: "HPACK integer overflow"}
		} else {
			nacc := alWrap((acc + alWrap(alShl(low7, shift))))
			if (nacc > 2147483647) {
				return HpackIntErr{Detail: "HPACK integer exceeds 31-bit limit"}
			} else if ((b & 128) == 0) {
				return HpackIntOk{Val: nacc, NextPos: alWrap((pos + 1))}
			} else {
				return hpackIntDecLoop(s, alWrap((pos + 1)), end, nacc, alWrap((shift + 7)))
			}
		}
	}
}

// Decode an RFC 7541 N-bit prefix-coded integer from s starting at pos.
func acrH2HpackIntDecode(s string, pos int64, n int64) HpackIntRes {
	end := alLen(s)
	if (pos >= end) {
		return HpackIntErr{Detail: "empty input for HPACK integer"}
	} else {
		maxP := alWrap((alWrap(alShl(1, n)) - 1))
		val := (alAt(s, pos) & maxP)
		if (val < maxP) {
			return HpackIntOk{Val: val, NextPos: alWrap((pos + 1))}
		} else {
			return hpackIntDecLoop(s, alWrap((pos + 1)), end, val, 0)
		}
	}
}

// Return the 257-element RFC 7541 Appendix B Huffman code bit-length vector (0..255 + EOS=256).
// local
func huffBitlensVec() []int64 {
	return []any{
		13,
		23,
		28,
		28,
		28,
		28,
		28,
		28,
		28,
		24,
		30,
		28,
		28,
		30,
		28,
		28,
		28,
		28,
		28,
		28,
		28,
		28,
		30,
		28,
		28,
		28,
		28,
		28,
		28,
		28,
		28,
		28,
		6,
		10,
		10,
		12,
		13,
		6,
		8,
		11,
		10,
		10,
		8,
		11,
		8,
		6,
		6,
		6,
		5,
		5,
		5,
		6,
		6,
		6,
		6,
		6,
		6,
		6,
		7,
		8,
		15,
		6,
		12,
		10,
		13,
		6,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		7,
		8,
		7,
		8,
		13,
		19,
		13,
		14,
		6,
		15,
		5,
		6,
		5,
		6,
		5,
		6,
		6,
		6,
		5,
		7,
		7,
		6,
		6,
		6,
		5,
		6,
		7,
		6,
		5,
		5,
		6,
		7,
		7,
		7,
		7,
		7,
		15,
		11,
		14,
		13,
		28,
		20,
		22,
		20,
		20,
		22,
		22,
		22,
		23,
		22,
		23,
		23,
		23,
		23,
		23,
		24,
		23,
		24,
		24,
		22,
		23,
		24,
		23,
		23,
		23,
		23,
		21,
		22,
		23,
		22,
		23,
		23,
		24,
		22,
		21,
		20,
		22,
		22,
		23,
		23,
		21,
		23,
		22,
		22,
		24,
		21,
		22,
		23,
		23,
		21,
		21,
		22,
		21,
		23,
		22,
		23,
		23,
		20,
		22,
		22,
		22,
		23,
		22,
		22,
		23,
		26,
		26,
		20,
		19,
		22,
		23,
		22,
		25,
		26,
		26,
		26,
		27,
		27,
		26,
		24,
		25,
		19,
		21,
		26,
		27,
		27,
		26,
		27,
		24,
		21,
		21,
		26,
		26,
		28,
		27,
		27,
		27,
		20,
		24,
		20,
		21,
		22,
		21,
		21,
		23,
		22,
		22,
		25,
		25,
		24,
		24,
		26,
		23,
		26,
		27,
		26,
		26,
		27,
		27,
		27,
		27,
		27,
		28,
		27,
		27,
		27,
		27,
		27,
		26,
		30,
	}
}

// Count how many Huffman symbols have each bit length 1..30.
// local
func huffCountLens(lens []int64, i int64, counts []int64) []int64 {
	if (i >= 257) {
		return counts
	} else {
		bl := alAt(lens, i)
		c1 := i64VecSet(counts, bl, alWrap((alVecRef(counts, bl) + 1)))
		return huffCountLens(lens, alWrap((i + 1)), c1)
	}
}

// Compute the starting canonical Huffman code for each bit length 1..30.
// local
func huffNextCodes(counts []int64, bl int64, code int64, nextC []int64) []int64 {
	if (bl > 30) {
		return nextC
	} else {
		nc := alWrap(alShl(alWrap((code + alVecRef(counts, alWrap((bl - 1))))), 1))
		nextC1 := i64VecSet(nextC, bl, nc)
		return huffNextCodes(counts, alWrap((bl + 1)), nc, nextC1)
	}
}

// Assign canonical Huffman codewords for symbols 0..256 in ascending symbol order.
// local
func huffAssignCodes(lens []int64, nextC []int64, i int64, codes []int64) []int64 {
	if (i >= 257) {
		return codes
	} else {
		bl := alAt(lens, i)
		c := alVecRef(nextC, bl)
		codes1 := i64VecSet(codes, i, c)
		nextC1 := i64VecSet(nextC, bl, alWrap((c + 1)))
		return huffAssignCodes(lens, nextC1, alWrap((i + 1)), codes1)
	}
}

// Insert one Huffman symbol codeword into the binary decode trie, returning updated HuffTrieAcc.
// local
func huffTrieInsertBits(left []int64, right []int64, syms []int64, node int64, code int64, bitIdx int64, sym int64, alloc int64) HuffTrieAcc {
	if (bitIdx < 0) {
		return makeHufftrieacc(left, right, i64VecSet(syms, node, sym), alloc)
	} else {
		b := (alShr(code, bitIdx) & 1)
		child := func() any { if (b == 0) { return alVecRef(left, node) }; return alVecRef(right, node) }()
		if (child >= 0) {
			return huffTrieInsertBits(left, right, syms, child, code, alWrap((bitIdx - 1)), sym, alloc)
		} else {
			nn := alloc
			if (b == 0) {
				return huffTrieInsertBits(
					i64VecSet(left, node, nn),
					right,
					syms,
					nn,
					code,
					alWrap((bitIdx - 1)),
					sym,
					alWrap((alloc + 1)),
				)
			} else {
				return huffTrieInsertBits(
					left,
					i64VecSet(right, node, nn),
					syms,
					nn,
					code,
					alWrap((bitIdx - 1)),
					sym,
					alWrap((alloc + 1)),
				)
			}
		}
	}
}

// Populate the Huffman decode trie for all 257 symbols (0..255 + EOS=256).
// local
func huffTrieBuild(codes []int64, lens []int64, left []int64, right []int64, syms []int64, i int64, alloc int64) HuffTrieAcc {
	if (i >= 257) {
		return makeHufftrieacc(left, right, syms, alloc)
	} else {
		acc1 := huffTrieInsertBits(
			left,
			right,
			syms,
			0,
			alVecRef(codes, i),
			alWrap((alAt(lens, i) - 1)),
			i,
			alloc,
		)
		return huffTrieBuild(
			codes,
			lens,
			hufftrieaccLeft(acc1),
			hufftrieaccRight(acc1),
			hufftrieaccSyms(acc1),
			alWrap((i + 1)),
			hufftrieaccAlloc(acc1),
		)
	}
}

// Construct the complete RFC 7541 Appendix B Huffman encode and decode tables.
// local
func buildHuffTable() H2HuffTable {
	lens := huffBitlensVec()
	counts := huffCountLens(lens, 0, i64VecMake(32, 0))
	nextC := huffNextCodes(counts, 1, 0, i64VecMake(32, 0))
	codes := huffAssignCodes(lens, nextC, 0, i64VecMake(257, 0))
	tacc := huffTrieBuild(codes, lens, i64VecMake(520, -1), i64VecMake(520, -1), i64VecMake(520, -1), 0, 1)
	return makeH2hufftable(
		codes,
		lens,
		hufftrieaccLeft(tacc),
		hufftrieaccRight(tacc),
		hufftrieaccSyms(tacc),
	)
}

// Drain the up-to-four trailing bytes (lowest byte first) and join output once.
// local
func huffFinish(word int64, n int64, out []string) string {
	if (n == 0) {
		return bytesConcat(reverse(out))
	} else {
		return huffFinish(alShr(word, 8), alWrap((n - 1)), alCons(bytesByte(word), out))
	}
}

// Encode full words without a temporary per input byte; the accumulator holds at most 61 bits.
// local
func huffEncodeLoop(s string, i int64, n int64, codes []int64, lens []int64, acc int64, nbits int64, out []string) string {
	if (i >= n) {
		pad := (alWrap((0 - nbits)) & 7)
		tail := (alWrap(alShl(acc, pad)) | alWrap((alWrap(alShl(1, pad)) - 1)))
		bits := alWrap((nbits + pad))
		if (bits == 0) {
			return huffFinish(0, 0, out)
		} else {
			return huffFinish(swapU32(alWrap(alShl(tail, alWrap((32 - bits))))), alShr(bits, 3), out)
		}
	} else {
		b := alAt(s, i)
		bl := alAt(lens, b)
		acc1 := (alWrap(alShl(acc, bl)) | alVecRef(codes, b))
		nb1 := alWrap((nbits + bl))
		if (nb1 < 32) {
			return huffEncodeLoop(s, alWrap((i + 1)), n, codes, lens, acc1, nb1, out)
		} else {
			rem := alWrap((nb1 - 32))
			word := (alShr(acc1, rem) & 4294967295)
			return huffEncodeLoop(
				s,
				alWrap((i + 1)),
				n,
				codes,
				lens,
				(acc1 & alWrap((alWrap(alShl(1, rem)) - 1))),
				rem,
				alCons(u32Be(word), out),
			)
		}
	}
}

// Encode s using a prebuilt RFC 7541 Appendix B Huffman table.
// local
func huffEncodeWithTable(ht H2HuffTable, s string) string {
	return huffEncodeLoop(s, 0, alLen(s), h2hufftableCodes(ht), h2hufftableLens(ht), 0, 0, nil)
}

// Encode s using RFC 7541 Appendix B Huffman coding.
func acrH2HuffmanEncode(s string) string {
	return huffEncodeWithTable(buildHuffTable(), s)
}

// Traverse the trie within each input byte, carrying scalar state across byte boundaries.
// Check the output limit before accepting each symbol, even when the word is not yet flushed.
// local
func huffDecodeLoop(s string, i int64, n int64, oct int64, bitIdx int64, node int64, bitsInSym int64, allOnes bool, left []int64, right []int64, syms []int64, word int64, out []string, count int64, limit int64) HpackStrRes {
	if (bitIdx < 0) {
		if (i >= n) {
			if ((bitsInSym <= 7) && ((bitsInSym == 0) || alTruthy(allOnes))) {
				return HpackStrOk{Val: huffFinish(word, (count & 3), out), NextPos: n}
			} else {
				return HpackStrErr{Detail: "invalid HPACK Huffman string"}
			}
		} else {
			return huffDecodeLoop(
				s,
				alWrap((i + 1)),
				n,
				alAt(s, i),
				7,
				node,
				bitsInSym,
				allOnes,
				left,
				right,
				syms,
				word,
				out,
				count,
				limit,
			)
		}
	} else {
		b := (alShr(oct, bitIdx) & 1)
		next := func() any { if (b == 0) { return alVecRef(left, node) }; return alVecRef(right, node) }()
		bit1 := alWrap((bitIdx - 1))
		if (next < 0) {
			return HpackStrErr{Detail: "invalid HPACK Huffman string"}
		} else {
			symbol := alVecRef(syms, next)
			if (symbol == 256) {
				return HpackStrErr{Detail: "invalid HPACK Huffman string"}
			} else if (symbol < 0) {
				return huffDecodeLoop(
					s,
					i,
					n,
					oct,
					bit1,
					next,
					alWrap((bitsInSym + 1)),
					alAnd(allOnes, func() any { return (b == 1) }),
					left,
					right,
					syms,
					word,
					out,
					count,
					limit,
				)
			} else if (count >= limit) {
				return HpackStrErr{Detail: hpackListErr()}
			} else {
				slot := (count & 3)
				word1 := (word | alWrap(alShl(symbol, alWrap(alShl(slot, 3)))))
				if (slot == 3) {
					return huffDecodeLoop(
						s,
						i,
						n,
						oct,
						bit1,
						0,
						0,
						true,
						left,
						right,
						syms,
						0,
						alCons(bytesU32(word1), out),
						alWrap((count + 1)),
						limit,
					)
				} else {
					return huffDecodeLoop(
						s,
						i,
						n,
						oct,
						bit1,
						0,
						0,
						true,
						left,
						right,
						syms,
						word1,
						out,
						alWrap((count + 1)),
						limit,
					)
				}
			}
		}
	}
}

// Decode directly from a checked input range, allowing at most limit decoded bytes.
// local
func huffDecodeBounded(ht H2HuffTable, s string, start int64, end int64, limit int64) HpackStrRes {
	return huffDecodeLoop(
		s,
		start,
		end,
		0,
		-1,
		0,
		0,
		true,
		h2hufftableTrieLeft(ht),
		h2hufftableTrieRight(ht),
		h2hufftableTrieSym(ht),
		0,
		nil,
		0,
		limit,
	)
}

// Decode a Huffman-encoded string using a prebuilt RFC 7541 Appendix B Huffman table.
// local
func huffDecodeWithTable(ht H2HuffTable, s string) *string {
	__xar_m := huffDecodeBounded(ht, s, 0, alLen(s), alWrap((alLen(s) * 2)))
	if __xar_v, ok := __xar_m.(HpackStrOk); ok {
		v := __xar_v.Val
		_ = v
		np := __xar_v.NextPos
		_ = np
		return v
	}
	if __xar_v, ok := __xar_m.(HpackStrErr); ok {
		detail := __xar_v.Detail
		_ = detail
		return nil
	}
	panic("non-exhaustive")
}

// Decode an RFC 7541 Appendix B Huffman-encoded byte string, returning nil on invalid code or padding.
func acrH2HuffmanDecode(s string) *string {
	return huffDecodeWithTable(buildHuffTable(), s)
}

// RFC 7541 Appendix A in wire-index order; slot zero is not a valid index.
// local
func hpackStaticEntries() []struct{ Head string; Tail string } {
	return []any{
		""(""),
		":authority"(""),
		":method"("GET"),
		":method"("POST"),
		":path"("/"),
		":path"("/index.html"),
		":scheme"("http"),
		":scheme"("https"),
		":status"("200"),
		":status"("204"),
		":status"("206"),
		":status"("304"),
		":status"("400"),
		":status"("404"),
		":status"("500"),
		"accept-charset"(""),
		"accept-encoding"("gzip, deflate"),
		"accept-language"(""),
		"accept-ranges"(""),
		"accept"(""),
		"access-control-allow-origin"(""),
		"age"(""),
		"allow"(""),
		"authorization"(""),
		"cache-control"(""),
		"content-disposition"(""),
		"content-encoding"(""),
		"content-language"(""),
		"content-length"(""),
		"content-location"(""),
		"content-range"(""),
		"content-type"(""),
		"cookie"(""),
		"date"(""),
		"etag"(""),
		"expect"(""),
		"expires"(""),
		"from"(""),
		"host"(""),
		"if-match"(""),
		"if-modified-since"(""),
		"if-none-match"(""),
		"if-range"(""),
		"if-unmodified-since"(""),
		"last-modified"(""),
		"link"(""),
		"location"(""),
		"max-forwards"(""),
		"proxy-authenticate"(""),
		"proxy-authorization"(""),
		"range"(""),
		"referer"(""),
		"refresh"(""),
		"retry-after"(""),
		"server"(""),
		"set-cookie"(""),
		"strict-transport-security"(""),
		"transfer-encoding"(""),
		"user-agent"(""),
		"vary"(""),
		"via"(""),
		"www-authenticate"(""),
	}
}

// Build the name-to-first-index lookup once when creating a context, from the wire table.
// local
func hpackIndexNames(idx int64, names map[string]int64) map[string]int64 {
	if (idx == 0) {
		return names
	} else {
		return hpackIndexNames(alWrap((idx - 1)), alPut(names, alHead(alAt(hpackStaticEntries(), idx)), idx))
	}
}

// Compute the RFC 7541 Section 4.1 size of a dynamic table entry (name + value + 32).
// local
func hpackEntrySize(name string, val string) int64 {
	return alWrap((alWrap((alLen(name) + alLen(val))) + 32))
}

// Construct a fresh HPACK context with the given initial and protocol max dynamic table size.
func acrH2HpackNew(maxTableSize int64) HpackCtx {
	return makeHpackctx(
		nil,
		0,
		maxTableSize,
		maxTableSize,
		buildHuffTable(),
		-1,
		hpackIndexNames(61, map[any]any{}),
	)
}

// Drop the oldest (last) entry from a non-empty dynamic table entry list.
// local
func dropLastEntry(xs []struct{ Head string; Tail string }, acc []struct{ Head string; Tail string }) struct{ Head []struct{ Head string; Tail string }; Tail struct{ Head string; Tail string } } {
	if (alTail(xs) == nil) {
		return alCons(reverse(acc), alHead(xs))
	} else {
		return dropLastEntry(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Evict oldest entries until dynamic table size fits within target-max.
// local
func hpackEvict(entries []struct{ Head string; Tail string }, sz int64, targetMax int64) struct{ Head []struct{ Head string; Tail string }; Tail int64 } {
	if ((sz <= targetMax) || (entries == nil)) {
		return alCons(entries, sz)
	} else {
		dropped := dropLastEntry(entries, nil)
		rest := alHead(dropped)
		lastE := alTail(dropped)
		esz := hpackEntrySize(alHead(lastE), alTail(lastE))
		return hpackEvict(rest, alWrap((sz - esz)), targetMax)
	}
}

// Update the HPACK context's active max dynamic table size, evicting entries as needed.
func acrH2HpackSetMaxSize(ctx HpackCtx, newMax int64) HpackCtx {
	ev := hpackEvict(hpackctxEntries(ctx), hpackctxSize(ctx), newMax)
	return makeHpackctx(
		alHead(ev),
		alTail(ev),
		newMax,
		hpackctxProtoMaxSize(ctx),
		hpackctxHuff(ctx),
		hpackctxPendingUpd(ctx),
		hpackctxStaticNames(ctx),
	)
}

// Apply a peer SETTINGS_HEADER_TABLE_SIZE to an encoder context; a shrink evicts entries and
// queues the RFC 7541 Section 4.2 dynamic table size update for the next header block.
func acrH2HpackSetProtoMax(ctx HpackCtx, protoMax int64) HpackCtx {
	oldMax := hpackctxMaxSize(ctx)
	effMax := fxMin(oldMax, protoMax)
	ev := hpackEvict(hpackctxEntries(ctx), hpackctxSize(ctx), effMax)
	pend := func() any { if (effMax == oldMax) { return hpackctxPendingUpd(ctx) }; return effMax }()
	return makeHpackctx(
		alHead(ev),
		alTail(ev),
		effMax,
		protoMax,
		hpackctxHuff(ctx),
		pend,
		hpackctxStaticNames(ctx),
	)
}

// Insert (name . val) at the front of the HPACK dynamic table per RFC 7541 Section 4.4.
// local
func hpackInsert(ctx HpackCtx, name string, val string) HpackCtx {
	esz := hpackEntrySize(name, val)
	msz := hpackctxMaxSize(ctx)
	pmsz := hpackctxProtoMaxSize(ctx)
	ht := hpackctxHuff(ctx)
	if (esz > msz) {
		return makeHpackctx(nil, 0, msz, pmsz, ht, hpackctxPendingUpd(ctx), hpackctxStaticNames(ctx))
	} else {
		ev := hpackEvict(hpackctxEntries(ctx), hpackctxSize(ctx), alWrap((msz - esz)))
		return makeHpackctx(
			alCons(alCons(name, val), alHead(ev)),
			alWrap((alTail(ev) + esz)),
			msz,
			pmsz,
			ht,
			hpackctxPendingUpd(ctx),
			hpackctxStaticNames(ctx),
		)
	}
}

// Fetch entry at 0-based offset k in a list of (name . val) pairs, or nil if out of range.
// local
func listNthEntry(xs []struct{ Head string; Tail string }, k int64) *struct{ Head string; Tail string } {
	if (xs == nil) {
		return nil
	} else if (k == 0) {
		return alHead(xs)
	} else {
		return listNthEntry(alTail(xs), alWrap((k - 1)))
	}
}

// Look up 1-based HPACK index across static (1..61) and dynamic (62..) tables.
// local
func hpackTableGet(ctx HpackCtx, idx int64) *struct{ Head string; Tail string } {
	if (idx <= 0) {
		return nil
	} else if (idx <= 61) {
		return alAt(hpackStaticEntries(), idx)
	} else {
		return listNthEntry(hpackctxEntries(ctx), alWrap((idx - 62)))
	}
}

// Check only the selected name's contiguous entries (at most seven, for :status).
// local
func hpackStaticExact(name string, val string, idx int64) int64 {
	if (idx > 61) {
		return 0
	} else {
		entry := alAt(hpackStaticEntries(), idx)
		if (!(alEqual(alHead(entry), name))) {
			return 0
		} else if alEqual(alTail(entry), val) {
			return idx
		} else {
			return hpackStaticExact(name, val, alWrap((idx + 1)))
		}
	}
}

// Search dynamic table entries starting at index idx for exact or name-only match.
// local
func hpackFindDynamic(xs []struct{ Head string; Tail string }, name string, val string, idx int64, nameIdx int64) struct{ Head int64; Tail bool } {
	if (xs == nil) {
		return alCons(nameIdx, nil)
	} else {
		e := alHead(xs)
		if alEqual(alHead(e), name) {
			if alEqual(alTail(e), val) {
				return alCons(idx, true)
			} else {
				return hpackFindDynamic(
					alTail(xs),
					name,
					val,
					alWrap((idx + 1)),
					func() any { if (nameIdx == 0) { return idx }; return nameIdx }(),
				)
			}
		} else {
			return hpackFindDynamic(alTail(xs), name, val, alWrap((idx + 1)), nameIdx)
		}
	}
}

// Search static then dynamic table for (name . val), returning (cons index exact-match-p).
// local
func hpackFind(ctx HpackCtx, name string, val string) struct{ Head int64; Tail bool } {
	first := alMapGetOr(hpackctxStaticNames(ctx), name, 0)
	exact := func() any { if (first == 0) { return 0 }; return hpackStaticExact(name, val, first) }()
	if (exact > 0) {
		return alCons(exact, true)
	} else {
		return hpackFindDynamic(hpackctxEntries(ctx), name, val, 62, first)
	}
}

// Add the HPACK literal's prefix and body to the reverse wire list without copying the body.
// local
func hpackEncodeStr(ht H2HuffTable, s string, useHuffman bool, acc []string) []string {
	hs := func() any { if alTruthy(useHuffman) { return huffEncodeWithTable(ht, s) }; return s }()
	if (alLen(hs) < alLen(s)) {
		return alCons(hs, alCons(acrH2HpackIntEncode(alLen(hs), 128, 7), acc))
	} else {
		return alCons(s, alCons(acrH2HpackIntEncode(alLen(s), 0, 7), acc))
	}
}

// Encode header list sequentially, threading updated HpackCtx.
// local
func hpackEncodeLoop(ctx HpackCtx, hdrs []struct{ Head string; Tail string }, useHuffman bool, acc []string) struct{ Head string; Tail HpackCtx } {
	if (hdrs == nil) {
		return alCons(bytesConcat(reverse(acc)), ctx)
	} else {
		h := alHead(hdrs)
		name := alHead(h)
		val := alTail(h)
		found := hpackFind(ctx, name, val)
		idx := alHead(found)
		exact := alTail(found)
		ht := hpackctxHuff(ctx)
		if alTruthy(exact) {
			wire := acrH2HpackIntEncode(idx, 128, 7)
			return hpackEncodeLoop(ctx, alTail(hdrs), useHuffman, alCons(wire, acc))
		} else if (idx > 0) {
			chunks := hpackEncodeStr(ht, val, useHuffman, alCons(acrH2HpackIntEncode(idx, 64, 6), acc))
			ctx1 := hpackInsert(ctx, name, val)
			return hpackEncodeLoop(ctx1, alTail(hdrs), useHuffman, chunks)
		} else {
			nameChunks := hpackEncodeStr(ht, name, useHuffman, alCons(bytesByte(64), acc))
			chunks := hpackEncodeStr(ht, val, useHuffman, nameChunks)
			ctx1 := hpackInsert(ctx, name, val)
			return hpackEncodeLoop(ctx1, alTail(hdrs), useHuffman, chunks)
		}
	}
}

// Encode a list of (name . value) header pairs into an HPACK header block, returning (cons wire ctx).
func acrH2HpackEncode(ctx HpackCtx, headers []struct{ Head string; Tail string }, useHuffman bool) struct{ Head string; Tail HpackCtx } {
	pend := hpackctxPendingUpd(ctx)
	if (pend < 0) {
		return hpackEncodeLoop(ctx, headers, useHuffman, nil)
	} else {
		ctx1 := makeHpackctx(
			hpackctxEntries(ctx),
			hpackctxSize(ctx),
			hpackctxMaxSize(ctx),
			hpackctxProtoMaxSize(ctx),
			hpackctxHuff(ctx),
			-1,
			hpackctxStaticNames(ctx),
		)
		return hpackEncodeLoop(ctx1, headers, useHuffman, []any{acrH2HpackIntEncode(pend, 32, 5)})
	}
}

// Error detail for a decoded header list past acr-h2-max-header-list.
// local
func hpackListErr() string {
	return "HPACK decoded header list exceeds acr-h2-max-header-list"
}

// Decode an HPACK string literal (raw or Huffman-coded) starting at pos in block, failing closed
// before slicing or decoding once its decoded length would exceed budget bytes.
// local
func hpackDecodeStr(ht H2HuffTable, block string, pos int64, budget int64) HpackStrRes {
	blen := alLen(block)
	if (pos >= blen) {
		return HpackStrErr{Detail: "truncated HPACK string"}
	} else if (budget < 0) {
		return HpackStrErr{Detail: hpackListErr()}
	} else {
		isHuff := (!((alAt(block, pos) & 128) == 0))
		__xar_m := acrH2HpackIntDecode(block, pos, 7)
		if __xar_v, ok := __xar_m.(HpackIntErr); ok {
			detail := __xar_v.Detail
			_ = detail
			return HpackStrErr{Detail: detail}
		}
		if __xar_v, ok := __xar_m.(HpackIntOk); ok {
			slen := __xar_v.Val
			_ = slen
			p1 := __xar_v.NextPos
			_ = p1
			if (alWrap((p1 + slen)) > blen) {
				return HpackStrErr{Detail: "HPACK string exceeds header block"}
			} else if (!alTruthy(isHuff)) {
				if (slen > budget) {
					return HpackStrErr{Detail: hpackListErr()}
				} else {
					return HpackStrOk{Val: alSub(block, p1, alWrap((p1 + slen))), NextPos: alWrap((p1 + slen))}
				}
			} else if (alWrap((slen * 8)) > alWrap((alWrap((budget * 30)) + 7))) {
				return HpackStrErr{Detail: hpackListErr()}
			} else {
				return huffDecodeBounded(ht, block, p1, alWrap((p1 + slen)), budget)
			}
		}
		panic("non-exhaustive")
	}
}

// Remaining decoded bytes available to the next field's name and value under the list bound.
// local
func hpackFieldBudget(used int64) int64 {
	return alWrap((alWrap((acrH2MaxHeaderList() - used)) - 32))
}

// Decode literal header field name+value (incremental, without-indexing, or never-indexed).
// local
func hpackDecodeLiteral(ctx HpackCtx, block string, pos int64, prefixBits int64, doIndex bool, acc []struct{ Head string; Tail string }, used int64) HpackDecodeRes {
	ht := hpackctxHuff(ctx)
	__xar_m := acrH2HpackIntDecode(block, pos, prefixBits)
	if __xar_v, ok := __xar_m.(HpackIntErr); ok {
		detail := __xar_v.Detail
		_ = detail
		return HpackErr{Detail: detail}
	}
	if __xar_v, ok := __xar_m.(HpackIntOk); ok {
		nameIdx := __xar_v.Val
		_ = nameIdx
		p1 := __xar_v.NextPos
		_ = p1
		if (nameIdx > 0) {
			entry := hpackTableGet(ctx, nameIdx)
			if (entry == nil) {
				return HpackErr{Detail: "HPACK literal name index out of bounds"}
			} else {
				__xar_m_2 := hpackDecodeStr(ht, block, p1, alWrap((hpackFieldBudget(used) - alLen(alHead(entry)))))
				if __xar_v_2, ok := __xar_m_2.(HpackStrErr); ok {
					detail := __xar_v_2.Detail
					_ = detail
					return HpackErr{Detail: detail}
				}
				if __xar_v_2, ok := __xar_m_2.(HpackStrOk); ok {
					val := __xar_v_2.Val
					_ = val
					p2 := __xar_v_2.NextPos
					_ = p2
					return hpackDecodeInsertEmit(ctx, block, p2, alHead(entry), val, doIndex, acc, used)
				}
				panic("non-exhaustive")
			}
		} else {
			__xar_m_2 := hpackDecodeStr(ht, block, p1, hpackFieldBudget(used))
			if __xar_v_2, ok := __xar_m_2.(HpackStrErr); ok {
				detail := __xar_v_2.Detail
				_ = detail
				return HpackErr{Detail: detail}
			}
			if __xar_v_2, ok := __xar_m_2.(HpackStrOk); ok {
				name := __xar_v_2.Val
				_ = name
				p2 := __xar_v_2.NextPos
				_ = p2
				__xar_m_3 := hpackDecodeStr(ht, block, p2, alWrap((hpackFieldBudget(used) - alLen(name))))
				if __xar_v_3, ok := __xar_m_3.(HpackStrErr); ok {
					detail := __xar_v_3.Detail
					_ = detail
					return HpackErr{Detail: detail}
				}
				if __xar_v_3, ok := __xar_m_3.(HpackStrOk); ok {
					val := __xar_v_3.Val
					_ = val
					p3 := __xar_v_3.NextPos
					_ = p3
					return hpackDecodeInsertEmit(ctx, block, p3, name, val, doIndex, acc, used)
				}
				panic("non-exhaustive")
			}
			panic("non-exhaustive")
		}
	}
	panic("non-exhaustive")
}

// Check one decoded literal against the header list bound before any dynamic table insertion,
// then index it (when do-index) and append it.
// local
func hpackDecodeInsertEmit(ctx HpackCtx, block string, pos int64, name string, val string, doIndex bool, acc []struct{ Head string; Tail string }, used int64) HpackDecodeRes {
	if (alWrap((used + hpackEntrySize(name, val))) > acrH2MaxHeaderList()) {
		return HpackErr{Detail: hpackListErr()}
	} else {
		return hpackDecodeEmit(
			func() any { if alTruthy(doIndex) { return hpackInsert(ctx, name, val) }; return ctx }(),
			block,
			pos,
			alLen(block),
			name,
			val,
			acc,
			used,
		)
	}
}

// Decoded header list bound (RFC 7541 Section 4.1 sizes: name + value + 32 per field). Indexed
// references to one large dynamic entry would otherwise expand a 256 KiB block into gigabytes of
// repeated fields (an HPACK bomb), so decoding fails closed past this many bytes.
func acrH2MaxHeaderList() int64 {
	return 65536
}

// Append one decoded field, failing closed once the decoded header list exceeds its bound.
// local
func hpackDecodeEmit(ctx HpackCtx, block string, pos int64, blen int64, name string, val string, acc []struct{ Head string; Tail string }, used int64) HpackDecodeRes {
	used1 := alWrap((used + hpackEntrySize(name, val)))
	if (used1 > acrH2MaxHeaderList()) {
		return HpackErr{Detail: hpackListErr()}
	} else {
		return hpackDecodeLoop(ctx, block, pos, blen, -1, alCons(alCons(name, val), acc), used1)
	}
}

// Decode an HPACK header block byte-by-byte, enforcing RFC 7541 rules, size update placement, a bound
// on consecutive leading dynamic table size updates (upds-left: -1 after any field), and the
// acr-h2-max-header-list budget (used) that bounds dynamic-table bombs before they allocate.
// local
func hpackDecodeLoop(ctx HpackCtx, block string, pos int64, blen int64, updsLeft int64, acc []struct{ Head string; Tail string }, used int64) HpackDecodeRes {
	if (pos >= blen) {
		return HpackOk{Headers: reverse(acc), Ctx: ctx}
	} else {
		b := alAt(block, pos)
		if (!((b & 128) == 0)) {
			__xar_m := acrH2HpackIntDecode(block, pos, 7)
			if __xar_v, ok := __xar_m.(HpackIntErr); ok {
				detail := __xar_v.Detail
				_ = detail
				return HpackErr{Detail: detail}
			}
			if __xar_v, ok := __xar_m.(HpackIntOk); ok {
				idx := __xar_v.Val
				_ = idx
				p1 := __xar_v.NextPos
				_ = p1
				entry := hpackTableGet(ctx, idx)
				if (entry == nil) {
					return HpackErr{Detail: "HPACK indexed field out of bounds"}
				} else {
					return hpackDecodeEmit(ctx, block, p1, blen, alHead(entry), alTail(entry), acc, used)
				}
			}
			panic("non-exhaustive")
		} else if (!((b & 64) == 0)) {
			return hpackDecodeLiteral(ctx, block, pos, 6, true, acc, used)
		} else if (!((b & 32) == 0)) {
			if (updsLeft < 0) {
				return HpackErr{Detail: "HPACK dynamic table size update after header field"}
			} else if (updsLeft == 0) {
				return HpackErr{Detail: "too many HPACK dynamic table size updates"}
			} else {
				__xar_m := acrH2HpackIntDecode(block, pos, 5)
				if __xar_v, ok := __xar_m.(HpackIntErr); ok {
					detail := __xar_v.Detail
					_ = detail
					return HpackErr{Detail: detail}
				}
				if __xar_v, ok := __xar_m.(HpackIntOk); ok {
					nsz := __xar_v.Val
					_ = nsz
					p1 := __xar_v.NextPos
					_ = p1
					if (nsz > hpackctxProtoMaxSize(ctx)) {
						return HpackErr{Detail: "HPACK dynamic table size update exceeds protocol max"}
					} else {
						return hpackDecodeLoop(
							acrH2HpackSetMaxSize(ctx, nsz),
							block,
							p1,
							blen,
							alWrap((updsLeft - 1)),
							acc,
							used,
						)
					}
				}
				panic("non-exhaustive")
			}
		} else {
			return hpackDecodeLiteral(ctx, block, pos, 4, nil, acc, used)
		}
	}
}

// Decode an RFC 7541 HPACK header block, returning HpackOk(headers, updated-ctx) or HpackErr.
func acrH2HpackDecode(ctx HpackCtx, block string) HpackDecodeRes {
	return hpackDecodeLoop(ctx, block, 0, alLen(block), 32, nil, 0)
}

// Wrap a lib/acr_net.aln TCP socket descriptor in a pluggable H2Transport.
func acrH2TcpTransport(fd int64) H2Transport {
	return H2TcpTransport{Fd: fd}
}

// Actor loop backing a closure-based pluggable H2Transport; only the owns-close actor invokes cfn
// so the underlying descriptor is closed exactly once.
// The !e parameter publishes the closures' capabilities, so each call is statically effect-checked.
// local
// !caps: (!io !actors !e)
func h2ClosureTrLoop(rfn func(int64, int64) *string, wfn func(string, int64) *int64, cfn func() bool, ownsClose bool) AlSym {
	tself := self()
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(H2TrRead); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		maxBytes := __xar_v.MaxBytes
		_ = maxBytes
		timeoutMs := __xar_v.TimeoutMs
		_ = timeoutMs
		send(replyTo, H2TrReadRes{From: tself, Data: rfn(maxBytes, timeoutMs)})
		return h2ClosureTrLoop(rfn, wfn, cfn, ownsClose)
	}
	if __xar_v, ok := __xar_msg.(H2TrWrite); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		data := __xar_v.Data
		_ = data
		timeoutMs := __xar_v.TimeoutMs
		_ = timeoutMs
		send(replyTo, H2TrWriteRes{From: tself, Wrote: wfn(data, timeoutMs)})
		return h2ClosureTrLoop(rfn, wfn, cfn, ownsClose)
	}
	if __xar_v, ok := __xar_msg.(H2TrClose); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		send(
			replyTo,
			H2TrCloseRes{From: tself, Ok: func() any { if alTruthy(ownsClose) { return cfn() }; return true }()},
		)
		return alSym("closed")
	}
	panic("non-exhaustive")
}

// Construct a full-duplex pluggable H2Transport from read, write, and close closures (e.g. TLS 1.3 ALPN h2).
// !caps: (!io !actors !e)
func acrH2MakeTransport(rfn func(int64, int64) *string, wfn func(string, int64) *int64, cfn func() bool) H2Transport {
	rActor := spawn(
		func() any {
			return h2ClosureTrLoop(rfn, wfn, cfn, nil)
		},
		nil,
	)
	wActor := spawn(
		func() any {
			return h2ClosureTrLoop(rfn, wfn, cfn, true)
		},
		nil,
	)
	return H2ActorTransport{Reader: rActor, Writer: wActor}
}

// Perform one read on H2Transport tr; a negative timeout-ms waits indefinitely (idle connections).
// local
// !caps: (!io !actors)
func transportRead(tr H2Transport, maxBytes int64, timeoutMs int64) *string {
	__xar_m := tr
	if __xar_v, ok := __xar_m.(H2TcpTransport); ok {
		fd := __xar_v.Fd
		_ = fd
		return net.acrTcpReadOpt(fd, maxBytes, timeoutMs)
	}
	if __xar_v, ok := __xar_m.(H2ActorTransport); ok {
		reader := __xar_v.Reader
		_ = reader
		_writer := __xar_v.Writer
		_ = _writer
		me := self()
		send(reader, H2TrRead{ReplyTo: me, MaxBytes: maxBytes, TimeoutMs: timeoutMs})
		if (timeoutMs < 0) {
			__xar_msg := alRecv() // recv-match
			if __xar_v_2, ok := __xar_msg.(H2TrReadRes); ok {
				from := __xar_v_2.From
				_ = from
				data := __xar_v_2.Data
				_ = data
				if alEqual(from, reader) {
					return data
				}
			}
			if (alIsPair(__xar_msg) &&
				(alHead(__xar_msg) == alSym("down")) &&
				(alIsPair(alTail(__xar_msg)) &&
					(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
				p := alHead(alTail(__xar_msg))
				_ = p
				if alEqual(p, reader) {
					return nil
				}
			}
			panic("non-exhaustive")
		} else {
			__xar_msg := alRecvTimeout(alWrap((timeoutMs + 5000))) // recv-match
			if __xar_msg == nil {
				return nil
			} else {
				__xar_m_2 := alAt(__xar_msg, 1)
				if __xar_v_2, ok := __xar_m_2.(H2TrReadRes); ok {
					from := __xar_v_2.From
					_ = from
					data := __xar_v_2.Data
					_ = data
					if alEqual(from, reader) {
						return data
					}
				}
				if (alIsPair(__xar_m_2) &&
					(alHead(__xar_m_2) == alSym("down")) &&
					(alIsPair(alTail(__xar_m_2)) &&
						(alIsPair(alTail(alTail(__xar_m_2))) && (alTail(alTail(alTail(__xar_m_2))) == nil)))) {
					p := alHead(alTail(__xar_m_2))
					_ = p
					if alEqual(p, reader) {
						return nil
					}
				}
				panic("non-exhaustive")
			}
		}
	}
	panic("non-exhaustive")
}

// Monitor an actor-backed transport's read actor once per frame-reader actor, so a read actor that
// exits on close (before answering a pending read) wakes the indefinitely blocked reader.
// local
// !caps: !actors
func transportWatch(tr H2Transport) bool {
	__xar_m := tr
	if __xar_v, ok := __xar_m.(H2ActorTransport); ok {
		reader := __xar_v.Reader
		_ = reader
		_writer := __xar_v.Writer
		_ = _writer
		monitor(reader)
		return true
	}
	return nil
}

// Perform one write on H2Transport tr.
// local
// !caps: (!io !actors)
func transportWrite(tr H2Transport, data string, timeoutMs int64) *int64 {
	__xar_m := tr
	if __xar_v, ok := __xar_m.(H2TcpTransport); ok {
		fd := __xar_v.Fd
		_ = fd
		return net.acrTcpWriteOpt(fd, data, timeoutMs)
	}
	if __xar_v, ok := __xar_m.(H2ActorTransport); ok {
		_reader := __xar_v.Reader
		_ = _reader
		writer := __xar_v.Writer
		_ = writer
		me := self()
		send(writer, H2TrWrite{ReplyTo: me, Data: data, TimeoutMs: timeoutMs})
		__xar_msg := alRecvTimeout(alWrap((fxMax(timeoutMs, 0) + 5000))) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m_2 := alAt(__xar_msg, 1)
			if __xar_v_2, ok := __xar_m_2.(H2TrWriteRes); ok {
				from := __xar_v_2.From
				_ = from
				wrote := __xar_v_2.Wrote
				_ = wrote
				if alEqual(from, writer) {
					return wrote
				}
			}
			panic("non-exhaustive")
		}
	}
	panic("non-exhaustive")
}

// Close H2Transport tr: the writer actor closes the descriptor, then the reader is told to exit.
// local
// !caps: (!io !actors)
func transportClose(tr H2Transport) bool {
	__xar_m := tr
	if __xar_v, ok := __xar_m.(H2TcpTransport); ok {
		fd := __xar_v.Fd
		_ = fd
		return net.acrTcpClose(fd)
	}
	if __xar_v, ok := __xar_m.(H2ActorTransport); ok {
		reader := __xar_v.Reader
		_ = reader
		writer := __xar_v.Writer
		_ = writer
		me := self()
		send(writer, H2TrClose{ReplyTo: me})
		ok := func() any {
			__xar_msg := alRecvTimeout(5000) // recv-match
			if __xar_msg == nil {
				return nil
			} else {
				__xar_m_2 := alAt(__xar_msg, 1)
				if __xar_v_2, ok := __xar_m_2.(H2TrCloseRes); ok {
					from := __xar_v_2.From
					_ = from
					res := __xar_v_2.Ok
					_ = res
					if alEqual(from, writer) {
						return res
					}
				}
				return nil
			}
		}()
		send(reader, H2TrClose{ReplyTo: me})
		return ok
	}
	panic("non-exhaustive")
}

// Write all bytes of data to tr, returning t on full write or nil on error/EOF.
// local
// !caps: (!io !actors)
func transportWriteAll(tr H2Transport, data string, timeoutMs int64) bool {
	n := alLen(data)
	if (n == 0) {
		return true
	} else {
		wrote := transportWrite(tr, data, timeoutMs)
		if (wrote == nil) {
			return nil
		} else if (wrote <= 0) {
			return nil
		} else if (wrote >= n) {
			return true
		} else {
			return transportWriteAll(tr, alSub(data, wrote, n), timeoutMs)
		}
	}
}

// Gather short transport reads without recopying the accumulated prefix on every read.
// local
// !caps: (!io !actors)
func transportReadMore(tr H2Transport, rem int64, timeoutMs int64, chunks []string) H2ExactRes {
	chunk := transportRead(tr, fxMax(4096, rem), timeoutMs)
	if (chunk == nil) {
		return H2ExactEof{}
	} else {
		n := alLen(chunk)
		if (n == 0) {
			return H2ExactEof{}
		} else if (n < rem) {
			return transportReadMore(tr, alWrap((rem - n)), timeoutMs, alCons(chunk, chunks))
		} else {
			last := func() any { if (n == rem) { return chunk }; return alSub(chunk, 0, rem) }()
			return H2ExactOk{Data: func() any { if (chunks == nil) { return last }; return bytesConcat(reverse(alCons(last, chunks))) }(), Rest: func() any { if (n == rem) { return "" }; return alSub(chunk, rem, n) }()}
		}
	}
}

// Read exactly need bytes, keeping any overread separate from the concatenated payload.
// local
// !caps: (!io !actors)
func transportReadExact(tr H2Transport, buf string, need int64, timeoutMs int64) H2ExactRes {
	blen := alLen(buf)
	if (need == 0) {
		return H2ExactOk{Data: "", Rest: buf}
	} else if (blen == need) {
		return H2ExactOk{Data: buf, Rest: ""}
	} else if (blen > need) {
		return H2ExactOk{Data: alSub(buf, 0, need), Rest: alSub(buf, need, blen)}
	} else {
		return transportReadMore(
			tr,
			alWrap((need - blen)),
			timeoutMs,
			func() any { if (blen == 0) { return nil }; return []any{buf} }(),
		)
	}
}

// Build a typed HTTP/2 response map with :status, :headers, and :body.
func acrH2Response(status int64, headers map[string]string, body string) H2RespMap {
	m0 := map[any]any{alSym(":status"): H2VInt{V: status}}
	m1 := alPut(m0, alSym(":headers"), H2VHdrs{V: headers})
	m2 := alPut(m1, alSym(":body"), H2VStr{V: body})
	return m2
}

// Preserve the typed H2Val patterns while sharing absent-key and wrong-tag handling.
// macro
func h2MapField(m any, k any, tag any, fallback any) any {
	return alQuasiquote(alList(alSym("if"), alList(alSym("has"), alUnquote(m), alUnquote(k)), alList(alSym("match"), alList(alSym("get"), alUnquote(m), alUnquote(k)), alList(alList(alUnquote(tag), alSym("v")), alSym("v")), alList(alSym("_"), alUnquote(fallback))), alUnquote(fallback)))
}

// Extract a string field from an H2Val map, returning fallback if missing or wrong tag.
// local
func h2MapStr(m map[AlSym]H2Val, k AlSym, fallback string) string {
	return h2MapField(m, k, h2vstr, fallback)
}

// Extract an integer field from an H2Val map, returning fallback if missing or wrong tag.
// local
func h2MapI64(m map[AlSym]H2Val, k AlSym, fallback int64) int64 {
	return h2MapField(m, k, h2vint, fallback)
}

// Extract a string-to-string header map from an H2Val map, returning empty map if missing.
// local
func h2MapHdrs(m map[AlSym]H2Val, k AlSym) map[string]string {
	return h2MapField(m, k, h2vhdrs, map[any]any{})
}

// Return the :method string from an HTTP/2 request map.
func acrH2ReqMethod(req H2ReqMap) string {
	return h2MapStr(req, alSym(":method"), "")
}

// Return the :path string from an HTTP/2 request map.
func acrH2ReqPath(req H2ReqMap) string {
	return h2MapStr(req, alSym(":path"), "/")
}

// Return the :scheme string from an HTTP/2 request map.
func acrH2ReqScheme(req H2ReqMap) string {
	return h2MapStr(req, alSym(":scheme"), "http")
}

// Return the :authority string from an HTTP/2 request map.
func acrH2ReqAuthority(req H2ReqMap) string {
	return h2MapStr(req, alSym(":authority"), "")
}

// Return the :headers map from an HTTP/2 request map.
func acrH2ReqHeaders(req H2ReqMap) map[string]string {
	return h2MapHdrs(req, alSym(":headers"))
}

// Return the :body string from an HTTP/2 request map.
func acrH2ReqBody(req H2ReqMap) string {
	return h2MapStr(req, alSym(":body"), "")
}

// Return the :status code from an HTTP/2 response map.
func acrH2RespStatus(resp H2RespMap) int64 {
	return h2MapI64(resp, alSym(":status"), 200)
}

// Return the :headers map from an HTTP/2 response map.
func acrH2RespHeaders(resp H2RespMap) map[string]string {
	return h2MapHdrs(resp, alSym(":headers"))
}

// Return the :body string from an HTTP/2 response map.
func acrH2RespBody(resp H2RespMap) string {
	return h2MapStr(resp, alSym(":body"), "")
}

// Return the request trailer fields (kept apart from :headers so trailers never override them).
func acrH2ReqTrailers(req H2ReqMap) map[string]string {
	return h2MapHdrs(req, alSym(":trailers"))
}

// Build an HTTP/2 request map from decoded pseudo-headers, regular headers, trailers, and body.
// local
func makeReqMap(method string, path string, scheme string, authority string, headers map[string]string, trailers map[string]string, body string) H2ReqMap {
	m0 := map[any]any{alSym(":method"): H2VStr{V: method}}
	m1 := alPut(m0, alSym(":path"), H2VStr{V: path})
	m2 := alPut(m1, alSym(":scheme"), H2VStr{V: scheme})
	m3 := alPut(m2, alSym(":authority"), H2VStr{V: authority})
	m4 := alPut(m3, alSym(":headers"), H2VHdrs{V: headers})
	m5 := alPut(m4, alSym(":trailers"), H2VHdrs{V: trailers})
	m6 := alPut(m5, alSym(":body"), H2VStr{V: body})
	return m6
}

// Return the default receive body bound (16 MiB) applied by servers and clients.
func acrH2DefaultMaxBody() int64 {
	return 16777216
}

// Aggregate request-body bytes one connection may buffer across all of its streams before the server
// withholds connection-level WINDOW_UPDATE credit (16 MiB), so unread uploads cannot grow unbounded.
func acrH2MaxConnBuffer() int64 {
	return 16777216
}

// Control replies (PING ACK / SETTINGS ACK) a coordinator may hand to its writer before the writer
// has flushed them. Past this the peer is flooding faster than the socket drains: GOAWAY
// ENHANCE_YOUR_CALM (0x0b) and close instead of queueing without bound.
func acrH2MaxPendingCtl() int64 {
	return 128
}

// PING and SETTINGS frames one connection may send in total; a keep-alive peer needs a handful, so a
// flood past this earns GOAWAY ENHANCE_YOUR_CALM even when it drains every answer.
func acrH2MaxCtlFrames() int64 {
	return 1024
}

// Frames a reader actor may push to its coordinator before waiting for credit, and the batch size the
// coordinator refills after consuming. The window bounds the coordinator's mailbox under any flood.
func acrH2ReaderWindow() int64 {
	return 64
}

// Frames a coordinator consumes before granting the reader another batch of credit.
// local
func readerRefill() int64 {
	return 32
}

// Check field-name bytes from i: no control/space/DEL/non-ASCII, uppercase, or colon.
// local
func hdrNameOkLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else {
		c := alAt(s, i)
		if ((c <= 32) || (c >= 127) || ((c >= 65) && (c <= 90)) || (c == 58)) {
			return nil
		} else {
			return hdrNameOkLoop(s, alWrap((i + 1)), n)
		}
	}
}

// Return t when name is a valid lowercase field name, or a pseudo-header with a valid suffix.
// local
func hdrNameOk(name string) bool {
	n := alLen(name)
	if (n == 0) {
		return nil
	} else if (alAt(name, 0) == 58) {
		return alAnd((n > 1), func() any { return hdrNameOkLoop(name, 1, n) })
	} else {
		return hdrNameOkLoop(name, 0, n)
	}
}

// Check field-value bytes from i for NUL, CR, or LF.
// local
func hdrValueOkLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else {
		c := alAt(s, i)
		if ((c == 0) || (c == 10) || (c == 13)) {
			return nil
		} else {
			return hdrValueOkLoop(s, alWrap((i + 1)), n)
		}
	}
}

// Return t for space or horizontal tab.
// local
func hdrWsP(c int64) bool {
	return ((c == 32) || (c == 9))
}

// Return t when a field value has no NUL/CR/LF and no leading or trailing whitespace.
// local
func hdrValueOk(v string) bool {
	n := alLen(v)
	if (n == 0) {
		return true
	} else {
		return alAnd(
			(!(alTruthy(hdrWsP(alAt(v, 0))))),
			func() any {
				return alAnd(
					(!(alTruthy(hdrWsP(alAt(v, alWrap((n - 1))))))),
					func() any {
						return hdrValueOkLoop(v, 0, n)
					},
				)
			},
		)
	}
}

// Return t for connection-specific fields that RFC 9113 Section 8.2.2 forbids in HTTP/2.
// local
func connSpecificHdrP(k string) bool {
	return (alEqual(k, "connection") ||
		alEqual(k, "transfer-encoding") ||
		alEqual(k, "keep-alive") ||
		alEqual(k, "proxy-connection") ||
		alEqual(k, "upgrade"))
}

// Parse a 3-digit :status value into 100..599, or -1 when malformed.
// local
func parseStatus(v string) int64 {
	if (!(alLen(v) == 3)) {
		return -1
	} else {
		n := parseDec(v)
		if ((n >= 100) && (n <= 599)) {
			return n
		} else {
			return -1
		}
	}
}

// Separator for a repeated regular field: cookie joins with "; " (RFC 9113 Section 8.2.3), set-cookie
// joins with LF (never valid inside a value, so the split is lossless), and others join with ", ".
// local
func hdrJoinSep(k string) string {
	if alEqual(k, "cookie") {
		return "; "
	} else if alEqual(k, "set-cookie") {
		return "\n"
	} else {
		return ", "
	}
}

// Record one regular field value, newest first, so repeated fields are joined once (linear time).
// local
func hdrFragAdd(frags map[string][]string, k string, v string) map[string][]string {
	return alPut(frags, k, alCons(v, func() any { if alHas(frags, k) { return alGet(frags, k) }; return nil }()))
}

// Join each field's collected values once with its separator into the regular header map.
// local
func hdrJoinFrags(frags map[string][]string, keys []string, hdrs map[string]string) map[string]string {
	if (keys == nil) {
		return hdrs
	} else {
		k := alHead(keys)
		return hdrJoinFrags(
			frags,
			alTail(keys),
			alPut(hdrs, k, stringJoin(reverse(alGet(frags, k)), hdrJoinSep(k))),
		)
	}
}

// Return ph marked malformed with detail.
// local
func phFail(ph H2ParsedHeaders, detail string) H2ParsedHeaders {
	return h2parsedheadersWithErr(ph, detail)
}

// Record one request pseudo-header, rejecting unknown names (mode 0 only).
// local
func phSetReqPseudo(ph H2ParsedHeaders, k string, v string) H2ParsedHeaders {
	if alEqual(k, ":method") {
		return h2parsedheadersWithMethod(ph, v)
	} else if alEqual(k, ":path") {
		return h2parsedheadersWithPath(ph, v)
	} else if alEqual(k, ":scheme") {
		return h2parsedheadersWithScheme(ph, v)
	} else if alEqual(k, ":authority") {
		return h2parsedheadersWithAuthority(ph, v)
	} else {
		return phFail(ph, alCat("unknown request pseudo-header ", k))
	}
}

// Record one content-length field, rejecting malformed or conflicting duplicates.
// local
func phAddClen(ph H2ParsedHeaders, v string) H2ParsedHeaders {
	n := parseDec(v)
	old := h2parsedheadersClen(ph)
	if (n < 0) {
		return phFail(ph, "invalid content-length")
	} else if ((old >= 0) && (!(old == n))) {
		return phFail(ph, "conflicting content-length")
	} else if (old >= 0) {
		return ph
	} else {
		return h2parsedheadersWithHeaders(
			h2parsedheadersWithClen(ph, n),
			alPut(h2parsedheadersHeaders(ph), "content-length", v),
		)
	}
}

// Validate header pairs in order for mode 0 (request), 1 (response), or 2 (trailers).
// local
func parseHdrLoop(pairs []struct{ Head string; Tail string }, mode int64, seenReg bool, seen map[string]bool, ph H2ParsedHeaders, frags map[string][]string) H2ParsedHeaders {
	if (!(alEqual(h2parsedheadersErr(ph), ""))) {
		return ph
	} else if (pairs == nil) {
		return finishParsedHeaders(
			h2parsedheadersWithHeaders(ph, hdrJoinFrags(frags, mapKeys(frags), h2parsedheadersHeaders(ph))),
			mode,
			seen,
		)
	} else {
		k := alHead(alHead(pairs))
		v := alTail(alHead(pairs))
		rest := alTail(pairs)
		if (!alTruthy(hdrNameOk(k))) {
			return phFail(ph, "invalid header field name")
		} else if (!alTruthy(hdrValueOk(v))) {
			return phFail(ph, alCat("invalid header field value for ", k))
		} else if (alAt(k, 0) == 58) {
			if alTruthy(seenReg) {
				return phFail(ph, "pseudo-header after regular header")
			} else if (mode == 2) {
				return phFail(ph, "pseudo-header in trailers")
			} else if alHas(seen, k) {
				return phFail(ph, alCat("duplicate pseudo-header ", k))
			} else if (mode == 1) {
				if alEqual(k, ":status") {
					return parseHdrLoop(
						rest,
						mode,
						nil,
						alPut(seen, k, true),
						h2parsedheadersWithStatus(ph, parseStatus(v)),
						frags,
					)
				} else {
					return phFail(ph, alCat("unknown response pseudo-header ", k))
				}
			} else {
				return parseHdrLoop(rest, mode, nil, alPut(seen, k, true), phSetReqPseudo(ph, k, v), frags)
			}
		} else if alTruthy(connSpecificHdrP(k)) {
			return phFail(ph, alCat("connection-specific header ", k))
		} else if (alEqual(k, "te") && (!(alEqual(v, "trailers")))) {
			return phFail(ph, "TE other than trailers")
		} else if alEqual(k, "content-length") {
			return parseHdrLoop(rest, mode, true, seen, phAddClen(ph, v), frags)
		} else {
			return parseHdrLoop(rest, mode, true, seen, ph, hdrFragAdd(frags, k, v))
		}
	}
}

// Apply the required pseudo-header rules once all fields of a block were validated, joining any
// repeated field exactly once.
// local
func finishParsedHeaders(ph H2ParsedHeaders, mode int64, seen map[string]bool) H2ParsedHeaders {
	method := h2parsedheadersMethod(ph)
	if (mode == 1) {
		if (h2parsedheadersStatus(ph) < 100) {
			return phFail(ph, "missing or invalid :status")
		} else {
			return ph
		}
	} else if (mode == 2) {
		return ph
	} else if ((!(alHas(seen, ":method"))) || (alLen(method) == 0)) {
		return phFail(ph, "missing :method")
	} else if alEqual(method, "CONNECT") {
		if (alHas(seen, ":scheme") || alHas(seen, ":path") || (alLen(h2parsedheadersAuthority(ph)) == 0)) {
			return phFail(ph, "malformed CONNECT request")
		} else {
			return ph
		}
	} else if ((!(alHas(seen, ":scheme"))) || (!(alHas(seen, ":path")))) {
		return phFail(ph, "missing :scheme or :path")
	} else if ((alLen(h2parsedheadersPath(ph)) == 0) || (alLen(h2parsedheadersScheme(ph)) == 0)) {
		return phFail(ph, "empty :path or :scheme")
	} else {
		return ph
	}
}

// Validate a decoded header block for mode 0 (request), 1 (response), or 2 (trailers).
// local
func parseHeaderBlock(pairs []struct{ Head string; Tail string }, mode int64) H2ParsedHeaders {
	return parseHdrLoop(
		pairs,
		mode,
		nil,
		map[any]any{},
		makeH2parsedheaders("", "", "", "", "", -1, map[any]any{}, -1),
		map[any]any{},
	)
}

// Split s on LF bytes from i into a reversed list of pieces.
// local
func splitLfLoop(s string, i int64, start int64, n int64, acc []string) []string {
	if (i >= n) {
		return alCons(alSub(s, start, n), acc)
	} else if (alAt(s, i) == 10) {
		return splitLfLoop(s, alWrap((i + 1)), alWrap((i + 1)), n, alCons(alSub(s, start, i), acc))
	} else {
		return splitLfLoop(s, alWrap((i + 1)), start, n, acc)
	}
}

// Append (name . value) pairs for each valid value piece onto acc (reversed order).
// local
func pushHdrValues(name string, vals []string, acc []struct{ Head string; Tail string }) []struct{ Head string; Tail string } {
	if (vals == nil) {
		return acc
	} else {
		return pushHdrValues(
			name,
			alTail(vals),
			func() any { if alTruthy(hdrValueOk(alHead(vals))) { return alCons(alCons(name, alHead(vals)), acc) }; return acc }(),
		)
	}
}

// Convert a regular header map into lowercased HPACK (name . value) pairs: connection-specific,
// pseudo, and malformed names are dropped, set-cookie is split on LF into separate fields, and
// values containing NUL/CR/LF are dropped so handlers can never inject header lines.
// local
func mapToHeaderPairs(m map[string]string, keys []string, acc []struct{ Head string; Tail string }) []struct{ Head string; Tail string } {
	if (keys == nil) {
		return reverse(acc)
	} else {
		k := alHead(keys)
		kl := stringDowncase(k)
		v := alGet(m, k)
		if ((!alTruthy(hdrNameOk(kl))) ||
			(alAt(kl, 0) == 58) ||
			alTruthy(connSpecificHdrP(kl)) ||
			(alEqual(kl, "te") && (!(alEqual(v, "trailers"))))) {
			return mapToHeaderPairs(m, alTail(keys), acc)
		} else if alEqual(kl, "set-cookie") {
			return mapToHeaderPairs(
				m,
				alTail(keys),
				pushHdrValues(kl, reverse(splitLfLoop(v, 0, 0, alLen(v), nil)), acc),
			)
		} else {
			return mapToHeaderPairs(m, alTail(keys), pushHdrValues(kl, []any{v}, acc))
		}
	}
}

// Emit an HPACK header block split across HEADERS and CONTINUATION frames per peer-max-frame.
// local
// !caps: (!io !actors)
func writeHeaderBlock(tr H2Transport, sid int64, hblock string, off int64, maxFrame int64, endStream bool, first bool) bool {
	hlen := alLen(hblock)
	rem := alWrap((hlen - off))
	take := fxMin(rem, maxFrame)
	isLast := (alWrap((off + take)) >= hlen)
	chunk := alSub(hblock, off, alWrap((off + take)))
	ftype := func() any { if alTruthy(first) { return 1 }; return 9 }()
	fEs := func() any { if (alTruthy(first) && alTruthy(endStream)) { return 1 }; return 0 }()
	fEh := func() any { if alTruthy(isLast) { return 4 }; return 0 }()
	wire := acrH2EncodeFrame(ftype, (fEs | fEh), sid, chunk)
	if (!(alTruthy(transportWriteAll(tr, wire, 15000)))) {
		return nil
	} else if alTruthy(isLast) {
		return true
	} else {
		return writeHeaderBlock(tr, sid, hblock, alWrap((off + take)), maxFrame, endStream, nil)
	}
}

// Remove all pending outbound DATA entries belonging to stream sid.
// local
func dropPendingStream(xs []H2PendingData, sid int64, acc []H2PendingData) []H2PendingData {
	if (xs == nil) {
		return reverse(acc)
	} else {
		p := alHead(xs)
		if (h2pendingdataSid(p) == sid) {
			return dropPendingStream(alTail(xs), sid, acc)
		} else {
			return dropPendingStream(alTail(xs), sid, alCons(p, acc))
		}
	}
}

// Adjust every open per-stream send window by delta when peer SETTINGS_INITIAL_WINDOW_SIZE changes.
// local
func adjustStreamWins(swins map[int64]int64, ks []int64, delta int64) map[int64]int64 {
	if (ks == nil) {
		return swins
	} else {
		sid := alHead(ks)
		return adjustStreamWins(alPut(swins, sid, alWrap((alGet(swins, sid) + delta))), alTail(ks), delta)
	}
}

// Return t when any stream send window exceeds the 2^31 - 1 maximum (RFC 9113 Section 6.9.2).
// local
func streamWinsOverflowP(swins map[int64]int64, ks []int64) bool {
	if (ks == nil) {
		return nil
	} else if (alGet(swins, alHead(ks)) > 2147483647) {
		return true
	} else {
		return streamWinsOverflowP(swins, alTail(ks))
	}
}

// Notify the owning coordinator that the writer finished sending (kind 0) or reset (kind 1) sid.
// local
// !caps: !actors
func writerNotify(ws H2WState, sid int64, kind int64) bool {
	so := h2wstateSrvOwner(ws)
	co := h2wstateCliOwner(ws)
	if (!(so == nil)) {
		send(so, H2SrvWriterEv{Sid: sid, Kind: kind})
	}
	if (!(co == nil)) {
		send(co, H2CliWriterEv{Sid: sid, Kind: kind})
	}
	return true
}

// Tell the owning coordinator that one control reply left the writer, returning its credit.
// local
// !caps: !actors
func writerCtlAck(ws H2WState) bool {
	so := h2wstateSrvOwner(ws)
	co := h2wstateCliOwner(ws)
	if (!(so == nil)) {
		send(so, H2SrvCtlAck{})
	}
	if (!(co == nil)) {
		send(co, H2CliCtlAck{})
	}
	return true
}

// Close the transport exactly once (waking the reader) and drop all send state.
// local
// !caps: (!io !actors)
func writerFail(ws H2WState) H2WState {
	if alTruthy(h2wstateClosed(ws)) {
		return ws
	} else {
		transportClose(h2wstateTr(ws))
		return makeH2wstate(
			h2wstateTr(ws),
			h2wstateHpack(ws),
			h2wstateConnWin(ws),
			h2wstatePeerInitWin(ws),
			h2wstateMaxFrame(ws),
			map[any]any{},
			nil,
			true,
			h2wstateSrvOwner(ws),
			h2wstateCliOwner(ws),
		)
	}
}

// Write wire bytes unless already closed; a failed write closes the transport via writer-fail.
// local
// !caps: (!io !actors)
func writerWrite(ws H2WState, wire string, tmo int64) H2WState {
	if alTruthy(h2wstateClosed(ws)) {
		return ws
	} else if alTruthy(transportWriteAll(h2wstateTr(ws), wire, tmo)) {
		return ws
	} else {
		return writerFail(ws)
	}
}

// Forget stream sid: drop its send window (so late responses are discarded) and pending DATA.
// local
func writerDropStream(ws H2WState, sid int64) H2WState {
	return h2wstateWithPending(
		h2wstateWithSwins(ws, alDel(h2wstateSwins(ws), sid)),
		dropPendingStream(h2wstatePending(ws), sid, nil),
	)
}

// Run one round-robin pass over pending DATA, sending up to one frame per unblocked open stream.
// local
// !caps: (!io !actors)
func drainPendingPass(ws H2WState, items []H2PendingData, kept []H2PendingData, progressed bool) DrainPassRes {
	if alTruthy(h2wstateClosed(ws)) {
		return makeDrainpassres(ws, nil)
	} else if (items == nil) {
		return makeDrainpassres(h2wstateWithPending(ws, reverse(kept)), progressed)
	} else {
		item := alHead(items)
		sid := h2pendingdataSid(item)
		swins := h2wstateSwins(ws)
		if (!(alHas(swins, sid))) {
			return drainPendingPass(ws, alTail(items), kept, progressed)
		} else {
			data := h2pendingdataData(item)
			off := h2pendingdataOff(item)
			es := h2pendingdataEndStream(item)
			rem := alWrap((alLen(data) - off))
			swin := alGet(swins, sid)
			cwin := h2wstateConnWin(ws)
			avail := fxMin(fxMin(cwin, swin), fxMin(h2wstateMaxFrame(ws), rem))
			if (avail <= 0) {
				return drainPendingPass(ws, alTail(items), alCons(item, kept), progressed)
			} else {
				noff := alWrap((off + avail))
				done := (noff >= alLen(data))
				fin := alAnd(done, func() any { return es })
				wire := acrH2EncodeFrame(
					0,
					func() any { if alTruthy(fin) { return 1 }; return 0 }(),
					sid,
					alSub(data, off, noff),
				)
				ws1 := writerWrite(ws, wire, 15000)
				if alTruthy(h2wstateClosed(ws1)) {
					return makeDrainpassres(ws1, nil)
				} else {
					ws2 := h2wstateWithConnWin(ws1, alWrap((cwin - avail)))
					ws3 := h2wstateWithSwins(
						ws2,
						func() any { if alTruthy(fin) { return alDel(swins, sid) }; return alPut(swins, sid, alWrap((swin - avail))) }(),
					)
					kept1 := func() any { if alTruthy(done) { return kept }; return alCons(makeH2pendingdata(sid, data, noff, es), kept) }()
					if alTruthy(fin) {
						writerNotify(ws3, sid, 0)
					}
					return drainPendingPass(ws3, alTail(items), kept1, true)
				}
			}
		}
	}
}

// Repeatedly drain pending outbound DATA until all is sent or flow-control windows block.
// local
// !caps: (!io !actors)
func drainPendingAll(ws H2WState) H2WState {
	if (alTruthy(h2wstateClosed(ws)) || (h2wstatePending(ws) == nil) || (h2wstateConnWin(ws) <= 0)) {
		return ws
	} else {
		r := drainPendingPass(ws, h2wstatePending(ws), nil, nil)
		if alTruthy(drainpassresProgressed(r)) {
			return drainPendingAll(drainpassresWs(r))
		} else {
			return drainpassresWs(r)
		}
	}
}

// HPACK-encode and emit a header block for sid; an empty body ends the stream, otherwise the body
// is queued behind the stream's existing send window (kept from pre-response WINDOW_UPDATEs).
// local
// !caps: (!io !actors)
func writerSendHeaders(ws H2WState, sid int64, pseudo []struct{ Head string; Tail string }, headers map[string]string, body string) H2WState {
	reg := mapToHeaderPairs(headers, mapKeys(headers), nil)
	enc := acrH2HpackEncode(h2wstateHpack(ws), append(pseudo, reg), true)
	ws1 := h2wstateWithHpack(ws, alTail(enc))
	noBody := (alLen(body) == 0)
	ok := writeHeaderBlock(h2wstateTr(ws1), sid, alHead(enc), 0, h2wstateMaxFrame(ws1), noBody, true)
	if (!alTruthy(ok)) {
		return writerFail(ws1)
	} else if alTruthy(noBody) {
		writerNotify(ws1, sid, 0)
		return h2wstateWithSwins(ws1, alDel(h2wstateSwins(ws1), sid))
	} else {
		sw := h2wstateSwins(ws1)
		sw1 := func() any { if alHas(sw, sid) { return sw }; return alPut(sw, sid, h2wstatePeerInitWin(ws1)) }()
		pend := append(h2wstatePending(ws1), []any{makeH2pendingdata(sid, body, 0, true)})
		return drainPendingAll(h2wstateWithPending(h2wstateWithSwins(ws1, sw1), pend))
	}
}

// Apply a peer WINDOW_UPDATE: connection overflow is a GOAWAY, stream overflow resets only that
// stream (notifying the coordinator), and updates for streams the writer no longer tracks are ignored.
// local
// !caps: (!io !actors)
func writerWindowUpdate(ws H2WState, sid int64, inc int64) H2WState {
	swins := h2wstateSwins(ws)
	if alTruthy(h2wstateClosed(ws)) {
		return ws
	} else if (sid == 0) {
		nw := alWrap((h2wstateConnWin(ws) + inc))
		if (nw > 2147483647) {
			return writerFail(writerWrite(ws, acrH2FrameGoaway(0, 3, "connection window overflow"), 5000))
		} else {
			return drainPendingAll(h2wstateWithConnWin(ws, nw))
		}
	} else if (!(alHas(swins, sid))) {
		return ws
	} else {
		nw := alWrap((alGet(swins, sid) + inc))
		if (nw > 2147483647) {
			ws1 := writerDropStream(writerWrite(ws, acrH2FrameRstStream(sid, 3), 5000), sid)
			writerNotify(ws1, sid, 1)
			return ws1
		} else {
			return drainPendingAll(h2wstateWithSwins(ws, alPut(swins, sid, nw)))
		}
	}
}

// Apply peer SETTINGS to the writer, failing closed with GOAWAY(FLOW_CONTROL_ERROR) when the
// INITIAL_WINDOW_SIZE delta pushes any open stream window above 2^31 - 1.
// local
// !caps: (!io !actors)
func writerPeerSettings(ws H2WState, mf int64, iw int64, ht int64) H2WState {
	if alTruthy(h2wstateClosed(ws)) {
		return ws
	} else {
		delta := alWrap((iw - h2wstatePeerInitWin(ws)))
		sw0 := h2wstateSwins(ws)
		sw1 := func() any { if (delta == 0) { return sw0 }; return adjustStreamWins(sw0, mapKeys(sw0), delta) }()
		ws1 := makeH2wstate(
			h2wstateTr(ws),
			acrH2HpackSetProtoMax(h2wstateHpack(ws), ht),
			h2wstateConnWin(ws),
			iw,
			mf,
			sw1,
			h2wstatePending(ws),
			nil,
			h2wstateSrvOwner(ws),
			h2wstateCliOwner(ws),
		)
		if alTruthy(streamWinsOverflowP(sw1, mapKeys(sw1))) {
			return writerFail(writerWrite(ws1, acrH2FrameGoaway(0, 3, "initial window size overflow"), 5000))
		} else {
			return drainPendingAll(ws1)
		}
	}
}

// Reply to an optional shutdown waiter.
// local
// !caps: !actors
func writerAck(replyTo *AlPid[H2WriterAck]) bool {
	if (!(replyTo == nil)) {
		send(replyTo, H2WDone{From: self()})
	}
	return true
}

// Dedicated per-connection writer actor owning HPACK encoder, wire writes, and send flow control;
// any write failure closes the transport exactly once so descriptors never leak.
// local
// !caps: (!io !actors)
func h2WriterLoop(ws H2WState) AlSym {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(H2WSendRaw); ok {
		wire := __xar_v.Wire
		_ = wire
		return h2WriterLoop(writerWrite(ws, wire, 15000))
	}
	if __xar_v, ok := __xar_msg.(H2WSendCtl); ok {
		wire := __xar_v.Wire
		_ = wire
		ws1 := writerWrite(ws, wire, 15000)
		writerCtlAck(ws1)
		return h2WriterLoop(ws1)
	}
	if __xar_v, ok := __xar_msg.(H2WOpenStream); ok {
		sid := __xar_v.Sid
		_ = sid
		if alTruthy(h2wstateClosed(ws)) {
			return h2WriterLoop(ws)
		} else {
			return h2WriterLoop(h2wstateWithSwins(ws, alPut(h2wstateSwins(ws), sid, h2wstatePeerInitWin(ws))))
		}
	}
	if __xar_v, ok := __xar_msg.(H2WSendReq); ok {
		sid := __xar_v.Sid
		_ = sid
		method := __xar_v.Method
		_ = method
		path := __xar_v.Path
		_ = path
		scheme := __xar_v.Scheme
		_ = scheme
		authority := __xar_v.Authority
		_ = authority
		headers := __xar_v.Headers
		_ = headers
		body := __xar_v.Body
		_ = body
		if alTruthy(h2wstateClosed(ws)) {
			return h2WriterLoop(ws)
		} else {
			return h2WriterLoop(
				writerSendHeaders(
					ws,
					sid,
					func() any {
						if alEqual(method, "CONNECT") {
							return []any{alCons(":method", method), alCons(":authority", authority)}
						} else {
							return []any{
								alCons(":method", method),
								alCons(":scheme", scheme),
								alCons(":authority", authority),
								alCons(":path", path),
							}
						}
					}(),
					headers,
					body,
				),
			)
		}
	}
	if __xar_v, ok := __xar_msg.(H2WSendResp); ok {
		sid := __xar_v.Sid
		_ = sid
		status := __xar_v.Status
		_ = status
		headers := __xar_v.Headers
		_ = headers
		body := __xar_v.Body
		_ = body
		if (alTruthy(h2wstateClosed(ws)) || (!(alHas(h2wstateSwins(ws), sid)))) {
			return h2WriterLoop(ws)
		} else {
			st := func() any { if ((status >= 200) && (status <= 599)) { return status }; return 500 }()
			return h2WriterLoop(writerSendHeaders(ws, sid, []any{alCons(":status", alStr(st))}, headers, body))
		}
	}
	if __xar_v, ok := __xar_msg.(H2WWindowUpdate); ok {
		sid := __xar_v.Sid
		_ = sid
		inc := __xar_v.Inc
		_ = inc
		return h2WriterLoop(writerWindowUpdate(ws, sid, inc))
	}
	if __xar_v, ok := __xar_msg.(H2WPeerSettings); ok {
		newMaxFrame := __xar_v.MaxFrame
		_ = newMaxFrame
		newInitWin := __xar_v.InitWin
		_ = newInitWin
		newHdrTbl := __xar_v.HdrTbl
		_ = newHdrTbl
		return h2WriterLoop(writerPeerSettings(ws, newMaxFrame, newInitWin, newHdrTbl))
	}
	if __xar_v, ok := __xar_msg.(H2WCancelStream); ok {
		sid := __xar_v.Sid
		_ = sid
		return h2WriterLoop(writerDropStream(ws, sid))
	}
	if __xar_v, ok := __xar_msg.(H2WCancelAndReset); ok {
		sid := __xar_v.Sid
		_ = sid
		errCode := __xar_v.ErrCode
		_ = errCode
		return h2WriterLoop(writerDropStream(writerWrite(ws, acrH2FrameRstStream(sid, errCode), 5000), sid))
	}
	if __xar_v, ok := __xar_msg.(H2WResetIfOpen); ok {
		sid := __xar_v.Sid
		_ = sid
		errCode := __xar_v.ErrCode
		_ = errCode
		if alHas(h2wstateSwins(ws), sid) {
			return h2WriterLoop(writerDropStream(writerWrite(ws, acrH2FrameRstStream(sid, errCode), 5000), sid))
		} else {
			return h2WriterLoop(ws)
		}
	}
	if __xar_v, ok := __xar_msg.(H2WGoAway); ok {
		lastSid := __xar_v.LastSid
		_ = lastSid
		errCode := __xar_v.ErrCode
		_ = errCode
		debug := __xar_v.Debug
		_ = debug
		return h2WriterLoop(writerWrite(ws, acrH2FrameGoaway(lastSid, errCode, debug), 3000))
	}
	if __xar_v, ok := __xar_msg.(H2WGoAwayAndClose); ok {
		lastSid := __xar_v.LastSid
		_ = lastSid
		errCode := __xar_v.ErrCode
		_ = errCode
		debug := __xar_v.Debug
		_ = debug
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ws1 := writerWrite(ws, acrH2FrameGoaway(lastSid, errCode, debug), 3000)
		writerFail(ws1)
		writerAck(replyTo)
		return alSym("closed")
	}
	if __xar_v, ok := __xar_msg.(H2WStop); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		writerFail(ws)
		writerAck(replyTo)
		return alSym("stopped")
	}
	panic("non-exhaustive")
}

// Read one full validated RFC 9113 frame from tr + buf into a ReadFrameRes record.
// local
// !caps: (!io !actors)
func readFrameFromTransport(tr H2Transport, buf string, maxFrame int64) ReadFrameRes {
	__xar_m := transportReadExact(tr, buf, 9, -1)
	if _, ok := __xar_m.(H2ExactEof); ok {
		return makeReadframeres(alSym("eof"), nil, 0, "", "")
	}
	if __xar_v, ok := __xar_m.(H2ExactOk); ok {
		hdr9 := __xar_v.Data
		_ = hdr9
		buf1 := __xar_v.Rest
		_ = buf1
		plen := readU24Be(hdr9, 0)
		ftype := alAt(hdr9, 3)
		flags := alAt(hdr9, 4)
		sid := readU31Be(hdr9, 5)
		if (plen > maxFrame) {
			return makeReadframeres(alSym("err"), nil, 6, "frame exceeds SETTINGS_MAX_FRAME_SIZE", "")
		} else {
			__xar_m_2 := transportReadExact(tr, buf1, plen, -1)
			if _, ok := __xar_m_2.(H2ExactEof); ok {
				return makeReadframeres(alSym("eof"), nil, 0, "", "")
			}
			if __xar_v_2, ok := __xar_m_2.(H2ExactOk); ok {
				payload := __xar_v_2.Data
				_ = payload
				buf2 := __xar_v_2.Rest
				_ = buf2
				frame := makeH2frame(ftype, flags, sid, payload)
				verr := validateH2Frame(frame)
				if (verr == nil) {
					return makeReadframeres(alSym("ok"), frame, 0, "", buf2)
				} else {
					return makeReadframeres(alSym("err"), nil, alHead(verr), alTail(verr), "")
				}
			}
			panic("non-exhaustive")
		}
	}
	panic("non-exhaustive")
}

// Block until the coordinator grants more read credit, returning -1 once it tells this reader to
// stop. Every coordinator exit path sends that stop, so a parked reader never outlives its
// connection; the timeout is only a last resort for a coordinator that died without one.
// local
// !caps: !actors
func readerAwaitCredit(credits int64) int64 {
	if (credits > 0) {
		return credits
	} else {
		__xar_msg := alRecvTimeout(30000) // recv-match
		if __xar_msg == nil {
			return 1
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(H2RdCredit); ok {
				n := __xar_v.N
				_ = n
				return alWrap((credits + n))
			}
			if _, ok := __xar_m.(H2RdStop); ok {
				return -1
			}
			panic("non-exhaustive")
		}
	}
}

// Reader actor for a client connection: pushes decoded frames to the client coordinator, never more
// than acr-h2-reader-window ahead of it.
// local
// !caps: (!io !actors)
func h2CliReaderLoop(tr H2Transport, buf string, maxFrame int64, coord AlPid[H2ClientCmd], credits int64) AlSym {
	cr := readerAwaitCredit(credits)
	if (cr < 0) {
		return alSym("stopped")
	} else {
		r := readFrameFromTransport(tr, buf, maxFrame)
		tag := readframeresTag(r)
		mframe := readframeresFrame(r)
		if (alEq(tag, alSym("ok")) && (!(mframe == nil))) {
			send(coord, H2CliInFrame{Frame: mframe})
			return h2CliReaderLoop(tr, readframeresRest(r), maxFrame, coord, alWrap((cr - 1)))
		} else if alEq(tag, alSym("err")) {
			send(coord, H2CliInErr{Code: readframeresErrCode(r), Detail: readframeresErrDetail(r)})
			return alSym("err")
		} else {
			send(coord, H2CliInEof{})
			return alSym("eof")
		}
	}
}

// Reader actor for a server connection: pushes decoded frames to the server coordinator, never more
// than acr-h2-reader-window ahead of it.
// local
// !caps: (!io !actors)
func h2SrvReaderLoop(tr H2Transport, buf string, maxFrame int64, coord AlPid[H2SrvCoordMsg], credits int64) AlSym {
	cr := readerAwaitCredit(credits)
	if (cr < 0) {
		return alSym("stopped")
	} else {
		r := readFrameFromTransport(tr, buf, maxFrame)
		tag := readframeresTag(r)
		mframe := readframeresFrame(r)
		if (alEq(tag, alSym("ok")) && (!(mframe == nil))) {
			send(coord, H2SrvInFrame{Frame: mframe})
			return h2SrvReaderLoop(tr, readframeresRest(r), maxFrame, coord, alWrap((cr - 1)))
		} else if alEq(tag, alSym("err")) {
			send(coord, H2SrvInErr{Code: readframeresErrCode(r), Detail: readframeresErrDetail(r)})
			return alSym("err")
		} else {
			send(coord, H2SrvInEof{})
			return alSym("eof")
		}
	}
}

// Sum the byte lengths of a list of header block fragments.
// local
func chunksTotalLen(xs []string, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else {
		return chunksTotalLen(alTail(xs), alWrap((acc + alLen(alHead(xs)))))
	}
}

// Return t when an accumulating HEADERS+CONTINUATION block exceeds 64 frames or 256 KiB, the
// bound that stops CONTINUATION floods from growing memory without limit.
// local
func headerBlockTooBig(chunks []string) bool {
	return ((alLen(chunks) > 64) || (chunksTotalLen(chunks, 0) > 262144))
}

// Set bit in the active-stream bit set for sid.
// local
func activeSet(act map[int64]int64, sid int64, bit int64) map[int64]int64 {
	return alPut(act, sid, (alMapGetOr(act, sid, 0) | bit))
}

// Clear bit for sid, dropping the entry once neither the stream nor its handler is live.
// local
func activeClear(act map[int64]int64, sid int64, bit int64) map[int64]int64 {
	if (!(alHas(act, sid))) {
		return act
	} else {
		nv := (alGet(act, sid) & alWrap((3 - bit)))
		if (nv == 0) {
			return alDel(act, sid)
		} else {
			return alPut(act, sid, nv)
		}
	}
}

// Return t when sid names a stream the client has not opened yet (or an even server-push ID).
// local
func srvIdleP(ss H2SrvState, sid int64) bool {
	return (((sid & 1) == 0) || (sid > h2srvstateLastSid(ss)))
}

// Tell this connection's reader to exit, so a reader parked on credit never outlives its
// coordinator. Harmless when the reader already exited: a send to a dead actor is dropped.
// local
// !caps: !actors
func srvWakeReader(ss H2SrvState) bool {
	send(h2srvstateReader(ss), H2RdStop{})
	return true
}

// Send a connection error GOAWAY and end the coordinator (nil result).
// local
// !caps: !actors
func srvGoaway(ss H2SrvState, code int64, detail string) *H2SrvState {
	send(
		h2srvstateWriter(ss),
		H2WGoAwayAndClose{LastSid: h2srvstateLastSid(ss), ErrCode: code, Debug: detail, ReplyTo: nil},
	)
	srvWakeReader(ss)
	return nil
}

// Drop stream sid's receive state, returning its buffered request-body bytes to the connection budget.
// local
func srvDropStream(ss H2SrvState, sid int64) H2SrvState {
	streams := h2srvstateStreams(ss)
	if (!(alHas(streams, sid))) {
		return ss
	} else {
		return h2srvstateWithStreams(
			h2srvstateWithBuffered(
				ss,
				fxMax(0, alWrap((h2srvstateBuffered(ss) - h2srvstreamRecvBytes(alGet(streams, sid))))),
			),
			alDel(streams, sid),
		)
	}
}

// Discard incoming frames, keeping the reader credited, until deadline-ns. A socket closed while the
// peer still has frames in flight is reset, which would discard the GOAWAY the peer must read, so a
// flooding peer is drained briefly (and its frames thrown away) before the connection goes down.
// local
// !caps: (!io !actors)
func srvLingerDrain(ss H2SrvState, deadlineNs int64) bool {
	rem := alWrap(alDiv(alWrap((deadlineNs - sysTimeNs())), 1000000))
	if (rem <= 0) {
		return true
	} else {
		__xar_msg := alRecvTimeout(rem) // recv-match
		if __xar_msg == nil {
			return true
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(H2SrvInFrame); ok {
				_f := __xar_v.Frame
				_ = _f
				send(h2srvstateReader(ss), H2RdCredit{N: 1})
				return srvLingerDrain(ss, deadlineNs)
			}
			if _, ok := __xar_m.(H2SrvInEof); ok {
				return true
			}
			if __xar_v, ok := __xar_m.(H2SrvInErr); ok {
				_code := __xar_v.Code
				_ = _code
				_detail := __xar_v.Detail
				_ = _detail
				return true
			}
			panic("non-exhaustive")
		}
	}
}

// Answer an excessive-load peer with GOAWAY ENHANCE_YOUR_CALM, let it drain for a grace period so it
// actually receives that frame, then close. Ends the coordinator (nil result).
// local
// !caps: (!io !actors)
func srvGoawayCalm(ss H2SrvState, detail string) *H2SrvState {
	send(
		h2srvstateWriter(ss),
		H2WGoAway{LastSid: h2srvstateLastSid(ss), ErrCode: 11, Debug: detail},
	)
	srvLingerDrain(ss, alWrap((sysTimeNs() + 300000000)))
	send(h2srvstateWriter(ss), H2WStop{ReplyTo: nil})
	srvWakeReader(ss)
	return nil
}

// Reserve credit for one control reply (PING ACK / SETTINGS ACK): past acr-h2-max-pending-ctl
// replies the writer has not flushed, or acr-h2-max-ctl-frames control frames on this connection,
// the peer is generating excessive load, so answer GOAWAY ENHANCE_YOUR_CALM (0x0b) and end the
// connection instead of queueing replies without bound.
// local
// !caps: (!io !actors)
func srvCtlReserve(ss H2SrvState) *H2SrvState {
	nrecv := alWrap((h2srvstateCtlRecv(ss) + 1))
	if ((h2srvstateCtlPending(ss) >= acrH2MaxPendingCtl()) || (nrecv > acrH2MaxCtlFrames())) {
		return srvGoawayCalm(ss, "control frame flood")
	} else {
		return h2srvstateWithCtlRecv(
			h2srvstateWithCtlPending(ss, alWrap((h2srvstateCtlPending(ss) + 1))),
			nrecv,
		)
	}
}

// Queue one reserved control reply for the writer.
// local
// !caps: !actors
func srvCtlEmit(ss H2SrvState, wire string) H2SrvState {
	send(h2srvstateWriter(ss), H2WSendCtl{Wire: wire})
	return ss
}

// Reserve credit for one control reply and queue it.
// local
// !caps: (!io !actors)
func srvSendCtl(ss H2SrvState, wire string) *H2SrvState {
	res := srvCtlReserve(ss)
	if (res == nil) {
		return nil
	} else {
		return srvCtlEmit(res, wire)
	}
}

// Count one consumed frame and refill the reader's credit window in batches, bounding how far the
// reader may run ahead of this coordinator.
// local
// !caps: !actors
func srvGrantCredit(ss H2SrvState) H2SrvState {
	n := alWrap((h2srvstateRdConsumed(ss) + 1))
	if (n < readerRefill()) {
		return h2srvstateWithRdConsumed(ss, n)
	} else {
		send(h2srvstateReader(ss), H2RdCredit{N: n})
		return h2srvstateWithRdConsumed(ss, 0)
	}
}

// Reset stream sid with err-code and drop its receive state and open bit.
// local
// !caps: !actors
func srvResetStream(ss H2SrvState, sid int64, errCode int64) H2SrvState {
	send(h2srvstateWriter(ss), H2WCancelAndReset{Sid: sid, ErrCode: errCode})
	return h2srvstateWithActive(srvDropStream(ss, sid), activeClear(h2srvstateActive(ss), sid, 1))
}

// Spawn a watched green actor running handler on req; the watcher resets the stream if the handler
// crashes and always reports H2SrvHandlerDone so concurrency slots are released exactly when it ends.
// local
// !caps: (!io !actors !e)
func spawnSrvHandler(sid int64, req H2ReqMap, handler func(H2ReqMap) H2RespMap, writer AlPid[H2WriterCmd], coord AlPid[H2SrvCoordMsg]) bool {
	spawn(
		func() any {
			wme := self()
			hp := spawn(
				func() any {
					resp := handler(req)
					status := acrH2RespStatus(resp)
					hdrs := acrH2RespHeaders(resp)
					body := acrH2RespBody(resp)
					send(writer, H2WSendResp{Sid: sid, Status: status, Headers: hdrs, Body: body})
					send(wme, H2HandlerFin{})
					return alSym("done")
				},
				nil,
			)
			monitor(hp)
			{
				__xar_msg := alRecv() // recv-match
				if func() bool { _, ok := __xar_msg.(H2HandlerFin); return ok }() {
					_ = nil
				} else if ((alIsPair(__xar_msg) &&
						(alHead(__xar_msg) == alSym("down")) &&
						(alIsPair(alTail(__xar_msg)) &&
							(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) &&
					func() bool { p := alHead(alTail(__xar_msg)); _ = p; return alEqual(p, hp) }()) {
					p := alHead(alTail(__xar_msg))
					_ = p
					send(writer, H2WResetIfOpen{Sid: sid, ErrCode: 2})
				}
			}
			send(coord, H2SrvHandlerDone{Sid: sid})
			return alSym("watched")
		},
		nil,
	)
	return true
}

// Dispatch a complete request on sid to a watched handler and mark the handler live.
// local
// !caps: (!io !actors !e)
func srvDispatch(ss H2SrvState, sid int64, method string, path string, scheme string, authority string, headers map[string]string, trailers map[string]string, body string, handler func(H2ReqMap) H2RespMap) H2SrvState {
	req := makeReqMap(method, path, scheme, authority, headers, trailers, body)
	spawnSrvHandler(sid, req, handler, h2srvstateWriter(ss), self())
	return h2srvstateWithActive(srvDropStream(ss, sid), activeSet(h2srvstateActive(ss), sid, 2))
}

// Apply a writer lifecycle event: the stream is no longer open (kind 1 also drops receive state).
// local
// !caps: !actors
func srvApplyWriterEv(ss H2SrvState, sid int64, kind int64) H2SrvState {
	ss1 := h2srvstateWithActive(ss, activeClear(h2srvstateActive(ss), sid, 1))
	if (kind == 1) {
		return srvDropStream(ss1, sid)
	} else {
		return ss1
	}
}

// At the concurrency limit, absorb already-sent writer/handler completion events for up to ms so
// a stream whose END_STREAM was just written is not miscounted (the peer may legally reuse its slot).
// local
// !caps: !actors
func srvAwaitSlot(ss H2SrvState, ms int64) H2SrvState {
	if ((alLen(h2srvstateActive(ss)) < h2srvstateMaxStreams(ss)) || (ms <= 0)) {
		return ss
	} else {
		__xar_msg := alRecvTimeout(ms) // recv-match
		if __xar_msg == nil {
			return ss
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(H2SrvWriterEv); ok {
				sid := __xar_v.Sid
				_ = sid
				kind := __xar_v.Kind
				_ = kind
				return srvAwaitSlot(srvApplyWriterEv(ss, sid, kind), ms)
			}
			if __xar_v, ok := __xar_m.(H2SrvHandlerDone); ok {
				sid := __xar_v.Sid
				_ = sid
				return srvAwaitSlot(h2srvstateWithActive(ss, activeClear(h2srvstateActive(ss), sid, 2)), ms)
			}
			panic("non-exhaustive")
		}
	}
}

// Open a new client stream: refuse past max-streams (counting reset streams whose handlers still
// run), reject malformed headers, and dispatch at once when the request carries no body.
// local
// !caps: (!io !actors !e)
func srvOnNewStream(ss H2SrvState, sid int64, pairs []struct{ Head string; Tail string }, es bool, handler func(H2ReqMap) H2RespMap) H2SrvState {
	ss_2 := srvAwaitSlot(ss, 100)
	ph := parseHeaderBlock(pairs, 0)
	writer := h2srvstateWriter(ss_2)
	if (alLen(h2srvstateActive(ss_2)) >= h2srvstateMaxStreams(ss_2)) {
		send(writer, H2WCancelAndReset{Sid: sid, ErrCode: 7})
		return ss_2
	} else if (!(alEqual(h2parsedheadersErr(ph), ""))) {
		send(writer, H2WCancelAndReset{Sid: sid, ErrCode: 1})
		return ss_2
	} else if (h2parsedheadersClen(ph) > h2srvstateMaxBody(ss_2)) {
		send(writer, H2WCancelAndReset{Sid: sid, ErrCode: 8})
		return ss_2
	} else {
		send(writer, H2WOpenStream{Sid: sid})
		ss1 := h2srvstateWithActive(ss_2, activeSet(h2srvstateActive(ss_2), sid, 1))
		if (alTruthy(es) && (h2parsedheadersClen(ph) > 0)) {
			return srvResetStream(ss1, sid, 1)
		} else if alTruthy(es) {
			return srvDispatch(
				ss1,
				sid,
				h2parsedheadersMethod(ph),
				h2parsedheadersPath(ph),
				h2parsedheadersScheme(ph),
				h2parsedheadersAuthority(ph),
				h2parsedheadersHeaders(ph),
				map[any]any{},
				"",
				handler,
			)
		} else {
			return h2srvstateWithStreams(
				ss1,
				alPut(h2srvstateStreams(ss1), sid, makeH2srvstream(
					h2parsedheadersMethod(ph),
					h2parsedheadersPath(ph),
					h2parsedheadersScheme(ph),
					h2parsedheadersAuthority(ph),
					h2parsedheadersHeaders(ph),
					nil,
					0,
					h2parsedheadersClen(ph),
					65535,
					0,
				)),
			)
		}
	}
}

// Handle trailing HEADERS on an open server stream: it must carry END_STREAM, hold no
// pseudo-headers, and satisfy content-length; trailers are delivered apart from the headers.
// local
// !caps: (!io !actors !e)
func srvOnTrailers(ss H2SrvState, sid int64, pairs []struct{ Head string; Tail string }, es bool, handler func(H2ReqMap) H2RespMap) H2SrvState {
	st := alGet(h2srvstateStreams(ss), sid)
	ph := parseHeaderBlock(pairs, 2)
	if ((!alTruthy(es)) || (!(alEqual(h2parsedheadersErr(ph), "")))) {
		return srvResetStream(ss, sid, 1)
	} else if ((h2srvstreamClen(st) >= 0) && (!(h2srvstreamClen(st) == h2srvstreamRecvBytes(st)))) {
		return srvResetStream(ss, sid, 1)
	} else {
		return srvDispatch(
			ss,
			sid,
			h2srvstreamMethod(st),
			h2srvstreamPath(st),
			h2srvstreamScheme(st),
			h2srvstreamAuthority(st),
			h2srvstreamHeaders(st),
			h2parsedheadersHeaders(ph),
			bytesConcat(reverse(h2srvstreamBodyChunks(st))),
			handler,
		)
	}
}

// Decode a complete server header block (keeping HPACK state in sync even for refused streams).
// local
// !caps: (!io !actors !e)
func srvFinishHeaders(ss H2SrvState, sid int64, hblock string, es bool, handler func(H2ReqMap) H2RespMap) *H2SrvState {
	__xar_m := acrH2HpackDecode(h2srvstateHpack(ss), hblock)
	if __xar_v, ok := __xar_m.(HpackErr); ok {
		detail := __xar_v.Detail
		_ = detail
		return srvGoaway(ss, 9, detail)
	}
	if __xar_v, ok := __xar_m.(HpackOk); ok {
		pairs := __xar_v.Headers
		_ = pairs
		hpack1 := __xar_v.Ctx
		_ = hpack1
		ss1 := h2srvstateWithHpack(ss, hpack1)
		if alHas(h2srvstateStreams(ss1), sid) {
			return srvOnTrailers(ss1, sid, pairs, es, handler)
		} else {
			return srvOnNewStream(ss1, sid, pairs, es, handler)
		}
	}
	panic("non-exhaustive")
}

// Clear any pending CONTINUATION accumulation.
// local
func srvClearCont(ss H2SrvState) H2SrvState {
	return h2srvstateWithContEs(h2srvstateWithContChunks(h2srvstateWithContSid(ss, 0), nil), nil)
}

// Handle a CONTINUATION frame while a header block is open on cont-sid.
// local
// !caps: (!io !actors !e)
func srvOnContinuation(ss H2SrvState, frame H2Frame, handler func(H2ReqMap) H2RespMap) *H2SrvState {
	contSid := h2srvstateContSid(ss)
	if ((!(h2frameFtype(frame) == 9)) || (!(h2frameStreamId(frame) == contSid))) {
		return srvGoaway(ss, 1, "expected CONTINUATION frame")
	} else {
		chunks1 := alCons(h2framePayload(frame), h2srvstateContChunks(ss))
		eh := (!((h2frameFlags(frame) & 4) == 0))
		if alTruthy(headerBlockTooBig(chunks1)) {
			return srvGoaway(ss, 11, "header block too large")
		} else if (!alTruthy(eh)) {
			return h2srvstateWithContChunks(ss, chunks1)
		} else {
			return srvFinishHeaders(
				srvClearCont(ss),
				contSid,
				bytesConcat(reverse(chunks1)),
				h2srvstateContEs(ss),
				handler,
			)
		}
	}
}

// Handle a HEADERS frame: open a new stream (odd, increasing ID) or deliver trailers.
// local
// !caps: (!io !actors !e)
func srvOnHeaders(ss H2SrvState, frame H2Frame, handler func(H2ReqMap) H2RespMap) *H2SrvState {
	sid := h2frameStreamId(frame)
	flags := h2frameFlags(frame)
	if ((!(alHas(h2srvstateStreams(ss), sid))) && (((sid & 1) == 0) || (sid <= h2srvstateLastSid(ss)))) {
		return srvGoaway(ss, 1, "invalid client stream ID")
	} else {
		frag := stripHeadersEnvelope(flags, h2framePayload(frame))
		es := (!((flags & 1) == 0))
		eh := (!((flags & 4) == 0))
		ss1 := h2srvstateWithLastSid(ss, fxMax(sid, h2srvstateLastSid(ss)))
		if (!alTruthy(eh)) {
			return h2srvstateWithContEs(h2srvstateWithContChunks(h2srvstateWithContSid(ss1, sid), []any{frag}), es)
		} else {
			return srvFinishHeaders(ss1, sid, frag, es, handler)
		}
	}
}

// Handle a DATA frame: connection flow control, idle/closed checks, stream window, max-body,
// content-length enforcement, the per-connection buffered-body budget, and dispatch on END_STREAM.
// local
// !caps: (!io !actors !e)
func srvOnData(ss H2SrvState, frame H2Frame, handler func(H2ReqMap) H2RespMap) *H2SrvState {
	sid := h2frameStreamId(frame)
	flags := h2frameFlags(frame)
	payload := h2framePayload(frame)
	flen := alLen(payload)
	writer := h2srvstateWriter(ss)
	connWin := h2srvstateConnWin(ss)
	if (flen > connWin) {
		return srvGoaway(ss, 3, "connection receive window exceeded")
	} else {
		cwin1 := alWrap((connWin - flen))
		ccons1 := alWrap((h2srvstateConnConsumed(ss) + flen))
		updC := (ccons1 >= 16384)
		ss1 := h2srvstateWithConnConsumed(
			h2srvstateWithConnWin(
				ss,
				func() any { if alTruthy(updC) { return alWrap((cwin1 + ccons1)) }; return cwin1 }(),
			),
			func() any { if alTruthy(updC) { return 0 }; return ccons1 }(),
		)
		if alTruthy(updC) {
			send(writer, H2WSendRaw{Wire: acrH2FrameWindowUpdate(0, ccons1)})
		}
		if alTruthy(srvIdleP(ss1, sid)) {
			return srvGoaway(ss1, 1, "DATA on idle stream")
		} else if (!(alHas(h2srvstateStreams(ss1), sid))) {
			return srvResetStream(ss1, sid, 5)
		} else {
			st := alGet(h2srvstateStreams(ss1), sid)
			data := stripDataPadding(flags, payload)
			dlen := alLen(data)
			nbytes := alWrap((h2srvstreamRecvBytes(st) + dlen))
			nbuffered := alWrap((h2srvstateBuffered(ss1) + dlen))
			clen := h2srvstreamClen(st)
			es := (!((flags & 1) == 0))
			chunks1 := func() any { if (dlen == 0) { return h2srvstreamBodyChunks(st) }; return alCons(data, h2srvstreamBodyChunks(st)) }()
			if (flen > h2srvstreamRecvWin(st)) {
				return srvResetStream(ss1, sid, 3)
			} else if (nbytes > h2srvstateMaxBody(ss1)) {
				return srvResetStream(ss1, sid, 8)
			} else if ((clen >= 0) && (nbytes > clen)) {
				return srvResetStream(ss1, sid, 1)
			} else if (alTruthy(es) && (clen >= 0) && (!(nbytes == clen))) {
				return srvResetStream(ss1, sid, 1)
			} else if alTruthy(es) {
				return srvDispatch(
					ss1,
					sid,
					h2srvstreamMethod(st),
					h2srvstreamPath(st),
					h2srvstreamScheme(st),
					h2srvstreamAuthority(st),
					h2srvstreamHeaders(st),
					map[any]any{},
					bytesConcat(reverse(chunks1)),
					handler,
				)
			} else if (nbuffered > h2srvstateBufMax(ss1)) {
				return srvResetStream(ss1, sid, 11)
			} else {
				swin1 := alWrap((h2srvstreamRecvWin(st) - flen))
				scons1 := alWrap((h2srvstreamRecvConsumed(st) + flen))
				updS := (scons1 >= 16384)
				st1 := makeH2srvstream(
					h2srvstreamMethod(st),
					h2srvstreamPath(st),
					h2srvstreamScheme(st),
					h2srvstreamAuthority(st),
					h2srvstreamHeaders(st),
					chunks1,
					nbytes,
					clen,
					func() any { if alTruthy(updS) { return alWrap((swin1 + scons1)) }; return swin1 }(),
					func() any { if alTruthy(updS) { return 0 }; return scons1 }(),
				)
				if alTruthy(updS) {
					send(writer, H2WSendRaw{Wire: acrH2FrameWindowUpdate(sid, scons1)})
				}
				return h2srvstateWithBuffered(
					h2srvstateWithStreams(ss1, alPut(h2srvstateStreams(ss1), sid, st1)),
					nbuffered,
				)
			}
		}
	}
}

// Handle a non-ACK SETTINGS frame from the client.
// local
// !caps: (!io !actors)
func srvOnSettings(ss H2SrvState, payload string) *H2SrvState {
	sv := parseSettingsLoop(
		payload,
		0,
		alLen(payload),
		makeH2settingsvals(
			true,
			0,
			h2srvstatePeerHdrTbl(ss),
			h2srvstatePeerInitWin(ss),
			h2srvstatePeerMaxFrame(ss),
			0,
		),
	)
	if (!alTruthy(h2settingsvalsOk(sv))) {
		return srvGoaway(ss, h2settingsvalsErrCode(sv), "invalid SETTINGS")
	} else {
		acked := srvCtlReserve(ss)
		if (acked == nil) {
			return nil
		} else {
			writer := h2srvstateWriter(acked)
			send(
				writer,
				H2WPeerSettings{MaxFrame: h2settingsvalsMaxFrame(sv), InitWin: h2settingsvalsInitWin(sv), HdrTbl: h2settingsvalsHdrTbl(sv)},
			)
			srvCtlEmit(acked, acrH2FrameSettingsAck())
			return h2srvstateWithGotSettings(
				h2srvstateWithPeerHdrTbl(
					h2srvstateWithPeerInitWin(
						h2srvstateWithPeerMaxFrame(acked, h2settingsvalsMaxFrame(sv)),
						h2settingsvalsInitWin(sv),
					),
					h2settingsvalsHdrTbl(sv),
				),
				true,
			)
		}
	}
}

// Dispatch one validated incoming frame on a server connection; nil ends the connection.
// local
// !caps: (!io !actors !e)
func srvOnFrame(ss H2SrvState, frame H2Frame, handler func(H2ReqMap) H2RespMap) *H2SrvState {
	ftype := h2frameFtype(frame)
	flags := h2frameFlags(frame)
	sid := h2frameStreamId(frame)
	payload := h2framePayload(frame)
	writer := h2srvstateWriter(ss)
	if (h2srvstateContSid(ss) > 0) {
		return srvOnContinuation(ss, frame, handler)
	} else if ((!alTruthy(h2srvstateGotSettings(ss))) && (!((ftype == 4) && ((flags & 1) == 0)))) {
		return srvGoaway(ss, 1, "first frame must be SETTINGS")
	} else if (ftype == 9) {
		return srvGoaway(ss, 1, "unexpected CONTINUATION frame")
	} else if (ftype == 4) {
		if (!((flags & 1) == 0)) {
			return ss
		} else {
			return srvOnSettings(ss, payload)
		}
	} else if (ftype == 6) {
		if ((flags & 1) == 0) {
			return srvSendCtl(ss, acrH2FramePing(payload, true))
		} else {
			return ss
		}
	} else if (ftype == 8) {
		if (sid == 0) {
			send(writer, H2WWindowUpdate{Sid: 0, Inc: readU31Be(payload, 0)})
			return ss
		} else if alTruthy(srvIdleP(ss, sid)) {
			return srvGoaway(ss, 1, "WINDOW_UPDATE on idle stream")
		} else if alHas(h2srvstateActive(ss), sid) {
			send(writer, H2WWindowUpdate{Sid: sid, Inc: readU31Be(payload, 0)})
			return ss
		} else {
			return ss
		}
	} else if (ftype == 3) {
		if alTruthy(srvIdleP(ss, sid)) {
			return srvGoaway(ss, 1, "RST_STREAM on idle stream")
		} else {
			send(writer, H2WCancelStream{Sid: sid})
			return h2srvstateWithActive(srvDropStream(ss, sid), activeClear(h2srvstateActive(ss), sid, 1))
		}
	} else if (ftype == 7) {
		send(writer, H2WStop{ReplyTo: nil})
		srvWakeReader(ss)
		return nil
	} else if (ftype == 5) {
		return srvGoaway(ss, 1, "PUSH_PROMISE from client")
	} else if (ftype == 1) {
		return srvOnHeaders(ss, frame, handler)
	} else if (ftype == 0) {
		return srvOnData(ss, frame, handler)
	} else {
		return ss
	}
}

// Server connection coordinator loop: processes frames and lifecycle events without blocking on handlers.
// local
// !caps: (!io !actors !e)
func h2SrvCoordLoop(ss H2SrvState, handler func(H2ReqMap) H2RespMap) AlSym {
	__xar_msg := alRecv() // recv-match
	if _, ok := __xar_msg.(H2SrvStopConn); ok {
		send(
			h2srvstateWriter(ss),
			H2WGoAwayAndClose{LastSid: h2srvstateLastSid(ss), ErrCode: 0, Debug: "server stopping", ReplyTo: nil},
		)
		srvWakeReader(ss)
		return alSym("stopped")
	}
	if _, ok := __xar_msg.(H2SrvInEof); ok {
		send(h2srvstateWriter(ss), H2WStop{ReplyTo: nil})
		srvWakeReader(ss)
		return alSym("eof")
	}
	if __xar_v, ok := __xar_msg.(H2SrvInErr); ok {
		code := __xar_v.Code
		_ = code
		detail := __xar_v.Detail
		_ = detail
		send(
			h2srvstateWriter(ss),
			H2WGoAwayAndClose{LastSid: h2srvstateLastSid(ss), ErrCode: code, Debug: detail, ReplyTo: nil},
		)
		srvWakeReader(ss)
		return alSym("proto-err")
	}
	if __xar_v, ok := __xar_msg.(H2SrvWriterEv); ok {
		sid := __xar_v.Sid
		_ = sid
		kind := __xar_v.Kind
		_ = kind
		return h2SrvCoordLoop(srvApplyWriterEv(ss, sid, kind), handler)
	}
	if _, ok := __xar_msg.(H2SrvCtlAck); ok {
		return h2SrvCoordLoop(
			h2srvstateWithCtlPending(ss, fxMax(0, alWrap((h2srvstateCtlPending(ss) - 1)))),
			handler,
		)
	}
	if __xar_v, ok := __xar_msg.(H2SrvHandlerDone); ok {
		sid := __xar_v.Sid
		_ = sid
		return h2SrvCoordLoop(h2srvstateWithActive(ss, activeClear(h2srvstateActive(ss), sid, 2)), handler)
	}
	if __xar_v, ok := __xar_msg.(H2SrvInFrame); ok {
		frame := __xar_v.Frame
		_ = frame
		r := srvOnFrame(ss, frame, handler)
		if (r == nil) {
			return alSym("closed")
		} else {
			return h2SrvCoordLoop(srvGrantCredit(r), handler)
		}
	}
	panic("non-exhaustive")
}

// Run the HTTP/2 server protocol over a connected transport with explicit receive body and
// concurrent-stream bounds (advertised as SETTINGS_MAX_CONCURRENT_STREAMS).
// !caps: (!io !actors !e)
func acrH2ServeTransportOpts(tr H2Transport, handler func(H2ReqMap) H2RespMap, maxBody int64, maxStreams int64) AlSym {
	__xar_m := transportReadExact(tr, "", 24, 10000)
	if _, ok := __xar_m.(H2ExactEof); ok {
		transportClose(tr)
		return alSym("bad-preface")
	}
	if __xar_v, ok := __xar_m.(H2ExactOk); ok {
		pref := __xar_v.Data
		_ = pref
		rest := __xar_v.Rest
		_ = rest
		if (!(alEqual(pref, acrH2Preface()))) {
			transportClose(tr)
			return alSym("bad-preface")
		} else {
			initSettings := acrH2FrameSettings(
				[]any{
					alCons(3, maxStreams),
					alCons(4, 65535),
					alCons(5, 16384),
					alCons(6, acrH2MaxHeaderList()),
				},
			)
			okW := transportWriteAll(tr, initSettings, 10000)
			if (!alTruthy(okW)) {
				transportClose(tr)
				return alSym("write-err")
			} else {
				coord := self()
				writer := spawn(
					func() any {
						return h2WriterLoop(makeH2wstate(tr, acrH2HpackNew(4096), 65535, 65535, 16384, map[any]any{}, nil, nil, coord, nil))
					},
					nil,
				)
				var reader AlPid[H2ReaderMsg] = spawn(
					func() any {
						transportWatch(tr)
						return h2SrvReaderLoop(tr, rest, 16384, coord, acrH2ReaderWindow())
					},
					nil,
				)
				return h2SrvCoordLoop(
					makeH2srvstate(
						writer,
						reader,
						acrH2HpackNew(4096),
						map[any]any{},
						map[any]any{},
						0,
						nil,
						nil,
						65535,
						0,
						0,
						65535,
						16384,
						4096,
						nil,
						maxBody,
						maxStreams,
						0,
						fxMax(acrH2MaxConnBuffer(), maxBody),
						0,
						0,
						0,
					),
					handler,
				)
			}
		}
	}
	panic("non-exhaustive")
}

// Run the HTTP/2 server protocol over an already-connected pluggable H2Transport (h2c or TLS ALPN h2).
// !caps: (!io !actors !e)
func acrH2ServeTransport(tr H2Transport, handler func(H2ReqMap) H2RespMap) AlSym {
	return acrH2ServeTransportOpts(tr, handler, acrH2DefaultMaxBody(), 128)
}

// Notify all active server connection coordinators to stop gracefully.
// local
// !caps: !actors
func stopAllSrvConns(conns []AlPid[H2SrvCoordMsg]) bool {
	if (conns == nil) {
		return true
	} else {
		send(alHead(conns), H2SrvStopConn{})
		return stopAllSrvConns(alTail(conns))
	}
}

// After asking the accepter to stop, close every descriptor it still hands over until it confirms exit.
// local
// !caps: (!io !actors)
func h2SrvMgrDrain() bool {
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(H2MgrAccept); ok {
			cfd := __xar_v.Cfd
			_ = cfd
			net.acrTcpClose(cfd)
			return h2SrvMgrDrain()
		}
		if _, ok := __xar_m.(H2MgrAccepterDone); ok {
			return true
		}
		panic("non-exhaustive")
	}
}

// Server manager actor tracking accepted connections; on stop it drains the accepter before
// closing the listener so no accepted descriptor is ever orphaned.
// local
// !caps: (!io !actors !e)
func h2SrvMgrLoop(handler func(H2ReqMap) H2RespMap, lfd int64, maxBody int64, maxStreams int64, acc AlPid[H2AcceptMsg], conns map[AlPid[H2SrvCoordMsg]]bool) AlSym {
	mself := self()
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(H2MgrAccept); ok {
		cfd := __xar_v.Cfd
		_ = cfd
		cpid := spawn(
			func() any {
				acrH2ServeTransportOpts(acrH2TcpTransport(cfd), handler, maxBody, maxStreams)
				send(mself, H2MgrConnDone{Cpid: self()})
				return alSym("done")
			},
			nil,
		)
		return h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, alPut(conns, cpid, true))
	}
	if __xar_v, ok := __xar_msg.(H2MgrConnDone); ok {
		cpid := __xar_v.Cpid
		_ = cpid
		return h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, alDel(conns, cpid))
	}
	if _, ok := __xar_msg.(H2MgrAccepterDone); ok {
		return h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, conns)
	}
	if __xar_v, ok := __xar_msg.(H2MgrStop); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		send(acc, H2AcceptStop{})
		h2SrvMgrDrain()
		net.acrTcpClose(lfd)
		stopAllSrvConns(mapKeys(conns))
		send(replyTo, H2MgrStopped{From: mself})
		return alSym("stopped")
	}
	panic("non-exhaustive")
}

// TCP accept loop forwarding accepted fds to the manager; the stop request is checked before every
// accept, and the manager is told when the loop has exited.
// local
// !caps: (!io !actors)
func h2AcceptLoop(lfd int64, mgr AlPid[H2SrvMgrMsg]) AlSym {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		cfd := net.acrTcpAcceptOpt(lfd, 200)
		if (!(cfd == nil)) {
			send(mgr, H2MgrAccept{Cfd: cfd})
		}
		return h2AcceptLoop(lfd, mgr)
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if _, ok := __xar_m.(H2AcceptStop); ok {
			send(mgr, H2MgrAccepterDone{})
			return alSym("stopped")
		}
		panic("non-exhaustive")
	}
}

// Start a multiplexed HTTP/2 (h2c) server with explicit max request body and max concurrent streams.
// !caps: (!io !actors !e)
func acrH2StartOpts(port int64, handler func(H2ReqMap) H2RespMap, maxBody int64, maxStreams int64) *H2Server {
	lp := net.acrTcpListenOpt(port)
	if (lp == nil) {
		return nil
	} else {
		lfd := alHead(lp)
		bport := alTail(lp)
		mgr := spawn(
			func() any {
				mself := self()
				acc := spawn(
					func() any {
						return h2AcceptLoop(lfd, mself)
					},
					nil,
				)
				return h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, map[any]any{})
			},
			nil,
		)
		return makeH2server(lfd, bport, mgr)
	}
}

// Start a multiplexed HTTP/2 (h2c) server on port (0 for ephemeral) with handler and default bounds.
// !caps: (!io !actors !e)
func acrH2Start(port int64, handler func(H2ReqMap) H2RespMap) *H2Server {
	return acrH2StartOpts(port, handler, acrH2DefaultMaxBody(), 128)
}

// Alias for acr-h2-start matching acr_http/acr_ws naming conventions.
// !caps: (!io !actors !e)
func acrH2Serve(port int64, handler func(H2ReqMap) H2RespMap) *H2Server {
	return acrH2Start(port, handler)
}

// Return the bound TCP port of a running H2Server.
func acrH2Port(srv H2Server) int64 {
	return h2serverPort(srv)
}

// Stop a running H2Server: the manager stops the accepter, closes late descriptors and the
// listener, and notifies active connections before confirming.
// !caps: (!io !actors)
func acrH2Stop(srv H2Server) bool {
	me := self()
	mgr := h2serverMgr(srv)
	send(mgr, H2MgrStop{ReplyTo: me})
	__xar_msg := alRecvTimeout(10000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(H2MgrStopped); ok {
			from := __xar_v.From
			_ = from
			if alEqual(from, mgr) {
				return true
			}
		}
		panic("non-exhaustive")
	}
}

// Fail all pending client streams with res.
// local
// !caps: !actors
func failAllCliStreams(streams map[int64]H2CliStream, ks []int64, cself AlPid[H2ClientCmd], res H2Result) bool {
	if (ks == nil) {
		return true
	} else {
		sid := alHead(ks)
		st := alGet(streams, sid)
		send(h2clistreamReplyTo(st), H2StreamDone{From: cself, Sid: sid, Res: res})
		return failAllCliStreams(streams, alTail(ks), cself, res)
	}
}

// Fail all queued (never sent) client requests with res.
// local
// !caps: !actors
func failCliQueue(q []H2CliQueued, cself AlPid[H2ClientCmd], res H2Result) bool {
	if (q == nil) {
		return true
	} else {
		item := alHead(q)
		send(h2cliqueuedReplyTo(item), H2StreamDone{From: cself, Sid: h2cliqueuedSid(item), Res: res})
		return failCliQueue(alTail(q), cself, res)
	}
}

// Fail every live PING waiter with a nil answer.
// local
// !caps: !actors
func failAllPingWaiters(waiters map[string]H2PingWait, ks []string, cself AlPid[H2ClientCmd]) bool {
	if (ks == nil) {
		return true
	} else {
		w := alGet(waiters, alHead(ks))
		rt := h2pingwaitReplyTo(w)
		if (!(rt == nil)) {
			send(rt, H2PingAns{From: cself, Token: h2pingwaitToken(w), Opaque: nil})
		}
		return failAllPingWaiters(waiters, alTail(ks), cself)
	}
}

// Fail every stream, queued request, and PING waiter of a client connection.
// local
// !caps: !actors
func cliFailEverything(cs H2CliState, res H2Result) bool {
	cself := self()
	streams := h2clistateStreams(cs)
	pings := h2clistatePings(cs)
	failAllCliStreams(streams, mapKeys(streams), cself, res)
	failCliQueue(h2clistateQueue(cs), cself, res)
	return failAllPingWaiters(pings, mapKeys(pings), cself)
}

// Tell this connection's reader to exit, so a reader parked on credit never outlives its
// coordinator. Harmless when the reader already exited: a send to a dead actor is dropped.
// local
// !caps: !actors
func cliWakeReader(cs H2CliState) bool {
	send(h2clistateReader(cs), H2RdStop{})
	return true
}

// Send a connection error GOAWAY, fail everything, and end the coordinator (nil result).
// local
// !caps: !actors
func cliFatal(cs H2CliState, code int64, detail string) *H2CliState {
	send(
		h2clistateWriter(cs),
		H2WGoAwayAndClose{LastSid: 0, ErrCode: code, Debug: detail, ReplyTo: nil},
	)
	cliWakeReader(cs)
	cliFailEverything(cs, H2Err{Detail: detail})
	return nil
}

// Hand one control reply (PING ACK / SETTINGS ACK) to the writer under bounded credit; past
// acr-h2-max-pending-ctl unflushed replies or acr-h2-max-ctl-frames control frames from this server,
// answer GOAWAY ENHANCE_YOUR_CALM (0x0b) and end the connection rather than queueing without bound.
// local
// !caps: !actors
func cliCtlReserve(cs H2CliState) *H2CliState {
	nrecv := alWrap((h2clistateCtlRecv(cs) + 1))
	if ((h2clistateCtlPending(cs) >= acrH2MaxPendingCtl()) || (nrecv > acrH2MaxCtlFrames())) {
		return cliFatal(cs, 11, "control frame flood")
	} else {
		return h2clistateWithCtlRecv(
			h2clistateWithCtlPending(cs, alWrap((h2clistateCtlPending(cs) + 1))),
			nrecv,
		)
	}
}

// Queue one reserved control reply for the writer.
// local
// !caps: !actors
func cliCtlEmit(cs H2CliState, wire string) H2CliState {
	send(h2clistateWriter(cs), H2WSendCtl{Wire: wire})
	return cs
}

// Reserve credit for one control reply and queue it.
// local
// !caps: !actors
func cliSendCtl(cs H2CliState, wire string) *H2CliState {
	res := cliCtlReserve(cs)
	if (res == nil) {
		return nil
	} else {
		return cliCtlEmit(res, wire)
	}
}

// Count one consumed frame and refill the reader's credit window in batches.
// local
// !caps: !actors
func cliGrantCredit(cs H2CliState) H2CliState {
	n := alWrap((h2clistateRdConsumed(cs) + 1))
	if (n < readerRefill()) {
		return h2clistateWithRdConsumed(cs, n)
	} else {
		send(h2clistateReader(cs), H2RdCredit{N: n})
		return h2clistateWithRdConsumed(cs, 0)
	}
}

// Send queued requests while the peer's MAX_CONCURRENT_STREAMS allows more open streams.
// local
// !caps: !actors
func cliDispatch(cs H2CliState) H2CliState {
	q := h2clistateQueue(cs)
	streams := h2clistateStreams(cs)
	if ((q == nil) ||
		alTruthy(h2clistateGoawayRecvd(cs)) ||
		(alLen(streams) >= h2clistatePeerMaxStreams(cs))) {
		return cs
	} else {
		item := alHead(q)
		sid := h2cliqueuedSid(item)
		st := makeH2clistream(
			h2cliqueuedReplyTo(item),
			h2cliqueuedMethod(item),
			0,
			map[any]any{},
			nil,
			0,
			-1,
			65535,
			0,
			nil,
		)
		send(
			h2clistateWriter(cs),
			H2WSendReq{Sid: sid, Method: h2cliqueuedMethod(item), Path: h2cliqueuedPath(item), Scheme: h2clistateScheme(cs), Authority: h2clistateAuthority(cs), Headers: h2cliqueuedHeaders(item), Body: h2cliqueuedBody(item)},
		)
		return cliDispatch(
			h2clistateWithLastSent(
				h2clistateWithStreams(h2clistateWithQueue(cs, alTail(q)), alPut(streams, sid, st)),
				sid,
			),
		)
	}
}

// Complete stream sid with res, dropping any unsent upload body in the writer and freeing its slot.
// local
// !caps: !actors
func cliStreamDone(cs H2CliState, sid int64, res H2Result) H2CliState {
	st := alGet(h2clistateStreams(cs), sid)
	send(h2clistateWriter(cs), H2WCancelStream{Sid: sid})
	send(h2clistreamReplyTo(st), H2StreamDone{From: self(), Sid: sid, Res: res})
	return cliDispatch(h2clistateWithStreams(cs, alDel(h2clistateStreams(cs), sid)))
}

// Reset stream sid with err-code and fail its caller with an H2Err detail.
// local
// !caps: !actors
func cliStreamError(cs H2CliState, sid int64, errCode int64, detail string) H2CliState {
	send(h2clistateWriter(cs), H2WCancelAndReset{Sid: sid, ErrCode: errCode})
	return cliStreamDone(cs, sid, H2Err{Detail: detail})
}

// Return t when sid is a stream this client never sent (or an even server-initiated ID).
// local
func cliIdleP(cs H2CliState, sid int64) bool {
	return (((sid & 1) == 0) || (sid > h2clistateLastSent(cs)))
}

// Return t when a response body must match content-length (not HEAD, 204, or 304).
// local
func cliClenEnforced(st H2CliStream) bool {
	return ((h2clistreamClen(st) >= 0) &&
		(!(alEqual(h2clistreamMethod(st), "HEAD"))) &&
		(!(h2clistreamStatus(st) == 204)) &&
		(!(h2clistreamStatus(st) == 304)))
}

// Finish stream sid with H2Ok after verifying the received body against content-length.
// Cancel any still-open upload on sid (e.g. early trailers-only rejection) so the writer drops it.
// local
// !caps: !actors
func cliComplete(cs H2CliState, sid int64, st H2CliStream, trailers map[string]string) H2CliState {
	if (alTruthy(cliClenEnforced(st)) && (!(h2clistreamClen(st) == h2clistreamRecvBytes(st)))) {
		return cliStreamError(cs, sid, 1, "content-length mismatch")
	} else {
		send(h2clistateWriter(cs), H2WResetIfOpen{Sid: sid, ErrCode: 8})
		return cliStreamDone(
			cs,
			sid,
			H2Ok{Status: h2clistreamStatus(st), Headers: h2clistreamHeaders(st), Body: bytesConcat(reverse(h2clistreamBodyChunks(st))), StreamId: sid, Trailers: trailers},
		)
	}
}

// Handle the response HEADERS block: validate pseudo-headers, skip interim 1xx, and complete or record it.
// local
// !caps: !actors
func cliOnResponseHeaders(cs H2CliState, sid int64, st H2CliStream, pairs []struct{ Head string; Tail string }, es bool) H2CliState {
	ph := parseHeaderBlock(pairs, 1)
	status := h2parsedheadersStatus(ph)
	if (!(alEqual(h2parsedheadersErr(ph), ""))) {
		return cliStreamError(cs, sid, 1, alCat("malformed response headers: ", h2parsedheadersErr(ph)))
	} else if (status < 200) {
		if (alTruthy(es) || (status == 101)) {
			return cliStreamError(cs, sid, 1, "invalid interim response")
		} else {
			return cs
		}
	} else {
		st1 := makeH2clistream(
			h2clistreamReplyTo(st),
			h2clistreamMethod(st),
			status,
			h2parsedheadersHeaders(ph),
			h2clistreamBodyChunks(st),
			h2clistreamRecvBytes(st),
			h2parsedheadersClen(ph),
			h2clistreamRecvWin(st),
			h2clistreamRecvConsumed(st),
			true,
		)
		if alTruthy(es) {
			return cliComplete(cs, sid, st1, map[any]any{})
		} else {
			return h2clistateWithStreams(cs, alPut(h2clistateStreams(cs), sid, st1))
		}
	}
}

// Handle trailing HEADERS: they must end the stream and hold no pseudo-headers.
// local
// !caps: !actors
func cliOnTrailers(cs H2CliState, sid int64, st H2CliStream, pairs []struct{ Head string; Tail string }, es bool) H2CliState {
	ph := parseHeaderBlock(pairs, 2)
	if (!alTruthy(es)) {
		return cliStreamError(cs, sid, 1, "trailers without END_STREAM")
	} else if (!(alEqual(h2parsedheadersErr(ph), ""))) {
		return cliStreamError(cs, sid, 1, alCat("malformed trailers: ", h2parsedheadersErr(ph)))
	} else {
		return cliComplete(cs, sid, st, h2parsedheadersHeaders(ph))
	}
}

// Decode a complete client header block (HPACK state stays in sync for closed streams too).
// local
// !caps: !actors
func cliFinishHeaders(cs H2CliState, sid int64, hblock string, es bool) *H2CliState {
	__xar_m := acrH2HpackDecode(h2clistateHpack(cs), hblock)
	if __xar_v, ok := __xar_m.(HpackErr); ok {
		detail := __xar_v.Detail
		_ = detail
		return cliFatal(cs, 9, detail)
	}
	if __xar_v, ok := __xar_m.(HpackOk); ok {
		pairs := __xar_v.Headers
		_ = pairs
		hpack1 := __xar_v.Ctx
		_ = hpack1
		cs1 := h2clistateWithHpack(cs, hpack1)
		if (!(alHas(h2clistateStreams(cs1), sid))) {
			return cs1
		} else {
			st := alGet(h2clistateStreams(cs1), sid)
			if alTruthy(h2clistreamHeadersDone(st)) {
				return cliOnTrailers(cs1, sid, st, pairs, es)
			} else {
				return cliOnResponseHeaders(cs1, sid, st, pairs, es)
			}
		}
	}
	panic("non-exhaustive")
}

// Clear any pending CONTINUATION accumulation.
// local
func cliClearCont(cs H2CliState) H2CliState {
	return h2clistateWithContEs(h2clistateWithContChunks(h2clistateWithContSid(cs, 0), nil), nil)
}

// Handle a CONTINUATION frame while a header block is open on cont-sid.
// local
// !caps: !actors
func cliOnContinuation(cs H2CliState, frame H2Frame) *H2CliState {
	contSid := h2clistateContSid(cs)
	if ((!(h2frameFtype(frame) == 9)) || (!(h2frameStreamId(frame) == contSid))) {
		return cliFatal(cs, 1, "expected CONTINUATION frame")
	} else {
		chunks1 := alCons(h2framePayload(frame), h2clistateContChunks(cs))
		eh := (!((h2frameFlags(frame) & 4) == 0))
		if alTruthy(headerBlockTooBig(chunks1)) {
			return cliFatal(cs, 11, "header block too large")
		} else if (!alTruthy(eh)) {
			return h2clistateWithContChunks(cs, chunks1)
		} else {
			return cliFinishHeaders(cliClearCont(cs), contSid, bytesConcat(reverse(chunks1)), h2clistateContEs(cs))
		}
	}
}

// Handle a DATA frame: connection flow control, idle/order checks, stream window, max-body and
// content-length enforcement, and completion on END_STREAM.
// local
// !caps: !actors
func cliOnData(cs H2CliState, frame H2Frame) *H2CliState {
	sid := h2frameStreamId(frame)
	flags := h2frameFlags(frame)
	payload := h2framePayload(frame)
	flen := alLen(payload)
	writer := h2clistateWriter(cs)
	connWin := h2clistateConnWin(cs)
	if (flen > connWin) {
		return cliFatal(cs, 3, "connection receive window exceeded")
	} else {
		cwin1 := alWrap((connWin - flen))
		ccons1 := alWrap((h2clistateConnConsumed(cs) + flen))
		updC := (ccons1 >= 16384)
		cs1 := h2clistateWithConnConsumed(
			h2clistateWithConnWin(
				cs,
				func() any { if alTruthy(updC) { return alWrap((cwin1 + ccons1)) }; return cwin1 }(),
			),
			func() any { if alTruthy(updC) { return 0 }; return ccons1 }(),
		)
		if alTruthy(updC) {
			send(writer, H2WSendRaw{Wire: acrH2FrameWindowUpdate(0, ccons1)})
		}
		if alTruthy(cliIdleP(cs1, sid)) {
			return cliFatal(cs1, 1, "DATA on idle stream")
		} else if (!(alHas(h2clistateStreams(cs1), sid))) {
			return cs1
		} else {
			st := alGet(h2clistateStreams(cs1), sid)
			data := stripDataPadding(flags, payload)
			nbytes := alWrap((h2clistreamRecvBytes(st) + alLen(data)))
			es := (!((flags & 1) == 0))
			chunks1 := func() any { if (alLen(data) == 0) { return h2clistreamBodyChunks(st) }; return alCons(data, h2clistreamBodyChunks(st)) }()
			swin1 := alWrap((h2clistreamRecvWin(st) - flen))
			scons1 := alWrap((h2clistreamRecvConsumed(st) + flen))
			updS := ((!alTruthy(es)) && (scons1 >= 16384))
			st1 := makeH2clistream(
				h2clistreamReplyTo(st),
				h2clistreamMethod(st),
				h2clistreamStatus(st),
				h2clistreamHeaders(st),
				chunks1,
				nbytes,
				h2clistreamClen(st),
				func() any { if alTruthy(updS) { return alWrap((swin1 + scons1)) }; return swin1 }(),
				func() any { if alTruthy(updS) { return 0 }; return scons1 }(),
				true,
			)
			if (!alTruthy(h2clistreamHeadersDone(st))) {
				return cliStreamError(cs1, sid, 1, "DATA before response HEADERS")
			} else if (flen > h2clistreamRecvWin(st)) {
				return cliStreamError(cs1, sid, 3, "stream flow control error")
			} else if (nbytes > h2clistateMaxBody(cs1)) {
				return cliStreamError(cs1, sid, 8, "response body exceeds max-body")
			} else if (alTruthy(cliClenEnforced(st)) && (nbytes > h2clistreamClen(st))) {
				return cliStreamError(cs1, sid, 1, "content-length mismatch")
			} else if alTruthy(es) {
				return cliComplete(cs1, sid, st1, map[any]any{})
			} else {
				if alTruthy(updS) {
					send(writer, H2WSendRaw{Wire: acrH2FrameWindowUpdate(sid, scons1)})
				}
				return h2clistateWithStreams(cs1, alPut(h2clistateStreams(cs1), sid, st1))
			}
		}
	}
}

// Handle a non-ACK SETTINGS frame from the server, including SETTINGS_MAX_CONCURRENT_STREAMS.
// local
// !caps: !actors
func cliOnSettings(cs H2CliState, payload string) *H2CliState {
	sv := parseSettingsLoop(
		payload,
		0,
		alLen(payload),
		makeH2settingsvals(
			true,
			0,
			h2clistatePeerHdrTbl(cs),
			h2clistatePeerInitWin(cs),
			h2clistatePeerMaxFrame(cs),
			h2clistatePeerMaxStreams(cs),
		),
	)
	if (!alTruthy(h2settingsvalsOk(sv))) {
		return cliFatal(cs, h2settingsvalsErrCode(sv), "invalid peer SETTINGS")
	} else {
		acked := cliCtlReserve(cs)
		if (acked == nil) {
			return nil
		} else {
			writer := h2clistateWriter(acked)
			send(
				writer,
				H2WPeerSettings{MaxFrame: h2settingsvalsMaxFrame(sv), InitWin: h2settingsvalsInitWin(sv), HdrTbl: h2settingsvalsHdrTbl(sv)},
			)
			cliCtlEmit(acked, acrH2FrameSettingsAck())
			return cliDispatch(
				h2clistateWithGotSettings(
					h2clistateWithPeerMaxStreams(
						h2clistateWithPeerHdrTbl(
							h2clistateWithPeerInitWin(
								h2clistateWithPeerMaxFrame(acked, h2settingsvalsMaxFrame(sv)),
								h2settingsvalsInitWin(sv),
							),
							h2settingsvalsHdrTbl(sv),
						),
						h2settingsvalsMaxStreams(sv),
					),
					true,
				),
			)
		}
	}
}

// Fail streams above last-sid on GOAWAY, cancelling their outbound uploads in the writer.
// local
// !caps: !actors
func failStreamsAfterGoaway(cs H2CliState, ks []int64, lastSid int64, res H2Result) H2CliState {
	if (ks == nil) {
		return cs
	} else {
		sid := alHead(ks)
		if (sid > lastSid) {
			st := alGet(h2clistateStreams(cs), sid)
			send(h2clistateWriter(cs), H2WCancelStream{Sid: sid})
			send(h2clistreamReplyTo(st), H2StreamDone{From: self(), Sid: sid, Res: res})
			return failStreamsAfterGoaway(
				h2clistateWithStreams(cs, alDel(h2clistateStreams(cs), sid)),
				alTail(ks),
				lastSid,
				res,
			)
		} else {
			return failStreamsAfterGoaway(cs, alTail(ks), lastSid, res)
		}
	}
}

// Handle a GOAWAY frame: unprocessed streams and every queued request fail; no new streams open.
// local
// !caps: !actors
func cliOnGoaway(cs H2CliState, payload string) H2CliState {
	lsid := readU31Be(payload, 0)
	ecode := readU32Be(payload, 4)
	dbg := func() any { if (alLen(payload) > 8) { return alSub(payload, 8, alLen(payload)) }; return "" }()
	res := H2GoAwayErr{LastStreamId: lsid, ErrCode: ecode, Debug: dbg}
	cs1 := failStreamsAfterGoaway(cs, mapKeys(h2clistateStreams(cs)), lsid, res)
	failCliQueue(h2clistateQueue(cs1), self(), res)
	return h2clistateWithGoawayRecvd(h2clistateWithQueue(cs1, nil), true)
}

// Handle a PING frame: answer pings under bounded control credit and resolve the matching waiter of
// a PING ACK.
// local
// !caps: !actors
func cliOnPing(cs H2CliState, flags int64, payload string) *H2CliState {
	pings := h2clistatePings(cs)
	if ((flags & 1) == 0) {
		return cliSendCtl(cs, acrH2FramePing(payload, true))
	} else if (!(alHas(pings, payload))) {
		return cs
	} else {
		w := alGet(pings, payload)
		rt := h2pingwaitReplyTo(w)
		if (!(rt == nil)) {
			send(rt, H2PingAns{From: self(), Token: h2pingwaitToken(w), Opaque: payload})
		}
		return h2clistateWithPings(cs, alDel(pings, payload))
	}
}

// Dispatch one validated incoming frame on a client connection; nil ends the connection.
// local
// !caps: !actors
func cliOnFrame(cs H2CliState, frame H2Frame) *H2CliState {
	ftype := h2frameFtype(frame)
	flags := h2frameFlags(frame)
	sid := h2frameStreamId(frame)
	payload := h2framePayload(frame)
	writer := h2clistateWriter(cs)
	if (h2clistateContSid(cs) > 0) {
		return cliOnContinuation(cs, frame)
	} else if ((!alTruthy(h2clistateGotSettings(cs))) && (!((ftype == 4) && ((flags & 1) == 0)))) {
		return cliFatal(cs, 1, "first server frame must be SETTINGS")
	} else if (ftype == 9) {
		return cliFatal(cs, 1, "unexpected CONTINUATION frame")
	} else if (ftype == 4) {
		if (!((flags & 1) == 0)) {
			return cs
		} else {
			return cliOnSettings(cs, payload)
		}
	} else if (ftype == 6) {
		return cliOnPing(cs, flags, payload)
	} else if (ftype == 8) {
		if ((!(sid == 0)) && alTruthy(cliIdleP(cs, sid))) {
			return cliFatal(cs, 1, "WINDOW_UPDATE on idle stream")
		} else {
			send(writer, H2WWindowUpdate{Sid: sid, Inc: readU31Be(payload, 0)})
			return cs
		}
	} else if (ftype == 3) {
		if alTruthy(cliIdleP(cs, sid)) {
			return cliFatal(cs, 1, "RST_STREAM on idle stream")
		} else if alHas(h2clistateStreams(cs), sid) {
			send(writer, H2WCancelStream{Sid: sid})
			return cliStreamDone(cs, sid, H2StreamReset{StreamId: sid, ErrCode: readU32Be(payload, 0)})
		} else {
			return cs
		}
	} else if (ftype == 7) {
		return cliOnGoaway(cs, payload)
	} else if (ftype == 5) {
		return cliFatal(cs, 1, "PUSH_PROMISE received with ENABLE_PUSH=0")
	} else if (ftype == 1) {
		if alTruthy(cliIdleP(cs, sid)) {
			return cliFatal(cs, 1, "HEADERS on idle stream")
		} else {
			frag := stripHeadersEnvelope(flags, payload)
			es := (!((flags & 1) == 0))
			eh := (!((flags & 4) == 0))
			if (!alTruthy(eh)) {
				return h2clistateWithContEs(h2clistateWithContChunks(h2clistateWithContSid(cs, sid), []any{frag}), es)
			} else {
				return cliFinishHeaders(cs, sid, frag, es)
			}
		}
	} else if (ftype == 0) {
		return cliOnData(cs, frame)
	} else {
		return cs
	}
}

// Queue a new request with the next stream ID (sent as soon as a concurrency slot is free).
// local
// !caps: !actors
func cliOnReq(cs H2CliState, replyTo AlPid[H2ClientReply], method string, path string, headers map[string]string, body string) H2CliState {
	sid := h2clistateNextSid(cs)
	cself := self()
	if (alTruthy(h2clistateGoawayRecvd(cs)) ||
		(sid > 2147483647) ||
		(alLen(h2clistateQueue(cs)) >= 4096)) {
		send(replyTo, H2StreamStarted{From: cself, Sid: -1})
		return cs
	} else {
		send(replyTo, H2StreamStarted{From: cself, Sid: sid})
		return cliDispatch(
			h2clistateWithNextSid(
				h2clistateWithQueue(
					cs,
					append(h2clistateQueue(cs), []any{makeH2cliqueued(sid, replyTo, method, path, headers, body)}),
				),
				alWrap((sid + 2)),
			),
		)
	}
}

// Return t when q holds a queued request for sid.
// local
func cliQueueHas(q []H2CliQueued, sid int64) bool {
	if (q == nil) {
		return nil
	} else if (h2cliqueuedSid(alHead(q)) == sid) {
		return true
	} else {
		return cliQueueHas(alTail(q), sid)
	}
}

// Remove the queued request for sid from q.
// local
func cliQueueRemove(q []H2CliQueued, sid int64, acc []H2CliQueued) []H2CliQueued {
	if (q == nil) {
		return reverse(acc)
	} else if (h2cliqueuedSid(alHead(q)) == sid) {
		return cliQueueRemove(alTail(q), sid, acc)
	} else {
		return cliQueueRemove(alTail(q), sid, alCons(alHead(q), acc))
	}
}

// Cancel stream sid locally: RST_STREAM an open stream, or drop a queued (never sent) request.
// local
// !caps: !actors
func cliCancelStream(cs H2CliState, sid int64, errCode int64) H2CliState {
	if alHas(h2clistateStreams(cs), sid) {
		send(h2clistateWriter(cs), H2WCancelAndReset{Sid: sid, ErrCode: errCode})
		return cliDispatch(h2clistateWithStreams(cs, alDel(h2clistateStreams(cs), sid)))
	} else {
		return h2clistateWithQueue(cs, cliQueueRemove(h2clistateQueue(cs), sid, nil))
	}
}

// Register a PING waiter; a payload already outstanding (live or stale) or more than 64
// outstanding pings are refused so ACKs always correlate with exactly one waiter.
// local
// !caps: !actors
func cliOnPingReq(cs H2CliState, replyTo AlPid[H2ClientReply], opaque8 string) H2CliState {
	pings := h2clistatePings(cs)
	cself := self()
	tok := h2clistatePingSeq(cs)
	if (alHas(pings, opaque8) || (alLen(pings) >= 64)) {
		send(replyTo, H2PingStarted{From: cself, Token: -1})
		return cs
	} else {
		send(h2clistateWriter(cs), H2WSendRaw{Wire: acrH2FramePing(opaque8, nil)})
		send(replyTo, H2PingStarted{From: cself, Token: tok})
		return h2clistateWithPingSeq(
			h2clistateWithPings(cs, alPut(pings, opaque8, makeH2pingwait(tok, replyTo))),
			alWrap((tok + 1)),
		)
	}
}

// Mark the waiter holding token as stale so its late ACK is absorbed without answering anyone.
// local
func cliPingCancelLoop(pings map[string]H2PingWait, ks []string, tok int64) map[string]H2PingWait {
	if (ks == nil) {
		return pings
	} else {
		w := alGet(pings, alHead(ks))
		if (h2pingwaitToken(w) == tok) {
			return alPut(pings, alHead(ks), makeH2pingwait(tok, nil))
		} else {
			return cliPingCancelLoop(pings, alTail(ks), tok)
		}
	}
}

// Client connection coordinator loop: multiplexes streams, flow control, PING, RST_STREAM, and GOAWAY.
// local
// !caps: !actors
func h2CliCoordLoop(cs H2CliState) AlSym {
	cself := self()
	writer := h2clistateWriter(cs)
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(H2CliReq); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		method := __xar_v.Method
		_ = method
		path := __xar_v.Path
		_ = path
		headers := __xar_v.Headers
		_ = headers
		body := __xar_v.Body
		_ = body
		return h2CliCoordLoop(cliOnReq(cs, replyTo, method, path, headers, body))
	}
	if __xar_v, ok := __xar_msg.(H2CliPing); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		opaque8 := __xar_v.Opaque8
		_ = opaque8
		return h2CliCoordLoop(cliOnPingReq(cs, replyTo, opaque8))
	}
	if __xar_v, ok := __xar_msg.(H2CliPingCancel); ok {
		tok := __xar_v.Token
		_ = tok
		pings := h2clistatePings(cs)
		return h2CliCoordLoop(h2clistateWithPings(cs, cliPingCancelLoop(pings, mapKeys(pings), tok)))
	}
	if __xar_v, ok := __xar_msg.(H2CliReset); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		sid := __xar_v.Sid
		_ = sid
		errCode := __xar_v.ErrCode
		_ = errCode
		known := alOr(
			alHas(h2clistateStreams(cs), sid),
			func() any {
				return cliQueueHas(h2clistateQueue(cs), sid)
			},
		)
		send(replyTo, H2ResetAns{From: cself, Ok: known})
		return h2CliCoordLoop(cliCancelStream(cs, sid, errCode))
	}
	if __xar_v, ok := __xar_msg.(H2CliCancel); ok {
		sid := __xar_v.Sid
		_ = sid
		return h2CliCoordLoop(cliCancelStream(cs, sid, 8))
	}
	if __xar_v, ok := __xar_msg.(H2CliWriterEv); ok {
		sid := __xar_v.Sid
		_ = sid
		kind := __xar_v.Kind
		_ = kind
		if ((kind == 1) && alHas(h2clistateStreams(cs), sid)) {
			return h2CliCoordLoop(cliStreamDone(cs, sid, H2StreamReset{StreamId: sid, ErrCode: 3}))
		} else {
			return h2CliCoordLoop(cs)
		}
	}
	if _, ok := __xar_msg.(H2CliCtlAck); ok {
		return h2CliCoordLoop(h2clistateWithCtlPending(cs, fxMax(0, alWrap((h2clistateCtlPending(cs) - 1)))))
	}
	if __xar_v, ok := __xar_msg.(H2CliClose); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		monitor(writer)
		send(writer, H2WGoAwayAndClose{LastSid: 0, ErrCode: 0, Debug: "client close", ReplyTo: nil})
		closedOk := func() any {
			__xar_msg_2 := alRecvTimeout(2000) // recv-match
			if __xar_msg_2 == nil {
				return nil
			} else {
				__xar_m := alAt(__xar_msg_2, 1)
				if (alIsPair(__xar_m) &&
					(alHead(__xar_m) == alSym("down")) &&
					(alIsPair(alTail(__xar_m)) &&
						(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
					p := alHead(alTail(__xar_m))
					_ = p
					if alEqual(p, writer) {
						return true
					}
				}
				return nil
			}
		}()
		cliWakeReader(cs)
		cliFailEverything(cs, H2Err{Detail: "client closed"})
		send(replyTo, H2CloseAns{From: cself, Ok: closedOk})
		return alSym("closed")
	}
	if _, ok := __xar_msg.(H2CliInEof); ok {
		send(writer, H2WStop{ReplyTo: nil})
		cliWakeReader(cs)
		cliFailEverything(cs, H2Err{Detail: "connection closed"})
		return alSym("eof")
	}
	if __xar_v, ok := __xar_msg.(H2CliInErr); ok {
		code := __xar_v.Code
		_ = code
		detail := __xar_v.Detail
		_ = detail
		send(writer, H2WGoAwayAndClose{LastSid: 0, ErrCode: code, Debug: detail, ReplyTo: nil})
		cliWakeReader(cs)
		cliFailEverything(cs, H2Err{Detail: detail})
		return alSym("proto-err")
	}
	if __xar_v, ok := __xar_msg.(H2CliInFrame); ok {
		frame := __xar_v.Frame
		_ = frame
		r := cliOnFrame(cs, frame)
		if (r == nil) {
			return alSym("closed")
		} else {
			return h2CliCoordLoop(cliGrantCredit(r))
		}
	}
	panic("non-exhaustive")
}

// Establish an HTTP/2 client connection over a transport with an explicit response body bound;
// the coordinator owns its writer (to receive stream lifecycle events) and reader.
// !caps: (!io !actors)
func acrH2ConnectTransportOpts(tr H2Transport, authority string, scheme string, maxBody int64) *H2Client {
	initWire := alCat(acrH2Preface(), acrH2FrameSettings([]any{alCons(2, 0), alCons(4, 65535), alCons(5, 16384), alCons(6, acrH2MaxHeaderList())}))
	ok := transportWriteAll(tr, initWire, 10000)
	if (!alTruthy(ok)) {
		transportClose(tr)
		return nil
	} else {
		coord := spawn(
			func() any {
				cself := self()
				writer := spawn(
					func() any {
						return h2WriterLoop(makeH2wstate(tr, acrH2HpackNew(4096), 65535, 65535, 16384, map[any]any{}, nil, nil, nil, cself))
					},
					nil,
				)
				var reader AlPid[H2ReaderMsg] = spawn(
					func() any {
						transportWatch(tr)
						return h2CliReaderLoop(tr, "", 16384, cself, acrH2ReaderWindow())
					},
					nil,
				)
				return h2CliCoordLoop(
					makeH2clistate(
						writer,
						reader,
						authority,
						scheme,
						1,
						0,
						acrH2HpackNew(4096),
						map[any]any{},
						nil,
						map[any]any{},
						0,
						0,
						nil,
						nil,
						65535,
						0,
						65535,
						16384,
						4096,
						2147483647,
						nil,
						nil,
						maxBody,
						0,
						0,
						0,
					),
				)
			},
			nil,
		)
		return makeH2client(coord, authority, scheme)
	}
}

// Establish an HTTP/2 client connection over an existing pluggable H2Transport (h2c or TLS ALPN h2).
// !caps: (!io !actors)
func acrH2ConnectTransport(tr H2Transport, authority string, scheme string) *H2Client {
	return acrH2ConnectTransportOpts(tr, authority, scheme, acrH2DefaultMaxBody())
}

// Connect a cleartext HTTP/2 (h2c) client to host:port with an explicit response body bound.
// !caps: (!io !actors)
func acrH2ConnectOpts(host string, port int64, maxBody int64) *H2Client {
	fd := net.acrTcpConnectOpt(host, port, 10000)
	if (fd == nil) {
		return nil
	} else {
		return acrH2ConnectTransportOpts(acrH2TcpTransport(fd), alCat(host, ":", alStr(port)), "http", maxBody)
	}
}

// Connect a cleartext HTTP/2 (h2c) client to host:port over ACR non-blocking TCP.
// !caps: (!io !actors)
func acrH2Connect(host string, port int64) *H2Client {
	return acrH2ConnectOpts(host, port, acrH2DefaultMaxBody())
}

// Start an asynchronous HTTP/2 request on client, returning its H2StreamHandle once the coordinator has
// assigned a stream ID (queued requests get one at once), or a handle with stream ID -1 after 10 s.
// !caps: !actors
func acrH2RequestAsync(client H2Client, method string, path string, headers map[string]string, body string) H2StreamHandle {
	return acrH2RequestAsyncWithin(client, method, path, headers, body, 10000)
}

// acr-h2-request-async waiting at most admit-ms for the stream ID, so a caller with a deadline is never held past
// it by a slow or dead coordinator (stream ID -1 then). A late ID only leaves a stale reply in this actor's mailbox:
// call it from a short-lived actor when that matters.
// !caps: !actors
func acrH2RequestAsyncWithin(client H2Client, method string, path string, headers map[string]string, body string, admitMs int64) H2StreamHandle {
	me := self()
	coord := h2clientCoord(client)
	send(coord, H2CliReq{ReplyTo: me, Method: method, Path: path, Headers: headers, Body: body})
	sid := func() any {
		__xar_msg := alRecvTimeout(fxMax(admitMs, 0)) // recv-match
		if __xar_msg == nil {
			return -1
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(H2StreamStarted); ok {
				from := __xar_v.From
				_ = from
				s := __xar_v.Sid
				_ = s
				if alEqual(from, coord) {
					return s
				}
			}
			return nil
		}
	}()
	return makeH2streamhandle(sid, coord)
}

// Wait up to timeout-ms for an asynchronous HTTP/2 stream handle to complete (the handle stays usable).
// !caps: !actors
func acrH2Await(handle H2StreamHandle, timeoutMs int64) H2Result {
	sid := h2streamhandleStreamId(handle)
	coord := h2streamhandleCoord(handle)
	if (sid < 0) {
		return H2Err{Detail: "stream failed to start"}
	} else {
		__xar_msg := alRecvTimeout(timeoutMs) // recv-match
		if __xar_msg == nil {
			return H2Err{Detail: "request timeout"}
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(H2StreamDone); ok {
				from := __xar_v.From
				_ = from
				rsid := __xar_v.Sid
				_ = rsid
				res := __xar_v.Res
				_ = res
				if (alEqual(from, coord) && (rsid == sid)) {
					return res
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Perform a synchronous request with a deadline; on timeout the stream is cancelled (RST_STREAM
// CANCEL or dequeued) so no orphaned stream state remains.
// !caps: !actors
func acrH2RequestTimeout(client H2Client, method string, path string, headers map[string]string, body string, timeoutMs int64) H2Result {
	h := acrH2RequestAsync(client, method, path, headers, body)
	r := acrH2Await(h, timeoutMs)
	__xar_m := r
	if __xar_v, ok := __xar_m.(H2Err); ok {
		d := __xar_v.Detail
		_ = d
		if (alEqual(d, "request timeout") && (h2streamhandleStreamId(h) >= 0)) {
			send(h2streamhandleCoord(h), H2CliCancel{Sid: h2streamhandleStreamId(h)})
		}
		return r
	}
	return r
}

// Perform a synchronous HTTP/2 request on client (30 s deadline) and return its H2Result.
// !caps: !actors
func acrH2Request(client H2Client, method string, path string, headers map[string]string, body string) H2Result {
	return acrH2RequestTimeout(client, method, path, headers, body, 30000)
}

// Cancel an active or queued client stream (RST_STREAM err-code, e.g. 8 for CANCEL, when open);
// returns nil for unknown or already finished streams.
// !caps: !actors
func acrH2ResetStream(client H2Client, streamId int64, errCode int64) bool {
	me := self()
	coord := h2clientCoord(client)
	send(coord, H2CliReset{ReplyTo: me, Sid: streamId, ErrCode: errCode})
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(H2ResetAns); ok {
			from := __xar_v.From
			_ = from
			ok := __xar_v.Ok
			_ = ok
			if alEqual(from, coord) {
				return ok
			}
		}
		panic("non-exhaustive")
	}
}

// Cancel a client stream like acr-h2-reset-stream with CANCEL (8), without waiting for (or ever receiving) an
// answer, so a caller past its deadline never blocks on the coordinator. t once the request was queued.
// !caps: !actors
func acrH2CancelStream(client H2Client, streamId int64) bool {
	send(h2clientCoord(client), H2CliCancel{Sid: streamId})
	return true
}

// Send an HTTP/2 PING with an 8-byte opaque payload and wait up to timeout-ms for its ACK; returns
// nil on timeout (the waiter is then marked stale), when the same payload is still outstanding, or
// when 64 pings are already outstanding.
// !caps: !actors
func acrH2Ping(client H2Client, opaque8 string, timeoutMs int64) *string {
	if (!(alLen(opaque8) == 8)) {
		return nil
	} else {
		me := self()
		coord := h2clientCoord(client)
		send(coord, H2CliPing{ReplyTo: me, Opaque8: opaque8})
		tok := func() any {
			__xar_msg := alRecvTimeout(5000) // recv-match
			if __xar_msg == nil {
				return -1
			} else {
				__xar_m := alAt(__xar_msg, 1)
				if __xar_v, ok := __xar_m.(H2PingStarted); ok {
					from := __xar_v.From
					_ = from
					tk := __xar_v.Token
					_ = tk
					if alEqual(from, coord) {
						return tk
					}
				}
				return nil
			}
		}()
		if (tok < 0) {
			return nil
		} else {
			__xar_msg := alRecvTimeout(timeoutMs) // recv-match
			if __xar_msg == nil {
				send(coord, H2CliPingCancel{Token: tok})
				return nil
			} else {
				__xar_m := alAt(__xar_msg, 1)
				if __xar_v, ok := __xar_m.(H2PingAns); ok {
					from := __xar_v.From
					_ = from
					tk := __xar_v.Token
					_ = tk
					ans := __xar_v.Opaque
					_ = ans
					if (alEqual(from, coord) && (tk == tok)) {
						return ans
					}
				}
				panic("non-exhaustive")
			}
		}
	}
}

// Gracefully close an HTTP/2 client connection by sending GOAWAY(NO_ERROR) and closing transport;
// returns nil at once when the connection already ended (coordinator down). The coordinator exits right after
// answering, and its down notice is consumed too, so connect/close cycles leave nothing in the caller's mailbox.
// !caps: !actors
func acrH2Close(client H2Client) bool {
	me := self()
	coord := h2clientCoord(client)
	monitor(coord)
	send(coord, H2CliClose{ReplyTo: me})
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(H2CloseAns); ok {
			from := __xar_v.From
			_ = from
			ok := __xar_v.Ok
			_ = ok
			if alEqual(from, coord) {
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
							func() bool { p := alHead(alTail(__xar_m_2)); _ = p; return alEqual(p, coord) }()) {
							p := alHead(alTail(__xar_m_2))
							_ = p
							_ = true
						}
					}
				}
				return ok
			}
		}
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			if alEqual(p, coord) {
				return nil
			}
		}
		panic("non-exhaustive")
	}
}

