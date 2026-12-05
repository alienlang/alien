% [Alien pure view (erlang) | 225 fns, 41 structs | 95 effectful]
% effects: spawn=12
-module(acr_h2).
-export([acr_h2_preface/0, acr_h2_encode_frame/4, acr_h2_decode_frame/2, acr_h2_frame_settings/1, acr_h2_frame_settings_ack/0, acr_h2_frame_ping/2, acr_h2_frame_goaway/3, acr_h2_frame_rst_stream/2, acr_h2_frame_window_update/2, acr_h2_hpack_int_encode/3, acr_h2_hpack_int_decode/3, acr_h2_huffman_encode/1, acr_h2_huffman_decode/1, acr_h2_hpack_new/1, acr_h2_hpack_set_max_size/2, acr_h2_hpack_set_proto_max/2, acr_h2_hpack_encode/3, acr_h2_max_header_list/0, acr_h2_hpack_decode/2, acr_h2_tcp_transport/1, acr_h2_make_transport/3, acr_h2_response/3, acr_h2_req_method/1, acr_h2_req_path/1, acr_h2_req_scheme/1, acr_h2_req_authority/1, acr_h2_req_headers/1, acr_h2_req_body/1, acr_h2_resp_status/1, acr_h2_resp_headers/1, acr_h2_resp_body/1, acr_h2_req_trailers/1, acr_h2_default_max_body/0, acr_h2_max_conn_buffer/0, acr_h2_max_pending_ctl/0, acr_h2_max_ctl_frames/0, acr_h2_reader_window/0, acr_h2_serve_transport_opts/4, acr_h2_serve_transport/2, acr_h2_start_opts/4, acr_h2_start/2, acr_h2_serve/2, acr_h2_port/1, acr_h2_stop/1, acr_h2_connect_transport_opts/4, acr_h2_connect_transport/3, acr_h2_connect_opts/3, acr_h2_connect/2, acr_h2_request_async/5, acr_h2_await/2, acr_h2_request_timeout/6, acr_h2_request/5, acr_h2_reset_stream/3, acr_h2_ping/3, acr_h2_close/1]).

%% Decoded RFC 9113 HTTP/2 frame header and payload bytes.
-record(h2frame, {ftype, flags, stream_id, payload}).

%% RFC 7541 HPACK dynamic table state (newest entry at head of entries list) with cached Huffman table.
-record(hpackctx, {entries, size, max_size, proto_max_size, huff, pending_upd}).

%% Pending outbound DATA buffer for one stream awaiting connection or stream flow-control window.
-record(h2pendingdata, {sid, data, off, end_stream}).

%% Per-stream client receive assembly state (clen is -1 when no content-length was received).
-record(h2clistream, {reply_to, method, status, headers, body_chunks, recv_bytes, clen, recv_win, recv_consumed, headers_done}).

%% A client request with an assigned stream ID waiting for a peer MAX_CONCURRENT_STREAMS slot.
-record(h2cliqueued, {sid, reply_to, method, path, headers, body}).

%% Outstanding client PING keyed by opaque payload; a nil reply-to marks a timed-out (stale) waiter.
-record(h2pingwait, {token, reply_to}).

%% Complete client coordinator state threaded through its actor loop; ctl-pending counts control
%% replies handed to the writer but not yet flushed, ctl-recv counts PING/SETTINGS frames received,
%% and rd-consumed counts frames awaiting a reader credit refill.
-record(h2clistate, {writer, reader, authority, scheme, next_sid, last_sent, hpack, streams, queue, pings, ping_seq, cont_sid, cont_chunks, cont_es, conn_win, conn_consumed, peer_init_win, peer_max_frame, peer_hdr_tbl, peer_max_streams, got_settings, goaway_recvd, max_body, ctl_pending, ctl_recv, rd_consumed}).

%% Handle to a multiplexed HTTP/2 client connection.
-record(h2client, {coord, authority, scheme}).

%% Handle to an in-flight asynchronous HTTP/2 client stream.
-record(h2streamhandle, {stream_id, coord}).

%% Per-stream server receive assembly state (clen is -1 when no content-length was received).
-record(h2srvstream, {method, path, scheme, authority, headers, body_chunks, recv_bytes, clen, recv_win, recv_consumed}).

%% Complete server connection coordinator state; active maps a stream ID to a bit set
%% (1 = stream open until its response ends or it is reset, 2 = handler still running). buffered is
%% the total request-body bytes held across live streams (bounded by buf-max), ctl-pending counts
%% control replies handed to the writer but not yet flushed, ctl-recv counts PING/SETTINGS frames
%% received on this connection, and rd-consumed counts frames awaiting a reader credit refill.
-record(h2srvstate, {writer, reader, hpack, streams, active, cont_sid, cont_chunks, cont_es, conn_win, conn_consumed, last_sid, peer_init_win, peer_max_frame, peer_hdr_tbl, got_settings, max_body, max_streams, buffered, buf_max, ctl_pending, ctl_recv, rd_consumed}).

%% Running multiplexed HTTP/2 server handle.
-record(h2server, {lfd, port, mgr}).

%% Validated RFC 9113 header block: err is "" when well-formed, status is -1 when absent,
%% and clen is the declared content-length or -1.
-record(h2parsedheaders, {err, method, path, scheme, authority, status, headers, clen}).

%% Parsed SETTINGS frame values threaded across updates.
-record(h2settingsvals, {ok, err_code, hdr_tbl, init_win, max_frame, max_streams}).

%% Writer actor state: open-stream send windows (swins doubles as the set of streams the writer
%% may still send on), pending DATA, and the coordinator to notify when a stream ends or resets.
-record(h2wstate, {tr, hpack, conn_win, peer_init_win, max_frame, swins, pending, closed, srv_owner, cli_owner}).

%% Precomputed RFC 7541 Appendix B Huffman encode/decode tables.
-record(h2hufftable, {codes, lens, trie_left, trie_right, trie_sym}).

%% State threaded while inserting symbols into the Huffman binary decode trie.
-record(hufftrieacc, {left, right, syms, alloc}).

%% Result of flushing complete bytes from the Huffman bit accumulator.
-record(huffflushres, {acc, nbits, out}).

%% Result of decoding 8 bits of one Huffman input octet.
-record(huffdecstep, {ok, node, bits_in_sym, all_ones, out, count}).

%% Result of one round-robin pass draining pending outbound DATA frames.
-record(drainpassres, {ws, progressed}).

%% Result of reading one full validated frame from a transport.
-record(readframeres, {tag, frame, err_code, err_detail, rest}).

%% Commands accepted by a pluggable custom transport actor (e.g. TLS 1.3 ALPN h2).
%% -type h2transportcmd() :: {h2trread, pid(), integer(), integer()} | {h2trwrite, pid(), string(), integer()} | {h2trclose, pid()}.

%% Replies from a pluggable custom transport actor.
%% -type h2transportreply() :: {h2trreadres, pid(), string() | nil} | {h2trwriteres, pid(), integer() | nil} | {h2trcloseres, pid(), boolean()}.

%% Pluggable byte-stream transport (cleartext TCP h2c or full-duplex actor-backed TLS 1.3 ALPN h2).
%% -type h2transport() :: {h2tcptransport, integer()} | {h2actortransport, pid(), pid()}.

%% Result of decoding and validating one RFC 9113 frame from a byte buffer.
%% -type h2framedecoderes() :: {h2frameok, h2frame(), string()} | {h2frameneedmore} | {h2frameerr, integer(), string()}.

%% Result of decoding an HPACK prefix-coded integer (value and next byte offset).
%% -type hpackintres() :: {hpackintok, integer(), integer()} | {hpackinterr, string()}.

%% Result of decoding an HPACK string literal (value and next byte offset).
%% -type hpackstrres() :: {hpackstrok, string(), integer()} | {hpackstrerr, string()}.

%% Result of decoding an HPACK header block.
%% -type hpackdecoderes() :: {hpackok, list({string(), string()}), hpackctx()} | {hpackerr, string()}.

%% Tagged union of values stored in HTTP/2 request and response maps.
%% -type h2val() :: {h2vint, integer()} | {h2vstr, string()} | {h2vhdrs, #{string() => string()}}.

%% HTTP/2 request map containing :method, :path, :scheme, :authority, :headers, :trailers, :body.
%% -type h2reqmap() :: #{atom() => h2val()}.

%% HTTP/2 response map containing :status, :headers, :body.
%% -type h2respmap() :: #{atom() => h2val()}.

%% Outcome of an HTTP/2 client request; trailers are kept apart from the initial response headers.
%% -type h2result() :: {h2ok, integer(), #{string() => string()}, string(), integer(), #{string() => string()}} | {h2streamreset, integer(), integer()} | {h2goawayerr, integer(), integer(), string()} | {h2err, string()}.

%% Commands accepted by a connection's dedicated writer actor.
%% -type h2writercmd() :: {h2wsendraw, string()} | {h2wsendctl, string()} | {h2wopenstream, integer()} | {h2wsendreq, integer(), string(), string(), string(), string(), #{string() => string()}, string()} | {h2wsendresp, integer(), integer(), #{string() => string()}, string()} | {h2wwindowupdate, integer(), integer()} | {h2wpeersettings, integer(), integer(), integer()} | {h2wcancelstream, integer()} | {h2wcancelandreset, integer(), integer()} | {h2wresetifopen, integer(), integer()} | {h2wgoaway, integer(), integer(), string()} | {h2wgoawayandclose, integer(), integer(), string(), pid() | nil} | {h2wstop, pid() | nil}.

%% Synchronous completion acknowledgement from the writer actor on shutdown.
%% -type h2writerack() :: {h2wdone, pid()}.

%% Replies sent from the client coordinator actor to callers.
%% -type h2clientreply() :: {h2streamstarted, pid(), integer()} | {h2streamdone, pid(), integer(), h2result()} | {h2pingstarted, pid(), integer()} | {h2pingans, pid(), integer(), string() | nil} | {h2resetans, pid(), boolean()} | {h2closeans, pid(), boolean()}.

%% Commands, writer events, and incoming frame events handled by the client coordinator actor.
%% -type h2clientcmd() :: {h2clireq, pid(), string(), string(), #{string() => string()}, string()} | {h2cliping, pid(), string()} | {h2clipingcancel, integer()} | {h2clireset, pid(), integer(), integer()} | {h2clicancel, integer()} | {h2cliclose, pid()} | {h2cliwriterev, integer(), integer()} | {h2clictlack} | {h2cliinframe, h2frame()} | {h2cliinerr, integer(), string()} | {h2cliineof}.

%% Incoming frame events, writer/handler lifecycle events, and control signals for a server connection.
%% -type h2srvcoordmsg() :: {h2srvinframe, h2frame()} | {h2srvinerr, integer(), string()} | {h2srvineof} | {h2srvwriterev, integer(), integer()} | {h2srvctlack} | {h2srvhandlerdone, integer()} | {h2srvstopconn}.

%% Receive credit a coordinator grants its frame reader actor, bounding frames in flight between them
%% so a flood cannot grow the coordinator mailbox without limit.
%% -type h2readermsg() :: {h2rdcredit, integer()} | {h2rdstop}.

%% Signal from a handler actor to its watcher that the response was handed to the writer.
%% -type h2handlerwatchmsg() :: {h2handlerfin}.

%% Messages handled by the server manager / connection tracker actor.
%% -type h2srvmgrmsg() :: {h2mgraccept, integer()} | {h2mgraccepterdone} | {h2mgrconndone, pid()} | {h2mgrstop, pid()}.

%% Reply from the server manager confirming shutdown.
%% -type h2srvmgrreply() :: {h2mgrstopped, pid()}.

%% Stop request for the server accept loop actor.
%% -type h2acceptmsg() :: {h2acceptstop}.

%% Result of reading exact byte count from a transport with leftover buffer.
%% -type h2exactres() :: {h2exactok, string(), string()} | {h2exacteof}.

% module acr_h2

make_h2frame(Ftype, Flags, StreamId, Payload) -> #h2frame{ftype = Ftype, flags = Flags, stream_id = StreamId, payload = Payload}.
h2frame_p(X) -> is_record(X, h2frame).
h2frame_ftype(#h2frame{ftype = Val}) -> Val.
h2frame_with_ftype(Rec, Val) -> Rec#h2frame{ftype = Val}.
h2frame_flags(#h2frame{flags = Val}) -> Val.
h2frame_with_flags(Rec, Val) -> Rec#h2frame{flags = Val}.
h2frame_stream_id(#h2frame{stream_id = Val}) -> Val.
h2frame_with_stream_id(Rec, Val) -> Rec#h2frame{stream_id = Val}.
h2frame_payload(#h2frame{payload = Val}) -> Val.
h2frame_with_payload(Rec, Val) -> Rec#h2frame{payload = Val}.

make_hpackctx(Entries, Size, MaxSize, ProtoMaxSize, Huff, PendingUpd) -> #hpackctx{entries = Entries, size = Size, max_size = MaxSize, proto_max_size = ProtoMaxSize, huff = Huff, pending_upd = PendingUpd}.
hpackctx_p(X) -> is_record(X, hpackctx).
hpackctx_entries(#hpackctx{entries = Val}) -> Val.
hpackctx_with_entries(Rec, Val) -> Rec#hpackctx{entries = Val}.
hpackctx_size(#hpackctx{size = Val}) -> Val.
hpackctx_with_size(Rec, Val) -> Rec#hpackctx{size = Val}.
hpackctx_max_size(#hpackctx{max_size = Val}) -> Val.
hpackctx_with_max_size(Rec, Val) -> Rec#hpackctx{max_size = Val}.
hpackctx_proto_max_size(#hpackctx{proto_max_size = Val}) -> Val.
hpackctx_with_proto_max_size(Rec, Val) -> Rec#hpackctx{proto_max_size = Val}.
hpackctx_huff(#hpackctx{huff = Val}) -> Val.
hpackctx_with_huff(Rec, Val) -> Rec#hpackctx{huff = Val}.
hpackctx_pending_upd(#hpackctx{pending_upd = Val}) -> Val.
hpackctx_with_pending_upd(Rec, Val) -> Rec#hpackctx{pending_upd = Val}.

make_h2pendingdata(Sid, Data, Off, EndStream) -> #h2pendingdata{sid = Sid, data = Data, off = Off, end_stream = EndStream}.
h2pendingdata_p(X) -> is_record(X, h2pendingdata).
h2pendingdata_sid(#h2pendingdata{sid = Val}) -> Val.
h2pendingdata_with_sid(Rec, Val) -> Rec#h2pendingdata{sid = Val}.
h2pendingdata_data(#h2pendingdata{data = Val}) -> Val.
h2pendingdata_with_data(Rec, Val) -> Rec#h2pendingdata{data = Val}.
h2pendingdata_off(#h2pendingdata{off = Val}) -> Val.
h2pendingdata_with_off(Rec, Val) -> Rec#h2pendingdata{off = Val}.
h2pendingdata_end_stream(#h2pendingdata{end_stream = Val}) -> Val.
h2pendingdata_with_end_stream(Rec, Val) -> Rec#h2pendingdata{end_stream = Val}.

make_h2clistream(ReplyTo, Method, Status, Headers, BodyChunks, RecvBytes, Clen, RecvWin, RecvConsumed, HeadersDone) -> #h2clistream{reply_to = ReplyTo, method = Method, status = Status, headers = Headers, body_chunks = BodyChunks, recv_bytes = RecvBytes, clen = Clen, recv_win = RecvWin, recv_consumed = RecvConsumed, headers_done = HeadersDone}.
h2clistream_p(X) -> is_record(X, h2clistream).
h2clistream_reply_to(#h2clistream{reply_to = Val}) -> Val.
h2clistream_with_reply_to(Rec, Val) -> Rec#h2clistream{reply_to = Val}.
h2clistream_method(#h2clistream{method = Val}) -> Val.
h2clistream_with_method(Rec, Val) -> Rec#h2clistream{method = Val}.
h2clistream_status(#h2clistream{status = Val}) -> Val.
h2clistream_with_status(Rec, Val) -> Rec#h2clistream{status = Val}.
h2clistream_headers(#h2clistream{headers = Val}) -> Val.
h2clistream_with_headers(Rec, Val) -> Rec#h2clistream{headers = Val}.
h2clistream_body_chunks(#h2clistream{body_chunks = Val}) -> Val.
h2clistream_with_body_chunks(Rec, Val) -> Rec#h2clistream{body_chunks = Val}.
h2clistream_recv_bytes(#h2clistream{recv_bytes = Val}) -> Val.
h2clistream_with_recv_bytes(Rec, Val) -> Rec#h2clistream{recv_bytes = Val}.
h2clistream_clen(#h2clistream{clen = Val}) -> Val.
h2clistream_with_clen(Rec, Val) -> Rec#h2clistream{clen = Val}.
h2clistream_recv_win(#h2clistream{recv_win = Val}) -> Val.
h2clistream_with_recv_win(Rec, Val) -> Rec#h2clistream{recv_win = Val}.
h2clistream_recv_consumed(#h2clistream{recv_consumed = Val}) -> Val.
h2clistream_with_recv_consumed(Rec, Val) -> Rec#h2clistream{recv_consumed = Val}.
h2clistream_headers_done(#h2clistream{headers_done = Val}) -> Val.
h2clistream_with_headers_done(Rec, Val) -> Rec#h2clistream{headers_done = Val}.

make_h2cliqueued(Sid, ReplyTo, Method, Path, Headers, Body) -> #h2cliqueued{sid = Sid, reply_to = ReplyTo, method = Method, path = Path, headers = Headers, body = Body}.
h2cliqueued_p(X) -> is_record(X, h2cliqueued).
h2cliqueued_sid(#h2cliqueued{sid = Val}) -> Val.
h2cliqueued_with_sid(Rec, Val) -> Rec#h2cliqueued{sid = Val}.
h2cliqueued_reply_to(#h2cliqueued{reply_to = Val}) -> Val.
h2cliqueued_with_reply_to(Rec, Val) -> Rec#h2cliqueued{reply_to = Val}.
h2cliqueued_method(#h2cliqueued{method = Val}) -> Val.
h2cliqueued_with_method(Rec, Val) -> Rec#h2cliqueued{method = Val}.
h2cliqueued_path(#h2cliqueued{path = Val}) -> Val.
h2cliqueued_with_path(Rec, Val) -> Rec#h2cliqueued{path = Val}.
h2cliqueued_headers(#h2cliqueued{headers = Val}) -> Val.
h2cliqueued_with_headers(Rec, Val) -> Rec#h2cliqueued{headers = Val}.
h2cliqueued_body(#h2cliqueued{body = Val}) -> Val.
h2cliqueued_with_body(Rec, Val) -> Rec#h2cliqueued{body = Val}.

make_h2pingwait(Token, ReplyTo) -> #h2pingwait{token = Token, reply_to = ReplyTo}.
h2pingwait_p(X) -> is_record(X, h2pingwait).
h2pingwait_token(#h2pingwait{token = Val}) -> Val.
h2pingwait_with_token(Rec, Val) -> Rec#h2pingwait{token = Val}.
h2pingwait_reply_to(#h2pingwait{reply_to = Val}) -> Val.
h2pingwait_with_reply_to(Rec, Val) -> Rec#h2pingwait{reply_to = Val}.

make_h2clistate(Writer, Reader, Authority, Scheme, NextSid, LastSent, Hpack, Streams, Queue, Pings, PingSeq, ContSid, ContChunks, ContEs, ConnWin, ConnConsumed, PeerInitWin, PeerMaxFrame, PeerHdrTbl, PeerMaxStreams, GotSettings, GoawayRecvd, MaxBody, CtlPending, CtlRecv, RdConsumed) -> #h2clistate{writer = Writer, reader = Reader, authority = Authority, scheme = Scheme, next_sid = NextSid, last_sent = LastSent, hpack = Hpack, streams = Streams, queue = Queue, pings = Pings, ping_seq = PingSeq, cont_sid = ContSid, cont_chunks = ContChunks, cont_es = ContEs, conn_win = ConnWin, conn_consumed = ConnConsumed, peer_init_win = PeerInitWin, peer_max_frame = PeerMaxFrame, peer_hdr_tbl = PeerHdrTbl, peer_max_streams = PeerMaxStreams, got_settings = GotSettings, goaway_recvd = GoawayRecvd, max_body = MaxBody, ctl_pending = CtlPending, ctl_recv = CtlRecv, rd_consumed = RdConsumed}.
h2clistate_p(X) -> is_record(X, h2clistate).
h2clistate_writer(#h2clistate{writer = Val}) -> Val.
h2clistate_with_writer(Rec, Val) -> Rec#h2clistate{writer = Val}.
h2clistate_reader(#h2clistate{reader = Val}) -> Val.
h2clistate_with_reader(Rec, Val) -> Rec#h2clistate{reader = Val}.
h2clistate_authority(#h2clistate{authority = Val}) -> Val.
h2clistate_with_authority(Rec, Val) -> Rec#h2clistate{authority = Val}.
h2clistate_scheme(#h2clistate{scheme = Val}) -> Val.
h2clistate_with_scheme(Rec, Val) -> Rec#h2clistate{scheme = Val}.
h2clistate_next_sid(#h2clistate{next_sid = Val}) -> Val.
h2clistate_with_next_sid(Rec, Val) -> Rec#h2clistate{next_sid = Val}.
h2clistate_last_sent(#h2clistate{last_sent = Val}) -> Val.
h2clistate_with_last_sent(Rec, Val) -> Rec#h2clistate{last_sent = Val}.
h2clistate_hpack(#h2clistate{hpack = Val}) -> Val.
h2clistate_with_hpack(Rec, Val) -> Rec#h2clistate{hpack = Val}.
h2clistate_streams(#h2clistate{streams = Val}) -> Val.
h2clistate_with_streams(Rec, Val) -> Rec#h2clistate{streams = Val}.
h2clistate_queue(#h2clistate{queue = Val}) -> Val.
h2clistate_with_queue(Rec, Val) -> Rec#h2clistate{queue = Val}.
h2clistate_pings(#h2clistate{pings = Val}) -> Val.
h2clistate_with_pings(Rec, Val) -> Rec#h2clistate{pings = Val}.
h2clistate_ping_seq(#h2clistate{ping_seq = Val}) -> Val.
h2clistate_with_ping_seq(Rec, Val) -> Rec#h2clistate{ping_seq = Val}.
h2clistate_cont_sid(#h2clistate{cont_sid = Val}) -> Val.
h2clistate_with_cont_sid(Rec, Val) -> Rec#h2clistate{cont_sid = Val}.
h2clistate_cont_chunks(#h2clistate{cont_chunks = Val}) -> Val.
h2clistate_with_cont_chunks(Rec, Val) -> Rec#h2clistate{cont_chunks = Val}.
h2clistate_cont_es(#h2clistate{cont_es = Val}) -> Val.
h2clistate_with_cont_es(Rec, Val) -> Rec#h2clistate{cont_es = Val}.
h2clistate_conn_win(#h2clistate{conn_win = Val}) -> Val.
h2clistate_with_conn_win(Rec, Val) -> Rec#h2clistate{conn_win = Val}.
h2clistate_conn_consumed(#h2clistate{conn_consumed = Val}) -> Val.
h2clistate_with_conn_consumed(Rec, Val) -> Rec#h2clistate{conn_consumed = Val}.
h2clistate_peer_init_win(#h2clistate{peer_init_win = Val}) -> Val.
h2clistate_with_peer_init_win(Rec, Val) -> Rec#h2clistate{peer_init_win = Val}.
h2clistate_peer_max_frame(#h2clistate{peer_max_frame = Val}) -> Val.
h2clistate_with_peer_max_frame(Rec, Val) -> Rec#h2clistate{peer_max_frame = Val}.
h2clistate_peer_hdr_tbl(#h2clistate{peer_hdr_tbl = Val}) -> Val.
h2clistate_with_peer_hdr_tbl(Rec, Val) -> Rec#h2clistate{peer_hdr_tbl = Val}.
h2clistate_peer_max_streams(#h2clistate{peer_max_streams = Val}) -> Val.
h2clistate_with_peer_max_streams(Rec, Val) -> Rec#h2clistate{peer_max_streams = Val}.
h2clistate_got_settings(#h2clistate{got_settings = Val}) -> Val.
h2clistate_with_got_settings(Rec, Val) -> Rec#h2clistate{got_settings = Val}.
h2clistate_goaway_recvd(#h2clistate{goaway_recvd = Val}) -> Val.
h2clistate_with_goaway_recvd(Rec, Val) -> Rec#h2clistate{goaway_recvd = Val}.
h2clistate_max_body(#h2clistate{max_body = Val}) -> Val.
h2clistate_with_max_body(Rec, Val) -> Rec#h2clistate{max_body = Val}.
h2clistate_ctl_pending(#h2clistate{ctl_pending = Val}) -> Val.
h2clistate_with_ctl_pending(Rec, Val) -> Rec#h2clistate{ctl_pending = Val}.
h2clistate_ctl_recv(#h2clistate{ctl_recv = Val}) -> Val.
h2clistate_with_ctl_recv(Rec, Val) -> Rec#h2clistate{ctl_recv = Val}.
h2clistate_rd_consumed(#h2clistate{rd_consumed = Val}) -> Val.
h2clistate_with_rd_consumed(Rec, Val) -> Rec#h2clistate{rd_consumed = Val}.

make_h2client(Coord, Authority, Scheme) -> #h2client{coord = Coord, authority = Authority, scheme = Scheme}.
h2client_p(X) -> is_record(X, h2client).
h2client_coord(#h2client{coord = Val}) -> Val.
h2client_with_coord(Rec, Val) -> Rec#h2client{coord = Val}.
h2client_authority(#h2client{authority = Val}) -> Val.
h2client_with_authority(Rec, Val) -> Rec#h2client{authority = Val}.
h2client_scheme(#h2client{scheme = Val}) -> Val.
h2client_with_scheme(Rec, Val) -> Rec#h2client{scheme = Val}.

make_h2streamhandle(StreamId, Coord) -> #h2streamhandle{stream_id = StreamId, coord = Coord}.
h2streamhandle_p(X) -> is_record(X, h2streamhandle).
h2streamhandle_stream_id(#h2streamhandle{stream_id = Val}) -> Val.
h2streamhandle_with_stream_id(Rec, Val) -> Rec#h2streamhandle{stream_id = Val}.
h2streamhandle_coord(#h2streamhandle{coord = Val}) -> Val.
h2streamhandle_with_coord(Rec, Val) -> Rec#h2streamhandle{coord = Val}.

make_h2srvstream(Method, Path, Scheme, Authority, Headers, BodyChunks, RecvBytes, Clen, RecvWin, RecvConsumed) -> #h2srvstream{method = Method, path = Path, scheme = Scheme, authority = Authority, headers = Headers, body_chunks = BodyChunks, recv_bytes = RecvBytes, clen = Clen, recv_win = RecvWin, recv_consumed = RecvConsumed}.
h2srvstream_p(X) -> is_record(X, h2srvstream).
h2srvstream_method(#h2srvstream{method = Val}) -> Val.
h2srvstream_with_method(Rec, Val) -> Rec#h2srvstream{method = Val}.
h2srvstream_path(#h2srvstream{path = Val}) -> Val.
h2srvstream_with_path(Rec, Val) -> Rec#h2srvstream{path = Val}.
h2srvstream_scheme(#h2srvstream{scheme = Val}) -> Val.
h2srvstream_with_scheme(Rec, Val) -> Rec#h2srvstream{scheme = Val}.
h2srvstream_authority(#h2srvstream{authority = Val}) -> Val.
h2srvstream_with_authority(Rec, Val) -> Rec#h2srvstream{authority = Val}.
h2srvstream_headers(#h2srvstream{headers = Val}) -> Val.
h2srvstream_with_headers(Rec, Val) -> Rec#h2srvstream{headers = Val}.
h2srvstream_body_chunks(#h2srvstream{body_chunks = Val}) -> Val.
h2srvstream_with_body_chunks(Rec, Val) -> Rec#h2srvstream{body_chunks = Val}.
h2srvstream_recv_bytes(#h2srvstream{recv_bytes = Val}) -> Val.
h2srvstream_with_recv_bytes(Rec, Val) -> Rec#h2srvstream{recv_bytes = Val}.
h2srvstream_clen(#h2srvstream{clen = Val}) -> Val.
h2srvstream_with_clen(Rec, Val) -> Rec#h2srvstream{clen = Val}.
h2srvstream_recv_win(#h2srvstream{recv_win = Val}) -> Val.
h2srvstream_with_recv_win(Rec, Val) -> Rec#h2srvstream{recv_win = Val}.
h2srvstream_recv_consumed(#h2srvstream{recv_consumed = Val}) -> Val.
h2srvstream_with_recv_consumed(Rec, Val) -> Rec#h2srvstream{recv_consumed = Val}.

make_h2srvstate(Writer, Reader, Hpack, Streams, Active, ContSid, ContChunks, ContEs, ConnWin, ConnConsumed, LastSid, PeerInitWin, PeerMaxFrame, PeerHdrTbl, GotSettings, MaxBody, MaxStreams, Buffered, BufMax, CtlPending, CtlRecv, RdConsumed) -> #h2srvstate{writer = Writer, reader = Reader, hpack = Hpack, streams = Streams, active = Active, cont_sid = ContSid, cont_chunks = ContChunks, cont_es = ContEs, conn_win = ConnWin, conn_consumed = ConnConsumed, last_sid = LastSid, peer_init_win = PeerInitWin, peer_max_frame = PeerMaxFrame, peer_hdr_tbl = PeerHdrTbl, got_settings = GotSettings, max_body = MaxBody, max_streams = MaxStreams, buffered = Buffered, buf_max = BufMax, ctl_pending = CtlPending, ctl_recv = CtlRecv, rd_consumed = RdConsumed}.
h2srvstate_p(X) -> is_record(X, h2srvstate).
h2srvstate_writer(#h2srvstate{writer = Val}) -> Val.
h2srvstate_with_writer(Rec, Val) -> Rec#h2srvstate{writer = Val}.
h2srvstate_reader(#h2srvstate{reader = Val}) -> Val.
h2srvstate_with_reader(Rec, Val) -> Rec#h2srvstate{reader = Val}.
h2srvstate_hpack(#h2srvstate{hpack = Val}) -> Val.
h2srvstate_with_hpack(Rec, Val) -> Rec#h2srvstate{hpack = Val}.
h2srvstate_streams(#h2srvstate{streams = Val}) -> Val.
h2srvstate_with_streams(Rec, Val) -> Rec#h2srvstate{streams = Val}.
h2srvstate_active(#h2srvstate{active = Val}) -> Val.
h2srvstate_with_active(Rec, Val) -> Rec#h2srvstate{active = Val}.
h2srvstate_cont_sid(#h2srvstate{cont_sid = Val}) -> Val.
h2srvstate_with_cont_sid(Rec, Val) -> Rec#h2srvstate{cont_sid = Val}.
h2srvstate_cont_chunks(#h2srvstate{cont_chunks = Val}) -> Val.
h2srvstate_with_cont_chunks(Rec, Val) -> Rec#h2srvstate{cont_chunks = Val}.
h2srvstate_cont_es(#h2srvstate{cont_es = Val}) -> Val.
h2srvstate_with_cont_es(Rec, Val) -> Rec#h2srvstate{cont_es = Val}.
h2srvstate_conn_win(#h2srvstate{conn_win = Val}) -> Val.
h2srvstate_with_conn_win(Rec, Val) -> Rec#h2srvstate{conn_win = Val}.
h2srvstate_conn_consumed(#h2srvstate{conn_consumed = Val}) -> Val.
h2srvstate_with_conn_consumed(Rec, Val) -> Rec#h2srvstate{conn_consumed = Val}.
h2srvstate_last_sid(#h2srvstate{last_sid = Val}) -> Val.
h2srvstate_with_last_sid(Rec, Val) -> Rec#h2srvstate{last_sid = Val}.
h2srvstate_peer_init_win(#h2srvstate{peer_init_win = Val}) -> Val.
h2srvstate_with_peer_init_win(Rec, Val) -> Rec#h2srvstate{peer_init_win = Val}.
h2srvstate_peer_max_frame(#h2srvstate{peer_max_frame = Val}) -> Val.
h2srvstate_with_peer_max_frame(Rec, Val) -> Rec#h2srvstate{peer_max_frame = Val}.
h2srvstate_peer_hdr_tbl(#h2srvstate{peer_hdr_tbl = Val}) -> Val.
h2srvstate_with_peer_hdr_tbl(Rec, Val) -> Rec#h2srvstate{peer_hdr_tbl = Val}.
h2srvstate_got_settings(#h2srvstate{got_settings = Val}) -> Val.
h2srvstate_with_got_settings(Rec, Val) -> Rec#h2srvstate{got_settings = Val}.
h2srvstate_max_body(#h2srvstate{max_body = Val}) -> Val.
h2srvstate_with_max_body(Rec, Val) -> Rec#h2srvstate{max_body = Val}.
h2srvstate_max_streams(#h2srvstate{max_streams = Val}) -> Val.
h2srvstate_with_max_streams(Rec, Val) -> Rec#h2srvstate{max_streams = Val}.
h2srvstate_buffered(#h2srvstate{buffered = Val}) -> Val.
h2srvstate_with_buffered(Rec, Val) -> Rec#h2srvstate{buffered = Val}.
h2srvstate_buf_max(#h2srvstate{buf_max = Val}) -> Val.
h2srvstate_with_buf_max(Rec, Val) -> Rec#h2srvstate{buf_max = Val}.
h2srvstate_ctl_pending(#h2srvstate{ctl_pending = Val}) -> Val.
h2srvstate_with_ctl_pending(Rec, Val) -> Rec#h2srvstate{ctl_pending = Val}.
h2srvstate_ctl_recv(#h2srvstate{ctl_recv = Val}) -> Val.
h2srvstate_with_ctl_recv(Rec, Val) -> Rec#h2srvstate{ctl_recv = Val}.
h2srvstate_rd_consumed(#h2srvstate{rd_consumed = Val}) -> Val.
h2srvstate_with_rd_consumed(Rec, Val) -> Rec#h2srvstate{rd_consumed = Val}.

make_h2server(Lfd, Port, Mgr) -> #h2server{lfd = Lfd, port = Port, mgr = Mgr}.
h2server_p(X) -> is_record(X, h2server).
h2server_lfd(#h2server{lfd = Val}) -> Val.
h2server_with_lfd(Rec, Val) -> Rec#h2server{lfd = Val}.
h2server_port(#h2server{port = Val}) -> Val.
h2server_with_port(Rec, Val) -> Rec#h2server{port = Val}.
h2server_mgr(#h2server{mgr = Val}) -> Val.
h2server_with_mgr(Rec, Val) -> Rec#h2server{mgr = Val}.

make_h2parsedheaders(Err, Method, Path, Scheme, Authority, Status, Headers, Clen) -> #h2parsedheaders{err = Err, method = Method, path = Path, scheme = Scheme, authority = Authority, status = Status, headers = Headers, clen = Clen}.
h2parsedheaders_p(X) -> is_record(X, h2parsedheaders).
h2parsedheaders_err(#h2parsedheaders{err = Val}) -> Val.
h2parsedheaders_with_err(Rec, Val) -> Rec#h2parsedheaders{err = Val}.
h2parsedheaders_method(#h2parsedheaders{method = Val}) -> Val.
h2parsedheaders_with_method(Rec, Val) -> Rec#h2parsedheaders{method = Val}.
h2parsedheaders_path(#h2parsedheaders{path = Val}) -> Val.
h2parsedheaders_with_path(Rec, Val) -> Rec#h2parsedheaders{path = Val}.
h2parsedheaders_scheme(#h2parsedheaders{scheme = Val}) -> Val.
h2parsedheaders_with_scheme(Rec, Val) -> Rec#h2parsedheaders{scheme = Val}.
h2parsedheaders_authority(#h2parsedheaders{authority = Val}) -> Val.
h2parsedheaders_with_authority(Rec, Val) -> Rec#h2parsedheaders{authority = Val}.
h2parsedheaders_status(#h2parsedheaders{status = Val}) -> Val.
h2parsedheaders_with_status(Rec, Val) -> Rec#h2parsedheaders{status = Val}.
h2parsedheaders_headers(#h2parsedheaders{headers = Val}) -> Val.
h2parsedheaders_with_headers(Rec, Val) -> Rec#h2parsedheaders{headers = Val}.
h2parsedheaders_clen(#h2parsedheaders{clen = Val}) -> Val.
h2parsedheaders_with_clen(Rec, Val) -> Rec#h2parsedheaders{clen = Val}.

make_h2settingsvals(Ok, ErrCode, HdrTbl, InitWin, MaxFrame, MaxStreams) -> #h2settingsvals{ok = Ok, err_code = ErrCode, hdr_tbl = HdrTbl, init_win = InitWin, max_frame = MaxFrame, max_streams = MaxStreams}.
h2settingsvals_p(X) -> is_record(X, h2settingsvals).
h2settingsvals_ok(#h2settingsvals{ok = Val}) -> Val.
h2settingsvals_with_ok(Rec, Val) -> Rec#h2settingsvals{ok = Val}.
h2settingsvals_err_code(#h2settingsvals{err_code = Val}) -> Val.
h2settingsvals_with_err_code(Rec, Val) -> Rec#h2settingsvals{err_code = Val}.
h2settingsvals_hdr_tbl(#h2settingsvals{hdr_tbl = Val}) -> Val.
h2settingsvals_with_hdr_tbl(Rec, Val) -> Rec#h2settingsvals{hdr_tbl = Val}.
h2settingsvals_init_win(#h2settingsvals{init_win = Val}) -> Val.
h2settingsvals_with_init_win(Rec, Val) -> Rec#h2settingsvals{init_win = Val}.
h2settingsvals_max_frame(#h2settingsvals{max_frame = Val}) -> Val.
h2settingsvals_with_max_frame(Rec, Val) -> Rec#h2settingsvals{max_frame = Val}.
h2settingsvals_max_streams(#h2settingsvals{max_streams = Val}) -> Val.
h2settingsvals_with_max_streams(Rec, Val) -> Rec#h2settingsvals{max_streams = Val}.

make_h2wstate(Tr, Hpack, ConnWin, PeerInitWin, MaxFrame, Swins, Pending, Closed, SrvOwner, CliOwner) -> #h2wstate{tr = Tr, hpack = Hpack, conn_win = ConnWin, peer_init_win = PeerInitWin, max_frame = MaxFrame, swins = Swins, pending = Pending, closed = Closed, srv_owner = SrvOwner, cli_owner = CliOwner}.
h2wstate_p(X) -> is_record(X, h2wstate).
h2wstate_tr(#h2wstate{tr = Val}) -> Val.
h2wstate_with_tr(Rec, Val) -> Rec#h2wstate{tr = Val}.
h2wstate_hpack(#h2wstate{hpack = Val}) -> Val.
h2wstate_with_hpack(Rec, Val) -> Rec#h2wstate{hpack = Val}.
h2wstate_conn_win(#h2wstate{conn_win = Val}) -> Val.
h2wstate_with_conn_win(Rec, Val) -> Rec#h2wstate{conn_win = Val}.
h2wstate_peer_init_win(#h2wstate{peer_init_win = Val}) -> Val.
h2wstate_with_peer_init_win(Rec, Val) -> Rec#h2wstate{peer_init_win = Val}.
h2wstate_max_frame(#h2wstate{max_frame = Val}) -> Val.
h2wstate_with_max_frame(Rec, Val) -> Rec#h2wstate{max_frame = Val}.
h2wstate_swins(#h2wstate{swins = Val}) -> Val.
h2wstate_with_swins(Rec, Val) -> Rec#h2wstate{swins = Val}.
h2wstate_pending(#h2wstate{pending = Val}) -> Val.
h2wstate_with_pending(Rec, Val) -> Rec#h2wstate{pending = Val}.
h2wstate_closed(#h2wstate{closed = Val}) -> Val.
h2wstate_with_closed(Rec, Val) -> Rec#h2wstate{closed = Val}.
h2wstate_srv_owner(#h2wstate{srv_owner = Val}) -> Val.
h2wstate_with_srv_owner(Rec, Val) -> Rec#h2wstate{srv_owner = Val}.
h2wstate_cli_owner(#h2wstate{cli_owner = Val}) -> Val.
h2wstate_with_cli_owner(Rec, Val) -> Rec#h2wstate{cli_owner = Val}.

make_h2hufftable(Codes, Lens, TrieLeft, TrieRight, TrieSym) -> #h2hufftable{codes = Codes, lens = Lens, trie_left = TrieLeft, trie_right = TrieRight, trie_sym = TrieSym}.
h2hufftable_p(X) -> is_record(X, h2hufftable).
h2hufftable_codes(#h2hufftable{codes = Val}) -> Val.
h2hufftable_with_codes(Rec, Val) -> Rec#h2hufftable{codes = Val}.
h2hufftable_lens(#h2hufftable{lens = Val}) -> Val.
h2hufftable_with_lens(Rec, Val) -> Rec#h2hufftable{lens = Val}.
h2hufftable_trie_left(#h2hufftable{trie_left = Val}) -> Val.
h2hufftable_with_trie_left(Rec, Val) -> Rec#h2hufftable{trie_left = Val}.
h2hufftable_trie_right(#h2hufftable{trie_right = Val}) -> Val.
h2hufftable_with_trie_right(Rec, Val) -> Rec#h2hufftable{trie_right = Val}.
h2hufftable_trie_sym(#h2hufftable{trie_sym = Val}) -> Val.
h2hufftable_with_trie_sym(Rec, Val) -> Rec#h2hufftable{trie_sym = Val}.

make_hufftrieacc(Left, Right, Syms, Alloc) -> #hufftrieacc{left = Left, right = Right, syms = Syms, alloc = Alloc}.
hufftrieacc_p(X) -> is_record(X, hufftrieacc).
hufftrieacc_left(#hufftrieacc{left = Val}) -> Val.
hufftrieacc_with_left(Rec, Val) -> Rec#hufftrieacc{left = Val}.
hufftrieacc_right(#hufftrieacc{right = Val}) -> Val.
hufftrieacc_with_right(Rec, Val) -> Rec#hufftrieacc{right = Val}.
hufftrieacc_syms(#hufftrieacc{syms = Val}) -> Val.
hufftrieacc_with_syms(Rec, Val) -> Rec#hufftrieacc{syms = Val}.
hufftrieacc_alloc(#hufftrieacc{alloc = Val}) -> Val.
hufftrieacc_with_alloc(Rec, Val) -> Rec#hufftrieacc{alloc = Val}.

make_huffflushres(Acc, Nbits, Out) -> #huffflushres{acc = Acc, nbits = Nbits, out = Out}.
huffflushres_p(X) -> is_record(X, huffflushres).
huffflushres_acc(#huffflushres{acc = Val}) -> Val.
huffflushres_with_acc(Rec, Val) -> Rec#huffflushres{acc = Val}.
huffflushres_nbits(#huffflushres{nbits = Val}) -> Val.
huffflushres_with_nbits(Rec, Val) -> Rec#huffflushres{nbits = Val}.
huffflushres_out(#huffflushres{out = Val}) -> Val.
huffflushres_with_out(Rec, Val) -> Rec#huffflushres{out = Val}.

make_huffdecstep(Ok, Node, BitsInSym, AllOnes, Out, Count) -> #huffdecstep{ok = Ok, node = Node, bits_in_sym = BitsInSym, all_ones = AllOnes, out = Out, count = Count}.
huffdecstep_p(X) -> is_record(X, huffdecstep).
huffdecstep_ok(#huffdecstep{ok = Val}) -> Val.
huffdecstep_with_ok(Rec, Val) -> Rec#huffdecstep{ok = Val}.
huffdecstep_node(#huffdecstep{node = Val}) -> Val.
huffdecstep_with_node(Rec, Val) -> Rec#huffdecstep{node = Val}.
huffdecstep_bits_in_sym(#huffdecstep{bits_in_sym = Val}) -> Val.
huffdecstep_with_bits_in_sym(Rec, Val) -> Rec#huffdecstep{bits_in_sym = Val}.
huffdecstep_all_ones(#huffdecstep{all_ones = Val}) -> Val.
huffdecstep_with_all_ones(Rec, Val) -> Rec#huffdecstep{all_ones = Val}.
huffdecstep_out(#huffdecstep{out = Val}) -> Val.
huffdecstep_with_out(Rec, Val) -> Rec#huffdecstep{out = Val}.
huffdecstep_count(#huffdecstep{count = Val}) -> Val.
huffdecstep_with_count(Rec, Val) -> Rec#huffdecstep{count = Val}.

make_drainpassres(Ws, Progressed) -> #drainpassres{ws = Ws, progressed = Progressed}.
drainpassres_p(X) -> is_record(X, drainpassres).
drainpassres_ws(#drainpassres{ws = Val}) -> Val.
drainpassres_with_ws(Rec, Val) -> Rec#drainpassres{ws = Val}.
drainpassres_progressed(#drainpassres{progressed = Val}) -> Val.
drainpassres_with_progressed(Rec, Val) -> Rec#drainpassres{progressed = Val}.

make_readframeres(Tag, Frame, ErrCode, ErrDetail, Rest) -> #readframeres{tag = Tag, frame = Frame, err_code = ErrCode, err_detail = ErrDetail, rest = Rest}.
readframeres_p(X) -> is_record(X, readframeres).
readframeres_tag(#readframeres{tag = Val}) -> Val.
readframeres_with_tag(Rec, Val) -> Rec#readframeres{tag = Val}.
readframeres_frame(#readframeres{frame = Val}) -> Val.
readframeres_with_frame(Rec, Val) -> Rec#readframeres{frame = Val}.
readframeres_err_code(#readframeres{err_code = Val}) -> Val.
readframeres_with_err_code(Rec, Val) -> Rec#readframeres{err_code = Val}.
readframeres_err_detail(#readframeres{err_detail = Val}) -> Val.
readframeres_with_err_detail(Rec, Val) -> Rec#readframeres{err_detail = Val}.
readframeres_rest(#readframeres{rest = Val}) -> Val.
readframeres_with_rest(Rec, Val) -> Rec#readframeres{rest = Val}.

%% Return the 24-byte RFC 9113 client connection preface.
% -spec acr_h2_preface() -> string().
acr_h2_preface() ->
    "PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n".

%% Encode an unsigned 16-bit integer as 2 big-endian bytes.
% local
% -spec u16_be(integer()) -> string().
u16_be(V) ->
    bytes_concat([bytes_byte(((V bsr 8) band 255)), bytes_byte((V band 255))]).

%% Encode an unsigned 24-bit integer as 3 big-endian bytes.
% local
% -spec u24_be(integer()) -> string().
u24_be(V) ->
    bytes_concat([bytes_byte(((V bsr 16) band 255)), bytes_byte(((V bsr 8) band 255)), bytes_byte((V band 255))]).

%% Encode an unsigned 32-bit integer as 4 big-endian bytes.
% local
% -spec u32_be(integer()) -> string().
u32_be(V) ->
    bytes_concat(
        [
            bytes_byte(((V bsr 24) band 255)),
            bytes_byte(((V bsr 16) band 255)),
            bytes_byte(((V bsr 8) band 255)),
            bytes_byte((V band 255))
        ]
    ).

%% Read an unsigned 16-bit big-endian integer from s at offset off.
% local
% -spec read_u16_be(string(), integer()) -> integer().
read_u16_be(S, Off) ->
    (al_wrap((al_at(S, Off) bsl 8)) bor al_at(S, al_wrap((Off + 1)))).

%% Read an unsigned 24-bit big-endian integer from s at offset off.
% local
% -spec read_u24_be(string(), integer()) -> integer().
read_u24_be(S, Off) ->
    (al_wrap((al_at(S, Off) bsl 16)) bor (al_wrap((al_at(S, al_wrap((Off + 1))) bsl 8)) bor al_at(S, al_wrap((Off + 2))))).

%% Read an unsigned 32-bit big-endian integer from s at offset off.
% local
% -spec read_u32_be(string(), integer()) -> integer().
read_u32_be(S, Off) ->
    (al_wrap((al_at(S, Off) bsl 24)) bor (al_wrap((al_at(S, al_wrap((Off + 1))) bsl 16)) bor (al_wrap((al_at(S, al_wrap((Off + 2))) bsl 8)) bor al_at(S, al_wrap((Off + 3)))))).

%% Read a 31-bit big-endian integer (masking the reserved MSB) from s at offset off.
% local
% -spec read_u31_be(string(), integer()) -> integer().
read_u31_be(S, Off) ->
    (read_u32_be(S, Off) band 2147483647).

%% Parse a non-negative ASCII decimal integer string, returning -1 on invalid input.
% local
% -spec parse_dec_loop(string(), integer(), integer(), integer()) -> integer().
parse_dec_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            case ((C < 48) orelse (C > 57)) of
                true -> -1;
                false -> parse_dec_loop(S, al_wrap((I + 1)), N, al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48)))))
            end
    end.

%% Parse a non-empty ASCII decimal string into an integer, or -1 if malformed.
% local
% -spec parse_dec(string()) -> integer().
parse_dec(S) ->
    N = al_len(S),
    case ((N =< 0) orelse (N > 12)) of
        true -> -1;
        false -> parse_dec_loop(S, 0, N, 0)
    end.

%% Return the smaller of two fixnums.
% local
% -spec fx_min(integer(), integer()) -> integer().
fx_min(A, B) ->
    case (A < B) of
        true -> A;
        false -> B
    end.

%% Return the larger of two fixnums.
% local
% -spec fx_max(integer(), integer()) -> integer().
fx_max(A, B) ->
    case (A > B) of
        true -> A;
        false -> B
    end.

%% Encode one RFC 9113 frame with 9-byte header (24-bit len, 8-bit type, 8-bit flags, 31-bit stream ID).
% -spec acr_h2_encode_frame(integer(), integer(), integer(), string()) -> string().
acr_h2_encode_frame(Ftype, Flags, StreamId, Payload) ->
    Plen = al_len(Payload),
    Sid = (StreamId band 2147483647),
    bytes_concat([u24_be(Plen), bytes_byte((Ftype band 255)), bytes_byte((Flags band 255)), u32_be(Sid), Payload]).

%% Validate padding length inside a PADDED DATA or HEADERS payload, returning t if valid.
% local
% -spec validate_padded_payload(integer(), integer(), string()) -> boolean().
validate_padded_payload(Ftype, Flags, Payload) ->
    Plen = al_len(Payload),
    IsPadded = (not ((Flags band 8) =:= 0)),
    IsPrio = ((Ftype =:= 1) andalso (not ((Flags band 32) =:= 0))),
    PrioBytes = case al_truthy(IsPrio) of
        true -> 5;
        false -> 0
    end,
    case (not al_truthy(IsPadded)) of
        true -> (Plen >= PrioBytes);
        false -> case (Plen < al_wrap((1 + PrioBytes))) of
            true -> nil;
            false -> PadLen = al_at(Payload, 0),
            (al_wrap((1 + al_wrap((PrioBytes + PadLen)))) =< Plen)
        end
    end.

%% Validate RFC 9113 stream ID, length, and flag constraints for one decoded frame.
% local
% -spec validate_h2_frame(h2frame()) -> {integer(), string()} | nil.
validate_h2_frame(Frame) ->
    Ftype = h2frame_ftype(Frame),
    Flags = h2frame_flags(Frame),
    Sid = h2frame_stream_id(Frame),
    Payload = h2frame_payload(Frame),
    Plen = al_len(h2frame_payload(Frame)),
    case (Ftype =:= 0) of
        true -> case (Sid =:= 0) of
            true -> al_cons(1, "DATA frame on stream 0");
            false -> case (not al_truthy(validate_padded_payload(0, Flags, Payload))) of
                true -> al_cons(1, "DATA pad length exceeds payload");
                false -> nil
            end
        end;
        false -> case (Ftype =:= 1) of
            true -> case (Sid =:= 0) of
                true -> al_cons(1, "HEADERS frame on stream 0");
                false -> case (not al_truthy(validate_padded_payload(1, Flags, Payload))) of
                    true -> al_cons(1, "HEADERS pad/priority exceeds payload");
                    false -> nil
                end
            end;
            false -> case (Ftype =:= 2) of
                true -> case (Sid =:= 0) of
                    true -> al_cons(1, "PRIORITY frame on stream 0");
                    false -> case (not (Plen =:= 5)) of
                        true -> al_cons(6, "PRIORITY frame length must be 5");
                        false -> nil
                    end
                end;
                false -> case (Ftype =:= 3) of
                    true -> case (Sid =:= 0) of
                        true -> al_cons(1, "RST_STREAM frame on stream 0");
                        false -> case (not (Plen =:= 4)) of
                            true -> al_cons(6, "RST_STREAM frame length must be 4");
                            false -> nil
                        end
                    end;
                    false -> case (Ftype =:= 4) of
                        true -> Ack = (not ((Flags band 1) =:= 0)),
                        case (not (Sid =:= 0)) of
                            true -> al_cons(1, "SETTINGS frame on non-zero stream");
                            false -> case (al_truthy(Ack) andalso (not (Plen =:= 0))) of
                                true -> al_cons(6, "SETTINGS ACK must have zero length");
                                false -> case (not (al_mod(Plen, 6) =:= 0)) of
                                    true -> al_cons(6, "SETTINGS length must be a multiple of 6");
                                    false -> nil
                                end
                            end
                        end;
                        false -> case (Ftype =:= 5) of
                            true -> case (Sid =:= 0) of
                                true -> al_cons(1, "PUSH_PROMISE frame on stream 0");
                                false -> nil
                            end;
                            false -> case (Ftype =:= 6) of
                                true -> case (not (Sid =:= 0)) of
                                    true -> al_cons(1, "PING frame on non-zero stream");
                                    false -> case (not (Plen =:= 8)) of
                                        true -> al_cons(6, "PING frame length must be 8");
                                        false -> nil
                                    end
                                end;
                                false -> case (Ftype =:= 7) of
                                    true -> case (not (Sid =:= 0)) of
                                        true -> al_cons(1, "GOAWAY frame on non-zero stream");
                                        false -> case (Plen < 8) of
                                            true -> al_cons(6, "GOAWAY frame length must be >= 8");
                                            false -> nil
                                        end
                                    end;
                                    false -> case (Ftype =:= 8) of
                                        true -> case (not (Plen =:= 4)) of
                                            true -> al_cons(6, "WINDOW_UPDATE frame length must be 4");
                                            false -> case (read_u31_be(Payload, 0) =:= 0) of
                                                true -> al_cons(1, "WINDOW_UPDATE increment must be > 0");
                                                false -> nil
                                            end
                                        end;
                                        false -> case (Ftype =:= 9) of
                                            true -> case (Sid =:= 0) of
                                                true -> al_cons(1, "CONTINUATION frame on stream 0");
                                                false -> nil
                                            end;
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Decode and validate one RFC 9113 frame from buf, enforcing max-frame-size.
% -spec acr_h2_decode_frame(string(), integer()) -> h2framedecoderes().
acr_h2_decode_frame(Buf, MaxFrameSize) ->
    Blen = al_len(Buf),
    case (Blen < 9) of
        true -> {h2frameneedmore};
        false ->
            Plen = read_u24_be(Buf, 0),
            Ftype = al_at(Buf, 3),
            Flags = al_at(Buf, 4),
            Sid = read_u31_be(Buf, 5),
            case (Plen > MaxFrameSize) of
                true -> {h2frameerr, 6, "frame length exceeds SETTINGS_MAX_FRAME_SIZE"};
                false -> case (Blen < al_wrap((9 + Plen))) of
                    true -> {h2frameneedmore};
                    false -> Payload = al_sub(Buf, 9, al_wrap((9 + Plen))),
                    Rest = case (Blen =:= al_wrap((9 + Plen))) of
                        true -> "";
                        false -> al_sub(Buf, al_wrap((9 + Plen)), Blen)
                    end,
                    Frame = make_h2frame(Ftype, Flags, Sid, Payload),
                    Verr = validate_h2_frame(Frame),
                    case (Verr =:= nil orelse Verr =:= []) of
                        true -> {h2frameok, Frame, Rest};
                        false -> {h2frameerr, al_car(Verr), al_cdr(Verr)}
                    end
                end
            end
    end.

%% Encode a list of (id . value) settings pairs into a SETTINGS frame payload.
% local
% -spec encode_settings_loop(list({integer(), integer()}), list(string())) -> string().
encode_settings_loop(Pairs, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            P = al_car(Pairs),
            Chunk = (u16_be(al_car(P)) ++ u32_be(al_cdr(P))),
            encode_settings_loop(al_cdr(Pairs), al_cons(Chunk, Acc))
    end.

%% Build a SETTINGS frame from a list of (setting-id . value) pairs.
% -spec acr_h2_frame_settings(list({integer(), integer()})) -> string().
acr_h2_frame_settings(Pairs) ->
    acr_h2_encode_frame(4, 0, 0, encode_settings_loop(Pairs, nil)).

%% Build an empty SETTINGS ACK frame.
% -spec acr_h2_frame_settings_ack() -> string().
acr_h2_frame_settings_ack() ->
    acr_h2_encode_frame(4, 1, 0, "").

%% Build a PING (ack=nil) or PING ACK (ack=t) frame with an 8-byte opaque payload.
% -spec acr_h2_frame_ping(string(), boolean()) -> string().
acr_h2_frame_ping(Opaque8, Ack) ->
    N = al_len(Opaque8),
    P8 = case (N =:= 8) of
        true -> Opaque8;
        false -> case (N > 8) of
            true -> al_sub(Opaque8, 0, 8);
            false -> (Opaque8 ++ al_sub("x00x00x00x00x00x00x00x00", 0, al_wrap((8 - N))))
        end
    end,
    acr_h2_encode_frame(
        6,
        case al_truthy(Ack) of
            true -> 1;
            false -> 0
        end,
        0,
        P8
    ).

%% Build a GOAWAY frame carrying last-stream-id, error-code, and optional debug bytes.
% -spec acr_h2_frame_goaway(integer(), integer(), string()) -> string().
acr_h2_frame_goaway(LastSid, ErrCode, Debug) ->
    Payload = (u32_be((LastSid band 2147483647)) ++ u32_be(ErrCode) ++ Debug),
    acr_h2_encode_frame(7, 0, 0, Payload).

%% Build a RST_STREAM frame for stream-id with a 32-bit error code.
% -spec acr_h2_frame_rst_stream(integer(), integer()) -> string().
acr_h2_frame_rst_stream(Sid, ErrCode) ->
    acr_h2_encode_frame(3, 0, Sid, u32_be(ErrCode)).

%% Build a WINDOW_UPDATE frame for stream-id (0 for connection) with a 31-bit increment.
% -spec acr_h2_frame_window_update(integer(), integer()) -> string().
acr_h2_frame_window_update(Sid, Inc) ->
    acr_h2_encode_frame(8, 0, Sid, u32_be((Inc band 2147483647))).

%% Strip optional PADDED bytes from a validated DATA frame payload.
% local
% -spec strip_data_padding(integer(), string()) -> string().
strip_data_padding(Flags, Payload) ->
    case ((Flags band 8) =:= 0) of
        true -> Payload;
        false ->
            PadLen = al_at(Payload, 0),
            Plen = al_len(Payload),
            al_sub(Payload, 1, al_wrap((Plen - PadLen)))
    end.

%% Strip optional PADDED and PRIORITY fields from a validated HEADERS frame payload.
% local
% -spec strip_headers_envelope(integer(), string()) -> string().
strip_headers_envelope(Flags, Payload) ->
    IsPadded = (not ((Flags band 8) =:= 0)),
    IsPrio = (not ((Flags band 32) =:= 0)),
    PadLen = case al_truthy(IsPadded) of
        true -> al_at(Payload, 0);
        false -> 0
    end,
    Start = al_wrap((case al_truthy(IsPadded) of
    true -> 1;
    false -> 0
end + case al_truthy(IsPrio) of
    true -> 5;
    false -> 0
end)),
    End = al_wrap((al_len(Payload) - PadLen)),
    al_sub(Payload, Start, End).

%% Parse and validate a SETTINGS payload into H2SettingsVals (RFC 9113 Section 6.5.2).
% local
% -spec parse_settings_loop(string(), integer(), integer(), h2settingsvals()) -> h2settingsvals().
parse_settings_loop(Payload, Off, Plen, St) ->
    case (Off >= Plen) of
        true -> St;
        false ->
            Id = read_u16_be(Payload, Off),
            Val = read_u32_be(Payload, al_wrap((Off + 2))),
            Next = al_wrap((Off + 6)),
            case (Id =:= 1) of
                true -> parse_settings_loop(Payload, Next, Plen, h2settingsvals_with_hdr_tbl(St, Val));
                false -> case (Id =:= 2) of
                    true -> case ((Val =:= 0) orelse (Val =:= 1)) of
                        true -> parse_settings_loop(Payload, Next, Plen, St);
                        false -> make_h2settingsvals(nil, 1, 0, 0, 0, 0)
                    end;
                    false -> case (Id =:= 3) of
                        true -> parse_settings_loop(Payload, Next, Plen, h2settingsvals_with_max_streams(St, Val));
                        false -> case (Id =:= 4) of
                            true -> case (Val > 2147483647) of
                                true -> make_h2settingsvals(nil, 3, 0, 0, 0, 0);
                                false -> parse_settings_loop(Payload, Next, Plen, h2settingsvals_with_init_win(St, Val))
                            end;
                            false -> case (Id =:= 5) of
                                true -> case ((Val < 16384) orelse (Val > 16777215)) of
                                    true -> make_h2settingsvals(nil, 1, 0, 0, 0, 0);
                                    false -> parse_settings_loop(Payload, Next, Plen, h2settingsvals_with_max_frame(St, Val))
                                end;
                                false -> parse_settings_loop(Payload, Next, Plen, St)
                            end
                        end
                    end
                end
            end
    end.

%% Encode continuation octets of a multi-byte HPACK integer after the prefix byte.
% local
% -spec hpack_int_cont_loop(integer(), list(string())) -> string().
hpack_int_cont_loop(Rem, Acc) ->
    case (Rem < 128) of
        true -> bytes_concat(lists:reverse(al_cons(bytes_byte(Rem), Acc)));
        false -> hpack_int_cont_loop((Rem bsr 7), al_cons(bytes_byte(((Rem band 127) bor 128)), Acc))
    end.

%% Encode non-negative integer val using RFC 7541 N-bit prefix coding ORed with prefix-bits.
% -spec acr_h2_hpack_int_encode(integer(), integer(), integer()) -> string().
acr_h2_hpack_int_encode(Val, PrefixBits, N) ->
    MaxP = al_wrap((al_wrap((1 bsl (N band 63))) - 1)),
    case (Val < MaxP) of
        true -> bytes_byte((PrefixBits bor Val));
        false -> hpack_int_cont_loop(al_wrap((Val - MaxP)), [bytes_byte((PrefixBits bor MaxP))])
    end.

%% Decode continuation octets of a multi-byte HPACK integer with 31-bit overflow protection.
% local
% -spec hpack_int_dec_loop(string(), integer(), integer(), integer(), integer()) -> hpackintres().
hpack_int_dec_loop(S, Pos, End, Acc, Shift) ->
    case (Pos >= End) of
        true -> {hpackinterr, "truncated HPACK integer"};
        false ->
            B = al_at(S, Pos),
            Low7 = (B band 127),
            case ((Shift > 28) orelse ((Shift =:= 28) andalso (Low7 > 7))) of
                true -> {hpackinterr, "HPACK integer overflow"};
                false ->
                    Nacc = al_wrap((Acc + al_wrap((Low7 bsl (Shift band 63))))),
                    case (Nacc > 2147483647) of
                        true -> {hpackinterr, "HPACK integer exceeds 31-bit limit"};
                        false -> case ((B band 128) =:= 0) of
                            true -> {hpackintok, Nacc, al_wrap((Pos + 1))};
                            false -> hpack_int_dec_loop(S, al_wrap((Pos + 1)), End, Nacc, al_wrap((Shift + 7)))
                        end
                    end
            end
    end.

%% Decode an RFC 7541 N-bit prefix-coded integer from s starting at pos.
% -spec acr_h2_hpack_int_decode(string(), integer(), integer()) -> hpackintres().
acr_h2_hpack_int_decode(S, Pos, N) ->
    End = al_len(S),
    case (Pos >= End) of
        true -> {hpackinterr, "empty input for HPACK integer"};
        false ->
            MaxP = al_wrap((al_wrap((1 bsl (N band 63))) - 1)),
            Val = (al_at(S, Pos) band MaxP),
            case (Val < MaxP) of
                true -> {hpackintok, Val, al_wrap((Pos + 1))};
                false -> hpack_int_dec_loop(S, al_wrap((Pos + 1)), End, Val, 0)
            end
    end.

%% Return the 257-element RFC 7541 Appendix B Huffman code bit-length vector (0..255 + EOS=256).
% local
% -spec huff_bitlens_vec() -> list(integer()).
huff_bitlens_vec() ->
    al_vec([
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
    ]).

%% Count how many Huffman symbols have each bit length 1..30.
% local
% -spec huff_count_lens(list(integer()), integer(), list(integer())) -> list(integer()).
huff_count_lens(Lens, I, Counts) ->
    case (I >= 257) of
        true -> Counts;
        false ->
            Bl = al_at(Lens, I),
            C1 = i64_vec_set(Counts, Bl, al_wrap((al_at(Counts, Bl) + 1))),
            huff_count_lens(Lens, al_wrap((I + 1)), C1)
    end.

%% Compute the starting canonical Huffman code for each bit length 1..30.
% local
% -spec huff_next_codes(list(integer()), integer(), integer(), list(integer())) -> list(integer()).
huff_next_codes(Counts, Bl, Code, NextC) ->
    case (Bl > 30) of
        true -> NextC;
        false ->
            Nc = al_wrap((al_wrap((Code + al_at(Counts, al_wrap((Bl - 1))))) bsl 1)),
            NextC1 = i64_vec_set(NextC, Bl, Nc),
            huff_next_codes(Counts, al_wrap((Bl + 1)), Nc, NextC1)
    end.

%% Assign canonical Huffman codewords for symbols 0..256 in ascending symbol order.
% local
% -spec huff_assign_codes(list(integer()), list(integer()), integer(), list(integer())) -> list(integer()).
huff_assign_codes(Lens, NextC, I, Codes) ->
    case (I >= 257) of
        true -> Codes;
        false ->
            Bl = al_at(Lens, I),
            C = al_at(NextC, Bl),
            Codes1 = i64_vec_set(Codes, I, C),
            NextC1 = i64_vec_set(NextC, Bl, al_wrap((C + 1))),
            huff_assign_codes(Lens, NextC1, al_wrap((I + 1)), Codes1)
    end.

%% Insert one Huffman symbol codeword into the binary decode trie, returning updated HuffTrieAcc.
% local
% -spec huff_trie_insert_bits(list(integer()), list(integer()), list(integer()), integer(), integer(), integer(), integer(), integer()) -> hufftrieacc().
huff_trie_insert_bits(Left, Right, Syms, Node, Code, BitIdx, Sym, Alloc) ->
    case (BitIdx < 0) of
        true -> make_hufftrieacc(Left, Right, i64_vec_set(Syms, Node, Sym), Alloc);
        false ->
            B = ((Code bsr (BitIdx band 63)) band 1),
            Child = case (B =:= 0) of
                true -> al_at(Left, Node);
                false -> al_at(Right, Node)
            end,
            case (Child >= 0) of
                true -> huff_trie_insert_bits(Left, Right, Syms, Child, Code, al_wrap((BitIdx - 1)), Sym, Alloc);
                false ->
                    Nn = Alloc,
                    case (B =:= 0) of
                        true ->
                            huff_trie_insert_bits(
                                i64_vec_set(Left, Node, Nn),
                                Right,
                                Syms,
                                Nn,
                                Code,
                                al_wrap((BitIdx - 1)),
                                Sym,
                                al_wrap((Alloc + 1))
                            );
                        false ->
                            huff_trie_insert_bits(
                                Left,
                                i64_vec_set(Right, Node, Nn),
                                Syms,
                                Nn,
                                Code,
                                al_wrap((BitIdx - 1)),
                                Sym,
                                al_wrap((Alloc + 1))
                            )
                    end
            end
    end.

%% Populate the Huffman decode trie for all 257 symbols (0..255 + EOS=256).
% local
% -spec huff_trie_build(list(integer()), list(integer()), list(integer()), list(integer()), list(integer()), integer(), integer()) -> hufftrieacc().
huff_trie_build(Codes, Lens, Left, Right, Syms, I, Alloc) ->
    case (I >= 257) of
        true -> make_hufftrieacc(Left, Right, Syms, Alloc);
        false ->
            Acc1 = huff_trie_insert_bits(
                Left,
                Right,
                Syms,
                0,
                al_at(Codes, I),
                al_wrap((al_at(Lens, I) - 1)),
                I,
                Alloc
            ),
            huff_trie_build(
                Codes,
                Lens,
                hufftrieacc_left(Acc1),
                hufftrieacc_right(Acc1),
                hufftrieacc_syms(Acc1),
                al_wrap((I + 1)),
                hufftrieacc_alloc(Acc1)
            )
    end.

%% Construct the complete RFC 7541 Appendix B Huffman encode and decode tables.
% local
% -spec build_huff_table() -> h2hufftable().
build_huff_table() ->
    Lens = huff_bitlens_vec(),
    Counts = huff_count_lens(Lens, 0, al_vec(lists:duplicate(32, 0))),
    NextC = huff_next_codes(Counts, 1, 0, al_vec(lists:duplicate(32, 0))),
    Codes = huff_assign_codes(Lens, NextC, 0, al_vec(lists:duplicate(257, 0))),
    Tacc = huff_trie_build(
        Codes,
        Lens,
        al_vec(lists:duplicate(520, -1)),
        al_vec(lists:duplicate(520, -1)),
        al_vec(lists:duplicate(520, -1)),
        0,
        1
    ),
    make_h2hufftable(
        Codes,
        Lens,
        hufftrieacc_left(Tacc),
        hufftrieacc_right(Tacc),
        hufftrieacc_syms(Tacc)
    ).

%% Flush all complete 8-bit octets from bit accumulator acc (nbits high-to-low) into out.
% local
% -spec huff_flush_bytes(integer(), integer(), list(string())) -> huffflushres().
huff_flush_bytes(Acc, Nbits, Out) ->
    case (Nbits < 8) of
        true -> make_huffflushres(Acc, Nbits, Out);
        false ->
            Rem = al_wrap((Nbits - 8)),
            Oct = ((Acc bsr (Rem band 63)) band 255),
            Mask = al_wrap((al_wrap((1 bsl (Rem band 63))) - 1)),
            huff_flush_bytes((Acc band Mask), Rem, al_cons(bytes_byte(Oct), Out))
    end.

%% Encode bytes s[i..n) using the RFC 7541 Huffman table, padding final partial octet with 1-bits.
% local
% -spec huff_encode_loop(string(), integer(), integer(), list(integer()), list(integer()), integer(), integer(), list(string())) -> string().
huff_encode_loop(S, I, N, Codes, Lens, Acc, Nbits, Out) ->
    case (I >= N) of
        true ->
            case (Nbits =:= 0) of
                true -> bytes_concat(lists:reverse(Out));
                false ->
                    Pad = al_wrap((8 - Nbits)),
                    FinalOct = (al_wrap((Acc bsl (Pad band 63))) bor al_wrap((al_wrap((1 bsl (Pad band 63))) - 1))),
                    bytes_concat(lists:reverse(al_cons(bytes_byte(FinalOct), Out)))
            end;
        false ->
            B = al_at(S, I),
            C = al_at(Codes, B),
            Bl = al_at(Lens, B),
            Acc1 = (al_wrap((Acc bsl (Bl band 63))) bor C),
            Nb1 = al_wrap((Nbits + Bl)),
            Fl = huff_flush_bytes(Acc1, Nb1, Out),
            huff_encode_loop(
                S,
                al_wrap((I + 1)),
                N,
                Codes,
                Lens,
                huffflushres_acc(Fl),
                huffflushres_nbits(Fl),
                huffflushres_out(Fl)
            )
    end.

%% Encode s using a prebuilt RFC 7541 Appendix B Huffman table.
% local
% -spec huff_encode_with_table(h2hufftable(), string()) -> string().
huff_encode_with_table(Ht, S) ->
    huff_encode_loop(S, 0, al_len(S), h2hufftable_codes(Ht), h2hufftable_lens(Ht), 0, 0, nil).

%% Encode s using RFC 7541 Appendix B Huffman coding.
% -spec acr_h2_huffman_encode(string()) -> string().
acr_h2_huffman_encode(S) ->
    huff_encode_with_table(build_huff_table(), S).

%% Decode 8 bits of one input octet through the Huffman trie, enforcing EOS rejection and failing
%% as soon as more than limit symbols have been emitted (count tracks the symbols emitted so far).
% local
% -spec huff_dec_byte_bits(integer(), integer(), integer(), integer(), boolean(), list(integer()), list(integer()), list(integer()), list(string()), integer(), integer()) -> huffdecstep().
huff_dec_byte_bits(Oct, BitIdx, Node, BitsInSym, AllOnes, Left, Right, Syms, Out, Count, Limit) ->
    case (BitIdx < 0) of
        true -> make_huffdecstep(true, Node, BitsInSym, AllOnes, Out, Count);
        false ->
            B = ((Oct bsr (BitIdx band 63)) band 1),
            Next = case (B =:= 0) of
                true -> al_at(Left, Node);
                false -> al_at(Right, Node)
            end,
            case (Next < 0) of
                true -> make_huffdecstep(nil, 0, 0, nil, nil, 0);
                false ->
                    Sym = al_at(Syms, Next),
                    Ao1 = case al_truthy(AllOnes) of true -> (B =:= 1); false -> nil end,
                    case (Sym =:= 256) of
                        true -> make_huffdecstep(nil, 0, 0, nil, nil, 0);
                        false -> case (Sym >= 0) of
                            true -> case (Count >= Limit) of
                                true -> make_huffdecstep(nil, 0, 0, nil, nil, -1);
                                false ->
                                    huff_dec_byte_bits(
                                        Oct,
                                        al_wrap((BitIdx - 1)),
                                        0,
                                        0,
                                        true,
                                        Left,
                                        Right,
                                        Syms,
                                        al_cons(bytes_byte(Sym), Out),
                                        al_wrap((Count + 1)),
                                        Limit
                                    )
                            end;
                            false -> huff_dec_byte_bits(
                                Oct,
                                al_wrap((BitIdx - 1)),
                                Next,
                                al_wrap((BitsInSym + 1)),
                                Ao1,
                                Left,
                                Right,
                                Syms,
                                Out,
                                Count,
                                Limit
                            )
                        end
                    end
            end
    end.

%% Decode Huffman-coded bytes s[i..n), validating padding <= 7 bits and all padding bits == 1.
%% Fails with the header-list error once the output would exceed limit bytes (checked per symbol,
%% so an oversized literal is never fully decoded) and with a Huffman error on bad codes or padding.
% local
% -spec huff_decode_loop(string(), integer(), integer(), integer(), integer(), boolean(), list(integer()), list(integer()), list(integer()), list(string()), integer(), integer()) -> hpackstrres().
huff_decode_loop(S, I, N, Node, BitsInSym, AllOnes, Left, Right, Syms, Out, Count, Limit) ->
    case (I >= N) of
        true ->
            case ((BitsInSym =< 7) andalso ((BitsInSym =:= 0) orelse al_truthy(AllOnes))) of
                true -> {hpackstrok, bytes_concat(lists:reverse(Out)), N};
                false -> {hpackstrerr, "invalid HPACK Huffman string"}
            end;
        false ->
            St = huff_dec_byte_bits(al_at(S, I), 7, Node, BitsInSym, AllOnes, Left, Right, Syms, Out, Count, Limit),
            case al_truthy(huffdecstep_ok(St)) of
                true -> huff_decode_loop(
                    S,
                    al_wrap((I + 1)),
                    N,
                    huffdecstep_node(St),
                    huffdecstep_bits_in_sym(St),
                    huffdecstep_all_ones(St),
                    Left,
                    Right,
                    Syms,
                    huffdecstep_out(St),
                    huffdecstep_count(St),
                    Limit
                );
                false -> case (huffdecstep_count(St) < 0) of
                    true -> {hpackstrerr, hpack_list_err()};
                    false -> {hpackstrerr, "invalid HPACK Huffman string"}
                end
            end
    end.

%% Decode directly from a checked input range, allowing at most limit decoded bytes.
% local
% -spec huff_decode_bounded(h2hufftable(), string(), integer(), integer(), integer()) -> hpackstrres().
huff_decode_bounded(Ht, S, Start, End, Limit) ->
    huff_decode_loop(
        S,
        Start,
        End,
        0,
        0,
        true,
        h2hufftable_trie_left(Ht),
        h2hufftable_trie_right(Ht),
        h2hufftable_trie_sym(Ht),
        nil,
        0,
        Limit
    ).

%% Decode a Huffman-encoded string using a prebuilt RFC 7541 Appendix B Huffman table.
% local
% -spec huff_decode_with_table(h2hufftable(), string()) -> string() | nil.
huff_decode_with_table(Ht, S) ->
    case huff_decode_bounded(Ht, S, 0, al_len(S), al_wrap((al_len(S) * 2))) of
        {hpackstrok, V, Np} -> V;
        {hpackstrerr, Detail} -> nil;
        _ -> nil
    end.

%% Decode an RFC 7541 Appendix B Huffman-encoded byte string, returning nil on invalid code or padding.
% -spec acr_h2_huffman_decode(string()) -> string() | nil.
acr_h2_huffman_decode(S) ->
    huff_decode_with_table(build_huff_table(), S).

%% Look up 1-based index idx (1..61) in the RFC 7541 Appendix A static table.
% local
% -spec hpack_static_get(integer()) -> {string(), string()} | nil.
hpack_static_get(Idx) ->
    case (Idx =:= 1) of
        true -> al_cons(":authority", "");
        false -> case (Idx =:= 2) of
            true -> al_cons(":method", "GET");
            false -> case (Idx =:= 3) of
                true -> al_cons(":method", "POST");
                false -> case (Idx =:= 4) of
                    true -> al_cons(":path", "/");
                    false -> case (Idx =:= 5) of
                        true -> al_cons(":path", "/index.html");
                        false -> case (Idx =:= 6) of
                            true -> al_cons(":scheme", "http");
                            false -> case (Idx =:= 7) of
                                true -> al_cons(":scheme", "https");
                                false -> case (Idx =:= 8) of
                                    true -> al_cons(":status", "200");
                                    false -> case (Idx =:= 9) of
                                        true -> al_cons(":status", "204");
                                        false -> case (Idx =:= 10) of
                                            true -> al_cons(":status", "206");
                                            false -> case (Idx =:= 11) of
                                                true -> al_cons(":status", "304");
                                                false -> case (Idx =:= 12) of
                                                    true -> al_cons(":status", "400");
                                                    false -> case (Idx =:= 13) of
                                                        true -> al_cons(":status", "404");
                                                        false -> case (Idx =:= 14) of
                                                            true -> al_cons(":status", "500");
                                                            false -> case (Idx =:= 15) of
                                                                true -> al_cons("accept-charset", "");
                                                                false -> case (Idx =:= 16) of
                                                                    true -> al_cons("accept-encoding", "gzip, deflate");
                                                                    false -> case (Idx =:= 17) of
                                                                        true -> al_cons("accept-language", "");
                                                                        false -> case (Idx =:= 18) of
                                                                            true -> al_cons("accept-ranges", "");
                                                                            false -> case (Idx =:= 19) of
                                                                                true -> al_cons("accept", "");
                                                                                false -> case (Idx =:= 20) of
                                                                                    true -> al_cons("access-control-allow-origin", "");
                                                                                    false -> case (Idx =:= 21) of
                                                                                        true -> al_cons("age", "");
                                                                                        false -> case (Idx =:= 22) of
                                                                                            true -> al_cons("allow", "");
                                                                                            false -> case (Idx =:= 23) of
                                                                                                true -> al_cons("authorization", "");
                                                                                                false -> case (Idx =:= 24) of
                                                                                                    true -> al_cons("cache-control", "");
                                                                                                    false -> case (Idx =:= 25) of
                                                                                                        true -> al_cons("content-disposition", "");
                                                                                                        false -> case (Idx =:= 26) of
                                                                                                            true -> al_cons("content-encoding", "");
                                                                                                            false -> case (Idx =:= 27) of
                                                                                                                true -> al_cons("content-language", "");
                                                                                                                false -> case (Idx =:= 28) of
                                                                                                                    true -> al_cons("content-length", "");
                                                                                                                    false -> case (Idx =:= 29) of
                                                                                                                        true -> al_cons("content-location", "");
                                                                                                                        false -> case (Idx =:= 30) of
                                                                                                                            true -> al_cons("content-range", "");
                                                                                                                            false -> case (Idx =:= 31) of
                                                                                                                                true -> al_cons("content-type", "");
                                                                                                                                false -> case (Idx =:= 32) of
                                                                                                                                    true -> al_cons("cookie", "");
                                                                                                                                    false -> case (Idx =:= 33) of
                                                                                                                                        true -> al_cons("date", "");
                                                                                                                                        false -> case (Idx =:= 34) of
                                                                                                                                            true -> al_cons("etag", "");
                                                                                                                                            false -> case (Idx =:= 35) of
                                                                                                                                                true -> al_cons("expect", "");
                                                                                                                                                false -> case (Idx =:= 36) of
                                                                                                                                                    true -> al_cons("expires", "");
                                                                                                                                                    false -> case (Idx =:= 37) of
                                                                                                                                                        true -> al_cons("from", "");
                                                                                                                                                        false -> case (Idx =:= 38) of
                                                                                                                                                            true -> al_cons("host", "");
                                                                                                                                                            false -> case (Idx =:= 39) of
                                                                                                                                                                true -> al_cons("if-match", "");
                                                                                                                                                                false -> case (Idx =:= 40) of
                                                                                                                                                                    true -> al_cons("if-modified-since", "");
                                                                                                                                                                    false -> case (Idx =:= 41) of
                                                                                                                                                                        true -> al_cons("if-none-match", "");
                                                                                                                                                                        false -> case (Idx =:= 42) of
                                                                                                                                                                            true -> al_cons("if-range", "");
                                                                                                                                                                            false -> case (Idx =:= 43) of
                                                                                                                                                                                true -> al_cons("if-unmodified-since", "");
                                                                                                                                                                                false -> case (Idx =:= 44) of
                                                                                                                                                                                    true -> al_cons("last-modified", "");
                                                                                                                                                                                    false -> case (Idx =:= 45) of
                                                                                                                                                                                        true -> al_cons("link", "");
                                                                                                                                                                                        false -> case (Idx =:= 46) of
                                                                                                                                                                                            true -> al_cons("location", "");
                                                                                                                                                                                            false -> case (Idx =:= 47) of
                                                                                                                                                                                                true -> al_cons("max-forwards", "");
                                                                                                                                                                                                false -> case (Idx =:= 48) of
                                                                                                                                                                                                    true -> al_cons("proxy-authenticate", "");
                                                                                                                                                                                                    false -> case (Idx =:= 49) of
                                                                                                                                                                                                        true -> al_cons("proxy-authorization", "");
                                                                                                                                                                                                        false -> case (Idx =:= 50) of
                                                                                                                                                                                                            true -> al_cons("range", "");
                                                                                                                                                                                                            false -> case (Idx =:= 51) of
                                                                                                                                                                                                                true -> al_cons("referer", "");
                                                                                                                                                                                                                false -> case (Idx =:= 52) of
                                                                                                                                                                                                                    true -> al_cons("refresh", "");
                                                                                                                                                                                                                    false -> case (Idx =:= 53) of
                                                                                                                                                                                                                        true -> al_cons("retry-after", "");
                                                                                                                                                                                                                        false -> case (Idx =:= 54) of
                                                                                                                                                                                                                            true -> al_cons("server", "");
                                                                                                                                                                                                                            false -> case (Idx =:= 55) of
                                                                                                                                                                                                                                true -> al_cons("set-cookie", "");
                                                                                                                                                                                                                                false -> case (Idx =:= 56) of
                                                                                                                                                                                                                                    true -> al_cons("strict-transport-security", "");
                                                                                                                                                                                                                                    false -> case (Idx =:= 57) of
                                                                                                                                                                                                                                        true -> al_cons("transfer-encoding", "");
                                                                                                                                                                                                                                        false -> case (Idx =:= 58) of
                                                                                                                                                                                                                                            true -> al_cons("user-agent", "");
                                                                                                                                                                                                                                            false -> case (Idx =:= 59) of
                                                                                                                                                                                                                                                true -> al_cons("vary", "");
                                                                                                                                                                                                                                                false -> case (Idx =:= 60) of
                                                                                                                                                                                                                                                    true -> al_cons("via", "");
                                                                                                                                                                                                                                                    false -> case (Idx =:= 61) of
                                                                                                                                                                                                                                                        true -> al_cons("www-authenticate", "");
                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                end
                                                                                                                                                                                                                            end
                                                                                                                                                                                                                        end
                                                                                                                                                                                                                    end
                                                                                                                                                                                                                end
                                                                                                                                                                                                            end
                                                                                                                                                                                                        end
                                                                                                                                                                                                    end
                                                                                                                                                                                                end
                                                                                                                                                                                            end
                                                                                                                                                                                        end
                                                                                                                                                                                    end
                                                                                                                                                                                end
                                                                                                                                                                            end
                                                                                                                                                                        end
                                                                                                                                                                    end
                                                                                                                                                                end
                                                                                                                                                            end
                                                                                                                                                        end
                                                                                                                                                    end
                                                                                                                                                end
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Compute the RFC 7541 Section 4.1 size of a dynamic table entry (name + value + 32).
% local
% -spec hpack_entry_size(string(), string()) -> integer().
hpack_entry_size(Name, Val) ->
    al_wrap((al_wrap((al_len(Name) + al_len(Val))) + 32)).

%% Construct a fresh HPACK context with the given initial and protocol max dynamic table size.
% -spec acr_h2_hpack_new(integer()) -> hpackctx().
acr_h2_hpack_new(MaxTableSize) ->
    make_hpackctx(nil, 0, MaxTableSize, MaxTableSize, build_huff_table(), -1).

%% Drop the oldest (last) entry from a non-empty dynamic table entry list.
% local
% -spec drop_last_entry(list({string(), string()}), list({string(), string()})) -> {list({string(), string()}), {string(), string()}}.
drop_last_entry(Xs, Acc) ->
    case al_null(al_cdr(Xs)) of
        true -> al_cons(lists:reverse(Acc), al_car(Xs));
        false -> drop_last_entry(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Evict oldest entries until dynamic table size fits within target-max.
% local
% -spec hpack_evict(list({string(), string()}), integer(), integer()) -> {list({string(), string()}), integer()}.
hpack_evict(Entries, Sz, TargetMax) ->
    case ((Sz =< TargetMax) orelse (Entries =:= nil orelse Entries =:= [])) of
        true -> al_cons(Entries, Sz);
        false ->
            Dropped = drop_last_entry(Entries, nil),
            Rest = al_car(Dropped),
            LastE = al_cdr(Dropped),
            Esz = hpack_entry_size(al_car(LastE), al_cdr(LastE)),
            hpack_evict(Rest, al_wrap((Sz - Esz)), TargetMax)
    end.

%% Update the HPACK context's active max dynamic table size, evicting entries as needed.
% -spec acr_h2_hpack_set_max_size(hpackctx(), integer()) -> hpackctx().
acr_h2_hpack_set_max_size(Ctx, NewMax) ->
    Ev = hpack_evict(hpackctx_entries(Ctx), hpackctx_size(Ctx), NewMax),
    make_hpackctx(
        al_car(Ev),
        al_cdr(Ev),
        NewMax,
        hpackctx_proto_max_size(Ctx),
        hpackctx_huff(Ctx),
        hpackctx_pending_upd(Ctx)
    ).

%% Apply a peer SETTINGS_HEADER_TABLE_SIZE to an encoder context; a shrink evicts entries and
%% queues the RFC 7541 Section 4.2 dynamic table size update for the next header block.
% -spec acr_h2_hpack_set_proto_max(hpackctx(), integer()) -> hpackctx().
acr_h2_hpack_set_proto_max(Ctx, ProtoMax) ->
    OldMax = hpackctx_max_size(Ctx),
    EffMax = fx_min(OldMax, ProtoMax),
    Ev = hpack_evict(hpackctx_entries(Ctx), hpackctx_size(Ctx), EffMax),
    Pend = case (EffMax =:= OldMax) of
        true -> hpackctx_pending_upd(Ctx);
        false -> EffMax
    end,
    make_hpackctx(al_car(Ev), al_cdr(Ev), EffMax, ProtoMax, hpackctx_huff(Ctx), Pend).

%% Insert (name . val) at the front of the HPACK dynamic table per RFC 7541 Section 4.4.
% local
% -spec hpack_insert(hpackctx(), string(), string()) -> hpackctx().
hpack_insert(Ctx, Name, Val) ->
    Esz = hpack_entry_size(Name, Val),
    Msz = hpackctx_max_size(Ctx),
    Pmsz = hpackctx_proto_max_size(Ctx),
    Ht = hpackctx_huff(Ctx),
    case (Esz > Msz) of
        true -> make_hpackctx(nil, 0, Msz, Pmsz, Ht, hpackctx_pending_upd(Ctx));
        false ->
            Ev = hpack_evict(hpackctx_entries(Ctx), hpackctx_size(Ctx), al_wrap((Msz - Esz))),
            make_hpackctx(
                al_cons(al_cons(Name, Val), al_car(Ev)),
                al_wrap((al_cdr(Ev) + Esz)),
                Msz,
                Pmsz,
                Ht,
                hpackctx_pending_upd(Ctx)
            )
    end.

%% Fetch entry at 0-based offset k in a list of (name . val) pairs, or nil if out of range.
% local
% -spec list_nth_entry(list({string(), string()}), integer()) -> {string(), string()} | nil.
list_nth_entry(Xs, K) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (K =:= 0) of
            true -> al_car(Xs);
            false -> list_nth_entry(al_cdr(Xs), al_wrap((K - 1)))
        end
    end.

%% Look up 1-based HPACK index across static (1..61) and dynamic (62..) tables.
% local
% -spec hpack_table_get(hpackctx(), integer()) -> {string(), string()} | nil.
hpack_table_get(Ctx, Idx) ->
    case (Idx =< 0) of
        true -> nil;
        false -> case (Idx =< 61) of
            true -> hpack_static_get(Idx);
            false -> list_nth_entry(hpackctx_entries(Ctx), al_wrap((Idx - 62)))
        end
    end.

%% Search static table 1..61 for exact (name, val) match or first name-only match.
% local
% -spec hpack_find_static(string(), string(), integer(), integer()) -> {integer(), boolean()}.
hpack_find_static(Name, Val, Idx, NameIdx) ->
    case (Idx > 61) of
        true -> [NameIdx];
        false ->
            E = hpack_static_get(Idx),
            case ((not (E =:= nil orelse E =:= [])) andalso (al_car(E) =:= Name)) of
                true ->
                    case (al_cdr(E) =:= Val) of
                        true -> al_cons(Idx, true);
                        false ->
                            hpack_find_static(
                                Name,
                                Val,
                                al_wrap((Idx + 1)),
                                case (NameIdx =:= 0) of
                                    true -> Idx;
                                    false -> NameIdx
                                end
                            )
                    end;
                false -> hpack_find_static(Name, Val, al_wrap((Idx + 1)), NameIdx)
            end
    end.

%% Search dynamic table entries starting at index idx for exact or name-only match.
% local
% -spec hpack_find_dynamic(list({string(), string()}), string(), string(), integer(), integer()) -> {integer(), boolean()}.
hpack_find_dynamic(Xs, Name, Val, Idx, NameIdx) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [NameIdx];
        false ->
            E = al_car(Xs),
            case (al_car(E) =:= Name) of
                true ->
                    case (al_cdr(E) =:= Val) of
                        true -> al_cons(Idx, true);
                        false ->
                            hpack_find_dynamic(
                                al_cdr(Xs),
                                Name,
                                Val,
                                al_wrap((Idx + 1)),
                                case (NameIdx =:= 0) of
                                    true -> Idx;
                                    false -> NameIdx
                                end
                            )
                    end;
                false -> hpack_find_dynamic(al_cdr(Xs), Name, Val, al_wrap((Idx + 1)), NameIdx)
            end
    end.

%% Search static then dynamic table for (name . val), returning (cons index exact-match-p).
% local
% -spec hpack_find(hpackctx(), string(), string()) -> {integer(), boolean()}.
hpack_find(Ctx, Name, Val) ->
    St = hpack_find_static(Name, Val, 1, 0),
    case al_truthy(al_cdr(St)) of
        true -> St;
        false ->
            Dy = hpack_find_dynamic(hpackctx_entries(Ctx), Name, Val, 62, al_car(St)),
            Dy
    end.

%% Encode an HPACK string literal (raw or Huffman-coded when use-huffman is true and shorter).
% local
% -spec hpack_encode_str(h2hufftable(), string(), boolean()) -> string().
hpack_encode_str(Ht, S, UseHuffman) ->
    case (not al_truthy(UseHuffman)) of
        true -> (acr_h2_hpack_int_encode(al_len(S), 0, 7) ++ S);
        false ->
            Hs = huff_encode_with_table(Ht, S),
            case (al_len(Hs) < al_len(S)) of
                true -> (acr_h2_hpack_int_encode(al_len(Hs), 128, 7) ++ Hs);
                false -> (acr_h2_hpack_int_encode(al_len(S), 0, 7) ++ S)
            end
    end.

%% Encode header list sequentially, threading updated HpackCtx.
% local
% -spec hpack_encode_loop(hpackctx(), list({string(), string()}), boolean(), list(string())) -> {string(), hpackctx()}.
hpack_encode_loop(Ctx, Hdrs, UseHuffman, Acc) ->
    case (Hdrs =:= nil orelse Hdrs =:= []) of
        true -> al_cons(bytes_concat(lists:reverse(Acc)), Ctx);
        false ->
            H = al_car(Hdrs),
            Name = al_car(H),
            Val = al_cdr(H),
            Found = hpack_find(Ctx, Name, Val),
            Idx = al_car(Found),
            Exact = al_cdr(Found),
            Ht = hpackctx_huff(Ctx),
            case al_truthy(Exact) of
                true -> Wire = acr_h2_hpack_int_encode(Idx, 128, 7),
                hpack_encode_loop(Ctx, al_cdr(Hdrs), UseHuffman, al_cons(Wire, Acc));
                false -> case (Idx > 0) of
                    true -> Wire_1 = (acr_h2_hpack_int_encode(Idx, 64, 6) ++ hpack_encode_str(Ht, Val, UseHuffman)),
                    Ctx1 = hpack_insert(Ctx, Name, Val),
                    hpack_encode_loop(Ctx1, al_cdr(Hdrs), UseHuffman, al_cons(Wire_1, Acc));
                    false -> Wire_2 = (bytes_byte(64) ++ hpack_encode_str(Ht, Name, UseHuffman) ++ hpack_encode_str(Ht, Val, UseHuffman)),
                    Ctx1_1 = hpack_insert(Ctx, Name, Val),
                    hpack_encode_loop(Ctx1_1, al_cdr(Hdrs), UseHuffman, al_cons(Wire_2, Acc))
                end
            end
    end.

%% Encode a list of (name . value) header pairs into an HPACK header block, returning (cons wire ctx).
% -spec acr_h2_hpack_encode(hpackctx(), list({string(), string()}), boolean()) -> {string(), hpackctx()}.
acr_h2_hpack_encode(Ctx, Headers, UseHuffman) ->
    Pend = hpackctx_pending_upd(Ctx),
    case (Pend < 0) of
        true -> hpack_encode_loop(Ctx, Headers, UseHuffman, nil);
        false ->
            Ctx1 = make_hpackctx(
                hpackctx_entries(Ctx),
                hpackctx_size(Ctx),
                hpackctx_max_size(Ctx),
                hpackctx_proto_max_size(Ctx),
                hpackctx_huff(Ctx),
                -1
            ),
            hpack_encode_loop(Ctx1, Headers, UseHuffman, [acr_h2_hpack_int_encode(Pend, 32, 5)])
    end.

%% Error detail for a decoded header list past acr-h2-max-header-list.
% local
% -spec hpack_list_err() -> string().
hpack_list_err() ->
    "HPACK decoded header list exceeds acr-h2-max-header-list".

%% Decode an HPACK string literal (raw or Huffman-coded) starting at pos in block, failing closed
%% before slicing or decoding once its decoded length would exceed budget bytes.
% local
% -spec hpack_decode_str(h2hufftable(), string(), integer(), integer()) -> hpackstrres().
hpack_decode_str(Ht, Block, Pos, Budget) ->
    Blen = al_len(Block),
    case (Pos >= Blen) of
        true -> {hpackstrerr, "truncated HPACK string"};
        false -> case (Budget < 0) of
            true -> {hpackstrerr, hpack_list_err()};
            false -> IsHuff = (not ((al_at(Block, Pos) band 128) =:= 0)),
            case acr_h2_hpack_int_decode(Block, Pos, 7) of
                {hpackinterr, Detail} -> {hpackstrerr, Detail};
                {hpackintok, Slen, P1} -> case (al_wrap((P1 + Slen)) > Blen) of
                    true -> {hpackstrerr, "HPACK string exceeds header block"};
                    false -> case (not al_truthy(IsHuff)) of
                        true -> case (Slen > Budget) of
                            true -> {hpackstrerr, hpack_list_err()};
                            false -> {hpackstrok, al_sub(Block, P1, al_wrap((P1 + Slen))), al_wrap((P1 + Slen))}
                        end;
                        false -> case (al_wrap((Slen * 8)) > al_wrap((al_wrap((Budget * 30)) + 7))) of
                            true -> {hpackstrerr, hpack_list_err()};
                            false -> huff_decode_bounded(Ht, Block, P1, al_wrap((P1 + Slen)), Budget)
                        end
                    end
                end;
                _ -> nil
            end
        end
    end.

%% Remaining decoded bytes available to the next field's name and value under the list bound.
% local
% -spec hpack_field_budget(integer()) -> integer().
hpack_field_budget(Used) ->
    al_wrap((al_wrap((acr_h2_max_header_list() - Used)) - 32)).

%% Decode literal header field name+value (incremental, without-indexing, or never-indexed).
% local
% -spec hpack_decode_literal(hpackctx(), string(), integer(), integer(), boolean(), list({string(), string()}), integer()) -> hpackdecoderes().
hpack_decode_literal(Ctx, Block, Pos, PrefixBits, DoIndex, Acc, Used) ->
    Ht = hpackctx_huff(Ctx),
    case acr_h2_hpack_int_decode(Block, Pos, PrefixBits) of
        {hpackinterr, Detail} -> {hpackerr, Detail};
        {hpackintok, NameIdx, P1} -> case (NameIdx > 0) of
            true ->
                Entry = hpack_table_get(Ctx, NameIdx),
                case (Entry =:= nil orelse Entry =:= []) of
                    true -> {hpackerr, "HPACK literal name index out of bounds"};
                    false ->
                        case hpack_decode_str(Ht, Block, P1, al_wrap((hpack_field_budget(Used) - al_len(al_car(Entry))))) of
                            {hpackstrerr, Detail_1} -> {hpackerr, Detail_1};
                            {hpackstrok, Val, P2} -> hpack_decode_insert_emit(Ctx, Block, P2, al_car(Entry), Val, DoIndex, Acc, Used);
                            _ -> nil
                        end
                end;
            false ->
                case hpack_decode_str(Ht, Block, P1, hpack_field_budget(Used)) of
                    {hpackstrerr, Detail_2} -> {hpackerr, Detail_2};
                    {hpackstrok, Name, P2_1} -> case hpack_decode_str(Ht, Block, P2_1, al_wrap((hpack_field_budget(Used) - al_len(Name)))) of
                        {hpackstrerr, Detail_3} -> {hpackerr, Detail_3};
                        {hpackstrok, Val_1, P3} -> hpack_decode_insert_emit(Ctx, Block, P3, Name, Val_1, DoIndex, Acc, Used);
                        _ -> nil
                    end;
                    _ -> nil
                end
        end;
        _ -> nil
    end.

%% Check one decoded literal against the header list bound before any dynamic table insertion,
%% then index it (when do-index) and append it.
% local
% -spec hpack_decode_insert_emit(hpackctx(), string(), integer(), string(), string(), boolean(), list({string(), string()}), integer()) -> hpackdecoderes().
hpack_decode_insert_emit(Ctx, Block, Pos, Name, Val, DoIndex, Acc, Used) ->
    case (al_wrap((Used + hpack_entry_size(Name, Val))) > acr_h2_max_header_list()) of
        true -> {hpackerr, hpack_list_err()};
        false ->
            hpack_decode_emit(
                case al_truthy(DoIndex) of
                    true -> hpack_insert(Ctx, Name, Val);
                    false -> Ctx
                end,
                Block,
                Pos,
                al_len(Block),
                Name,
                Val,
                Acc,
                Used
            )
    end.

%% Decoded header list bound (RFC 7541 Section 4.1 sizes: name + value + 32 per field). Indexed
%% references to one large dynamic entry would otherwise expand a 256 KiB block into gigabytes of
%% repeated fields (an HPACK bomb), so decoding fails closed past this many bytes.
% -spec acr_h2_max_header_list() -> integer().
acr_h2_max_header_list() ->
    65536.

%% Append one decoded field, failing closed once the decoded header list exceeds its bound.
% local
% -spec hpack_decode_emit(hpackctx(), string(), integer(), integer(), string(), string(), list({string(), string()}), integer()) -> hpackdecoderes().
hpack_decode_emit(Ctx, Block, Pos, Blen, Name, Val, Acc, Used) ->
    Used1 = al_wrap((Used + hpack_entry_size(Name, Val))),
    case (Used1 > acr_h2_max_header_list()) of
        true -> {hpackerr, hpack_list_err()};
        false -> hpack_decode_loop(Ctx, Block, Pos, Blen, nil, al_cons(al_cons(Name, Val), Acc), Used1)
    end.

%% Decode an HPACK header block byte-by-byte, enforcing RFC 7541 rules, size update placement, and
%% the acr-h2-max-header-list budget (used) that bounds dynamic-table bombs before they allocate.
% local
% -spec hpack_decode_loop(hpackctx(), string(), integer(), integer(), boolean(), list({string(), string()}), integer()) -> hpackdecoderes().
hpack_decode_loop(Ctx, Block, Pos, Blen, AllowSizeUpd, Acc, Used) ->
    case (Pos >= Blen) of
        true -> {hpackok, lists:reverse(Acc), Ctx};
        false ->
            B = al_at(Block, Pos),
            case (not ((B band 128) =:= 0)) of
                true -> case acr_h2_hpack_int_decode(Block, Pos, 7) of
                    {hpackinterr, Detail} -> {hpackerr, Detail};
                    {hpackintok, Idx, P1} -> Entry = hpack_table_get(Ctx, Idx),
                    case (Entry =:= nil orelse Entry =:= []) of
                        true -> {hpackerr, "HPACK indexed field out of bounds"};
                        false -> hpack_decode_emit(Ctx, Block, P1, Blen, al_car(Entry), al_cdr(Entry), Acc, Used)
                    end;
                    _ -> nil
                end;
                false -> case (not ((B band 64) =:= 0)) of
                    true -> hpack_decode_literal(Ctx, Block, Pos, 6, true, Acc, Used);
                    false -> case (not ((B band 32) =:= 0)) of
                        true -> case (not al_truthy(AllowSizeUpd)) of
                            true -> {hpackerr, "HPACK dynamic table size update after header field"};
                            false ->
                                case acr_h2_hpack_int_decode(Block, Pos, 5) of
                                    {hpackinterr, Detail_1} -> {hpackerr, Detail_1};
                                    {hpackintok, Nsz, P1_1} -> case (Nsz > hpackctx_proto_max_size(Ctx)) of
                                        true -> {hpackerr, "HPACK dynamic table size update exceeds protocol max"};
                                        false -> hpack_decode_loop(acr_h2_hpack_set_max_size(Ctx, Nsz), Block, P1_1, Blen, true, Acc, Used)
                                    end;
                                    _ -> nil
                                end
                        end;
                        false -> hpack_decode_literal(Ctx, Block, Pos, 4, nil, Acc, Used)
                    end
                end
            end
    end.

%% Decode an RFC 7541 HPACK header block, returning HpackOk(headers, updated-ctx) or HpackErr.
% -spec acr_h2_hpack_decode(hpackctx(), string()) -> hpackdecoderes().
acr_h2_hpack_decode(Ctx, Block) ->
    hpack_decode_loop(Ctx, Block, 0, al_len(Block), true, nil, 0).

%% Wrap a lib/acr_net.aln TCP socket descriptor in a pluggable H2Transport.
% -spec acr_h2_tcp_transport(integer()) -> h2transport().
acr_h2_tcp_transport(Fd) ->
    {h2tcptransport, Fd}.

%% Actor loop backing a closure-based pluggable H2Transport; only the owns-close actor invokes cfn
%% so the underlying descriptor is closed exactly once.
% local
% !caps: (!io !actors !dyn)
% -spec h2_closure_tr_loop(fun((integer(), integer()) -> string() | nil), fun((string(), integer()) -> integer() | nil), fun(() -> boolean()), boolean()) -> atom().
h2_closure_tr_loop(Rfn, Wfn, Cfn, OwnsClose) ->
    Tself = self(),
    receive
        {h2trread, ReplyTo, MaxBytes, TimeoutMs} -> (ReplyTo ! {h2trreadres, Tself, Rfn(MaxBytes, TimeoutMs)}),
        h2_closure_tr_loop(Rfn, Wfn, Cfn, OwnsClose);
        {h2trwrite, ReplyTo_1, Data, TimeoutMs_1} -> (ReplyTo_1 ! {h2trwriteres, Tself, Wfn(Data, TimeoutMs_1)}),
        h2_closure_tr_loop(Rfn, Wfn, Cfn, OwnsClose);
        {h2trclose, ReplyTo_2} -> (ReplyTo_2 ! {h2trcloseres, Tself, case al_truthy(OwnsClose) of
    true -> Cfn();
    false -> true
end}),
        closed
    end.

%% Construct a full-duplex pluggable H2Transport from read, write, and close closures (e.g. TLS 1.3 ALPN h2).
% !caps: (!io !actors !dyn)
% -spec acr_h2_make_transport(fun((integer(), integer()) -> string() | nil), fun((string(), integer()) -> integer() | nil), fun(() -> boolean())) -> h2transport().
acr_h2_make_transport(Rfn, Wfn, Cfn) ->
    RActor = spawn(fun() -> al_apply(fun() -> h2_closure_tr_loop(Rfn, Wfn, Cfn, nil) end, nil) end),
    WActor = spawn(fun() -> al_apply(fun() -> h2_closure_tr_loop(Rfn, Wfn, Cfn, true) end, nil) end),
    {h2actortransport, RActor, WActor}.

%% Perform one read on H2Transport tr; a negative timeout-ms waits indefinitely (idle connections).
% local
% !caps: (!io !actors)
% -spec transport_read(h2transport(), integer(), integer()) -> string() | nil.
transport_read(Tr, MaxBytes, TimeoutMs) ->
    case Tr of
        {h2tcptransport, Fd} -> acr_net:acr_tcp_read_opt(Fd, MaxBytes, TimeoutMs);
        {h2actortransport, Reader, _Writer} -> Me = self(),
        (Reader ! {h2trread, Me, MaxBytes, TimeoutMs}),
        case (TimeoutMs < 0) of
            true ->
                receive
                    {h2trreadres, From, Data} when (From =:= Reader) -> Data;
                    [down, P, _] when (P =:= Reader) -> nil
                end;
            false ->
                receive
                    {h2trreadres, From_1, Data_1} when (From_1 =:= Reader) -> Data_1;
                    [down, P_1, _] when (P_1 =:= Reader) -> nil
                after al_wrap((TimeoutMs + 5000)) ->
                    nil
                end
        end;
        _ -> nil
    end.

%% Monitor an actor-backed transport's read actor once per frame-reader actor, so a read actor that
%% exits on close (before answering a pending read) wakes the indefinitely blocked reader.
% local
% !caps: !actors
% -spec transport_watch(h2transport()) -> boolean().
transport_watch(Tr) ->
    case Tr of
        {h2actortransport, Reader, _Writer} -> erlang:monitor(process, Reader),
        true;
        _ -> nil
    end.

%% Perform one write on H2Transport tr.
% local
% !caps: (!io !actors)
% -spec transport_write(h2transport(), string(), integer()) -> integer() | nil.
transport_write(Tr, Data, TimeoutMs) ->
    case Tr of
        {h2tcptransport, Fd} -> acr_net:acr_tcp_write_opt(Fd, Data, TimeoutMs);
        {h2actortransport, _Reader, Writer} -> Me = self(),
        (Writer ! {h2trwrite, Me, Data, TimeoutMs}),
        receive
            {h2trwriteres, From, Wrote} when (From =:= Writer) -> Wrote
        after al_wrap((fx_max(TimeoutMs, 0) + 5000)) ->
            nil
        end;
        _ -> nil
    end.

%% Close H2Transport tr: the writer actor closes the descriptor, then the reader is told to exit.
% local
% !caps: (!io !actors)
% -spec transport_close(h2transport()) -> boolean().
transport_close(Tr) ->
    case Tr of
        {h2tcptransport, Fd} -> acr_net:acr_tcp_close(Fd);
        {h2actortransport, Reader, Writer} -> Me = self(),
        (Writer ! {h2trclose, Me}),
        Ok = receive
            {h2trcloseres, From, Res} when (From =:= Writer) -> Res
        after 5000 ->
            nil
        end,
        (Reader ! {h2trclose, Me}),
        Ok;
        _ -> nil
    end.

%% Write all bytes of data to tr, returning t on full write or nil on error/EOF.
% local
% !caps: (!io !actors)
% -spec transport_write_all(h2transport(), string(), integer()) -> boolean().
transport_write_all(Tr, Data, TimeoutMs) ->
    N = al_len(Data),
    case (N =:= 0) of
        true -> true;
        false ->
            Wrote = transport_write(Tr, Data, TimeoutMs),
            case (Wrote =:= nil orelse Wrote =:= []) of
                true -> nil;
                false -> case (Wrote =< 0) of
                    true -> nil;
                    false -> case (Wrote >= N) of
                        true -> true;
                        false -> transport_write_all(Tr, al_sub(Data, Wrote, N), TimeoutMs)
                    end
                end
            end
    end.

%% Read exact byte count need from tr starting with buffered bytes buf.
% local
% !caps: (!io !actors)
% -spec transport_read_exact(h2transport(), string(), integer(), integer()) -> h2exactres().
transport_read_exact(Tr, Buf, Need, TimeoutMs) ->
    Blen = al_len(Buf),
    case (Blen >= Need) of
        true ->
            {h2exactok, al_sub(Buf, 0, Need), case (Blen =:= Need) of
    true -> "";
    false -> al_sub(Buf, Need, Blen)
end};
        false ->
            Ask = fx_max(4096, al_wrap((Need - Blen))),
            Chunk = transport_read(Tr, Ask, TimeoutMs),
            case ((Chunk =:= nil orelse Chunk =:= []) orelse (al_len(Chunk) =:= 0)) of
                true -> {h2exacteof};
                false -> transport_read_exact(Tr, (Buf ++ Chunk), Need, TimeoutMs)
            end
    end.

%% Build a typed HTTP/2 response map with :status, :headers, and :body.
% -spec acr_h2_response(integer(), #{string() => string()}, string()) -> h2respmap().
acr_h2_response(Status, Headers, Body) ->
    M0 = #{':status' => {h2vint, Status}},
    M1 = al_put(M0, ':headers', {h2vhdrs, Headers}),
    M2 = al_put(M1, ':body', {h2vstr, Body}),
    M2.

%% Extract a string field from an H2Val map, returning fallback if missing or wrong tag.
% local
% -spec h2_map_str(#{atom() => h2val()}, atom(), string()) -> string().
h2_map_str(M, K, Fallback) ->
    case maps:is_key(K, M) of
        true ->
            case maps:get(K, M, nil) of
                {h2vstr, V} -> V;
                _ -> Fallback
            end;
        false -> Fallback
    end.

%% Extract an integer field from an H2Val map, returning fallback if missing or wrong tag.
% local
% -spec h2_map_i64(#{atom() => h2val()}, atom(), integer()) -> integer().
h2_map_i64(M, K, Fallback) ->
    case maps:is_key(K, M) of
        true ->
            case maps:get(K, M, nil) of
                {h2vint, V} -> V;
                _ -> Fallback
            end;
        false -> Fallback
    end.

%% Extract a string-to-string header map from an H2Val map, returning empty map if missing.
% local
% -spec h2_map_hdrs(#{atom() => h2val()}, atom()) -> #{string() => string()}.
h2_map_hdrs(M, K) ->
    case maps:is_key(K, M) of
        true ->
            case maps:get(K, M, nil) of
                {h2vhdrs, V} -> V;
                _ -> #{}
            end;
        false -> #{}
    end.

%% Return the :method string from an HTTP/2 request map.
% -spec acr_h2_req_method(h2reqmap()) -> string().
acr_h2_req_method(Req) ->
    h2_map_str(Req, ':method', "").

%% Return the :path string from an HTTP/2 request map.
% -spec acr_h2_req_path(h2reqmap()) -> string().
acr_h2_req_path(Req) ->
    h2_map_str(Req, ':path', "/").

%% Return the :scheme string from an HTTP/2 request map.
% -spec acr_h2_req_scheme(h2reqmap()) -> string().
acr_h2_req_scheme(Req) ->
    h2_map_str(Req, ':scheme', "http").

%% Return the :authority string from an HTTP/2 request map.
% -spec acr_h2_req_authority(h2reqmap()) -> string().
acr_h2_req_authority(Req) ->
    h2_map_str(Req, ':authority', "").

%% Return the :headers map from an HTTP/2 request map.
% -spec acr_h2_req_headers(h2reqmap()) -> #{string() => string()}.
acr_h2_req_headers(Req) ->
    h2_map_hdrs(Req, ':headers').

%% Return the :body string from an HTTP/2 request map.
% -spec acr_h2_req_body(h2reqmap()) -> string().
acr_h2_req_body(Req) ->
    h2_map_str(Req, ':body', "").

%% Return the :status code from an HTTP/2 response map.
% -spec acr_h2_resp_status(h2respmap()) -> integer().
acr_h2_resp_status(Resp) ->
    h2_map_i64(Resp, ':status', 200).

%% Return the :headers map from an HTTP/2 response map.
% -spec acr_h2_resp_headers(h2respmap()) -> #{string() => string()}.
acr_h2_resp_headers(Resp) ->
    h2_map_hdrs(Resp, ':headers').

%% Return the :body string from an HTTP/2 response map.
% -spec acr_h2_resp_body(h2respmap()) -> string().
acr_h2_resp_body(Resp) ->
    h2_map_str(Resp, ':body', "").

%% Return the request trailer fields (kept apart from :headers so trailers never override them).
% -spec acr_h2_req_trailers(h2reqmap()) -> #{string() => string()}.
acr_h2_req_trailers(Req) ->
    h2_map_hdrs(Req, ':trailers').

%% Build an HTTP/2 request map from decoded pseudo-headers, regular headers, trailers, and body.
% local
% -spec make_req_map(string(), string(), string(), string(), #{string() => string()}, #{string() => string()}, string()) -> h2reqmap().
make_req_map(Method, Path, Scheme, Authority, Headers, Trailers, Body) ->
    M0 = #{':method' => {h2vstr, Method}},
    M1 = al_put(M0, ':path', {h2vstr, Path}),
    M2 = al_put(M1, ':scheme', {h2vstr, Scheme}),
    M3 = al_put(M2, ':authority', {h2vstr, Authority}),
    M4 = al_put(M3, ':headers', {h2vhdrs, Headers}),
    M5 = al_put(M4, ':trailers', {h2vhdrs, Trailers}),
    M6 = al_put(M5, ':body', {h2vstr, Body}),
    M6.

%% Return the default receive body bound (16 MiB) applied by servers and clients.
% -spec acr_h2_default_max_body() -> integer().
acr_h2_default_max_body() ->
    16777216.

%% Aggregate request-body bytes one connection may buffer across all of its streams before the server
%% withholds connection-level WINDOW_UPDATE credit (16 MiB), so unread uploads cannot grow unbounded.
% -spec acr_h2_max_conn_buffer() -> integer().
acr_h2_max_conn_buffer() ->
    16777216.

%% Control replies (PING ACK / SETTINGS ACK) a coordinator may hand to its writer before the writer
%% has flushed them. Past this the peer is flooding faster than the socket drains: GOAWAY
%% ENHANCE_YOUR_CALM (0x0b) and close instead of queueing without bound.
% -spec acr_h2_max_pending_ctl() -> integer().
acr_h2_max_pending_ctl() ->
    128.

%% PING and SETTINGS frames one connection may send in total; a keep-alive peer needs a handful, so a
%% flood past this earns GOAWAY ENHANCE_YOUR_CALM even when it drains every answer.
% -spec acr_h2_max_ctl_frames() -> integer().
acr_h2_max_ctl_frames() ->
    1024.

%% Frames a reader actor may push to its coordinator before waiting for credit, and the batch size the
%% coordinator refills after consuming. The window bounds the coordinator's mailbox under any flood.
% -spec acr_h2_reader_window() -> integer().
acr_h2_reader_window() ->
    64.

%% Frames a coordinator consumes before granting the reader another batch of credit.
% local
% -spec reader_refill() -> integer().
reader_refill() ->
    32.

%% Check field-name bytes from i: no control/space/DEL/non-ASCII, uppercase, or colon.
% local
% -spec hdr_name_ok_loop(string(), integer(), integer()) -> boolean().
hdr_name_ok_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            C = al_at(S, I),
            case ((C =< 32) orelse (C >= 127) orelse ((C >= 65) andalso (C =< 90)) orelse (C =:= 58)) of
                true -> nil;
                false -> hdr_name_ok_loop(S, al_wrap((I + 1)), N)
            end
    end.

%% Return t when name is a valid lowercase field name, or a pseudo-header with a valid suffix.
% local
% -spec hdr_name_ok(string()) -> boolean().
hdr_name_ok(Name) ->
    N = al_len(Name),
    case (N =:= 0) of
        true -> nil;
        false -> case (al_at(Name, 0) =:= 58) of
            true -> case (N > 1) of true -> hdr_name_ok_loop(Name, 1, N); false -> nil end;
            false -> hdr_name_ok_loop(Name, 0, N)
        end
    end.

%% Check field-value bytes from i for NUL, CR, or LF.
% local
% -spec hdr_value_ok_loop(string(), integer(), integer()) -> boolean().
hdr_value_ok_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            C = al_at(S, I),
            case ((C =:= 0) orelse (C =:= 10) orelse (C =:= 13)) of
                true -> nil;
                false -> hdr_value_ok_loop(S, al_wrap((I + 1)), N)
            end
    end.

%% Return t for space or horizontal tab.
% local
% -spec hdr_ws_p(integer()) -> boolean().
hdr_ws_p(C) ->
    ((C =:= 32) orelse (C =:= 9)).

%% Return t when a field value has no NUL/CR/LF and no leading or trailing whitespace.
% local
% -spec hdr_value_ok(string()) -> boolean().
hdr_value_ok(V) ->
    N = al_len(V),
    case (N =:= 0) of
        true -> true;
        false ->
            case (not al_truthy(hdr_ws_p(al_at(V, 0)))) of
                true ->
                    case (not al_truthy(hdr_ws_p(al_at(V, al_wrap((N - 1)))))) of
                        true ->
                            hdr_value_ok_loop(V, 0, N);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Return t for connection-specific fields that RFC 9113 Section 8.2.2 forbids in HTTP/2.
% local
% -spec conn_specific_hdr_p(string()) -> boolean().
conn_specific_hdr_p(K) ->
    ((K =:= "connection") orelse
        (K =:= "transfer-encoding") orelse
        (K =:= "keep-alive") orelse
        (K =:= "proxy-connection") orelse
        (K =:= "upgrade")).

%% Parse a 3-digit :status value into 100..599, or -1 when malformed.
% local
% -spec parse_status(string()) -> integer().
parse_status(V) ->
    case (not (al_len(V) =:= 3)) of
        true -> -1;
        false ->
            N = parse_dec(V),
            case ((N >= 100) andalso (N =< 599)) of
                true -> N;
                false -> -1
            end
    end.

%% Separator for a repeated regular field: cookie joins with "; " (RFC 9113 Section 8.2.3), set-cookie
%% joins with LF (never valid inside a value, so the split is lossless), and others join with ", ".
% local
% -spec hdr_join_sep(string()) -> string().
hdr_join_sep(K) ->
    case (K =:= "cookie") of
        true -> "; ";
        false -> case (K =:= "set-cookie") of
            true -> "\n";
            false -> ", "
        end
    end.

%% Record one regular field value, newest first, so repeated fields are joined once (linear time).
% local
% -spec hdr_frag_add(#{string() => list(string())}, string(), string()) -> #{string() => list(string())}.
hdr_frag_add(Frags, K, V) ->
    al_put(Frags, K, al_cons(V, case maps:is_key(K, Frags) of
    true -> maps:get(K, Frags, nil);
    false -> nil
end)).

%% Join each field's collected values once with its separator into the regular header map.
% local
% -spec hdr_join_frags(#{string() => list(string())}, list(string()), #{string() => string()}) -> #{string() => string()}.
hdr_join_frags(Frags, Keys, Hdrs) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Hdrs;
        false ->
            K = al_car(Keys),
            hdr_join_frags(
                Frags,
                al_cdr(Keys),
                al_put(Hdrs, K, string_join(lists:reverse(maps:get(K, Frags, nil)), hdr_join_sep(K)))
            )
    end.

%% Return ph marked malformed with detail.
% local
% -spec ph_fail(h2parsedheaders(), string()) -> h2parsedheaders().
ph_fail(Ph, Detail) ->
    h2parsedheaders_with_err(Ph, Detail).

%% Record one request pseudo-header, rejecting unknown names (mode 0 only).
% local
% -spec ph_set_req_pseudo(h2parsedheaders(), string(), string()) -> h2parsedheaders().
ph_set_req_pseudo(Ph, K, V) ->
    case (K =:= ":method") of
        true -> h2parsedheaders_with_method(Ph, V);
        false -> case (K =:= ":path") of
            true -> h2parsedheaders_with_path(Ph, V);
            false -> case (K =:= ":scheme") of
                true -> h2parsedheaders_with_scheme(Ph, V);
                false -> case (K =:= ":authority") of
                    true -> h2parsedheaders_with_authority(Ph, V);
                    false -> ph_fail(Ph, ("unknown request pseudo-header " ++ K))
                end
            end
        end
    end.

%% Record one content-length field, rejecting malformed or conflicting duplicates.
% local
% -spec ph_add_clen(h2parsedheaders(), string()) -> h2parsedheaders().
ph_add_clen(Ph, V) ->
    N = parse_dec(V),
    Old = h2parsedheaders_clen(Ph),
    case (N < 0) of
        true -> ph_fail(Ph, "invalid content-length");
        false -> case ((Old >= 0) andalso (not (Old =:= N))) of
            true -> ph_fail(Ph, "conflicting content-length");
            false -> case (Old >= 0) of
                true -> Ph;
                false -> h2parsedheaders_with_headers(
                    h2parsedheaders_with_clen(Ph, N),
                    al_put(h2parsedheaders_headers(Ph), "content-length", V)
                )
            end
        end
    end.

%% Validate header pairs in order for mode 0 (request), 1 (response), or 2 (trailers).
% local
% -spec parse_hdr_loop(list({string(), string()}), integer(), boolean(), #{string() => boolean()}, h2parsedheaders(), #{string() => list(string())}) -> h2parsedheaders().
parse_hdr_loop(Pairs, Mode, SeenReg, Seen, Ph, Frags) ->
    case (not (h2parsedheaders_err(Ph) =:= "")) of
        true -> Ph;
        false -> case (Pairs =:= nil orelse Pairs =:= []) of
            true -> finish_parsed_headers(
                h2parsedheaders_with_headers(
                    Ph,
                    hdr_join_frags(Frags, maps:keys(Frags), h2parsedheaders_headers(Ph))
                ),
                Mode,
                Seen
            );
            false -> K = al_car(al_car(Pairs)),
            V = al_cdr(al_car(Pairs)),
            Rest = al_cdr(Pairs),
            case (not al_truthy(hdr_name_ok(K))) of
                true -> ph_fail(Ph, "invalid header field name");
                false -> case (not al_truthy(hdr_value_ok(V))) of
                    true -> ph_fail(Ph, ("invalid header field value for " ++ K));
                    false -> case (al_at(K, 0) =:= 58) of
                        true -> case al_truthy(SeenReg) of
                            true -> ph_fail(Ph, "pseudo-header after regular header");
                            false -> case (Mode =:= 2) of
                                true -> ph_fail(Ph, "pseudo-header in trailers");
                                false -> case maps:is_key(K, Seen) of
                                    true -> ph_fail(Ph, ("duplicate pseudo-header " ++ K));
                                    false -> case (Mode =:= 1) of
                                        true -> case (K =:= ":status") of
                                            true ->
                                                parse_hdr_loop(
                                                    Rest,
                                                    Mode,
                                                    nil,
                                                    al_put(Seen, K, true),
                                                    h2parsedheaders_with_status(Ph, parse_status(V)),
                                                    Frags
                                                );
                                            false -> ph_fail(Ph, ("unknown response pseudo-header " ++ K))
                                        end;
                                        false -> parse_hdr_loop(Rest, Mode, nil, al_put(Seen, K, true), ph_set_req_pseudo(Ph, K, V), Frags)
                                    end
                                end
                            end
                        end;
                        false -> case al_truthy(conn_specific_hdr_p(K)) of
                            true -> ph_fail(Ph, ("connection-specific header " ++ K));
                            false -> case ((K =:= "te") andalso (not (V =:= "trailers"))) of
                                true -> ph_fail(Ph, "TE other than trailers");
                                false -> case (K =:= "content-length") of
                                    true -> parse_hdr_loop(Rest, Mode, true, Seen, ph_add_clen(Ph, V), Frags);
                                    false -> parse_hdr_loop(Rest, Mode, true, Seen, Ph, hdr_frag_add(Frags, K, V))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Apply the required pseudo-header rules once all fields of a block were validated, joining any
%% repeated field exactly once.
% local
% -spec finish_parsed_headers(h2parsedheaders(), integer(), #{string() => boolean()}) -> h2parsedheaders().
finish_parsed_headers(Ph, Mode, Seen) ->
    Method = h2parsedheaders_method(Ph),
    case (Mode =:= 1) of
        true -> case (h2parsedheaders_status(Ph) < 100) of
            true -> ph_fail(Ph, "missing or invalid :status");
            false -> Ph
        end;
        false -> case (Mode =:= 2) of
            true -> Ph;
            false -> case ((not maps:is_key(":method", Seen)) orelse (al_len(Method) =:= 0)) of
                true -> ph_fail(Ph, "missing :method");
                false -> case (Method =:= "CONNECT") of
                    true -> case (maps:is_key(":scheme", Seen) orelse
                        maps:is_key(":path", Seen) orelse
                        (al_len(h2parsedheaders_authority(Ph)) =:= 0)) of
                        true -> ph_fail(Ph, "malformed CONNECT request");
                        false -> Ph
                    end;
                    false -> case ((not maps:is_key(":scheme", Seen)) orelse (not maps:is_key(":path", Seen))) of
                        true -> ph_fail(Ph, "missing :scheme or :path");
                        false -> case ((al_len(h2parsedheaders_path(Ph)) =:= 0) orelse (al_len(h2parsedheaders_scheme(Ph)) =:= 0)) of
                            true -> ph_fail(Ph, "empty :path or :scheme");
                            false -> Ph
                        end
                    end
                end
            end
        end
    end.

%% Validate a decoded header block for mode 0 (request), 1 (response), or 2 (trailers).
% local
% -spec parse_header_block(list({string(), string()}), integer()) -> h2parsedheaders().
parse_header_block(Pairs, Mode) ->
    parse_hdr_loop(Pairs, Mode, nil, #{}, make_h2parsedheaders("", "", "", "", "", -1, #{}, -1), #{}).

%% Split s on LF bytes from i into a reversed list of pieces.
% local
% -spec split_lf_loop(string(), integer(), integer(), integer(), list(string())) -> list(string()).
split_lf_loop(S, I, Start, N, Acc) ->
    case (I >= N) of
        true -> al_cons(al_sub(S, Start, N), Acc);
        false -> case (al_at(S, I) =:= 10) of
            true -> split_lf_loop(S, al_wrap((I + 1)), al_wrap((I + 1)), N, al_cons(al_sub(S, Start, I), Acc));
            false -> split_lf_loop(S, al_wrap((I + 1)), Start, N, Acc)
        end
    end.

%% Append (name . value) pairs for each valid value piece onto acc (reversed order).
% local
% -spec push_hdr_values(string(), list(string()), list({string(), string()})) -> list({string(), string()}).
push_hdr_values(Name, Vals, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> Acc;
        false ->
            push_hdr_values(
                Name,
                al_cdr(Vals),
                case al_truthy(hdr_value_ok(al_car(Vals))) of
                    true -> al_cons(al_cons(Name, al_car(Vals)), Acc);
                    false -> Acc
                end
            )
    end.

%% Convert a regular header map into lowercased HPACK (name . value) pairs: connection-specific,
%% pseudo, and malformed names are dropped, set-cookie is split on LF into separate fields, and
%% values containing NUL/CR/LF are dropped so handlers can never inject header lines.
% local
% -spec map_to_header_pairs(#{string() => string()}, list(string()), list({string(), string()})) -> list({string(), string()}).
map_to_header_pairs(M, Keys, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Keys),
            Kl = string:lowercase(K),
            V = maps:get(K, M, nil),
            case ((not al_truthy(hdr_name_ok(Kl))) orelse
                (al_at(Kl, 0) =:= 58) orelse
                al_truthy(conn_specific_hdr_p(Kl)) orelse
                ((Kl =:= "te") andalso (not (V =:= "trailers")))) of
                true -> map_to_header_pairs(M, al_cdr(Keys), Acc);
                false -> case (Kl =:= "set-cookie") of
                    true -> map_to_header_pairs(
                        M,
                        al_cdr(Keys),
                        push_hdr_values(Kl, lists:reverse(split_lf_loop(V, 0, 0, al_len(V), nil)), Acc)
                    );
                    false -> map_to_header_pairs(M, al_cdr(Keys), push_hdr_values(Kl, [V], Acc))
                end
            end
    end.

%% Emit an HPACK header block split across HEADERS and CONTINUATION frames per peer-max-frame.
% local
% !caps: (!io !actors)
% -spec write_header_block(h2transport(), integer(), string(), integer(), integer(), boolean(), boolean()) -> boolean().
write_header_block(Tr, Sid, Hblock, Off, MaxFrame, EndStream, First) ->
    Hlen = al_len(Hblock),
    Rem = al_wrap((Hlen - Off)),
    Take = fx_min(Rem, MaxFrame),
    IsLast = (al_wrap((Off + Take)) >= Hlen),
    Chunk = al_sub(Hblock, Off, al_wrap((Off + Take))),
    Ftype = case al_truthy(First) of
        true -> 1;
        false -> 9
    end,
    FEs = case (al_truthy(First) andalso al_truthy(EndStream)) of
        true -> 1;
        false -> 0
    end,
    FEh = case al_truthy(IsLast) of
        true -> 4;
        false -> 0
    end,
    Wire = acr_h2_encode_frame(Ftype, (FEs bor FEh), Sid, Chunk),
    case (not al_truthy(transport_write_all(Tr, Wire, 15000))) of
        true -> nil;
        false -> case al_truthy(IsLast) of
            true -> true;
            false -> write_header_block(Tr, Sid, Hblock, al_wrap((Off + Take)), MaxFrame, EndStream, nil)
        end
    end.

%% Remove all pending outbound DATA entries belonging to stream sid.
% local
% -spec drop_pending_stream(list(h2pendingdata()), integer(), list(h2pendingdata())) -> list(h2pendingdata()).
drop_pending_stream(Xs, Sid, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Xs),
            case (h2pendingdata_sid(P) =:= Sid) of
                true -> drop_pending_stream(al_cdr(Xs), Sid, Acc);
                false -> drop_pending_stream(al_cdr(Xs), Sid, al_cons(P, Acc))
            end
    end.

%% Adjust every open per-stream send window by delta when peer SETTINGS_INITIAL_WINDOW_SIZE changes.
% local
% -spec adjust_stream_wins(#{integer() => integer()}, list(integer()), integer()) -> #{integer() => integer()}.
adjust_stream_wins(Swins, Ks, Delta) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Swins;
        false ->
            Sid = al_car(Ks),
            adjust_stream_wins(
                al_put(Swins, Sid, al_wrap((maps:get(Sid, Swins, nil) + Delta))),
                al_cdr(Ks),
                Delta
            )
    end.

%% Return t when any stream send window exceeds the 2^31 - 1 maximum (RFC 9113 Section 6.9.2).
% local
% -spec stream_wins_overflow_p(#{integer() => integer()}, list(integer())) -> boolean().
stream_wins_overflow_p(Swins, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case (maps:get(al_car(Ks), Swins, nil) > 2147483647) of
            true -> true;
            false -> stream_wins_overflow_p(Swins, al_cdr(Ks))
        end
    end.

%% Notify the owning coordinator that the writer finished sending (kind 0) or reset (kind 1) sid.
% local
% !caps: !actors
% -spec writer_notify(h2wstate(), integer(), integer()) -> boolean().
writer_notify(Ws, Sid, Kind) ->
    So = h2wstate_srv_owner(Ws),
    Co = h2wstate_cli_owner(Ws),
    case (not (So =:= nil orelse So =:= [])) of
        true -> (So ! {h2srvwriterev, Sid, Kind});
        false -> nil
    end,
    case (not (Co =:= nil orelse Co =:= [])) of
        true -> (Co ! {h2cliwriterev, Sid, Kind});
        false -> nil
    end,
    true.

%% Tell the owning coordinator that one control reply left the writer, returning its credit.
% local
% !caps: !actors
% -spec writer_ctl_ack(h2wstate()) -> boolean().
writer_ctl_ack(Ws) ->
    So = h2wstate_srv_owner(Ws),
    Co = h2wstate_cli_owner(Ws),
    case (not (So =:= nil orelse So =:= [])) of
        true -> (So ! {h2srvctlack});
        false -> nil
    end,
    case (not (Co =:= nil orelse Co =:= [])) of
        true -> (Co ! {h2clictlack});
        false -> nil
    end,
    true.

%% Close the transport exactly once (waking the reader) and drop all send state.
% local
% !caps: (!io !actors)
% -spec writer_fail(h2wstate()) -> h2wstate().
writer_fail(Ws) ->
    case al_truthy(h2wstate_closed(Ws)) of
        true -> Ws;
        false ->
            transport_close(h2wstate_tr(Ws)),
            make_h2wstate(
                h2wstate_tr(Ws),
                h2wstate_hpack(Ws),
                h2wstate_conn_win(Ws),
                h2wstate_peer_init_win(Ws),
                h2wstate_max_frame(Ws),
                #{},
                nil,
                true,
                h2wstate_srv_owner(Ws),
                h2wstate_cli_owner(Ws)
            )
    end.

%% Write wire bytes unless already closed; a failed write closes the transport via writer-fail.
% local
% !caps: (!io !actors)
% -spec writer_write(h2wstate(), string(), integer()) -> h2wstate().
writer_write(Ws, Wire, Tmo) ->
    case al_truthy(h2wstate_closed(Ws)) of
        true -> Ws;
        false -> case al_truthy(transport_write_all(h2wstate_tr(Ws), Wire, Tmo)) of
            true -> Ws;
            false -> writer_fail(Ws)
        end
    end.

%% Forget stream sid: drop its send window (so late responses are discarded) and pending DATA.
% local
% -spec writer_drop_stream(h2wstate(), integer()) -> h2wstate().
writer_drop_stream(Ws, Sid) ->
    h2wstate_with_pending(
        h2wstate_with_swins(Ws, maps:remove(Sid, h2wstate_swins(Ws))),
        drop_pending_stream(h2wstate_pending(Ws), Sid, nil)
    ).

%% Run one round-robin pass over pending DATA, sending up to one frame per unblocked open stream.
% local
% !caps: (!io !actors)
% -spec drain_pending_pass(h2wstate(), list(h2pendingdata()), list(h2pendingdata()), boolean()) -> drainpassres().
drain_pending_pass(Ws, Items, Kept, Progressed) ->
    case al_truthy(h2wstate_closed(Ws)) of
        true -> make_drainpassres(Ws, nil);
        false -> case (Items =:= nil orelse Items =:= []) of
            true -> make_drainpassres(h2wstate_with_pending(Ws, lists:reverse(Kept)), Progressed);
            false -> Item = al_car(Items),
            Sid = h2pendingdata_sid(Item),
            Swins = h2wstate_swins(Ws),
            case (not maps:is_key(Sid, Swins)) of
                true -> drain_pending_pass(Ws, al_cdr(Items), Kept, Progressed);
                false ->
                    Data = h2pendingdata_data(Item),
                    Off = h2pendingdata_off(Item),
                    Es = h2pendingdata_end_stream(Item),
                    Rem = al_wrap((al_len(Data) - Off)),
                    Swin = maps:get(Sid, Swins, nil),
                    Cwin = h2wstate_conn_win(Ws),
                    Avail = fx_min(fx_min(Cwin, Swin), fx_min(h2wstate_max_frame(Ws), Rem)),
                    case (Avail =< 0) of
                        true -> drain_pending_pass(Ws, al_cdr(Items), al_cons(Item, Kept), Progressed);
                        false ->
                            Noff = al_wrap((Off + Avail)),
                            Done = (Noff >= al_len(Data)),
                            Fin = case al_truthy(Done) of true -> Es; false -> nil end,
                            Wire = acr_h2_encode_frame(
                                0,
                                case al_truthy(Fin) of
                                    true -> 1;
                                    false -> 0
                                end,
                                Sid,
                                al_sub(Data, Off, Noff)
                            ),
                            Ws1 = writer_write(Ws, Wire, 15000),
                            case al_truthy(h2wstate_closed(Ws1)) of
                                true -> make_drainpassres(Ws1, nil);
                                false ->
                                    Ws2 = h2wstate_with_conn_win(Ws1, al_wrap((Cwin - Avail))),
                                    Ws3 = h2wstate_with_swins(
                                        Ws2,
                                        case al_truthy(Fin) of
                                            true -> maps:remove(Sid, Swins);
                                            false -> al_put(Swins, Sid, al_wrap((Swin - Avail)))
                                        end
                                    ),
                                    Kept1 = case al_truthy(Done) of
                                        true -> Kept;
                                        false -> al_cons(make_h2pendingdata(Sid, Data, Noff, Es), Kept)
                                    end,
                                    case al_truthy(Fin) of
                                        true -> writer_notify(Ws3, Sid, 0);
                                        false -> nil
                                    end,
                                    drain_pending_pass(Ws3, al_cdr(Items), Kept1, true)
                            end
                    end
            end
        end
    end.

%% Repeatedly drain pending outbound DATA until all is sent or flow-control windows block.
% local
% !caps: (!io !actors)
% -spec drain_pending_all(h2wstate()) -> h2wstate().
drain_pending_all(Ws) ->
    case (al_truthy(h2wstate_closed(Ws)) orelse
        al_null(h2wstate_pending(Ws)) orelse
        (h2wstate_conn_win(Ws) =< 0)) of
        true -> Ws;
        false ->
            R = drain_pending_pass(Ws, h2wstate_pending(Ws), nil, nil),
            case al_truthy(drainpassres_progressed(R)) of
                true -> drain_pending_all(drainpassres_ws(R));
                false -> drainpassres_ws(R)
            end
    end.

%% HPACK-encode and emit a header block for sid; an empty body ends the stream, otherwise the body
%% is queued behind the stream's existing send window (kept from pre-response WINDOW_UPDATEs).
% local
% !caps: (!io !actors)
% -spec writer_send_headers(h2wstate(), integer(), list({string(), string()}), #{string() => string()}, string()) -> h2wstate().
writer_send_headers(Ws, Sid, Pseudo, Headers, Body) ->
    Reg = map_to_header_pairs(Headers, maps:keys(Headers), nil),
    Enc = acr_h2_hpack_encode(h2wstate_hpack(Ws), (Pseudo ++ Reg), true),
    Ws1 = h2wstate_with_hpack(Ws, al_cdr(Enc)),
    NoBody = (al_len(Body) =:= 0),
    Ok = write_header_block(h2wstate_tr(Ws1), Sid, al_car(Enc), 0, h2wstate_max_frame(Ws1), NoBody, true),
    case (not al_truthy(Ok)) of
        true -> writer_fail(Ws1);
        false -> case al_truthy(NoBody) of
            true -> writer_notify(Ws1, Sid, 0),
            h2wstate_with_swins(Ws1, maps:remove(Sid, h2wstate_swins(Ws1)));
            false -> Sw = h2wstate_swins(Ws1),
            Sw1 = case maps:is_key(Sid, Sw) of
                true -> Sw;
                false -> al_put(Sw, Sid, h2wstate_peer_init_win(Ws1))
            end,
            Pend = (h2wstate_pending(Ws1) ++ [make_h2pendingdata(Sid, Body, 0, true)]),
            drain_pending_all(h2wstate_with_pending(h2wstate_with_swins(Ws1, Sw1), Pend))
        end
    end.

%% Apply a peer WINDOW_UPDATE: connection overflow is a GOAWAY, stream overflow resets only that
%% stream (notifying the coordinator), and updates for streams the writer no longer tracks are ignored.
% local
% !caps: (!io !actors)
% -spec writer_window_update(h2wstate(), integer(), integer()) -> h2wstate().
writer_window_update(Ws, Sid, Inc) ->
    Swins = h2wstate_swins(Ws),
    case al_truthy(h2wstate_closed(Ws)) of
        true -> Ws;
        false -> case (Sid =:= 0) of
            true -> Nw = al_wrap((h2wstate_conn_win(Ws) + Inc)),
            case (Nw > 2147483647) of
                true -> writer_fail(writer_write(Ws, acr_h2_frame_goaway(0, 3, "connection window overflow"), 5000));
                false -> drain_pending_all(h2wstate_with_conn_win(Ws, Nw))
            end;
            false -> case (not maps:is_key(Sid, Swins)) of
                true -> Ws;
                false -> Nw_1 = al_wrap((maps:get(Sid, Swins, nil) + Inc)),
                case (Nw_1 > 2147483647) of
                    true ->
                        Ws1 = writer_drop_stream(writer_write(Ws, acr_h2_frame_rst_stream(Sid, 3), 5000), Sid),
                        writer_notify(Ws1, Sid, 1),
                        Ws1;
                    false -> drain_pending_all(h2wstate_with_swins(Ws, al_put(Swins, Sid, Nw_1)))
                end
            end
        end
    end.

%% Apply peer SETTINGS to the writer, failing closed with GOAWAY(FLOW_CONTROL_ERROR) when the
%% INITIAL_WINDOW_SIZE delta pushes any open stream window above 2^31 - 1.
% local
% !caps: (!io !actors)
% -spec writer_peer_settings(h2wstate(), integer(), integer(), integer()) -> h2wstate().
writer_peer_settings(Ws, Mf, Iw, Ht) ->
    case al_truthy(h2wstate_closed(Ws)) of
        true -> Ws;
        false ->
            Delta = al_wrap((Iw - h2wstate_peer_init_win(Ws))),
            Sw0 = h2wstate_swins(Ws),
            Sw1 = case (Delta =:= 0) of
                true -> Sw0;
                false -> adjust_stream_wins(Sw0, maps:keys(Sw0), Delta)
            end,
            Ws1 = make_h2wstate(
                h2wstate_tr(Ws),
                acr_h2_hpack_set_proto_max(h2wstate_hpack(Ws), Ht),
                h2wstate_conn_win(Ws),
                Iw,
                Mf,
                Sw1,
                h2wstate_pending(Ws),
                nil,
                h2wstate_srv_owner(Ws),
                h2wstate_cli_owner(Ws)
            ),
            case al_truthy(stream_wins_overflow_p(Sw1, maps:keys(Sw1))) of
                true -> writer_fail(writer_write(Ws1, acr_h2_frame_goaway(0, 3, "initial window size overflow"), 5000));
                false -> drain_pending_all(Ws1)
            end
    end.

%% Reply to an optional shutdown waiter.
% local
% !caps: !actors
% -spec writer_ack(pid() | nil) -> boolean().
writer_ack(ReplyTo) ->
    case (not (ReplyTo =:= nil orelse ReplyTo =:= [])) of
        true -> (ReplyTo ! {h2wdone, self()});
        false -> nil
    end,
    true.

%% Dedicated per-connection writer actor owning HPACK encoder, wire writes, and send flow control;
%% any write failure closes the transport exactly once so descriptors never leak.
% local
% !caps: (!io !actors)
% -spec h2_writer_loop(h2wstate()) -> atom().
h2_writer_loop(Ws) ->
    receive
        {h2wsendraw, Wire} -> h2_writer_loop(writer_write(Ws, Wire, 15000));
        {h2wsendctl, Wire_1} -> Ws1 = writer_write(Ws, Wire_1, 15000),
        writer_ctl_ack(Ws1),
        h2_writer_loop(Ws1);
        {h2wopenstream, Sid} -> case al_truthy(h2wstate_closed(Ws)) of
            true -> h2_writer_loop(Ws);
            false -> h2_writer_loop(h2wstate_with_swins(Ws, al_put(h2wstate_swins(Ws), Sid, h2wstate_peer_init_win(Ws))))
        end;
        {h2wsendreq, Sid_1, Method, Path, Scheme, Authority, Headers, Body} -> case al_truthy(h2wstate_closed(Ws)) of
            true -> h2_writer_loop(Ws);
            false ->
                h2_writer_loop(
                    writer_send_headers(
                        Ws,
                        Sid_1,
                        case (Method =:= "CONNECT") of
                            true -> [al_cons(":method", Method), al_cons(":authority", Authority)];
                            false ->
                                [
                                    al_cons(":method", Method),
                                    al_cons(":scheme", Scheme),
                                    al_cons(":authority", Authority),
                                    al_cons(":path", Path)
                                ]
                        end,
                        Headers,
                        Body
                    )
                )
        end;
        {h2wsendresp, Sid_2, Status, Headers_1, Body_1} -> case (al_truthy(h2wstate_closed(Ws)) orelse (not maps:is_key(Sid_2, h2wstate_swins(Ws)))) of
            true -> h2_writer_loop(Ws);
            false ->
                St = case ((Status >= 200) andalso (Status =< 599)) of
                    true -> Status;
                    false -> 500
                end,
                h2_writer_loop(writer_send_headers(Ws, Sid_2, [al_cons(":status", al_str(St))], Headers_1, Body_1))
        end;
        {h2wwindowupdate, Sid_3, Inc} -> h2_writer_loop(writer_window_update(Ws, Sid_3, Inc));
        {h2wpeersettings, NewMaxFrame, NewInitWin, NewHdrTbl} -> h2_writer_loop(writer_peer_settings(Ws, NewMaxFrame, NewInitWin, NewHdrTbl));
        {h2wcancelstream, Sid_4} -> h2_writer_loop(writer_drop_stream(Ws, Sid_4));
        {h2wcancelandreset, Sid_5, ErrCode} -> h2_writer_loop(writer_drop_stream(writer_write(Ws, acr_h2_frame_rst_stream(Sid_5, ErrCode), 5000), Sid_5));
        {h2wresetifopen, Sid_6, ErrCode_1} -> case maps:is_key(Sid_6, h2wstate_swins(Ws)) of
            true -> h2_writer_loop(writer_drop_stream(writer_write(Ws, acr_h2_frame_rst_stream(Sid_6, ErrCode_1), 5000), Sid_6));
            false -> h2_writer_loop(Ws)
        end;
        {h2wgoaway, LastSid, ErrCode_2, Debug} -> h2_writer_loop(writer_write(Ws, acr_h2_frame_goaway(LastSid, ErrCode_2, Debug), 3000));
        {h2wgoawayandclose, LastSid_1, ErrCode_3, Debug_1, ReplyTo} -> Ws1_1 = writer_write(Ws, acr_h2_frame_goaway(LastSid_1, ErrCode_3, Debug_1), 3000),
        writer_fail(Ws1_1),
        writer_ack(ReplyTo),
        closed;
        {h2wstop, ReplyTo_1} -> writer_fail(Ws),
        writer_ack(ReplyTo_1),
        stopped
    end.

%% Read one full validated RFC 9113 frame from tr + buf into a ReadFrameRes record.
% local
% !caps: (!io !actors)
% -spec read_frame_from_transport(h2transport(), string(), integer()) -> readframeres().
read_frame_from_transport(Tr, Buf, MaxFrame) ->
    case transport_read_exact(Tr, Buf, 9, -1) of
        {h2exacteof} -> make_readframeres(eof, nil, 0, "", "");
        {h2exactok, Hdr9, Buf1} -> Plen = read_u24_be(Hdr9, 0),
        Ftype = al_at(Hdr9, 3),
        Flags = al_at(Hdr9, 4),
        Sid = read_u31_be(Hdr9, 5),
        case (Plen > MaxFrame) of
            true -> make_readframeres(err, nil, 6, "frame exceeds SETTINGS_MAX_FRAME_SIZE", "");
            false ->
                case transport_read_exact(Tr, Buf1, Plen, -1) of
                    {h2exacteof} -> make_readframeres(eof, nil, 0, "", "");
                    {h2exactok, Payload, Buf2} -> Frame = make_h2frame(Ftype, Flags, Sid, Payload),
                    Verr = validate_h2_frame(Frame),
                    case (Verr =:= nil orelse Verr =:= []) of
                        true -> make_readframeres(ok, Frame, 0, "", Buf2);
                        false -> make_readframeres(err, nil, al_car(Verr), al_cdr(Verr), "")
                    end;
                    _ -> nil
                end
        end;
        _ -> nil
    end.

%% Block until the coordinator grants more read credit, returning -1 once it tells this reader to
%% stop. Every coordinator exit path sends that stop, so a parked reader never outlives its
%% connection; the timeout is only a last resort for a coordinator that died without one.
% local
% !caps: !actors
% -spec reader_await_credit(integer()) -> integer().
reader_await_credit(Credits) ->
    case (Credits > 0) of
        true -> Credits;
        false ->
            receive
                {h2rdcredit, N} -> al_wrap((Credits + N));
                {h2rdstop} -> -1
            after 30000 ->
                1
            end
    end.

%% Reader actor for a client connection: pushes decoded frames to the client coordinator, never more
%% than acr-h2-reader-window ahead of it.
% local
% !caps: (!io !actors)
% -spec h2_cli_reader_loop(h2transport(), string(), integer(), pid(), integer()) -> atom().
h2_cli_reader_loop(Tr, Buf, MaxFrame, Coord, Credits) ->
    Cr = reader_await_credit(Credits),
    case (Cr < 0) of
        true -> stopped;
        false ->
            R = read_frame_from_transport(Tr, Buf, MaxFrame),
            Tag = readframeres_tag(R),
            Mframe = readframeres_frame(R),
            case ((Tag =:= ok) andalso (not (Mframe =:= nil orelse Mframe =:= []))) of
                true -> (Coord ! {h2cliinframe, Mframe}),
                h2_cli_reader_loop(Tr, readframeres_rest(R), MaxFrame, Coord, al_wrap((Cr - 1)));
                false -> case (Tag =:= err) of
                    true -> (Coord ! {h2cliinerr, readframeres_err_code(R), readframeres_err_detail(R)}),
                    err;
                    false -> (Coord ! {h2cliineof}),
                    eof
                end
            end
    end.

%% Reader actor for a server connection: pushes decoded frames to the server coordinator, never more
%% than acr-h2-reader-window ahead of it.
% local
% !caps: (!io !actors)
% -spec h2_srv_reader_loop(h2transport(), string(), integer(), pid(), integer()) -> atom().
h2_srv_reader_loop(Tr, Buf, MaxFrame, Coord, Credits) ->
    Cr = reader_await_credit(Credits),
    case (Cr < 0) of
        true -> stopped;
        false ->
            R = read_frame_from_transport(Tr, Buf, MaxFrame),
            Tag = readframeres_tag(R),
            Mframe = readframeres_frame(R),
            case ((Tag =:= ok) andalso (not (Mframe =:= nil orelse Mframe =:= []))) of
                true -> (Coord ! {h2srvinframe, Mframe}),
                h2_srv_reader_loop(Tr, readframeres_rest(R), MaxFrame, Coord, al_wrap((Cr - 1)));
                false -> case (Tag =:= err) of
                    true -> (Coord ! {h2srvinerr, readframeres_err_code(R), readframeres_err_detail(R)}),
                    err;
                    false -> (Coord ! {h2srvineof}),
                    eof
                end
            end
    end.

%% Sum the byte lengths of a list of header block fragments.
% local
% -spec chunks_total_len(list(string()), integer()) -> integer().
chunks_total_len(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> chunks_total_len(al_cdr(Xs), al_wrap((Acc + al_len(al_car(Xs)))))
    end.

%% Return t when an accumulating HEADERS+CONTINUATION block exceeds 64 frames or 256 KiB, the
%% bound that stops CONTINUATION floods from growing memory without limit.
% local
% -spec header_block_too_big(list(string())) -> boolean().
header_block_too_big(Chunks) ->
    ((al_len(Chunks) > 64) orelse (chunks_total_len(Chunks, 0) > 262144)).

%% Set bit in the active-stream bit set for sid.
% local
% -spec active_set(#{integer() => integer()}, integer(), integer()) -> #{integer() => integer()}.
active_set(Act, Sid, Bit) ->
    al_put(Act, Sid, (al_map_get_or(Act, Sid, 0) bor Bit)).

%% Clear bit for sid, dropping the entry once neither the stream nor its handler is live.
% local
% -spec active_clear(#{integer() => integer()}, integer(), integer()) -> #{integer() => integer()}.
active_clear(Act, Sid, Bit) ->
    case (not maps:is_key(Sid, Act)) of
        true -> Act;
        false ->
            Nv = (maps:get(Sid, Act, nil) band al_wrap((3 - Bit))),
            case (Nv =:= 0) of
                true -> maps:remove(Sid, Act);
                false -> al_put(Act, Sid, Nv)
            end
    end.

%% Return t when sid names a stream the client has not opened yet (or an even server-push ID).
% local
% -spec srv_idle_p(h2srvstate(), integer()) -> boolean().
srv_idle_p(Ss, Sid) ->
    (((Sid band 1) =:= 0) orelse (Sid > h2srvstate_last_sid(Ss))).

%% Tell this connection's reader to exit, so a reader parked on credit never outlives its
%% coordinator. Harmless when the reader already exited: a send to a dead actor is dropped.
% local
% !caps: !actors
% -spec srv_wake_reader(h2srvstate()) -> boolean().
srv_wake_reader(Ss) ->
    (h2srvstate_reader(Ss) ! {h2rdstop}),
    true.

%% Send a connection error GOAWAY and end the coordinator (nil result).
% local
% !caps: !actors
% -spec srv_goaway(h2srvstate(), integer(), string()) -> h2srvstate() | nil.
srv_goaway(Ss, Code, Detail) ->
    (h2srvstate_writer(Ss) ! {h2wgoawayandclose, h2srvstate_last_sid(Ss), Code, Detail, nil}),
    srv_wake_reader(Ss),
    nil.

%% Drop stream sid's receive state, returning its buffered request-body bytes to the connection budget.
% local
% -spec srv_drop_stream(h2srvstate(), integer()) -> h2srvstate().
srv_drop_stream(Ss, Sid) ->
    Streams = h2srvstate_streams(Ss),
    case (not maps:is_key(Sid, Streams)) of
        true -> Ss;
        false ->
            h2srvstate_with_streams(
                h2srvstate_with_buffered(
                    Ss,
                    fx_max(0, al_wrap((h2srvstate_buffered(Ss) - h2srvstream_recv_bytes(maps:get(Sid, Streams, nil)))))
                ),
                maps:remove(Sid, Streams)
            )
    end.

%% Discard incoming frames, keeping the reader credited, until deadline-ns. A socket closed while the
%% peer still has frames in flight is reset, which would discard the GOAWAY the peer must read, so a
%% flooding peer is drained briefly (and its frames thrown away) before the connection goes down.
% local
% !caps: (!io !actors)
% -spec srv_linger_drain(h2srvstate(), integer()) -> boolean().
srv_linger_drain(Ss, DeadlineNs) ->
    Rem = al_wrap(al_div(al_wrap((DeadlineNs - sys_time_ns())), 1000000)),
    case (Rem =< 0) of
        true -> true;
        false ->
            receive
                {h2srvinframe, _F} -> (h2srvstate_reader(Ss) ! {h2rdcredit, 1}),
                srv_linger_drain(Ss, DeadlineNs);
                {h2srvineof} -> true;
                {h2srvinerr, _Code, _Detail} -> true
            after Rem ->
                true
            end
    end.

%% Answer an excessive-load peer with GOAWAY ENHANCE_YOUR_CALM, let it drain for a grace period so it
%% actually receives that frame, then close. Ends the coordinator (nil result).
% local
% !caps: (!io !actors)
% -spec srv_goaway_calm(h2srvstate(), string()) -> h2srvstate() | nil.
srv_goaway_calm(Ss, Detail) ->
    (h2srvstate_writer(Ss) ! {h2wgoaway, h2srvstate_last_sid(Ss), 11, Detail}),
    srv_linger_drain(Ss, al_wrap((sys_time_ns() + 300000000))),
    (h2srvstate_writer(Ss) ! {h2wstop, nil}),
    srv_wake_reader(Ss),
    nil.

%% Reserve credit for one control reply (PING ACK / SETTINGS ACK): past acr-h2-max-pending-ctl
%% replies the writer has not flushed, or acr-h2-max-ctl-frames control frames on this connection,
%% the peer is generating excessive load, so answer GOAWAY ENHANCE_YOUR_CALM (0x0b) and end the
%% connection instead of queueing replies without bound.
% local
% !caps: (!io !actors)
% -spec srv_ctl_reserve(h2srvstate()) -> h2srvstate() | nil.
srv_ctl_reserve(Ss) ->
    Nrecv = al_wrap((h2srvstate_ctl_recv(Ss) + 1)),
    case ((h2srvstate_ctl_pending(Ss) >= acr_h2_max_pending_ctl()) orelse
        (Nrecv > acr_h2_max_ctl_frames())) of
        true -> srv_goaway_calm(Ss, "control frame flood");
        false ->
            h2srvstate_with_ctl_recv(
                h2srvstate_with_ctl_pending(Ss, al_wrap((h2srvstate_ctl_pending(Ss) + 1))),
                Nrecv
            )
    end.

%% Queue one reserved control reply for the writer.
% local
% !caps: !actors
% -spec srv_ctl_emit(h2srvstate(), string()) -> h2srvstate().
srv_ctl_emit(Ss, Wire) ->
    (h2srvstate_writer(Ss) ! {h2wsendctl, Wire}),
    Ss.

%% Reserve credit for one control reply and queue it.
% local
% !caps: (!io !actors)
% -spec srv_send_ctl(h2srvstate(), string()) -> h2srvstate() | nil.
srv_send_ctl(Ss, Wire) ->
    Res = srv_ctl_reserve(Ss),
    case (Res =:= nil orelse Res =:= []) of
        true -> nil;
        false -> srv_ctl_emit(Res, Wire)
    end.

%% Count one consumed frame and refill the reader's credit window in batches, bounding how far the
%% reader may run ahead of this coordinator.
% local
% !caps: !actors
% -spec srv_grant_credit(h2srvstate()) -> h2srvstate().
srv_grant_credit(Ss) ->
    N = al_wrap((h2srvstate_rd_consumed(Ss) + 1)),
    case (N < reader_refill()) of
        true -> h2srvstate_with_rd_consumed(Ss, N);
        false ->
            (h2srvstate_reader(Ss) ! {h2rdcredit, N}),
            h2srvstate_with_rd_consumed(Ss, 0)
    end.

%% Reset stream sid with err-code and drop its receive state and open bit.
% local
% !caps: !actors
% -spec srv_reset_stream(h2srvstate(), integer(), integer()) -> h2srvstate().
srv_reset_stream(Ss, Sid, ErrCode) ->
    (h2srvstate_writer(Ss) ! {h2wcancelandreset, Sid, ErrCode}),
    h2srvstate_with_active(srv_drop_stream(Ss, Sid), active_clear(h2srvstate_active(Ss), Sid, 1)).

%% Spawn a watched green actor running handler on req; the watcher resets the stream if the handler
%% crashes and always reports H2SrvHandlerDone so concurrency slots are released exactly when it ends.
% local
% !caps: (!io !actors !e)
% -spec spawn_srv_handler(integer(), h2reqmap(), fun((h2reqmap()) -> h2respmap()), pid(), pid()) -> boolean().
spawn_srv_handler(Sid, Req, Handler, Writer, Coord) ->
    spawn(fun() -> al_apply(fun() -> Wme = self(),
    Hp = spawn(fun() -> al_apply(fun() -> Resp = Handler(Req),
    Status = acr_h2_resp_status(Resp),
    Hdrs = acr_h2_resp_headers(Resp),
    Body = acr_h2_resp_body(Resp),
    (Writer ! {h2wsendresp, Sid, Status, Hdrs, Body}),
    (Wme ! {h2handlerfin}),
    done end, nil) end),
    erlang:monitor(process, Hp),
    receive
        {h2handlerfin} -> nil;
        [down, P, _] when (P =:= Hp) -> (Writer ! {h2wresetifopen, Sid, 2})
    end,
    (Coord ! {h2srvhandlerdone, Sid}),
    watched end, nil) end),
    true.

%% Dispatch a complete request on sid to a watched handler and mark the handler live.
% local
% !caps: (!io !actors !e)
% -spec srv_dispatch(h2srvstate(), integer(), string(), string(), string(), string(), #{string() => string()}, #{string() => string()}, string(), fun((h2reqmap()) -> h2respmap())) -> h2srvstate().
srv_dispatch(Ss, Sid, Method, Path, Scheme, Authority, Headers, Trailers, Body, Handler) ->
    Req = make_req_map(Method, Path, Scheme, Authority, Headers, Trailers, Body),
    spawn_srv_handler(Sid, Req, Handler, h2srvstate_writer(Ss), self()),
    h2srvstate_with_active(srv_drop_stream(Ss, Sid), active_set(h2srvstate_active(Ss), Sid, 2)).

%% Apply a writer lifecycle event: the stream is no longer open (kind 1 also drops receive state).
% local
% !caps: !actors
% -spec srv_apply_writer_ev(h2srvstate(), integer(), integer()) -> h2srvstate().
srv_apply_writer_ev(Ss, Sid, Kind) ->
    Ss1 = h2srvstate_with_active(Ss, active_clear(h2srvstate_active(Ss), Sid, 1)),
    case (Kind =:= 1) of
        true -> srv_drop_stream(Ss1, Sid);
        false -> Ss1
    end.

%% At the concurrency limit, absorb already-sent writer/handler completion events for up to ms so
%% a stream whose END_STREAM was just written is not miscounted (the peer may legally reuse its slot).
% local
% !caps: !actors
% -spec srv_await_slot(h2srvstate(), integer()) -> h2srvstate().
srv_await_slot(Ss, Ms) ->
    case ((al_len(h2srvstate_active(Ss)) < h2srvstate_max_streams(Ss)) orelse (Ms =< 0)) of
        true -> Ss;
        false ->
            receive
                {h2srvwriterev, Sid, Kind} -> srv_await_slot(srv_apply_writer_ev(Ss, Sid, Kind), Ms);
                {h2srvhandlerdone, Sid_1} -> srv_await_slot(h2srvstate_with_active(Ss, active_clear(h2srvstate_active(Ss), Sid_1, 2)), Ms)
            after Ms ->
                Ss
            end
    end.

%% Open a new client stream: refuse past max-streams (counting reset streams whose handlers still
%% run), reject malformed headers, and dispatch at once when the request carries no body.
% local
% !caps: (!io !actors !e)
% -spec srv_on_new_stream(h2srvstate(), integer(), list({string(), string()}), boolean(), fun((h2reqmap()) -> h2respmap())) -> h2srvstate().
srv_on_new_stream(Ss, Sid, Pairs, Es, Handler) ->
    Ss_1 = srv_await_slot(Ss, 100),
    Ph = parse_header_block(Pairs, 0),
    Writer = h2srvstate_writer(Ss_1),
    case (al_len(h2srvstate_active(Ss_1)) >= h2srvstate_max_streams(Ss_1)) of
        true -> (Writer ! {h2wcancelandreset, Sid, 7}),
        Ss_1;
        false -> case (not (h2parsedheaders_err(Ph) =:= "")) of
            true -> (Writer ! {h2wcancelandreset, Sid, 1}),
            Ss_1;
            false -> case (h2parsedheaders_clen(Ph) > h2srvstate_max_body(Ss_1)) of
                true -> (Writer ! {h2wcancelandreset, Sid, 8}),
                Ss_1;
                false -> (Writer ! {h2wopenstream, Sid}),
                Ss1 = h2srvstate_with_active(Ss_1, active_set(h2srvstate_active(Ss_1), Sid, 1)),
                case (al_truthy(Es) andalso (h2parsedheaders_clen(Ph) > 0)) of
                    true -> srv_reset_stream(Ss1, Sid, 1);
                    false -> case al_truthy(Es) of
                        true -> srv_dispatch(
                            Ss1,
                            Sid,
                            h2parsedheaders_method(Ph),
                            h2parsedheaders_path(Ph),
                            h2parsedheaders_scheme(Ph),
                            h2parsedheaders_authority(Ph),
                            h2parsedheaders_headers(Ph),
                            #{},
                            "",
                            Handler
                        );
                        false -> h2srvstate_with_streams(
                            Ss1,
                            al_put(h2srvstate_streams(Ss1), Sid, make_h2srvstream(
                                h2parsedheaders_method(Ph),
                                h2parsedheaders_path(Ph),
                                h2parsedheaders_scheme(Ph),
                                h2parsedheaders_authority(Ph),
                                h2parsedheaders_headers(Ph),
                                nil,
                                0,
                                h2parsedheaders_clen(Ph),
                                65535,
                                0
                            ))
                        )
                    end
                end
            end
        end
    end.

%% Handle trailing HEADERS on an open server stream: it must carry END_STREAM, hold no
%% pseudo-headers, and satisfy content-length; trailers are delivered apart from the headers.
% local
% !caps: (!io !actors !e)
% -spec srv_on_trailers(h2srvstate(), integer(), list({string(), string()}), boolean(), fun((h2reqmap()) -> h2respmap())) -> h2srvstate().
srv_on_trailers(Ss, Sid, Pairs, Es, Handler) ->
    St = maps:get(Sid, h2srvstate_streams(Ss), nil),
    Ph = parse_header_block(Pairs, 2),
    case ((not al_truthy(Es)) orelse (not (h2parsedheaders_err(Ph) =:= ""))) of
        true -> srv_reset_stream(Ss, Sid, 1);
        false -> case ((h2srvstream_clen(St) >= 0) andalso
            (not (h2srvstream_clen(St) =:= h2srvstream_recv_bytes(St)))) of
            true -> srv_reset_stream(Ss, Sid, 1);
            false -> srv_dispatch(
                Ss,
                Sid,
                h2srvstream_method(St),
                h2srvstream_path(St),
                h2srvstream_scheme(St),
                h2srvstream_authority(St),
                h2srvstream_headers(St),
                h2parsedheaders_headers(Ph),
                bytes_concat(lists:reverse(h2srvstream_body_chunks(St))),
                Handler
            )
        end
    end.

%% Decode a complete server header block (keeping HPACK state in sync even for refused streams).
% local
% !caps: (!io !actors !e)
% -spec srv_finish_headers(h2srvstate(), integer(), string(), boolean(), fun((h2reqmap()) -> h2respmap())) -> h2srvstate() | nil.
srv_finish_headers(Ss, Sid, Hblock, Es, Handler) ->
    case acr_h2_hpack_decode(h2srvstate_hpack(Ss), Hblock) of
        {hpackerr, Detail} -> srv_goaway(Ss, 9, Detail);
        {hpackok, Pairs, Hpack1} -> Ss1 = h2srvstate_with_hpack(Ss, Hpack1),
        case maps:is_key(Sid, h2srvstate_streams(Ss1)) of
            true -> srv_on_trailers(Ss1, Sid, Pairs, Es, Handler);
            false -> srv_on_new_stream(Ss1, Sid, Pairs, Es, Handler)
        end;
        _ -> nil
    end.

%% Clear any pending CONTINUATION accumulation.
% local
% -spec srv_clear_cont(h2srvstate()) -> h2srvstate().
srv_clear_cont(Ss) ->
    h2srvstate_with_cont_es(h2srvstate_with_cont_chunks(h2srvstate_with_cont_sid(Ss, 0), nil), nil).

%% Handle a CONTINUATION frame while a header block is open on cont-sid.
% local
% !caps: (!io !actors !e)
% -spec srv_on_continuation(h2srvstate(), h2frame(), fun((h2reqmap()) -> h2respmap())) -> h2srvstate() | nil.
srv_on_continuation(Ss, Frame, Handler) ->
    ContSid = h2srvstate_cont_sid(Ss),
    case ((not (h2frame_ftype(Frame) =:= 9)) orelse (not (h2frame_stream_id(Frame) =:= ContSid))) of
        true -> srv_goaway(Ss, 1, "expected CONTINUATION frame");
        false ->
            Chunks1 = al_cons(h2frame_payload(Frame), h2srvstate_cont_chunks(Ss)),
            Eh = (not ((h2frame_flags(Frame) band 4) =:= 0)),
            case al_truthy(header_block_too_big(Chunks1)) of
                true -> srv_goaway(Ss, 11, "header block too large");
                false -> case (not al_truthy(Eh)) of
                    true -> h2srvstate_with_cont_chunks(Ss, Chunks1);
                    false -> srv_finish_headers(
                        srv_clear_cont(Ss),
                        ContSid,
                        bytes_concat(lists:reverse(Chunks1)),
                        h2srvstate_cont_es(Ss),
                        Handler
                    )
                end
            end
    end.

%% Handle a HEADERS frame: open a new stream (odd, increasing ID) or deliver trailers.
% local
% !caps: (!io !actors !e)
% -spec srv_on_headers(h2srvstate(), h2frame(), fun((h2reqmap()) -> h2respmap())) -> h2srvstate() | nil.
srv_on_headers(Ss, Frame, Handler) ->
    Sid = h2frame_stream_id(Frame),
    Flags = h2frame_flags(Frame),
    case ((not maps:is_key(Sid, h2srvstate_streams(Ss))) andalso
        (((Sid band 1) =:= 0) orelse (Sid =< h2srvstate_last_sid(Ss)))) of
        true -> srv_goaway(Ss, 1, "invalid client stream ID");
        false ->
            Frag = strip_headers_envelope(Flags, h2frame_payload(Frame)),
            Es = (not ((Flags band 1) =:= 0)),
            Eh = (not ((Flags band 4) =:= 0)),
            Ss1 = h2srvstate_with_last_sid(Ss, fx_max(Sid, h2srvstate_last_sid(Ss))),
            case (not al_truthy(Eh)) of
                true -> h2srvstate_with_cont_es(h2srvstate_with_cont_chunks(h2srvstate_with_cont_sid(Ss1, Sid), [Frag]), Es);
                false -> srv_finish_headers(Ss1, Sid, Frag, Es, Handler)
            end
    end.

%% Handle a DATA frame: connection flow control, idle/closed checks, stream window, max-body,
%% content-length enforcement, the per-connection buffered-body budget, and dispatch on END_STREAM.
% local
% !caps: (!io !actors !e)
% -spec srv_on_data(h2srvstate(), h2frame(), fun((h2reqmap()) -> h2respmap())) -> h2srvstate() | nil.
srv_on_data(Ss, Frame, Handler) ->
    Sid = h2frame_stream_id(Frame),
    Flags = h2frame_flags(Frame),
    Payload = h2frame_payload(Frame),
    Flen = al_len(Payload),
    Writer = h2srvstate_writer(Ss),
    ConnWin = h2srvstate_conn_win(Ss),
    case (Flen > ConnWin) of
        true -> srv_goaway(Ss, 3, "connection receive window exceeded");
        false ->
            Cwin1 = al_wrap((ConnWin - Flen)),
            Ccons1 = al_wrap((h2srvstate_conn_consumed(Ss) + Flen)),
            UpdC = (Ccons1 >= 16384),
            Ss1 = h2srvstate_with_conn_consumed(
                h2srvstate_with_conn_win(
                    Ss,
                    case al_truthy(UpdC) of
                        true -> al_wrap((Cwin1 + Ccons1));
                        false -> Cwin1
                    end
                ),
                case al_truthy(UpdC) of
                    true -> 0;
                    false -> Ccons1
                end
            ),
            case al_truthy(UpdC) of
                true -> (Writer ! {h2wsendraw, acr_h2_frame_window_update(0, Ccons1)});
                false -> nil
            end,
            case al_truthy(srv_idle_p(Ss1, Sid)) of
                true -> srv_goaway(Ss1, 1, "DATA on idle stream");
                false -> case (not maps:is_key(Sid, h2srvstate_streams(Ss1))) of
                    true -> srv_reset_stream(Ss1, Sid, 5);
                    false -> St = maps:get(Sid, h2srvstate_streams(Ss1), nil),
                    Data = strip_data_padding(Flags, Payload),
                    Dlen = al_len(Data),
                    Nbytes = al_wrap((h2srvstream_recv_bytes(St) + Dlen)),
                    Nbuffered = al_wrap((h2srvstate_buffered(Ss1) + Dlen)),
                    Clen = h2srvstream_clen(St),
                    Es = (not ((Flags band 1) =:= 0)),
                    Chunks1 = case (Dlen =:= 0) of
                        true -> h2srvstream_body_chunks(St);
                        false -> al_cons(Data, h2srvstream_body_chunks(St))
                    end,
                    case (Flen > h2srvstream_recv_win(St)) of
                        true -> srv_reset_stream(Ss1, Sid, 3);
                        false -> case (Nbytes > h2srvstate_max_body(Ss1)) of
                            true -> srv_reset_stream(Ss1, Sid, 8);
                            false -> case ((Clen >= 0) andalso (Nbytes > Clen)) of
                                true -> srv_reset_stream(Ss1, Sid, 1);
                                false -> case (al_truthy(Es) andalso (Clen >= 0) andalso (not (Nbytes =:= Clen))) of
                                    true -> srv_reset_stream(Ss1, Sid, 1);
                                    false -> case al_truthy(Es) of
                                        true -> srv_dispatch(
                                            Ss1,
                                            Sid,
                                            h2srvstream_method(St),
                                            h2srvstream_path(St),
                                            h2srvstream_scheme(St),
                                            h2srvstream_authority(St),
                                            h2srvstream_headers(St),
                                            #{},
                                            bytes_concat(lists:reverse(Chunks1)),
                                            Handler
                                        );
                                        false -> case (Nbuffered > h2srvstate_buf_max(Ss1)) of
                                            true -> srv_reset_stream(Ss1, Sid, 11);
                                            false -> Swin1 = al_wrap((h2srvstream_recv_win(St) - Flen)),
                                            Scons1 = al_wrap((h2srvstream_recv_consumed(St) + Flen)),
                                            UpdS = (Scons1 >= 16384),
                                            St1 = make_h2srvstream(
                                                h2srvstream_method(St),
                                                h2srvstream_path(St),
                                                h2srvstream_scheme(St),
                                                h2srvstream_authority(St),
                                                h2srvstream_headers(St),
                                                Chunks1,
                                                Nbytes,
                                                Clen,
                                                case al_truthy(UpdS) of
                                                    true -> al_wrap((Swin1 + Scons1));
                                                    false -> Swin1
                                                end,
                                                case al_truthy(UpdS) of
                                                    true -> 0;
                                                    false -> Scons1
                                                end
                                            ),
                                            case al_truthy(UpdS) of
                                                true -> (Writer ! {h2wsendraw, acr_h2_frame_window_update(Sid, Scons1)});
                                                false -> nil
                                            end,
                                            h2srvstate_with_buffered(
                                                h2srvstate_with_streams(Ss1, al_put(h2srvstate_streams(Ss1), Sid, St1)),
                                                Nbuffered
                                            )
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Handle a non-ACK SETTINGS frame from the client.
% local
% !caps: (!io !actors)
% -spec srv_on_settings(h2srvstate(), string()) -> h2srvstate() | nil.
srv_on_settings(Ss, Payload) ->
    Sv = parse_settings_loop(
        Payload,
        0,
        al_len(Payload),
        make_h2settingsvals(
            true,
            0,
            h2srvstate_peer_hdr_tbl(Ss),
            h2srvstate_peer_init_win(Ss),
            h2srvstate_peer_max_frame(Ss),
            0
        )
    ),
    case (not al_truthy(h2settingsvals_ok(Sv))) of
        true -> srv_goaway(Ss, h2settingsvals_err_code(Sv), "invalid SETTINGS");
        false ->
            Acked = srv_ctl_reserve(Ss),
            case (Acked =:= nil orelse Acked =:= []) of
                true -> nil;
                false ->
                    Writer = h2srvstate_writer(Acked),
                    (Writer ! {h2wpeersettings, h2settingsvals_max_frame(Sv), h2settingsvals_init_win(Sv), h2settingsvals_hdr_tbl(Sv)}),
                    srv_ctl_emit(Acked, acr_h2_frame_settings_ack()),
                    h2srvstate_with_got_settings(
                        h2srvstate_with_peer_hdr_tbl(
                            h2srvstate_with_peer_init_win(
                                h2srvstate_with_peer_max_frame(Acked, h2settingsvals_max_frame(Sv)),
                                h2settingsvals_init_win(Sv)
                            ),
                            h2settingsvals_hdr_tbl(Sv)
                        ),
                        true
                    )
            end
    end.

%% Dispatch one validated incoming frame on a server connection; nil ends the connection.
% local
% !caps: (!io !actors !e)
% -spec srv_on_frame(h2srvstate(), h2frame(), fun((h2reqmap()) -> h2respmap())) -> h2srvstate() | nil.
srv_on_frame(Ss, Frame, Handler) ->
    Ftype = h2frame_ftype(Frame),
    Flags = h2frame_flags(Frame),
    Sid = h2frame_stream_id(Frame),
    Payload = h2frame_payload(Frame),
    Writer = h2srvstate_writer(Ss),
    case (h2srvstate_cont_sid(Ss) > 0) of
        true -> srv_on_continuation(Ss, Frame, Handler);
        false -> case ((not al_truthy(h2srvstate_got_settings(Ss))) andalso
            (not ((Ftype =:= 4) andalso ((Flags band 1) =:= 0)))) of
            true -> srv_goaway(Ss, 1, "first frame must be SETTINGS");
            false -> case (Ftype =:= 9) of
                true -> srv_goaway(Ss, 1, "unexpected CONTINUATION frame");
                false -> case (Ftype =:= 4) of
                    true -> case (not ((Flags band 1) =:= 0)) of
                        true -> Ss;
                        false -> srv_on_settings(Ss, Payload)
                    end;
                    false -> case (Ftype =:= 6) of
                        true -> case ((Flags band 1) =:= 0) of
                            true -> srv_send_ctl(Ss, acr_h2_frame_ping(Payload, true));
                            false -> Ss
                        end;
                        false -> case (Ftype =:= 8) of
                            true -> case (Sid =:= 0) of
                                true -> (Writer ! {h2wwindowupdate, 0, read_u31_be(Payload, 0)}),
                                Ss;
                                false -> case al_truthy(srv_idle_p(Ss, Sid)) of
                                    true -> srv_goaway(Ss, 1, "WINDOW_UPDATE on idle stream");
                                    false -> case maps:is_key(Sid, h2srvstate_active(Ss)) of
                                        true -> (Writer ! {h2wwindowupdate, Sid, read_u31_be(Payload, 0)}),
                                        Ss;
                                        false -> Ss
                                    end
                                end
                            end;
                            false -> case (Ftype =:= 3) of
                                true -> case al_truthy(srv_idle_p(Ss, Sid)) of
                                    true -> srv_goaway(Ss, 1, "RST_STREAM on idle stream");
                                    false -> (Writer ! {h2wcancelstream, Sid}),
                                    h2srvstate_with_active(srv_drop_stream(Ss, Sid), active_clear(h2srvstate_active(Ss), Sid, 1))
                                end;
                                false -> case (Ftype =:= 7) of
                                    true -> (Writer ! {h2wstop, nil}),
                                    srv_wake_reader(Ss),
                                    nil;
                                    false -> case (Ftype =:= 5) of
                                        true -> srv_goaway(Ss, 1, "PUSH_PROMISE from client");
                                        false -> case (Ftype =:= 1) of
                                            true -> srv_on_headers(Ss, Frame, Handler);
                                            false -> case (Ftype =:= 0) of
                                                true -> srv_on_data(Ss, Frame, Handler);
                                                false -> Ss
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Server connection coordinator loop: processes frames and lifecycle events without blocking on handlers.
% local
% !caps: (!io !actors !e)
% -spec h2_srv_coord_loop(h2srvstate(), fun((h2reqmap()) -> h2respmap())) -> atom().
h2_srv_coord_loop(Ss, Handler) ->
    receive
        {h2srvstopconn} -> (h2srvstate_writer(Ss) ! {h2wgoawayandclose, h2srvstate_last_sid(Ss), 0, "server stopping", nil}),
        srv_wake_reader(Ss),
        stopped;
        {h2srvineof} -> (h2srvstate_writer(Ss) ! {h2wstop, nil}),
        srv_wake_reader(Ss),
        eof;
        {h2srvinerr, Code, Detail} -> (h2srvstate_writer(Ss) ! {h2wgoawayandclose, h2srvstate_last_sid(Ss), Code, Detail, nil}),
        srv_wake_reader(Ss),
        'proto-err';
        {h2srvwriterev, Sid, Kind} -> h2_srv_coord_loop(srv_apply_writer_ev(Ss, Sid, Kind), Handler);
        {h2srvctlack} -> h2_srv_coord_loop(
            h2srvstate_with_ctl_pending(Ss, fx_max(0, al_wrap((h2srvstate_ctl_pending(Ss) - 1)))),
            Handler
        );
        {h2srvhandlerdone, Sid_1} -> h2_srv_coord_loop(
            h2srvstate_with_active(Ss, active_clear(h2srvstate_active(Ss), Sid_1, 2)),
            Handler
        );
        {h2srvinframe, Frame} -> R = srv_on_frame(Ss, Frame, Handler),
        case (R =:= nil orelse R =:= []) of
            true -> closed;
            false -> h2_srv_coord_loop(srv_grant_credit(R), Handler)
        end
    end.

%% Run the HTTP/2 server protocol over a connected transport with explicit receive body and
%% concurrent-stream bounds (advertised as SETTINGS_MAX_CONCURRENT_STREAMS).
% !caps: (!io !actors !e)
% -spec acr_h2_serve_transport_opts(h2transport(), fun((h2reqmap()) -> h2respmap()), integer(), integer()) -> atom().
acr_h2_serve_transport_opts(Tr, Handler, MaxBody, MaxStreams) ->
    case transport_read_exact(Tr, "", 24, 10000) of
        {h2exacteof} -> transport_close(Tr),
        'bad-preface';
        {h2exactok, Pref, Rest} -> case (not (Pref =:= acr_h2_preface())) of
            true ->
                transport_close(Tr),
                'bad-preface';
            false ->
                InitSettings = acr_h2_frame_settings([al_cons(3, MaxStreams), al_cons(4, 65535), al_cons(5, 16384), al_cons(6, acr_h2_max_header_list())]),
                OkW = transport_write_all(Tr, InitSettings, 10000),
                case (not al_truthy(OkW)) of
                    true ->
                        transport_close(Tr),
                        'write-err';
                    false ->
                        Coord = self(),
                        Writer = spawn(fun() -> al_apply(fun() -> h2_writer_loop(make_h2wstate(Tr, acr_h2_hpack_new(4096), 65535, 65535, 16384, #{}, nil, nil, Coord, nil)) end, nil) end),
                        Reader = spawn(fun() -> al_apply(fun() -> transport_watch(Tr),
    h2_srv_reader_loop(Tr, Rest, 16384, Coord, acr_h2_reader_window()) end, nil) end),
                        h2_srv_coord_loop(
                            make_h2srvstate(
                                Writer,
                                Reader,
                                acr_h2_hpack_new(4096),
                                #{},
                                #{},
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
                                MaxBody,
                                MaxStreams,
                                0,
                                fx_max(acr_h2_max_conn_buffer(), MaxBody),
                                0,
                                0,
                                0
                            ),
                            Handler
                        )
                end
        end;
        _ -> nil
    end.

%% Run the HTTP/2 server protocol over an already-connected pluggable H2Transport (h2c or TLS ALPN h2).
% !caps: (!io !actors !e)
% -spec acr_h2_serve_transport(h2transport(), fun((h2reqmap()) -> h2respmap())) -> atom().
acr_h2_serve_transport(Tr, Handler) ->
    acr_h2_serve_transport_opts(Tr, Handler, acr_h2_default_max_body(), 128).

%% Notify all active server connection coordinators to stop gracefully.
% local
% !caps: !actors
% -spec stop_all_srv_conns(list(pid())) -> boolean().
stop_all_srv_conns(Conns) ->
    case (Conns =:= nil orelse Conns =:= []) of
        true -> true;
        false ->
            (al_car(Conns) ! {h2srvstopconn}),
            stop_all_srv_conns(al_cdr(Conns))
    end.

%% After asking the accepter to stop, close every descriptor it still hands over until it confirms exit.
% local
% !caps: (!io !actors)
% -spec h2_srv_mgr_drain() -> boolean().
h2_srv_mgr_drain() ->
    receive
        {h2mgraccept, Cfd} -> acr_net:acr_tcp_close(Cfd),
        h2_srv_mgr_drain();
        {h2mgraccepterdone} -> true
    after 5000 ->
        nil
    end.

%% Server manager actor tracking accepted connections; on stop it drains the accepter before
%% closing the listener so no accepted descriptor is ever orphaned.
% local
% !caps: (!io !actors !e)
% -spec h2_srv_mgr_loop(fun((h2reqmap()) -> h2respmap()), integer(), integer(), integer(), pid(), #{pid() => boolean()}) -> atom().
h2_srv_mgr_loop(Handler, Lfd, MaxBody, MaxStreams, Acc, Conns) ->
    Mself = self(),
    receive
        {h2mgraccept, Cfd} -> Cpid = spawn(fun() -> al_apply(fun() -> acr_h2_serve_transport_opts(acr_h2_tcp_transport(Cfd), Handler, MaxBody, MaxStreams),
    (Mself ! {h2mgrconndone, self()}),
    done end, nil) end),
        h2_srv_mgr_loop(Handler, Lfd, MaxBody, MaxStreams, Acc, al_put(Conns, Cpid, true));
        {h2mgrconndone, Cpid_1} -> h2_srv_mgr_loop(Handler, Lfd, MaxBody, MaxStreams, Acc, maps:remove(Cpid_1, Conns));
        {h2mgraccepterdone} -> h2_srv_mgr_loop(Handler, Lfd, MaxBody, MaxStreams, Acc, Conns);
        {h2mgrstop, ReplyTo} -> (Acc ! {h2acceptstop}),
        h2_srv_mgr_drain(),
        acr_net:acr_tcp_close(Lfd),
        stop_all_srv_conns(maps:keys(Conns)),
        (ReplyTo ! {h2mgrstopped, Mself}),
        stopped
    end.

%% TCP accept loop forwarding accepted fds to the manager; the stop request is checked before every
%% accept, and the manager is told when the loop has exited.
% local
% !caps: (!io !actors)
% -spec h2_accept_loop(integer(), pid()) -> atom().
h2_accept_loop(Lfd, Mgr) ->
    receive
        {h2acceptstop} -> (Mgr ! {h2mgraccepterdone}),
        stopped
    after 0 ->
        Cfd = acr_net:acr_tcp_accept_opt(Lfd, 200),
        case (not (Cfd =:= nil orelse Cfd =:= [])) of
            true -> (Mgr ! {h2mgraccept, Cfd});
            false -> nil
        end,
        h2_accept_loop(Lfd, Mgr)
    end.

%% Start a multiplexed HTTP/2 (h2c) server with explicit max request body and max concurrent streams.
% !caps: (!io !actors !e)
% -spec acr_h2_start_opts(integer(), fun((h2reqmap()) -> h2respmap()), integer(), integer()) -> h2server() | nil.
acr_h2_start_opts(Port, Handler, MaxBody, MaxStreams) ->
    Lp = acr_net:acr_tcp_listen_opt(Port),
    case (Lp =:= nil orelse Lp =:= []) of
        true -> nil;
        false ->
            Lfd = al_car(Lp),
            Bport = al_cdr(Lp),
            Mgr = spawn(fun() -> al_apply(fun() -> Mself = self(),
    Acc = spawn(fun() -> al_apply(fun() -> h2_accept_loop(Lfd, Mself) end, nil) end),
    h2_srv_mgr_loop(Handler, Lfd, MaxBody, MaxStreams, Acc, #{}) end, nil) end),
            make_h2server(Lfd, Bport, Mgr)
    end.

%% Start a multiplexed HTTP/2 (h2c) server on port (0 for ephemeral) with handler and default bounds.
% !caps: (!io !actors !e)
% -spec acr_h2_start(integer(), fun((h2reqmap()) -> h2respmap())) -> h2server() | nil.
acr_h2_start(Port, Handler) ->
    acr_h2_start_opts(Port, Handler, acr_h2_default_max_body(), 128).

%% Alias for acr-h2-start matching acr_http/acr_ws naming conventions.
% !caps: (!io !actors !e)
% -spec acr_h2_serve(integer(), fun((h2reqmap()) -> h2respmap())) -> h2server() | nil.
acr_h2_serve(Port, Handler) ->
    acr_h2_start(Port, Handler).

%% Return the bound TCP port of a running H2Server.
% -spec acr_h2_port(h2server()) -> integer().
acr_h2_port(Srv) ->
    h2server_port(Srv).

%% Stop a running H2Server: the manager stops the accepter, closes late descriptors and the
%% listener, and notifies active connections before confirming.
% !caps: (!io !actors)
% -spec acr_h2_stop(h2server()) -> boolean().
acr_h2_stop(Srv) ->
    Me = self(),
    Mgr = h2server_mgr(Srv),
    (Mgr ! {h2mgrstop, Me}),
    receive
        {h2mgrstopped, From} when (From =:= Mgr) -> true
    after 10000 ->
        nil
    end.

%% Fail all pending client streams with res.
% local
% !caps: !actors
% -spec fail_all_cli_streams(#{integer() => h2clistream()}, list(integer()), pid(), h2result()) -> boolean().
fail_all_cli_streams(Streams, Ks, Cself, Res) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            Sid = al_car(Ks),
            St = maps:get(Sid, Streams, nil),
            (h2clistream_reply_to(St) ! {h2streamdone, Cself, Sid, Res}),
            fail_all_cli_streams(Streams, al_cdr(Ks), Cself, Res)
    end.

%% Fail all queued (never sent) client requests with res.
% local
% !caps: !actors
% -spec fail_cli_queue(list(h2cliqueued()), pid(), h2result()) -> boolean().
fail_cli_queue(Q, Cself, Res) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> true;
        false ->
            Item = al_car(Q),
            (h2cliqueued_reply_to(Item) ! {h2streamdone, Cself, h2cliqueued_sid(Item), Res}),
            fail_cli_queue(al_cdr(Q), Cself, Res)
    end.

%% Fail every live PING waiter with a nil answer.
% local
% !caps: !actors
% -spec fail_all_ping_waiters(#{string() => h2pingwait()}, list(string()), pid()) -> boolean().
fail_all_ping_waiters(Waiters, Ks, Cself) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            W = maps:get(al_car(Ks), Waiters, nil),
            Rt = h2pingwait_reply_to(W),
            case (not (Rt =:= nil orelse Rt =:= [])) of
                true -> (Rt ! {h2pingans, Cself, h2pingwait_token(W), nil});
                false -> nil
            end,
            fail_all_ping_waiters(Waiters, al_cdr(Ks), Cself)
    end.

%% Fail every stream, queued request, and PING waiter of a client connection.
% local
% !caps: !actors
% -spec cli_fail_everything(h2clistate(), h2result()) -> boolean().
cli_fail_everything(Cs, Res) ->
    Cself = self(),
    Streams = h2clistate_streams(Cs),
    Pings = h2clistate_pings(Cs),
    fail_all_cli_streams(Streams, maps:keys(Streams), Cself, Res),
    fail_cli_queue(h2clistate_queue(Cs), Cself, Res),
    fail_all_ping_waiters(Pings, maps:keys(Pings), Cself).

%% Tell this connection's reader to exit, so a reader parked on credit never outlives its
%% coordinator. Harmless when the reader already exited: a send to a dead actor is dropped.
% local
% !caps: !actors
% -spec cli_wake_reader(h2clistate()) -> boolean().
cli_wake_reader(Cs) ->
    (h2clistate_reader(Cs) ! {h2rdstop}),
    true.

%% Send a connection error GOAWAY, fail everything, and end the coordinator (nil result).
% local
% !caps: !actors
% -spec cli_fatal(h2clistate(), integer(), string()) -> h2clistate() | nil.
cli_fatal(Cs, Code, Detail) ->
    (h2clistate_writer(Cs) ! {h2wgoawayandclose, 0, Code, Detail, nil}),
    cli_wake_reader(Cs),
    cli_fail_everything(Cs, {h2err, Detail}),
    nil.

%% Hand one control reply (PING ACK / SETTINGS ACK) to the writer under bounded credit; past
%% acr-h2-max-pending-ctl unflushed replies or acr-h2-max-ctl-frames control frames from this server,
%% answer GOAWAY ENHANCE_YOUR_CALM (0x0b) and end the connection rather than queueing without bound.
% local
% !caps: !actors
% -spec cli_ctl_reserve(h2clistate()) -> h2clistate() | nil.
cli_ctl_reserve(Cs) ->
    Nrecv = al_wrap((h2clistate_ctl_recv(Cs) + 1)),
    case ((h2clistate_ctl_pending(Cs) >= acr_h2_max_pending_ctl()) orelse
        (Nrecv > acr_h2_max_ctl_frames())) of
        true -> cli_fatal(Cs, 11, "control frame flood");
        false ->
            h2clistate_with_ctl_recv(
                h2clistate_with_ctl_pending(Cs, al_wrap((h2clistate_ctl_pending(Cs) + 1))),
                Nrecv
            )
    end.

%% Queue one reserved control reply for the writer.
% local
% !caps: !actors
% -spec cli_ctl_emit(h2clistate(), string()) -> h2clistate().
cli_ctl_emit(Cs, Wire) ->
    (h2clistate_writer(Cs) ! {h2wsendctl, Wire}),
    Cs.

%% Reserve credit for one control reply and queue it.
% local
% !caps: !actors
% -spec cli_send_ctl(h2clistate(), string()) -> h2clistate() | nil.
cli_send_ctl(Cs, Wire) ->
    Res = cli_ctl_reserve(Cs),
    case (Res =:= nil orelse Res =:= []) of
        true -> nil;
        false -> cli_ctl_emit(Res, Wire)
    end.

%% Count one consumed frame and refill the reader's credit window in batches.
% local
% !caps: !actors
% -spec cli_grant_credit(h2clistate()) -> h2clistate().
cli_grant_credit(Cs) ->
    N = al_wrap((h2clistate_rd_consumed(Cs) + 1)),
    case (N < reader_refill()) of
        true -> h2clistate_with_rd_consumed(Cs, N);
        false ->
            (h2clistate_reader(Cs) ! {h2rdcredit, N}),
            h2clistate_with_rd_consumed(Cs, 0)
    end.

%% Send queued requests while the peer's MAX_CONCURRENT_STREAMS allows more open streams.
% local
% !caps: !actors
% -spec cli_dispatch(h2clistate()) -> h2clistate().
cli_dispatch(Cs) ->
    Q = h2clistate_queue(Cs),
    Streams = h2clistate_streams(Cs),
    case ((Q =:= nil orelse Q =:= []) orelse
        al_truthy(h2clistate_goaway_recvd(Cs)) orelse
        (al_len(Streams) >= h2clistate_peer_max_streams(Cs))) of
        true -> Cs;
        false ->
            Item = al_car(Q),
            Sid = h2cliqueued_sid(Item),
            St = make_h2clistream(
                h2cliqueued_reply_to(Item),
                h2cliqueued_method(Item),
                0,
                #{},
                nil,
                0,
                -1,
                65535,
                0,
                nil
            ),
            (h2clistate_writer(Cs) ! {h2wsendreq, Sid, h2cliqueued_method(Item), h2cliqueued_path(Item), h2clistate_scheme(Cs), h2clistate_authority(Cs), h2cliqueued_headers(Item), h2cliqueued_body(Item)}),
            cli_dispatch(
                h2clistate_with_last_sent(
                    h2clistate_with_streams(h2clistate_with_queue(Cs, al_cdr(Q)), al_put(Streams, Sid, St)),
                    Sid
                )
            )
    end.

%% Complete stream sid with res, dropping any unsent upload body in the writer and freeing its slot.
% local
% !caps: !actors
% -spec cli_stream_done(h2clistate(), integer(), h2result()) -> h2clistate().
cli_stream_done(Cs, Sid, Res) ->
    St = maps:get(Sid, h2clistate_streams(Cs), nil),
    (h2clistate_writer(Cs) ! {h2wcancelstream, Sid}),
    (h2clistream_reply_to(St) ! {h2streamdone, self(), Sid, Res}),
    cli_dispatch(h2clistate_with_streams(Cs, maps:remove(Sid, h2clistate_streams(Cs)))).

%% Reset stream sid with err-code and fail its caller with an H2Err detail.
% local
% !caps: !actors
% -spec cli_stream_error(h2clistate(), integer(), integer(), string()) -> h2clistate().
cli_stream_error(Cs, Sid, ErrCode, Detail) ->
    (h2clistate_writer(Cs) ! {h2wcancelandreset, Sid, ErrCode}),
    cli_stream_done(Cs, Sid, {h2err, Detail}).

%% Return t when sid is a stream this client never sent (or an even server-initiated ID).
% local
% -spec cli_idle_p(h2clistate(), integer()) -> boolean().
cli_idle_p(Cs, Sid) ->
    (((Sid band 1) =:= 0) orelse (Sid > h2clistate_last_sent(Cs))).

%% Return t when a response body must match content-length (not HEAD, 204, or 304).
% local
% -spec cli_clen_enforced(h2clistream()) -> boolean().
cli_clen_enforced(St) ->
    ((h2clistream_clen(St) >= 0) andalso
        (not (h2clistream_method(St) =:= "HEAD")) andalso
        (not (h2clistream_status(St) =:= 204)) andalso
        (not (h2clistream_status(St) =:= 304))).

%% Finish stream sid with H2Ok after verifying the received body against content-length.
%% Cancel any still-open upload on sid (e.g. early trailers-only rejection) so the writer drops it.
% local
% !caps: !actors
% -spec cli_complete(h2clistate(), integer(), h2clistream(), #{string() => string()}) -> h2clistate().
cli_complete(Cs, Sid, St, Trailers) ->
    case (al_truthy(cli_clen_enforced(St)) andalso
        (not (h2clistream_clen(St) =:= h2clistream_recv_bytes(St)))) of
        true -> cli_stream_error(Cs, Sid, 1, "content-length mismatch");
        false ->
            (h2clistate_writer(Cs) ! {h2wresetifopen, Sid, 8}),
            cli_stream_done(
                Cs,
                Sid,
                {h2ok, h2clistream_status(St), h2clistream_headers(St), bytes_concat(lists:reverse(h2clistream_body_chunks(St))), Sid, Trailers}
            )
    end.

%% Handle the response HEADERS block: validate pseudo-headers, skip interim 1xx, and complete or record it.
% local
% !caps: !actors
% -spec cli_on_response_headers(h2clistate(), integer(), h2clistream(), list({string(), string()}), boolean()) -> h2clistate().
cli_on_response_headers(Cs, Sid, St, Pairs, Es) ->
    Ph = parse_header_block(Pairs, 1),
    Status = h2parsedheaders_status(Ph),
    case (not (h2parsedheaders_err(Ph) =:= "")) of
        true -> cli_stream_error(Cs, Sid, 1, ("malformed response headers: " ++ h2parsedheaders_err(Ph)));
        false -> case (Status < 200) of
            true -> case (al_truthy(Es) orelse (Status =:= 101)) of
                true -> cli_stream_error(Cs, Sid, 1, "invalid interim response");
                false -> Cs
            end;
            false -> St1 = make_h2clistream(
                h2clistream_reply_to(St),
                h2clistream_method(St),
                Status,
                h2parsedheaders_headers(Ph),
                h2clistream_body_chunks(St),
                h2clistream_recv_bytes(St),
                h2parsedheaders_clen(Ph),
                h2clistream_recv_win(St),
                h2clistream_recv_consumed(St),
                true
            ),
            case al_truthy(Es) of
                true -> cli_complete(Cs, Sid, St1, #{});
                false -> h2clistate_with_streams(Cs, al_put(h2clistate_streams(Cs), Sid, St1))
            end
        end
    end.

%% Handle trailing HEADERS: they must end the stream and hold no pseudo-headers.
% local
% !caps: !actors
% -spec cli_on_trailers(h2clistate(), integer(), h2clistream(), list({string(), string()}), boolean()) -> h2clistate().
cli_on_trailers(Cs, Sid, St, Pairs, Es) ->
    Ph = parse_header_block(Pairs, 2),
    case (not al_truthy(Es)) of
        true -> cli_stream_error(Cs, Sid, 1, "trailers without END_STREAM");
        false -> case (not (h2parsedheaders_err(Ph) =:= "")) of
            true -> cli_stream_error(Cs, Sid, 1, ("malformed trailers: " ++ h2parsedheaders_err(Ph)));
            false -> cli_complete(Cs, Sid, St, h2parsedheaders_headers(Ph))
        end
    end.

%% Decode a complete client header block (HPACK state stays in sync for closed streams too).
% local
% !caps: !actors
% -spec cli_finish_headers(h2clistate(), integer(), string(), boolean()) -> h2clistate() | nil.
cli_finish_headers(Cs, Sid, Hblock, Es) ->
    case acr_h2_hpack_decode(h2clistate_hpack(Cs), Hblock) of
        {hpackerr, Detail} -> cli_fatal(Cs, 9, Detail);
        {hpackok, Pairs, Hpack1} -> Cs1 = h2clistate_with_hpack(Cs, Hpack1),
        case (not maps:is_key(Sid, h2clistate_streams(Cs1))) of
            true -> Cs1;
            false ->
                St = maps:get(Sid, h2clistate_streams(Cs1), nil),
                case al_truthy(h2clistream_headers_done(St)) of
                    true -> cli_on_trailers(Cs1, Sid, St, Pairs, Es);
                    false -> cli_on_response_headers(Cs1, Sid, St, Pairs, Es)
                end
        end;
        _ -> nil
    end.

%% Clear any pending CONTINUATION accumulation.
% local
% -spec cli_clear_cont(h2clistate()) -> h2clistate().
cli_clear_cont(Cs) ->
    h2clistate_with_cont_es(h2clistate_with_cont_chunks(h2clistate_with_cont_sid(Cs, 0), nil), nil).

%% Handle a CONTINUATION frame while a header block is open on cont-sid.
% local
% !caps: !actors
% -spec cli_on_continuation(h2clistate(), h2frame()) -> h2clistate() | nil.
cli_on_continuation(Cs, Frame) ->
    ContSid = h2clistate_cont_sid(Cs),
    case ((not (h2frame_ftype(Frame) =:= 9)) orelse (not (h2frame_stream_id(Frame) =:= ContSid))) of
        true -> cli_fatal(Cs, 1, "expected CONTINUATION frame");
        false ->
            Chunks1 = al_cons(h2frame_payload(Frame), h2clistate_cont_chunks(Cs)),
            Eh = (not ((h2frame_flags(Frame) band 4) =:= 0)),
            case al_truthy(header_block_too_big(Chunks1)) of
                true -> cli_fatal(Cs, 11, "header block too large");
                false -> case (not al_truthy(Eh)) of
                    true -> h2clistate_with_cont_chunks(Cs, Chunks1);
                    false -> cli_finish_headers(
                        cli_clear_cont(Cs),
                        ContSid,
                        bytes_concat(lists:reverse(Chunks1)),
                        h2clistate_cont_es(Cs)
                    )
                end
            end
    end.

%% Handle a DATA frame: connection flow control, idle/order checks, stream window, max-body and
%% content-length enforcement, and completion on END_STREAM.
% local
% !caps: !actors
% -spec cli_on_data(h2clistate(), h2frame()) -> h2clistate() | nil.
cli_on_data(Cs, Frame) ->
    Sid = h2frame_stream_id(Frame),
    Flags = h2frame_flags(Frame),
    Payload = h2frame_payload(Frame),
    Flen = al_len(Payload),
    Writer = h2clistate_writer(Cs),
    ConnWin = h2clistate_conn_win(Cs),
    case (Flen > ConnWin) of
        true -> cli_fatal(Cs, 3, "connection receive window exceeded");
        false ->
            Cwin1 = al_wrap((ConnWin - Flen)),
            Ccons1 = al_wrap((h2clistate_conn_consumed(Cs) + Flen)),
            UpdC = (Ccons1 >= 16384),
            Cs1 = h2clistate_with_conn_consumed(
                h2clistate_with_conn_win(
                    Cs,
                    case al_truthy(UpdC) of
                        true -> al_wrap((Cwin1 + Ccons1));
                        false -> Cwin1
                    end
                ),
                case al_truthy(UpdC) of
                    true -> 0;
                    false -> Ccons1
                end
            ),
            case al_truthy(UpdC) of
                true -> (Writer ! {h2wsendraw, acr_h2_frame_window_update(0, Ccons1)});
                false -> nil
            end,
            case al_truthy(cli_idle_p(Cs1, Sid)) of
                true -> cli_fatal(Cs1, 1, "DATA on idle stream");
                false -> case (not maps:is_key(Sid, h2clistate_streams(Cs1))) of
                    true -> Cs1;
                    false -> St = maps:get(Sid, h2clistate_streams(Cs1), nil),
                    Data = strip_data_padding(Flags, Payload),
                    Nbytes = al_wrap((h2clistream_recv_bytes(St) + al_len(Data))),
                    Es = (not ((Flags band 1) =:= 0)),
                    Chunks1 = case (al_len(Data) =:= 0) of
                        true -> h2clistream_body_chunks(St);
                        false -> al_cons(Data, h2clistream_body_chunks(St))
                    end,
                    Swin1 = al_wrap((h2clistream_recv_win(St) - Flen)),
                    Scons1 = al_wrap((h2clistream_recv_consumed(St) + Flen)),
                    UpdS = ((not al_truthy(Es)) andalso (Scons1 >= 16384)),
                    St1 = make_h2clistream(
                        h2clistream_reply_to(St),
                        h2clistream_method(St),
                        h2clistream_status(St),
                        h2clistream_headers(St),
                        Chunks1,
                        Nbytes,
                        h2clistream_clen(St),
                        case al_truthy(UpdS) of
                            true -> al_wrap((Swin1 + Scons1));
                            false -> Swin1
                        end,
                        case al_truthy(UpdS) of
                            true -> 0;
                            false -> Scons1
                        end,
                        true
                    ),
                    case (not al_truthy(h2clistream_headers_done(St))) of
                        true -> cli_stream_error(Cs1, Sid, 1, "DATA before response HEADERS");
                        false -> case (Flen > h2clistream_recv_win(St)) of
                            true -> cli_stream_error(Cs1, Sid, 3, "stream flow control error");
                            false -> case (Nbytes > h2clistate_max_body(Cs1)) of
                                true -> cli_stream_error(Cs1, Sid, 8, "response body exceeds max-body");
                                false -> case (al_truthy(cli_clen_enforced(St)) andalso (Nbytes > h2clistream_clen(St))) of
                                    true -> cli_stream_error(Cs1, Sid, 1, "content-length mismatch");
                                    false -> case al_truthy(Es) of
                                        true -> cli_complete(Cs1, Sid, St1, #{});
                                        false -> case al_truthy(UpdS) of
                                            true -> (Writer ! {h2wsendraw, acr_h2_frame_window_update(Sid, Scons1)});
                                            false -> nil
                                        end,
                                        h2clistate_with_streams(Cs1, al_put(h2clistate_streams(Cs1), Sid, St1))
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Handle a non-ACK SETTINGS frame from the server, including SETTINGS_MAX_CONCURRENT_STREAMS.
% local
% !caps: !actors
% -spec cli_on_settings(h2clistate(), string()) -> h2clistate() | nil.
cli_on_settings(Cs, Payload) ->
    Sv = parse_settings_loop(
        Payload,
        0,
        al_len(Payload),
        make_h2settingsvals(
            true,
            0,
            h2clistate_peer_hdr_tbl(Cs),
            h2clistate_peer_init_win(Cs),
            h2clistate_peer_max_frame(Cs),
            h2clistate_peer_max_streams(Cs)
        )
    ),
    case (not al_truthy(h2settingsvals_ok(Sv))) of
        true -> cli_fatal(Cs, h2settingsvals_err_code(Sv), "invalid peer SETTINGS");
        false ->
            Acked = cli_ctl_reserve(Cs),
            case (Acked =:= nil orelse Acked =:= []) of
                true -> nil;
                false ->
                    Writer = h2clistate_writer(Acked),
                    (Writer ! {h2wpeersettings, h2settingsvals_max_frame(Sv), h2settingsvals_init_win(Sv), h2settingsvals_hdr_tbl(Sv)}),
                    cli_ctl_emit(Acked, acr_h2_frame_settings_ack()),
                    cli_dispatch(
                        h2clistate_with_got_settings(
                            h2clistate_with_peer_max_streams(
                                h2clistate_with_peer_hdr_tbl(
                                    h2clistate_with_peer_init_win(
                                        h2clistate_with_peer_max_frame(Acked, h2settingsvals_max_frame(Sv)),
                                        h2settingsvals_init_win(Sv)
                                    ),
                                    h2settingsvals_hdr_tbl(Sv)
                                ),
                                h2settingsvals_max_streams(Sv)
                            ),
                            true
                        )
                    )
            end
    end.

%% Fail streams above last-sid on GOAWAY, cancelling their outbound uploads in the writer.
% local
% !caps: !actors
% -spec fail_streams_after_goaway(h2clistate(), list(integer()), integer(), h2result()) -> h2clistate().
fail_streams_after_goaway(Cs, Ks, LastSid, Res) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Cs;
        false ->
            Sid = al_car(Ks),
            case (Sid > LastSid) of
                true ->
                    St = maps:get(Sid, h2clistate_streams(Cs), nil),
                    (h2clistate_writer(Cs) ! {h2wcancelstream, Sid}),
                    (h2clistream_reply_to(St) ! {h2streamdone, self(), Sid, Res}),
                    fail_streams_after_goaway(
                        h2clistate_with_streams(Cs, maps:remove(Sid, h2clistate_streams(Cs))),
                        al_cdr(Ks),
                        LastSid,
                        Res
                    );
                false -> fail_streams_after_goaway(Cs, al_cdr(Ks), LastSid, Res)
            end
    end.

%% Handle a GOAWAY frame: unprocessed streams and every queued request fail; no new streams open.
% local
% !caps: !actors
% -spec cli_on_goaway(h2clistate(), string()) -> h2clistate().
cli_on_goaway(Cs, Payload) ->
    Lsid = read_u31_be(Payload, 0),
    Ecode = read_u32_be(Payload, 4),
    Dbg = case (al_len(Payload) > 8) of
        true -> al_sub(Payload, 8, al_len(Payload));
        false -> ""
    end,
    Res = {h2goawayerr, Lsid, Ecode, Dbg},
    Cs1 = fail_streams_after_goaway(Cs, maps:keys(h2clistate_streams(Cs)), Lsid, Res),
    fail_cli_queue(h2clistate_queue(Cs1), self(), Res),
    h2clistate_with_goaway_recvd(h2clistate_with_queue(Cs1, nil), true).

%% Handle a PING frame: answer pings under bounded control credit and resolve the matching waiter of
%% a PING ACK.
% local
% !caps: !actors
% -spec cli_on_ping(h2clistate(), integer(), string()) -> h2clistate() | nil.
cli_on_ping(Cs, Flags, Payload) ->
    Pings = h2clistate_pings(Cs),
    case ((Flags band 1) =:= 0) of
        true -> cli_send_ctl(Cs, acr_h2_frame_ping(Payload, true));
        false -> case (not maps:is_key(Payload, Pings)) of
            true -> Cs;
            false -> W = maps:get(Payload, Pings, nil),
            Rt = h2pingwait_reply_to(W),
            case (not (Rt =:= nil orelse Rt =:= [])) of
                true -> (Rt ! {h2pingans, self(), h2pingwait_token(W), Payload});
                false -> nil
            end,
            h2clistate_with_pings(Cs, maps:remove(Payload, Pings))
        end
    end.

%% Dispatch one validated incoming frame on a client connection; nil ends the connection.
% local
% !caps: !actors
% -spec cli_on_frame(h2clistate(), h2frame()) -> h2clistate() | nil.
cli_on_frame(Cs, Frame) ->
    Ftype = h2frame_ftype(Frame),
    Flags = h2frame_flags(Frame),
    Sid = h2frame_stream_id(Frame),
    Payload = h2frame_payload(Frame),
    Writer = h2clistate_writer(Cs),
    case (h2clistate_cont_sid(Cs) > 0) of
        true -> cli_on_continuation(Cs, Frame);
        false -> case ((not al_truthy(h2clistate_got_settings(Cs))) andalso
            (not ((Ftype =:= 4) andalso ((Flags band 1) =:= 0)))) of
            true -> cli_fatal(Cs, 1, "first server frame must be SETTINGS");
            false -> case (Ftype =:= 9) of
                true -> cli_fatal(Cs, 1, "unexpected CONTINUATION frame");
                false -> case (Ftype =:= 4) of
                    true -> case (not ((Flags band 1) =:= 0)) of
                        true -> Cs;
                        false -> cli_on_settings(Cs, Payload)
                    end;
                    false -> case (Ftype =:= 6) of
                        true -> cli_on_ping(Cs, Flags, Payload);
                        false -> case (Ftype =:= 8) of
                            true -> case ((not (Sid =:= 0)) andalso al_truthy(cli_idle_p(Cs, Sid))) of
                                true -> cli_fatal(Cs, 1, "WINDOW_UPDATE on idle stream");
                                false -> (Writer ! {h2wwindowupdate, Sid, read_u31_be(Payload, 0)}),
                                Cs
                            end;
                            false -> case (Ftype =:= 3) of
                                true -> case al_truthy(cli_idle_p(Cs, Sid)) of
                                    true -> cli_fatal(Cs, 1, "RST_STREAM on idle stream");
                                    false -> case maps:is_key(Sid, h2clistate_streams(Cs)) of
                                        true -> (Writer ! {h2wcancelstream, Sid}),
                                        cli_stream_done(Cs, Sid, {h2streamreset, Sid, read_u32_be(Payload, 0)});
                                        false -> Cs
                                    end
                                end;
                                false -> case (Ftype =:= 7) of
                                    true -> cli_on_goaway(Cs, Payload);
                                    false -> case (Ftype =:= 5) of
                                        true -> cli_fatal(Cs, 1, "PUSH_PROMISE received with ENABLE_PUSH=0");
                                        false -> case (Ftype =:= 1) of
                                            true -> case al_truthy(cli_idle_p(Cs, Sid)) of
                                                true -> cli_fatal(Cs, 1, "HEADERS on idle stream");
                                                false ->
                                                    Frag = strip_headers_envelope(Flags, Payload),
                                                    Es = (not ((Flags band 1) =:= 0)),
                                                    Eh = (not ((Flags band 4) =:= 0)),
                                                    case (not al_truthy(Eh)) of
                                                        true -> h2clistate_with_cont_es(h2clistate_with_cont_chunks(h2clistate_with_cont_sid(Cs, Sid), [Frag]), Es);
                                                        false -> cli_finish_headers(Cs, Sid, Frag, Es)
                                                    end
                                            end;
                                            false -> case (Ftype =:= 0) of
                                                true -> cli_on_data(Cs, Frame);
                                                false -> Cs
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Queue a new request with the next stream ID (sent as soon as a concurrency slot is free).
% local
% !caps: !actors
% -spec cli_on_req(h2clistate(), pid(), string(), string(), #{string() => string()}, string()) -> h2clistate().
cli_on_req(Cs, ReplyTo, Method, Path, Headers, Body) ->
    Sid = h2clistate_next_sid(Cs),
    Cself = self(),
    case (al_truthy(h2clistate_goaway_recvd(Cs)) orelse
        (Sid > 2147483647) orelse
        (al_len(h2clistate_queue(Cs)) >= 4096)) of
        true ->
            (ReplyTo ! {h2streamstarted, Cself, -1}),
            Cs;
        false ->
            (ReplyTo ! {h2streamstarted, Cself, Sid}),
            cli_dispatch(
                h2clistate_with_next_sid(
                    h2clistate_with_queue(
                        Cs,
                        (h2clistate_queue(Cs) ++ [make_h2cliqueued(Sid, ReplyTo, Method, Path, Headers, Body)])
                    ),
                    al_wrap((Sid + 2))
                )
            )
    end.

%% Return t when q holds a queued request for sid.
% local
% -spec cli_queue_has(list(h2cliqueued()), integer()) -> boolean().
cli_queue_has(Q, Sid) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> nil;
        false -> case (h2cliqueued_sid(al_car(Q)) =:= Sid) of
            true -> true;
            false -> cli_queue_has(al_cdr(Q), Sid)
        end
    end.

%% Remove the queued request for sid from q.
% local
% -spec cli_queue_remove(list(h2cliqueued()), integer(), list(h2cliqueued())) -> list(h2cliqueued()).
cli_queue_remove(Q, Sid, Acc) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> lists:reverse(Acc);
        false -> case (h2cliqueued_sid(al_car(Q)) =:= Sid) of
            true -> cli_queue_remove(al_cdr(Q), Sid, Acc);
            false -> cli_queue_remove(al_cdr(Q), Sid, al_cons(al_car(Q), Acc))
        end
    end.

%% Cancel stream sid locally: RST_STREAM an open stream, or drop a queued (never sent) request.
% local
% !caps: !actors
% -spec cli_cancel_stream(h2clistate(), integer(), integer()) -> h2clistate().
cli_cancel_stream(Cs, Sid, ErrCode) ->
    case maps:is_key(Sid, h2clistate_streams(Cs)) of
        true -> (h2clistate_writer(Cs) ! {h2wcancelandreset, Sid, ErrCode}),
        cli_dispatch(h2clistate_with_streams(Cs, maps:remove(Sid, h2clistate_streams(Cs))));
        false -> h2clistate_with_queue(Cs, cli_queue_remove(h2clistate_queue(Cs), Sid, nil))
    end.

%% Register a PING waiter; a payload already outstanding (live or stale) or more than 64
%% outstanding pings are refused so ACKs always correlate with exactly one waiter.
% local
% !caps: !actors
% -spec cli_on_ping_req(h2clistate(), pid(), string()) -> h2clistate().
cli_on_ping_req(Cs, ReplyTo, Opaque8) ->
    Pings = h2clistate_pings(Cs),
    Cself = self(),
    Tok = h2clistate_ping_seq(Cs),
    case (maps:is_key(Opaque8, Pings) orelse (al_len(Pings) >= 64)) of
        true ->
            (ReplyTo ! {h2pingstarted, Cself, -1}),
            Cs;
        false ->
            (h2clistate_writer(Cs) ! {h2wsendraw, acr_h2_frame_ping(Opaque8, nil)}),
            (ReplyTo ! {h2pingstarted, Cself, Tok}),
            h2clistate_with_ping_seq(
                h2clistate_with_pings(Cs, al_put(Pings, Opaque8, make_h2pingwait(Tok, ReplyTo))),
                al_wrap((Tok + 1))
            )
    end.

%% Mark the waiter holding token as stale so its late ACK is absorbed without answering anyone.
% local
% -spec cli_ping_cancel_loop(#{string() => h2pingwait()}, list(string()), integer()) -> #{string() => h2pingwait()}.
cli_ping_cancel_loop(Pings, Ks, Tok) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Pings;
        false ->
            W = maps:get(al_car(Ks), Pings, nil),
            case (h2pingwait_token(W) =:= Tok) of
                true -> al_put(Pings, al_car(Ks), make_h2pingwait(Tok, nil));
                false -> cli_ping_cancel_loop(Pings, al_cdr(Ks), Tok)
            end
    end.

%% Client connection coordinator loop: multiplexes streams, flow control, PING, RST_STREAM, and GOAWAY.
% local
% !caps: !actors
% -spec h2_cli_coord_loop(h2clistate()) -> atom().
h2_cli_coord_loop(Cs) ->
    Cself = self(),
    Writer = h2clistate_writer(Cs),
    receive
        {h2clireq, ReplyTo, Method, Path, Headers, Body} -> h2_cli_coord_loop(cli_on_req(Cs, ReplyTo, Method, Path, Headers, Body));
        {h2cliping, ReplyTo_1, Opaque8} -> h2_cli_coord_loop(cli_on_ping_req(Cs, ReplyTo_1, Opaque8));
        {h2clipingcancel, Tok} -> Pings = h2clistate_pings(Cs),
        h2_cli_coord_loop(h2clistate_with_pings(Cs, cli_ping_cancel_loop(Pings, maps:keys(Pings), Tok)));
        {h2clireset, ReplyTo_2, Sid, ErrCode} -> Known = case maps:is_key(Sid, h2clistate_streams(Cs)) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                cli_queue_has(h2clistate_queue(Cs), Sid)
        end,
        (ReplyTo_2 ! {h2resetans, Cself, Known}),
        h2_cli_coord_loop(cli_cancel_stream(Cs, Sid, ErrCode));
        {h2clicancel, Sid_1} -> h2_cli_coord_loop(cli_cancel_stream(Cs, Sid_1, 8));
        {h2cliwriterev, Sid_2, Kind} -> case ((Kind =:= 1) andalso maps:is_key(Sid_2, h2clistate_streams(Cs))) of
            true -> h2_cli_coord_loop(cli_stream_done(Cs, Sid_2, {h2streamreset, Sid_2, 3}));
            false -> h2_cli_coord_loop(Cs)
        end;
        {h2clictlack} -> h2_cli_coord_loop(h2clistate_with_ctl_pending(Cs, fx_max(0, al_wrap((h2clistate_ctl_pending(Cs) - 1)))));
        {h2cliclose, ReplyTo_3} -> erlang:monitor(process, Writer),
        (Writer ! {h2wgoawayandclose, 0, 0, "client close", nil}),
        receive
            [down, P, _] when (P =:= Writer) -> true
        after 2000 ->
            nil
        end,
        cli_wake_reader(Cs),
        cli_fail_everything(Cs, {h2err, "client closed"}),
        (ReplyTo_3 ! {h2closeans, Cself, true}),
        closed;
        {h2cliineof} -> (Writer ! {h2wstop, nil}),
        cli_wake_reader(Cs),
        cli_fail_everything(Cs, {h2err, "connection closed"}),
        eof;
        {h2cliinerr, Code, Detail} -> (Writer ! {h2wgoawayandclose, 0, Code, Detail, nil}),
        cli_wake_reader(Cs),
        cli_fail_everything(Cs, {h2err, Detail}),
        'proto-err';
        {h2cliinframe, Frame} -> R = cli_on_frame(Cs, Frame),
        case (R =:= nil orelse R =:= []) of
            true -> closed;
            false -> h2_cli_coord_loop(cli_grant_credit(R))
        end
    end.

%% Establish an HTTP/2 client connection over a transport with an explicit response body bound;
%% the coordinator owns its writer (to receive stream lifecycle events) and reader.
% !caps: (!io !actors)
% -spec acr_h2_connect_transport_opts(h2transport(), string(), string(), integer()) -> h2client() | nil.
acr_h2_connect_transport_opts(Tr, Authority, Scheme, MaxBody) ->
    InitWire = (acr_h2_preface() ++ acr_h2_frame_settings([al_cons(2, 0), al_cons(4, 65535), al_cons(5, 16384), al_cons(6, acr_h2_max_header_list())])),
    Ok = transport_write_all(Tr, InitWire, 10000),
    case (not al_truthy(Ok)) of
        true ->
            transport_close(Tr),
            nil;
        false ->
            Coord = spawn(fun() -> al_apply(fun() -> Cself = self(),
    Writer = spawn(fun() -> al_apply(fun() -> h2_writer_loop(make_h2wstate(Tr, acr_h2_hpack_new(4096), 65535, 65535, 16384, #{}, nil, nil, nil, Cself)) end, nil) end),
    Reader = spawn(fun() -> al_apply(fun() -> transport_watch(Tr),
    h2_cli_reader_loop(Tr, "", 16384, Cself, acr_h2_reader_window()) end, nil) end),
    h2_cli_coord_loop(
        make_h2clistate(
            Writer,
            Reader,
            Authority,
            Scheme,
            1,
            0,
            acr_h2_hpack_new(4096),
            #{},
            nil,
            #{},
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
            MaxBody,
            0,
            0,
            0
        )
    ) end, nil) end),
            make_h2client(Coord, Authority, Scheme)
    end.

%% Establish an HTTP/2 client connection over an existing pluggable H2Transport (h2c or TLS ALPN h2).
% !caps: (!io !actors)
% -spec acr_h2_connect_transport(h2transport(), string(), string()) -> h2client() | nil.
acr_h2_connect_transport(Tr, Authority, Scheme) ->
    acr_h2_connect_transport_opts(Tr, Authority, Scheme, acr_h2_default_max_body()).

%% Connect a cleartext HTTP/2 (h2c) client to host:port with an explicit response body bound.
% !caps: (!io !actors)
% -spec acr_h2_connect_opts(string(), integer(), integer()) -> h2client() | nil.
acr_h2_connect_opts(Host, Port, MaxBody) ->
    Fd = acr_net:acr_tcp_connect_opt(Host, Port, 10000),
    case (Fd =:= nil orelse Fd =:= []) of
        true -> nil;
        false ->
            acr_h2_connect_transport_opts(
                acr_h2_tcp_transport(Fd),
                (Host ++ ":" ++ al_str(Port)),
                "http",
                MaxBody
            )
    end.

%% Connect a cleartext HTTP/2 (h2c) client to host:port over ACR non-blocking TCP.
% !caps: (!io !actors)
% -spec acr_h2_connect(string(), integer()) -> h2client() | nil.
acr_h2_connect(Host, Port) ->
    acr_h2_connect_opts(Host, Port, acr_h2_default_max_body()).

%% Start an asynchronous HTTP/2 request on client, returning an H2StreamHandle immediately.
% !caps: !actors
% -spec acr_h2_request_async(h2client(), string(), string(), #{string() => string()}, string()) -> h2streamhandle().
acr_h2_request_async(Client, Method, Path, Headers, Body) ->
    Me = self(),
    Coord = h2client_coord(Client),
    (Coord ! {h2clireq, Me, Method, Path, Headers, Body}),
    Sid = receive
        {h2streamstarted, From, S} when (From =:= Coord) -> S
    after 10000 ->
        -1
    end,
    make_h2streamhandle(Sid, Coord).

%% Wait up to timeout-ms for an asynchronous HTTP/2 stream handle to complete (the handle stays usable).
% !caps: !actors
% -spec acr_h2_await(h2streamhandle(), integer()) -> h2result().
acr_h2_await(Handle, TimeoutMs) ->
    Sid = h2streamhandle_stream_id(Handle),
    Coord = h2streamhandle_coord(Handle),
    case (Sid < 0) of
        true -> {h2err, "stream failed to start"};
        false ->
            receive
                {h2streamdone, From, Rsid, Res} when ((From =:= Coord) andalso (Rsid =:= Sid)) -> Res
            after TimeoutMs ->
                {h2err, "request timeout"}
            end
    end.

%% Perform a synchronous request with a deadline; on timeout the stream is cancelled (RST_STREAM
%% CANCEL or dequeued) so no orphaned stream state remains.
% !caps: !actors
% -spec acr_h2_request_timeout(h2client(), string(), string(), #{string() => string()}, string(), integer()) -> h2result().
acr_h2_request_timeout(Client, Method, Path, Headers, Body, TimeoutMs) ->
    H = acr_h2_request_async(Client, Method, Path, Headers, Body),
    R = acr_h2_await(H, TimeoutMs),
    case R of
        {h2err, D} -> case ((D =:= "request timeout") andalso (h2streamhandle_stream_id(H) >= 0)) of
            true -> (h2streamhandle_coord(H) ! {h2clicancel, h2streamhandle_stream_id(H)});
            false -> nil
        end,
        R;
        _ -> R
    end.

%% Perform a synchronous HTTP/2 request on client (30 s deadline) and return its H2Result.
% !caps: !actors
% -spec acr_h2_request(h2client(), string(), string(), #{string() => string()}, string()) -> h2result().
acr_h2_request(Client, Method, Path, Headers, Body) ->
    acr_h2_request_timeout(Client, Method, Path, Headers, Body, 30000).

%% Cancel an active or queued client stream (RST_STREAM err-code, e.g. 8 for CANCEL, when open);
%% returns nil for unknown or already finished streams.
% !caps: !actors
% -spec acr_h2_reset_stream(h2client(), integer(), integer()) -> boolean().
acr_h2_reset_stream(Client, StreamId, ErrCode) ->
    Me = self(),
    Coord = h2client_coord(Client),
    (Coord ! {h2clireset, Me, StreamId, ErrCode}),
    receive
        {h2resetans, From, Ok} when (From =:= Coord) -> Ok
    after 5000 ->
        nil
    end.

%% Send an HTTP/2 PING with an 8-byte opaque payload and wait up to timeout-ms for its ACK; returns
%% nil on timeout (the waiter is then marked stale), when the same payload is still outstanding, or
%% when 64 pings are already outstanding.
% !caps: !actors
% -spec acr_h2_ping(h2client(), string(), integer()) -> string() | nil.
acr_h2_ping(Client, Opaque8, TimeoutMs) ->
    case (not (al_len(Opaque8) =:= 8)) of
        true -> nil;
        false ->
            Me = self(),
            Coord = h2client_coord(Client),
            (Coord ! {h2cliping, Me, Opaque8}),
            Tok = receive
                {h2pingstarted, From, Tk} when (From =:= Coord) -> Tk
            after 5000 ->
                -1
            end,
            case (Tok < 0) of
                true -> nil;
                false ->
                    receive
                        {h2pingans, From_1, Tk_1, Ans} when ((From_1 =:= Coord) andalso (Tk_1 =:= Tok)) -> Ans
                    after TimeoutMs ->
                        (Coord ! {h2clipingcancel, Tok}),
                        nil
                    end
            end
    end.

%% Gracefully close an HTTP/2 client connection by sending GOAWAY(NO_ERROR) and closing transport;
%% returns nil at once when the connection already ended (coordinator down).
% !caps: !actors
% -spec acr_h2_close(h2client()) -> boolean().
acr_h2_close(Client) ->
    Me = self(),
    Coord = h2client_coord(Client),
    erlang:monitor(process, Coord),
    (Coord ! {h2cliclose, Me}),
    receive
        {h2closeans, From, Ok} when (From =:= Coord) -> Ok;
        [down, P, _] when (P =:= Coord) -> nil
    after 5000 ->
        nil
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

