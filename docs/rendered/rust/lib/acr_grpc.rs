// [Alien pure view (rust) | 252 fns, 28 structs | 121 effectful]
// effects: spawn=12
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_grpc {
    // export: grpc-ok, grpc-cancelled, grpc-unknown, grpc-invalid-argument, grpc-deadline-exceeded, grpc-not-found, grpc-already-exists, grpc-permission-denied, grpc-resource-exhausted, grpc-failed-precondition, grpc-aborted, grpc-out-of-range, grpc-unimplemented, grpc-internal, grpc-unavailable, grpc-data-loss, grpc-unauthenticated, grpc-status-name, grpc-code, grpctlsctl, grpctlskeyupdate, grpctlslink, make-grpctlslink, grpctlslink-transport, grpctlslink-ctl, grpctlslink-cipher, grpctlslink-alpn, grpctlslink-peer-cert, grpcreply, make-grpcreply, grpcreply-payload, grpcreply-status, grpcreply-message, grpcreply-trailers, grpcstatus, make-grpcstatus, grpcstatus-status, grpcstatus-message, grpcstatus-trailers, grpcunaryfn, grpcstreamfn, grpcemitter, grpc-emit, grpcroutes, make-grpcroutes, grpcroutes-unary, grpcroutes-stream, grpcresponse, make-grpcresponse, grpcresponse-status, grpcresponse-message, grpcresponse-payload, grpcresponse-headers, grpcresponse-trailers, grpcstreamresponse, make-grpcstreamresponse, grpcstreamresponse-status, grpcstreamresponse-message, grpcstreamresponse-messages, grpcstreamresponse-headers, grpcstreamresponse-trailers, grpcserveropts, make-grpcserveropts, grpcserveropts-max-recv, grpcserveropts-max-send, grpcserveropts-max-streams, grpcserveropts-max-handler-ms, grpcserveropts-acceptors, grpcserveropts-handshake-ms, grpcserveropts-idle-ms, grpc-max-message, grpcclient, grpcclient-h2, grpcclient-transport, grpcclient-ctl, grpcclient-authority, grpcclient-cipher, grpcclient-alpn, grpcclient-peer-cert, grpcserver, grpcserver-port, grpc-reply-full, grpc-ok, grpc-error, grpc-status-ok, grpc-status-error, grpc-new-routes, grpc-route-unary, grpc-route-stream, grpc-default-server-opts, grpc-pct-encode, grpc-pct-decode, grpc-base64-encode, grpc-base64-decode, grpc-binary-metadata-values, grpc-parse-timeout, grpc-format-timeout, grpc-http-status-to-code, grpc-h2-tls-transport, grpc-h2-start-tls, grpc-h2-connect-tls, grpc-h2-tls-rekey, grpc-server-start, grpc-server-start-opts, grpc-server-start-tls, grpc-server-start-tls-opts, gsmsg, gsdispatchof, grpc-dispatch-unary, grpc-dispatch-stream, grpc-server-start-dispatch-opts, grpc-server-start-dispatch-tls-opts, grpc-server-port, grpc-server-stop, grpc-connect, grpc-connect-tls, grpc-call, grpc-call-stream, grpc-call-raw, grpc-rekey, grpc-close

    use acr_net as net;

    use acr_h2 as h2;

    use acr_tls as tls;

    use acr_proto as pb;

    use acr_supervisor as sup;

    use result::*;

    /// gRPC status 0: the call completed successfully.
    pub fn grpc_ok() -> i64 {
        0
    }

    /// gRPC status 1: the call was cancelled (typically by the caller).
    pub fn grpc_cancelled() -> i64 {
        1
    }

    /// gRPC status 2: unknown error (also used for unmapped HTTP statuses and crashed handlers).
    pub fn grpc_unknown() -> i64 {
        2
    }

    /// gRPC status 3: the client supplied an invalid argument.
    pub fn grpc_invalid_argument() -> i64 {
        3
    }

    /// gRPC status 4: the deadline expired before the call completed.
    pub fn grpc_deadline_exceeded() -> i64 {
        4
    }

    /// gRPC status 5: a requested entity was not found.
    pub fn grpc_not_found() -> i64 {
        5
    }

    /// gRPC status 6: the entity the client tried to create already exists.
    pub fn grpc_already_exists() -> i64 {
        6
    }

    /// gRPC status 7: the caller lacks permission for the operation.
    pub fn grpc_permission_denied() -> i64 {
        7
    }

    /// gRPC status 8: a resource (such as the message size bound) was exhausted.
    pub fn grpc_resource_exhausted() -> i64 {
        8
    }

    /// gRPC status 9: the system is not in a state required for the operation.
    pub fn grpc_failed_precondition() -> i64 {
        9
    }

    /// gRPC status 10: the operation was aborted (concurrency conflict).
    pub fn grpc_aborted() -> i64 {
        10
    }

    /// gRPC status 11: the operation was attempted past the valid range.
    pub fn grpc_out_of_range() -> i64 {
        11
    }

    /// gRPC status 12: the method is not implemented or not registered.
    pub fn grpc_unimplemented() -> i64 {
        12
    }

    /// gRPC status 13: an internal invariant (including wire framing) was broken.
    pub fn grpc_internal() -> i64 {
        13
    }

    /// gRPC status 14: the service is unavailable (transport failure, refused stream, GOAWAY).
    pub fn grpc_unavailable() -> i64 {
        14
    }

    /// gRPC status 15: unrecoverable data loss or corruption.
    pub fn grpc_data_loss() -> i64 {
        15
    }

    /// gRPC status 16: the request lacks valid authentication credentials.
    pub fn grpc_unauthenticated() -> i64 {
        16
    }

    /// Canonical upper-case name of a gRPC status code, or "CODE_<n>" for codes outside 0..16.
    pub fn grpc_status_name(code: i64) -> String {
        let names = vec![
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
        ];
        if ((code >= 0) && (code <= 16)) {
            nth(code, names)
        } else {
            concat("CODE_", code.to_string())
        }
    }

    /// Status code for a lowercase symbol name ('ok, 'cancelled, 'unknown, 'invalid-argument,
    /// 'deadline-exceeded, 'not-found, ..., 'unauthenticated), or -1 for an unknown name.
    pub fn grpc_code(name: Symbol) -> i64 {
        let names = vec![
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
        ];
        code_index(names, name, 0)
    }

    /// Position of name in names from i, or -1.
    // local
    fn code_index(names: Vec<Symbol>, name: Symbol, i: i64) -> i64 {
        if names.is_none() {
            -1
        } else if al_eq(head(names), name) {
            i
        } else {
            code_index(tail(names), name, al_wrap((i + 1)))
        }
    }

    /// Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GrpcTlsCtl {
        GrpcTlsKeyUpdate(bool),
        GrpcTlsPeerUpdated,
    }

    /// An established TLS 1.3 ALPN h2 link: the actor-backed H2 transport, the writer's control handle,
    /// and the negotiated cipher suite, ALPN protocol and peer certificate (DER, "" when none).
    pub struct GrpcTlsLink {
        pub transport: h2::H2transport,
        pub ctl: Pid<GrpcTlsCtl>,
        pub cipher: i64,
        pub alpn: String,
        pub peer_cert: String,
    }

    pub fn make_grpctlslink(transport: h2::H2transport, ctl: Pid<GrpcTlsCtl>, cipher: i64, alpn: String, peer_cert: String) -> GrpcTlsLink {
        GrpcTlsLink { transport, ctl, cipher, alpn, peer_cert }
    }

    /// Unary handler result: response message bytes (sent only when status is GRPC-OK), status code,
    /// status message, and custom trailing metadata.
    pub struct GrpcReply {
        pub payload: String,
        pub status: i64,
        pub message: String,
        pub trailers: HashMap<String, String>,
    }

    pub fn make_grpcreply(payload: String, status: i64, message: String, trailers: HashMap<String, String>) -> GrpcReply {
        GrpcReply { payload, status, message, trailers }
    }

    /// Final status of a server-streaming handler (its messages were already sent by emit).
    pub struct GrpcStatus {
        pub status: i64,
        pub message: String,
        pub trailers: HashMap<String, String>,
    }

    pub fn make_grpcstatus(status: i64, message: String, trailers: HashMap<String, String>) -> GrpcStatus {
        GrpcStatus { status, message, trailers }
    }

    /// Unary method implementation: (request bytes, metadata) -> GrpcReply.
    pub type GrpcUnaryFn = Box<dyn Fn(String, HashMap<String, String>) -> GrpcReply>;

    /// Handle given to a server-streaming handler for sending response messages with grpc-emit.
    pub struct GrpcEmitter {
        pub coord: Pid<GsMsg>,
        pub sid: i64,
        pub me: Pid<GsAck>,
    }

    pub fn make_grpcemitter(coord: Pid<GsMsg>, sid: i64, me: Pid<GsAck>) -> GrpcEmitter {
        GrpcEmitter { coord, sid, me }
    }

    /// Server-streaming method implementation: (request bytes, metadata, emitter) -> GrpcStatus.
    pub type GrpcStreamFn = Box<dyn Fn(String, HashMap<String, String>, GrpcEmitter) -> GrpcStatus>;

    /// Route tables keyed by "/<service>/<method>" for unary and server-streaming methods.
    pub struct GrpcRoutes {
        pub unary: HashMap<String, GrpcUnaryFn>,
        pub stream: HashMap<String, GrpcStreamFn>,
    }

    pub fn make_grpcroutes(unary: HashMap<String, GrpcUnaryFn>, stream: HashMap<String, GrpcStreamFn>) -> GrpcRoutes {
        GrpcRoutes { unary, stream }
    }

    /// Outcome of a unary call: status code, decoded grpc-message, response message bytes ("" unless OK),
    /// initial response headers, and trailers (empty for trailers-only responses).
    pub struct GrpcResponse {
        pub status: i64,
        pub message: String,
        pub payload: String,
        pub headers: HashMap<String, String>,
        pub trailers: HashMap<String, String>,
    }

    pub fn make_grpcresponse(status: i64, message: String, payload: String, headers: HashMap<String, String>, trailers: HashMap<String, String>) -> GrpcResponse {
        GrpcResponse { status, message, payload, headers, trailers }
    }

    /// Outcome of a server-streaming call: like GrpcResponse but with every received message in order.
    pub struct GrpcStreamResponse {
        pub status: i64,
        pub message: String,
        pub messages: Vec<String>,
        pub headers: HashMap<String, String>,
        pub trailers: HashMap<String, String>,
    }

    pub fn make_grpcstreamresponse(status: i64, message: String, messages: Vec<String>, headers: HashMap<String, String>, trailers: HashMap<String, String>) -> GrpcStreamResponse {
        GrpcStreamResponse { status, message, messages, headers, trailers }
    }

    /// Server bounds: message sizes (clamped to the 16 MiB framing limit), streams per connection, RPC
    /// lifetime (0 = only grpc-timeout), acceptors (kept for compatibility; TLS servers now run one accept
    /// loop with a handshake actor per socket, at most 256 at once), handshake timeout, and the idle budget:
    /// a connection with no running handler that makes no request or response progress for idle-ms is
    /// closed with GOAWAY, and a stalled incomplete request is cancelled. 256 live connections per server.
    pub struct GrpcServerOpts {
        pub max_recv: i64,
        pub max_send: i64,
        pub max_streams: i64,
        pub max_handler_ms: i64,
        pub acceptors: i64,
        pub handshake_ms: i64,
        pub idle_ms: i64,
    }

    pub fn make_grpcserveropts(max_recv: i64, max_send: i64, max_streams: i64, max_handler_ms: i64, acceptors: i64, handshake_ms: i64, idle_ms: i64) -> GrpcServerOpts {
        GrpcServerOpts { max_recv, max_send, max_streams, max_handler_ms, acceptors, handshake_ms, idle_ms }
    }

    /// A connected gRPC client: the multiplexed HTTP/2 client, its transport, the TLS control handle (nil
    /// for h2c), and the negotiated TLS metadata (cipher 0 and "" fields for h2c).
    pub struct GrpcClient {
        pub h2: h2::H2client,
        pub transport: h2::H2transport,
        pub ctl: Option<Pid<GrpcTlsCtl>>,
        pub authority: String,
        pub cipher: i64,
        pub alpn: String,
        pub peer_cert: String,
    }

    pub fn make_grpcclient(h2: h2::H2client, transport: h2::H2transport, ctl: Option<Pid<GrpcTlsCtl>>, authority: String, cipher: i64, alpn: String, peer_cert: String) -> GrpcClient {
        GrpcClient { h2, transport, ctl, authority, cipher, alpn, peer_cert }
    }

    /// Running gRPC server handle.
    pub struct GrpcServer {
        pub lfd: i64,
        pub port: i64,
        pub mgr: Pid<GsMgrMsg>,
    }

    pub fn make_grpcserver(lfd: i64, port: i64, mgr: Pid<GsMgrMsg>) -> GrpcServer {
        GrpcServer { lfd, port, mgr }
    }

    /// Messages handled by a server connection coordinator: frames and end-of-input from its reader,
    /// streamed messages and final statuses from handler actors, and the stop signal.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GsMsg {
        GsInFrame(h2::H2frame, i64),
        GsInEnd(i64, String),
        GsEmit(i64, String, Pid<GsAck>, i64),
        GsEmitCancel(i64, i64),
        GsFinish(i64, i64, String, String, bool, HashMap<String, String>),
        GsStop,
    }

    /// Acknowledgement to a streaming handler's emit: t once the message is queued within the bound.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GsAck {
        GsAckOk(i64, bool),
    }

    /// The coordinator admits just one frame at a time from the reader.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GsReadAck {
        GsReadNext,
    }

    /// Messages to a handler watcher: the handler finished, or the stream was cancelled.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GsWatchMsg {
        GsHandlerFin,
        GsWatchCancel,
    }

    /// Messages handled by the server manager actor that owns every live connection.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GsMgrMsg {
        GsMgrAccept(h2::H2transport, String, Pid<GsAcceptAck>, i64),
        GsMgrAcceptorDone,
        GsMgrStop(Pid<GsMgrReply>),
    }

    /// Report from a TLS handshake actor to its accept loop: its socket is no longer the loop's to close.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GsPoolMsg {
        GsHsDone(Pid<GsAcceptAck>),
    }

    /// Acknowledgement transfers transport ownership; the acceptor closes on refusal or timeout.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GsAcceptAck {
        GsAcceptAcked(i64, bool),
    }

    /// Reply from the server manager once shutdown completed.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GsMgrReply {
        GsMgrStopped(bool),
    }

    /// Per-stream server state: request path, headers and body chunks, receive window accounting,
    /// dispatch and watcher, send window, queued response bytes, pending trailers, an emit waiter, the
    /// RPC deadline, and when the stream last received request bytes (for stalled-request cancellation).
    pub struct GsStream {
        pub path: String,
        pub headers: HashMap<String, String>,
        pub chunks: Vec<String>,
        pub recv_bytes: i64,
        pub recv_win: i64,
        pub unacked: i64,
        pub remote_closed: bool,
        pub watcher: Option<Pid<GsWatchMsg>>,
        pub send_win: i64,
        pub resp_started: bool,
        pub out: Vec<String>,
        pub out_off: i64,
        pub out_bytes: i64,
        pub trailers: Option<Vec<(String, String)>>,
        pub finished: bool,
        pub waiter: Option<(Pid<GsAck>, i64)>,
        pub deadline: i64,
        pub rx_at: i64,
    }

    pub fn make_gsstream(path: String, headers: HashMap<String, String>, chunks: Vec<String>, recv_bytes: i64, recv_win: i64, unacked: i64, remote_closed: bool, watcher: Option<Pid<GsWatchMsg>>, send_win: i64, resp_started: bool, out: Vec<String>, out_off: i64, out_bytes: i64, trailers: Option<Vec<(String, String)>>, finished: bool, waiter: Option<(Pid<GsAck>, i64)>, deadline: i64, rx_at: i64) -> GsStream {
        GsStream { path, headers, chunks, recv_bytes, recv_win, unacked, remote_closed, watcher, send_win, resp_started, out, out_off, out_bytes, trailers, finished, waiter, deadline, rx_at }
    }

    /// Dispatch thunk of a running server: starts the method registered at path for one stream, in the
    /// handler actor itself. The !e parameter publishes the route table's handler capabilities, so the
    /// whole connection engine starts handlers statically instead of through a dynamic call.
    pub type GsDispatchOf = Box<dyn Fn(Pid<GsMsg>, i64, String, String, HashMap<String, String>) -> bool>;

    /// Server connection coordinator state threaded through its actor loop; wbuf holds wire bytes
    /// (newest first) written once per handled message. progress-at is the last progress event (first
    /// SETTINGS, handler start or finish, response DATA, or gs-rx-unit request body bytes); activity counts
    /// those events and rx-progress the body bytes since the last unit. watchers holds every live handler
    /// watcher, including cancelled ones.
    pub struct GsConn {
        pub tr: h2::H2transport,
        pub dec: h2::Hpackctx,
        pub enc: h2::Hpackctx,
        pub streams: HashMap<i64, GsStream>,
        pub last_sid: i64,
        pub cont_sid: i64,
        pub cont_chunks: Vec<String>,
        pub cont_es: bool,
        pub conn_recv_win: i64,
        pub conn_unacked: i64,
        pub conn_send_win: i64,
        pub peer_init_win: i64,
        pub peer_max_frame: i64,
        pub got_settings: bool,
        pub goaway_in: bool,
        pub wbuf: Vec<String>,
        pub routes_dispatch: GsDispatchOf,
        pub routes_paths: HashMap<String, bool>,
        pub opts: GrpcServerOpts,
        pub peer_cert: String,
        pub preface_until: i64,
        pub cont_at: i64,
        pub progress_at: i64,
        pub activity: i64,
        pub rx_progress: i64,
        pub watchers: HashMap<Pid<GsWatchMsg>, bool>,
    }

    pub fn make_gsconn(tr: h2::H2transport, dec: h2::Hpackctx, enc: h2::Hpackctx, streams: HashMap<i64, GsStream>, last_sid: i64, cont_sid: i64, cont_chunks: Vec<String>, cont_es: bool, conn_recv_win: i64, conn_unacked: i64, conn_send_win: i64, peer_init_win: i64, peer_max_frame: i64, got_settings: bool, goaway_in: bool, wbuf: Vec<String>, routes_dispatch: GsDispatchOf, routes_paths: HashMap<String, bool>, opts: GrpcServerOpts, peer_cert: String, preface_until: i64, cont_at: i64, progress_at: i64, activity: i64, rx_progress: i64, watchers: HashMap<Pid<GsWatchMsg>, bool>) -> GsConn {
        GsConn { tr, dec, enc, streams, last_sid, cont_sid, cont_chunks, cont_es, conn_recv_win, conn_unacked, conn_send_win, peer_init_win, peer_max_frame, got_settings, goaway_in, wbuf, routes_dispatch, routes_paths, opts, peer_cert, preface_until, cont_at, progress_at, activity, rx_progress, watchers }
    }

    /// Validated request header block: err is "" when well-formed.
    pub struct GsReqHdrs {
        pub err: String,
        pub pseudo: HashMap<String, String>,
        pub headers: HashMap<String, String>,
    }

    pub fn make_gsreqhdrs(err: String, pseudo: HashMap<String, String>, headers: HashMap<String, String>) -> GsReqHdrs {
        GsReqHdrs { err, pseudo, headers }
    }

    /// Result of applying a SETTINGS payload: err is 0 or an HTTP/2 error code.
    pub struct GsSet {
        pub err: i64,
        pub st: GsConn,
    }

    pub fn make_gsset(err: i64, st: GsConn) -> GsSet {
        GsSet { err, st }
    }

    /// Result of one round-robin DATA drain pass.
    pub struct GsPass {
        pub st: GsConn,
        pub progressed: bool,
    }

    pub fn make_gspass(st: GsConn, progressed: bool) -> GsPass {
        GsPass { st, progressed }
    }

    /// Smaller of two integers.
    // local
    fn imin(a: i64, b: i64) -> i64 {
        if (a < b) {
            a
        } else {
            b
        }
    }

    /// Convert a monotonic deadline to a receive timeout without expiring early.
    // local
    fn ms_until(deadline: i64, now: i64) -> i64 {
        if (deadline <= now) {
            0
        } else {
            ceil_div(al_wrap((deadline - now)), 1000000)
        }
    }

    /// Emit a flat concatenation of octets, most significant first, for fixed-width wire fields.
    // macro
    pub fn grpc_be_bytes(value: Val, width: Val) -> Val {
        let octets = (|self_, i, acc| {
            if (i == width) {
                acc
            } else {
                let v = (if (i == 0) { value } else { vec![sym("fxshr"), value, (i * 8)] });
                self_(self_, (i + 1), cons(vec![sym("bytes-byte"), vec![sym("fxand"), v, 255]], acc))
            }
        });
        cons(sym("cat"), octets(octets, 0, None))
    }

    /// Encode v as 4 big-endian bytes.
    // local
    fn u32_be(v: i64) -> String {
        grpc_be_bytes(v, 4)
    }

    /// Encode v as 2 big-endian bytes.
    // local
    fn u16_be(v: i64) -> String {
        grpc_be_bytes(v, 2)
    }

    /// Read a big-endian 16-bit integer at off.
    // local
    fn rd_u16(s: String, off: i64) -> i64 {
        (al_wrap((al_at(s, off) << 8)) | al_at(s, al_wrap((off + 1))))
    }

    /// Read a big-endian 32-bit integer at off.
    // local
    fn rd_u32(s: String, off: i64) -> i64 {
        (al_wrap((al_at(s, off) << 24)) | (al_wrap((al_at(s, al_wrap((off + 1))) << 16)) | (al_wrap((al_at(s, al_wrap((off + 2))) << 8)) | al_at(s, al_wrap((off + 3))))))
    }

    /// True when s begins with prefix.
    // local
    fn starts_with(s: String, prefix: String) -> bool {
        (
            (s.len() >= prefix.len()) &&
            ((&s[0..prefix.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == prefix)
        )
    }

    /// True when s ends with suffix.
    // local
    fn ends_with(s: String, suffix: String) -> bool {
        let n = s.len();
        let k = suffix.len();
        (
            (n >= k) &&
            ((&s[al_wrap((n - k))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == suffix)
        )
    }

    /// Upper-case hexadecimal digit for a nibble.
    // local
    fn hex_char(n: i64) -> String {
        (&"0123456789ABCDEF"[n..al_wrap((n + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }

    /// Value of an ASCII hexadecimal digit, or -1.
    // local
    fn hex_val(c: i64) -> i64 {
        if ((c >= 48) && (c <= 57)) {
            al_wrap((c - 48))
        } else if ((c >= 65) && (c <= 70)) {
            al_wrap((c - 55))
        } else if ((c >= 97) && (c <= 102)) {
            al_wrap((c - 87))
        } else {
            -1
        }
    }

    /// Percent-encode bytes outside printable ASCII and '%' (gRPC grpc-message encoding), plus a leading
    /// or trailing space, which RFC 9113 Section 8.2.1 forbids at the edges of a field value.
    // local
    fn pct_enc_loop(s: String, i: i64, n: i64, acc: Vec<String>) -> String {
        if (i >= n) {
            bytes_concat(reverse(acc))
        } else {
            let c = al_at(s, i);
            pct_enc_loop(s, al_wrap((i + 1)), n, cons(
                if ((c < 32) || (c > 126) || (c == 37) || ((c == 32) && ((i == 0) || (i == al_wrap((n - 1)))))) {
                    concat("%", hex_char((c >> 4)), hex_char((c & 15)))
                } else {
                    (&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                },
                acc
            ))
        }
    }

    /// Percent-encode a status message for the grpc-message header.
    pub fn grpc_pct_encode(s: String) -> String {
        pct_enc_loop(s, 0, s.len(), None)
    }

    /// Decode %XX escapes; malformed escapes are kept verbatim as the gRPC spec requires.
    // local
    fn pct_dec_loop(s: String, i: i64, n: i64, acc: Vec<String>) -> String {
        if (i >= n) {
            bytes_concat(reverse(acc))
        } else {
            let c = al_at(s, i);
            if ((c == 37) &&
                (al_wrap((i + 2)) < n) &&
                (hex_val(al_at(s, al_wrap((i + 1)))) >= 0) &&
                (hex_val(al_at(s, al_wrap((i + 2)))) >= 0)) {
                pct_dec_loop(s, al_wrap((i + 3)), n, cons(
                    bytes_byte((al_wrap((hex_val(al_at(s, al_wrap((i + 1)))) << 4)) | hex_val(al_at(s, al_wrap((i + 2)))))),
                    acc
                ))
            } else {
                pct_dec_loop(s, al_wrap((i + 1)), n, cons((&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
            }
        }
    }

    /// Decode a percent-encoded grpc-message value.
    pub fn grpc_pct_decode(s: String) -> String {
        pct_dec_loop(s, 0, s.len(), None)
    }

    /// The standard Base64 alphabet.
    // local
    fn b64_alpha() -> String {
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    }

    /// One Base64 output character for a 6-bit value.
    // local
    fn b64_char(v: i64) -> String {
        (&b64_alpha()[v..al_wrap((v + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }

    /// Padded Base64 encoding, three input bytes per step.
    // local
    fn b64_enc_loop(s: String, i: i64, n: i64, acc: Vec<String>) -> String {
        if (i >= n) {
            bytes_concat(reverse(acc))
        } else {
            let r = al_wrap((n - i));
            let b0 = al_at(s, i);
            let b1 = (if (r > 1) { al_at(s, al_wrap((i + 1))) } else { 0 });
            let b2 = (if (r > 2) { al_at(s, al_wrap((i + 2))) } else { 0 });
            let chunk = concat(b64_char((b0 >> 2)), b64_char((al_wrap(((b0 & 3) << 4)) | (b1 >> 4))), (if (r > 1) { b64_char((al_wrap(((b1 & 15) << 2)) | (b2 >> 6))) } else { "=" }), (if (r > 2) { b64_char((b2 & 63)) } else { "=" }));
            b64_enc_loop(s, al_wrap((i + 3)), n, cons(chunk, acc))
        }
    }

    /// Base64-encode binary metadata ("-bin" header values).
    pub fn grpc_base64_encode(s: String) -> String {
        b64_enc_loop(s, 0, s.len(), None)
    }

    /// Value of a standard RFC 4648 Base64 character, or -1.
    // local
    fn b64_val(c: i64) -> i64 {
        if ((c >= 65) && (c <= 90)) {
            al_wrap((c - 65))
        } else if ((c >= 97) && (c <= 122)) {
            al_wrap((c - 71))
        } else if ((c >= 48) && (c <= 57)) {
            al_wrap((c + 4))
        } else if (c == 43) {
            62
        } else if (c == 47) {
            63
        } else {
            -1
        }
    }

    /// Decode Base64 sextets from i, accumulating bits; nil on any invalid character.
    // local
    fn b64_dec_loop(s: String, i: i64, n: i64, bits: i64, nbits: i64, acc: Vec<String>) -> Option<String> {
        if (i >= n) {
            if ((nbits >= 6) || (!((bits & al_wrap((al_wrap((1 << (nbits & 63))) - 1))) == 0))) {
                None
            } else {
                bytes_concat(reverse(acc))
            }
        } else {
            let v = b64_val(al_at(s, i));
            if (v < 0) {
                None
            } else {
                let b = ((al_wrap((bits << 6)) | v) & 4095);
                let nb = al_wrap((nbits + 6));
                if (nb >= 8) {
                    b64_dec_loop(s, al_wrap((i + 1)), n, b, al_wrap((nb - 8)), cons(bytes_byte(((b >> (al_wrap((nb - 8)) & 63)) & 255)), acc))
                } else {
                    b64_dec_loop(s, al_wrap((i + 1)), n, b, nb, acc)
                }
            }
        }
    }

    /// Strip trailing '=' padding (at most two) before decoding.
    // local
    fn b64_unpadded_len(s: String, n: i64, k: i64) -> i64 {
        if ((n > 0) && (k < 2) && (al_at(s, al_wrap((n - 1))) == 61)) {
            b64_unpadded_len(s, al_wrap((n - 1)), al_wrap((k + 1)))
        } else {
            n
        }
    }

    /// Decode padded or unpadded Base64 (gRPC binary metadata); nil when malformed.
    pub fn grpc_base64_decode(s: String) -> Option<String> {
        let n = b64_unpadded_len(s, s.len(), 0);
        let r = al_mod(n, 4);
        let pad = al_wrap((s.len() - n));
        if ((r == 1) || ((pad > 0) && ((r < 2) || (!(pad == al_wrap((4 - r))))))) {
            None
        } else {
            b64_dec_loop(s, 0, n, 0, 0, None)
        }
    }

    /// Parse decimal digits s[i..n) into an integer; -1 when any byte is not a digit.
    // local
    fn parse_digits(s: String, i: i64, n: i64, acc: i64) -> i64 {
        if (i >= n) {
            acc
        } else {
            let c = al_at(s, i);
            if ((c >= 48) && (c <= 57)) {
                parse_digits(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
            } else {
                -1
            }
        }
    }

    /// Ceiling division for non-negative operands.
    // local
    fn ceil_div(a: i64, b: i64) -> i64 {
        al_wrap(al_div(al_wrap((a + al_wrap((b - 1)))), b))
    }

    /// Parse a grpc-timeout value (1..8 ASCII digits plus unit H, M, S, m, u or n) into milliseconds,
    /// rounding sub-millisecond units up; -1 when malformed.
    pub fn grpc_parse_timeout(s: String) -> i64 {
        let n = s.len();
        if ((n < 2) || (n > 9)) {
            -1
        } else {
            let v = parse_digits(s, 0, al_wrap((n - 1)), 0);
            let unit = al_at(s, al_wrap((n - 1)));
            if (v < 0) {
                -1
            } else if (unit == 72) {
                al_wrap((v * 3600000))
            } else if (unit == 77) {
                al_wrap((v * 60000))
            } else if (unit == 83) {
                al_wrap((v * 1000))
            } else if (unit == 109) {
                v
            } else if (unit == 117) {
                ceil_div(v, 1000)
            } else if (unit == 110) {
                ceil_div(v, 1000000)
            } else {
                -1
            }
        }
    }

    /// Format a millisecond deadline as grpc-timeout ("250m", or whole seconds when too large); a non-positive
    /// one is "0m" and seconds round up without overflowing, so the value is always 1..8 digits plus a unit.
    pub fn grpc_format_timeout(ms: i64) -> String {
        if (ms <= 0) {
            "0m"
        } else if (ms <= 99999999) {
            concat(ms.to_string(), "m")
        } else {
            concat((imin(al_wrap((al_wrap(al_div(ms, 1000)) + (if (al_mod(ms, 1000) == 0) { 0 } else { 1 }))), 99999999)).to_string(), "S")
        }
    }

    /// Map a non-200 HTTP status to a gRPC code (gRPC HTTP-to-gRPC status mapping).
    pub fn grpc_http_status_to_code(status: i64) -> i64 {
        if (status == 400) {
            13
        } else if (status == 401) {
            16
        } else if (status == 403) {
            7
        } else if (status == 404) {
            12
        } else if ((status == 429) || (status == 502) || (status == 503) || (status == 504)) {
            14
        } else {
            2
        }
    }

    /// True for a valid lowercase metadata name byte: a-z, 0-9, '-', '_', '.'.
    // local
    fn md_name_byte_ok(c: i64) -> bool {
        (
            ((c >= 97) && (c <= 122)) ||
            (((c >= 48) && (c <= 57)) || ((c == 45) || ((c == 95) || (c == 46))))
        )
    }

    /// Check every byte of a metadata name from i.
    // local
    fn md_name_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else if al_truthy(md_name_byte_ok(al_at(s, i))) {
            md_name_loop(s, al_wrap((i + 1)), n)
        } else {
            None
        }
    }

    /// True for a non-empty, lowercase gRPC metadata name.
    // local
    fn md_name_ok(s: String) -> bool {
        (if (s.len() > 0) { md_name_loop(s, 0, s.len()) } else { None })
    }

    /// Check every byte of an ASCII metadata value from i (printable ASCII and space only).
    // local
    fn md_value_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else if ((al_at(s, i) >= 32) && (al_at(s, i) <= 126)) {
            md_value_loop(s, al_wrap((i + 1)), n)
        } else {
            None
        }
    }

    /// True for a printable-ASCII metadata value.
    // local
    fn md_value_ok(s: String) -> bool {
        md_value_loop(s, 0, s.len())
    }

    /// Names an application may never set as custom metadata (transport and gRPC-reserved headers).
    // local
    fn md_reserved(k: String) -> bool {
        al_or(
            starts_with(k, "grpc-"),
            || (
                (k == "content-type") ||
                (
                    (k == "te") ||
                    (
                        (k == "user-agent") ||
                        (
                            (k == "host") ||
                            (
                                (k == "connection") ||
                                (
                                    (k == "keep-alive") ||
                                    (
                                        (k == "proxy-connection") ||
                                        ((k == "transfer-encoding") || ((k == "upgrade") || (k == "content-length")))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    }

    /// Encode custom metadata into wire header pairs: names are lowercased, reserved or invalid names
    /// are dropped, "-bin" values are Base64-encoded, and other values have surrounding SP/HTAB trimmed
    /// (RFC 9113 Section 8.2.1 forbids them on the wire) and must be printable ASCII.
    // local
    fn md_to_wire(md: HashMap<String, String>, keys: Vec<String>, acc: Vec<(String, String)>) -> Vec<(String, String)> {
        if keys.is_none() {
            reverse(acc)
        } else {
            let k0 = head(keys);
            let k = string_downcase(k0);
            let v0 = md.get(k0);
            let start = md_left(v0, 0, v0.len());
            let v = if al_truthy(ends_with(k, "-bin")) {
                v0
            } else {
                (&v0[start..md_right(v0, start, v0.len())] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            };
            if ((!al_truthy(md_name_ok(k))) || al_truthy(md_reserved(k))) {
                md_to_wire(md, tail(keys), acc)
            } else if al_truthy(ends_with(k, "-bin")) {
                md_to_wire(md, tail(keys), cons(cons(k, grpc_base64_encode(v)), acc))
            } else if al_truthy(md_value_ok(v)) {
                md_to_wire(md, tail(keys), cons(cons(k, v), acc))
            } else {
                md_to_wire(md, tail(keys), acc)
            }
        }
    }

    /// Trim HTTP optional whitespace from the left of one metadata value.
    // local
    fn md_left(s: String, i: i64, end: i64) -> i64 {
        if ((i < end) && ((al_at(s, i) == 32) || (al_at(s, i) == 9))) {
            md_left(s, al_wrap((i + 1)), end)
        } else {
            i
        }
    }

    /// Trim HTTP optional whitespace from the right of one metadata value.
    // local
    fn md_right(s: String, start: i64, end: i64) -> i64 {
        if ((start < end) && ((al_at(s, al_wrap((end - 1))) == 32) || (al_at(s, al_wrap((end - 1))) == 9))) {
            md_right(s, start, al_wrap((end - 1)))
        } else {
            end
        }
    }

    /// Decode each comma-separated binary metadata occurrence; nil if any occurrence is malformed.
    // local
    fn md_bin_decode(s: String, i: i64, acc: Vec<String>) -> Vec<String> {
        let comma = bytes_find_byte(s, i, 44);
        let end = (if (comma < 0) { s.len() } else { comma });
        let start = md_left(s, i, end);
        let v = grpc_base64_decode((&s[start..md_right(s, start, end)] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if v.is_none() {
            None
        } else if (comma < 0) {
            reverse(cons(v, acc))
        } else {
            md_bin_decode(s, al_wrap((comma + 1)), cons(v, acc))
        }
    }

    /// Use a key that cannot occur on the wire to retain repeated binary values alongside the first.
    // local
    fn md_bin_key(k: String) -> String {
        concat(":grpc-bin:", k)
    }

    /// Read all decoded occurrences of a binary metadata key, in wire order.
    /// The ordinary metadata lookup still returns the first occurrence for compatibility.
    pub fn grpc_binary_metadata_values(md: HashMap<String, String>, k: String) -> Vec<String> {
        let multi = md_bin_key(k);
        if md.contains_key(multi) {
            md_bin_decode(md.get(multi), 0, None)
        } else if (al_truthy(ends_with(k, "-bin")) && md.contains_key(k)) {
            vec![md.get(k)]
        } else {
            None
        }
    }

    /// Decode binary metadata, retaining repeated occurrences and dropping malformed values.
    // local
    fn md_from_wire(hdrs: HashMap<String, String>, keys: Vec<String>, acc: HashMap<String, String>) -> HashMap<String, String> {
        if keys.is_none() {
            acc
        } else {
            let k = head(keys);
            let v = hdrs.get(k);
            if al_truthy(ends_with(k, "-bin")) {
                let ds = md_bin_decode(v, 0, None);
                md_from_wire(hdrs, tail(keys), (if ds.is_none() { acc } else { (if tail(ds).is_none() { map_put(acc, k, head(ds)) } else { map_put(map_put(acc, k, head(ds)), md_bin_key(k), v) }) }))
            } else {
                md_from_wire(hdrs, tail(keys), map_put(acc, k, v))
            }
        }
    }

    /// Decode all "-bin" values of a header map.
    // local
    fn md_decode(hdrs: HashMap<String, String>) -> HashMap<String, String> {
        md_from_wire(hdrs, map_keys(hdrs), HashMap::new())
    }

    /// Convert a list of header pairs into a map (later duplicates overwrite earlier ones).
    // local
    fn pairs_to_map(ps: Vec<(String, String)>, acc: HashMap<String, String>) -> HashMap<String, String> {
        if ps.is_none() {
            acc
        } else {
            pairs_to_map(tail(ps), map_put(acc, head(head(ps)), tail(head(ps))))
        }
    }

    /// True when a content-type names the gRPC protocol ("application/grpc", "+proto", ";params").
    // local
    fn grpc_content_type_p(ct: String) -> bool {
        let c = string_downcase(ct);
        if (c == "application/grpc") {
            true
        } else {
            al_or(starts_with(c, "application/grpc+"), || starts_with(c, "application/grpc;"))
        }
    }

    /// Build a unary handler reply.
    pub fn grpc_reply_full(payload: String, status: i64, message: String, trailers: HashMap<String, String>) -> GrpcReply {
        make_grpcreply(payload, status, message, trailers)
    }

    /// Successful unary reply carrying payload and no custom trailers.
    pub fn grpc_ok(payload: String) -> GrpcReply {
        make_grpcreply(payload, 0, "", HashMap::new())
    }

    /// Failed unary reply (sent as a trailers-only response).
    pub fn grpc_error(status: i64, message: String) -> GrpcReply {
        make_grpcreply("", status, message, HashMap::new())
    }

    /// Successful final status for a server-streaming handler.
    pub fn grpc_status_ok() -> GrpcStatus {
        make_grpcstatus(0, "", HashMap::new())
    }

    /// Failed final status for a server-streaming handler.
    pub fn grpc_status_error(status: i64, message: String) -> GrpcStatus {
        make_grpcstatus(status, message, HashMap::new())
    }

    /// An empty route table.
    pub fn grpc_new_routes() -> GrpcRoutes {
        make_grpcroutes(HashMap::new(), HashMap::new())
    }

    /// Register a unary method under /<service>/<method> (replacing any method at that path).
    // !caps: (!io !actors !dyn)
    pub fn grpc_route_unary(routes: GrpcRoutes, service: String, method: String, f: GrpcUnaryFn) -> GrpcRoutes {
        let path = concat("/", service, "/", method);
        make_grpcroutes(
            map_put(grpcroutes_unary(routes), path, f),
            map_del(grpcroutes_stream(routes), path)
        )
    }

    /// Register a server-streaming method under /<service>/<method> (replacing any method at that path).
    // !caps: (!io !actors !dyn)
    pub fn grpc_route_stream(routes: GrpcRoutes, service: String, method: String, f: GrpcStreamFn) -> GrpcRoutes {
        let path = concat("/", service, "/", method);
        make_grpcroutes(
            map_del(grpcroutes_unary(routes), path),
            map_put(grpcroutes_stream(routes), path, f)
        )
    }

    /// Add every key of a method map to a path set.
    // local
    fn path_set_add(ks: Vec<String>, acc: HashMap<String, bool>) -> HashMap<String, bool> {
        if ks.is_none() {
            acc
        } else {
            path_set_add(tail(ks), map_put(acc, head(ks), true))
        }
    }

    /// Registered method paths of a route table. The connection engine answers unknown methods from
    /// this set, so it never has to hold the handlers themselves to know a path exists.
    // local
    fn route_paths(routes: GrpcRoutes) -> HashMap<String, bool> {
        path_set_add(map_keys(grpcroutes_unary(routes)), path_set_add(map_keys(grpcroutes_stream(routes)), HashMap::new()))
    }

    /// Default server bounds: 4 MiB messages, 100 streams, no extra handler limit, acceptors 4 (unused),
    /// 10 s TLS handshakes, 15 s idle budget.
    pub fn grpc_default_server_opts() -> GrpcServerOpts {
        make_grpcserveropts(4194304, 4194304, 100, 0, 4, 10000, 15000)
    }

    /// Largest gRPC message the 5-byte framing carries (16 MiB); max-recv and max-send are clamped to it.
    pub fn grpc_max_message() -> i64 {
        16777216
    }

    /// Clamp v into [lo, hi], replacing a non-positive value with dflt first.
    // local
    fn clamp_opt(v: i64, dflt: i64, lo: i64, hi: i64) -> i64 {
        let x = (if (v > 0) { v } else { dflt });
        if (x < lo) {
            lo
        } else if (x > hi) {
            hi
        } else {
            x
        }
    }

    /// Normalize server bounds once at start: message limits within the framing limit, at least one
    /// stream, acceptors within 1..256, and positive handshake and idle budgets.
    // local
    fn gs_norm_opts(o: GrpcServerOpts) -> GrpcServerOpts {
        make_grpcserveropts(
            clamp_opt(grpcserveropts_max_recv(o), 4194304, 1, grpc_max_message()),
            clamp_opt(grpcserveropts_max_send(o), 4194304, 1, grpc_max_message()),
            clamp_opt(grpcserveropts_max_streams(o), 100, 1, 2147483647),
            if (grpcserveropts_max_handler_ms(o) > 0) {
                imin(grpcserveropts_max_handler_ms(o), 1000000000)
            } else {
                0
            },
            clamp_opt(grpcserveropts_acceptors(o), 4, 1, 256),
            clamp_opt(grpcserveropts_handshake_ms(o), 10000, 1, 86400000),
            clamp_opt(grpcserveropts_idle_ms(o), 15000, 1, 86400000)
        )
    }

    /// A single TLS application direction; each actor owns only its own record keys and sequence.
    pub struct GrpcTlsDir {
        pub secret: String,
        pub key: String,
        pub iv: String,
        pub seq_hi: i64,
        pub seq_lo: i64,
    }

    pub fn make_grpctlsdir(secret: String, key: String, iv: String, seq_hi: i64, seq_lo: i64) -> GrpcTlsDir {
        GrpcTlsDir { secret, key, iv, seq_hi, seq_lo }
    }

    /// Create an I/O deadline once, not once per record or TCP wait.
    // local
    // !caps: !io
    fn tls_until(ms: i64) -> i64 {
        if (ms < 0) {
            -1
        } else {
            al_wrap((net::acr_monotonic_ns() + al_wrap((imin(ms, 86400000) * 1000000))))
        }
    }

    /// Get the remaining budget for a record-layer socket operation.
    // local
    // !caps: !io
    fn tls_left(until: i64) -> i64 {
        if (until < 0) {
            -1
        } else {
            ms_until(until, net::acr_monotonic_ns())
        }
    }

    /// Reserve the final record number to detect exhaustion before nonce reuse.
    // local
    fn tls_dir_live(d: GrpcTlsDir) -> bool {
        (!((grpctlsdir_seq_hi(d) == 4294967295) && (grpctlsdir_seq_lo(d) == 4294967295)))
    }

    /// Advance after exactly one successfully authenticated or transmitted record.
    // local
    fn tls_dir_next(d: GrpcTlsDir) -> GrpcTlsDir {
        let lo = al_wrap((grpctlsdir_seq_lo(d) + 1));
        if (lo > 4294967295) {
            grpctlsdir_with_seq_hi(grpctlsdir_with_seq_lo(d, 0), al_wrap((grpctlsdir_seq_hi(d) + 1)))
        } else {
            grpctlsdir_with_seq_lo(d, lo)
        }
    }

    /// KeyUpdate installs the next traffic secret and restarts this direction at sequence zero.
    // local
    fn tls_dir_rotate(d: GrpcTlsDir) -> GrpcTlsDir {
        let sec = tls::hkdf_expand_label(grpctlsdir_secret(d), "traffic upd", "", 32);
        make_grpctlsdir(
            sec,
            tls::hkdf_expand_label(sec, "key", "", grpctlsdir_key(d).len()),
            tls::hkdf_expand_label(sec, "iv", "", 12),
            0,
            0
        )
    }

    /// XOR the TLS static IV and padded sequence number, both exactly twelve bytes.
    // local
    fn tls_nonce_xor(iv: String, seq: String, i: i64, acc: Vec<String>) -> String {
        if (i < 0) {
            bytes_concat(acc)
        } else {
            tls_nonce_xor(iv, seq, al_wrap((i - 1)), cons(bytes_byte((al_at(iv, i) ^ al_at(seq, i))), acc))
        }
    }

    /// Derive the nonce from the current direction's record sequence.
    // local
    fn tls_dir_nonce(d: GrpcTlsDir) -> String {
        tls_nonce_xor(grpctlsdir_iv(d), concat(u32_be(0), u32_be(grpctlsdir_seq_hi(d)), u32_be(grpctlsdir_seq_lo(d))), 11, None)
    }

    /// Encrypt one TLSInnerPlaintext using the negotiated cipher's key and the exact outer header as AAD.
    // local
    // !caps: !io
    fn tls_record_write(fd: i64, d: GrpcTlsDir, typ: i64, body: String, until: i64) -> bool {
        if (!al_truthy(tls_dir_live(d))) {
            None
        } else {
            let key = grpctlsdir_key(d);
            let nonce = tls_dir_nonce(d);
            let header = concat(bytes_byte(23), u16_be(771), u16_be(al_wrap((body.len() + 17))));
            let inner = concat(body, bytes_byte(typ));
            let wire = concat(header, if (key.len() == 16) {
                tls::aes128_gcm_encrypt(key, nonce, header, inner)
            } else {
                tls::aead_encrypt(key, nonce, header, inner)
            });
            let left = tls_left(until);
            ((!(left == 0)) && (net::acr_tcp_write_opt(fd, wire, left) == wire.len()))
        }
    }

    /// Emit one KeyUpdate under the old key; return the next write epoch only on success.
    // local
    // !caps: !io
    fn tls_write_update(fd: i64, d: GrpcTlsDir, request: bool, until: i64) -> Option<GrpcTlsDir> {
        if al_truthy(tls_record_write(fd, d, 22, concat(bytes_byte(24), u32_be((if al_truthy(request) { 257 } else { 256 }))), until)) {
            tls_dir_rotate(d)
        } else {
            None
        }
    }

    /// Give each authenticated requested KeyUpdate priority over the next application record.
    // local
    // !caps: (!io !actors)
    fn tls_write_owed(fd: i64, d: GrpcTlsDir, until: i64) -> Option<GrpcTlsDir> {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                d
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_grpc::GrpcTlsCtl::GrpcTlsPeerUpdated => {
                        let next = tls_write_update(fd, d, None, until);
                        if next.is_none() {
                            None
                        } else {
                            tls_write_owed(fd, next, until)
                        }
                    }
                }
            }
        }
    }

    /// Chunk a transport write into TLS records, sharing the same deadline throughout.
    // local
    // !caps: (!io !actors)
    fn tls_write_data(fd: i64, d: GrpcTlsDir, data: String, off: i64, until: i64) -> Option<GrpcTlsDir> {
        if (off == data.len()) {
            d
        } else {
            let end = imin(data.len(), al_wrap((off + 16384)));
            let ready = tls_write_owed(fd, d, until);
            if ((!ready.is_none()) &&
                al_truthy(tls_record_write(fd, ready, 23, (&data[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), until))) {
                tls_write_data(fd, tls_dir_next(ready), data, end, until)
            } else {
                None
            }
        }
    }

    /// Serialize all writes and close_notify. A failed or partial record write closes the socket
    /// without attempting another encrypted record at that record number.
    // local
    // !caps: (!io !actors !try)
    fn tls_writer_loop(fd: i64, d: Option<GrpcTlsDir>, closed: bool) -> Symbol {
        let me = self_();
        let __xar_msg = recv(); // recv-match
        if false {
            let next = (if d.is_none() { None } else { tls_write_data(fd, d, data, 0, tls_until(ms)) });
            let done = (if (d.is_none() || (!next.is_none())) { closed } else { net::acr_tcp_close(fd) });
            if al_truthy(grpc_send(reply, h2::h2trwriteres(me, (if next.is_none() { None } else { data.len() })))) {
                tls_writer_loop(fd, next, done)
            } else {
                if next.is_none() {
                    None;
                } else {
                    net::acr_tcp_close(fd);
                }
                sym("reply-failed")
            }
        } else if matches!(__xar_msg, acr_grpc::GrpcTlsCtl::GrpcTlsKeyUpdate(..)) {
            let request = __xar_msg.request_peer;
            tls_writer_update(fd, d, closed, request)
        } else if matches!(__xar_msg, acr_grpc::GrpcTlsCtl::GrpcTlsPeerUpdated) {
            tls_writer_update(fd, d, closed, None)
        } else if false {
            grpc_send(reply, h2::h2trreadres(me, None));
            tls_writer_loop(fd, d, closed)
        } else if false {
            let done = if d.is_none() {
                closed
            } else {
                {
                    tls_record_write(fd, d, 21, u16_be(256), tls_until(500));
                    net::acr_tcp_close(fd)
                }
            };
            grpc_send(reply, h2::h2trcloseres(me, done));
            if al_truthy(done) {
                sym("closed")
            } else {
                panic!("{}", "TLS socket close unconfirmed");
            }
        } else {
            tls_writer_loop(fd, d, closed)
        }
    }

    /// An explicit or peer-requested update follows the same failure-to-close rule as application writes.
    // local
    // !caps: (!io !actors !try)
    fn tls_writer_update(fd: i64, d: Option<GrpcTlsDir>, closed: bool, request: bool) -> Symbol {
        if d.is_none() {
            tls_writer_loop(fd, None, closed)
        } else {
            let next = tls_write_update(fd, d, request, tls_until(1500));
            tls_writer_loop(fd, next, (if next.is_none() { net::acr_tcp_close(fd) } else { None }))
        }
    }

    /// Read exact record bytes under one absolute deadline, even if bytes arrive a little at a time.
    // local
    // !caps: !io
    fn tls_read_exact(fd: i64, n: i64, until: i64, acc: Vec<String>) -> Option<String> {
        if (n == 0) {
            bytes_concat(reverse(acc))
        } else {
            let left = tls_left(until);
            let c = (if (left == 0) { None } else { net::acr_tcp_read_opt(fd, n, left) });
            if (c.is_none() || (c.len() == 0)) {
                None
            } else {
                tls_read_exact(fd, al_wrap((n - c.len())), until, cons(c, acc))
            }
        }
    }

    /// Remove authenticated padding and reject invalid inner types or oversized content.
    // local
    fn tls_inner(s: String, i: i64) -> Option<(i64, String)> {
        if (i < 0) {
            None
        } else {
            let typ = al_at(s, i);
            if (typ == 0) {
                tls_inner(s, al_wrap((i - 1)))
            } else if ((i <= 16384) && ((typ == 23) || ((i > 0) && ((typ == 21) || (typ == 22))))) {
                cons(typ, (&s[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            } else {
                None
            }
        }
    }

    /// Authenticate exactly one encrypted application-epoch record, keeping its type visible.
    // local
    // !caps: !io
    fn tls_record_read(fd: i64, d: GrpcTlsDir, until: i64) -> Option<(i64, String)> {
        let header = (if al_truthy(tls_dir_live(d)) { tls_read_exact(fd, 5, until, None) } else { None });
        if (header.is_none() || (!(al_at(header, 0) == 23)) || (!(rd_u16(header, 1) == 771))) {
            None
        } else {
            let n = rd_u16(header, 3);
            let wire = (if ((n >= 17) && (n <= 16640)) { tls_read_exact(fd, n, until, None) } else { None });
            let key = grpctlsdir_key(d);
            let nonce = tls_dir_nonce(d);
            let inner = (if wire.is_none() { None } else { (if (key.len() == 16) { tls::aes128_gcm_decrypt(key, nonce, header, wire) } else { tls::aead_decrypt(key, nonce, header, wire) }) });
            if inner.is_none() {
                None
            } else {
                tls_inner(inner, al_wrap((inner.len() - 1)))
            }
        }
    }

    /// Skip length-prefixed NewSessionTicket extensions, rejecting any truncated extension.
    // local
    fn tls_ticket_extensions(msg: String, off: i64, end: i64) -> bool {
        if (off == end) {
            true
        } else if (al_wrap((off + 4)) > end) {
            None
        } else {
            tls_ticket_extensions(msg, al_wrap((al_wrap((off + 4)) + rd_u16(msg, al_wrap((off + 2))))), end)
        }
    }

    /// Tickets are deliberately not cached, but must still have well-formed vectors.
    // local
    fn tls_ticket_ok(msg: String) -> bool {
        let end = msg.len();
        if (end >= 17) {
            {
                let ticket = al_wrap((13 + al_at(msg, 12)));
                if (al_wrap((ticket + 2)) <= end) {
                    {
                        let n = rd_u16(msg, ticket);
                        let ext = al_wrap((al_wrap((ticket + 2)) + n));
                        if (n > 0) {
                            if (al_wrap((ext + 2)) <= end) {
                                if (al_wrap((al_wrap((ext + 2)) + rd_u16(msg, ext))) == end) {
                                    tls_ticket_extensions(msg, al_wrap((ext + 2)), end)
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    }
                } else {
                    None
                }
            }
        } else {
            None
        }
    }

    /// A bounded in-progress post-handshake message, with fragments held newest first.
    pub struct GrpcTlsPost {
        pub parts: Vec<String>,
        pub have: i64,
        pub need: i64,
    }

    pub fn make_grpctlspost(parts: Vec<String>, have: i64, need: i64) -> GrpcTlsPost {
        GrpcTlsPost { parts, have, need }
    }

    /// Consume post-handshake messages in order. KeyUpdate changes read epochs immediately and
    /// queues exactly one write notification for each update_requested, never for an unrequested update.
    // local
    // !caps: (!actors !try)
    fn tls_post_read(d: GrpcTlsDir, body: String, off: i64, p: GrpcTlsPost, client: bool, writer: Pid<GrpcTlsCtl>) -> Option<(GrpcTlsDir, GrpcTlsPost)> {
        if (off == body.len()) {
            cons(d, p)
        } else {
            let have = grpctlspost_have(p);
            let need = grpctlspost_need(p);
            let n = imin(al_wrap((need - have)), al_wrap((body.len() - off)));
            let end = al_wrap((off + n));
            let parts = cons(
                (&body[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                grpctlspost_parts(p)
            );
            let total = al_wrap((have + n));
            if (total < need) {
                cons(d, make_grpctlspost(parts, total, need))
            } else if (need == 4) {
                let hdr = bytes_concat(reverse(parts));
                let typ = al_at(hdr, 0);
                let size = al_wrap((4 + (rd_u32(hdr, 0) & 16777215)));
                if ((al_truthy(client) && (typ == 4) && (size >= 17) && (size <= 131850)) ||
                    ((typ == 24) && (size == 5))) {
                    tls_post_read(d, body, end, make_grpctlspost(vec![hdr], 4, size), client, writer)
                } else {
                    None
                }
            } else {
                let msg = bytes_concat(reverse(parts));
                let empty = make_grpctlspost(None, 0, 4);
                if (al_at(msg, 0) == 4) {
                    if al_truthy(tls_ticket_ok(msg)) {
                        tls_post_read(d, body, end, empty, client, writer)
                    } else {
                        None
                    }
                } else {
                    let request = al_at(msg, 4);
                    if ((end == body.len()) &&
                        (request <= 1) &&
                        ((request == 0) || al_truthy(grpc_send(writer, acr_grpc::GrpcTlsCtl::GrpcTlsPeerUpdated)))) {
                        cons(tls_dir_rotate(d), empty)
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Read through post-handshake records while reporting updates immediately, even without HTTP/2 data.
    // local
    // !caps: (!io !actors !try)
    fn tls_read_data(fd: i64, d: GrpcTlsDir, client: bool, writer: Pid<GrpcTlsCtl>, until: i64, p: GrpcTlsPost, budget: i64) -> Option<(GrpcTlsDir, String)> {
        let r = (if (budget > 0) { tls_record_read(fd, d, until) } else { None });
        if r.is_none() {
            None
        } else {
            let next = tls_dir_next(d);
            let typ = head(r);
            let body = tail(r);
            if (typ == 22) {
                let up = tls_post_read(next, body, 0, p, client, writer);
                if up.is_none() {
                    None
                } else {
                    tls_read_data(fd, head(up), client, writer, until, tail(up), al_wrap((budget - 1)))
                }
            } else if (!(grpctlspost_have(p) == 0)) {
                None
            } else if ((typ == 23) && (body.len() > 0)) {
                cons(next, body)
            } else if (typ == 23) {
                tls_read_data(fd, next, client, writer, until, p, al_wrap((budget - 1)))
            } else if (body == u16_be(256)) {
                cons(next, "")
            } else {
                None
            }
        }
    }

    /// Read for the H2 consumer; terminal reads end the actor, which the consumer can monitor.
    // local
    // !caps: (!io !actors !try)
    fn tls_reader_loop(fd: i64, d: GrpcTlsDir, buf: String, client: bool, writer: Pid<GrpcTlsCtl>) -> Symbol {
        let me = self_();
        let __xar_msg = recv(); // recv-match
        if false {
            let r = if (buf.len() > 0) {
                cons(d, buf)
            } else {
                tls_read_data(fd, d, client, writer, tls_until(ms), make_grpctlspost(None, 0, 4), 32)
            };
            if (r.is_none() || (tail(r).len() == 0)) {
                grpc_send(reply, h2::h2trreadres(me, (if r.is_none() { None } else { "" })));
                sym("input-ended")
            } else {
                let data = tail(r);
                let n = data.len();
                let take = (if (max_bytes > 0) { imin(n, max_bytes) } else { n });
                if al_truthy(grpc_send(reply, h2::h2trreadres(
                    me,
                    (&data[0..take] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                ))) {
                    tls_reader_loop(fd, head(r), (&data[take..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), client, writer)
                } else {
                    sym("reply-failed")
                }
            }
        } else if false {
            grpc_send(reply, h2::h2trcloseres(me, true));
            sym("closed")
        } else if false {
            grpc_send(reply, h2::h2trwriteres(me, None));
            tls_reader_loop(fd, d, buf, client, writer)
        } else {
            tls_reader_loop(fd, d, buf, client, writer)
        }
    }

    /// Split a handshaken connection into disjoint read/write state. TLSConnection carries two Word64
    /// structs with the high and low lanes at slots 1 and 2; preserve both if the caller has used TLS I/O.
    // local
    // !caps: (!io !actors !try)
    fn tls_split(conn: tls::Tlsconnection) -> (h2::H2transport, Pid<GrpcTlsCtl>) {
        let __xar_m = conn;
        if false {
            let c = make_grpctlsdir(cs, ck, ci, al_at(cq, 1), al_at(cq, 2));
            let s = make_grpctlsdir(ss, sk, si, al_at(sq, 1), al_at(sq, 2));
            let out = (if al_truthy(client) { c } else { s });
            let in_ = (if al_truthy(client) { s } else { c });
            let wp = spawn(
                (|| {
                    tls_writer_loop(fd, out, None)
                }),
                None
            );
            let w_cmd: Pid<h2::H2transportcmd> = wp;
            let w_ctl: Pid<GrpcTlsCtl> = wp;
            let r_cmd: Pid<h2::H2transportcmd> = spawn(
                (|| {
                    tls_reader_loop(fd, in_, "", client, w_ctl)
                }),
                None
            );
            cons(h2::h2actortransport(r_cmd, w_cmd), w_ctl)
        } else {
            None
        }
    }

    /// Consume an h2 TLS state with no outstanding write obligation. The immutable TLSConnection
    /// cannot enforce affine ownership: never reuse it for TLS I/O or call this function twice on it.
    // !caps: (!io !actors !try)
    pub fn grpc_h2_tls_transport(conn: tls::Tlsconnection) -> Option<h2::H2transport> {
        if ((tls::acr_tls_alpn(conn) == "h2") && (!al_truthy(tls::acr_tls_update_owed(conn)))) {
            head(tls_split(conn))
        } else {
            let __xar_m = conn;
            if false {
                net::acr_tcp_close(fd);
                None
            } else {
                None
            }
        }
    }

    /// Build a GrpcTlsLink from a handshaken connection, failing closed (closing the socket) unless the
    /// negotiated ALPN protocol is exactly "h2".
    // local
    // !caps: (!io !actors !try)
    fn tls_link(conn: Option<tls::Tlsconnection>) -> Option<GrpcTlsLink> {
        if conn.is_none() {
            None
        } else if (!(tls::acr_tls_alpn(conn) == "h2")) {
            tls::acr_tls_close(conn);
            None
        } else {
            let sp = tls_split(conn);
            make_grpctlslink(
                head(sp),
                tail(sp),
                tls::acr_tls_cipher(conn),
                tls::acr_tls_alpn(conn),
                tls::acr_tls_peer_cert(conn)
            )
        }
    }

    /// Accept one TLS 1.3 connection on listener lfd with ALPN forced to "h2" (other acr-tls-accept-opts
    /// options such as 'key-kind, 'cipher-pref, 'client-ca-pem, 'require-client-cert, 'timeout-ms apply);
    /// nil on timeout, handshake failure, or a client that negotiated no ALPN.
    // !caps: (!io !fs-ro !actors !try)
    pub fn grpc_h2_start_tls(lfd: i64, cert_der: String, key: String, opts: HashMap<Symbol, String>) -> Option<GrpcTlsLink> {
        tls_link(tls::acr_tls_accept_opts(lfd, cert_der, key, map_put(opts, sym("alpn"), "h2")))
    }

    /// Connect TLS 1.3 to host:port offering only ALPN "h2" (other acr-tls-connect-opts options such as
    /// 'ca-pem, 'pin, 'cipher-pref and the mTLS client identity apply); nil unless "h2" was negotiated.
    // !caps: (!io !fs-ro !actors !try)
    pub fn grpc_h2_connect_tls(host: String, port: i64, sni: String, opts: HashMap<Symbol, String>) -> Option<GrpcTlsLink> {
        tls_link(tls::acr_tls_connect_opts(host, port, sni, map_put(opts, sym("alpn"), "h2")))
    }

    /// Ask a TLS link's writer to send a KeyUpdate (request-peer also asks the peer to rotate its keys).
    // !caps: !actors
    pub fn grpc_h2_tls_rekey(ctl: Pid<GrpcTlsCtl>, request_peer: bool) -> bool {
        send(ctl, acr_grpc::GrpcTlsCtl::GrpcTlsKeyUpdate(request_peer));
        true
    }

    /// Monitor an actor-backed transport's reader so a blocked read wakes if it exits.
    // local
    // !caps: !actors
    fn tr_watch(tr: h2::H2transport) -> bool {
        let __xar_m = tr;
        if false {
            monitor(reader);
            true
        } else {
            None
        }
    }

    /// Read up to max-bytes from tr waiting indefinitely; "" on EOF and nil on error.
    // local
    // !caps: (!io !actors)
    fn tr_read(tr: h2::H2transport, max_bytes: i64) -> Option<String> {
        let __xar_m = tr;
        if false {
            net::acr_tcp_read_opt(fd, max_bytes, -1)
        } else if false {
            let me: Pid<h2::H2transportreply> = self_();
            send(reader, h2::h2trread(me, max_bytes, -1));
            let __xar_msg = recv(); // recv-match
            if (false && (from == reader)) {
                data
            } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
                (|p| (p == reader))(head(tail(__xar_msg)))) {
                let p = head(tail(__xar_msg));
                None
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Write all bytes under one budget, treating a full writer mailbox as a transport failure.
    // local
    // !caps: (!io !actors !try)
    fn tr_write_all(tr: h2::H2transport, data: String, tmo: i64) -> bool {
        let __xar_m = tr;
        if false {
            let w = net::acr_tcp_write_opt(fd, data, tmo);
            ((!w.is_none()) && (w >= data.len()))
        } else if false {
            let me: Pid<h2::H2transportreply> = self_();
            if al_truthy(grpc_send(writer, h2::h2trwrite(me, data, tmo))) {
                {
                    let w = {
                        let __xar_msg = recv_timeout(tmo); // recv-match
                        match __xar_msg {
                            None => {
                                None
                            }
                            Some(__xar_m_2) => {
                                if (false && (from == writer)) {
                                    wrote
                                } else {
                                    None
                                }
                            }
                        }
                    };
                    ((!w.is_none()) && (w >= data.len()))
                }
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Close the transport and report success only when its socket closure is confirmed.
    // local
    // !caps: (!io !actors !try)
    fn tr_close(tr: h2::H2transport) -> bool {
        let __xar_m = tr;
        if false {
            net::acr_tcp_close(fd)
        } else if false {
            let me: Pid<h2::H2transportreply> = self_();
            let ok = if al_truthy(grpc_send(writer, h2::h2trclose(me))) {
                {
                    let __xar_msg = recv_timeout(5000); // recv-match
                    match __xar_msg {
                        None => {
                            None
                        }
                        Some(__xar_m_2) => {
                            if (false && (from == writer)) {
                                res
                            } else {
                                None
                            }
                        }
                    }
                }
            } else {
                None
            };
            grpc_send(reader, h2::h2trclose(me));
            ok
        } else {
            None
        }
    }

    /// Catch mailbox-full errors on control paths that must still release ownership.
    // local
    // !caps: (!actors !try)
    fn grpc_send<M>(to: Pid<M>, msg: M) -> bool {
        let r = xa_try(
            (|| -> bool {
                send(to, msg);
                true
            })
        );
        (vecp(r) && al_eq(al_at(r, 0), sym("ok")))
    }

    /// Decode frames, preserving the stream ID of a zero WINDOW_UPDATE for scoped validation.
    // local
    fn gs_decode_frame(buf: String) -> h2::H2framedecoderes {
        if ((buf.len() >= 13) &&
            (al_at(buf, 0) == 0) &&
            (rd_u16(buf, 1) == 4) &&
            (al_at(buf, 3) == 8) &&
            ((rd_u32(buf, 9) & 2147483647) == 0)) {
            h2::h2frameok(
                h2::make_h2frame(
                    8,
                    al_at(buf, 4),
                    (rd_u32(buf, 5) & 2147483647),
                    (&buf[9..13] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                ),
                (&buf[13..buf.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else {
            h2::acr_h2_decode_frame(buf, 16384)
        }
    }

    /// If a mailbox cannot take the terminal message, kill the coordinator so the manager's monitor closes
    /// the transport exactly once (avoiding double-close on raw TCP fds).
    // local
    // !caps: (!actors !try)
    fn gs_reader_abort(coord: Pid<GsMsg>) -> Symbol {
        sup::exit_actor(coord, sym("kill"));
        sym("coord-unavailable")
    }

    /// Forward EOF or a protocol error, with an out-of-band teardown on mailbox failure.
    // local
    // !caps: (!actors !try)
    fn gs_reader_end(coord: Pid<GsMsg>, code: i64, detail: String) -> Symbol {
        if al_truthy(grpc_send(coord, acr_grpc::GsMsg::GsInEnd(code, detail))) {
            sym("input-ended")
        } else {
            gs_reader_abort(coord)
        }
    }

    /// Deliver one frame at a time, aborting when the coordinator cannot keep up.
    // local
    // !caps: (!io !actors !try)
    fn gs_reader_loop(tr: h2::H2transport, buf: String, coord: Pid<GsMsg>) -> Symbol {
        let __xar_m = gs_decode_frame(buf);
        if false {
            if (!(al_truthy(grpc_send(coord, acr_grpc::GsMsg::GsInFrame(frame, net::acr_monotonic_ns()))))) {
                gs_reader_abort(coord)
            } else {
                let __xar_msg = recv_timeout(20000); // recv-match
                match __xar_msg {
                    None => {
                        gs_reader_abort(coord)
                    }
                    Some(__xar_m_2) => {
                        if matches!(__xar_m_2, acr_grpc::GsReadAck::GsReadNext) {
                            gs_reader_loop(tr, rest, coord)
                        } else if ((is_pair(__xar_m_2) && (head(__xar_m_2) == sym("down")) && (is_pair(tail(__xar_m_2)) && (is_pair(tail(tail(__xar_m_2))) && tail(tail(tail(__xar_m_2))).is_none()))) &&
                            (|p| (p == coord))(head(tail(__xar_m_2)))) {
                            let p = head(tail(__xar_m_2));
                            sym("coord-down")
                        } else {
                            None
                        }
                    }
                }
            }
        } else if false {
            gs_reader_end(coord, code, detail)
        } else if false {
            let chunk = tr_read(tr, 65536);
            if (chunk.is_none() || (chunk.len() == 0)) {
                gs_reader_end(coord, 0, "eof")
            } else {
                gs_reader_loop(tr, concat(buf, chunk), coord)
            }
        } else {
            None
        }
    }

    /// Read and verify the 24-byte client connection preface, failing fast on the first mismatching byte.
    // local
    // !caps: (!io !actors !try)
    fn gs_reader_preface(tr: h2::H2transport, buf: String, coord: Pid<GsMsg>) -> Symbol {
        let pre = h2::acr_h2_preface();
        let n = imin(buf.len(), 24);
        if (!((&buf[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == (&pre[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) {
            gs_reader_end(coord, 1, "invalid connection preface")
        } else if (buf.len() >= 24) {
            gs_reader_loop(tr, (&buf[24..buf.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), coord)
        } else {
            let chunk = tr_read(tr, 65536);
            if (chunk.is_none() || (chunk.len() == 0)) {
                gs_reader_end(coord, 0, "eof")
            } else {
                gs_reader_preface(tr, concat(buf, chunk), coord)
            }
        }
    }

    /// Per-stream initial receive window advertised in our SETTINGS.
    // local
    fn gs_stream_window() -> i64 {
        1048576
    }

    /// Connection receive window after our initial WINDOW_UPDATE.
    // local
    fn gs_conn_window() -> i64 {
        16777216
    }

    /// Queued response bytes above which a streaming handler's emit waits for the peer.
    // local
    fn gs_emit_bound() -> i64 {
        1048576
    }

    /// Append wire bytes to the connection's output buffer.
    // local
    // !caps: !e
    fn gs_push(st: GsConn, wire: String) -> GsConn {
        gsconn_with_wbuf(st, cons(wire, gsconn_wbuf(st)))
    }

    /// Split an HPACK block into HEADERS + CONTINUATION frames no larger than max-frame.
    // local
    fn gs_header_frames(sid: i64, block: String, off: i64, max_frame: i64, es: bool, first: bool, acc: Vec<String>) -> String {
        let n = block.len();
        let take = imin(al_wrap((n - off)), max_frame);
        let last = (al_wrap((off + take)) >= n);
        let flags = ((if (al_truthy(first) && al_truthy(es)) { 1 } else { 0 }) | (if al_truthy(last) { 4 } else { 0 }));
        let frame = h2::acr_h2_encode_frame(
            (if al_truthy(first) { 1 } else { 9 }),
            flags,
            sid,
            (&block[off..al_wrap((off + take))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        );
        let acc1 = cons(frame, acc);
        if al_truthy(last) {
            bytes_concat(reverse(acc1))
        } else {
            gs_header_frames(sid, block, al_wrap((off + take)), max_frame, es, None, acc1)
        }
    }

    /// HPACK-encode pairs (advancing the encoder state in wire order) and queue the header frames.
    // local
    // !caps: !e
    fn gs_emit_headers(st: GsConn, sid: i64, pairs: Vec<(String, String)>, es: bool) -> GsConn {
        let enc = h2::acr_h2_hpack_encode(gsconn_enc(st), pairs, true);
        gs_push(gsconn_with_enc(st, tail(enc)), gs_header_frames(sid, head(enc), 0, gsconn_peer_max_frame(st), es, true, None))
    }

    /// Validated custom trailer pairs from handler metadata (same rules as client metadata).
    // local
    fn gs_custom_pairs(md: HashMap<String, String>) -> Vec<(String, String)> {
        md_to_wire(md, map_keys(md), None)
    }

    /// Trailer pairs carrying grpc-status, an optional percent-encoded grpc-message, and custom metadata.
    // local
    fn gs_status_pairs(status: i64, message: String, md: HashMap<String, String>) -> Vec<(String, String)> {
        let base = if (message.len() == 0) {
            vec![cons("grpc-status", status.to_string())]
        } else {
            vec![cons("grpc-status", status.to_string()), cons("grpc-message", grpc_pct_encode(message))]
        };
        append(base, gs_custom_pairs(md))
    }

    /// Initial response header pairs for a gRPC response.
    // local
    fn gs_resp_pairs() -> Vec<(String, String)> {
        vec![
            cons(":status", "200"),
            cons("content-type", "application/grpc"),
            cons("grpc-accept-encoding", "identity")
        ]
    }

    /// Tell a waiting streaming handler whether its emit succeeded.
    // local
    // !caps: !actors
    fn gs_ack(w: Option<(Pid<GsAck>, i64)>, ok: bool) -> bool {
        if w.is_none() {
            None;
        } else {
            send(head(w), acr_grpc::GsAck::GsAckOk(tail(w), ok));
        }
        true
    }

    /// Forget stream sid: cancel its handler watcher and release any waiting emit.
    // local
    // !caps: (!actors !e)
    fn gs_drop(st: GsConn, sid: i64) -> GsConn {
        let ss = gsconn_streams(st);
        if (!ss.contains_key(sid)) {
            st
        } else {
            let s = ss.get(sid);
            let w = gsstream_watcher(s);
            if w.is_none() {
                None;
            } else {
                send(w, acr_grpc::GsWatchMsg::GsWatchCancel);
            }
            gs_ack(gsstream_waiter(s), None);
            gsconn_with_streams(st, map_del(ss, sid))
        }
    }

    /// Reset stream sid with err-code and forget it.
    // local
    // !caps: (!actors !e)
    fn gs_reset(st: GsConn, sid: i64, err_code: i64) -> GsConn {
        gs_drop(gs_push(st, h2::acr_h2_frame_rst_stream(sid, err_code)), sid)
    }

    /// Send an HTTP-level error response (no gRPC status) and end the stream.
    // local
    // !caps: !e
    fn gs_http_error(st: GsConn, sid: i64, status: i64) -> GsConn {
        gs_emit_headers(st, sid, vec![cons(":status", status.to_string()), cons("content-type", "text/plain")], true)
    }

    /// Send a trailers-only gRPC response (HEADERS with :status 200, grpc-status and END_STREAM).
    // local
    // !caps: !e
    fn gs_trailers_only(st: GsConn, sid: i64, status: i64, message: String, md: HashMap<String, String>) -> GsConn {
        gs_emit_headers(st, sid, append(gs_resp_pairs(), gs_status_pairs(status, message, md)), true)
    }

    /// Reject a new stream before its body: answer with a trailers-only status, and when the client is
    /// still sending, reset with NO_ERROR so it stops (the stream is then forgotten).
    // local
    // !caps: (!actors !e)
    fn gs_reject(st: GsConn, sid: i64, es: bool, status: i64, message: String) -> GsConn {
        let st1 = gs_trailers_only(st, sid, status, message, HashMap::new());
        gs_drop((if al_truthy(es) { st1 } else { gs_push(st1, h2::acr_h2_frame_rst_stream(sid, 0)) }), sid)
    }

    /// Reject with an HTTP status (405, 415) in the same way.
    // local
    // !caps: (!actors !e)
    fn gs_reject_http(st: GsConn, sid: i64, es: bool, status: i64) -> GsConn {
        let st1 = gs_http_error(st, sid, status);
        gs_drop((if al_truthy(es) { st1 } else { gs_push(st1, h2::acr_h2_frame_rst_stream(sid, 0)) }), sid)
    }

    /// Store an updated stream record.
    // local
    // !caps: !e
    fn gs_put(st: GsConn, sid: i64, s: GsStream) -> GsConn {
        gsconn_with_streams(st, map_put(gsconn_streams(st), sid, s))
    }

    /// Largest DATA payload sent per frame, whatever SETTINGS_MAX_FRAME_SIZE the peer allows, so one frame
    /// can never overshoot the per-iteration drain cap.
    // local
    fn gs_data_frame_max() -> i64 {
        16384
    }

    /// Send one DATA frame for stream s when windows allow, returning the updated connection and stream.
    // local
    // !caps: !e
    fn gs_send_one(st: GsConn, sid: i64, s: GsStream) -> GsPass {
        let out = gsstream_out(s);
        if out.is_none() {
            make_gspass(st, None)
        } else {
            let head_2 = head(out);
            let off = gsstream_out_off(s);
            let rem = al_wrap((head_2.len() - off));
            let avail = imin(imin(gsconn_conn_send_win(st), gsstream_send_win(s)), imin(imin(gsconn_peer_max_frame(st), gs_data_frame_max()), rem));
            if (avail <= 0) {
                make_gspass(st, None)
            } else {
                let noff = al_wrap((off + avail));
                let done = (noff >= head_2.len());
                let s1 = make_gsstream(
                    gsstream_path(s),
                    gsstream_headers(s),
                    gsstream_chunks(s),
                    gsstream_recv_bytes(s),
                    gsstream_recv_win(s),
                    gsstream_unacked(s),
                    gsstream_remote_closed(s),
                    gsstream_watcher(s),
                    al_wrap((gsstream_send_win(s) - avail)),
                    gsstream_resp_started(s),
                    (if al_truthy(done) { tail(out) } else { out }),
                    (if al_truthy(done) { 0 } else { noff }),
                    al_wrap((gsstream_out_bytes(s) - avail)),
                    gsstream_trailers(s),
                    gsstream_finished(s),
                    gsstream_waiter(s),
                    gsstream_deadline(s),
                    gsstream_rx_at(s)
                );
                let st1 = gs_push(gs_bump(gsconn_with_conn_send_win(st, al_wrap((gsconn_conn_send_win(st) - avail)))), h2::acr_h2_encode_frame(
                    0,
                    0,
                    sid,
                    (&head_2[off..noff] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                ));
                make_gspass(gs_put(st1, sid, s1), true)
            }
        }
    }

    /// After DATA progress: release an emit waiter below the bound, and once all bytes are out send
    /// the pending trailers with END_STREAM and forget the (now closed) stream.
    // local
    // !caps: (!actors !e)
    fn gs_stream_tail(st: GsConn, sid: i64) -> GsConn {
        let ss = gsconn_streams(st);
        if (!ss.contains_key(sid)) {
            st
        } else {
            let s = ss.get(sid);
            let w = gsstream_waiter(s);
            let s1 = if ((!w.is_none()) && (gsstream_out_bytes(s) < gs_emit_bound())) {
                {
                    gs_ack(w, true);
                    gsstream_with_waiter(s, None)
                }
            } else {
                s
            };
            let st1 = gs_put(st, sid, s1);
            let trl = gsstream_trailers(s1);
            if (gsstream_out(s1).is_none() && (!trl.is_none())) {
                gs_drop(gs_emit_headers(st1, sid, trl, true), sid)
            } else {
                st1
            }
        }
    }

    /// One round-robin pass sending at most one DATA frame per stream in sids.
    // local
    // !caps: (!actors !e)
    fn gs_drain_pass(st: GsConn, sids: Vec<i64>, progressed: bool) -> GsPass {
        if sids.is_none() {
            make_gspass(st, progressed)
        } else {
            let sid = head(sids);
            let ss = gsconn_streams(st);
            if (!ss.contains_key(sid)) {
                gs_drain_pass(st, tail(sids), progressed)
            } else {
                let r = gs_send_one(st, sid, ss.get(sid));
                let st1 = gs_stream_tail(gspass_st(r), sid);
                gs_drain_pass(st1, tail(sids), (if al_truthy(progressed) { progressed } else { gspass_progressed(r) }))
            }
        }
    }

    /// Most response DATA bytes queued by one drain, so the coordinator returns to its loop (deadlines,
    /// resets, window updates) between socket writes to a slow reader.
    // local
    fn gs_drain_cap() -> i64 {
        1048576
    }

    /// Drain passes until nothing progresses or gs-drain-cap bytes left the connection window since win0.
    // local
    // !caps: (!actors !e)
    fn gs_drain_from(st: GsConn, win0: i64) -> GsConn {
        let r = gs_drain_pass(st, map_keys(gsconn_streams(st)), None);
        if (al_truthy(gspass_progressed(r)) &&
            (al_wrap((win0 - gsconn_conn_send_win(gspass_st(r)))) < gs_drain_cap())) {
            gs_drain_from(gspass_st(r), win0)
        } else {
            gspass_st(r)
        }
    }

    /// Send queued DATA round-robin until everything is out, the windows block, or the drain cap is hit.
    // local
    // !caps: (!actors !e)
    fn gs_drain(st: GsConn) -> GsConn {
        gs_drain_from(st, gsconn_conn_send_win(st))
    }

    /// True when some stream still has queued DATA the current windows allow sending.
    // local
    // !caps: !e
    fn gs_sendable_p(st: GsConn, ks: Vec<i64>) -> bool {
        if (ks.is_none() || (gsconn_conn_send_win(st) <= 0)) {
            None
        } else if al_truthy({
            let s = gsconn_streams(st).get(head(ks));
            ((!gsstream_out(s).is_none()) && (gsstream_send_win(s) > 0))
        }) {
            true
        } else {
            gs_sendable_p(st, tail(ks))
        }
    }

    /// Queue one encoded gRPC message on stream sid, sending the response HEADERS first if needed.
    // local
    // !caps: !e
    fn gs_queue_msg(st: GsConn, sid: i64, s: GsStream, wire: String) -> GsConn {
        let st1 = if al_truthy(gsstream_resp_started(s)) {
            st
        } else {
            gs_emit_headers(st, sid, gs_resp_pairs(), None)
        };
        let s1 = make_gsstream(
            gsstream_path(s),
            gsstream_headers(s),
            gsstream_chunks(s),
            gsstream_recv_bytes(s),
            gsstream_recv_win(s),
            gsstream_unacked(s),
            gsstream_remote_closed(s),
            gsstream_watcher(s),
            gsstream_send_win(s),
            true,
            append(gsstream_out(s), vec![wire]),
            gsstream_out_off(s),
            al_wrap((gsstream_out_bytes(s) + wire.len())),
            gsstream_trailers(s),
            gsstream_finished(s),
            gsstream_waiter(s),
            gsstream_deadline(s),
            gsstream_rx_at(s)
        );
        gs_put(st1, sid, s1)
    }

    /// Handle a streamed message from a server-streaming handler.
    // local
    // !caps: (!actors !e)
    fn gs_on_emit(st: GsConn, sid: i64, data: String, reply_to: Pid<GsAck>, token: i64) -> GsConn {
        let ss = gsconn_streams(st);
        let waiter = cons(reply_to, token);
        if ((!ss.contains_key(sid)) ||
            al_truthy(gsstream_finished(ss.get(sid))) ||
            (!gsstream_waiter(ss.get(sid)).is_none())) {
            gs_ack(waiter, None);
            st
        } else if (data.len() > grpcserveropts_max_send(gsconn_opts(st))) {
            gs_ack(waiter, None);
            gs_on_finish(st, sid, 8, "response message exceeds max send message size", "", None, HashMap::new())
        } else {
            let __xar_m = pb::grpc_encode_frame(None, data);
            if false {
                gs_ack(waiter, None);
                gs_on_finish(st, sid, 8, "response message exceeds gRPC framing limit", "", None, HashMap::new())
            } else if false {
                let st1 = gs_queue_msg(st, sid, ss.get(sid), wire);
                let s1 = gsconn_streams(st1).get(sid);
                let st2 = gs_put(st1, sid, gsstream_with_waiter(s1, waiter));
                gs_drain(st2)
            } else {
                None
            }
        }
    }

    /// Handle a handler's final status: the first one wins; unary success sends HEADERS + DATA + trailers,
    /// and any status before response headers becomes a trailers-only response.
    // local
    // !caps: (!actors !e)
    fn gs_on_finish(st: GsConn, sid: i64, status: i64, message: String, payload: String, unary: bool, md: HashMap<String, String>) -> GsConn {
        let ss = gsconn_streams(st);
        if ((!ss.contains_key(sid)) || al_truthy(gsstream_finished(ss.get(sid)))) {
            st
        } else {
            let too_big = if al_truthy(unary) {
                ((status == 0) && (payload.len() > grpcserveropts_max_send(gsconn_opts(st))))
            } else {
                None
            };
            let framed = if (al_truthy(unary) && (status == 0) && (!al_truthy(too_big))) {
                {
                    let __xar_m = pb::grpc_encode_frame(None, payload);
                    if false {
                        w
                    } else if false {
                        None
                    } else {
                        None
                    }
                }
            } else {
                ""
            };
            let status1 = (if (al_truthy(too_big) || framed.is_none()) { 8 } else { status });
            let message1 = (if al_truthy(too_big) { "response exceeds max send message size" } else { (if framed.is_none() { "response exceeds gRPC framing limit" } else { message }) });
            let wire = (if framed.is_none() { "" } else { framed });
            let st1 = gs_bump((if (wire.len() > 0) { gs_queue_msg(st, sid, ss.get(sid), wire) } else { st }));
            let s1 = gsconn_streams(st1).get(sid);
            if ((!al_truthy(gsstream_resp_started(s1))) && gsstream_out(s1).is_none()) {
                gs_drop(gs_trailers_only(st1, sid, status1, message1, md), sid)
            } else {
                gs_drain(gs_put(st1, sid, gsstream_with_finished(gsstream_with_trailers(s1, gs_status_pairs(status1, message1, md)), true)))
            }
        }
    }

    /// Run a unary handler in its actor and report its final status and payload.
    // local
    // !caps: (!io !actors !e)
    fn gs_run_unary(coord: Pid<GsMsg>, sid: i64, f: impl Fn(String, HashMap<String, String>) -> GrpcReply, req: String, md: HashMap<String, String>) -> bool {
        let r = f(req, md);
        send(
            coord,
            acr_grpc::GsMsg::GsFinish(
                sid,
                grpcreply_status(r),
                grpcreply_message(r),
                grpcreply_payload(r),
                true,
                grpcreply_trailers(r)
            )
        );
        true
    }

    /// Run a server-streaming handler in its actor with a synchronous emit, then report its final status.
    // local
    // !caps: (!io !actors !e)
    fn gs_run_stream(coord: Pid<GsMsg>, sid: i64, f: impl Fn(String, HashMap<String, String>, GrpcEmitter) -> GrpcStatus, req: String, md: HashMap<String, String>) -> bool {
        let me: Pid<GsAck> = self_();
        let r = f(req, md, make_grpcemitter(coord, sid, me));
        send(
            coord,
            acr_grpc::GsMsg::GsFinish(
                sid,
                grpcstatus_status(r),
                grpcstatus_message(r),
                "",
                None,
                grpcstatus_trailers(r)
            )
        );
        true
    }

    /// Run a typed unary handler for stream sid, for a GsDispatchOf thunk: !e publishes the handler's
    /// capabilities, so a typed server dispatches its methods with no dynamic call at all.
    // !caps: (!io !actors !e)
    pub fn grpc_dispatch_unary(coord: Pid<GsMsg>, sid: i64, f: impl Fn(String, HashMap<String, String>) -> GrpcReply, req: String, md: HashMap<String, String>) -> bool {
        gs_run_unary(coord, sid, f, req, md)
    }

    /// Run a typed server-streaming handler for stream sid, for a GsDispatchOf thunk.
    // !caps: (!io !actors !e)
    pub fn grpc_dispatch_stream(coord: Pid<GsMsg>, sid: i64, f: impl Fn(String, HashMap<String, String>, GrpcEmitter) -> GrpcStatus, req: String, md: HashMap<String, String>) -> bool {
        gs_run_stream(coord, sid, f, req, md)
    }

    /// Discard acknowledgements from earlier emits without extending the current wait.
    // local
    // !caps: (!io !actors)
    fn gs_await_emit(coord: Pid<GsMsg>, sid: i64, token: i64, until: i64) -> bool {
        let left = ms_until(until, net::acr_monotonic_ns());
        if (left == 0) {
            send(coord, acr_grpc::GsMsg::GsEmitCancel(sid, token));
            None
        } else {
            let __xar_msg = recv_timeout(left); // recv-match
            match __xar_msg {
                None => {
                    send(coord, acr_grpc::GsMsg::GsEmitCancel(sid, token));
                    None
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_grpc::GsAck::GsAckOk(tok, ok) if (tok == token) => {
                            ok
                        }
                        acr_grpc::GsAck::GsAckOk(_, _) => {
                            gs_await_emit(coord, sid, token, until)
                        }
                    }
                }
            }
        }
    }

    /// Wait for this emit only. Timeout retracts its waiter by terminating the stream if still pending.
    // !caps: (!io !actors)
    pub fn grpc_emit(em: GrpcEmitter, msg: String) -> bool {
        let coord = grpcemitter_coord(em);
        let sid = grpcemitter_sid(em);
        let token = net::acr_monotonic_ns();
        send(coord, acr_grpc::GsMsg::GsEmit(sid, msg, grpcemitter_me(em), token));
        gs_await_emit(coord, sid, token, al_wrap((token + 60000000000)))
    }

    /// Run the method registered at path (unary or server-streaming) for stream sid.
    /// A legacy untyped route table publishes no handler effects, so this adapter, and only this
    /// adapter, pays for the dynamic call; grpc-server-dispatch wraps it into a GsDispatchOf thunk.
    // local
    // !caps: (!io !actors !dyn)
    fn gs_run_handler(coord: Pid<GsMsg>, sid: i64, routes: GrpcRoutes, path: String, req: String, md: HashMap<String, String>) -> bool {
        if grpcroutes_unary(routes).contains_key(path) {
            gs_run_unary(coord, sid, grpcroutes_unary(routes).get(path), req, md)
        } else {
            gs_run_stream(coord, sid, grpcroutes_stream(routes).get(path), req, md)
        }
    }

    /// Dispatch thunk of a legacy untyped route table, instantiated at !e = !dyn: the connection engine
    /// itself stays free of dynamic calls, and only this closure carries the untyped handlers.
    // local
    // !caps: (!io !actors !dyn)
    fn gs_legacy_dispatch(routes: GrpcRoutes) -> GsDispatchOf {
        (|coord: Pid<GsMsg>, sid: i64, path: String, req: String, md: HashMap<String, String>| -> bool {
            gs_run_handler(coord, sid, routes, path, req, md)
        })
    }

    /// Kill the handler and exit only once it is really gone (a handler in dirty I/O dies late), so the
    /// watcher's exit, which frees the coordinator's in-flight slot, never precedes the handler's.
    // local
    // !caps: (!actors !try)
    fn gs_kill_handler(hp: Pid<GsAck>) -> Symbol {
        sup::exit_actor(hp, sym("kill"));
        let __xar_msg = recv(); // recv-match
        if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
            (|p| (p == hp))(head(tail(__xar_msg)))) {
            let p = head(tail(__xar_msg));
            sym("cancelled")
        } else {
            None
        }
    }

    /// Translate handler crashes and cancel the handler if its stream or coordinator goes away.
    // local
    // !caps: (!actors !try)
    fn gs_watch(coord: Pid<GsMsg>, sid: i64, hp: Pid<GsAck>) -> Symbol {
        let __xar_msg = recv(); // recv-match
        if matches!(__xar_msg, acr_grpc::GsWatchMsg::GsHandlerFin) {
            sym("done")
        } else if matches!(__xar_msg, acr_grpc::GsWatchMsg::GsWatchCancel) {
            gs_kill_handler(hp)
        } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
            (|p| (p == coord))(head(tail(__xar_msg)))) {
            let p = head(tail(__xar_msg));
            gs_kill_handler(hp)
        } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
            (|p| (p == hp))(head(tail(__xar_msg)))) {
            let p = head(tail(__xar_msg));
            if al_truthy(grpc_send(coord, acr_grpc::GsMsg::GsFinish(sid, 2, "handler crashed", "", None, HashMap::new()))) {
                None;
            } else {
                sup::exit_actor(coord, sym("kill"));
            }
            sym("crashed")
        } else {
            None
        }
    }

    /// Spawn a watcher that spawns, monitors and supervises the handler actor for stream sid.
    // local
    // !caps: (!io !actors !e !try)
    fn gs_spawn_handler(coord: Pid<GsMsg>, sid: i64, dispatch: GsDispatchOf, path: String, req: String, md: HashMap<String, String>) -> Pid<GsWatchMsg> {
        spawn(
            (|| {
                let wme: Pid<GsWatchMsg> = self_();
                let hp: Pid<GsAck> = spawn(
                    (|| {
                        dispatch(coord, sid, path, req, md);
                        send(wme, acr_grpc::GsWatchMsg::GsHandlerFin);
                        sym("done")
                    }),
                    None
                );
                monitor(hp);
                monitor(coord);
                gs_watch(coord, sid, hp)
            }),
            None
        )
    }

    /// Handler metadata: request headers with "-bin" values decoded, client-sent grpc-peer-cert-bin
    /// removed, and the verified mTLS client certificate (DER) added under grpc-peer-cert-bin.
    // local
    // !caps: !e
    fn gs_handler_md(st: GsConn, hdrs: HashMap<String, String>) -> HashMap<String, String> {
        let md = md_decode(map_del(map_del(hdrs, "grpc-peer-cert-bin"), "grpc-peer-cert"));
        if (gsconn_peer_cert(st).len() == 0) {
            md
        } else {
            map_put(md, "grpc-peer-cert-bin", gsconn_peer_cert(st))
        }
    }

    /// Calculate one RPC deadline from the first HEADERS, including the configured server cap.
    /// Clamps effective duration to 1_000_000_000 ms (~11.5 days) so ns conversion never wraps i64.
    // local
    // !caps: !e
    fn gs_deadline(st: GsConn, hdrs: HashMap<String, String>, at_ns: i64) -> i64 {
        let cap = grpcserveropts_max_handler_ms(gsconn_opts(st));
        let tmo = if hdrs.contains_key("grpc-timeout") {
            grpc_parse_timeout(hdrs.get("grpc-timeout"))
        } else {
            -1
        };
        let eff0 = (if (tmo < 0) { (if (cap > 0) { cap } else { -1 }) } else { (if (cap > 0) { imin(cap, tmo) } else { tmo }) });
        let eff = (if (eff0 > 1000000000) { 1000000000 } else { eff0 });
        if (eff < 0) {
            0
        } else {
            al_wrap((at_ns + al_wrap((eff * 1000000))))
        }
    }

    /// Detect expiration without treating the zero sentinel as an elapsed deadline.
    // local
    fn gs_expired_p(s: GsStream, now: i64) -> bool {
        ((gsstream_deadline(s) > 0) && (gsstream_deadline(s) <= now))
    }

    /// Drop unsent DATA at expiration. Reset if sending trailers would leave a partial gRPC message.
    // local
    // !caps: (!actors !e)
    fn gs_expire(st: GsConn, sid: i64, s: GsStream) -> GsConn {
        if (!al_truthy(gsstream_resp_started(s))) {
            gs_reject(st, sid, gsstream_remote_closed(s), 4, "deadline exceeded")
        } else if (gsstream_out_off(s) > 0) {
            gs_reset(st, sid, 8)
        } else {
            gs_drop(gs_emit_headers(st, sid, gs_status_pairs(4, "deadline exceeded", HashMap::new()), true), sid)
        }
    }

    /// Validate a complete request body: exactly one uncompressed message within max-recv is required
    /// (anything else is INTERNAL or RESOURCE_EXHAUSTED), then the handler actor starts unless max-streams
    /// handlers (cancelled ones included) are still live, which keeps rapid resets bounded.
    // local
    // !caps: (!io !actors !e !try)
    fn gs_dispatch_body(st: GsConn, sid: i64, s0: GsStream, body: String) -> GsConn {
        let __xar_m = pb::grpc_decode_stream(body);
        if false {
            gs_drop(gs_trailers_only(st, sid, 13, concat("malformed grpc request frame: ", e), HashMap::new()), sid)
        } else if false {
            if (!(frames.len() == 1)) {
                gs_drop(gs_trailers_only(st, sid, 13, concat("unary request must carry exactly one message, got ", frames.len().to_string()), HashMap::new()), sid)
            } else if al_truthy(pb::grpcframe_compressed(head(frames))) {
                gs_drop(gs_trailers_only(st, sid, 13, "compressed message without grpc-encoding", HashMap::new()), sid)
            } else if (pb::grpcframe_payload(head(frames)).len() > grpcserveropts_max_recv(gsconn_opts(st))) {
                gs_drop(gs_trailers_only(st, sid, 8, "request exceeds max receive message size", HashMap::new()), sid)
            } else if (gsconn_watchers(st).len() >= grpcserveropts_max_streams(gsconn_opts(st))) {
                gs_drop(gs_trailers_only(st, sid, 14, "too many in-flight handlers", HashMap::new()), sid)
            } else {
                let md = gs_handler_md(st, gsstream_headers(s0));
                if al_truthy(gs_expired_p(s0, net::acr_monotonic_ns())) {
                    gs_expire(st, sid, s0)
                } else {
                    let w = gs_spawn_handler(self_(), sid, gsconn_routes_dispatch(st), gsstream_path(s0), pb::grpcframe_payload(head(frames)), md);
                    monitor(w);
                    gs_put(gs_bump(gsconn_with_watchers(st, map_put(gsconn_watchers(st), w, true))), sid, gsstream_with_watcher(s0, w))
                }
            }
        } else {
            None
        }
    }

    /// Dispatch a stream whose request is complete; only a started handler counts as idle-budget progress,
    /// so malformed or empty requests cannot keep a connection alive.
    // local
    // !caps: (!io !actors !e !try)
    fn gs_dispatch(st: GsConn, sid: i64, s: GsStream) -> GsConn {
        if al_truthy(gs_expired_p(s, net::acr_monotonic_ns())) {
            gs_expire(st, sid, s)
        } else {
            gs_dispatch_body(st, sid, gsstream_with_chunks(s, None), bytes_concat(reverse(gsstream_chunks(s))))
        }
    }

    /// Connection-specific header names forbidden in HTTP/2 (RFC 9113 Section 8.2.2).
    // local
    fn conn_specific_p(k: String) -> bool {
        (
            (k == "connection") ||
            (
                (k == "keep-alive") ||
                ((k == "proxy-connection") || ((k == "transfer-encoding") || (k == "upgrade")))
            )
        )
    }

    /// True when a header value holds no NUL, CR or LF byte.
    // local
    fn hv_ok_loop(v: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else if al_truthy({
            let c = al_at(v, i);
            ((c == 0) || ((c == 10) || (c == 13)))
        }) {
            None
        } else {
            hv_ok_loop(v, al_wrap((i + 1)), n)
        }
    }

    /// True for ASCII SP or HTAB.
    // local
    fn ws_byte_p(c: i64) -> bool {
        ((c == 32) || (c == 9))
    }

    /// RFC 9113 Section 8.2.1 field value check: no NUL, CR or LF anywhere and no leading or trailing
    /// SP or HTAB.
    // local
    fn hv_ok(v: String) -> bool {
        let n = v.len();
        if al_truthy(hv_ok_loop(v, 0, n)) {
            (
                (n == 0) ||
                (!(al_truthy(ws_byte_p(al_at(v, 0))) || al_truthy(ws_byte_p(al_at(v, al_wrap((n - 1)))))))
            )
        } else {
            None
        }
    }

    /// True when a header name holds no uppercase, control, space, DEL, non-ASCII or colon byte.
    // local
    fn hn_ok_loop(k: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else if al_truthy({
            let c = al_at(k, i);
            ((c <= 32) || ((c >= 127) || (((c >= 65) && (c <= 90)) || (c == 58))))
        }) {
            None
        } else {
            hn_ok_loop(k, al_wrap((i + 1)), n)
        }
    }

    /// A failed header validation result carrying detail d.
    // local
    fn make_gsreqhdrs_err(ps: HashMap<String, String>, hs: HashMap<String, String>, d: String) -> GsReqHdrs {
        make_gsreqhdrs(d, ps, hs)
    }

    /// Join each field once, in wire order, keeping cookies' distinct HTTP/2 separator.
    // local
    fn gs_join_hdrs(frags: HashMap<String, Vec<String>>, ks: Vec<String>, out: HashMap<String, String>) -> HashMap<String, String> {
        if ks.is_none() {
            out
        } else {
            let k = head(ks);
            let parts = frags.get(k);
            gs_join_hdrs(frags, tail(ks), map_put(out, k, bytes_concat(reverse(parts))))
        }
    }

    /// Validate decoded fields in wire order; hold duplicates as fragments until the entire list is valid.
    // local
    fn gs_parse_hdrs(pairs: Vec<(String, String)>, trailers_p: bool, seen_reg: bool, r: GsReqHdrs, frags: HashMap<String, Vec<String>>) -> GsReqHdrs {
        if pairs.is_none() {
            gsreqhdrs_with_headers(
                r,
                if al_truthy(trailers_p) {
                    HashMap::new()
                } else {
                    gs_join_hdrs(frags, map_keys(frags), HashMap::new())
                }
            )
        } else {
            let k = head(head(pairs));
            let v = tail(head(pairs));
            let ps = gsreqhdrs_pseudo(r);
            let hs = gsreqhdrs_headers(r);
            if (k.len() == 0) {
                make_gsreqhdrs_err(ps, hs, "empty header name")
            } else if (!al_truthy(hv_ok(v))) {
                make_gsreqhdrs_err(ps, hs, "invalid header value")
            } else if (al_at(k, 0) == 58) {
                if al_truthy(trailers_p) {
                    make_gsreqhdrs_err(ps, hs, "pseudo-header in trailers")
                } else if al_truthy(seen_reg) {
                    make_gsreqhdrs_err(ps, hs, "pseudo-header after regular header")
                } else if (!((k == ":method") || (k == ":scheme") || (k == ":path") || (k == ":authority"))) {
                    make_gsreqhdrs_err(ps, hs, concat("unknown pseudo-header ", k))
                } else if ps.contains_key(k) {
                    make_gsreqhdrs_err(ps, hs, concat("duplicate pseudo-header ", k))
                } else {
                    gs_parse_hdrs(tail(pairs), trailers_p, None, gsreqhdrs_with_pseudo(r, map_put(ps, k, v)), frags)
                }
            } else if (!(al_truthy(hn_ok_loop(k, 0, k.len())))) {
                make_gsreqhdrs_err(ps, hs, "invalid header name")
            } else if al_truthy(conn_specific_p(k)) {
                make_gsreqhdrs_err(ps, hs, concat("connection-specific header ", k))
            } else if ((k == "te") && (!(v == "trailers"))) {
                make_gsreqhdrs_err(ps, hs, "te other than trailers")
            } else {
                let prev = al_map_get_or(frags, k, None);
                let parts = if prev.is_none() {
                    vec![v]
                } else {
                    cons(v, cons((if (k == "cookie") { "; " } else { ", " }), prev))
                };
                gs_parse_hdrs(tail(pairs), trailers_p, true, r, (if al_truthy(trailers_p) { frags } else { map_put(frags, k, parts) }))
            }
        }
    }

    /// Check required request pseudo-headers after parsing (RFC 9113 Section 8.3.1).
    // local
    fn gs_req_hdrs(pairs: Vec<(String, String)>) -> GsReqHdrs {
        let r = gs_parse_hdrs(pairs, None, None, make_gsreqhdrs("", HashMap::new(), HashMap::new()), HashMap::new());
        let ps = gsreqhdrs_pseudo(r);
        if (!(gsreqhdrs_err(r) == "")) {
            r
        } else if (!(ps.contains_key(":method") && ps.contains_key(":scheme") && ps.contains_key(":path"))) {
            gsreqhdrs_with_err(r, "missing required pseudo-header")
        } else if ((ps.get(":method").len() == 0) ||
            (ps.get(":scheme").len() == 0) ||
            (ps.get(":path").len() == 0)) {
            gsreqhdrs_with_err(r, "empty required pseudo-header")
        } else {
            r
        }
    }

    /// Open a validated new stream: answer HTTP and gRPC protocol errors at once, otherwise record it
    /// (dispatching immediately when the HEADERS already ended the stream).
    // local
    // !caps: (!io !actors !e !try)
    fn gs_open_stream(st: GsConn, sid: i64, pairs: Vec<(String, String)>, es: bool, at_ns: i64) -> GsConn {
        let r = gs_req_hdrs(pairs);
        let ps = gsreqhdrs_pseudo(r);
        let hs = gsreqhdrs_headers(r);
        let path = al_map_get_or(ps, ":path", "");
        let tmo_s = al_map_get_or(hs, "grpc-timeout", "");
        let enc = al_map_get_or(hs, "grpc-encoding", "identity");
        if (!(gsreqhdrs_err(r) == "")) {
            gs_push(st, h2::acr_h2_frame_rst_stream(sid, 1))
        } else if (!(ps.get(":method") == "POST")) {
            gs_reject_http(st, sid, es, 405)
        } else if (!(al_truthy(grpc_content_type_p(al_map_get_or(hs, "content-type", ""))))) {
            gs_reject_http(st, sid, es, 415)
        } else if (!(al_map_get_or(hs, "te", "") == "trailers")) {
            gs_reject(st, sid, es, 13, "te: trailers required")
        } else if (!(enc == "identity")) {
            gs_reject(st, sid, es, 12, concat("unsupported grpc-encoding ", enc))
        } else if (hs.contains_key("grpc-timeout") && (grpc_parse_timeout(tmo_s) < 0)) {
            gs_reject(st, sid, es, 13, "malformed grpc-timeout")
        } else if (!gsconn_routes_paths(st).contains_key(path)) {
            gs_reject(st, sid, es, 12, concat("unknown method ", path))
        } else {
            let s = make_gsstream(
                path,
                hs,
                None,
                0,
                gs_stream_window(),
                0,
                es,
                None,
                gsconn_peer_init_win(st),
                None,
                None,
                0,
                0,
                None,
                None,
                None,
                gs_deadline(st, hs, at_ns),
                at_ns
            );
            let st1 = gs_put(st, sid, s);
            if al_truthy(gs_expired_p(s, net::acr_monotonic_ns())) {
                gs_expire(st1, sid, s)
            } else if al_truthy(es) {
                gs_dispatch(st1, sid, s)
            } else {
                st1
            }
        }
    }

    /// Skip a length-prefixed HPACK literal without decoding its string bytes.
    // local
    fn gs_hpack_skip_str(block: String, pos: i64) -> i64 {
        let __xar_m = h2::acr_h2_hpack_int_decode(block, pos, 7);
        if false {
            -1
        } else if false {
            if (size > al_wrap((block.len() - start))) {
                -1
            } else {
                al_wrap((start + size))
            }
        } else {
            None
        }
    }

    /// Locate the end of a literal field; indexed fields and size updates end at the prefix integer.
    // local
    fn gs_hpack_field_end(block: String, pos: i64, prefix: i64) -> i64 {
        let __xar_m = h2::acr_h2_hpack_int_decode(block, pos, prefix);
        if false {
            -1
        } else if false {
            if ((prefix == 7) || (prefix == 5)) {
                next
            } else {
                let val = (if (idx == 0) { gs_hpack_skip_str(block, next) } else { next });
                if (val < 0) {
                    -1
                } else {
                    gs_hpack_skip_str(block, val)
                }
            }
        } else {
            None
        }
    }

    /// Decode one representation at a time, charging RFC 7541 field sizes and bounding leading dynamic
    /// table size updates before retaining any pair. On overflow close the connection.
    // local
    fn gs_hpack_decode(ctx: h2::Hpackctx, block: String, pos: i64, size: i64, count: i64, upds: i64, acc: Vec<(String, String)>) -> h2::Hpackdecoderes {
        if (pos == block.len()) {
            h2::hpackok(reverse(acc), ctx)
        } else {
            let b = al_at(block, pos);
            let prefix = (if (b >= 128) { 7 } else { (if (b >= 64) { 6 } else { (if (b >= 32) { 5 } else { 4 }) }) });
            let next = gs_hpack_field_end(block, pos, prefix);
            if (next < 0) {
                h2::hpackerr("truncated HPACK representation")
            } else if ((prefix == 5) && (count > 0)) {
                h2::hpackerr("HPACK size update after header field")
            } else if ((prefix == 5) && (upds >= 32)) {
                h2::hpackerr("too many HPACK dynamic table size updates")
            } else if ((!(prefix == 5)) && (count >= 128)) {
                h2::hpackerr("too many decoded header fields")
            } else {
                let __xar_m = h2::acr_h2_hpack_decode(
        ctx,
        (&block[pos..next] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    );
                if false {
                    h2::hpackerr(detail)
                } else if false {
                    if fields.is_none() {
                        gs_hpack_decode(ctx1, block, next, size, count, al_wrap((upds + 1)), acc)
                    } else {
                        let p = head(fields);
                        let total = al_wrap((size + al_wrap((32 + al_wrap((head(p).len() + tail(p).len()))))));
                        if (total > 65536) {
                            h2::hpackerr("decoded header list exceeds 64 KiB")
                        } else {
                            gs_hpack_decode(ctx1, block, next, total, al_wrap((count + 1)), upds, cons(p, acc))
                        }
                    }
                } else {
                    None
                }
            }
        }
    }

    /// Decode before admitting the stream, since all header blocks share a dynamic table.
    // local
    // !caps: (!io !actors !e !try)
    fn gs_finish_headers(st: GsConn, sid: i64, block: String, es: bool, at_ns: i64) -> Option<GsConn> {
        let __xar_m = gs_hpack_decode(gsconn_dec(st), block, 0, 0, 0, 0, None);
        if false {
            gs_fatal(st, 9, detail)
        } else if false {
            let st1 = gsconn_with_dec(st, dec1);
            let ss = gsconn_streams(st1);
            if ss.contains_key(sid) {
                let s = ss.get(sid);
                if al_truthy(gsstream_remote_closed(s)) {
                    gs_reset(st1, sid, 5)
                } else if (!al_truthy(es)) {
                    gs_reset(st1, sid, 1)
                } else if (!(gsreqhdrs_err(gs_parse_hdrs(pairs, true, None, make_gsreqhdrs("", HashMap::new(), HashMap::new()), HashMap::new())) == "")) {
                    gs_reset(st1, sid, 1)
                } else {
                    let s1 = gsstream_with_remote_closed(s, true);
                    gs_dispatch(gs_put(st1, sid, s1), sid, s1)
                }
            } else if ((sid & 1) == 0) {
                gs_fatal(st1, 1, "even stream id from client")
            } else if (sid <= gsconn_last_sid(st1)) {
                gs_push(st1, h2::acr_h2_frame_rst_stream(sid, 5))
            } else {
                let st2 = gsconn_with_last_sid(st1, sid);
                if al_truthy(gsconn_goaway_in(st2)) {
                    gs_push(st2, h2::acr_h2_frame_rst_stream(sid, 7))
                } else if ((gsconn_streams(st2).len() >= grpcserveropts_max_streams(gsconn_opts(st2))) ||
                    (gsconn_watchers(st2).len() >= grpcserveropts_max_streams(gsconn_opts(st2)))) {
                    gs_push(st2, h2::acr_h2_frame_rst_stream(sid, 7))
                } else {
                    gs_open_stream(st2, sid, pairs, es, at_ns)
                }
            }
        } else {
            None
        }
    }

    /// Strip PADDED and PRIORITY fields from a validated HEADERS payload.
    // local
    fn strip_headers(flags: i64, payload: String) -> String {
        let padded = (!((flags & 8) == 0));
        let prio = (!((flags & 32) == 0));
        let pad = (if al_truthy(padded) { al_at(payload, 0) } else { 0 });
        let start = al_wrap(((if al_truthy(padded) { 1 } else { 0 }) + (if al_truthy(prio) { 5 } else { 0 })));
        (&payload[start..al_wrap((payload.len() - pad))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }

    /// Strip PADDED bytes from a validated DATA payload.
    // local
    fn strip_data(flags: i64, payload: String) -> String {
        if ((flags & 8) == 0) {
            payload
        } else {
            (&payload[1..al_wrap((payload.len() - al_at(payload, 0)))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Handle HEADERS: start a CONTINUATION sequence or finish the block now.
    // local
    // !caps: (!io !actors !e !try)
    fn gs_on_headers(st: GsConn, frame: h2::H2frame, at_ns: i64) -> Option<GsConn> {
        let flags = h2::h2frame_flags(frame);
        let sid = h2::h2frame_stream_id(frame);
        let es = (!((flags & 1) == 0));
        let block = strip_headers(flags, h2::h2frame_payload(frame));
        if ((flags & 4) == 0) {
            gsconn_with_cont_at(
                gsconn_with_cont_es(gsconn_with_cont_chunks(gsconn_with_cont_sid(st, sid), vec![block]), es),
                at_ns
            )
        } else {
            gs_finish_headers(st, sid, block, es, at_ns)
        }
    }

    /// Sum of fragment lengths.
    // local
    fn chunks_len(xs: Vec<String>, acc: i64) -> i64 {
        if xs.is_none() {
            acc
        } else {
            chunks_len(tail(xs), al_wrap((acc + head(xs).len())))
        }
    }

    /// Handle a frame while a header block is open: only CONTINUATION on the same stream is legal, and
    /// blocks over 64 frames or 256 KiB are refused (ENHANCE_YOUR_CALM).
    // local
    // !caps: (!io !actors !e !try)
    fn gs_on_continuation(st: GsConn, frame: h2::H2frame) -> Option<GsConn> {
        let sid = gsconn_cont_sid(st);
        if ((!(h2::h2frame_ftype(frame) == 9)) || (!(h2::h2frame_stream_id(frame) == sid))) {
            gs_fatal(st, 1, "expected CONTINUATION")
        } else {
            let chunks = cons(h2::h2frame_payload(frame), gsconn_cont_chunks(st));
            if ((chunks.len() > 64) || (chunks_len(chunks, 0) > 262144)) {
                gs_fatal(st, 11, "header block too large")
            } else if ((h2::h2frame_flags(frame) & 4) == 0) {
                gsconn_with_cont_chunks(st, chunks)
            } else {
                let es = gsconn_cont_es(st);
                gs_finish_headers(gsconn_with_cont_es(gsconn_with_cont_chunks(gsconn_with_cont_sid(st, 0), None), None), sid, bytes_concat(reverse(chunks)), es, gsconn_cont_at(st))
            }
        }
    }

    /// Credit the connection receive window once a quarter of it has been consumed.
    // local
    // !caps: !e
    fn gs_credit_conn(st: GsConn, n: i64) -> GsConn {
        let un = al_wrap((gsconn_conn_unacked(st) + n));
        if (un >= al_wrap(al_div(gs_conn_window(), 4))) {
            gs_push(gsconn_with_conn_unacked(gsconn_with_conn_recv_win(st, al_wrap((gsconn_conn_recv_win(st) + un))), 0), h2::acr_h2_frame_window_update(0, un))
        } else {
            gsconn_with_conn_unacked(st, un)
        }
    }

    /// Request body bytes that count as one unit of idle-budget progress, so a 1-byte trickle cannot
    /// keep an otherwise idle connection alive.
    // local
    fn gs_rx_unit() -> i64 {
        16384
    }

    /// Record one progress event (first SETTINGS, handler start or finish, response DATA, request body).
    // local
    // !caps: !e
    fn gs_bump(st: GsConn) -> GsConn {
        gsconn_with_activity(st, al_wrap((gsconn_activity(st) + 1)))
    }

    /// Count accepted request body bytes, recording progress once per gs-rx-unit bytes.
    // local
    // !caps: !e
    fn gs_rx_credit(st: GsConn, n: i64) -> GsConn {
        let total = al_wrap((gsconn_rx_progress(st) + n));
        if (total >= gs_rx_unit()) {
            gs_bump(gsconn_with_rx_progress(st, 0))
        } else {
            gsconn_with_rx_progress(st, total)
        }
    }

    /// Handle DATA: enforce connection and stream receive windows, the request size bound and stream
    /// state, buffer the body, return window credit, and dispatch on END_STREAM.
    // local
    // !caps: (!io !actors !e !try)
    fn gs_on_data(st: GsConn, frame: h2::H2frame, at_ns: i64) -> Option<GsConn> {
        let sid = h2::h2frame_stream_id(frame);
        let flags = h2::h2frame_flags(frame);
        let payload = h2::h2frame_payload(frame);
        let n = payload.len();
        let es = (!((flags & 1) == 0));
        let cwin = al_wrap((gsconn_conn_recv_win(st) - n));
        if (cwin < 0) {
            gs_fatal(st, 3, "connection receive window exceeded")
        } else {
            let st0 = gs_credit_conn(gsconn_with_conn_recv_win(st, cwin), n);
            let ss = gsconn_streams(st0);
            if ((!ss.contains_key(sid)) && al_truthy(gs_idle_sid_p(st0, sid))) {
                gs_fatal(st0, 1, "DATA on idle stream")
            } else if (!ss.contains_key(sid)) {
                st0
            } else if al_truthy(gsstream_remote_closed(ss.get(sid))) {
                gs_reset(st0, sid, 5)
            } else if (al_wrap((gsstream_recv_win(ss.get(sid)) - n)) < 0) {
                gs_reset(st0, sid, 3)
            } else {
                let s = ss.get(sid);
                let data = strip_data(flags, payload);
                let total = al_wrap((gsstream_recv_bytes(s) + data.len()));
                if (total > al_wrap((grpcserveropts_max_recv(gsconn_opts(st0)) + 5))) {
                    gs_reject(st0, sid, es, 8, "request exceeds max receive message size")
                } else {
                    let un = al_wrap((gsstream_unacked(s) + n));
                    let credit = ((!al_truthy(es)) && (un >= al_wrap(al_div(gs_stream_window(), 4))));
                    let s1 = make_gsstream(
                        gsstream_path(s),
                        gsstream_headers(s),
                        (if (data.len() > 0) { cons(data, gsstream_chunks(s)) } else { gsstream_chunks(s) }),
                        total,
                        al_wrap((al_wrap((gsstream_recv_win(s) - n)) + (if al_truthy(credit) { un } else { 0 }))),
                        (if al_truthy(credit) { 0 } else { un }),
                        es,
                        gsstream_watcher(s),
                        gsstream_send_win(s),
                        gsstream_resp_started(s),
                        gsstream_out(s),
                        gsstream_out_off(s),
                        gsstream_out_bytes(s),
                        gsstream_trailers(s),
                        gsstream_finished(s),
                        gsstream_waiter(s),
                        gsstream_deadline(s),
                        (if (data.len() > 0) { at_ns } else { gsstream_rx_at(s) })
                    );
                    let st1 = gs_put(gs_rx_credit((if al_truthy(credit) { gs_push(st0, h2::acr_h2_frame_window_update(sid, un)) } else { st0 }), data.len()), sid, s1);
                    if al_truthy(es) {
                        gs_dispatch(st1, sid, s1)
                    } else {
                        st1
                    }
                }
            }
        }
    }

    /// Add delta to every stream send window, reporting whether any exceeds 2^31 - 1.
    // local
    fn gs_adjust_wins(ss: HashMap<i64, GsStream>, ks: Vec<i64>, delta: i64, over: bool) -> (HashMap<i64, GsStream>, bool) {
        if ks.is_none() {
            cons(ss, over)
        } else {
            let s = ss.get(head(ks));
            let nw = al_wrap((gsstream_send_win(s) + delta));
            gs_adjust_wins(map_put(ss, head(ks), gsstream_with_send_win(s, nw)), tail(ks), delta, (if al_truthy(over) { over } else { (nw > 2147483647) }))
        }
    }

    /// Apply SETTINGS entries from off (RFC 9113 Section 6.5.2), returning the first error code or 0.
    // local
    // !caps: !e
    fn gs_settings_loop(st: GsConn, p: String, off: i64) -> GsSet {
        if (off >= p.len()) {
            make_gsset(0, st)
        } else {
            let id = rd_u16(p, off);
            let v = rd_u32(p, al_wrap((off + 2)));
            let next = al_wrap((off + 6));
            if (id == 1) {
                gs_settings_loop(gsconn_with_enc(st, h2::acr_h2_hpack_set_proto_max(gsconn_enc(st), v)), p, next)
            } else if ((id == 2) && (v > 1)) {
                make_gsset(1, st)
            } else if (id == 4) {
                if (v > 2147483647) {
                    make_gsset(3, st)
                } else {
                    let delta = al_wrap((v - gsconn_peer_init_win(st)));
                    let ss = gsconn_streams(st);
                    let adj = gs_adjust_wins(ss, map_keys(ss), delta, None);
                    if al_truthy(tail(adj)) {
                        make_gsset(3, st)
                    } else {
                        gs_settings_loop(gsconn_with_peer_init_win(gsconn_with_streams(st, head(adj)), v), p, next)
                    }
                }
            } else if (id == 5) {
                if ((v < 16384) || (v > 16777215)) {
                    make_gsset(1, st)
                } else {
                    gs_settings_loop(gsconn_with_peer_max_frame(st, v), p, next)
                }
            } else {
                gs_settings_loop(st, p, next)
            }
        }
    }

    /// True for a stream ID that is still idle: every even ID (the server never pushes) and every odd ID
    /// above the highest one the client opened (RFC 9113 Sections 5.1 and 5.1.1).
    // local
    // !caps: !e
    fn gs_idle_sid_p(st: GsConn, sid: i64) -> bool {
        (((sid & 1) == 0) || (sid > gsconn_last_sid(st)))
    }

    /// Handle WINDOW_UPDATE for the connection or one stream, then send any DATA it unblocked.
    // local
    // !caps: (!io !actors !try !e)
    fn gs_on_window_update(st: GsConn, sid: i64, inc: i64) -> Option<GsConn> {
        let ss = gsconn_streams(st);
        if ((inc == 0) && (sid == 0)) {
            gs_fatal(st, 1, "zero connection WINDOW_UPDATE")
        } else if ((inc == 0) && (!ss.contains_key(sid)) && al_truthy(gs_idle_sid_p(st, sid))) {
            gs_fatal(st, 1, "WINDOW_UPDATE on idle stream")
        } else if (inc == 0) {
            gs_reset(st, sid, 1)
        } else if (sid == 0) {
            let nw = al_wrap((gsconn_conn_send_win(st) + inc));
            if (nw > 2147483647) {
                gs_fatal(st, 3, "connection window overflow")
            } else {
                gs_drain(gsconn_with_conn_send_win(st, nw))
            }
        } else if ss.contains_key(sid) {
            let nw = al_wrap((gsstream_send_win(ss.get(sid)) + inc));
            if (nw > 2147483647) {
                gs_reset(st, sid, 3)
            } else {
                gs_drain(gs_put(st, sid, gsstream_with_send_win(ss.get(sid), nw)))
            }
        } else if al_truthy(gs_idle_sid_p(st, sid)) {
            gs_fatal(st, 1, "WINDOW_UPDATE on idle stream")
        } else {
            st
        }
    }

    /// Dispatch one validated frame by type; nil means the connection was torn down.
    // local
    // !caps: (!io !actors !e !try)
    fn gs_on_frame(st: GsConn, frame: h2::H2frame, at_ns: i64) -> Option<GsConn> {
        let ftype = h2::h2frame_ftype(frame);
        let flags = h2::h2frame_flags(frame);
        let sid = h2::h2frame_stream_id(frame);
        let payload = h2::h2frame_payload(frame);
        if (!(gsconn_cont_sid(st) == 0)) {
            gs_on_continuation(st, frame)
        } else if ((!al_truthy(gsconn_got_settings(st))) && (!((ftype == 4) && ((flags & 1) == 0)))) {
            gs_fatal(st, 1, "first frame must be SETTINGS")
        } else if (ftype == 0) {
            gs_on_data(st, frame, at_ns)
        } else if (ftype == 1) {
            gs_on_headers(st, frame, at_ns)
        } else if (ftype == 3) {
            if ((!gsconn_streams(st).contains_key(sid)) && al_truthy(gs_idle_sid_p(st, sid))) {
                gs_fatal(st, 1, "RST_STREAM on idle stream")
            } else {
                gs_drop(st, sid)
            }
        } else if (ftype == 4) {
            if (!((flags & 1) == 0)) {
                st
            } else {
                let r = gs_settings_loop(if al_truthy(gsconn_got_settings(st)) {
                    st
                } else {
                    gs_bump(gsconn_with_got_settings(st, true))
                }, payload, 0);
                if (gsset_err(r) == 0) {
                    gs_drain(gs_push(gsset_st(r), h2::acr_h2_frame_settings_ack()))
                } else {
                    gs_fatal(st, gsset_err(r), "invalid SETTINGS")
                }
            }
        } else if (ftype == 5) {
            gs_fatal(st, 1, "PUSH_PROMISE from client")
        } else if (ftype == 6) {
            if ((flags & 1) == 0) {
                gs_push(st, h2::acr_h2_frame_ping(payload, true))
            } else {
                st
            }
        } else if (ftype == 7) {
            gsconn_with_goaway_in(st, true)
        } else if (ftype == 8) {
            gs_on_window_update(st, sid, (rd_u32(payload, 0) & 2147483647))
        } else if (ftype == 9) {
            gs_fatal(st, 1, "unexpected CONTINUATION")
        } else {
            st
        }
    }

    /// Cancel every live handler watcher and release every waiting emit.
    // local
    // !caps: (!actors !e)
    fn gs_cancel_all(st: GsConn, ks: Vec<i64>) -> bool {
        if ks.is_none() {
            true
        } else {
            gs_drop(st, head(ks));
            gs_cancel_all(st, tail(ks))
        }
    }

    /// Socket writes are split into chunks of this size so the write budget bounds progress, not volume.
    // local
    fn gs_write_chunk() -> i64 {
        262144
    }

    /// Connection write budget per chunk once SETTINGS arrived: a peer that accepts no bytes for 10 s is
    /// dead. It never depends on any stream's RPC deadline; expired RPCs are ended per stream instead.
    // local
    fn gs_write_ms() -> i64 {
        10000
    }

    /// Write data from off in gs-write-chunk pieces, each under its own ms budget.
    // local
    // !caps: (!io !actors !try)
    fn gs_write_loop(tr: h2::H2transport, data: String, off: i64, ms: i64) -> bool {
        if (off >= data.len()) {
            true
        } else {
            let end = imin(data.len(), al_wrap((off + gs_write_chunk())));
            if al_truthy(tr_write_all(tr, (&data[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), ms)) {
                gs_write_loop(tr, data, end, ms)
            } else {
                None
            }
        }
    }

    /// Flush the output buffer under budget ms (at least 1).
    // local
    // !caps: (!io !actors !try !e)
    fn gs_write_out_ms(st: GsConn, ms: i64) -> bool {
        let wb = gsconn_wbuf(st);
        if wb.is_none() {
            true
        } else {
            gs_write_loop(gsconn_tr(st), bytes_concat(reverse(wb)), 0, (if (ms < 1) { 1 } else { ms }))
        }
    }

    /// Flush the output buffer: bounded by the preface deadline until SETTINGS arrived, then by the
    /// per-chunk connection write budget.
    // local
    // !caps: (!io !actors !try !e)
    fn gs_write_out(st: GsConn) -> bool {
        gs_write_out_ms(st, if al_truthy(gsconn_got_settings(st)) {
            gs_write_ms()
        } else {
            ms_until(gsconn_preface_until(st), net::acr_monotonic_ns())
        })
    }

    /// Tear the connection down: cancel handlers and close the transport exactly once.
    // local
    // !caps: (!io !actors !try !e)
    fn gs_shutdown(st: GsConn) -> bool {
        gs_cancel_all(st, map_keys(gsconn_streams(st)));
        tr_close(gsconn_tr(st))
    }

    /// Connection error: queue GOAWAY with code and detail, write it (1 s budget: the peer may be the
    /// reason the connection is going away), and tear down (always nil).
    // local
    // !caps: (!io !actors !try !e)
    fn gs_fatal(st: GsConn, code: i64, detail: String) -> Option<GsConn> {
        let st1 = gs_push(st, h2::acr_h2_frame_goaway(gsconn_last_sid(st), code, detail));
        gs_write_out_ms(st1, 1000);
        gs_shutdown(st1);
        None
    }

    /// Idle budget of a connection in nanoseconds.
    // local
    // !caps: !e
    fn gs_idle_ns(st: GsConn) -> i64 {
        al_wrap((grpcserveropts_idle_ms(gsconn_opts(st)) * 1000000))
    }

    /// True for a stream still waiting for its request (no END_STREAM yet, so no handler).
    // local
    fn gs_awaiting_p(s: GsStream) -> bool {
        ((!al_truthy(gsstream_remote_closed(s))) && gsstream_watcher(s).is_none())
    }

    /// True for an incomplete request that received no bytes for the idle budget.
    // local
    fn gs_stalled_p(s: GsStream, now: i64, idle_ns: i64) -> bool {
        if al_truthy(gs_awaiting_p(s)) {
            (al_wrap((gsstream_rx_at(s) + idle_ns)) <= now)
        } else {
            None
        }
    }

    /// Expire all due RPCs and cancel stalled requests before processing another frame or handler output.
    // local
    // !caps: (!actors !e)
    fn gs_expire_due(st: GsConn, keys: Vec<i64>, now: i64) -> GsConn {
        if keys.is_none() {
            st
        } else {
            let sid = head(keys);
            let s = gsconn_streams(st).get(sid);
            gs_expire_due((if al_truthy(gs_expired_p(s, now)) { gs_expire(st, sid, s) } else { (if al_truthy(gs_stalled_p(s, now, gs_idle_ns(st))) { gs_reject(st, sid, None, 1, "request idle timeout") } else { st }) }), tail(keys), now)
        }
    }

    /// Recheck expiry after a blocking receive, before accepting new work for any stream.
    // local
    // !caps: (!io !actors !e)
    fn gs_check_deadlines(st: GsConn) -> GsConn {
        gs_expire_due(st, map_keys(gsconn_streams(st)), net::acr_monotonic_ns())
    }

    /// Bound the next blocking operation by the earliest RPC deadline or stalled-request cutoff.
    // local
    fn gs_next_deadline(streams: HashMap<i64, GsStream>, keys: Vec<i64>, until: i64, idle_ns: i64) -> i64 {
        if keys.is_none() {
            until
        } else {
            let s = streams.get(head(keys));
            let d = gsstream_deadline(s);
            let u1 = (if (d > 0) { imin(until, d) } else { until });
            let u2 = if al_truthy(gs_awaiting_p(s)) {
                imin(u1, al_wrap((gsstream_rx_at(s) + idle_ns)))
            } else {
                u1
            };
            gs_next_deadline(streams, tail(keys), u2, idle_ns)
        }
    }

    /// True when some stream's handler is still running: the connection then never counts as idle.
    // local
    fn gs_busy_p(streams: HashMap<i64, GsStream>, keys: Vec<i64>) -> bool {
        if keys.is_none() {
            None
        } else if al_truthy({
            let s = streams.get(head(keys));
            ((!gsstream_watcher(s).is_none()) && (!al_truthy(gsstream_finished(s))))
        }) {
            true
        } else {
            gs_busy_p(streams, tail(keys))
        }
    }

    /// Retract a timed-out emit, leaving a later emit's waiter untouched.
    // local
    // !caps: (!actors !e)
    fn gs_cancel_emit(st: GsConn, sid: i64, token: i64) -> GsConn {
        let s = al_map_get_or(gsconn_streams(st), sid, None);
        if s.is_none() {
            st
        } else {
            let w = gsstream_waiter(s);
            if ((!w.is_none()) && (tail(w) == token)) {
                gs_reset(st, sid, 8)
            } else {
                st
            }
        }
    }

    /// Forget a handler watcher that exited, freeing its in-flight handler slot.
    // local
    // !caps: !e
    fn gs_watcher_down(st: GsConn, w: Pid<GsWatchMsg>) -> GsConn {
        gsconn_with_watchers(st, map_del(gsconn_watchers(st), w))
    }

    /// Handle protocol input, actor exits and timers while the coordinator owns the transport. seen is
    /// the activity count at the last progress mark. A connection with no running handler whose
    /// progress-at is older than the idle budget is closed cleanly with GOAWAY(NO_ERROR), whatever
    /// half-open streams, PINGs or other control frames it carries. A header block left unfinished
    /// (CONTINUATION pending) for 2 s is a connection error, GOAWAY(PROTOCOL_ERROR), busy or not.
    // local
    // !caps: (!io !actors !e !try)
    fn gs_loop(st: GsConn, reader: Pid<GsReadAck>, seen: i64) -> Symbol {
        let now = net::acr_monotonic_ns();
        let init = (!al_truthy(gsconn_got_settings(st)));
        let in_cont = (!(gsconn_cont_sid(st) == 0));
        let cont_until = (if al_truthy(in_cont) { al_wrap((gsconn_cont_at(st) + 2000000000)) } else { 0 });
        let s0 = gs_drain(gs_expire_due(st, map_keys(gsconn_streams(st)), now));
        let busy = gs_busy_p(gsconn_streams(s0), map_keys(gsconn_streams(s0)));
        let s = if (al_truthy(busy) || (!(gsconn_activity(s0) == seen))) {
            gsconn_with_progress_at(s0, now)
        } else {
            s0
        };
        let ss = gsconn_streams(s);
        let idle_ns = gs_idle_ns(s);
        let idle_at = al_wrap((gsconn_progress_at(s) + idle_ns));
        let base_until = (if al_truthy(init) { gsconn_preface_until(s) } else { idle_at });
        let until = if al_truthy(gs_sendable_p(s, map_keys(ss))) {
            now
        } else {
            gs_next_deadline(ss, map_keys(ss), (if al_truthy(in_cont) { imin(base_until, cont_until) } else { base_until }), idle_ns)
        };
        if (al_truthy(init) && (now >= gsconn_preface_until(s))) {
            gs_shutdown(s);
            sym("preface-timeout")
        } else if (al_truthy(in_cont) && (now >= cont_until)) {
            gs_fatal(s, 1, "header block timeout");
            sym("header-timeout")
        } else if ((!al_truthy(init)) && (!al_truthy(busy)) && (now >= idle_at)) {
            gs_fatal(s, 0, "idle timeout");
            sym("idle-timeout")
        } else if (!al_truthy(gs_write_out(s))) {
            gs_shutdown(s);
            sym("write-failed")
        } else {
            let s1 = gsconn_with_wbuf(s, None);
            let r = {
                let __xar_msg = recv_timeout(ms_until(until, net::acr_monotonic_ns())); // recv-match
                match __xar_msg {
                    None => {
                        s1
                    }
                    Some(__xar_m) => {
                        if matches!(__xar_m, acr_grpc::GsMsg::GsInFrame(..)) {
                            let frame = __xar_m.frame;
                            let at_ns = __xar_m.at_ns;
                            if al_truthy(grpc_send(reader, acr_grpc::GsReadAck::GsReadNext)) {
                                gs_on_frame(gs_check_deadlines(s1), frame, at_ns)
                            } else {
                                gs_shutdown(s1);
                                None
                            }
                        } else if matches!(__xar_m, acr_grpc::GsMsg::GsInEnd(..)) {
                            let code = __xar_m.code;
                            let detail = __xar_m.detail;
                            if (code == 0) {
                                gs_shutdown(s1);
                                None
                            } else {
                                gs_fatal(s1, code, detail)
                            }
                        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                            (|p| (p == reader))(head(tail(__xar_m)))) {
                            let p = head(tail(__xar_m));
                            gs_shutdown(s1);
                            None
                        } else if (is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                            let p = head(tail(__xar_m));
                            gs_watcher_down(s1, p)
                        } else if matches!(__xar_m, acr_grpc::GsMsg::GsEmit(..)) {
                            let sid = __xar_m.sid;
                            let data = __xar_m.data;
                            let reply_to = __xar_m.reply_to;
                            let token = __xar_m.token;
                            gs_on_emit(gs_check_deadlines(s1), sid, data, reply_to, token)
                        } else if matches!(__xar_m, acr_grpc::GsMsg::GsEmitCancel(..)) {
                            let sid = __xar_m.sid;
                            let token = __xar_m.token;
                            gs_cancel_emit(s1, sid, token)
                        } else if matches!(__xar_m, acr_grpc::GsMsg::GsFinish(..)) {
                            let sid = __xar_m.sid;
                            let status = __xar_m.status;
                            let message = __xar_m.message;
                            let payload = __xar_m.payload;
                            let unary = __xar_m.unary;
                            let md = __xar_m.trailers;
                            gs_on_finish(gs_check_deadlines(s1), sid, status, message, payload, unary, md)
                        } else if matches!(__xar_m, acr_grpc::GsMsg::GsStop) {
                            gs_fatal(s1, 0, "server shutdown")
                        } else {
                            None
                        }
                    }
                }
            };
            if r.is_none() {
                sym("closed")
            } else if (al_truthy(gsconn_goaway_in(r)) && (gsconn_streams(r).len() == 0)) {
                gs_write_out_ms(r, 1000);
                gs_shutdown(r);
                sym("goaway")
            } else {
                gs_loop(r, reader, gsconn_activity(s))
            }
        }
    }

    /// Run one server connection: spawn its frame reader, send SETTINGS and the connection window
    /// increment, then enter the coordinator loop.
    // local
    // !caps: (!io !actors !e !try)
    fn gs_conn_run(tr: h2::H2transport, dispatch: GsDispatchOf, paths: HashMap<String, bool>, opts: GrpcServerOpts, peer_cert: String) -> Symbol {
        let me: Pid<GsMsg> = self_();
        let now = net::acr_monotonic_ns();
        let until = al_wrap((now + 2000000000));
        let reader: Pid<GsReadAck> = spawn(
            (|| {
                monitor(me);
                tr_watch(tr);
                gs_reader_preface(tr, "", me)
            }),
            None
        );
        let init = concat(h2::acr_h2_frame_settings(vec![cons(3, grpcserveropts_max_streams(opts)), cons(4, gs_stream_window()), cons(6, 65536)]), h2::acr_h2_frame_window_update(0, al_wrap((gs_conn_window() - 65535))));
        let st = make_gsconn(
            tr,
            h2::acr_h2_hpack_new(4096),
            h2::acr_h2_hpack_new(4096),
            HashMap::new(),
            0,
            0,
            None,
            None,
            gs_conn_window(),
            0,
            65535,
            65535,
            16384,
            None,
            None,
            vec![init],
            dispatch,
            paths,
            opts,
            peer_cert,
            until,
            0,
            now,
            0,
            0,
            HashMap::new()
        );
        monitor(reader);
        gs_loop(st, reader, 0)
    }

    /// Live connections: coordinator pid to its transport (closed by the manager if the coordinator crashes).
    pub type GsConns = HashMap<Pid<GsMsg>, h2::H2transport>;

    /// Server manager state: routes, bounds, live connections, and the count of acceptor loops (the h2c
    /// accept loop or the TLS handshake pool) that have not reported done.
    pub struct GsMgr {
        pub routes_dispatch: GsDispatchOf,
        pub routes_paths: HashMap<String, bool>,
        pub opts: GrpcServerOpts,
        pub conns: GsConns,
        pub loops: i64,
    }

    pub fn make_gsmgr(routes_dispatch: GsDispatchOf, routes_paths: HashMap<String, bool>, opts: GrpcServerOpts, conns: GsConns, loops: i64) -> GsMgr {
        GsMgr { routes_dispatch, routes_paths, opts, conns, loops }
    }

    /// Live connections per server.
    // local
    fn gs_conn_cap() -> i64 {
        256
    }

    /// Ask every connection coordinator to stop.
    // local
    // !caps: (!actors !try)
    fn gs_stop_conns(ks: Vec<Pid<GsMsg>>) -> bool {
        if ks.is_none() {
            true
        } else {
            if al_truthy(grpc_send(head(ks), acr_grpc::GsMsg::GsStop)) {
                None;
            } else {
                sup::exit_actor(head(ks), sym("kill"));
            }
            gs_stop_conns(tail(ks))
        }
    }

    /// Forget a coordinator that went down; one that did not exit normally may not have closed its
    /// transport, so a helper actor closes it (without blocking the manager on an unresponsive transport).
    // local
    // !caps: (!io !actors !try)
    fn gs_conn_down(conns: GsConns, p: Pid<GsMsg>, reason: Symbol) -> GsConns {
        if (!conns.contains_key(p)) {
            conns
        } else {
            let tr = conns.get(p);
            if al_eq(reason, sym("normal")) {
                None;
            } else {
                spawn(
                    (|| {
                        tr_close(tr)
                    }),
                    None
                );
            }
            map_del(conns, p)
        }
    }

    /// Drain after stop: refuse late-accepted transports and wait (bounded by deadline-ns) until every
    /// acceptor loop reported done and every connection is down.
    // local
    // !caps: (!io !actors !try !e)
    fn gs_mgr_drain(m: GsMgr, deadline_ns: i64) -> bool {
        let left = al_wrap(al_div(al_wrap((deadline_ns - net::acr_monotonic_ns())), 1000000));
        let done = ((gsmgr_conns(m).len() == 0) && (gsmgr_loops(m) <= 0));
        if (al_truthy(done) || (left <= 0)) {
            done
        } else {
            let __xar_msg = recv_timeout(left); // recv-match
            match __xar_msg {
                None => {
                    gs_mgr_drain(m, deadline_ns)
                }
                Some(__xar_m) => {
                    if matches!(__xar_m, acr_grpc::GsMgrMsg::GsMgrAccept(..)) {
                        let acceptor = __xar_m.acceptor;
                        let deadline = __xar_m.deadline;
                        grpc_send(acceptor, acr_grpc::GsAcceptAck::GsAcceptAcked(deadline, None));
                        gs_mgr_drain(m, deadline_ns)
                    } else if matches!(__xar_m, acr_grpc::GsMgrMsg::GsMgrAcceptorDone) {
                        gs_mgr_drain(gsmgr_with_loops(m, al_wrap((gsmgr_loops(m) - 1))), deadline_ns)
                    } else if (is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                        let p = head(tail(__xar_m));
                        let reason = head(tail(tail(__xar_m)));
                        gs_mgr_drain(gsmgr_with_conns(m, gs_conn_down(gsmgr_conns(m), p, reason)), deadline_ns)
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Admit one handed-off transport: spawn and monitor its coordinator unless the server is at its
    /// connection cap or the offer already expired; the acceptor closes the transport when not owned.
    // local
    // !caps: (!io !actors !e !try)
    fn gs_mgr_admit(m: GsMgr, tr: h2::H2transport, pc: String, acceptor: Pid<GsAcceptAck>, deadline: i64) -> GsMgr {
        if ((!(net::acr_monotonic_ns() < deadline)) || (gsmgr_conns(m).len() >= gs_conn_cap())) {
            grpc_send(acceptor, acr_grpc::GsAcceptAck::GsAcceptAcked(deadline, None));
            m
        } else {
            let dispatch = gsmgr_routes_dispatch(m);
            let paths = gsmgr_routes_paths(m);
            let opts = gsmgr_opts(m);
            let c: Pid<GsMsg> = spawn(
                (|| {
                    gs_conn_run(tr, dispatch, paths, opts, pc)
                }),
                None
            );
            monitor(c);
            if al_truthy(grpc_send(acceptor, acr_grpc::GsAcceptAck::GsAcceptAcked(deadline, true))) {
                None;
            } else if al_truthy(grpc_send(c, acr_grpc::GsMsg::GsStop)) {
                None;
            } else {
                sup::exit_actor(c, sym("kill"));
            }
            gsmgr_with_conns(m, map_put(gsmgr_conns(m), c, tr))
        }
    }

    /// Manager loop: spawns and monitors one coordinator per accepted transport and stops them all on
    /// GsMgrStop, replying once draining completes.
    // local
    // !caps: (!io !actors !e !try)
    fn gs_mgr_loop(m: GsMgr) -> Symbol {
        let __xar_msg = recv(); // recv-match
        if matches!(__xar_msg, acr_grpc::GsMgrMsg::GsMgrAccept(..)) {
            let tr = __xar_msg.tr;
            let pc = __xar_msg.peer_cert;
            let acceptor = __xar_msg.acceptor;
            let deadline = __xar_msg.deadline;
            gs_mgr_loop(gs_mgr_admit(m, tr, pc, acceptor, deadline))
        } else if matches!(__xar_msg, acr_grpc::GsMgrMsg::GsMgrAcceptorDone) {
            gs_mgr_loop(gsmgr_with_loops(m, al_wrap((gsmgr_loops(m) - 1))))
        } else if (is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) {
            let p = head(tail(__xar_msg));
            let reason = head(tail(tail(__xar_msg)));
            gs_mgr_loop(gsmgr_with_conns(m, gs_conn_down(gsmgr_conns(m), p, reason)))
        } else if matches!(__xar_msg, acr_grpc::GsMgrMsg::GsMgrStop(..)) {
            let reply_to = __xar_msg.reply_to;
            gs_stop_conns(map_keys(gsmgr_conns(m)));
            let ok = gs_mgr_drain(m, al_wrap((net::acr_monotonic_ns() + al_wrap((al_wrap((grpcserveropts_handshake_ms(gsmgr_opts(m)) + 3000)) * 1000000)))));
            grpc_send(reply_to, acr_grpc::GsMgrReply::GsMgrStopped(ok));
            sym("stopped")
        } else {
            None
        }
    }

    /// Most TLS handshakes in flight at once, matching the live-connection cap; sockets accepted beyond
    /// it are closed at once.
    // local
    fn gs_hs_cap() -> i64 {
        256
    }

    /// In-flight TLS handshakes: handshake actor to the accepted socket the loop still owns.
    pub type GsHs = HashMap<Pid<GsAcceptAck>, i64>;

    /// One TLS handshake actor: run the parsed server profile (ALPN h2 enforced) on one accepted socket,
    /// release it from the accept loop, then hand the link to the manager.
    // local
    // !caps: (!io !fs-ro !actors !try)
    fn gs_tls_hs_one(fd: i64, cfg: tls::Tlsservercfg, tmo: i64, mgr: Pid<GsMgrMsg>, lp: Pid<GsPoolMsg>) -> Symbol {
        let link = tls_link(tls::acr_tls_accept_fd_opts(fd, cfg, tmo));
        let me: Pid<GsAcceptAck> = self_();
        grpc_send(lp, acr_grpc::GsPoolMsg::GsHsDone(me));
        if link.is_none() {
            sym("failed")
        } else {
            gs_handoff(mgr, grpctlslink_transport(link), grpctlslink_peer_cert(link));
            sym("accepted")
        }
    }

    /// Forget finished handshakes whose reports already arrived, without blocking. A handshake actor that
    /// died without reporting may still own its socket, which is closed here.
    // local
    // !caps: (!io !actors)
    fn gs_hs_reap(hs: GsHs) -> GsHs {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                hs
            }
            Some(__xar_m) => {
                if matches!(__xar_m, acr_grpc::GsPoolMsg::GsHsDone(..)) {
                    let a = __xar_m.acceptor;
                    gs_hs_reap(map_del(hs, a))
                } else if (is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                    let a = head(tail(__xar_m));
                    if hs.contains_key(a) {
                        net::acr_tcp_close(hs.get(a));
                    }
                    gs_hs_reap(map_del(hs, a))
                } else {
                    None
                }
            }
        }
    }

    /// Close every in-flight handshake socket so a stopping server never waits for slow clients.
    // local
    // !caps: !io
    fn gs_hs_cancel(hs: GsHs, ks: Vec<Pid<GsAcceptAck>>) -> bool {
        if ks.is_none() {
            true
        } else {
            net::acr_tcp_close(hs.get(head(ks)));
            gs_hs_cancel(hs, tail(ks))
        }
    }

    /// Wait (bounded by until) for cancelled handshake actors to report or exit.
    // local
    // !caps: (!io !actors)
    fn gs_hs_drain(hs: GsHs, until: i64) -> bool {
        let left = ms_until(until, net::acr_monotonic_ns());
        if ((hs.len() == 0) || (left == 0)) {
            (hs.len() == 0)
        } else {
            let __xar_msg = recv_timeout(left); // recv-match
            match __xar_msg {
                None => {
                    gs_hs_drain(hs, until)
                }
                Some(__xar_m) => {
                    if matches!(__xar_m, acr_grpc::GsPoolMsg::GsHsDone(..)) {
                        let a = __xar_m.acceptor;
                        gs_hs_drain(map_del(hs, a), until)
                    } else if (is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                        let a = head(tail(__xar_m));
                        gs_hs_drain(map_del(hs, a), until)
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// TLS accept loop: accept raw TCP sockets like h2c and give each its own handshake actor, so silent
    /// or slow clients never delay the next accept. At most gs-hs-cap handshakes run at once (excess
    /// sockets are closed); once the listener closes, in-flight handshake sockets are closed too.
    // local
    // !caps: (!io !fs-ro !actors !try)
    fn gs_tls_accept_loop(lfd: i64, cfg: tls::Tlsservercfg, tmo: i64, mgr: Pid<GsMgrMsg>, hs: GsHs) -> Symbol {
        let fd = net::acr_tcp_accept_opt(lfd, -1);
        let hs1 = gs_hs_reap(hs);
        if (!fd.is_none()) {
            if (hs1.len() >= gs_hs_cap()) {
                net::acr_tcp_close(fd);
                gs_tls_accept_loop(lfd, cfg, tmo, mgr, hs1)
            } else {
                let lp: Pid<GsPoolMsg> = self_();
                let a: Pid<GsAcceptAck> = spawn(
                    (|| {
                        monitor(mgr);
                        gs_tls_hs_one(fd, cfg, tmo, mgr, lp)
                    }),
                    None
                );
                monitor(a);
                gs_tls_accept_loop(lfd, cfg, tmo, mgr, map_put(hs1, a, fd))
            }
        } else if (net::acr_tcp_read_opt(lfd, 0, 0)).is_none() {
            gs_hs_cancel(hs1, map_keys(hs1));
            gs_hs_drain(hs1, al_wrap((net::acr_monotonic_ns() + 2000000000)));
            grpc_send(mgr, acr_grpc::GsMgrMsg::GsMgrAcceptorDone);
            sym("stopped")
        } else {
            {
                let __xar_msg = recv_timeout(20); // recv-match
                match __xar_msg {
                    None => {
                        None;
                    }
                    Some(__xar_m) => {
                                        }
                }
            }
            gs_tls_accept_loop(lfd, cfg, tmo, mgr, hs1)
        }
    }

    /// Transfer a transport only after acknowledged admission. The manager answers every offer (a stale one, past
    /// deadline, with owned nil), so waiting for that answer or its down notice with no racing timeout keeps a single
    /// owner: either a coordinator owns tr, or this acceptor closes it.
    // local
    // !caps: (!io !actors !try)
    fn gs_handoff(mgr: Pid<GsMgrMsg>, tr: h2::H2transport, pc: String) -> bool {
        let deadline = al_wrap((net::acr_monotonic_ns() + 1000000000));
        if (al_truthy(grpc_send(mgr, acr_grpc::GsMgrMsg::GsMgrAccept(tr, pc, self_(), deadline))) &&
            al_truthy({
                let __xar_msg = recv(); // recv-match
                if (matches!(__xar_msg, acr_grpc::GsAcceptAck::GsAcceptAcked(..)) &&
                    (|d, owned| (d == deadline))(__xar_msg.deadline, __xar_msg.owned)) {
                    let d = __xar_msg.deadline;
                    let owned = __xar_msg.owned;
                    owned
                } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
                    (|p| (p == mgr))(head(tail(__xar_msg)))) {
                    let p = head(tail(__xar_msg));
                    None
                } else {
                    None
                }
            })) {
            true
        } else {
            tr_close(tr);
            None
        }
    }

    /// Cleartext h2c accept loop: hand each accepted socket to the manager until the listener closes.
    // local
    // !caps: (!io !actors !try)
    fn gs_tcp_accept_loop(lfd: i64, mgr: Pid<GsMgrMsg>) -> Symbol {
        let fd = net::acr_tcp_accept_opt(lfd, -1);
        if (!fd.is_none()) {
            gs_handoff(mgr, h2::h2tcptransport(fd), "");
            gs_tcp_accept_loop(lfd, mgr)
        } else if (net::acr_tcp_read_opt(lfd, 0, 0)).is_none() {
            grpc_send(mgr, acr_grpc::GsMgrMsg::GsMgrAcceptorDone);
            sym("stopped")
        } else {
            {
                let __xar_msg = recv_timeout(20); // recv-match
                match __xar_msg {
                    None => {
                        None;
                    }
                    Some(__xar_m) => {
                                        }
                }
            }
            gs_tcp_accept_loop(lfd, mgr)
        }
    }

    /// Spawn the server manager actor expecting loops acceptor-loop done reports.
    // local
    // !caps: (!io !actors !e !try)
    fn gs_spawn_mgr(dispatch: GsDispatchOf, paths: HashMap<String, bool>, opts: GrpcServerOpts, loops: i64) -> Pid<GsMgrMsg> {
        spawn(
            (|| {
                gs_mgr_loop(make_gsmgr(dispatch, paths, opts, HashMap::new(), loops))
            }),
            None
        )
    }

    /// Start a cleartext h2c gRPC server dispatching through a statically effect-checked thunk: paths
    /// names every method the server answers (anything else is UNIMPLEMENTED) and dispatch starts the
    /// method at path in its handler actor. Needs no !dyn, whatever capabilities the handlers use.
    // !caps: (!io !actors !e !try)
    pub fn grpc_server_start_dispatch_opts(port: i64, dispatch: GsDispatchOf, paths: HashMap<String, bool>, opts: GrpcServerOpts) -> Option<GrpcServer> {
        let lr = net::acr_tcp_listen_opt(port);
        if lr.is_none() {
            None
        } else {
            let lfd = head(lr);
            let mgr = gs_spawn_mgr(dispatch, paths, gs_norm_opts(opts), 1);
            spawn(
                (|| {
                    monitor(mgr);
                    gs_tcp_accept_loop(lfd, mgr)
                }),
                None
            );
            make_grpcserver(lfd, tail(lr), mgr)
        }
    }

    /// Start a cleartext h2c gRPC server on port (0 picks an ephemeral port) with explicit bounds.
    // !caps: (!io !actors !dyn !try)
    pub fn grpc_server_start_opts(port: i64, routes: GrpcRoutes, opts: GrpcServerOpts) -> Option<GrpcServer> {
        grpc_server_start_dispatch_opts(port, gs_legacy_dispatch(routes), route_paths(routes), opts)
    }

    /// Start a cleartext h2c gRPC server with default bounds.
    // !caps: (!io !actors !dyn !try)
    pub fn grpc_server_start(port: i64, routes: GrpcRoutes) -> Option<GrpcServer> {
        grpc_server_start_opts(port, routes, grpc_default_server_opts())
    }

    /// True for a TLS option value naming a supported key kind and cipher preference.
    // local
    fn tls_opts_ok(key: String, cert_der: String, topts: HashMap<Symbol, String>) -> bool {
        let kk = al_map_get_or(topts, sym("key-kind"), "ed25519");
        let cp = al_map_get_or(topts, sym("cipher-pref"), "");
        (
            (key.len() == 32) &&
            (
                (cert_der.len() > 0) &&
                (
                    ((kk == "ed25519") || (kk == "p256")) &&
                    ((cp == "") || ((cp == "aes128gcm") || (cp == "chacha20")))
                )
            )
        )
    }

    /// Handshake budget: a well-formed 'timeout-ms option (1..9 digits) or the server's handshake-ms;
    /// -1 when the option is malformed.
    // local
    fn gs_hs_ms(topts: HashMap<Symbol, String>, dflt: i64) -> i64 {
        let s = al_map_get_or(topts, sym("timeout-ms"), "");
        if (!topts.contains_key(sym("timeout-ms"))) {
            dflt
        } else if ((s.len() == 0) || (s.len() > 9)) {
            -1
        } else {
            parse_digits(s, 0, s.len(), 0)
        }
    }

    /// Start a TLS 1.3 ALPN h2 gRPC server: cert-der and key (32-byte Ed25519 seed or P-256 scalar per
    /// 'key-kind) plus acr-tls-accept-opts options ('cipher-pref, 'client-ca-pem, 'require-client-cert for
    /// mTLS, 'timeout-ms); ALPN is always "h2". The options are parsed once; one accept loop hands every
    /// socket to its own handshake actor, so silent sockets cannot block new clients. nil when the options
    /// are invalid (an unreadable 'client-ca-pem path included) or the port cannot be bound. Methods are
    /// dispatched through the statically effect-checked thunk, exactly as for h2c.
    // !caps: (!io !fs-ro !actors !e !try)
    pub fn grpc_server_start_dispatch_tls_opts(port: i64, dispatch: GsDispatchOf, paths: HashMap<String, bool>, cert_der: String, key: String, topts: HashMap<Symbol, String>, opts: GrpcServerOpts) -> Option<GrpcServer> {
        let o = gs_norm_opts(opts);
        let tmo = gs_hs_ms(topts, grpcserveropts_handshake_ms(o));
        let cfg = if (al_truthy(tls_opts_ok(key, cert_der, topts)) && (tmo > 0)) {
            {
                let r = xa_try(
                    (|| -> Option<tls::Tlsservercfg> {
                        tls::acr_tls_server_cfg_opts(cert_der, key, map_put(topts, sym("alpn"), "h2"))
                    })
                );
                if (vecp(r) && al_eq(al_at(r, 0), sym("ok"))) {
                    al_at(r, 1)
                } else {
                    None
                }
            }
        } else {
            None
        };
        if cfg.is_none() {
            None
        } else {
            let lr = net::acr_tcp_listen_opt(port);
            if lr.is_none() {
                None
            } else {
                let lfd = head(lr);
                let mgr = gs_spawn_mgr(dispatch, paths, o, 1);
                spawn(
                    (|| {
                        monitor(mgr);
                        gs_tls_accept_loop(lfd, cfg, tmo, mgr, HashMap::new())
                    }),
                    None
                );
                make_grpcserver(lfd, tail(lr), mgr)
            }
        }
    }

    /// Start a TLS 1.3 ALPN h2 gRPC server from a legacy untyped route table, with explicit bounds.
    // !caps: (!io !fs-ro !actors !dyn !try)
    pub fn grpc_server_start_tls_opts(port: i64, routes: GrpcRoutes, cert_der: String, key: String, topts: HashMap<Symbol, String>, opts: GrpcServerOpts) -> Option<GrpcServer> {
        grpc_server_start_dispatch_tls_opts(port, gs_legacy_dispatch(routes), route_paths(routes), cert_der, key, topts, opts)
    }

    /// Start a TLS 1.3 ALPN h2 gRPC server with default bounds.
    // !caps: (!io !fs-ro !actors !dyn !try)
    pub fn grpc_server_start_tls(port: i64, routes: GrpcRoutes, cert_der: String, key: String, topts: HashMap<Symbol, String>) -> Option<GrpcServer> {
        grpc_server_start_tls_opts(port, routes, cert_der, key, topts, grpc_default_server_opts())
    }

    /// Bound port of a running server.
    pub fn grpc_server_port(srv: GrpcServer) -> i64 {
        grpcserver_port(srv)
    }

    /// Stop a server: close the listener (waking every acceptor), GOAWAY and close every connection, and
    /// wait until acceptors and connections are gone; t when shutdown completed in time. The manager exits right
    /// after replying and its down notice is consumed, so the caller's mailbox is left as it was.
    // !caps: (!io !actors)
    pub fn grpc_server_stop(srv: GrpcServer) -> bool {
        let me: Pid<GsMgrReply> = self_();
        let mgr = grpcserver_mgr(srv);
        net::acr_tcp_close(grpcserver_lfd(srv));
        monitor(mgr);
        send(mgr, acr_grpc::GsMgrMsg::GsMgrStop(me));
        let __xar_msg = recv_timeout(30000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                if matches!(__xar_m, acr_grpc::GsMgrReply::GsMgrStopped(..)) {
                    let ok = __xar_m.ok;
                    {
                        let __xar_msg_2 = recv_timeout(5000); // recv-match
                        match __xar_msg_2 {
                            None => {
                                None;
                            }
                            Some(__xar_m_2) => {
                                if ((is_pair(__xar_m_2) && (head(__xar_m_2) == sym("down")) && (is_pair(tail(__xar_m_2)) && (is_pair(tail(tail(__xar_m_2))) && tail(tail(tail(__xar_m_2))).is_none()))) &&
                                    (|p| (p == mgr))(head(tail(__xar_m_2)))) {
                                    let p = head(tail(__xar_m_2));
                                    true;
                                }
                            }
                        }
                    }
                    ok
                } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p| (p == mgr))(head(tail(__xar_m)))) {
                    let p = head(tail(__xar_m));
                    None
                } else {
                    None
                }
            }
        }
    }

    /// Client response body bound (16 MiB plus framing).
    // local
    fn grpc_client_max_body() -> i64 {
        16777221
    }

    /// Connect a cleartext h2c gRPC client to host:port; nil on failure.
    // !caps: (!io !actors)
    pub fn grpc_connect(host: String, port: i64) -> Option<GrpcClient> {
        let fd = net::acr_tcp_connect_opt(host, port, 10000);
        if fd.is_none() {
            None
        } else {
            let tr = h2::h2tcptransport(fd);
            let auth = concat(host, ":", port.to_string());
            let c = h2::acr_h2_connect_transport_opts(tr, auth, "http", grpc_client_max_body());
            if c.is_none() {
                None
            } else {
                make_grpcclient(c, tr, None, auth, 0, "", "")
            }
        }
    }

    /// Connect a gRPC client over TLS 1.3 offering only ALPN "h2" (failing closed otherwise); opts are
    /// acr-tls-connect-opts options ('ca-pem or 'pin, 'cipher-pref, and the mTLS client identity).
    // !caps: (!io !fs-ro !actors !try)
    pub fn grpc_connect_tls(host: String, port: i64, sni: String, opts: HashMap<Symbol, String>) -> Option<GrpcClient> {
        let link = grpc_h2_connect_tls(host, port, sni, opts);
        if link.is_none() {
            None
        } else {
            let tr = grpctlslink_transport(link);
            let auth = concat((if (sni.len() > 0) { sni } else { host }), ":", port.to_string());
            let c = h2::acr_h2_connect_transport_opts(tr, auth, "https", grpc_client_max_body());
            if c.is_none() {
                None
            } else {
                make_grpcclient(
                    c,
                    tr,
                    grpctlslink_ctl(link),
                    auth,
                    grpctlslink_cipher(link),
                    grpctlslink_alpn(link),
                    grpctlslink_peer_cert(link)
                )
            }
        }
    }

    /// Request headers for a call: gRPC content-type, te: trailers, optional grpc-timeout, user agent,
    /// and validated custom metadata.
    // local
    fn call_headers(md: HashMap<String, String>, timeout_ms: i64) -> HashMap<String, String> {
        let base = HashMap::from([
            ("content-type", "application/grpc"),
            ("te", "trailers"),
            ("user-agent", "alien-grpc/1.0")
        ]);
        let b1 = if (timeout_ms > 0) {
            map_put(base, "grpc-timeout", grpc_format_timeout(timeout_ms))
        } else {
            base
        };
        pairs_to_map(md_to_wire(md, map_keys(md), None), b1)
    }

    /// Parse a grpc-status value: a decimal code, or -1 when malformed.
    // local
    fn parse_status(s: String) -> i64 {
        if ((s.len() == 0) || (s.len() > 2)) {
            -1
        } else {
            let v = parse_digits(s, 0, s.len(), 0);
            if (v > 16) {
                -1
            } else {
                v
            }
        }
    }

    /// Build a failed response for paths that have neither messages nor response metadata.
    // macro
    pub fn grpc_stream_error(code: Val, detail: Val) -> Val {
        vec![sym("make-grpcstreamresponse"), code, detail, None, vec![sym("map")], vec![sym("map")]]
    }

    /// Interpret gRPC status and message framing. A valid terminal status takes precedence over HTTP
    /// fallback. H2Ok does not distinguish empty END_STREAM DATA from END_STREAM on initial headers.
    // local
    fn interpret(res: h2::H2result) -> GrpcStreamResponse {
        let __xar_m = res;
        if false {
            let headers = md_decode(hdrs);
            let trailers = md_decode(trl);
            let src = (if ((trl.len() == 0) && (body.len() == 0)) { hdrs } else { trl });
            let code = parse_status(al_map_get_or(src, "grpc-status", ""));
            let msg = grpc_pct_decode(al_map_get_or(src, "grpc-message", ""));
            if ((!(status == 200)) && ((code < 0) || (code == 0))) {
                make_grpcstreamresponse(
                    grpc_http_status_to_code(status),
                    concat("HTTP status ", status.to_string()),
                    None,
                    headers,
                    trailers
                )
            } else if ((!(al_truthy(grpc_content_type_p(al_map_get_or(hdrs, "content-type", ""))))) &&
                ((code < 0) || (code == 0))) {
                make_grpcstreamresponse(2, "invalid response content-type", None, headers, trailers)
            } else if (code < 0) {
                make_grpcstreamresponse(13, "missing or malformed grpc-status", None, headers, trailers)
            } else {
                let __xar_m_2 = pb::grpc_decode_stream(body);
                if false {
                    make_grpcstreamresponse(13, concat("malformed grpc response frame: ", e), None, headers, trailers)
                } else if false {
                    if al_truthy(frames_compressed(frames)) {
                        make_grpcstreamresponse(13, "compressed message without grpc-encoding", None, headers, trailers)
                    } else {
                        make_grpcstreamresponse(code, msg, frame_payloads(frames, None), headers, trailers)
                    }
                } else {
                    None
                }
            }
        } else if false {
            grpc_stream_error((if (code == 8) { 1 } else { (if (code == 7) { 14 } else { 13 }) }), concat("stream reset (HTTP/2 error ", code.to_string(), ")"))
        } else if false {
            grpc_stream_error(14, concat("connection GOAWAY (HTTP/2 error ", code.to_string(), ")"))
        } else if false {
            if (detail == "request timeout") {
                grpc_stream_error(4, "deadline exceeded")
            } else {
                grpc_stream_error(14, detail)
            }
        } else {
            None
        }
    }

    /// True when any decoded frame sets the compressed flag.
    // local
    fn frames_compressed(fs: Vec<pb::Grpcframe>) -> bool {
        if fs.is_none() {
            None
        } else if al_truthy(pb::grpcframe_compressed(head(fs))) {
            true
        } else {
            frames_compressed(tail(fs))
        }
    }

    /// Payloads of decoded frames in order.
    // local
    fn frame_payloads(fs: Vec<pb::Grpcframe>, acc: Vec<String>) -> Vec<String> {
        if fs.is_none() {
            reverse(acc)
        } else {
            frame_payloads(tail(fs), cons(pb::grpcframe_payload(head(fs)), acc))
        }
    }

    /// One-shot replies isolate late admission, completion and reset messages from the next call.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GrpcCallReply {
        GrpcCallDone(Pid<GrpcCallReply>, h2::H2result),
    }

    /// Use only the time left after H2 admission. Every wait here (admission, response) ends by the deadline and a
    /// timed-out request is cancelled without waiting for an answer, so the proxy running this exits right after the
    /// deadline and grpc-call-raw can always collect its exit.
    // local
    // !caps: (!io !actors)
    fn call_h2(client: h2::H2client, path: String, body: String, md: HashMap<String, String>, timeout_p: bool, until: i64) -> h2::H2result {
        let left = ms_until(until, net::acr_monotonic_ns());
        if (left == 0) {
            h2::h2err("request timeout")
        } else {
            let handle = h2::acr_h2_request_async_within(
                client,
                "POST",
                path,
                call_headers(md, (if al_truthy(timeout_p) { left } else { 0 })),
                body,
                left
            );
            let remaining = ms_until(until, net::acr_monotonic_ns());
            let r = if (remaining == 0) {
                h2::h2err("request timeout")
            } else {
                h2::acr_h2_await(handle, remaining)
            };
            let sid = h2::h2streamhandle_stream_id(handle);
            {
                let __xar_m = r;
                if false {
                    if ((detail == "request timeout") && (sid >= 0)) {
                        h2::acr_h2_cancel_stream(client, sid);
                    }
                } else {
                    None;
                }
            }
            r
        }
    }

    /// Check every byte of a request :path from i (visible non-space ASCII only, preventing header injection).
    // local
    fn path_ok_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else if al_truthy({
            let c = al_at(s, i);
            ((c >= 33) && (c <= 126))
        }) {
            path_ok_loop(s, al_wrap((i + 1)), n)
        } else {
            None
        }
    }

    /// True for a non-empty HTTP/2 :path beginning with '/' and holding only visible ASCII bytes.
    // local
    fn grpc_path_ok(path: String) -> bool {
        if (path.len() > 0) {
            (if (al_at(path, 0) == 47) { path_ok_loop(path, 0, path.len()) } else { None })
        } else {
            None
        }
    }

    /// Upper bound on how long a call waits for its proxy's down notice once the proxy has replied or the deadline
    /// passed. The proxy exits right after replying and every wait it makes ends by the deadline, so this is only
    /// reached when the scheduler cannot run it for that long.
    // local
    fn call_reap_ms() -> i64 {
        2000
    }

    /// Consume the down notice of a proxy that is exiting, so no monitor message outlives the call.
    // local
    // !caps: !actors
    fn call_reap(proxy: Pid<GrpcCallReply>) -> bool {
        let __xar_msg = recv_timeout(call_reap_ms()); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p| (p == proxy))(head(tail(__xar_m)))) {
                    let p = head(tail(__xar_m));
                    true
                } else {
                    None
                }
            }
        }
    }

    /// After the caller's deadline: the proxy's own waits share it, so it now replies (a response that made the deadline
    /// by the proxy's clock is still returned) or exits without replying. Either way its down notice is consumed.
    // local
    // !caps: !actors
    fn call_wind_down(proxy: Pid<GrpcCallReply>) -> h2::H2result {
        let __xar_msg = recv_timeout(call_reap_ms()); // recv-match
        match __xar_msg {
            None => {
                h2::h2err("request timeout")
            }
            Some(__xar_m) => {
                if (matches!(__xar_m, acr_grpc::GrpcCallReply::GrpcCallDone(..)) &&
                    (|from, r| (from == proxy))(__xar_m.from, __xar_m.res)) {
                    let from = __xar_m.from;
                    let r = __xar_m.res;
                    call_reap(proxy);
                    r
                } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p| (p == proxy))(head(tail(__xar_m)))) {
                    let p = head(tail(__xar_m));
                    h2::h2err("request timeout")
                } else {
                    None
                }
            }
        }
    }

    /// Wait for the proxy's reply until the deadline, consuming its down notice on every path (reply, crash, deadline).
    /// A normal exit without a reply means the proxy saw the deadline pass first, so it is DEADLINE_EXCEEDED rather than
    /// a failure, whichever of that notice and this actor's own timer arrives first.
    // local
    // !caps: (!io !actors)
    fn call_await(proxy: Pid<GrpcCallReply>, until: i64) -> h2::H2result {
        let __xar_msg = recv_timeout(ms_until(until, net::acr_monotonic_ns())); // recv-match
        match __xar_msg {
            None => {
                call_wind_down(proxy)
            }
            Some(__xar_m) => {
                if (matches!(__xar_m, acr_grpc::GrpcCallReply::GrpcCallDone(..)) &&
                    (|from, r| (from == proxy))(__xar_m.from, __xar_m.res)) {
                    let from = __xar_m.from;
                    let r = __xar_m.res;
                    call_reap(proxy);
                    r
                } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p, reason| (p == proxy))(head(tail(__xar_m)), head(tail(tail(__xar_m))))) {
                    let p = head(tail(__xar_m));
                    let reason = head(tail(tail(__xar_m)));
                    if al_eq(reason, sym("normal")) {
                        h2::h2err("request timeout")
                    } else {
                        h2::h2err("request proxy failed")
                    }
                } else {
                    None
                }
            }
        }
    }

    /// Count admission and response time against one deadline in a monitored proxy actor, which absorbs every late H2
    /// reply and replies at most once, before the deadline. The caller's mailbox is left exactly as it was: the proxy's
    /// reply and down notice are both consumed. H2 owns uploads; it must discard queued outbound DATA if trailers-only
    /// finishes a call early.
    // !caps: (!io !actors)
    pub fn grpc_call_raw(c: GrpcClient, path: String, body: String, md: HashMap<String, String>, timeout_ms: i64) -> GrpcStreamResponse {
        if (!al_truthy(grpc_path_ok(path))) {
            grpc_stream_error(3, "invalid grpc request path")
        } else {
            let wait = (if (timeout_ms > 0) { imin(timeout_ms, 86400000) } else { 3600000 });
            let until = al_wrap((net::acr_monotonic_ns() + al_wrap((wait * 1000000))));
            let me: Pid<GrpcCallReply> = self_();
            let proxy: Pid<GrpcCallReply> = spawn(
                (|| {
                    let r = call_h2(grpcclient_h2(c), path, body, md, (timeout_ms > 0), until);
                    if (ms_until(until, net::acr_monotonic_ns()) > 0) {
                        send(me, acr_grpc::GrpcCallReply::GrpcCallDone(self_(), r));
                    }
                    sym("done")
                }),
                None
            );
            monitor(proxy);
            interpret(call_await(proxy, until))
        }
    }

    /// Perform a server-streaming call returning every response message.
    // !caps: (!io !actors)
    pub fn grpc_call_stream(c: GrpcClient, service: String, method: String, req: String, md: HashMap<String, String>, timeout_ms: i64) -> GrpcStreamResponse {
        let __xar_m = pb::grpc_encode_frame(None, req);
        if false {
            grpc_stream_error(8, e)
        } else if false {
            grpc_call_raw(c, concat("/", service, "/", method), wire, md, timeout_ms)
        } else {
            None
        }
    }

    /// Perform a unary call: a successful response must carry exactly one message.
    // !caps: (!io !actors)
    pub fn grpc_call(c: GrpcClient, service: String, method: String, req: String, md: HashMap<String, String>, timeout_ms: i64) -> GrpcResponse {
        let r = grpc_call_stream(c, service, method, req, md, timeout_ms);
        let msgs = grpcstreamresponse_messages(r);
        let hs = grpcstreamresponse_headers(r);
        let ts = grpcstreamresponse_trailers(r);
        if (!(grpcstreamresponse_status(r) == 0)) {
            make_grpcresponse(grpcstreamresponse_status(r), grpcstreamresponse_message(r), "", hs, ts)
        } else if (!(msgs.len() == 1)) {
            make_grpcresponse(
                13,
                concat("unary response must carry exactly one message, got ", msgs.len().to_string()),
                "",
                hs,
                ts
            )
        } else {
            make_grpcresponse(0, grpcstreamresponse_message(r), head(msgs), hs, ts)
        }
    }

    /// Rotate the client's TLS sending keys (asking the server to rotate too when request-peer); nil on h2c.
    // !caps: !actors
    pub fn grpc_rekey(c: GrpcClient, request_peer: bool) -> bool {
        let ctl = grpcclient_ctl(c);
        if ctl.is_none() {
            None
        } else {
            grpc_h2_tls_rekey(ctl, request_peer)
        }
    }

    /// Close a client, returning nil unless the transport has actually closed within the close budget.
    // !caps: (!io !actors)
    pub fn grpc_close(c: GrpcClient) -> bool {
        let __xar_m = grpcclient_transport(c);
        if false {
            h2::acr_h2_close(grpcclient_h2(c))
        } else if false {
            let until = tls_until(5000);
            monitor(writer);
            let ok = h2::acr_h2_close(grpcclient_h2(c));
            let __xar_msg = recv_timeout(tls_left(until)); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m_2) => {
                    if ((is_pair(__xar_m_2) && (head(__xar_m_2) == sym("down")) && (is_pair(tail(__xar_m_2)) && (is_pair(tail(tail(__xar_m_2))) && tail(tail(tail(__xar_m_2))).is_none()))) &&
                        (|p, reason| (p == writer))(head(tail(__xar_m_2)), head(tail(tail(__xar_m_2))))) {
                        let p = head(tail(__xar_m_2));
                        let reason = head(tail(tail(__xar_m_2)));
                        (if al_truthy(ok) { al_eq(reason, sym("normal")) } else { None })
                    } else {
                        None
                    }
                }
            }
        } else {
            None
        }
    }

}

