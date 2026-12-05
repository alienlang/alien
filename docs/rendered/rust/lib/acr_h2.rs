// [Alien pure view (rust) | 228 fns, 39 structs | 98 effectful]
// effects: spawn=12
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_h2 {
    // export: h2transport, h2tcptransport, h2actortransport, h2transportcmd, h2trread, h2trwrite, h2trclose, h2transportreply, h2trreadres, h2trwriteres, h2trcloseres, h2frame, h2framedecoderes, h2frameok, h2frameneedmore, h2frameerr, hpackintres, hpackintok, hpackinterr, hpackctx, hpackdecoderes, hpackok, hpackerr, h2val, h2vint, h2vstr, h2vhdrs, h2reqmap, h2respmap, h2result, h2ok, h2streamreset, h2goawayerr, h2err, h2client, h2streamhandle, h2server, make-h2frame, h2frame-ftype, h2frame-flags, h2frame-stream-id, h2frame-payload, h2streamhandle-stream-id, hpackctx-entries, hpackctx-size, hpackctx-max-size, acr-h2-preface, acr-h2-encode-frame, acr-h2-decode-frame, acr-h2-frame-settings, acr-h2-frame-settings-ack, acr-h2-frame-ping, acr-h2-frame-goaway, acr-h2-frame-rst-stream, acr-h2-frame-window-update, acr-h2-hpack-int-encode, acr-h2-hpack-int-decode, acr-h2-huffman-encode, acr-h2-huffman-decode, acr-h2-hpack-new, acr-h2-hpack-set-max-size, acr-h2-hpack-set-proto-max, acr-h2-hpack-encode, acr-h2-hpack-decode, acr-h2-tcp-transport, acr-h2-make-transport, acr-h2-response, acr-h2-req-method, acr-h2-req-path, acr-h2-req-scheme, acr-h2-req-authority, acr-h2-req-headers, acr-h2-req-body, acr-h2-req-trailers, acr-h2-default-max-body, acr-h2-max-header-list, acr-h2-max-conn-buffer, acr-h2-max-pending-ctl, acr-h2-max-ctl-frames, acr-h2-reader-window, acr-h2-resp-status, acr-h2-resp-headers, acr-h2-resp-body, acr-h2-serve-transport, acr-h2-serve-transport-opts, acr-h2-start, acr-h2-start-opts, acr-h2-serve, acr-h2-port, acr-h2-stop, acr-h2-connect-transport, acr-h2-connect-transport-opts, acr-h2-connect, acr-h2-connect-opts, acr-h2-request, acr-h2-request-timeout, acr-h2-request-async, acr-h2-request-async-within, acr-h2-await, acr-h2-reset-stream, acr-h2-cancel-stream, acr-h2-ping, acr-h2-close

    use acr_net as net;

    /// Commands accepted by a pluggable custom transport actor (e.g. TLS 1.3 ALPN h2).
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2TransportCmd {
        H2TrRead(Pid<H2TransportReply>, i64, i64),
        H2TrWrite(Pid<H2TransportReply>, String, i64),
        H2TrClose(Pid<H2TransportReply>),
    }

    /// Replies from a pluggable custom transport actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2TransportReply {
        H2TrReadRes(Pid<H2TransportCmd>, Option<String>),
        H2TrWriteRes(Pid<H2TransportCmd>, Option<i64>),
        H2TrCloseRes(Pid<H2TransportCmd>, bool),
    }

    /// Pluggable byte-stream transport (cleartext TCP h2c or full-duplex actor-backed TLS 1.3 ALPN h2).
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2Transport {
        H2TcpTransport(i64),
        H2ActorTransport(Pid<H2TransportCmd>, Pid<H2TransportCmd>),
    }

    /// Decoded RFC 9113 HTTP/2 frame header and payload bytes.
    pub struct H2Frame {
        pub ftype: i64,
        pub flags: i64,
        pub stream_id: i64,
        pub payload: String,
    }

    pub fn make_h2frame(ftype: i64, flags: i64, stream_id: i64, payload: String) -> H2Frame {
        H2Frame { ftype, flags, stream_id, payload }
    }

    /// Result of decoding and validating one RFC 9113 frame from a byte buffer.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2FrameDecodeRes {
        H2FrameOk(H2Frame, String),
        H2FrameNeedMore,
        H2FrameErr(i64, String),
    }

    /// Result of decoding an HPACK prefix-coded integer (value and next byte offset).
    #[derive(Debug, Clone, PartialEq)]
    pub enum HpackIntRes {
        HpackIntOk(i64, i64),
        HpackIntErr(String),
    }

    /// Result of decoding an HPACK string literal (value and next byte offset).
    #[derive(Debug, Clone, PartialEq)]
    pub enum HpackStrRes {
        HpackStrOk(String, i64),
        HpackStrErr(String),
    }

    /// RFC 7541 HPACK dynamic table state (newest entry at head of entries list) with cached Huffman table.
    pub struct HpackCtx {
        pub entries: Vec<(String, String)>,
        pub size: i64,
        pub max_size: i64,
        pub proto_max_size: i64,
        pub huff: H2HuffTable,
        pub pending_upd: i64,
        pub static_names: HashMap<String, i64>,
    }

    pub fn make_hpackctx(entries: Vec<(String, String)>, size: i64, max_size: i64, proto_max_size: i64, huff: H2HuffTable, pending_upd: i64, static_names: HashMap<String, i64>) -> HpackCtx {
        HpackCtx { entries, size, max_size, proto_max_size, huff, pending_upd, static_names }
    }

    /// Result of decoding an HPACK header block.
    #[derive(Debug, Clone, PartialEq)]
    pub enum HpackDecodeRes {
        HpackOk(Vec<(String, String)>, HpackCtx),
        HpackErr(String),
    }

    /// Tagged union of values stored in HTTP/2 request and response maps.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2Val {
        H2VInt(i64),
        H2VStr(String),
        H2VHdrs(HashMap<String, String>),
    }

    /// HTTP/2 request map containing :method, :path, :scheme, :authority, :headers, :trailers, :body.
    pub type H2ReqMap = HashMap<Symbol, H2Val>;

    /// HTTP/2 response map containing :status, :headers, :body.
    pub type H2RespMap = HashMap<Symbol, H2Val>;

    /// Outcome of an HTTP/2 client request; trailers are kept apart from the initial response headers.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2Result {
        H2Ok(i64, HashMap<String, String>, String, i64, HashMap<String, String>),
        H2StreamReset(i64, i64),
        H2GoAwayErr(i64, i64, String),
        H2Err(String),
    }

    /// Pending outbound DATA buffer for one stream awaiting connection or stream flow-control window.
    pub struct H2PendingData {
        pub sid: i64,
        pub data: String,
        pub off: i64,
        pub end_stream: bool,
    }

    pub fn make_h2pendingdata(sid: i64, data: String, off: i64, end_stream: bool) -> H2PendingData {
        H2PendingData { sid, data, off, end_stream }
    }

    /// Commands accepted by a connection's dedicated writer actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2WriterCmd {
        H2WSendRaw(String),
        H2WSendCtl(String),
        H2WOpenStream(i64),
        H2WSendReq(i64, String, String, String, String, HashMap<String, String>, String),
        H2WSendResp(i64, i64, HashMap<String, String>, String),
        H2WWindowUpdate(i64, i64),
        H2WPeerSettings(i64, i64, i64),
        H2WCancelStream(i64),
        H2WCancelAndReset(i64, i64),
        H2WResetIfOpen(i64, i64),
        H2WGoAway(i64, i64, String),
        H2WGoAwayAndClose(i64, i64, String, Option<Pid<H2WriterAck>>),
        H2WStop(Option<Pid<H2WriterAck>>),
    }

    /// Synchronous completion acknowledgement from the writer actor on shutdown.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2WriterAck {
        H2WDone(Pid<H2WriterCmd>),
    }

    /// Replies sent from the client coordinator actor to callers.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2ClientReply {
        H2StreamStarted(Pid<H2ClientCmd>, i64),
        H2StreamDone(Pid<H2ClientCmd>, i64, H2Result),
        H2PingStarted(Pid<H2ClientCmd>, i64),
        H2PingAns(Pid<H2ClientCmd>, i64, Option<String>),
        H2ResetAns(Pid<H2ClientCmd>, bool),
        H2CloseAns(Pid<H2ClientCmd>, bool),
    }

    /// Commands, writer events, and incoming frame events handled by the client coordinator actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2ClientCmd {
        H2CliReq(Pid<H2ClientReply>, String, String, HashMap<String, String>, String),
        H2CliPing(Pid<H2ClientReply>, String),
        H2CliPingCancel(i64),
        H2CliReset(Pid<H2ClientReply>, i64, i64),
        H2CliCancel(i64),
        H2CliClose(Pid<H2ClientReply>),
        H2CliWriterEv(i64, i64),
        H2CliCtlAck,
        H2CliInFrame(H2Frame),
        H2CliInErr(i64, String),
        H2CliInEof,
    }

    /// Per-stream client receive assembly state (clen is -1 when no content-length was received).
    pub struct H2CliStream {
        pub reply_to: Pid<H2ClientReply>,
        pub method: String,
        pub status: i64,
        pub headers: HashMap<String, String>,
        pub body_chunks: Vec<String>,
        pub recv_bytes: i64,
        pub clen: i64,
        pub recv_win: i64,
        pub recv_consumed: i64,
        pub headers_done: bool,
    }

    pub fn make_h2clistream(reply_to: Pid<H2ClientReply>, method: String, status: i64, headers: HashMap<String, String>, body_chunks: Vec<String>, recv_bytes: i64, clen: i64, recv_win: i64, recv_consumed: i64, headers_done: bool) -> H2CliStream {
        H2CliStream { reply_to, method, status, headers, body_chunks, recv_bytes, clen, recv_win, recv_consumed, headers_done }
    }

    /// A client request with an assigned stream ID waiting for a peer MAX_CONCURRENT_STREAMS slot.
    pub struct H2CliQueued {
        pub sid: i64,
        pub reply_to: Pid<H2ClientReply>,
        pub method: String,
        pub path: String,
        pub headers: HashMap<String, String>,
        pub body: String,
    }

    pub fn make_h2cliqueued(sid: i64, reply_to: Pid<H2ClientReply>, method: String, path: String, headers: HashMap<String, String>, body: String) -> H2CliQueued {
        H2CliQueued { sid, reply_to, method, path, headers, body }
    }

    /// Outstanding client PING keyed by opaque payload; a nil reply-to marks a timed-out (stale) waiter.
    pub struct H2PingWait {
        pub token: i64,
        pub reply_to: Option<Pid<H2ClientReply>>,
    }

    pub fn make_h2pingwait(token: i64, reply_to: Option<Pid<H2ClientReply>>) -> H2PingWait {
        H2PingWait { token, reply_to }
    }

    /// Complete client coordinator state threaded through its actor loop; ctl-pending counts control
    /// replies handed to the writer but not yet flushed, ctl-recv counts PING/SETTINGS frames received,
    /// and rd-consumed counts frames awaiting a reader credit refill.
    pub struct H2CliState {
        pub writer: Pid<H2WriterCmd>,
        pub reader: Pid<H2ReaderMsg>,
        pub authority: String,
        pub scheme: String,
        pub next_sid: i64,
        pub last_sent: i64,
        pub hpack: HpackCtx,
        pub streams: HashMap<i64, H2CliStream>,
        pub queue: Vec<H2CliQueued>,
        pub pings: HashMap<String, H2PingWait>,
        pub ping_seq: i64,
        pub cont_sid: i64,
        pub cont_chunks: Vec<String>,
        pub cont_es: bool,
        pub conn_win: i64,
        pub conn_consumed: i64,
        pub peer_init_win: i64,
        pub peer_max_frame: i64,
        pub peer_hdr_tbl: i64,
        pub peer_max_streams: i64,
        pub got_settings: bool,
        pub goaway_recvd: bool,
        pub max_body: i64,
        pub ctl_pending: i64,
        pub ctl_recv: i64,
        pub rd_consumed: i64,
    }

    pub fn make_h2clistate(writer: Pid<H2WriterCmd>, reader: Pid<H2ReaderMsg>, authority: String, scheme: String, next_sid: i64, last_sent: i64, hpack: HpackCtx, streams: HashMap<i64, H2CliStream>, queue: Vec<H2CliQueued>, pings: HashMap<String, H2PingWait>, ping_seq: i64, cont_sid: i64, cont_chunks: Vec<String>, cont_es: bool, conn_win: i64, conn_consumed: i64, peer_init_win: i64, peer_max_frame: i64, peer_hdr_tbl: i64, peer_max_streams: i64, got_settings: bool, goaway_recvd: bool, max_body: i64, ctl_pending: i64, ctl_recv: i64, rd_consumed: i64) -> H2CliState {
        H2CliState { writer, reader, authority, scheme, next_sid, last_sent, hpack, streams, queue, pings, ping_seq, cont_sid, cont_chunks, cont_es, conn_win, conn_consumed, peer_init_win, peer_max_frame, peer_hdr_tbl, peer_max_streams, got_settings, goaway_recvd, max_body, ctl_pending, ctl_recv, rd_consumed }
    }

    /// Handle to a multiplexed HTTP/2 client connection.
    pub struct H2Client {
        pub coord: Pid<H2ClientCmd>,
        pub authority: String,
        pub scheme: String,
    }

    pub fn make_h2client(coord: Pid<H2ClientCmd>, authority: String, scheme: String) -> H2Client {
        H2Client { coord, authority, scheme }
    }

    /// Handle to an in-flight asynchronous HTTP/2 client stream.
    pub struct H2StreamHandle {
        pub stream_id: i64,
        pub coord: Pid<H2ClientCmd>,
    }

    pub fn make_h2streamhandle(stream_id: i64, coord: Pid<H2ClientCmd>) -> H2StreamHandle {
        H2StreamHandle { stream_id, coord }
    }

    /// Per-stream server receive assembly state (clen is -1 when no content-length was received).
    pub struct H2SrvStream {
        pub method: String,
        pub path: String,
        pub scheme: String,
        pub authority: String,
        pub headers: HashMap<String, String>,
        pub body_chunks: Vec<String>,
        pub recv_bytes: i64,
        pub clen: i64,
        pub recv_win: i64,
        pub recv_consumed: i64,
    }

    pub fn make_h2srvstream(method: String, path: String, scheme: String, authority: String, headers: HashMap<String, String>, body_chunks: Vec<String>, recv_bytes: i64, clen: i64, recv_win: i64, recv_consumed: i64) -> H2SrvStream {
        H2SrvStream { method, path, scheme, authority, headers, body_chunks, recv_bytes, clen, recv_win, recv_consumed }
    }

    /// Incoming frame events, writer/handler lifecycle events, and control signals for a server connection.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2SrvCoordMsg {
        H2SrvInFrame(H2Frame),
        H2SrvInErr(i64, String),
        H2SrvInEof,
        H2SrvWriterEv(i64, i64),
        H2SrvCtlAck,
        H2SrvHandlerDone(i64),
        H2SrvStopConn,
    }

    /// Receive credit a coordinator grants its frame reader actor, bounding frames in flight between them
    /// so a flood cannot grow the coordinator mailbox without limit.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2ReaderMsg {
        H2RdCredit(i64),
        H2RdStop,
    }

    /// Complete server connection coordinator state; active maps a stream ID to a bit set
    /// (1 = stream open until its response ends or it is reset, 2 = handler still running). buffered is
    /// the total request-body bytes held across live streams (bounded by buf-max), ctl-pending counts
    /// control replies handed to the writer but not yet flushed, ctl-recv counts PING/SETTINGS frames
    /// received on this connection, and rd-consumed counts frames awaiting a reader credit refill.
    pub struct H2SrvState {
        pub writer: Pid<H2WriterCmd>,
        pub reader: Pid<H2ReaderMsg>,
        pub hpack: HpackCtx,
        pub streams: HashMap<i64, H2SrvStream>,
        pub active: HashMap<i64, i64>,
        pub cont_sid: i64,
        pub cont_chunks: Vec<String>,
        pub cont_es: bool,
        pub conn_win: i64,
        pub conn_consumed: i64,
        pub last_sid: i64,
        pub peer_init_win: i64,
        pub peer_max_frame: i64,
        pub peer_hdr_tbl: i64,
        pub got_settings: bool,
        pub max_body: i64,
        pub max_streams: i64,
        pub buffered: i64,
        pub buf_max: i64,
        pub ctl_pending: i64,
        pub ctl_recv: i64,
        pub rd_consumed: i64,
    }

    pub fn make_h2srvstate(writer: Pid<H2WriterCmd>, reader: Pid<H2ReaderMsg>, hpack: HpackCtx, streams: HashMap<i64, H2SrvStream>, active: HashMap<i64, i64>, cont_sid: i64, cont_chunks: Vec<String>, cont_es: bool, conn_win: i64, conn_consumed: i64, last_sid: i64, peer_init_win: i64, peer_max_frame: i64, peer_hdr_tbl: i64, got_settings: bool, max_body: i64, max_streams: i64, buffered: i64, buf_max: i64, ctl_pending: i64, ctl_recv: i64, rd_consumed: i64) -> H2SrvState {
        H2SrvState { writer, reader, hpack, streams, active, cont_sid, cont_chunks, cont_es, conn_win, conn_consumed, last_sid, peer_init_win, peer_max_frame, peer_hdr_tbl, got_settings, max_body, max_streams, buffered, buf_max, ctl_pending, ctl_recv, rd_consumed }
    }

    /// Signal from a handler actor to its watcher that the response was handed to the writer.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2HandlerWatchMsg {
        H2HandlerFin,
    }

    /// Messages handled by the server manager / connection tracker actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2SrvMgrMsg {
        H2MgrAccept(i64),
        H2MgrAccepterDone,
        H2MgrConnDone(Pid<H2SrvCoordMsg>),
        H2MgrStop(Pid<H2SrvMgrReply>),
    }

    /// Reply from the server manager confirming shutdown.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2SrvMgrReply {
        H2MgrStopped(Pid<H2SrvMgrMsg>),
    }

    /// Running multiplexed HTTP/2 server handle.
    pub struct H2Server {
        pub lfd: i64,
        pub port: i64,
        pub mgr: Pid<H2SrvMgrMsg>,
    }

    pub fn make_h2server(lfd: i64, port: i64, mgr: Pid<H2SrvMgrMsg>) -> H2Server {
        H2Server { lfd, port, mgr }
    }

    /// Stop request for the server accept loop actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2AcceptMsg {
        H2AcceptStop,
    }

    /// Result of reading exact byte count from a transport with leftover buffer.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H2ExactRes {
        H2ExactOk(String, String),
        H2ExactEof,
    }

    /// Validated RFC 9113 header block: err is "" when well-formed, status is -1 when absent,
    /// and clen is the declared content-length or -1.
    pub struct H2ParsedHeaders {
        pub err: String,
        pub method: String,
        pub path: String,
        pub scheme: String,
        pub authority: String,
        pub status: i64,
        pub headers: HashMap<String, String>,
        pub clen: i64,
    }

    pub fn make_h2parsedheaders(err: String, method: String, path: String, scheme: String, authority: String, status: i64, headers: HashMap<String, String>, clen: i64) -> H2ParsedHeaders {
        H2ParsedHeaders { err, method, path, scheme, authority, status, headers, clen }
    }

    /// Parsed SETTINGS frame values threaded across updates.
    pub struct H2SettingsVals {
        pub ok: bool,
        pub err_code: i64,
        pub hdr_tbl: i64,
        pub init_win: i64,
        pub max_frame: i64,
        pub max_streams: i64,
    }

    pub fn make_h2settingsvals(ok: bool, err_code: i64, hdr_tbl: i64, init_win: i64, max_frame: i64, max_streams: i64) -> H2SettingsVals {
        H2SettingsVals { ok, err_code, hdr_tbl, init_win, max_frame, max_streams }
    }

    /// Writer actor state: open-stream send windows (swins doubles as the set of streams the writer
    /// may still send on), pending DATA, and the coordinator to notify when a stream ends or resets.
    pub struct H2WState {
        pub tr: H2Transport,
        pub hpack: HpackCtx,
        pub conn_win: i64,
        pub peer_init_win: i64,
        pub max_frame: i64,
        pub swins: HashMap<i64, i64>,
        pub pending: Vec<H2PendingData>,
        pub closed: bool,
        pub srv_owner: Option<Pid<H2SrvCoordMsg>>,
        pub cli_owner: Option<Pid<H2ClientCmd>>,
    }

    pub fn make_h2wstate(tr: H2Transport, hpack: HpackCtx, conn_win: i64, peer_init_win: i64, max_frame: i64, swins: HashMap<i64, i64>, pending: Vec<H2PendingData>, closed: bool, srv_owner: Option<Pid<H2SrvCoordMsg>>, cli_owner: Option<Pid<H2ClientCmd>>) -> H2WState {
        H2WState { tr, hpack, conn_win, peer_init_win, max_frame, swins, pending, closed, srv_owner, cli_owner }
    }

    /// Precomputed RFC 7541 Appendix B Huffman encode/decode tables.
    pub struct H2HuffTable {
        pub codes: Vec<i64>,
        pub lens: Vec<i64>,
        pub trie_left: Vec<i64>,
        pub trie_right: Vec<i64>,
        pub trie_sym: Vec<i64>,
    }

    pub fn make_h2hufftable(codes: Vec<i64>, lens: Vec<i64>, trie_left: Vec<i64>, trie_right: Vec<i64>, trie_sym: Vec<i64>) -> H2HuffTable {
        H2HuffTable { codes, lens, trie_left, trie_right, trie_sym }
    }

    /// State threaded while inserting symbols into the Huffman binary decode trie.
    pub struct HuffTrieAcc {
        pub left: Vec<i64>,
        pub right: Vec<i64>,
        pub syms: Vec<i64>,
        pub alloc: i64,
    }

    pub fn make_hufftrieacc(left: Vec<i64>, right: Vec<i64>, syms: Vec<i64>, alloc: i64) -> HuffTrieAcc {
        HuffTrieAcc { left, right, syms, alloc }
    }

    /// Result of one round-robin pass draining pending outbound DATA frames.
    pub struct DrainPassRes {
        pub ws: H2WState,
        pub progressed: bool,
    }

    pub fn make_drainpassres(ws: H2WState, progressed: bool) -> DrainPassRes {
        DrainPassRes { ws, progressed }
    }

    /// Result of reading one full validated frame from a transport.
    pub struct ReadFrameRes {
        pub tag: Symbol,
        pub frame: Option<H2Frame>,
        pub err_code: i64,
        pub err_detail: String,
        pub rest: String,
    }

    pub fn make_readframeres(tag: Symbol, frame: Option<H2Frame>, err_code: i64, err_detail: String, rest: String) -> ReadFrameRes {
        ReadFrameRes { tag, frame, err_code, err_detail, rest }
    }

    /// Return the 24-byte RFC 9113 client connection preface.
    pub fn acr_h2_preface() -> String {
        "PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n"
    }

    /// Encode an unsigned 16-bit integer as 2 big-endian bytes.
    // local
    fn u16_be(v: i64) -> String {
        bytes_concat(vec![bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255))])
    }

    /// Reverse an unsigned 32-bit word for network-order reads and writes.
    // local
    fn swap_u32(v: i64) -> i64 {
        (al_wrap(((v & 255) << 24)) | (al_wrap(((v & 65280) << 8)) | (((v >> 8) & 65280) | ((v >> 24) & 255))))
    }

    /// Encode an unsigned 32-bit integer as 4 big-endian bytes.
    // local
    fn u32_be(v: i64) -> String {
        bytes_u32(swap_u32(v))
    }

    /// Read an unsigned 16-bit big-endian integer from s at offset off.
    // local
    fn read_u16_be(s: String, off: i64) -> i64 {
        (al_wrap((al_at(s, off) << 8)) | al_at(s, al_wrap((off + 1))))
    }

    /// Read an unsigned 24-bit big-endian integer from s at offset off.
    // local
    fn read_u24_be(s: String, off: i64) -> i64 {
        (al_wrap((al_at(s, off) << 16)) | (al_wrap((al_at(s, al_wrap((off + 1))) << 8)) | al_at(s, al_wrap((off + 2)))))
    }

    /// Read an unsigned 32-bit big-endian integer from s at offset off.
    // local
    fn read_u32_be(s: String, off: i64) -> i64 {
        swap_u32(bytes_u32_at(s, off))
    }

    /// Read a 31-bit big-endian integer (masking the reserved MSB) from s at offset off.
    // local
    fn read_u31_be(s: String, off: i64) -> i64 {
        (read_u32_be(s, off) & 2147483647)
    }

    /// Parse a non-negative ASCII decimal integer string, returning -1 on invalid input.
    // local
    fn parse_dec_loop(s: String, i: i64, n: i64, acc: i64) -> i64 {
        if (i >= n) {
            acc
        } else {
            let c = al_at(s, i);
            if ((c < 48) || (c > 57)) {
                -1
            } else {
                parse_dec_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
            }
        }
    }

    /// Parse a non-empty ASCII decimal string into an integer, or -1 if malformed.
    // local
    fn parse_dec(s: String) -> i64 {
        let n = s.len();
        if ((n <= 0) || (n > 12)) {
            -1
        } else {
            parse_dec_loop(s, 0, n, 0)
        }
    }

    /// Return the smaller of two fixnums.
    // local
    fn fx_min(a: i64, b: i64) -> i64 {
        if (a < b) {
            a
        } else {
            b
        }
    }

    /// Return the larger of two fixnums.
    // local
    fn fx_max(a: i64, b: i64) -> i64 {
        if (a > b) {
            a
        } else {
            b
        }
    }

    /// Encode one RFC 9113 frame with 9-byte header (24-bit len, 8-bit type, 8-bit flags, 31-bit stream ID).
    pub fn acr_h2_encode_frame(ftype: i64, flags: i64, stream_id: i64, payload: String) -> String {
        let plen = payload.len();
        let sid = (stream_id & 2147483647);
        concat(u32_be((al_wrap(((plen & 16777215) << 8)) | (ftype & 255))), bytes_byte((flags & 255)), u32_be(sid), payload)
    }

    /// Validate padding length inside a PADDED DATA or HEADERS payload, returning t if valid.
    // local
    fn validate_padded_payload(ftype: i64, flags: i64, payload: String) -> bool {
        let plen = payload.len();
        let is_padded = (!((flags & 8) == 0));
        let is_prio = ((ftype == 1) && (!((flags & 32) == 0)));
        let prio_bytes = (if al_truthy(&(is_prio)) { 5 } else { 0 });
        if (!al_truthy(&(is_padded))) {
            (plen >= prio_bytes)
        } else if (plen < al_wrap((1 + prio_bytes))) {
            None
        } else {
            let pad_len = al_at(payload, 0);
            (al_wrap((1 + al_wrap((prio_bytes + pad_len)))) <= plen)
        }
    }

    /// Validate RFC 9113 stream ID, length, and flag constraints for one decoded frame.
    // local
    fn validate_h2_frame(frame: H2Frame) -> Option<(i64, String)> {
        let ftype = h2frame_ftype(frame);
        let flags = h2frame_flags(frame);
        let sid = h2frame_stream_id(frame);
        let payload = h2frame_payload(frame);
        let plen = h2frame_payload(frame).len();
        if (ftype == 0) {
            if (sid == 0) {
                cons(1, "DATA frame on stream 0")
            } else if (!(al_truthy(&(validate_padded_payload(0, flags, payload))))) {
                cons(1, "DATA pad length exceeds payload")
            } else {
                None
            }
        } else if (ftype == 1) {
            if (sid == 0) {
                cons(1, "HEADERS frame on stream 0")
            } else if (!(al_truthy(&(validate_padded_payload(1, flags, payload))))) {
                cons(1, "HEADERS pad/priority exceeds payload")
            } else {
                None
            }
        } else if (ftype == 2) {
            if (sid == 0) {
                cons(1, "PRIORITY frame on stream 0")
            } else if (!(plen == 5)) {
                cons(6, "PRIORITY frame length must be 5")
            } else {
                None
            }
        } else if (ftype == 3) {
            if (sid == 0) {
                cons(1, "RST_STREAM frame on stream 0")
            } else if (!(plen == 4)) {
                cons(6, "RST_STREAM frame length must be 4")
            } else {
                None
            }
        } else if (ftype == 4) {
            let ack = (!((flags & 1) == 0));
            if (!(sid == 0)) {
                cons(1, "SETTINGS frame on non-zero stream")
            } else if (al_truthy(&(ack)) && (!(plen == 0))) {
                cons(6, "SETTINGS ACK must have zero length")
            } else if (!(al_mod(plen, 6) == 0)) {
                cons(6, "SETTINGS length must be a multiple of 6")
            } else {
                None
            }
        } else if (ftype == 5) {
            if (sid == 0) {
                cons(1, "PUSH_PROMISE frame on stream 0")
            } else {
                None
            }
        } else if (ftype == 6) {
            if (!(sid == 0)) {
                cons(1, "PING frame on non-zero stream")
            } else if (!(plen == 8)) {
                cons(6, "PING frame length must be 8")
            } else {
                None
            }
        } else if (ftype == 7) {
            if (!(sid == 0)) {
                cons(1, "GOAWAY frame on non-zero stream")
            } else if (plen < 8) {
                cons(6, "GOAWAY frame length must be >= 8")
            } else {
                None
            }
        } else if (ftype == 8) {
            if (!(plen == 4)) {
                cons(6, "WINDOW_UPDATE frame length must be 4")
            } else if (read_u31_be(payload, 0) == 0) {
                cons(1, "WINDOW_UPDATE increment must be > 0")
            } else {
                None
            }
        } else if (ftype == 9) {
            if (sid == 0) {
                cons(1, "CONTINUATION frame on stream 0")
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Decode and validate one RFC 9113 frame from buf, enforcing max-frame-size.
    pub fn acr_h2_decode_frame(buf: String, max_frame_size: i64) -> H2FrameDecodeRes {
        let blen = buf.len();
        if (blen < 9) {
            acr_h2::H2FrameDecodeRes::H2FrameNeedMore
        } else {
            let plen = read_u24_be(buf, 0);
            let ftype = al_at(buf, 3);
            let flags = al_at(buf, 4);
            let sid = read_u31_be(buf, 5);
            if (plen > max_frame_size) {
                acr_h2::H2FrameDecodeRes::H2FrameErr(6, "frame length exceeds SETTINGS_MAX_FRAME_SIZE")
            } else if (blen < al_wrap((9 + plen))) {
                acr_h2::H2FrameDecodeRes::H2FrameNeedMore
            } else {
                let payload = (&buf[9..al_wrap((9 + plen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let rest = if (blen == al_wrap((9 + plen))) {
                    ""
                } else {
                    (&buf[al_wrap((9 + plen))..blen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                };
                let frame = make_h2frame(ftype, flags, sid, payload);
                let verr = validate_h2_frame(frame);
                if verr.is_none() {
                    acr_h2::H2FrameDecodeRes::H2FrameOk(frame, rest)
                } else {
                    acr_h2::H2FrameDecodeRes::H2FrameErr(head(verr), tail(verr))
                }
            }
        }
    }

    /// Encode a list of (id . value) settings pairs into a SETTINGS frame payload.
    // local
    fn encode_settings_loop(pairs: Vec<(i64, i64)>, acc: Vec<String>) -> String {
        if pairs.is_none() {
            bytes_concat(reverse(acc))
        } else {
            let p = head(pairs);
            let chunk = concat(u16_be(head(p)), u32_be(tail(p)));
            encode_settings_loop(tail(pairs), cons(chunk, acc))
        }
    }

    /// Build a SETTINGS frame from a list of (setting-id . value) pairs.
    pub fn acr_h2_frame_settings(pairs: Vec<(i64, i64)>) -> String {
        acr_h2_encode_frame(4, 0, 0, encode_settings_loop(pairs, None))
    }

    /// Build an empty SETTINGS ACK frame.
    pub fn acr_h2_frame_settings_ack() -> String {
        acr_h2_encode_frame(4, 1, 0, "")
    }

    /// Build a PING (ack=nil) or PING ACK (ack=t) frame with an 8-byte opaque payload.
    pub fn acr_h2_frame_ping(opaque8: String, ack: bool) -> String {
        let n = opaque8.len();
        let p8 = (if (n == 8) { opaque8 } else { (if (n > 8) { (&opaque8[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { concat(opaque8, (&"x00x00x00x00x00x00x00x00"[0..al_wrap((8 - n))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) }) });
        acr_h2_encode_frame(6, (if al_truthy(&(ack)) { 1 } else { 0 }), 0, p8)
    }

    /// Build a GOAWAY frame carrying last-stream-id, error-code, and optional debug bytes.
    pub fn acr_h2_frame_goaway(last_sid: i64, err_code: i64, debug: String) -> String {
        let payload = concat(u32_be((last_sid & 2147483647)), u32_be(err_code), debug);
        acr_h2_encode_frame(7, 0, 0, payload)
    }

    /// Build a RST_STREAM frame for stream-id with a 32-bit error code.
    pub fn acr_h2_frame_rst_stream(sid: i64, err_code: i64) -> String {
        acr_h2_encode_frame(3, 0, sid, u32_be(err_code))
    }

    /// Build a WINDOW_UPDATE frame for stream-id (0 for connection) with a 31-bit increment.
    pub fn acr_h2_frame_window_update(sid: i64, inc: i64) -> String {
        acr_h2_encode_frame(8, 0, sid, u32_be((inc & 2147483647)))
    }

    /// Strip optional PADDED bytes from a validated DATA frame payload.
    // local
    fn strip_data_padding(flags: i64, payload: String) -> String {
        if ((flags & 8) == 0) {
            payload
        } else {
            let pad_len = al_at(payload, 0);
            let plen = payload.len();
            (&payload[1..al_wrap((plen - pad_len))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Strip optional PADDED and PRIORITY fields from a validated HEADERS frame payload.
    // local
    fn strip_headers_envelope(flags: i64, payload: String) -> String {
        let is_padded = (!((flags & 8) == 0));
        let is_prio = (!((flags & 32) == 0));
        let pad_len = (if al_truthy(&(is_padded)) { al_at(payload, 0) } else { 0 });
        let start = al_wrap(((if al_truthy(&(is_padded)) { 1 } else { 0 }) + (if al_truthy(&(is_prio)) { 5 } else { 0 })));
        let end = al_wrap((payload.len() - pad_len));
        (&payload[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }

    /// Parse and validate a SETTINGS payload into H2SettingsVals (RFC 9113 Section 6.5.2).
    // local
    fn parse_settings_loop(payload: String, off: i64, plen: i64, st: H2SettingsVals) -> H2SettingsVals {
        if (off >= plen) {
            st
        } else {
            let id = read_u16_be(payload, off);
            let val = read_u32_be(payload, al_wrap((off + 2)));
            let next = al_wrap((off + 6));
            if (id == 1) {
                parse_settings_loop(payload, next, plen, h2settingsvals_with_hdr_tbl(st, val))
            } else if (id == 2) {
                if ((val == 0) || (val == 1)) {
                    parse_settings_loop(payload, next, plen, st)
                } else {
                    make_h2settingsvals(None, 1, 0, 0, 0, 0)
                }
            } else if (id == 3) {
                parse_settings_loop(payload, next, plen, h2settingsvals_with_max_streams(st, val))
            } else if (id == 4) {
                if (val > 2147483647) {
                    make_h2settingsvals(None, 3, 0, 0, 0, 0)
                } else {
                    parse_settings_loop(payload, next, plen, h2settingsvals_with_init_win(st, val))
                }
            } else if (id == 5) {
                if ((val < 16384) || (val > 16777215)) {
                    make_h2settingsvals(None, 1, 0, 0, 0, 0)
                } else {
                    parse_settings_loop(payload, next, plen, h2settingsvals_with_max_frame(st, val))
                }
            } else {
                parse_settings_loop(payload, next, plen, st)
            }
        }
    }

    /// Encode continuation octets of a multi-byte HPACK integer after the prefix byte.
    // local
    fn hpack_int_cont_loop(rem: i64, acc: Vec<String>) -> String {
        if (rem < 128) {
            bytes_concat(reverse(cons(bytes_byte(rem), acc)))
        } else {
            hpack_int_cont_loop((rem >> 7), cons(bytes_byte(((rem & 127) | 128)), acc))
        }
    }

    /// Encode non-negative integer val using RFC 7541 N-bit prefix coding ORed with prefix-bits.
    pub fn acr_h2_hpack_int_encode(val: i64, prefix_bits: i64, n: i64) -> String {
        let max_p = al_wrap((al_wrap((1 << (n & 63))) - 1));
        if (val < max_p) {
            bytes_byte((prefix_bits | val))
        } else {
            hpack_int_cont_loop(al_wrap((val - max_p)), vec![bytes_byte((prefix_bits | max_p))])
        }
    }

    /// Decode continuation octets of a multi-byte HPACK integer with 31-bit overflow protection.
    // local
    fn hpack_int_dec_loop(s: String, pos: i64, end: i64, acc: i64, shift: i64) -> HpackIntRes {
        if (pos >= end) {
            acr_h2::HpackIntRes::HpackIntErr("truncated HPACK integer")
        } else {
            let b = al_at(s, pos);
            let low7 = (b & 127);
            if ((shift > 28) || ((shift == 28) && (low7 > 7))) {
                acr_h2::HpackIntRes::HpackIntErr("HPACK integer overflow")
            } else {
                let nacc = al_wrap((acc + al_wrap((low7 << (shift & 63)))));
                if (nacc > 2147483647) {
                    acr_h2::HpackIntRes::HpackIntErr("HPACK integer exceeds 31-bit limit")
                } else if ((b & 128) == 0) {
                    acr_h2::HpackIntRes::HpackIntOk(nacc, al_wrap((pos + 1)))
                } else {
                    hpack_int_dec_loop(s, al_wrap((pos + 1)), end, nacc, al_wrap((shift + 7)))
                }
            }
        }
    }

    /// Decode an RFC 7541 N-bit prefix-coded integer from s starting at pos.
    pub fn acr_h2_hpack_int_decode(s: String, pos: i64, n: i64) -> HpackIntRes {
        let end = s.len();
        if (pos >= end) {
            acr_h2::HpackIntRes::HpackIntErr("empty input for HPACK integer")
        } else {
            let max_p = al_wrap((al_wrap((1 << (n & 63))) - 1));
            let val = (al_at(s, pos) & max_p);
            if (val < max_p) {
                acr_h2::HpackIntRes::HpackIntOk(val, al_wrap((pos + 1)))
            } else {
                hpack_int_dec_loop(s, al_wrap((pos + 1)), end, val, 0)
            }
        }
    }

    /// Return the 257-element RFC 7541 Appendix B Huffman code bit-length vector (0..255 + EOS=256).
    // local
    fn huff_bitlens_vec() -> Vec<i64> {
        vec![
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
    }

    /// Count how many Huffman symbols have each bit length 1..30.
    // local
    fn huff_count_lens(lens: Vec<i64>, i: i64, counts: Vec<i64>) -> Vec<i64> {
        if (i >= 257) {
            counts
        } else {
            let bl = al_at(lens, i);
            let c1 = i64_vec_set(counts, bl, al_wrap((al_vec_ref(counts, bl) + 1)));
            huff_count_lens(lens, al_wrap((i + 1)), c1)
        }
    }

    /// Compute the starting canonical Huffman code for each bit length 1..30.
    // local
    fn huff_next_codes(counts: Vec<i64>, bl: i64, code: i64, next_c: Vec<i64>) -> Vec<i64> {
        if (bl > 30) {
            next_c
        } else {
            let nc = al_wrap((al_wrap((code + al_vec_ref(counts, al_wrap((bl - 1))))) << 1));
            let next_c1 = i64_vec_set(next_c, bl, nc);
            huff_next_codes(counts, al_wrap((bl + 1)), nc, next_c1)
        }
    }

    /// Assign canonical Huffman codewords for symbols 0..256 in ascending symbol order.
    // local
    fn huff_assign_codes(lens: Vec<i64>, next_c: Vec<i64>, i: i64, codes: Vec<i64>) -> Vec<i64> {
        if (i >= 257) {
            codes
        } else {
            let bl = al_at(lens, i);
            let c = al_vec_ref(next_c, bl);
            let codes1 = i64_vec_set(codes, i, c);
            let next_c1 = i64_vec_set(next_c, bl, al_wrap((c + 1)));
            huff_assign_codes(lens, next_c1, al_wrap((i + 1)), codes1)
        }
    }

    /// Insert one Huffman symbol codeword into the binary decode trie, returning updated HuffTrieAcc.
    // local
    fn huff_trie_insert_bits(left: Vec<i64>, right: Vec<i64>, syms: Vec<i64>, node: i64, code: i64, bit_idx: i64, sym_2: i64, alloc: i64) -> HuffTrieAcc {
        if (bit_idx < 0) {
            make_hufftrieacc(left, right, i64_vec_set(syms, node, sym_2), alloc)
        } else {
            let b = ((code >> (bit_idx & 63)) & 1);
            let child = (if (b == 0) { al_vec_ref(left, node) } else { al_vec_ref(right, node) });
            if (child >= 0) {
                huff_trie_insert_bits(left, right, syms, child, code, al_wrap((bit_idx - 1)), sym_2, alloc)
            } else {
                let nn = alloc;
                if (b == 0) {
                    huff_trie_insert_bits(i64_vec_set(left, node, nn), right, syms, nn, code, al_wrap((bit_idx - 1)), sym_2, al_wrap((alloc + 1)))
                } else {
                    huff_trie_insert_bits(left, i64_vec_set(right, node, nn), syms, nn, code, al_wrap((bit_idx - 1)), sym_2, al_wrap((alloc + 1)))
                }
            }
        }
    }

    /// Populate the Huffman decode trie for all 257 symbols (0..255 + EOS=256).
    // local
    fn huff_trie_build(codes: Vec<i64>, lens: Vec<i64>, left: Vec<i64>, right: Vec<i64>, syms: Vec<i64>, i: i64, alloc: i64) -> HuffTrieAcc {
        if (i >= 257) {
            make_hufftrieacc(left, right, syms, alloc)
        } else {
            let acc1 = huff_trie_insert_bits(left, right, syms, 0, al_vec_ref(codes, i), al_wrap((al_at(lens, i) - 1)), i, alloc);
            huff_trie_build(codes, lens, hufftrieacc_left(acc1), hufftrieacc_right(acc1), hufftrieacc_syms(acc1), al_wrap((i + 1)), hufftrieacc_alloc(acc1))
        }
    }

    /// Construct the complete RFC 7541 Appendix B Huffman encode and decode tables.
    // local
    fn build_huff_table() -> H2HuffTable {
        let lens = huff_bitlens_vec();
        let counts = huff_count_lens(lens, 0, vec![0; (32) as usize]);
        let next_c = huff_next_codes(counts, 1, 0, vec![0; (32) as usize]);
        let codes = huff_assign_codes(lens, next_c, 0, vec![0; (257) as usize]);
        let tacc = huff_trie_build(codes, lens, vec![-1; (520) as usize], vec![-1; (520) as usize], vec![-1; (520) as usize], 0, 1);
        make_h2hufftable(
            codes,
            lens,
            hufftrieacc_left(tacc),
            hufftrieacc_right(tacc),
            hufftrieacc_syms(tacc)
        )
    }

    /// Drain the up-to-four trailing bytes (lowest byte first) and join output once.
    // local
    fn huff_finish(word: i64, n: i64, out: Vec<String>) -> String {
        if (n == 0) {
            bytes_concat(reverse(out))
        } else {
            huff_finish((word >> 8), al_wrap((n - 1)), cons(bytes_byte(word), out))
        }
    }

    /// Encode full words without a temporary per input byte; the accumulator holds at most 61 bits.
    // local
    fn huff_encode_loop(s: String, i: i64, n: i64, codes: Vec<i64>, lens: Vec<i64>, acc: i64, nbits: i64, out: Vec<String>) -> String {
        if (i >= n) {
            let pad = (al_wrap((0 - nbits)) & 7);
            let tail_2 = (al_wrap((acc << (pad & 63))) | al_wrap((al_wrap((1 << (pad & 63))) - 1)));
            let bits = al_wrap((nbits + pad));
            if (bits == 0) {
                huff_finish(0, 0, out)
            } else {
                huff_finish(swap_u32(al_wrap((tail_2 << (al_wrap((32 - bits)) & 63)))), (bits >> 3), out)
            }
        } else {
            let b = al_at(s, i);
            let bl = al_at(lens, b);
            let acc1 = (al_wrap((acc << (bl & 63))) | al_vec_ref(codes, b));
            let nb1 = al_wrap((nbits + bl));
            if (nb1 < 32) {
                huff_encode_loop(s, al_wrap((i + 1)), n, codes, lens, acc1, nb1, out)
            } else {
                let rem = al_wrap((nb1 - 32));
                let word = ((acc1 >> (rem & 63)) & 4294967295);
                huff_encode_loop(s, al_wrap((i + 1)), n, codes, lens, (acc1 & al_wrap((al_wrap((1 << (rem & 63))) - 1))), rem, cons(u32_be(word), out))
            }
        }
    }

    /// Encode s using a prebuilt RFC 7541 Appendix B Huffman table.
    // local
    fn huff_encode_with_table(ht: H2HuffTable, s: String) -> String {
        huff_encode_loop(s, 0, s.len(), h2hufftable_codes(ht), h2hufftable_lens(ht), 0, 0, None)
    }

    /// Encode s using RFC 7541 Appendix B Huffman coding.
    pub fn acr_h2_huffman_encode(s: String) -> String {
        huff_encode_with_table(build_huff_table(), s)
    }

    /// Traverse the trie within each input byte, carrying scalar state across byte boundaries.
    /// Check the output limit before accepting each symbol, even when the word is not yet flushed.
    // local
    fn huff_decode_loop(s: String, i: i64, n: i64, oct: i64, bit_idx: i64, node: i64, bits_in_sym: i64, all_ones: bool, left: Vec<i64>, right: Vec<i64>, syms: Vec<i64>, word: i64, out: Vec<String>, count: i64, limit: i64) -> HpackStrRes {
        if (bit_idx < 0) {
            if (i >= n) {
                if ((bits_in_sym <= 7) && ((bits_in_sym == 0) || al_truthy(&(all_ones)))) {
                    acr_h2::HpackStrRes::HpackStrOk(huff_finish(word, (count & 3), out), n)
                } else {
                    acr_h2::HpackStrRes::HpackStrErr("invalid HPACK Huffman string")
                }
            } else {
                huff_decode_loop(s, al_wrap((i + 1)), n, al_at(s, i), 7, node, bits_in_sym, all_ones, left, right, syms, word, out, count, limit)
            }
        } else {
            let b = ((oct >> (bit_idx & 63)) & 1);
            let next = (if (b == 0) { al_vec_ref(left, node) } else { al_vec_ref(right, node) });
            let bit1 = al_wrap((bit_idx - 1));
            if (next < 0) {
                acr_h2::HpackStrRes::HpackStrErr("invalid HPACK Huffman string")
            } else {
                let symbol = al_vec_ref(syms, next);
                if (symbol == 256) {
                    acr_h2::HpackStrRes::HpackStrErr("invalid HPACK Huffman string")
                } else if (symbol < 0) {
                    huff_decode_loop(s, i, n, oct, bit1, next, al_wrap((bits_in_sym + 1)), (if al_truthy(&(all_ones)) { (b == 1) } else { None }), left, right, syms, word, out, count, limit)
                } else if (count >= limit) {
                    acr_h2::HpackStrRes::HpackStrErr(hpack_list_err())
                } else {
                    let slot = (count & 3);
                    let word1 = (word | al_wrap((symbol << (al_wrap((slot << 3)) & 63))));
                    if (slot == 3) {
                        huff_decode_loop(s, i, n, oct, bit1, 0, 0, true, left, right, syms, 0, cons(bytes_u32(word1), out), al_wrap((count + 1)), limit)
                    } else {
                        huff_decode_loop(s, i, n, oct, bit1, 0, 0, true, left, right, syms, word1, out, al_wrap((count + 1)), limit)
                    }
                }
            }
        }
    }

    /// Decode directly from a checked input range, allowing at most limit decoded bytes.
    // local
    fn huff_decode_bounded(ht: H2HuffTable, s: String, start: i64, end: i64, limit: i64) -> HpackStrRes {
        huff_decode_loop(s, start, end, 0, -1, 0, 0, true, h2hufftable_trie_left(ht), h2hufftable_trie_right(ht), h2hufftable_trie_sym(ht), 0, None, 0, limit)
    }

    /// Decode a Huffman-encoded string using a prebuilt RFC 7541 Appendix B Huffman table.
    // local
    fn huff_decode_with_table(ht: H2HuffTable, s: String) -> Option<String> {
        match huff_decode_bounded(ht, s, 0, s.len(), al_wrap((s.len() * 2))) {
            acr_h2::HpackStrRes::HpackStrOk(v, np) => {
                v
            }
            acr_h2::HpackStrRes::HpackStrErr(detail) => {
                None
            }
        }
    }

    /// Decode an RFC 7541 Appendix B Huffman-encoded byte string, returning nil on invalid code or padding.
    pub fn acr_h2_huffman_decode(s: String) -> Option<String> {
        huff_decode_with_table(build_huff_table(), s)
    }

    /// RFC 7541 Appendix A in wire-index order; slot zero is not a valid index.
    // local
    fn hpack_static_entries() -> Vec<(String, String)> {
        vec![""(""), ":authority"(""), ":method"("GET"), ":method"("POST"), ":path"("/"), ":path"("/index.html"), ":scheme"("http"), ":scheme"("https"), ":status"("200"), ":status"("204"), ":status"("206"), ":status"("304"), ":status"("400"), ":status"("404"), ":status"("500"), "accept-charset"(""), "accept-encoding"("gzip, deflate"), "accept-language"(""), "accept-ranges"(""), "accept"(""), "access-control-allow-origin"(""), "age"(""), "allow"(""), "authorization"(""), "cache-control"(""), "content-disposition"(""), "content-encoding"(""), "content-language"(""), "content-length"(""), "content-location"(""), "content-range"(""), "content-type"(""), "cookie"(""), "date"(""), "etag"(""), "expect"(""), "expires"(""), "from"(""), "host"(""), "if-match"(""), "if-modified-since"(""), "if-none-match"(""), "if-range"(""), "if-unmodified-since"(""), "last-modified"(""), "link"(""), "location"(""), "max-forwards"(""), "proxy-authenticate"(""), "proxy-authorization"(""), "range"(""), "referer"(""), "refresh"(""), "retry-after"(""), "server"(""), "set-cookie"(""), "strict-transport-security"(""), "transfer-encoding"(""), "user-agent"(""), "vary"(""), "via"(""), "www-authenticate"("")]
    }

    /// Build the name-to-first-index lookup once when creating a context, from the wire table.
    // local
    fn hpack_index_names(idx: i64, names: HashMap<String, i64>) -> HashMap<String, i64> {
        if (idx == 0) {
            names
        } else {
            hpack_index_names(al_wrap((idx - 1)), map_put(names, head(al_at(hpack_static_entries(), idx)), idx))
        }
    }

    /// Compute the RFC 7541 Section 4.1 size of a dynamic table entry (name + value + 32).
    // local
    fn hpack_entry_size(name: String, val: String) -> i64 {
        al_wrap((al_wrap((name.len() + val.len())) + 32))
    }

    /// Construct a fresh HPACK context with the given initial and protocol max dynamic table size.
    pub fn acr_h2_hpack_new(max_table_size: i64) -> HpackCtx {
        make_hpackctx(
            None,
            0,
            max_table_size,
            max_table_size,
            build_huff_table(),
            -1,
            hpack_index_names(61, HashMap::new())
        )
    }

    /// Drop the oldest (last) entry from a non-empty dynamic table entry list.
    // local
    fn drop_last_entry(xs: Vec<(String, String)>, acc: Vec<(String, String)>) -> (Vec<(String, String)>, (String, String)) {
        if tail(xs).is_none() {
            cons(reverse(acc), head(xs))
        } else {
            drop_last_entry(tail(xs), cons(head(xs), acc))
        }
    }

    /// Evict oldest entries until dynamic table size fits within target-max.
    // local
    fn hpack_evict(entries: Vec<(String, String)>, sz: i64, target_max: i64) -> (Vec<(String, String)>, i64) {
        if ((sz <= target_max) || entries.is_none()) {
            cons(entries, sz)
        } else {
            let dropped = drop_last_entry(entries, None);
            let rest = head(dropped);
            let last_e = tail(dropped);
            let esz = hpack_entry_size(head(last_e), tail(last_e));
            hpack_evict(rest, al_wrap((sz - esz)), target_max)
        }
    }

    /// Update the HPACK context's active max dynamic table size, evicting entries as needed.
    pub fn acr_h2_hpack_set_max_size(ctx: HpackCtx, new_max: i64) -> HpackCtx {
        let ev = hpack_evict(hpackctx_entries(ctx), hpackctx_size(ctx), new_max);
        make_hpackctx(
            head(ev),
            tail(ev),
            new_max,
            hpackctx_proto_max_size(ctx),
            hpackctx_huff(ctx),
            hpackctx_pending_upd(ctx),
            hpackctx_static_names(ctx)
        )
    }

    /// Apply a peer SETTINGS_HEADER_TABLE_SIZE to an encoder context; a shrink evicts entries and
    /// queues the RFC 7541 Section 4.2 dynamic table size update for the next header block.
    pub fn acr_h2_hpack_set_proto_max(ctx: HpackCtx, proto_max: i64) -> HpackCtx {
        let old_max = hpackctx_max_size(ctx);
        let eff_max = fx_min(old_max, proto_max);
        let ev = hpack_evict(hpackctx_entries(ctx), hpackctx_size(ctx), eff_max);
        let pend = (if (eff_max == old_max) { hpackctx_pending_upd(ctx) } else { eff_max });
        make_hpackctx(
            head(ev),
            tail(ev),
            eff_max,
            proto_max,
            hpackctx_huff(ctx),
            pend,
            hpackctx_static_names(ctx)
        )
    }

    /// Insert (name . val) at the front of the HPACK dynamic table per RFC 7541 Section 4.4.
    // local
    fn hpack_insert(ctx: HpackCtx, name: String, val: String) -> HpackCtx {
        let esz = hpack_entry_size(name, val);
        let msz = hpackctx_max_size(ctx);
        let pmsz = hpackctx_proto_max_size(ctx);
        let ht = hpackctx_huff(ctx);
        if (esz > msz) {
            make_hpackctx(None, 0, msz, pmsz, ht, hpackctx_pending_upd(ctx), hpackctx_static_names(ctx))
        } else {
            let ev = hpack_evict(hpackctx_entries(ctx), hpackctx_size(ctx), al_wrap((msz - esz)));
            make_hpackctx(
                cons(cons(name, val), head(ev)),
                al_wrap((tail(ev) + esz)),
                msz,
                pmsz,
                ht,
                hpackctx_pending_upd(ctx),
                hpackctx_static_names(ctx)
            )
        }
    }

    /// Fetch entry at 0-based offset k in a list of (name . val) pairs, or nil if out of range.
    // local
    fn list_nth_entry(xs: Vec<(String, String)>, k: i64) -> Option<(String, String)> {
        if xs.is_none() {
            None
        } else if (k == 0) {
            head(xs)
        } else {
            list_nth_entry(tail(xs), al_wrap((k - 1)))
        }
    }

    /// Look up 1-based HPACK index across static (1..61) and dynamic (62..) tables.
    // local
    fn hpack_table_get(ctx: HpackCtx, idx: i64) -> Option<(String, String)> {
        if (idx <= 0) {
            None
        } else if (idx <= 61) {
            al_at(hpack_static_entries(), idx)
        } else {
            list_nth_entry(hpackctx_entries(ctx), al_wrap((idx - 62)))
        }
    }

    /// Check only the selected name's contiguous entries (at most seven, for :status).
    // local
    fn hpack_static_exact(name: String, val: String, idx: i64) -> i64 {
        if (idx > 61) {
            0
        } else {
            let entry = al_at(hpack_static_entries(), idx);
            if (!(head(entry) == name)) {
                0
            } else if (tail(entry) == val) {
                idx
            } else {
                hpack_static_exact(name, val, al_wrap((idx + 1)))
            }
        }
    }

    /// Search dynamic table entries starting at index idx for exact or name-only match.
    // local
    fn hpack_find_dynamic(xs: Vec<(String, String)>, name: String, val: String, idx: i64, name_idx: i64) -> (i64, bool) {
        if xs.is_none() {
            cons(name_idx, None)
        } else {
            let e = head(xs);
            if (head(e) == name) {
                if (tail(e) == val) {
                    cons(idx, true)
                } else {
                    hpack_find_dynamic(tail(xs), name, val, al_wrap((idx + 1)), (if (name_idx == 0) { idx } else { name_idx }))
                }
            } else {
                hpack_find_dynamic(tail(xs), name, val, al_wrap((idx + 1)), name_idx)
            }
        }
    }

    /// Search static then dynamic table for (name . val), returning (cons index exact-match-p).
    // local
    fn hpack_find(ctx: HpackCtx, name: String, val: String) -> (i64, bool) {
        let first = al_map_get_or(hpackctx_static_names(ctx), name, 0);
        let exact = (if (first == 0) { 0 } else { hpack_static_exact(name, val, first) });
        if (exact > 0) {
            cons(exact, true)
        } else {
            hpack_find_dynamic(hpackctx_entries(ctx), name, val, 62, first)
        }
    }

    /// Add the HPACK literal's prefix and body to the reverse wire list without copying the body.
    // local
    fn hpack_encode_str(ht: H2HuffTable, s: String, use_huffman: bool, acc: Vec<String>) -> Vec<String> {
        let hs = (if al_truthy(&(use_huffman)) { huff_encode_with_table(ht, s) } else { s });
        if (hs.len() < s.len()) {
            cons(hs, cons(acr_h2_hpack_int_encode(hs.len(), 128, 7), acc))
        } else {
            cons(s, cons(acr_h2_hpack_int_encode(s.len(), 0, 7), acc))
        }
    }

    /// Encode header list sequentially, threading updated HpackCtx.
    // local
    fn hpack_encode_loop(ctx: HpackCtx, hdrs: Vec<(String, String)>, use_huffman: bool, acc: Vec<String>) -> (String, HpackCtx) {
        if hdrs.is_none() {
            cons(bytes_concat(reverse(acc)), ctx)
        } else {
            let h = head(hdrs);
            let name = head(h);
            let val = tail(h);
            let found = hpack_find(ctx, name, val);
            let idx = head(found);
            let exact = tail(found);
            let ht = hpackctx_huff(ctx);
            if al_truthy(&(exact)) {
                let wire = acr_h2_hpack_int_encode(idx, 128, 7);
                hpack_encode_loop(ctx, tail(hdrs), use_huffman, cons(wire, acc))
            } else if (idx > 0) {
                let chunks = hpack_encode_str(ht, val, use_huffman, cons(acr_h2_hpack_int_encode(idx, 64, 6), acc));
                let ctx1 = hpack_insert(ctx, name, val);
                hpack_encode_loop(ctx1, tail(hdrs), use_huffman, chunks)
            } else {
                let name_chunks = hpack_encode_str(ht, name, use_huffman, cons(bytes_byte(64), acc));
                let chunks = hpack_encode_str(ht, val, use_huffman, name_chunks);
                let ctx1 = hpack_insert(ctx, name, val);
                hpack_encode_loop(ctx1, tail(hdrs), use_huffman, chunks)
            }
        }
    }

    /// Encode a list of (name . value) header pairs into an HPACK header block, returning (cons wire ctx).
    pub fn acr_h2_hpack_encode(ctx: HpackCtx, headers: Vec<(String, String)>, use_huffman: bool) -> (String, HpackCtx) {
        let pend = hpackctx_pending_upd(ctx);
        if (pend < 0) {
            hpack_encode_loop(ctx, headers, use_huffman, None)
        } else {
            let ctx1 = make_hpackctx(
                hpackctx_entries(ctx),
                hpackctx_size(ctx),
                hpackctx_max_size(ctx),
                hpackctx_proto_max_size(ctx),
                hpackctx_huff(ctx),
                -1,
                hpackctx_static_names(ctx)
            );
            hpack_encode_loop(ctx1, headers, use_huffman, vec![acr_h2_hpack_int_encode(pend, 32, 5)])
        }
    }

    /// Error detail for a decoded header list past acr-h2-max-header-list.
    // local
    fn hpack_list_err() -> String {
        "HPACK decoded header list exceeds acr-h2-max-header-list"
    }

    /// Decode an HPACK string literal (raw or Huffman-coded) starting at pos in block, failing closed
    /// before slicing or decoding once its decoded length would exceed budget bytes.
    // local
    fn hpack_decode_str(ht: H2HuffTable, block: String, pos: i64, budget: i64) -> HpackStrRes {
        let blen = block.len();
        if (pos >= blen) {
            acr_h2::HpackStrRes::HpackStrErr("truncated HPACK string")
        } else if (budget < 0) {
            acr_h2::HpackStrRes::HpackStrErr(hpack_list_err())
        } else {
            let is_huff = (!((al_at(block, pos) & 128) == 0));
            match acr_h2_hpack_int_decode(block, pos, 7) {
                acr_h2::HpackIntRes::HpackIntErr(detail) => {
                    acr_h2::HpackStrRes::HpackStrErr(detail)
                }
                acr_h2::HpackIntRes::HpackIntOk(slen, p1) => {
                    if (al_wrap((p1 + slen)) > blen) {
                        acr_h2::HpackStrRes::HpackStrErr("HPACK string exceeds header block")
                    } else if (!al_truthy(&(is_huff))) {
                        if (slen > budget) {
                            acr_h2::HpackStrRes::HpackStrErr(hpack_list_err())
                        } else {
                            acr_h2::HpackStrRes::HpackStrOk(
                                (&block[p1..al_wrap((p1 + slen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                                al_wrap((p1 + slen))
                            )
                        }
                    } else if (al_wrap((slen * 8)) > al_wrap((al_wrap((budget * 30)) + 7))) {
                        acr_h2::HpackStrRes::HpackStrErr(hpack_list_err())
                    } else {
                        huff_decode_bounded(ht, block, p1, al_wrap((p1 + slen)), budget)
                    }
                }
            }
        }
    }

    /// Remaining decoded bytes available to the next field's name and value under the list bound.
    // local
    fn hpack_field_budget(used: i64) -> i64 {
        al_wrap((al_wrap((acr_h2_max_header_list() - used)) - 32))
    }

    /// Decode literal header field name+value (incremental, without-indexing, or never-indexed).
    // local
    fn hpack_decode_literal(ctx: HpackCtx, block: String, pos: i64, prefix_bits: i64, do_index: bool, acc: Vec<(String, String)>, used: i64) -> HpackDecodeRes {
        let ht = hpackctx_huff(ctx);
        match acr_h2_hpack_int_decode(block, pos, prefix_bits) {
            acr_h2::HpackIntRes::HpackIntErr(detail) => {
                acr_h2::HpackDecodeRes::HpackErr(detail)
            }
            acr_h2::HpackIntRes::HpackIntOk(name_idx, p1) => {
                if (name_idx > 0) {
                    let entry = hpack_table_get(ctx, name_idx);
                    if entry.is_none() {
                        acr_h2::HpackDecodeRes::HpackErr("HPACK literal name index out of bounds")
                    } else {
                        match hpack_decode_str(ht, block, p1, al_wrap((hpack_field_budget(used) - head(entry).len()))) {
                            acr_h2::HpackStrRes::HpackStrErr(detail) => {
                                acr_h2::HpackDecodeRes::HpackErr(detail)
                            }
                            acr_h2::HpackStrRes::HpackStrOk(val, p2) => {
                                hpack_decode_insert_emit(ctx, block, p2, head(entry), val, do_index, acc, used)
                            }
                        }
                    }
                } else {
                    match hpack_decode_str(ht, block, p1, hpack_field_budget(used)) {
                        acr_h2::HpackStrRes::HpackStrErr(detail) => {
                            acr_h2::HpackDecodeRes::HpackErr(detail)
                        }
                        acr_h2::HpackStrRes::HpackStrOk(name, p2) => {
                            match hpack_decode_str(ht, block, p2, al_wrap((hpack_field_budget(used) - name.len()))) {
                                acr_h2::HpackStrRes::HpackStrErr(detail) => {
                                    acr_h2::HpackDecodeRes::HpackErr(detail)
                                }
                                acr_h2::HpackStrRes::HpackStrOk(val, p3) => {
                                    hpack_decode_insert_emit(ctx, block, p3, name, val, do_index, acc, used)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// Check one decoded literal against the header list bound before any dynamic table insertion,
    /// then index it (when do-index) and append it.
    // local
    fn hpack_decode_insert_emit(ctx: HpackCtx, block: String, pos: i64, name: String, val: String, do_index: bool, acc: Vec<(String, String)>, used: i64) -> HpackDecodeRes {
        if (al_wrap((used + hpack_entry_size(name, val))) > acr_h2_max_header_list()) {
            acr_h2::HpackDecodeRes::HpackErr(hpack_list_err())
        } else {
            hpack_decode_emit((if al_truthy(&(do_index)) { hpack_insert(ctx, name, val) } else { ctx }), block, pos, block.len(), name, val, acc, used)
        }
    }

    /// Decoded header list bound (RFC 7541 Section 4.1 sizes: name + value + 32 per field). Indexed
    /// references to one large dynamic entry would otherwise expand a 256 KiB block into gigabytes of
    /// repeated fields (an HPACK bomb), so decoding fails closed past this many bytes.
    pub fn acr_h2_max_header_list() -> i64 {
        65536
    }

    /// Append one decoded field, failing closed once the decoded header list exceeds its bound.
    // local
    fn hpack_decode_emit(ctx: HpackCtx, block: String, pos: i64, blen: i64, name: String, val: String, acc: Vec<(String, String)>, used: i64) -> HpackDecodeRes {
        let used1 = al_wrap((used + hpack_entry_size(name, val)));
        if (used1 > acr_h2_max_header_list()) {
            acr_h2::HpackDecodeRes::HpackErr(hpack_list_err())
        } else {
            hpack_decode_loop(ctx, block, pos, blen, -1, cons(cons(name, val), acc), used1)
        }
    }

    /// Decode an HPACK header block byte-by-byte, enforcing RFC 7541 rules, size update placement, a bound
    /// on consecutive leading dynamic table size updates (upds-left: -1 after any field), and the
    /// acr-h2-max-header-list budget (used) that bounds dynamic-table bombs before they allocate.
    // local
    fn hpack_decode_loop(ctx: HpackCtx, block: String, pos: i64, blen: i64, upds_left: i64, acc: Vec<(String, String)>, used: i64) -> HpackDecodeRes {
        if (pos >= blen) {
            acr_h2::HpackDecodeRes::HpackOk(reverse(acc), ctx)
        } else {
            let b = al_at(block, pos);
            if (!((b & 128) == 0)) {
                match acr_h2_hpack_int_decode(block, pos, 7) {
                    acr_h2::HpackIntRes::HpackIntErr(detail) => {
                        acr_h2::HpackDecodeRes::HpackErr(detail)
                    }
                    acr_h2::HpackIntRes::HpackIntOk(idx, p1) => {
                        let entry = hpack_table_get(ctx, idx);
                        if entry.is_none() {
                            acr_h2::HpackDecodeRes::HpackErr("HPACK indexed field out of bounds")
                        } else {
                            hpack_decode_emit(ctx, block, p1, blen, head(entry), tail(entry), acc, used)
                        }
                    }
                }
            } else if (!((b & 64) == 0)) {
                hpack_decode_literal(ctx, block, pos, 6, true, acc, used)
            } else if (!((b & 32) == 0)) {
                if (upds_left < 0) {
                    acr_h2::HpackDecodeRes::HpackErr("HPACK dynamic table size update after header field")
                } else if (upds_left == 0) {
                    acr_h2::HpackDecodeRes::HpackErr("too many HPACK dynamic table size updates")
                } else {
                    match acr_h2_hpack_int_decode(block, pos, 5) {
                        acr_h2::HpackIntRes::HpackIntErr(detail) => {
                            acr_h2::HpackDecodeRes::HpackErr(detail)
                        }
                        acr_h2::HpackIntRes::HpackIntOk(nsz, p1) => {
                            if (nsz > hpackctx_proto_max_size(ctx)) {
                                acr_h2::HpackDecodeRes::HpackErr("HPACK dynamic table size update exceeds protocol max")
                            } else {
                                hpack_decode_loop(acr_h2_hpack_set_max_size(ctx, nsz), block, p1, blen, al_wrap((upds_left - 1)), acc, used)
                            }
                        }
                    }
                }
            } else {
                hpack_decode_literal(ctx, block, pos, 4, None, acc, used)
            }
        }
    }

    /// Decode an RFC 7541 HPACK header block, returning HpackOk(headers, updated-ctx) or HpackErr.
    pub fn acr_h2_hpack_decode(ctx: HpackCtx, block: String) -> HpackDecodeRes {
        hpack_decode_loop(ctx, block, 0, block.len(), 32, None, 0)
    }

    /// Wrap a lib/acr_net.aln TCP socket descriptor in a pluggable H2Transport.
    pub fn acr_h2_tcp_transport(fd: i64) -> H2Transport {
        acr_h2::H2Transport::H2TcpTransport(fd)
    }

    /// Actor loop backing a closure-based pluggable H2Transport; only the owns-close actor invokes cfn
    /// so the underlying descriptor is closed exactly once.
    /// The !e parameter publishes the closures' capabilities, so each call is statically effect-checked.
    // local
    // !caps: (!io !actors !e)
    fn h2_closure_tr_loop(rfn: impl Fn(i64, i64) -> Option<String>, wfn: impl Fn(String, i64) -> Option<i64>, cfn: impl Fn() -> bool, owns_close: bool) -> Symbol {
        let tself = self_();
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_h2::H2TransportCmd::H2TrRead(reply_to, max_bytes, timeout_ms) => {
                send(reply_to, acr_h2::H2TransportReply::H2TrReadRes(tself, rfn(max_bytes, timeout_ms)));
                h2_closure_tr_loop(rfn, wfn, cfn, owns_close)
            }
            acr_h2::H2TransportCmd::H2TrWrite(reply_to, data, timeout_ms) => {
                send(reply_to, acr_h2::H2TransportReply::H2TrWriteRes(tself, wfn(data, timeout_ms)));
                h2_closure_tr_loop(rfn, wfn, cfn, owns_close)
            }
            acr_h2::H2TransportCmd::H2TrClose(reply_to) => {
                send(
                    reply_to,
                    acr_h2::H2TransportReply::H2TrCloseRes(tself, (if al_truthy(&(owns_close)) { cfn() } else { true }))
                );
                sym("closed")
            }
        }
    }

    /// Construct a full-duplex pluggable H2Transport from read, write, and close closures (e.g. TLS 1.3 ALPN h2).
    // !caps: (!io !actors !e)
    pub fn acr_h2_make_transport(rfn: impl Fn(i64, i64) -> Option<String>, wfn: impl Fn(String, i64) -> Option<i64>, cfn: impl Fn() -> bool) -> H2Transport {
        let r_actor = spawn(
            (|| {
                h2_closure_tr_loop(rfn, wfn, cfn, None)
            }),
            None
        );
        let w_actor = spawn(
            (|| {
                h2_closure_tr_loop(rfn, wfn, cfn, true)
            }),
            None
        );
        acr_h2::H2Transport::H2ActorTransport(r_actor, w_actor)
    }

    /// Perform one read on H2Transport tr; a negative timeout-ms waits indefinitely (idle connections).
    // local
    // !caps: (!io !actors)
    fn transport_read(tr: H2Transport, max_bytes: i64, timeout_ms: i64) -> Option<String> {
        match tr {
            acr_h2::H2Transport::H2TcpTransport(fd) => {
                net::acr_tcp_read_opt(fd, max_bytes, timeout_ms)
            }
            acr_h2::H2Transport::H2ActorTransport(reader, _writer) => {
                let me = self_();
                send(reader, acr_h2::H2TransportCmd::H2TrRead(me, max_bytes, timeout_ms));
                if (timeout_ms < 0) {
                    let __xar_msg = recv(); // recv-match
                    if (matches!(__xar_msg, acr_h2::H2TransportReply::H2TrReadRes(..)) &&
                        (|from, data| (from == reader))(__xar_msg.from, __xar_msg.data)) {
                        let from = __xar_msg.from;
                        let data = __xar_msg.data;
                        data
                    } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
                        (|p| (p == reader))(head(tail(__xar_msg)))) {
                        let p = head(tail(__xar_msg));
                        None
                    } else {
                        None
                    }
                } else {
                    let __xar_msg = recv_timeout(al_wrap((timeout_ms + 5000))); // recv-match
                    match __xar_msg {
                        None => {
                            None
                        }
                        Some(__xar_m) => {
                            if (matches!(__xar_m, acr_h2::H2TransportReply::H2TrReadRes(..)) &&
                                (|from, data| (from == reader))(__xar_m.from, __xar_m.data)) {
                                let from = __xar_m.from;
                                let data = __xar_m.data;
                                data
                            } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                                (|p| (p == reader))(head(tail(__xar_m)))) {
                                let p = head(tail(__xar_m));
                                None
                            } else {
                                None
                            }
                        }
                    }
                }
            }
        }
    }

    /// Monitor an actor-backed transport's read actor once per frame-reader actor, so a read actor that
    /// exits on close (before answering a pending read) wakes the indefinitely blocked reader.
    // local
    // !caps: !actors
    fn transport_watch(tr: H2Transport) -> bool {
        match tr {
            acr_h2::H2Transport::H2ActorTransport(reader, _writer) => {
                monitor(reader);
                true
            }
            _ => {
                None
            }
        }
    }

    /// Perform one write on H2Transport tr.
    // local
    // !caps: (!io !actors)
    fn transport_write(tr: H2Transport, data: String, timeout_ms: i64) -> Option<i64> {
        match tr {
            acr_h2::H2Transport::H2TcpTransport(fd) => {
                net::acr_tcp_write_opt(fd, data, timeout_ms)
            }
            acr_h2::H2Transport::H2ActorTransport(_reader, writer) => {
                let me = self_();
                send(writer, acr_h2::H2TransportCmd::H2TrWrite(me, data, timeout_ms));
                let __xar_msg = recv_timeout(al_wrap((fx_max(timeout_ms, 0) + 5000))); // recv-match
                match __xar_msg {
                    None => {
                        None
                    }
                    Some(__xar_m) => {
                        match __xar_m {
                            acr_h2::H2TransportReply::H2TrWriteRes(from, wrote) if (from == writer) => {
                                wrote
                            }
                            _ => None
                        }
                    }
                }
            }
        }
    }

    /// Close H2Transport tr: the writer actor closes the descriptor, then the reader is told to exit.
    // local
    // !caps: (!io !actors)
    fn transport_close(tr: H2Transport) -> bool {
        match tr {
            acr_h2::H2Transport::H2TcpTransport(fd) => {
                net::acr_tcp_close(fd)
            }
            acr_h2::H2Transport::H2ActorTransport(reader, writer) => {
                let me = self_();
                send(writer, acr_h2::H2TransportCmd::H2TrClose(me));
                let ok = {
                    let __xar_msg = recv_timeout(5000); // recv-match
                    match __xar_msg {
                        None => {
                            None
                        }
                        Some(__xar_m) => {
                            match __xar_m {
                                acr_h2::H2TransportReply::H2TrCloseRes(from, res) if (from == writer) => {
                                    res
                                }
                                _ => None
                            }
                        }
                    }
                };
                send(reader, acr_h2::H2TransportCmd::H2TrClose(me));
                ok
            }
        }
    }

    /// Write all bytes of data to tr, returning t on full write or nil on error/EOF.
    // local
    // !caps: (!io !actors)
    fn transport_write_all(tr: H2Transport, data: String, timeout_ms: i64) -> bool {
        let n = data.len();
        if (n == 0) {
            true
        } else {
            let wrote = transport_write(tr, data, timeout_ms);
            if wrote.is_none() {
                None
            } else if (wrote <= 0) {
                None
            } else if (wrote >= n) {
                true
            } else {
                transport_write_all(tr, (&data[wrote..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), timeout_ms)
            }
        }
    }

    /// Gather short transport reads without recopying the accumulated prefix on every read.
    // local
    // !caps: (!io !actors)
    fn transport_read_more(tr: H2Transport, rem: i64, timeout_ms: i64, chunks: Vec<String>) -> H2ExactRes {
        let chunk = transport_read(tr, fx_max(4096, rem), timeout_ms);
        if chunk.is_none() {
            acr_h2::H2ExactRes::H2ExactEof
        } else {
            let n = chunk.len();
            if (n == 0) {
                acr_h2::H2ExactRes::H2ExactEof
            } else if (n < rem) {
                transport_read_more(tr, al_wrap((rem - n)), timeout_ms, cons(chunk, chunks))
            } else {
                let last = if (n == rem) {
                    chunk
                } else {
                    (&chunk[0..rem] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                };
                acr_h2::H2ExactRes::H2ExactOk(
                    (if chunks.is_none() { last } else { bytes_concat(reverse(cons(last, chunks))) }),
                    if (n == rem) {
                        ""
                    } else {
                        (&chunk[rem..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    }
                )
            }
        }
    }

    /// Read exactly need bytes, keeping any overread separate from the concatenated payload.
    // local
    // !caps: (!io !actors)
    fn transport_read_exact(tr: H2Transport, buf: String, need: i64, timeout_ms: i64) -> H2ExactRes {
        let blen = buf.len();
        if (need == 0) {
            acr_h2::H2ExactRes::H2ExactOk("", buf)
        } else if (blen == need) {
            acr_h2::H2ExactRes::H2ExactOk(buf, "")
        } else if (blen > need) {
            acr_h2::H2ExactRes::H2ExactOk(
                (&buf[0..need] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&buf[need..blen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else {
            transport_read_more(tr, al_wrap((need - blen)), timeout_ms, (if (blen == 0) { None } else { vec![buf] }))
        }
    }

    /// Build a typed HTTP/2 response map with :status, :headers, and :body.
    pub fn acr_h2_response(status: i64, headers: HashMap<String, String>, body: String) -> H2RespMap {
        let m0 = HashMap::from([(sym(":status"), acr_h2::H2Val::H2VInt(status))]);
        let m1 = map_put(m0, sym(":headers"), acr_h2::H2Val::H2VHdrs(headers));
        let m2 = map_put(m1, sym(":body"), acr_h2::H2Val::H2VStr(body));
        m2
    }

    /// Preserve the typed H2Val patterns while sharing absent-key and wrong-tag handling.
    // macro
    pub fn h2_map_field(m: Val, k: Val, tag: Val, fallback: Val) -> Val {
        vec![sym("if"), vec![sym("has"), m, k], vec![sym("match"), vec![sym("get"), m, k], vec![vec![tag, sym("v")], sym("v")], vec![sym("_"), fallback]], fallback]
    }

    /// Extract a string field from an H2Val map, returning fallback if missing or wrong tag.
    // local
    fn h2_map_str(m: HashMap<Symbol, H2Val>, k: Symbol, fallback: String) -> String {
        h2_map_field(m, k, h2vstr, fallback)
    }

    /// Extract an integer field from an H2Val map, returning fallback if missing or wrong tag.
    // local
    fn h2_map_i64(m: HashMap<Symbol, H2Val>, k: Symbol, fallback: i64) -> i64 {
        h2_map_field(m, k, h2vint, fallback)
    }

    /// Extract a string-to-string header map from an H2Val map, returning empty map if missing.
    // local
    fn h2_map_hdrs(m: HashMap<Symbol, H2Val>, k: Symbol) -> HashMap<String, String> {
        h2_map_field(m, k, h2vhdrs, HashMap::new())
    }

    /// Return the :method string from an HTTP/2 request map.
    pub fn acr_h2_req_method(req: H2ReqMap) -> String {
        h2_map_str(req, sym(":method"), "")
    }

    /// Return the :path string from an HTTP/2 request map.
    pub fn acr_h2_req_path(req: H2ReqMap) -> String {
        h2_map_str(req, sym(":path"), "/")
    }

    /// Return the :scheme string from an HTTP/2 request map.
    pub fn acr_h2_req_scheme(req: H2ReqMap) -> String {
        h2_map_str(req, sym(":scheme"), "http")
    }

    /// Return the :authority string from an HTTP/2 request map.
    pub fn acr_h2_req_authority(req: H2ReqMap) -> String {
        h2_map_str(req, sym(":authority"), "")
    }

    /// Return the :headers map from an HTTP/2 request map.
    pub fn acr_h2_req_headers(req: H2ReqMap) -> HashMap<String, String> {
        h2_map_hdrs(req, sym(":headers"))
    }

    /// Return the :body string from an HTTP/2 request map.
    pub fn acr_h2_req_body(req: H2ReqMap) -> String {
        h2_map_str(req, sym(":body"), "")
    }

    /// Return the :status code from an HTTP/2 response map.
    pub fn acr_h2_resp_status(resp: H2RespMap) -> i64 {
        h2_map_i64(resp, sym(":status"), 200)
    }

    /// Return the :headers map from an HTTP/2 response map.
    pub fn acr_h2_resp_headers(resp: H2RespMap) -> HashMap<String, String> {
        h2_map_hdrs(resp, sym(":headers"))
    }

    /// Return the :body string from an HTTP/2 response map.
    pub fn acr_h2_resp_body(resp: H2RespMap) -> String {
        h2_map_str(resp, sym(":body"), "")
    }

    /// Return the request trailer fields (kept apart from :headers so trailers never override them).
    pub fn acr_h2_req_trailers(req: H2ReqMap) -> HashMap<String, String> {
        h2_map_hdrs(req, sym(":trailers"))
    }

    /// Build an HTTP/2 request map from decoded pseudo-headers, regular headers, trailers, and body.
    // local
    fn make_req_map(method: String, path: String, scheme: String, authority: String, headers: HashMap<String, String>, trailers: HashMap<String, String>, body: String) -> H2ReqMap {
        let m0 = HashMap::from([(sym(":method"), acr_h2::H2Val::H2VStr(method))]);
        let m1 = map_put(m0, sym(":path"), acr_h2::H2Val::H2VStr(path));
        let m2 = map_put(m1, sym(":scheme"), acr_h2::H2Val::H2VStr(scheme));
        let m3 = map_put(m2, sym(":authority"), acr_h2::H2Val::H2VStr(authority));
        let m4 = map_put(m3, sym(":headers"), acr_h2::H2Val::H2VHdrs(headers));
        let m5 = map_put(m4, sym(":trailers"), acr_h2::H2Val::H2VHdrs(trailers));
        let m6 = map_put(m5, sym(":body"), acr_h2::H2Val::H2VStr(body));
        m6
    }

    /// Return the default receive body bound (16 MiB) applied by servers and clients.
    pub fn acr_h2_default_max_body() -> i64 {
        16777216
    }

    /// Aggregate request-body bytes one connection may buffer across all of its streams before the server
    /// withholds connection-level WINDOW_UPDATE credit (16 MiB), so unread uploads cannot grow unbounded.
    pub fn acr_h2_max_conn_buffer() -> i64 {
        16777216
    }

    /// Control replies (PING ACK / SETTINGS ACK) a coordinator may hand to its writer before the writer
    /// has flushed them. Past this the peer is flooding faster than the socket drains: GOAWAY
    /// ENHANCE_YOUR_CALM (0x0b) and close instead of queueing without bound.
    pub fn acr_h2_max_pending_ctl() -> i64 {
        128
    }

    /// PING and SETTINGS frames one connection may send in total; a keep-alive peer needs a handful, so a
    /// flood past this earns GOAWAY ENHANCE_YOUR_CALM even when it drains every answer.
    pub fn acr_h2_max_ctl_frames() -> i64 {
        1024
    }

    /// Frames a reader actor may push to its coordinator before waiting for credit, and the batch size the
    /// coordinator refills after consuming. The window bounds the coordinator's mailbox under any flood.
    pub fn acr_h2_reader_window() -> i64 {
        64
    }

    /// Frames a coordinator consumes before granting the reader another batch of credit.
    // local
    fn reader_refill() -> i64 {
        32
    }

    /// Check field-name bytes from i: no control/space/DEL/non-ASCII, uppercase, or colon.
    // local
    fn hdr_name_ok_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else {
            let c = al_at(s, i);
            if ((c <= 32) || (c >= 127) || ((c >= 65) && (c <= 90)) || (c == 58)) {
                None
            } else {
                hdr_name_ok_loop(s, al_wrap((i + 1)), n)
            }
        }
    }

    /// Return t when name is a valid lowercase field name, or a pseudo-header with a valid suffix.
    // local
    fn hdr_name_ok(name: String) -> bool {
        let n = name.len();
        if (n == 0) {
            None
        } else if (al_at(name, 0) == 58) {
            (if (n > 1) { hdr_name_ok_loop(name, 1, n) } else { None })
        } else {
            hdr_name_ok_loop(name, 0, n)
        }
    }

    /// Check field-value bytes from i for NUL, CR, or LF.
    // local
    fn hdr_value_ok_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else {
            let c = al_at(s, i);
            if ((c == 0) || (c == 10) || (c == 13)) {
                None
            } else {
                hdr_value_ok_loop(s, al_wrap((i + 1)), n)
            }
        }
    }

    /// Return t for space or horizontal tab.
    // local
    fn hdr_ws_p(c: i64) -> bool {
        ((c == 32) || (c == 9))
    }

    /// Return t when a field value has no NUL/CR/LF and no leading or trailing whitespace.
    // local
    fn hdr_value_ok(v: String) -> bool {
        let n = v.len();
        if (n == 0) {
            true
        } else {
            if (!(al_truthy(&(hdr_ws_p(al_at(v, 0)))))) {
                if (!(al_truthy(&(hdr_ws_p(al_at(v, al_wrap((n - 1)))))))) {
                    hdr_value_ok_loop(v, 0, n)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }

    /// Return t for connection-specific fields that RFC 9113 Section 8.2.2 forbids in HTTP/2.
    // local
    fn conn_specific_hdr_p(k: String) -> bool {
        (
            (k == "connection") ||
            (
                (k == "transfer-encoding") ||
                ((k == "keep-alive") || ((k == "proxy-connection") || (k == "upgrade")))
            )
        )
    }

    /// Parse a 3-digit :status value into 100..599, or -1 when malformed.
    // local
    fn parse_status(v: String) -> i64 {
        if (!(v.len() == 3)) {
            -1
        } else {
            let n = parse_dec(v);
            if ((n >= 100) && (n <= 599)) {
                n
            } else {
                -1
            }
        }
    }

    /// Separator for a repeated regular field: cookie joins with "; " (RFC 9113 Section 8.2.3), set-cookie
    /// joins with LF (never valid inside a value, so the split is lossless), and others join with ", ".
    // local
    fn hdr_join_sep(k: String) -> String {
        if (k == "cookie") {
            "; "
        } else if (k == "set-cookie") {
            "\n"
        } else {
            ", "
        }
    }

    /// Record one regular field value, newest first, so repeated fields are joined once (linear time).
    // local
    fn hdr_frag_add(frags: HashMap<String, Vec<String>>, k: String, v: String) -> HashMap<String, Vec<String>> {
        map_put(frags, k, cons(v, (if frags.contains_key(k) { frags.get(k) } else { None })))
    }

    /// Join each field's collected values once with its separator into the regular header map.
    // local
    fn hdr_join_frags(frags: HashMap<String, Vec<String>>, keys: Vec<String>, hdrs: HashMap<String, String>) -> HashMap<String, String> {
        if keys.is_none() {
            hdrs
        } else {
            let k = head(keys);
            hdr_join_frags(frags, tail(keys), map_put(hdrs, k, string_join(reverse(frags.get(k)), hdr_join_sep(k))))
        }
    }

    /// Return ph marked malformed with detail.
    // local
    fn ph_fail(ph: H2ParsedHeaders, detail: String) -> H2ParsedHeaders {
        h2parsedheaders_with_err(ph, detail)
    }

    /// Record one request pseudo-header, rejecting unknown names (mode 0 only).
    // local
    fn ph_set_req_pseudo(ph: H2ParsedHeaders, k: String, v: String) -> H2ParsedHeaders {
        if (k == ":method") {
            h2parsedheaders_with_method(ph, v)
        } else if (k == ":path") {
            h2parsedheaders_with_path(ph, v)
        } else if (k == ":scheme") {
            h2parsedheaders_with_scheme(ph, v)
        } else if (k == ":authority") {
            h2parsedheaders_with_authority(ph, v)
        } else {
            ph_fail(ph, concat("unknown request pseudo-header ", k))
        }
    }

    /// Record one content-length field, rejecting malformed or conflicting duplicates.
    // local
    fn ph_add_clen(ph: H2ParsedHeaders, v: String) -> H2ParsedHeaders {
        let n = parse_dec(v);
        let old = h2parsedheaders_clen(ph);
        if (n < 0) {
            ph_fail(ph, "invalid content-length")
        } else if ((old >= 0) && (!(old == n))) {
            ph_fail(ph, "conflicting content-length")
        } else if (old >= 0) {
            ph
        } else {
            h2parsedheaders_with_headers(
                h2parsedheaders_with_clen(ph, n),
                map_put(h2parsedheaders_headers(ph), "content-length", v)
            )
        }
    }

    /// Validate header pairs in order for mode 0 (request), 1 (response), or 2 (trailers).
    // local
    fn parse_hdr_loop(pairs: Vec<(String, String)>, mode: i64, seen_reg: bool, seen: HashMap<String, bool>, ph: H2ParsedHeaders, frags: HashMap<String, Vec<String>>) -> H2ParsedHeaders {
        if (!(h2parsedheaders_err(ph) == "")) {
            ph
        } else if pairs.is_none() {
            finish_parsed_headers(h2parsedheaders_with_headers(
                ph,
                hdr_join_frags(frags, map_keys(frags), h2parsedheaders_headers(ph))
            ), mode, seen)
        } else {
            let k = head(head(pairs));
            let v = tail(head(pairs));
            let rest = tail(pairs);
            if (!al_truthy(&(hdr_name_ok(k)))) {
                ph_fail(ph, "invalid header field name")
            } else if (!al_truthy(&(hdr_value_ok(v)))) {
                ph_fail(ph, concat("invalid header field value for ", k))
            } else if (al_at(k, 0) == 58) {
                if al_truthy(&(seen_reg)) {
                    ph_fail(ph, "pseudo-header after regular header")
                } else if (mode == 2) {
                    ph_fail(ph, "pseudo-header in trailers")
                } else if seen.contains_key(k) {
                    ph_fail(ph, concat("duplicate pseudo-header ", k))
                } else if (mode == 1) {
                    if (k == ":status") {
                        parse_hdr_loop(rest, mode, None, map_put(seen, k, true), h2parsedheaders_with_status(ph, parse_status(v)), frags)
                    } else {
                        ph_fail(ph, concat("unknown response pseudo-header ", k))
                    }
                } else {
                    parse_hdr_loop(rest, mode, None, map_put(seen, k, true), ph_set_req_pseudo(ph, k, v), frags)
                }
            } else if al_truthy(&(conn_specific_hdr_p(k))) {
                ph_fail(ph, concat("connection-specific header ", k))
            } else if ((k == "te") && (!(v == "trailers"))) {
                ph_fail(ph, "TE other than trailers")
            } else if (k == "content-length") {
                parse_hdr_loop(rest, mode, true, seen, ph_add_clen(ph, v), frags)
            } else {
                parse_hdr_loop(rest, mode, true, seen, ph, hdr_frag_add(frags, k, v))
            }
        }
    }

    /// Apply the required pseudo-header rules once all fields of a block were validated, joining any
    /// repeated field exactly once.
    // local
    fn finish_parsed_headers(ph: H2ParsedHeaders, mode: i64, seen: HashMap<String, bool>) -> H2ParsedHeaders {
        let method = h2parsedheaders_method(ph);
        if (mode == 1) {
            if (h2parsedheaders_status(ph) < 100) {
                ph_fail(ph, "missing or invalid :status")
            } else {
                ph
            }
        } else if (mode == 2) {
            ph
        } else if ((!seen.contains_key(":method")) || (method.len() == 0)) {
            ph_fail(ph, "missing :method")
        } else if (method == "CONNECT") {
            if (seen.contains_key(":scheme") ||
                seen.contains_key(":path") ||
                (h2parsedheaders_authority(ph).len() == 0)) {
                ph_fail(ph, "malformed CONNECT request")
            } else {
                ph
            }
        } else if ((!seen.contains_key(":scheme")) || (!seen.contains_key(":path"))) {
            ph_fail(ph, "missing :scheme or :path")
        } else if ((h2parsedheaders_path(ph).len() == 0) || (h2parsedheaders_scheme(ph).len() == 0)) {
            ph_fail(ph, "empty :path or :scheme")
        } else {
            ph
        }
    }

    /// Validate a decoded header block for mode 0 (request), 1 (response), or 2 (trailers).
    // local
    fn parse_header_block(pairs: Vec<(String, String)>, mode: i64) -> H2ParsedHeaders {
        parse_hdr_loop(pairs, mode, None, HashMap::new(), make_h2parsedheaders("", "", "", "", "", -1, HashMap::new(), -1), HashMap::new())
    }

    /// Split s on LF bytes from i into a reversed list of pieces.
    // local
    fn split_lf_loop(s: String, i: i64, start: i64, n: i64, acc: Vec<String>) -> Vec<String> {
        if (i >= n) {
            cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else if (al_at(s, i) == 10) {
            split_lf_loop(s, al_wrap((i + 1)), al_wrap((i + 1)), n, cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        } else {
            split_lf_loop(s, al_wrap((i + 1)), start, n, acc)
        }
    }

    /// Append (name . value) pairs for each valid value piece onto acc (reversed order).
    // local
    fn push_hdr_values(name: String, vals: Vec<String>, acc: Vec<(String, String)>) -> Vec<(String, String)> {
        if vals.is_none() {
            acc
        } else {
            push_hdr_values(name, tail(vals), (if al_truthy(&(hdr_value_ok(head(vals)))) { cons(cons(name, head(vals)), acc) } else { acc }))
        }
    }

    /// Convert a regular header map into lowercased HPACK (name . value) pairs: connection-specific,
    /// pseudo, and malformed names are dropped, set-cookie is split on LF into separate fields, and
    /// values containing NUL/CR/LF are dropped so handlers can never inject header lines.
    // local
    fn map_to_header_pairs(m: HashMap<String, String>, keys: Vec<String>, acc: Vec<(String, String)>) -> Vec<(String, String)> {
        if keys.is_none() {
            reverse(acc)
        } else {
            let k = head(keys);
            let kl = string_downcase(k);
            let v = m.get(k);
            if ((!al_truthy(&(hdr_name_ok(kl)))) ||
                (al_at(kl, 0) == 58) ||
                al_truthy(&(conn_specific_hdr_p(kl))) ||
                ((kl == "te") && (!(v == "trailers")))) {
                map_to_header_pairs(m, tail(keys), acc)
            } else if (kl == "set-cookie") {
                map_to_header_pairs(m, tail(keys), push_hdr_values(kl, reverse(split_lf_loop(v, 0, 0, v.len(), None)), acc))
            } else {
                map_to_header_pairs(m, tail(keys), push_hdr_values(kl, vec![v], acc))
            }
        }
    }

    /// Emit an HPACK header block split across HEADERS and CONTINUATION frames per peer-max-frame.
    // local
    // !caps: (!io !actors)
    fn write_header_block(tr: H2Transport, sid: i64, hblock: String, off: i64, max_frame: i64, end_stream: bool, first: bool) -> bool {
        let hlen = hblock.len();
        let rem = al_wrap((hlen - off));
        let take = fx_min(rem, max_frame);
        let is_last = (al_wrap((off + take)) >= hlen);
        let chunk = (&hblock[off..al_wrap((off + take))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let ftype = (if al_truthy(&(first)) { 1 } else { 9 });
        let f_es = (if (al_truthy(&(first)) && al_truthy(&(end_stream))) { 1 } else { 0 });
        let f_eh = (if al_truthy(&(is_last)) { 4 } else { 0 });
        let wire = acr_h2_encode_frame(ftype, (f_es | f_eh), sid, chunk);
        if (!(al_truthy(&(transport_write_all(tr, wire, 15000))))) {
            None
        } else if al_truthy(&(is_last)) {
            true
        } else {
            write_header_block(tr, sid, hblock, al_wrap((off + take)), max_frame, end_stream, None)
        }
    }

    /// Remove all pending outbound DATA entries belonging to stream sid.
    // local
    fn drop_pending_stream(xs: Vec<H2PendingData>, sid: i64, acc: Vec<H2PendingData>) -> Vec<H2PendingData> {
        if xs.is_none() {
            reverse(acc)
        } else {
            let p = head(xs);
            if (h2pendingdata_sid(p) == sid) {
                drop_pending_stream(tail(xs), sid, acc)
            } else {
                drop_pending_stream(tail(xs), sid, cons(p, acc))
            }
        }
    }

    /// Adjust every open per-stream send window by delta when peer SETTINGS_INITIAL_WINDOW_SIZE changes.
    // local
    fn adjust_stream_wins(swins: HashMap<i64, i64>, ks: Vec<i64>, delta: i64) -> HashMap<i64, i64> {
        if ks.is_none() {
            swins
        } else {
            let sid = head(ks);
            adjust_stream_wins(map_put(swins, sid, al_wrap((swins.get(sid) + delta))), tail(ks), delta)
        }
    }

    /// Return t when any stream send window exceeds the 2^31 - 1 maximum (RFC 9113 Section 6.9.2).
    // local
    fn stream_wins_overflow_p(swins: HashMap<i64, i64>, ks: Vec<i64>) -> bool {
        if ks.is_none() {
            None
        } else if (swins.get(head(ks)) > 2147483647) {
            true
        } else {
            stream_wins_overflow_p(swins, tail(ks))
        }
    }

    /// Notify the owning coordinator that the writer finished sending (kind 0) or reset (kind 1) sid.
    // local
    // !caps: !actors
    fn writer_notify(ws: H2WState, sid: i64, kind: i64) -> bool {
        let so = h2wstate_srv_owner(ws);
        let co = h2wstate_cli_owner(ws);
        if (!so.is_none()) {
            send(so, acr_h2::H2SrvCoordMsg::H2SrvWriterEv(sid, kind));
        }
        if (!co.is_none()) {
            send(co, acr_h2::H2ClientCmd::H2CliWriterEv(sid, kind));
        }
        true
    }

    /// Tell the owning coordinator that one control reply left the writer, returning its credit.
    // local
    // !caps: !actors
    fn writer_ctl_ack(ws: H2WState) -> bool {
        let so = h2wstate_srv_owner(ws);
        let co = h2wstate_cli_owner(ws);
        if (!so.is_none()) {
            send(so, acr_h2::H2SrvCoordMsg::H2SrvCtlAck);
        }
        if (!co.is_none()) {
            send(co, acr_h2::H2ClientCmd::H2CliCtlAck);
        }
        true
    }

    /// Close the transport exactly once (waking the reader) and drop all send state.
    // local
    // !caps: (!io !actors)
    fn writer_fail(ws: H2WState) -> H2WState {
        if al_truthy(&(h2wstate_closed(ws))) {
            ws
        } else {
            transport_close(h2wstate_tr(ws));
            make_h2wstate(
                h2wstate_tr(ws),
                h2wstate_hpack(ws),
                h2wstate_conn_win(ws),
                h2wstate_peer_init_win(ws),
                h2wstate_max_frame(ws),
                HashMap::new(),
                None,
                true,
                h2wstate_srv_owner(ws),
                h2wstate_cli_owner(ws)
            )
        }
    }

    /// Write wire bytes unless already closed; a failed write closes the transport via writer-fail.
    // local
    // !caps: (!io !actors)
    fn writer_write(ws: H2WState, wire: String, tmo: i64) -> H2WState {
        if al_truthy(&(h2wstate_closed(ws))) {
            ws
        } else if al_truthy(&(transport_write_all(h2wstate_tr(ws), wire, tmo))) {
            ws
        } else {
            writer_fail(ws)
        }
    }

    /// Forget stream sid: drop its send window (so late responses are discarded) and pending DATA.
    // local
    fn writer_drop_stream(ws: H2WState, sid: i64) -> H2WState {
        h2wstate_with_pending(
            h2wstate_with_swins(ws, map_del(h2wstate_swins(ws), sid)),
            drop_pending_stream(h2wstate_pending(ws), sid, None)
        )
    }

    /// Run one round-robin pass over pending DATA, sending up to one frame per unblocked open stream.
    // local
    // !caps: (!io !actors)
    fn drain_pending_pass(ws: H2WState, items: Vec<H2PendingData>, kept: Vec<H2PendingData>, progressed: bool) -> DrainPassRes {
        if al_truthy(&(h2wstate_closed(ws))) {
            make_drainpassres(ws, None)
        } else if items.is_none() {
            make_drainpassres(h2wstate_with_pending(ws, reverse(kept)), progressed)
        } else {
            let item = head(items);
            let sid = h2pendingdata_sid(item);
            let swins = h2wstate_swins(ws);
            if (!swins.contains_key(sid)) {
                drain_pending_pass(ws, tail(items), kept, progressed)
            } else {
                let data = h2pendingdata_data(item);
                let off = h2pendingdata_off(item);
                let es = h2pendingdata_end_stream(item);
                let rem = al_wrap((data.len() - off));
                let swin = swins.get(sid);
                let cwin = h2wstate_conn_win(ws);
                let avail = fx_min(fx_min(cwin, swin), fx_min(h2wstate_max_frame(ws), rem));
                if (avail <= 0) {
                    drain_pending_pass(ws, tail(items), cons(item, kept), progressed)
                } else {
                    let noff = al_wrap((off + avail));
                    let done = (noff >= data.len());
                    let fin = (if al_truthy(&(done)) { es } else { None });
                    let wire = acr_h2_encode_frame(0, (if al_truthy(&(fin)) { 1 } else { 0 }), sid, (&data[off..noff] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                    let ws1 = writer_write(ws, wire, 15000);
                    if al_truthy(&(h2wstate_closed(ws1))) {
                        make_drainpassres(ws1, None)
                    } else {
                        let ws2 = h2wstate_with_conn_win(ws1, al_wrap((cwin - avail)));
                        let ws3 = h2wstate_with_swins(
                            ws2,
                            if al_truthy(&(fin)) {
                                map_del(swins, sid)
                            } else {
                                map_put(swins, sid, al_wrap((swin - avail)))
                            }
                        );
                        let kept1 = (if al_truthy(&(done)) { kept } else { cons(make_h2pendingdata(sid, data, noff, es), kept) });
                        if al_truthy(&(fin)) {
                            writer_notify(ws3, sid, 0);
                        }
                        drain_pending_pass(ws3, tail(items), kept1, true)
                    }
                }
            }
        }
    }

    /// Repeatedly drain pending outbound DATA until all is sent or flow-control windows block.
    // local
    // !caps: (!io !actors)
    fn drain_pending_all(ws: H2WState) -> H2WState {
        if (al_truthy(&(h2wstate_closed(ws))) ||
            h2wstate_pending(ws).is_none() ||
            (h2wstate_conn_win(ws) <= 0)) {
            ws
        } else {
            let r = drain_pending_pass(ws, h2wstate_pending(ws), None, None);
            if al_truthy(&(drainpassres_progressed(r))) {
                drain_pending_all(drainpassres_ws(r))
            } else {
                drainpassres_ws(r)
            }
        }
    }

    /// HPACK-encode and emit a header block for sid; an empty body ends the stream, otherwise the body
    /// is queued behind the stream's existing send window (kept from pre-response WINDOW_UPDATEs).
    // local
    // !caps: (!io !actors)
    fn writer_send_headers(ws: H2WState, sid: i64, pseudo: Vec<(String, String)>, headers: HashMap<String, String>, body: String) -> H2WState {
        let reg = map_to_header_pairs(headers, map_keys(headers), None);
        let enc = acr_h2_hpack_encode(h2wstate_hpack(ws), append(pseudo, reg), true);
        let ws1 = h2wstate_with_hpack(ws, tail(enc));
        let no_body = (body.len() == 0);
        let ok = write_header_block(h2wstate_tr(ws1), sid, head(enc), 0, h2wstate_max_frame(ws1), no_body, true);
        if (!al_truthy(&(ok))) {
            writer_fail(ws1)
        } else if al_truthy(&(no_body)) {
            writer_notify(ws1, sid, 0);
            h2wstate_with_swins(ws1, map_del(h2wstate_swins(ws1), sid))
        } else {
            let sw = h2wstate_swins(ws1);
            let sw1 = (if sw.contains_key(sid) { sw } else { map_put(sw, sid, h2wstate_peer_init_win(ws1)) });
            let pend = append(h2wstate_pending(ws1), vec![make_h2pendingdata(sid, body, 0, true)]);
            drain_pending_all(h2wstate_with_pending(h2wstate_with_swins(ws1, sw1), pend))
        }
    }

    /// Apply a peer WINDOW_UPDATE: connection overflow is a GOAWAY, stream overflow resets only that
    /// stream (notifying the coordinator), and updates for streams the writer no longer tracks are ignored.
    // local
    // !caps: (!io !actors)
    fn writer_window_update(ws: H2WState, sid: i64, inc: i64) -> H2WState {
        let swins = h2wstate_swins(ws);
        if al_truthy(&(h2wstate_closed(ws))) {
            ws
        } else if (sid == 0) {
            let nw = al_wrap((h2wstate_conn_win(ws) + inc));
            if (nw > 2147483647) {
                writer_fail(writer_write(ws, acr_h2_frame_goaway(0, 3, "connection window overflow"), 5000))
            } else {
                drain_pending_all(h2wstate_with_conn_win(ws, nw))
            }
        } else if (!swins.contains_key(sid)) {
            ws
        } else {
            let nw = al_wrap((swins.get(sid) + inc));
            if (nw > 2147483647) {
                let ws1 = writer_drop_stream(writer_write(ws, acr_h2_frame_rst_stream(sid, 3), 5000), sid);
                writer_notify(ws1, sid, 1);
                ws1
            } else {
                drain_pending_all(h2wstate_with_swins(ws, map_put(swins, sid, nw)))
            }
        }
    }

    /// Apply peer SETTINGS to the writer, failing closed with GOAWAY(FLOW_CONTROL_ERROR) when the
    /// INITIAL_WINDOW_SIZE delta pushes any open stream window above 2^31 - 1.
    // local
    // !caps: (!io !actors)
    fn writer_peer_settings(ws: H2WState, mf: i64, iw: i64, ht: i64) -> H2WState {
        if al_truthy(&(h2wstate_closed(ws))) {
            ws
        } else {
            let delta = al_wrap((iw - h2wstate_peer_init_win(ws)));
            let sw0 = h2wstate_swins(ws);
            let sw1 = (if (delta == 0) { sw0 } else { adjust_stream_wins(sw0, map_keys(sw0), delta) });
            let ws1 = make_h2wstate(
                h2wstate_tr(ws),
                acr_h2_hpack_set_proto_max(h2wstate_hpack(ws), ht),
                h2wstate_conn_win(ws),
                iw,
                mf,
                sw1,
                h2wstate_pending(ws),
                None,
                h2wstate_srv_owner(ws),
                h2wstate_cli_owner(ws)
            );
            if al_truthy(&(stream_wins_overflow_p(sw1, map_keys(sw1)))) {
                writer_fail(writer_write(ws1, acr_h2_frame_goaway(0, 3, "initial window size overflow"), 5000))
            } else {
                drain_pending_all(ws1)
            }
        }
    }

    /// Reply to an optional shutdown waiter.
    // local
    // !caps: !actors
    fn writer_ack(reply_to: Option<Pid<H2WriterAck>>) -> bool {
        if (!reply_to.is_none()) {
            send(reply_to, acr_h2::H2WriterAck::H2WDone(self_()));
        }
        true
    }

    /// Dedicated per-connection writer actor owning HPACK encoder, wire writes, and send flow control;
    /// any write failure closes the transport exactly once so descriptors never leak.
    // local
    // !caps: (!io !actors)
    fn h2_writer_loop(ws: H2WState) -> Symbol {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_h2::H2WriterCmd::H2WSendRaw(wire) => {
                h2_writer_loop(writer_write(ws, wire, 15000))
            }
            acr_h2::H2WriterCmd::H2WSendCtl(wire) => {
                let ws1 = writer_write(ws, wire, 15000);
                writer_ctl_ack(ws1);
                h2_writer_loop(ws1)
            }
            acr_h2::H2WriterCmd::H2WOpenStream(sid) => {
                if al_truthy(&(h2wstate_closed(ws))) {
                    h2_writer_loop(ws)
                } else {
                    h2_writer_loop(h2wstate_with_swins(ws, map_put(h2wstate_swins(ws), sid, h2wstate_peer_init_win(ws))))
                }
            }
            acr_h2::H2WriterCmd::H2WSendReq(sid, method, path, scheme, authority, headers, body) => {
                if al_truthy(&(h2wstate_closed(ws))) {
                    h2_writer_loop(ws)
                } else {
                    h2_writer_loop(writer_send_headers(ws, sid, if (method == "CONNECT") {
                        vec![cons(":method", method), cons(":authority", authority)]
                    } else {
                        vec![
                            cons(":method", method),
                            cons(":scheme", scheme),
                            cons(":authority", authority),
                            cons(":path", path)
                        ]
                    }, headers, body))
                }
            }
            acr_h2::H2WriterCmd::H2WSendResp(sid, status, headers, body) => {
                if (al_truthy(&(h2wstate_closed(ws))) || (!h2wstate_swins(ws).contains_key(sid))) {
                    h2_writer_loop(ws)
                } else {
                    let st = (if ((status >= 200) && (status <= 599)) { status } else { 500 });
                    h2_writer_loop(writer_send_headers(ws, sid, vec![cons(":status", st.to_string())], headers, body))
                }
            }
            acr_h2::H2WriterCmd::H2WWindowUpdate(sid, inc) => {
                h2_writer_loop(writer_window_update(ws, sid, inc))
            }
            acr_h2::H2WriterCmd::H2WPeerSettings(new_max_frame, new_init_win, new_hdr_tbl) => {
                h2_writer_loop(writer_peer_settings(ws, new_max_frame, new_init_win, new_hdr_tbl))
            }
            acr_h2::H2WriterCmd::H2WCancelStream(sid) => {
                h2_writer_loop(writer_drop_stream(ws, sid))
            }
            acr_h2::H2WriterCmd::H2WCancelAndReset(sid, err_code) => {
                h2_writer_loop(writer_drop_stream(writer_write(ws, acr_h2_frame_rst_stream(sid, err_code), 5000), sid))
            }
            acr_h2::H2WriterCmd::H2WResetIfOpen(sid, err_code) => {
                if h2wstate_swins(ws).contains_key(sid) {
                    h2_writer_loop(writer_drop_stream(writer_write(ws, acr_h2_frame_rst_stream(sid, err_code), 5000), sid))
                } else {
                    h2_writer_loop(ws)
                }
            }
            acr_h2::H2WriterCmd::H2WGoAway(last_sid, err_code, debug) => {
                h2_writer_loop(writer_write(ws, acr_h2_frame_goaway(last_sid, err_code, debug), 3000))
            }
            acr_h2::H2WriterCmd::H2WGoAwayAndClose(last_sid, err_code, debug, reply_to) => {
                let ws1 = writer_write(ws, acr_h2_frame_goaway(last_sid, err_code, debug), 3000);
                writer_fail(ws1);
                writer_ack(reply_to);
                sym("closed")
            }
            acr_h2::H2WriterCmd::H2WStop(reply_to) => {
                writer_fail(ws);
                writer_ack(reply_to);
                sym("stopped")
            }
        }
    }

    /// Read one full validated RFC 9113 frame from tr + buf into a ReadFrameRes record.
    // local
    // !caps: (!io !actors)
    fn read_frame_from_transport(tr: H2Transport, buf: String, max_frame: i64) -> ReadFrameRes {
        match transport_read_exact(tr, buf, 9, -1) {
            acr_h2::H2ExactRes::H2ExactEof => {
                make_readframeres(sym("eof"), None, 0, "", "")
            }
            acr_h2::H2ExactRes::H2ExactOk(hdr9, buf1) => {
                let plen = read_u24_be(hdr9, 0);
                let ftype = al_at(hdr9, 3);
                let flags = al_at(hdr9, 4);
                let sid = read_u31_be(hdr9, 5);
                if (plen > max_frame) {
                    make_readframeres(sym("err"), None, 6, "frame exceeds SETTINGS_MAX_FRAME_SIZE", "")
                } else {
                    match transport_read_exact(tr, buf1, plen, -1) {
                        acr_h2::H2ExactRes::H2ExactEof => {
                            make_readframeres(sym("eof"), None, 0, "", "")
                        }
                        acr_h2::H2ExactRes::H2ExactOk(payload, buf2) => {
                            let frame = make_h2frame(ftype, flags, sid, payload);
                            let verr = validate_h2_frame(frame);
                            if verr.is_none() {
                                make_readframeres(sym("ok"), frame, 0, "", buf2)
                            } else {
                                make_readframeres(sym("err"), None, head(verr), tail(verr), "")
                            }
                        }
                    }
                }
            }
        }
    }

    /// Block until the coordinator grants more read credit, returning -1 once it tells this reader to
    /// stop. Every coordinator exit path sends that stop, so a parked reader never outlives its
    /// connection; the timeout is only a last resort for a coordinator that died without one.
    // local
    // !caps: !actors
    fn reader_await_credit(credits: i64) -> i64 {
        if (credits > 0) {
            credits
        } else {
            let __xar_msg = recv_timeout(30000); // recv-match
            match __xar_msg {
                None => {
                    1
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_h2::H2ReaderMsg::H2RdCredit(n) => {
                            al_wrap((credits + n))
                        }
                        acr_h2::H2ReaderMsg::H2RdStop => {
                            -1
                        }
                    }
                }
            }
        }
    }

    /// Reader actor for a client connection: pushes decoded frames to the client coordinator, never more
    /// than acr-h2-reader-window ahead of it.
    // local
    // !caps: (!io !actors)
    fn h2_cli_reader_loop(tr: H2Transport, buf: String, max_frame: i64, coord: Pid<H2ClientCmd>, credits: i64) -> Symbol {
        let cr = reader_await_credit(credits);
        if (cr < 0) {
            sym("stopped")
        } else {
            let r = read_frame_from_transport(tr, buf, max_frame);
            let tag = readframeres_tag(r);
            let mframe = readframeres_frame(r);
            if (al_eq(tag, sym("ok")) && (!mframe.is_none())) {
                send(coord, acr_h2::H2ClientCmd::H2CliInFrame(mframe));
                h2_cli_reader_loop(tr, readframeres_rest(r), max_frame, coord, al_wrap((cr - 1)))
            } else if al_eq(tag, sym("err")) {
                send(coord, acr_h2::H2ClientCmd::H2CliInErr(readframeres_err_code(r), readframeres_err_detail(r)));
                sym("err")
            } else {
                send(coord, acr_h2::H2ClientCmd::H2CliInEof);
                sym("eof")
            }
        }
    }

    /// Reader actor for a server connection: pushes decoded frames to the server coordinator, never more
    /// than acr-h2-reader-window ahead of it.
    // local
    // !caps: (!io !actors)
    fn h2_srv_reader_loop(tr: H2Transport, buf: String, max_frame: i64, coord: Pid<H2SrvCoordMsg>, credits: i64) -> Symbol {
        let cr = reader_await_credit(credits);
        if (cr < 0) {
            sym("stopped")
        } else {
            let r = read_frame_from_transport(tr, buf, max_frame);
            let tag = readframeres_tag(r);
            let mframe = readframeres_frame(r);
            if (al_eq(tag, sym("ok")) && (!mframe.is_none())) {
                send(coord, acr_h2::H2SrvCoordMsg::H2SrvInFrame(mframe));
                h2_srv_reader_loop(tr, readframeres_rest(r), max_frame, coord, al_wrap((cr - 1)))
            } else if al_eq(tag, sym("err")) {
                send(coord, acr_h2::H2SrvCoordMsg::H2SrvInErr(readframeres_err_code(r), readframeres_err_detail(r)));
                sym("err")
            } else {
                send(coord, acr_h2::H2SrvCoordMsg::H2SrvInEof);
                sym("eof")
            }
        }
    }

    /// Sum the byte lengths of a list of header block fragments.
    // local
    fn chunks_total_len(xs: Vec<String>, acc: i64) -> i64 {
        if xs.is_none() {
            acc
        } else {
            chunks_total_len(tail(xs), al_wrap((acc + head(xs).len())))
        }
    }

    /// Return t when an accumulating HEADERS+CONTINUATION block exceeds 64 frames or 256 KiB, the
    /// bound that stops CONTINUATION floods from growing memory without limit.
    // local
    fn header_block_too_big(chunks: Vec<String>) -> bool {
        ((chunks.len() > 64) || (chunks_total_len(chunks, 0) > 262144))
    }

    /// Set bit in the active-stream bit set for sid.
    // local
    fn active_set(act: HashMap<i64, i64>, sid: i64, bit: i64) -> HashMap<i64, i64> {
        map_put(act, sid, (al_map_get_or(act, sid, 0) | bit))
    }

    /// Clear bit for sid, dropping the entry once neither the stream nor its handler is live.
    // local
    fn active_clear(act: HashMap<i64, i64>, sid: i64, bit: i64) -> HashMap<i64, i64> {
        if (!act.contains_key(sid)) {
            act
        } else {
            let nv = (act.get(sid) & al_wrap((3 - bit)));
            if (nv == 0) {
                map_del(act, sid)
            } else {
                map_put(act, sid, nv)
            }
        }
    }

    /// Return t when sid names a stream the client has not opened yet (or an even server-push ID).
    // local
    fn srv_idle_p(ss: H2SrvState, sid: i64) -> bool {
        (((sid & 1) == 0) || (sid > h2srvstate_last_sid(ss)))
    }

    /// Tell this connection's reader to exit, so a reader parked on credit never outlives its
    /// coordinator. Harmless when the reader already exited: a send to a dead actor is dropped.
    // local
    // !caps: !actors
    fn srv_wake_reader(ss: H2SrvState) -> bool {
        send(h2srvstate_reader(ss), acr_h2::H2ReaderMsg::H2RdStop);
        true
    }

    /// Send a connection error GOAWAY and end the coordinator (nil result).
    // local
    // !caps: !actors
    fn srv_goaway(ss: H2SrvState, code: i64, detail: String) -> Option<H2SrvState> {
        send(
            h2srvstate_writer(ss),
            acr_h2::H2WriterCmd::H2WGoAwayAndClose(h2srvstate_last_sid(ss), code, detail, None)
        );
        srv_wake_reader(ss);
        None
    }

    /// Drop stream sid's receive state, returning its buffered request-body bytes to the connection budget.
    // local
    fn srv_drop_stream(ss: H2SrvState, sid: i64) -> H2SrvState {
        let streams = h2srvstate_streams(ss);
        if (!streams.contains_key(sid)) {
            ss
        } else {
            h2srvstate_with_streams(
                h2srvstate_with_buffered(
                    ss,
                    fx_max(0, al_wrap((h2srvstate_buffered(ss) - h2srvstream_recv_bytes(streams.get(sid)))))
                ),
                map_del(streams, sid)
            )
        }
    }

    /// Discard incoming frames, keeping the reader credited, until deadline-ns. A socket closed while the
    /// peer still has frames in flight is reset, which would discard the GOAWAY the peer must read, so a
    /// flooding peer is drained briefly (and its frames thrown away) before the connection goes down.
    // local
    // !caps: (!io !actors)
    fn srv_linger_drain(ss: H2SrvState, deadline_ns: i64) -> bool {
        let rem = al_wrap(al_div(al_wrap((deadline_ns - sys_time_ns())), 1000000));
        if (rem <= 0) {
            true
        } else {
            let __xar_msg = recv_timeout(rem); // recv-match
            match __xar_msg {
                None => {
                    true
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_h2::H2SrvCoordMsg::H2SrvInFrame(_f) => {
                            send(h2srvstate_reader(ss), acr_h2::H2ReaderMsg::H2RdCredit(1));
                            srv_linger_drain(ss, deadline_ns)
                        }
                        acr_h2::H2SrvCoordMsg::H2SrvInEof => {
                            true
                        }
                        acr_h2::H2SrvCoordMsg::H2SrvInErr(_code, _detail) => {
                            true
                        }
                    }
                }
            }
        }
    }

    /// Answer an excessive-load peer with GOAWAY ENHANCE_YOUR_CALM, let it drain for a grace period so it
    /// actually receives that frame, then close. Ends the coordinator (nil result).
    // local
    // !caps: (!io !actors)
    fn srv_goaway_calm(ss: H2SrvState, detail: String) -> Option<H2SrvState> {
        send(h2srvstate_writer(ss), acr_h2::H2WriterCmd::H2WGoAway(h2srvstate_last_sid(ss), 11, detail));
        srv_linger_drain(ss, al_wrap((sys_time_ns() + 300000000)));
        send(h2srvstate_writer(ss), acr_h2::H2WriterCmd::H2WStop(None));
        srv_wake_reader(ss);
        None
    }

    /// Reserve credit for one control reply (PING ACK / SETTINGS ACK): past acr-h2-max-pending-ctl
    /// replies the writer has not flushed, or acr-h2-max-ctl-frames control frames on this connection,
    /// the peer is generating excessive load, so answer GOAWAY ENHANCE_YOUR_CALM (0x0b) and end the
    /// connection instead of queueing replies without bound.
    // local
    // !caps: (!io !actors)
    fn srv_ctl_reserve(ss: H2SrvState) -> Option<H2SrvState> {
        let nrecv = al_wrap((h2srvstate_ctl_recv(ss) + 1));
        if ((h2srvstate_ctl_pending(ss) >= acr_h2_max_pending_ctl()) || (nrecv > acr_h2_max_ctl_frames())) {
            srv_goaway_calm(ss, "control frame flood")
        } else {
            h2srvstate_with_ctl_recv(
                h2srvstate_with_ctl_pending(ss, al_wrap((h2srvstate_ctl_pending(ss) + 1))),
                nrecv
            )
        }
    }

    /// Queue one reserved control reply for the writer.
    // local
    // !caps: !actors
    fn srv_ctl_emit(ss: H2SrvState, wire: String) -> H2SrvState {
        send(h2srvstate_writer(ss), acr_h2::H2WriterCmd::H2WSendCtl(wire));
        ss
    }

    /// Reserve credit for one control reply and queue it.
    // local
    // !caps: (!io !actors)
    fn srv_send_ctl(ss: H2SrvState, wire: String) -> Option<H2SrvState> {
        let res = srv_ctl_reserve(ss);
        if res.is_none() {
            None
        } else {
            srv_ctl_emit(res, wire)
        }
    }

    /// Count one consumed frame and refill the reader's credit window in batches, bounding how far the
    /// reader may run ahead of this coordinator.
    // local
    // !caps: !actors
    fn srv_grant_credit(ss: H2SrvState) -> H2SrvState {
        let n = al_wrap((h2srvstate_rd_consumed(ss) + 1));
        if (n < reader_refill()) {
            h2srvstate_with_rd_consumed(ss, n)
        } else {
            send(h2srvstate_reader(ss), acr_h2::H2ReaderMsg::H2RdCredit(n));
            h2srvstate_with_rd_consumed(ss, 0)
        }
    }

    /// Reset stream sid with err-code and drop its receive state and open bit.
    // local
    // !caps: !actors
    fn srv_reset_stream(ss: H2SrvState, sid: i64, err_code: i64) -> H2SrvState {
        send(h2srvstate_writer(ss), acr_h2::H2WriterCmd::H2WCancelAndReset(sid, err_code));
        h2srvstate_with_active(srv_drop_stream(ss, sid), active_clear(h2srvstate_active(ss), sid, 1))
    }

    /// Spawn a watched green actor running handler on req; the watcher resets the stream if the handler
    /// crashes and always reports H2SrvHandlerDone so concurrency slots are released exactly when it ends.
    // local
    // !caps: (!io !actors !e)
    fn spawn_srv_handler(sid: i64, req: H2ReqMap, handler: impl Fn(H2ReqMap) -> H2RespMap, writer: Pid<H2WriterCmd>, coord: Pid<H2SrvCoordMsg>) -> bool {
        spawn(
            (|| {
                let wme = self_();
                let hp = spawn(
                    (|| {
                        let resp = handler(req);
                        let status = acr_h2_resp_status(resp);
                        let hdrs = acr_h2_resp_headers(resp);
                        let body = acr_h2_resp_body(resp);
                        send(writer, acr_h2::H2WriterCmd::H2WSendResp(sid, status, hdrs, body));
                        send(wme, acr_h2::H2HandlerWatchMsg::H2HandlerFin);
                        sym("done")
                    }),
                    None
                );
                monitor(hp);
                {
                    let __xar_msg = recv(); // recv-match
                    if matches!(__xar_msg, acr_h2::H2HandlerWatchMsg::H2HandlerFin) {
                        None;
                    } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
                        (|p| (p == hp))(head(tail(__xar_msg)))) {
                        let p = head(tail(__xar_msg));
                        send(writer, acr_h2::H2WriterCmd::H2WResetIfOpen(sid, 2));
                    }
                }
                send(coord, acr_h2::H2SrvCoordMsg::H2SrvHandlerDone(sid));
                sym("watched")
            }),
            None
        );
        true
    }

    /// Dispatch a complete request on sid to a watched handler and mark the handler live.
    // local
    // !caps: (!io !actors !e)
    fn srv_dispatch(ss: H2SrvState, sid: i64, method: String, path: String, scheme: String, authority: String, headers: HashMap<String, String>, trailers: HashMap<String, String>, body: String, handler: impl Fn(H2ReqMap) -> H2RespMap) -> H2SrvState {
        let req = make_req_map(method, path, scheme, authority, headers, trailers, body);
        spawn_srv_handler(sid, req, handler, h2srvstate_writer(ss), self_());
        h2srvstate_with_active(srv_drop_stream(ss, sid), active_set(h2srvstate_active(ss), sid, 2))
    }

    /// Apply a writer lifecycle event: the stream is no longer open (kind 1 also drops receive state).
    // local
    // !caps: !actors
    fn srv_apply_writer_ev(ss: H2SrvState, sid: i64, kind: i64) -> H2SrvState {
        let ss1 = h2srvstate_with_active(ss, active_clear(h2srvstate_active(ss), sid, 1));
        if (kind == 1) {
            srv_drop_stream(ss1, sid)
        } else {
            ss1
        }
    }

    /// At the concurrency limit, absorb already-sent writer/handler completion events for up to ms so
    /// a stream whose END_STREAM was just written is not miscounted (the peer may legally reuse its slot).
    // local
    // !caps: !actors
    fn srv_await_slot(ss: H2SrvState, ms: i64) -> H2SrvState {
        if ((h2srvstate_active(ss).len() < h2srvstate_max_streams(ss)) || (ms <= 0)) {
            ss
        } else {
            let __xar_msg = recv_timeout(ms); // recv-match
            match __xar_msg {
                None => {
                    ss
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_h2::H2SrvCoordMsg::H2SrvWriterEv(sid, kind) => {
                            srv_await_slot(srv_apply_writer_ev(ss, sid, kind), ms)
                        }
                        acr_h2::H2SrvCoordMsg::H2SrvHandlerDone(sid) => {
                            srv_await_slot(h2srvstate_with_active(ss, active_clear(h2srvstate_active(ss), sid, 2)), ms)
                        }
                    }
                }
            }
        }
    }

    /// Open a new client stream: refuse past max-streams (counting reset streams whose handlers still
    /// run), reject malformed headers, and dispatch at once when the request carries no body.
    // local
    // !caps: (!io !actors !e)
    fn srv_on_new_stream(ss: H2SrvState, sid: i64, pairs: Vec<(String, String)>, es: bool, handler: impl Fn(H2ReqMap) -> H2RespMap) -> H2SrvState {
        let ss_2 = srv_await_slot(ss, 100);
        let ph = parse_header_block(pairs, 0);
        let writer = h2srvstate_writer(ss_2);
        if (h2srvstate_active(ss_2).len() >= h2srvstate_max_streams(ss_2)) {
            send(writer, acr_h2::H2WriterCmd::H2WCancelAndReset(sid, 7));
            ss_2
        } else if (!(h2parsedheaders_err(ph) == "")) {
            send(writer, acr_h2::H2WriterCmd::H2WCancelAndReset(sid, 1));
            ss_2
        } else if (h2parsedheaders_clen(ph) > h2srvstate_max_body(ss_2)) {
            send(writer, acr_h2::H2WriterCmd::H2WCancelAndReset(sid, 8));
            ss_2
        } else {
            send(writer, acr_h2::H2WriterCmd::H2WOpenStream(sid));
            let ss1 = h2srvstate_with_active(ss_2, active_set(h2srvstate_active(ss_2), sid, 1));
            if (al_truthy(&(es)) && (h2parsedheaders_clen(ph) > 0)) {
                srv_reset_stream(ss1, sid, 1)
            } else if al_truthy(&(es)) {
                srv_dispatch(ss1, sid, h2parsedheaders_method(ph), h2parsedheaders_path(ph), h2parsedheaders_scheme(ph), h2parsedheaders_authority(ph), h2parsedheaders_headers(ph), HashMap::new(), "", handler)
            } else {
                h2srvstate_with_streams(
                    ss1,
                    map_put(h2srvstate_streams(ss1), sid, make_h2srvstream(
                        h2parsedheaders_method(ph),
                        h2parsedheaders_path(ph),
                        h2parsedheaders_scheme(ph),
                        h2parsedheaders_authority(ph),
                        h2parsedheaders_headers(ph),
                        None,
                        0,
                        h2parsedheaders_clen(ph),
                        65535,
                        0
                    ))
                )
            }
        }
    }

    /// Handle trailing HEADERS on an open server stream: it must carry END_STREAM, hold no
    /// pseudo-headers, and satisfy content-length; trailers are delivered apart from the headers.
    // local
    // !caps: (!io !actors !e)
    fn srv_on_trailers(ss: H2SrvState, sid: i64, pairs: Vec<(String, String)>, es: bool, handler: impl Fn(H2ReqMap) -> H2RespMap) -> H2SrvState {
        let st = h2srvstate_streams(ss).get(sid);
        let ph = parse_header_block(pairs, 2);
        if ((!al_truthy(&(es))) || (!(h2parsedheaders_err(ph) == ""))) {
            srv_reset_stream(ss, sid, 1)
        } else if ((h2srvstream_clen(st) >= 0) && (!(h2srvstream_clen(st) == h2srvstream_recv_bytes(st)))) {
            srv_reset_stream(ss, sid, 1)
        } else {
            srv_dispatch(ss, sid, h2srvstream_method(st), h2srvstream_path(st), h2srvstream_scheme(st), h2srvstream_authority(st), h2srvstream_headers(st), h2parsedheaders_headers(ph), bytes_concat(reverse(h2srvstream_body_chunks(st))), handler)
        }
    }

    /// Decode a complete server header block (keeping HPACK state in sync even for refused streams).
    // local
    // !caps: (!io !actors !e)
    fn srv_finish_headers(ss: H2SrvState, sid: i64, hblock: String, es: bool, handler: impl Fn(H2ReqMap) -> H2RespMap) -> Option<H2SrvState> {
        match acr_h2_hpack_decode(h2srvstate_hpack(ss), hblock) {
            acr_h2::HpackDecodeRes::HpackErr(detail) => {
                srv_goaway(ss, 9, detail)
            }
            acr_h2::HpackDecodeRes::HpackOk(pairs, hpack1) => {
                let ss1 = h2srvstate_with_hpack(ss, hpack1);
                if h2srvstate_streams(ss1).contains_key(sid) {
                    srv_on_trailers(ss1, sid, pairs, es, handler)
                } else {
                    srv_on_new_stream(ss1, sid, pairs, es, handler)
                }
            }
        }
    }

    /// Clear any pending CONTINUATION accumulation.
    // local
    fn srv_clear_cont(ss: H2SrvState) -> H2SrvState {
        h2srvstate_with_cont_es(h2srvstate_with_cont_chunks(h2srvstate_with_cont_sid(ss, 0), None), None)
    }

    /// Handle a CONTINUATION frame while a header block is open on cont-sid.
    // local
    // !caps: (!io !actors !e)
    fn srv_on_continuation(ss: H2SrvState, frame: H2Frame, handler: impl Fn(H2ReqMap) -> H2RespMap) -> Option<H2SrvState> {
        let cont_sid = h2srvstate_cont_sid(ss);
        if ((!(h2frame_ftype(frame) == 9)) || (!(h2frame_stream_id(frame) == cont_sid))) {
            srv_goaway(ss, 1, "expected CONTINUATION frame")
        } else {
            let chunks1 = cons(h2frame_payload(frame), h2srvstate_cont_chunks(ss));
            let eh = (!((h2frame_flags(frame) & 4) == 0));
            if al_truthy(&(header_block_too_big(chunks1))) {
                srv_goaway(ss, 11, "header block too large")
            } else if (!al_truthy(&(eh))) {
                h2srvstate_with_cont_chunks(ss, chunks1)
            } else {
                srv_finish_headers(srv_clear_cont(ss), cont_sid, bytes_concat(reverse(chunks1)), h2srvstate_cont_es(ss), handler)
            }
        }
    }

    /// Handle a HEADERS frame: open a new stream (odd, increasing ID) or deliver trailers.
    // local
    // !caps: (!io !actors !e)
    fn srv_on_headers(ss: H2SrvState, frame: H2Frame, handler: impl Fn(H2ReqMap) -> H2RespMap) -> Option<H2SrvState> {
        let sid = h2frame_stream_id(frame);
        let flags = h2frame_flags(frame);
        if ((!h2srvstate_streams(ss).contains_key(sid)) &&
            (((sid & 1) == 0) || (sid <= h2srvstate_last_sid(ss)))) {
            srv_goaway(ss, 1, "invalid client stream ID")
        } else {
            let frag = strip_headers_envelope(flags, h2frame_payload(frame));
            let es = (!((flags & 1) == 0));
            let eh = (!((flags & 4) == 0));
            let ss1 = h2srvstate_with_last_sid(ss, fx_max(sid, h2srvstate_last_sid(ss)));
            if (!al_truthy(&(eh))) {
                h2srvstate_with_cont_es(
                    h2srvstate_with_cont_chunks(h2srvstate_with_cont_sid(ss1, sid), vec![frag]),
                    es
                )
            } else {
                srv_finish_headers(ss1, sid, frag, es, handler)
            }
        }
    }

    /// Handle a DATA frame: connection flow control, idle/closed checks, stream window, max-body,
    /// content-length enforcement, the per-connection buffered-body budget, and dispatch on END_STREAM.
    // local
    // !caps: (!io !actors !e)
    fn srv_on_data(ss: H2SrvState, frame: H2Frame, handler: impl Fn(H2ReqMap) -> H2RespMap) -> Option<H2SrvState> {
        let sid = h2frame_stream_id(frame);
        let flags = h2frame_flags(frame);
        let payload = h2frame_payload(frame);
        let flen = payload.len();
        let writer = h2srvstate_writer(ss);
        let conn_win = h2srvstate_conn_win(ss);
        if (flen > conn_win) {
            srv_goaway(ss, 3, "connection receive window exceeded")
        } else {
            let cwin1 = al_wrap((conn_win - flen));
            let ccons1 = al_wrap((h2srvstate_conn_consumed(ss) + flen));
            let upd_c = (ccons1 >= 16384);
            let ss1 = h2srvstate_with_conn_consumed(
                h2srvstate_with_conn_win(ss, (if al_truthy(&(upd_c)) { al_wrap((cwin1 + ccons1)) } else { cwin1 })),
                (if al_truthy(&(upd_c)) { 0 } else { ccons1 })
            );
            if al_truthy(&(upd_c)) {
                send(writer, acr_h2::H2WriterCmd::H2WSendRaw(acr_h2_frame_window_update(0, ccons1)));
            }
            if al_truthy(&(srv_idle_p(ss1, sid))) {
                srv_goaway(ss1, 1, "DATA on idle stream")
            } else if (!h2srvstate_streams(ss1).contains_key(sid)) {
                srv_reset_stream(ss1, sid, 5)
            } else {
                let st = h2srvstate_streams(ss1).get(sid);
                let data = strip_data_padding(flags, payload);
                let dlen = data.len();
                let nbytes = al_wrap((h2srvstream_recv_bytes(st) + dlen));
                let nbuffered = al_wrap((h2srvstate_buffered(ss1) + dlen));
                let clen = h2srvstream_clen(st);
                let es = (!((flags & 1) == 0));
                let chunks1 = if (dlen == 0) {
                    h2srvstream_body_chunks(st)
                } else {
                    cons(data, h2srvstream_body_chunks(st))
                };
                if (flen > h2srvstream_recv_win(st)) {
                    srv_reset_stream(ss1, sid, 3)
                } else if (nbytes > h2srvstate_max_body(ss1)) {
                    srv_reset_stream(ss1, sid, 8)
                } else if ((clen >= 0) && (nbytes > clen)) {
                    srv_reset_stream(ss1, sid, 1)
                } else if (al_truthy(&(es)) && (clen >= 0) && (!(nbytes == clen))) {
                    srv_reset_stream(ss1, sid, 1)
                } else if al_truthy(&(es)) {
                    srv_dispatch(ss1, sid, h2srvstream_method(st), h2srvstream_path(st), h2srvstream_scheme(st), h2srvstream_authority(st), h2srvstream_headers(st), HashMap::new(), bytes_concat(reverse(chunks1)), handler)
                } else if (nbuffered > h2srvstate_buf_max(ss1)) {
                    srv_reset_stream(ss1, sid, 11)
                } else {
                    let swin1 = al_wrap((h2srvstream_recv_win(st) - flen));
                    let scons1 = al_wrap((h2srvstream_recv_consumed(st) + flen));
                    let upd_s = (scons1 >= 16384);
                    let st1 = make_h2srvstream(
                        h2srvstream_method(st),
                        h2srvstream_path(st),
                        h2srvstream_scheme(st),
                        h2srvstream_authority(st),
                        h2srvstream_headers(st),
                        chunks1,
                        nbytes,
                        clen,
                        (if al_truthy(&(upd_s)) { al_wrap((swin1 + scons1)) } else { swin1 }),
                        (if al_truthy(&(upd_s)) { 0 } else { scons1 })
                    );
                    if al_truthy(&(upd_s)) {
                        send(writer, acr_h2::H2WriterCmd::H2WSendRaw(acr_h2_frame_window_update(sid, scons1)));
                    }
                    h2srvstate_with_buffered(
                        h2srvstate_with_streams(ss1, map_put(h2srvstate_streams(ss1), sid, st1)),
                        nbuffered
                    )
                }
            }
        }
    }

    /// Handle a non-ACK SETTINGS frame from the client.
    // local
    // !caps: (!io !actors)
    fn srv_on_settings(ss: H2SrvState, payload: String) -> Option<H2SrvState> {
        let sv = parse_settings_loop(payload, 0, payload.len(), make_h2settingsvals(
            true,
            0,
            h2srvstate_peer_hdr_tbl(ss),
            h2srvstate_peer_init_win(ss),
            h2srvstate_peer_max_frame(ss),
            0
        ));
        if (!al_truthy(&(h2settingsvals_ok(sv)))) {
            srv_goaway(ss, h2settingsvals_err_code(sv), "invalid SETTINGS")
        } else {
            let acked = srv_ctl_reserve(ss);
            if acked.is_none() {
                None
            } else {
                let writer = h2srvstate_writer(acked);
                send(
                    writer,
                    acr_h2::H2WriterCmd::H2WPeerSettings(
                        h2settingsvals_max_frame(sv),
                        h2settingsvals_init_win(sv),
                        h2settingsvals_hdr_tbl(sv)
                    )
                );
                srv_ctl_emit(acked, acr_h2_frame_settings_ack());
                h2srvstate_with_got_settings(
                    h2srvstate_with_peer_hdr_tbl(
                        h2srvstate_with_peer_init_win(
                            h2srvstate_with_peer_max_frame(acked, h2settingsvals_max_frame(sv)),
                            h2settingsvals_init_win(sv)
                        ),
                        h2settingsvals_hdr_tbl(sv)
                    ),
                    true
                )
            }
        }
    }

    /// Dispatch one validated incoming frame on a server connection; nil ends the connection.
    // local
    // !caps: (!io !actors !e)
    fn srv_on_frame(ss: H2SrvState, frame: H2Frame, handler: impl Fn(H2ReqMap) -> H2RespMap) -> Option<H2SrvState> {
        let ftype = h2frame_ftype(frame);
        let flags = h2frame_flags(frame);
        let sid = h2frame_stream_id(frame);
        let payload = h2frame_payload(frame);
        let writer = h2srvstate_writer(ss);
        if (h2srvstate_cont_sid(ss) > 0) {
            srv_on_continuation(ss, frame, handler)
        } else if ((!al_truthy(&(h2srvstate_got_settings(ss)))) && (!((ftype == 4) && ((flags & 1) == 0)))) {
            srv_goaway(ss, 1, "first frame must be SETTINGS")
        } else if (ftype == 9) {
            srv_goaway(ss, 1, "unexpected CONTINUATION frame")
        } else if (ftype == 4) {
            if (!((flags & 1) == 0)) {
                ss
            } else {
                srv_on_settings(ss, payload)
            }
        } else if (ftype == 6) {
            if ((flags & 1) == 0) {
                srv_send_ctl(ss, acr_h2_frame_ping(payload, true))
            } else {
                ss
            }
        } else if (ftype == 8) {
            if (sid == 0) {
                send(writer, acr_h2::H2WriterCmd::H2WWindowUpdate(0, read_u31_be(payload, 0)));
                ss
            } else if al_truthy(&(srv_idle_p(ss, sid))) {
                srv_goaway(ss, 1, "WINDOW_UPDATE on idle stream")
            } else if h2srvstate_active(ss).contains_key(sid) {
                send(writer, acr_h2::H2WriterCmd::H2WWindowUpdate(sid, read_u31_be(payload, 0)));
                ss
            } else {
                ss
            }
        } else if (ftype == 3) {
            if al_truthy(&(srv_idle_p(ss, sid))) {
                srv_goaway(ss, 1, "RST_STREAM on idle stream")
            } else {
                send(writer, acr_h2::H2WriterCmd::H2WCancelStream(sid));
                h2srvstate_with_active(srv_drop_stream(ss, sid), active_clear(h2srvstate_active(ss), sid, 1))
            }
        } else if (ftype == 7) {
            send(writer, acr_h2::H2WriterCmd::H2WStop(None));
            srv_wake_reader(ss);
            None
        } else if (ftype == 5) {
            srv_goaway(ss, 1, "PUSH_PROMISE from client")
        } else if (ftype == 1) {
            srv_on_headers(ss, frame, handler)
        } else if (ftype == 0) {
            srv_on_data(ss, frame, handler)
        } else {
            ss
        }
    }

    /// Server connection coordinator loop: processes frames and lifecycle events without blocking on handlers.
    // local
    // !caps: (!io !actors !e)
    fn h2_srv_coord_loop(ss: H2SrvState, handler: impl Fn(H2ReqMap) -> H2RespMap) -> Symbol {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_h2::H2SrvCoordMsg::H2SrvStopConn => {
                send(
                    h2srvstate_writer(ss),
                    acr_h2::H2WriterCmd::H2WGoAwayAndClose(h2srvstate_last_sid(ss), 0, "server stopping", None)
                );
                srv_wake_reader(ss);
                sym("stopped")
            }
            acr_h2::H2SrvCoordMsg::H2SrvInEof => {
                send(h2srvstate_writer(ss), acr_h2::H2WriterCmd::H2WStop(None));
                srv_wake_reader(ss);
                sym("eof")
            }
            acr_h2::H2SrvCoordMsg::H2SrvInErr(code, detail) => {
                send(
                    h2srvstate_writer(ss),
                    acr_h2::H2WriterCmd::H2WGoAwayAndClose(h2srvstate_last_sid(ss), code, detail, None)
                );
                srv_wake_reader(ss);
                sym("proto-err")
            }
            acr_h2::H2SrvCoordMsg::H2SrvWriterEv(sid, kind) => {
                h2_srv_coord_loop(srv_apply_writer_ev(ss, sid, kind), handler)
            }
            acr_h2::H2SrvCoordMsg::H2SrvCtlAck => {
                h2_srv_coord_loop(h2srvstate_with_ctl_pending(ss, fx_max(0, al_wrap((h2srvstate_ctl_pending(ss) - 1)))), handler)
            }
            acr_h2::H2SrvCoordMsg::H2SrvHandlerDone(sid) => {
                h2_srv_coord_loop(h2srvstate_with_active(ss, active_clear(h2srvstate_active(ss), sid, 2)), handler)
            }
            acr_h2::H2SrvCoordMsg::H2SrvInFrame(frame) => {
                let r = srv_on_frame(ss, frame, handler);
                if r.is_none() {
                    sym("closed")
                } else {
                    h2_srv_coord_loop(srv_grant_credit(r), handler)
                }
            }
        }
    }

    /// Run the HTTP/2 server protocol over a connected transport with explicit receive body and
    /// concurrent-stream bounds (advertised as SETTINGS_MAX_CONCURRENT_STREAMS).
    // !caps: (!io !actors !e)
    pub fn acr_h2_serve_transport_opts(tr: H2Transport, handler: impl Fn(H2ReqMap) -> H2RespMap, max_body: i64, max_streams: i64) -> Symbol {
        match transport_read_exact(tr, "", 24, 10000) {
            acr_h2::H2ExactRes::H2ExactEof => {
                transport_close(tr);
                sym("bad-preface")
            }
            acr_h2::H2ExactRes::H2ExactOk(pref, rest) => {
                if (!(pref == acr_h2_preface())) {
                    transport_close(tr);
                    sym("bad-preface")
                } else {
                    let init_settings = acr_h2_frame_settings(vec![cons(3, max_streams), cons(4, 65535), cons(5, 16384), cons(6, acr_h2_max_header_list())]);
                    let ok_w = transport_write_all(tr, init_settings, 10000);
                    if (!al_truthy(&(ok_w))) {
                        transport_close(tr);
                        sym("write-err")
                    } else {
                        let coord = self_();
                        let writer = spawn(
                            (|| {
                                h2_writer_loop(make_h2wstate(
                                    tr,
                                    acr_h2_hpack_new(4096),
                                    65535,
                                    65535,
                                    16384,
                                    HashMap::new(),
                                    None,
                                    None,
                                    coord,
                                    None
                                ))
                            }),
                            None
                        );
                        let reader: Pid<H2ReaderMsg> = spawn(
                            (|| {
                                transport_watch(tr);
                                h2_srv_reader_loop(tr, rest, 16384, coord, acr_h2_reader_window())
                            }),
                            None
                        );
                        h2_srv_coord_loop(make_h2srvstate(
                            writer,
                            reader,
                            acr_h2_hpack_new(4096),
                            HashMap::new(),
                            HashMap::new(),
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
                            fx_max(acr_h2_max_conn_buffer(), max_body),
                            0,
                            0,
                            0
                        ), handler)
                    }
                }
            }
        }
    }

    /// Run the HTTP/2 server protocol over an already-connected pluggable H2Transport (h2c or TLS ALPN h2).
    // !caps: (!io !actors !e)
    pub fn acr_h2_serve_transport(tr: H2Transport, handler: impl Fn(H2ReqMap) -> H2RespMap) -> Symbol {
        acr_h2_serve_transport_opts(tr, handler, acr_h2_default_max_body(), 128)
    }

    /// Notify all active server connection coordinators to stop gracefully.
    // local
    // !caps: !actors
    fn stop_all_srv_conns(conns: Vec<Pid<H2SrvCoordMsg>>) -> bool {
        if conns.is_none() {
            true
        } else {
            send(head(conns), acr_h2::H2SrvCoordMsg::H2SrvStopConn);
            stop_all_srv_conns(tail(conns))
        }
    }

    /// After asking the accepter to stop, close every descriptor it still hands over until it confirms exit.
    // local
    // !caps: (!io !actors)
    fn h2_srv_mgr_drain() -> bool {
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_h2::H2SrvMgrMsg::H2MgrAccept(cfd) => {
                        net::acr_tcp_close(cfd);
                        h2_srv_mgr_drain()
                    }
                    acr_h2::H2SrvMgrMsg::H2MgrAccepterDone => {
                        true
                    }
                }
            }
        }
    }

    /// Server manager actor tracking accepted connections; on stop it drains the accepter before
    /// closing the listener so no accepted descriptor is ever orphaned.
    // local
    // !caps: (!io !actors !e)
    fn h2_srv_mgr_loop(handler: impl Fn(H2ReqMap) -> H2RespMap, lfd: i64, max_body: i64, max_streams: i64, acc: Pid<H2AcceptMsg>, conns: HashMap<Pid<H2SrvCoordMsg>, bool>) -> Symbol {
        let mself = self_();
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_h2::H2SrvMgrMsg::H2MgrAccept(cfd) => {
                let cpid = spawn(
                    (|| {
                        acr_h2_serve_transport_opts(acr_h2_tcp_transport(cfd), handler, max_body, max_streams);
                        send(mself, acr_h2::H2SrvMgrMsg::H2MgrConnDone(self_()));
                        sym("done")
                    }),
                    None
                );
                h2_srv_mgr_loop(handler, lfd, max_body, max_streams, acc, map_put(conns, cpid, true))
            }
            acr_h2::H2SrvMgrMsg::H2MgrConnDone(cpid) => {
                h2_srv_mgr_loop(handler, lfd, max_body, max_streams, acc, map_del(conns, cpid))
            }
            acr_h2::H2SrvMgrMsg::H2MgrAccepterDone => {
                h2_srv_mgr_loop(handler, lfd, max_body, max_streams, acc, conns)
            }
            acr_h2::H2SrvMgrMsg::H2MgrStop(reply_to) => {
                send(acc, acr_h2::H2AcceptMsg::H2AcceptStop);
                h2_srv_mgr_drain();
                net::acr_tcp_close(lfd);
                stop_all_srv_conns(map_keys(conns));
                send(reply_to, acr_h2::H2SrvMgrReply::H2MgrStopped(mself));
                sym("stopped")
            }
        }
    }

    /// TCP accept loop forwarding accepted fds to the manager; the stop request is checked before every
    /// accept, and the manager is told when the loop has exited.
    // local
    // !caps: (!io !actors)
    fn h2_accept_loop(lfd: i64, mgr: Pid<H2SrvMgrMsg>) -> Symbol {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                let cfd = net::acr_tcp_accept_opt(lfd, 200);
                if (!cfd.is_none()) {
                    send(mgr, acr_h2::H2SrvMgrMsg::H2MgrAccept(cfd));
                }
                h2_accept_loop(lfd, mgr)
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_h2::H2AcceptMsg::H2AcceptStop => {
                        send(mgr, acr_h2::H2SrvMgrMsg::H2MgrAccepterDone);
                        sym("stopped")
                    }
                }
            }
        }
    }

    /// Start a multiplexed HTTP/2 (h2c) server with explicit max request body and max concurrent streams.
    // !caps: (!io !actors !e)
    pub fn acr_h2_start_opts(port: i64, handler: impl Fn(H2ReqMap) -> H2RespMap, max_body: i64, max_streams: i64) -> Option<H2Server> {
        let lp = net::acr_tcp_listen_opt(port);
        if lp.is_none() {
            None
        } else {
            let lfd = head(lp);
            let bport = tail(lp);
            let mgr = spawn(
                (|| {
                    let mself = self_();
                    let acc = spawn(
                        (|| {
                            h2_accept_loop(lfd, mself)
                        }),
                        None
                    );
                    h2_srv_mgr_loop(handler, lfd, max_body, max_streams, acc, HashMap::new())
                }),
                None
            );
            make_h2server(lfd, bport, mgr)
        }
    }

    /// Start a multiplexed HTTP/2 (h2c) server on port (0 for ephemeral) with handler and default bounds.
    // !caps: (!io !actors !e)
    pub fn acr_h2_start(port: i64, handler: impl Fn(H2ReqMap) -> H2RespMap) -> Option<H2Server> {
        acr_h2_start_opts(port, handler, acr_h2_default_max_body(), 128)
    }

    /// Alias for acr-h2-start matching acr_http/acr_ws naming conventions.
    // !caps: (!io !actors !e)
    pub fn acr_h2_serve(port: i64, handler: impl Fn(H2ReqMap) -> H2RespMap) -> Option<H2Server> {
        acr_h2_start(port, handler)
    }

    /// Return the bound TCP port of a running H2Server.
    pub fn acr_h2_port(srv: H2Server) -> i64 {
        h2server_port(srv)
    }

    /// Stop a running H2Server: the manager stops the accepter, closes late descriptors and the
    /// listener, and notifies active connections before confirming.
    // !caps: (!io !actors)
    pub fn acr_h2_stop(srv: H2Server) -> bool {
        let me = self_();
        let mgr = h2server_mgr(srv);
        send(mgr, acr_h2::H2SrvMgrMsg::H2MgrStop(me));
        let __xar_msg = recv_timeout(10000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_h2::H2SrvMgrReply::H2MgrStopped(from) if (from == mgr) => {
                        true
                    }
                    _ => None
                }
            }
        }
    }

    /// Fail all pending client streams with res.
    // local
    // !caps: !actors
    fn fail_all_cli_streams(streams: HashMap<i64, H2CliStream>, ks: Vec<i64>, cself: Pid<H2ClientCmd>, res: H2Result) -> bool {
        if ks.is_none() {
            true
        } else {
            let sid = head(ks);
            let st = streams.get(sid);
            send(h2clistream_reply_to(st), acr_h2::H2ClientReply::H2StreamDone(cself, sid, res));
            fail_all_cli_streams(streams, tail(ks), cself, res)
        }
    }

    /// Fail all queued (never sent) client requests with res.
    // local
    // !caps: !actors
    fn fail_cli_queue(q: Vec<H2CliQueued>, cself: Pid<H2ClientCmd>, res: H2Result) -> bool {
        if q.is_none() {
            true
        } else {
            let item = head(q);
            send(
                h2cliqueued_reply_to(item),
                acr_h2::H2ClientReply::H2StreamDone(cself, h2cliqueued_sid(item), res)
            );
            fail_cli_queue(tail(q), cself, res)
        }
    }

    /// Fail every live PING waiter with a nil answer.
    // local
    // !caps: !actors
    fn fail_all_ping_waiters(waiters: HashMap<String, H2PingWait>, ks: Vec<String>, cself: Pid<H2ClientCmd>) -> bool {
        if ks.is_none() {
            true
        } else {
            let w = waiters.get(head(ks));
            let rt = h2pingwait_reply_to(w);
            if (!rt.is_none()) {
                send(rt, acr_h2::H2ClientReply::H2PingAns(cself, h2pingwait_token(w), None));
            }
            fail_all_ping_waiters(waiters, tail(ks), cself)
        }
    }

    /// Fail every stream, queued request, and PING waiter of a client connection.
    // local
    // !caps: !actors
    fn cli_fail_everything(cs: H2CliState, res: H2Result) -> bool {
        let cself = self_();
        let streams = h2clistate_streams(cs);
        let pings = h2clistate_pings(cs);
        fail_all_cli_streams(streams, map_keys(streams), cself, res);
        fail_cli_queue(h2clistate_queue(cs), cself, res);
        fail_all_ping_waiters(pings, map_keys(pings), cself)
    }

    /// Tell this connection's reader to exit, so a reader parked on credit never outlives its
    /// coordinator. Harmless when the reader already exited: a send to a dead actor is dropped.
    // local
    // !caps: !actors
    fn cli_wake_reader(cs: H2CliState) -> bool {
        send(h2clistate_reader(cs), acr_h2::H2ReaderMsg::H2RdStop);
        true
    }

    /// Send a connection error GOAWAY, fail everything, and end the coordinator (nil result).
    // local
    // !caps: !actors
    fn cli_fatal(cs: H2CliState, code: i64, detail: String) -> Option<H2CliState> {
        send(h2clistate_writer(cs), acr_h2::H2WriterCmd::H2WGoAwayAndClose(0, code, detail, None));
        cli_wake_reader(cs);
        cli_fail_everything(cs, acr_h2::H2Result::H2Err(detail));
        None
    }

    /// Hand one control reply (PING ACK / SETTINGS ACK) to the writer under bounded credit; past
    /// acr-h2-max-pending-ctl unflushed replies or acr-h2-max-ctl-frames control frames from this server,
    /// answer GOAWAY ENHANCE_YOUR_CALM (0x0b) and end the connection rather than queueing without bound.
    // local
    // !caps: !actors
    fn cli_ctl_reserve(cs: H2CliState) -> Option<H2CliState> {
        let nrecv = al_wrap((h2clistate_ctl_recv(cs) + 1));
        if ((h2clistate_ctl_pending(cs) >= acr_h2_max_pending_ctl()) || (nrecv > acr_h2_max_ctl_frames())) {
            cli_fatal(cs, 11, "control frame flood")
        } else {
            h2clistate_with_ctl_recv(
                h2clistate_with_ctl_pending(cs, al_wrap((h2clistate_ctl_pending(cs) + 1))),
                nrecv
            )
        }
    }

    /// Queue one reserved control reply for the writer.
    // local
    // !caps: !actors
    fn cli_ctl_emit(cs: H2CliState, wire: String) -> H2CliState {
        send(h2clistate_writer(cs), acr_h2::H2WriterCmd::H2WSendCtl(wire));
        cs
    }

    /// Reserve credit for one control reply and queue it.
    // local
    // !caps: !actors
    fn cli_send_ctl(cs: H2CliState, wire: String) -> Option<H2CliState> {
        let res = cli_ctl_reserve(cs);
        if res.is_none() {
            None
        } else {
            cli_ctl_emit(res, wire)
        }
    }

    /// Count one consumed frame and refill the reader's credit window in batches.
    // local
    // !caps: !actors
    fn cli_grant_credit(cs: H2CliState) -> H2CliState {
        let n = al_wrap((h2clistate_rd_consumed(cs) + 1));
        if (n < reader_refill()) {
            h2clistate_with_rd_consumed(cs, n)
        } else {
            send(h2clistate_reader(cs), acr_h2::H2ReaderMsg::H2RdCredit(n));
            h2clistate_with_rd_consumed(cs, 0)
        }
    }

    /// Send queued requests while the peer's MAX_CONCURRENT_STREAMS allows more open streams.
    // local
    // !caps: !actors
    fn cli_dispatch(cs: H2CliState) -> H2CliState {
        let q = h2clistate_queue(cs);
        let streams = h2clistate_streams(cs);
        if (q.is_none() ||
            al_truthy(&(h2clistate_goaway_recvd(cs))) ||
            (streams.len() >= h2clistate_peer_max_streams(cs))) {
            cs
        } else {
            let item = head(q);
            let sid = h2cliqueued_sid(item);
            let st = make_h2clistream(
                h2cliqueued_reply_to(item),
                h2cliqueued_method(item),
                0,
                HashMap::new(),
                None,
                0,
                -1,
                65535,
                0,
                None
            );
            send(
                h2clistate_writer(cs),
                acr_h2::H2WriterCmd::H2WSendReq(
                    sid,
                    h2cliqueued_method(item),
                    h2cliqueued_path(item),
                    h2clistate_scheme(cs),
                    h2clistate_authority(cs),
                    h2cliqueued_headers(item),
                    h2cliqueued_body(item)
                )
            );
            cli_dispatch(h2clistate_with_last_sent(
                h2clistate_with_streams(h2clistate_with_queue(cs, tail(q)), map_put(streams, sid, st)),
                sid
            ))
        }
    }

    /// Complete stream sid with res, dropping any unsent upload body in the writer and freeing its slot.
    // local
    // !caps: !actors
    fn cli_stream_done(cs: H2CliState, sid: i64, res: H2Result) -> H2CliState {
        let st = h2clistate_streams(cs).get(sid);
        send(h2clistate_writer(cs), acr_h2::H2WriterCmd::H2WCancelStream(sid));
        send(h2clistream_reply_to(st), acr_h2::H2ClientReply::H2StreamDone(self_(), sid, res));
        cli_dispatch(h2clistate_with_streams(cs, map_del(h2clistate_streams(cs), sid)))
    }

    /// Reset stream sid with err-code and fail its caller with an H2Err detail.
    // local
    // !caps: !actors
    fn cli_stream_error(cs: H2CliState, sid: i64, err_code: i64, detail: String) -> H2CliState {
        send(h2clistate_writer(cs), acr_h2::H2WriterCmd::H2WCancelAndReset(sid, err_code));
        cli_stream_done(cs, sid, acr_h2::H2Result::H2Err(detail))
    }

    /// Return t when sid is a stream this client never sent (or an even server-initiated ID).
    // local
    fn cli_idle_p(cs: H2CliState, sid: i64) -> bool {
        (((sid & 1) == 0) || (sid > h2clistate_last_sent(cs)))
    }

    /// Return t when a response body must match content-length (not HEAD, 204, or 304).
    // local
    fn cli_clen_enforced(st: H2CliStream) -> bool {
        (
            (h2clistream_clen(st) >= 0) &&
            (
                (!(h2clistream_method(st) == "HEAD")) &&
                ((!(h2clistream_status(st) == 204)) && (!(h2clistream_status(st) == 304)))
            )
        )
    }

    /// Finish stream sid with H2Ok after verifying the received body against content-length.
    /// Cancel any still-open upload on sid (e.g. early trailers-only rejection) so the writer drops it.
    // local
    // !caps: !actors
    fn cli_complete(cs: H2CliState, sid: i64, st: H2CliStream, trailers: HashMap<String, String>) -> H2CliState {
        if (al_truthy(&(cli_clen_enforced(st))) && (!(h2clistream_clen(st) == h2clistream_recv_bytes(st)))) {
            cli_stream_error(cs, sid, 1, "content-length mismatch")
        } else {
            send(h2clistate_writer(cs), acr_h2::H2WriterCmd::H2WResetIfOpen(sid, 8));
            cli_stream_done(cs, sid, acr_h2::H2Result::H2Ok(
                h2clistream_status(st),
                h2clistream_headers(st),
                bytes_concat(reverse(h2clistream_body_chunks(st))),
                sid,
                trailers
            ))
        }
    }

    /// Handle the response HEADERS block: validate pseudo-headers, skip interim 1xx, and complete or record it.
    // local
    // !caps: !actors
    fn cli_on_response_headers(cs: H2CliState, sid: i64, st: H2CliStream, pairs: Vec<(String, String)>, es: bool) -> H2CliState {
        let ph = parse_header_block(pairs, 1);
        let status = h2parsedheaders_status(ph);
        if (!(h2parsedheaders_err(ph) == "")) {
            cli_stream_error(cs, sid, 1, concat("malformed response headers: ", h2parsedheaders_err(ph)))
        } else if (status < 200) {
            if (al_truthy(&(es)) || (status == 101)) {
                cli_stream_error(cs, sid, 1, "invalid interim response")
            } else {
                cs
            }
        } else {
            let st1 = make_h2clistream(
                h2clistream_reply_to(st),
                h2clistream_method(st),
                status,
                h2parsedheaders_headers(ph),
                h2clistream_body_chunks(st),
                h2clistream_recv_bytes(st),
                h2parsedheaders_clen(ph),
                h2clistream_recv_win(st),
                h2clistream_recv_consumed(st),
                true
            );
            if al_truthy(&(es)) {
                cli_complete(cs, sid, st1, HashMap::new())
            } else {
                h2clistate_with_streams(cs, map_put(h2clistate_streams(cs), sid, st1))
            }
        }
    }

    /// Handle trailing HEADERS: they must end the stream and hold no pseudo-headers.
    // local
    // !caps: !actors
    fn cli_on_trailers(cs: H2CliState, sid: i64, st: H2CliStream, pairs: Vec<(String, String)>, es: bool) -> H2CliState {
        let ph = parse_header_block(pairs, 2);
        if (!al_truthy(&(es))) {
            cli_stream_error(cs, sid, 1, "trailers without END_STREAM")
        } else if (!(h2parsedheaders_err(ph) == "")) {
            cli_stream_error(cs, sid, 1, concat("malformed trailers: ", h2parsedheaders_err(ph)))
        } else {
            cli_complete(cs, sid, st, h2parsedheaders_headers(ph))
        }
    }

    /// Decode a complete client header block (HPACK state stays in sync for closed streams too).
    // local
    // !caps: !actors
    fn cli_finish_headers(cs: H2CliState, sid: i64, hblock: String, es: bool) -> Option<H2CliState> {
        match acr_h2_hpack_decode(h2clistate_hpack(cs), hblock) {
            acr_h2::HpackDecodeRes::HpackErr(detail) => {
                cli_fatal(cs, 9, detail)
            }
            acr_h2::HpackDecodeRes::HpackOk(pairs, hpack1) => {
                let cs1 = h2clistate_with_hpack(cs, hpack1);
                if (!h2clistate_streams(cs1).contains_key(sid)) {
                    cs1
                } else {
                    let st = h2clistate_streams(cs1).get(sid);
                    if al_truthy(&(h2clistream_headers_done(st))) {
                        cli_on_trailers(cs1, sid, st, pairs, es)
                    } else {
                        cli_on_response_headers(cs1, sid, st, pairs, es)
                    }
                }
            }
        }
    }

    /// Clear any pending CONTINUATION accumulation.
    // local
    fn cli_clear_cont(cs: H2CliState) -> H2CliState {
        h2clistate_with_cont_es(h2clistate_with_cont_chunks(h2clistate_with_cont_sid(cs, 0), None), None)
    }

    /// Handle a CONTINUATION frame while a header block is open on cont-sid.
    // local
    // !caps: !actors
    fn cli_on_continuation(cs: H2CliState, frame: H2Frame) -> Option<H2CliState> {
        let cont_sid = h2clistate_cont_sid(cs);
        if ((!(h2frame_ftype(frame) == 9)) || (!(h2frame_stream_id(frame) == cont_sid))) {
            cli_fatal(cs, 1, "expected CONTINUATION frame")
        } else {
            let chunks1 = cons(h2frame_payload(frame), h2clistate_cont_chunks(cs));
            let eh = (!((h2frame_flags(frame) & 4) == 0));
            if al_truthy(&(header_block_too_big(chunks1))) {
                cli_fatal(cs, 11, "header block too large")
            } else if (!al_truthy(&(eh))) {
                h2clistate_with_cont_chunks(cs, chunks1)
            } else {
                cli_finish_headers(cli_clear_cont(cs), cont_sid, bytes_concat(reverse(chunks1)), h2clistate_cont_es(cs))
            }
        }
    }

    /// Handle a DATA frame: connection flow control, idle/order checks, stream window, max-body and
    /// content-length enforcement, and completion on END_STREAM.
    // local
    // !caps: !actors
    fn cli_on_data(cs: H2CliState, frame: H2Frame) -> Option<H2CliState> {
        let sid = h2frame_stream_id(frame);
        let flags = h2frame_flags(frame);
        let payload = h2frame_payload(frame);
        let flen = payload.len();
        let writer = h2clistate_writer(cs);
        let conn_win = h2clistate_conn_win(cs);
        if (flen > conn_win) {
            cli_fatal(cs, 3, "connection receive window exceeded")
        } else {
            let cwin1 = al_wrap((conn_win - flen));
            let ccons1 = al_wrap((h2clistate_conn_consumed(cs) + flen));
            let upd_c = (ccons1 >= 16384);
            let cs1 = h2clistate_with_conn_consumed(
                h2clistate_with_conn_win(cs, (if al_truthy(&(upd_c)) { al_wrap((cwin1 + ccons1)) } else { cwin1 })),
                (if al_truthy(&(upd_c)) { 0 } else { ccons1 })
            );
            if al_truthy(&(upd_c)) {
                send(writer, acr_h2::H2WriterCmd::H2WSendRaw(acr_h2_frame_window_update(0, ccons1)));
            }
            if al_truthy(&(cli_idle_p(cs1, sid))) {
                cli_fatal(cs1, 1, "DATA on idle stream")
            } else if (!h2clistate_streams(cs1).contains_key(sid)) {
                cs1
            } else {
                let st = h2clistate_streams(cs1).get(sid);
                let data = strip_data_padding(flags, payload);
                let nbytes = al_wrap((h2clistream_recv_bytes(st) + data.len()));
                let es = (!((flags & 1) == 0));
                let chunks1 = if (data.len() == 0) {
                    h2clistream_body_chunks(st)
                } else {
                    cons(data, h2clistream_body_chunks(st))
                };
                let swin1 = al_wrap((h2clistream_recv_win(st) - flen));
                let scons1 = al_wrap((h2clistream_recv_consumed(st) + flen));
                let upd_s = ((!al_truthy(&(es))) && (scons1 >= 16384));
                let st1 = make_h2clistream(
                    h2clistream_reply_to(st),
                    h2clistream_method(st),
                    h2clistream_status(st),
                    h2clistream_headers(st),
                    chunks1,
                    nbytes,
                    h2clistream_clen(st),
                    (if al_truthy(&(upd_s)) { al_wrap((swin1 + scons1)) } else { swin1 }),
                    (if al_truthy(&(upd_s)) { 0 } else { scons1 }),
                    true
                );
                if (!al_truthy(&(h2clistream_headers_done(st)))) {
                    cli_stream_error(cs1, sid, 1, "DATA before response HEADERS")
                } else if (flen > h2clistream_recv_win(st)) {
                    cli_stream_error(cs1, sid, 3, "stream flow control error")
                } else if (nbytes > h2clistate_max_body(cs1)) {
                    cli_stream_error(cs1, sid, 8, "response body exceeds max-body")
                } else if (al_truthy(&(cli_clen_enforced(st))) && (nbytes > h2clistream_clen(st))) {
                    cli_stream_error(cs1, sid, 1, "content-length mismatch")
                } else if al_truthy(&(es)) {
                    cli_complete(cs1, sid, st1, HashMap::new())
                } else {
                    if al_truthy(&(upd_s)) {
                        send(writer, acr_h2::H2WriterCmd::H2WSendRaw(acr_h2_frame_window_update(sid, scons1)));
                    }
                    h2clistate_with_streams(cs1, map_put(h2clistate_streams(cs1), sid, st1))
                }
            }
        }
    }

    /// Handle a non-ACK SETTINGS frame from the server, including SETTINGS_MAX_CONCURRENT_STREAMS.
    // local
    // !caps: !actors
    fn cli_on_settings(cs: H2CliState, payload: String) -> Option<H2CliState> {
        let sv = parse_settings_loop(payload, 0, payload.len(), make_h2settingsvals(
            true,
            0,
            h2clistate_peer_hdr_tbl(cs),
            h2clistate_peer_init_win(cs),
            h2clistate_peer_max_frame(cs),
            h2clistate_peer_max_streams(cs)
        ));
        if (!al_truthy(&(h2settingsvals_ok(sv)))) {
            cli_fatal(cs, h2settingsvals_err_code(sv), "invalid peer SETTINGS")
        } else {
            let acked = cli_ctl_reserve(cs);
            if acked.is_none() {
                None
            } else {
                let writer = h2clistate_writer(acked);
                send(
                    writer,
                    acr_h2::H2WriterCmd::H2WPeerSettings(
                        h2settingsvals_max_frame(sv),
                        h2settingsvals_init_win(sv),
                        h2settingsvals_hdr_tbl(sv)
                    )
                );
                cli_ctl_emit(acked, acr_h2_frame_settings_ack());
                cli_dispatch(h2clistate_with_got_settings(
                    h2clistate_with_peer_max_streams(
                        h2clistate_with_peer_hdr_tbl(
                            h2clistate_with_peer_init_win(
                                h2clistate_with_peer_max_frame(acked, h2settingsvals_max_frame(sv)),
                                h2settingsvals_init_win(sv)
                            ),
                            h2settingsvals_hdr_tbl(sv)
                        ),
                        h2settingsvals_max_streams(sv)
                    ),
                    true
                ))
            }
        }
    }

    /// Fail streams above last-sid on GOAWAY, cancelling their outbound uploads in the writer.
    // local
    // !caps: !actors
    fn fail_streams_after_goaway(cs: H2CliState, ks: Vec<i64>, last_sid: i64, res: H2Result) -> H2CliState {
        if ks.is_none() {
            cs
        } else {
            let sid = head(ks);
            if (sid > last_sid) {
                let st = h2clistate_streams(cs).get(sid);
                send(h2clistate_writer(cs), acr_h2::H2WriterCmd::H2WCancelStream(sid));
                send(h2clistream_reply_to(st), acr_h2::H2ClientReply::H2StreamDone(self_(), sid, res));
                fail_streams_after_goaway(h2clistate_with_streams(cs, map_del(h2clistate_streams(cs), sid)), tail(ks), last_sid, res)
            } else {
                fail_streams_after_goaway(cs, tail(ks), last_sid, res)
            }
        }
    }

    /// Handle a GOAWAY frame: unprocessed streams and every queued request fail; no new streams open.
    // local
    // !caps: !actors
    fn cli_on_goaway(cs: H2CliState, payload: String) -> H2CliState {
        let lsid = read_u31_be(payload, 0);
        let ecode = read_u32_be(payload, 4);
        let dbg = if (payload.len() > 8) {
            (&payload[8..payload.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            ""
        };
        let res = acr_h2::H2Result::H2GoAwayErr(lsid, ecode, dbg);
        let cs1 = fail_streams_after_goaway(cs, map_keys(h2clistate_streams(cs)), lsid, res);
        fail_cli_queue(h2clistate_queue(cs1), self_(), res);
        h2clistate_with_goaway_recvd(h2clistate_with_queue(cs1, None), true)
    }

    /// Handle a PING frame: answer pings under bounded control credit and resolve the matching waiter of
    /// a PING ACK.
    // local
    // !caps: !actors
    fn cli_on_ping(cs: H2CliState, flags: i64, payload: String) -> Option<H2CliState> {
        let pings = h2clistate_pings(cs);
        if ((flags & 1) == 0) {
            cli_send_ctl(cs, acr_h2_frame_ping(payload, true))
        } else if (!pings.contains_key(payload)) {
            cs
        } else {
            let w = pings.get(payload);
            let rt = h2pingwait_reply_to(w);
            if (!rt.is_none()) {
                send(rt, acr_h2::H2ClientReply::H2PingAns(self_(), h2pingwait_token(w), payload));
            }
            h2clistate_with_pings(cs, map_del(pings, payload))
        }
    }

    /// Dispatch one validated incoming frame on a client connection; nil ends the connection.
    // local
    // !caps: !actors
    fn cli_on_frame(cs: H2CliState, frame: H2Frame) -> Option<H2CliState> {
        let ftype = h2frame_ftype(frame);
        let flags = h2frame_flags(frame);
        let sid = h2frame_stream_id(frame);
        let payload = h2frame_payload(frame);
        let writer = h2clistate_writer(cs);
        if (h2clistate_cont_sid(cs) > 0) {
            cli_on_continuation(cs, frame)
        } else if ((!al_truthy(&(h2clistate_got_settings(cs)))) && (!((ftype == 4) && ((flags & 1) == 0)))) {
            cli_fatal(cs, 1, "first server frame must be SETTINGS")
        } else if (ftype == 9) {
            cli_fatal(cs, 1, "unexpected CONTINUATION frame")
        } else if (ftype == 4) {
            if (!((flags & 1) == 0)) {
                cs
            } else {
                cli_on_settings(cs, payload)
            }
        } else if (ftype == 6) {
            cli_on_ping(cs, flags, payload)
        } else if (ftype == 8) {
            if ((!(sid == 0)) && al_truthy(&(cli_idle_p(cs, sid)))) {
                cli_fatal(cs, 1, "WINDOW_UPDATE on idle stream")
            } else {
                send(writer, acr_h2::H2WriterCmd::H2WWindowUpdate(sid, read_u31_be(payload, 0)));
                cs
            }
        } else if (ftype == 3) {
            if al_truthy(&(cli_idle_p(cs, sid))) {
                cli_fatal(cs, 1, "RST_STREAM on idle stream")
            } else if h2clistate_streams(cs).contains_key(sid) {
                send(writer, acr_h2::H2WriterCmd::H2WCancelStream(sid));
                cli_stream_done(cs, sid, acr_h2::H2Result::H2StreamReset(sid, read_u32_be(payload, 0)))
            } else {
                cs
            }
        } else if (ftype == 7) {
            cli_on_goaway(cs, payload)
        } else if (ftype == 5) {
            cli_fatal(cs, 1, "PUSH_PROMISE received with ENABLE_PUSH=0")
        } else if (ftype == 1) {
            if al_truthy(&(cli_idle_p(cs, sid))) {
                cli_fatal(cs, 1, "HEADERS on idle stream")
            } else {
                let frag = strip_headers_envelope(flags, payload);
                let es = (!((flags & 1) == 0));
                let eh = (!((flags & 4) == 0));
                if (!al_truthy(&(eh))) {
                    h2clistate_with_cont_es(
                        h2clistate_with_cont_chunks(h2clistate_with_cont_sid(cs, sid), vec![frag]),
                        es
                    )
                } else {
                    cli_finish_headers(cs, sid, frag, es)
                }
            }
        } else if (ftype == 0) {
            cli_on_data(cs, frame)
        } else {
            cs
        }
    }

    /// Queue a new request with the next stream ID (sent as soon as a concurrency slot is free).
    // local
    // !caps: !actors
    fn cli_on_req(cs: H2CliState, reply_to: Pid<H2ClientReply>, method: String, path: String, headers: HashMap<String, String>, body: String) -> H2CliState {
        let sid = h2clistate_next_sid(cs);
        let cself = self_();
        if (al_truthy(&(h2clistate_goaway_recvd(cs))) ||
            (sid > 2147483647) ||
            (h2clistate_queue(cs).len() >= 4096)) {
            send(reply_to, acr_h2::H2ClientReply::H2StreamStarted(cself, -1));
            cs
        } else {
            send(reply_to, acr_h2::H2ClientReply::H2StreamStarted(cself, sid));
            cli_dispatch(h2clistate_with_next_sid(
                h2clistate_with_queue(
                    cs,
                    append(h2clistate_queue(cs), vec![make_h2cliqueued(sid, reply_to, method, path, headers, body)])
                ),
                al_wrap((sid + 2))
            ))
        }
    }

    /// Return t when q holds a queued request for sid.
    // local
    fn cli_queue_has(q: Vec<H2CliQueued>, sid: i64) -> bool {
        if q.is_none() {
            None
        } else if (h2cliqueued_sid(head(q)) == sid) {
            true
        } else {
            cli_queue_has(tail(q), sid)
        }
    }

    /// Remove the queued request for sid from q.
    // local
    fn cli_queue_remove(q: Vec<H2CliQueued>, sid: i64, acc: Vec<H2CliQueued>) -> Vec<H2CliQueued> {
        if q.is_none() {
            reverse(acc)
        } else if (h2cliqueued_sid(head(q)) == sid) {
            cli_queue_remove(tail(q), sid, acc)
        } else {
            cli_queue_remove(tail(q), sid, cons(head(q), acc))
        }
    }

    /// Cancel stream sid locally: RST_STREAM an open stream, or drop a queued (never sent) request.
    // local
    // !caps: !actors
    fn cli_cancel_stream(cs: H2CliState, sid: i64, err_code: i64) -> H2CliState {
        if h2clistate_streams(cs).contains_key(sid) {
            send(h2clistate_writer(cs), acr_h2::H2WriterCmd::H2WCancelAndReset(sid, err_code));
            cli_dispatch(h2clistate_with_streams(cs, map_del(h2clistate_streams(cs), sid)))
        } else {
            h2clistate_with_queue(cs, cli_queue_remove(h2clistate_queue(cs), sid, None))
        }
    }

    /// Register a PING waiter; a payload already outstanding (live or stale) or more than 64
    /// outstanding pings are refused so ACKs always correlate with exactly one waiter.
    // local
    // !caps: !actors
    fn cli_on_ping_req(cs: H2CliState, reply_to: Pid<H2ClientReply>, opaque8: String) -> H2CliState {
        let pings = h2clistate_pings(cs);
        let cself = self_();
        let tok = h2clistate_ping_seq(cs);
        if (pings.contains_key(opaque8) || (pings.len() >= 64)) {
            send(reply_to, acr_h2::H2ClientReply::H2PingStarted(cself, -1));
            cs
        } else {
            send(h2clistate_writer(cs), acr_h2::H2WriterCmd::H2WSendRaw(acr_h2_frame_ping(opaque8, None)));
            send(reply_to, acr_h2::H2ClientReply::H2PingStarted(cself, tok));
            h2clistate_with_ping_seq(
                h2clistate_with_pings(cs, map_put(pings, opaque8, make_h2pingwait(tok, reply_to))),
                al_wrap((tok + 1))
            )
        }
    }

    /// Mark the waiter holding token as stale so its late ACK is absorbed without answering anyone.
    // local
    fn cli_ping_cancel_loop(pings: HashMap<String, H2PingWait>, ks: Vec<String>, tok: i64) -> HashMap<String, H2PingWait> {
        if ks.is_none() {
            pings
        } else {
            let w = pings.get(head(ks));
            if (h2pingwait_token(w) == tok) {
                map_put(pings, head(ks), make_h2pingwait(tok, None))
            } else {
                cli_ping_cancel_loop(pings, tail(ks), tok)
            }
        }
    }

    /// Client connection coordinator loop: multiplexes streams, flow control, PING, RST_STREAM, and GOAWAY.
    // local
    // !caps: !actors
    fn h2_cli_coord_loop(cs: H2CliState) -> Symbol {
        let cself = self_();
        let writer = h2clistate_writer(cs);
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_h2::H2ClientCmd::H2CliReq(reply_to, method, path, headers, body) => {
                h2_cli_coord_loop(cli_on_req(cs, reply_to, method, path, headers, body))
            }
            acr_h2::H2ClientCmd::H2CliPing(reply_to, opaque8) => {
                h2_cli_coord_loop(cli_on_ping_req(cs, reply_to, opaque8))
            }
            acr_h2::H2ClientCmd::H2CliPingCancel(tok) => {
                let pings = h2clistate_pings(cs);
                h2_cli_coord_loop(h2clistate_with_pings(cs, cli_ping_cancel_loop(pings, map_keys(pings), tok)))
            }
            acr_h2::H2ClientCmd::H2CliReset(reply_to, sid, err_code) => {
                let known = if h2clistate_streams(cs).contains_key(sid) {
                    true
                } else {
                    cli_queue_has(h2clistate_queue(cs), sid)
                };
                send(reply_to, acr_h2::H2ClientReply::H2ResetAns(cself, known));
                h2_cli_coord_loop(cli_cancel_stream(cs, sid, err_code))
            }
            acr_h2::H2ClientCmd::H2CliCancel(sid) => {
                h2_cli_coord_loop(cli_cancel_stream(cs, sid, 8))
            }
            acr_h2::H2ClientCmd::H2CliWriterEv(sid, kind) => {
                if ((kind == 1) && h2clistate_streams(cs).contains_key(sid)) {
                    h2_cli_coord_loop(cli_stream_done(cs, sid, acr_h2::H2Result::H2StreamReset(sid, 3)))
                } else {
                    h2_cli_coord_loop(cs)
                }
            }
            acr_h2::H2ClientCmd::H2CliCtlAck => {
                h2_cli_coord_loop(h2clistate_with_ctl_pending(cs, fx_max(0, al_wrap((h2clistate_ctl_pending(cs) - 1)))))
            }
            acr_h2::H2ClientCmd::H2CliClose(reply_to) => {
                monitor(writer);
                send(writer, acr_h2::H2WriterCmd::H2WGoAwayAndClose(0, 0, "client close", None));
                let closed_ok = {
                    let __xar_msg_2 = recv_timeout(2000); // recv-match
                    match __xar_msg_2 {
                        None => {
                            None
                        }
                        Some(__xar_m) => {
                            if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                                (|p| (p == writer))(head(tail(__xar_m)))) {
                                let p = head(tail(__xar_m));
                                true
                            } else {
                                None
                            }
                        }
                    }
                };
                cli_wake_reader(cs);
                cli_fail_everything(cs, acr_h2::H2Result::H2Err("client closed"));
                send(reply_to, acr_h2::H2ClientReply::H2CloseAns(cself, closed_ok));
                sym("closed")
            }
            acr_h2::H2ClientCmd::H2CliInEof => {
                send(writer, acr_h2::H2WriterCmd::H2WStop(None));
                cli_wake_reader(cs);
                cli_fail_everything(cs, acr_h2::H2Result::H2Err("connection closed"));
                sym("eof")
            }
            acr_h2::H2ClientCmd::H2CliInErr(code, detail) => {
                send(writer, acr_h2::H2WriterCmd::H2WGoAwayAndClose(0, code, detail, None));
                cli_wake_reader(cs);
                cli_fail_everything(cs, acr_h2::H2Result::H2Err(detail));
                sym("proto-err")
            }
            acr_h2::H2ClientCmd::H2CliInFrame(frame) => {
                let r = cli_on_frame(cs, frame);
                if r.is_none() {
                    sym("closed")
                } else {
                    h2_cli_coord_loop(cli_grant_credit(r))
                }
            }
        }
    }

    /// Establish an HTTP/2 client connection over a transport with an explicit response body bound;
    /// the coordinator owns its writer (to receive stream lifecycle events) and reader.
    // !caps: (!io !actors)
    pub fn acr_h2_connect_transport_opts(tr: H2Transport, authority: String, scheme: String, max_body: i64) -> Option<H2Client> {
        let init_wire = concat(acr_h2_preface(), acr_h2_frame_settings(vec![cons(2, 0), cons(4, 65535), cons(5, 16384), cons(6, acr_h2_max_header_list())]));
        let ok = transport_write_all(tr, init_wire, 10000);
        if (!al_truthy(&(ok))) {
            transport_close(tr);
            None
        } else {
            let coord = spawn(
                (|| {
                    let cself = self_();
                    let writer = spawn(
                        (|| {
                            h2_writer_loop(make_h2wstate(
                                tr,
                                acr_h2_hpack_new(4096),
                                65535,
                                65535,
                                16384,
                                HashMap::new(),
                                None,
                                None,
                                None,
                                cself
                            ))
                        }),
                        None
                    );
                    let reader: Pid<H2ReaderMsg> = spawn(
                        (|| {
                            transport_watch(tr);
                            h2_cli_reader_loop(tr, "", 16384, cself, acr_h2_reader_window())
                        }),
                        None
                    );
                    h2_cli_coord_loop(make_h2clistate(
                        writer,
                        reader,
                        authority,
                        scheme,
                        1,
                        0,
                        acr_h2_hpack_new(4096),
                        HashMap::new(),
                        None,
                        HashMap::new(),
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
                }),
                None
            );
            make_h2client(coord, authority, scheme)
        }
    }

    /// Establish an HTTP/2 client connection over an existing pluggable H2Transport (h2c or TLS ALPN h2).
    // !caps: (!io !actors)
    pub fn acr_h2_connect_transport(tr: H2Transport, authority: String, scheme: String) -> Option<H2Client> {
        acr_h2_connect_transport_opts(tr, authority, scheme, acr_h2_default_max_body())
    }

    /// Connect a cleartext HTTP/2 (h2c) client to host:port with an explicit response body bound.
    // !caps: (!io !actors)
    pub fn acr_h2_connect_opts(host: String, port: i64, max_body: i64) -> Option<H2Client> {
        let fd = net::acr_tcp_connect_opt(host, port, 10000);
        if fd.is_none() {
            None
        } else {
            acr_h2_connect_transport_opts(acr_h2_tcp_transport(fd), concat(host, ":", port.to_string()), "http", max_body)
        }
    }

    /// Connect a cleartext HTTP/2 (h2c) client to host:port over ACR non-blocking TCP.
    // !caps: (!io !actors)
    pub fn acr_h2_connect(host: String, port: i64) -> Option<H2Client> {
        acr_h2_connect_opts(host, port, acr_h2_default_max_body())
    }

    /// Start an asynchronous HTTP/2 request on client, returning its H2StreamHandle once the coordinator has
    /// assigned a stream ID (queued requests get one at once), or a handle with stream ID -1 after 10 s.
    // !caps: !actors
    pub fn acr_h2_request_async(client: H2Client, method: String, path: String, headers: HashMap<String, String>, body: String) -> H2StreamHandle {
        acr_h2_request_async_within(client, method, path, headers, body, 10000)
    }

    /// acr-h2-request-async waiting at most admit-ms for the stream ID, so a caller with a deadline is never held past
    /// it by a slow or dead coordinator (stream ID -1 then). A late ID only leaves a stale reply in this actor's mailbox:
    /// call it from a short-lived actor when that matters.
    // !caps: !actors
    pub fn acr_h2_request_async_within(client: H2Client, method: String, path: String, headers: HashMap<String, String>, body: String, admit_ms: i64) -> H2StreamHandle {
        let me = self_();
        let coord = h2client_coord(client);
        send(coord, acr_h2::H2ClientCmd::H2CliReq(me, method, path, headers, body));
        let sid = {
            let __xar_msg = recv_timeout(fx_max(admit_ms, 0)); // recv-match
            match __xar_msg {
                None => {
                    -1
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_h2::H2ClientReply::H2StreamStarted(from, s) if (from == coord) => {
                            s
                        }
                        _ => None
                    }
                }
            }
        };
        make_h2streamhandle(sid, coord)
    }

    /// Wait up to timeout-ms for an asynchronous HTTP/2 stream handle to complete (the handle stays usable).
    // !caps: !actors
    pub fn acr_h2_await(handle: H2StreamHandle, timeout_ms: i64) -> H2Result {
        let sid = h2streamhandle_stream_id(handle);
        let coord = h2streamhandle_coord(handle);
        if (sid < 0) {
            acr_h2::H2Result::H2Err("stream failed to start")
        } else {
            let __xar_msg = recv_timeout(timeout_ms); // recv-match
            match __xar_msg {
                None => {
                    acr_h2::H2Result::H2Err("request timeout")
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_h2::H2ClientReply::H2StreamDone(from, rsid, res) if ((from == coord) && (rsid == sid)) => {
                            res
                        }
                        _ => None
                    }
                }
            }
        }
    }

    /// Perform a synchronous request with a deadline; on timeout the stream is cancelled (RST_STREAM
    /// CANCEL or dequeued) so no orphaned stream state remains.
    // !caps: !actors
    pub fn acr_h2_request_timeout(client: H2Client, method: String, path: String, headers: HashMap<String, String>, body: String, timeout_ms: i64) -> H2Result {
        let h = acr_h2_request_async(client, method, path, headers, body);
        let r = acr_h2_await(h, timeout_ms);
        match r {
            acr_h2::H2Result::H2Err(d) => {
                if ((d == "request timeout") && (h2streamhandle_stream_id(h) >= 0)) {
                    send(h2streamhandle_coord(h), acr_h2::H2ClientCmd::H2CliCancel(h2streamhandle_stream_id(h)));
                }
                r
            }
            _ => {
                r
            }
        }
    }

    /// Perform a synchronous HTTP/2 request on client (30 s deadline) and return its H2Result.
    // !caps: !actors
    pub fn acr_h2_request(client: H2Client, method: String, path: String, headers: HashMap<String, String>, body: String) -> H2Result {
        acr_h2_request_timeout(client, method, path, headers, body, 30000)
    }

    /// Cancel an active or queued client stream (RST_STREAM err-code, e.g. 8 for CANCEL, when open);
    /// returns nil for unknown or already finished streams.
    // !caps: !actors
    pub fn acr_h2_reset_stream(client: H2Client, stream_id: i64, err_code: i64) -> bool {
        let me = self_();
        let coord = h2client_coord(client);
        send(coord, acr_h2::H2ClientCmd::H2CliReset(me, stream_id, err_code));
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_h2::H2ClientReply::H2ResetAns(from, ok) if (from == coord) => {
                        ok
                    }
                    _ => None
                }
            }
        }
    }

    /// Cancel a client stream like acr-h2-reset-stream with CANCEL (8), without waiting for (or ever receiving) an
    /// answer, so a caller past its deadline never blocks on the coordinator. t once the request was queued.
    // !caps: !actors
    pub fn acr_h2_cancel_stream(client: H2Client, stream_id: i64) -> bool {
        send(h2client_coord(client), acr_h2::H2ClientCmd::H2CliCancel(stream_id));
        true
    }

    /// Send an HTTP/2 PING with an 8-byte opaque payload and wait up to timeout-ms for its ACK; returns
    /// nil on timeout (the waiter is then marked stale), when the same payload is still outstanding, or
    /// when 64 pings are already outstanding.
    // !caps: !actors
    pub fn acr_h2_ping(client: H2Client, opaque8: String, timeout_ms: i64) -> Option<String> {
        if (!(opaque8.len() == 8)) {
            None
        } else {
            let me = self_();
            let coord = h2client_coord(client);
            send(coord, acr_h2::H2ClientCmd::H2CliPing(me, opaque8));
            let tok = {
                let __xar_msg = recv_timeout(5000); // recv-match
                match __xar_msg {
                    None => {
                        -1
                    }
                    Some(__xar_m) => {
                        match __xar_m {
                            acr_h2::H2ClientReply::H2PingStarted(from, tk) if (from == coord) => {
                                tk
                            }
                            _ => None
                        }
                    }
                }
            };
            if (tok < 0) {
                None
            } else {
                let __xar_msg = recv_timeout(timeout_ms); // recv-match
                match __xar_msg {
                    None => {
                        send(coord, acr_h2::H2ClientCmd::H2CliPingCancel(tok));
                        None
                    }
                    Some(__xar_m) => {
                        match __xar_m {
                            acr_h2::H2ClientReply::H2PingAns(from, tk, ans) if ((from == coord) && (tk == tok)) => {
                                ans
                            }
                            _ => None
                        }
                    }
                }
            }
        }
    }

    /// Gracefully close an HTTP/2 client connection by sending GOAWAY(NO_ERROR) and closing transport;
    /// returns nil at once when the connection already ended (coordinator down). The coordinator exits right after
    /// answering, and its down notice is consumed too, so connect/close cycles leave nothing in the caller's mailbox.
    // !caps: !actors
    pub fn acr_h2_close(client: H2Client) -> bool {
        let me = self_();
        let coord = h2client_coord(client);
        monitor(coord);
        send(coord, acr_h2::H2ClientCmd::H2CliClose(me));
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                if (matches!(__xar_m, acr_h2::H2ClientReply::H2CloseAns(..)) &&
                    (|from, ok| (from == coord))(__xar_m.from, __xar_m.ok)) {
                    let from = __xar_m.from;
                    let ok = __xar_m.ok;
                    {
                        let __xar_msg_2 = recv_timeout(5000); // recv-match
                        match __xar_msg_2 {
                            None => {
                                None;
                            }
                            Some(__xar_m_2) => {
                                if ((is_pair(__xar_m_2) && (head(__xar_m_2) == sym("down")) && (is_pair(tail(__xar_m_2)) && (is_pair(tail(tail(__xar_m_2))) && tail(tail(tail(__xar_m_2))).is_none()))) &&
                                    (|p| (p == coord))(head(tail(__xar_m_2)))) {
                                    let p = head(tail(__xar_m_2));
                                    true;
                                }
                            }
                        }
                    }
                    ok
                } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p| (p == coord))(head(tail(__xar_m)))) {
                    let p = head(tail(__xar_m));
                    None
                } else {
                    None
                }
            }
        }
    }

}

