% [Alien pure view (erlang) | 252 fns, 28 structs | 121 effectful]
% effects: spawn=12
-module(acr_grpc).
-export([grpc_ok/0, grpc_cancelled/0, grpc_unknown/0, grpc_invalid_argument/0, grpc_deadline_exceeded/0, grpc_not_found/0, grpc_already_exists/0, grpc_permission_denied/0, grpc_resource_exhausted/0, grpc_failed_precondition/0, grpc_aborted/0, grpc_out_of_range/0, grpc_unimplemented/0, grpc_internal/0, grpc_unavailable/0, grpc_data_loss/0, grpc_unauthenticated/0, grpc_status_name/1, grpc_code/1, grpc_pct_encode/1, grpc_pct_decode/1, grpc_base64_encode/1, grpc_base64_decode/1, grpc_parse_timeout/1, grpc_format_timeout/1, grpc_http_status_to_code/1, grpc_binary_metadata_values/2, grpc_reply_full/4, grpc_ok/1, grpc_error/2, grpc_status_ok/0, grpc_status_error/2, grpc_new_routes/0, grpc_route_unary/4, grpc_route_stream/4, grpc_default_server_opts/0, grpc_max_message/0, grpc_h2_tls_transport/1, grpc_h2_start_tls/4, grpc_h2_connect_tls/4, grpc_h2_tls_rekey/2, grpc_dispatch_unary/5, grpc_dispatch_stream/5, grpc_emit/2, grpc_server_start_dispatch_opts/4, grpc_server_start_opts/3, grpc_server_start/2, grpc_server_start_dispatch_tls_opts/7, grpc_server_start_tls_opts/6, grpc_server_start_tls/5, grpc_server_port/1, grpc_server_stop/1, grpc_connect/2, grpc_connect_tls/4, grpc_call_raw/5, grpc_call_stream/6, grpc_call/6, grpc_rekey/2, grpc_close/1]).
-export_type([gsdispatchof/0, gshs/0]).

%% An established TLS 1.3 ALPN h2 link: the actor-backed H2 transport, the writer's control handle,
%% and the negotiated cipher suite, ALPN protocol and peer certificate (DER, "" when none).
-record(grpctlslink, {transport, ctl, cipher, alpn, peer_cert}).

%% Unary handler result: response message bytes (sent only when status is GRPC-OK), status code,
%% status message, and custom trailing metadata.
-record(grpcreply, {payload, status, message, trailers}).

%% Final status of a server-streaming handler (its messages were already sent by emit).
-record(grpcstatus, {status, message, trailers}).

%% Handle given to a server-streaming handler for sending response messages with grpc-emit.
-record(grpcemitter, {coord, sid, me}).

%% Route tables keyed by "/<service>/<method>" for unary and server-streaming methods.
-record(grpcroutes, {unary, stream}).

%% Outcome of a unary call: status code, decoded grpc-message, response message bytes ("" unless OK),
%% initial response headers, and trailers (empty for trailers-only responses).
-record(grpcresponse, {status, message, payload, headers, trailers}).

%% Outcome of a server-streaming call: like GrpcResponse but with every received message in order.
-record(grpcstreamresponse, {status, message, messages, headers, trailers}).

%% Server bounds: message sizes (clamped to the 16 MiB framing limit), streams per connection, RPC
%% lifetime (0 = only grpc-timeout), acceptors (kept for compatibility; TLS servers now run one accept
%% loop with a handshake actor per socket, at most 256 at once), handshake timeout, and the idle budget:
%% a connection with no running handler that makes no request or response progress for idle-ms is
%% closed with GOAWAY, and a stalled incomplete request is cancelled. 256 live connections per server.
-record(grpcserveropts, {max_recv, max_send, max_streams, max_handler_ms, acceptors, handshake_ms, idle_ms}).

%% A connected gRPC client: the multiplexed HTTP/2 client, its transport, the TLS control handle (nil
%% for h2c), and the negotiated TLS metadata (cipher 0 and "" fields for h2c).
-record(grpcclient, {h2, transport, ctl, authority, cipher, alpn, peer_cert}).

%% Running gRPC server handle.
-record(grpcserver, {lfd, port, mgr}).

%% Per-stream server state: request path, headers and body chunks, receive window accounting,
%% dispatch and watcher, send window, queued response bytes, pending trailers, an emit waiter, the
%% RPC deadline, and when the stream last received request bytes (for stalled-request cancellation).
-record(gsstream, {path, headers, chunks, recv_bytes, recv_win, unacked, remote_closed, watcher, send_win, resp_started, out, out_off, out_bytes, trailers, finished, waiter, deadline, rx_at}).

%% Server connection coordinator state threaded through its actor loop; wbuf holds wire bytes
%% (newest first) written once per handled message. progress-at is the last progress event (first
%% SETTINGS, handler start or finish, response DATA, or gs-rx-unit request body bytes); activity counts
%% those events and rx-progress the body bytes since the last unit. watchers holds every live handler
%% watcher, including cancelled ones.
-record(gsconn, {tr, dec, enc, streams, last_sid, cont_sid, cont_chunks, cont_es, conn_recv_win, conn_unacked, conn_send_win, peer_init_win, peer_max_frame, got_settings, goaway_in, wbuf, routes_dispatch, routes_paths, opts, peer_cert, preface_until, cont_at, progress_at, activity, rx_progress, watchers}).

%% Validated request header block: err is "" when well-formed.
-record(gsreqhdrs, {err, pseudo, headers}).

%% Result of applying a SETTINGS payload: err is 0 or an HTTP/2 error code.
-record(gsset, {err, st}).

%% Result of one round-robin DATA drain pass.
-record(gspass, {st, progressed}).

%% A single TLS application direction; each actor owns only its own record keys and sequence.
-record(grpctlsdir, {secret, key, iv, seq_hi, seq_lo}).

%% A bounded in-progress post-handshake message, with fragments held newest first.
-record(grpctlspost, {parts, have, need}).

%% Server manager state: routes, bounds, live connections, and the count of acceptor loops (the h2c
%% accept loop or the TLS handshake pool) that have not reported done.
-record(gsmgr, {routes_dispatch, routes_paths, opts, conns, loops}).

%% Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol.
%% -type grpctlsctl() :: {grpctlskeyupdate, boolean()} | {grpctlspeerupdated}.

%% Unary method implementation: (request bytes, metadata) -> GrpcReply.
%% -type grpcunaryfn() :: fun((string(), #{string() => string()}) -> grpcreply()).

%% Server-streaming method implementation: (request bytes, metadata, emitter) -> GrpcStatus.
%% -type grpcstreamfn() :: fun((string(), #{string() => string()}, grpcemitter()) -> grpcstatus()).

%% Messages handled by a server connection coordinator: frames and end-of-input from its reader,
%% streamed messages and final statuses from handler actors, and the stop signal.
%% -type gsmsg() :: {gsinframe, acr_h2:h2frame(), integer()} | {gsinend, integer(), string()} | {gsemit, integer(), string(), pid(), integer()} | {gsemitcancel, integer(), integer()} | {gsfinish, integer(), integer(), string(), string(), boolean(), #{string() => string()}} | {gsstop}.

%% Acknowledgement to a streaming handler's emit: t once the message is queued within the bound.
%% -type gsack() :: {gsackok, integer(), boolean()}.

%% The coordinator admits just one frame at a time from the reader.
%% -type gsreadack() :: {gsreadnext}.

%% Messages to a handler watcher: the handler finished, or the stream was cancelled.
%% -type gswatchmsg() :: {gshandlerfin} | {gswatchcancel}.

%% Messages handled by the server manager actor that owns every live connection.
%% -type gsmgrmsg() :: {gsmgraccept, acr_h2:h2transport(), string(), pid(), integer()} | {gsmgracceptordone} | {gsmgrstop, pid()}.

%% Report from a TLS handshake actor to its accept loop: its socket is no longer the loop's to close.
%% -type gspoolmsg() :: {gshsdone, pid()}.

%% Acknowledgement transfers transport ownership; the acceptor closes on refusal or timeout.
%% -type gsacceptack() :: {gsacceptacked, integer(), boolean()}.

%% Reply from the server manager once shutdown completed.
%% -type gsmgrreply() :: {gsmgrstopped, boolean()}.

%% Dispatch thunk of a running server: starts the method registered at path for one stream, in the
%% handler actor itself. The !e parameter publishes the route table's handler capabilities, so the
%% whole connection engine starts handlers statically instead of through a dynamic call.
-type gsdispatchof() :: fun((pid(), integer(), string(), string(), #{string() => string()}) -> boolean()).

%% Live connections: coordinator pid to its transport (closed by the manager if the coordinator crashes).
%% -type gsconns() :: #{pid() => acr_h2:h2transport()}.

%% In-flight TLS handshakes: handshake actor to the accepted socket the loop still owns.
-type gshs() :: #{pid() => integer()}.

%% One-shot replies isolate late admission, completion and reset messages from the next call.
%% -type grpccallreply() :: {grpccalldone, pid(), acr_h2:h2result()}.

% module acr_grpc

%% gRPC status 0: the call completed successfully.
% -spec grpc_ok() -> integer().
grpc_ok() ->
    0.

%% gRPC status 1: the call was cancelled (typically by the caller).
% -spec grpc_cancelled() -> integer().
grpc_cancelled() ->
    1.

%% gRPC status 2: unknown error (also used for unmapped HTTP statuses and crashed handlers).
% -spec grpc_unknown() -> integer().
grpc_unknown() ->
    2.

%% gRPC status 3: the client supplied an invalid argument.
% -spec grpc_invalid_argument() -> integer().
grpc_invalid_argument() ->
    3.

%% gRPC status 4: the deadline expired before the call completed.
% -spec grpc_deadline_exceeded() -> integer().
grpc_deadline_exceeded() ->
    4.

%% gRPC status 5: a requested entity was not found.
% -spec grpc_not_found() -> integer().
grpc_not_found() ->
    5.

%% gRPC status 6: the entity the client tried to create already exists.
% -spec grpc_already_exists() -> integer().
grpc_already_exists() ->
    6.

%% gRPC status 7: the caller lacks permission for the operation.
% -spec grpc_permission_denied() -> integer().
grpc_permission_denied() ->
    7.

%% gRPC status 8: a resource (such as the message size bound) was exhausted.
% -spec grpc_resource_exhausted() -> integer().
grpc_resource_exhausted() ->
    8.

%% gRPC status 9: the system is not in a state required for the operation.
% -spec grpc_failed_precondition() -> integer().
grpc_failed_precondition() ->
    9.

%% gRPC status 10: the operation was aborted (concurrency conflict).
% -spec grpc_aborted() -> integer().
grpc_aborted() ->
    10.

%% gRPC status 11: the operation was attempted past the valid range.
% -spec grpc_out_of_range() -> integer().
grpc_out_of_range() ->
    11.

%% gRPC status 12: the method is not implemented or not registered.
% -spec grpc_unimplemented() -> integer().
grpc_unimplemented() ->
    12.

%% gRPC status 13: an internal invariant (including wire framing) was broken.
% -spec grpc_internal() -> integer().
grpc_internal() ->
    13.

%% gRPC status 14: the service is unavailable (transport failure, refused stream, GOAWAY).
% -spec grpc_unavailable() -> integer().
grpc_unavailable() ->
    14.

%% gRPC status 15: unrecoverable data loss or corruption.
% -spec grpc_data_loss() -> integer().
grpc_data_loss() ->
    15.

%% gRPC status 16: the request lacks valid authentication credentials.
% -spec grpc_unauthenticated() -> integer().
grpc_unauthenticated() ->
    16.

%% Canonical upper-case name of a gRPC status code, or "CODE_<n>" for codes outside 0..16.
% -spec grpc_status_name(integer()) -> string().
grpc_status_name(Code) ->
    Names = [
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
    ],
    case ((Code >= 0) andalso (Code =< 16)) of
        true -> al_nth(Code, Names);
        false -> ("CODE_" ++ al_str(Code))
    end.

%% Status code for a lowercase symbol name ('ok, 'cancelled, 'unknown, 'invalid-argument,
%% 'deadline-exceeded, 'not-found, ..., 'unauthenticated), or -1 for an unknown name.
% -spec grpc_code(atom()) -> integer().
grpc_code(Name) ->
    Names = [
        ok,
        cancelled,
        unknown,
        'invalid-argument',
        'deadline-exceeded',
        'not-found',
        'already-exists',
        'permission-denied',
        'resource-exhausted',
        'failed-precondition',
        aborted,
        'out-of-range',
        unimplemented,
        internal,
        unavailable,
        'data-loss',
        unauthenticated
    ],
    code_index(Names, Name, 0).

%% Position of name in names from i, or -1.
% local
% -spec code_index(list(atom()), atom(), integer()) -> integer().
code_index(Names, Name, I) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> -1;
        false -> case (al_car(Names) =:= Name) of
            true -> I;
            false -> code_index(al_cdr(Names), Name, al_wrap((I + 1)))
        end
    end.

make_grpctlslink(Transport, Ctl, Cipher, Alpn, PeerCert) -> #grpctlslink{transport = Transport, ctl = Ctl, cipher = Cipher, alpn = Alpn, peer_cert = PeerCert}.
grpctlslink_p(X) -> is_record(X, grpctlslink).
grpctlslink_transport(#grpctlslink{transport = Val}) -> Val.
grpctlslink_with_transport(Rec, Val) -> Rec#grpctlslink{transport = Val}.
grpctlslink_ctl(#grpctlslink{ctl = Val}) -> Val.
grpctlslink_with_ctl(Rec, Val) -> Rec#grpctlslink{ctl = Val}.
grpctlslink_cipher(#grpctlslink{cipher = Val}) -> Val.
grpctlslink_with_cipher(Rec, Val) -> Rec#grpctlslink{cipher = Val}.
grpctlslink_alpn(#grpctlslink{alpn = Val}) -> Val.
grpctlslink_with_alpn(Rec, Val) -> Rec#grpctlslink{alpn = Val}.
grpctlslink_peer_cert(#grpctlslink{peer_cert = Val}) -> Val.
grpctlslink_with_peer_cert(Rec, Val) -> Rec#grpctlslink{peer_cert = Val}.

make_grpcreply(Payload, Status, Message, Trailers) -> #grpcreply{payload = Payload, status = Status, message = Message, trailers = Trailers}.
grpcreply_p(X) -> is_record(X, grpcreply).
grpcreply_payload(#grpcreply{payload = Val}) -> Val.
grpcreply_with_payload(Rec, Val) -> Rec#grpcreply{payload = Val}.
grpcreply_status(#grpcreply{status = Val}) -> Val.
grpcreply_with_status(Rec, Val) -> Rec#grpcreply{status = Val}.
grpcreply_message(#grpcreply{message = Val}) -> Val.
grpcreply_with_message(Rec, Val) -> Rec#grpcreply{message = Val}.
grpcreply_trailers(#grpcreply{trailers = Val}) -> Val.
grpcreply_with_trailers(Rec, Val) -> Rec#grpcreply{trailers = Val}.

make_grpcstatus(Status, Message, Trailers) -> #grpcstatus{status = Status, message = Message, trailers = Trailers}.
grpcstatus_p(X) -> is_record(X, grpcstatus).
grpcstatus_status(#grpcstatus{status = Val}) -> Val.
grpcstatus_with_status(Rec, Val) -> Rec#grpcstatus{status = Val}.
grpcstatus_message(#grpcstatus{message = Val}) -> Val.
grpcstatus_with_message(Rec, Val) -> Rec#grpcstatus{message = Val}.
grpcstatus_trailers(#grpcstatus{trailers = Val}) -> Val.
grpcstatus_with_trailers(Rec, Val) -> Rec#grpcstatus{trailers = Val}.

make_grpcemitter(Coord, Sid, Me) -> #grpcemitter{coord = Coord, sid = Sid, me = Me}.
grpcemitter_p(X) -> is_record(X, grpcemitter).
grpcemitter_coord(#grpcemitter{coord = Val}) -> Val.
grpcemitter_with_coord(Rec, Val) -> Rec#grpcemitter{coord = Val}.
grpcemitter_sid(#grpcemitter{sid = Val}) -> Val.
grpcemitter_with_sid(Rec, Val) -> Rec#grpcemitter{sid = Val}.
grpcemitter_me(#grpcemitter{me = Val}) -> Val.
grpcemitter_with_me(Rec, Val) -> Rec#grpcemitter{me = Val}.

make_grpcroutes(Unary, Stream) -> #grpcroutes{unary = Unary, stream = Stream}.
grpcroutes_p(X) -> is_record(X, grpcroutes).
grpcroutes_unary(#grpcroutes{unary = Val}) -> Val.
grpcroutes_with_unary(Rec, Val) -> Rec#grpcroutes{unary = Val}.
grpcroutes_stream(#grpcroutes{stream = Val}) -> Val.
grpcroutes_with_stream(Rec, Val) -> Rec#grpcroutes{stream = Val}.

make_grpcresponse(Status, Message, Payload, Headers, Trailers) -> #grpcresponse{status = Status, message = Message, payload = Payload, headers = Headers, trailers = Trailers}.
grpcresponse_p(X) -> is_record(X, grpcresponse).
grpcresponse_status(#grpcresponse{status = Val}) -> Val.
grpcresponse_with_status(Rec, Val) -> Rec#grpcresponse{status = Val}.
grpcresponse_message(#grpcresponse{message = Val}) -> Val.
grpcresponse_with_message(Rec, Val) -> Rec#grpcresponse{message = Val}.
grpcresponse_payload(#grpcresponse{payload = Val}) -> Val.
grpcresponse_with_payload(Rec, Val) -> Rec#grpcresponse{payload = Val}.
grpcresponse_headers(#grpcresponse{headers = Val}) -> Val.
grpcresponse_with_headers(Rec, Val) -> Rec#grpcresponse{headers = Val}.
grpcresponse_trailers(#grpcresponse{trailers = Val}) -> Val.
grpcresponse_with_trailers(Rec, Val) -> Rec#grpcresponse{trailers = Val}.

make_grpcstreamresponse(Status, Message, Messages, Headers, Trailers) -> #grpcstreamresponse{status = Status, message = Message, messages = Messages, headers = Headers, trailers = Trailers}.
grpcstreamresponse_p(X) -> is_record(X, grpcstreamresponse).
grpcstreamresponse_status(#grpcstreamresponse{status = Val}) -> Val.
grpcstreamresponse_with_status(Rec, Val) -> Rec#grpcstreamresponse{status = Val}.
grpcstreamresponse_message(#grpcstreamresponse{message = Val}) -> Val.
grpcstreamresponse_with_message(Rec, Val) -> Rec#grpcstreamresponse{message = Val}.
grpcstreamresponse_messages(#grpcstreamresponse{messages = Val}) -> Val.
grpcstreamresponse_with_messages(Rec, Val) -> Rec#grpcstreamresponse{messages = Val}.
grpcstreamresponse_headers(#grpcstreamresponse{headers = Val}) -> Val.
grpcstreamresponse_with_headers(Rec, Val) -> Rec#grpcstreamresponse{headers = Val}.
grpcstreamresponse_trailers(#grpcstreamresponse{trailers = Val}) -> Val.
grpcstreamresponse_with_trailers(Rec, Val) -> Rec#grpcstreamresponse{trailers = Val}.

make_grpcserveropts(MaxRecv, MaxSend, MaxStreams, MaxHandlerMs, Acceptors, HandshakeMs, IdleMs) -> #grpcserveropts{max_recv = MaxRecv, max_send = MaxSend, max_streams = MaxStreams, max_handler_ms = MaxHandlerMs, acceptors = Acceptors, handshake_ms = HandshakeMs, idle_ms = IdleMs}.
grpcserveropts_p(X) -> is_record(X, grpcserveropts).
grpcserveropts_max_recv(#grpcserveropts{max_recv = Val}) -> Val.
grpcserveropts_with_max_recv(Rec, Val) -> Rec#grpcserveropts{max_recv = Val}.
grpcserveropts_max_send(#grpcserveropts{max_send = Val}) -> Val.
grpcserveropts_with_max_send(Rec, Val) -> Rec#grpcserveropts{max_send = Val}.
grpcserveropts_max_streams(#grpcserveropts{max_streams = Val}) -> Val.
grpcserveropts_with_max_streams(Rec, Val) -> Rec#grpcserveropts{max_streams = Val}.
grpcserveropts_max_handler_ms(#grpcserveropts{max_handler_ms = Val}) -> Val.
grpcserveropts_with_max_handler_ms(Rec, Val) -> Rec#grpcserveropts{max_handler_ms = Val}.
grpcserveropts_acceptors(#grpcserveropts{acceptors = Val}) -> Val.
grpcserveropts_with_acceptors(Rec, Val) -> Rec#grpcserveropts{acceptors = Val}.
grpcserveropts_handshake_ms(#grpcserveropts{handshake_ms = Val}) -> Val.
grpcserveropts_with_handshake_ms(Rec, Val) -> Rec#grpcserveropts{handshake_ms = Val}.
grpcserveropts_idle_ms(#grpcserveropts{idle_ms = Val}) -> Val.
grpcserveropts_with_idle_ms(Rec, Val) -> Rec#grpcserveropts{idle_ms = Val}.

make_grpcclient(H2, Transport, Ctl, Authority, Cipher, Alpn, PeerCert) -> #grpcclient{h2 = H2, transport = Transport, ctl = Ctl, authority = Authority, cipher = Cipher, alpn = Alpn, peer_cert = PeerCert}.
grpcclient_p(X) -> is_record(X, grpcclient).
grpcclient_h2(#grpcclient{h2 = Val}) -> Val.
grpcclient_with_h2(Rec, Val) -> Rec#grpcclient{h2 = Val}.
grpcclient_transport(#grpcclient{transport = Val}) -> Val.
grpcclient_with_transport(Rec, Val) -> Rec#grpcclient{transport = Val}.
grpcclient_ctl(#grpcclient{ctl = Val}) -> Val.
grpcclient_with_ctl(Rec, Val) -> Rec#grpcclient{ctl = Val}.
grpcclient_authority(#grpcclient{authority = Val}) -> Val.
grpcclient_with_authority(Rec, Val) -> Rec#grpcclient{authority = Val}.
grpcclient_cipher(#grpcclient{cipher = Val}) -> Val.
grpcclient_with_cipher(Rec, Val) -> Rec#grpcclient{cipher = Val}.
grpcclient_alpn(#grpcclient{alpn = Val}) -> Val.
grpcclient_with_alpn(Rec, Val) -> Rec#grpcclient{alpn = Val}.
grpcclient_peer_cert(#grpcclient{peer_cert = Val}) -> Val.
grpcclient_with_peer_cert(Rec, Val) -> Rec#grpcclient{peer_cert = Val}.

make_grpcserver(Lfd, Port, Mgr) -> #grpcserver{lfd = Lfd, port = Port, mgr = Mgr}.
grpcserver_p(X) -> is_record(X, grpcserver).
grpcserver_lfd(#grpcserver{lfd = Val}) -> Val.
grpcserver_with_lfd(Rec, Val) -> Rec#grpcserver{lfd = Val}.
grpcserver_port(#grpcserver{port = Val}) -> Val.
grpcserver_with_port(Rec, Val) -> Rec#grpcserver{port = Val}.
grpcserver_mgr(#grpcserver{mgr = Val}) -> Val.
grpcserver_with_mgr(Rec, Val) -> Rec#grpcserver{mgr = Val}.

make_gsstream(Path, Headers, Chunks, RecvBytes, RecvWin, Unacked, RemoteClosed, Watcher, SendWin, RespStarted, Out, OutOff, OutBytes, Trailers, Finished, Waiter, Deadline, RxAt) -> #gsstream{path = Path, headers = Headers, chunks = Chunks, recv_bytes = RecvBytes, recv_win = RecvWin, unacked = Unacked, remote_closed = RemoteClosed, watcher = Watcher, send_win = SendWin, resp_started = RespStarted, out = Out, out_off = OutOff, out_bytes = OutBytes, trailers = Trailers, finished = Finished, waiter = Waiter, deadline = Deadline, rx_at = RxAt}.
gsstream_p(X) -> is_record(X, gsstream).
gsstream_path(#gsstream{path = Val}) -> Val.
gsstream_with_path(Rec, Val) -> Rec#gsstream{path = Val}.
gsstream_headers(#gsstream{headers = Val}) -> Val.
gsstream_with_headers(Rec, Val) -> Rec#gsstream{headers = Val}.
gsstream_chunks(#gsstream{chunks = Val}) -> Val.
gsstream_with_chunks(Rec, Val) -> Rec#gsstream{chunks = Val}.
gsstream_recv_bytes(#gsstream{recv_bytes = Val}) -> Val.
gsstream_with_recv_bytes(Rec, Val) -> Rec#gsstream{recv_bytes = Val}.
gsstream_recv_win(#gsstream{recv_win = Val}) -> Val.
gsstream_with_recv_win(Rec, Val) -> Rec#gsstream{recv_win = Val}.
gsstream_unacked(#gsstream{unacked = Val}) -> Val.
gsstream_with_unacked(Rec, Val) -> Rec#gsstream{unacked = Val}.
gsstream_remote_closed(#gsstream{remote_closed = Val}) -> Val.
gsstream_with_remote_closed(Rec, Val) -> Rec#gsstream{remote_closed = Val}.
gsstream_watcher(#gsstream{watcher = Val}) -> Val.
gsstream_with_watcher(Rec, Val) -> Rec#gsstream{watcher = Val}.
gsstream_send_win(#gsstream{send_win = Val}) -> Val.
gsstream_with_send_win(Rec, Val) -> Rec#gsstream{send_win = Val}.
gsstream_resp_started(#gsstream{resp_started = Val}) -> Val.
gsstream_with_resp_started(Rec, Val) -> Rec#gsstream{resp_started = Val}.
gsstream_out(#gsstream{out = Val}) -> Val.
gsstream_with_out(Rec, Val) -> Rec#gsstream{out = Val}.
gsstream_out_off(#gsstream{out_off = Val}) -> Val.
gsstream_with_out_off(Rec, Val) -> Rec#gsstream{out_off = Val}.
gsstream_out_bytes(#gsstream{out_bytes = Val}) -> Val.
gsstream_with_out_bytes(Rec, Val) -> Rec#gsstream{out_bytes = Val}.
gsstream_trailers(#gsstream{trailers = Val}) -> Val.
gsstream_with_trailers(Rec, Val) -> Rec#gsstream{trailers = Val}.
gsstream_finished(#gsstream{finished = Val}) -> Val.
gsstream_with_finished(Rec, Val) -> Rec#gsstream{finished = Val}.
gsstream_waiter(#gsstream{waiter = Val}) -> Val.
gsstream_with_waiter(Rec, Val) -> Rec#gsstream{waiter = Val}.
gsstream_deadline(#gsstream{deadline = Val}) -> Val.
gsstream_with_deadline(Rec, Val) -> Rec#gsstream{deadline = Val}.
gsstream_rx_at(#gsstream{rx_at = Val}) -> Val.
gsstream_with_rx_at(Rec, Val) -> Rec#gsstream{rx_at = Val}.

make_gsconn(Tr, Dec, Enc, Streams, LastSid, ContSid, ContChunks, ContEs, ConnRecvWin, ConnUnacked, ConnSendWin, PeerInitWin, PeerMaxFrame, GotSettings, GoawayIn, Wbuf, RoutesDispatch, RoutesPaths, Opts, PeerCert, PrefaceUntil, ContAt, ProgressAt, Activity, RxProgress, Watchers) -> #gsconn{tr = Tr, dec = Dec, enc = Enc, streams = Streams, last_sid = LastSid, cont_sid = ContSid, cont_chunks = ContChunks, cont_es = ContEs, conn_recv_win = ConnRecvWin, conn_unacked = ConnUnacked, conn_send_win = ConnSendWin, peer_init_win = PeerInitWin, peer_max_frame = PeerMaxFrame, got_settings = GotSettings, goaway_in = GoawayIn, wbuf = Wbuf, routes_dispatch = RoutesDispatch, routes_paths = RoutesPaths, opts = Opts, peer_cert = PeerCert, preface_until = PrefaceUntil, cont_at = ContAt, progress_at = ProgressAt, activity = Activity, rx_progress = RxProgress, watchers = Watchers}.
gsconn_p(X) -> is_record(X, gsconn).
gsconn_tr(#gsconn{tr = Val}) -> Val.
gsconn_with_tr(Rec, Val) -> Rec#gsconn{tr = Val}.
gsconn_dec(#gsconn{dec = Val}) -> Val.
gsconn_with_dec(Rec, Val) -> Rec#gsconn{dec = Val}.
gsconn_enc(#gsconn{enc = Val}) -> Val.
gsconn_with_enc(Rec, Val) -> Rec#gsconn{enc = Val}.
gsconn_streams(#gsconn{streams = Val}) -> Val.
gsconn_with_streams(Rec, Val) -> Rec#gsconn{streams = Val}.
gsconn_last_sid(#gsconn{last_sid = Val}) -> Val.
gsconn_with_last_sid(Rec, Val) -> Rec#gsconn{last_sid = Val}.
gsconn_cont_sid(#gsconn{cont_sid = Val}) -> Val.
gsconn_with_cont_sid(Rec, Val) -> Rec#gsconn{cont_sid = Val}.
gsconn_cont_chunks(#gsconn{cont_chunks = Val}) -> Val.
gsconn_with_cont_chunks(Rec, Val) -> Rec#gsconn{cont_chunks = Val}.
gsconn_cont_es(#gsconn{cont_es = Val}) -> Val.
gsconn_with_cont_es(Rec, Val) -> Rec#gsconn{cont_es = Val}.
gsconn_conn_recv_win(#gsconn{conn_recv_win = Val}) -> Val.
gsconn_with_conn_recv_win(Rec, Val) -> Rec#gsconn{conn_recv_win = Val}.
gsconn_conn_unacked(#gsconn{conn_unacked = Val}) -> Val.
gsconn_with_conn_unacked(Rec, Val) -> Rec#gsconn{conn_unacked = Val}.
gsconn_conn_send_win(#gsconn{conn_send_win = Val}) -> Val.
gsconn_with_conn_send_win(Rec, Val) -> Rec#gsconn{conn_send_win = Val}.
gsconn_peer_init_win(#gsconn{peer_init_win = Val}) -> Val.
gsconn_with_peer_init_win(Rec, Val) -> Rec#gsconn{peer_init_win = Val}.
gsconn_peer_max_frame(#gsconn{peer_max_frame = Val}) -> Val.
gsconn_with_peer_max_frame(Rec, Val) -> Rec#gsconn{peer_max_frame = Val}.
gsconn_got_settings(#gsconn{got_settings = Val}) -> Val.
gsconn_with_got_settings(Rec, Val) -> Rec#gsconn{got_settings = Val}.
gsconn_goaway_in(#gsconn{goaway_in = Val}) -> Val.
gsconn_with_goaway_in(Rec, Val) -> Rec#gsconn{goaway_in = Val}.
gsconn_wbuf(#gsconn{wbuf = Val}) -> Val.
gsconn_with_wbuf(Rec, Val) -> Rec#gsconn{wbuf = Val}.
gsconn_routes_dispatch(#gsconn{routes_dispatch = Val}) -> Val.
gsconn_with_routes_dispatch(Rec, Val) -> Rec#gsconn{routes_dispatch = Val}.
gsconn_routes_paths(#gsconn{routes_paths = Val}) -> Val.
gsconn_with_routes_paths(Rec, Val) -> Rec#gsconn{routes_paths = Val}.
gsconn_opts(#gsconn{opts = Val}) -> Val.
gsconn_with_opts(Rec, Val) -> Rec#gsconn{opts = Val}.
gsconn_peer_cert(#gsconn{peer_cert = Val}) -> Val.
gsconn_with_peer_cert(Rec, Val) -> Rec#gsconn{peer_cert = Val}.
gsconn_preface_until(#gsconn{preface_until = Val}) -> Val.
gsconn_with_preface_until(Rec, Val) -> Rec#gsconn{preface_until = Val}.
gsconn_cont_at(#gsconn{cont_at = Val}) -> Val.
gsconn_with_cont_at(Rec, Val) -> Rec#gsconn{cont_at = Val}.
gsconn_progress_at(#gsconn{progress_at = Val}) -> Val.
gsconn_with_progress_at(Rec, Val) -> Rec#gsconn{progress_at = Val}.
gsconn_activity(#gsconn{activity = Val}) -> Val.
gsconn_with_activity(Rec, Val) -> Rec#gsconn{activity = Val}.
gsconn_rx_progress(#gsconn{rx_progress = Val}) -> Val.
gsconn_with_rx_progress(Rec, Val) -> Rec#gsconn{rx_progress = Val}.
gsconn_watchers(#gsconn{watchers = Val}) -> Val.
gsconn_with_watchers(Rec, Val) -> Rec#gsconn{watchers = Val}.

make_gsreqhdrs(Err, Pseudo, Headers) -> #gsreqhdrs{err = Err, pseudo = Pseudo, headers = Headers}.
gsreqhdrs_p(X) -> is_record(X, gsreqhdrs).
gsreqhdrs_err(#gsreqhdrs{err = Val}) -> Val.
gsreqhdrs_with_err(Rec, Val) -> Rec#gsreqhdrs{err = Val}.
gsreqhdrs_pseudo(#gsreqhdrs{pseudo = Val}) -> Val.
gsreqhdrs_with_pseudo(Rec, Val) -> Rec#gsreqhdrs{pseudo = Val}.
gsreqhdrs_headers(#gsreqhdrs{headers = Val}) -> Val.
gsreqhdrs_with_headers(Rec, Val) -> Rec#gsreqhdrs{headers = Val}.

make_gsset(Err, St) -> #gsset{err = Err, st = St}.
gsset_p(X) -> is_record(X, gsset).
gsset_err(#gsset{err = Val}) -> Val.
gsset_with_err(Rec, Val) -> Rec#gsset{err = Val}.
gsset_st(#gsset{st = Val}) -> Val.
gsset_with_st(Rec, Val) -> Rec#gsset{st = Val}.

make_gspass(St, Progressed) -> #gspass{st = St, progressed = Progressed}.
gspass_p(X) -> is_record(X, gspass).
gspass_st(#gspass{st = Val}) -> Val.
gspass_with_st(Rec, Val) -> Rec#gspass{st = Val}.
gspass_progressed(#gspass{progressed = Val}) -> Val.
gspass_with_progressed(Rec, Val) -> Rec#gspass{progressed = Val}.

%% Smaller of two integers.
% local
% -spec imin(integer(), integer()) -> integer().
imin(A, B) ->
    case (A < B) of
        true -> A;
        false -> B
    end.

%% Convert a monotonic deadline to a receive timeout without expiring early.
% local
% -spec ms_until(integer(), integer()) -> integer().
ms_until(Deadline, Now) ->
    case (Deadline =< Now) of
        true -> 0;
        false -> ceil_div(al_wrap((Deadline - Now)), 1000000)
    end.

%% Emit a flat concatenation of octets, most significant first, for fixed-width wire fields.
% @macro
grpc_be_bytes(Value, Width) ->
    Octets = fun(Self, I, Acc) -> case (I == Width) of
            true -> Acc;
            false ->
                V = case (I == 0) of
                    true -> Value;
                    false -> [fxshr, Value, (I * 8)]
                end,
                Self(Self, (I + 1), al_cons(['bytes-byte', [fxand, V, 255]], Acc))
        end end,
    al_cons(cat, Octets(Octets, 0, nil)).

%% Encode v as 4 big-endian bytes.
% local
% -spec u32_be(integer()) -> string().
u32_be(V) ->
    grpc_be_bytes(V, 4).

%% Encode v as 2 big-endian bytes.
% local
% -spec u16_be(integer()) -> string().
u16_be(V) ->
    grpc_be_bytes(V, 2).

%% Read a big-endian 16-bit integer at off.
% local
% -spec rd_u16(string(), integer()) -> integer().
rd_u16(S, Off) ->
    (al_wrap((al_at(S, Off) bsl 8)) bor al_at(S, al_wrap((Off + 1)))).

%% Read a big-endian 32-bit integer at off.
% local
% -spec rd_u32(string(), integer()) -> integer().
rd_u32(S, Off) ->
    (al_wrap((al_at(S, Off) bsl 24)) bor (al_wrap((al_at(S, al_wrap((Off + 1))) bsl 16)) bor (al_wrap((al_at(S, al_wrap((Off + 2))) bsl 8)) bor al_at(S, al_wrap((Off + 3)))))).

%% True when s begins with prefix.
% local
% -spec starts_with(string(), string()) -> boolean().
starts_with(S, Prefix) ->
    ((al_len(S) >= al_len(Prefix)) andalso (al_sub(S, 0, al_len(Prefix)) =:= Prefix)).

%% True when s ends with suffix.
% local
% -spec ends_with(string(), string()) -> boolean().
ends_with(S, Suffix) ->
    N = al_len(S),
    K = al_len(Suffix),
    ((N >= K) andalso (al_sub(S, al_wrap((N - K)), N) =:= Suffix)).

%% Upper-case hexadecimal digit for a nibble.
% local
% -spec hex_char(integer()) -> string().
hex_char(N) ->
    al_sub("0123456789ABCDEF", N, al_wrap((N + 1))).

%% Value of an ASCII hexadecimal digit, or -1.
% local
% -spec hex_val(integer()) -> integer().
hex_val(C) ->
    case ((C >= 48) andalso (C =< 57)) of
        true -> al_wrap((C - 48));
        false -> case ((C >= 65) andalso (C =< 70)) of
            true -> al_wrap((C - 55));
            false -> case ((C >= 97) andalso (C =< 102)) of
                true -> al_wrap((C - 87));
                false -> -1
            end
        end
    end.

%% Percent-encode bytes outside printable ASCII and '%' (gRPC grpc-message encoding), plus a leading
%% or trailing space, which RFC 9113 Section 8.2.1 forbids at the edges of a field value.
% local
% -spec pct_enc_loop(string(), integer(), integer(), list(string())) -> string().
pct_enc_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(S, I),
            pct_enc_loop(
                S,
                al_wrap((I + 1)),
                N,
                al_cons(case ((C < 32) orelse
                    (C > 126) orelse
                    (C =:= 37) orelse
                    ((C =:= 32) andalso ((I =:= 0) orelse (I =:= al_wrap((N - 1)))))) of
                    true -> ("%" ++ hex_char((C bsr 4)) ++ hex_char((C band 15)));
                    false -> al_sub(S, I, al_wrap((I + 1)))
                end, Acc)
            )
    end.

%% Percent-encode a status message for the grpc-message header.
% -spec grpc_pct_encode(string()) -> string().
grpc_pct_encode(S) ->
    pct_enc_loop(S, 0, al_len(S), nil).

%% Decode %XX escapes; malformed escapes are kept verbatim as the gRPC spec requires.
% local
% -spec pct_dec_loop(string(), integer(), integer(), list(string())) -> string().
pct_dec_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(S, I),
            case ((C =:= 37) andalso
                (al_wrap((I + 2)) < N) andalso
                (hex_val(al_at(S, al_wrap((I + 1)))) >= 0) andalso
                (hex_val(al_at(S, al_wrap((I + 2)))) >= 0)) of
                true ->
                    pct_dec_loop(
                        S,
                        al_wrap((I + 3)),
                        N,
                        al_cons(bytes_byte((al_wrap((hex_val(al_at(S, al_wrap((I + 1)))) bsl 4)) bor hex_val(al_at(S, al_wrap((I + 2)))))), Acc)
                    );
                false -> pct_dec_loop(S, al_wrap((I + 1)), N, al_cons(al_sub(S, I, al_wrap((I + 1))), Acc))
            end
    end.

%% Decode a percent-encoded grpc-message value.
% -spec grpc_pct_decode(string()) -> string().
grpc_pct_decode(S) ->
    pct_dec_loop(S, 0, al_len(S), nil).

%% The standard Base64 alphabet.
% local
% -spec b64_alpha() -> string().
b64_alpha() ->
    "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".

%% One Base64 output character for a 6-bit value.
% local
% -spec b64_char(integer()) -> string().
b64_char(V) ->
    al_sub(b64_alpha(), V, al_wrap((V + 1))).

%% Padded Base64 encoding, three input bytes per step.
% local
% -spec b64_enc_loop(string(), integer(), integer(), list(string())) -> string().
b64_enc_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            R = al_wrap((N - I)),
            B0 = al_at(S, I),
            B1 = case (R > 1) of
                true -> al_at(S, al_wrap((I + 1)));
                false -> 0
            end,
            B2 = case (R > 2) of
                true -> al_at(S, al_wrap((I + 2)));
                false -> 0
            end,
            Chunk = (b64_char((B0 bsr 2)) ++ b64_char((al_wrap(((B0 band 3) bsl 4)) bor (B1 bsr 4))) ++ case (R > 1) of
    true -> b64_char((al_wrap(((B1 band 15) bsl 2)) bor (B2 bsr 6)));
    false -> "="
end ++ case (R > 2) of
    true -> b64_char((B2 band 63));
    false -> "="
end),
            b64_enc_loop(S, al_wrap((I + 3)), N, al_cons(Chunk, Acc))
    end.

%% Base64-encode binary metadata ("-bin" header values).
% -spec grpc_base64_encode(string()) -> string().
grpc_base64_encode(S) ->
    b64_enc_loop(S, 0, al_len(S), nil).

%% Value of a standard RFC 4648 Base64 character, or -1.
% local
% -spec b64_val(integer()) -> integer().
b64_val(C) ->
    case ((C >= 65) andalso (C =< 90)) of
        true -> al_wrap((C - 65));
        false -> case ((C >= 97) andalso (C =< 122)) of
            true -> al_wrap((C - 71));
            false -> case ((C >= 48) andalso (C =< 57)) of
                true -> al_wrap((C + 4));
                false -> case (C =:= 43) of
                    true -> 62;
                    false -> case (C =:= 47) of
                        true -> 63;
                        false -> -1
                    end
                end
            end
        end
    end.

%% Decode Base64 sextets from i, accumulating bits; nil on any invalid character.
% local
% -spec b64_dec_loop(string(), integer(), integer(), integer(), integer(), list(string())) -> string() | nil.
b64_dec_loop(S, I, N, Bits, Nbits, Acc) ->
    case (I >= N) of
        true ->
            case ((Nbits >= 6) orelse (not ((Bits band al_wrap((al_wrap((1 bsl (Nbits band 63))) - 1))) =:= 0))) of
                true -> nil;
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            V = b64_val(al_at(S, I)),
            case (V < 0) of
                true -> nil;
                false ->
                    B = ((al_wrap((Bits bsl 6)) bor V) band 4095),
                    Nb = al_wrap((Nbits + 6)),
                    case (Nb >= 8) of
                        true ->
                            b64_dec_loop(
                                S,
                                al_wrap((I + 1)),
                                N,
                                B,
                                al_wrap((Nb - 8)),
                                al_cons(bytes_byte(((B bsr (al_wrap((Nb - 8)) band 63)) band 255)), Acc)
                            );
                        false -> b64_dec_loop(S, al_wrap((I + 1)), N, B, Nb, Acc)
                    end
            end
    end.

%% Strip trailing '=' padding (at most two) before decoding.
% local
% -spec b64_unpadded_len(string(), integer(), integer()) -> integer().
b64_unpadded_len(S, N, K) ->
    case ((N > 0) andalso (K < 2) andalso (al_at(S, al_wrap((N - 1))) =:= 61)) of
        true -> b64_unpadded_len(S, al_wrap((N - 1)), al_wrap((K + 1)));
        false -> N
    end.

%% Decode padded or unpadded Base64 (gRPC binary metadata); nil when malformed.
% -spec grpc_base64_decode(string()) -> string() | nil.
grpc_base64_decode(S) ->
    N = b64_unpadded_len(S, al_len(S), 0),
    R = al_mod(N, 4),
    Pad = al_wrap((al_len(S) - N)),
    case ((R =:= 1) orelse ((Pad > 0) andalso ((R < 2) orelse (not (Pad =:= al_wrap((4 - R))))))) of
        true -> nil;
        false -> b64_dec_loop(S, 0, N, 0, 0, nil)
    end.

%% Parse decimal digits s[i..n) into an integer; -1 when any byte is not a digit.
% local
% -spec parse_digits(string(), integer(), integer(), integer()) -> integer().
parse_digits(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> parse_digits(S, al_wrap((I + 1)), N, al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48)))));
                false -> -1
            end
    end.

%% Ceiling division for non-negative operands.
% local
% -spec ceil_div(integer(), integer()) -> integer().
ceil_div(A, B) ->
    al_wrap(al_div(al_wrap((A + al_wrap((B - 1)))), B)).

%% Parse a grpc-timeout value (1..8 ASCII digits plus unit H, M, S, m, u or n) into milliseconds,
%% rounding sub-millisecond units up; -1 when malformed.
% -spec grpc_parse_timeout(string()) -> integer().
grpc_parse_timeout(S) ->
    N = al_len(S),
    case ((N < 2) orelse (N > 9)) of
        true -> -1;
        false ->
            V = parse_digits(S, 0, al_wrap((N - 1)), 0),
            Unit = al_at(S, al_wrap((N - 1))),
            case (V < 0) of
                true -> -1;
                false -> case (Unit =:= 72) of
                    true -> al_wrap((V * 3600000));
                    false -> case (Unit =:= 77) of
                        true -> al_wrap((V * 60000));
                        false -> case (Unit =:= 83) of
                            true -> al_wrap((V * 1000));
                            false -> case (Unit =:= 109) of
                                true -> V;
                                false -> case (Unit =:= 117) of
                                    true -> ceil_div(V, 1000);
                                    false -> case (Unit =:= 110) of
                                        true -> ceil_div(V, 1000000);
                                        false -> -1
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Format a millisecond deadline as grpc-timeout ("250m", or whole seconds when too large); a non-positive
%% one is "0m" and seconds round up without overflowing, so the value is always 1..8 digits plus a unit.
% -spec grpc_format_timeout(integer()) -> string().
grpc_format_timeout(Ms) ->
    case (Ms =< 0) of
        true -> "0m";
        false -> case (Ms =< 99999999) of
            true -> (al_str(Ms) ++ "m");
            false -> (al_str(imin(
    al_wrap((al_wrap(al_div(Ms, 1000)) + case (al_mod(Ms, 1000) =:= 0) of
        true -> 0;
        false -> 1
    end)),
    99999999
)) ++ "S")
        end
    end.

%% Map a non-200 HTTP status to a gRPC code (gRPC HTTP-to-gRPC status mapping).
% -spec grpc_http_status_to_code(integer()) -> integer().
grpc_http_status_to_code(Status) ->
    case (Status =:= 400) of
        true -> 13;
        false -> case (Status =:= 401) of
            true -> 16;
            false -> case (Status =:= 403) of
                true -> 7;
                false -> case (Status =:= 404) of
                    true -> 12;
                    false -> case ((Status =:= 429) orelse (Status =:= 502) orelse (Status =:= 503) orelse (Status =:= 504)) of
                        true -> 14;
                        false -> 2
                    end
                end
            end
        end
    end.

%% True for a valid lowercase metadata name byte: a-z, 0-9, '-', '_', '.'.
% local
% -spec md_name_byte_ok(integer()) -> boolean().
md_name_byte_ok(C) ->
    (((C >= 97) andalso (C =< 122)) orelse
        ((C >= 48) andalso (C =< 57)) orelse
        (C =:= 45) orelse
        (C =:= 95) orelse
        (C =:= 46)).

%% Check every byte of a metadata name from i.
% local
% -spec md_name_loop(string(), integer(), integer()) -> boolean().
md_name_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(md_name_byte_ok(al_at(S, I))) of
            true -> md_name_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% True for a non-empty, lowercase gRPC metadata name.
% local
% -spec md_name_ok(string()) -> boolean().
md_name_ok(S) ->
    case (al_len(S) > 0) of true -> md_name_loop(S, 0, al_len(S)); false -> nil end.

%% Check every byte of an ASCII metadata value from i (printable ASCII and space only).
% local
% -spec md_value_loop(string(), integer(), integer()) -> boolean().
md_value_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case ((al_at(S, I) >= 32) andalso (al_at(S, I) =< 126)) of
            true -> md_value_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% True for a printable-ASCII metadata value.
% local
% -spec md_value_ok(string()) -> boolean().
md_value_ok(S) ->
    md_value_loop(S, 0, al_len(S)).

%% Names an application may never set as custom metadata (transport and gRPC-reserved headers).
% local
% -spec md_reserved(string()) -> boolean().
md_reserved(K) ->
    case starts_with(K, "grpc-") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((K =:= "content-type") orelse
                (K =:= "te") orelse
                (K =:= "user-agent") orelse
                (K =:= "host") orelse
                (K =:= "connection") orelse
                (K =:= "keep-alive") orelse
                (K =:= "proxy-connection") orelse
                (K =:= "transfer-encoding") orelse
                (K =:= "upgrade") orelse
                (K =:= "content-length"))
    end.

%% Encode custom metadata into wire header pairs: names are lowercased, reserved or invalid names
%% are dropped, "-bin" values are Base64-encoded, and other values have surrounding SP/HTAB trimmed
%% (RFC 9113 Section 8.2.1 forbids them on the wire) and must be printable ASCII.
% local
% -spec md_to_wire(#{string() => string()}, list(string()), list({string(), string()})) -> list({string(), string()}).
md_to_wire(Md, Keys, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K0 = al_car(Keys),
            K = string:lowercase(K0),
            V0 = maps:get(K0, Md, nil),
            Start = md_left(V0, 0, al_len(V0)),
            V = case al_truthy(ends_with(K, "-bin")) of
                true -> V0;
                false -> al_sub(V0, Start, md_right(V0, Start, al_len(V0)))
            end,
            case ((not al_truthy(md_name_ok(K))) orelse al_truthy(md_reserved(K))) of
                true -> md_to_wire(Md, al_cdr(Keys), Acc);
                false -> case al_truthy(ends_with(K, "-bin")) of
                    true -> md_to_wire(Md, al_cdr(Keys), al_cons(al_cons(K, grpc_base64_encode(V)), Acc));
                    false -> case al_truthy(md_value_ok(V)) of
                        true -> md_to_wire(Md, al_cdr(Keys), al_cons(al_cons(K, V), Acc));
                        false -> md_to_wire(Md, al_cdr(Keys), Acc)
                    end
                end
            end
    end.

%% Trim HTTP optional whitespace from the left of one metadata value.
% local
% -spec md_left(string(), integer(), integer()) -> integer().
md_left(S, I, End) ->
    case ((I < End) andalso ((al_at(S, I) =:= 32) orelse (al_at(S, I) =:= 9))) of
        true -> md_left(S, al_wrap((I + 1)), End);
        false -> I
    end.

%% Trim HTTP optional whitespace from the right of one metadata value.
% local
% -spec md_right(string(), integer(), integer()) -> integer().
md_right(S, Start, End) ->
    case ((Start < End) andalso
        ((al_at(S, al_wrap((End - 1))) =:= 32) orelse (al_at(S, al_wrap((End - 1))) =:= 9))) of
        true -> md_right(S, Start, al_wrap((End - 1)));
        false -> End
    end.

%% Decode each comma-separated binary metadata occurrence; nil if any occurrence is malformed.
% local
% -spec md_bin_decode(string(), integer(), list(string())) -> list(string()).
md_bin_decode(S, I, Acc) ->
    Comma = bytes_find_byte(S, I, 44),
    End = case (Comma < 0) of
        true -> al_len(S);
        false -> Comma
    end,
    Start = md_left(S, I, End),
    V = grpc_base64_decode(al_sub(S, Start, md_right(S, Start, End))),
    case (V =:= nil orelse V =:= []) of
        true -> nil;
        false -> case (Comma < 0) of
            true -> lists:reverse(al_cons(V, Acc));
            false -> md_bin_decode(S, al_wrap((Comma + 1)), al_cons(V, Acc))
        end
    end.

%% Use a key that cannot occur on the wire to retain repeated binary values alongside the first.
% local
% -spec md_bin_key(string()) -> string().
md_bin_key(K) ->
    (":grpc-bin:" ++ K).

%% Read all decoded occurrences of a binary metadata key, in wire order.
%% The ordinary metadata lookup still returns the first occurrence for compatibility.
% -spec grpc_binary_metadata_values(#{string() => string()}, string()) -> list(string()).
grpc_binary_metadata_values(Md, K) ->
    Multi = md_bin_key(K),
    case maps:is_key(Multi, Md) of
        true -> md_bin_decode(maps:get(Multi, Md, nil), 0, nil);
        false -> case (al_truthy(ends_with(K, "-bin")) andalso maps:is_key(K, Md)) of
            true -> [maps:get(K, Md, nil)];
            false -> nil
        end
    end.

%% Decode binary metadata, retaining repeated occurrences and dropping malformed values.
% local
% -spec md_from_wire(#{string() => string()}, list(string()), #{string() => string()}) -> #{string() => string()}.
md_from_wire(Hdrs, Keys, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            V = maps:get(K, Hdrs, nil),
            case al_truthy(ends_with(K, "-bin")) of
                true ->
                    Ds = md_bin_decode(V, 0, nil),
                    md_from_wire(
                        Hdrs,
                        al_cdr(Keys),
                        case (Ds =:= nil orelse Ds =:= []) of
                            true -> Acc;
                            false -> case al_null(al_cdr(Ds)) of
                                true -> al_put(Acc, K, al_car(Ds));
                                false -> al_put(al_put(Acc, K, al_car(Ds)), md_bin_key(K), V)
                            end
                        end
                    );
                false -> md_from_wire(Hdrs, al_cdr(Keys), al_put(Acc, K, V))
            end
    end.

%% Decode all "-bin" values of a header map.
% local
% -spec md_decode(#{string() => string()}) -> #{string() => string()}.
md_decode(Hdrs) ->
    md_from_wire(Hdrs, maps:keys(Hdrs), #{}).

%% Convert a list of header pairs into a map (later duplicates overwrite earlier ones).
% local
% -spec pairs_to_map(list({string(), string()}), #{string() => string()}) -> #{string() => string()}.
pairs_to_map(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false -> pairs_to_map(al_cdr(Ps), al_put(Acc, al_car(al_car(Ps)), al_cdr(al_car(Ps))))
    end.

%% True when a content-type names the gRPC protocol ("application/grpc", "+proto", ";params").
% local
% -spec grpc_content_type_p(string()) -> boolean().
grpc_content_type_p(Ct) ->
    C = string:lowercase(Ct),
    case (C =:= "application/grpc") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case starts_with(C, "application/grpc+") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    starts_with(C, "application/grpc;")
            end
    end.

%% Build a unary handler reply.
% -spec grpc_reply_full(string(), integer(), string(), #{string() => string()}) -> grpcreply().
grpc_reply_full(Payload, Status, Message, Trailers) ->
    make_grpcreply(Payload, Status, Message, Trailers).

%% Successful unary reply carrying payload and no custom trailers.
% -spec grpc_ok(string()) -> grpcreply().
grpc_ok(Payload) ->
    make_grpcreply(Payload, 0, "", #{}).

%% Failed unary reply (sent as a trailers-only response).
% -spec grpc_error(integer(), string()) -> grpcreply().
grpc_error(Status, Message) ->
    make_grpcreply("", Status, Message, #{}).

%% Successful final status for a server-streaming handler.
% -spec grpc_status_ok() -> grpcstatus().
grpc_status_ok() ->
    make_grpcstatus(0, "", #{}).

%% Failed final status for a server-streaming handler.
% -spec grpc_status_error(integer(), string()) -> grpcstatus().
grpc_status_error(Status, Message) ->
    make_grpcstatus(Status, Message, #{}).

%% An empty route table.
% -spec grpc_new_routes() -> grpcroutes().
grpc_new_routes() ->
    make_grpcroutes(#{}, #{}).

%% Register a unary method under /<service>/<method> (replacing any method at that path).
% !caps: (!io !actors !dyn)
% -spec grpc_route_unary(grpcroutes(), string(), string(), grpcunaryfn()) -> grpcroutes().
grpc_route_unary(Routes, Service, Method, F) ->
    Path = ("/" ++ Service ++ "/" ++ Method),
    make_grpcroutes(
        al_put(grpcroutes_unary(Routes), Path, F),
        maps:remove(Path, grpcroutes_stream(Routes))
    ).

%% Register a server-streaming method under /<service>/<method> (replacing any method at that path).
% !caps: (!io !actors !dyn)
% -spec grpc_route_stream(grpcroutes(), string(), string(), grpcstreamfn()) -> grpcroutes().
grpc_route_stream(Routes, Service, Method, F) ->
    Path = ("/" ++ Service ++ "/" ++ Method),
    make_grpcroutes(
        maps:remove(Path, grpcroutes_unary(Routes)),
        al_put(grpcroutes_stream(Routes), Path, F)
    ).

%% Add every key of a method map to a path set.
% local
% -spec path_set_add(list(string()), #{string() => boolean()}) -> #{string() => boolean()}.
path_set_add(Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> path_set_add(al_cdr(Ks), al_put(Acc, al_car(Ks), true))
    end.

%% Registered method paths of a route table. The connection engine answers unknown methods from
%% this set, so it never has to hold the handlers themselves to know a path exists.
% local
% -spec route_paths(grpcroutes()) -> #{string() => boolean()}.
route_paths(Routes) ->
    path_set_add(
        maps:keys(grpcroutes_unary(Routes)),
        path_set_add(maps:keys(grpcroutes_stream(Routes)), #{})
    ).

%% Default server bounds: 4 MiB messages, 100 streams, no extra handler limit, acceptors 4 (unused),
%% 10 s TLS handshakes, 15 s idle budget.
% -spec grpc_default_server_opts() -> grpcserveropts().
grpc_default_server_opts() ->
    make_grpcserveropts(4194304, 4194304, 100, 0, 4, 10000, 15000).

%% Largest gRPC message the 5-byte framing carries (16 MiB); max-recv and max-send are clamped to it.
% -spec grpc_max_message() -> integer().
grpc_max_message() ->
    16777216.

%% Clamp v into [lo, hi], replacing a non-positive value with dflt first.
% local
% -spec clamp_opt(integer(), integer(), integer(), integer()) -> integer().
clamp_opt(V, Dflt, Lo, Hi) ->
    X = case (V > 0) of
        true -> V;
        false -> Dflt
    end,
    case (X < Lo) of
        true -> Lo;
        false -> case (X > Hi) of
            true -> Hi;
            false -> X
        end
    end.

%% Normalize server bounds once at start: message limits within the framing limit, at least one
%% stream, acceptors within 1..256, and positive handshake and idle budgets.
% local
% -spec gs_norm_opts(grpcserveropts()) -> grpcserveropts().
gs_norm_opts(O) ->
    make_grpcserveropts(
        clamp_opt(grpcserveropts_max_recv(O), 4194304, 1, grpc_max_message()),
        clamp_opt(grpcserveropts_max_send(O), 4194304, 1, grpc_max_message()),
        clamp_opt(grpcserveropts_max_streams(O), 100, 1, 2147483647),
        case (grpcserveropts_max_handler_ms(O) > 0) of
            true -> imin(grpcserveropts_max_handler_ms(O), 1000000000);
            false -> 0
        end,
        clamp_opt(grpcserveropts_acceptors(O), 4, 1, 256),
        clamp_opt(grpcserveropts_handshake_ms(O), 10000, 1, 86400000),
        clamp_opt(grpcserveropts_idle_ms(O), 15000, 1, 86400000)
    ).

make_grpctlsdir(Secret, Key, Iv, SeqHi, SeqLo) -> #grpctlsdir{secret = Secret, key = Key, iv = Iv, seq_hi = SeqHi, seq_lo = SeqLo}.
grpctlsdir_p(X) -> is_record(X, grpctlsdir).
grpctlsdir_secret(#grpctlsdir{secret = Val}) -> Val.
grpctlsdir_with_secret(Rec, Val) -> Rec#grpctlsdir{secret = Val}.
grpctlsdir_key(#grpctlsdir{key = Val}) -> Val.
grpctlsdir_with_key(Rec, Val) -> Rec#grpctlsdir{key = Val}.
grpctlsdir_iv(#grpctlsdir{iv = Val}) -> Val.
grpctlsdir_with_iv(Rec, Val) -> Rec#grpctlsdir{iv = Val}.
grpctlsdir_seq_hi(#grpctlsdir{seq_hi = Val}) -> Val.
grpctlsdir_with_seq_hi(Rec, Val) -> Rec#grpctlsdir{seq_hi = Val}.
grpctlsdir_seq_lo(#grpctlsdir{seq_lo = Val}) -> Val.
grpctlsdir_with_seq_lo(Rec, Val) -> Rec#grpctlsdir{seq_lo = Val}.

%% Create an I/O deadline once, not once per record or TCP wait.
% local
% !caps: !io
% -spec tls_until(integer()) -> integer().
tls_until(Ms) ->
    case (Ms < 0) of
        true -> -1;
        false -> al_wrap((acr_net:acr_monotonic_ns() + al_wrap((imin(Ms, 86400000) * 1000000))))
    end.

%% Get the remaining budget for a record-layer socket operation.
% local
% !caps: !io
% -spec tls_left(integer()) -> integer().
tls_left(Until) ->
    case (Until < 0) of
        true -> -1;
        false -> ms_until(Until, acr_net:acr_monotonic_ns())
    end.

%% Reserve the final record number to detect exhaustion before nonce reuse.
% local
% -spec tls_dir_live(grpctlsdir()) -> boolean().
tls_dir_live(D) ->
    (not ((grpctlsdir_seq_hi(D) =:= 4294967295) andalso (grpctlsdir_seq_lo(D) =:= 4294967295))).

%% Advance after exactly one successfully authenticated or transmitted record.
% local
% -spec tls_dir_next(grpctlsdir()) -> grpctlsdir().
tls_dir_next(D) ->
    Lo = al_wrap((grpctlsdir_seq_lo(D) + 1)),
    case (Lo > 4294967295) of
        true -> grpctlsdir_with_seq_hi(grpctlsdir_with_seq_lo(D, 0), al_wrap((grpctlsdir_seq_hi(D) + 1)));
        false -> grpctlsdir_with_seq_lo(D, Lo)
    end.

%% KeyUpdate installs the next traffic secret and restarts this direction at sequence zero.
% local
% -spec tls_dir_rotate(grpctlsdir()) -> grpctlsdir().
tls_dir_rotate(D) ->
    Sec = acr_tls:hkdf_expand_label(grpctlsdir_secret(D), "traffic upd", "", 32),
    make_grpctlsdir(
        Sec,
        acr_tls:hkdf_expand_label(Sec, "key", "", al_len(grpctlsdir_key(D))),
        acr_tls:hkdf_expand_label(Sec, "iv", "", 12),
        0,
        0
    ).

%% XOR the TLS static IV and padded sequence number, both exactly twelve bytes.
% local
% -spec tls_nonce_xor(string(), string(), integer(), list(string())) -> string().
tls_nonce_xor(Iv, Seq, I, Acc) ->
    case (I < 0) of
        true -> bytes_concat(Acc);
        false ->
            tls_nonce_xor(
                Iv,
                Seq,
                al_wrap((I - 1)),
                al_cons(bytes_byte((al_at(Iv, I) bxor al_at(Seq, I))), Acc)
            )
    end.

%% Derive the nonce from the current direction's record sequence.
% local
% -spec tls_dir_nonce(grpctlsdir()) -> string().
tls_dir_nonce(D) ->
    tls_nonce_xor(
        grpctlsdir_iv(D),
        (u32_be(0) ++ u32_be(grpctlsdir_seq_hi(D)) ++ u32_be(grpctlsdir_seq_lo(D))),
        11,
        nil
    ).

%% Encrypt one TLSInnerPlaintext using the negotiated cipher's key and the exact outer header as AAD.
% local
% !caps: !io
% -spec tls_record_write(integer(), grpctlsdir(), integer(), string(), integer()) -> boolean().
tls_record_write(Fd, D, Typ, Body, Until) ->
    case (not al_truthy(tls_dir_live(D))) of
        true -> nil;
        false ->
            Key = grpctlsdir_key(D),
            Nonce = tls_dir_nonce(D),
            Header = (bytes_byte(23) ++ u16_be(771) ++ u16_be(al_wrap((al_len(Body) + 17)))),
            Inner = (Body ++ bytes_byte(Typ)),
            Wire = (Header ++ case (al_len(Key) =:= 16) of
    true -> acr_tls:aes128_gcm_encrypt(Key, Nonce, Header, Inner);
    false -> acr_tls:aead_encrypt(Key, Nonce, Header, Inner)
end),
            Left = tls_left(Until),
            ((not (Left =:= 0)) andalso (acr_net:acr_tcp_write_opt(Fd, Wire, Left) =:= al_len(Wire)))
    end.

%% Emit one KeyUpdate under the old key; return the next write epoch only on success.
% local
% !caps: !io
% -spec tls_write_update(integer(), grpctlsdir(), boolean(), integer()) -> grpctlsdir() | nil.
tls_write_update(Fd, D, Request, Until) ->
    case al_truthy(tls_record_write(
        Fd,
        D,
        22,
        (bytes_byte(24) ++ u32_be(
            case al_truthy(Request) of
                true -> 257;
                false -> 256
            end
        )),
        Until
    )) of
        true -> tls_dir_rotate(D);
        false -> nil
    end.

%% Give each authenticated requested KeyUpdate priority over the next application record.
% local
% !caps: (!io !actors)
% -spec tls_write_owed(integer(), grpctlsdir(), integer()) -> grpctlsdir() | nil.
tls_write_owed(Fd, D, Until) ->
    receive
        {grpctlspeerupdated} -> Next = tls_write_update(Fd, D, nil, Until),
        case (Next =:= nil orelse Next =:= []) of
            true -> nil;
            false -> tls_write_owed(Fd, Next, Until)
        end
    after 0 ->
        D
    end.

%% Chunk a transport write into TLS records, sharing the same deadline throughout.
% local
% !caps: (!io !actors)
% -spec tls_write_data(integer(), grpctlsdir(), string(), integer(), integer()) -> grpctlsdir() | nil.
tls_write_data(Fd, D, Data, Off, Until) ->
    case (Off =:= al_len(Data)) of
        true -> D;
        false ->
            End = imin(al_len(Data), al_wrap((Off + 16384))),
            Ready = tls_write_owed(Fd, D, Until),
            case ((not (Ready =:= nil orelse Ready =:= [])) andalso
                al_truthy(tls_record_write(Fd, Ready, 23, al_sub(Data, Off, End), Until))) of
                true -> tls_write_data(Fd, tls_dir_next(Ready), Data, End, Until);
                false -> nil
            end
    end.

%% Serialize all writes and close_notify. A failed or partial record write closes the socket
%% without attempting another encrypted record at that record number.
% local
% !caps: (!io !actors !try)
% -spec tls_writer_loop(integer(), grpctlsdir() | nil, boolean()) -> atom().
tls_writer_loop(Fd, D, Closed) ->
    Me = self(),
    receive
        _ -> Next = case (D =:= nil orelse D =:= []) of
            true -> nil;
            false -> tls_write_data(Fd, D, data, 0, tls_until(ms))
        end,
        Done = case ((D =:= nil orelse D =:= []) orelse (not (Next =:= nil orelse Next =:= []))) of
            true -> Closed;
            false -> acr_net:acr_tcp_close(Fd)
        end,
        case al_truthy(grpc_send(
            reply,
            acr_h2:h2trwriteres(
                Me,
                case (Next =:= nil orelse Next =:= []) of
                    true -> nil;
                    false -> al_len(data)
                end
            )
        )) of
            true -> tls_writer_loop(Fd, Next, Done);
            false ->
                case (Next =:= nil orelse Next =:= []) of
                    true -> nil;
                    false -> acr_net:acr_tcp_close(Fd)
                end,
                'reply-failed'
        end;
        {grpctlskeyupdate, Request} -> tls_writer_update(Fd, D, Closed, Request);
        {grpctlspeerupdated} -> tls_writer_update(Fd, D, Closed, nil);
        _ -> grpc_send(reply, acr_h2:h2trreadres(Me, nil)),
        tls_writer_loop(Fd, D, Closed);
        _ -> Done_1 = case (D =:= nil orelse D =:= []) of
            true -> Closed;
            false ->
                tls_record_write(Fd, D, 21, u16_be(256), tls_until(500)),
                acr_net:acr_tcp_close(Fd)
        end,
        grpc_send(reply, acr_h2:h2trcloseres(Me, Done_1)),
        case al_truthy(Done_1) of
            true -> closed;
            false -> error("TLS socket close unconfirmed")
        end;
        _ -> tls_writer_loop(Fd, D, Closed)
    end.

%% An explicit or peer-requested update follows the same failure-to-close rule as application writes.
% local
% !caps: (!io !actors !try)
% -spec tls_writer_update(integer(), grpctlsdir() | nil, boolean(), boolean()) -> atom().
tls_writer_update(Fd, D, Closed, Request) ->
    case (D =:= nil orelse D =:= []) of
        true -> tls_writer_loop(Fd, nil, Closed);
        false ->
            Next = tls_write_update(Fd, D, Request, tls_until(1500)),
            tls_writer_loop(
                Fd,
                Next,
                case (Next =:= nil orelse Next =:= []) of
                    true -> acr_net:acr_tcp_close(Fd);
                    false -> nil
                end
            )
    end.

%% Read exact record bytes under one absolute deadline, even if bytes arrive a little at a time.
% local
% !caps: !io
% -spec tls_read_exact(integer(), integer(), integer(), list(string())) -> string() | nil.
tls_read_exact(Fd, N, Until, Acc) ->
    case (N =:= 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Left = tls_left(Until),
            C = case (Left =:= 0) of
                true -> nil;
                false -> acr_net:acr_tcp_read_opt(Fd, N, Left)
            end,
            case ((C =:= nil orelse C =:= []) orelse (al_len(C) =:= 0)) of
                true -> nil;
                false -> tls_read_exact(Fd, al_wrap((N - al_len(C))), Until, al_cons(C, Acc))
            end
    end.

%% Remove authenticated padding and reject invalid inner types or oversized content.
% local
% -spec tls_inner(string(), integer()) -> {integer(), string()} | nil.
tls_inner(S, I) ->
    case (I < 0) of
        true -> nil;
        false ->
            Typ = al_at(S, I),
            case (Typ =:= 0) of
                true -> tls_inner(S, al_wrap((I - 1)));
                false -> case ((I =< 16384) andalso
                    ((Typ =:= 23) orelse ((I > 0) andalso ((Typ =:= 21) orelse (Typ =:= 22))))) of
                    true -> al_cons(Typ, al_sub(S, 0, I));
                    false -> nil
                end
            end
    end.

%% Authenticate exactly one encrypted application-epoch record, keeping its type visible.
% local
% !caps: !io
% -spec tls_record_read(integer(), grpctlsdir(), integer()) -> {integer(), string()} | nil.
tls_record_read(Fd, D, Until) ->
    Header = case al_truthy(tls_dir_live(D)) of
        true -> tls_read_exact(Fd, 5, Until, nil);
        false -> nil
    end,
    case ((Header =:= nil orelse Header =:= []) orelse
        (not (al_at(Header, 0) =:= 23)) orelse
        (not (rd_u16(Header, 1) =:= 771))) of
        true -> nil;
        false ->
            N = rd_u16(Header, 3),
            Wire = case ((N >= 17) andalso (N =< 16640)) of
                true -> tls_read_exact(Fd, N, Until, nil);
                false -> nil
            end,
            Key = grpctlsdir_key(D),
            Nonce = tls_dir_nonce(D),
            Inner = case (Wire =:= nil orelse Wire =:= []) of
                true -> nil;
                false -> case (al_len(Key) =:= 16) of
                    true -> acr_tls:aes128_gcm_decrypt(Key, Nonce, Header, Wire);
                    false -> acr_tls:aead_decrypt(Key, Nonce, Header, Wire)
                end
            end,
            case (Inner =:= nil orelse Inner =:= []) of
                true -> nil;
                false -> tls_inner(Inner, al_wrap((al_len(Inner) - 1)))
            end
    end.

%% Skip length-prefixed NewSessionTicket extensions, rejecting any truncated extension.
% local
% -spec tls_ticket_extensions(string(), integer(), integer()) -> boolean().
tls_ticket_extensions(Msg, Off, End) ->
    case (Off =:= End) of
        true -> true;
        false -> case (al_wrap((Off + 4)) > End) of
            true -> nil;
            false -> tls_ticket_extensions(Msg, al_wrap((al_wrap((Off + 4)) + rd_u16(Msg, al_wrap((Off + 2))))), End)
        end
    end.

%% Tickets are deliberately not cached, but must still have well-formed vectors.
% local
% -spec tls_ticket_ok(string()) -> boolean().
tls_ticket_ok(Msg) ->
    End = al_len(Msg),
    case (End >= 17) of
        true ->
            begin
                Ticket = al_wrap((13 + al_at(Msg, 12))),
                case (al_wrap((Ticket + 2)) =< End) of
                    true ->
                        begin
                            N = rd_u16(Msg, Ticket),
                            Ext = al_wrap((al_wrap((Ticket + 2)) + N)),
                            case (N > 0) of
                                true ->
                                    case (al_wrap((Ext + 2)) =< End) of
                                        true ->
                                            case (al_wrap((al_wrap((Ext + 2)) + rd_u16(Msg, Ext))) =:= End) of
                                                true ->
                                                    tls_ticket_extensions(Msg, al_wrap((Ext + 2)), End);
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end
                        end;
                    false -> nil
                end
            end;
        false -> nil
    end.

make_grpctlspost(Parts, Have, Need) -> #grpctlspost{parts = Parts, have = Have, need = Need}.
grpctlspost_p(X) -> is_record(X, grpctlspost).
grpctlspost_parts(#grpctlspost{parts = Val}) -> Val.
grpctlspost_with_parts(Rec, Val) -> Rec#grpctlspost{parts = Val}.
grpctlspost_have(#grpctlspost{have = Val}) -> Val.
grpctlspost_with_have(Rec, Val) -> Rec#grpctlspost{have = Val}.
grpctlspost_need(#grpctlspost{need = Val}) -> Val.
grpctlspost_with_need(Rec, Val) -> Rec#grpctlspost{need = Val}.

%% Consume post-handshake messages in order. KeyUpdate changes read epochs immediately and
%% queues exactly one write notification for each update_requested, never for an unrequested update.
% local
% !caps: (!actors !try)
% -spec tls_post_read(grpctlsdir(), string(), integer(), grpctlspost(), boolean(), pid()) -> {grpctlsdir(), grpctlspost()} | nil.
tls_post_read(D, Body, Off, P, Client, Writer) ->
    case (Off =:= al_len(Body)) of
        true -> al_cons(D, P);
        false ->
            Have = grpctlspost_have(P),
            Need = grpctlspost_need(P),
            N = imin(al_wrap((Need - Have)), al_wrap((al_len(Body) - Off))),
            End = al_wrap((Off + N)),
            Parts = al_cons(al_sub(Body, Off, End), grpctlspost_parts(P)),
            Total = al_wrap((Have + N)),
            case (Total < Need) of
                true -> al_cons(D, make_grpctlspost(Parts, Total, Need));
                false -> case (Need =:= 4) of
                    true -> Hdr = bytes_concat(lists:reverse(Parts)),
                    Typ = al_at(Hdr, 0),
                    Size = al_wrap((4 + (rd_u32(Hdr, 0) band 16777215))),
                    case ((al_truthy(Client) andalso (Typ =:= 4) andalso (Size >= 17) andalso (Size =< 131850)) orelse
                        ((Typ =:= 24) andalso (Size =:= 5))) of
                        true -> tls_post_read(D, Body, End, make_grpctlspost([Hdr], 4, Size), Client, Writer);
                        false -> nil
                    end;
                    false -> Msg = bytes_concat(lists:reverse(Parts)),
                    Empty = make_grpctlspost(nil, 0, 4),
                    case (al_at(Msg, 0) =:= 4) of
                        true ->
                            case al_truthy(tls_ticket_ok(Msg)) of
                                true -> tls_post_read(D, Body, End, Empty, Client, Writer);
                                false -> nil
                            end;
                        false ->
                            Request = al_at(Msg, 4),
                            case ((End =:= al_len(Body)) andalso
                                (Request =< 1) andalso
                                ((Request =:= 0) orelse al_truthy(grpc_send(Writer, {grpctlspeerupdated})))) of
                                true -> al_cons(tls_dir_rotate(D), Empty);
                                false -> nil
                            end
                    end
                end
            end
    end.

%% Read through post-handshake records while reporting updates immediately, even without HTTP/2 data.
% local
% !caps: (!io !actors !try)
% -spec tls_read_data(integer(), grpctlsdir(), boolean(), pid(), integer(), grpctlspost(), integer()) -> {grpctlsdir(), string()} | nil.
tls_read_data(Fd, D, Client, Writer, Until, P, Budget) ->
    R = case (Budget > 0) of
        true -> tls_record_read(Fd, D, Until);
        false -> nil
    end,
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false ->
            Next = tls_dir_next(D),
            Typ = al_car(R),
            Body = al_cdr(R),
            case (Typ =:= 22) of
                true -> Up = tls_post_read(Next, Body, 0, P, Client, Writer),
                case (Up =:= nil orelse Up =:= []) of
                    true -> nil;
                    false -> tls_read_data(Fd, al_car(Up), Client, Writer, Until, al_cdr(Up), al_wrap((Budget - 1)))
                end;
                false -> case (not (grpctlspost_have(P) =:= 0)) of
                    true -> nil;
                    false -> case ((Typ =:= 23) andalso (al_len(Body) > 0)) of
                        true -> al_cons(Next, Body);
                        false -> case (Typ =:= 23) of
                            true -> tls_read_data(Fd, Next, Client, Writer, Until, P, al_wrap((Budget - 1)));
                            false -> case (Body =:= u16_be(256)) of
                                true -> al_cons(Next, "");
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Read for the H2 consumer; terminal reads end the actor, which the consumer can monitor.
% local
% !caps: (!io !actors !try)
% -spec tls_reader_loop(integer(), grpctlsdir(), string(), boolean(), pid()) -> atom().
tls_reader_loop(Fd, D, Buf, Client, Writer) ->
    Me = self(),
    receive
        _ -> R = case (al_len(Buf) > 0) of
            true -> al_cons(D, Buf);
            false -> tls_read_data(Fd, D, Client, Writer, tls_until(ms), make_grpctlspost(nil, 0, 4), 32)
        end,
        case ((R =:= nil orelse R =:= []) orelse (al_len(al_cdr(R)) =:= 0)) of
            true ->
                grpc_send(
                    reply,
                    acr_h2:h2trreadres(
                        Me,
                        case (R =:= nil orelse R =:= []) of
                            true -> nil;
                            false -> ""
                        end
                    )
                ),
                'input-ended';
            false ->
                Data = al_cdr(R),
                N = al_len(Data),
                Take = case ('max-bytes' > 0) of
                    true -> imin(N, 'max-bytes');
                    false -> N
                end,
                case al_truthy(grpc_send(reply, acr_h2:h2trreadres(Me, al_sub(Data, 0, Take)))) of
                    true -> tls_reader_loop(Fd, al_car(R), al_sub(Data, Take, N), Client, Writer);
                    false -> 'reply-failed'
                end
        end;
        _ -> grpc_send(reply, acr_h2:h2trcloseres(Me, true)),
        closed;
        _ -> grpc_send(reply, acr_h2:h2trwriteres(Me, nil)),
        tls_reader_loop(Fd, D, Buf, Client, Writer);
        _ -> tls_reader_loop(Fd, D, Buf, Client, Writer)
    end.

%% Split a handshaken connection into disjoint read/write state. TLSConnection carries two Word64
%% structs with the high and low lanes at slots 1 and 2; preserve both if the caller has used TLS I/O.
% local
% !caps: (!io !actors !try)
% -spec tls_split(acr_tls:tlsconnection()) -> {acr_h2:h2transport(), pid()}.
tls_split(Conn) ->
    case Conn of
        _ -> C = make_grpctlsdir(cs, ck, ci, al_at(cq, 1), al_at(cq, 2)),
        S = make_grpctlsdir(ss, sk, si, al_at(sq, 1), al_at(sq, 2)),
        Out = case al_truthy(client) of
            true -> C;
            false -> S
        end,
        In = case al_truthy(client) of
            true -> S;
            false -> C
        end,
        Wp = spawn(fun() -> al_apply(fun() -> tls_writer_loop(fd, Out, nil) end, nil) end),
        WCmd = Wp,
        WCtl = Wp,
        RCmd = spawn(fun() -> al_apply(fun() -> tls_reader_loop(fd, In, "", client, WCtl) end, nil) end),
        al_cons(acr_h2:h2actortransport(RCmd, WCmd), WCtl);
        _ -> nil
    end.

%% Consume an h2 TLS state with no outstanding write obligation. The immutable TLSConnection
%% cannot enforce affine ownership: never reuse it for TLS I/O or call this function twice on it.
% !caps: (!io !actors !try)
% -spec grpc_h2_tls_transport(acr_tls:tlsconnection()) -> acr_h2:h2transport() | nil.
grpc_h2_tls_transport(Conn) ->
    case ((acr_tls:acr_tls_alpn(Conn) =:= "h2") andalso
        (not al_truthy(acr_tls:acr_tls_update_owed(Conn)))) of
        true -> al_car(tls_split(Conn));
        false ->
            case Conn of
                _ -> acr_net:acr_tcp_close(fd),
                nil;
                _ -> nil
            end
    end.

%% Build a GrpcTlsLink from a handshaken connection, failing closed (closing the socket) unless the
%% negotiated ALPN protocol is exactly "h2".
% local
% !caps: (!io !actors !try)
% -spec tls_link(acr_tls:tlsconnection() | nil) -> grpctlslink() | nil.
tls_link(Conn) ->
    case (Conn =:= nil orelse Conn =:= []) of
        true -> nil;
        false -> case (not (acr_tls:acr_tls_alpn(Conn) =:= "h2")) of
            true -> acr_tls:acr_tls_close(Conn),
            nil;
            false -> Sp = tls_split(Conn),
            make_grpctlslink(
                al_car(Sp),
                al_cdr(Sp),
                acr_tls:acr_tls_cipher(Conn),
                acr_tls:acr_tls_alpn(Conn),
                acr_tls:acr_tls_peer_cert(Conn)
            )
        end
    end.

%% Accept one TLS 1.3 connection on listener lfd with ALPN forced to "h2" (other acr-tls-accept-opts
%% options such as 'key-kind, 'cipher-pref, 'client-ca-pem, 'require-client-cert, 'timeout-ms apply);
%% nil on timeout, handshake failure, or a client that negotiated no ALPN.
% !caps: (!io !fs-ro !actors !try)
% -spec grpc_h2_start_tls(integer(), string(), string(), #{atom() => string()}) -> grpctlslink() | nil.
grpc_h2_start_tls(Lfd, CertDer, Key, Opts) ->
    tls_link(acr_tls:acr_tls_accept_opts(Lfd, CertDer, Key, al_put(Opts, alpn, "h2"))).

%% Connect TLS 1.3 to host:port offering only ALPN "h2" (other acr-tls-connect-opts options such as
%% 'ca-pem, 'pin, 'cipher-pref and the mTLS client identity apply); nil unless "h2" was negotiated.
% !caps: (!io !fs-ro !actors !try)
% -spec grpc_h2_connect_tls(string(), integer(), string(), #{atom() => string()}) -> grpctlslink() | nil.
grpc_h2_connect_tls(Host, Port, Sni, Opts) ->
    tls_link(acr_tls:acr_tls_connect_opts(Host, Port, Sni, al_put(Opts, alpn, "h2"))).

%% Ask a TLS link's writer to send a KeyUpdate (request-peer also asks the peer to rotate its keys).
% !caps: !actors
% -spec grpc_h2_tls_rekey(pid(), boolean()) -> boolean().
grpc_h2_tls_rekey(Ctl, RequestPeer) ->
    (Ctl ! {grpctlskeyupdate, RequestPeer}),
    true.

%% Monitor an actor-backed transport's reader so a blocked read wakes if it exits.
% local
% !caps: !actors
% -spec tr_watch(acr_h2:h2transport()) -> boolean().
tr_watch(Tr) ->
    case Tr of
        _ -> erlang:monitor(process, reader),
        true;
        _ -> nil
    end.

%% Read up to max-bytes from tr waiting indefinitely; "" on EOF and nil on error.
% local
% !caps: (!io !actors)
% -spec tr_read(acr_h2:h2transport(), integer()) -> string() | nil.
tr_read(Tr, MaxBytes) ->
    case Tr of
        _ -> acr_net:acr_tcp_read_opt(fd, MaxBytes, -1);
        _ -> Me = self(),
        (reader ! acr_h2:h2trread(Me, MaxBytes, -1)),
        receive
            _ ->
                case (from =:= reader) of
                    true -> data;
                    false -> error(invalid_message)
                end;
            [down, P, _] ->
                case (P =:= reader) of
                    true -> nil;
                    false -> error(invalid_message)
                end
        end;
        _ -> nil
    end.

%% Write all bytes under one budget, treating a full writer mailbox as a transport failure.
% local
% !caps: (!io !actors !try)
% -spec tr_write_all(acr_h2:h2transport(), string(), integer()) -> boolean().
tr_write_all(Tr, Data, Tmo) ->
    case Tr of
        _ -> W = acr_net:acr_tcp_write_opt(fd, Data, Tmo),
        ((not (W =:= nil orelse W =:= [])) andalso (W >= al_len(Data)));
        _ -> Me = self(),
        case al_truthy(grpc_send(writer, acr_h2:h2trwrite(Me, Data, Tmo))) of
            true ->
                begin
                    W_1 = receive
                        _ ->
                            case (from =:= writer) of
                                true -> wrote;
                                false -> error(invalid_message)
                            end
                    after Tmo ->
                        nil
                    end,
                    ((not (W_1 =:= nil orelse W_1 =:= [])) andalso (W_1 >= al_len(Data)))
                end;
            false -> nil
        end;
        _ -> nil
    end.

%% Close the transport and report success only when its socket closure is confirmed.
% local
% !caps: (!io !actors !try)
% -spec tr_close(acr_h2:h2transport()) -> boolean().
tr_close(Tr) ->
    case Tr of
        _ -> acr_net:acr_tcp_close(fd);
        _ -> Me = self(),
        Ok = case al_truthy(grpc_send(writer, acr_h2:h2trclose(Me))) of
            true ->
                receive
                    _ ->
                        case (from =:= writer) of
                            true -> res;
                            false -> error(invalid_message)
                        end
                after 5000 ->
                    nil
                end;
            false -> nil
        end,
        grpc_send(reader, acr_h2:h2trclose(Me)),
        Ok;
        _ -> nil
    end.

%% Catch mailbox-full errors on control paths that must still release ownership.
% local
% !caps: (!actors !try)
% -spec grpc_send(pid(), M) -> boolean().
grpc_send(To, Msg) ->
    R = al_try(fun() -> (To ! Msg),
    true end),
    ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)).

%% Decode frames, preserving the stream ID of a zero WINDOW_UPDATE for scoped validation.
% local
% -spec gs_decode_frame(string()) -> acr_h2:h2framedecoderes().
gs_decode_frame(Buf) ->
    case ((al_len(Buf) >= 13) andalso
        (al_at(Buf, 0) =:= 0) andalso
        (rd_u16(Buf, 1) =:= 4) andalso
        (al_at(Buf, 3) =:= 8) andalso
        ((rd_u32(Buf, 9) band 2147483647) =:= 0)) of
        true ->
            acr_h2:h2frameok(
                acr_h2:make_h2frame(8, al_at(Buf, 4), (rd_u32(Buf, 5) band 2147483647), al_sub(Buf, 9, 13)),
                al_sub(Buf, 13, al_len(Buf))
            );
        false -> acr_h2:acr_h2_decode_frame(Buf, 16384)
    end.

%% If a mailbox cannot take the terminal message, kill the coordinator so the manager's monitor closes
%% the transport exactly once (avoiding double-close on raw TCP fds).
% local
% !caps: (!actors !try)
% -spec gs_reader_abort(pid()) -> atom().
gs_reader_abort(Coord) ->
    acr_supervisor:exit_actor(Coord, kill),
    'coord-unavailable'.

%% Forward EOF or a protocol error, with an out-of-band teardown on mailbox failure.
% local
% !caps: (!actors !try)
% -spec gs_reader_end(pid(), integer(), string()) -> atom().
gs_reader_end(Coord, Code, Detail) ->
    case al_truthy(grpc_send(Coord, {gsinend, Code, Detail})) of
        true -> 'input-ended';
        false -> gs_reader_abort(Coord)
    end.

%% Deliver one frame at a time, aborting when the coordinator cannot keep up.
% local
% !caps: (!io !actors !try)
% -spec gs_reader_loop(acr_h2:h2transport(), string(), pid()) -> atom().
gs_reader_loop(Tr, Buf, Coord) ->
    case gs_decode_frame(Buf) of
        _ -> case (not al_truthy(grpc_send(Coord, {gsinframe, frame, acr_net:acr_monotonic_ns()}))) of
            true -> gs_reader_abort(Coord);
            false ->
                receive
                    {gsreadnext} -> gs_reader_loop(Tr, rest, Coord);
                    [down, P, _] when (P =:= Coord) -> 'coord-down'
                after 20000 ->
                    gs_reader_abort(Coord)
                end
        end;
        _ -> gs_reader_end(Coord, code, detail);
        _ -> Chunk = tr_read(Tr, 65536),
        case ((Chunk =:= nil orelse Chunk =:= []) orelse (al_len(Chunk) =:= 0)) of
            true -> gs_reader_end(Coord, 0, "eof");
            false -> gs_reader_loop(Tr, (Buf ++ Chunk), Coord)
        end;
        _ -> nil
    end.

%% Read and verify the 24-byte client connection preface, failing fast on the first mismatching byte.
% local
% !caps: (!io !actors !try)
% -spec gs_reader_preface(acr_h2:h2transport(), string(), pid()) -> atom().
gs_reader_preface(Tr, Buf, Coord) ->
    Pre = acr_h2:acr_h2_preface(),
    N = imin(al_len(Buf), 24),
    case (not (al_sub(Buf, 0, N) =:= al_sub(Pre, 0, N))) of
        true -> gs_reader_end(Coord, 1, "invalid connection preface");
        false -> case (al_len(Buf) >= 24) of
            true -> gs_reader_loop(Tr, al_sub(Buf, 24, al_len(Buf)), Coord);
            false -> Chunk = tr_read(Tr, 65536),
            case ((Chunk =:= nil orelse Chunk =:= []) orelse (al_len(Chunk) =:= 0)) of
                true -> gs_reader_end(Coord, 0, "eof");
                false -> gs_reader_preface(Tr, (Buf ++ Chunk), Coord)
            end
        end
    end.

%% Per-stream initial receive window advertised in our SETTINGS.
% local
% -spec gs_stream_window() -> integer().
gs_stream_window() ->
    1048576.

%% Connection receive window after our initial WINDOW_UPDATE.
% local
% -spec gs_conn_window() -> integer().
gs_conn_window() ->
    16777216.

%% Queued response bytes above which a streaming handler's emit waits for the peer.
% local
% -spec gs_emit_bound() -> integer().
gs_emit_bound() ->
    1048576.

%% Append wire bytes to the connection's output buffer.
% local
% !caps: !e
% -spec gs_push(gsconn(), string()) -> gsconn().
gs_push(St, Wire) ->
    gsconn_with_wbuf(St, al_cons(Wire, gsconn_wbuf(St))).

%% Split an HPACK block into HEADERS + CONTINUATION frames no larger than max-frame.
% local
% -spec gs_header_frames(integer(), string(), integer(), integer(), boolean(), boolean(), list(string())) -> string().
gs_header_frames(Sid, Block, Off, MaxFrame, Es, First, Acc) ->
    N = al_len(Block),
    Take = imin(al_wrap((N - Off)), MaxFrame),
    Last = (al_wrap((Off + Take)) >= N),
    Flags = (case (al_truthy(First) andalso al_truthy(Es)) of
    true -> 1;
    false -> 0
end bor case al_truthy(Last) of
    true -> 4;
    false -> 0
end),
    Frame = acr_h2:acr_h2_encode_frame(
        case al_truthy(First) of
            true -> 1;
            false -> 9
        end,
        Flags,
        Sid,
        al_sub(Block, Off, al_wrap((Off + Take)))
    ),
    Acc1 = al_cons(Frame, Acc),
    case al_truthy(Last) of
        true -> bytes_concat(lists:reverse(Acc1));
        false -> gs_header_frames(Sid, Block, al_wrap((Off + Take)), MaxFrame, Es, nil, Acc1)
    end.

%% HPACK-encode pairs (advancing the encoder state in wire order) and queue the header frames.
% local
% !caps: !e
% -spec gs_emit_headers(gsconn(), integer(), list({string(), string()}), boolean()) -> gsconn().
gs_emit_headers(St, Sid, Pairs, Es) ->
    Enc = acr_h2:acr_h2_hpack_encode(gsconn_enc(St), Pairs, true),
    gs_push(
        gsconn_with_enc(St, al_cdr(Enc)),
        gs_header_frames(Sid, al_car(Enc), 0, gsconn_peer_max_frame(St), Es, true, nil)
    ).

%% Validated custom trailer pairs from handler metadata (same rules as client metadata).
% local
% -spec gs_custom_pairs(#{string() => string()}) -> list({string(), string()}).
gs_custom_pairs(Md) ->
    md_to_wire(Md, maps:keys(Md), nil).

%% Trailer pairs carrying grpc-status, an optional percent-encoded grpc-message, and custom metadata.
% local
% -spec gs_status_pairs(integer(), string(), #{string() => string()}) -> list({string(), string()}).
gs_status_pairs(Status, Message, Md) ->
    Base = case (al_len(Message) =:= 0) of
        true -> [al_cons("grpc-status", al_str(Status))];
        false -> [al_cons("grpc-status", al_str(Status)), al_cons("grpc-message", grpc_pct_encode(Message))]
    end,
    (Base ++ gs_custom_pairs(Md)).

%% Initial response header pairs for a gRPC response.
% local
% -spec gs_resp_pairs() -> list({string(), string()}).
gs_resp_pairs() ->
    [
        al_cons(":status", "200"),
        al_cons("content-type", "application/grpc"),
        al_cons("grpc-accept-encoding", "identity")
    ].

%% Tell a waiting streaming handler whether its emit succeeded.
% local
% !caps: !actors
% -spec gs_ack({pid(), integer()} | nil, boolean()) -> boolean().
gs_ack(W, Ok) ->
    case (W =:= nil orelse W =:= []) of
        true -> nil;
        false -> (al_car(W) ! {gsackok, al_cdr(W), Ok})
    end,
    true.

%% Forget stream sid: cancel its handler watcher and release any waiting emit.
% local
% !caps: (!actors !e)
% -spec gs_drop(gsconn(), integer()) -> gsconn().
gs_drop(St, Sid) ->
    Ss = gsconn_streams(St),
    case (not maps:is_key(Sid, Ss)) of
        true -> St;
        false ->
            S = maps:get(Sid, Ss, nil),
            W = gsstream_watcher(S),
            case (W =:= nil orelse W =:= []) of
                true -> nil;
                false -> (W ! {gswatchcancel})
            end,
            gs_ack(gsstream_waiter(S), nil),
            gsconn_with_streams(St, maps:remove(Sid, Ss))
    end.

%% Reset stream sid with err-code and forget it.
% local
% !caps: (!actors !e)
% -spec gs_reset(gsconn(), integer(), integer()) -> gsconn().
gs_reset(St, Sid, ErrCode) ->
    gs_drop(gs_push(St, acr_h2:acr_h2_frame_rst_stream(Sid, ErrCode)), Sid).

%% Send an HTTP-level error response (no gRPC status) and end the stream.
% local
% !caps: !e
% -spec gs_http_error(gsconn(), integer(), integer()) -> gsconn().
gs_http_error(St, Sid, Status) ->
    gs_emit_headers(
        St,
        Sid,
        [al_cons(":status", al_str(Status)), al_cons("content-type", "text/plain")],
        true
    ).

%% Send a trailers-only gRPC response (HEADERS with :status 200, grpc-status and END_STREAM).
% local
% !caps: !e
% -spec gs_trailers_only(gsconn(), integer(), integer(), string(), #{string() => string()}) -> gsconn().
gs_trailers_only(St, Sid, Status, Message, Md) ->
    gs_emit_headers(St, Sid, (gs_resp_pairs() ++ gs_status_pairs(Status, Message, Md)), true).

%% Reject a new stream before its body: answer with a trailers-only status, and when the client is
%% still sending, reset with NO_ERROR so it stops (the stream is then forgotten).
% local
% !caps: (!actors !e)
% -spec gs_reject(gsconn(), integer(), boolean(), integer(), string()) -> gsconn().
gs_reject(St, Sid, Es, Status, Message) ->
    St1 = gs_trailers_only(St, Sid, Status, Message, #{}),
    gs_drop(
        case al_truthy(Es) of
            true -> St1;
            false -> gs_push(St1, acr_h2:acr_h2_frame_rst_stream(Sid, 0))
        end,
        Sid
    ).

%% Reject with an HTTP status (405, 415) in the same way.
% local
% !caps: (!actors !e)
% -spec gs_reject_http(gsconn(), integer(), boolean(), integer()) -> gsconn().
gs_reject_http(St, Sid, Es, Status) ->
    St1 = gs_http_error(St, Sid, Status),
    gs_drop(
        case al_truthy(Es) of
            true -> St1;
            false -> gs_push(St1, acr_h2:acr_h2_frame_rst_stream(Sid, 0))
        end,
        Sid
    ).

%% Store an updated stream record.
% local
% !caps: !e
% -spec gs_put(gsconn(), integer(), gsstream()) -> gsconn().
gs_put(St, Sid, S) ->
    gsconn_with_streams(St, al_put(gsconn_streams(St), Sid, S)).

%% Largest DATA payload sent per frame, whatever SETTINGS_MAX_FRAME_SIZE the peer allows, so one frame
%% can never overshoot the per-iteration drain cap.
% local
% -spec gs_data_frame_max() -> integer().
gs_data_frame_max() ->
    16384.

%% Send one DATA frame for stream s when windows allow, returning the updated connection and stream.
% local
% !caps: !e
% -spec gs_send_one(gsconn(), integer(), gsstream()) -> gspass().
gs_send_one(St, Sid, S) ->
    Out = gsstream_out(S),
    case (Out =:= nil orelse Out =:= []) of
        true -> make_gspass(St, nil);
        false ->
            Head = al_car(Out),
            Off = gsstream_out_off(S),
            Rem = al_wrap((al_len(Head) - Off)),
            Avail = imin(
                imin(gsconn_conn_send_win(St), gsstream_send_win(S)),
                imin(imin(gsconn_peer_max_frame(St), gs_data_frame_max()), Rem)
            ),
            case (Avail =< 0) of
                true -> make_gspass(St, nil);
                false ->
                    Noff = al_wrap((Off + Avail)),
                    Done = (Noff >= al_len(Head)),
                    S1 = make_gsstream(
                        gsstream_path(S),
                        gsstream_headers(S),
                        gsstream_chunks(S),
                        gsstream_recv_bytes(S),
                        gsstream_recv_win(S),
                        gsstream_unacked(S),
                        gsstream_remote_closed(S),
                        gsstream_watcher(S),
                        al_wrap((gsstream_send_win(S) - Avail)),
                        gsstream_resp_started(S),
                        case al_truthy(Done) of
                            true -> al_cdr(Out);
                            false -> Out
                        end,
                        case al_truthy(Done) of
                            true -> 0;
                            false -> Noff
                        end,
                        al_wrap((gsstream_out_bytes(S) - Avail)),
                        gsstream_trailers(S),
                        gsstream_finished(S),
                        gsstream_waiter(S),
                        gsstream_deadline(S),
                        gsstream_rx_at(S)
                    ),
                    St1 = gs_push(
                        gs_bump(gsconn_with_conn_send_win(St, al_wrap((gsconn_conn_send_win(St) - Avail)))),
                        acr_h2:acr_h2_encode_frame(0, 0, Sid, al_sub(Head, Off, Noff))
                    ),
                    make_gspass(gs_put(St1, Sid, S1), true)
            end
    end.

%% After DATA progress: release an emit waiter below the bound, and once all bytes are out send
%% the pending trailers with END_STREAM and forget the (now closed) stream.
% local
% !caps: (!actors !e)
% -spec gs_stream_tail(gsconn(), integer()) -> gsconn().
gs_stream_tail(St, Sid) ->
    Ss = gsconn_streams(St),
    case (not maps:is_key(Sid, Ss)) of
        true -> St;
        false ->
            S = maps:get(Sid, Ss, nil),
            W = gsstream_waiter(S),
            S1 = case ((not (W =:= nil orelse W =:= [])) andalso (gsstream_out_bytes(S) < gs_emit_bound())) of
                true ->
                    gs_ack(W, true),
                    gsstream_with_waiter(S, nil);
                false -> S
            end,
            St1 = gs_put(St, Sid, S1),
            Trl = gsstream_trailers(S1),
            case (al_null(gsstream_out(S1)) andalso (not (Trl =:= nil orelse Trl =:= []))) of
                true -> gs_drop(gs_emit_headers(St1, Sid, Trl, true), Sid);
                false -> St1
            end
    end.

%% One round-robin pass sending at most one DATA frame per stream in sids.
% local
% !caps: (!actors !e)
% -spec gs_drain_pass(gsconn(), list(integer()), boolean()) -> gspass().
gs_drain_pass(St, Sids, Progressed) ->
    case (Sids =:= nil orelse Sids =:= []) of
        true -> make_gspass(St, Progressed);
        false ->
            Sid = al_car(Sids),
            Ss = gsconn_streams(St),
            case (not maps:is_key(Sid, Ss)) of
                true -> gs_drain_pass(St, al_cdr(Sids), Progressed);
                false ->
                    R = gs_send_one(St, Sid, maps:get(Sid, Ss, nil)),
                    St1 = gs_stream_tail(gspass_st(R), Sid),
                    gs_drain_pass(
                        St1,
                        al_cdr(Sids),
                        case Progressed of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                gspass_progressed(R)
                        end
                    )
            end
    end.

%% Most response DATA bytes queued by one drain, so the coordinator returns to its loop (deadlines,
%% resets, window updates) between socket writes to a slow reader.
% local
% -spec gs_drain_cap() -> integer().
gs_drain_cap() ->
    1048576.

%% Drain passes until nothing progresses or gs-drain-cap bytes left the connection window since win0.
% local
% !caps: (!actors !e)
% -spec gs_drain_from(gsconn(), integer()) -> gsconn().
gs_drain_from(St, Win0) ->
    R = gs_drain_pass(St, maps:keys(gsconn_streams(St)), nil),
    case (al_truthy(gspass_progressed(R)) andalso
        (al_wrap((Win0 - gsconn_conn_send_win(gspass_st(R)))) < gs_drain_cap())) of
        true -> gs_drain_from(gspass_st(R), Win0);
        false -> gspass_st(R)
    end.

%% Send queued DATA round-robin until everything is out, the windows block, or the drain cap is hit.
% local
% !caps: (!actors !e)
% -spec gs_drain(gsconn()) -> gsconn().
gs_drain(St) ->
    gs_drain_from(St, gsconn_conn_send_win(St)).

%% True when some stream still has queued DATA the current windows allow sending.
% local
% !caps: !e
% -spec gs_sendable_p(gsconn(), list(integer())) -> boolean().
gs_sendable_p(St, Ks) ->
    case ((Ks =:= nil orelse Ks =:= []) orelse (gsconn_conn_send_win(St) =< 0)) of
        true -> nil;
        false -> case al_truthy(begin
            S = maps:get(al_car(Ks), gsconn_streams(St), nil),
            ((not al_null(gsstream_out(S))) andalso (gsstream_send_win(S) > 0))
        end) of
            true -> true;
            false -> gs_sendable_p(St, al_cdr(Ks))
        end
    end.

%% Queue one encoded gRPC message on stream sid, sending the response HEADERS first if needed.
% local
% !caps: !e
% -spec gs_queue_msg(gsconn(), integer(), gsstream(), string()) -> gsconn().
gs_queue_msg(St, Sid, S, Wire) ->
    St1 = case al_truthy(gsstream_resp_started(S)) of
        true -> St;
        false -> gs_emit_headers(St, Sid, gs_resp_pairs(), nil)
    end,
    S1 = make_gsstream(
        gsstream_path(S),
        gsstream_headers(S),
        gsstream_chunks(S),
        gsstream_recv_bytes(S),
        gsstream_recv_win(S),
        gsstream_unacked(S),
        gsstream_remote_closed(S),
        gsstream_watcher(S),
        gsstream_send_win(S),
        true,
        (gsstream_out(S) ++ [Wire]),
        gsstream_out_off(S),
        al_wrap((gsstream_out_bytes(S) + al_len(Wire))),
        gsstream_trailers(S),
        gsstream_finished(S),
        gsstream_waiter(S),
        gsstream_deadline(S),
        gsstream_rx_at(S)
    ),
    gs_put(St1, Sid, S1).

%% Handle a streamed message from a server-streaming handler.
% local
% !caps: (!actors !e)
% -spec gs_on_emit(gsconn(), integer(), string(), pid(), integer()) -> gsconn().
gs_on_emit(St, Sid, Data, ReplyTo, Token) ->
    Ss = gsconn_streams(St),
    Waiter = al_cons(ReplyTo, Token),
    case ((not maps:is_key(Sid, Ss)) orelse
        al_truthy(gsstream_finished(maps:get(Sid, Ss, nil))) orelse
        (not al_null(gsstream_waiter(maps:get(Sid, Ss, nil))))) of
        true -> gs_ack(Waiter, nil),
        St;
        false -> case (al_len(Data) > grpcserveropts_max_send(gsconn_opts(St))) of
            true -> gs_ack(Waiter, nil),
            gs_on_finish(St, Sid, 8, "response message exceeds max send message size", "", nil, #{});
            false -> case acr_proto:grpc_encode_frame(nil, Data) of
                _ -> gs_ack(Waiter, nil),
                gs_on_finish(St, Sid, 8, "response message exceeds gRPC framing limit", "", nil, #{});
                _ -> St1 = gs_queue_msg(St, Sid, maps:get(Sid, Ss, nil), wire),
                S1 = maps:get(Sid, gsconn_streams(St1), nil),
                St2 = gs_put(St1, Sid, gsstream_with_waiter(S1, Waiter)),
                gs_drain(St2);
                _ -> nil
            end
        end
    end.

%% Handle a handler's final status: the first one wins; unary success sends HEADERS + DATA + trailers,
%% and any status before response headers becomes a trailers-only response.
% local
% !caps: (!actors !e)
% -spec gs_on_finish(gsconn(), integer(), integer(), string(), string(), boolean(), #{string() => string()}) -> gsconn().
gs_on_finish(St, Sid, Status, Message, Payload, Unary, Md) ->
    Ss = gsconn_streams(St),
    case ((not maps:is_key(Sid, Ss)) orelse al_truthy(gsstream_finished(maps:get(Sid, Ss, nil)))) of
        true -> St;
        false ->
            TooBig = case al_truthy(Unary) of
                true ->
                    ((Status =:= 0) andalso (al_len(Payload) > grpcserveropts_max_send(gsconn_opts(St))));
                false -> nil
            end,
            Framed = case (al_truthy(Unary) andalso (Status =:= 0) andalso (not al_truthy(TooBig))) of
                true ->
                    case acr_proto:grpc_encode_frame(nil, Payload) of
                        _ -> w;
                        _ -> nil;
                        _ -> nil
                    end;
                false -> ""
            end,
            Status1 = case (al_truthy(TooBig) orelse (Framed =:= nil orelse Framed =:= [])) of
                true -> 8;
                false -> Status
            end,
            Message1 = case al_truthy(TooBig) of
                true -> "response exceeds max send message size";
                false -> case (Framed =:= nil orelse Framed =:= []) of
                    true -> "response exceeds gRPC framing limit";
                    false -> Message
                end
            end,
            Wire = case (Framed =:= nil orelse Framed =:= []) of
                true -> "";
                false -> Framed
            end,
            St1 = gs_bump(
                case (al_len(Wire) > 0) of
                    true -> gs_queue_msg(St, Sid, maps:get(Sid, Ss, nil), Wire);
                    false -> St
                end
            ),
            S1 = maps:get(Sid, gsconn_streams(St1), nil),
            case ((not al_truthy(gsstream_resp_started(S1))) andalso al_null(gsstream_out(S1))) of
                true -> gs_drop(gs_trailers_only(St1, Sid, Status1, Message1, Md), Sid);
                false ->
                    gs_drain(
                        gs_put(
                            St1,
                            Sid,
                            gsstream_with_finished(gsstream_with_trailers(S1, gs_status_pairs(Status1, Message1, Md)), true)
                        )
                    )
            end
    end.

%% Run a unary handler in its actor and report its final status and payload.
% local
% !caps: (!io !actors !e)
% -spec gs_run_unary(pid(), integer(), fun((string(), #{string() => string()}) -> grpcreply()), string(), #{string() => string()}) -> boolean().
gs_run_unary(Coord, Sid, F, Req, Md) ->
    R = F(Req, Md),
    (Coord ! {gsfinish, Sid, grpcreply_status(R), grpcreply_message(R), grpcreply_payload(R), true, grpcreply_trailers(R)}),
    true.

%% Run a server-streaming handler in its actor with a synchronous emit, then report its final status.
% local
% !caps: (!io !actors !e)
% -spec gs_run_stream(pid(), integer(), fun((string(), #{string() => string()}, grpcemitter()) -> grpcstatus()), string(), #{string() => string()}) -> boolean().
gs_run_stream(Coord, Sid, F, Req, Md) ->
    Me = self(),
    R = F(Req, Md, make_grpcemitter(Coord, Sid, Me)),
    (Coord ! {gsfinish, Sid, grpcstatus_status(R), grpcstatus_message(R), "", nil, grpcstatus_trailers(R)}),
    true.

%% Run a typed unary handler for stream sid, for a GsDispatchOf thunk: !e publishes the handler's
%% capabilities, so a typed server dispatches its methods with no dynamic call at all.
% !caps: (!io !actors !e)
% -spec grpc_dispatch_unary(pid(), integer(), fun((string(), #{string() => string()}) -> grpcreply()), string(), #{string() => string()}) -> boolean().
grpc_dispatch_unary(Coord, Sid, F, Req, Md) ->
    gs_run_unary(Coord, Sid, F, Req, Md).

%% Run a typed server-streaming handler for stream sid, for a GsDispatchOf thunk.
% !caps: (!io !actors !e)
% -spec grpc_dispatch_stream(pid(), integer(), fun((string(), #{string() => string()}, grpcemitter()) -> grpcstatus()), string(), #{string() => string()}) -> boolean().
grpc_dispatch_stream(Coord, Sid, F, Req, Md) ->
    gs_run_stream(Coord, Sid, F, Req, Md).

%% Discard acknowledgements from earlier emits without extending the current wait.
% local
% !caps: (!io !actors)
% -spec gs_await_emit(pid(), integer(), integer(), integer()) -> boolean().
gs_await_emit(Coord, Sid, Token, Until) ->
    Left = ms_until(Until, acr_net:acr_monotonic_ns()),
    case (Left =:= 0) of
        true ->
            (Coord ! {gsemitcancel, Sid, Token}),
            nil;
        false ->
            receive
                {gsackok, Tok, Ok} when (Tok =:= Token) -> Ok;
                {gsackok, _, _} -> gs_await_emit(Coord, Sid, Token, Until)
            after Left ->
                (Coord ! {gsemitcancel, Sid, Token}),
                nil
            end
    end.

%% Wait for this emit only. Timeout retracts its waiter by terminating the stream if still pending.
% !caps: (!io !actors)
% -spec grpc_emit(grpcemitter(), string()) -> boolean().
grpc_emit(Em, Msg) ->
    Coord = grpcemitter_coord(Em),
    Sid = grpcemitter_sid(Em),
    Token = acr_net:acr_monotonic_ns(),
    (Coord ! {gsemit, Sid, Msg, grpcemitter_me(Em), Token}),
    gs_await_emit(Coord, Sid, Token, al_wrap((Token + 60000000000))).

%% Run the method registered at path (unary or server-streaming) for stream sid.
%% A legacy untyped route table publishes no handler effects, so this adapter, and only this
%% adapter, pays for the dynamic call; grpc-server-dispatch wraps it into a GsDispatchOf thunk.
% local
% !caps: (!io !actors !dyn)
% -spec gs_run_handler(pid(), integer(), grpcroutes(), string(), string(), #{string() => string()}) -> boolean().
gs_run_handler(Coord, Sid, Routes, Path, Req, Md) ->
    case maps:is_key(Path, grpcroutes_unary(Routes)) of
        true -> gs_run_unary(Coord, Sid, maps:get(Path, grpcroutes_unary(Routes), nil), Req, Md);
        false -> gs_run_stream(Coord, Sid, maps:get(Path, grpcroutes_stream(Routes), nil), Req, Md)
    end.

%% Dispatch thunk of a legacy untyped route table, instantiated at !e = !dyn: the connection engine
%% itself stays free of dynamic calls, and only this closure carries the untyped handlers.
% local
% !caps: (!io !actors !dyn)
% -spec gs_legacy_dispatch(grpcroutes()) -> gsdispatchof().
gs_legacy_dispatch(Routes) ->
    fun(Coord, Sid, Path, Req, Md) -> gs_run_handler(Coord, Sid, Routes, Path, Req, Md) end.

%% Kill the handler and exit only once it is really gone (a handler in dirty I/O dies late), so the
%% watcher's exit, which frees the coordinator's in-flight slot, never precedes the handler's.
% local
% !caps: (!actors !try)
% -spec gs_kill_handler(pid()) -> atom().
gs_kill_handler(Hp) ->
    acr_supervisor:exit_actor(Hp, kill),
    receive
        [down, P, _] when (P =:= Hp) -> cancelled
    end.

%% Translate handler crashes and cancel the handler if its stream or coordinator goes away.
% local
% !caps: (!actors !try)
% -spec gs_watch(pid(), integer(), pid()) -> atom().
gs_watch(Coord, Sid, Hp) ->
    receive
        {gshandlerfin} -> done;
        {gswatchcancel} -> gs_kill_handler(Hp);
        [down, P, _] when (P =:= Coord) -> gs_kill_handler(Hp);
        [down, P_1, _] when (P_1 =:= Hp) -> case al_truthy(grpc_send(Coord, {gsfinish, Sid, 2, "handler crashed", "", nil, #{}})) of
            true -> nil;
            false -> acr_supervisor:exit_actor(Coord, kill)
        end,
        crashed
    end.

%% Spawn a watcher that spawns, monitors and supervises the handler actor for stream sid.
% local
% !caps: (!io !actors !e !try)
% -spec gs_spawn_handler(pid(), integer(), gsdispatchof(), string(), string(), #{string() => string()}) -> pid().
gs_spawn_handler(Coord, Sid, Dispatch, Path, Req, Md) ->
    spawn(fun() -> al_apply(fun() -> Wme = self(),
    Hp = spawn(fun() -> al_apply(fun() -> Dispatch(Coord, Sid, Path, Req, Md),
    (Wme ! {gshandlerfin}),
    done end, nil) end),
    erlang:monitor(process, Hp),
    erlang:monitor(process, Coord),
    gs_watch(Coord, Sid, Hp) end, nil) end).

%% Handler metadata: request headers with "-bin" values decoded, client-sent grpc-peer-cert-bin
%% removed, and the verified mTLS client certificate (DER) added under grpc-peer-cert-bin.
% local
% !caps: !e
% -spec gs_handler_md(gsconn(), #{string() => string()}) -> #{string() => string()}.
gs_handler_md(St, Hdrs) ->
    Md = md_decode(maps:remove("grpc-peer-cert", maps:remove("grpc-peer-cert-bin", Hdrs))),
    case (al_len(gsconn_peer_cert(St)) =:= 0) of
        true -> Md;
        false -> al_put(Md, "grpc-peer-cert-bin", gsconn_peer_cert(St))
    end.

%% Calculate one RPC deadline from the first HEADERS, including the configured server cap.
%% Clamps effective duration to 1_000_000_000 ms (~11.5 days) so ns conversion never wraps i64.
% local
% !caps: !e
% -spec gs_deadline(gsconn(), #{string() => string()}, integer()) -> integer().
gs_deadline(St, Hdrs, AtNs) ->
    Cap = grpcserveropts_max_handler_ms(gsconn_opts(St)),
    Tmo = case maps:is_key("grpc-timeout", Hdrs) of
        true -> grpc_parse_timeout(maps:get("grpc-timeout", Hdrs, nil));
        false -> -1
    end,
    Eff0 = case (Tmo < 0) of
        true -> case (Cap > 0) of
            true -> Cap;
            false -> -1
        end;
        false -> case (Cap > 0) of
            true -> imin(Cap, Tmo);
            false -> Tmo
        end
    end,
    Eff = case (Eff0 > 1000000000) of
        true -> 1000000000;
        false -> Eff0
    end,
    case (Eff < 0) of
        true -> 0;
        false -> al_wrap((AtNs + al_wrap((Eff * 1000000))))
    end.

%% Detect expiration without treating the zero sentinel as an elapsed deadline.
% local
% -spec gs_expired_p(gsstream(), integer()) -> boolean().
gs_expired_p(S, Now) ->
    ((gsstream_deadline(S) > 0) andalso (gsstream_deadline(S) =< Now)).

%% Drop unsent DATA at expiration. Reset if sending trailers would leave a partial gRPC message.
% local
% !caps: (!actors !e)
% -spec gs_expire(gsconn(), integer(), gsstream()) -> gsconn().
gs_expire(St, Sid, S) ->
    case (not al_truthy(gsstream_resp_started(S))) of
        true -> gs_reject(St, Sid, gsstream_remote_closed(S), 4, "deadline exceeded");
        false -> case (gsstream_out_off(S) > 0) of
            true -> gs_reset(St, Sid, 8);
            false -> gs_drop(gs_emit_headers(St, Sid, gs_status_pairs(4, "deadline exceeded", #{}), true), Sid)
        end
    end.

%% Validate a complete request body: exactly one uncompressed message within max-recv is required
%% (anything else is INTERNAL or RESOURCE_EXHAUSTED), then the handler actor starts unless max-streams
%% handlers (cancelled ones included) are still live, which keeps rapid resets bounded.
% local
% !caps: (!io !actors !e !try)
% -spec gs_dispatch_body(gsconn(), integer(), gsstream(), string()) -> gsconn().
gs_dispatch_body(St, Sid, S0, Body) ->
    case acr_proto:grpc_decode_stream(Body) of
        _ -> gs_drop(gs_trailers_only(St, Sid, 13, ("malformed grpc request frame: " ++ e), #{}), Sid);
        _ -> case (not (al_len(frames) =:= 1)) of
            true -> gs_drop(
                gs_trailers_only(
                    St,
                    Sid,
                    13,
                    ("unary request must carry exactly one message, got " ++ al_str(al_len(frames))),
                    #{}
                ),
                Sid
            );
            false -> case al_truthy(acr_proto:grpcframe_compressed(al_car(frames))) of
                true -> gs_drop(gs_trailers_only(St, Sid, 13, "compressed message without grpc-encoding", #{}), Sid);
                false -> case (al_len(acr_proto:grpcframe_payload(al_car(frames))) > grpcserveropts_max_recv(gsconn_opts(St))) of
                    true -> gs_drop(gs_trailers_only(St, Sid, 8, "request exceeds max receive message size", #{}), Sid);
                    false -> case (al_len(gsconn_watchers(St)) >= grpcserveropts_max_streams(gsconn_opts(St))) of
                        true -> gs_drop(gs_trailers_only(St, Sid, 14, "too many in-flight handlers", #{}), Sid);
                        false -> Md = gs_handler_md(St, gsstream_headers(S0)),
                        case al_truthy(gs_expired_p(S0, acr_net:acr_monotonic_ns())) of
                            true -> gs_expire(St, Sid, S0);
                            false ->
                                W = gs_spawn_handler(
                                    self(),
                                    Sid,
                                    gsconn_routes_dispatch(St),
                                    gsstream_path(S0),
                                    acr_proto:grpcframe_payload(al_car(frames)),
                                    Md
                                ),
                                erlang:monitor(process, W),
                                gs_put(
                                    gs_bump(gsconn_with_watchers(St, al_put(gsconn_watchers(St), W, true))),
                                    Sid,
                                    gsstream_with_watcher(S0, W)
                                )
                        end
                    end
                end
            end
        end;
        _ -> nil
    end.

%% Dispatch a stream whose request is complete; only a started handler counts as idle-budget progress,
%% so malformed or empty requests cannot keep a connection alive.
% local
% !caps: (!io !actors !e !try)
% -spec gs_dispatch(gsconn(), integer(), gsstream()) -> gsconn().
gs_dispatch(St, Sid, S) ->
    case al_truthy(gs_expired_p(S, acr_net:acr_monotonic_ns())) of
        true -> gs_expire(St, Sid, S);
        false ->
            gs_dispatch_body(
                St,
                Sid,
                gsstream_with_chunks(S, nil),
                bytes_concat(lists:reverse(gsstream_chunks(S)))
            )
    end.

%% Connection-specific header names forbidden in HTTP/2 (RFC 9113 Section 8.2.2).
% local
% -spec conn_specific_p(string()) -> boolean().
conn_specific_p(K) ->
    ((K =:= "connection") orelse
        (K =:= "keep-alive") orelse
        (K =:= "proxy-connection") orelse
        (K =:= "transfer-encoding") orelse
        (K =:= "upgrade")).

%% True when a header value holds no NUL, CR or LF byte.
% local
% -spec hv_ok_loop(string(), integer(), integer()) -> boolean().
hv_ok_loop(V, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(begin
            C = al_at(V, I),
            ((C =:= 0) orelse (C =:= 10) orelse (C =:= 13))
        end) of
            true -> nil;
            false -> hv_ok_loop(V, al_wrap((I + 1)), N)
        end
    end.

%% True for ASCII SP or HTAB.
% local
% -spec ws_byte_p(integer()) -> boolean().
ws_byte_p(C) ->
    ((C =:= 32) orelse (C =:= 9)).

%% RFC 9113 Section 8.2.1 field value check: no NUL, CR or LF anywhere and no leading or trailing
%% SP or HTAB.
% local
% -spec hv_ok(string()) -> boolean().
hv_ok(V) ->
    N = al_len(V),
    case al_truthy(hv_ok_loop(V, 0, N)) of
        true ->
            ((N =:= 0) orelse
                (not (al_truthy(ws_byte_p(al_at(V, 0))) orelse al_truthy(ws_byte_p(al_at(V, al_wrap((N - 1))))))));
        false -> nil
    end.

%% True when a header name holds no uppercase, control, space, DEL, non-ASCII or colon byte.
% local
% -spec hn_ok_loop(string(), integer(), integer()) -> boolean().
hn_ok_loop(K, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(begin
            C = al_at(K, I),
            ((C =< 32) orelse (C >= 127) orelse ((C >= 65) andalso (C =< 90)) orelse (C =:= 58))
        end) of
            true -> nil;
            false -> hn_ok_loop(K, al_wrap((I + 1)), N)
        end
    end.

%% A failed header validation result carrying detail d.
% local
% -spec make_gsreqhdrs_err(#{string() => string()}, #{string() => string()}, string()) -> gsreqhdrs().
make_gsreqhdrs_err(Ps, Hs, D) ->
    make_gsreqhdrs(D, Ps, Hs).

%% Join each field once, in wire order, keeping cookies' distinct HTTP/2 separator.
% local
% -spec gs_join_hdrs(#{string() => list(string())}, list(string()), #{string() => string()}) -> #{string() => string()}.
gs_join_hdrs(Frags, Ks, Out) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Out;
        false ->
            K = al_car(Ks),
            Parts = maps:get(K, Frags, nil),
            gs_join_hdrs(Frags, al_cdr(Ks), al_put(Out, K, bytes_concat(lists:reverse(Parts))))
    end.

%% Validate decoded fields in wire order; hold duplicates as fragments until the entire list is valid.
% local
% -spec gs_parse_hdrs(list({string(), string()}), boolean(), boolean(), gsreqhdrs(), #{string() => list(string())}) -> gsreqhdrs().
gs_parse_hdrs(Pairs, TrailersP, SeenReg, R, Frags) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true ->
            gsreqhdrs_with_headers(
                R,
                case al_truthy(TrailersP) of
                    true -> #{};
                    false -> gs_join_hdrs(Frags, maps:keys(Frags), #{})
                end
            );
        false ->
            K = al_car(al_car(Pairs)),
            V = al_cdr(al_car(Pairs)),
            Ps = gsreqhdrs_pseudo(R),
            Hs = gsreqhdrs_headers(R),
            case (al_len(K) =:= 0) of
                true -> make_gsreqhdrs_err(Ps, Hs, "empty header name");
                false -> case (not al_truthy(hv_ok(V))) of
                    true -> make_gsreqhdrs_err(Ps, Hs, "invalid header value");
                    false -> case (al_at(K, 0) =:= 58) of
                        true -> case al_truthy(TrailersP) of
                            true -> make_gsreqhdrs_err(Ps, Hs, "pseudo-header in trailers");
                            false -> case al_truthy(SeenReg) of
                                true -> make_gsreqhdrs_err(Ps, Hs, "pseudo-header after regular header");
                                false -> case (not ((K =:= ":method") orelse (K =:= ":scheme") orelse (K =:= ":path") orelse (K =:= ":authority"))) of
                                    true -> make_gsreqhdrs_err(Ps, Hs, ("unknown pseudo-header " ++ K));
                                    false -> case maps:is_key(K, Ps) of
                                        true -> make_gsreqhdrs_err(Ps, Hs, ("duplicate pseudo-header " ++ K));
                                        false -> gs_parse_hdrs(al_cdr(Pairs), TrailersP, nil, gsreqhdrs_with_pseudo(R, al_put(Ps, K, V)), Frags)
                                    end
                                end
                            end
                        end;
                        false -> case (not al_truthy(hn_ok_loop(K, 0, al_len(K)))) of
                            true -> make_gsreqhdrs_err(Ps, Hs, "invalid header name");
                            false -> case al_truthy(conn_specific_p(K)) of
                                true -> make_gsreqhdrs_err(Ps, Hs, ("connection-specific header " ++ K));
                                false -> case ((K =:= "te") andalso (not (V =:= "trailers"))) of
                                    true -> make_gsreqhdrs_err(Ps, Hs, "te other than trailers");
                                    false -> Prev = al_map_get_or(Frags, K, nil),
                                    Parts = case (Prev =:= nil orelse Prev =:= []) of
                                        true -> [V];
                                        false ->
                                            [V | al_cons(case (K =:= "cookie") of
    true -> "; ";
    false -> ", "
end, Prev)]
                                    end,
                                    gs_parse_hdrs(
                                        al_cdr(Pairs),
                                        TrailersP,
                                        true,
                                        R,
                                        case al_truthy(TrailersP) of
                                            true -> Frags;
                                            false -> al_put(Frags, K, Parts)
                                        end
                                    )
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Check required request pseudo-headers after parsing (RFC 9113 Section 8.3.1).
% local
% -spec gs_req_hdrs(list({string(), string()})) -> gsreqhdrs().
gs_req_hdrs(Pairs) ->
    R = gs_parse_hdrs(Pairs, nil, nil, make_gsreqhdrs("", #{}, #{}), #{}),
    Ps = gsreqhdrs_pseudo(R),
    case (not (gsreqhdrs_err(R) =:= "")) of
        true -> R;
        false -> case (not (maps:is_key(":method", Ps) andalso maps:is_key(":scheme", Ps) andalso maps:is_key(":path", Ps))) of
            true -> gsreqhdrs_with_err(R, "missing required pseudo-header");
            false -> case ((al_len(maps:get(":method", Ps, nil)) =:= 0) orelse
                (al_len(maps:get(":scheme", Ps, nil)) =:= 0) orelse
                (al_len(maps:get(":path", Ps, nil)) =:= 0)) of
                true -> gsreqhdrs_with_err(R, "empty required pseudo-header");
                false -> R
            end
        end
    end.

%% Open a validated new stream: answer HTTP and gRPC protocol errors at once, otherwise record it
%% (dispatching immediately when the HEADERS already ended the stream).
% local
% !caps: (!io !actors !e !try)
% -spec gs_open_stream(gsconn(), integer(), list({string(), string()}), boolean(), integer()) -> gsconn().
gs_open_stream(St, Sid, Pairs, Es, AtNs) ->
    R = gs_req_hdrs(Pairs),
    Ps = gsreqhdrs_pseudo(R),
    Hs = gsreqhdrs_headers(R),
    Path = al_map_get_or(Ps, ":path", ""),
    TmoS = al_map_get_or(Hs, "grpc-timeout", ""),
    Enc = al_map_get_or(Hs, "grpc-encoding", "identity"),
    case (not (gsreqhdrs_err(R) =:= "")) of
        true -> gs_push(St, acr_h2:acr_h2_frame_rst_stream(Sid, 1));
        false -> case (not (maps:get(":method", Ps, nil) =:= "POST")) of
            true -> gs_reject_http(St, Sid, Es, 405);
            false -> case (not al_truthy(grpc_content_type_p(al_map_get_or(Hs, "content-type", "")))) of
                true -> gs_reject_http(St, Sid, Es, 415);
                false -> case (not (al_map_get_or(Hs, "te", "") =:= "trailers")) of
                    true -> gs_reject(St, Sid, Es, 13, "te: trailers required");
                    false -> case (not (Enc =:= "identity")) of
                        true -> gs_reject(St, Sid, Es, 12, ("unsupported grpc-encoding " ++ Enc));
                        false -> case (maps:is_key("grpc-timeout", Hs) andalso (grpc_parse_timeout(TmoS) < 0)) of
                            true -> gs_reject(St, Sid, Es, 13, "malformed grpc-timeout");
                            false -> case (not maps:is_key(Path, gsconn_routes_paths(St))) of
                                true -> gs_reject(St, Sid, Es, 12, ("unknown method " ++ Path));
                                false -> S = make_gsstream(
                                    Path,
                                    Hs,
                                    nil,
                                    0,
                                    gs_stream_window(),
                                    0,
                                    Es,
                                    nil,
                                    gsconn_peer_init_win(St),
                                    nil,
                                    nil,
                                    0,
                                    0,
                                    nil,
                                    nil,
                                    nil,
                                    gs_deadline(St, Hs, AtNs),
                                    AtNs
                                ),
                                St1 = gs_put(St, Sid, S),
                                case al_truthy(gs_expired_p(S, acr_net:acr_monotonic_ns())) of
                                    true -> gs_expire(St1, Sid, S);
                                    false -> case al_truthy(Es) of
                                        true -> gs_dispatch(St1, Sid, S);
                                        false -> St1
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Skip a length-prefixed HPACK literal without decoding its string bytes.
% local
% -spec gs_hpack_skip_str(string(), integer()) -> integer().
gs_hpack_skip_str(Block, Pos) ->
    case acr_h2:acr_h2_hpack_int_decode(Block, Pos, 7) of
        _ -> -1;
        _ -> case (size > al_wrap((al_len(Block) - start))) of
            true -> -1;
            false -> al_wrap((start + size))
        end;
        _ -> nil
    end.

%% Locate the end of a literal field; indexed fields and size updates end at the prefix integer.
% local
% -spec gs_hpack_field_end(string(), integer(), integer()) -> integer().
gs_hpack_field_end(Block, Pos, Prefix) ->
    case acr_h2:acr_h2_hpack_int_decode(Block, Pos, Prefix) of
        _ -> -1;
        _ -> case ((Prefix =:= 7) orelse (Prefix =:= 5)) of
            true -> next;
            false ->
                Val = case (idx =:= 0) of
                    true -> gs_hpack_skip_str(Block, next);
                    false -> next
                end,
                case (Val < 0) of
                    true -> -1;
                    false -> gs_hpack_skip_str(Block, Val)
                end
        end;
        _ -> nil
    end.

%% Decode one representation at a time, charging RFC 7541 field sizes and bounding leading dynamic
%% table size updates before retaining any pair. On overflow close the connection.
% local
% -spec gs_hpack_decode(acr_h2:hpackctx(), string(), integer(), integer(), integer(), integer(), list({string(), string()})) -> acr_h2:hpackdecoderes().
gs_hpack_decode(Ctx, Block, Pos, Size, Count, Upds, Acc) ->
    case (Pos =:= al_len(Block)) of
        true -> acr_h2:hpackok(lists:reverse(Acc), Ctx);
        false ->
            B = al_at(Block, Pos),
            Prefix = case (B >= 128) of
                true -> 7;
                false -> case (B >= 64) of
                    true -> 6;
                    false -> case (B >= 32) of
                        true -> 5;
                        false -> 4
                    end
                end
            end,
            Next = gs_hpack_field_end(Block, Pos, Prefix),
            case (Next < 0) of
                true -> acr_h2:hpackerr("truncated HPACK representation");
                false -> case ((Prefix =:= 5) andalso (Count > 0)) of
                    true -> acr_h2:hpackerr("HPACK size update after header field");
                    false -> case ((Prefix =:= 5) andalso (Upds >= 32)) of
                        true -> acr_h2:hpackerr("too many HPACK dynamic table size updates");
                        false -> case ((not (Prefix =:= 5)) andalso (Count >= 128)) of
                            true -> acr_h2:hpackerr("too many decoded header fields");
                            false -> case acr_h2:acr_h2_hpack_decode(Ctx, al_sub(Block, Pos, Next)) of
                                _ -> acr_h2:hpackerr(detail);
                                _ -> case (fields =:= nil orelse fields =:= []) of
                                    true -> gs_hpack_decode(ctx1, Block, Next, Size, Count, al_wrap((Upds + 1)), Acc);
                                    false ->
                                        P = al_car(fields),
                                        Total = al_wrap((Size + al_wrap((32 + al_wrap((al_len(al_car(P)) + al_len(al_cdr(P)))))))),
                                        case (Total > 65536) of
                                            true -> acr_h2:hpackerr("decoded header list exceeds 64 KiB");
                                            false -> gs_hpack_decode(ctx1, Block, Next, Total, al_wrap((Count + 1)), Upds, al_cons(P, Acc))
                                        end
                                end;
                                _ -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Decode before admitting the stream, since all header blocks share a dynamic table.
% local
% !caps: (!io !actors !e !try)
% -spec gs_finish_headers(gsconn(), integer(), string(), boolean(), integer()) -> gsconn() | nil.
gs_finish_headers(St, Sid, Block, Es, AtNs) ->
    case gs_hpack_decode(gsconn_dec(St), Block, 0, 0, 0, 0, nil) of
        _ -> gs_fatal(St, 9, detail);
        _ -> St1 = gsconn_with_dec(St, dec1),
        Ss = gsconn_streams(St1),
        case maps:is_key(Sid, Ss) of
            true -> S = maps:get(Sid, Ss, nil),
            case al_truthy(gsstream_remote_closed(S)) of
                true -> gs_reset(St1, Sid, 5);
                false -> case (not al_truthy(Es)) of
                    true -> gs_reset(St1, Sid, 1);
                    false -> case (not (gsreqhdrs_err(gs_parse_hdrs(pairs, true, nil, make_gsreqhdrs("", #{}, #{}), #{})) =:= "")) of
                        true -> gs_reset(St1, Sid, 1);
                        false -> S1 = gsstream_with_remote_closed(S, true),
                        gs_dispatch(gs_put(St1, Sid, S1), Sid, S1)
                    end
                end
            end;
            false -> case ((Sid band 1) =:= 0) of
                true -> gs_fatal(St1, 1, "even stream id from client");
                false -> case (Sid =< gsconn_last_sid(St1)) of
                    true -> gs_push(St1, acr_h2:acr_h2_frame_rst_stream(Sid, 5));
                    false -> St2 = gsconn_with_last_sid(St1, Sid),
                    case al_truthy(gsconn_goaway_in(St2)) of
                        true -> gs_push(St2, acr_h2:acr_h2_frame_rst_stream(Sid, 7));
                        false -> case ((al_len(gsconn_streams(St2)) >= grpcserveropts_max_streams(gsconn_opts(St2))) orelse
                            (al_len(gsconn_watchers(St2)) >= grpcserveropts_max_streams(gsconn_opts(St2)))) of
                            true -> gs_push(St2, acr_h2:acr_h2_frame_rst_stream(Sid, 7));
                            false -> gs_open_stream(St2, Sid, pairs, Es, AtNs)
                        end
                    end
                end
            end
        end;
        _ -> nil
    end.

%% Strip PADDED and PRIORITY fields from a validated HEADERS payload.
% local
% -spec strip_headers(integer(), string()) -> string().
strip_headers(Flags, Payload) ->
    Padded = (not ((Flags band 8) =:= 0)),
    Prio = (not ((Flags band 32) =:= 0)),
    Pad = case al_truthy(Padded) of
        true -> al_at(Payload, 0);
        false -> 0
    end,
    Start = al_wrap((case al_truthy(Padded) of
    true -> 1;
    false -> 0
end + case al_truthy(Prio) of
    true -> 5;
    false -> 0
end)),
    al_sub(Payload, Start, al_wrap((al_len(Payload) - Pad))).

%% Strip PADDED bytes from a validated DATA payload.
% local
% -spec strip_data(integer(), string()) -> string().
strip_data(Flags, Payload) ->
    case ((Flags band 8) =:= 0) of
        true -> Payload;
        false -> al_sub(Payload, 1, al_wrap((al_len(Payload) - al_at(Payload, 0))))
    end.

%% Handle HEADERS: start a CONTINUATION sequence or finish the block now.
% local
% !caps: (!io !actors !e !try)
% -spec gs_on_headers(gsconn(), acr_h2:h2frame(), integer()) -> gsconn() | nil.
gs_on_headers(St, Frame, AtNs) ->
    Flags = acr_h2:h2frame_flags(Frame),
    Sid = acr_h2:h2frame_stream_id(Frame),
    Es = (not ((Flags band 1) =:= 0)),
    Block = strip_headers(Flags, acr_h2:h2frame_payload(Frame)),
    case ((Flags band 4) =:= 0) of
        true ->
            gsconn_with_cont_at(
                gsconn_with_cont_es(gsconn_with_cont_chunks(gsconn_with_cont_sid(St, Sid), [Block]), Es),
                AtNs
            );
        false -> gs_finish_headers(St, Sid, Block, Es, AtNs)
    end.

%% Sum of fragment lengths.
% local
% -spec chunks_len(list(string()), integer()) -> integer().
chunks_len(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> chunks_len(al_cdr(Xs), al_wrap((Acc + al_len(al_car(Xs)))))
    end.

%% Handle a frame while a header block is open: only CONTINUATION on the same stream is legal, and
%% blocks over 64 frames or 256 KiB are refused (ENHANCE_YOUR_CALM).
% local
% !caps: (!io !actors !e !try)
% -spec gs_on_continuation(gsconn(), acr_h2:h2frame()) -> gsconn() | nil.
gs_on_continuation(St, Frame) ->
    Sid = gsconn_cont_sid(St),
    case ((not (acr_h2:h2frame_ftype(Frame) =:= 9)) orelse
        (not (acr_h2:h2frame_stream_id(Frame) =:= Sid))) of
        true -> gs_fatal(St, 1, "expected CONTINUATION");
        false ->
            Chunks = al_cons(acr_h2:h2frame_payload(Frame), gsconn_cont_chunks(St)),
            case ((al_len(Chunks) > 64) orelse (chunks_len(Chunks, 0) > 262144)) of
                true -> gs_fatal(St, 11, "header block too large");
                false -> case ((acr_h2:h2frame_flags(Frame) band 4) =:= 0) of
                    true -> gsconn_with_cont_chunks(St, Chunks);
                    false -> Es = gsconn_cont_es(St),
                    gs_finish_headers(
                        gsconn_with_cont_es(gsconn_with_cont_chunks(gsconn_with_cont_sid(St, 0), nil), nil),
                        Sid,
                        bytes_concat(lists:reverse(Chunks)),
                        Es,
                        gsconn_cont_at(St)
                    )
                end
            end
    end.

%% Credit the connection receive window once a quarter of it has been consumed.
% local
% !caps: !e
% -spec gs_credit_conn(gsconn(), integer()) -> gsconn().
gs_credit_conn(St, N) ->
    Un = al_wrap((gsconn_conn_unacked(St) + N)),
    case (Un >= al_wrap(al_div(gs_conn_window(), 4))) of
        true ->
            gs_push(
                gsconn_with_conn_unacked(gsconn_with_conn_recv_win(St, al_wrap((gsconn_conn_recv_win(St) + Un))), 0),
                acr_h2:acr_h2_frame_window_update(0, Un)
            );
        false -> gsconn_with_conn_unacked(St, Un)
    end.

%% Request body bytes that count as one unit of idle-budget progress, so a 1-byte trickle cannot
%% keep an otherwise idle connection alive.
% local
% -spec gs_rx_unit() -> integer().
gs_rx_unit() ->
    16384.

%% Record one progress event (first SETTINGS, handler start or finish, response DATA, request body).
% local
% !caps: !e
% -spec gs_bump(gsconn()) -> gsconn().
gs_bump(St) ->
    gsconn_with_activity(St, al_wrap((gsconn_activity(St) + 1))).

%% Count accepted request body bytes, recording progress once per gs-rx-unit bytes.
% local
% !caps: !e
% -spec gs_rx_credit(gsconn(), integer()) -> gsconn().
gs_rx_credit(St, N) ->
    Total = al_wrap((gsconn_rx_progress(St) + N)),
    case (Total >= gs_rx_unit()) of
        true -> gs_bump(gsconn_with_rx_progress(St, 0));
        false -> gsconn_with_rx_progress(St, Total)
    end.

%% Handle DATA: enforce connection and stream receive windows, the request size bound and stream
%% state, buffer the body, return window credit, and dispatch on END_STREAM.
% local
% !caps: (!io !actors !e !try)
% -spec gs_on_data(gsconn(), acr_h2:h2frame(), integer()) -> gsconn() | nil.
gs_on_data(St, Frame, AtNs) ->
    Sid = acr_h2:h2frame_stream_id(Frame),
    Flags = acr_h2:h2frame_flags(Frame),
    Payload = acr_h2:h2frame_payload(Frame),
    N = al_len(Payload),
    Es = (not ((Flags band 1) =:= 0)),
    Cwin = al_wrap((gsconn_conn_recv_win(St) - N)),
    case (Cwin < 0) of
        true -> gs_fatal(St, 3, "connection receive window exceeded");
        false ->
            St0 = gs_credit_conn(gsconn_with_conn_recv_win(St, Cwin), N),
            Ss = gsconn_streams(St0),
            case ((not maps:is_key(Sid, Ss)) andalso al_truthy(gs_idle_sid_p(St0, Sid))) of
                true -> gs_fatal(St0, 1, "DATA on idle stream");
                false -> case (not maps:is_key(Sid, Ss)) of
                    true -> St0;
                    false -> case al_truthy(gsstream_remote_closed(maps:get(Sid, Ss, nil))) of
                        true -> gs_reset(St0, Sid, 5);
                        false -> case (al_wrap((gsstream_recv_win(maps:get(Sid, Ss, nil)) - N)) < 0) of
                            true -> gs_reset(St0, Sid, 3);
                            false -> S = maps:get(Sid, Ss, nil),
                            Data = strip_data(Flags, Payload),
                            Total = al_wrap((gsstream_recv_bytes(S) + al_len(Data))),
                            case (Total > al_wrap((grpcserveropts_max_recv(gsconn_opts(St0)) + 5))) of
                                true -> gs_reject(St0, Sid, Es, 8, "request exceeds max receive message size");
                                false ->
                                    Un = al_wrap((gsstream_unacked(S) + N)),
                                    Credit = ((not al_truthy(Es)) andalso (Un >= al_wrap(al_div(gs_stream_window(), 4)))),
                                    S1 = make_gsstream(
                                        gsstream_path(S),
                                        gsstream_headers(S),
                                        case (al_len(Data) > 0) of
                                            true -> al_cons(Data, gsstream_chunks(S));
                                            false -> gsstream_chunks(S)
                                        end,
                                        Total,
                                        al_wrap((al_wrap((gsstream_recv_win(S) - N)) + case al_truthy(Credit) of
                                            true -> Un;
                                            false -> 0
                                        end)),
                                        case al_truthy(Credit) of
                                            true -> 0;
                                            false -> Un
                                        end,
                                        Es,
                                        gsstream_watcher(S),
                                        gsstream_send_win(S),
                                        gsstream_resp_started(S),
                                        gsstream_out(S),
                                        gsstream_out_off(S),
                                        gsstream_out_bytes(S),
                                        gsstream_trailers(S),
                                        gsstream_finished(S),
                                        gsstream_waiter(S),
                                        gsstream_deadline(S),
                                        case (al_len(Data) > 0) of
                                            true -> AtNs;
                                            false -> gsstream_rx_at(S)
                                        end
                                    ),
                                    St1 = gs_put(
                                        gs_rx_credit(
                                            case al_truthy(Credit) of
                                                true -> gs_push(St0, acr_h2:acr_h2_frame_window_update(Sid, Un));
                                                false -> St0
                                            end,
                                            al_len(Data)
                                        ),
                                        Sid,
                                        S1
                                    ),
                                    case al_truthy(Es) of
                                        true -> gs_dispatch(St1, Sid, S1);
                                        false -> St1
                                    end
                            end
                        end
                    end
                end
            end
    end.

%% Add delta to every stream send window, reporting whether any exceeds 2^31 - 1.
% local
% -spec gs_adjust_wins(#{integer() => gsstream()}, list(integer()), integer(), boolean()) -> {#{integer() => gsstream()}, boolean()}.
gs_adjust_wins(Ss, Ks, Delta, Over) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(Ss, Over);
        false ->
            S = maps:get(al_car(Ks), Ss, nil),
            Nw = al_wrap((gsstream_send_win(S) + Delta)),
            gs_adjust_wins(
                al_put(Ss, al_car(Ks), gsstream_with_send_win(S, Nw)),
                al_cdr(Ks),
                Delta,
                case Over of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (Nw > 2147483647) end
            )
    end.

%% Apply SETTINGS entries from off (RFC 9113 Section 6.5.2), returning the first error code or 0.
% local
% !caps: !e
% -spec gs_settings_loop(gsconn(), string(), integer()) -> gsset().
gs_settings_loop(St, P, Off) ->
    case (Off >= al_len(P)) of
        true -> make_gsset(0, St);
        false ->
            Id = rd_u16(P, Off),
            V = rd_u32(P, al_wrap((Off + 2))),
            Next = al_wrap((Off + 6)),
            case (Id =:= 1) of
                true -> gs_settings_loop(gsconn_with_enc(St, acr_h2:acr_h2_hpack_set_proto_max(gsconn_enc(St), V)), P, Next);
                false -> case ((Id =:= 2) andalso (V > 1)) of
                    true -> make_gsset(1, St);
                    false -> case (Id =:= 4) of
                        true -> case (V > 2147483647) of
                            true -> make_gsset(3, St);
                            false ->
                                Delta = al_wrap((V - gsconn_peer_init_win(St))),
                                Ss = gsconn_streams(St),
                                Adj = gs_adjust_wins(Ss, maps:keys(Ss), Delta, nil),
                                case al_truthy(al_cdr(Adj)) of
                                    true -> make_gsset(3, St);
                                    false -> gs_settings_loop(gsconn_with_peer_init_win(gsconn_with_streams(St, al_car(Adj)), V), P, Next)
                                end
                        end;
                        false -> case (Id =:= 5) of
                            true -> case ((V < 16384) orelse (V > 16777215)) of
                                true -> make_gsset(1, St);
                                false -> gs_settings_loop(gsconn_with_peer_max_frame(St, V), P, Next)
                            end;
                            false -> gs_settings_loop(St, P, Next)
                        end
                    end
                end
            end
    end.

%% True for a stream ID that is still idle: every even ID (the server never pushes) and every odd ID
%% above the highest one the client opened (RFC 9113 Sections 5.1 and 5.1.1).
% local
% !caps: !e
% -spec gs_idle_sid_p(gsconn(), integer()) -> boolean().
gs_idle_sid_p(St, Sid) ->
    (((Sid band 1) =:= 0) orelse (Sid > gsconn_last_sid(St))).

%% Handle WINDOW_UPDATE for the connection or one stream, then send any DATA it unblocked.
% local
% !caps: (!io !actors !try !e)
% -spec gs_on_window_update(gsconn(), integer(), integer()) -> gsconn() | nil.
gs_on_window_update(St, Sid, Inc) ->
    Ss = gsconn_streams(St),
    case ((Inc =:= 0) andalso (Sid =:= 0)) of
        true -> gs_fatal(St, 1, "zero connection WINDOW_UPDATE");
        false -> case ((Inc =:= 0) andalso (not maps:is_key(Sid, Ss)) andalso al_truthy(gs_idle_sid_p(St, Sid))) of
            true -> gs_fatal(St, 1, "WINDOW_UPDATE on idle stream");
            false -> case (Inc =:= 0) of
                true -> gs_reset(St, Sid, 1);
                false -> case (Sid =:= 0) of
                    true -> Nw = al_wrap((gsconn_conn_send_win(St) + Inc)),
                    case (Nw > 2147483647) of
                        true -> gs_fatal(St, 3, "connection window overflow");
                        false -> gs_drain(gsconn_with_conn_send_win(St, Nw))
                    end;
                    false -> case maps:is_key(Sid, Ss) of
                        true -> Nw_1 = al_wrap((gsstream_send_win(maps:get(Sid, Ss, nil)) + Inc)),
                        case (Nw_1 > 2147483647) of
                            true -> gs_reset(St, Sid, 3);
                            false -> gs_drain(gs_put(St, Sid, gsstream_with_send_win(maps:get(Sid, Ss, nil), Nw_1)))
                        end;
                        false -> case al_truthy(gs_idle_sid_p(St, Sid)) of
                            true -> gs_fatal(St, 1, "WINDOW_UPDATE on idle stream");
                            false -> St
                        end
                    end
                end
            end
        end
    end.

%% Dispatch one validated frame by type; nil means the connection was torn down.
% local
% !caps: (!io !actors !e !try)
% -spec gs_on_frame(gsconn(), acr_h2:h2frame(), integer()) -> gsconn() | nil.
gs_on_frame(St, Frame, AtNs) ->
    Ftype = acr_h2:h2frame_ftype(Frame),
    Flags = acr_h2:h2frame_flags(Frame),
    Sid = acr_h2:h2frame_stream_id(Frame),
    Payload = acr_h2:h2frame_payload(Frame),
    case (not (gsconn_cont_sid(St) =:= 0)) of
        true -> gs_on_continuation(St, Frame);
        false -> case ((not al_truthy(gsconn_got_settings(St))) andalso
            (not ((Ftype =:= 4) andalso ((Flags band 1) =:= 0)))) of
            true -> gs_fatal(St, 1, "first frame must be SETTINGS");
            false -> case (Ftype =:= 0) of
                true -> gs_on_data(St, Frame, AtNs);
                false -> case (Ftype =:= 1) of
                    true -> gs_on_headers(St, Frame, AtNs);
                    false -> case (Ftype =:= 3) of
                        true -> case ((not maps:is_key(Sid, gsconn_streams(St))) andalso al_truthy(gs_idle_sid_p(St, Sid))) of
                            true -> gs_fatal(St, 1, "RST_STREAM on idle stream");
                            false -> gs_drop(St, Sid)
                        end;
                        false -> case (Ftype =:= 4) of
                            true -> case (not ((Flags band 1) =:= 0)) of
                                true -> St;
                                false ->
                                    R = gs_settings_loop(
                                        case al_truthy(gsconn_got_settings(St)) of
                                            true -> St;
                                            false -> gs_bump(gsconn_with_got_settings(St, true))
                                        end,
                                        Payload,
                                        0
                                    ),
                                    case (gsset_err(R) =:= 0) of
                                        true -> gs_drain(gs_push(gsset_st(R), acr_h2:acr_h2_frame_settings_ack()));
                                        false -> gs_fatal(St, gsset_err(R), "invalid SETTINGS")
                                    end
                            end;
                            false -> case (Ftype =:= 5) of
                                true -> gs_fatal(St, 1, "PUSH_PROMISE from client");
                                false -> case (Ftype =:= 6) of
                                    true -> case ((Flags band 1) =:= 0) of
                                        true -> gs_push(St, acr_h2:acr_h2_frame_ping(Payload, true));
                                        false -> St
                                    end;
                                    false -> case (Ftype =:= 7) of
                                        true -> gsconn_with_goaway_in(St, true);
                                        false -> case (Ftype =:= 8) of
                                            true -> gs_on_window_update(St, Sid, (rd_u32(Payload, 0) band 2147483647));
                                            false -> case (Ftype =:= 9) of
                                                true -> gs_fatal(St, 1, "unexpected CONTINUATION");
                                                false -> St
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

%% Cancel every live handler watcher and release every waiting emit.
% local
% !caps: (!actors !e)
% -spec gs_cancel_all(gsconn(), list(integer())) -> boolean().
gs_cancel_all(St, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            gs_drop(St, al_car(Ks)),
            gs_cancel_all(St, al_cdr(Ks))
    end.

%% Socket writes are split into chunks of this size so the write budget bounds progress, not volume.
% local
% -spec gs_write_chunk() -> integer().
gs_write_chunk() ->
    262144.

%% Connection write budget per chunk once SETTINGS arrived: a peer that accepts no bytes for 10 s is
%% dead. It never depends on any stream's RPC deadline; expired RPCs are ended per stream instead.
% local
% -spec gs_write_ms() -> integer().
gs_write_ms() ->
    10000.

%% Write data from off in gs-write-chunk pieces, each under its own ms budget.
% local
% !caps: (!io !actors !try)
% -spec gs_write_loop(acr_h2:h2transport(), string(), integer(), integer()) -> boolean().
gs_write_loop(Tr, Data, Off, Ms) ->
    case (Off >= al_len(Data)) of
        true -> true;
        false ->
            End = imin(al_len(Data), al_wrap((Off + gs_write_chunk()))),
            case al_truthy(tr_write_all(Tr, al_sub(Data, Off, End), Ms)) of
                true ->
                    gs_write_loop(Tr, Data, End, Ms);
                false -> nil
            end
    end.

%% Flush the output buffer under budget ms (at least 1).
% local
% !caps: (!io !actors !try !e)
% -spec gs_write_out_ms(gsconn(), integer()) -> boolean().
gs_write_out_ms(St, Ms) ->
    Wb = gsconn_wbuf(St),
    case (Wb =:= nil orelse Wb =:= []) of
        true -> true;
        false ->
            gs_write_loop(
                gsconn_tr(St),
                bytes_concat(lists:reverse(Wb)),
                0,
                case (Ms < 1) of
                    true -> 1;
                    false -> Ms
                end
            )
    end.

%% Flush the output buffer: bounded by the preface deadline until SETTINGS arrived, then by the
%% per-chunk connection write budget.
% local
% !caps: (!io !actors !try !e)
% -spec gs_write_out(gsconn()) -> boolean().
gs_write_out(St) ->
    gs_write_out_ms(
        St,
        case al_truthy(gsconn_got_settings(St)) of
            true -> gs_write_ms();
            false -> ms_until(gsconn_preface_until(St), acr_net:acr_monotonic_ns())
        end
    ).

%% Tear the connection down: cancel handlers and close the transport exactly once.
% local
% !caps: (!io !actors !try !e)
% -spec gs_shutdown(gsconn()) -> boolean().
gs_shutdown(St) ->
    gs_cancel_all(St, maps:keys(gsconn_streams(St))),
    tr_close(gsconn_tr(St)).

%% Connection error: queue GOAWAY with code and detail, write it (1 s budget: the peer may be the
%% reason the connection is going away), and tear down (always nil).
% local
% !caps: (!io !actors !try !e)
% -spec gs_fatal(gsconn(), integer(), string()) -> gsconn() | nil.
gs_fatal(St, Code, Detail) ->
    St1 = gs_push(St, acr_h2:acr_h2_frame_goaway(gsconn_last_sid(St), Code, Detail)),
    gs_write_out_ms(St1, 1000),
    gs_shutdown(St1),
    nil.

%% Idle budget of a connection in nanoseconds.
% local
% !caps: !e
% -spec gs_idle_ns(gsconn()) -> integer().
gs_idle_ns(St) ->
    al_wrap((grpcserveropts_idle_ms(gsconn_opts(St)) * 1000000)).

%% True for a stream still waiting for its request (no END_STREAM yet, so no handler).
% local
% -spec gs_awaiting_p(gsstream()) -> boolean().
gs_awaiting_p(S) ->
    ((not al_truthy(gsstream_remote_closed(S))) andalso al_null(gsstream_watcher(S))).

%% True for an incomplete request that received no bytes for the idle budget.
% local
% -spec gs_stalled_p(gsstream(), integer(), integer()) -> boolean().
gs_stalled_p(S, Now, IdleNs) ->
    case al_truthy(gs_awaiting_p(S)) of
        true ->
            (al_wrap((gsstream_rx_at(S) + IdleNs)) =< Now);
        false -> nil
    end.

%% Expire all due RPCs and cancel stalled requests before processing another frame or handler output.
% local
% !caps: (!actors !e)
% -spec gs_expire_due(gsconn(), list(integer()), integer()) -> gsconn().
gs_expire_due(St, Keys, Now) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> St;
        false ->
            Sid = al_car(Keys),
            S = maps:get(Sid, gsconn_streams(St), nil),
            gs_expire_due(
                case al_truthy(gs_expired_p(S, Now)) of
                    true -> gs_expire(St, Sid, S);
                    false -> case al_truthy(gs_stalled_p(S, Now, gs_idle_ns(St))) of
                        true -> gs_reject(St, Sid, nil, 1, "request idle timeout");
                        false -> St
                    end
                end,
                al_cdr(Keys),
                Now
            )
    end.

%% Recheck expiry after a blocking receive, before accepting new work for any stream.
% local
% !caps: (!io !actors !e)
% -spec gs_check_deadlines(gsconn()) -> gsconn().
gs_check_deadlines(St) ->
    gs_expire_due(St, maps:keys(gsconn_streams(St)), acr_net:acr_monotonic_ns()).

%% Bound the next blocking operation by the earliest RPC deadline or stalled-request cutoff.
% local
% -spec gs_next_deadline(#{integer() => gsstream()}, list(integer()), integer(), integer()) -> integer().
gs_next_deadline(Streams, Keys, Until, IdleNs) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Until;
        false ->
            S = maps:get(al_car(Keys), Streams, nil),
            D = gsstream_deadline(S),
            U1 = case (D > 0) of
                true -> imin(Until, D);
                false -> Until
            end,
            U2 = case al_truthy(gs_awaiting_p(S)) of
                true -> imin(U1, al_wrap((gsstream_rx_at(S) + IdleNs)));
                false -> U1
            end,
            gs_next_deadline(Streams, al_cdr(Keys), U2, IdleNs)
    end.

%% True when some stream's handler is still running: the connection then never counts as idle.
% local
% -spec gs_busy_p(#{integer() => gsstream()}, list(integer())) -> boolean().
gs_busy_p(Streams, Keys) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            S = maps:get(al_car(Keys), Streams, nil),
            ((not al_null(gsstream_watcher(S))) andalso (not al_truthy(gsstream_finished(S))))
        end) of
            true -> true;
            false -> gs_busy_p(Streams, al_cdr(Keys))
        end
    end.

%% Retract a timed-out emit, leaving a later emit's waiter untouched.
% local
% !caps: (!actors !e)
% -spec gs_cancel_emit(gsconn(), integer(), integer()) -> gsconn().
gs_cancel_emit(St, Sid, Token) ->
    S = al_map_get_or(gsconn_streams(St), Sid, nil),
    case (S =:= nil orelse S =:= []) of
        true -> St;
        false ->
            W = gsstream_waiter(S),
            case ((not (W =:= nil orelse W =:= [])) andalso (al_cdr(W) =:= Token)) of
                true -> gs_reset(St, Sid, 8);
                false -> St
            end
    end.

%% Forget a handler watcher that exited, freeing its in-flight handler slot.
% local
% !caps: !e
% -spec gs_watcher_down(gsconn(), pid()) -> gsconn().
gs_watcher_down(St, W) ->
    gsconn_with_watchers(St, maps:remove(W, gsconn_watchers(St))).

%% Handle protocol input, actor exits and timers while the coordinator owns the transport. seen is
%% the activity count at the last progress mark. A connection with no running handler whose
%% progress-at is older than the idle budget is closed cleanly with GOAWAY(NO_ERROR), whatever
%% half-open streams, PINGs or other control frames it carries. A header block left unfinished
%% (CONTINUATION pending) for 2 s is a connection error, GOAWAY(PROTOCOL_ERROR), busy or not.
% local
% !caps: (!io !actors !e !try)
% -spec gs_loop(gsconn(), pid(), integer()) -> atom().
gs_loop(St, Reader, Seen) ->
    Now = acr_net:acr_monotonic_ns(),
    Init = (not al_truthy(gsconn_got_settings(St))),
    InCont = (not (gsconn_cont_sid(St) =:= 0)),
    ContUntil = case al_truthy(InCont) of
        true -> al_wrap((gsconn_cont_at(St) + 2000000000));
        false -> 0
    end,
    S0 = gs_drain(gs_expire_due(St, maps:keys(gsconn_streams(St)), Now)),
    Busy = gs_busy_p(gsconn_streams(S0), maps:keys(gsconn_streams(S0))),
    S = case (al_truthy(Busy) orelse (not (gsconn_activity(S0) =:= Seen))) of
        true -> gsconn_with_progress_at(S0, Now);
        false -> S0
    end,
    Ss = gsconn_streams(S),
    IdleNs = gs_idle_ns(S),
    IdleAt = al_wrap((gsconn_progress_at(S) + IdleNs)),
    BaseUntil = case al_truthy(Init) of
        true -> gsconn_preface_until(S);
        false -> IdleAt
    end,
    Until = case al_truthy(gs_sendable_p(S, maps:keys(Ss))) of
        true -> Now;
        false ->
            gs_next_deadline(
                Ss,
                maps:keys(Ss),
                case al_truthy(InCont) of
                    true -> imin(BaseUntil, ContUntil);
                    false -> BaseUntil
                end,
                IdleNs
            )
    end,
    case (al_truthy(Init) andalso (Now >= gsconn_preface_until(S))) of
        true -> gs_shutdown(S),
        'preface-timeout';
        false -> case (al_truthy(InCont) andalso (Now >= ContUntil)) of
            true -> gs_fatal(S, 1, "header block timeout"),
            'header-timeout';
            false -> case ((not al_truthy(Init)) andalso (not al_truthy(Busy)) andalso (Now >= IdleAt)) of
                true -> gs_fatal(S, 0, "idle timeout"),
                'idle-timeout';
                false -> case (not al_truthy(gs_write_out(S))) of
                    true -> gs_shutdown(S),
                    'write-failed';
                    false -> S1 = gsconn_with_wbuf(S, nil),
                    R = receive
                        {gsinframe, Frame, AtNs} -> case al_truthy(grpc_send(Reader, {gsreadnext})) of
                            true -> gs_on_frame(gs_check_deadlines(S1), Frame, AtNs);
                            false ->
                                gs_shutdown(S1),
                                nil
                        end;
                        {gsinend, Code, Detail} -> case (Code =:= 0) of
                            true ->
                                gs_shutdown(S1),
                                nil;
                            false -> gs_fatal(S1, Code, Detail)
                        end;
                        [down, P, _] when (P =:= Reader) -> gs_shutdown(S1),
                        nil;
                        [down, P_1, _] -> gs_watcher_down(S1, P_1);
                        {gsemit, Sid, Data, ReplyTo, Token} -> gs_on_emit(gs_check_deadlines(S1), Sid, Data, ReplyTo, Token);
                        {gsemitcancel, Sid_1, Token_1} -> gs_cancel_emit(S1, Sid_1, Token_1);
                        {gsfinish, Sid_2, Status, Message, Payload, Unary, Md} -> gs_on_finish(gs_check_deadlines(S1), Sid_2, Status, Message, Payload, Unary, Md);
                        {gsstop} -> gs_fatal(S1, 0, "server shutdown")
                    after ms_until(Until, acr_net:acr_monotonic_ns()) ->
                        S1
                    end,
                    case (R =:= nil orelse R =:= []) of
                        true -> closed;
                        false -> case (al_truthy(gsconn_goaway_in(R)) andalso (al_len(gsconn_streams(R)) =:= 0)) of
                            true -> gs_write_out_ms(R, 1000),
                            gs_shutdown(R),
                            goaway;
                            false -> gs_loop(R, Reader, gsconn_activity(S))
                        end
                    end
                end
            end
        end
    end.

%% Run one server connection: spawn its frame reader, send SETTINGS and the connection window
%% increment, then enter the coordinator loop.
% local
% !caps: (!io !actors !e !try)
% -spec gs_conn_run(acr_h2:h2transport(), gsdispatchof(), #{string() => boolean()}, grpcserveropts(), string()) -> atom().
gs_conn_run(Tr, Dispatch, Paths, Opts, PeerCert) ->
    Me = self(),
    Now = acr_net:acr_monotonic_ns(),
    Until = al_wrap((Now + 2000000000)),
    Reader = spawn(fun() -> al_apply(fun() -> erlang:monitor(process, Me),
    tr_watch(Tr),
    gs_reader_preface(Tr, "", Me) end, nil) end),
    Init = (acr_h2:acr_h2_frame_settings([al_cons(3, grpcserveropts_max_streams(Opts)), al_cons(4, gs_stream_window()), al_cons(6, 65536)]) ++ acr_h2:acr_h2_frame_window_update(0, al_wrap((gs_conn_window() - 65535)))),
    St = make_gsconn(
        Tr,
        acr_h2:acr_h2_hpack_new(4096),
        acr_h2:acr_h2_hpack_new(4096),
        #{},
        0,
        0,
        nil,
        nil,
        gs_conn_window(),
        0,
        65535,
        65535,
        16384,
        nil,
        nil,
        [Init],
        Dispatch,
        Paths,
        Opts,
        PeerCert,
        Until,
        0,
        Now,
        0,
        0,
        #{}
    ),
    erlang:monitor(process, Reader),
    gs_loop(St, Reader, 0).

make_gsmgr(RoutesDispatch, RoutesPaths, Opts, Conns, Loops) -> #gsmgr{routes_dispatch = RoutesDispatch, routes_paths = RoutesPaths, opts = Opts, conns = Conns, loops = Loops}.
gsmgr_p(X) -> is_record(X, gsmgr).
gsmgr_routes_dispatch(#gsmgr{routes_dispatch = Val}) -> Val.
gsmgr_with_routes_dispatch(Rec, Val) -> Rec#gsmgr{routes_dispatch = Val}.
gsmgr_routes_paths(#gsmgr{routes_paths = Val}) -> Val.
gsmgr_with_routes_paths(Rec, Val) -> Rec#gsmgr{routes_paths = Val}.
gsmgr_opts(#gsmgr{opts = Val}) -> Val.
gsmgr_with_opts(Rec, Val) -> Rec#gsmgr{opts = Val}.
gsmgr_conns(#gsmgr{conns = Val}) -> Val.
gsmgr_with_conns(Rec, Val) -> Rec#gsmgr{conns = Val}.
gsmgr_loops(#gsmgr{loops = Val}) -> Val.
gsmgr_with_loops(Rec, Val) -> Rec#gsmgr{loops = Val}.

%% Live connections per server.
% local
% -spec gs_conn_cap() -> integer().
gs_conn_cap() ->
    256.

%% Ask every connection coordinator to stop.
% local
% !caps: (!actors !try)
% -spec gs_stop_conns(list(pid())) -> boolean().
gs_stop_conns(Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            case al_truthy(grpc_send(al_car(Ks), {gsstop})) of
                true -> nil;
                false -> acr_supervisor:exit_actor(al_car(Ks), kill)
            end,
            gs_stop_conns(al_cdr(Ks))
    end.

%% Forget a coordinator that went down; one that did not exit normally may not have closed its
%% transport, so a helper actor closes it (without blocking the manager on an unresponsive transport).
% local
% !caps: (!io !actors !try)
% -spec gs_conn_down(gsconns(), pid(), atom()) -> gsconns().
gs_conn_down(Conns, P, Reason) ->
    case (not maps:is_key(P, Conns)) of
        true -> Conns;
        false ->
            Tr = maps:get(P, Conns, nil),
            case (Reason =:= normal) of
                true -> nil;
                false -> spawn(fun() -> al_apply(fun() -> tr_close(Tr) end, nil) end)
            end,
            maps:remove(P, Conns)
    end.

%% Drain after stop: refuse late-accepted transports and wait (bounded by deadline-ns) until every
%% acceptor loop reported done and every connection is down.
% local
% !caps: (!io !actors !try !e)
% -spec gs_mgr_drain(gsmgr(), integer()) -> boolean().
gs_mgr_drain(M, DeadlineNs) ->
    Left = al_wrap(al_div(al_wrap((DeadlineNs - acr_net:acr_monotonic_ns())), 1000000)),
    Done = ((al_len(gsmgr_conns(M)) =:= 0) andalso (gsmgr_loops(M) =< 0)),
    case (al_truthy(Done) orelse (Left =< 0)) of
        true -> Done;
        false ->
            receive
                {gsmgraccept, _, _, Acceptor, Deadline} -> grpc_send(Acceptor, {gsacceptacked, Deadline, nil}),
                gs_mgr_drain(M, DeadlineNs);
                {gsmgracceptordone} -> gs_mgr_drain(gsmgr_with_loops(M, al_wrap((gsmgr_loops(M) - 1))), DeadlineNs);
                [down, P, Reason] -> gs_mgr_drain(gsmgr_with_conns(M, gs_conn_down(gsmgr_conns(M), P, Reason)), DeadlineNs)
            after Left ->
                gs_mgr_drain(M, DeadlineNs)
            end
    end.

%% Admit one handed-off transport: spawn and monitor its coordinator unless the server is at its
%% connection cap or the offer already expired; the acceptor closes the transport when not owned.
% local
% !caps: (!io !actors !e !try)
% -spec gs_mgr_admit(gsmgr(), acr_h2:h2transport(), string(), pid(), integer()) -> gsmgr().
gs_mgr_admit(M, Tr, Pc, Acceptor, Deadline) ->
    case ((not (acr_net:acr_monotonic_ns() < Deadline)) orelse (al_len(gsmgr_conns(M)) >= gs_conn_cap())) of
        true -> grpc_send(Acceptor, {gsacceptacked, Deadline, nil}),
        M;
        false -> Dispatch = gsmgr_routes_dispatch(M),
        Paths = gsmgr_routes_paths(M),
        Opts = gsmgr_opts(M),
        C = spawn(fun() -> al_apply(fun() -> gs_conn_run(Tr, Dispatch, Paths, Opts, Pc) end, nil) end),
        erlang:monitor(process, C),
        case al_truthy(grpc_send(Acceptor, {gsacceptacked, Deadline, true})) of
            true -> nil;
            false -> case al_truthy(grpc_send(C, {gsstop})) of
                true -> nil;
                false -> acr_supervisor:exit_actor(C, kill)
            end
        end,
        gsmgr_with_conns(M, al_put(gsmgr_conns(M), C, Tr))
    end.

%% Manager loop: spawns and monitors one coordinator per accepted transport and stops them all on
%% GsMgrStop, replying once draining completes.
% local
% !caps: (!io !actors !e !try)
% -spec gs_mgr_loop(gsmgr()) -> atom().
gs_mgr_loop(M) ->
    receive
        {gsmgraccept, Tr, Pc, Acceptor, Deadline} -> gs_mgr_loop(gs_mgr_admit(M, Tr, Pc, Acceptor, Deadline));
        {gsmgracceptordone} -> gs_mgr_loop(gsmgr_with_loops(M, al_wrap((gsmgr_loops(M) - 1))));
        [down, P, Reason] -> gs_mgr_loop(gsmgr_with_conns(M, gs_conn_down(gsmgr_conns(M), P, Reason)));
        {gsmgrstop, ReplyTo} -> gs_stop_conns(maps:keys(gsmgr_conns(M))),
        Ok = gs_mgr_drain(
            M,
            al_wrap((acr_net:acr_monotonic_ns() + al_wrap((al_wrap((grpcserveropts_handshake_ms(gsmgr_opts(M)) + 3000)) * 1000000))))
        ),
        grpc_send(ReplyTo, {gsmgrstopped, Ok}),
        stopped
    end.

%% Most TLS handshakes in flight at once, matching the live-connection cap; sockets accepted beyond
%% it are closed at once.
% local
% -spec gs_hs_cap() -> integer().
gs_hs_cap() ->
    256.

%% One TLS handshake actor: run the parsed server profile (ALPN h2 enforced) on one accepted socket,
%% release it from the accept loop, then hand the link to the manager.
% local
% !caps: (!io !fs-ro !actors !try)
% -spec gs_tls_hs_one(integer(), acr_tls:tlsservercfg(), integer(), pid(), pid()) -> atom().
gs_tls_hs_one(Fd, Cfg, Tmo, Mgr, Lp) ->
    Link = tls_link(acr_tls:acr_tls_accept_fd_opts(Fd, Cfg, Tmo)),
    Me = self(),
    grpc_send(Lp, {gshsdone, Me}),
    case (Link =:= nil orelse Link =:= []) of
        true -> failed;
        false ->
            gs_handoff(Mgr, grpctlslink_transport(Link), grpctlslink_peer_cert(Link)),
            accepted
    end.

%% Forget finished handshakes whose reports already arrived, without blocking. A handshake actor that
%% died without reporting may still own its socket, which is closed here.
% local
% !caps: (!io !actors)
% -spec gs_hs_reap(gshs()) -> gshs().
gs_hs_reap(Hs) ->
    receive
        {gshsdone, A} -> gs_hs_reap(maps:remove(A, Hs));
        [down, A_1, _] -> case maps:is_key(A_1, Hs) of
            true -> acr_net:acr_tcp_close(maps:get(A_1, Hs, nil));
            false -> nil
        end,
        gs_hs_reap(maps:remove(A_1, Hs))
    after 0 ->
        Hs
    end.

%% Close every in-flight handshake socket so a stopping server never waits for slow clients.
% local
% !caps: !io
% -spec gs_hs_cancel(gshs(), list(pid())) -> boolean().
gs_hs_cancel(Hs, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            acr_net:acr_tcp_close(maps:get(al_car(Ks), Hs, nil)),
            gs_hs_cancel(Hs, al_cdr(Ks))
    end.

%% Wait (bounded by until) for cancelled handshake actors to report or exit.
% local
% !caps: (!io !actors)
% -spec gs_hs_drain(gshs(), integer()) -> boolean().
gs_hs_drain(Hs, Until) ->
    Left = ms_until(Until, acr_net:acr_monotonic_ns()),
    case ((al_len(Hs) =:= 0) orelse (Left =:= 0)) of
        true -> (al_len(Hs) =:= 0);
        false ->
            receive
                {gshsdone, A} -> gs_hs_drain(maps:remove(A, Hs), Until);
                [down, A_1, _] -> gs_hs_drain(maps:remove(A_1, Hs), Until)
            after Left ->
                gs_hs_drain(Hs, Until)
            end
    end.

%% TLS accept loop: accept raw TCP sockets like h2c and give each its own handshake actor, so silent
%% or slow clients never delay the next accept. At most gs-hs-cap handshakes run at once (excess
%% sockets are closed); once the listener closes, in-flight handshake sockets are closed too.
% local
% !caps: (!io !fs-ro !actors !try)
% -spec gs_tls_accept_loop(integer(), acr_tls:tlsservercfg(), integer(), pid(), gshs()) -> atom().
gs_tls_accept_loop(Lfd, Cfg, Tmo, Mgr, Hs) ->
    Fd = acr_net:acr_tcp_accept_opt(Lfd, -1),
    Hs1 = gs_hs_reap(Hs),
    case (not (Fd =:= nil orelse Fd =:= [])) of
        true -> case (al_len(Hs1) >= gs_hs_cap()) of
            true ->
                acr_net:acr_tcp_close(Fd),
                gs_tls_accept_loop(Lfd, Cfg, Tmo, Mgr, Hs1);
            false ->
                Lp = self(),
                A = spawn(fun() -> al_apply(fun() -> erlang:monitor(process, Mgr),
    gs_tls_hs_one(Fd, Cfg, Tmo, Mgr, Lp) end, nil) end),
                erlang:monitor(process, A),
                gs_tls_accept_loop(Lfd, Cfg, Tmo, Mgr, al_put(Hs1, A, Fd))
        end;
        false -> case al_null(acr_net:acr_tcp_read_opt(Lfd, 0, 0)) of
            true -> gs_hs_cancel(Hs1, maps:keys(Hs1)),
            gs_hs_drain(Hs1, al_wrap((acr_net:acr_monotonic_ns() + 2000000000))),
            grpc_send(Mgr, {gsmgracceptordone}),
            stopped;
            false -> receive
            after 20 ->
                nil
            end,
            gs_tls_accept_loop(Lfd, Cfg, Tmo, Mgr, Hs1)
        end
    end.

%% Transfer a transport only after acknowledged admission. The manager answers every offer (a stale one, past
%% deadline, with owned nil), so waiting for that answer or its down notice with no racing timeout keeps a single
%% owner: either a coordinator owns tr, or this acceptor closes it.
% local
% !caps: (!io !actors !try)
% -spec gs_handoff(pid(), acr_h2:h2transport(), string()) -> boolean().
gs_handoff(Mgr, Tr, Pc) ->
    Deadline = al_wrap((acr_net:acr_monotonic_ns() + 1000000000)),
    case (al_truthy(grpc_send(Mgr, {gsmgraccept, Tr, Pc, self(), Deadline})) andalso
        al_truthy(receive
            {gsacceptacked, D, Owned} when (D =:= Deadline) -> Owned;
            [down, P, _] when (P =:= Mgr) -> nil
        end)) of
        true -> true;
        false ->
            tr_close(Tr),
            nil
    end.

%% Cleartext h2c accept loop: hand each accepted socket to the manager until the listener closes.
% local
% !caps: (!io !actors !try)
% -spec gs_tcp_accept_loop(integer(), pid()) -> atom().
gs_tcp_accept_loop(Lfd, Mgr) ->
    Fd = acr_net:acr_tcp_accept_opt(Lfd, -1),
    case (not (Fd =:= nil orelse Fd =:= [])) of
        true -> gs_handoff(Mgr, acr_h2:h2tcptransport(Fd), ""),
        gs_tcp_accept_loop(Lfd, Mgr);
        false -> case al_null(acr_net:acr_tcp_read_opt(Lfd, 0, 0)) of
            true -> grpc_send(Mgr, {gsmgracceptordone}),
            stopped;
            false -> receive
            after 20 ->
                nil
            end,
            gs_tcp_accept_loop(Lfd, Mgr)
        end
    end.

%% Spawn the server manager actor expecting loops acceptor-loop done reports.
% local
% !caps: (!io !actors !e !try)
% -spec gs_spawn_mgr(gsdispatchof(), #{string() => boolean()}, grpcserveropts(), integer()) -> pid().
gs_spawn_mgr(Dispatch, Paths, Opts, Loops) ->
    spawn(fun() -> al_apply(fun() -> gs_mgr_loop(make_gsmgr(Dispatch, Paths, Opts, #{}, Loops)) end, nil) end).

%% Start a cleartext h2c gRPC server dispatching through a statically effect-checked thunk: paths
%% names every method the server answers (anything else is UNIMPLEMENTED) and dispatch starts the
%% method at path in its handler actor. Needs no !dyn, whatever capabilities the handlers use.
% !caps: (!io !actors !e !try)
% -spec grpc_server_start_dispatch_opts(integer(), gsdispatchof(), #{string() => boolean()}, grpcserveropts()) -> grpcserver() | nil.
grpc_server_start_dispatch_opts(Port, Dispatch, Paths, Opts) ->
    Lr = acr_net:acr_tcp_listen_opt(Port),
    case (Lr =:= nil orelse Lr =:= []) of
        true -> nil;
        false ->
            Lfd = al_car(Lr),
            Mgr = gs_spawn_mgr(Dispatch, Paths, gs_norm_opts(Opts), 1),
            spawn(fun() -> al_apply(fun() -> erlang:monitor(process, Mgr),
    gs_tcp_accept_loop(Lfd, Mgr) end, nil) end),
            make_grpcserver(Lfd, al_cdr(Lr), Mgr)
    end.

%% Start a cleartext h2c gRPC server on port (0 picks an ephemeral port) with explicit bounds.
% !caps: (!io !actors !dyn !try)
% -spec grpc_server_start_opts(integer(), grpcroutes(), grpcserveropts()) -> grpcserver() | nil.
grpc_server_start_opts(Port, Routes, Opts) ->
    grpc_server_start_dispatch_opts(Port, gs_legacy_dispatch(Routes), route_paths(Routes), Opts).

%% Start a cleartext h2c gRPC server with default bounds.
% !caps: (!io !actors !dyn !try)
% -spec grpc_server_start(integer(), grpcroutes()) -> grpcserver() | nil.
grpc_server_start(Port, Routes) ->
    grpc_server_start_opts(Port, Routes, grpc_default_server_opts()).

%% True for a TLS option value naming a supported key kind and cipher preference.
% local
% -spec tls_opts_ok(string(), string(), #{atom() => string()}) -> boolean().
tls_opts_ok(Key, CertDer, Topts) ->
    Kk = al_map_get_or(Topts, 'key-kind', "ed25519"),
    Cp = al_map_get_or(Topts, 'cipher-pref', ""),
    ((al_len(Key) =:= 32) andalso
        (al_len(CertDer) > 0) andalso
        ((Kk =:= "ed25519") orelse (Kk =:= "p256")) andalso
        ((Cp =:= "") orelse (Cp =:= "aes128gcm") orelse (Cp =:= "chacha20"))).

%% Handshake budget: a well-formed 'timeout-ms option (1..9 digits) or the server's handshake-ms;
%% -1 when the option is malformed.
% local
% -spec gs_hs_ms(#{atom() => string()}, integer()) -> integer().
gs_hs_ms(Topts, Dflt) ->
    S = al_map_get_or(Topts, 'timeout-ms', ""),
    case (not maps:is_key('timeout-ms', Topts)) of
        true -> Dflt;
        false -> case ((al_len(S) =:= 0) orelse (al_len(S) > 9)) of
            true -> -1;
            false -> parse_digits(S, 0, al_len(S), 0)
        end
    end.

%% Start a TLS 1.3 ALPN h2 gRPC server: cert-der and key (32-byte Ed25519 seed or P-256 scalar per
%% 'key-kind) plus acr-tls-accept-opts options ('cipher-pref, 'client-ca-pem, 'require-client-cert for
%% mTLS, 'timeout-ms); ALPN is always "h2". The options are parsed once; one accept loop hands every
%% socket to its own handshake actor, so silent sockets cannot block new clients. nil when the options
%% are invalid (an unreadable 'client-ca-pem path included) or the port cannot be bound. Methods are
%% dispatched through the statically effect-checked thunk, exactly as for h2c.
% !caps: (!io !fs-ro !actors !e !try)
% -spec grpc_server_start_dispatch_tls_opts(integer(), gsdispatchof(), #{string() => boolean()}, string(), string(), #{atom() => string()}, grpcserveropts()) -> grpcserver() | nil.
grpc_server_start_dispatch_tls_opts(Port, Dispatch, Paths, CertDer, Key, Topts, Opts) ->
    O = gs_norm_opts(Opts),
    Tmo = gs_hs_ms(Topts, grpcserveropts_handshake_ms(O)),
    Cfg = case (al_truthy(tls_opts_ok(Key, CertDer, Topts)) andalso (Tmo > 0)) of
        true ->
            R = al_try(fun() -> acr_tls:acr_tls_server_cfg_opts(CertDer, Key, al_put(Topts, alpn, "h2")) end),
            case ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)) of
                true -> al_at(R, 1);
                false -> nil
            end;
        false -> nil
    end,
    case (Cfg =:= nil orelse Cfg =:= []) of
        true -> nil;
        false ->
            Lr = acr_net:acr_tcp_listen_opt(Port),
            case (Lr =:= nil orelse Lr =:= []) of
                true -> nil;
                false ->
                    Lfd = al_car(Lr),
                    Mgr = gs_spawn_mgr(Dispatch, Paths, O, 1),
                    spawn(fun() -> al_apply(fun() -> erlang:monitor(process, Mgr),
    gs_tls_accept_loop(Lfd, Cfg, Tmo, Mgr, #{}) end, nil) end),
                    make_grpcserver(Lfd, al_cdr(Lr), Mgr)
            end
    end.

%% Start a TLS 1.3 ALPN h2 gRPC server from a legacy untyped route table, with explicit bounds.
% !caps: (!io !fs-ro !actors !dyn !try)
% -spec grpc_server_start_tls_opts(integer(), grpcroutes(), string(), string(), #{atom() => string()}, grpcserveropts()) -> grpcserver() | nil.
grpc_server_start_tls_opts(Port, Routes, CertDer, Key, Topts, Opts) ->
    grpc_server_start_dispatch_tls_opts(
        Port,
        gs_legacy_dispatch(Routes),
        route_paths(Routes),
        CertDer,
        Key,
        Topts,
        Opts
    ).

%% Start a TLS 1.3 ALPN h2 gRPC server with default bounds.
% !caps: (!io !fs-ro !actors !dyn !try)
% -spec grpc_server_start_tls(integer(), grpcroutes(), string(), string(), #{atom() => string()}) -> grpcserver() | nil.
grpc_server_start_tls(Port, Routes, CertDer, Key, Topts) ->
    grpc_server_start_tls_opts(Port, Routes, CertDer, Key, Topts, grpc_default_server_opts()).

%% Bound port of a running server.
% -spec grpc_server_port(grpcserver()) -> integer().
grpc_server_port(Srv) ->
    grpcserver_port(Srv).

%% Stop a server: close the listener (waking every acceptor), GOAWAY and close every connection, and
%% wait until acceptors and connections are gone; t when shutdown completed in time. The manager exits right
%% after replying and its down notice is consumed, so the caller's mailbox is left as it was.
% !caps: (!io !actors)
% -spec grpc_server_stop(grpcserver()) -> boolean().
grpc_server_stop(Srv) ->
    Me = self(),
    Mgr = grpcserver_mgr(Srv),
    acr_net:acr_tcp_close(grpcserver_lfd(Srv)),
    erlang:monitor(process, Mgr),
    (Mgr ! {gsmgrstop, Me}),
    receive
        {gsmgrstopped, Ok} -> receive
            [down, P, _] when (P =:= Mgr) -> true
        after 5000 ->
            nil
        end,
        Ok;
        [down, P_1, _] when (P_1 =:= Mgr) -> nil
    after 30000 ->
        nil
    end.

%% Client response body bound (16 MiB plus framing).
% local
% -spec grpc_client_max_body() -> integer().
grpc_client_max_body() ->
    16777221.

%% Connect a cleartext h2c gRPC client to host:port; nil on failure.
% !caps: (!io !actors)
% -spec grpc_connect(string(), integer()) -> grpcclient() | nil.
grpc_connect(Host, Port) ->
    Fd = acr_net:acr_tcp_connect_opt(Host, Port, 10000),
    case (Fd =:= nil orelse Fd =:= []) of
        true -> nil;
        false ->
            Tr = acr_h2:h2tcptransport(Fd),
            Auth = (Host ++ ":" ++ al_str(Port)),
            C = acr_h2:acr_h2_connect_transport_opts(Tr, Auth, "http", grpc_client_max_body()),
            case (C =:= nil orelse C =:= []) of
                true -> nil;
                false -> make_grpcclient(C, Tr, nil, Auth, 0, "", "")
            end
    end.

%% Connect a gRPC client over TLS 1.3 offering only ALPN "h2" (failing closed otherwise); opts are
%% acr-tls-connect-opts options ('ca-pem or 'pin, 'cipher-pref, and the mTLS client identity).
% !caps: (!io !fs-ro !actors !try)
% -spec grpc_connect_tls(string(), integer(), string(), #{atom() => string()}) -> grpcclient() | nil.
grpc_connect_tls(Host, Port, Sni, Opts) ->
    Link = grpc_h2_connect_tls(Host, Port, Sni, Opts),
    case (Link =:= nil orelse Link =:= []) of
        true -> nil;
        false ->
            Tr = grpctlslink_transport(Link),
            Auth = (case (al_len(Sni) > 0) of
    true -> Sni;
    false -> Host
end ++ ":" ++ al_str(Port)),
            C = acr_h2:acr_h2_connect_transport_opts(Tr, Auth, "https", grpc_client_max_body()),
            case (C =:= nil orelse C =:= []) of
                true -> nil;
                false ->
                    make_grpcclient(
                        C,
                        Tr,
                        grpctlslink_ctl(Link),
                        Auth,
                        grpctlslink_cipher(Link),
                        grpctlslink_alpn(Link),
                        grpctlslink_peer_cert(Link)
                    )
            end
    end.

%% Request headers for a call: gRPC content-type, te: trailers, optional grpc-timeout, user agent,
%% and validated custom metadata.
% local
% -spec call_headers(#{string() => string()}, integer()) -> #{string() => string()}.
call_headers(Md, TimeoutMs) ->
    Base = #{"content-type" => "application/grpc", "te" => "trailers", "user-agent" => "alien-grpc/1.0"},
    B1 = case (TimeoutMs > 0) of
        true -> al_put(Base, "grpc-timeout", grpc_format_timeout(TimeoutMs));
        false -> Base
    end,
    pairs_to_map(md_to_wire(Md, maps:keys(Md), nil), B1).

%% Parse a grpc-status value: a decimal code, or -1 when malformed.
% local
% -spec parse_status(string()) -> integer().
parse_status(S) ->
    case ((al_len(S) =:= 0) orelse (al_len(S) > 2)) of
        true -> -1;
        false ->
            V = parse_digits(S, 0, al_len(S), 0),
            case (V > 16) of
                true -> -1;
                false -> V
            end
    end.

%% Build a failed response for paths that have neither messages nor response metadata.
% @macro
grpc_stream_error(Code, Detail) ->
    ['make-grpcstreamresponse', Code, Detail, nil, [map], [map]].

%% Interpret gRPC status and message framing. A valid terminal status takes precedence over HTTP
%% fallback. H2Ok does not distinguish empty END_STREAM DATA from END_STREAM on initial headers.
% local
% -spec interpret(acr_h2:h2result()) -> grpcstreamresponse().
interpret(Res) ->
    case Res of
        _ -> Headers = md_decode(hdrs),
        Trailers = md_decode(trl),
        Src = case ((al_len(trl) =:= 0) andalso (al_len(body) =:= 0)) of
            true -> hdrs;
            false -> trl
        end,
        Code = parse_status(al_map_get_or(Src, "grpc-status", "")),
        Msg = grpc_pct_decode(al_map_get_or(Src, "grpc-message", "")),
        case ((not (status =:= 200)) andalso ((Code < 0) orelse (Code =:= 0))) of
            true -> make_grpcstreamresponse(
                grpc_http_status_to_code(status),
                ("HTTP status " ++ al_str(status)),
                nil,
                Headers,
                Trailers
            );
            false -> case ((not al_truthy(grpc_content_type_p(al_map_get_or(hdrs, "content-type", "")))) andalso
                ((Code < 0) orelse (Code =:= 0))) of
                true -> make_grpcstreamresponse(2, "invalid response content-type", nil, Headers, Trailers);
                false -> case (Code < 0) of
                    true -> make_grpcstreamresponse(13, "missing or malformed grpc-status", nil, Headers, Trailers);
                    false -> case acr_proto:grpc_decode_stream(body) of
                        _ -> make_grpcstreamresponse(13, ("malformed grpc response frame: " ++ e), nil, Headers, Trailers);
                        _ -> case al_truthy(frames_compressed(frames)) of
                            true -> make_grpcstreamresponse(13, "compressed message without grpc-encoding", nil, Headers, Trailers);
                            false -> make_grpcstreamresponse(Code, Msg, frame_payloads(frames, nil), Headers, Trailers)
                        end;
                        _ -> nil
                    end
                end
            end
        end;
        _ -> grpc_stream_error(
            case (code =:= 8) of
                true -> 1;
                false -> case (code =:= 7) of
                    true -> 14;
                    false -> 13
                end
            end,
            ("stream reset (HTTP/2 error " ++ al_str(code) ++ ")")
        );
        _ -> grpc_stream_error(14, ("connection GOAWAY (HTTP/2 error " ++ al_str(code) ++ ")"));
        _ -> case (detail =:= "request timeout") of
            true -> grpc_stream_error(4, "deadline exceeded");
            false -> grpc_stream_error(14, detail)
        end;
        _ -> nil
    end.

%% True when any decoded frame sets the compressed flag.
% local
% -spec frames_compressed(list(acr_proto:grpcframe())) -> boolean().
frames_compressed(Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false -> case al_truthy(acr_proto:grpcframe_compressed(al_car(Fs))) of
            true -> true;
            false -> frames_compressed(al_cdr(Fs))
        end
    end.

%% Payloads of decoded frames in order.
% local
% -spec frame_payloads(list(acr_proto:grpcframe()), list(string())) -> list(string()).
frame_payloads(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> lists:reverse(Acc);
        false -> frame_payloads(al_cdr(Fs), al_cons(acr_proto:grpcframe_payload(al_car(Fs)), Acc))
    end.

%% Use only the time left after H2 admission. Every wait here (admission, response) ends by the deadline and a
%% timed-out request is cancelled without waiting for an answer, so the proxy running this exits right after the
%% deadline and grpc-call-raw can always collect its exit.
% local
% !caps: (!io !actors)
% -spec call_h2(acr_h2:h2client(), string(), string(), #{string() => string()}, boolean(), integer()) -> acr_h2:h2result().
call_h2(Client, Path, Body, Md, TimeoutP, Until) ->
    Left = ms_until(Until, acr_net:acr_monotonic_ns()),
    case (Left =:= 0) of
        true -> acr_h2:h2err("request timeout");
        false ->
            Handle = acr_h2:acr_h2_request_async_within(
                Client,
                "POST",
                Path,
                call_headers(
                    Md,
                    case al_truthy(TimeoutP) of
                        true -> Left;
                        false -> 0
                    end
                ),
                Body,
                Left
            ),
            Remaining = ms_until(Until, acr_net:acr_monotonic_ns()),
            R = case (Remaining =:= 0) of
                true -> acr_h2:h2err("request timeout");
                false -> acr_h2:acr_h2_await(Handle, Remaining)
            end,
            Sid = acr_h2:h2streamhandle_stream_id(Handle),
            case R of
                _ -> case ((detail =:= "request timeout") andalso (Sid >= 0)) of
                    true -> acr_h2:acr_h2_cancel_stream(Client, Sid);
                    false -> nil
                end;
                _ -> nil
            end,
            R
    end.

%% Check every byte of a request :path from i (visible non-space ASCII only, preventing header injection).
% local
% -spec path_ok_loop(string(), integer(), integer()) -> boolean().
path_ok_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(begin
            C = al_at(S, I),
            ((C >= 33) andalso (C =< 126))
        end) of
            true -> path_ok_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% True for a non-empty HTTP/2 :path beginning with '/' and holding only visible ASCII bytes.
% local
% -spec grpc_path_ok(string()) -> boolean().
grpc_path_ok(Path) ->
    case (al_len(Path) > 0) of
        true ->
            case (al_at(Path, 0) =:= 47) of true -> path_ok_loop(Path, 0, al_len(Path)); false -> nil end;
        false -> nil
    end.

%% Upper bound on how long a call waits for its proxy's down notice once the proxy has replied or the deadline
%% passed. The proxy exits right after replying and every wait it makes ends by the deadline, so this is only
%% reached when the scheduler cannot run it for that long.
% local
% -spec call_reap_ms() -> integer().
call_reap_ms() ->
    2000.

%% Consume the down notice of a proxy that is exiting, so no monitor message outlives the call.
% local
% !caps: !actors
% -spec call_reap(pid()) -> boolean().
call_reap(Proxy) ->
    receive
        [down, P, _] when (P =:= Proxy) -> true
    after call_reap_ms() ->
        nil
    end.

%% After the caller's deadline: the proxy's own waits share it, so it now replies (a response that made the deadline
%% by the proxy's clock is still returned) or exits without replying. Either way its down notice is consumed.
% local
% !caps: !actors
% -spec call_wind_down(pid()) -> acr_h2:h2result().
call_wind_down(Proxy) ->
    receive
        {grpccalldone, From, R} when (From =:= Proxy) -> call_reap(Proxy),
        R;
        [down, P, _] when (P =:= Proxy) -> acr_h2:h2err("request timeout")
    after call_reap_ms() ->
        acr_h2:h2err("request timeout")
    end.

%% Wait for the proxy's reply until the deadline, consuming its down notice on every path (reply, crash, deadline).
%% A normal exit without a reply means the proxy saw the deadline pass first, so it is DEADLINE_EXCEEDED rather than
%% a failure, whichever of that notice and this actor's own timer arrives first.
% local
% !caps: (!io !actors)
% -spec call_await(pid(), integer()) -> acr_h2:h2result().
call_await(Proxy, Until) ->
    receive
        {grpccalldone, From, R} when (From =:= Proxy) -> call_reap(Proxy),
        R;
        [down, P, Reason] when (P =:= Proxy) -> case (Reason =:= normal) of
            true -> acr_h2:h2err("request timeout");
            false -> acr_h2:h2err("request proxy failed")
        end
    after ms_until(Until, acr_net:acr_monotonic_ns()) ->
        call_wind_down(Proxy)
    end.

%% Count admission and response time against one deadline in a monitored proxy actor, which absorbs every late H2
%% reply and replies at most once, before the deadline. The caller's mailbox is left exactly as it was: the proxy's
%% reply and down notice are both consumed. H2 owns uploads; it must discard queued outbound DATA if trailers-only
%% finishes a call early.
% !caps: (!io !actors)
% -spec grpc_call_raw(grpcclient(), string(), string(), #{string() => string()}, integer()) -> grpcstreamresponse().
grpc_call_raw(C, Path, Body, Md, TimeoutMs) ->
    case (not al_truthy(grpc_path_ok(Path))) of
        true -> grpc_stream_error(3, "invalid grpc request path");
        false ->
            Wait = case (TimeoutMs > 0) of
                true -> imin(TimeoutMs, 86400000);
                false -> 3600000
            end,
            Until = al_wrap((acr_net:acr_monotonic_ns() + al_wrap((Wait * 1000000)))),
            Me = self(),
            Proxy = spawn(fun() -> al_apply(fun() -> R = call_h2(grpcclient_h2(C), Path, Body, Md, (TimeoutMs > 0), Until),
    case (ms_until(Until, acr_net:acr_monotonic_ns()) > 0) of
        true -> (Me ! {grpccalldone, self(), R});
        false -> nil
    end,
    done end, nil) end),
            erlang:monitor(process, Proxy),
            interpret(call_await(Proxy, Until))
    end.

%% Perform a server-streaming call returning every response message.
% !caps: (!io !actors)
% -spec grpc_call_stream(grpcclient(), string(), string(), string(), #{string() => string()}, integer()) -> grpcstreamresponse().
grpc_call_stream(C, Service, Method, Req, Md, TimeoutMs) ->
    case acr_proto:grpc_encode_frame(nil, Req) of
        _ -> grpc_stream_error(8, e);
        _ -> grpc_call_raw(C, ("/" ++ Service ++ "/" ++ Method), wire, Md, TimeoutMs);
        _ -> nil
    end.

%% Perform a unary call: a successful response must carry exactly one message.
% !caps: (!io !actors)
% -spec grpc_call(grpcclient(), string(), string(), string(), #{string() => string()}, integer()) -> grpcresponse().
grpc_call(C, Service, Method, Req, Md, TimeoutMs) ->
    R = grpc_call_stream(C, Service, Method, Req, Md, TimeoutMs),
    Msgs = grpcstreamresponse_messages(R),
    Hs = grpcstreamresponse_headers(R),
    Ts = grpcstreamresponse_trailers(R),
    case (not (grpcstreamresponse_status(R) =:= 0)) of
        true -> make_grpcresponse(grpcstreamresponse_status(R), grpcstreamresponse_message(R), "", Hs, Ts);
        false -> case (not (al_len(Msgs) =:= 1)) of
            true -> make_grpcresponse(
                13,
                ("unary response must carry exactly one message, got " ++ al_str(al_len(Msgs))),
                "",
                Hs,
                Ts
            );
            false -> make_grpcresponse(0, grpcstreamresponse_message(R), al_car(Msgs), Hs, Ts)
        end
    end.

%% Rotate the client's TLS sending keys (asking the server to rotate too when request-peer); nil on h2c.
% !caps: !actors
% -spec grpc_rekey(grpcclient(), boolean()) -> boolean().
grpc_rekey(C, RequestPeer) ->
    Ctl = grpcclient_ctl(C),
    case (Ctl =:= nil orelse Ctl =:= []) of
        true -> nil;
        false -> grpc_h2_tls_rekey(Ctl, RequestPeer)
    end.

%% Close a client, returning nil unless the transport has actually closed within the close budget.
% !caps: (!io !actors)
% -spec grpc_close(grpcclient()) -> boolean().
grpc_close(C) ->
    case grpcclient_transport(C) of
        _ -> acr_h2:acr_h2_close(grpcclient_h2(C));
        _ -> Until = tls_until(5000),
        erlang:monitor(process, writer),
        Ok = acr_h2:acr_h2_close(grpcclient_h2(C)),
        receive
            [down, P, Reason] ->
                case (P =:= writer) of
                    true -> case al_truthy(Ok) of true -> (Reason =:= normal); false -> nil end;
                    false -> error(invalid_message)
                end
        after tls_left(Until) ->
            nil
        end;
        _ -> nil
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

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

