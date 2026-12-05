# [Alien pure view (python) | 225 fns, 41 structs | 95 effectful]
# effects: spawn=12
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_h2

# export: h2transport, h2tcptransport, h2actortransport, h2transportcmd, h2trread, h2trwrite, h2trclose, h2transportreply, h2trreadres, h2trwriteres, h2trcloseres, h2frame, h2framedecoderes, h2frameok, h2frameneedmore, h2frameerr, hpackintres, hpackintok, hpackinterr, hpackctx, hpackdecoderes, hpackok, hpackerr, h2val, h2vint, h2vstr, h2vhdrs, h2reqmap, h2respmap, h2result, h2ok, h2streamreset, h2goawayerr, h2err, h2client, h2streamhandle, h2server, make-h2frame, h2frame-ftype, h2frame-flags, h2frame-stream-id, h2frame-payload, h2streamhandle-stream-id, hpackctx-entries, hpackctx-size, hpackctx-max-size, acr-h2-preface, acr-h2-encode-frame, acr-h2-decode-frame, acr-h2-frame-settings, acr-h2-frame-settings-ack, acr-h2-frame-ping, acr-h2-frame-goaway, acr-h2-frame-rst-stream, acr-h2-frame-window-update, acr-h2-hpack-int-encode, acr-h2-hpack-int-decode, acr-h2-huffman-encode, acr-h2-huffman-decode, acr-h2-hpack-new, acr-h2-hpack-set-max-size, acr-h2-hpack-set-proto-max, acr-h2-hpack-encode, acr-h2-hpack-decode, acr-h2-tcp-transport, acr-h2-make-transport, acr-h2-response, acr-h2-req-method, acr-h2-req-path, acr-h2-req-scheme, acr-h2-req-authority, acr-h2-req-headers, acr-h2-req-body, acr-h2-req-trailers, acr-h2-default-max-body, acr-h2-max-header-list, acr-h2-max-conn-buffer, acr-h2-max-pending-ctl, acr-h2-max-ctl-frames, acr-h2-reader-window, acr-h2-resp-status, acr-h2-resp-headers, acr-h2-resp-body, acr-h2-serve-transport, acr-h2-serve-transport-opts, acr-h2-start, acr-h2-start-opts, acr-h2-serve, acr-h2-port, acr-h2-stop, acr-h2-connect-transport, acr-h2-connect-transport-opts, acr-h2-connect, acr-h2-connect-opts, acr-h2-request, acr-h2-request-timeout, acr-h2-request-async, acr-h2-await, acr-h2-reset-stream, acr-h2-ping, acr-h2-close

import acr_net as net

# Commands accepted by a pluggable custom transport actor (e.g. TLS 1.3 ALPN h2).
@dataclass(frozen=True)
class AcrH2__H2TrRead:
    reply_to: Pid[AcrH2__H2TransportReply]
    max_bytes: int
    timeout_ms: int

@dataclass(frozen=True)
class AcrH2__H2TrWrite:
    reply_to: Pid[AcrH2__H2TransportReply]
    data: str
    timeout_ms: int

@dataclass(frozen=True)
class AcrH2__H2TrClose:
    reply_to: Pid[AcrH2__H2TransportReply]

AcrH2__H2TransportCmd = AcrH2__H2TrRead | AcrH2__H2TrWrite | AcrH2__H2TrClose

# Replies from a pluggable custom transport actor.
@dataclass(frozen=True)
class AcrH2__H2TrReadRes:
    from_: Pid[AcrH2__H2TransportCmd]
    data: str | None

@dataclass(frozen=True)
class AcrH2__H2TrWriteRes:
    from_: Pid[AcrH2__H2TransportCmd]
    wrote: int | None

@dataclass(frozen=True)
class AcrH2__H2TrCloseRes:
    from_: Pid[AcrH2__H2TransportCmd]
    ok: bool

AcrH2__H2TransportReply = AcrH2__H2TrReadRes | AcrH2__H2TrWriteRes | AcrH2__H2TrCloseRes

# Pluggable byte-stream transport (cleartext TCP h2c or full-duplex actor-backed TLS 1.3 ALPN h2).
@dataclass(frozen=True)
class AcrH2__H2TcpTransport:
    fd: int

@dataclass(frozen=True)
class AcrH2__H2ActorTransport:
    reader: Pid[AcrH2__H2TransportCmd]
    writer: Pid[AcrH2__H2TransportCmd]

AcrH2__H2Transport = AcrH2__H2TcpTransport | AcrH2__H2ActorTransport

# Decoded RFC 9113 HTTP/2 frame header and payload bytes.
@dataclass(frozen=True)
class AcrH2__H2Frame:
    ftype: int
    flags: int
    stream_id: int
    payload: str

# Result of decoding and validating one RFC 9113 frame from a byte buffer.
@dataclass(frozen=True)
class AcrH2__H2FrameOk:
    frame: AcrH2__H2Frame
    rest: str

@dataclass(frozen=True)
class AcrH2__H2FrameNeedMore:
    pass

@dataclass(frozen=True)
class AcrH2__H2FrameErr:
    code: int
    detail: str

AcrH2__H2FrameDecodeRes = AcrH2__H2FrameOk | AcrH2__H2FrameNeedMore | AcrH2__H2FrameErr

# Result of decoding an HPACK prefix-coded integer (value and next byte offset).
@dataclass(frozen=True)
class AcrH2__HpackIntOk:
    val: int
    next_pos: int

@dataclass(frozen=True)
class AcrH2__HpackIntErr:
    detail: str

AcrH2__HpackIntRes = AcrH2__HpackIntOk | AcrH2__HpackIntErr

# Result of decoding an HPACK string literal (value and next byte offset).
@dataclass(frozen=True)
class AcrH2__HpackStrOk:
    val: str
    next_pos: int

@dataclass(frozen=True)
class AcrH2__HpackStrErr:
    detail: str

AcrH2__HpackStrRes = AcrH2__HpackStrOk | AcrH2__HpackStrErr

# RFC 7541 HPACK dynamic table state (newest entry at head of entries list) with cached Huffman table.
@dataclass(frozen=True)
class AcrH2__HpackCtx:
    entries: list[tuple[str, str]]
    size: int
    max_size: int
    proto_max_size: int
    huff: AcrH2__H2HuffTable
    pending_upd: int

# Result of decoding an HPACK header block.
@dataclass(frozen=True)
class AcrH2__HpackOk:
    headers: list[tuple[str, str]]
    ctx: AcrH2__HpackCtx

@dataclass(frozen=True)
class AcrH2__HpackErr:
    detail: str

AcrH2__HpackDecodeRes = AcrH2__HpackOk | AcrH2__HpackErr

# Tagged union of values stored in HTTP/2 request and response maps.
@dataclass(frozen=True)
class AcrH2__H2VInt:
    v: int

@dataclass(frozen=True)
class AcrH2__H2VStr:
    v: str

@dataclass(frozen=True)
class AcrH2__H2VHdrs:
    v: dict[str, str]

AcrH2__H2Val = AcrH2__H2VInt | AcrH2__H2VStr | AcrH2__H2VHdrs

# HTTP/2 request map containing :method, :path, :scheme, :authority, :headers, :trailers, :body.
type AcrH2__H2ReqMap = dict[str, AcrH2__H2Val]

# HTTP/2 response map containing :status, :headers, :body.
type AcrH2__H2RespMap = dict[str, AcrH2__H2Val]

# Outcome of an HTTP/2 client request; trailers are kept apart from the initial response headers.
@dataclass(frozen=True)
class AcrH2__H2Ok:
    status: int
    headers: dict[str, str]
    body: str
    stream_id: int
    trailers: dict[str, str]

@dataclass(frozen=True)
class AcrH2__H2StreamReset:
    stream_id: int
    err_code: int

@dataclass(frozen=True)
class AcrH2__H2GoAwayErr:
    last_stream_id: int
    err_code: int
    debug: str

@dataclass(frozen=True)
class AcrH2__H2Err:
    detail: str

AcrH2__H2Result = AcrH2__H2Ok | AcrH2__H2StreamReset | AcrH2__H2GoAwayErr | AcrH2__H2Err

# Pending outbound DATA buffer for one stream awaiting connection or stream flow-control window.
@dataclass(frozen=True)
class AcrH2__H2PendingData:
    sid: int
    data: str
    off: int
    end_stream: bool

# Commands accepted by a connection's dedicated writer actor.
@dataclass(frozen=True)
class AcrH2__H2WSendRaw:
    wire: str

@dataclass(frozen=True)
class AcrH2__H2WSendCtl:
    wire: str

@dataclass(frozen=True)
class AcrH2__H2WOpenStream:
    sid: int

@dataclass(frozen=True)
class AcrH2__H2WSendReq:
    sid: int
    method: str
    path: str
    scheme: str
    authority: str
    headers: dict[str, str]
    body: str

@dataclass(frozen=True)
class AcrH2__H2WSendResp:
    sid: int
    status: int
    headers: dict[str, str]
    body: str

@dataclass(frozen=True)
class AcrH2__H2WWindowUpdate:
    sid: int
    inc: int

@dataclass(frozen=True)
class AcrH2__H2WPeerSettings:
    max_frame: int
    init_win: int
    hdr_tbl: int

@dataclass(frozen=True)
class AcrH2__H2WCancelStream:
    sid: int

@dataclass(frozen=True)
class AcrH2__H2WCancelAndReset:
    sid: int
    err_code: int

@dataclass(frozen=True)
class AcrH2__H2WResetIfOpen:
    sid: int
    err_code: int

@dataclass(frozen=True)
class AcrH2__H2WGoAway:
    last_sid: int
    err_code: int
    debug: str

@dataclass(frozen=True)
class AcrH2__H2WGoAwayAndClose:
    last_sid: int
    err_code: int
    debug: str
    reply_to: Pid[AcrH2__H2WriterAck] | None

@dataclass(frozen=True)
class AcrH2__H2WStop:
    reply_to: Pid[AcrH2__H2WriterAck] | None

AcrH2__H2WriterCmd = AcrH2__H2WSendRaw | AcrH2__H2WSendCtl | AcrH2__H2WOpenStream | AcrH2__H2WSendReq | AcrH2__H2WSendResp | AcrH2__H2WWindowUpdate | AcrH2__H2WPeerSettings | AcrH2__H2WCancelStream | AcrH2__H2WCancelAndReset | AcrH2__H2WResetIfOpen | AcrH2__H2WGoAway | AcrH2__H2WGoAwayAndClose | AcrH2__H2WStop

# Synchronous completion acknowledgement from the writer actor on shutdown.
@dataclass(frozen=True)
class AcrH2__H2WDone:
    from_: Pid[AcrH2__H2WriterCmd]

AcrH2__H2WriterAck = AcrH2__H2WDone

# Replies sent from the client coordinator actor to callers.
@dataclass(frozen=True)
class AcrH2__H2StreamStarted:
    from_: Pid[AcrH2__H2ClientCmd]
    sid: int

@dataclass(frozen=True)
class AcrH2__H2StreamDone:
    from_: Pid[AcrH2__H2ClientCmd]
    sid: int
    res: AcrH2__H2Result

@dataclass(frozen=True)
class AcrH2__H2PingStarted:
    from_: Pid[AcrH2__H2ClientCmd]
    token: int

@dataclass(frozen=True)
class AcrH2__H2PingAns:
    from_: Pid[AcrH2__H2ClientCmd]
    token: int
    opaque: str | None

@dataclass(frozen=True)
class AcrH2__H2ResetAns:
    from_: Pid[AcrH2__H2ClientCmd]
    ok: bool

@dataclass(frozen=True)
class AcrH2__H2CloseAns:
    from_: Pid[AcrH2__H2ClientCmd]
    ok: bool

AcrH2__H2ClientReply = AcrH2__H2StreamStarted | AcrH2__H2StreamDone | AcrH2__H2PingStarted | AcrH2__H2PingAns | AcrH2__H2ResetAns | AcrH2__H2CloseAns

# Commands, writer events, and incoming frame events handled by the client coordinator actor.
@dataclass(frozen=True)
class AcrH2__H2CliReq:
    reply_to: Pid[AcrH2__H2ClientReply]
    method: str
    path: str
    headers: dict[str, str]
    body: str

@dataclass(frozen=True)
class AcrH2__H2CliPing:
    reply_to: Pid[AcrH2__H2ClientReply]
    opaque8: str

@dataclass(frozen=True)
class AcrH2__H2CliPingCancel:
    token: int

@dataclass(frozen=True)
class AcrH2__H2CliReset:
    reply_to: Pid[AcrH2__H2ClientReply]
    sid: int
    err_code: int

@dataclass(frozen=True)
class AcrH2__H2CliCancel:
    sid: int

@dataclass(frozen=True)
class AcrH2__H2CliClose:
    reply_to: Pid[AcrH2__H2ClientReply]

@dataclass(frozen=True)
class AcrH2__H2CliWriterEv:
    sid: int
    kind: int

@dataclass(frozen=True)
class AcrH2__H2CliCtlAck:
    pass

@dataclass(frozen=True)
class AcrH2__H2CliInFrame:
    frame: AcrH2__H2Frame

@dataclass(frozen=True)
class AcrH2__H2CliInErr:
    code: int
    detail: str

@dataclass(frozen=True)
class AcrH2__H2CliInEof:
    pass

AcrH2__H2ClientCmd = AcrH2__H2CliReq | AcrH2__H2CliPing | AcrH2__H2CliPingCancel | AcrH2__H2CliReset | AcrH2__H2CliCancel | AcrH2__H2CliClose | AcrH2__H2CliWriterEv | AcrH2__H2CliCtlAck | AcrH2__H2CliInFrame | AcrH2__H2CliInErr | AcrH2__H2CliInEof

# Per-stream client receive assembly state (clen is -1 when no content-length was received).
@dataclass(frozen=True)
class AcrH2__H2CliStream:
    reply_to: Pid[AcrH2__H2ClientReply]
    method: str
    status: int
    headers: dict[str, str]
    body_chunks: list[str]
    recv_bytes: int
    clen: int
    recv_win: int
    recv_consumed: int
    headers_done: bool

# A client request with an assigned stream ID waiting for a peer MAX_CONCURRENT_STREAMS slot.
@dataclass(frozen=True)
class AcrH2__H2CliQueued:
    sid: int
    reply_to: Pid[AcrH2__H2ClientReply]
    method: str
    path: str
    headers: dict[str, str]
    body: str

# Outstanding client PING keyed by opaque payload; a nil reply-to marks a timed-out (stale) waiter.
@dataclass(frozen=True)
class AcrH2__H2PingWait:
    token: int
    reply_to: Pid[AcrH2__H2ClientReply] | None

# Complete client coordinator state threaded through its actor loop; ctl-pending counts control
# replies handed to the writer but not yet flushed, ctl-recv counts PING/SETTINGS frames received,
# and rd-consumed counts frames awaiting a reader credit refill.
@dataclass(frozen=True)
class AcrH2__H2CliState:
    writer: Pid[AcrH2__H2WriterCmd]
    reader: Pid[AcrH2__H2ReaderMsg]
    authority: str
    scheme: str
    next_sid: int
    last_sent: int
    hpack: AcrH2__HpackCtx
    streams: dict[int, AcrH2__H2CliStream]
    queue: list[AcrH2__H2CliQueued]
    pings: dict[str, AcrH2__H2PingWait]
    ping_seq: int
    cont_sid: int
    cont_chunks: list[str]
    cont_es: bool
    conn_win: int
    conn_consumed: int
    peer_init_win: int
    peer_max_frame: int
    peer_hdr_tbl: int
    peer_max_streams: int
    got_settings: bool
    goaway_recvd: bool
    max_body: int
    ctl_pending: int
    ctl_recv: int
    rd_consumed: int

# Handle to a multiplexed HTTP/2 client connection.
@dataclass(frozen=True)
class AcrH2__H2Client:
    coord: Pid[AcrH2__H2ClientCmd]
    authority: str
    scheme: str

# Handle to an in-flight asynchronous HTTP/2 client stream.
@dataclass(frozen=True)
class AcrH2__H2StreamHandle:
    stream_id: int
    coord: Pid[AcrH2__H2ClientCmd]

# Per-stream server receive assembly state (clen is -1 when no content-length was received).
@dataclass(frozen=True)
class AcrH2__H2SrvStream:
    method: str
    path: str
    scheme: str
    authority: str
    headers: dict[str, str]
    body_chunks: list[str]
    recv_bytes: int
    clen: int
    recv_win: int
    recv_consumed: int

# Incoming frame events, writer/handler lifecycle events, and control signals for a server connection.
@dataclass(frozen=True)
class AcrH2__H2SrvInFrame:
    frame: AcrH2__H2Frame

@dataclass(frozen=True)
class AcrH2__H2SrvInErr:
    code: int
    detail: str

@dataclass(frozen=True)
class AcrH2__H2SrvInEof:
    pass

@dataclass(frozen=True)
class AcrH2__H2SrvWriterEv:
    sid: int
    kind: int

@dataclass(frozen=True)
class AcrH2__H2SrvCtlAck:
    pass

@dataclass(frozen=True)
class AcrH2__H2SrvHandlerDone:
    sid: int

@dataclass(frozen=True)
class AcrH2__H2SrvStopConn:
    pass

AcrH2__H2SrvCoordMsg = AcrH2__H2SrvInFrame | AcrH2__H2SrvInErr | AcrH2__H2SrvInEof | AcrH2__H2SrvWriterEv | AcrH2__H2SrvCtlAck | AcrH2__H2SrvHandlerDone | AcrH2__H2SrvStopConn

# Receive credit a coordinator grants its frame reader actor, bounding frames in flight between them
# so a flood cannot grow the coordinator mailbox without limit.
@dataclass(frozen=True)
class AcrH2__H2RdCredit:
    n: int

@dataclass(frozen=True)
class AcrH2__H2RdStop:
    pass

AcrH2__H2ReaderMsg = AcrH2__H2RdCredit | AcrH2__H2RdStop

# Complete server connection coordinator state; active maps a stream ID to a bit set
# (1 = stream open until its response ends or it is reset, 2 = handler still running). buffered is
# the total request-body bytes held across live streams (bounded by buf-max), ctl-pending counts
# control replies handed to the writer but not yet flushed, ctl-recv counts PING/SETTINGS frames
# received on this connection, and rd-consumed counts frames awaiting a reader credit refill.
@dataclass(frozen=True)
class AcrH2__H2SrvState:
    writer: Pid[AcrH2__H2WriterCmd]
    reader: Pid[AcrH2__H2ReaderMsg]
    hpack: AcrH2__HpackCtx
    streams: dict[int, AcrH2__H2SrvStream]
    active: dict[int, int]
    cont_sid: int
    cont_chunks: list[str]
    cont_es: bool
    conn_win: int
    conn_consumed: int
    last_sid: int
    peer_init_win: int
    peer_max_frame: int
    peer_hdr_tbl: int
    got_settings: bool
    max_body: int
    max_streams: int
    buffered: int
    buf_max: int
    ctl_pending: int
    ctl_recv: int
    rd_consumed: int

# Signal from a handler actor to its watcher that the response was handed to the writer.
@dataclass(frozen=True)
class AcrH2__H2HandlerFin:
    pass

AcrH2__H2HandlerWatchMsg = AcrH2__H2HandlerFin

# Messages handled by the server manager / connection tracker actor.
@dataclass(frozen=True)
class AcrH2__H2MgrAccept:
    cfd: int

@dataclass(frozen=True)
class AcrH2__H2MgrAccepterDone:
    pass

@dataclass(frozen=True)
class AcrH2__H2MgrConnDone:
    cpid: Pid[AcrH2__H2SrvCoordMsg]

@dataclass(frozen=True)
class AcrH2__H2MgrStop:
    reply_to: Pid[AcrH2__H2SrvMgrReply]

AcrH2__H2SrvMgrMsg = AcrH2__H2MgrAccept | AcrH2__H2MgrAccepterDone | AcrH2__H2MgrConnDone | AcrH2__H2MgrStop

# Reply from the server manager confirming shutdown.
@dataclass(frozen=True)
class AcrH2__H2MgrStopped:
    from_: Pid[AcrH2__H2SrvMgrMsg]

AcrH2__H2SrvMgrReply = AcrH2__H2MgrStopped

# Running multiplexed HTTP/2 server handle.
@dataclass(frozen=True)
class AcrH2__H2Server:
    lfd: int
    port: int
    mgr: Pid[AcrH2__H2SrvMgrMsg]

# Stop request for the server accept loop actor.
@dataclass(frozen=True)
class AcrH2__H2AcceptStop:
    pass

AcrH2__H2AcceptMsg = AcrH2__H2AcceptStop

# Result of reading exact byte count from a transport with leftover buffer.
@dataclass(frozen=True)
class AcrH2__H2ExactOk:
    data: str
    rest: str

@dataclass(frozen=True)
class AcrH2__H2ExactEof:
    pass

AcrH2__H2ExactRes = AcrH2__H2ExactOk | AcrH2__H2ExactEof

# Validated RFC 9113 header block: err is "" when well-formed, status is -1 when absent,
# and clen is the declared content-length or -1.
@dataclass(frozen=True)
class AcrH2__H2ParsedHeaders:
    err: str
    method: str
    path: str
    scheme: str
    authority: str
    status: int
    headers: dict[str, str]
    clen: int

# Parsed SETTINGS frame values threaded across updates.
@dataclass(frozen=True)
class AcrH2__H2SettingsVals:
    ok: bool
    err_code: int
    hdr_tbl: int
    init_win: int
    max_frame: int
    max_streams: int

# Writer actor state: open-stream send windows (swins doubles as the set of streams the writer
# may still send on), pending DATA, and the coordinator to notify when a stream ends or resets.
@dataclass(frozen=True)
class AcrH2__H2WState:
    tr: AcrH2__H2Transport
    hpack: AcrH2__HpackCtx
    conn_win: int
    peer_init_win: int
    max_frame: int
    swins: dict[int, int]
    pending: list[AcrH2__H2PendingData]
    closed: bool
    srv_owner: Pid[AcrH2__H2SrvCoordMsg] | None
    cli_owner: Pid[AcrH2__H2ClientCmd] | None

# Precomputed RFC 7541 Appendix B Huffman encode/decode tables.
@dataclass(frozen=True)
class AcrH2__H2HuffTable:
    codes: list[int]
    lens: list[int]
    trie_left: list[int]
    trie_right: list[int]
    trie_sym: list[int]

# State threaded while inserting symbols into the Huffman binary decode trie.
@dataclass(frozen=True)
class AcrH2__HuffTrieAcc:
    left: list[int]
    right: list[int]
    syms: list[int]
    alloc: int

# Result of flushing complete bytes from the Huffman bit accumulator.
@dataclass(frozen=True)
class AcrH2__HuffFlushRes:
    acc: int
    nbits: int
    out: list[str]

# Result of decoding 8 bits of one Huffman input octet.
@dataclass(frozen=True)
class AcrH2__HuffDecStep:
    ok: bool
    node: int
    bits_in_sym: int
    all_ones: bool
    out: list[str]
    count: int

# Result of one round-robin pass draining pending outbound DATA frames.
@dataclass(frozen=True)
class AcrH2__DrainPassRes:
    ws: AcrH2__H2WState
    progressed: bool

# Result of reading one full validated frame from a transport.
@dataclass(frozen=True)
class AcrH2__ReadFrameRes:
    tag: str
    frame: AcrH2__H2Frame | None
    err_code: int
    err_detail: str
    rest: str

# Return the 24-byte RFC 9113 client connection preface.
def acr_h2__acr_h2_preface() -> str:
    return "PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n"

# Encode an unsigned 16-bit integer as 2 big-endian bytes.
# local
def acr_h2__u16_be(v: int) -> str:
    return bytes_concat([bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255))])

# Encode an unsigned 24-bit integer as 3 big-endian bytes.
# local
def acr_h2__u24_be(v: int) -> str:
    return bytes_concat([bytes_byte(((v >> 16) & 255)), bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255))])

# Encode an unsigned 32-bit integer as 4 big-endian bytes.
# local
def acr_h2__u32_be(v: int) -> str:
    return bytes_concat(
        [
            bytes_byte(((v >> 24) & 255)),
            bytes_byte(((v >> 16) & 255)),
            bytes_byte(((v >> 8) & 255)),
            bytes_byte((v & 255))
        ]
    )

# Read an unsigned 16-bit big-endian integer from s at offset off.
# local
def acr_h2__read_u16_be(s: str, off: int) -> int:
    return (al_wrap((al_at(s, off) << 8)) | al_at(s, al_wrap((off + 1))))

# Read an unsigned 24-bit big-endian integer from s at offset off.
# local
def acr_h2__read_u24_be(s: str, off: int) -> int:
    return (al_wrap((al_at(s, off) << 16)) | (al_wrap((al_at(s, al_wrap((off + 1))) << 8)) | al_at(s, al_wrap((off + 2)))))

# Read an unsigned 32-bit big-endian integer from s at offset off.
# local
def acr_h2__read_u32_be(s: str, off: int) -> int:
    return (al_wrap((al_at(s, off) << 24)) | (al_wrap((al_at(s, al_wrap((off + 1))) << 16)) | (al_wrap((al_at(s, al_wrap((off + 2))) << 8)) | al_at(s, al_wrap((off + 3))))))

# Read a 31-bit big-endian integer (masking the reserved MSB) from s at offset off.
# local
def acr_h2__read_u31_be(s: str, off: int) -> int:
    return (acr_h2__read_u32_be(s, off) & 2147483647)

# Parse a non-negative ASCII decimal integer string, returning -1 on invalid input.
# local
def acr_h2__parse_dec_loop(s: str, i: int, n: int, acc: int) -> int:
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        if ((c < 48) or (c > 57)):
            return -1
        else:
            return acr_h2__parse_dec_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))

# Parse a non-empty ASCII decimal string into an integer, or -1 if malformed.
# local
def acr_h2__parse_dec(s: str) -> int:
    n = al_len(s)
    if ((n <= 0) or (n > 12)):
        return -1
    else:
        return acr_h2__parse_dec_loop(s, 0, n, 0)

# Return the smaller of two fixnums.
# local
def acr_h2__fx_min(a: int, b: int) -> int:
    if (a < b):
        return a
    else:
        return b

# Return the larger of two fixnums.
# local
def acr_h2__fx_max(a: int, b: int) -> int:
    if (a > b):
        return a
    else:
        return b

# Encode one RFC 9113 frame with 9-byte header (24-bit len, 8-bit type, 8-bit flags, 31-bit stream ID).
def acr_h2__acr_h2_encode_frame(ftype: int, flags: int, stream_id: int, payload: str) -> str:
    plen = al_len(payload)
    sid = (stream_id & 2147483647)
    return bytes_concat(
        [
            acr_h2__u24_be(plen),
            bytes_byte((ftype & 255)),
            bytes_byte((flags & 255)),
            acr_h2__u32_be(sid),
            payload
        ]
    )

# Validate padding length inside a PADDED DATA or HEADERS payload, returning t if valid.
# local
def acr_h2__validate_padded_payload(ftype: int, flags: int, payload: str) -> bool:
    plen = al_len(payload)
    is_padded = al_bool((not al_num_eq((flags & 8), 0)))
    is_prio = (al_bool(al_num_eq(ftype, 1)) and al_bool((not al_num_eq((flags & 32), 0))))
    prio_bytes = (5 if al_truthy(is_prio) else 0)
    if (not al_truthy(is_padded)):
        return al_bool((plen >= prio_bytes))
    elif (plen < al_wrap((1 + prio_bytes))):
        return None
    else:
        pad_len = al_at(payload, 0)
        return al_bool((al_wrap((1 + al_wrap((prio_bytes + pad_len)))) <= plen))

# Validate RFC 9113 stream ID, length, and flag constraints for one decoded frame.
# local
def acr_h2__validate_h2_frame(frame: AcrH2__H2Frame) -> tuple[int, str] | None:
    ftype = acr_h2__h2frame_ftype(frame)
    flags = acr_h2__h2frame_flags(frame)
    sid = acr_h2__h2frame_stream_id(frame)
    payload = acr_h2__h2frame_payload(frame)
    plen = al_len(acr_h2__h2frame_payload(frame))
    if al_num_eq(ftype, 0):
        if al_num_eq(sid, 0):
            return cons(1, "DATA frame on stream 0")
        elif (not al_truthy(acr_h2__validate_padded_payload(0, flags, payload))):
            return cons(1, "DATA pad length exceeds payload")
        else:
            return None
    elif al_num_eq(ftype, 1):
        if al_num_eq(sid, 0):
            return cons(1, "HEADERS frame on stream 0")
        elif (not al_truthy(acr_h2__validate_padded_payload(1, flags, payload))):
            return cons(1, "HEADERS pad/priority exceeds payload")
        else:
            return None
    elif al_num_eq(ftype, 2):
        if al_num_eq(sid, 0):
            return cons(1, "PRIORITY frame on stream 0")
        elif (not al_num_eq(plen, 5)):
            return cons(6, "PRIORITY frame length must be 5")
        else:
            return None
    elif al_num_eq(ftype, 3):
        if al_num_eq(sid, 0):
            return cons(1, "RST_STREAM frame on stream 0")
        elif (not al_num_eq(plen, 4)):
            return cons(6, "RST_STREAM frame length must be 4")
        else:
            return None
    elif al_num_eq(ftype, 4):
        ack = al_bool((not al_num_eq((flags & 1), 0)))
        if (not al_num_eq(sid, 0)):
            return cons(1, "SETTINGS frame on non-zero stream")
        elif (al_truthy(ack) and (not al_num_eq(plen, 0))):
            return cons(6, "SETTINGS ACK must have zero length")
        elif (not al_num_eq((plen % 6), 0)):
            return cons(6, "SETTINGS length must be a multiple of 6")
        else:
            return None
    elif al_num_eq(ftype, 5):
        if al_num_eq(sid, 0):
            return cons(1, "PUSH_PROMISE frame on stream 0")
        else:
            return None
    elif al_num_eq(ftype, 6):
        if (not al_num_eq(sid, 0)):
            return cons(1, "PING frame on non-zero stream")
        elif (not al_num_eq(plen, 8)):
            return cons(6, "PING frame length must be 8")
        else:
            return None
    elif al_num_eq(ftype, 7):
        if (not al_num_eq(sid, 0)):
            return cons(1, "GOAWAY frame on non-zero stream")
        elif (plen < 8):
            return cons(6, "GOAWAY frame length must be >= 8")
        else:
            return None
    elif al_num_eq(ftype, 8):
        if (not al_num_eq(plen, 4)):
            return cons(6, "WINDOW_UPDATE frame length must be 4")
        elif al_num_eq(acr_h2__read_u31_be(payload, 0), 0):
            return cons(1, "WINDOW_UPDATE increment must be > 0")
        else:
            return None
    elif al_num_eq(ftype, 9):
        if al_num_eq(sid, 0):
            return cons(1, "CONTINUATION frame on stream 0")
        else:
            return None
    else:
        return None

# Decode and validate one RFC 9113 frame from buf, enforcing max-frame-size.
def acr_h2__acr_h2_decode_frame(buf: str, max_frame_size: int) -> AcrH2__H2FrameDecodeRes:
    blen = al_len(buf)
    if (blen < 9):
        return AcrH2__H2FrameNeedMore()
    else:
        plen = acr_h2__read_u24_be(buf, 0)
        ftype = al_at(buf, 3)
        flags = al_at(buf, 4)
        sid = acr_h2__read_u31_be(buf, 5)
        if (plen > max_frame_size):
            return AcrH2__H2FrameErr(6, "frame length exceeds SETTINGS_MAX_FRAME_SIZE")
        elif (blen < al_wrap((9 + plen))):
            return AcrH2__H2FrameNeedMore()
        else:
            payload = al_sub(buf, 9, al_wrap((9 + plen)))
            rest = ("" if al_num_eq(blen, al_wrap((9 + plen))) else al_sub(buf, al_wrap((9 + plen)), blen))
            frame = acr_h2__make_h2frame(ftype, flags, sid, payload)
            verr = acr_h2__validate_h2_frame(frame)
            if (verr is None):
                return AcrH2__H2FrameOk(frame, rest)
            else:
                return AcrH2__H2FrameErr(head(verr), tail(verr))

# Encode a list of (id . value) settings pairs into a SETTINGS frame payload.
# local
def acr_h2__encode_settings_loop(pairs: list[tuple[int, int]], acc: list[str]) -> str:
    if (pairs is None):
        return bytes_concat(reverse(acc))
    else:
        p = head(pairs)
        chunk = (acr_h2__u16_be(head(p)) + acr_h2__u32_be(tail(p)))
        return acr_h2__encode_settings_loop(tail(pairs), cons(chunk, acc))

# Build a SETTINGS frame from a list of (setting-id . value) pairs.
def acr_h2__acr_h2_frame_settings(pairs: list[tuple[int, int]]) -> str:
    return acr_h2__acr_h2_encode_frame(4, 0, 0, acr_h2__encode_settings_loop(pairs, None))

# Build an empty SETTINGS ACK frame.
def acr_h2__acr_h2_frame_settings_ack() -> str:
    return acr_h2__acr_h2_encode_frame(4, 1, 0, "")

# Build a PING (ack=nil) or PING ACK (ack=t) frame with an 8-byte opaque payload.
def acr_h2__acr_h2_frame_ping(opaque8: str, ack: bool) -> str:
    n = al_len(opaque8)
    p8 = (opaque8 if al_num_eq(n, 8) else (al_sub(opaque8, 0, 8) if (n > 8) else (opaque8 + al_sub("x00x00x00x00x00x00x00x00", 0, al_wrap((8 - n))))))
    return acr_h2__acr_h2_encode_frame(6, (1 if al_truthy(ack) else 0), 0, p8)

# Build a GOAWAY frame carrying last-stream-id, error-code, and optional debug bytes.
def acr_h2__acr_h2_frame_goaway(last_sid: int, err_code: int, debug: str) -> str:
    payload = (acr_h2__u32_be((last_sid & 2147483647)) + acr_h2__u32_be(err_code) + debug)
    return acr_h2__acr_h2_encode_frame(7, 0, 0, payload)

# Build a RST_STREAM frame for stream-id with a 32-bit error code.
def acr_h2__acr_h2_frame_rst_stream(sid: int, err_code: int) -> str:
    return acr_h2__acr_h2_encode_frame(3, 0, sid, acr_h2__u32_be(err_code))

# Build a WINDOW_UPDATE frame for stream-id (0 for connection) with a 31-bit increment.
def acr_h2__acr_h2_frame_window_update(sid: int, inc: int) -> str:
    return acr_h2__acr_h2_encode_frame(8, 0, sid, acr_h2__u32_be((inc & 2147483647)))

# Strip optional PADDED bytes from a validated DATA frame payload.
# local
def acr_h2__strip_data_padding(flags: int, payload: str) -> str:
    if al_num_eq((flags & 8), 0):
        return payload
    else:
        pad_len = al_at(payload, 0)
        plen = al_len(payload)
        return al_sub(payload, 1, al_wrap((plen - pad_len)))

# Strip optional PADDED and PRIORITY fields from a validated HEADERS frame payload.
# local
def acr_h2__strip_headers_envelope(flags: int, payload: str) -> str:
    is_padded = al_bool((not al_num_eq((flags & 8), 0)))
    is_prio = al_bool((not al_num_eq((flags & 32), 0)))
    pad_len = (al_at(payload, 0) if al_truthy(is_padded) else 0)
    start = al_wrap(((1 if al_truthy(is_padded) else 0) + (5 if al_truthy(is_prio) else 0)))
    end = al_wrap((al_len(payload) - pad_len))
    return al_sub(payload, start, end)

# Parse and validate a SETTINGS payload into H2SettingsVals (RFC 9113 Section 6.5.2).
# local
def acr_h2__parse_settings_loop(payload: str, off: int, plen: int, st: AcrH2__H2SettingsVals) -> AcrH2__H2SettingsVals:
    if (off >= plen):
        return st
    else:
        id = acr_h2__read_u16_be(payload, off)
        val = acr_h2__read_u32_be(payload, al_wrap((off + 2)))
        next = al_wrap((off + 6))
        if al_num_eq(id, 1):
            return acr_h2__parse_settings_loop(payload, next, plen, acr_h2__h2settingsvals_with_hdr_tbl(st, val))
        elif al_num_eq(id, 2):
            if (al_num_eq(val, 0) or al_num_eq(val, 1)):
                return acr_h2__parse_settings_loop(payload, next, plen, st)
            else:
                return acr_h2__make_h2settingsvals(None, 1, 0, 0, 0, 0)
        elif al_num_eq(id, 3):
            return acr_h2__parse_settings_loop(payload, next, plen, acr_h2__h2settingsvals_with_max_streams(st, val))
        elif al_num_eq(id, 4):
            if (val > 2147483647):
                return acr_h2__make_h2settingsvals(None, 3, 0, 0, 0, 0)
            else:
                return acr_h2__parse_settings_loop(payload, next, plen, acr_h2__h2settingsvals_with_init_win(st, val))
        elif al_num_eq(id, 5):
            if ((val < 16384) or (val > 16777215)):
                return acr_h2__make_h2settingsvals(None, 1, 0, 0, 0, 0)
            else:
                return acr_h2__parse_settings_loop(payload, next, plen, acr_h2__h2settingsvals_with_max_frame(st, val))
        else:
            return acr_h2__parse_settings_loop(payload, next, plen, st)

# Encode continuation octets of a multi-byte HPACK integer after the prefix byte.
# local
def acr_h2__hpack_int_cont_loop(rem: int, acc: list[str]) -> str:
    if (rem < 128):
        return bytes_concat(reverse(cons(bytes_byte(rem), acc)))
    else:
        return acr_h2__hpack_int_cont_loop((rem >> 7), cons(bytes_byte(((rem & 127) | 128)), acc))

# Encode non-negative integer val using RFC 7541 N-bit prefix coding ORed with prefix-bits.
def acr_h2__acr_h2_hpack_int_encode(val: int, prefix_bits: int, n: int) -> str:
    max_p = al_wrap((al_wrap((1 << (n & 63))) - 1))
    if (val < max_p):
        return bytes_byte((prefix_bits | val))
    else:
        return acr_h2__hpack_int_cont_loop(al_wrap((val - max_p)), [bytes_byte((prefix_bits | max_p))])

# Decode continuation octets of a multi-byte HPACK integer with 31-bit overflow protection.
# local
def acr_h2__hpack_int_dec_loop(s: str, pos: int, end: int, acc: int, shift: int) -> AcrH2__HpackIntRes:
    if (pos >= end):
        return AcrH2__HpackIntErr("truncated HPACK integer")
    else:
        b = al_at(s, pos)
        low7 = (b & 127)
        if ((shift > 28) or (al_num_eq(shift, 28) and (low7 > 7))):
            return AcrH2__HpackIntErr("HPACK integer overflow")
        else:
            nacc = al_wrap((acc + al_wrap((low7 << (shift & 63)))))
            if (nacc > 2147483647):
                return AcrH2__HpackIntErr("HPACK integer exceeds 31-bit limit")
            elif al_num_eq((b & 128), 0):
                return AcrH2__HpackIntOk(nacc, al_wrap((pos + 1)))
            else:
                return acr_h2__hpack_int_dec_loop(s, al_wrap((pos + 1)), end, nacc, al_wrap((shift + 7)))

# Decode an RFC 7541 N-bit prefix-coded integer from s starting at pos.
def acr_h2__acr_h2_hpack_int_decode(s: str, pos: int, n: int) -> AcrH2__HpackIntRes:
    end = al_len(s)
    if (pos >= end):
        return AcrH2__HpackIntErr("empty input for HPACK integer")
    else:
        max_p = al_wrap((al_wrap((1 << (n & 63))) - 1))
        val = (al_at(s, pos) & max_p)
        if (val < max_p):
            return AcrH2__HpackIntOk(val, al_wrap((pos + 1)))
        else:
            return acr_h2__hpack_int_dec_loop(s, al_wrap((pos + 1)), end, val, 0)

# Return the 257-element RFC 7541 Appendix B Huffman code bit-length vector (0..255 + EOS=256).
# local
def acr_h2__huff_bitlens_vec() -> list[int]:
    return [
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
        30
    ]

# Count how many Huffman symbols have each bit length 1..30.
# local
def acr_h2__huff_count_lens(lens: list[int], i: int, counts: list[int]) -> list[int]:
    if (i >= 257):
        return counts
    else:
        bl = al_at(lens, i)
        c1 = i64_vec_set(counts, bl, al_wrap((al_vec_ref(counts, bl) + 1)))
        return acr_h2__huff_count_lens(lens, al_wrap((i + 1)), c1)

# Compute the starting canonical Huffman code for each bit length 1..30.
# local
def acr_h2__huff_next_codes(counts: list[int], bl: int, code: int, next_c: list[int]) -> list[int]:
    if (bl > 30):
        return next_c
    else:
        nc = al_wrap((al_wrap((code + al_vec_ref(counts, al_wrap((bl - 1))))) << 1))
        next_c1 = i64_vec_set(next_c, bl, nc)
        return acr_h2__huff_next_codes(counts, al_wrap((bl + 1)), nc, next_c1)

# Assign canonical Huffman codewords for symbols 0..256 in ascending symbol order.
# local
def acr_h2__huff_assign_codes(lens: list[int], next_c: list[int], i: int, codes: list[int]) -> list[int]:
    if (i >= 257):
        return codes
    else:
        bl = al_at(lens, i)
        c = al_vec_ref(next_c, bl)
        codes1 = i64_vec_set(codes, i, c)
        next_c1 = i64_vec_set(next_c, bl, al_wrap((c + 1)))
        return acr_h2__huff_assign_codes(lens, next_c1, al_wrap((i + 1)), codes1)

# Insert one Huffman symbol codeword into the binary decode trie, returning updated HuffTrieAcc.
# local
def acr_h2__huff_trie_insert_bits(left: list[int], right: list[int], syms: list[int], node: int, code: int, bit_idx: int, sym_2: int, alloc: int) -> AcrH2__HuffTrieAcc:
    if (bit_idx < 0):
        return acr_h2__make_hufftrieacc(left, right, i64_vec_set(syms, node, sym_2), alloc)
    else:
        b = ((code >> (bit_idx & 63)) & 1)
        child = (al_vec_ref(left, node) if al_num_eq(b, 0) else al_vec_ref(right, node))
        if (child >= 0):
            return acr_h2__huff_trie_insert_bits(left, right, syms, child, code, al_wrap((bit_idx - 1)), sym_2, alloc)
        else:
            nn = alloc
            if al_num_eq(b, 0):
                return acr_h2__huff_trie_insert_bits(i64_vec_set(left, node, nn), right, syms, nn, code, al_wrap((bit_idx - 1)), sym_2, al_wrap((alloc + 1)))
            else:
                return acr_h2__huff_trie_insert_bits(left, i64_vec_set(right, node, nn), syms, nn, code, al_wrap((bit_idx - 1)), sym_2, al_wrap((alloc + 1)))

# Populate the Huffman decode trie for all 257 symbols (0..255 + EOS=256).
# local
def acr_h2__huff_trie_build(codes: list[int], lens: list[int], left: list[int], right: list[int], syms: list[int], i: int, alloc: int) -> AcrH2__HuffTrieAcc:
    if (i >= 257):
        return acr_h2__make_hufftrieacc(left, right, syms, alloc)
    else:
        acc1 = acr_h2__huff_trie_insert_bits(left, right, syms, 0, al_vec_ref(codes, i), al_wrap((al_at(lens, i) - 1)), i, alloc)
        return acr_h2__huff_trie_build(codes, lens, acr_h2__hufftrieacc_left(acc1), acr_h2__hufftrieacc_right(acc1), acr_h2__hufftrieacc_syms(acc1), al_wrap((i + 1)), acr_h2__hufftrieacc_alloc(acc1))

# Construct the complete RFC 7541 Appendix B Huffman encode and decode tables.
# local
def acr_h2__build_huff_table() -> AcrH2__H2HuffTable:
    lens = acr_h2__huff_bitlens_vec()
    counts = acr_h2__huff_count_lens(lens, 0, ([0] * 32))
    next_c = acr_h2__huff_next_codes(counts, 1, 0, ([0] * 32))
    codes = acr_h2__huff_assign_codes(lens, next_c, 0, ([0] * 257))
    tacc = acr_h2__huff_trie_build(codes, lens, ([-1] * 520), ([-1] * 520), ([-1] * 520), 0, 1)
    return acr_h2__make_h2hufftable(
        codes,
        lens,
        acr_h2__hufftrieacc_left(tacc),
        acr_h2__hufftrieacc_right(tacc),
        acr_h2__hufftrieacc_syms(tacc)
    )

# Flush all complete 8-bit octets from bit accumulator acc (nbits high-to-low) into out.
# local
def acr_h2__huff_flush_bytes(acc: int, nbits: int, out: list[str]) -> AcrH2__HuffFlushRes:
    if (nbits < 8):
        return acr_h2__make_huffflushres(acc, nbits, out)
    else:
        rem = al_wrap((nbits - 8))
        oct = ((acc >> (rem & 63)) & 255)
        mask = al_wrap((al_wrap((1 << (rem & 63))) - 1))
        return acr_h2__huff_flush_bytes((acc & mask), rem, cons(bytes_byte(oct), out))

# Encode bytes s[i..n) using the RFC 7541 Huffman table, padding final partial octet with 1-bits.
# local
def acr_h2__huff_encode_loop(s: str, i: int, n: int, codes: list[int], lens: list[int], acc: int, nbits: int, out: list[str]) -> str:
    if (i >= n):
        if al_num_eq(nbits, 0):
            return bytes_concat(reverse(out))
        else:
            pad = al_wrap((8 - nbits))
            final_oct = (al_wrap((acc << (pad & 63))) | al_wrap((al_wrap((1 << (pad & 63))) - 1)))
            return bytes_concat(reverse(cons(bytes_byte(final_oct), out)))
    else:
        b = al_at(s, i)
        c = al_vec_ref(codes, b)
        bl = al_at(lens, b)
        acc1 = (al_wrap((acc << (bl & 63))) | c)
        nb1 = al_wrap((nbits + bl))
        fl = acr_h2__huff_flush_bytes(acc1, nb1, out)
        return acr_h2__huff_encode_loop(s, al_wrap((i + 1)), n, codes, lens, acr_h2__huffflushres_acc(fl), acr_h2__huffflushres_nbits(fl), acr_h2__huffflushres_out(fl))

# Encode s using a prebuilt RFC 7541 Appendix B Huffman table.
# local
def acr_h2__huff_encode_with_table(ht: AcrH2__H2HuffTable, s: str) -> str:
    return acr_h2__huff_encode_loop(s, 0, al_len(s), acr_h2__h2hufftable_codes(ht), acr_h2__h2hufftable_lens(ht), 0, 0, None)

# Encode s using RFC 7541 Appendix B Huffman coding.
def acr_h2__acr_h2_huffman_encode(s: str) -> str:
    return acr_h2__huff_encode_with_table(acr_h2__build_huff_table(), s)

# Decode 8 bits of one input octet through the Huffman trie, enforcing EOS rejection and failing
# as soon as more than limit symbols have been emitted (count tracks the symbols emitted so far).
# local
def acr_h2__huff_dec_byte_bits(oct: int, bit_idx: int, node: int, bits_in_sym: int, all_ones: bool, left: list[int], right: list[int], syms: list[int], out: list[str], count: int, limit: int) -> AcrH2__HuffDecStep:
    if (bit_idx < 0):
        return acr_h2__make_huffdecstep(True, node, bits_in_sym, all_ones, out, count)
    else:
        b = ((oct >> (bit_idx & 63)) & 1)
        next = (al_vec_ref(left, node) if al_num_eq(b, 0) else al_vec_ref(right, node))
        if (next < 0):
            return acr_h2__make_huffdecstep(None, 0, 0, None, None, 0)
        else:
            sym_2 = al_vec_ref(syms, next)
            ao1 = (al_bool(al_num_eq(b, 1)) if al_truthy(all_ones) else None)
            if al_num_eq(sym_2, 256):
                return acr_h2__make_huffdecstep(None, 0, 0, None, None, 0)
            elif (sym_2 >= 0):
                if (count >= limit):
                    return acr_h2__make_huffdecstep(None, 0, 0, None, None, -1)
                else:
                    return acr_h2__huff_dec_byte_bits(oct, al_wrap((bit_idx - 1)), 0, 0, True, left, right, syms, cons(bytes_byte(sym_2), out), al_wrap((count + 1)), limit)
            else:
                return acr_h2__huff_dec_byte_bits(oct, al_wrap((bit_idx - 1)), next, al_wrap((bits_in_sym + 1)), ao1, left, right, syms, out, count, limit)

# Decode Huffman-coded bytes s[i..n), validating padding <= 7 bits and all padding bits == 1.
# Fails with the header-list error once the output would exceed limit bytes (checked per symbol,
# so an oversized literal is never fully decoded) and with a Huffman error on bad codes or padding.
# local
def acr_h2__huff_decode_loop(s: str, i: int, n: int, node: int, bits_in_sym: int, all_ones: bool, left: list[int], right: list[int], syms: list[int], out: list[str], count: int, limit: int) -> AcrH2__HpackStrRes:
    if (i >= n):
        if ((bits_in_sym <= 7) and (al_num_eq(bits_in_sym, 0) or al_truthy(all_ones))):
            return AcrH2__HpackStrOk(bytes_concat(reverse(out)), n)
        else:
            return AcrH2__HpackStrErr("invalid HPACK Huffman string")
    else:
        st = acr_h2__huff_dec_byte_bits(al_at(s, i), 7, node, bits_in_sym, all_ones, left, right, syms, out, count, limit)
        if al_truthy(acr_h2__huffdecstep_ok(st)):
            return acr_h2__huff_decode_loop(s, al_wrap((i + 1)), n, acr_h2__huffdecstep_node(st), acr_h2__huffdecstep_bits_in_sym(st), acr_h2__huffdecstep_all_ones(st), left, right, syms, acr_h2__huffdecstep_out(st), acr_h2__huffdecstep_count(st), limit)
        elif (acr_h2__huffdecstep_count(st) < 0):
            return AcrH2__HpackStrErr(acr_h2__hpack_list_err())
        else:
            return AcrH2__HpackStrErr("invalid HPACK Huffman string")

# Decode directly from a checked input range, allowing at most limit decoded bytes.
# local
def acr_h2__huff_decode_bounded(ht: AcrH2__H2HuffTable, s: str, start: int, end: int, limit: int) -> AcrH2__HpackStrRes:
    return acr_h2__huff_decode_loop(s, start, end, 0, 0, True, acr_h2__h2hufftable_trie_left(ht), acr_h2__h2hufftable_trie_right(ht), acr_h2__h2hufftable_trie_sym(ht), None, 0, limit)

# Decode a Huffman-encoded string using a prebuilt RFC 7541 Appendix B Huffman table.
# local
def acr_h2__huff_decode_with_table(ht: AcrH2__H2HuffTable, s: str) -> str | None:
    match acr_h2__huff_decode_bounded(ht, s, 0, al_len(s), al_wrap((al_len(s) * 2))):
        case AcrH2__HpackStrOk(v, np):
            return v
        case AcrH2__HpackStrErr(detail):
            return None

# Decode an RFC 7541 Appendix B Huffman-encoded byte string, returning nil on invalid code or padding.
def acr_h2__acr_h2_huffman_decode(s: str) -> str | None:
    return acr_h2__huff_decode_with_table(acr_h2__build_huff_table(), s)

# Look up 1-based index idx (1..61) in the RFC 7541 Appendix A static table.
# local
def acr_h2__hpack_static_get(idx: int) -> tuple[str, str] | None:
    if al_num_eq(idx, 1):
        return cons(":authority", "")
    elif al_num_eq(idx, 2):
        return cons(":method", "GET")
    elif al_num_eq(idx, 3):
        return cons(":method", "POST")
    elif al_num_eq(idx, 4):
        return cons(":path", "/")
    elif al_num_eq(idx, 5):
        return cons(":path", "/index.html")
    elif al_num_eq(idx, 6):
        return cons(":scheme", "http")
    elif al_num_eq(idx, 7):
        return cons(":scheme", "https")
    elif al_num_eq(idx, 8):
        return cons(":status", "200")
    elif al_num_eq(idx, 9):
        return cons(":status", "204")
    elif al_num_eq(idx, 10):
        return cons(":status", "206")
    elif al_num_eq(idx, 11):
        return cons(":status", "304")
    elif al_num_eq(idx, 12):
        return cons(":status", "400")
    elif al_num_eq(idx, 13):
        return cons(":status", "404")
    elif al_num_eq(idx, 14):
        return cons(":status", "500")
    elif al_num_eq(idx, 15):
        return cons("accept-charset", "")
    elif al_num_eq(idx, 16):
        return cons("accept-encoding", "gzip, deflate")
    elif al_num_eq(idx, 17):
        return cons("accept-language", "")
    elif al_num_eq(idx, 18):
        return cons("accept-ranges", "")
    elif al_num_eq(idx, 19):
        return cons("accept", "")
    elif al_num_eq(idx, 20):
        return cons("access-control-allow-origin", "")
    elif al_num_eq(idx, 21):
        return cons("age", "")
    elif al_num_eq(idx, 22):
        return cons("allow", "")
    elif al_num_eq(idx, 23):
        return cons("authorization", "")
    elif al_num_eq(idx, 24):
        return cons("cache-control", "")
    elif al_num_eq(idx, 25):
        return cons("content-disposition", "")
    elif al_num_eq(idx, 26):
        return cons("content-encoding", "")
    elif al_num_eq(idx, 27):
        return cons("content-language", "")
    elif al_num_eq(idx, 28):
        return cons("content-length", "")
    elif al_num_eq(idx, 29):
        return cons("content-location", "")
    elif al_num_eq(idx, 30):
        return cons("content-range", "")
    elif al_num_eq(idx, 31):
        return cons("content-type", "")
    elif al_num_eq(idx, 32):
        return cons("cookie", "")
    elif al_num_eq(idx, 33):
        return cons("date", "")
    elif al_num_eq(idx, 34):
        return cons("etag", "")
    elif al_num_eq(idx, 35):
        return cons("expect", "")
    elif al_num_eq(idx, 36):
        return cons("expires", "")
    elif al_num_eq(idx, 37):
        return cons("from", "")
    elif al_num_eq(idx, 38):
        return cons("host", "")
    elif al_num_eq(idx, 39):
        return cons("if-match", "")
    elif al_num_eq(idx, 40):
        return cons("if-modified-since", "")
    elif al_num_eq(idx, 41):
        return cons("if-none-match", "")
    elif al_num_eq(idx, 42):
        return cons("if-range", "")
    elif al_num_eq(idx, 43):
        return cons("if-unmodified-since", "")
    elif al_num_eq(idx, 44):
        return cons("last-modified", "")
    elif al_num_eq(idx, 45):
        return cons("link", "")
    elif al_num_eq(idx, 46):
        return cons("location", "")
    elif al_num_eq(idx, 47):
        return cons("max-forwards", "")
    elif al_num_eq(idx, 48):
        return cons("proxy-authenticate", "")
    elif al_num_eq(idx, 49):
        return cons("proxy-authorization", "")
    elif al_num_eq(idx, 50):
        return cons("range", "")
    elif al_num_eq(idx, 51):
        return cons("referer", "")
    elif al_num_eq(idx, 52):
        return cons("refresh", "")
    elif al_num_eq(idx, 53):
        return cons("retry-after", "")
    elif al_num_eq(idx, 54):
        return cons("server", "")
    elif al_num_eq(idx, 55):
        return cons("set-cookie", "")
    elif al_num_eq(idx, 56):
        return cons("strict-transport-security", "")
    elif al_num_eq(idx, 57):
        return cons("transfer-encoding", "")
    elif al_num_eq(idx, 58):
        return cons("user-agent", "")
    elif al_num_eq(idx, 59):
        return cons("vary", "")
    elif al_num_eq(idx, 60):
        return cons("via", "")
    elif al_num_eq(idx, 61):
        return cons("www-authenticate", "")
    else:
        return None

# Compute the RFC 7541 Section 4.1 size of a dynamic table entry (name + value + 32).
# local
def acr_h2__hpack_entry_size(name: str, val: str) -> int:
    return al_wrap((al_wrap((al_len(name) + al_len(val))) + 32))

# Construct a fresh HPACK context with the given initial and protocol max dynamic table size.
def acr_h2__acr_h2_hpack_new(max_table_size: int) -> AcrH2__HpackCtx:
    return acr_h2__make_hpackctx(None, 0, max_table_size, max_table_size, acr_h2__build_huff_table(), -1)

# Drop the oldest (last) entry from a non-empty dynamic table entry list.
# local
def acr_h2__drop_last_entry(xs: list[tuple[str, str]], acc: list[tuple[str, str]]) -> tuple[list[tuple[str, str]], tuple[str, str]]:
    if (tail(xs) is None):
        return cons(reverse(acc), head(xs))
    else:
        return acr_h2__drop_last_entry(tail(xs), cons(head(xs), acc))

# Evict oldest entries until dynamic table size fits within target-max.
# local
def acr_h2__hpack_evict(entries: list[tuple[str, str]], sz: int, target_max: int) -> tuple[list[tuple[str, str]], int]:
    if ((sz <= target_max) or (entries is None)):
        return cons(entries, sz)
    else:
        dropped = acr_h2__drop_last_entry(entries, None)
        rest = head(dropped)
        last_e = tail(dropped)
        esz = acr_h2__hpack_entry_size(head(last_e), tail(last_e))
        return acr_h2__hpack_evict(rest, al_wrap((sz - esz)), target_max)

# Update the HPACK context's active max dynamic table size, evicting entries as needed.
def acr_h2__acr_h2_hpack_set_max_size(ctx: AcrH2__HpackCtx, new_max: int) -> AcrH2__HpackCtx:
    ev = acr_h2__hpack_evict(acr_h2__hpackctx_entries(ctx), acr_h2__hpackctx_size(ctx), new_max)
    return acr_h2__make_hpackctx(
        head(ev),
        tail(ev),
        new_max,
        acr_h2__hpackctx_proto_max_size(ctx),
        acr_h2__hpackctx_huff(ctx),
        acr_h2__hpackctx_pending_upd(ctx)
    )

# Apply a peer SETTINGS_HEADER_TABLE_SIZE to an encoder context; a shrink evicts entries and
# queues the RFC 7541 Section 4.2 dynamic table size update for the next header block.
def acr_h2__acr_h2_hpack_set_proto_max(ctx: AcrH2__HpackCtx, proto_max: int) -> AcrH2__HpackCtx:
    old_max = acr_h2__hpackctx_max_size(ctx)
    eff_max = acr_h2__fx_min(old_max, proto_max)
    ev = acr_h2__hpack_evict(acr_h2__hpackctx_entries(ctx), acr_h2__hpackctx_size(ctx), eff_max)
    pend = (acr_h2__hpackctx_pending_upd(ctx) if al_num_eq(eff_max, old_max) else eff_max)
    return acr_h2__make_hpackctx(head(ev), tail(ev), eff_max, proto_max, acr_h2__hpackctx_huff(ctx), pend)

# Insert (name . val) at the front of the HPACK dynamic table per RFC 7541 Section 4.4.
# local
def acr_h2__hpack_insert(ctx: AcrH2__HpackCtx, name: str, val: str) -> AcrH2__HpackCtx:
    esz = acr_h2__hpack_entry_size(name, val)
    msz = acr_h2__hpackctx_max_size(ctx)
    pmsz = acr_h2__hpackctx_proto_max_size(ctx)
    ht = acr_h2__hpackctx_huff(ctx)
    if (esz > msz):
        return acr_h2__make_hpackctx(None, 0, msz, pmsz, ht, acr_h2__hpackctx_pending_upd(ctx))
    else:
        ev = acr_h2__hpack_evict(acr_h2__hpackctx_entries(ctx), acr_h2__hpackctx_size(ctx), al_wrap((msz - esz)))
        return acr_h2__make_hpackctx(
            cons(cons(name, val), head(ev)),
            al_wrap((tail(ev) + esz)),
            msz,
            pmsz,
            ht,
            acr_h2__hpackctx_pending_upd(ctx)
        )

# Fetch entry at 0-based offset k in a list of (name . val) pairs, or nil if out of range.
# local
def acr_h2__list_nth_entry(xs: list[tuple[str, str]], k: int) -> tuple[str, str] | None:
    if (xs is None):
        return None
    elif al_num_eq(k, 0):
        return head(xs)
    else:
        return acr_h2__list_nth_entry(tail(xs), al_wrap((k - 1)))

# Look up 1-based HPACK index across static (1..61) and dynamic (62..) tables.
# local
def acr_h2__hpack_table_get(ctx: AcrH2__HpackCtx, idx: int) -> tuple[str, str] | None:
    if (idx <= 0):
        return None
    elif (idx <= 61):
        return acr_h2__hpack_static_get(idx)
    else:
        return acr_h2__list_nth_entry(acr_h2__hpackctx_entries(ctx), al_wrap((idx - 62)))

# Search static table 1..61 for exact (name, val) match or first name-only match.
# local
def acr_h2__hpack_find_static(name: str, val: str, idx: int, name_idx: int) -> tuple[int, bool]:
    if (idx > 61):
        return cons(name_idx, None)
    else:
        e = acr_h2__hpack_static_get(idx)
        if ((not (e is None)) and al_equal(head(e), name)):
            if al_equal(tail(e), val):
                return cons(idx, True)
            else:
                return acr_h2__hpack_find_static(name, val, al_wrap((idx + 1)), (idx if al_num_eq(name_idx, 0) else name_idx))
        else:
            return acr_h2__hpack_find_static(name, val, al_wrap((idx + 1)), name_idx)

# Search dynamic table entries starting at index idx for exact or name-only match.
# local
def acr_h2__hpack_find_dynamic(xs: list[tuple[str, str]], name: str, val: str, idx: int, name_idx: int) -> tuple[int, bool]:
    if (xs is None):
        return cons(name_idx, None)
    else:
        e = head(xs)
        if al_equal(head(e), name):
            if al_equal(tail(e), val):
                return cons(idx, True)
            else:
                return acr_h2__hpack_find_dynamic(tail(xs), name, val, al_wrap((idx + 1)), (idx if al_num_eq(name_idx, 0) else name_idx))
        else:
            return acr_h2__hpack_find_dynamic(tail(xs), name, val, al_wrap((idx + 1)), name_idx)

# Search static then dynamic table for (name . val), returning (cons index exact-match-p).
# local
def acr_h2__hpack_find(ctx: AcrH2__HpackCtx, name: str, val: str) -> tuple[int, bool]:
    st = acr_h2__hpack_find_static(name, val, 1, 0)
    if al_truthy(tail(st)):
        return st
    else:
        dy = acr_h2__hpack_find_dynamic(acr_h2__hpackctx_entries(ctx), name, val, 62, head(st))
        return dy

# Encode an HPACK string literal (raw or Huffman-coded when use-huffman is true and shorter).
# local
def acr_h2__hpack_encode_str(ht: AcrH2__H2HuffTable, s: str, use_huffman: bool) -> str:
    if (not al_truthy(use_huffman)):
        return (acr_h2__acr_h2_hpack_int_encode(al_len(s), 0, 7) + s)
    else:
        hs = acr_h2__huff_encode_with_table(ht, s)
        if (al_len(hs) < al_len(s)):
            return (acr_h2__acr_h2_hpack_int_encode(al_len(hs), 128, 7) + hs)
        else:
            return (acr_h2__acr_h2_hpack_int_encode(al_len(s), 0, 7) + s)

# Encode header list sequentially, threading updated HpackCtx.
# local
def acr_h2__hpack_encode_loop(ctx: AcrH2__HpackCtx, hdrs: list[tuple[str, str]], use_huffman: bool, acc: list[str]) -> tuple[str, AcrH2__HpackCtx]:
    if (hdrs is None):
        return cons(bytes_concat(reverse(acc)), ctx)
    else:
        h = head(hdrs)
        name = head(h)
        val = tail(h)
        found = acr_h2__hpack_find(ctx, name, val)
        idx = head(found)
        exact = tail(found)
        ht = acr_h2__hpackctx_huff(ctx)
        if al_truthy(exact):
            wire = acr_h2__acr_h2_hpack_int_encode(idx, 128, 7)
            return acr_h2__hpack_encode_loop(ctx, tail(hdrs), use_huffman, cons(wire, acc))
        elif (idx > 0):
            wire = (acr_h2__acr_h2_hpack_int_encode(idx, 64, 6) + acr_h2__hpack_encode_str(ht, val, use_huffman))
            ctx1 = acr_h2__hpack_insert(ctx, name, val)
            return acr_h2__hpack_encode_loop(ctx1, tail(hdrs), use_huffman, cons(wire, acc))
        else:
            wire = (bytes_byte(64) + acr_h2__hpack_encode_str(ht, name, use_huffman) + acr_h2__hpack_encode_str(ht, val, use_huffman))
            ctx1 = acr_h2__hpack_insert(ctx, name, val)
            return acr_h2__hpack_encode_loop(ctx1, tail(hdrs), use_huffman, cons(wire, acc))

# Encode a list of (name . value) header pairs into an HPACK header block, returning (cons wire ctx).
def acr_h2__acr_h2_hpack_encode(ctx: AcrH2__HpackCtx, headers: list[tuple[str, str]], use_huffman: bool) -> tuple[str, AcrH2__HpackCtx]:
    pend = acr_h2__hpackctx_pending_upd(ctx)
    if (pend < 0):
        return acr_h2__hpack_encode_loop(ctx, headers, use_huffman, None)
    else:
        ctx1 = acr_h2__make_hpackctx(
            acr_h2__hpackctx_entries(ctx),
            acr_h2__hpackctx_size(ctx),
            acr_h2__hpackctx_max_size(ctx),
            acr_h2__hpackctx_proto_max_size(ctx),
            acr_h2__hpackctx_huff(ctx),
            -1
        )
        return acr_h2__hpack_encode_loop(ctx1, headers, use_huffman, [acr_h2__acr_h2_hpack_int_encode(pend, 32, 5)])

# Error detail for a decoded header list past acr-h2-max-header-list.
# local
def acr_h2__hpack_list_err() -> str:
    return "HPACK decoded header list exceeds acr-h2-max-header-list"

# Decode an HPACK string literal (raw or Huffman-coded) starting at pos in block, failing closed
# before slicing or decoding once its decoded length would exceed budget bytes.
# local
def acr_h2__hpack_decode_str(ht: AcrH2__H2HuffTable, block: str, pos: int, budget: int) -> AcrH2__HpackStrRes:
    blen = al_len(block)
    if (pos >= blen):
        return AcrH2__HpackStrErr("truncated HPACK string")
    elif (budget < 0):
        return AcrH2__HpackStrErr(acr_h2__hpack_list_err())
    else:
        is_huff = al_bool((not al_num_eq((al_at(block, pos) & 128), 0)))
        match acr_h2__acr_h2_hpack_int_decode(block, pos, 7):
            case AcrH2__HpackIntErr(detail):
                return AcrH2__HpackStrErr(detail)
            case AcrH2__HpackIntOk(slen, p1):
                if (al_wrap((p1 + slen)) > blen):
                    return AcrH2__HpackStrErr("HPACK string exceeds header block")
                elif (not al_truthy(is_huff)):
                    if (slen > budget):
                        return AcrH2__HpackStrErr(acr_h2__hpack_list_err())
                    else:
                        return AcrH2__HpackStrOk(al_sub(block, p1, al_wrap((p1 + slen))), al_wrap((p1 + slen)))
                elif (al_wrap((slen * 8)) > al_wrap((al_wrap((budget * 30)) + 7))):
                    return AcrH2__HpackStrErr(acr_h2__hpack_list_err())
                else:
                    return acr_h2__huff_decode_bounded(ht, block, p1, al_wrap((p1 + slen)), budget)

# Remaining decoded bytes available to the next field's name and value under the list bound.
# local
def acr_h2__hpack_field_budget(used: int) -> int:
    return al_wrap((al_wrap((acr_h2__acr_h2_max_header_list() - used)) - 32))

# Decode literal header field name+value (incremental, without-indexing, or never-indexed).
# local
def acr_h2__hpack_decode_literal(ctx: AcrH2__HpackCtx, block: str, pos: int, prefix_bits: int, do_index: bool, acc: list[tuple[str, str]], used: int) -> AcrH2__HpackDecodeRes:
    ht = acr_h2__hpackctx_huff(ctx)
    match acr_h2__acr_h2_hpack_int_decode(block, pos, prefix_bits):
        case AcrH2__HpackIntErr(detail):
            return AcrH2__HpackErr(detail)
        case AcrH2__HpackIntOk(name_idx, p1):
            if (name_idx > 0):
                entry = acr_h2__hpack_table_get(ctx, name_idx)
                if (entry is None):
                    return AcrH2__HpackErr("HPACK literal name index out of bounds")
                else:
                    match acr_h2__hpack_decode_str(ht, block, p1, al_wrap((acr_h2__hpack_field_budget(used) - al_len(head(entry))))):
                        case AcrH2__HpackStrErr(detail):
                            return AcrH2__HpackErr(detail)
                        case AcrH2__HpackStrOk(val, p2):
                            return acr_h2__hpack_decode_insert_emit(ctx, block, p2, head(entry), val, do_index, acc, used)
            else:
                match acr_h2__hpack_decode_str(ht, block, p1, acr_h2__hpack_field_budget(used)):
                    case AcrH2__HpackStrErr(detail):
                        return AcrH2__HpackErr(detail)
                    case AcrH2__HpackStrOk(name, p2):
                        match acr_h2__hpack_decode_str(ht, block, p2, al_wrap((acr_h2__hpack_field_budget(used) - al_len(name)))):
                            case AcrH2__HpackStrErr(detail):
                                return AcrH2__HpackErr(detail)
                            case AcrH2__HpackStrOk(val, p3):
                                return acr_h2__hpack_decode_insert_emit(ctx, block, p3, name, val, do_index, acc, used)

# Check one decoded literal against the header list bound before any dynamic table insertion,
# then index it (when do-index) and append it.
# local
def acr_h2__hpack_decode_insert_emit(ctx: AcrH2__HpackCtx, block: str, pos: int, name: str, val: str, do_index: bool, acc: list[tuple[str, str]], used: int) -> AcrH2__HpackDecodeRes:
    if (al_wrap((used + acr_h2__hpack_entry_size(name, val))) > acr_h2__acr_h2_max_header_list()):
        return AcrH2__HpackErr(acr_h2__hpack_list_err())
    else:
        return acr_h2__hpack_decode_emit((acr_h2__hpack_insert(ctx, name, val) if al_truthy(do_index) else ctx), block, pos, al_len(block), name, val, acc, used)

# Decoded header list bound (RFC 7541 Section 4.1 sizes: name + value + 32 per field). Indexed
# references to one large dynamic entry would otherwise expand a 256 KiB block into gigabytes of
# repeated fields (an HPACK bomb), so decoding fails closed past this many bytes.
def acr_h2__acr_h2_max_header_list() -> int:
    return 65536

# Append one decoded field, failing closed once the decoded header list exceeds its bound.
# local
def acr_h2__hpack_decode_emit(ctx: AcrH2__HpackCtx, block: str, pos: int, blen: int, name: str, val: str, acc: list[tuple[str, str]], used: int) -> AcrH2__HpackDecodeRes:
    used1 = al_wrap((used + acr_h2__hpack_entry_size(name, val)))
    if (used1 > acr_h2__acr_h2_max_header_list()):
        return AcrH2__HpackErr(acr_h2__hpack_list_err())
    else:
        return acr_h2__hpack_decode_loop(ctx, block, pos, blen, None, cons(cons(name, val), acc), used1)

# Decode an HPACK header block byte-by-byte, enforcing RFC 7541 rules, size update placement, and
# the acr-h2-max-header-list budget (used) that bounds dynamic-table bombs before they allocate.
# local
def acr_h2__hpack_decode_loop(ctx: AcrH2__HpackCtx, block: str, pos: int, blen: int, allow_size_upd: bool, acc: list[tuple[str, str]], used: int) -> AcrH2__HpackDecodeRes:
    if (pos >= blen):
        return AcrH2__HpackOk(reverse(acc), ctx)
    else:
        b = al_at(block, pos)
        if (not al_num_eq((b & 128), 0)):
            match acr_h2__acr_h2_hpack_int_decode(block, pos, 7):
                case AcrH2__HpackIntErr(detail):
                    return AcrH2__HpackErr(detail)
                case AcrH2__HpackIntOk(idx, p1):
                    entry = acr_h2__hpack_table_get(ctx, idx)
                    if (entry is None):
                        return AcrH2__HpackErr("HPACK indexed field out of bounds")
                    else:
                        return acr_h2__hpack_decode_emit(ctx, block, p1, blen, head(entry), tail(entry), acc, used)
        elif (not al_num_eq((b & 64), 0)):
            return acr_h2__hpack_decode_literal(ctx, block, pos, 6, True, acc, used)
        elif (not al_num_eq((b & 32), 0)):
            if (not al_truthy(allow_size_upd)):
                return AcrH2__HpackErr("HPACK dynamic table size update after header field")
            else:
                match acr_h2__acr_h2_hpack_int_decode(block, pos, 5):
                    case AcrH2__HpackIntErr(detail):
                        return AcrH2__HpackErr(detail)
                    case AcrH2__HpackIntOk(nsz, p1):
                        if (nsz > acr_h2__hpackctx_proto_max_size(ctx)):
                            return AcrH2__HpackErr("HPACK dynamic table size update exceeds protocol max")
                        else:
                            return acr_h2__hpack_decode_loop(acr_h2__acr_h2_hpack_set_max_size(ctx, nsz), block, p1, blen, True, acc, used)
        else:
            return acr_h2__hpack_decode_literal(ctx, block, pos, 4, None, acc, used)

# Decode an RFC 7541 HPACK header block, returning HpackOk(headers, updated-ctx) or HpackErr.
def acr_h2__acr_h2_hpack_decode(ctx: AcrH2__HpackCtx, block: str) -> AcrH2__HpackDecodeRes:
    return acr_h2__hpack_decode_loop(ctx, block, 0, al_len(block), True, None, 0)

# Wrap a lib/acr_net.aln TCP socket descriptor in a pluggable H2Transport.
def acr_h2__acr_h2_tcp_transport(fd: int) -> AcrH2__H2Transport:
    return AcrH2__H2TcpTransport(fd)

# Actor loop backing a closure-based pluggable H2Transport; only the owns-close actor invokes cfn
# so the underlying descriptor is closed exactly once.
# local
# !caps: (!io !actors !dyn)
def acr_h2__h2_closure_tr_loop(rfn: Callable[[int, int], str | None], wfn: Callable[[str, int], int | None], cfn: Callable[[], bool], owns_close: bool) -> str:
    tself = self()
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrH2__H2TrRead(reply_to, max_bytes, timeout_ms):
            send(reply_to, AcrH2__H2TrReadRes(tself, rfn(max_bytes, timeout_ms)))
            return acr_h2__h2_closure_tr_loop(rfn, wfn, cfn, owns_close)
        case AcrH2__H2TrWrite(reply_to, data, timeout_ms):
            send(reply_to, AcrH2__H2TrWriteRes(tself, wfn(data, timeout_ms)))
            return acr_h2__h2_closure_tr_loop(rfn, wfn, cfn, owns_close)
        case AcrH2__H2TrClose(reply_to):
            send(reply_to, AcrH2__H2TrCloseRes(tself, (cfn() if al_truthy(owns_close) else True)))
            return sym("closed")

# Construct a full-duplex pluggable H2Transport from read, write, and close closures (e.g. TLS 1.3 ALPN h2).
# !caps: (!io !actors !dyn)
def acr_h2__acr_h2_make_transport(rfn: Callable[[int, int], str | None], wfn: Callable[[str, int], int | None], cfn: Callable[[], bool]) -> AcrH2__H2Transport:
    r_actor = spawn((lambda : acr_h2__h2_closure_tr_loop(rfn, wfn, cfn, None)), None)
    w_actor = spawn((lambda : acr_h2__h2_closure_tr_loop(rfn, wfn, cfn, True)), None)
    return AcrH2__H2ActorTransport(r_actor, w_actor)

# Perform one read on H2Transport tr; a negative timeout-ms waits indefinitely (idle connections).
# local
# !caps: (!io !actors)
def acr_h2__transport_read(tr: AcrH2__H2Transport, max_bytes: int, timeout_ms: int) -> str | None:
    match tr:
        case AcrH2__H2TcpTransport(fd):
            return net.acr_tcp_read_opt(fd, max_bytes, timeout_ms)
        case AcrH2__H2ActorTransport(reader, _writer):
            me = self()
            send(reader, AcrH2__H2TrRead(me, max_bytes, timeout_ms))
            if (timeout_ms < 0):
                __xar_msg = recv()  # recv-match
                match __xar_msg:
                    case AcrH2__H2TrReadRes(from_, data) if al_equal(from_, reader):
                        return data
                    case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, reader)):
                        return None
            else:
                __xar_msg = recv_timeout(al_wrap((timeout_ms + 5000)))  # recv-match
                if __xar_msg is None:
                    return None
                else:
                    __xar_m = __xar_msg[1]
                    match __xar_m:
                        case AcrH2__H2TrReadRes(from_, data) if al_equal(from_, reader):
                            return data
                        case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, reader)):
                            return None

# Monitor an actor-backed transport's read actor once per frame-reader actor, so a read actor that
# exits on close (before answering a pending read) wakes the indefinitely blocked reader.
# local
# !caps: !actors
def acr_h2__transport_watch(tr: AcrH2__H2Transport) -> bool:
    match tr:
        case AcrH2__H2ActorTransport(reader, _writer):
            monitor(reader)
            return True
        case _:
            return None

# Perform one write on H2Transport tr.
# local
# !caps: (!io !actors)
def acr_h2__transport_write(tr: AcrH2__H2Transport, data: str, timeout_ms: int) -> int | None:
    match tr:
        case AcrH2__H2TcpTransport(fd):
            return net.acr_tcp_write_opt(fd, data, timeout_ms)
        case AcrH2__H2ActorTransport(_reader, writer):
            me = self()
            send(writer, AcrH2__H2TrWrite(me, data, timeout_ms))
            __xar_msg = recv_timeout(al_wrap((acr_h2__fx_max(timeout_ms, 0) + 5000)))  # recv-match
            if __xar_msg is None:
                return None
            else:
                __xar_m = __xar_msg[1]
                match __xar_m:
                    case AcrH2__H2TrWriteRes(from_, wrote) if al_equal(from_, writer):
                        return wrote

# Close H2Transport tr: the writer actor closes the descriptor, then the reader is told to exit.
# local
# !caps: (!io !actors)
def acr_h2__transport_close(tr: AcrH2__H2Transport) -> bool:
    match tr:
        case AcrH2__H2TcpTransport(fd):
            return net.acr_tcp_close(fd)
        case AcrH2__H2ActorTransport(reader, writer):
            me = self()
            send(writer, AcrH2__H2TrClose(me))
            ok = (
                lambda __xar_msg:
                    (
                        None
                        if (__xar_msg is None)
                        else (
                            lambda __xar_m:
                                (
                                    (lambda from_, res: res)(__xar_m.from_, __xar_m.ok)
                                    if (isinstance(__xar_m, AcrH2__H2TrCloseRes) and (lambda from_, res: al_equal(from_, writer))(__xar_m.from_, __xar_m.ok))
                                    else None
                                )
                        )(__xar_msg[1])
                    )
            )(recv_timeout(5000))
            send(reader, AcrH2__H2TrClose(me))
            return ok

# Write all bytes of data to tr, returning t on full write or nil on error/EOF.
# local
# !caps: (!io !actors)
def acr_h2__transport_write_all(tr: AcrH2__H2Transport, data: str, timeout_ms: int) -> bool:
    n = al_len(data)
    if al_num_eq(n, 0):
        return True
    else:
        wrote = acr_h2__transport_write(tr, data, timeout_ms)
        if (wrote is None):
            return None
        elif (wrote <= 0):
            return None
        elif (wrote >= n):
            return True
        else:
            return acr_h2__transport_write_all(tr, al_sub(data, wrote, n), timeout_ms)

# Read exact byte count need from tr starting with buffered bytes buf.
# local
# !caps: (!io !actors)
def acr_h2__transport_read_exact(tr: AcrH2__H2Transport, buf: str, need: int, timeout_ms: int) -> AcrH2__H2ExactRes:
    blen = al_len(buf)
    if (blen >= need):
        return AcrH2__H2ExactOk(al_sub(buf, 0, need), ("" if al_num_eq(blen, need) else al_sub(buf, need, blen)))
    else:
        ask = acr_h2__fx_max(4096, al_wrap((need - blen)))
        chunk = acr_h2__transport_read(tr, ask, timeout_ms)
        if ((chunk is None) or al_num_eq(al_len(chunk), 0)):
            return AcrH2__H2ExactEof()
        else:
            return acr_h2__transport_read_exact(tr, (buf + chunk), need, timeout_ms)

# Build a typed HTTP/2 response map with :status, :headers, and :body.
def acr_h2__acr_h2_response(status: int, headers: dict[str, str], body: str) -> AcrH2__H2RespMap:
    m0 = {sym(":status"): AcrH2__H2VInt(status)}
    m1 = map_put(m0, sym(":headers"), AcrH2__H2VHdrs(headers))
    m2 = map_put(m1, sym(":body"), AcrH2__H2VStr(body))
    return m2

# Extract a string field from an H2Val map, returning fallback if missing or wrong tag.
# local
def acr_h2__h2_map_str(m: dict[str, AcrH2__H2Val], k: str, fallback: str) -> str:
    if (k in m):
        match m.get(k):
            case AcrH2__H2VStr(v):
                return v
            case _:
                return fallback
    else:
        return fallback

# Extract an integer field from an H2Val map, returning fallback if missing or wrong tag.
# local
def acr_h2__h2_map_i64(m: dict[str, AcrH2__H2Val], k: str, fallback: int) -> int:
    if (k in m):
        match m.get(k):
            case AcrH2__H2VInt(v):
                return v
            case _:
                return fallback
    else:
        return fallback

# Extract a string-to-string header map from an H2Val map, returning empty map if missing.
# local
def acr_h2__h2_map_hdrs(m: dict[str, AcrH2__H2Val], k: str) -> dict[str, str]:
    if (k in m):
        match m.get(k):
            case AcrH2__H2VHdrs(v):
                return v
            case _:
                return {}
    else:
        return {}

# Return the :method string from an HTTP/2 request map.
def acr_h2__acr_h2_req_method(req: AcrH2__H2ReqMap) -> str:
    return acr_h2__h2_map_str(req, sym(":method"), "")

# Return the :path string from an HTTP/2 request map.
def acr_h2__acr_h2_req_path(req: AcrH2__H2ReqMap) -> str:
    return acr_h2__h2_map_str(req, sym(":path"), "/")

# Return the :scheme string from an HTTP/2 request map.
def acr_h2__acr_h2_req_scheme(req: AcrH2__H2ReqMap) -> str:
    return acr_h2__h2_map_str(req, sym(":scheme"), "http")

# Return the :authority string from an HTTP/2 request map.
def acr_h2__acr_h2_req_authority(req: AcrH2__H2ReqMap) -> str:
    return acr_h2__h2_map_str(req, sym(":authority"), "")

# Return the :headers map from an HTTP/2 request map.
def acr_h2__acr_h2_req_headers(req: AcrH2__H2ReqMap) -> dict[str, str]:
    return acr_h2__h2_map_hdrs(req, sym(":headers"))

# Return the :body string from an HTTP/2 request map.
def acr_h2__acr_h2_req_body(req: AcrH2__H2ReqMap) -> str:
    return acr_h2__h2_map_str(req, sym(":body"), "")

# Return the :status code from an HTTP/2 response map.
def acr_h2__acr_h2_resp_status(resp: AcrH2__H2RespMap) -> int:
    return acr_h2__h2_map_i64(resp, sym(":status"), 200)

# Return the :headers map from an HTTP/2 response map.
def acr_h2__acr_h2_resp_headers(resp: AcrH2__H2RespMap) -> dict[str, str]:
    return acr_h2__h2_map_hdrs(resp, sym(":headers"))

# Return the :body string from an HTTP/2 response map.
def acr_h2__acr_h2_resp_body(resp: AcrH2__H2RespMap) -> str:
    return acr_h2__h2_map_str(resp, sym(":body"), "")

# Return the request trailer fields (kept apart from :headers so trailers never override them).
def acr_h2__acr_h2_req_trailers(req: AcrH2__H2ReqMap) -> dict[str, str]:
    return acr_h2__h2_map_hdrs(req, sym(":trailers"))

# Build an HTTP/2 request map from decoded pseudo-headers, regular headers, trailers, and body.
# local
def acr_h2__make_req_map(method: str, path: str, scheme: str, authority: str, headers: dict[str, str], trailers: dict[str, str], body: str) -> AcrH2__H2ReqMap:
    m0 = {sym(":method"): AcrH2__H2VStr(method)}
    m1 = map_put(m0, sym(":path"), AcrH2__H2VStr(path))
    m2 = map_put(m1, sym(":scheme"), AcrH2__H2VStr(scheme))
    m3 = map_put(m2, sym(":authority"), AcrH2__H2VStr(authority))
    m4 = map_put(m3, sym(":headers"), AcrH2__H2VHdrs(headers))
    m5 = map_put(m4, sym(":trailers"), AcrH2__H2VHdrs(trailers))
    m6 = map_put(m5, sym(":body"), AcrH2__H2VStr(body))
    return m6

# Return the default receive body bound (16 MiB) applied by servers and clients.
def acr_h2__acr_h2_default_max_body() -> int:
    return 16777216

# Aggregate request-body bytes one connection may buffer across all of its streams before the server
# withholds connection-level WINDOW_UPDATE credit (16 MiB), so unread uploads cannot grow unbounded.
def acr_h2__acr_h2_max_conn_buffer() -> int:
    return 16777216

# Control replies (PING ACK / SETTINGS ACK) a coordinator may hand to its writer before the writer
# has flushed them. Past this the peer is flooding faster than the socket drains: GOAWAY
# ENHANCE_YOUR_CALM (0x0b) and close instead of queueing without bound.
def acr_h2__acr_h2_max_pending_ctl() -> int:
    return 128

# PING and SETTINGS frames one connection may send in total; a keep-alive peer needs a handful, so a
# flood past this earns GOAWAY ENHANCE_YOUR_CALM even when it drains every answer.
def acr_h2__acr_h2_max_ctl_frames() -> int:
    return 1024

# Frames a reader actor may push to its coordinator before waiting for credit, and the batch size the
# coordinator refills after consuming. The window bounds the coordinator's mailbox under any flood.
def acr_h2__acr_h2_reader_window() -> int:
    return 64

# Frames a coordinator consumes before granting the reader another batch of credit.
# local
def acr_h2__reader_refill() -> int:
    return 32

# Check field-name bytes from i: no control/space/DEL/non-ASCII, uppercase, or colon.
# local
def acr_h2__hdr_name_ok_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    else:
        c = al_at(s, i)
        if ((c <= 32) or (c >= 127) or ((c >= 65) and (c <= 90)) or al_num_eq(c, 58)):
            return None
        else:
            return acr_h2__hdr_name_ok_loop(s, al_wrap((i + 1)), n)

# Return t when name is a valid lowercase field name, or a pseudo-header with a valid suffix.
# local
def acr_h2__hdr_name_ok(name: str) -> bool:
    n = al_len(name)
    if al_num_eq(n, 0):
        return None
    elif al_num_eq(al_at(name, 0), 58):
        return (acr_h2__hdr_name_ok_loop(name, 1, n) if (n > 1) else None)
    else:
        return acr_h2__hdr_name_ok_loop(name, 0, n)

# Check field-value bytes from i for NUL, CR, or LF.
# local
def acr_h2__hdr_value_ok_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 0) or al_num_eq(c, 10) or al_num_eq(c, 13)):
            return None
        else:
            return acr_h2__hdr_value_ok_loop(s, al_wrap((i + 1)), n)

# Return t for space or horizontal tab.
# local
def acr_h2__hdr_ws_p(c: int) -> bool:
    return (al_bool(al_num_eq(c, 32)) or al_bool(al_num_eq(c, 9)))

# Return t when a field value has no NUL/CR/LF and no leading or trailing whitespace.
# local
def acr_h2__hdr_value_ok(v: str) -> bool:
    n = al_len(v)
    if al_num_eq(n, 0):
        return True
    else:
        return (
            (
                acr_h2__hdr_value_ok_loop(v, 0, n)
                if (not al_truthy(acr_h2__hdr_ws_p(al_at(v, al_wrap((n - 1))))))
                else None
            )
            if (not al_truthy(acr_h2__hdr_ws_p(al_at(v, 0))))
            else None
        )

# Return t for connection-specific fields that RFC 9113 Section 8.2.2 forbids in HTTP/2.
# local
def acr_h2__conn_specific_hdr_p(k: str) -> bool:
    return (
        al_equal(k, "connection") or
        (
            al_equal(k, "transfer-encoding") or
            (al_equal(k, "keep-alive") or (al_equal(k, "proxy-connection") or al_equal(k, "upgrade")))
        )
    )

# Parse a 3-digit :status value into 100..599, or -1 when malformed.
# local
def acr_h2__parse_status(v: str) -> int:
    if (not al_num_eq(al_len(v), 3)):
        return -1
    else:
        n = acr_h2__parse_dec(v)
        if ((n >= 100) and (n <= 599)):
            return n
        else:
            return -1

# Separator for a repeated regular field: cookie joins with "; " (RFC 9113 Section 8.2.3), set-cookie
# joins with LF (never valid inside a value, so the split is lossless), and others join with ", ".
# local
def acr_h2__hdr_join_sep(k: str) -> str:
    if al_equal(k, "cookie"):
        return "; "
    elif al_equal(k, "set-cookie"):
        return "\n"
    else:
        return ", "

# Record one regular field value, newest first, so repeated fields are joined once (linear time).
# local
def acr_h2__hdr_frag_add(frags: dict[str, list[str]], k: str, v: str) -> dict[str, list[str]]:
    return map_put(frags, k, cons(v, (frags.get(k) if (k in frags) else None)))

# Join each field's collected values once with its separator into the regular header map.
# local
def acr_h2__hdr_join_frags(frags: dict[str, list[str]], keys: list[str], hdrs: dict[str, str]) -> dict[str, str]:
    if (keys is None):
        return hdrs
    else:
        k = head(keys)
        return acr_h2__hdr_join_frags(frags, tail(keys), map_put(hdrs, k, string_join(reverse(frags.get(k)), acr_h2__hdr_join_sep(k))))

# Return ph marked malformed with detail.
# local
def acr_h2__ph_fail(ph: AcrH2__H2ParsedHeaders, detail: str) -> AcrH2__H2ParsedHeaders:
    return acr_h2__h2parsedheaders_with_err(ph, detail)

# Record one request pseudo-header, rejecting unknown names (mode 0 only).
# local
def acr_h2__ph_set_req_pseudo(ph: AcrH2__H2ParsedHeaders, k: str, v: str) -> AcrH2__H2ParsedHeaders:
    if al_equal(k, ":method"):
        return acr_h2__h2parsedheaders_with_method(ph, v)
    elif al_equal(k, ":path"):
        return acr_h2__h2parsedheaders_with_path(ph, v)
    elif al_equal(k, ":scheme"):
        return acr_h2__h2parsedheaders_with_scheme(ph, v)
    elif al_equal(k, ":authority"):
        return acr_h2__h2parsedheaders_with_authority(ph, v)
    else:
        return acr_h2__ph_fail(ph, ("unknown request pseudo-header " + k))

# Record one content-length field, rejecting malformed or conflicting duplicates.
# local
def acr_h2__ph_add_clen(ph: AcrH2__H2ParsedHeaders, v: str) -> AcrH2__H2ParsedHeaders:
    n = acr_h2__parse_dec(v)
    old = acr_h2__h2parsedheaders_clen(ph)
    if (n < 0):
        return acr_h2__ph_fail(ph, "invalid content-length")
    elif ((old >= 0) and (not al_num_eq(old, n))):
        return acr_h2__ph_fail(ph, "conflicting content-length")
    elif (old >= 0):
        return ph
    else:
        return acr_h2__h2parsedheaders_with_headers(
            acr_h2__h2parsedheaders_with_clen(ph, n),
            map_put(acr_h2__h2parsedheaders_headers(ph), "content-length", v)
        )

# Validate header pairs in order for mode 0 (request), 1 (response), or 2 (trailers).
# local
def acr_h2__parse_hdr_loop(pairs: list[tuple[str, str]], mode: int, seen_reg: bool, seen: dict[str, bool], ph: AcrH2__H2ParsedHeaders, frags: dict[str, list[str]]) -> AcrH2__H2ParsedHeaders:
    if (not al_equal(acr_h2__h2parsedheaders_err(ph), "")):
        return ph
    elif (pairs is None):
        return acr_h2__finish_parsed_headers(acr_h2__h2parsedheaders_with_headers(
            ph,
            acr_h2__hdr_join_frags(frags, map_keys(frags), acr_h2__h2parsedheaders_headers(ph))
        ), mode, seen)
    else:
        k = head(head(pairs))
        v = tail(head(pairs))
        rest = tail(pairs)
        if (not al_truthy(acr_h2__hdr_name_ok(k))):
            return acr_h2__ph_fail(ph, "invalid header field name")
        elif (not al_truthy(acr_h2__hdr_value_ok(v))):
            return acr_h2__ph_fail(ph, ("invalid header field value for " + k))
        elif al_num_eq(al_at(k, 0), 58):
            if al_truthy(seen_reg):
                return acr_h2__ph_fail(ph, "pseudo-header after regular header")
            elif al_num_eq(mode, 2):
                return acr_h2__ph_fail(ph, "pseudo-header in trailers")
            elif (k in seen):
                return acr_h2__ph_fail(ph, ("duplicate pseudo-header " + k))
            elif al_num_eq(mode, 1):
                if al_equal(k, ":status"):
                    return acr_h2__parse_hdr_loop(rest, mode, None, map_put(seen, k, True), acr_h2__h2parsedheaders_with_status(ph, acr_h2__parse_status(v)), frags)
                else:
                    return acr_h2__ph_fail(ph, ("unknown response pseudo-header " + k))
            else:
                return acr_h2__parse_hdr_loop(rest, mode, None, map_put(seen, k, True), acr_h2__ph_set_req_pseudo(ph, k, v), frags)
        elif al_truthy(acr_h2__conn_specific_hdr_p(k)):
            return acr_h2__ph_fail(ph, ("connection-specific header " + k))
        elif (al_equal(k, "te") and (not al_equal(v, "trailers"))):
            return acr_h2__ph_fail(ph, "TE other than trailers")
        elif al_equal(k, "content-length"):
            return acr_h2__parse_hdr_loop(rest, mode, True, seen, acr_h2__ph_add_clen(ph, v), frags)
        else:
            return acr_h2__parse_hdr_loop(rest, mode, True, seen, ph, acr_h2__hdr_frag_add(frags, k, v))

# Apply the required pseudo-header rules once all fields of a block were validated, joining any
# repeated field exactly once.
# local
def acr_h2__finish_parsed_headers(ph: AcrH2__H2ParsedHeaders, mode: int, seen: dict[str, bool]) -> AcrH2__H2ParsedHeaders:
    method = acr_h2__h2parsedheaders_method(ph)
    if al_num_eq(mode, 1):
        if (acr_h2__h2parsedheaders_status(ph) < 100):
            return acr_h2__ph_fail(ph, "missing or invalid :status")
        else:
            return ph
    elif al_num_eq(mode, 2):
        return ph
    elif ((not (":method" in seen)) or al_num_eq(al_len(method), 0)):
        return acr_h2__ph_fail(ph, "missing :method")
    elif al_equal(method, "CONNECT"):
        if ((":scheme" in seen) or
            (":path" in seen) or
            al_num_eq(al_len(acr_h2__h2parsedheaders_authority(ph)), 0)):
            return acr_h2__ph_fail(ph, "malformed CONNECT request")
        else:
            return ph
    elif ((not (":scheme" in seen)) or (not (":path" in seen))):
        return acr_h2__ph_fail(ph, "missing :scheme or :path")
    elif (al_num_eq(al_len(acr_h2__h2parsedheaders_path(ph)), 0) or
        al_num_eq(al_len(acr_h2__h2parsedheaders_scheme(ph)), 0)):
        return acr_h2__ph_fail(ph, "empty :path or :scheme")
    else:
        return ph

# Validate a decoded header block for mode 0 (request), 1 (response), or 2 (trailers).
# local
def acr_h2__parse_header_block(pairs: list[tuple[str, str]], mode: int) -> AcrH2__H2ParsedHeaders:
    return acr_h2__parse_hdr_loop(pairs, mode, None, {}, acr_h2__make_h2parsedheaders("", "", "", "", "", -1, {}, -1), {})

# Split s on LF bytes from i into a reversed list of pieces.
# local
def acr_h2__split_lf_loop(s: str, i: int, start: int, n: int, acc: list[str]) -> list[str]:
    if (i >= n):
        return cons(al_sub(s, start, n), acc)
    elif al_num_eq(al_at(s, i), 10):
        return acr_h2__split_lf_loop(s, al_wrap((i + 1)), al_wrap((i + 1)), n, cons(al_sub(s, start, i), acc))
    else:
        return acr_h2__split_lf_loop(s, al_wrap((i + 1)), start, n, acc)

# Append (name . value) pairs for each valid value piece onto acc (reversed order).
# local
def acr_h2__push_hdr_values(name: str, vals: list[str], acc: list[tuple[str, str]]) -> list[tuple[str, str]]:
    if (vals is None):
        return acc
    else:
        return acr_h2__push_hdr_values(name, tail(vals), (cons(cons(name, head(vals)), acc) if al_truthy(acr_h2__hdr_value_ok(head(vals))) else acc))

# Convert a regular header map into lowercased HPACK (name . value) pairs: connection-specific,
# pseudo, and malformed names are dropped, set-cookie is split on LF into separate fields, and
# values containing NUL/CR/LF are dropped so handlers can never inject header lines.
# local
def acr_h2__map_to_header_pairs(m: dict[str, str], keys: list[str], acc: list[tuple[str, str]]) -> list[tuple[str, str]]:
    if (keys is None):
        return reverse(acc)
    else:
        k = head(keys)
        kl = string_downcase(k)
        v = m.get(k)
        if ((not al_truthy(acr_h2__hdr_name_ok(kl))) or
            al_num_eq(al_at(kl, 0), 58) or
            al_truthy(acr_h2__conn_specific_hdr_p(kl)) or
            (al_equal(kl, "te") and (not al_equal(v, "trailers")))):
            return acr_h2__map_to_header_pairs(m, tail(keys), acc)
        elif al_equal(kl, "set-cookie"):
            return acr_h2__map_to_header_pairs(m, tail(keys), acr_h2__push_hdr_values(kl, reverse(acr_h2__split_lf_loop(v, 0, 0, al_len(v), None)), acc))
        else:
            return acr_h2__map_to_header_pairs(m, tail(keys), acr_h2__push_hdr_values(kl, [v], acc))

# Emit an HPACK header block split across HEADERS and CONTINUATION frames per peer-max-frame.
# local
# !caps: (!io !actors)
def acr_h2__write_header_block(tr: AcrH2__H2Transport, sid: int, hblock: str, off: int, max_frame: int, end_stream: bool, first: bool) -> bool:
    hlen = al_len(hblock)
    rem = al_wrap((hlen - off))
    take = acr_h2__fx_min(rem, max_frame)
    is_last = al_bool((al_wrap((off + take)) >= hlen))
    chunk = al_sub(hblock, off, al_wrap((off + take)))
    ftype = (1 if al_truthy(first) else 9)
    f_es = (1 if (al_truthy(first) and al_truthy(end_stream)) else 0)
    f_eh = (4 if al_truthy(is_last) else 0)
    wire = acr_h2__acr_h2_encode_frame(ftype, (f_es | f_eh), sid, chunk)
    if (not al_truthy(acr_h2__transport_write_all(tr, wire, 15000))):
        return None
    elif al_truthy(is_last):
        return True
    else:
        return acr_h2__write_header_block(tr, sid, hblock, al_wrap((off + take)), max_frame, end_stream, None)

# Remove all pending outbound DATA entries belonging to stream sid.
# local
def acr_h2__drop_pending_stream(xs: list[AcrH2__H2PendingData], sid: int, acc: list[AcrH2__H2PendingData]) -> list[AcrH2__H2PendingData]:
    if (xs is None):
        return reverse(acc)
    else:
        p = head(xs)
        if al_num_eq(acr_h2__h2pendingdata_sid(p), sid):
            return acr_h2__drop_pending_stream(tail(xs), sid, acc)
        else:
            return acr_h2__drop_pending_stream(tail(xs), sid, cons(p, acc))

# Adjust every open per-stream send window by delta when peer SETTINGS_INITIAL_WINDOW_SIZE changes.
# local
def acr_h2__adjust_stream_wins(swins: dict[int, int], ks: list[int], delta: int) -> dict[int, int]:
    if (ks is None):
        return swins
    else:
        sid = head(ks)
        return acr_h2__adjust_stream_wins(map_put(swins, sid, al_wrap((swins.get(sid) + delta))), tail(ks), delta)

# Return t when any stream send window exceeds the 2^31 - 1 maximum (RFC 9113 Section 6.9.2).
# local
def acr_h2__stream_wins_overflow_p(swins: dict[int, int], ks: list[int]) -> bool:
    if (ks is None):
        return None
    elif (swins.get(head(ks)) > 2147483647):
        return True
    else:
        return acr_h2__stream_wins_overflow_p(swins, tail(ks))

# Notify the owning coordinator that the writer finished sending (kind 0) or reset (kind 1) sid.
# local
# !caps: !actors
def acr_h2__writer_notify(ws: AcrH2__H2WState, sid: int, kind: int) -> bool:
    so = acr_h2__h2wstate_srv_owner(ws)
    co = acr_h2__h2wstate_cli_owner(ws)
    if (not (so is None)):
        send(so, AcrH2__H2SrvWriterEv(sid, kind))
    if (not (co is None)):
        send(co, AcrH2__H2CliWriterEv(sid, kind))
    return True

# Tell the owning coordinator that one control reply left the writer, returning its credit.
# local
# !caps: !actors
def acr_h2__writer_ctl_ack(ws: AcrH2__H2WState) -> bool:
    so = acr_h2__h2wstate_srv_owner(ws)
    co = acr_h2__h2wstate_cli_owner(ws)
    if (not (so is None)):
        send(so, AcrH2__H2SrvCtlAck())
    if (not (co is None)):
        send(co, AcrH2__H2CliCtlAck())
    return True

# Close the transport exactly once (waking the reader) and drop all send state.
# local
# !caps: (!io !actors)
def acr_h2__writer_fail(ws: AcrH2__H2WState) -> AcrH2__H2WState:
    if al_truthy(acr_h2__h2wstate_closed(ws)):
        return ws
    else:
        acr_h2__transport_close(acr_h2__h2wstate_tr(ws))
        return acr_h2__make_h2wstate(
            acr_h2__h2wstate_tr(ws),
            acr_h2__h2wstate_hpack(ws),
            acr_h2__h2wstate_conn_win(ws),
            acr_h2__h2wstate_peer_init_win(ws),
            acr_h2__h2wstate_max_frame(ws),
            {},
            None,
            True,
            acr_h2__h2wstate_srv_owner(ws),
            acr_h2__h2wstate_cli_owner(ws)
        )

# Write wire bytes unless already closed; a failed write closes the transport via writer-fail.
# local
# !caps: (!io !actors)
def acr_h2__writer_write(ws: AcrH2__H2WState, wire: str, tmo: int) -> AcrH2__H2WState:
    if al_truthy(acr_h2__h2wstate_closed(ws)):
        return ws
    elif al_truthy(acr_h2__transport_write_all(acr_h2__h2wstate_tr(ws), wire, tmo)):
        return ws
    else:
        return acr_h2__writer_fail(ws)

# Forget stream sid: drop its send window (so late responses are discarded) and pending DATA.
# local
def acr_h2__writer_drop_stream(ws: AcrH2__H2WState, sid: int) -> AcrH2__H2WState:
    return acr_h2__h2wstate_with_pending(
        acr_h2__h2wstate_with_swins(ws, map_del(acr_h2__h2wstate_swins(ws), sid)),
        acr_h2__drop_pending_stream(acr_h2__h2wstate_pending(ws), sid, None)
    )

# Run one round-robin pass over pending DATA, sending up to one frame per unblocked open stream.
# local
# !caps: (!io !actors)
def acr_h2__drain_pending_pass(ws: AcrH2__H2WState, items: list[AcrH2__H2PendingData], kept: list[AcrH2__H2PendingData], progressed: bool) -> AcrH2__DrainPassRes:
    if al_truthy(acr_h2__h2wstate_closed(ws)):
        return acr_h2__make_drainpassres(ws, None)
    elif (items is None):
        return acr_h2__make_drainpassres(acr_h2__h2wstate_with_pending(ws, reverse(kept)), progressed)
    else:
        item = head(items)
        sid = acr_h2__h2pendingdata_sid(item)
        swins = acr_h2__h2wstate_swins(ws)
        if (not (sid in swins)):
            return acr_h2__drain_pending_pass(ws, tail(items), kept, progressed)
        else:
            data = acr_h2__h2pendingdata_data(item)
            off = acr_h2__h2pendingdata_off(item)
            es = acr_h2__h2pendingdata_end_stream(item)
            rem = al_wrap((al_len(data) - off))
            swin = swins.get(sid)
            cwin = acr_h2__h2wstate_conn_win(ws)
            avail = acr_h2__fx_min(acr_h2__fx_min(cwin, swin), acr_h2__fx_min(acr_h2__h2wstate_max_frame(ws), rem))
            if (avail <= 0):
                return acr_h2__drain_pending_pass(ws, tail(items), cons(item, kept), progressed)
            else:
                noff = al_wrap((off + avail))
                done = al_bool((noff >= al_len(data)))
                fin = (es if al_truthy(done) else None)
                wire = acr_h2__acr_h2_encode_frame(0, (1 if al_truthy(fin) else 0), sid, al_sub(data, off, noff))
                ws1 = acr_h2__writer_write(ws, wire, 15000)
                if al_truthy(acr_h2__h2wstate_closed(ws1)):
                    return acr_h2__make_drainpassres(ws1, None)
                else:
                    ws2 = acr_h2__h2wstate_with_conn_win(ws1, al_wrap((cwin - avail)))
                    ws3 = acr_h2__h2wstate_with_swins(
                        ws2,
                        (map_del(swins, sid) if al_truthy(fin) else map_put(swins, sid, al_wrap((swin - avail))))
                    )
                    kept1 = (kept if al_truthy(done) else cons(acr_h2__make_h2pendingdata(sid, data, noff, es), kept))
                    if al_truthy(fin):
                        acr_h2__writer_notify(ws3, sid, 0)
                    return acr_h2__drain_pending_pass(ws3, tail(items), kept1, True)

# Repeatedly drain pending outbound DATA until all is sent or flow-control windows block.
# local
# !caps: (!io !actors)
def acr_h2__drain_pending_all(ws: AcrH2__H2WState) -> AcrH2__H2WState:
    if (al_truthy(acr_h2__h2wstate_closed(ws)) or
        (acr_h2__h2wstate_pending(ws) is None) or
        (acr_h2__h2wstate_conn_win(ws) <= 0)):
        return ws
    else:
        r = acr_h2__drain_pending_pass(ws, acr_h2__h2wstate_pending(ws), None, None)
        if al_truthy(acr_h2__drainpassres_progressed(r)):
            return acr_h2__drain_pending_all(acr_h2__drainpassres_ws(r))
        else:
            return acr_h2__drainpassres_ws(r)

# HPACK-encode and emit a header block for sid; an empty body ends the stream, otherwise the body
# is queued behind the stream's existing send window (kept from pre-response WINDOW_UPDATEs).
# local
# !caps: (!io !actors)
def acr_h2__writer_send_headers(ws: AcrH2__H2WState, sid: int, pseudo: list[tuple[str, str]], headers: dict[str, str], body: str) -> AcrH2__H2WState:
    reg = acr_h2__map_to_header_pairs(headers, map_keys(headers), None)
    enc = acr_h2__acr_h2_hpack_encode(acr_h2__h2wstate_hpack(ws), append(pseudo, reg), True)
    ws1 = acr_h2__h2wstate_with_hpack(ws, tail(enc))
    no_body = al_bool(al_num_eq(al_len(body), 0))
    ok = acr_h2__write_header_block(acr_h2__h2wstate_tr(ws1), sid, head(enc), 0, acr_h2__h2wstate_max_frame(ws1), no_body, True)
    if (not al_truthy(ok)):
        return acr_h2__writer_fail(ws1)
    elif al_truthy(no_body):
        acr_h2__writer_notify(ws1, sid, 0)
        return acr_h2__h2wstate_with_swins(ws1, map_del(acr_h2__h2wstate_swins(ws1), sid))
    else:
        sw = acr_h2__h2wstate_swins(ws1)
        sw1 = (sw if (sid in sw) else map_put(sw, sid, acr_h2__h2wstate_peer_init_win(ws1)))
        pend = append(acr_h2__h2wstate_pending(ws1), [acr_h2__make_h2pendingdata(sid, body, 0, True)])
        return acr_h2__drain_pending_all(acr_h2__h2wstate_with_pending(acr_h2__h2wstate_with_swins(ws1, sw1), pend))

# Apply a peer WINDOW_UPDATE: connection overflow is a GOAWAY, stream overflow resets only that
# stream (notifying the coordinator), and updates for streams the writer no longer tracks are ignored.
# local
# !caps: (!io !actors)
def acr_h2__writer_window_update(ws: AcrH2__H2WState, sid: int, inc: int) -> AcrH2__H2WState:
    swins = acr_h2__h2wstate_swins(ws)
    if al_truthy(acr_h2__h2wstate_closed(ws)):
        return ws
    elif al_num_eq(sid, 0):
        nw = al_wrap((acr_h2__h2wstate_conn_win(ws) + inc))
        if (nw > 2147483647):
            return acr_h2__writer_fail(acr_h2__writer_write(ws, acr_h2__acr_h2_frame_goaway(0, 3, "connection window overflow"), 5000))
        else:
            return acr_h2__drain_pending_all(acr_h2__h2wstate_with_conn_win(ws, nw))
    elif (not (sid in swins)):
        return ws
    else:
        nw = al_wrap((swins.get(sid) + inc))
        if (nw > 2147483647):
            ws1 = acr_h2__writer_drop_stream(acr_h2__writer_write(ws, acr_h2__acr_h2_frame_rst_stream(sid, 3), 5000), sid)
            acr_h2__writer_notify(ws1, sid, 1)
            return ws1
        else:
            return acr_h2__drain_pending_all(acr_h2__h2wstate_with_swins(ws, map_put(swins, sid, nw)))

# Apply peer SETTINGS to the writer, failing closed with GOAWAY(FLOW_CONTROL_ERROR) when the
# INITIAL_WINDOW_SIZE delta pushes any open stream window above 2^31 - 1.
# local
# !caps: (!io !actors)
def acr_h2__writer_peer_settings(ws: AcrH2__H2WState, mf: int, iw: int, ht: int) -> AcrH2__H2WState:
    if al_truthy(acr_h2__h2wstate_closed(ws)):
        return ws
    else:
        delta = al_wrap((iw - acr_h2__h2wstate_peer_init_win(ws)))
        sw0 = acr_h2__h2wstate_swins(ws)
        sw1 = (sw0 if al_num_eq(delta, 0) else acr_h2__adjust_stream_wins(sw0, map_keys(sw0), delta))
        ws1 = acr_h2__make_h2wstate(
            acr_h2__h2wstate_tr(ws),
            acr_h2__acr_h2_hpack_set_proto_max(acr_h2__h2wstate_hpack(ws), ht),
            acr_h2__h2wstate_conn_win(ws),
            iw,
            mf,
            sw1,
            acr_h2__h2wstate_pending(ws),
            None,
            acr_h2__h2wstate_srv_owner(ws),
            acr_h2__h2wstate_cli_owner(ws)
        )
        if al_truthy(acr_h2__stream_wins_overflow_p(sw1, map_keys(sw1))):
            return acr_h2__writer_fail(acr_h2__writer_write(ws1, acr_h2__acr_h2_frame_goaway(0, 3, "initial window size overflow"), 5000))
        else:
            return acr_h2__drain_pending_all(ws1)

# Reply to an optional shutdown waiter.
# local
# !caps: !actors
def acr_h2__writer_ack(reply_to: Pid[AcrH2__H2WriterAck] | None) -> bool:
    if (not (reply_to is None)):
        send(reply_to, AcrH2__H2WDone(self()))
    return True

# Dedicated per-connection writer actor owning HPACK encoder, wire writes, and send flow control;
# any write failure closes the transport exactly once so descriptors never leak.
# local
# !caps: (!io !actors)
def acr_h2__h2_writer_loop(ws: AcrH2__H2WState) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrH2__H2WSendRaw(wire):
            return acr_h2__h2_writer_loop(acr_h2__writer_write(ws, wire, 15000))
        case AcrH2__H2WSendCtl(wire):
            ws1 = acr_h2__writer_write(ws, wire, 15000)
            acr_h2__writer_ctl_ack(ws1)
            return acr_h2__h2_writer_loop(ws1)
        case AcrH2__H2WOpenStream(sid):
            if al_truthy(acr_h2__h2wstate_closed(ws)):
                return acr_h2__h2_writer_loop(ws)
            else:
                return acr_h2__h2_writer_loop(acr_h2__h2wstate_with_swins(
                    ws,
                    map_put(acr_h2__h2wstate_swins(ws), sid, acr_h2__h2wstate_peer_init_win(ws))
                ))
        case AcrH2__H2WSendReq(sid, method, path, scheme, authority, headers, body):
            if al_truthy(acr_h2__h2wstate_closed(ws)):
                return acr_h2__h2_writer_loop(ws)
            else:
                return acr_h2__h2_writer_loop(acr_h2__writer_send_headers(ws, sid, (
                    [cons(":method", method), cons(":authority", authority)]
                    if al_equal(method, "CONNECT")
                    else [
                        cons(":method", method),
                        cons(":scheme", scheme),
                        cons(":authority", authority),
                        cons(":path", path)
                    ]
                ), headers, body))
        case AcrH2__H2WSendResp(sid, status, headers, body):
            if (al_truthy(acr_h2__h2wstate_closed(ws)) or (not (sid in acr_h2__h2wstate_swins(ws)))):
                return acr_h2__h2_writer_loop(ws)
            else:
                st = (status if ((status >= 200) and (status <= 599)) else 500)
                return acr_h2__h2_writer_loop(acr_h2__writer_send_headers(ws, sid, [cons(":status", str(st))], headers, body))
        case AcrH2__H2WWindowUpdate(sid, inc):
            return acr_h2__h2_writer_loop(acr_h2__writer_window_update(ws, sid, inc))
        case AcrH2__H2WPeerSettings(new_max_frame, new_init_win, new_hdr_tbl):
            return acr_h2__h2_writer_loop(acr_h2__writer_peer_settings(ws, new_max_frame, new_init_win, new_hdr_tbl))
        case AcrH2__H2WCancelStream(sid):
            return acr_h2__h2_writer_loop(acr_h2__writer_drop_stream(ws, sid))
        case AcrH2__H2WCancelAndReset(sid, err_code):
            return acr_h2__h2_writer_loop(acr_h2__writer_drop_stream(acr_h2__writer_write(ws, acr_h2__acr_h2_frame_rst_stream(sid, err_code), 5000), sid))
        case AcrH2__H2WResetIfOpen(sid, err_code):
            if (sid in acr_h2__h2wstate_swins(ws)):
                return acr_h2__h2_writer_loop(acr_h2__writer_drop_stream(acr_h2__writer_write(ws, acr_h2__acr_h2_frame_rst_stream(sid, err_code), 5000), sid))
            else:
                return acr_h2__h2_writer_loop(ws)
        case AcrH2__H2WGoAway(last_sid, err_code, debug):
            return acr_h2__h2_writer_loop(acr_h2__writer_write(ws, acr_h2__acr_h2_frame_goaway(last_sid, err_code, debug), 3000))
        case AcrH2__H2WGoAwayAndClose(last_sid, err_code, debug, reply_to):
            ws1 = acr_h2__writer_write(ws, acr_h2__acr_h2_frame_goaway(last_sid, err_code, debug), 3000)
            acr_h2__writer_fail(ws1)
            acr_h2__writer_ack(reply_to)
            return sym("closed")
        case AcrH2__H2WStop(reply_to):
            acr_h2__writer_fail(ws)
            acr_h2__writer_ack(reply_to)
            return sym("stopped")

# Read one full validated RFC 9113 frame from tr + buf into a ReadFrameRes record.
# local
# !caps: (!io !actors)
def acr_h2__read_frame_from_transport(tr: AcrH2__H2Transport, buf: str, max_frame: int) -> AcrH2__ReadFrameRes:
    match acr_h2__transport_read_exact(tr, buf, 9, -1):
        case AcrH2__H2ExactEof():
            return acr_h2__make_readframeres(sym("eof"), None, 0, "", "")
        case AcrH2__H2ExactOk(hdr9, buf1):
            plen = acr_h2__read_u24_be(hdr9, 0)
            ftype = al_at(hdr9, 3)
            flags = al_at(hdr9, 4)
            sid = acr_h2__read_u31_be(hdr9, 5)
            if (plen > max_frame):
                return acr_h2__make_readframeres(sym("err"), None, 6, "frame exceeds SETTINGS_MAX_FRAME_SIZE", "")
            else:
                match acr_h2__transport_read_exact(tr, buf1, plen, -1):
                    case AcrH2__H2ExactEof():
                        return acr_h2__make_readframeres(sym("eof"), None, 0, "", "")
                    case AcrH2__H2ExactOk(payload, buf2):
                        frame = acr_h2__make_h2frame(ftype, flags, sid, payload)
                        verr = acr_h2__validate_h2_frame(frame)
                        if (verr is None):
                            return acr_h2__make_readframeres(sym("ok"), frame, 0, "", buf2)
                        else:
                            return acr_h2__make_readframeres(sym("err"), None, head(verr), tail(verr), "")

# Block until the coordinator grants more read credit, returning -1 once it tells this reader to
# stop. Every coordinator exit path sends that stop, so a parked reader never outlives its
# connection; the timeout is only a last resort for a coordinator that died without one.
# local
# !caps: !actors
def acr_h2__reader_await_credit(credits: int) -> int:
    if (credits > 0):
        return credits
    else:
        __xar_msg = recv_timeout(30000)  # recv-match
        if __xar_msg is None:
            return 1
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrH2__H2RdCredit(n):
                    return al_wrap((credits + n))
                case AcrH2__H2RdStop():
                    return -1

# Reader actor for a client connection: pushes decoded frames to the client coordinator, never more
# than acr-h2-reader-window ahead of it.
# local
# !caps: (!io !actors)
def acr_h2__h2_cli_reader_loop(tr: AcrH2__H2Transport, buf: str, max_frame: int, coord: Pid[AcrH2__H2ClientCmd], credits: int) -> str:
    cr = acr_h2__reader_await_credit(credits)
    if (cr < 0):
        return sym("stopped")
    else:
        r = acr_h2__read_frame_from_transport(tr, buf, max_frame)
        tag = acr_h2__readframeres_tag(r)
        mframe = acr_h2__readframeres_frame(r)
        if (al_eq(tag, sym("ok")) and (not (mframe is None))):
            send(coord, AcrH2__H2CliInFrame(mframe))
            return acr_h2__h2_cli_reader_loop(tr, acr_h2__readframeres_rest(r), max_frame, coord, al_wrap((cr - 1)))
        elif al_eq(tag, sym("err")):
            send(coord, AcrH2__H2CliInErr(acr_h2__readframeres_err_code(r), acr_h2__readframeres_err_detail(r)))
            return sym("err")
        else:
            send(coord, AcrH2__H2CliInEof())
            return sym("eof")

# Reader actor for a server connection: pushes decoded frames to the server coordinator, never more
# than acr-h2-reader-window ahead of it.
# local
# !caps: (!io !actors)
def acr_h2__h2_srv_reader_loop(tr: AcrH2__H2Transport, buf: str, max_frame: int, coord: Pid[AcrH2__H2SrvCoordMsg], credits: int) -> str:
    cr = acr_h2__reader_await_credit(credits)
    if (cr < 0):
        return sym("stopped")
    else:
        r = acr_h2__read_frame_from_transport(tr, buf, max_frame)
        tag = acr_h2__readframeres_tag(r)
        mframe = acr_h2__readframeres_frame(r)
        if (al_eq(tag, sym("ok")) and (not (mframe is None))):
            send(coord, AcrH2__H2SrvInFrame(mframe))
            return acr_h2__h2_srv_reader_loop(tr, acr_h2__readframeres_rest(r), max_frame, coord, al_wrap((cr - 1)))
        elif al_eq(tag, sym("err")):
            send(coord, AcrH2__H2SrvInErr(acr_h2__readframeres_err_code(r), acr_h2__readframeres_err_detail(r)))
            return sym("err")
        else:
            send(coord, AcrH2__H2SrvInEof())
            return sym("eof")

# Sum the byte lengths of a list of header block fragments.
# local
def acr_h2__chunks_total_len(xs: list[str], acc: int) -> int:
    if (xs is None):
        return acc
    else:
        return acr_h2__chunks_total_len(tail(xs), al_wrap((acc + al_len(head(xs)))))

# Return t when an accumulating HEADERS+CONTINUATION block exceeds 64 frames or 256 KiB, the
# bound that stops CONTINUATION floods from growing memory without limit.
# local
def acr_h2__header_block_too_big(chunks: list[str]) -> bool:
    return (al_bool((al_len(chunks) > 64)) or al_bool((acr_h2__chunks_total_len(chunks, 0) > 262144)))

# Set bit in the active-stream bit set for sid.
# local
def acr_h2__active_set(act: dict[int, int], sid: int, bit: int) -> dict[int, int]:
    return map_put(act, sid, (al_map_get_or(act, sid, 0) | bit))

# Clear bit for sid, dropping the entry once neither the stream nor its handler is live.
# local
def acr_h2__active_clear(act: dict[int, int], sid: int, bit: int) -> dict[int, int]:
    if (not (sid in act)):
        return act
    else:
        nv = (act.get(sid) & al_wrap((3 - bit)))
        if al_num_eq(nv, 0):
            return map_del(act, sid)
        else:
            return map_put(act, sid, nv)

# Return t when sid names a stream the client has not opened yet (or an even server-push ID).
# local
def acr_h2__srv_idle_p(ss: AcrH2__H2SrvState, sid: int) -> bool:
    return (al_bool(al_num_eq((sid & 1), 0)) or al_bool((sid > acr_h2__h2srvstate_last_sid(ss))))

# Tell this connection's reader to exit, so a reader parked on credit never outlives its
# coordinator. Harmless when the reader already exited: a send to a dead actor is dropped.
# local
# !caps: !actors
def acr_h2__srv_wake_reader(ss: AcrH2__H2SrvState) -> bool:
    send(acr_h2__h2srvstate_reader(ss), AcrH2__H2RdStop())
    return True

# Send a connection error GOAWAY and end the coordinator (nil result).
# local
# !caps: !actors
def acr_h2__srv_goaway(ss: AcrH2__H2SrvState, code: int, detail: str) -> AcrH2__H2SrvState | None:
    send(
        acr_h2__h2srvstate_writer(ss),
        AcrH2__H2WGoAwayAndClose(acr_h2__h2srvstate_last_sid(ss), code, detail, None)
    )
    acr_h2__srv_wake_reader(ss)
    return None

# Drop stream sid's receive state, returning its buffered request-body bytes to the connection budget.
# local
def acr_h2__srv_drop_stream(ss: AcrH2__H2SrvState, sid: int) -> AcrH2__H2SrvState:
    streams = acr_h2__h2srvstate_streams(ss)
    if (not (sid in streams)):
        return ss
    else:
        return acr_h2__h2srvstate_with_streams(
            acr_h2__h2srvstate_with_buffered(
                ss,
                acr_h2__fx_max(0, al_wrap((acr_h2__h2srvstate_buffered(ss) - acr_h2__h2srvstream_recv_bytes(streams.get(sid)))))
            ),
            map_del(streams, sid)
        )

# Discard incoming frames, keeping the reader credited, until deadline-ns. A socket closed while the
# peer still has frames in flight is reset, which would discard the GOAWAY the peer must read, so a
# flooding peer is drained briefly (and its frames thrown away) before the connection goes down.
# local
# !caps: (!io !actors)
def acr_h2__srv_linger_drain(ss: AcrH2__H2SrvState, deadline_ns: int) -> bool:
    rem = al_wrap((al_wrap((deadline_ns - sys_time_ns())) // 1000000))
    if (rem <= 0):
        return True
    else:
        __xar_msg = recv_timeout(rem)  # recv-match
        if __xar_msg is None:
            return True
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrH2__H2SrvInFrame(_f):
                    send(acr_h2__h2srvstate_reader(ss), AcrH2__H2RdCredit(1))
                    return acr_h2__srv_linger_drain(ss, deadline_ns)
                case AcrH2__H2SrvInEof():
                    return True
                case AcrH2__H2SrvInErr(_code, _detail):
                    return True

# Answer an excessive-load peer with GOAWAY ENHANCE_YOUR_CALM, let it drain for a grace period so it
# actually receives that frame, then close. Ends the coordinator (nil result).
# local
# !caps: (!io !actors)
def acr_h2__srv_goaway_calm(ss: AcrH2__H2SrvState, detail: str) -> AcrH2__H2SrvState | None:
    send(acr_h2__h2srvstate_writer(ss), AcrH2__H2WGoAway(acr_h2__h2srvstate_last_sid(ss), 11, detail))
    acr_h2__srv_linger_drain(ss, al_wrap((sys_time_ns() + 300000000)))
    send(acr_h2__h2srvstate_writer(ss), AcrH2__H2WStop(None))
    acr_h2__srv_wake_reader(ss)
    return None

# Reserve credit for one control reply (PING ACK / SETTINGS ACK): past acr-h2-max-pending-ctl
# replies the writer has not flushed, or acr-h2-max-ctl-frames control frames on this connection,
# the peer is generating excessive load, so answer GOAWAY ENHANCE_YOUR_CALM (0x0b) and end the
# connection instead of queueing replies without bound.
# local
# !caps: (!io !actors)
def acr_h2__srv_ctl_reserve(ss: AcrH2__H2SrvState) -> AcrH2__H2SrvState | None:
    nrecv = al_wrap((acr_h2__h2srvstate_ctl_recv(ss) + 1))
    if ((acr_h2__h2srvstate_ctl_pending(ss) >= acr_h2__acr_h2_max_pending_ctl()) or
        (nrecv > acr_h2__acr_h2_max_ctl_frames())):
        return acr_h2__srv_goaway_calm(ss, "control frame flood")
    else:
        return acr_h2__h2srvstate_with_ctl_recv(
            acr_h2__h2srvstate_with_ctl_pending(ss, al_wrap((acr_h2__h2srvstate_ctl_pending(ss) + 1))),
            nrecv
        )

# Queue one reserved control reply for the writer.
# local
# !caps: !actors
def acr_h2__srv_ctl_emit(ss: AcrH2__H2SrvState, wire: str) -> AcrH2__H2SrvState:
    send(acr_h2__h2srvstate_writer(ss), AcrH2__H2WSendCtl(wire))
    return ss

# Reserve credit for one control reply and queue it.
# local
# !caps: (!io !actors)
def acr_h2__srv_send_ctl(ss: AcrH2__H2SrvState, wire: str) -> AcrH2__H2SrvState | None:
    res = acr_h2__srv_ctl_reserve(ss)
    if (res is None):
        return None
    else:
        return acr_h2__srv_ctl_emit(res, wire)

# Count one consumed frame and refill the reader's credit window in batches, bounding how far the
# reader may run ahead of this coordinator.
# local
# !caps: !actors
def acr_h2__srv_grant_credit(ss: AcrH2__H2SrvState) -> AcrH2__H2SrvState:
    n = al_wrap((acr_h2__h2srvstate_rd_consumed(ss) + 1))
    if (n < acr_h2__reader_refill()):
        return acr_h2__h2srvstate_with_rd_consumed(ss, n)
    else:
        send(acr_h2__h2srvstate_reader(ss), AcrH2__H2RdCredit(n))
        return acr_h2__h2srvstate_with_rd_consumed(ss, 0)

# Reset stream sid with err-code and drop its receive state and open bit.
# local
# !caps: !actors
def acr_h2__srv_reset_stream(ss: AcrH2__H2SrvState, sid: int, err_code: int) -> AcrH2__H2SrvState:
    send(acr_h2__h2srvstate_writer(ss), AcrH2__H2WCancelAndReset(sid, err_code))
    return acr_h2__h2srvstate_with_active(
        acr_h2__srv_drop_stream(ss, sid),
        acr_h2__active_clear(acr_h2__h2srvstate_active(ss), sid, 1)
    )

# Spawn a watched green actor running handler on req; the watcher resets the stream if the handler
# crashes and always reports H2SrvHandlerDone so concurrency slots are released exactly when it ends.
# local
# !caps: (!io !actors !e)
def acr_h2__spawn_srv_handler(sid: int, req: AcrH2__H2ReqMap, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap], writer: Pid[AcrH2__H2WriterCmd], coord: Pid[AcrH2__H2SrvCoordMsg]) -> bool:
    spawn(
        (lambda : (
            lambda wme:
                (
                    lambda hp:
                        (monitor(hp), (
                            lambda __xar_m:
                                (
                                    None
                                    if isinstance(__xar_m, AcrH2__H2HandlerFin)
                                    else (
                                        (lambda p: send(writer, AcrH2__H2WResetIfOpen(sid, 2)))(head(tail(__xar_m)))
                                        if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: al_equal(p, hp))(head(tail(__xar_m))))
                                        else None
                                    )
                                )
                        )(recv()), send(coord, AcrH2__H2SrvHandlerDone(sid)), sym("watched"))[-1]
                )(spawn(
                        (lambda : (
                            lambda resp:
                                (
                                    lambda status:
                                        (
                                            lambda hdrs:
                                                (
                                                    lambda body:
                                                        (send(writer, AcrH2__H2WSendResp(sid, status, hdrs, body)), send(wme, AcrH2__H2HandlerFin()), sym("done"))[-1]
                                                )(acr_h2__acr_h2_resp_body(resp))
                                        )(acr_h2__acr_h2_resp_headers(resp))
                                )(acr_h2__acr_h2_resp_status(resp))
                        )(handler(req))),
                        None
                    ))
        )(self())),
        None
    )
    return True

# Dispatch a complete request on sid to a watched handler and mark the handler live.
# local
# !caps: (!io !actors !e)
def acr_h2__srv_dispatch(ss: AcrH2__H2SrvState, sid: int, method: str, path: str, scheme: str, authority: str, headers: dict[str, str], trailers: dict[str, str], body: str, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap]) -> AcrH2__H2SrvState:
    req = acr_h2__make_req_map(method, path, scheme, authority, headers, trailers, body)
    acr_h2__spawn_srv_handler(sid, req, handler, acr_h2__h2srvstate_writer(ss), self())
    return acr_h2__h2srvstate_with_active(
        acr_h2__srv_drop_stream(ss, sid),
        acr_h2__active_set(acr_h2__h2srvstate_active(ss), sid, 2)
    )

# Apply a writer lifecycle event: the stream is no longer open (kind 1 also drops receive state).
# local
# !caps: !actors
def acr_h2__srv_apply_writer_ev(ss: AcrH2__H2SrvState, sid: int, kind: int) -> AcrH2__H2SrvState:
    ss1 = acr_h2__h2srvstate_with_active(ss, acr_h2__active_clear(acr_h2__h2srvstate_active(ss), sid, 1))
    if al_num_eq(kind, 1):
        return acr_h2__srv_drop_stream(ss1, sid)
    else:
        return ss1

# At the concurrency limit, absorb already-sent writer/handler completion events for up to ms so
# a stream whose END_STREAM was just written is not miscounted (the peer may legally reuse its slot).
# local
# !caps: !actors
def acr_h2__srv_await_slot(ss: AcrH2__H2SrvState, ms: int) -> AcrH2__H2SrvState:
    if ((al_len(acr_h2__h2srvstate_active(ss)) < acr_h2__h2srvstate_max_streams(ss)) or (ms <= 0)):
        return ss
    else:
        __xar_msg = recv_timeout(ms)  # recv-match
        if __xar_msg is None:
            return ss
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrH2__H2SrvWriterEv(sid, kind):
                    return acr_h2__srv_await_slot(acr_h2__srv_apply_writer_ev(ss, sid, kind), ms)
                case AcrH2__H2SrvHandlerDone(sid):
                    return acr_h2__srv_await_slot(acr_h2__h2srvstate_with_active(ss, acr_h2__active_clear(acr_h2__h2srvstate_active(ss), sid, 2)), ms)

# Open a new client stream: refuse past max-streams (counting reset streams whose handlers still
# run), reject malformed headers, and dispatch at once when the request carries no body.
# local
# !caps: (!io !actors !e)
def acr_h2__srv_on_new_stream(ss: AcrH2__H2SrvState, sid: int, pairs: list[tuple[str, str]], es: bool, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap]) -> AcrH2__H2SrvState:
    ss_2 = acr_h2__srv_await_slot(ss, 100)
    ph = acr_h2__parse_header_block(pairs, 0)
    writer = acr_h2__h2srvstate_writer(ss_2)
    if (al_len(acr_h2__h2srvstate_active(ss_2)) >= acr_h2__h2srvstate_max_streams(ss_2)):
        send(writer, AcrH2__H2WCancelAndReset(sid, 7))
        return ss_2
    elif (not al_equal(acr_h2__h2parsedheaders_err(ph), "")):
        send(writer, AcrH2__H2WCancelAndReset(sid, 1))
        return ss_2
    elif (acr_h2__h2parsedheaders_clen(ph) > acr_h2__h2srvstate_max_body(ss_2)):
        send(writer, AcrH2__H2WCancelAndReset(sid, 8))
        return ss_2
    else:
        send(writer, AcrH2__H2WOpenStream(sid))
        ss1 = acr_h2__h2srvstate_with_active(ss_2, acr_h2__active_set(acr_h2__h2srvstate_active(ss_2), sid, 1))
        if (al_truthy(es) and (acr_h2__h2parsedheaders_clen(ph) > 0)):
            return acr_h2__srv_reset_stream(ss1, sid, 1)
        elif al_truthy(es):
            return acr_h2__srv_dispatch(ss1, sid, acr_h2__h2parsedheaders_method(ph), acr_h2__h2parsedheaders_path(ph), acr_h2__h2parsedheaders_scheme(ph), acr_h2__h2parsedheaders_authority(ph), acr_h2__h2parsedheaders_headers(ph), {}, "", handler)
        else:
            return acr_h2__h2srvstate_with_streams(
                ss1,
                map_put(acr_h2__h2srvstate_streams(ss1), sid, acr_h2__make_h2srvstream(
                    acr_h2__h2parsedheaders_method(ph),
                    acr_h2__h2parsedheaders_path(ph),
                    acr_h2__h2parsedheaders_scheme(ph),
                    acr_h2__h2parsedheaders_authority(ph),
                    acr_h2__h2parsedheaders_headers(ph),
                    None,
                    0,
                    acr_h2__h2parsedheaders_clen(ph),
                    65535,
                    0
                ))
            )

# Handle trailing HEADERS on an open server stream: it must carry END_STREAM, hold no
# pseudo-headers, and satisfy content-length; trailers are delivered apart from the headers.
# local
# !caps: (!io !actors !e)
def acr_h2__srv_on_trailers(ss: AcrH2__H2SrvState, sid: int, pairs: list[tuple[str, str]], es: bool, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap]) -> AcrH2__H2SrvState:
    st = acr_h2__h2srvstate_streams(ss).get(sid)
    ph = acr_h2__parse_header_block(pairs, 2)
    if ((not al_truthy(es)) or (not al_equal(acr_h2__h2parsedheaders_err(ph), ""))):
        return acr_h2__srv_reset_stream(ss, sid, 1)
    elif ((acr_h2__h2srvstream_clen(st) >= 0) and
        (not al_num_eq(acr_h2__h2srvstream_clen(st), acr_h2__h2srvstream_recv_bytes(st)))):
        return acr_h2__srv_reset_stream(ss, sid, 1)
    else:
        return acr_h2__srv_dispatch(ss, sid, acr_h2__h2srvstream_method(st), acr_h2__h2srvstream_path(st), acr_h2__h2srvstream_scheme(st), acr_h2__h2srvstream_authority(st), acr_h2__h2srvstream_headers(st), acr_h2__h2parsedheaders_headers(ph), bytes_concat(reverse(acr_h2__h2srvstream_body_chunks(st))), handler)

# Decode a complete server header block (keeping HPACK state in sync even for refused streams).
# local
# !caps: (!io !actors !e)
def acr_h2__srv_finish_headers(ss: AcrH2__H2SrvState, sid: int, hblock: str, es: bool, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap]) -> AcrH2__H2SrvState | None:
    match acr_h2__acr_h2_hpack_decode(acr_h2__h2srvstate_hpack(ss), hblock):
        case AcrH2__HpackErr(detail):
            return acr_h2__srv_goaway(ss, 9, detail)
        case AcrH2__HpackOk(pairs, hpack1):
            ss1 = acr_h2__h2srvstate_with_hpack(ss, hpack1)
            if (sid in acr_h2__h2srvstate_streams(ss1)):
                return acr_h2__srv_on_trailers(ss1, sid, pairs, es, handler)
            else:
                return acr_h2__srv_on_new_stream(ss1, sid, pairs, es, handler)

# Clear any pending CONTINUATION accumulation.
# local
def acr_h2__srv_clear_cont(ss: AcrH2__H2SrvState) -> AcrH2__H2SrvState:
    return acr_h2__h2srvstate_with_cont_es(
        acr_h2__h2srvstate_with_cont_chunks(acr_h2__h2srvstate_with_cont_sid(ss, 0), None),
        None
    )

# Handle a CONTINUATION frame while a header block is open on cont-sid.
# local
# !caps: (!io !actors !e)
def acr_h2__srv_on_continuation(ss: AcrH2__H2SrvState, frame: AcrH2__H2Frame, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap]) -> AcrH2__H2SrvState | None:
    cont_sid = acr_h2__h2srvstate_cont_sid(ss)
    if ((not al_num_eq(acr_h2__h2frame_ftype(frame), 9)) or
        (not al_num_eq(acr_h2__h2frame_stream_id(frame), cont_sid))):
        return acr_h2__srv_goaway(ss, 1, "expected CONTINUATION frame")
    else:
        chunks1 = cons(acr_h2__h2frame_payload(frame), acr_h2__h2srvstate_cont_chunks(ss))
        eh = al_bool((not al_num_eq((acr_h2__h2frame_flags(frame) & 4), 0)))
        if al_truthy(acr_h2__header_block_too_big(chunks1)):
            return acr_h2__srv_goaway(ss, 11, "header block too large")
        elif (not al_truthy(eh)):
            return acr_h2__h2srvstate_with_cont_chunks(ss, chunks1)
        else:
            return acr_h2__srv_finish_headers(acr_h2__srv_clear_cont(ss), cont_sid, bytes_concat(reverse(chunks1)), acr_h2__h2srvstate_cont_es(ss), handler)

# Handle a HEADERS frame: open a new stream (odd, increasing ID) or deliver trailers.
# local
# !caps: (!io !actors !e)
def acr_h2__srv_on_headers(ss: AcrH2__H2SrvState, frame: AcrH2__H2Frame, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap]) -> AcrH2__H2SrvState | None:
    sid = acr_h2__h2frame_stream_id(frame)
    flags = acr_h2__h2frame_flags(frame)
    if ((not (sid in acr_h2__h2srvstate_streams(ss))) and
        (al_num_eq((sid & 1), 0) or (sid <= acr_h2__h2srvstate_last_sid(ss)))):
        return acr_h2__srv_goaway(ss, 1, "invalid client stream ID")
    else:
        frag = acr_h2__strip_headers_envelope(flags, acr_h2__h2frame_payload(frame))
        es = al_bool((not al_num_eq((flags & 1), 0)))
        eh = al_bool((not al_num_eq((flags & 4), 0)))
        ss1 = acr_h2__h2srvstate_with_last_sid(ss, acr_h2__fx_max(sid, acr_h2__h2srvstate_last_sid(ss)))
        if (not al_truthy(eh)):
            return acr_h2__h2srvstate_with_cont_es(
                acr_h2__h2srvstate_with_cont_chunks(acr_h2__h2srvstate_with_cont_sid(ss1, sid), [frag]),
                es
            )
        else:
            return acr_h2__srv_finish_headers(ss1, sid, frag, es, handler)

# Handle a DATA frame: connection flow control, idle/closed checks, stream window, max-body,
# content-length enforcement, the per-connection buffered-body budget, and dispatch on END_STREAM.
# local
# !caps: (!io !actors !e)
def acr_h2__srv_on_data(ss: AcrH2__H2SrvState, frame: AcrH2__H2Frame, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap]) -> AcrH2__H2SrvState | None:
    sid = acr_h2__h2frame_stream_id(frame)
    flags = acr_h2__h2frame_flags(frame)
    payload = acr_h2__h2frame_payload(frame)
    flen = al_len(payload)
    writer = acr_h2__h2srvstate_writer(ss)
    conn_win = acr_h2__h2srvstate_conn_win(ss)
    if (flen > conn_win):
        return acr_h2__srv_goaway(ss, 3, "connection receive window exceeded")
    else:
        cwin1 = al_wrap((conn_win - flen))
        ccons1 = al_wrap((acr_h2__h2srvstate_conn_consumed(ss) + flen))
        upd_c = al_bool((ccons1 >= 16384))
        ss1 = acr_h2__h2srvstate_with_conn_consumed(
            acr_h2__h2srvstate_with_conn_win(ss, (al_wrap((cwin1 + ccons1)) if al_truthy(upd_c) else cwin1)),
            (0 if al_truthy(upd_c) else ccons1)
        )
        if al_truthy(upd_c):
            send(writer, AcrH2__H2WSendRaw(acr_h2__acr_h2_frame_window_update(0, ccons1)))
        if al_truthy(acr_h2__srv_idle_p(ss1, sid)):
            return acr_h2__srv_goaway(ss1, 1, "DATA on idle stream")
        elif (not (sid in acr_h2__h2srvstate_streams(ss1))):
            return acr_h2__srv_reset_stream(ss1, sid, 5)
        else:
            st = acr_h2__h2srvstate_streams(ss1).get(sid)
            data = acr_h2__strip_data_padding(flags, payload)
            dlen = al_len(data)
            nbytes = al_wrap((acr_h2__h2srvstream_recv_bytes(st) + dlen))
            nbuffered = al_wrap((acr_h2__h2srvstate_buffered(ss1) + dlen))
            clen = acr_h2__h2srvstream_clen(st)
            es = al_bool((not al_num_eq((flags & 1), 0)))
            chunks1 = (
                acr_h2__h2srvstream_body_chunks(st)
                if al_num_eq(dlen, 0)
                else cons(data, acr_h2__h2srvstream_body_chunks(st))
            )
            if (flen > acr_h2__h2srvstream_recv_win(st)):
                return acr_h2__srv_reset_stream(ss1, sid, 3)
            elif (nbytes > acr_h2__h2srvstate_max_body(ss1)):
                return acr_h2__srv_reset_stream(ss1, sid, 8)
            elif ((clen >= 0) and (nbytes > clen)):
                return acr_h2__srv_reset_stream(ss1, sid, 1)
            elif (al_truthy(es) and (clen >= 0) and (not al_num_eq(nbytes, clen))):
                return acr_h2__srv_reset_stream(ss1, sid, 1)
            elif al_truthy(es):
                return acr_h2__srv_dispatch(ss1, sid, acr_h2__h2srvstream_method(st), acr_h2__h2srvstream_path(st), acr_h2__h2srvstream_scheme(st), acr_h2__h2srvstream_authority(st), acr_h2__h2srvstream_headers(st), {}, bytes_concat(reverse(chunks1)), handler)
            elif (nbuffered > acr_h2__h2srvstate_buf_max(ss1)):
                return acr_h2__srv_reset_stream(ss1, sid, 11)
            else:
                swin1 = al_wrap((acr_h2__h2srvstream_recv_win(st) - flen))
                scons1 = al_wrap((acr_h2__h2srvstream_recv_consumed(st) + flen))
                upd_s = al_bool((scons1 >= 16384))
                st1 = acr_h2__make_h2srvstream(
                    acr_h2__h2srvstream_method(st),
                    acr_h2__h2srvstream_path(st),
                    acr_h2__h2srvstream_scheme(st),
                    acr_h2__h2srvstream_authority(st),
                    acr_h2__h2srvstream_headers(st),
                    chunks1,
                    nbytes,
                    clen,
                    (al_wrap((swin1 + scons1)) if al_truthy(upd_s) else swin1),
                    (0 if al_truthy(upd_s) else scons1)
                )
                if al_truthy(upd_s):
                    send(writer, AcrH2__H2WSendRaw(acr_h2__acr_h2_frame_window_update(sid, scons1)))
                return acr_h2__h2srvstate_with_buffered(
                    acr_h2__h2srvstate_with_streams(ss1, map_put(acr_h2__h2srvstate_streams(ss1), sid, st1)),
                    nbuffered
                )

# Handle a non-ACK SETTINGS frame from the client.
# local
# !caps: (!io !actors)
def acr_h2__srv_on_settings(ss: AcrH2__H2SrvState, payload: str) -> AcrH2__H2SrvState | None:
    sv = acr_h2__parse_settings_loop(payload, 0, al_len(payload), acr_h2__make_h2settingsvals(
        True,
        0,
        acr_h2__h2srvstate_peer_hdr_tbl(ss),
        acr_h2__h2srvstate_peer_init_win(ss),
        acr_h2__h2srvstate_peer_max_frame(ss),
        0
    ))
    if (not al_truthy(acr_h2__h2settingsvals_ok(sv))):
        return acr_h2__srv_goaway(ss, acr_h2__h2settingsvals_err_code(sv), "invalid SETTINGS")
    else:
        acked = acr_h2__srv_ctl_reserve(ss)
        if (acked is None):
            return None
        else:
            writer = acr_h2__h2srvstate_writer(acked)
            send(
                writer,
                AcrH2__H2WPeerSettings(
                    acr_h2__h2settingsvals_max_frame(sv),
                    acr_h2__h2settingsvals_init_win(sv),
                    acr_h2__h2settingsvals_hdr_tbl(sv)
                )
            )
            acr_h2__srv_ctl_emit(acked, acr_h2__acr_h2_frame_settings_ack())
            return acr_h2__h2srvstate_with_got_settings(
                acr_h2__h2srvstate_with_peer_hdr_tbl(
                    acr_h2__h2srvstate_with_peer_init_win(
                        acr_h2__h2srvstate_with_peer_max_frame(acked, acr_h2__h2settingsvals_max_frame(sv)),
                        acr_h2__h2settingsvals_init_win(sv)
                    ),
                    acr_h2__h2settingsvals_hdr_tbl(sv)
                ),
                True
            )

# Dispatch one validated incoming frame on a server connection; nil ends the connection.
# local
# !caps: (!io !actors !e)
def acr_h2__srv_on_frame(ss: AcrH2__H2SrvState, frame: AcrH2__H2Frame, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap]) -> AcrH2__H2SrvState | None:
    ftype = acr_h2__h2frame_ftype(frame)
    flags = acr_h2__h2frame_flags(frame)
    sid = acr_h2__h2frame_stream_id(frame)
    payload = acr_h2__h2frame_payload(frame)
    writer = acr_h2__h2srvstate_writer(ss)
    if (acr_h2__h2srvstate_cont_sid(ss) > 0):
        return acr_h2__srv_on_continuation(ss, frame, handler)
    elif ((not al_truthy(acr_h2__h2srvstate_got_settings(ss))) and
        (not (al_num_eq(ftype, 4) and al_num_eq((flags & 1), 0)))):
        return acr_h2__srv_goaway(ss, 1, "first frame must be SETTINGS")
    elif al_num_eq(ftype, 9):
        return acr_h2__srv_goaway(ss, 1, "unexpected CONTINUATION frame")
    elif al_num_eq(ftype, 4):
        if (not al_num_eq((flags & 1), 0)):
            return ss
        else:
            return acr_h2__srv_on_settings(ss, payload)
    elif al_num_eq(ftype, 6):
        if al_num_eq((flags & 1), 0):
            return acr_h2__srv_send_ctl(ss, acr_h2__acr_h2_frame_ping(payload, True))
        else:
            return ss
    elif al_num_eq(ftype, 8):
        if al_num_eq(sid, 0):
            send(writer, AcrH2__H2WWindowUpdate(0, acr_h2__read_u31_be(payload, 0)))
            return ss
        elif al_truthy(acr_h2__srv_idle_p(ss, sid)):
            return acr_h2__srv_goaway(ss, 1, "WINDOW_UPDATE on idle stream")
        elif (sid in acr_h2__h2srvstate_active(ss)):
            send(writer, AcrH2__H2WWindowUpdate(sid, acr_h2__read_u31_be(payload, 0)))
            return ss
        else:
            return ss
    elif al_num_eq(ftype, 3):
        if al_truthy(acr_h2__srv_idle_p(ss, sid)):
            return acr_h2__srv_goaway(ss, 1, "RST_STREAM on idle stream")
        else:
            send(writer, AcrH2__H2WCancelStream(sid))
            return acr_h2__h2srvstate_with_active(
                acr_h2__srv_drop_stream(ss, sid),
                acr_h2__active_clear(acr_h2__h2srvstate_active(ss), sid, 1)
            )
    elif al_num_eq(ftype, 7):
        send(writer, AcrH2__H2WStop(None))
        acr_h2__srv_wake_reader(ss)
        return None
    elif al_num_eq(ftype, 5):
        return acr_h2__srv_goaway(ss, 1, "PUSH_PROMISE from client")
    elif al_num_eq(ftype, 1):
        return acr_h2__srv_on_headers(ss, frame, handler)
    elif al_num_eq(ftype, 0):
        return acr_h2__srv_on_data(ss, frame, handler)
    else:
        return ss

# Server connection coordinator loop: processes frames and lifecycle events without blocking on handlers.
# local
# !caps: (!io !actors !e)
def acr_h2__h2_srv_coord_loop(ss: AcrH2__H2SrvState, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap]) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrH2__H2SrvStopConn():
            send(
                acr_h2__h2srvstate_writer(ss),
                AcrH2__H2WGoAwayAndClose(acr_h2__h2srvstate_last_sid(ss), 0, "server stopping", None)
            )
            acr_h2__srv_wake_reader(ss)
            return sym("stopped")
        case AcrH2__H2SrvInEof():
            send(acr_h2__h2srvstate_writer(ss), AcrH2__H2WStop(None))
            acr_h2__srv_wake_reader(ss)
            return sym("eof")
        case AcrH2__H2SrvInErr(code, detail):
            send(
                acr_h2__h2srvstate_writer(ss),
                AcrH2__H2WGoAwayAndClose(acr_h2__h2srvstate_last_sid(ss), code, detail, None)
            )
            acr_h2__srv_wake_reader(ss)
            return sym("proto-err")
        case AcrH2__H2SrvWriterEv(sid, kind):
            return acr_h2__h2_srv_coord_loop(acr_h2__srv_apply_writer_ev(ss, sid, kind), handler)
        case AcrH2__H2SrvCtlAck():
            return acr_h2__h2_srv_coord_loop(acr_h2__h2srvstate_with_ctl_pending(
                ss,
                acr_h2__fx_max(0, al_wrap((acr_h2__h2srvstate_ctl_pending(ss) - 1)))
            ), handler)
        case AcrH2__H2SrvHandlerDone(sid):
            return acr_h2__h2_srv_coord_loop(acr_h2__h2srvstate_with_active(ss, acr_h2__active_clear(acr_h2__h2srvstate_active(ss), sid, 2)), handler)
        case AcrH2__H2SrvInFrame(frame):
            r = acr_h2__srv_on_frame(ss, frame, handler)
            if (r is None):
                return sym("closed")
            else:
                return acr_h2__h2_srv_coord_loop(acr_h2__srv_grant_credit(r), handler)

# Run the HTTP/2 server protocol over a connected transport with explicit receive body and
# concurrent-stream bounds (advertised as SETTINGS_MAX_CONCURRENT_STREAMS).
# !caps: (!io !actors !e)
def acr_h2__acr_h2_serve_transport_opts(tr: AcrH2__H2Transport, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap], max_body: int, max_streams: int) -> str:
    match acr_h2__transport_read_exact(tr, "", 24, 10000):
        case AcrH2__H2ExactEof():
            acr_h2__transport_close(tr)
            return sym("bad-preface")
        case AcrH2__H2ExactOk(pref, rest):
            if (not al_equal(pref, acr_h2__acr_h2_preface())):
                acr_h2__transport_close(tr)
                return sym("bad-preface")
            else:
                init_settings = acr_h2__acr_h2_frame_settings([cons(3, max_streams), cons(4, 65535), cons(5, 16384), cons(6, acr_h2__acr_h2_max_header_list())])
                ok_w = acr_h2__transport_write_all(tr, init_settings, 10000)
                if (not al_truthy(ok_w)):
                    acr_h2__transport_close(tr)
                    return sym("write-err")
                else:
                    coord = self()
                    writer = spawn(
                        (lambda : acr_h2__h2_writer_loop(acr_h2__make_h2wstate(
                            tr,
                            acr_h2__acr_h2_hpack_new(4096),
                            65535,
                            65535,
                            16384,
                            {},
                            None,
                            None,
                            coord,
                            None
                        ))),
                        None
                    )
                    reader: Pid[AcrH2__H2ReaderMsg] = spawn(
                        (lambda : (acr_h2__transport_watch(tr), acr_h2__h2_srv_reader_loop(tr, rest, 16384, coord, acr_h2__acr_h2_reader_window()))[-1]),
                        None
                    )
                    return acr_h2__h2_srv_coord_loop(acr_h2__make_h2srvstate(
                        writer,
                        reader,
                        acr_h2__acr_h2_hpack_new(4096),
                        {},
                        {},
                        0,
                        None,
                        None,
                        65535,
                        0,
                        0,
                        65535,
                        16384,
                        4096,
                        None,
                        max_body,
                        max_streams,
                        0,
                        acr_h2__fx_max(acr_h2__acr_h2_max_conn_buffer(), max_body),
                        0,
                        0,
                        0
                    ), handler)

# Run the HTTP/2 server protocol over an already-connected pluggable H2Transport (h2c or TLS ALPN h2).
# !caps: (!io !actors !e)
def acr_h2__acr_h2_serve_transport(tr: AcrH2__H2Transport, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap]) -> str:
    return acr_h2__acr_h2_serve_transport_opts(tr, handler, acr_h2__acr_h2_default_max_body(), 128)

# Notify all active server connection coordinators to stop gracefully.
# local
# !caps: !actors
def acr_h2__stop_all_srv_conns(conns: list[Pid[AcrH2__H2SrvCoordMsg]]) -> bool:
    if (conns is None):
        return True
    else:
        send(head(conns), AcrH2__H2SrvStopConn())
        return acr_h2__stop_all_srv_conns(tail(conns))

# After asking the accepter to stop, close every descriptor it still hands over until it confirms exit.
# local
# !caps: (!io !actors)
def acr_h2__h2_srv_mgr_drain() -> bool:
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrH2__H2MgrAccept(cfd):
                net.acr_tcp_close(cfd)
                return acr_h2__h2_srv_mgr_drain()
            case AcrH2__H2MgrAccepterDone():
                return True

# Server manager actor tracking accepted connections; on stop it drains the accepter before
# closing the listener so no accepted descriptor is ever orphaned.
# local
# !caps: (!io !actors !e)
def acr_h2__h2_srv_mgr_loop(handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap], lfd: int, max_body: int, max_streams: int, acc: Pid[AcrH2__H2AcceptMsg], conns: dict[Pid[AcrH2__H2SrvCoordMsg], bool]) -> str:
    mself = self()
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrH2__H2MgrAccept(cfd):
            cpid = spawn(
                (lambda : (acr_h2__acr_h2_serve_transport_opts(acr_h2__acr_h2_tcp_transport(cfd), handler, max_body, max_streams), send(mself, AcrH2__H2MgrConnDone(self())), sym("done"))[-1]),
                None
            )
            return acr_h2__h2_srv_mgr_loop(handler, lfd, max_body, max_streams, acc, map_put(conns, cpid, True))
        case AcrH2__H2MgrConnDone(cpid):
            return acr_h2__h2_srv_mgr_loop(handler, lfd, max_body, max_streams, acc, map_del(conns, cpid))
        case AcrH2__H2MgrAccepterDone():
            return acr_h2__h2_srv_mgr_loop(handler, lfd, max_body, max_streams, acc, conns)
        case AcrH2__H2MgrStop(reply_to):
            send(acc, AcrH2__H2AcceptStop())
            acr_h2__h2_srv_mgr_drain()
            net.acr_tcp_close(lfd)
            acr_h2__stop_all_srv_conns(map_keys(conns))
            send(reply_to, AcrH2__H2MgrStopped(mself))
            return sym("stopped")

# TCP accept loop forwarding accepted fds to the manager; the stop request is checked before every
# accept, and the manager is told when the loop has exited.
# local
# !caps: (!io !actors)
def acr_h2__h2_accept_loop(lfd: int, mgr: Pid[AcrH2__H2SrvMgrMsg]) -> str:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        cfd = net.acr_tcp_accept_opt(lfd, 200)
        if (not (cfd is None)):
            send(mgr, AcrH2__H2MgrAccept(cfd))
        return acr_h2__h2_accept_loop(lfd, mgr)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrH2__H2AcceptStop():
                send(mgr, AcrH2__H2MgrAccepterDone())
                return sym("stopped")

# Start a multiplexed HTTP/2 (h2c) server with explicit max request body and max concurrent streams.
# !caps: (!io !actors !e)
def acr_h2__acr_h2_start_opts(port: int, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap], max_body: int, max_streams: int) -> AcrH2__H2Server | None:
    lp = net.acr_tcp_listen_opt(port)
    if (lp is None):
        return None
    else:
        lfd = head(lp)
        bport = tail(lp)
        mgr = spawn(
            (lambda : (
                lambda mself:
                    (
                        lambda acc:
                            acr_h2__h2_srv_mgr_loop(handler, lfd, max_body, max_streams, acc, {})
                    )(spawn((lambda : acr_h2__h2_accept_loop(lfd, mself)), None))
            )(self())),
            None
        )
        return acr_h2__make_h2server(lfd, bport, mgr)

# Start a multiplexed HTTP/2 (h2c) server on port (0 for ephemeral) with handler and default bounds.
# !caps: (!io !actors !e)
def acr_h2__acr_h2_start(port: int, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap]) -> AcrH2__H2Server | None:
    return acr_h2__acr_h2_start_opts(port, handler, acr_h2__acr_h2_default_max_body(), 128)

# Alias for acr-h2-start matching acr_http/acr_ws naming conventions.
# !caps: (!io !actors !e)
def acr_h2__acr_h2_serve(port: int, handler: Callable[[AcrH2__H2ReqMap], AcrH2__H2RespMap]) -> AcrH2__H2Server | None:
    return acr_h2__acr_h2_start(port, handler)

# Return the bound TCP port of a running H2Server.
def acr_h2__acr_h2_port(srv: AcrH2__H2Server) -> int:
    return acr_h2__h2server_port(srv)

# Stop a running H2Server: the manager stops the accepter, closes late descriptors and the
# listener, and notifies active connections before confirming.
# !caps: (!io !actors)
def acr_h2__acr_h2_stop(srv: AcrH2__H2Server) -> bool:
    me = self()
    mgr = acr_h2__h2server_mgr(srv)
    send(mgr, AcrH2__H2MgrStop(me))
    __xar_msg = recv_timeout(10000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrH2__H2MgrStopped(from_) if al_equal(from_, mgr):
                return True

# Fail all pending client streams with res.
# local
# !caps: !actors
def acr_h2__fail_all_cli_streams(streams: dict[int, AcrH2__H2CliStream], ks: list[int], cself: Pid[AcrH2__H2ClientCmd], res: AcrH2__H2Result) -> bool:
    if (ks is None):
        return True
    else:
        sid = head(ks)
        st = streams.get(sid)
        send(acr_h2__h2clistream_reply_to(st), AcrH2__H2StreamDone(cself, sid, res))
        return acr_h2__fail_all_cli_streams(streams, tail(ks), cself, res)

# Fail all queued (never sent) client requests with res.
# local
# !caps: !actors
def acr_h2__fail_cli_queue(q: list[AcrH2__H2CliQueued], cself: Pid[AcrH2__H2ClientCmd], res: AcrH2__H2Result) -> bool:
    if (q is None):
        return True
    else:
        item = head(q)
        send(
            acr_h2__h2cliqueued_reply_to(item),
            AcrH2__H2StreamDone(cself, acr_h2__h2cliqueued_sid(item), res)
        )
        return acr_h2__fail_cli_queue(tail(q), cself, res)

# Fail every live PING waiter with a nil answer.
# local
# !caps: !actors
def acr_h2__fail_all_ping_waiters(waiters: dict[str, AcrH2__H2PingWait], ks: list[str], cself: Pid[AcrH2__H2ClientCmd]) -> bool:
    if (ks is None):
        return True
    else:
        w = waiters.get(head(ks))
        rt = acr_h2__h2pingwait_reply_to(w)
        if (not (rt is None)):
            send(rt, AcrH2__H2PingAns(cself, acr_h2__h2pingwait_token(w), None))
        return acr_h2__fail_all_ping_waiters(waiters, tail(ks), cself)

# Fail every stream, queued request, and PING waiter of a client connection.
# local
# !caps: !actors
def acr_h2__cli_fail_everything(cs: AcrH2__H2CliState, res: AcrH2__H2Result) -> bool:
    cself = self()
    streams = acr_h2__h2clistate_streams(cs)
    pings = acr_h2__h2clistate_pings(cs)
    acr_h2__fail_all_cli_streams(streams, map_keys(streams), cself, res)
    acr_h2__fail_cli_queue(acr_h2__h2clistate_queue(cs), cself, res)
    return acr_h2__fail_all_ping_waiters(pings, map_keys(pings), cself)

# Tell this connection's reader to exit, so a reader parked on credit never outlives its
# coordinator. Harmless when the reader already exited: a send to a dead actor is dropped.
# local
# !caps: !actors
def acr_h2__cli_wake_reader(cs: AcrH2__H2CliState) -> bool:
    send(acr_h2__h2clistate_reader(cs), AcrH2__H2RdStop())
    return True

# Send a connection error GOAWAY, fail everything, and end the coordinator (nil result).
# local
# !caps: !actors
def acr_h2__cli_fatal(cs: AcrH2__H2CliState, code: int, detail: str) -> AcrH2__H2CliState | None:
    send(acr_h2__h2clistate_writer(cs), AcrH2__H2WGoAwayAndClose(0, code, detail, None))
    acr_h2__cli_wake_reader(cs)
    acr_h2__cli_fail_everything(cs, AcrH2__H2Err(detail))
    return None

# Hand one control reply (PING ACK / SETTINGS ACK) to the writer under bounded credit; past
# acr-h2-max-pending-ctl unflushed replies or acr-h2-max-ctl-frames control frames from this server,
# answer GOAWAY ENHANCE_YOUR_CALM (0x0b) and end the connection rather than queueing without bound.
# local
# !caps: !actors
def acr_h2__cli_ctl_reserve(cs: AcrH2__H2CliState) -> AcrH2__H2CliState | None:
    nrecv = al_wrap((acr_h2__h2clistate_ctl_recv(cs) + 1))
    if ((acr_h2__h2clistate_ctl_pending(cs) >= acr_h2__acr_h2_max_pending_ctl()) or
        (nrecv > acr_h2__acr_h2_max_ctl_frames())):
        return acr_h2__cli_fatal(cs, 11, "control frame flood")
    else:
        return acr_h2__h2clistate_with_ctl_recv(
            acr_h2__h2clistate_with_ctl_pending(cs, al_wrap((acr_h2__h2clistate_ctl_pending(cs) + 1))),
            nrecv
        )

# Queue one reserved control reply for the writer.
# local
# !caps: !actors
def acr_h2__cli_ctl_emit(cs: AcrH2__H2CliState, wire: str) -> AcrH2__H2CliState:
    send(acr_h2__h2clistate_writer(cs), AcrH2__H2WSendCtl(wire))
    return cs

# Reserve credit for one control reply and queue it.
# local
# !caps: !actors
def acr_h2__cli_send_ctl(cs: AcrH2__H2CliState, wire: str) -> AcrH2__H2CliState | None:
    res = acr_h2__cli_ctl_reserve(cs)
    if (res is None):
        return None
    else:
        return acr_h2__cli_ctl_emit(res, wire)

# Count one consumed frame and refill the reader's credit window in batches.
# local
# !caps: !actors
def acr_h2__cli_grant_credit(cs: AcrH2__H2CliState) -> AcrH2__H2CliState:
    n = al_wrap((acr_h2__h2clistate_rd_consumed(cs) + 1))
    if (n < acr_h2__reader_refill()):
        return acr_h2__h2clistate_with_rd_consumed(cs, n)
    else:
        send(acr_h2__h2clistate_reader(cs), AcrH2__H2RdCredit(n))
        return acr_h2__h2clistate_with_rd_consumed(cs, 0)

# Send queued requests while the peer's MAX_CONCURRENT_STREAMS allows more open streams.
# local
# !caps: !actors
def acr_h2__cli_dispatch(cs: AcrH2__H2CliState) -> AcrH2__H2CliState:
    q = acr_h2__h2clistate_queue(cs)
    streams = acr_h2__h2clistate_streams(cs)
    if ((q is None) or
        al_truthy(acr_h2__h2clistate_goaway_recvd(cs)) or
        (al_len(streams) >= acr_h2__h2clistate_peer_max_streams(cs))):
        return cs
    else:
        item = head(q)
        sid = acr_h2__h2cliqueued_sid(item)
        st = acr_h2__make_h2clistream(
            acr_h2__h2cliqueued_reply_to(item),
            acr_h2__h2cliqueued_method(item),
            0,
            {},
            None,
            0,
            -1,
            65535,
            0,
            None
        )
        send(
            acr_h2__h2clistate_writer(cs),
            AcrH2__H2WSendReq(
                sid,
                acr_h2__h2cliqueued_method(item),
                acr_h2__h2cliqueued_path(item),
                acr_h2__h2clistate_scheme(cs),
                acr_h2__h2clistate_authority(cs),
                acr_h2__h2cliqueued_headers(item),
                acr_h2__h2cliqueued_body(item)
            )
        )
        return acr_h2__cli_dispatch(acr_h2__h2clistate_with_last_sent(
            acr_h2__h2clistate_with_streams(
                acr_h2__h2clistate_with_queue(cs, tail(q)),
                map_put(streams, sid, st)
            ),
            sid
        ))

# Complete stream sid with res, dropping any unsent upload body in the writer and freeing its slot.
# local
# !caps: !actors
def acr_h2__cli_stream_done(cs: AcrH2__H2CliState, sid: int, res: AcrH2__H2Result) -> AcrH2__H2CliState:
    st = acr_h2__h2clistate_streams(cs).get(sid)
    send(acr_h2__h2clistate_writer(cs), AcrH2__H2WCancelStream(sid))
    send(acr_h2__h2clistream_reply_to(st), AcrH2__H2StreamDone(self(), sid, res))
    return acr_h2__cli_dispatch(acr_h2__h2clistate_with_streams(cs, map_del(acr_h2__h2clistate_streams(cs), sid)))

# Reset stream sid with err-code and fail its caller with an H2Err detail.
# local
# !caps: !actors
def acr_h2__cli_stream_error(cs: AcrH2__H2CliState, sid: int, err_code: int, detail: str) -> AcrH2__H2CliState:
    send(acr_h2__h2clistate_writer(cs), AcrH2__H2WCancelAndReset(sid, err_code))
    return acr_h2__cli_stream_done(cs, sid, AcrH2__H2Err(detail))

# Return t when sid is a stream this client never sent (or an even server-initiated ID).
# local
def acr_h2__cli_idle_p(cs: AcrH2__H2CliState, sid: int) -> bool:
    return (al_bool(al_num_eq((sid & 1), 0)) or al_bool((sid > acr_h2__h2clistate_last_sent(cs))))

# Return t when a response body must match content-length (not HEAD, 204, or 304).
# local
def acr_h2__cli_clen_enforced(st: AcrH2__H2CliStream) -> bool:
    return (
        al_bool((acr_h2__h2clistream_clen(st) >= 0)) and
        (
            al_bool((not al_equal(acr_h2__h2clistream_method(st), "HEAD"))) and
            (
                al_bool((not al_num_eq(acr_h2__h2clistream_status(st), 204))) and
                al_bool((not al_num_eq(acr_h2__h2clistream_status(st), 304)))
            )
        )
    )

# Finish stream sid with H2Ok after verifying the received body against content-length.
# Cancel any still-open upload on sid (e.g. early trailers-only rejection) so the writer drops it.
# local
# !caps: !actors
def acr_h2__cli_complete(cs: AcrH2__H2CliState, sid: int, st: AcrH2__H2CliStream, trailers: dict[str, str]) -> AcrH2__H2CliState:
    if (al_truthy(acr_h2__cli_clen_enforced(st)) and
        (not al_num_eq(acr_h2__h2clistream_clen(st), acr_h2__h2clistream_recv_bytes(st)))):
        return acr_h2__cli_stream_error(cs, sid, 1, "content-length mismatch")
    else:
        send(acr_h2__h2clistate_writer(cs), AcrH2__H2WResetIfOpen(sid, 8))
        return acr_h2__cli_stream_done(cs, sid, AcrH2__H2Ok(
            acr_h2__h2clistream_status(st),
            acr_h2__h2clistream_headers(st),
            bytes_concat(reverse(acr_h2__h2clistream_body_chunks(st))),
            sid,
            trailers
        ))

# Handle the response HEADERS block: validate pseudo-headers, skip interim 1xx, and complete or record it.
# local
# !caps: !actors
def acr_h2__cli_on_response_headers(cs: AcrH2__H2CliState, sid: int, st: AcrH2__H2CliStream, pairs: list[tuple[str, str]], es: bool) -> AcrH2__H2CliState:
    ph = acr_h2__parse_header_block(pairs, 1)
    status = acr_h2__h2parsedheaders_status(ph)
    if (not al_equal(acr_h2__h2parsedheaders_err(ph), "")):
        return acr_h2__cli_stream_error(cs, sid, 1, ("malformed response headers: " + acr_h2__h2parsedheaders_err(ph)))
    elif (status < 200):
        if (al_truthy(es) or al_num_eq(status, 101)):
            return acr_h2__cli_stream_error(cs, sid, 1, "invalid interim response")
        else:
            return cs
    else:
        st1 = acr_h2__make_h2clistream(
            acr_h2__h2clistream_reply_to(st),
            acr_h2__h2clistream_method(st),
            status,
            acr_h2__h2parsedheaders_headers(ph),
            acr_h2__h2clistream_body_chunks(st),
            acr_h2__h2clistream_recv_bytes(st),
            acr_h2__h2parsedheaders_clen(ph),
            acr_h2__h2clistream_recv_win(st),
            acr_h2__h2clistream_recv_consumed(st),
            True
        )
        if al_truthy(es):
            return acr_h2__cli_complete(cs, sid, st1, {})
        else:
            return acr_h2__h2clistate_with_streams(cs, map_put(acr_h2__h2clistate_streams(cs), sid, st1))

# Handle trailing HEADERS: they must end the stream and hold no pseudo-headers.
# local
# !caps: !actors
def acr_h2__cli_on_trailers(cs: AcrH2__H2CliState, sid: int, st: AcrH2__H2CliStream, pairs: list[tuple[str, str]], es: bool) -> AcrH2__H2CliState:
    ph = acr_h2__parse_header_block(pairs, 2)
    if (not al_truthy(es)):
        return acr_h2__cli_stream_error(cs, sid, 1, "trailers without END_STREAM")
    elif (not al_equal(acr_h2__h2parsedheaders_err(ph), "")):
        return acr_h2__cli_stream_error(cs, sid, 1, ("malformed trailers: " + acr_h2__h2parsedheaders_err(ph)))
    else:
        return acr_h2__cli_complete(cs, sid, st, acr_h2__h2parsedheaders_headers(ph))

# Decode a complete client header block (HPACK state stays in sync for closed streams too).
# local
# !caps: !actors
def acr_h2__cli_finish_headers(cs: AcrH2__H2CliState, sid: int, hblock: str, es: bool) -> AcrH2__H2CliState | None:
    match acr_h2__acr_h2_hpack_decode(acr_h2__h2clistate_hpack(cs), hblock):
        case AcrH2__HpackErr(detail):
            return acr_h2__cli_fatal(cs, 9, detail)
        case AcrH2__HpackOk(pairs, hpack1):
            cs1 = acr_h2__h2clistate_with_hpack(cs, hpack1)
            if (not (sid in acr_h2__h2clistate_streams(cs1))):
                return cs1
            else:
                st = acr_h2__h2clistate_streams(cs1).get(sid)
                if al_truthy(acr_h2__h2clistream_headers_done(st)):
                    return acr_h2__cli_on_trailers(cs1, sid, st, pairs, es)
                else:
                    return acr_h2__cli_on_response_headers(cs1, sid, st, pairs, es)

# Clear any pending CONTINUATION accumulation.
# local
def acr_h2__cli_clear_cont(cs: AcrH2__H2CliState) -> AcrH2__H2CliState:
    return acr_h2__h2clistate_with_cont_es(
        acr_h2__h2clistate_with_cont_chunks(acr_h2__h2clistate_with_cont_sid(cs, 0), None),
        None
    )

# Handle a CONTINUATION frame while a header block is open on cont-sid.
# local
# !caps: !actors
def acr_h2__cli_on_continuation(cs: AcrH2__H2CliState, frame: AcrH2__H2Frame) -> AcrH2__H2CliState | None:
    cont_sid = acr_h2__h2clistate_cont_sid(cs)
    if ((not al_num_eq(acr_h2__h2frame_ftype(frame), 9)) or
        (not al_num_eq(acr_h2__h2frame_stream_id(frame), cont_sid))):
        return acr_h2__cli_fatal(cs, 1, "expected CONTINUATION frame")
    else:
        chunks1 = cons(acr_h2__h2frame_payload(frame), acr_h2__h2clistate_cont_chunks(cs))
        eh = al_bool((not al_num_eq((acr_h2__h2frame_flags(frame) & 4), 0)))
        if al_truthy(acr_h2__header_block_too_big(chunks1)):
            return acr_h2__cli_fatal(cs, 11, "header block too large")
        elif (not al_truthy(eh)):
            return acr_h2__h2clistate_with_cont_chunks(cs, chunks1)
        else:
            return acr_h2__cli_finish_headers(acr_h2__cli_clear_cont(cs), cont_sid, bytes_concat(reverse(chunks1)), acr_h2__h2clistate_cont_es(cs))

# Handle a DATA frame: connection flow control, idle/order checks, stream window, max-body and
# content-length enforcement, and completion on END_STREAM.
# local
# !caps: !actors
def acr_h2__cli_on_data(cs: AcrH2__H2CliState, frame: AcrH2__H2Frame) -> AcrH2__H2CliState | None:
    sid = acr_h2__h2frame_stream_id(frame)
    flags = acr_h2__h2frame_flags(frame)
    payload = acr_h2__h2frame_payload(frame)
    flen = al_len(payload)
    writer = acr_h2__h2clistate_writer(cs)
    conn_win = acr_h2__h2clistate_conn_win(cs)
    if (flen > conn_win):
        return acr_h2__cli_fatal(cs, 3, "connection receive window exceeded")
    else:
        cwin1 = al_wrap((conn_win - flen))
        ccons1 = al_wrap((acr_h2__h2clistate_conn_consumed(cs) + flen))
        upd_c = al_bool((ccons1 >= 16384))
        cs1 = acr_h2__h2clistate_with_conn_consumed(
            acr_h2__h2clistate_with_conn_win(cs, (al_wrap((cwin1 + ccons1)) if al_truthy(upd_c) else cwin1)),
            (0 if al_truthy(upd_c) else ccons1)
        )
        if al_truthy(upd_c):
            send(writer, AcrH2__H2WSendRaw(acr_h2__acr_h2_frame_window_update(0, ccons1)))
        if al_truthy(acr_h2__cli_idle_p(cs1, sid)):
            return acr_h2__cli_fatal(cs1, 1, "DATA on idle stream")
        elif (not (sid in acr_h2__h2clistate_streams(cs1))):
            return cs1
        else:
            st = acr_h2__h2clistate_streams(cs1).get(sid)
            data = acr_h2__strip_data_padding(flags, payload)
            nbytes = al_wrap((acr_h2__h2clistream_recv_bytes(st) + al_len(data)))
            es = al_bool((not al_num_eq((flags & 1), 0)))
            chunks1 = (
                acr_h2__h2clistream_body_chunks(st)
                if al_num_eq(al_len(data), 0)
                else cons(data, acr_h2__h2clistream_body_chunks(st))
            )
            swin1 = al_wrap((acr_h2__h2clistream_recv_win(st) - flen))
            scons1 = al_wrap((acr_h2__h2clistream_recv_consumed(st) + flen))
            upd_s = (al_bool((not al_truthy(es))) and al_bool((scons1 >= 16384)))
            st1 = acr_h2__make_h2clistream(
                acr_h2__h2clistream_reply_to(st),
                acr_h2__h2clistream_method(st),
                acr_h2__h2clistream_status(st),
                acr_h2__h2clistream_headers(st),
                chunks1,
                nbytes,
                acr_h2__h2clistream_clen(st),
                (al_wrap((swin1 + scons1)) if al_truthy(upd_s) else swin1),
                (0 if al_truthy(upd_s) else scons1),
                True
            )
            if (not al_truthy(acr_h2__h2clistream_headers_done(st))):
                return acr_h2__cli_stream_error(cs1, sid, 1, "DATA before response HEADERS")
            elif (flen > acr_h2__h2clistream_recv_win(st)):
                return acr_h2__cli_stream_error(cs1, sid, 3, "stream flow control error")
            elif (nbytes > acr_h2__h2clistate_max_body(cs1)):
                return acr_h2__cli_stream_error(cs1, sid, 8, "response body exceeds max-body")
            elif (al_truthy(acr_h2__cli_clen_enforced(st)) and (nbytes > acr_h2__h2clistream_clen(st))):
                return acr_h2__cli_stream_error(cs1, sid, 1, "content-length mismatch")
            elif al_truthy(es):
                return acr_h2__cli_complete(cs1, sid, st1, {})
            else:
                if al_truthy(upd_s):
                    send(writer, AcrH2__H2WSendRaw(acr_h2__acr_h2_frame_window_update(sid, scons1)))
                return acr_h2__h2clistate_with_streams(cs1, map_put(acr_h2__h2clistate_streams(cs1), sid, st1))

# Handle a non-ACK SETTINGS frame from the server, including SETTINGS_MAX_CONCURRENT_STREAMS.
# local
# !caps: !actors
def acr_h2__cli_on_settings(cs: AcrH2__H2CliState, payload: str) -> AcrH2__H2CliState | None:
    sv = acr_h2__parse_settings_loop(payload, 0, al_len(payload), acr_h2__make_h2settingsvals(
        True,
        0,
        acr_h2__h2clistate_peer_hdr_tbl(cs),
        acr_h2__h2clistate_peer_init_win(cs),
        acr_h2__h2clistate_peer_max_frame(cs),
        acr_h2__h2clistate_peer_max_streams(cs)
    ))
    if (not al_truthy(acr_h2__h2settingsvals_ok(sv))):
        return acr_h2__cli_fatal(cs, acr_h2__h2settingsvals_err_code(sv), "invalid peer SETTINGS")
    else:
        acked = acr_h2__cli_ctl_reserve(cs)
        if (acked is None):
            return None
        else:
            writer = acr_h2__h2clistate_writer(acked)
            send(
                writer,
                AcrH2__H2WPeerSettings(
                    acr_h2__h2settingsvals_max_frame(sv),
                    acr_h2__h2settingsvals_init_win(sv),
                    acr_h2__h2settingsvals_hdr_tbl(sv)
                )
            )
            acr_h2__cli_ctl_emit(acked, acr_h2__acr_h2_frame_settings_ack())
            return acr_h2__cli_dispatch(acr_h2__h2clistate_with_got_settings(
                acr_h2__h2clistate_with_peer_max_streams(
                    acr_h2__h2clistate_with_peer_hdr_tbl(
                        acr_h2__h2clistate_with_peer_init_win(
                            acr_h2__h2clistate_with_peer_max_frame(acked, acr_h2__h2settingsvals_max_frame(sv)),
                            acr_h2__h2settingsvals_init_win(sv)
                        ),
                        acr_h2__h2settingsvals_hdr_tbl(sv)
                    ),
                    acr_h2__h2settingsvals_max_streams(sv)
                ),
                True
            ))

# Fail streams above last-sid on GOAWAY, cancelling their outbound uploads in the writer.
# local
# !caps: !actors
def acr_h2__fail_streams_after_goaway(cs: AcrH2__H2CliState, ks: list[int], last_sid: int, res: AcrH2__H2Result) -> AcrH2__H2CliState:
    if (ks is None):
        return cs
    else:
        sid = head(ks)
        if (sid > last_sid):
            st = acr_h2__h2clistate_streams(cs).get(sid)
            send(acr_h2__h2clistate_writer(cs), AcrH2__H2WCancelStream(sid))
            send(acr_h2__h2clistream_reply_to(st), AcrH2__H2StreamDone(self(), sid, res))
            return acr_h2__fail_streams_after_goaway(acr_h2__h2clistate_with_streams(cs, map_del(acr_h2__h2clistate_streams(cs), sid)), tail(ks), last_sid, res)
        else:
            return acr_h2__fail_streams_after_goaway(cs, tail(ks), last_sid, res)

# Handle a GOAWAY frame: unprocessed streams and every queued request fail; no new streams open.
# local
# !caps: !actors
def acr_h2__cli_on_goaway(cs: AcrH2__H2CliState, payload: str) -> AcrH2__H2CliState:
    lsid = acr_h2__read_u31_be(payload, 0)
    ecode = acr_h2__read_u32_be(payload, 4)
    dbg = (al_sub(payload, 8, al_len(payload)) if (al_len(payload) > 8) else "")
    res = AcrH2__H2GoAwayErr(lsid, ecode, dbg)
    cs1 = acr_h2__fail_streams_after_goaway(cs, map_keys(acr_h2__h2clistate_streams(cs)), lsid, res)
    acr_h2__fail_cli_queue(acr_h2__h2clistate_queue(cs1), self(), res)
    return acr_h2__h2clistate_with_goaway_recvd(acr_h2__h2clistate_with_queue(cs1, None), True)

# Handle a PING frame: answer pings under bounded control credit and resolve the matching waiter of
# a PING ACK.
# local
# !caps: !actors
def acr_h2__cli_on_ping(cs: AcrH2__H2CliState, flags: int, payload: str) -> AcrH2__H2CliState | None:
    pings = acr_h2__h2clistate_pings(cs)
    if al_num_eq((flags & 1), 0):
        return acr_h2__cli_send_ctl(cs, acr_h2__acr_h2_frame_ping(payload, True))
    elif (not (payload in pings)):
        return cs
    else:
        w = pings.get(payload)
        rt = acr_h2__h2pingwait_reply_to(w)
        if (not (rt is None)):
            send(rt, AcrH2__H2PingAns(self(), acr_h2__h2pingwait_token(w), payload))
        return acr_h2__h2clistate_with_pings(cs, map_del(pings, payload))

# Dispatch one validated incoming frame on a client connection; nil ends the connection.
# local
# !caps: !actors
def acr_h2__cli_on_frame(cs: AcrH2__H2CliState, frame: AcrH2__H2Frame) -> AcrH2__H2CliState | None:
    ftype = acr_h2__h2frame_ftype(frame)
    flags = acr_h2__h2frame_flags(frame)
    sid = acr_h2__h2frame_stream_id(frame)
    payload = acr_h2__h2frame_payload(frame)
    writer = acr_h2__h2clistate_writer(cs)
    if (acr_h2__h2clistate_cont_sid(cs) > 0):
        return acr_h2__cli_on_continuation(cs, frame)
    elif ((not al_truthy(acr_h2__h2clistate_got_settings(cs))) and
        (not (al_num_eq(ftype, 4) and al_num_eq((flags & 1), 0)))):
        return acr_h2__cli_fatal(cs, 1, "first server frame must be SETTINGS")
    elif al_num_eq(ftype, 9):
        return acr_h2__cli_fatal(cs, 1, "unexpected CONTINUATION frame")
    elif al_num_eq(ftype, 4):
        if (not al_num_eq((flags & 1), 0)):
            return cs
        else:
            return acr_h2__cli_on_settings(cs, payload)
    elif al_num_eq(ftype, 6):
        return acr_h2__cli_on_ping(cs, flags, payload)
    elif al_num_eq(ftype, 8):
        if ((not al_num_eq(sid, 0)) and al_truthy(acr_h2__cli_idle_p(cs, sid))):
            return acr_h2__cli_fatal(cs, 1, "WINDOW_UPDATE on idle stream")
        else:
            send(writer, AcrH2__H2WWindowUpdate(sid, acr_h2__read_u31_be(payload, 0)))
            return cs
    elif al_num_eq(ftype, 3):
        if al_truthy(acr_h2__cli_idle_p(cs, sid)):
            return acr_h2__cli_fatal(cs, 1, "RST_STREAM on idle stream")
        elif (sid in acr_h2__h2clistate_streams(cs)):
            send(writer, AcrH2__H2WCancelStream(sid))
            return acr_h2__cli_stream_done(cs, sid, AcrH2__H2StreamReset(sid, acr_h2__read_u32_be(payload, 0)))
        else:
            return cs
    elif al_num_eq(ftype, 7):
        return acr_h2__cli_on_goaway(cs, payload)
    elif al_num_eq(ftype, 5):
        return acr_h2__cli_fatal(cs, 1, "PUSH_PROMISE received with ENABLE_PUSH=0")
    elif al_num_eq(ftype, 1):
        if al_truthy(acr_h2__cli_idle_p(cs, sid)):
            return acr_h2__cli_fatal(cs, 1, "HEADERS on idle stream")
        else:
            frag = acr_h2__strip_headers_envelope(flags, payload)
            es = al_bool((not al_num_eq((flags & 1), 0)))
            eh = al_bool((not al_num_eq((flags & 4), 0)))
            if (not al_truthy(eh)):
                return acr_h2__h2clistate_with_cont_es(
                    acr_h2__h2clistate_with_cont_chunks(acr_h2__h2clistate_with_cont_sid(cs, sid), [frag]),
                    es
                )
            else:
                return acr_h2__cli_finish_headers(cs, sid, frag, es)
    elif al_num_eq(ftype, 0):
        return acr_h2__cli_on_data(cs, frame)
    else:
        return cs

# Queue a new request with the next stream ID (sent as soon as a concurrency slot is free).
# local
# !caps: !actors
def acr_h2__cli_on_req(cs: AcrH2__H2CliState, reply_to: Pid[AcrH2__H2ClientReply], method: str, path: str, headers: dict[str, str], body: str) -> AcrH2__H2CliState:
    sid = acr_h2__h2clistate_next_sid(cs)
    cself = self()
    if (al_truthy(acr_h2__h2clistate_goaway_recvd(cs)) or
        (sid > 2147483647) or
        (al_len(acr_h2__h2clistate_queue(cs)) >= 4096)):
        send(reply_to, AcrH2__H2StreamStarted(cself, -1))
        return cs
    else:
        send(reply_to, AcrH2__H2StreamStarted(cself, sid))
        return acr_h2__cli_dispatch(acr_h2__h2clistate_with_next_sid(
            acr_h2__h2clistate_with_queue(
                cs,
                append(
                    acr_h2__h2clistate_queue(cs),
                    [acr_h2__make_h2cliqueued(sid, reply_to, method, path, headers, body)]
                )
            ),
            al_wrap((sid + 2))
        ))

# Return t when q holds a queued request for sid.
# local
def acr_h2__cli_queue_has(q: list[AcrH2__H2CliQueued], sid: int) -> bool:
    if (q is None):
        return None
    elif al_num_eq(acr_h2__h2cliqueued_sid(head(q)), sid):
        return True
    else:
        return acr_h2__cli_queue_has(tail(q), sid)

# Remove the queued request for sid from q.
# local
def acr_h2__cli_queue_remove(q: list[AcrH2__H2CliQueued], sid: int, acc: list[AcrH2__H2CliQueued]) -> list[AcrH2__H2CliQueued]:
    if (q is None):
        return reverse(acc)
    elif al_num_eq(acr_h2__h2cliqueued_sid(head(q)), sid):
        return acr_h2__cli_queue_remove(tail(q), sid, acc)
    else:
        return acr_h2__cli_queue_remove(tail(q), sid, cons(head(q), acc))

# Cancel stream sid locally: RST_STREAM an open stream, or drop a queued (never sent) request.
# local
# !caps: !actors
def acr_h2__cli_cancel_stream(cs: AcrH2__H2CliState, sid: int, err_code: int) -> AcrH2__H2CliState:
    if (sid in acr_h2__h2clistate_streams(cs)):
        send(acr_h2__h2clistate_writer(cs), AcrH2__H2WCancelAndReset(sid, err_code))
        return acr_h2__cli_dispatch(acr_h2__h2clistate_with_streams(cs, map_del(acr_h2__h2clistate_streams(cs), sid)))
    else:
        return acr_h2__h2clistate_with_queue(cs, acr_h2__cli_queue_remove(acr_h2__h2clistate_queue(cs), sid, None))

# Register a PING waiter; a payload already outstanding (live or stale) or more than 64
# outstanding pings are refused so ACKs always correlate with exactly one waiter.
# local
# !caps: !actors
def acr_h2__cli_on_ping_req(cs: AcrH2__H2CliState, reply_to: Pid[AcrH2__H2ClientReply], opaque8: str) -> AcrH2__H2CliState:
    pings = acr_h2__h2clistate_pings(cs)
    cself = self()
    tok = acr_h2__h2clistate_ping_seq(cs)
    if ((opaque8 in pings) or (al_len(pings) >= 64)):
        send(reply_to, AcrH2__H2PingStarted(cself, -1))
        return cs
    else:
        send(acr_h2__h2clistate_writer(cs), AcrH2__H2WSendRaw(acr_h2__acr_h2_frame_ping(opaque8, None)))
        send(reply_to, AcrH2__H2PingStarted(cself, tok))
        return acr_h2__h2clistate_with_ping_seq(
            acr_h2__h2clistate_with_pings(cs, map_put(pings, opaque8, acr_h2__make_h2pingwait(tok, reply_to))),
            al_wrap((tok + 1))
        )

# Mark the waiter holding token as stale so its late ACK is absorbed without answering anyone.
# local
def acr_h2__cli_ping_cancel_loop(pings: dict[str, AcrH2__H2PingWait], ks: list[str], tok: int) -> dict[str, AcrH2__H2PingWait]:
    if (ks is None):
        return pings
    else:
        w = pings.get(head(ks))
        if al_num_eq(acr_h2__h2pingwait_token(w), tok):
            return map_put(pings, head(ks), acr_h2__make_h2pingwait(tok, None))
        else:
            return acr_h2__cli_ping_cancel_loop(pings, tail(ks), tok)

# Client connection coordinator loop: multiplexes streams, flow control, PING, RST_STREAM, and GOAWAY.
# local
# !caps: !actors
def acr_h2__h2_cli_coord_loop(cs: AcrH2__H2CliState) -> str:
    cself = self()
    writer = acr_h2__h2clistate_writer(cs)
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrH2__H2CliReq(reply_to, method, path, headers, body):
            return acr_h2__h2_cli_coord_loop(acr_h2__cli_on_req(cs, reply_to, method, path, headers, body))
        case AcrH2__H2CliPing(reply_to, opaque8):
            return acr_h2__h2_cli_coord_loop(acr_h2__cli_on_ping_req(cs, reply_to, opaque8))
        case AcrH2__H2CliPingCancel(tok):
            pings = acr_h2__h2clistate_pings(cs)
            return acr_h2__h2_cli_coord_loop(acr_h2__h2clistate_with_pings(cs, acr_h2__cli_ping_cancel_loop(pings, map_keys(pings), tok)))
        case AcrH2__H2CliReset(reply_to, sid, err_code):
            known = (
                True
                if (sid in acr_h2__h2clistate_streams(cs))
                else acr_h2__cli_queue_has(acr_h2__h2clistate_queue(cs), sid)
            )
            send(reply_to, AcrH2__H2ResetAns(cself, known))
            return acr_h2__h2_cli_coord_loop(acr_h2__cli_cancel_stream(cs, sid, err_code))
        case AcrH2__H2CliCancel(sid):
            return acr_h2__h2_cli_coord_loop(acr_h2__cli_cancel_stream(cs, sid, 8))
        case AcrH2__H2CliWriterEv(sid, kind):
            if (al_num_eq(kind, 1) and (sid in acr_h2__h2clistate_streams(cs))):
                return acr_h2__h2_cli_coord_loop(acr_h2__cli_stream_done(cs, sid, AcrH2__H2StreamReset(sid, 3)))
            else:
                return acr_h2__h2_cli_coord_loop(cs)
        case AcrH2__H2CliCtlAck():
            return acr_h2__h2_cli_coord_loop(acr_h2__h2clistate_with_ctl_pending(
                cs,
                acr_h2__fx_max(0, al_wrap((acr_h2__h2clistate_ctl_pending(cs) - 1)))
            ))
        case AcrH2__H2CliClose(reply_to):
            monitor(writer)
            send(writer, AcrH2__H2WGoAwayAndClose(0, 0, "client close", None))
            __xar_msg_2 = recv_timeout(2000)  # recv-match
            if __xar_msg_2 is None:
                None
            else:
                __xar_m = __xar_msg_2[1]
                match __xar_m:
                    case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, writer)):
                        True
            acr_h2__cli_wake_reader(cs)
            acr_h2__cli_fail_everything(cs, AcrH2__H2Err("client closed"))
            send(reply_to, AcrH2__H2CloseAns(cself, True))
            return sym("closed")
        case AcrH2__H2CliInEof():
            send(writer, AcrH2__H2WStop(None))
            acr_h2__cli_wake_reader(cs)
            acr_h2__cli_fail_everything(cs, AcrH2__H2Err("connection closed"))
            return sym("eof")
        case AcrH2__H2CliInErr(code, detail):
            send(writer, AcrH2__H2WGoAwayAndClose(0, code, detail, None))
            acr_h2__cli_wake_reader(cs)
            acr_h2__cli_fail_everything(cs, AcrH2__H2Err(detail))
            return sym("proto-err")
        case AcrH2__H2CliInFrame(frame):
            r = acr_h2__cli_on_frame(cs, frame)
            if (r is None):
                return sym("closed")
            else:
                return acr_h2__h2_cli_coord_loop(acr_h2__cli_grant_credit(r))

# Establish an HTTP/2 client connection over a transport with an explicit response body bound;
# the coordinator owns its writer (to receive stream lifecycle events) and reader.
# !caps: (!io !actors)
def acr_h2__acr_h2_connect_transport_opts(tr: AcrH2__H2Transport, authority: str, scheme: str, max_body: int) -> AcrH2__H2Client | None:
    init_wire = (acr_h2__acr_h2_preface() + acr_h2__acr_h2_frame_settings([cons(2, 0), cons(4, 65535), cons(5, 16384), cons(6, acr_h2__acr_h2_max_header_list())]))
    ok = acr_h2__transport_write_all(tr, init_wire, 10000)
    if (not al_truthy(ok)):
        acr_h2__transport_close(tr)
        return None
    else:
        coord = spawn(
            (lambda : (
                lambda cself:
                    (
                        lambda writer:
                            (
                                lambda reader:
                                    acr_h2__h2_cli_coord_loop(acr_h2__make_h2clistate(
                                        writer,
                                        reader,
                                        authority,
                                        scheme,
                                        1,
                                        0,
                                        acr_h2__acr_h2_hpack_new(4096),
                                        {},
                                        None,
                                        {},
                                        0,
                                        0,
                                        None,
                                        None,
                                        65535,
                                        0,
                                        65535,
                                        16384,
                                        4096,
                                        2147483647,
                                        None,
                                        None,
                                        max_body,
                                        0,
                                        0,
                                        0
                                    ))
                            )(spawn(
                                    (lambda : (acr_h2__transport_watch(tr), acr_h2__h2_cli_reader_loop(tr, "", 16384, cself, acr_h2__acr_h2_reader_window()))[-1]),
                                    None
                                ))
                    )(spawn(
                            (lambda : acr_h2__h2_writer_loop(acr_h2__make_h2wstate(
                                tr,
                                acr_h2__acr_h2_hpack_new(4096),
                                65535,
                                65535,
                                16384,
                                {},
                                None,
                                None,
                                None,
                                cself
                            ))),
                            None
                        ))
            )(self())),
            None
        )
        return acr_h2__make_h2client(coord, authority, scheme)

# Establish an HTTP/2 client connection over an existing pluggable H2Transport (h2c or TLS ALPN h2).
# !caps: (!io !actors)
def acr_h2__acr_h2_connect_transport(tr: AcrH2__H2Transport, authority: str, scheme: str) -> AcrH2__H2Client | None:
    return acr_h2__acr_h2_connect_transport_opts(tr, authority, scheme, acr_h2__acr_h2_default_max_body())

# Connect a cleartext HTTP/2 (h2c) client to host:port with an explicit response body bound.
# !caps: (!io !actors)
def acr_h2__acr_h2_connect_opts(host: str, port: int, max_body: int) -> AcrH2__H2Client | None:
    fd = net.acr_tcp_connect_opt(host, port, 10000)
    if (fd is None):
        return None
    else:
        return acr_h2__acr_h2_connect_transport_opts(acr_h2__acr_h2_tcp_transport(fd), (host + ":" + str(port)), "http", max_body)

# Connect a cleartext HTTP/2 (h2c) client to host:port over ACR non-blocking TCP.
# !caps: (!io !actors)
def acr_h2__acr_h2_connect(host: str, port: int) -> AcrH2__H2Client | None:
    return acr_h2__acr_h2_connect_opts(host, port, acr_h2__acr_h2_default_max_body())

# Start an asynchronous HTTP/2 request on client, returning an H2StreamHandle immediately.
# !caps: !actors
def acr_h2__acr_h2_request_async(client: AcrH2__H2Client, method: str, path: str, headers: dict[str, str], body: str) -> AcrH2__H2StreamHandle:
    me = self()
    coord = acr_h2__h2client_coord(client)
    send(coord, AcrH2__H2CliReq(me, method, path, headers, body))
    sid = (
        lambda __xar_msg:
            (
                -1
                if (__xar_msg is None)
                else (
                    lambda __xar_m:
                        (
                            (lambda from_, s: s)(__xar_m.from_, __xar_m.sid)
                            if (isinstance(__xar_m, AcrH2__H2StreamStarted) and (lambda from_, s: al_equal(from_, coord))(__xar_m.from_, __xar_m.sid))
                            else None
                        )
                )(__xar_msg[1])
            )
    )(recv_timeout(10000))
    return acr_h2__make_h2streamhandle(sid, coord)

# Wait up to timeout-ms for an asynchronous HTTP/2 stream handle to complete (the handle stays usable).
# !caps: !actors
def acr_h2__acr_h2_await(handle: AcrH2__H2StreamHandle, timeout_ms: int) -> AcrH2__H2Result:
    sid = acr_h2__h2streamhandle_stream_id(handle)
    coord = acr_h2__h2streamhandle_coord(handle)
    if (sid < 0):
        return AcrH2__H2Err("stream failed to start")
    else:
        __xar_msg = recv_timeout(timeout_ms)  # recv-match
        if __xar_msg is None:
            return AcrH2__H2Err("request timeout")
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrH2__H2StreamDone(from_, rsid, res) if (al_equal(from_, coord) and al_num_eq(rsid, sid)):
                    return res

# Perform a synchronous request with a deadline; on timeout the stream is cancelled (RST_STREAM
# CANCEL or dequeued) so no orphaned stream state remains.
# !caps: !actors
def acr_h2__acr_h2_request_timeout(client: AcrH2__H2Client, method: str, path: str, headers: dict[str, str], body: str, timeout_ms: int) -> AcrH2__H2Result:
    h = acr_h2__acr_h2_request_async(client, method, path, headers, body)
    r = acr_h2__acr_h2_await(h, timeout_ms)
    match r:
        case AcrH2__H2Err(d):
            if (al_equal(d, "request timeout") and (acr_h2__h2streamhandle_stream_id(h) >= 0)):
                send(acr_h2__h2streamhandle_coord(h), AcrH2__H2CliCancel(acr_h2__h2streamhandle_stream_id(h)))
            return r
        case _:
            return r

# Perform a synchronous HTTP/2 request on client (30 s deadline) and return its H2Result.
# !caps: !actors
def acr_h2__acr_h2_request(client: AcrH2__H2Client, method: str, path: str, headers: dict[str, str], body: str) -> AcrH2__H2Result:
    return acr_h2__acr_h2_request_timeout(client, method, path, headers, body, 30000)

# Cancel an active or queued client stream (RST_STREAM err-code, e.g. 8 for CANCEL, when open);
# returns nil for unknown or already finished streams.
# !caps: !actors
def acr_h2__acr_h2_reset_stream(client: AcrH2__H2Client, stream_id: int, err_code: int) -> bool:
    me = self()
    coord = acr_h2__h2client_coord(client)
    send(coord, AcrH2__H2CliReset(me, stream_id, err_code))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrH2__H2ResetAns(from_, ok) if al_equal(from_, coord):
                return ok

# Send an HTTP/2 PING with an 8-byte opaque payload and wait up to timeout-ms for its ACK; returns
# nil on timeout (the waiter is then marked stale), when the same payload is still outstanding, or
# when 64 pings are already outstanding.
# !caps: !actors
def acr_h2__acr_h2_ping(client: AcrH2__H2Client, opaque8: str, timeout_ms: int) -> str | None:
    if (not al_num_eq(al_len(opaque8), 8)):
        return None
    else:
        me = self()
        coord = acr_h2__h2client_coord(client)
        send(coord, AcrH2__H2CliPing(me, opaque8))
        tok = (
            lambda __xar_msg:
                (
                    -1
                    if (__xar_msg is None)
                    else (
                        lambda __xar_m:
                            (
                                (lambda from_, tk: tk)(__xar_m.from_, __xar_m.token)
                                if (isinstance(__xar_m, AcrH2__H2PingStarted) and (lambda from_, tk: al_equal(from_, coord))(__xar_m.from_, __xar_m.token))
                                else None
                            )
                    )(__xar_msg[1])
                )
        )(recv_timeout(5000))
        if (tok < 0):
            return None
        else:
            __xar_msg = recv_timeout(timeout_ms)  # recv-match
            if __xar_msg is None:
                send(coord, AcrH2__H2CliPingCancel(tok))
                return None
            else:
                __xar_m = __xar_msg[1]
                match __xar_m:
                    case AcrH2__H2PingAns(from_, tk, ans) if (al_equal(from_, coord) and al_num_eq(tk, tok)):
                        return ans

# Gracefully close an HTTP/2 client connection by sending GOAWAY(NO_ERROR) and closing transport;
# returns nil at once when the connection already ended (coordinator down).
# !caps: !actors
def acr_h2__acr_h2_close(client: AcrH2__H2Client) -> bool:
    me = self()
    coord = acr_h2__h2client_coord(client)
    monitor(coord)
    send(coord, AcrH2__H2CliClose(me))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrH2__H2CloseAns(from_, ok) if al_equal(from_, coord):
                return ok
            case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, coord)):
                return None

