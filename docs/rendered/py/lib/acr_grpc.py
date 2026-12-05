# [Alien pure view (python) | 252 fns, 28 structs | 121 effectful]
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
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_grpc

# export: grpc-ok, grpc-cancelled, grpc-unknown, grpc-invalid-argument, grpc-deadline-exceeded, grpc-not-found, grpc-already-exists, grpc-permission-denied, grpc-resource-exhausted, grpc-failed-precondition, grpc-aborted, grpc-out-of-range, grpc-unimplemented, grpc-internal, grpc-unavailable, grpc-data-loss, grpc-unauthenticated, grpc-status-name, grpc-code, grpctlsctl, grpctlskeyupdate, grpctlslink, make-grpctlslink, grpctlslink-transport, grpctlslink-ctl, grpctlslink-cipher, grpctlslink-alpn, grpctlslink-peer-cert, grpcreply, make-grpcreply, grpcreply-payload, grpcreply-status, grpcreply-message, grpcreply-trailers, grpcstatus, make-grpcstatus, grpcstatus-status, grpcstatus-message, grpcstatus-trailers, grpcunaryfn, grpcstreamfn, grpcemitter, grpc-emit, grpcroutes, make-grpcroutes, grpcroutes-unary, grpcroutes-stream, grpcresponse, make-grpcresponse, grpcresponse-status, grpcresponse-message, grpcresponse-payload, grpcresponse-headers, grpcresponse-trailers, grpcstreamresponse, make-grpcstreamresponse, grpcstreamresponse-status, grpcstreamresponse-message, grpcstreamresponse-messages, grpcstreamresponse-headers, grpcstreamresponse-trailers, grpcserveropts, make-grpcserveropts, grpcserveropts-max-recv, grpcserveropts-max-send, grpcserveropts-max-streams, grpcserveropts-max-handler-ms, grpcserveropts-acceptors, grpcserveropts-handshake-ms, grpcserveropts-idle-ms, grpc-max-message, grpcclient, grpcclient-h2, grpcclient-transport, grpcclient-ctl, grpcclient-authority, grpcclient-cipher, grpcclient-alpn, grpcclient-peer-cert, grpcserver, grpcserver-port, grpc-reply-full, grpc-ok, grpc-error, grpc-status-ok, grpc-status-error, grpc-new-routes, grpc-route-unary, grpc-route-stream, grpc-default-server-opts, grpc-pct-encode, grpc-pct-decode, grpc-base64-encode, grpc-base64-decode, grpc-binary-metadata-values, grpc-parse-timeout, grpc-format-timeout, grpc-http-status-to-code, grpc-h2-tls-transport, grpc-h2-start-tls, grpc-h2-connect-tls, grpc-h2-tls-rekey, grpc-server-start, grpc-server-start-opts, grpc-server-start-tls, grpc-server-start-tls-opts, gsmsg, gsdispatchof, grpc-dispatch-unary, grpc-dispatch-stream, grpc-server-start-dispatch-opts, grpc-server-start-dispatch-tls-opts, grpc-server-port, grpc-server-stop, grpc-connect, grpc-connect-tls, grpc-call, grpc-call-stream, grpc-call-raw, grpc-rekey, grpc-close

import acr_net as net

import acr_h2 as h2

import acr_tls as tls

import acr_proto as pb

import acr_supervisor as sup

import result

# gRPC status 0: the call completed successfully.
def acr_grpc__grpc_ok() -> int:
    return 0

# gRPC status 1: the call was cancelled (typically by the caller).
def acr_grpc__grpc_cancelled() -> int:
    return 1

# gRPC status 2: unknown error (also used for unmapped HTTP statuses and crashed handlers).
def acr_grpc__grpc_unknown() -> int:
    return 2

# gRPC status 3: the client supplied an invalid argument.
def acr_grpc__grpc_invalid_argument() -> int:
    return 3

# gRPC status 4: the deadline expired before the call completed.
def acr_grpc__grpc_deadline_exceeded() -> int:
    return 4

# gRPC status 5: a requested entity was not found.
def acr_grpc__grpc_not_found() -> int:
    return 5

# gRPC status 6: the entity the client tried to create already exists.
def acr_grpc__grpc_already_exists() -> int:
    return 6

# gRPC status 7: the caller lacks permission for the operation.
def acr_grpc__grpc_permission_denied() -> int:
    return 7

# gRPC status 8: a resource (such as the message size bound) was exhausted.
def acr_grpc__grpc_resource_exhausted() -> int:
    return 8

# gRPC status 9: the system is not in a state required for the operation.
def acr_grpc__grpc_failed_precondition() -> int:
    return 9

# gRPC status 10: the operation was aborted (concurrency conflict).
def acr_grpc__grpc_aborted() -> int:
    return 10

# gRPC status 11: the operation was attempted past the valid range.
def acr_grpc__grpc_out_of_range() -> int:
    return 11

# gRPC status 12: the method is not implemented or not registered.
def acr_grpc__grpc_unimplemented() -> int:
    return 12

# gRPC status 13: an internal invariant (including wire framing) was broken.
def acr_grpc__grpc_internal() -> int:
    return 13

# gRPC status 14: the service is unavailable (transport failure, refused stream, GOAWAY).
def acr_grpc__grpc_unavailable() -> int:
    return 14

# gRPC status 15: unrecoverable data loss or corruption.
def acr_grpc__grpc_data_loss() -> int:
    return 15

# gRPC status 16: the request lacks valid authentication credentials.
def acr_grpc__grpc_unauthenticated() -> int:
    return 16

# Canonical upper-case name of a gRPC status code, or "CODE_<n>" for codes outside 0..16.
def acr_grpc__grpc_status_name(code: int) -> str:
    names = [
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
        "UNAUTHENTICATED"
    ]
    if ((code >= 0) and (code <= 16)):
        return nth(code, names)
    else:
        return ("CODE_" + str(code))

# Status code for a lowercase symbol name ('ok, 'cancelled, 'unknown, 'invalid-argument,
# 'deadline-exceeded, 'not-found, ..., 'unauthenticated), or -1 for an unknown name.
def acr_grpc__grpc_code(name: str) -> int:
    names = [
        sym("ok"),
        sym("cancelled"),
        sym("unknown"),
        sym("invalid-argument"),
        sym("deadline-exceeded"),
        sym("not-found"),
        sym("already-exists"),
        sym("permission-denied"),
        sym("resource-exhausted"),
        sym("failed-precondition"),
        sym("aborted"),
        sym("out-of-range"),
        sym("unimplemented"),
        sym("internal"),
        sym("unavailable"),
        sym("data-loss"),
        sym("unauthenticated")
    ]
    return acr_grpc__code_index(names, name, 0)

# Position of name in names from i, or -1.
# local
def acr_grpc__code_index(names: list[str], name: str, i: int) -> int:
    if (names is None):
        return -1
    elif al_eq(head(names), name):
        return i
    else:
        return acr_grpc__code_index(tail(names), name, al_wrap((i + 1)))

# Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol.
@dataclass(frozen=True)
class AcrGrpc__GrpcTlsKeyUpdate:
    request_peer: bool

@dataclass(frozen=True)
class AcrGrpc__GrpcTlsPeerUpdated:
    pass

AcrGrpc__GrpcTlsCtl = AcrGrpc__GrpcTlsKeyUpdate | AcrGrpc__GrpcTlsPeerUpdated

# An established TLS 1.3 ALPN h2 link: the actor-backed H2 transport, the writer's control handle,
# and the negotiated cipher suite, ALPN protocol and peer certificate (DER, "" when none).
@dataclass(frozen=True)
class AcrGrpc__GrpcTlsLink:
    transport: h2.H2transport
    ctl: Pid[AcrGrpc__GrpcTlsCtl]
    cipher: int
    alpn: str
    peer_cert: str

# Unary handler result: response message bytes (sent only when status is GRPC-OK), status code,
# status message, and custom trailing metadata.
@dataclass(frozen=True)
class AcrGrpc__GrpcReply:
    payload: str
    status: int
    message: str
    trailers: dict[str, str]

# Final status of a server-streaming handler (its messages were already sent by emit).
@dataclass(frozen=True)
class AcrGrpc__GrpcStatus:
    status: int
    message: str
    trailers: dict[str, str]

# Unary method implementation: (request bytes, metadata) -> GrpcReply.
type AcrGrpc__GrpcUnaryFn = Callable[[str, dict[str, str]], AcrGrpc__GrpcReply]

# Handle given to a server-streaming handler for sending response messages with grpc-emit.
@dataclass(frozen=True)
class AcrGrpc__GrpcEmitter:
    coord: Pid[AcrGrpc__GsMsg]
    sid: int
    me: Pid[AcrGrpc__GsAck]

# Server-streaming method implementation: (request bytes, metadata, emitter) -> GrpcStatus.
type AcrGrpc__GrpcStreamFn = Callable[[str, dict[str, str], AcrGrpc__GrpcEmitter], AcrGrpc__GrpcStatus]

# Route tables keyed by "/<service>/<method>" for unary and server-streaming methods.
@dataclass(frozen=True)
class AcrGrpc__GrpcRoutes:
    unary: dict[str, AcrGrpc__GrpcUnaryFn]
    stream: dict[str, AcrGrpc__GrpcStreamFn]

# Outcome of a unary call: status code, decoded grpc-message, response message bytes ("" unless OK),
# initial response headers, and trailers (empty for trailers-only responses).
@dataclass(frozen=True)
class AcrGrpc__GrpcResponse:
    status: int
    message: str
    payload: str
    headers: dict[str, str]
    trailers: dict[str, str]

# Outcome of a server-streaming call: like GrpcResponse but with every received message in order.
@dataclass(frozen=True)
class AcrGrpc__GrpcStreamResponse:
    status: int
    message: str
    messages: list[str]
    headers: dict[str, str]
    trailers: dict[str, str]

# Server bounds: message sizes (clamped to the 16 MiB framing limit), streams per connection, RPC
# lifetime (0 = only grpc-timeout), acceptors (kept for compatibility; TLS servers now run one accept
# loop with a handshake actor per socket, at most 256 at once), handshake timeout, and the idle budget:
# a connection with no running handler that makes no request or response progress for idle-ms is
# closed with GOAWAY, and a stalled incomplete request is cancelled. 256 live connections per server.
@dataclass(frozen=True)
class AcrGrpc__GrpcServerOpts:
    max_recv: int
    max_send: int
    max_streams: int
    max_handler_ms: int
    acceptors: int
    handshake_ms: int
    idle_ms: int

# A connected gRPC client: the multiplexed HTTP/2 client, its transport, the TLS control handle (nil
# for h2c), and the negotiated TLS metadata (cipher 0 and "" fields for h2c).
@dataclass(frozen=True)
class AcrGrpc__GrpcClient:
    h2: h2.H2client
    transport: h2.H2transport
    ctl: Pid[AcrGrpc__GrpcTlsCtl] | None
    authority: str
    cipher: int
    alpn: str
    peer_cert: str

# Running gRPC server handle.
@dataclass(frozen=True)
class AcrGrpc__GrpcServer:
    lfd: int
    port: int
    mgr: Pid[AcrGrpc__GsMgrMsg]

# Messages handled by a server connection coordinator: frames and end-of-input from its reader,
# streamed messages and final statuses from handler actors, and the stop signal.
@dataclass(frozen=True)
class AcrGrpc__GsInFrame:
    frame: h2.H2frame
    at_ns: int

@dataclass(frozen=True)
class AcrGrpc__GsInEnd:
    code: int
    detail: str

@dataclass(frozen=True)
class AcrGrpc__GsEmit:
    sid: int
    data: str
    reply_to: Pid[AcrGrpc__GsAck]
    token: int

@dataclass(frozen=True)
class AcrGrpc__GsEmitCancel:
    sid: int
    token: int

@dataclass(frozen=True)
class AcrGrpc__GsFinish:
    sid: int
    status: int
    message: str
    payload: str
    unary: bool
    trailers: dict[str, str]

@dataclass(frozen=True)
class AcrGrpc__GsStop:
    pass

AcrGrpc__GsMsg = AcrGrpc__GsInFrame | AcrGrpc__GsInEnd | AcrGrpc__GsEmit | AcrGrpc__GsEmitCancel | AcrGrpc__GsFinish | AcrGrpc__GsStop

# Acknowledgement to a streaming handler's emit: t once the message is queued within the bound.
@dataclass(frozen=True)
class AcrGrpc__GsAckOk:
    token: int
    ok: bool

AcrGrpc__GsAck = AcrGrpc__GsAckOk

# The coordinator admits just one frame at a time from the reader.
@dataclass(frozen=True)
class AcrGrpc__GsReadNext:
    pass

AcrGrpc__GsReadAck = AcrGrpc__GsReadNext

# Messages to a handler watcher: the handler finished, or the stream was cancelled.
@dataclass(frozen=True)
class AcrGrpc__GsHandlerFin:
    pass

@dataclass(frozen=True)
class AcrGrpc__GsWatchCancel:
    pass

AcrGrpc__GsWatchMsg = AcrGrpc__GsHandlerFin | AcrGrpc__GsWatchCancel

# Messages handled by the server manager actor that owns every live connection.
@dataclass(frozen=True)
class AcrGrpc__GsMgrAccept:
    tr: h2.H2transport
    peer_cert: str
    acceptor: Pid[AcrGrpc__GsAcceptAck]
    deadline: int

@dataclass(frozen=True)
class AcrGrpc__GsMgrAcceptorDone:
    pass

@dataclass(frozen=True)
class AcrGrpc__GsMgrStop:
    reply_to: Pid[AcrGrpc__GsMgrReply]

AcrGrpc__GsMgrMsg = AcrGrpc__GsMgrAccept | AcrGrpc__GsMgrAcceptorDone | AcrGrpc__GsMgrStop

# Report from a TLS handshake actor to its accept loop: its socket is no longer the loop's to close.
@dataclass(frozen=True)
class AcrGrpc__GsHsDone:
    acceptor: Pid[AcrGrpc__GsAcceptAck]

AcrGrpc__GsPoolMsg = AcrGrpc__GsHsDone

# Acknowledgement transfers transport ownership; the acceptor closes on refusal or timeout.
@dataclass(frozen=True)
class AcrGrpc__GsAcceptAcked:
    deadline: int
    owned: bool

AcrGrpc__GsAcceptAck = AcrGrpc__GsAcceptAcked

# Reply from the server manager once shutdown completed.
@dataclass(frozen=True)
class AcrGrpc__GsMgrStopped:
    ok: bool

AcrGrpc__GsMgrReply = AcrGrpc__GsMgrStopped

# Per-stream server state: request path, headers and body chunks, receive window accounting,
# dispatch and watcher, send window, queued response bytes, pending trailers, an emit waiter, the
# RPC deadline, and when the stream last received request bytes (for stalled-request cancellation).
@dataclass(frozen=True)
class AcrGrpc__GsStream:
    path: str
    headers: dict[str, str]
    chunks: list[str]
    recv_bytes: int
    recv_win: int
    unacked: int
    remote_closed: bool
    watcher: Pid[AcrGrpc__GsWatchMsg] | None
    send_win: int
    resp_started: bool
    out: list[str]
    out_off: int
    out_bytes: int
    trailers: list[tuple[str, str]] | None
    finished: bool
    waiter: tuple[Pid[AcrGrpc__GsAck], int] | None
    deadline: int
    rx_at: int

# Dispatch thunk of a running server: starts the method registered at path for one stream, in the
# handler actor itself. The !e parameter publishes the route table's handler capabilities, so the
# whole connection engine starts handlers statically instead of through a dynamic call.
type AcrGrpc__GsDispatchOf = Callable[[Pid[AcrGrpc__GsMsg], int, str, str, dict[str, str]], bool]

# Server connection coordinator state threaded through its actor loop; wbuf holds wire bytes
# (newest first) written once per handled message. progress-at is the last progress event (first
# SETTINGS, handler start or finish, response DATA, or gs-rx-unit request body bytes); activity counts
# those events and rx-progress the body bytes since the last unit. watchers holds every live handler
# watcher, including cancelled ones.
@dataclass(frozen=True)
class AcrGrpc__GsConn:
    tr: h2.H2transport
    dec: h2.Hpackctx
    enc: h2.Hpackctx
    streams: dict[int, AcrGrpc__GsStream]
    last_sid: int
    cont_sid: int
    cont_chunks: list[str]
    cont_es: bool
    conn_recv_win: int
    conn_unacked: int
    conn_send_win: int
    peer_init_win: int
    peer_max_frame: int
    got_settings: bool
    goaway_in: bool
    wbuf: list[str]
    routes_dispatch: AcrGrpc__GsDispatchOf
    routes_paths: dict[str, bool]
    opts: AcrGrpc__GrpcServerOpts
    peer_cert: str
    preface_until: int
    cont_at: int
    progress_at: int
    activity: int
    rx_progress: int
    watchers: dict[Pid[AcrGrpc__GsWatchMsg], bool]

# Validated request header block: err is "" when well-formed.
@dataclass(frozen=True)
class AcrGrpc__GsReqHdrs:
    err: str
    pseudo: dict[str, str]
    headers: dict[str, str]

# Result of applying a SETTINGS payload: err is 0 or an HTTP/2 error code.
@dataclass(frozen=True)
class AcrGrpc__GsSet:
    err: int
    st: AcrGrpc__GsConn

# Result of one round-robin DATA drain pass.
@dataclass(frozen=True)
class AcrGrpc__GsPass:
    st: AcrGrpc__GsConn
    progressed: bool

# Smaller of two integers.
# local
def acr_grpc__imin(a: int, b: int) -> int:
    if (a < b):
        return a
    else:
        return b

# Convert a monotonic deadline to a receive timeout without expiring early.
# local
def acr_grpc__ms_until(deadline: int, now: int) -> int:
    if (deadline <= now):
        return 0
    else:
        return acr_grpc__ceil_div(al_wrap((deadline - now)), 1000000)

# Emit a flat concatenation of octets, most significant first, for fixed-width wire fields.
# macro
def acr_grpc__grpc_be_bytes(value, width):
    octets = (lambda self, i, acc: (
        acc
        if al_num_eq(i, width)
        else (
            lambda v:
                self(self, (i + 1), cons([sym("bytes-byte"), [sym("fxand"), v, 255]], acc))
        )((value if al_num_eq(i, 0) else [sym("fxshr"), value, (i * 8)]))
    ))
    return cons(sym("cat"), octets(octets, 0, None))

# Encode v as 4 big-endian bytes.
# local
def acr_grpc__u32_be(v: int) -> str:
    return acr_grpc__grpc_be_bytes(v, 4)

# Encode v as 2 big-endian bytes.
# local
def acr_grpc__u16_be(v: int) -> str:
    return acr_grpc__grpc_be_bytes(v, 2)

# Read a big-endian 16-bit integer at off.
# local
def acr_grpc__rd_u16(s: str, off: int) -> int:
    return (al_wrap((al_at(s, off) << 8)) | al_at(s, al_wrap((off + 1))))

# Read a big-endian 32-bit integer at off.
# local
def acr_grpc__rd_u32(s: str, off: int) -> int:
    return (al_wrap((al_at(s, off) << 24)) | (al_wrap((al_at(s, al_wrap((off + 1))) << 16)) | (al_wrap((al_at(s, al_wrap((off + 2))) << 8)) | al_at(s, al_wrap((off + 3))))))

# True when s begins with prefix.
# local
def acr_grpc__starts_with(s: str, prefix: str) -> bool:
    return (al_bool((al_len(s) >= al_len(prefix))) and al_equal(al_sub(s, 0, al_len(prefix)), prefix))

# True when s ends with suffix.
# local
def acr_grpc__ends_with(s: str, suffix: str) -> bool:
    n = al_len(s)
    k = al_len(suffix)
    return (al_bool((n >= k)) and al_equal(al_sub(s, al_wrap((n - k)), n), suffix))

# Upper-case hexadecimal digit for a nibble.
# local
def acr_grpc__hex_char(n: int) -> str:
    return al_sub("0123456789ABCDEF", n, al_wrap((n + 1)))

# Value of an ASCII hexadecimal digit, or -1.
# local
def acr_grpc__hex_val(c: int) -> int:
    if ((c >= 48) and (c <= 57)):
        return al_wrap((c - 48))
    elif ((c >= 65) and (c <= 70)):
        return al_wrap((c - 55))
    elif ((c >= 97) and (c <= 102)):
        return al_wrap((c - 87))
    else:
        return -1

# Percent-encode bytes outside printable ASCII and '%' (gRPC grpc-message encoding), plus a leading
# or trailing space, which RFC 9113 Section 8.2.1 forbids at the edges of a field value.
# local
def acr_grpc__pct_enc_loop(s: str, i: int, n: int, acc: list[str]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        return acr_grpc__pct_enc_loop(s, al_wrap((i + 1)), n, cons(
            (
                ("%" + acr_grpc__hex_char((c >> 4)) + acr_grpc__hex_char((c & 15)))
                if ((c < 32) or
                    (c > 126) or
                    al_num_eq(c, 37) or
                    (al_num_eq(c, 32) and (al_num_eq(i, 0) or al_num_eq(i, al_wrap((n - 1))))))
                else al_sub(s, i, al_wrap((i + 1)))
            ),
            acc
        ))

# Percent-encode a status message for the grpc-message header.
def acr_grpc__grpc_pct_encode(s: str) -> str:
    return acr_grpc__pct_enc_loop(s, 0, al_len(s), None)

# Decode %XX escapes; malformed escapes are kept verbatim as the gRPC spec requires.
# local
def acr_grpc__pct_dec_loop(s: str, i: int, n: int, acc: list[str]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 37) and
            (al_wrap((i + 2)) < n) and
            (acr_grpc__hex_val(al_at(s, al_wrap((i + 1)))) >= 0) and
            (acr_grpc__hex_val(al_at(s, al_wrap((i + 2)))) >= 0)):
            return acr_grpc__pct_dec_loop(s, al_wrap((i + 3)), n, cons(
                bytes_byte((al_wrap((acr_grpc__hex_val(al_at(s, al_wrap((i + 1)))) << 4)) | acr_grpc__hex_val(al_at(s, al_wrap((i + 2)))))),
                acc
            ))
        else:
            return acr_grpc__pct_dec_loop(s, al_wrap((i + 1)), n, cons(al_sub(s, i, al_wrap((i + 1))), acc))

# Decode a percent-encoded grpc-message value.
def acr_grpc__grpc_pct_decode(s: str) -> str:
    return acr_grpc__pct_dec_loop(s, 0, al_len(s), None)

# The standard Base64 alphabet.
# local
def acr_grpc__b64_alpha() -> str:
    return "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

# One Base64 output character for a 6-bit value.
# local
def acr_grpc__b64_char(v: int) -> str:
    return al_sub(acr_grpc__b64_alpha(), v, al_wrap((v + 1)))

# Padded Base64 encoding, three input bytes per step.
# local
def acr_grpc__b64_enc_loop(s: str, i: int, n: int, acc: list[str]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        r = al_wrap((n - i))
        b0 = al_at(s, i)
        b1 = (al_at(s, al_wrap((i + 1))) if (r > 1) else 0)
        b2 = (al_at(s, al_wrap((i + 2))) if (r > 2) else 0)
        chunk = (acr_grpc__b64_char((b0 >> 2)) + acr_grpc__b64_char((al_wrap(((b0 & 3) << 4)) | (b1 >> 4))) + (acr_grpc__b64_char((al_wrap(((b1 & 15) << 2)) | (b2 >> 6))) if (r > 1) else "=") + (acr_grpc__b64_char((b2 & 63)) if (r > 2) else "="))
        return acr_grpc__b64_enc_loop(s, al_wrap((i + 3)), n, cons(chunk, acc))

# Base64-encode binary metadata ("-bin" header values).
def acr_grpc__grpc_base64_encode(s: str) -> str:
    return acr_grpc__b64_enc_loop(s, 0, al_len(s), None)

# Value of a standard RFC 4648 Base64 character, or -1.
# local
def acr_grpc__b64_val(c: int) -> int:
    if ((c >= 65) and (c <= 90)):
        return al_wrap((c - 65))
    elif ((c >= 97) and (c <= 122)):
        return al_wrap((c - 71))
    elif ((c >= 48) and (c <= 57)):
        return al_wrap((c + 4))
    elif al_num_eq(c, 43):
        return 62
    elif al_num_eq(c, 47):
        return 63
    else:
        return -1

# Decode Base64 sextets from i, accumulating bits; nil on any invalid character.
# local
def acr_grpc__b64_dec_loop(s: str, i: int, n: int, bits: int, nbits: int, acc: list[str]) -> str | None:
    if (i >= n):
        if ((nbits >= 6) or (not al_num_eq((bits & al_wrap((al_wrap((1 << (nbits & 63))) - 1))), 0))):
            return None
        else:
            return bytes_concat(reverse(acc))
    else:
        v = acr_grpc__b64_val(al_at(s, i))
        if (v < 0):
            return None
        else:
            b = ((al_wrap((bits << 6)) | v) & 4095)
            nb = al_wrap((nbits + 6))
            if (nb >= 8):
                return acr_grpc__b64_dec_loop(s, al_wrap((i + 1)), n, b, al_wrap((nb - 8)), cons(bytes_byte(((b >> (al_wrap((nb - 8)) & 63)) & 255)), acc))
            else:
                return acr_grpc__b64_dec_loop(s, al_wrap((i + 1)), n, b, nb, acc)

# Strip trailing '=' padding (at most two) before decoding.
# local
def acr_grpc__b64_unpadded_len(s: str, n: int, k: int) -> int:
    if ((n > 0) and (k < 2) and al_num_eq(al_at(s, al_wrap((n - 1))), 61)):
        return acr_grpc__b64_unpadded_len(s, al_wrap((n - 1)), al_wrap((k + 1)))
    else:
        return n

# Decode padded or unpadded Base64 (gRPC binary metadata); nil when malformed.
def acr_grpc__grpc_base64_decode(s: str) -> str | None:
    n = acr_grpc__b64_unpadded_len(s, al_len(s), 0)
    r = (n % 4)
    pad = al_wrap((al_len(s) - n))
    if (al_num_eq(r, 1) or ((pad > 0) and ((r < 2) or (not al_num_eq(pad, al_wrap((4 - r))))))):
        return None
    else:
        return acr_grpc__b64_dec_loop(s, 0, n, 0, 0, None)

# Parse decimal digits s[i..n) into an integer; -1 when any byte is not a digit.
# local
def acr_grpc__parse_digits(s: str, i: int, n: int, acc: int) -> int:
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return acr_grpc__parse_digits(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
        else:
            return -1

# Ceiling division for non-negative operands.
# local
def acr_grpc__ceil_div(a: int, b: int) -> int:
    return al_wrap((al_wrap((a + al_wrap((b - 1)))) // b))

# Parse a grpc-timeout value (1..8 ASCII digits plus unit H, M, S, m, u or n) into milliseconds,
# rounding sub-millisecond units up; -1 when malformed.
def acr_grpc__grpc_parse_timeout(s: str) -> int:
    n = al_len(s)
    if ((n < 2) or (n > 9)):
        return -1
    else:
        v = acr_grpc__parse_digits(s, 0, al_wrap((n - 1)), 0)
        unit = al_at(s, al_wrap((n - 1)))
        if (v < 0):
            return -1
        elif al_num_eq(unit, 72):
            return al_wrap((v * 3600000))
        elif al_num_eq(unit, 77):
            return al_wrap((v * 60000))
        elif al_num_eq(unit, 83):
            return al_wrap((v * 1000))
        elif al_num_eq(unit, 109):
            return v
        elif al_num_eq(unit, 117):
            return acr_grpc__ceil_div(v, 1000)
        elif al_num_eq(unit, 110):
            return acr_grpc__ceil_div(v, 1000000)
        else:
            return -1

# Format a millisecond deadline as grpc-timeout ("250m", or whole seconds when too large); a non-positive
# one is "0m" and seconds round up without overflowing, so the value is always 1..8 digits plus a unit.
def acr_grpc__grpc_format_timeout(ms: int) -> str:
    if (ms <= 0):
        return "0m"
    elif (ms <= 99999999):
        return (str(ms) + "m")
    else:
        return (str(acr_grpc__imin(al_wrap((al_wrap((ms // 1000)) + (0 if al_num_eq((ms % 1000), 0) else 1))), 99999999)) + "S")

# Map a non-200 HTTP status to a gRPC code (gRPC HTTP-to-gRPC status mapping).
def acr_grpc__grpc_http_status_to_code(status: int) -> int:
    if al_num_eq(status, 400):
        return 13
    elif al_num_eq(status, 401):
        return 16
    elif al_num_eq(status, 403):
        return 7
    elif al_num_eq(status, 404):
        return 12
    elif (al_num_eq(status, 429) or
        al_num_eq(status, 502) or
        al_num_eq(status, 503) or
        al_num_eq(status, 504)):
        return 14
    else:
        return 2

# True for a valid lowercase metadata name byte: a-z, 0-9, '-', '_', '.'.
# local
def acr_grpc__md_name_byte_ok(c: int) -> bool:
    return (
        (al_bool((c >= 97)) and al_bool((c <= 122))) or
        (
            (al_bool((c >= 48)) and al_bool((c <= 57))) or
            (al_bool(al_num_eq(c, 45)) or (al_bool(al_num_eq(c, 95)) or al_bool(al_num_eq(c, 46))))
        )
    )

# Check every byte of a metadata name from i.
# local
def acr_grpc__md_name_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy(acr_grpc__md_name_byte_ok(al_at(s, i))):
        return acr_grpc__md_name_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# True for a non-empty, lowercase gRPC metadata name.
# local
def acr_grpc__md_name_ok(s: str) -> bool:
    return (acr_grpc__md_name_loop(s, 0, al_len(s)) if (al_len(s) > 0) else None)

# Check every byte of an ASCII metadata value from i (printable ASCII and space only).
# local
def acr_grpc__md_value_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif ((al_at(s, i) >= 32) and (al_at(s, i) <= 126)):
        return acr_grpc__md_value_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# True for a printable-ASCII metadata value.
# local
def acr_grpc__md_value_ok(s: str) -> bool:
    return acr_grpc__md_value_loop(s, 0, al_len(s))

# Names an application may never set as custom metadata (transport and gRPC-reserved headers).
# local
def acr_grpc__md_reserved(k: str) -> bool:
    return al_or(
        acr_grpc__starts_with(k, "grpc-"),
        lambda: (
            al_equal(k, "content-type") or
            (
                al_equal(k, "te") or
                (
                    al_equal(k, "user-agent") or
                    (
                        al_equal(k, "host") or
                        (
                            al_equal(k, "connection") or
                            (
                                al_equal(k, "keep-alive") or
                                (
                                    al_equal(k, "proxy-connection") or
                                    (al_equal(k, "transfer-encoding") or (al_equal(k, "upgrade") or al_equal(k, "content-length")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Encode custom metadata into wire header pairs: names are lowercased, reserved or invalid names
# are dropped, "-bin" values are Base64-encoded, and other values have surrounding SP/HTAB trimmed
# (RFC 9113 Section 8.2.1 forbids them on the wire) and must be printable ASCII.
# local
def acr_grpc__md_to_wire(md: dict[str, str], keys: list[str], acc: list[tuple[str, str]]) -> list[tuple[str, str]]:
    if (keys is None):
        return reverse(acc)
    else:
        k0 = head(keys)
        k = string_downcase(k0)
        v0 = md.get(k0)
        start = acr_grpc__md_left(v0, 0, al_len(v0))
        v = (
            v0
            if al_truthy(acr_grpc__ends_with(k, "-bin"))
            else al_sub(v0, start, acr_grpc__md_right(v0, start, al_len(v0)))
        )
        if ((not al_truthy(acr_grpc__md_name_ok(k))) or al_truthy(acr_grpc__md_reserved(k))):
            return acr_grpc__md_to_wire(md, tail(keys), acc)
        elif al_truthy(acr_grpc__ends_with(k, "-bin")):
            return acr_grpc__md_to_wire(md, tail(keys), cons(cons(k, acr_grpc__grpc_base64_encode(v)), acc))
        elif al_truthy(acr_grpc__md_value_ok(v)):
            return acr_grpc__md_to_wire(md, tail(keys), cons(cons(k, v), acc))
        else:
            return acr_grpc__md_to_wire(md, tail(keys), acc)

# Trim HTTP optional whitespace from the left of one metadata value.
# local
def acr_grpc__md_left(s: str, i: int, end: int) -> int:
    if ((i < end) and (al_num_eq(al_at(s, i), 32) or al_num_eq(al_at(s, i), 9))):
        return acr_grpc__md_left(s, al_wrap((i + 1)), end)
    else:
        return i

# Trim HTTP optional whitespace from the right of one metadata value.
# local
def acr_grpc__md_right(s: str, start: int, end: int) -> int:
    if ((start < end) and
        (al_num_eq(al_at(s, al_wrap((end - 1))), 32) or al_num_eq(al_at(s, al_wrap((end - 1))), 9))):
        return acr_grpc__md_right(s, start, al_wrap((end - 1)))
    else:
        return end

# Decode each comma-separated binary metadata occurrence; nil if any occurrence is malformed.
# local
def acr_grpc__md_bin_decode(s: str, i: int, acc: list[str]) -> list[str]:
    comma = bytes_find_byte(s, i, 44)
    end = (al_len(s) if (comma < 0) else comma)
    start = acr_grpc__md_left(s, i, end)
    v = acr_grpc__grpc_base64_decode(al_sub(s, start, acr_grpc__md_right(s, start, end)))
    if (v is None):
        return None
    elif (comma < 0):
        return reverse(cons(v, acc))
    else:
        return acr_grpc__md_bin_decode(s, al_wrap((comma + 1)), cons(v, acc))

# Use a key that cannot occur on the wire to retain repeated binary values alongside the first.
# local
def acr_grpc__md_bin_key(k: str) -> str:
    return (":grpc-bin:" + k)

# Read all decoded occurrences of a binary metadata key, in wire order.
# The ordinary metadata lookup still returns the first occurrence for compatibility.
def acr_grpc__grpc_binary_metadata_values(md: dict[str, str], k: str) -> list[str]:
    multi = acr_grpc__md_bin_key(k)
    if (multi in md):
        return acr_grpc__md_bin_decode(md.get(multi), 0, None)
    elif (al_truthy(acr_grpc__ends_with(k, "-bin")) and (k in md)):
        return [md.get(k)]
    else:
        return None

# Decode binary metadata, retaining repeated occurrences and dropping malformed values.
# local
def acr_grpc__md_from_wire(hdrs: dict[str, str], keys: list[str], acc: dict[str, str]) -> dict[str, str]:
    if (keys is None):
        return acc
    else:
        k = head(keys)
        v = hdrs.get(k)
        if al_truthy(acr_grpc__ends_with(k, "-bin")):
            ds = acr_grpc__md_bin_decode(v, 0, None)
            return acr_grpc__md_from_wire(hdrs, tail(keys), (acc if (ds is None) else (map_put(acc, k, head(ds)) if (tail(ds) is None) else map_put(map_put(acc, k, head(ds)), acr_grpc__md_bin_key(k), v))))
        else:
            return acr_grpc__md_from_wire(hdrs, tail(keys), map_put(acc, k, v))

# Decode all "-bin" values of a header map.
# local
def acr_grpc__md_decode(hdrs: dict[str, str]) -> dict[str, str]:
    return acr_grpc__md_from_wire(hdrs, map_keys(hdrs), {})

# Convert a list of header pairs into a map (later duplicates overwrite earlier ones).
# local
def acr_grpc__pairs_to_map(ps: list[tuple[str, str]], acc: dict[str, str]) -> dict[str, str]:
    if (ps is None):
        return acc
    else:
        return acr_grpc__pairs_to_map(tail(ps), map_put(acc, head(head(ps)), tail(head(ps))))

# True when a content-type names the gRPC protocol ("application/grpc", "+proto", ";params").
# local
def acr_grpc__grpc_content_type_p(ct: str) -> bool:
    c = string_downcase(ct)
    return (
        True
        if al_equal(c, "application/grpc")
        else al_or(
            acr_grpc__starts_with(c, "application/grpc+"),
            lambda: acr_grpc__starts_with(c, "application/grpc;")
        )
    )

# Build a unary handler reply.
def acr_grpc__grpc_reply_full(payload: str, status: int, message: str, trailers: dict[str, str]) -> AcrGrpc__GrpcReply:
    return acr_grpc__make_grpcreply(payload, status, message, trailers)

# Successful unary reply carrying payload and no custom trailers.
def acr_grpc__grpc_ok(payload: str) -> AcrGrpc__GrpcReply:
    return acr_grpc__make_grpcreply(payload, 0, "", {})

# Failed unary reply (sent as a trailers-only response).
def acr_grpc__grpc_error(status: int, message: str) -> AcrGrpc__GrpcReply:
    return acr_grpc__make_grpcreply("", status, message, {})

# Successful final status for a server-streaming handler.
def acr_grpc__grpc_status_ok() -> AcrGrpc__GrpcStatus:
    return acr_grpc__make_grpcstatus(0, "", {})

# Failed final status for a server-streaming handler.
def acr_grpc__grpc_status_error(status: int, message: str) -> AcrGrpc__GrpcStatus:
    return acr_grpc__make_grpcstatus(status, message, {})

# An empty route table.
def acr_grpc__grpc_new_routes() -> AcrGrpc__GrpcRoutes:
    return acr_grpc__make_grpcroutes({}, {})

# Register a unary method under /<service>/<method> (replacing any method at that path).
# !caps: (!io !actors !dyn)
def acr_grpc__grpc_route_unary(routes: AcrGrpc__GrpcRoutes, service: str, method: str, f: AcrGrpc__GrpcUnaryFn) -> AcrGrpc__GrpcRoutes:
    path = ("/" + service + "/" + method)
    return acr_grpc__make_grpcroutes(
        map_put(acr_grpc__grpcroutes_unary(routes), path, f),
        map_del(acr_grpc__grpcroutes_stream(routes), path)
    )

# Register a server-streaming method under /<service>/<method> (replacing any method at that path).
# !caps: (!io !actors !dyn)
def acr_grpc__grpc_route_stream(routes: AcrGrpc__GrpcRoutes, service: str, method: str, f: AcrGrpc__GrpcStreamFn) -> AcrGrpc__GrpcRoutes:
    path = ("/" + service + "/" + method)
    return acr_grpc__make_grpcroutes(
        map_del(acr_grpc__grpcroutes_unary(routes), path),
        map_put(acr_grpc__grpcroutes_stream(routes), path, f)
    )

# Add every key of a method map to a path set.
# local
def acr_grpc__path_set_add(ks: list[str], acc: dict[str, bool]) -> dict[str, bool]:
    if (ks is None):
        return acc
    else:
        return acr_grpc__path_set_add(tail(ks), map_put(acc, head(ks), True))

# Registered method paths of a route table. The connection engine answers unknown methods from
# this set, so it never has to hold the handlers themselves to know a path exists.
# local
def acr_grpc__route_paths(routes: AcrGrpc__GrpcRoutes) -> dict[str, bool]:
    return acr_grpc__path_set_add(map_keys(acr_grpc__grpcroutes_unary(routes)), acr_grpc__path_set_add(map_keys(acr_grpc__grpcroutes_stream(routes)), {}))

# Default server bounds: 4 MiB messages, 100 streams, no extra handler limit, acceptors 4 (unused),
# 10 s TLS handshakes, 15 s idle budget.
def acr_grpc__grpc_default_server_opts() -> AcrGrpc__GrpcServerOpts:
    return acr_grpc__make_grpcserveropts(4194304, 4194304, 100, 0, 4, 10000, 15000)

# Largest gRPC message the 5-byte framing carries (16 MiB); max-recv and max-send are clamped to it.
def acr_grpc__grpc_max_message() -> int:
    return 16777216

# Clamp v into [lo, hi], replacing a non-positive value with dflt first.
# local
def acr_grpc__clamp_opt(v: int, dflt: int, lo: int, hi: int) -> int:
    x = (v if (v > 0) else dflt)
    if (x < lo):
        return lo
    elif (x > hi):
        return hi
    else:
        return x

# Normalize server bounds once at start: message limits within the framing limit, at least one
# stream, acceptors within 1..256, and positive handshake and idle budgets.
# local
def acr_grpc__gs_norm_opts(o: AcrGrpc__GrpcServerOpts) -> AcrGrpc__GrpcServerOpts:
    return acr_grpc__make_grpcserveropts(
        acr_grpc__clamp_opt(acr_grpc__grpcserveropts_max_recv(o), 4194304, 1, acr_grpc__grpc_max_message()),
        acr_grpc__clamp_opt(acr_grpc__grpcserveropts_max_send(o), 4194304, 1, acr_grpc__grpc_max_message()),
        acr_grpc__clamp_opt(acr_grpc__grpcserveropts_max_streams(o), 100, 1, 2147483647),
        (
            acr_grpc__imin(acr_grpc__grpcserveropts_max_handler_ms(o), 1000000000)
            if (acr_grpc__grpcserveropts_max_handler_ms(o) > 0)
            else 0
        ),
        acr_grpc__clamp_opt(acr_grpc__grpcserveropts_acceptors(o), 4, 1, 256),
        acr_grpc__clamp_opt(acr_grpc__grpcserveropts_handshake_ms(o), 10000, 1, 86400000),
        acr_grpc__clamp_opt(acr_grpc__grpcserveropts_idle_ms(o), 15000, 1, 86400000)
    )

# A single TLS application direction; each actor owns only its own record keys and sequence.
@dataclass(frozen=True)
class AcrGrpc__GrpcTlsDir:
    secret: str
    key: str
    iv: str
    seq_hi: int
    seq_lo: int

# Create an I/O deadline once, not once per record or TCP wait.
# local
# !caps: !io
def acr_grpc__tls_until(ms: int) -> int:
    if (ms < 0):
        return -1
    else:
        return al_wrap((net.acr_monotonic_ns() + al_wrap((acr_grpc__imin(ms, 86400000) * 1000000))))

# Get the remaining budget for a record-layer socket operation.
# local
# !caps: !io
def acr_grpc__tls_left(until: int) -> int:
    if (until < 0):
        return -1
    else:
        return acr_grpc__ms_until(until, net.acr_monotonic_ns())

# Reserve the final record number to detect exhaustion before nonce reuse.
# local
def acr_grpc__tls_dir_live(d: AcrGrpc__GrpcTlsDir) -> bool:
    return al_bool((not (al_num_eq(acr_grpc__grpctlsdir_seq_hi(d), 4294967295) and
        al_num_eq(acr_grpc__grpctlsdir_seq_lo(d), 4294967295))))

# Advance after exactly one successfully authenticated or transmitted record.
# local
def acr_grpc__tls_dir_next(d: AcrGrpc__GrpcTlsDir) -> AcrGrpc__GrpcTlsDir:
    lo = al_wrap((acr_grpc__grpctlsdir_seq_lo(d) + 1))
    if (lo > 4294967295):
        return acr_grpc__grpctlsdir_with_seq_hi(
            acr_grpc__grpctlsdir_with_seq_lo(d, 0),
            al_wrap((acr_grpc__grpctlsdir_seq_hi(d) + 1))
        )
    else:
        return acr_grpc__grpctlsdir_with_seq_lo(d, lo)

# KeyUpdate installs the next traffic secret and restarts this direction at sequence zero.
# local
def acr_grpc__tls_dir_rotate(d: AcrGrpc__GrpcTlsDir) -> AcrGrpc__GrpcTlsDir:
    sec = tls.hkdf_expand_label(acr_grpc__grpctlsdir_secret(d), "traffic upd", "", 32)
    return acr_grpc__make_grpctlsdir(
        sec,
        tls.hkdf_expand_label(sec, "key", "", al_len(acr_grpc__grpctlsdir_key(d))),
        tls.hkdf_expand_label(sec, "iv", "", 12),
        0,
        0
    )

# XOR the TLS static IV and padded sequence number, both exactly twelve bytes.
# local
def acr_grpc__tls_nonce_xor(iv: str, seq: str, i: int, acc: list[str]) -> str:
    if (i < 0):
        return bytes_concat(acc)
    else:
        return acr_grpc__tls_nonce_xor(iv, seq, al_wrap((i - 1)), cons(bytes_byte((al_at(iv, i) ^ al_at(seq, i))), acc))

# Derive the nonce from the current direction's record sequence.
# local
def acr_grpc__tls_dir_nonce(d: AcrGrpc__GrpcTlsDir) -> str:
    return acr_grpc__tls_nonce_xor(acr_grpc__grpctlsdir_iv(d), (acr_grpc__u32_be(0) + acr_grpc__u32_be(acr_grpc__grpctlsdir_seq_hi(d)) + acr_grpc__u32_be(acr_grpc__grpctlsdir_seq_lo(d))), 11, None)

# Encrypt one TLSInnerPlaintext using the negotiated cipher's key and the exact outer header as AAD.
# local
# !caps: !io
def acr_grpc__tls_record_write(fd: int, d: AcrGrpc__GrpcTlsDir, typ: int, body: str, until: int) -> bool:
    if (not al_truthy(acr_grpc__tls_dir_live(d))):
        return None
    else:
        key = acr_grpc__grpctlsdir_key(d)
        nonce = acr_grpc__tls_dir_nonce(d)
        header = (bytes_byte(23) + acr_grpc__u16_be(771) + acr_grpc__u16_be(al_wrap((al_len(body) + 17))))
        inner = (body + bytes_byte(typ))
        wire = (header + (
            tls.aes128_gcm_encrypt(key, nonce, header, inner)
            if al_num_eq(al_len(key), 16)
            else tls.aead_encrypt(key, nonce, header, inner)
        ))
        left = acr_grpc__tls_left(until)
        return (
            al_bool((not al_num_eq(left, 0))) and
            al_equal(net.acr_tcp_write_opt(fd, wire, left), al_len(wire))
        )

# Emit one KeyUpdate under the old key; return the next write epoch only on success.
# local
# !caps: !io
def acr_grpc__tls_write_update(fd: int, d: AcrGrpc__GrpcTlsDir, request: bool, until: int) -> AcrGrpc__GrpcTlsDir | None:
    if al_truthy(acr_grpc__tls_record_write(fd, d, 22, (bytes_byte(24) + acr_grpc__u32_be((257 if al_truthy(request) else 256))), until)):
        return acr_grpc__tls_dir_rotate(d)
    else:
        return None

# Give each authenticated requested KeyUpdate priority over the next application record.
# local
# !caps: (!io !actors)
def acr_grpc__tls_write_owed(fd: int, d: AcrGrpc__GrpcTlsDir, until: int) -> AcrGrpc__GrpcTlsDir | None:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return d
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrGrpc__GrpcTlsPeerUpdated():
                next = acr_grpc__tls_write_update(fd, d, None, until)
                if (next is None):
                    return None
                else:
                    return acr_grpc__tls_write_owed(fd, next, until)

# Chunk a transport write into TLS records, sharing the same deadline throughout.
# local
# !caps: (!io !actors)
def acr_grpc__tls_write_data(fd: int, d: AcrGrpc__GrpcTlsDir, data: str, off: int, until: int) -> AcrGrpc__GrpcTlsDir | None:
    if al_num_eq(off, al_len(data)):
        return d
    else:
        end = acr_grpc__imin(al_len(data), al_wrap((off + 16384)))
        ready = acr_grpc__tls_write_owed(fd, d, until)
        if ((not (ready is None)) and
            al_truthy(acr_grpc__tls_record_write(fd, ready, 23, al_sub(data, off, end), until))):
            return acr_grpc__tls_write_data(fd, acr_grpc__tls_dir_next(ready), data, end, until)
        else:
            return None

# Serialize all writes and close_notify. A failed or partial record write closes the socket
# without attempting another encrypted record at that record number.
# local
# !caps: (!io !actors !try)
def acr_grpc__tls_writer_loop(fd: int, d: AcrGrpc__GrpcTlsDir | None, closed: bool) -> str:
    me = self()
    __xar_msg = recv()  # recv-match
    if False:
        next = (None if (d is None) else acr_grpc__tls_write_data(fd, d, data, 0, acr_grpc__tls_until(ms)))
        done = (closed if ((d is None) or (not (next is None))) else net.acr_tcp_close(fd))
        if al_truthy(acr_grpc__grpc_send(reply, h2.h2trwriteres(me, (None if (next is None) else al_len(data))))):
            return acr_grpc__tls_writer_loop(fd, next, done)
        else:
            if (next is None):
                None
            else:
                net.acr_tcp_close(fd)
            return sym("reply-failed")
    elif isinstance(__xar_msg, AcrGrpc__GrpcTlsKeyUpdate):
        request = __xar_msg.request_peer
        return acr_grpc__tls_writer_update(fd, d, closed, request)
    elif isinstance(__xar_msg, AcrGrpc__GrpcTlsPeerUpdated):
        return acr_grpc__tls_writer_update(fd, d, closed, None)
    elif False:
        acr_grpc__grpc_send(reply, h2.h2trreadres(me, None))
        return acr_grpc__tls_writer_loop(fd, d, closed)
    elif False:
        done = (
            closed
            if (d is None)
            else (acr_grpc__tls_record_write(fd, d, 21, acr_grpc__u16_be(256), acr_grpc__tls_until(500)), net.acr_tcp_close(fd))[-1]
        )
        acr_grpc__grpc_send(reply, h2.h2trcloseres(me, done))
        if al_truthy(done):
            return sym("closed")
        else:
            raise RuntimeError("TLS socket close unconfirmed")
    else:
        return acr_grpc__tls_writer_loop(fd, d, closed)

# An explicit or peer-requested update follows the same failure-to-close rule as application writes.
# local
# !caps: (!io !actors !try)
def acr_grpc__tls_writer_update(fd: int, d: AcrGrpc__GrpcTlsDir | None, closed: bool, request: bool) -> str:
    if (d is None):
        return acr_grpc__tls_writer_loop(fd, None, closed)
    else:
        next = acr_grpc__tls_write_update(fd, d, request, acr_grpc__tls_until(1500))
        return acr_grpc__tls_writer_loop(fd, next, (net.acr_tcp_close(fd) if (next is None) else None))

# Read exact record bytes under one absolute deadline, even if bytes arrive a little at a time.
# local
# !caps: !io
def acr_grpc__tls_read_exact(fd: int, n: int, until: int, acc: list[str]) -> str | None:
    if al_num_eq(n, 0):
        return bytes_concat(reverse(acc))
    else:
        left = acr_grpc__tls_left(until)
        c = (None if al_num_eq(left, 0) else net.acr_tcp_read_opt(fd, n, left))
        if ((c is None) or al_num_eq(al_len(c), 0)):
            return None
        else:
            return acr_grpc__tls_read_exact(fd, al_wrap((n - al_len(c))), until, cons(c, acc))

# Remove authenticated padding and reject invalid inner types or oversized content.
# local
def acr_grpc__tls_inner(s: str, i: int) -> tuple[int, str] | None:
    if (i < 0):
        return None
    else:
        typ = al_at(s, i)
        if al_num_eq(typ, 0):
            return acr_grpc__tls_inner(s, al_wrap((i - 1)))
        elif ((i <= 16384) and
            (al_num_eq(typ, 23) or ((i > 0) and (al_num_eq(typ, 21) or al_num_eq(typ, 22))))):
            return cons(typ, al_sub(s, 0, i))
        else:
            return None

# Authenticate exactly one encrypted application-epoch record, keeping its type visible.
# local
# !caps: !io
def acr_grpc__tls_record_read(fd: int, d: AcrGrpc__GrpcTlsDir, until: int) -> tuple[int, str] | None:
    header = (acr_grpc__tls_read_exact(fd, 5, until, None) if al_truthy(acr_grpc__tls_dir_live(d)) else None)
    if ((header is None) or
        (not al_num_eq(al_at(header, 0), 23)) or
        (not al_num_eq(acr_grpc__rd_u16(header, 1), 771))):
        return None
    else:
        n = acr_grpc__rd_u16(header, 3)
        wire = (acr_grpc__tls_read_exact(fd, n, until, None) if ((n >= 17) and (n <= 16640)) else None)
        key = acr_grpc__grpctlsdir_key(d)
        nonce = acr_grpc__tls_dir_nonce(d)
        inner = (None if (wire is None) else (tls.aes128_gcm_decrypt(key, nonce, header, wire) if al_num_eq(al_len(key), 16) else tls.aead_decrypt(key, nonce, header, wire)))
        if (inner is None):
            return None
        else:
            return acr_grpc__tls_inner(inner, al_wrap((al_len(inner) - 1)))

# Skip length-prefixed NewSessionTicket extensions, rejecting any truncated extension.
# local
def acr_grpc__tls_ticket_extensions(msg: str, off: int, end: int) -> bool:
    if al_num_eq(off, end):
        return True
    elif (al_wrap((off + 4)) > end):
        return None
    else:
        return acr_grpc__tls_ticket_extensions(msg, al_wrap((al_wrap((off + 4)) + acr_grpc__rd_u16(msg, al_wrap((off + 2))))), end)

# Tickets are deliberately not cached, but must still have well-formed vectors.
# local
def acr_grpc__tls_ticket_ok(msg: str) -> bool:
    end = al_len(msg)
    return (
        (
            lambda ticket:
                (
                    (
                        lambda n:
                            (
                                lambda ext:
                                    (
                                        (
                                            (
                                                acr_grpc__tls_ticket_extensions(msg, al_wrap((ext + 2)), end)
                                                if al_num_eq(al_wrap((al_wrap((ext + 2)) + acr_grpc__rd_u16(msg, ext))), end)
                                                else None
                                            )
                                            if (al_wrap((ext + 2)) <= end)
                                            else None
                                        )
                                        if (n > 0)
                                        else None
                                    )
                            )(al_wrap((al_wrap((ticket + 2)) + n)))
                    )(acr_grpc__rd_u16(msg, ticket))
                    if (al_wrap((ticket + 2)) <= end)
                    else None
                )
        )(al_wrap((13 + al_at(msg, 12))))
        if (end >= 17)
        else None
    )

# A bounded in-progress post-handshake message, with fragments held newest first.
@dataclass(frozen=True)
class AcrGrpc__GrpcTlsPost:
    parts: list[str]
    have: int
    need: int

# Consume post-handshake messages in order. KeyUpdate changes read epochs immediately and
# queues exactly one write notification for each update_requested, never for an unrequested update.
# local
# !caps: (!actors !try)
def acr_grpc__tls_post_read(d: AcrGrpc__GrpcTlsDir, body: str, off: int, p: AcrGrpc__GrpcTlsPost, client: bool, writer: Pid[AcrGrpc__GrpcTlsCtl]) -> tuple[AcrGrpc__GrpcTlsDir, AcrGrpc__GrpcTlsPost] | None:
    if al_num_eq(off, al_len(body)):
        return cons(d, p)
    else:
        have = acr_grpc__grpctlspost_have(p)
        need = acr_grpc__grpctlspost_need(p)
        n = acr_grpc__imin(al_wrap((need - have)), al_wrap((al_len(body) - off)))
        end = al_wrap((off + n))
        parts = cons(al_sub(body, off, end), acr_grpc__grpctlspost_parts(p))
        total = al_wrap((have + n))
        if (total < need):
            return cons(d, acr_grpc__make_grpctlspost(parts, total, need))
        elif al_num_eq(need, 4):
            hdr = bytes_concat(reverse(parts))
            typ = al_at(hdr, 0)
            size = al_wrap((4 + (acr_grpc__rd_u32(hdr, 0) & 16777215)))
            if ((al_truthy(client) and al_num_eq(typ, 4) and (size >= 17) and (size <= 131850)) or
                (al_num_eq(typ, 24) and al_num_eq(size, 5))):
                return acr_grpc__tls_post_read(d, body, end, acr_grpc__make_grpctlspost([hdr], 4, size), client, writer)
            else:
                return None
        else:
            msg = bytes_concat(reverse(parts))
            empty = acr_grpc__make_grpctlspost(None, 0, 4)
            if al_num_eq(al_at(msg, 0), 4):
                if al_truthy(acr_grpc__tls_ticket_ok(msg)):
                    return acr_grpc__tls_post_read(d, body, end, empty, client, writer)
                else:
                    return None
            else:
                request = al_at(msg, 4)
                if (al_num_eq(end, al_len(body)) and
                    (request <= 1) and
                    (al_num_eq(request, 0) or al_truthy(acr_grpc__grpc_send(writer, AcrGrpc__GrpcTlsPeerUpdated())))):
                    return cons(acr_grpc__tls_dir_rotate(d), empty)
                else:
                    return None

# Read through post-handshake records while reporting updates immediately, even without HTTP/2 data.
# local
# !caps: (!io !actors !try)
def acr_grpc__tls_read_data(fd: int, d: AcrGrpc__GrpcTlsDir, client: bool, writer: Pid[AcrGrpc__GrpcTlsCtl], until: int, p: AcrGrpc__GrpcTlsPost, budget: int) -> tuple[AcrGrpc__GrpcTlsDir, str] | None:
    r = (acr_grpc__tls_record_read(fd, d, until) if (budget > 0) else None)
    if (r is None):
        return None
    else:
        next = acr_grpc__tls_dir_next(d)
        typ = head(r)
        body = tail(r)
        if al_num_eq(typ, 22):
            up = acr_grpc__tls_post_read(next, body, 0, p, client, writer)
            if (up is None):
                return None
            else:
                return acr_grpc__tls_read_data(fd, head(up), client, writer, until, tail(up), al_wrap((budget - 1)))
        elif (not al_num_eq(acr_grpc__grpctlspost_have(p), 0)):
            return None
        elif (al_num_eq(typ, 23) and (al_len(body) > 0)):
            return cons(next, body)
        elif al_num_eq(typ, 23):
            return acr_grpc__tls_read_data(fd, next, client, writer, until, p, al_wrap((budget - 1)))
        elif al_equal(body, acr_grpc__u16_be(256)):
            return cons(next, "")
        else:
            return None

# Read for the H2 consumer; terminal reads end the actor, which the consumer can monitor.
# local
# !caps: (!io !actors !try)
def acr_grpc__tls_reader_loop(fd: int, d: AcrGrpc__GrpcTlsDir, buf: str, client: bool, writer: Pid[AcrGrpc__GrpcTlsCtl]) -> str:
    me = self()
    __xar_msg = recv()  # recv-match
    if False:
        r = (
            cons(d, buf)
            if (al_len(buf) > 0)
            else acr_grpc__tls_read_data(fd, d, client, writer, acr_grpc__tls_until(ms), acr_grpc__make_grpctlspost(None, 0, 4), 32)
        )
        if ((r is None) or al_num_eq(al_len(tail(r)), 0)):
            acr_grpc__grpc_send(reply, h2.h2trreadres(me, (None if (r is None) else "")))
            return sym("input-ended")
        else:
            data = tail(r)
            n = al_len(data)
            take = (acr_grpc__imin(n, max_bytes) if (max_bytes > 0) else n)
            if al_truthy(acr_grpc__grpc_send(reply, h2.h2trreadres(me, al_sub(data, 0, take)))):
                return acr_grpc__tls_reader_loop(fd, head(r), al_sub(data, take, n), client, writer)
            else:
                return sym("reply-failed")
    elif False:
        acr_grpc__grpc_send(reply, h2.h2trcloseres(me, True))
        return sym("closed")
    elif False:
        acr_grpc__grpc_send(reply, h2.h2trwriteres(me, None))
        return acr_grpc__tls_reader_loop(fd, d, buf, client, writer)
    else:
        return acr_grpc__tls_reader_loop(fd, d, buf, client, writer)

# Split a handshaken connection into disjoint read/write state. TLSConnection carries two Word64
# structs with the high and low lanes at slots 1 and 2; preserve both if the caller has used TLS I/O.
# local
# !caps: (!io !actors !try)
def acr_grpc__tls_split(conn: tls.Tlsconnection) -> tuple[h2.H2transport, Pid[AcrGrpc__GrpcTlsCtl]]:
    __xar_m = conn
    if False:
        c = acr_grpc__make_grpctlsdir(cs, ck, ci, al_at(cq, 1), al_at(cq, 2))
        s = acr_grpc__make_grpctlsdir(ss, sk, si, al_at(sq, 1), al_at(sq, 2))
        out = (c if al_truthy(client) else s)
        in_ = (s if al_truthy(client) else c)
        wp = spawn((lambda : acr_grpc__tls_writer_loop(fd, out, None)), None)
        w_cmd: Pid[h2.H2transportcmd] = wp
        w_ctl: Pid[AcrGrpc__GrpcTlsCtl] = wp
        r_cmd: Pid[h2.H2transportcmd] = spawn((lambda : acr_grpc__tls_reader_loop(fd, in_, "", client, w_ctl)), None)
        return cons(h2.h2actortransport(r_cmd, w_cmd), w_ctl)
    else:
        return None

# Consume an h2 TLS state with no outstanding write obligation. The immutable TLSConnection
# cannot enforce affine ownership: never reuse it for TLS I/O or call this function twice on it.
# !caps: (!io !actors !try)
def acr_grpc__grpc_h2_tls_transport(conn: tls.Tlsconnection) -> h2.H2transport | None:
    if (al_equal(tls.acr_tls_alpn(conn), "h2") and (not al_truthy(tls.acr_tls_update_owed(conn)))):
        return head(acr_grpc__tls_split(conn))
    else:
        __xar_m = conn
        if False:
            net.acr_tcp_close(fd)
            return None
        else:
            return None

# Build a GrpcTlsLink from a handshaken connection, failing closed (closing the socket) unless the
# negotiated ALPN protocol is exactly "h2".
# local
# !caps: (!io !actors !try)
def acr_grpc__tls_link(conn: tls.Tlsconnection | None) -> AcrGrpc__GrpcTlsLink | None:
    if (conn is None):
        return None
    elif (not al_equal(tls.acr_tls_alpn(conn), "h2")):
        tls.acr_tls_close(conn)
        return None
    else:
        sp = acr_grpc__tls_split(conn)
        return acr_grpc__make_grpctlslink(
            head(sp),
            tail(sp),
            tls.acr_tls_cipher(conn),
            tls.acr_tls_alpn(conn),
            tls.acr_tls_peer_cert(conn)
        )

# Accept one TLS 1.3 connection on listener lfd with ALPN forced to "h2" (other acr-tls-accept-opts
# options such as 'key-kind, 'cipher-pref, 'client-ca-pem, 'require-client-cert, 'timeout-ms apply);
# nil on timeout, handshake failure, or a client that negotiated no ALPN.
# !caps: (!io !fs-ro !actors !try)
def acr_grpc__grpc_h2_start_tls(lfd: int, cert_der: str, key: str, opts: dict[str, str]) -> AcrGrpc__GrpcTlsLink | None:
    return acr_grpc__tls_link(tls.acr_tls_accept_opts(lfd, cert_der, key, map_put(opts, sym("alpn"), "h2")))

# Connect TLS 1.3 to host:port offering only ALPN "h2" (other acr-tls-connect-opts options such as
# 'ca-pem, 'pin, 'cipher-pref and the mTLS client identity apply); nil unless "h2" was negotiated.
# !caps: (!io !fs-ro !actors !try)
def acr_grpc__grpc_h2_connect_tls(host: str, port: int, sni: str, opts: dict[str, str]) -> AcrGrpc__GrpcTlsLink | None:
    return acr_grpc__tls_link(tls.acr_tls_connect_opts(host, port, sni, map_put(opts, sym("alpn"), "h2")))

# Ask a TLS link's writer to send a KeyUpdate (request-peer also asks the peer to rotate its keys).
# !caps: !actors
def acr_grpc__grpc_h2_tls_rekey(ctl: Pid[AcrGrpc__GrpcTlsCtl], request_peer: bool) -> bool:
    send(ctl, AcrGrpc__GrpcTlsKeyUpdate(request_peer))
    return True

# Monitor an actor-backed transport's reader so a blocked read wakes if it exits.
# local
# !caps: !actors
def acr_grpc__tr_watch(tr: h2.H2transport) -> bool:
    __xar_m = tr
    if False:
        monitor(reader)
        return True
    else:
        return None

# Read up to max-bytes from tr waiting indefinitely; "" on EOF and nil on error.
# local
# !caps: (!io !actors)
def acr_grpc__tr_read(tr: h2.H2transport, max_bytes: int) -> str | None:
    __xar_m = tr
    if False:
        return net.acr_tcp_read_opt(fd, max_bytes, -1)
    elif False:
        me: Pid[h2.H2transportreply] = self()
        send(reader, h2.h2trread(me, max_bytes, -1))
        __xar_msg = recv()  # recv-match
        if (False and al_equal(from_, reader)):
            return data
        elif ((is_pair(__xar_msg) and al_equal(head(__xar_msg), sym("down")) and (is_pair(tail(__xar_msg)) and True and (is_pair(tail(tail(__xar_msg))) and True and (tail(tail(tail(__xar_msg))) is None)))) and
            (lambda p: al_equal(p, reader))(head(tail(__xar_msg)))):
            p = head(tail(__xar_msg))
            return None
        else:
            return None
    else:
        return None

# Write all bytes under one budget, treating a full writer mailbox as a transport failure.
# local
# !caps: (!io !actors !try)
def acr_grpc__tr_write_all(tr: h2.H2transport, data: str, tmo: int) -> bool:
    __xar_m = tr
    if False:
        w = net.acr_tcp_write_opt(fd, data, tmo)
        return (al_bool((not (w is None))) and al_bool((w >= al_len(data))))
    elif False:
        me: Pid[h2.H2transportreply] = self()
        return (
            (
                lambda w:
                    (al_bool((not (w is None))) and al_bool((w >= al_len(data))))
            )((
                    lambda __xar_msg:
                        (
                            None
                            if (__xar_msg is None)
                            else (lambda __xar_m_2: (wrote if (False and al_equal(from_, writer)) else None))(__xar_msg[1])
                        )
                )(recv_timeout(tmo)))
            if al_truthy(acr_grpc__grpc_send(writer, h2.h2trwrite(me, data, tmo)))
            else None
        )
    else:
        return None

# Close the transport and report success only when its socket closure is confirmed.
# local
# !caps: (!io !actors !try)
def acr_grpc__tr_close(tr: h2.H2transport) -> bool:
    __xar_m = tr
    if False:
        return net.acr_tcp_close(fd)
    elif False:
        me: Pid[h2.H2transportreply] = self()
        ok = (
            (
                lambda __xar_msg:
                    (
                        None
                        if (__xar_msg is None)
                        else (lambda __xar_m_2: (res if (False and al_equal(from_, writer)) else None))(__xar_msg[1])
                    )
            )(recv_timeout(5000))
            if al_truthy(acr_grpc__grpc_send(writer, h2.h2trclose(me)))
            else None
        )
        acr_grpc__grpc_send(reader, h2.h2trclose(me))
        return ok
    else:
        return None

# Catch mailbox-full errors on control paths that must still release ownership.
# local
# !caps: (!actors !try)
def acr_grpc__grpc_send[M](to: Pid[M], msg: M) -> bool:
    r = xa_try((lambda : (send(to, msg), True)[-1]))
    return (vecp(r) and al_eq(al_at(r, 0), sym("ok")))

# Decode frames, preserving the stream ID of a zero WINDOW_UPDATE for scoped validation.
# local
def acr_grpc__gs_decode_frame(buf: str) -> h2.H2framedecoderes:
    if ((al_len(buf) >= 13) and
        al_num_eq(al_at(buf, 0), 0) and
        al_num_eq(acr_grpc__rd_u16(buf, 1), 4) and
        al_num_eq(al_at(buf, 3), 8) and
        al_num_eq((acr_grpc__rd_u32(buf, 9) & 2147483647), 0)):
        return h2.h2frameok(
            h2.make_h2frame(8, al_at(buf, 4), (acr_grpc__rd_u32(buf, 5) & 2147483647), al_sub(buf, 9, 13)),
            al_sub(buf, 13, al_len(buf))
        )
    else:
        return h2.acr_h2_decode_frame(buf, 16384)

# If a mailbox cannot take the terminal message, kill the coordinator so the manager's monitor closes
# the transport exactly once (avoiding double-close on raw TCP fds).
# local
# !caps: (!actors !try)
def acr_grpc__gs_reader_abort(coord: Pid[AcrGrpc__GsMsg]) -> str:
    sup.exit_actor(coord, sym("kill"))
    return sym("coord-unavailable")

# Forward EOF or a protocol error, with an out-of-band teardown on mailbox failure.
# local
# !caps: (!actors !try)
def acr_grpc__gs_reader_end(coord: Pid[AcrGrpc__GsMsg], code: int, detail: str) -> str:
    if al_truthy(acr_grpc__grpc_send(coord, AcrGrpc__GsInEnd(code, detail))):
        return sym("input-ended")
    else:
        return acr_grpc__gs_reader_abort(coord)

# Deliver one frame at a time, aborting when the coordinator cannot keep up.
# local
# !caps: (!io !actors !try)
def acr_grpc__gs_reader_loop(tr: h2.H2transport, buf: str, coord: Pid[AcrGrpc__GsMsg]) -> str:
    __xar_m = acr_grpc__gs_decode_frame(buf)
    if False:
        if (not al_truthy(acr_grpc__grpc_send(coord, AcrGrpc__GsInFrame(frame, net.acr_monotonic_ns())))):
            return acr_grpc__gs_reader_abort(coord)
        else:
            __xar_msg = recv_timeout(20000)  # recv-match
            if __xar_msg is None:
                return acr_grpc__gs_reader_abort(coord)
            else:
                __xar_m_2 = __xar_msg[1]
                match __xar_m_2:
                    case AcrGrpc__GsReadNext():
                        return acr_grpc__gs_reader_loop(tr, rest, coord)
                    case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, coord)):
                        return sym("coord-down")
    elif False:
        return acr_grpc__gs_reader_end(coord, code, detail)
    elif False:
        chunk = acr_grpc__tr_read(tr, 65536)
        if ((chunk is None) or al_num_eq(al_len(chunk), 0)):
            return acr_grpc__gs_reader_end(coord, 0, "eof")
        else:
            return acr_grpc__gs_reader_loop(tr, (buf + chunk), coord)
    else:
        return None

# Read and verify the 24-byte client connection preface, failing fast on the first mismatching byte.
# local
# !caps: (!io !actors !try)
def acr_grpc__gs_reader_preface(tr: h2.H2transport, buf: str, coord: Pid[AcrGrpc__GsMsg]) -> str:
    pre = h2.acr_h2_preface()
    n = acr_grpc__imin(al_len(buf), 24)
    if (not al_equal(al_sub(buf, 0, n), al_sub(pre, 0, n))):
        return acr_grpc__gs_reader_end(coord, 1, "invalid connection preface")
    elif (al_len(buf) >= 24):
        return acr_grpc__gs_reader_loop(tr, al_sub(buf, 24, al_len(buf)), coord)
    else:
        chunk = acr_grpc__tr_read(tr, 65536)
        if ((chunk is None) or al_num_eq(al_len(chunk), 0)):
            return acr_grpc__gs_reader_end(coord, 0, "eof")
        else:
            return acr_grpc__gs_reader_preface(tr, (buf + chunk), coord)

# Per-stream initial receive window advertised in our SETTINGS.
# local
def acr_grpc__gs_stream_window() -> int:
    return 1048576

# Connection receive window after our initial WINDOW_UPDATE.
# local
def acr_grpc__gs_conn_window() -> int:
    return 16777216

# Queued response bytes above which a streaming handler's emit waits for the peer.
# local
def acr_grpc__gs_emit_bound() -> int:
    return 1048576

# Append wire bytes to the connection's output buffer.
# local
# !caps: !e
def acr_grpc__gs_push(st: AcrGrpc__GsConn, wire: str) -> AcrGrpc__GsConn:
    return acr_grpc__gsconn_with_wbuf(st, cons(wire, acr_grpc__gsconn_wbuf(st)))

# Split an HPACK block into HEADERS + CONTINUATION frames no larger than max-frame.
# local
def acr_grpc__gs_header_frames(sid: int, block: str, off: int, max_frame: int, es: bool, first: bool, acc: list[str]) -> str:
    n = al_len(block)
    take = acr_grpc__imin(al_wrap((n - off)), max_frame)
    last = al_bool((al_wrap((off + take)) >= n))
    flags = ((1 if (al_truthy(first) and al_truthy(es)) else 0) | (4 if al_truthy(last) else 0))
    frame = h2.acr_h2_encode_frame(
        (1 if al_truthy(first) else 9),
        flags,
        sid,
        al_sub(block, off, al_wrap((off + take)))
    )
    acc1 = cons(frame, acc)
    if al_truthy(last):
        return bytes_concat(reverse(acc1))
    else:
        return acr_grpc__gs_header_frames(sid, block, al_wrap((off + take)), max_frame, es, None, acc1)

# HPACK-encode pairs (advancing the encoder state in wire order) and queue the header frames.
# local
# !caps: !e
def acr_grpc__gs_emit_headers(st: AcrGrpc__GsConn, sid: int, pairs: list[tuple[str, str]], es: bool) -> AcrGrpc__GsConn:
    enc = h2.acr_h2_hpack_encode(acr_grpc__gsconn_enc(st), pairs, True)
    return acr_grpc__gs_push(acr_grpc__gsconn_with_enc(st, tail(enc)), acr_grpc__gs_header_frames(sid, head(enc), 0, acr_grpc__gsconn_peer_max_frame(st), es, True, None))

# Validated custom trailer pairs from handler metadata (same rules as client metadata).
# local
def acr_grpc__gs_custom_pairs(md: dict[str, str]) -> list[tuple[str, str]]:
    return acr_grpc__md_to_wire(md, map_keys(md), None)

# Trailer pairs carrying grpc-status, an optional percent-encoded grpc-message, and custom metadata.
# local
def acr_grpc__gs_status_pairs(status: int, message: str, md: dict[str, str]) -> list[tuple[str, str]]:
    base = (
        [cons("grpc-status", str(status))]
        if al_num_eq(al_len(message), 0)
        else [cons("grpc-status", str(status)), cons("grpc-message", acr_grpc__grpc_pct_encode(message))]
    )
    return append(base, acr_grpc__gs_custom_pairs(md))

# Initial response header pairs for a gRPC response.
# local
def acr_grpc__gs_resp_pairs() -> list[tuple[str, str]]:
    return [
        cons(":status", "200"),
        cons("content-type", "application/grpc"),
        cons("grpc-accept-encoding", "identity")
    ]

# Tell a waiting streaming handler whether its emit succeeded.
# local
# !caps: !actors
def acr_grpc__gs_ack(w: tuple[Pid[AcrGrpc__GsAck], int] | None, ok: bool) -> bool:
    if (w is None):
        None
    else:
        send(head(w), AcrGrpc__GsAckOk(tail(w), ok))
    return True

# Forget stream sid: cancel its handler watcher and release any waiting emit.
# local
# !caps: (!actors !e)
def acr_grpc__gs_drop(st: AcrGrpc__GsConn, sid: int) -> AcrGrpc__GsConn:
    ss = acr_grpc__gsconn_streams(st)
    if (not (sid in ss)):
        return st
    else:
        s = ss.get(sid)
        w = acr_grpc__gsstream_watcher(s)
        if (w is None):
            None
        else:
            send(w, AcrGrpc__GsWatchCancel())
        acr_grpc__gs_ack(acr_grpc__gsstream_waiter(s), None)
        return acr_grpc__gsconn_with_streams(st, map_del(ss, sid))

# Reset stream sid with err-code and forget it.
# local
# !caps: (!actors !e)
def acr_grpc__gs_reset(st: AcrGrpc__GsConn, sid: int, err_code: int) -> AcrGrpc__GsConn:
    return acr_grpc__gs_drop(acr_grpc__gs_push(st, h2.acr_h2_frame_rst_stream(sid, err_code)), sid)

# Send an HTTP-level error response (no gRPC status) and end the stream.
# local
# !caps: !e
def acr_grpc__gs_http_error(st: AcrGrpc__GsConn, sid: int, status: int) -> AcrGrpc__GsConn:
    return acr_grpc__gs_emit_headers(st, sid, [cons(":status", str(status)), cons("content-type", "text/plain")], True)

# Send a trailers-only gRPC response (HEADERS with :status 200, grpc-status and END_STREAM).
# local
# !caps: !e
def acr_grpc__gs_trailers_only(st: AcrGrpc__GsConn, sid: int, status: int, message: str, md: dict[str, str]) -> AcrGrpc__GsConn:
    return acr_grpc__gs_emit_headers(st, sid, append(acr_grpc__gs_resp_pairs(), acr_grpc__gs_status_pairs(status, message, md)), True)

# Reject a new stream before its body: answer with a trailers-only status, and when the client is
# still sending, reset with NO_ERROR so it stops (the stream is then forgotten).
# local
# !caps: (!actors !e)
def acr_grpc__gs_reject(st: AcrGrpc__GsConn, sid: int, es: bool, status: int, message: str) -> AcrGrpc__GsConn:
    st1 = acr_grpc__gs_trailers_only(st, sid, status, message, {})
    return acr_grpc__gs_drop((st1 if al_truthy(es) else acr_grpc__gs_push(st1, h2.acr_h2_frame_rst_stream(sid, 0))), sid)

# Reject with an HTTP status (405, 415) in the same way.
# local
# !caps: (!actors !e)
def acr_grpc__gs_reject_http(st: AcrGrpc__GsConn, sid: int, es: bool, status: int) -> AcrGrpc__GsConn:
    st1 = acr_grpc__gs_http_error(st, sid, status)
    return acr_grpc__gs_drop((st1 if al_truthy(es) else acr_grpc__gs_push(st1, h2.acr_h2_frame_rst_stream(sid, 0))), sid)

# Store an updated stream record.
# local
# !caps: !e
def acr_grpc__gs_put(st: AcrGrpc__GsConn, sid: int, s: AcrGrpc__GsStream) -> AcrGrpc__GsConn:
    return acr_grpc__gsconn_with_streams(st, map_put(acr_grpc__gsconn_streams(st), sid, s))

# Largest DATA payload sent per frame, whatever SETTINGS_MAX_FRAME_SIZE the peer allows, so one frame
# can never overshoot the per-iteration drain cap.
# local
def acr_grpc__gs_data_frame_max() -> int:
    return 16384

# Send one DATA frame for stream s when windows allow, returning the updated connection and stream.
# local
# !caps: !e
def acr_grpc__gs_send_one(st: AcrGrpc__GsConn, sid: int, s: AcrGrpc__GsStream) -> AcrGrpc__GsPass:
    out = acr_grpc__gsstream_out(s)
    if (out is None):
        return acr_grpc__make_gspass(st, None)
    else:
        head_2 = head(out)
        off = acr_grpc__gsstream_out_off(s)
        rem = al_wrap((al_len(head_2) - off))
        avail = acr_grpc__imin(acr_grpc__imin(acr_grpc__gsconn_conn_send_win(st), acr_grpc__gsstream_send_win(s)), acr_grpc__imin(acr_grpc__imin(acr_grpc__gsconn_peer_max_frame(st), acr_grpc__gs_data_frame_max()), rem))
        if (avail <= 0):
            return acr_grpc__make_gspass(st, None)
        else:
            noff = al_wrap((off + avail))
            done = al_bool((noff >= al_len(head_2)))
            s1 = acr_grpc__make_gsstream(
                acr_grpc__gsstream_path(s),
                acr_grpc__gsstream_headers(s),
                acr_grpc__gsstream_chunks(s),
                acr_grpc__gsstream_recv_bytes(s),
                acr_grpc__gsstream_recv_win(s),
                acr_grpc__gsstream_unacked(s),
                acr_grpc__gsstream_remote_closed(s),
                acr_grpc__gsstream_watcher(s),
                al_wrap((acr_grpc__gsstream_send_win(s) - avail)),
                acr_grpc__gsstream_resp_started(s),
                (tail(out) if al_truthy(done) else out),
                (0 if al_truthy(done) else noff),
                al_wrap((acr_grpc__gsstream_out_bytes(s) - avail)),
                acr_grpc__gsstream_trailers(s),
                acr_grpc__gsstream_finished(s),
                acr_grpc__gsstream_waiter(s),
                acr_grpc__gsstream_deadline(s),
                acr_grpc__gsstream_rx_at(s)
            )
            st1 = acr_grpc__gs_push(acr_grpc__gs_bump(acr_grpc__gsconn_with_conn_send_win(st, al_wrap((acr_grpc__gsconn_conn_send_win(st) - avail)))), h2.acr_h2_encode_frame(0, 0, sid, al_sub(head_2, off, noff)))
            return acr_grpc__make_gspass(acr_grpc__gs_put(st1, sid, s1), True)

# After DATA progress: release an emit waiter below the bound, and once all bytes are out send
# the pending trailers with END_STREAM and forget the (now closed) stream.
# local
# !caps: (!actors !e)
def acr_grpc__gs_stream_tail(st: AcrGrpc__GsConn, sid: int) -> AcrGrpc__GsConn:
    ss = acr_grpc__gsconn_streams(st)
    if (not (sid in ss)):
        return st
    else:
        s = ss.get(sid)
        w = acr_grpc__gsstream_waiter(s)
        s1 = (
            (acr_grpc__gs_ack(w, True), acr_grpc__gsstream_with_waiter(s, None))[-1]
            if ((not (w is None)) and (acr_grpc__gsstream_out_bytes(s) < acr_grpc__gs_emit_bound()))
            else s
        )
        st1 = acr_grpc__gs_put(st, sid, s1)
        trl = acr_grpc__gsstream_trailers(s1)
        if ((acr_grpc__gsstream_out(s1) is None) and (not (trl is None))):
            return acr_grpc__gs_drop(acr_grpc__gs_emit_headers(st1, sid, trl, True), sid)
        else:
            return st1

# One round-robin pass sending at most one DATA frame per stream in sids.
# local
# !caps: (!actors !e)
def acr_grpc__gs_drain_pass(st: AcrGrpc__GsConn, sids: list[int], progressed: bool) -> AcrGrpc__GsPass:
    if (sids is None):
        return acr_grpc__make_gspass(st, progressed)
    else:
        sid = head(sids)
        ss = acr_grpc__gsconn_streams(st)
        if (not (sid in ss)):
            return acr_grpc__gs_drain_pass(st, tail(sids), progressed)
        else:
            r = acr_grpc__gs_send_one(st, sid, ss.get(sid))
            st1 = acr_grpc__gs_stream_tail(acr_grpc__gspass_st(r), sid)
            return acr_grpc__gs_drain_pass(st1, tail(sids), (progressed if al_truthy(progressed) else acr_grpc__gspass_progressed(r)))

# Most response DATA bytes queued by one drain, so the coordinator returns to its loop (deadlines,
# resets, window updates) between socket writes to a slow reader.
# local
def acr_grpc__gs_drain_cap() -> int:
    return 1048576

# Drain passes until nothing progresses or gs-drain-cap bytes left the connection window since win0.
# local
# !caps: (!actors !e)
def acr_grpc__gs_drain_from(st: AcrGrpc__GsConn, win0: int) -> AcrGrpc__GsConn:
    r = acr_grpc__gs_drain_pass(st, map_keys(acr_grpc__gsconn_streams(st)), None)
    if (al_truthy(acr_grpc__gspass_progressed(r)) and
        (al_wrap((win0 - acr_grpc__gsconn_conn_send_win(acr_grpc__gspass_st(r)))) < acr_grpc__gs_drain_cap())):
        return acr_grpc__gs_drain_from(acr_grpc__gspass_st(r), win0)
    else:
        return acr_grpc__gspass_st(r)

# Send queued DATA round-robin until everything is out, the windows block, or the drain cap is hit.
# local
# !caps: (!actors !e)
def acr_grpc__gs_drain(st: AcrGrpc__GsConn) -> AcrGrpc__GsConn:
    return acr_grpc__gs_drain_from(st, acr_grpc__gsconn_conn_send_win(st))

# True when some stream still has queued DATA the current windows allow sending.
# local
# !caps: !e
def acr_grpc__gs_sendable_p(st: AcrGrpc__GsConn, ks: list[int]) -> bool:
    if ((ks is None) or (acr_grpc__gsconn_conn_send_win(st) <= 0)):
        return None
    elif al_truthy((
        lambda s:
            (
                al_bool((not (acr_grpc__gsstream_out(s) is None))) and
                al_bool((acr_grpc__gsstream_send_win(s) > 0))
            )
    )(acr_grpc__gsconn_streams(st).get(head(ks)))):
        return True
    else:
        return acr_grpc__gs_sendable_p(st, tail(ks))

# Queue one encoded gRPC message on stream sid, sending the response HEADERS first if needed.
# local
# !caps: !e
def acr_grpc__gs_queue_msg(st: AcrGrpc__GsConn, sid: int, s: AcrGrpc__GsStream, wire: str) -> AcrGrpc__GsConn:
    st1 = (
        st
        if al_truthy(acr_grpc__gsstream_resp_started(s))
        else acr_grpc__gs_emit_headers(st, sid, acr_grpc__gs_resp_pairs(), None)
    )
    s1 = acr_grpc__make_gsstream(
        acr_grpc__gsstream_path(s),
        acr_grpc__gsstream_headers(s),
        acr_grpc__gsstream_chunks(s),
        acr_grpc__gsstream_recv_bytes(s),
        acr_grpc__gsstream_recv_win(s),
        acr_grpc__gsstream_unacked(s),
        acr_grpc__gsstream_remote_closed(s),
        acr_grpc__gsstream_watcher(s),
        acr_grpc__gsstream_send_win(s),
        True,
        append(acr_grpc__gsstream_out(s), [wire]),
        acr_grpc__gsstream_out_off(s),
        al_wrap((acr_grpc__gsstream_out_bytes(s) + al_len(wire))),
        acr_grpc__gsstream_trailers(s),
        acr_grpc__gsstream_finished(s),
        acr_grpc__gsstream_waiter(s),
        acr_grpc__gsstream_deadline(s),
        acr_grpc__gsstream_rx_at(s)
    )
    return acr_grpc__gs_put(st1, sid, s1)

# Handle a streamed message from a server-streaming handler.
# local
# !caps: (!actors !e)
def acr_grpc__gs_on_emit(st: AcrGrpc__GsConn, sid: int, data: str, reply_to: Pid[AcrGrpc__GsAck], token: int) -> AcrGrpc__GsConn:
    ss = acr_grpc__gsconn_streams(st)
    waiter = cons(reply_to, token)
    if ((not (sid in ss)) or
        al_truthy(acr_grpc__gsstream_finished(ss.get(sid))) or
        (not (acr_grpc__gsstream_waiter(ss.get(sid)) is None))):
        acr_grpc__gs_ack(waiter, None)
        return st
    elif (al_len(data) > acr_grpc__grpcserveropts_max_send(acr_grpc__gsconn_opts(st))):
        acr_grpc__gs_ack(waiter, None)
        return acr_grpc__gs_on_finish(st, sid, 8, "response message exceeds max send message size", "", None, {})
    else:
        __xar_m = pb.grpc_encode_frame(None, data)
        if False:
            acr_grpc__gs_ack(waiter, None)
            return acr_grpc__gs_on_finish(st, sid, 8, "response message exceeds gRPC framing limit", "", None, {})
        elif False:
            st1 = acr_grpc__gs_queue_msg(st, sid, ss.get(sid), wire)
            s1 = acr_grpc__gsconn_streams(st1).get(sid)
            st2 = acr_grpc__gs_put(st1, sid, acr_grpc__gsstream_with_waiter(s1, waiter))
            return acr_grpc__gs_drain(st2)
        else:
            return None

# Handle a handler's final status: the first one wins; unary success sends HEADERS + DATA + trailers,
# and any status before response headers becomes a trailers-only response.
# local
# !caps: (!actors !e)
def acr_grpc__gs_on_finish(st: AcrGrpc__GsConn, sid: int, status: int, message: str, payload: str, unary: bool, md: dict[str, str]) -> AcrGrpc__GsConn:
    ss = acr_grpc__gsconn_streams(st)
    if ((not (sid in ss)) or al_truthy(acr_grpc__gsstream_finished(ss.get(sid)))):
        return st
    else:
        too_big = (
            (
                al_bool(al_num_eq(status, 0)) and
                al_bool((al_len(payload) > acr_grpc__grpcserveropts_max_send(acr_grpc__gsconn_opts(st))))
            )
            if al_truthy(unary)
            else None
        )
        framed = (
            (lambda __xar_m: (w if False else (None if False else None)))(pb.grpc_encode_frame(None, payload))
            if (al_truthy(unary) and al_num_eq(status, 0) and (not al_truthy(too_big)))
            else ""
        )
        status1 = (8 if (al_truthy(too_big) or (framed is None)) else status)
        message1 = ("response exceeds max send message size" if al_truthy(too_big) else ("response exceeds gRPC framing limit" if (framed is None) else message))
        wire = ("" if (framed is None) else framed)
        st1 = acr_grpc__gs_bump((acr_grpc__gs_queue_msg(st, sid, ss.get(sid), wire) if (al_len(wire) > 0) else st))
        s1 = acr_grpc__gsconn_streams(st1).get(sid)
        if ((not al_truthy(acr_grpc__gsstream_resp_started(s1))) and (acr_grpc__gsstream_out(s1) is None)):
            return acr_grpc__gs_drop(acr_grpc__gs_trailers_only(st1, sid, status1, message1, md), sid)
        else:
            return acr_grpc__gs_drain(acr_grpc__gs_put(st1, sid, acr_grpc__gsstream_with_finished(
                acr_grpc__gsstream_with_trailers(s1, acr_grpc__gs_status_pairs(status1, message1, md)),
                True
            )))

# Run a unary handler in its actor and report its final status and payload.
# local
# !caps: (!io !actors !e)
def acr_grpc__gs_run_unary(coord: Pid[AcrGrpc__GsMsg], sid: int, f: Callable[[str, dict[str, str]], AcrGrpc__GrpcReply], req: str, md: dict[str, str]) -> bool:
    r = f(req, md)
    send(
        coord,
        AcrGrpc__GsFinish(
            sid,
            acr_grpc__grpcreply_status(r),
            acr_grpc__grpcreply_message(r),
            acr_grpc__grpcreply_payload(r),
            True,
            acr_grpc__grpcreply_trailers(r)
        )
    )
    return True

# Run a server-streaming handler in its actor with a synchronous emit, then report its final status.
# local
# !caps: (!io !actors !e)
def acr_grpc__gs_run_stream(coord: Pid[AcrGrpc__GsMsg], sid: int, f: Callable[[str, dict[str, str], AcrGrpc__GrpcEmitter], AcrGrpc__GrpcStatus], req: str, md: dict[str, str]) -> bool:
    me: Pid[AcrGrpc__GsAck] = self()
    r = f(req, md, acr_grpc__make_grpcemitter(coord, sid, me))
    send(
        coord,
        AcrGrpc__GsFinish(
            sid,
            acr_grpc__grpcstatus_status(r),
            acr_grpc__grpcstatus_message(r),
            "",
            None,
            acr_grpc__grpcstatus_trailers(r)
        )
    )
    return True

# Run a typed unary handler for stream sid, for a GsDispatchOf thunk: !e publishes the handler's
# capabilities, so a typed server dispatches its methods with no dynamic call at all.
# !caps: (!io !actors !e)
def acr_grpc__grpc_dispatch_unary(coord: Pid[AcrGrpc__GsMsg], sid: int, f: Callable[[str, dict[str, str]], AcrGrpc__GrpcReply], req: str, md: dict[str, str]) -> bool:
    return acr_grpc__gs_run_unary(coord, sid, f, req, md)

# Run a typed server-streaming handler for stream sid, for a GsDispatchOf thunk.
# !caps: (!io !actors !e)
def acr_grpc__grpc_dispatch_stream(coord: Pid[AcrGrpc__GsMsg], sid: int, f: Callable[[str, dict[str, str], AcrGrpc__GrpcEmitter], AcrGrpc__GrpcStatus], req: str, md: dict[str, str]) -> bool:
    return acr_grpc__gs_run_stream(coord, sid, f, req, md)

# Discard acknowledgements from earlier emits without extending the current wait.
# local
# !caps: (!io !actors)
def acr_grpc__gs_await_emit(coord: Pid[AcrGrpc__GsMsg], sid: int, token: int, until: int) -> bool:
    left = acr_grpc__ms_until(until, net.acr_monotonic_ns())
    if al_num_eq(left, 0):
        send(coord, AcrGrpc__GsEmitCancel(sid, token))
        return None
    else:
        __xar_msg = recv_timeout(left)  # recv-match
        if __xar_msg is None:
            send(coord, AcrGrpc__GsEmitCancel(sid, token))
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrGrpc__GsAckOk(tok, ok) if al_num_eq(tok, token):
                    return ok
                case AcrGrpc__GsAckOk(_, _):
                    return acr_grpc__gs_await_emit(coord, sid, token, until)

# Wait for this emit only. Timeout retracts its waiter by terminating the stream if still pending.
# !caps: (!io !actors)
def acr_grpc__grpc_emit(em: AcrGrpc__GrpcEmitter, msg: str) -> bool:
    coord = acr_grpc__grpcemitter_coord(em)
    sid = acr_grpc__grpcemitter_sid(em)
    token = net.acr_monotonic_ns()
    send(coord, AcrGrpc__GsEmit(sid, msg, acr_grpc__grpcemitter_me(em), token))
    return acr_grpc__gs_await_emit(coord, sid, token, al_wrap((token + 60000000000)))

# Run the method registered at path (unary or server-streaming) for stream sid.
# A legacy untyped route table publishes no handler effects, so this adapter, and only this
# adapter, pays for the dynamic call; grpc-server-dispatch wraps it into a GsDispatchOf thunk.
# local
# !caps: (!io !actors !dyn)
def acr_grpc__gs_run_handler(coord: Pid[AcrGrpc__GsMsg], sid: int, routes: AcrGrpc__GrpcRoutes, path: str, req: str, md: dict[str, str]) -> bool:
    if (path in acr_grpc__grpcroutes_unary(routes)):
        return acr_grpc__gs_run_unary(coord, sid, acr_grpc__grpcroutes_unary(routes).get(path), req, md)
    else:
        return acr_grpc__gs_run_stream(coord, sid, acr_grpc__grpcroutes_stream(routes).get(path), req, md)

# Dispatch thunk of a legacy untyped route table, instantiated at !e = !dyn: the connection engine
# itself stays free of dynamic calls, and only this closure carries the untyped handlers.
# local
# !caps: (!io !actors !dyn)
def acr_grpc__gs_legacy_dispatch(routes: AcrGrpc__GrpcRoutes) -> AcrGrpc__GsDispatchOf:
    return (lambda coord, sid, path, req, md: acr_grpc__gs_run_handler(coord, sid, routes, path, req, md))

# Kill the handler and exit only once it is really gone (a handler in dirty I/O dies late), so the
# watcher's exit, which frees the coordinator's in-flight slot, never precedes the handler's.
# local
# !caps: (!actors !try)
def acr_grpc__gs_kill_handler(hp: Pid[AcrGrpc__GsAck]) -> str:
    sup.exit_actor(hp, sym("kill"))
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, hp)):
            return sym("cancelled")

# Translate handler crashes and cancel the handler if its stream or coordinator goes away.
# local
# !caps: (!actors !try)
def acr_grpc__gs_watch(coord: Pid[AcrGrpc__GsMsg], sid: int, hp: Pid[AcrGrpc__GsAck]) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrGrpc__GsHandlerFin():
            return sym("done")
        case AcrGrpc__GsWatchCancel():
            return acr_grpc__gs_kill_handler(hp)
        case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, coord)):
            return acr_grpc__gs_kill_handler(hp)
        case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, hp)):
            if al_truthy(acr_grpc__grpc_send(coord, AcrGrpc__GsFinish(sid, 2, "handler crashed", "", None, {}))):
                None
            else:
                sup.exit_actor(coord, sym("kill"))
            return sym("crashed")

# Spawn a watcher that spawns, monitors and supervises the handler actor for stream sid.
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_spawn_handler(coord: Pid[AcrGrpc__GsMsg], sid: int, dispatch: AcrGrpc__GsDispatchOf, path: str, req: str, md: dict[str, str]) -> Pid[AcrGrpc__GsWatchMsg]:
    return spawn(
        (lambda : (
            lambda wme:
                (
                    lambda hp:
                        (monitor(hp), monitor(coord), acr_grpc__gs_watch(coord, sid, hp))[-1]
                )(spawn(
                        (lambda : (dispatch(coord, sid, path, req, md), send(wme, AcrGrpc__GsHandlerFin()), sym("done"))[-1]),
                        None
                    ))
        )(self())),
        None
    )

# Handler metadata: request headers with "-bin" values decoded, client-sent grpc-peer-cert-bin
# removed, and the verified mTLS client certificate (DER) added under grpc-peer-cert-bin.
# local
# !caps: !e
def acr_grpc__gs_handler_md(st: AcrGrpc__GsConn, hdrs: dict[str, str]) -> dict[str, str]:
    md = acr_grpc__md_decode(map_del(map_del(hdrs, "grpc-peer-cert-bin"), "grpc-peer-cert"))
    if al_num_eq(al_len(acr_grpc__gsconn_peer_cert(st)), 0):
        return md
    else:
        return map_put(md, "grpc-peer-cert-bin", acr_grpc__gsconn_peer_cert(st))

# Calculate one RPC deadline from the first HEADERS, including the configured server cap.
# Clamps effective duration to 1_000_000_000 ms (~11.5 days) so ns conversion never wraps i64.
# local
# !caps: !e
def acr_grpc__gs_deadline(st: AcrGrpc__GsConn, hdrs: dict[str, str], at_ns: int) -> int:
    cap = acr_grpc__grpcserveropts_max_handler_ms(acr_grpc__gsconn_opts(st))
    tmo = (acr_grpc__grpc_parse_timeout(hdrs.get("grpc-timeout")) if ("grpc-timeout" in hdrs) else -1)
    eff0 = ((cap if (cap > 0) else -1) if (tmo < 0) else (acr_grpc__imin(cap, tmo) if (cap > 0) else tmo))
    eff = (1000000000 if (eff0 > 1000000000) else eff0)
    if (eff < 0):
        return 0
    else:
        return al_wrap((at_ns + al_wrap((eff * 1000000))))

# Detect expiration without treating the zero sentinel as an elapsed deadline.
# local
def acr_grpc__gs_expired_p(s: AcrGrpc__GsStream, now: int) -> bool:
    return (
        al_bool((acr_grpc__gsstream_deadline(s) > 0)) and
        al_bool((acr_grpc__gsstream_deadline(s) <= now))
    )

# Drop unsent DATA at expiration. Reset if sending trailers would leave a partial gRPC message.
# local
# !caps: (!actors !e)
def acr_grpc__gs_expire(st: AcrGrpc__GsConn, sid: int, s: AcrGrpc__GsStream) -> AcrGrpc__GsConn:
    if (not al_truthy(acr_grpc__gsstream_resp_started(s))):
        return acr_grpc__gs_reject(st, sid, acr_grpc__gsstream_remote_closed(s), 4, "deadline exceeded")
    elif (acr_grpc__gsstream_out_off(s) > 0):
        return acr_grpc__gs_reset(st, sid, 8)
    else:
        return acr_grpc__gs_drop(acr_grpc__gs_emit_headers(st, sid, acr_grpc__gs_status_pairs(4, "deadline exceeded", {}), True), sid)

# Validate a complete request body: exactly one uncompressed message within max-recv is required
# (anything else is INTERNAL or RESOURCE_EXHAUSTED), then the handler actor starts unless max-streams
# handlers (cancelled ones included) are still live, which keeps rapid resets bounded.
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_dispatch_body(st: AcrGrpc__GsConn, sid: int, s0: AcrGrpc__GsStream, body: str) -> AcrGrpc__GsConn:
    __xar_m = pb.grpc_decode_stream(body)
    if False:
        return acr_grpc__gs_drop(acr_grpc__gs_trailers_only(st, sid, 13, ("malformed grpc request frame: " + e), {}), sid)
    elif False:
        if (not al_num_eq(al_len(frames), 1)):
            return acr_grpc__gs_drop(acr_grpc__gs_trailers_only(st, sid, 13, ("unary request must carry exactly one message, got " + str(al_len(frames))), {}), sid)
        elif al_truthy(pb.grpcframe_compressed(head(frames))):
            return acr_grpc__gs_drop(acr_grpc__gs_trailers_only(st, sid, 13, "compressed message without grpc-encoding", {}), sid)
        elif (al_len(pb.grpcframe_payload(head(frames))) > acr_grpc__grpcserveropts_max_recv(acr_grpc__gsconn_opts(st))):
            return acr_grpc__gs_drop(acr_grpc__gs_trailers_only(st, sid, 8, "request exceeds max receive message size", {}), sid)
        elif (al_len(acr_grpc__gsconn_watchers(st)) >= acr_grpc__grpcserveropts_max_streams(acr_grpc__gsconn_opts(st))):
            return acr_grpc__gs_drop(acr_grpc__gs_trailers_only(st, sid, 14, "too many in-flight handlers", {}), sid)
        else:
            md = acr_grpc__gs_handler_md(st, acr_grpc__gsstream_headers(s0))
            if al_truthy(acr_grpc__gs_expired_p(s0, net.acr_monotonic_ns())):
                return acr_grpc__gs_expire(st, sid, s0)
            else:
                w = acr_grpc__gs_spawn_handler(self(), sid, acr_grpc__gsconn_routes_dispatch(st), acr_grpc__gsstream_path(s0), pb.grpcframe_payload(head(frames)), md)
                monitor(w)
                return acr_grpc__gs_put(acr_grpc__gs_bump(acr_grpc__gsconn_with_watchers(st, map_put(acr_grpc__gsconn_watchers(st), w, True))), sid, acr_grpc__gsstream_with_watcher(s0, w))
    else:
        return None

# Dispatch a stream whose request is complete; only a started handler counts as idle-budget progress,
# so malformed or empty requests cannot keep a connection alive.
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_dispatch(st: AcrGrpc__GsConn, sid: int, s: AcrGrpc__GsStream) -> AcrGrpc__GsConn:
    if al_truthy(acr_grpc__gs_expired_p(s, net.acr_monotonic_ns())):
        return acr_grpc__gs_expire(st, sid, s)
    else:
        return acr_grpc__gs_dispatch_body(st, sid, acr_grpc__gsstream_with_chunks(s, None), bytes_concat(reverse(acr_grpc__gsstream_chunks(s))))

# Connection-specific header names forbidden in HTTP/2 (RFC 9113 Section 8.2.2).
# local
def acr_grpc__conn_specific_p(k: str) -> bool:
    return (
        al_equal(k, "connection") or
        (
            al_equal(k, "keep-alive") or
            (
                al_equal(k, "proxy-connection") or
                (al_equal(k, "transfer-encoding") or al_equal(k, "upgrade"))
            )
        )
    )

# True when a header value holds no NUL, CR or LF byte.
# local
def acr_grpc__hv_ok_loop(v: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy((
        lambda c:
            (al_bool(al_num_eq(c, 0)) or (al_bool(al_num_eq(c, 10)) or al_bool(al_num_eq(c, 13))))
    )(al_at(v, i))):
        return None
    else:
        return acr_grpc__hv_ok_loop(v, al_wrap((i + 1)), n)

# True for ASCII SP or HTAB.
# local
def acr_grpc__ws_byte_p(c: int) -> bool:
    return (al_bool(al_num_eq(c, 32)) or al_bool(al_num_eq(c, 9)))

# RFC 9113 Section 8.2.1 field value check: no NUL, CR or LF anywhere and no leading or trailing
# SP or HTAB.
# local
def acr_grpc__hv_ok(v: str) -> bool:
    n = al_len(v)
    return (
        (
            al_bool(al_num_eq(n, 0)) or
            al_bool((not (al_truthy(acr_grpc__ws_byte_p(al_at(v, 0))) or
                al_truthy(acr_grpc__ws_byte_p(al_at(v, al_wrap((n - 1))))))))
        )
        if al_truthy(acr_grpc__hv_ok_loop(v, 0, n))
        else None
    )

# True when a header name holds no uppercase, control, space, DEL, non-ASCII or colon byte.
# local
def acr_grpc__hn_ok_loop(k: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy((
        lambda c:
            (
                al_bool((c <= 32)) or
                (
                    al_bool((c >= 127)) or
                    ((al_bool((c >= 65)) and al_bool((c <= 90))) or al_bool(al_num_eq(c, 58)))
                )
            )
    )(al_at(k, i))):
        return None
    else:
        return acr_grpc__hn_ok_loop(k, al_wrap((i + 1)), n)

# A failed header validation result carrying detail d.
# local
def acr_grpc__make_gsreqhdrs_err(ps: dict[str, str], hs: dict[str, str], d: str) -> AcrGrpc__GsReqHdrs:
    return acr_grpc__make_gsreqhdrs(d, ps, hs)

# Join each field once, in wire order, keeping cookies' distinct HTTP/2 separator.
# local
def acr_grpc__gs_join_hdrs(frags: dict[str, list[str]], ks: list[str], out: dict[str, str]) -> dict[str, str]:
    if (ks is None):
        return out
    else:
        k = head(ks)
        parts = frags.get(k)
        return acr_grpc__gs_join_hdrs(frags, tail(ks), map_put(out, k, bytes_concat(reverse(parts))))

# Validate decoded fields in wire order; hold duplicates as fragments until the entire list is valid.
# local
def acr_grpc__gs_parse_hdrs(pairs: list[tuple[str, str]], trailers_p: bool, seen_reg: bool, r: AcrGrpc__GsReqHdrs, frags: dict[str, list[str]]) -> AcrGrpc__GsReqHdrs:
    if (pairs is None):
        return acr_grpc__gsreqhdrs_with_headers(
            r,
            ({} if al_truthy(trailers_p) else acr_grpc__gs_join_hdrs(frags, map_keys(frags), {}))
        )
    else:
        k = head(head(pairs))
        v = tail(head(pairs))
        ps = acr_grpc__gsreqhdrs_pseudo(r)
        hs = acr_grpc__gsreqhdrs_headers(r)
        if al_num_eq(al_len(k), 0):
            return acr_grpc__make_gsreqhdrs_err(ps, hs, "empty header name")
        elif (not al_truthy(acr_grpc__hv_ok(v))):
            return acr_grpc__make_gsreqhdrs_err(ps, hs, "invalid header value")
        elif al_num_eq(al_at(k, 0), 58):
            if al_truthy(trailers_p):
                return acr_grpc__make_gsreqhdrs_err(ps, hs, "pseudo-header in trailers")
            elif al_truthy(seen_reg):
                return acr_grpc__make_gsreqhdrs_err(ps, hs, "pseudo-header after regular header")
            elif (not (al_equal(k, ":method") or
                al_equal(k, ":scheme") or
                al_equal(k, ":path") or
                al_equal(k, ":authority"))):
                return acr_grpc__make_gsreqhdrs_err(ps, hs, ("unknown pseudo-header " + k))
            elif (k in ps):
                return acr_grpc__make_gsreqhdrs_err(ps, hs, ("duplicate pseudo-header " + k))
            else:
                return acr_grpc__gs_parse_hdrs(tail(pairs), trailers_p, None, acr_grpc__gsreqhdrs_with_pseudo(r, map_put(ps, k, v)), frags)
        elif (not al_truthy(acr_grpc__hn_ok_loop(k, 0, al_len(k)))):
            return acr_grpc__make_gsreqhdrs_err(ps, hs, "invalid header name")
        elif al_truthy(acr_grpc__conn_specific_p(k)):
            return acr_grpc__make_gsreqhdrs_err(ps, hs, ("connection-specific header " + k))
        elif (al_equal(k, "te") and (not al_equal(v, "trailers"))):
            return acr_grpc__make_gsreqhdrs_err(ps, hs, "te other than trailers")
        else:
            prev = al_map_get_or(frags, k, None)
            parts = ([v] if (prev is None) else cons(v, cons(("; " if al_equal(k, "cookie") else ", "), prev)))
            return acr_grpc__gs_parse_hdrs(tail(pairs), trailers_p, True, r, (frags if al_truthy(trailers_p) else map_put(frags, k, parts)))

# Check required request pseudo-headers after parsing (RFC 9113 Section 8.3.1).
# local
def acr_grpc__gs_req_hdrs(pairs: list[tuple[str, str]]) -> AcrGrpc__GsReqHdrs:
    r = acr_grpc__gs_parse_hdrs(pairs, None, None, acr_grpc__make_gsreqhdrs("", {}, {}), {})
    ps = acr_grpc__gsreqhdrs_pseudo(r)
    if (not al_equal(acr_grpc__gsreqhdrs_err(r), "")):
        return r
    elif (not ((":method" in ps) and (":scheme" in ps) and (":path" in ps))):
        return acr_grpc__gsreqhdrs_with_err(r, "missing required pseudo-header")
    elif (al_num_eq(al_len(ps.get(":method")), 0) or
        al_num_eq(al_len(ps.get(":scheme")), 0) or
        al_num_eq(al_len(ps.get(":path")), 0)):
        return acr_grpc__gsreqhdrs_with_err(r, "empty required pseudo-header")
    else:
        return r

# Open a validated new stream: answer HTTP and gRPC protocol errors at once, otherwise record it
# (dispatching immediately when the HEADERS already ended the stream).
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_open_stream(st: AcrGrpc__GsConn, sid: int, pairs: list[tuple[str, str]], es: bool, at_ns: int) -> AcrGrpc__GsConn:
    r = acr_grpc__gs_req_hdrs(pairs)
    ps = acr_grpc__gsreqhdrs_pseudo(r)
    hs = acr_grpc__gsreqhdrs_headers(r)
    path = al_map_get_or(ps, ":path", "")
    tmo_s = al_map_get_or(hs, "grpc-timeout", "")
    enc = al_map_get_or(hs, "grpc-encoding", "identity")
    if (not al_equal(acr_grpc__gsreqhdrs_err(r), "")):
        return acr_grpc__gs_push(st, h2.acr_h2_frame_rst_stream(sid, 1))
    elif (not al_equal(ps.get(":method"), "POST")):
        return acr_grpc__gs_reject_http(st, sid, es, 405)
    elif (not al_truthy(acr_grpc__grpc_content_type_p(al_map_get_or(hs, "content-type", "")))):
        return acr_grpc__gs_reject_http(st, sid, es, 415)
    elif (not al_equal(al_map_get_or(hs, "te", ""), "trailers")):
        return acr_grpc__gs_reject(st, sid, es, 13, "te: trailers required")
    elif (not al_equal(enc, "identity")):
        return acr_grpc__gs_reject(st, sid, es, 12, ("unsupported grpc-encoding " + enc))
    elif (("grpc-timeout" in hs) and (acr_grpc__grpc_parse_timeout(tmo_s) < 0)):
        return acr_grpc__gs_reject(st, sid, es, 13, "malformed grpc-timeout")
    elif (not (path in acr_grpc__gsconn_routes_paths(st))):
        return acr_grpc__gs_reject(st, sid, es, 12, ("unknown method " + path))
    else:
        s = acr_grpc__make_gsstream(
            path,
            hs,
            None,
            0,
            acr_grpc__gs_stream_window(),
            0,
            es,
            None,
            acr_grpc__gsconn_peer_init_win(st),
            None,
            None,
            0,
            0,
            None,
            None,
            None,
            acr_grpc__gs_deadline(st, hs, at_ns),
            at_ns
        )
        st1 = acr_grpc__gs_put(st, sid, s)
        if al_truthy(acr_grpc__gs_expired_p(s, net.acr_monotonic_ns())):
            return acr_grpc__gs_expire(st1, sid, s)
        elif al_truthy(es):
            return acr_grpc__gs_dispatch(st1, sid, s)
        else:
            return st1

# Skip a length-prefixed HPACK literal without decoding its string bytes.
# local
def acr_grpc__gs_hpack_skip_str(block: str, pos: int) -> int:
    __xar_m = h2.acr_h2_hpack_int_decode(block, pos, 7)
    if False:
        return -1
    elif False:
        if (size > al_wrap((al_len(block) - start))):
            return -1
        else:
            return al_wrap((start + size))
    else:
        return None

# Locate the end of a literal field; indexed fields and size updates end at the prefix integer.
# local
def acr_grpc__gs_hpack_field_end(block: str, pos: int, prefix: int) -> int:
    __xar_m = h2.acr_h2_hpack_int_decode(block, pos, prefix)
    if False:
        return -1
    elif False:
        if (al_num_eq(prefix, 7) or al_num_eq(prefix, 5)):
            return next
        else:
            val = (acr_grpc__gs_hpack_skip_str(block, next) if al_num_eq(idx, 0) else next)
            if (val < 0):
                return -1
            else:
                return acr_grpc__gs_hpack_skip_str(block, val)
    else:
        return None

# Decode one representation at a time, charging RFC 7541 field sizes and bounding leading dynamic
# table size updates before retaining any pair. On overflow close the connection.
# local
def acr_grpc__gs_hpack_decode(ctx: h2.Hpackctx, block: str, pos: int, size: int, count: int, upds: int, acc: list[tuple[str, str]]) -> h2.Hpackdecoderes:
    if al_num_eq(pos, al_len(block)):
        return h2.hpackok(reverse(acc), ctx)
    else:
        b = al_at(block, pos)
        prefix = (7 if (b >= 128) else (6 if (b >= 64) else (5 if (b >= 32) else 4)))
        next = acr_grpc__gs_hpack_field_end(block, pos, prefix)
        if (next < 0):
            return h2.hpackerr("truncated HPACK representation")
        elif (al_num_eq(prefix, 5) and (count > 0)):
            return h2.hpackerr("HPACK size update after header field")
        elif (al_num_eq(prefix, 5) and (upds >= 32)):
            return h2.hpackerr("too many HPACK dynamic table size updates")
        elif ((not al_num_eq(prefix, 5)) and (count >= 128)):
            return h2.hpackerr("too many decoded header fields")
        else:
            __xar_m = h2.acr_h2_hpack_decode(ctx, al_sub(block, pos, next))
            if False:
                return h2.hpackerr(detail)
            elif False:
                if (fields is None):
                    return acr_grpc__gs_hpack_decode(ctx1, block, next, size, count, al_wrap((upds + 1)), acc)
                else:
                    p = head(fields)
                    total = al_wrap((size + al_wrap((32 + al_wrap((al_len(head(p)) + al_len(tail(p))))))))
                    if (total > 65536):
                        return h2.hpackerr("decoded header list exceeds 64 KiB")
                    else:
                        return acr_grpc__gs_hpack_decode(ctx1, block, next, total, al_wrap((count + 1)), upds, cons(p, acc))
            else:
                return None

# Decode before admitting the stream, since all header blocks share a dynamic table.
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_finish_headers(st: AcrGrpc__GsConn, sid: int, block: str, es: bool, at_ns: int) -> AcrGrpc__GsConn | None:
    __xar_m = acr_grpc__gs_hpack_decode(acr_grpc__gsconn_dec(st), block, 0, 0, 0, 0, None)
    if False:
        return acr_grpc__gs_fatal(st, 9, detail)
    elif False:
        st1 = acr_grpc__gsconn_with_dec(st, dec1)
        ss = acr_grpc__gsconn_streams(st1)
        if (sid in ss):
            s = ss.get(sid)
            if al_truthy(acr_grpc__gsstream_remote_closed(s)):
                return acr_grpc__gs_reset(st1, sid, 5)
            elif (not al_truthy(es)):
                return acr_grpc__gs_reset(st1, sid, 1)
            elif (not al_equal(acr_grpc__gsreqhdrs_err(acr_grpc__gs_parse_hdrs(pairs, True, None, acr_grpc__make_gsreqhdrs("", {}, {}), {})), "")):
                return acr_grpc__gs_reset(st1, sid, 1)
            else:
                s1 = acr_grpc__gsstream_with_remote_closed(s, True)
                return acr_grpc__gs_dispatch(acr_grpc__gs_put(st1, sid, s1), sid, s1)
        elif al_num_eq((sid & 1), 0):
            return acr_grpc__gs_fatal(st1, 1, "even stream id from client")
        elif (sid <= acr_grpc__gsconn_last_sid(st1)):
            return acr_grpc__gs_push(st1, h2.acr_h2_frame_rst_stream(sid, 5))
        else:
            st2 = acr_grpc__gsconn_with_last_sid(st1, sid)
            if al_truthy(acr_grpc__gsconn_goaway_in(st2)):
                return acr_grpc__gs_push(st2, h2.acr_h2_frame_rst_stream(sid, 7))
            elif ((al_len(acr_grpc__gsconn_streams(st2)) >= acr_grpc__grpcserveropts_max_streams(acr_grpc__gsconn_opts(st2))) or
                (al_len(acr_grpc__gsconn_watchers(st2)) >= acr_grpc__grpcserveropts_max_streams(acr_grpc__gsconn_opts(st2)))):
                return acr_grpc__gs_push(st2, h2.acr_h2_frame_rst_stream(sid, 7))
            else:
                return acr_grpc__gs_open_stream(st2, sid, pairs, es, at_ns)
    else:
        return None

# Strip PADDED and PRIORITY fields from a validated HEADERS payload.
# local
def acr_grpc__strip_headers(flags: int, payload: str) -> str:
    padded = al_bool((not al_num_eq((flags & 8), 0)))
    prio = al_bool((not al_num_eq((flags & 32), 0)))
    pad = (al_at(payload, 0) if al_truthy(padded) else 0)
    start = al_wrap(((1 if al_truthy(padded) else 0) + (5 if al_truthy(prio) else 0)))
    return al_sub(payload, start, al_wrap((al_len(payload) - pad)))

# Strip PADDED bytes from a validated DATA payload.
# local
def acr_grpc__strip_data(flags: int, payload: str) -> str:
    if al_num_eq((flags & 8), 0):
        return payload
    else:
        return al_sub(payload, 1, al_wrap((al_len(payload) - al_at(payload, 0))))

# Handle HEADERS: start a CONTINUATION sequence or finish the block now.
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_on_headers(st: AcrGrpc__GsConn, frame: h2.H2frame, at_ns: int) -> AcrGrpc__GsConn | None:
    flags = h2.h2frame_flags(frame)
    sid = h2.h2frame_stream_id(frame)
    es = al_bool((not al_num_eq((flags & 1), 0)))
    block = acr_grpc__strip_headers(flags, h2.h2frame_payload(frame))
    if al_num_eq((flags & 4), 0):
        return acr_grpc__gsconn_with_cont_at(
            acr_grpc__gsconn_with_cont_es(
                acr_grpc__gsconn_with_cont_chunks(acr_grpc__gsconn_with_cont_sid(st, sid), [block]),
                es
            ),
            at_ns
        )
    else:
        return acr_grpc__gs_finish_headers(st, sid, block, es, at_ns)

# Sum of fragment lengths.
# local
def acr_grpc__chunks_len(xs: list[str], acc: int) -> int:
    if (xs is None):
        return acc
    else:
        return acr_grpc__chunks_len(tail(xs), al_wrap((acc + al_len(head(xs)))))

# Handle a frame while a header block is open: only CONTINUATION on the same stream is legal, and
# blocks over 64 frames or 256 KiB are refused (ENHANCE_YOUR_CALM).
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_on_continuation(st: AcrGrpc__GsConn, frame: h2.H2frame) -> AcrGrpc__GsConn | None:
    sid = acr_grpc__gsconn_cont_sid(st)
    if ((not al_num_eq(h2.h2frame_ftype(frame), 9)) or
        (not al_num_eq(h2.h2frame_stream_id(frame), sid))):
        return acr_grpc__gs_fatal(st, 1, "expected CONTINUATION")
    else:
        chunks = cons(h2.h2frame_payload(frame), acr_grpc__gsconn_cont_chunks(st))
        if ((al_len(chunks) > 64) or (acr_grpc__chunks_len(chunks, 0) > 262144)):
            return acr_grpc__gs_fatal(st, 11, "header block too large")
        elif al_num_eq((h2.h2frame_flags(frame) & 4), 0):
            return acr_grpc__gsconn_with_cont_chunks(st, chunks)
        else:
            es = acr_grpc__gsconn_cont_es(st)
            return acr_grpc__gs_finish_headers(acr_grpc__gsconn_with_cont_es(
                acr_grpc__gsconn_with_cont_chunks(acr_grpc__gsconn_with_cont_sid(st, 0), None),
                None
            ), sid, bytes_concat(reverse(chunks)), es, acr_grpc__gsconn_cont_at(st))

# Credit the connection receive window once a quarter of it has been consumed.
# local
# !caps: !e
def acr_grpc__gs_credit_conn(st: AcrGrpc__GsConn, n: int) -> AcrGrpc__GsConn:
    un = al_wrap((acr_grpc__gsconn_conn_unacked(st) + n))
    if (un >= al_wrap((acr_grpc__gs_conn_window() // 4))):
        return acr_grpc__gs_push(acr_grpc__gsconn_with_conn_unacked(
            acr_grpc__gsconn_with_conn_recv_win(st, al_wrap((acr_grpc__gsconn_conn_recv_win(st) + un))),
            0
        ), h2.acr_h2_frame_window_update(0, un))
    else:
        return acr_grpc__gsconn_with_conn_unacked(st, un)

# Request body bytes that count as one unit of idle-budget progress, so a 1-byte trickle cannot
# keep an otherwise idle connection alive.
# local
def acr_grpc__gs_rx_unit() -> int:
    return 16384

# Record one progress event (first SETTINGS, handler start or finish, response DATA, request body).
# local
# !caps: !e
def acr_grpc__gs_bump(st: AcrGrpc__GsConn) -> AcrGrpc__GsConn:
    return acr_grpc__gsconn_with_activity(st, al_wrap((acr_grpc__gsconn_activity(st) + 1)))

# Count accepted request body bytes, recording progress once per gs-rx-unit bytes.
# local
# !caps: !e
def acr_grpc__gs_rx_credit(st: AcrGrpc__GsConn, n: int) -> AcrGrpc__GsConn:
    total = al_wrap((acr_grpc__gsconn_rx_progress(st) + n))
    if (total >= acr_grpc__gs_rx_unit()):
        return acr_grpc__gs_bump(acr_grpc__gsconn_with_rx_progress(st, 0))
    else:
        return acr_grpc__gsconn_with_rx_progress(st, total)

# Handle DATA: enforce connection and stream receive windows, the request size bound and stream
# state, buffer the body, return window credit, and dispatch on END_STREAM.
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_on_data(st: AcrGrpc__GsConn, frame: h2.H2frame, at_ns: int) -> AcrGrpc__GsConn | None:
    sid = h2.h2frame_stream_id(frame)
    flags = h2.h2frame_flags(frame)
    payload = h2.h2frame_payload(frame)
    n = al_len(payload)
    es = al_bool((not al_num_eq((flags & 1), 0)))
    cwin = al_wrap((acr_grpc__gsconn_conn_recv_win(st) - n))
    if (cwin < 0):
        return acr_grpc__gs_fatal(st, 3, "connection receive window exceeded")
    else:
        st0 = acr_grpc__gs_credit_conn(acr_grpc__gsconn_with_conn_recv_win(st, cwin), n)
        ss = acr_grpc__gsconn_streams(st0)
        if ((not (sid in ss)) and al_truthy(acr_grpc__gs_idle_sid_p(st0, sid))):
            return acr_grpc__gs_fatal(st0, 1, "DATA on idle stream")
        elif (not (sid in ss)):
            return st0
        elif al_truthy(acr_grpc__gsstream_remote_closed(ss.get(sid))):
            return acr_grpc__gs_reset(st0, sid, 5)
        elif (al_wrap((acr_grpc__gsstream_recv_win(ss.get(sid)) - n)) < 0):
            return acr_grpc__gs_reset(st0, sid, 3)
        else:
            s = ss.get(sid)
            data = acr_grpc__strip_data(flags, payload)
            total = al_wrap((acr_grpc__gsstream_recv_bytes(s) + al_len(data)))
            if (total > al_wrap((acr_grpc__grpcserveropts_max_recv(acr_grpc__gsconn_opts(st0)) + 5))):
                return acr_grpc__gs_reject(st0, sid, es, 8, "request exceeds max receive message size")
            else:
                un = al_wrap((acr_grpc__gsstream_unacked(s) + n))
                credit = (al_bool((not al_truthy(es))) and al_bool((un >= al_wrap((acr_grpc__gs_stream_window() // 4)))))
                s1 = acr_grpc__make_gsstream(
                    acr_grpc__gsstream_path(s),
                    acr_grpc__gsstream_headers(s),
                    (
                        cons(data, acr_grpc__gsstream_chunks(s))
                        if (al_len(data) > 0)
                        else acr_grpc__gsstream_chunks(s)
                    ),
                    total,
                    al_wrap((al_wrap((acr_grpc__gsstream_recv_win(s) - n)) + (un if al_truthy(credit) else 0))),
                    (0 if al_truthy(credit) else un),
                    es,
                    acr_grpc__gsstream_watcher(s),
                    acr_grpc__gsstream_send_win(s),
                    acr_grpc__gsstream_resp_started(s),
                    acr_grpc__gsstream_out(s),
                    acr_grpc__gsstream_out_off(s),
                    acr_grpc__gsstream_out_bytes(s),
                    acr_grpc__gsstream_trailers(s),
                    acr_grpc__gsstream_finished(s),
                    acr_grpc__gsstream_waiter(s),
                    acr_grpc__gsstream_deadline(s),
                    (at_ns if (al_len(data) > 0) else acr_grpc__gsstream_rx_at(s))
                )
                st1 = acr_grpc__gs_put(acr_grpc__gs_rx_credit((acr_grpc__gs_push(st0, h2.acr_h2_frame_window_update(sid, un)) if al_truthy(credit) else st0), al_len(data)), sid, s1)
                if al_truthy(es):
                    return acr_grpc__gs_dispatch(st1, sid, s1)
                else:
                    return st1

# Add delta to every stream send window, reporting whether any exceeds 2^31 - 1.
# local
def acr_grpc__gs_adjust_wins(ss: dict[int, AcrGrpc__GsStream], ks: list[int], delta: int, over: bool) -> tuple[dict[int, AcrGrpc__GsStream], bool]:
    if (ks is None):
        return cons(ss, over)
    else:
        s = ss.get(head(ks))
        nw = al_wrap((acr_grpc__gsstream_send_win(s) + delta))
        return acr_grpc__gs_adjust_wins(map_put(ss, head(ks), acr_grpc__gsstream_with_send_win(s, nw)), tail(ks), delta, (over if al_truthy(over) else al_bool((nw > 2147483647))))

# Apply SETTINGS entries from off (RFC 9113 Section 6.5.2), returning the first error code or 0.
# local
# !caps: !e
def acr_grpc__gs_settings_loop(st: AcrGrpc__GsConn, p: str, off: int) -> AcrGrpc__GsSet:
    if (off >= al_len(p)):
        return acr_grpc__make_gsset(0, st)
    else:
        id = acr_grpc__rd_u16(p, off)
        v = acr_grpc__rd_u32(p, al_wrap((off + 2)))
        next = al_wrap((off + 6))
        if al_num_eq(id, 1):
            return acr_grpc__gs_settings_loop(acr_grpc__gsconn_with_enc(st, h2.acr_h2_hpack_set_proto_max(acr_grpc__gsconn_enc(st), v)), p, next)
        elif (al_num_eq(id, 2) and (v > 1)):
            return acr_grpc__make_gsset(1, st)
        elif al_num_eq(id, 4):
            if (v > 2147483647):
                return acr_grpc__make_gsset(3, st)
            else:
                delta = al_wrap((v - acr_grpc__gsconn_peer_init_win(st)))
                ss = acr_grpc__gsconn_streams(st)
                adj = acr_grpc__gs_adjust_wins(ss, map_keys(ss), delta, None)
                if al_truthy(tail(adj)):
                    return acr_grpc__make_gsset(3, st)
                else:
                    return acr_grpc__gs_settings_loop(acr_grpc__gsconn_with_peer_init_win(acr_grpc__gsconn_with_streams(st, head(adj)), v), p, next)
        elif al_num_eq(id, 5):
            if ((v < 16384) or (v > 16777215)):
                return acr_grpc__make_gsset(1, st)
            else:
                return acr_grpc__gs_settings_loop(acr_grpc__gsconn_with_peer_max_frame(st, v), p, next)
        else:
            return acr_grpc__gs_settings_loop(st, p, next)

# True for a stream ID that is still idle: every even ID (the server never pushes) and every odd ID
# above the highest one the client opened (RFC 9113 Sections 5.1 and 5.1.1).
# local
# !caps: !e
def acr_grpc__gs_idle_sid_p(st: AcrGrpc__GsConn, sid: int) -> bool:
    return (al_bool(al_num_eq((sid & 1), 0)) or al_bool((sid > acr_grpc__gsconn_last_sid(st))))

# Handle WINDOW_UPDATE for the connection or one stream, then send any DATA it unblocked.
# local
# !caps: (!io !actors !try !e)
def acr_grpc__gs_on_window_update(st: AcrGrpc__GsConn, sid: int, inc: int) -> AcrGrpc__GsConn | None:
    ss = acr_grpc__gsconn_streams(st)
    if (al_num_eq(inc, 0) and al_num_eq(sid, 0)):
        return acr_grpc__gs_fatal(st, 1, "zero connection WINDOW_UPDATE")
    elif (al_num_eq(inc, 0) and (not (sid in ss)) and al_truthy(acr_grpc__gs_idle_sid_p(st, sid))):
        return acr_grpc__gs_fatal(st, 1, "WINDOW_UPDATE on idle stream")
    elif al_num_eq(inc, 0):
        return acr_grpc__gs_reset(st, sid, 1)
    elif al_num_eq(sid, 0):
        nw = al_wrap((acr_grpc__gsconn_conn_send_win(st) + inc))
        if (nw > 2147483647):
            return acr_grpc__gs_fatal(st, 3, "connection window overflow")
        else:
            return acr_grpc__gs_drain(acr_grpc__gsconn_with_conn_send_win(st, nw))
    elif (sid in ss):
        nw = al_wrap((acr_grpc__gsstream_send_win(ss.get(sid)) + inc))
        if (nw > 2147483647):
            return acr_grpc__gs_reset(st, sid, 3)
        else:
            return acr_grpc__gs_drain(acr_grpc__gs_put(st, sid, acr_grpc__gsstream_with_send_win(ss.get(sid), nw)))
    elif al_truthy(acr_grpc__gs_idle_sid_p(st, sid)):
        return acr_grpc__gs_fatal(st, 1, "WINDOW_UPDATE on idle stream")
    else:
        return st

# Dispatch one validated frame by type; nil means the connection was torn down.
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_on_frame(st: AcrGrpc__GsConn, frame: h2.H2frame, at_ns: int) -> AcrGrpc__GsConn | None:
    ftype = h2.h2frame_ftype(frame)
    flags = h2.h2frame_flags(frame)
    sid = h2.h2frame_stream_id(frame)
    payload = h2.h2frame_payload(frame)
    if (not al_num_eq(acr_grpc__gsconn_cont_sid(st), 0)):
        return acr_grpc__gs_on_continuation(st, frame)
    elif ((not al_truthy(acr_grpc__gsconn_got_settings(st))) and
        (not (al_num_eq(ftype, 4) and al_num_eq((flags & 1), 0)))):
        return acr_grpc__gs_fatal(st, 1, "first frame must be SETTINGS")
    elif al_num_eq(ftype, 0):
        return acr_grpc__gs_on_data(st, frame, at_ns)
    elif al_num_eq(ftype, 1):
        return acr_grpc__gs_on_headers(st, frame, at_ns)
    elif al_num_eq(ftype, 3):
        if ((not (sid in acr_grpc__gsconn_streams(st))) and al_truthy(acr_grpc__gs_idle_sid_p(st, sid))):
            return acr_grpc__gs_fatal(st, 1, "RST_STREAM on idle stream")
        else:
            return acr_grpc__gs_drop(st, sid)
    elif al_num_eq(ftype, 4):
        if (not al_num_eq((flags & 1), 0)):
            return st
        else:
            r = acr_grpc__gs_settings_loop((
                st
                if al_truthy(acr_grpc__gsconn_got_settings(st))
                else acr_grpc__gs_bump(acr_grpc__gsconn_with_got_settings(st, True))
            ), payload, 0)
            if al_num_eq(acr_grpc__gsset_err(r), 0):
                return acr_grpc__gs_drain(acr_grpc__gs_push(acr_grpc__gsset_st(r), h2.acr_h2_frame_settings_ack()))
            else:
                return acr_grpc__gs_fatal(st, acr_grpc__gsset_err(r), "invalid SETTINGS")
    elif al_num_eq(ftype, 5):
        return acr_grpc__gs_fatal(st, 1, "PUSH_PROMISE from client")
    elif al_num_eq(ftype, 6):
        if al_num_eq((flags & 1), 0):
            return acr_grpc__gs_push(st, h2.acr_h2_frame_ping(payload, True))
        else:
            return st
    elif al_num_eq(ftype, 7):
        return acr_grpc__gsconn_with_goaway_in(st, True)
    elif al_num_eq(ftype, 8):
        return acr_grpc__gs_on_window_update(st, sid, (acr_grpc__rd_u32(payload, 0) & 2147483647))
    elif al_num_eq(ftype, 9):
        return acr_grpc__gs_fatal(st, 1, "unexpected CONTINUATION")
    else:
        return st

# Cancel every live handler watcher and release every waiting emit.
# local
# !caps: (!actors !e)
def acr_grpc__gs_cancel_all(st: AcrGrpc__GsConn, ks: list[int]) -> bool:
    if (ks is None):
        return True
    else:
        acr_grpc__gs_drop(st, head(ks))
        return acr_grpc__gs_cancel_all(st, tail(ks))

# Socket writes are split into chunks of this size so the write budget bounds progress, not volume.
# local
def acr_grpc__gs_write_chunk() -> int:
    return 262144

# Connection write budget per chunk once SETTINGS arrived: a peer that accepts no bytes for 10 s is
# dead. It never depends on any stream's RPC deadline; expired RPCs are ended per stream instead.
# local
def acr_grpc__gs_write_ms() -> int:
    return 10000

# Write data from off in gs-write-chunk pieces, each under its own ms budget.
# local
# !caps: (!io !actors !try)
def acr_grpc__gs_write_loop(tr: h2.H2transport, data: str, off: int, ms: int) -> bool:
    if (off >= al_len(data)):
        return True
    else:
        end = acr_grpc__imin(al_len(data), al_wrap((off + acr_grpc__gs_write_chunk())))
        return (
            acr_grpc__gs_write_loop(tr, data, end, ms)
            if al_truthy(acr_grpc__tr_write_all(tr, al_sub(data, off, end), ms))
            else None
        )

# Flush the output buffer under budget ms (at least 1).
# local
# !caps: (!io !actors !try !e)
def acr_grpc__gs_write_out_ms(st: AcrGrpc__GsConn, ms: int) -> bool:
    wb = acr_grpc__gsconn_wbuf(st)
    if (wb is None):
        return True
    else:
        return acr_grpc__gs_write_loop(acr_grpc__gsconn_tr(st), bytes_concat(reverse(wb)), 0, (1 if (ms < 1) else ms))

# Flush the output buffer: bounded by the preface deadline until SETTINGS arrived, then by the
# per-chunk connection write budget.
# local
# !caps: (!io !actors !try !e)
def acr_grpc__gs_write_out(st: AcrGrpc__GsConn) -> bool:
    return acr_grpc__gs_write_out_ms(st, (
        acr_grpc__gs_write_ms()
        if al_truthy(acr_grpc__gsconn_got_settings(st))
        else acr_grpc__ms_until(acr_grpc__gsconn_preface_until(st), net.acr_monotonic_ns())
    ))

# Tear the connection down: cancel handlers and close the transport exactly once.
# local
# !caps: (!io !actors !try !e)
def acr_grpc__gs_shutdown(st: AcrGrpc__GsConn) -> bool:
    acr_grpc__gs_cancel_all(st, map_keys(acr_grpc__gsconn_streams(st)))
    return acr_grpc__tr_close(acr_grpc__gsconn_tr(st))

# Connection error: queue GOAWAY with code and detail, write it (1 s budget: the peer may be the
# reason the connection is going away), and tear down (always nil).
# local
# !caps: (!io !actors !try !e)
def acr_grpc__gs_fatal(st: AcrGrpc__GsConn, code: int, detail: str) -> AcrGrpc__GsConn | None:
    st1 = acr_grpc__gs_push(st, h2.acr_h2_frame_goaway(acr_grpc__gsconn_last_sid(st), code, detail))
    acr_grpc__gs_write_out_ms(st1, 1000)
    acr_grpc__gs_shutdown(st1)
    return None

# Idle budget of a connection in nanoseconds.
# local
# !caps: !e
def acr_grpc__gs_idle_ns(st: AcrGrpc__GsConn) -> int:
    return al_wrap((acr_grpc__grpcserveropts_idle_ms(acr_grpc__gsconn_opts(st)) * 1000000))

# True for a stream still waiting for its request (no END_STREAM yet, so no handler).
# local
def acr_grpc__gs_awaiting_p(s: AcrGrpc__GsStream) -> bool:
    return (
        al_bool((not al_truthy(acr_grpc__gsstream_remote_closed(s)))) and
        al_bool((acr_grpc__gsstream_watcher(s) is None))
    )

# True for an incomplete request that received no bytes for the idle budget.
# local
def acr_grpc__gs_stalled_p(s: AcrGrpc__GsStream, now: int, idle_ns: int) -> bool:
    return (
        al_bool((al_wrap((acr_grpc__gsstream_rx_at(s) + idle_ns)) <= now))
        if al_truthy(acr_grpc__gs_awaiting_p(s))
        else None
    )

# Expire all due RPCs and cancel stalled requests before processing another frame or handler output.
# local
# !caps: (!actors !e)
def acr_grpc__gs_expire_due(st: AcrGrpc__GsConn, keys: list[int], now: int) -> AcrGrpc__GsConn:
    if (keys is None):
        return st
    else:
        sid = head(keys)
        s = acr_grpc__gsconn_streams(st).get(sid)
        return acr_grpc__gs_expire_due((acr_grpc__gs_expire(st, sid, s) if al_truthy(acr_grpc__gs_expired_p(s, now)) else (acr_grpc__gs_reject(st, sid, None, 1, "request idle timeout") if al_truthy(acr_grpc__gs_stalled_p(s, now, acr_grpc__gs_idle_ns(st))) else st)), tail(keys), now)

# Recheck expiry after a blocking receive, before accepting new work for any stream.
# local
# !caps: (!io !actors !e)
def acr_grpc__gs_check_deadlines(st: AcrGrpc__GsConn) -> AcrGrpc__GsConn:
    return acr_grpc__gs_expire_due(st, map_keys(acr_grpc__gsconn_streams(st)), net.acr_monotonic_ns())

# Bound the next blocking operation by the earliest RPC deadline or stalled-request cutoff.
# local
def acr_grpc__gs_next_deadline(streams: dict[int, AcrGrpc__GsStream], keys: list[int], until: int, idle_ns: int) -> int:
    if (keys is None):
        return until
    else:
        s = streams.get(head(keys))
        d = acr_grpc__gsstream_deadline(s)
        u1 = (acr_grpc__imin(until, d) if (d > 0) else until)
        u2 = (
            acr_grpc__imin(u1, al_wrap((acr_grpc__gsstream_rx_at(s) + idle_ns)))
            if al_truthy(acr_grpc__gs_awaiting_p(s))
            else u1
        )
        return acr_grpc__gs_next_deadline(streams, tail(keys), u2, idle_ns)

# True when some stream's handler is still running: the connection then never counts as idle.
# local
def acr_grpc__gs_busy_p(streams: dict[int, AcrGrpc__GsStream], keys: list[int]) -> bool:
    if (keys is None):
        return None
    elif al_truthy((
        lambda s:
            (
                al_bool((not (acr_grpc__gsstream_watcher(s) is None))) and
                al_bool((not al_truthy(acr_grpc__gsstream_finished(s))))
            )
    )(streams.get(head(keys)))):
        return True
    else:
        return acr_grpc__gs_busy_p(streams, tail(keys))

# Retract a timed-out emit, leaving a later emit's waiter untouched.
# local
# !caps: (!actors !e)
def acr_grpc__gs_cancel_emit(st: AcrGrpc__GsConn, sid: int, token: int) -> AcrGrpc__GsConn:
    s = al_map_get_or(acr_grpc__gsconn_streams(st), sid, None)
    if (s is None):
        return st
    else:
        w = acr_grpc__gsstream_waiter(s)
        if ((not (w is None)) and al_num_eq(tail(w), token)):
            return acr_grpc__gs_reset(st, sid, 8)
        else:
            return st

# Forget a handler watcher that exited, freeing its in-flight handler slot.
# local
# !caps: !e
def acr_grpc__gs_watcher_down(st: AcrGrpc__GsConn, w: Pid[AcrGrpc__GsWatchMsg]) -> AcrGrpc__GsConn:
    return acr_grpc__gsconn_with_watchers(st, map_del(acr_grpc__gsconn_watchers(st), w))

# Handle protocol input, actor exits and timers while the coordinator owns the transport. seen is
# the activity count at the last progress mark. A connection with no running handler whose
# progress-at is older than the idle budget is closed cleanly with GOAWAY(NO_ERROR), whatever
# half-open streams, PINGs or other control frames it carries. A header block left unfinished
# (CONTINUATION pending) for 2 s is a connection error, GOAWAY(PROTOCOL_ERROR), busy or not.
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_loop(st: AcrGrpc__GsConn, reader: Pid[AcrGrpc__GsReadAck], seen: int) -> str:
    now = net.acr_monotonic_ns()
    init = al_bool((not al_truthy(acr_grpc__gsconn_got_settings(st))))
    in_cont = al_bool((not al_num_eq(acr_grpc__gsconn_cont_sid(st), 0)))
    cont_until = (al_wrap((acr_grpc__gsconn_cont_at(st) + 2000000000)) if al_truthy(in_cont) else 0)
    s0 = acr_grpc__gs_drain(acr_grpc__gs_expire_due(st, map_keys(acr_grpc__gsconn_streams(st)), now))
    busy = acr_grpc__gs_busy_p(acr_grpc__gsconn_streams(s0), map_keys(acr_grpc__gsconn_streams(s0)))
    s = (
        acr_grpc__gsconn_with_progress_at(s0, now)
        if (al_truthy(busy) or (not al_num_eq(acr_grpc__gsconn_activity(s0), seen)))
        else s0
    )
    ss = acr_grpc__gsconn_streams(s)
    idle_ns = acr_grpc__gs_idle_ns(s)
    idle_at = al_wrap((acr_grpc__gsconn_progress_at(s) + idle_ns))
    base_until = (acr_grpc__gsconn_preface_until(s) if al_truthy(init) else idle_at)
    until = (
        now
        if al_truthy(acr_grpc__gs_sendable_p(s, map_keys(ss)))
        else acr_grpc__gs_next_deadline(ss, map_keys(ss), (acr_grpc__imin(base_until, cont_until) if al_truthy(in_cont) else base_until), idle_ns)
    )
    if (al_truthy(init) and (now >= acr_grpc__gsconn_preface_until(s))):
        acr_grpc__gs_shutdown(s)
        return sym("preface-timeout")
    elif (al_truthy(in_cont) and (now >= cont_until)):
        acr_grpc__gs_fatal(s, 1, "header block timeout")
        return sym("header-timeout")
    elif ((not al_truthy(init)) and (not al_truthy(busy)) and (now >= idle_at)):
        acr_grpc__gs_fatal(s, 0, "idle timeout")
        return sym("idle-timeout")
    elif (not al_truthy(acr_grpc__gs_write_out(s))):
        acr_grpc__gs_shutdown(s)
        return sym("write-failed")
    else:
        s1 = acr_grpc__gsconn_with_wbuf(s, None)
        r = (
            lambda __xar_msg:
                (
                    s1
                    if (__xar_msg is None)
                    else (
                        lambda __xar_m:
                            (
                                (lambda frame, at_ns: (
                                    acr_grpc__gs_on_frame(acr_grpc__gs_check_deadlines(s1), frame, at_ns)
                                    if al_truthy(acr_grpc__grpc_send(reader, AcrGrpc__GsReadNext()))
                                    else (acr_grpc__gs_shutdown(s1), None)[-1]
                                ))(__xar_m.frame, __xar_m.at_ns)
                                if isinstance(__xar_m, AcrGrpc__GsInFrame)
                                else (
                                    (lambda code, detail: (
                                        (acr_grpc__gs_shutdown(s1), None)[-1]
                                        if al_num_eq(code, 0)
                                        else acr_grpc__gs_fatal(s1, code, detail)
                                    ))(__xar_m.code, __xar_m.detail)
                                    if isinstance(__xar_m, AcrGrpc__GsInEnd)
                                    else (
                                        (lambda p: (acr_grpc__gs_shutdown(s1), None)[-1])(head(tail(__xar_m)))
                                        if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: al_equal(p, reader))(head(tail(__xar_m))))
                                        else (
                                            (lambda p: acr_grpc__gs_watcher_down(s1, p))(head(tail(__xar_m)))
                                            if (is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None))))
                                            else (
                                                (lambda sid, data, reply_to, token: acr_grpc__gs_on_emit(acr_grpc__gs_check_deadlines(s1), sid, data, reply_to, token))(__xar_m.sid, __xar_m.data, __xar_m.reply_to, __xar_m.token)
                                                if isinstance(__xar_m, AcrGrpc__GsEmit)
                                                else (
                                                    (lambda sid, token: acr_grpc__gs_cancel_emit(s1, sid, token))(__xar_m.sid, __xar_m.token)
                                                    if isinstance(__xar_m, AcrGrpc__GsEmitCancel)
                                                    else (
                                                        (lambda sid, status, message, payload, unary, md: acr_grpc__gs_on_finish(acr_grpc__gs_check_deadlines(s1), sid, status, message, payload, unary, md))(__xar_m.sid, __xar_m.status, __xar_m.message, __xar_m.payload, __xar_m.unary, __xar_m.trailers)
                                                        if isinstance(__xar_m, AcrGrpc__GsFinish)
                                                        else (acr_grpc__gs_fatal(s1, 0, "server shutdown") if isinstance(__xar_m, AcrGrpc__GsStop) else None)
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                    )(__xar_msg[1])
                )
        )(recv_timeout(acr_grpc__ms_until(until, net.acr_monotonic_ns())))
        if (r is None):
            return sym("closed")
        elif (al_truthy(acr_grpc__gsconn_goaway_in(r)) and al_num_eq(al_len(acr_grpc__gsconn_streams(r)), 0)):
            acr_grpc__gs_write_out_ms(r, 1000)
            acr_grpc__gs_shutdown(r)
            return sym("goaway")
        else:
            return acr_grpc__gs_loop(r, reader, acr_grpc__gsconn_activity(s))

# Run one server connection: spawn its frame reader, send SETTINGS and the connection window
# increment, then enter the coordinator loop.
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_conn_run(tr: h2.H2transport, dispatch: AcrGrpc__GsDispatchOf, paths: dict[str, bool], opts: AcrGrpc__GrpcServerOpts, peer_cert: str) -> str:
    me: Pid[AcrGrpc__GsMsg] = self()
    now = net.acr_monotonic_ns()
    until = al_wrap((now + 2000000000))
    reader: Pid[AcrGrpc__GsReadAck] = spawn(
        (lambda : (monitor(me), acr_grpc__tr_watch(tr), acr_grpc__gs_reader_preface(tr, "", me))[-1]),
        None
    )
    init = (h2.acr_h2_frame_settings(
        [
            cons(3, acr_grpc__grpcserveropts_max_streams(opts)),
            cons(4, acr_grpc__gs_stream_window()),
            cons(6, 65536)
        ]
    ) + h2.acr_h2_frame_window_update(0, al_wrap((acr_grpc__gs_conn_window() - 65535))))
    st = acr_grpc__make_gsconn(
        tr,
        h2.acr_h2_hpack_new(4096),
        h2.acr_h2_hpack_new(4096),
        {},
        0,
        0,
        None,
        None,
        acr_grpc__gs_conn_window(),
        0,
        65535,
        65535,
        16384,
        None,
        None,
        [init],
        dispatch,
        paths,
        opts,
        peer_cert,
        until,
        0,
        now,
        0,
        0,
        {}
    )
    monitor(reader)
    return acr_grpc__gs_loop(st, reader, 0)

# Live connections: coordinator pid to its transport (closed by the manager if the coordinator crashes).
type AcrGrpc__GsConns = dict[Pid[AcrGrpc__GsMsg], h2.H2transport]

# Server manager state: routes, bounds, live connections, and the count of acceptor loops (the h2c
# accept loop or the TLS handshake pool) that have not reported done.
@dataclass(frozen=True)
class AcrGrpc__GsMgr:
    routes_dispatch: AcrGrpc__GsDispatchOf
    routes_paths: dict[str, bool]
    opts: AcrGrpc__GrpcServerOpts
    conns: AcrGrpc__GsConns
    loops: int

# Live connections per server.
# local
def acr_grpc__gs_conn_cap() -> int:
    return 256

# Ask every connection coordinator to stop.
# local
# !caps: (!actors !try)
def acr_grpc__gs_stop_conns(ks: list[Pid[AcrGrpc__GsMsg]]) -> bool:
    if (ks is None):
        return True
    else:
        if al_truthy(acr_grpc__grpc_send(head(ks), AcrGrpc__GsStop())):
            None
        else:
            sup.exit_actor(head(ks), sym("kill"))
        return acr_grpc__gs_stop_conns(tail(ks))

# Forget a coordinator that went down; one that did not exit normally may not have closed its
# transport, so a helper actor closes it (without blocking the manager on an unresponsive transport).
# local
# !caps: (!io !actors !try)
def acr_grpc__gs_conn_down(conns: AcrGrpc__GsConns, p: Pid[AcrGrpc__GsMsg], reason: str) -> AcrGrpc__GsConns:
    if (not (p in conns)):
        return conns
    else:
        tr = conns.get(p)
        if al_eq(reason, sym("normal")):
            None
        else:
            spawn((lambda : acr_grpc__tr_close(tr)), None)
        return map_del(conns, p)

# Drain after stop: refuse late-accepted transports and wait (bounded by deadline-ns) until every
# acceptor loop reported done and every connection is down.
# local
# !caps: (!io !actors !try !e)
def acr_grpc__gs_mgr_drain(m: AcrGrpc__GsMgr, deadline_ns: int) -> bool:
    left = al_wrap((al_wrap((deadline_ns - net.acr_monotonic_ns())) // 1000000))
    done = (
        al_bool(al_num_eq(al_len(acr_grpc__gsmgr_conns(m)), 0)) and
        al_bool((acr_grpc__gsmgr_loops(m) <= 0))
    )
    if (al_truthy(done) or (left <= 0)):
        return done
    else:
        __xar_msg = recv_timeout(left)  # recv-match
        if __xar_msg is None:
            return acr_grpc__gs_mgr_drain(m, deadline_ns)
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrGrpc__GsMgrAccept(_, _, acceptor, deadline):
                    acr_grpc__grpc_send(acceptor, AcrGrpc__GsAcceptAcked(deadline, None))
                    return acr_grpc__gs_mgr_drain(m, deadline_ns)
                case AcrGrpc__GsMgrAcceptorDone():
                    return acr_grpc__gs_mgr_drain(acr_grpc__gsmgr_with_loops(m, al_wrap((acr_grpc__gsmgr_loops(m) - 1))), deadline_ns)
                case [_xa_m0, p, reason] if _xa_m0 == sym("down"):
                    return acr_grpc__gs_mgr_drain(acr_grpc__gsmgr_with_conns(m, acr_grpc__gs_conn_down(acr_grpc__gsmgr_conns(m), p, reason)), deadline_ns)

# Admit one handed-off transport: spawn and monitor its coordinator unless the server is at its
# connection cap or the offer already expired; the acceptor closes the transport when not owned.
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_mgr_admit(m: AcrGrpc__GsMgr, tr: h2.H2transport, pc: str, acceptor: Pid[AcrGrpc__GsAcceptAck], deadline: int) -> AcrGrpc__GsMgr:
    if ((not (net.acr_monotonic_ns() < deadline)) or
        (al_len(acr_grpc__gsmgr_conns(m)) >= acr_grpc__gs_conn_cap())):
        acr_grpc__grpc_send(acceptor, AcrGrpc__GsAcceptAcked(deadline, None))
        return m
    else:
        dispatch = acr_grpc__gsmgr_routes_dispatch(m)
        paths = acr_grpc__gsmgr_routes_paths(m)
        opts = acr_grpc__gsmgr_opts(m)
        c: Pid[AcrGrpc__GsMsg] = spawn((lambda : acr_grpc__gs_conn_run(tr, dispatch, paths, opts, pc)), None)
        monitor(c)
        if al_truthy(acr_grpc__grpc_send(acceptor, AcrGrpc__GsAcceptAcked(deadline, True))):
            None
        elif al_truthy(acr_grpc__grpc_send(c, AcrGrpc__GsStop())):
            None
        else:
            sup.exit_actor(c, sym("kill"))
        return acr_grpc__gsmgr_with_conns(m, map_put(acr_grpc__gsmgr_conns(m), c, tr))

# Manager loop: spawns and monitors one coordinator per accepted transport and stops them all on
# GsMgrStop, replying once draining completes.
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_mgr_loop(m: AcrGrpc__GsMgr) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrGrpc__GsMgrAccept(tr, pc, acceptor, deadline):
            return acr_grpc__gs_mgr_loop(acr_grpc__gs_mgr_admit(m, tr, pc, acceptor, deadline))
        case AcrGrpc__GsMgrAcceptorDone():
            return acr_grpc__gs_mgr_loop(acr_grpc__gsmgr_with_loops(m, al_wrap((acr_grpc__gsmgr_loops(m) - 1))))
        case [_xa_m0, p, reason] if _xa_m0 == sym("down"):
            return acr_grpc__gs_mgr_loop(acr_grpc__gsmgr_with_conns(m, acr_grpc__gs_conn_down(acr_grpc__gsmgr_conns(m), p, reason)))
        case AcrGrpc__GsMgrStop(reply_to):
            acr_grpc__gs_stop_conns(map_keys(acr_grpc__gsmgr_conns(m)))
            ok = acr_grpc__gs_mgr_drain(m, al_wrap((net.acr_monotonic_ns() + al_wrap((al_wrap((acr_grpc__grpcserveropts_handshake_ms(acr_grpc__gsmgr_opts(m)) + 3000)) * 1000000)))))
            acr_grpc__grpc_send(reply_to, AcrGrpc__GsMgrStopped(ok))
            return sym("stopped")

# Most TLS handshakes in flight at once, matching the live-connection cap; sockets accepted beyond
# it are closed at once.
# local
def acr_grpc__gs_hs_cap() -> int:
    return 256

# In-flight TLS handshakes: handshake actor to the accepted socket the loop still owns.
type AcrGrpc__GsHs = dict[Pid[AcrGrpc__GsAcceptAck], int]

# One TLS handshake actor: run the parsed server profile (ALPN h2 enforced) on one accepted socket,
# release it from the accept loop, then hand the link to the manager.
# local
# !caps: (!io !fs-ro !actors !try)
def acr_grpc__gs_tls_hs_one(fd: int, cfg: tls.Tlsservercfg, tmo: int, mgr: Pid[AcrGrpc__GsMgrMsg], lp: Pid[AcrGrpc__GsPoolMsg]) -> str:
    link = acr_grpc__tls_link(tls.acr_tls_accept_fd_opts(fd, cfg, tmo))
    me: Pid[AcrGrpc__GsAcceptAck] = self()
    acr_grpc__grpc_send(lp, AcrGrpc__GsHsDone(me))
    if (link is None):
        return sym("failed")
    else:
        acr_grpc__gs_handoff(mgr, acr_grpc__grpctlslink_transport(link), acr_grpc__grpctlslink_peer_cert(link))
        return sym("accepted")

# Forget finished handshakes whose reports already arrived, without blocking. A handshake actor that
# died without reporting may still own its socket, which is closed here.
# local
# !caps: (!io !actors)
def acr_grpc__gs_hs_reap(hs: AcrGrpc__GsHs) -> AcrGrpc__GsHs:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return hs
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrGrpc__GsHsDone(a):
                return acr_grpc__gs_hs_reap(map_del(hs, a))
            case [_xa_m0, a, _] if _xa_m0 == sym("down"):
                if (a in hs):
                    net.acr_tcp_close(hs.get(a))
                return acr_grpc__gs_hs_reap(map_del(hs, a))

# Close every in-flight handshake socket so a stopping server never waits for slow clients.
# local
# !caps: !io
def acr_grpc__gs_hs_cancel(hs: AcrGrpc__GsHs, ks: list[Pid[AcrGrpc__GsAcceptAck]]) -> bool:
    if (ks is None):
        return True
    else:
        net.acr_tcp_close(hs.get(head(ks)))
        return acr_grpc__gs_hs_cancel(hs, tail(ks))

# Wait (bounded by until) for cancelled handshake actors to report or exit.
# local
# !caps: (!io !actors)
def acr_grpc__gs_hs_drain(hs: AcrGrpc__GsHs, until: int) -> bool:
    left = acr_grpc__ms_until(until, net.acr_monotonic_ns())
    if (al_num_eq(al_len(hs), 0) or al_num_eq(left, 0)):
        return al_bool(al_num_eq(al_len(hs), 0))
    else:
        __xar_msg = recv_timeout(left)  # recv-match
        if __xar_msg is None:
            return acr_grpc__gs_hs_drain(hs, until)
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrGrpc__GsHsDone(a):
                    return acr_grpc__gs_hs_drain(map_del(hs, a), until)
                case [_xa_m0, a, _] if _xa_m0 == sym("down"):
                    return acr_grpc__gs_hs_drain(map_del(hs, a), until)

# TLS accept loop: accept raw TCP sockets like h2c and give each its own handshake actor, so silent
# or slow clients never delay the next accept. At most gs-hs-cap handshakes run at once (excess
# sockets are closed); once the listener closes, in-flight handshake sockets are closed too.
# local
# !caps: (!io !fs-ro !actors !try)
def acr_grpc__gs_tls_accept_loop(lfd: int, cfg: tls.Tlsservercfg, tmo: int, mgr: Pid[AcrGrpc__GsMgrMsg], hs: AcrGrpc__GsHs) -> str:
    fd = net.acr_tcp_accept_opt(lfd, -1)
    hs1 = acr_grpc__gs_hs_reap(hs)
    if (not (fd is None)):
        if (al_len(hs1) >= acr_grpc__gs_hs_cap()):
            net.acr_tcp_close(fd)
            return acr_grpc__gs_tls_accept_loop(lfd, cfg, tmo, mgr, hs1)
        else:
            lp: Pid[AcrGrpc__GsPoolMsg] = self()
            a: Pid[AcrGrpc__GsAcceptAck] = spawn((lambda : (monitor(mgr), acr_grpc__gs_tls_hs_one(fd, cfg, tmo, mgr, lp))[-1]), None)
            monitor(a)
            return acr_grpc__gs_tls_accept_loop(lfd, cfg, tmo, mgr, map_put(hs1, a, fd))
    elif (net.acr_tcp_read_opt(lfd, 0, 0) is None):
        acr_grpc__gs_hs_cancel(hs1, map_keys(hs1))
        acr_grpc__gs_hs_drain(hs1, al_wrap((net.acr_monotonic_ns() + 2000000000)))
        acr_grpc__grpc_send(mgr, AcrGrpc__GsMgrAcceptorDone())
        return sym("stopped")
    else:
        __xar_msg = recv_timeout(20)  # recv-match
        if __xar_msg is None:
            None
        else:
            pass
        return acr_grpc__gs_tls_accept_loop(lfd, cfg, tmo, mgr, hs1)

# Transfer a transport only after acknowledged admission. The manager answers every offer (a stale one, past
# deadline, with owned nil), so waiting for that answer or its down notice with no racing timeout keeps a single
# owner: either a coordinator owns tr, or this acceptor closes it.
# local
# !caps: (!io !actors !try)
def acr_grpc__gs_handoff(mgr: Pid[AcrGrpc__GsMgrMsg], tr: h2.H2transport, pc: str) -> bool:
    deadline = al_wrap((net.acr_monotonic_ns() + 1000000000))
    if (al_truthy(acr_grpc__grpc_send(mgr, AcrGrpc__GsMgrAccept(tr, pc, self(), deadline))) and
        al_truthy((
            lambda __xar_m:
                (
                    (lambda d, owned: owned)(__xar_m.deadline, __xar_m.owned)
                    if (isinstance(__xar_m, AcrGrpc__GsAcceptAcked) and (lambda d, owned: al_num_eq(d, deadline))(__xar_m.deadline, __xar_m.owned))
                    else (
                        (lambda p: None)(head(tail(__xar_m)))
                        if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: al_equal(p, mgr))(head(tail(__xar_m))))
                        else None
                    )
                )
        )(recv()))):
        return True
    else:
        acr_grpc__tr_close(tr)
        return None

# Cleartext h2c accept loop: hand each accepted socket to the manager until the listener closes.
# local
# !caps: (!io !actors !try)
def acr_grpc__gs_tcp_accept_loop(lfd: int, mgr: Pid[AcrGrpc__GsMgrMsg]) -> str:
    fd = net.acr_tcp_accept_opt(lfd, -1)
    if (not (fd is None)):
        acr_grpc__gs_handoff(mgr, h2.h2tcptransport(fd), "")
        return acr_grpc__gs_tcp_accept_loop(lfd, mgr)
    elif (net.acr_tcp_read_opt(lfd, 0, 0) is None):
        acr_grpc__grpc_send(mgr, AcrGrpc__GsMgrAcceptorDone())
        return sym("stopped")
    else:
        __xar_msg = recv_timeout(20)  # recv-match
        if __xar_msg is None:
            None
        else:
            pass
        return acr_grpc__gs_tcp_accept_loop(lfd, mgr)

# Spawn the server manager actor expecting loops acceptor-loop done reports.
# local
# !caps: (!io !actors !e !try)
def acr_grpc__gs_spawn_mgr(dispatch: AcrGrpc__GsDispatchOf, paths: dict[str, bool], opts: AcrGrpc__GrpcServerOpts, loops: int) -> Pid[AcrGrpc__GsMgrMsg]:
    return spawn(
        (lambda : acr_grpc__gs_mgr_loop(acr_grpc__make_gsmgr(dispatch, paths, opts, {}, loops))),
        None
    )

# Start a cleartext h2c gRPC server dispatching through a statically effect-checked thunk: paths
# names every method the server answers (anything else is UNIMPLEMENTED) and dispatch starts the
# method at path in its handler actor. Needs no !dyn, whatever capabilities the handlers use.
# !caps: (!io !actors !e !try)
def acr_grpc__grpc_server_start_dispatch_opts(port: int, dispatch: AcrGrpc__GsDispatchOf, paths: dict[str, bool], opts: AcrGrpc__GrpcServerOpts) -> AcrGrpc__GrpcServer | None:
    lr = net.acr_tcp_listen_opt(port)
    if (lr is None):
        return None
    else:
        lfd = head(lr)
        mgr = acr_grpc__gs_spawn_mgr(dispatch, paths, acr_grpc__gs_norm_opts(opts), 1)
        spawn((lambda : (monitor(mgr), acr_grpc__gs_tcp_accept_loop(lfd, mgr))[-1]), None)
        return acr_grpc__make_grpcserver(lfd, tail(lr), mgr)

# Start a cleartext h2c gRPC server on port (0 picks an ephemeral port) with explicit bounds.
# !caps: (!io !actors !dyn !try)
def acr_grpc__grpc_server_start_opts(port: int, routes: AcrGrpc__GrpcRoutes, opts: AcrGrpc__GrpcServerOpts) -> AcrGrpc__GrpcServer | None:
    return acr_grpc__grpc_server_start_dispatch_opts(port, acr_grpc__gs_legacy_dispatch(routes), acr_grpc__route_paths(routes), opts)

# Start a cleartext h2c gRPC server with default bounds.
# !caps: (!io !actors !dyn !try)
def acr_grpc__grpc_server_start(port: int, routes: AcrGrpc__GrpcRoutes) -> AcrGrpc__GrpcServer | None:
    return acr_grpc__grpc_server_start_opts(port, routes, acr_grpc__grpc_default_server_opts())

# True for a TLS option value naming a supported key kind and cipher preference.
# local
def acr_grpc__tls_opts_ok(key: str, cert_der: str, topts: dict[str, str]) -> bool:
    kk = al_map_get_or(topts, sym("key-kind"), "ed25519")
    cp = al_map_get_or(topts, sym("cipher-pref"), "")
    return (
        al_bool(al_num_eq(al_len(key), 32)) and
        (
            al_bool((al_len(cert_der) > 0)) and
            (
                (al_equal(kk, "ed25519") or al_equal(kk, "p256")) and
                (al_equal(cp, "") or (al_equal(cp, "aes128gcm") or al_equal(cp, "chacha20")))
            )
        )
    )

# Handshake budget: a well-formed 'timeout-ms option (1..9 digits) or the server's handshake-ms;
# -1 when the option is malformed.
# local
def acr_grpc__gs_hs_ms(topts: dict[str, str], dflt: int) -> int:
    s = al_map_get_or(topts, sym("timeout-ms"), "")
    if (not (sym("timeout-ms") in topts)):
        return dflt
    elif (al_num_eq(al_len(s), 0) or (al_len(s) > 9)):
        return -1
    else:
        return acr_grpc__parse_digits(s, 0, al_len(s), 0)

# Start a TLS 1.3 ALPN h2 gRPC server: cert-der and key (32-byte Ed25519 seed or P-256 scalar per
# 'key-kind) plus acr-tls-accept-opts options ('cipher-pref, 'client-ca-pem, 'require-client-cert for
# mTLS, 'timeout-ms); ALPN is always "h2". The options are parsed once; one accept loop hands every
# socket to its own handshake actor, so silent sockets cannot block new clients. nil when the options
# are invalid (an unreadable 'client-ca-pem path included) or the port cannot be bound. Methods are
# dispatched through the statically effect-checked thunk, exactly as for h2c.
# !caps: (!io !fs-ro !actors !e !try)
def acr_grpc__grpc_server_start_dispatch_tls_opts(port: int, dispatch: AcrGrpc__GsDispatchOf, paths: dict[str, bool], cert_der: str, key: str, topts: dict[str, str], opts: AcrGrpc__GrpcServerOpts) -> AcrGrpc__GrpcServer | None:
    o = acr_grpc__gs_norm_opts(opts)
    tmo = acr_grpc__gs_hs_ms(topts, acr_grpc__grpcserveropts_handshake_ms(o))
    cfg = (
        (
            lambda r:
                (al_at(r, 1) if (vecp(r) and al_eq(al_at(r, 0), sym("ok"))) else None)
        )(xa_try((lambda : tls.acr_tls_server_cfg_opts(cert_der, key, map_put(topts, sym("alpn"), "h2")))))
        if (al_truthy(acr_grpc__tls_opts_ok(key, cert_der, topts)) and (tmo > 0))
        else None
    )
    if (cfg is None):
        return None
    else:
        lr = net.acr_tcp_listen_opt(port)
        if (lr is None):
            return None
        else:
            lfd = head(lr)
            mgr = acr_grpc__gs_spawn_mgr(dispatch, paths, o, 1)
            spawn((lambda : (monitor(mgr), acr_grpc__gs_tls_accept_loop(lfd, cfg, tmo, mgr, {}))[-1]), None)
            return acr_grpc__make_grpcserver(lfd, tail(lr), mgr)

# Start a TLS 1.3 ALPN h2 gRPC server from a legacy untyped route table, with explicit bounds.
# !caps: (!io !fs-ro !actors !dyn !try)
def acr_grpc__grpc_server_start_tls_opts(port: int, routes: AcrGrpc__GrpcRoutes, cert_der: str, key: str, topts: dict[str, str], opts: AcrGrpc__GrpcServerOpts) -> AcrGrpc__GrpcServer | None:
    return acr_grpc__grpc_server_start_dispatch_tls_opts(port, acr_grpc__gs_legacy_dispatch(routes), acr_grpc__route_paths(routes), cert_der, key, topts, opts)

# Start a TLS 1.3 ALPN h2 gRPC server with default bounds.
# !caps: (!io !fs-ro !actors !dyn !try)
def acr_grpc__grpc_server_start_tls(port: int, routes: AcrGrpc__GrpcRoutes, cert_der: str, key: str, topts: dict[str, str]) -> AcrGrpc__GrpcServer | None:
    return acr_grpc__grpc_server_start_tls_opts(port, routes, cert_der, key, topts, acr_grpc__grpc_default_server_opts())

# Bound port of a running server.
def acr_grpc__grpc_server_port(srv: AcrGrpc__GrpcServer) -> int:
    return acr_grpc__grpcserver_port(srv)

# Stop a server: close the listener (waking every acceptor), GOAWAY and close every connection, and
# wait until acceptors and connections are gone; t when shutdown completed in time. The manager exits right
# after replying and its down notice is consumed, so the caller's mailbox is left as it was.
# !caps: (!io !actors)
def acr_grpc__grpc_server_stop(srv: AcrGrpc__GrpcServer) -> bool:
    me: Pid[AcrGrpc__GsMgrReply] = self()
    mgr = acr_grpc__grpcserver_mgr(srv)
    net.acr_tcp_close(acr_grpc__grpcserver_lfd(srv))
    monitor(mgr)
    send(mgr, AcrGrpc__GsMgrStop(me))
    __xar_msg = recv_timeout(30000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrGrpc__GsMgrStopped(ok):
                __xar_msg_2 = recv_timeout(5000)  # recv-match
                if __xar_msg_2 is None:
                    None
                else:
                    __xar_m_2 = __xar_msg_2[1]
                    match __xar_m_2:
                        case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, mgr)):
                            True
                return ok
            case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, mgr)):
                return None

# Client response body bound (16 MiB plus framing).
# local
def acr_grpc__grpc_client_max_body() -> int:
    return 16777221

# Connect a cleartext h2c gRPC client to host:port; nil on failure.
# !caps: (!io !actors)
def acr_grpc__grpc_connect(host: str, port: int) -> AcrGrpc__GrpcClient | None:
    fd = net.acr_tcp_connect_opt(host, port, 10000)
    if (fd is None):
        return None
    else:
        tr = h2.h2tcptransport(fd)
        auth = (host + ":" + str(port))
        c = h2.acr_h2_connect_transport_opts(tr, auth, "http", acr_grpc__grpc_client_max_body())
        if (c is None):
            return None
        else:
            return acr_grpc__make_grpcclient(c, tr, None, auth, 0, "", "")

# Connect a gRPC client over TLS 1.3 offering only ALPN "h2" (failing closed otherwise); opts are
# acr-tls-connect-opts options ('ca-pem or 'pin, 'cipher-pref, and the mTLS client identity).
# !caps: (!io !fs-ro !actors !try)
def acr_grpc__grpc_connect_tls(host: str, port: int, sni: str, opts: dict[str, str]) -> AcrGrpc__GrpcClient | None:
    link = acr_grpc__grpc_h2_connect_tls(host, port, sni, opts)
    if (link is None):
        return None
    else:
        tr = acr_grpc__grpctlslink_transport(link)
        auth = ((sni if (al_len(sni) > 0) else host) + ":" + str(port))
        c = h2.acr_h2_connect_transport_opts(tr, auth, "https", acr_grpc__grpc_client_max_body())
        if (c is None):
            return None
        else:
            return acr_grpc__make_grpcclient(
                c,
                tr,
                acr_grpc__grpctlslink_ctl(link),
                auth,
                acr_grpc__grpctlslink_cipher(link),
                acr_grpc__grpctlslink_alpn(link),
                acr_grpc__grpctlslink_peer_cert(link)
            )

# Request headers for a call: gRPC content-type, te: trailers, optional grpc-timeout, user agent,
# and validated custom metadata.
# local
def acr_grpc__call_headers(md: dict[str, str], timeout_ms: int) -> dict[str, str]:
    base = {"content-type": "application/grpc", "te": "trailers", "user-agent": "alien-grpc/1.0"}
    b1 = (
        map_put(base, "grpc-timeout", acr_grpc__grpc_format_timeout(timeout_ms))
        if (timeout_ms > 0)
        else base
    )
    return acr_grpc__pairs_to_map(acr_grpc__md_to_wire(md, map_keys(md), None), b1)

# Parse a grpc-status value: a decimal code, or -1 when malformed.
# local
def acr_grpc__parse_status(s: str) -> int:
    if (al_num_eq(al_len(s), 0) or (al_len(s) > 2)):
        return -1
    else:
        v = acr_grpc__parse_digits(s, 0, al_len(s), 0)
        if (v > 16):
            return -1
        else:
            return v

# Build a failed response for paths that have neither messages nor response metadata.
# macro
def acr_grpc__grpc_stream_error(code, detail):
    return [sym("make-grpcstreamresponse"), code, detail, None, [sym("map")], [sym("map")]]

# Interpret gRPC status and message framing. A valid terminal status takes precedence over HTTP
# fallback. H2Ok does not distinguish empty END_STREAM DATA from END_STREAM on initial headers.
# local
def acr_grpc__interpret(res: h2.H2result) -> AcrGrpc__GrpcStreamResponse:
    __xar_m = res
    if False:
        headers = acr_grpc__md_decode(hdrs)
        trailers = acr_grpc__md_decode(trl)
        src = (hdrs if (al_num_eq(al_len(trl), 0) and al_num_eq(al_len(body), 0)) else trl)
        code = acr_grpc__parse_status(al_map_get_or(src, "grpc-status", ""))
        msg = acr_grpc__grpc_pct_decode(al_map_get_or(src, "grpc-message", ""))
        if ((not al_num_eq(status, 200)) and ((code < 0) or al_num_eq(code, 0))):
            return acr_grpc__make_grpcstreamresponse(
                acr_grpc__grpc_http_status_to_code(status),
                ("HTTP status " + str(status)),
                None,
                headers,
                trailers
            )
        elif ((not al_truthy(acr_grpc__grpc_content_type_p(al_map_get_or(hdrs, "content-type", "")))) and
            ((code < 0) or al_num_eq(code, 0))):
            return acr_grpc__make_grpcstreamresponse(2, "invalid response content-type", None, headers, trailers)
        elif (code < 0):
            return acr_grpc__make_grpcstreamresponse(13, "missing or malformed grpc-status", None, headers, trailers)
        else:
            __xar_m_2 = pb.grpc_decode_stream(body)
            if False:
                return acr_grpc__make_grpcstreamresponse(
                    13,
                    ("malformed grpc response frame: " + e),
                    None,
                    headers,
                    trailers
                )
            elif False:
                if al_truthy(acr_grpc__frames_compressed(frames)):
                    return acr_grpc__make_grpcstreamresponse(
                        13,
                        "compressed message without grpc-encoding",
                        None,
                        headers,
                        trailers
                    )
                else:
                    return acr_grpc__make_grpcstreamresponse(
                        code,
                        msg,
                        acr_grpc__frame_payloads(frames, None),
                        headers,
                        trailers
                    )
            else:
                return None
    elif False:
        return acr_grpc__grpc_stream_error((1 if al_num_eq(code, 8) else (14 if al_num_eq(code, 7) else 13)), ("stream reset (HTTP/2 error " + str(code) + ")"))
    elif False:
        return acr_grpc__grpc_stream_error(14, ("connection GOAWAY (HTTP/2 error " + str(code) + ")"))
    elif False:
        if al_equal(detail, "request timeout"):
            return acr_grpc__grpc_stream_error(4, "deadline exceeded")
        else:
            return acr_grpc__grpc_stream_error(14, detail)
    else:
        return None

# True when any decoded frame sets the compressed flag.
# local
def acr_grpc__frames_compressed(fs: list[pb.Grpcframe]) -> bool:
    if (fs is None):
        return None
    elif al_truthy(pb.grpcframe_compressed(head(fs))):
        return True
    else:
        return acr_grpc__frames_compressed(tail(fs))

# Payloads of decoded frames in order.
# local
def acr_grpc__frame_payloads(fs: list[pb.Grpcframe], acc: list[str]) -> list[str]:
    if (fs is None):
        return reverse(acc)
    else:
        return acr_grpc__frame_payloads(tail(fs), cons(pb.grpcframe_payload(head(fs)), acc))

# One-shot replies isolate late admission, completion and reset messages from the next call.
@dataclass(frozen=True)
class AcrGrpc__GrpcCallDone:
    from_: Pid[AcrGrpc__GrpcCallReply]
    res: h2.H2result

AcrGrpc__GrpcCallReply = AcrGrpc__GrpcCallDone

# Use only the time left after H2 admission. Every wait here (admission, response) ends by the deadline and a
# timed-out request is cancelled without waiting for an answer, so the proxy running this exits right after the
# deadline and grpc-call-raw can always collect its exit.
# local
# !caps: (!io !actors)
def acr_grpc__call_h2(client: h2.H2client, path: str, body: str, md: dict[str, str], timeout_p: bool, until: int) -> h2.H2result:
    left = acr_grpc__ms_until(until, net.acr_monotonic_ns())
    if al_num_eq(left, 0):
        return h2.h2err("request timeout")
    else:
        handle = h2.acr_h2_request_async_within(
            client,
            "POST",
            path,
            acr_grpc__call_headers(md, (left if al_truthy(timeout_p) else 0)),
            body,
            left
        )
        remaining = acr_grpc__ms_until(until, net.acr_monotonic_ns())
        r = (h2.h2err("request timeout") if al_num_eq(remaining, 0) else h2.acr_h2_await(handle, remaining))
        sid = h2.h2streamhandle_stream_id(handle)
        __xar_m = r
        if False:
            if (al_equal(detail, "request timeout") and (sid >= 0)):
                h2.acr_h2_cancel_stream(client, sid)
        else:
            None
        return r

# Check every byte of a request :path from i (visible non-space ASCII only, preventing header injection).
# local
def acr_grpc__path_ok_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy((lambda c: (al_bool((c >= 33)) and al_bool((c <= 126))))(al_at(s, i))):
        return acr_grpc__path_ok_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# True for a non-empty HTTP/2 :path beginning with '/' and holding only visible ASCII bytes.
# local
def acr_grpc__grpc_path_ok(path: str) -> bool:
    return (
        (acr_grpc__path_ok_loop(path, 0, al_len(path)) if al_num_eq(al_at(path, 0), 47) else None)
        if (al_len(path) > 0)
        else None
    )

# Upper bound on how long a call waits for its proxy's down notice once the proxy has replied or the deadline
# passed. The proxy exits right after replying and every wait it makes ends by the deadline, so this is only
# reached when the scheduler cannot run it for that long.
# local
def acr_grpc__call_reap_ms() -> int:
    return 2000

# Consume the down notice of a proxy that is exiting, so no monitor message outlives the call.
# local
# !caps: !actors
def acr_grpc__call_reap(proxy: Pid[AcrGrpc__GrpcCallReply]) -> bool:
    __xar_msg = recv_timeout(acr_grpc__call_reap_ms())  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, proxy)):
                return True

# After the caller's deadline: the proxy's own waits share it, so it now replies (a response that made the deadline
# by the proxy's clock is still returned) or exits without replying. Either way its down notice is consumed.
# local
# !caps: !actors
def acr_grpc__call_wind_down(proxy: Pid[AcrGrpc__GrpcCallReply]) -> h2.H2result:
    __xar_msg = recv_timeout(acr_grpc__call_reap_ms())  # recv-match
    if __xar_msg is None:
        return h2.h2err("request timeout")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrGrpc__GrpcCallDone(from_, r) if al_equal(from_, proxy):
                acr_grpc__call_reap(proxy)
                return r
            case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, proxy)):
                return h2.h2err("request timeout")

# Wait for the proxy's reply until the deadline, consuming its down notice on every path (reply, crash, deadline).
# A normal exit without a reply means the proxy saw the deadline pass first, so it is DEADLINE_EXCEEDED rather than
# a failure, whichever of that notice and this actor's own timer arrives first.
# local
# !caps: (!io !actors)
def acr_grpc__call_await(proxy: Pid[AcrGrpc__GrpcCallReply], until: int) -> h2.H2result:
    __xar_msg = recv_timeout(acr_grpc__ms_until(until, net.acr_monotonic_ns()))  # recv-match
    if __xar_msg is None:
        return acr_grpc__call_wind_down(proxy)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrGrpc__GrpcCallDone(from_, r) if al_equal(from_, proxy):
                acr_grpc__call_reap(proxy)
                return r
            case [_xa_m0, p, reason] if (_xa_m0 == sym("down") and al_equal(p, proxy)):
                if al_eq(reason, sym("normal")):
                    return h2.h2err("request timeout")
                else:
                    return h2.h2err("request proxy failed")

# Count admission and response time against one deadline in a monitored proxy actor, which absorbs every late H2
# reply and replies at most once, before the deadline. The caller's mailbox is left exactly as it was: the proxy's
# reply and down notice are both consumed. H2 owns uploads; it must discard queued outbound DATA if trailers-only
# finishes a call early.
# !caps: (!io !actors)
def acr_grpc__grpc_call_raw(c: AcrGrpc__GrpcClient, path: str, body: str, md: dict[str, str], timeout_ms: int) -> AcrGrpc__GrpcStreamResponse:
    if (not al_truthy(acr_grpc__grpc_path_ok(path))):
        return acr_grpc__grpc_stream_error(3, "invalid grpc request path")
    else:
        wait = (acr_grpc__imin(timeout_ms, 86400000) if (timeout_ms > 0) else 3600000)
        until = al_wrap((net.acr_monotonic_ns() + al_wrap((wait * 1000000))))
        me: Pid[AcrGrpc__GrpcCallReply] = self()
        proxy: Pid[AcrGrpc__GrpcCallReply] = spawn(
            (lambda : (
                lambda r:
                    ((
                        send(me, AcrGrpc__GrpcCallDone(self(), r))
                        if (acr_grpc__ms_until(until, net.acr_monotonic_ns()) > 0)
                        else None
                    ), sym("done"))[-1]
            )(acr_grpc__call_h2(acr_grpc__grpcclient_h2(c), path, body, md, al_bool((timeout_ms > 0)), until))),
            None
        )
        monitor(proxy)
        return acr_grpc__interpret(acr_grpc__call_await(proxy, until))

# Perform a server-streaming call returning every response message.
# !caps: (!io !actors)
def acr_grpc__grpc_call_stream(c: AcrGrpc__GrpcClient, service: str, method: str, req: str, md: dict[str, str], timeout_ms: int) -> AcrGrpc__GrpcStreamResponse:
    __xar_m = pb.grpc_encode_frame(None, req)
    if False:
        return acr_grpc__grpc_stream_error(8, e)
    elif False:
        return acr_grpc__grpc_call_raw(c, ("/" + service + "/" + method), wire, md, timeout_ms)
    else:
        return None

# Perform a unary call: a successful response must carry exactly one message.
# !caps: (!io !actors)
def acr_grpc__grpc_call(c: AcrGrpc__GrpcClient, service: str, method: str, req: str, md: dict[str, str], timeout_ms: int) -> AcrGrpc__GrpcResponse:
    r = acr_grpc__grpc_call_stream(c, service, method, req, md, timeout_ms)
    msgs = acr_grpc__grpcstreamresponse_messages(r)
    hs = acr_grpc__grpcstreamresponse_headers(r)
    ts = acr_grpc__grpcstreamresponse_trailers(r)
    if (not al_num_eq(acr_grpc__grpcstreamresponse_status(r), 0)):
        return acr_grpc__make_grpcresponse(
            acr_grpc__grpcstreamresponse_status(r),
            acr_grpc__grpcstreamresponse_message(r),
            "",
            hs,
            ts
        )
    elif (not al_num_eq(al_len(msgs), 1)):
        return acr_grpc__make_grpcresponse(
            13,
            ("unary response must carry exactly one message, got " + str(al_len(msgs))),
            "",
            hs,
            ts
        )
    else:
        return acr_grpc__make_grpcresponse(0, acr_grpc__grpcstreamresponse_message(r), head(msgs), hs, ts)

# Rotate the client's TLS sending keys (asking the server to rotate too when request-peer); nil on h2c.
# !caps: !actors
def acr_grpc__grpc_rekey(c: AcrGrpc__GrpcClient, request_peer: bool) -> bool:
    ctl = acr_grpc__grpcclient_ctl(c)
    if (ctl is None):
        return None
    else:
        return acr_grpc__grpc_h2_tls_rekey(ctl, request_peer)

# Close a client, returning nil unless the transport has actually closed within the close budget.
# !caps: (!io !actors)
def acr_grpc__grpc_close(c: AcrGrpc__GrpcClient) -> bool:
    __xar_m = acr_grpc__grpcclient_transport(c)
    if False:
        return h2.acr_h2_close(acr_grpc__grpcclient_h2(c))
    elif False:
        until = acr_grpc__tls_until(5000)
        monitor(writer)
        ok = h2.acr_h2_close(acr_grpc__grpcclient_h2(c))
        __xar_msg = recv_timeout(acr_grpc__tls_left(until))  # recv-match
        if __xar_msg is None:
            return None
        else:
            __xar_m_2 = __xar_msg[1]
            match __xar_m_2:
                case [_xa_m0, p, reason] if (_xa_m0 == sym("down") and al_equal(p, writer)):
                    return (al_eq(reason, sym("normal")) if al_truthy(ok) else None)
    else:
        return None

