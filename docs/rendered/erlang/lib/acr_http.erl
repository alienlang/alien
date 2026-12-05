% [Alien pure view (erlang) | 189 fns, 9 structs | 105 effectful]
% effects: spawn=10
-module(acr_http).
-export([acr_http_response/3, acr_http_json/2, acr_http_text/2, acr_http_stream_start/3, acr_http_stream_chunk/2, acr_http_stream_end/1, acr_http_send_file/4, acr_http_route/3, acr_http_route_prefix/3, acr_http_router_typed/1, acr_http_router/1, acr_http_start/3, acr_http_listen/2, acr_http_serve/2, acr_http_port/1, acr_http_stop/1, acr_https_serve_opts/5, acr_https_serve/4, acr_https_serve_routes_opts/5, acr_https_serve_routes/4, acr_http_request/7, acr_http_get/3, acr_http_post/5, acr_https_fetch_pinned/8, acr_https_connect_pinned/4, acr_https_session_request/6, acr_https_session_close/1, acr_http_serve_multi/4, acr_http_pool_start/2, acr_http_pool_request/8, acr_http_pool_stats/1, acr_http_pool_stop/1]).
-export_type([rdres/0, reqline/0, statusline/0, hdrstate/0, httpresponsevalue/0, exactroutes/0, tcpreq/1, wirecache/0, httppoolidle/0, httppoolpending/0]).

%% Persistent keep-alive pinned HTTPS client session (thread latest returned value per request).
-record(httpssession, {conn, host, port, buf}).

%% One dispatch entry: its method ("*" matches any), match path, prefix flag and request handler.
%% The !e parameter publishes the handler's capabilities, so dispatch needs no dynamic call.
-record(route, {method, path, prefix, handler}).

%% Reader result #(tag value rest): tag is 'ok or an error tag, value the bytes read (or the error
%% detail), and rest the bytes already buffered past them.
-type rdres() :: {atom(), string(), string()}.

%% Parsed request line #(tag method path query version); an 'err result carries its detail as method.
-type reqline() :: {atom(), string(), string(), string(), string()}.

%% Parsed status line #(tag version status reason); an 'err result carries its detail as version.
-type statusline() :: {atom(), string(), integer(), string()}.

%% Header serialization state #(reversed-chunks has-content-length has-connection has-te has-host).
-type hdrstate() :: {list(string()), boolean(), boolean(), boolean(), boolean()}.

%% Result of reading an HTTP header block over TLS 1.3 (threading latest TLSConnection).
%% -type tlshdrres() :: {tlshdrok, acr_tls:tlsconnection(), string(), string()} | {tlshdrerr, acr_tls:tlsconnection(), atom(), string()}.

%% Result of reading a body/chunked body/line over TLS 1.3 (threading latest TLSConnection).
%% -type tlsbufres() :: {tlsbufok, acr_tls:tlsconnection(), string(), string()} | {tlsbuftoolarge, acr_tls:tlsconnection(), string()} | {tlsbuferr, acr_tls:tlsconnection(), string()}.

%% Messages sent to the per-stream TLS writer actor backing chunked/SSE responses over HTTPS.
%% -type tlsstreamcmd() :: {tlsstreamwrite, pid(), string()} | {tlsstreamfinish, pid(), string()} | {tlsstreamfinishack} | {tlsstreamcancel}.

%% Replies from the per-stream TLS writer actor, plus the marker acr-http-stream-start leaves in its
%% caller's mailbox the moment it hands that connection's TLSConnection to a stream writer actor.
%% From then on the caller's own copy of the TLS state is stale: encrypting with it would reuse an
%% AEAD sequence number, so https-conn-serve-loop checks for this marker before writing a response.
%% TlsStreamGone is the self-addressed stand-in for the stream writer's one down notice (the writer is monitored
%% once, at stream start), left by whichever stream wait consumed that notice. TlsStreamProxyWrite and
%% TlsStreamProxyFinish carry replies from the one-shot linked proxy used by non-starter callers.
%% -type tlsstreamans() :: {tlsstreamwriteres, pid(), boolean()} | {tlsstreamfinishres, pid(), boolean(), acr_tls:tlsconnection() | nil} | {tlsstreamtaken, pid()} | {tlsstreamgone, pid()} | {tlsstreamproxywrite, pid(), boolean()} | {tlsstreamproxyfinish, pid(), boolean(), acr_tls:tlsconnection() | nil}.

%% Mailbox protocol of a per-connection HTTP/HTTPS actor: the reaper only monitors and kills it, so no
%% module message is ever sent to the handle. The marker names that empty protocol and closes the reaper
%% alias chain; no value of it is built or sent.
%% -type httpconnmsg() :: {httpconnunmodelled}.

%% Handles the HTTPS reaper tracks in its active map: per-connection actors and the per-stream TLS
%% writers registered by 'track-writer, which it likewise only monitors and kills.
%% -type httpstracked() :: httpconnmsg() | tlsstreamcmd().

%% Messages accepted by the HTTPS reaper: (list 'accept-fd client-fd), (list 'track-writer wpid),
%% (list 'closed conn-pid), (list 'drained acceptor), (list 'drain n reply-to) and (list 'stop reply-to).
%% The accept loop hands over a raw accepted socket; its TLS handshake runs inside the per-connection actor
%% the reaper spawns.
%% -type httpsreapermsg() :: list(atom() | integer() | pid() | acr_supervisor:suppid()).

%% Messages accepted by the plain-HTTP connection reaper: a bare accepted client fd, or one of the
%% list commands (list 'accept fd), (list 'closed conn-pid), (list 'drained acceptor), (list 'drain n reply-to)
%% and (list 'stop reply-to). Typed senders build those commands with cons so the wire list keeps one
%% closed-union element type.
%% -type httpreapermsg() :: integer() | list(atom() | integer() | pid() | acr_supervisor:suppid()).

%% The manager transfers idle sockets; callers perform all connect/write/read operations.
%% -type httppoolcmd() :: {httppoolcheckout, pid(), integer(), string(), integer()} | {httppoolclaim, pid(), integer()} | {httppoolrelease, pid(), integer()} | {httppoolcheckin, pid(), integer(), string(), integer() | nil, boolean(), boolean()} | {httppoolstats, pid(), integer()} | {httppoolstop, pid(), integer()}.

%% A client response has textual fields, a numeric status, and normalized response headers.
-type httpresponsevalue() :: string() | integer() | #{string() => string() | list(string())}.

%% Replies are correlated with the pool PID so independent pools can share a caller mailbox.
%% -type httppoolreply() :: {httppoolsocket, pid(), integer(), integer(), integer() | nil} | {httppoolreturned, pid(), integer()} | {httppoolcounts, pid(), integer(), #{atom() => integer()}} | {httppoolstopped, pid(), integer()}.

%% The rank lets earlier prefix and wildcard routes retain precedence over an exact hit.
-type exactroutes() :: #{string() => #{string() => integer()}}.

%% Route table built from a legacy untyped route list: its handlers publish no effects, so the
%% table is instantiated at !dyn and only the legacy adapter below pays for dynamic dispatch.
%% -type legacyroute(V, W) :: route(V, W).

%% Request result carries a cursor into the unread buffer and whether the complete head can be reused.
-type tcpreq(V) :: {atom(), string(), #{atom() => V} | nil, string(), integer(), boolean()}.

%% Last canonical keep-alive response of a repeated request: #(status body content-type wire), where body and
%% content-type are the exact string objects the handler returned and wire their framed bytes ("" = none).
-type wirecache() :: {integer(), string(), string(), string()}.

%% Each origin has a bounded list of truly idle sockets with monotonic expiries.
-type httppoolidle() :: #{string() => list({integer(), integer()})}.

%% Unclaimed checkouts are retained until reconciliation, release, or sweep expiry.
%% Each pending entry stores #(fd deadline claim-nonce) keyed by caller PID.
-type httppoolpending() :: #{pid() => {integer(), integer(), integer()}}.

% module acr_http

make_httpssession(Conn, Host, Port, Buf) -> #httpssession{conn = Conn, host = Host, port = Port, buf = Buf}.
httpssession_p(X) -> is_record(X, httpssession).
httpssession_conn(#httpssession{conn = Val}) -> Val.
httpssession_with_conn(Rec, Val) -> Rec#httpssession{conn = Val}.
httpssession_host(#httpssession{host = Val}) -> Val.
httpssession_with_host(Rec, Val) -> Rec#httpssession{host = Val}.
httpssession_port(#httpssession{port = Val}) -> Val.
httpssession_with_port(Rec, Val) -> Rec#httpssession{port = Val}.
httpssession_buf(#httpssession{buf = Val}) -> Val.
httpssession_with_buf(Rec, Val) -> Rec#httpssession{buf = Val}.

%% Extract the underlying raw TCP file descriptor from an opaque TLSConnection without touching acr_tls.
%% The pattern lists every TLSConnection field (fd first, then keys, sequences, traffic secrets, KeyUpdate flag).
% local
% -spec tls_conn_fd(acr_tls:tlsconnection()) -> integer().
tls_conn_fd(Conn) ->
    case Conn of
        _ -> fd;
        _ -> nil
    end.

%% Request, response, stream and server records are heterogeneous maps keyed by symbols. Under
%% --strict-types their value type is a type parameter: a record is built as a mixed literal, then
%% widened here at zero cost (the constant-false join only steers the type checker).
% local
% -spec hrec(#{atom() => U}) -> #{atom() => V}.
hrec(M) ->
    E = case (0 =:= 1) of
        true -> hrec;
        false -> M
    end,
    E.

%% Returns t if ASCII byte b is HTTP optional whitespace (SP, HTAB, CR, LF).
% local
% -spec ows_byte_p(integer()) -> boolean().
ows_byte_p(B) ->
    ((B =:= 32) orelse (B =:= 9) orelse (B =:= 13) orelse (B =:= 10)).

%% Scans forward from i to find the first uppercase ASCII letter 'A'..'Z', or returns n.
% local
% -spec find_upper_loop(string(), integer(), integer()) -> integer().
find_upper_loop(S, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case al_truthy(begin
            B = al_at(S, I),
            ((B >= 65) andalso (B =< 90))
        end) of
            true -> I;
            false -> find_upper_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Builds lowercased byte chunks for s[i..n), copying unchanged runs as slices.
% local
% -spec lower_chunks_loop(string(), integer(), integer(), list(string())) -> string().
lower_chunks_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            U = find_upper_loop(S, I, N),
            case (U >= N) of
                true ->
                    bytes_concat(
                        lists:reverse(case (N > I) of
                            true -> al_cons(al_sub(S, I, N), Acc);
                            false -> Acc
                        end)
                    );
                false ->
                    Acc1 = case (U > I) of
                        true -> al_cons(al_sub(S, I, U), Acc);
                        false -> Acc
                    end,
                    Lb = bytes_byte(al_wrap((al_at(S, U) + 32))),
                    lower_chunks_loop(S, al_wrap((U + 1)), N, al_cons(Lb, Acc1))
            end
    end.

%% Converts ASCII uppercase letters in s to lowercase, returning s zero-copy if already lowercase.
% local
% -spec ascii_lower(string()) -> string().
ascii_lower(S) ->
    N = al_len(S),
    U = find_upper_loop(S, 0, N),
    case (U >= N) of
        true -> S;
        false -> lower_chunks_loop(S, 0, N, nil)
    end.

%% Advances index i past leading HTTP optional whitespace.
% local
% -spec trim_left_idx(string(), integer(), integer()) -> integer().
trim_left_idx(S, I, N) ->
    case ((I >= N) orelse (not al_truthy(ows_byte_p(al_at(S, I))))) of
        true -> I;
        false -> trim_left_idx(S, al_wrap((I + 1)), N)
    end.

%% Retreats index hi past trailing HTTP optional whitespace.
% local
% -spec trim_right_idx(string(), integer(), integer()) -> integer().
trim_right_idx(S, Lo, Hi) ->
    case ((Hi =< Lo) orelse (not al_truthy(ows_byte_p(al_at(S, al_wrap((Hi - 1))))))) of
        true -> Hi;
        false -> trim_right_idx(S, Lo, al_wrap((Hi - 1)))
    end.

%% Trims leading and trailing HTTP optional whitespace from s.
% local
% -spec trim_ows(string()) -> string().
trim_ows(S) ->
    N = al_len(S),
    Lo = trim_left_idx(S, 0, N),
    Hi = trim_right_idx(S, Lo, N),
    case ((Lo =:= 0) andalso (Hi =:= N)) of
        true -> S;
        false -> al_sub(S, Lo, Hi)
    end.

%% Parses non-empty ASCII decimal digits into a non-negative i64, or returns -1 on error.
%% Rejects any value above the 61-bit fixnum maximum 1152921504606846975 instead of wrapping.
% local
% -spec parse_uint_loop(string(), integer(), integer(), integer()) -> integer().
parse_uint_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            B = al_at(S, I),
            case ((B < 48) orelse (B > 57)) of
                true -> -1;
                false ->
                    D = al_wrap((B - 48)),
                    case ((Acc > 115292150460684697) orelse ((Acc =:= 115292150460684697) andalso (D > 5))) of
                        true -> -1;
                        false -> parse_uint_loop(S, al_wrap((I + 1)), N, al_wrap((al_wrap((Acc * 10)) + D)))
                    end
            end
    end.

%% Parses a trimmed non-negative decimal integer string, returning -1 on invalid input.
% local
% -spec parse_nonneg_int(string()) -> integer().
parse_nonneg_int(Raw) ->
    S = trim_ows(Raw),
    N = al_len(S),
    case (N =:= 0) of
        true -> -1;
        false -> parse_uint_loop(S, 0, N, 0)
    end.

%% Converts an ASCII hex digit byte to 0..15, or returns -1 if not a hex digit.
% local
% -spec hex_digit_val(integer()) -> integer().
hex_digit_val(B) ->
    case ((B >= 48) andalso (B =< 57)) of
        true -> al_wrap((B - 48));
        false -> case ((B >= 97) andalso (B =< 102)) of
            true -> al_wrap((B - 87));
            false -> case ((B >= 65) andalso (B =< 70)) of
                true -> al_wrap((B - 55));
                false -> -1
            end
        end
    end.

%% Returns t if byte b is a control byte other than HTAB (never valid in field values or chunk extensions).
% local
% -spec ctl_byte_p(integer()) -> boolean().
ctl_byte_p(B) ->
    (((B < 32) andalso (not (B =:= 9))) orelse (B =:= 127)).

%% Fast-path four visible ASCII bytes at once; anything else goes through the exact CTL check.
%% With all input high bits clear, neither subtracting 0x20 after setting the high bits nor
%% adding 1 can carry between byte lanes. The two tests require each lane to be in [32, 126].
% local
% -spec visible_ascii_word_p(integer()) -> boolean().
visible_ascii_word_p(W) ->
    High = 2155905152,
    (((W band High) =:= 0) andalso
        ((al_wrap(((W bor High) - 538976288)) band High) =:= High) andalso
        ((al_wrap((W + 16843009)) band High) =:= 0)).

%% Returns t if s[i..n) holds no control bytes other than HTAB (obs-text remains valid).
% local
% -spec no_ctl_loop(string(), integer(), integer()) -> boolean().
no_ctl_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case ((al_wrap((I + 4)) =< N) andalso al_truthy(visible_ascii_word_p(bytes_u32_at(S, I)))) of
            true -> no_ctl_loop(S, al_wrap((I + 4)), N);
            false -> case al_truthy(ctl_byte_p(al_at(S, I))) of
                true -> nil;
                false -> no_ctl_loop(S, al_wrap((I + 1)), N)
            end
        end
    end.

%% Validates the text after chunk-size digits: end of line, or optional SP/HTAB then a ';' extension.
%% Trailing whitespace without an extension and any junk byte are rejected (RFC 9112 7.1).
% local
% -spec chunk_ext_ok_p(string(), integer(), integer(), boolean()) -> boolean().
chunk_ext_ok_p(S, I, N, SawWs) ->
    case (I >= N) of
        true -> (not al_truthy(SawWs));
        false ->
            B = al_at(S, I),
            case ((B =:= 32) orelse (B =:= 9)) of
                true -> chunk_ext_ok_p(S, al_wrap((I + 1)), N, true);
                false -> case (B =:= 59) of
                    true -> no_ctl_loop(S, al_wrap((I + 1)), N);
                    false -> nil
                end
            end
    end.

%% Parses leading ASCII hex digits of a chunk-size line, returning -1 on invalid framing or a size
%% above 2^60-1 so a lenient front end and this parser can never disagree on chunk boundaries.
% local
% -spec parse_hex_loop(string(), integer(), integer(), integer(), integer()) -> integer().
parse_hex_loop(S, I, N, Acc, Digits) ->
    case (I >= N) of
        true ->
            case (Digits > 0) of
                true -> Acc;
                false -> -1
            end;
        false ->
            V = hex_digit_val(al_at(S, I)),
            case (V >= 0) of
                true -> case (Acc > 72057594037927935) of
                    true -> -1;
                    false -> parse_hex_loop(S, al_wrap((I + 1)), N, al_wrap((al_wrap((Acc * 16)) + V)), al_wrap((Digits + 1)))
                end;
                false -> case ((Digits > 0) andalso al_truthy(chunk_ext_ok_p(S, I, N, nil))) of
                    true -> Acc;
                    false -> -1
                end
            end
    end.

%% Parses an HTTP/1.1 chunk-size line strictly (1*HEXDIG with an optional ';ext'), returning -1 on error.
% local
% -spec parse_hex_int(string()) -> integer().
parse_hex_int(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> -1;
        false -> parse_hex_loop(S, 0, N, 0, 0)
    end.

%% Encodes a single 0..15 nibble into its lowercase ASCII hex byte string.
% local
% -spec nibble_to_hex(integer()) -> string().
nibble_to_hex(D) ->
    bytes_byte(
        case (D < 10) of
            true -> al_wrap((48 + D));
            false -> al_wrap((87 + D))
        end
    ).

%% Builds reversed lowercase hex digit chunks for positive integer n.
% local
% -spec int_to_hex_loop(integer(), list(string())) -> string().
int_to_hex_loop(N, Acc) ->
    case (N =:= 0) of
        true -> bytes_concat(Acc);
        false -> int_to_hex_loop(al_div(N, 16), al_cons(nibble_to_hex(al_mod(N, 16)), Acc))
    end.

%% Formats a non-negative integer as a lowercase hexadecimal string.
% local
% -spec int_to_hex(integer()) -> string().
int_to_hex(N) ->
    case (N =< 0) of
        true -> "0";
        false -> int_to_hex_loop(N, nil)
    end.

%% Returns t if string s begins with prefix.
% local
% -spec starts_with_p(string(), string()) -> boolean().
starts_with_p(S, Prefix) ->
    Ns = al_len(S),
    Np = al_len(Prefix),
    case (Np =< Ns) of true -> string_eq_at(S, 0, Prefix); false -> nil end.

%% Returns the standard HTTP/1.1 reason phrase for status code.
% local
% -spec status_reason(integer()) -> string().
status_reason(Code) ->
    case Code of
        200 -> "OK";
        201 -> "Created";
        202 -> "Accepted";
        204 -> "No Content";
        301 -> "Moved Permanently";
        302 -> "Found";
        304 -> "Not Modified";
        307 -> "Temporary Redirect";
        308 -> "Permanent Redirect";
        400 -> "Bad Request";
        401 -> "Unauthorized";
        403 -> "Forbidden";
        404 -> "Not Found";
        405 -> "Method Not Allowed";
        408 -> "Request Timeout";
        409 -> "Conflict";
        413 -> "Content Too Large";
        422 -> "Unprocessable Content";
        429 -> "Too Many Requests";
        431 -> "Request Header Fields Too Large";
        500 -> "Internal Server Error";
        501 -> "Not Implemented";
        502 -> "Bad Gateway";
        503 -> "Service Unavailable";
        504 -> "Gateway Timeout";
        _ -> "OK"
    end.

%% Returns a pre-formatted HTTP/1.1 status line for common status codes, or formats one on demand.
% local
% -spec format_status_line(integer()) -> string().
format_status_line(Code) ->
    case Code of
        200 -> "HTTP/1.1 200 OK\r\n";
        201 -> "HTTP/1.1 201 Created\r\n";
        202 -> "HTTP/1.1 202 Accepted\r\n";
        204 -> "HTTP/1.1 204 No Content\r\n";
        301 -> "HTTP/1.1 301 Moved Permanently\r\n";
        302 -> "HTTP/1.1 302 Found\r\n";
        304 -> "HTTP/1.1 304 Not Modified\r\n";
        400 -> "HTTP/1.1 400 Bad Request\r\n";
        401 -> "HTTP/1.1 401 Unauthorized\r\n";
        403 -> "HTTP/1.1 403 Forbidden\r\n";
        404 -> "HTTP/1.1 404 Not Found\r\n";
        405 -> "HTTP/1.1 405 Method Not Allowed\r\n";
        413 -> "HTTP/1.1 413 Content Too Large\r\n";
        431 -> "HTTP/1.1 431 Request Header Fields Too Large\r\n";
        500 -> "HTTP/1.1 500 Internal Server Error\r\n";
        503 -> "HTTP/1.1 503 Service Unavailable\r\n";
        _ -> ("HTTP/1.1 " ++ al_str(Code) ++ " " ++ status_reason(Code) ++ "\r\n")
    end.

%% Extracts an integer option from opts map or returns default-val (non-integer values fall back too).
% local
% -spec opt_i64(#{atom() => U} | nil, atom(), integer()) -> integer().
opt_i64(Opts, Key, DefaultVal) ->
    case (is_map(Opts) andalso maps:is_key(Key, Opts)) of
        true ->
            V = case (0 =:= 1) of
                true -> opt;
                false -> maps:get(Key, Opts, nil)
            end,
            case (is_number(V) andalso (not is_float(V))) of
                true -> V;
                false -> DefaultVal
            end;
        false -> DefaultVal
    end.

%% Case-insensitive ASCII equality check of raw[lo..hi) against lowercase literal target.
% local
% -spec eq_ci_slice_loop(string(), integer(), string(), integer(), integer()) -> boolean().
eq_ci_slice_loop(Raw, Lo, Target, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            B0 = al_at(Raw, al_wrap((Lo + I))),
            B = case ((B0 >= 65) andalso (B0 =< 90)) of
                true -> al_wrap((B0 + 32));
                false -> B0
            end,
            case (B =:= al_at(Target, I)) of
                true -> eq_ci_slice_loop(Raw, Lo, Target, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Returns t if raw[lo..hi) equals lowercase ASCII string target case-insensitively.
% local
% -spec eq_ci_slice_p(string(), integer(), integer(), string()) -> boolean().
eq_ci_slice_p(Raw, Lo, Hi, Target) ->
    N = al_len(Target),
    case (al_wrap((Hi - Lo)) =:= N) of
        true ->
            case string_eq_at(Raw, Lo, Target) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    eq_ci_slice_loop(Raw, Lo, Target, 0, N)
            end;
        false -> nil
    end.

%% Canonicalizes common HTTP header names from raw[lo..hi) without allocating lowercase copies.
% local
% -spec intern_header_name(string(), integer(), integer()) -> string().
intern_header_name(Raw, Lo, Hi) ->
    N = al_wrap((Hi - Lo)),
    case (N =:= 4) of
        true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "host")) of
            true -> "host";
            false -> ascii_lower(al_sub(Raw, Lo, Hi))
        end;
        false -> case (N =:= 6) of
            true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "accept")) of
                true -> "accept";
                false -> ascii_lower(al_sub(Raw, Lo, Hi))
            end;
            false -> case (N =:= 10) of
                true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "connection")) of
                    true -> "connection";
                    false -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "user-agent")) of
                        true -> "user-agent";
                        false -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "set-cookie")) of
                            true -> "set-cookie";
                            false -> ascii_lower(al_sub(Raw, Lo, Hi))
                        end
                    end
                end;
                false -> case (N =:= 12) of
                    true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "content-type")) of
                        true -> "content-type";
                        false -> ascii_lower(al_sub(Raw, Lo, Hi))
                    end;
                    false -> case (N =:= 14) of
                        true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "content-length")) of
                            true -> "content-length";
                            false -> ascii_lower(al_sub(Raw, Lo, Hi))
                        end;
                        false -> case (N =:= 15) of
                            true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "accept-encoding")) of
                                true -> "accept-encoding";
                                false -> ascii_lower(al_sub(Raw, Lo, Hi))
                            end;
                            false -> case (N =:= 17) of
                                true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "transfer-encoding")) of
                                    true -> "transfer-encoding";
                                    false -> ascii_lower(al_sub(Raw, Lo, Hi))
                                end;
                                false -> ascii_lower(al_sub(Raw, Lo, Hi))
                            end
                        end
                    end
                end
            end
        end
    end.

%% Returns t if byte b is an RFC 9110 tchar (field-name and method token constituent).
% local
% -spec tchar_p(integer()) -> boolean().
tchar_p(B) ->
    (((B >= 97) andalso (B =< 122)) orelse
        ((B >= 65) andalso (B =< 90)) orelse
        ((B >= 48) andalso (B =< 57)) orelse
        (B =:= 45) orelse
        (B =:= 95) orelse
        (B =:= 46) orelse
        (B =:= 33) orelse
        (B =:= 35) orelse
        (B =:= 36) orelse
        (B =:= 37) orelse
        (B =:= 38) orelse
        (B =:= 39) orelse
        (B =:= 42) orelse
        (B =:= 43) orelse
        (B =:= 94) orelse
        (B =:= 96) orelse
        (B =:= 124) orelse
        (B =:= 126)).

%% Returns t if every byte of s[i..n) is a tchar.
% local
% -spec token_loop(string(), integer(), integer()) -> boolean().
token_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(tchar_p(al_at(S, I))) of
            true -> token_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Returns t if s[lo..hi) is a non-empty RFC 9110 token.
% local
% -spec token_range_p(string(), integer(), integer()) -> boolean().
token_range_p(S, Lo, Hi) ->
    case (Lo < Hi) of true -> token_loop(S, Lo, Hi); false -> nil end.

%% Returns t if s[i..n) has no byte that could split a request line (SP, HTAB, CTL, or DEL).
% local
% -spec atom_loop(string(), integer(), integer()) -> boolean().
atom_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(begin
            B = al_at(S, I),
            ((B =< 32) orelse (B =:= 127))
        end) of
            true -> nil;
            false -> atom_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Returns t if s is non-empty and safe to place between spaces of an HTTP request line or in Host.
% local
% -spec wire_atom_p(string()) -> boolean().
wire_atom_p(S) ->
    case is_list(S) of
        true ->
            case (al_len(S) > 0) of true -> atom_loop(S, 0, al_len(S)); false -> nil end;
        false -> nil
    end.

%% Returns t if every LF found in s at or after pos is directly preceded by CR.
% local
% -spec lf_paired_loop(string(), integer()) -> boolean().
lf_paired_loop(S, Pos) ->
    I = bytes_find_byte(S, Pos, 10),
    case (I < 0) of
        true -> true;
        false -> case ((I =:= 0) orelse (not (al_at(S, al_wrap((I - 1))) =:= 13))) of
            true -> nil;
            false -> lf_paired_loop(S, al_wrap((I + 1)))
        end
    end.

%% Returns t if every CR found in s[pos..n) is directly followed by LF.
% local
% -spec cr_paired_loop(string(), integer(), integer()) -> boolean().
cr_paired_loop(S, Pos, N) ->
    I = bytes_find_byte(S, Pos, 13),
    case (I < 0) of
        true -> true;
        false -> case ((al_wrap((I + 1)) >= N) orelse (not (al_at(S, al_wrap((I + 1))) =:= 10))) of
            true -> nil;
            false -> cr_paired_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Returns t if a request head has no NUL byte and no bare CR or bare LF, so every recipient that
%% honors bare LF line ends or NUL truncation sees exactly the same field lines as this parser.
% local
% -spec head_framing_ok_p(string()) -> boolean().
head_framing_ok_p(Blk) ->
    case (bytes_find_byte(Blk, 0, 0) < 0) of
        true ->
            case al_truthy(cr_paired_loop(Blk, 0, al_len(Blk))) of
                true ->
                    lf_paired_loop(Blk, 0);
                false -> nil
            end;
        false -> nil
    end.

%% Prefixes ", " separators onto duplicate field values given newest-first, yielding arrival order.
% local
% -spec dup_chunks_loop(list(string()), list(string())) -> list(string()).
dup_chunks_loop(RevExtras, Acc) ->
    case (RevExtras =:= nil orelse RevExtras =:= []) of
        true -> Acc;
        false -> dup_chunks_loop(al_cdr(RevExtras), [", " | al_cons(al_car(RevExtras), Acc)])
    end.

%% Rewrites each duplicated field in acc to its values joined by ", " in arrival order; Set-Cookie becomes
%% a list instead, since a cookie's Expires attribute holds a comma (RFC 9110 5.3).
% local
% -spec merge_dups_loop(#{string() => V}, #{string() => list(string())}, list(string())) -> #{string() => V}.
merge_dups_loop(Acc0, Dups, Keys) ->
    Acc = case (0 =:= 1) of
        true -> acc;
        false -> Acc0
    end,
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            Nv = case (K =:= "set-cookie") of
                true -> al_cons(maps:get(K, Acc, nil), lists:reverse(maps:get(K, Dups, nil)));
                false -> bytes_concat(al_cons(maps:get(K, Acc, nil), dup_chunks_loop(maps:get(K, Dups, nil), nil)))
            end,
            merge_dups_loop(al_put(Acc, K, Nv), Dups, al_cdr(Keys))
    end.

%% Parses header lines from raw[pos..n) into a map keyed by interned lowercase names, joining repeated
%% fields as merge-dups-loop does (repeats are buffered newest-first in dups so joining stays linear).
%% Strict mode (requests) returns nil on obs-fold, a missing colon, a non-token name (including
%% whitespace before the colon), a control byte in a value, or duplicate Host; lenient mode
%% (client responses) skips lines without a colon and trims whitespace around names.
% local
% -spec parse_headers_loop(string(), integer(), integer(), #{string() => string()}, #{string() => list(string())}, integer(), boolean()) -> #{string() => string()} | nil.
parse_headers_loop(Raw, Pos, N, Acc, Dups, Ndups, Strict) ->
    case (Pos >= N) of
        true ->
            case (Ndups =:= 0) of
                true -> Acc;
                false -> merge_dups_loop(Acc, Dups, maps:keys(Dups))
            end;
        false ->
            Crlf = string_find(Raw, "\r\n", Pos),
            Eol = case (Crlf >= 0) of
                true -> Crlf;
                false -> N
            end,
            NextPos = case (Crlf >= 0) of
                true -> al_wrap((Crlf + 2));
                false -> N
            end,
            case (Eol =:= Pos) of
                true -> parse_headers_loop(Raw, NextPos, N, Acc, Dups, Ndups, Strict);
                false ->
                    Colon = bytes_find_byte(Raw, Pos, 58),
                    case (al_truthy(Strict) andalso
                        ((Colon < 0) orelse
                            (Colon >= Eol) orelse
                            (not al_truthy(token_range_p(Raw, Pos, Colon))) orelse
                            (not al_truthy(no_ctl_loop(Raw, al_wrap((Colon + 1)), Eol))))) of
                        true -> nil;
                        false -> case ((Colon < 0) orelse (Colon >= Eol)) of
                            true -> parse_headers_loop(Raw, NextPos, N, Acc, Dups, Ndups, Strict);
                            false -> Klo = case al_truthy(Strict) of
                                true -> Pos;
                                false -> trim_left_idx(Raw, Pos, Colon)
                            end,
                            Khi = case al_truthy(Strict) of
                                true -> Colon;
                                false -> trim_right_idx(Raw, Klo, Colon)
                            end,
                            case (Khi =< Klo) of
                                true -> parse_headers_loop(Raw, NextPos, N, Acc, Dups, Ndups, Strict);
                                false ->
                                    K = intern_header_name(Raw, Klo, Khi),
                                    Vlo = trim_left_idx(Raw, al_wrap((Colon + 1)), Eol),
                                    Vhi = trim_right_idx(Raw, Vlo, Eol),
                                    V = case (Vlo < Vhi) of
                                        true -> al_sub(Raw, Vlo, Vhi);
                                        false -> ""
                                    end,
                                    case maps:is_key(K, Acc) of
                                        true ->
                                            case (al_truthy(Strict) andalso (K =:= "host")) of
                                                true -> nil;
                                                false ->
                                                    parse_headers_loop(
                                                        Raw,
                                                        NextPos,
                                                        N,
                                                        Acc,
                                                        al_put(Dups, K, al_cons(V, case maps:is_key(K, Dups) of
                                                            true -> maps:get(K, Dups, nil);
                                                            false -> nil
                                                        end)),
                                                        al_wrap((Ndups + 1)),
                                                        Strict
                                                    )
                                            end;
                                        false -> parse_headers_loop(Raw, NextPos, N, al_put(Acc, K, V), Dups, Ndups, Strict)
                                    end
                            end
                        end
                    end
            end
    end.

%% Returns a canonical static method string when raw[lo..hi) matches a common HTTP method.
% local
% -spec intern_method(string(), integer(), integer()) -> string().
intern_method(Raw, Lo, Hi) ->
    N = al_wrap((Hi - Lo)),
    case ((N =:= 3) andalso al_truthy(string_eq_at(Raw, Lo, "GET"))) of
        true -> "GET";
        false -> case ((N =:= 4) andalso al_truthy(string_eq_at(Raw, Lo, "POST"))) of
            true -> "POST";
            false -> case ((N =:= 4) andalso al_truthy(string_eq_at(Raw, Lo, "HEAD"))) of
                true -> "HEAD";
                false -> case ((N =:= 3) andalso al_truthy(string_eq_at(Raw, Lo, "PUT"))) of
                    true -> "PUT";
                    false -> case ((N =:= 6) andalso al_truthy(string_eq_at(Raw, Lo, "DELETE"))) of
                        true -> "DELETE";
                        false -> al_sub(Raw, Lo, Hi)
                    end
                end
            end
        end
    end.

%% Returns a canonical static HTTP version string when raw[lo..hi) matches HTTP/1.1 or HTTP/1.0.
% local
% -spec intern_version(string(), integer(), integer()) -> string().
intern_version(Raw, Lo, Hi) ->
    N = al_wrap((Hi - Lo)),
    case ((N =:= 8) andalso al_truthy(string_eq_at(Raw, Lo, "HTTP/1.1"))) of
        true -> "HTTP/1.1";
        false -> case ((N =:= 8) andalso al_truthy(string_eq_at(Raw, Lo, "HTTP/1.0"))) of
            true -> "HTTP/1.0";
            false -> al_sub(Raw, Lo, Hi)
        end
    end.

%% Returns t if raw[lo..hi) is "HTTP/1." followed by a single minor-version digit.
% local
% -spec http1_version_range_p(string(), integer(), integer()) -> boolean().
http1_version_range_p(Raw, Lo, Hi) ->
    case (al_wrap((Hi - Lo)) =:= 8) of
        true ->
            case al_truthy(string_eq_at(Raw, Lo, "HTTP/1.")) of
                true ->
                    begin
                        D = al_at(Raw, al_wrap((Lo + 7))),
                        ((D >= 48) andalso (D =< 57))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Parses a request line in place, recognizing literal GET/HEAD without scanning their method token.
%% Other methods still require a token, and all targets and versions receive the same checks.
% local
% -spec parse_request_line_range(string(), integer(), integer()) -> reqline().
parse_request_line_range(Raw, Start, N) ->
    Known = case al_truthy(string_eq_at(Raw, Start, "GET ")) of
        true -> "GET";
        false -> case al_truthy(string_eq_at(Raw, Start, "HEAD ")) of
            true -> "HEAD";
            false -> nil
        end
    end,
    Sp1 = case (Known =:= nil orelse Known =:= []) of
        true -> bytes_find_byte(Raw, Start, 32);
        false -> al_wrap((Start + al_len(Known)))
    end,
    case ((Sp1 =< Start) orelse (Sp1 >= N)) of
        true -> al_vec([err, "bad request line", "", "", ""]);
        false ->
            Sp2 = bytes_find_byte(Raw, al_wrap((Sp1 + 1)), 32),
            case ((Sp2 =< al_wrap((Sp1 + 1))) orelse (al_wrap((Sp2 + 1)) >= N)) of
                true -> al_vec([err, "bad request line", "", "", ""]);
                false ->
                    Tlo = al_wrap((Sp1 + 1)),
                    case (not (((not (Known =:= nil orelse Known =:= [])) orelse al_truthy(token_range_p(Raw, Start, Sp1))) andalso
                        al_truthy(atom_loop(Raw, Tlo, Sp2)) andalso
                        al_truthy(http1_version_range_p(Raw, al_wrap((Sp2 + 1)), N)))) of
                        true -> al_vec([err, "bad request line", "", "", ""]);
                        false ->
                            Method = case (Known =:= nil orelse Known =:= []) of
                                true -> intern_method(Raw, Start, Sp1);
                                false -> Known
                            end,
                            Qidx = bytes_find_byte(Raw, Tlo, 63),
                            HasQ = ((Qidx >= Tlo) andalso (Qidx < Sp2)),
                            Path = case al_truthy(HasQ) of
                                true -> al_sub(Raw, Tlo, Qidx);
                                false -> al_sub(Raw, Tlo, Sp2)
                            end,
                            Query = case al_truthy(HasQ) of
                                true -> al_sub(Raw, al_wrap((Qidx + 1)), Sp2);
                                false -> ""
                            end,
                            Version = intern_version(Raw, al_wrap((Sp2 + 1)), N),
                            al_vec([ok, Method, Path, Query, Version])
                    end
            end
    end.

%% Parses an HTTP/1.1 status line into #('ok version status reason) or #('err detail 0 "").
% local
% -spec parse_status_line(string()) -> statusline().
parse_status_line(Line) ->
    N = al_len(Line),
    Sp1 = bytes_find_byte(Line, 0, 32),
    case (Sp1 =< 0) of
        true -> al_vec([err, "bad status line", 0, ""]);
        false ->
            Version = al_sub(Line, 0, Sp1),
            Sp2 = bytes_find_byte(Line, al_wrap((Sp1 + 1)), 32),
            CodeStr = case (Sp2 >= 0) of
                true -> al_sub(Line, al_wrap((Sp1 + 1)), Sp2);
                false -> al_sub(Line, al_wrap((Sp1 + 1)), N)
            end,
            Reason = case ((Sp2 >= 0) andalso (al_wrap((Sp2 + 1)) < N)) of
                true -> al_sub(Line, al_wrap((Sp2 + 1)), N);
                false -> ""
            end,
            Code = parse_nonneg_int(CodeStr),
            case ((Code < 100) orelse (Code > 999)) of
                true -> al_vec([err, "invalid status code", 0, ""]);
                false -> al_vec([ok, Version, Code, Reason])
            end
    end.

%% Scans comma-separated HTTP header tokens in val[pos..n) for an exact case-insensitive match to target-lower.
% local
% -spec header_has_token_ci_loop(string(), integer(), integer(), string()) -> boolean().
header_has_token_ci_loop(Val, Pos, N, TargetLower) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            Comma = bytes_find_byte(Val, Pos, 44),
            SegEnd = case (Comma >= 0) of
                true -> Comma;
                false -> N
            end,
            Lo = trim_left_idx(Val, Pos, SegEnd),
            Hi = trim_right_idx(Val, Lo, SegEnd),
            case al_truthy(eq_ci_slice_p(Val, Lo, Hi, TargetLower)) of
                true -> true;
                false -> case (Comma < 0) of
                    true -> nil;
                    false -> header_has_token_ci_loop(Val, al_wrap((Comma + 1)), N, TargetLower)
                end
            end
    end.

%% Returns t if comma-separated HTTP header value val contains exact token target-lower (case-insensitive).
% local
% -spec header_has_token_ci_p(string(), string()) -> boolean().
header_has_token_ci_p(Val, TargetLower) ->
    header_has_token_ci_loop(Val, 0, al_len(Val), TargetLower).

%% Determines whether an HTTP connection should be kept alive given version and lowercased headers.
% local
% -spec should_keep_alive_p(string(), #{string() => string()}) -> boolean().
should_keep_alive_p(Version, Headers) ->
    Conn = case maps:is_key("connection", Headers) of
        true -> maps:get("connection", Headers, nil);
        false -> ""
    end,
    case (al_len(Conn) =:= 0) of
        true -> (not (Version =:= "HTTP/1.0"));
        false -> case ((Conn =:= "keep-alive") orelse (Conn =:= "Keep-Alive")) of
            true -> true;
            false -> case ((Conn =:= "close") orelse (Conn =:= "Close")) of
                true -> nil;
                false -> case al_truthy(header_has_token_ci_p(Conn, "close")) of
                    true -> nil;
                    false -> case (Version =:= "HTTP/1.0") of
                        true -> header_has_token_ci_p(Conn, "keep-alive");
                        false -> true
                    end
                end
            end
        end
    end.

%% Accepts URI unreserved and sub-delimiter bytes; duplicate Host lines are rejected separately.
% local
% -spec host_name_byte_p(integer()) -> boolean().
host_name_byte_p(B) ->
    (((B >= 65) andalso (B =< 90)) orelse
        ((B >= 97) andalso (B =< 122)) orelse
        ((B >= 48) andalso (B =< 57)) orelse
        (B =:= 45) orelse
        (B =:= 46) orelse
        (B =:= 95) orelse
        (B =:= 126) orelse
        (B =:= 33) orelse
        (B =:= 36) orelse
        (B =:= 38) orelse
        (B =:= 39) orelse
        (B =:= 40) orelse
        (B =:= 41) orelse
        (B =:= 42) orelse
        (B =:= 43) orelse
        (B =:= 44) orelse
        (B =:= 59) orelse
        (B =:= 61)).

%% Validates a URI registered name in place, including well-formed percent escapes.
% local
% -spec host_name_loop(string(), integer(), integer()) -> boolean().
host_name_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            B = al_at(S, I),
            case al_truthy(host_name_byte_p(B)) of
                true -> host_name_loop(S, al_wrap((I + 1)), N);
                false -> case (B =:= 37) of
                    true -> case (al_wrap((I + 2)) < N) of
                        true ->
                            case (hex_digit_val(al_at(S, al_wrap((I + 1)))) >= 0) of
                                true ->
                                    case (hex_digit_val(al_at(S, al_wrap((I + 2)))) >= 0) of
                                        true ->
                                            host_name_loop(S, al_wrap((I + 3)), N);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                    false -> nil
                end
            end
    end.

%% Checks a URI port's decimal syntax without imposing a machine-integer limit on the grammar.
% local
% -spec host_port_loop(string(), integer(), integer()) -> boolean().
host_port_loop(S, I, N) ->
    case (I >= N) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                B = al_at(S, I),
                case (B >= 48) of
                    true ->
                        case (B =< 57) of true -> host_port_loop(S, al_wrap((I + 1)), N); false -> nil end;
                    false -> nil
                end
            end
    end.

%% Checks the nonempty address suffix of an IPvFuture literal.
% local
% -spec host_future_address_loop(string(), integer(), integer()) -> boolean().
host_future_address_loop(S, I, End) ->
    case (I >= End) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                B = al_at(S, I),
                case (al_truthy(host_name_byte_p(B)) orelse (B =:= 58)) of
                    true ->
                        host_future_address_loop(S, al_wrap((I + 1)), End);
                    false -> nil
                end
            end
    end.

%% Checks the hex version before the separating dot in a bracketed IPvFuture literal.
% local
% -spec host_future_version_loop(string(), integer(), integer()) -> boolean().
host_future_version_loop(S, I, End) ->
    case (I < End) of
        true ->
            begin
                B = al_at(S, I),
                case (hex_digit_val(B) >= 0) of
                    true -> host_future_version_loop(S, al_wrap((I + 1)), End);
                    false -> case (B =:= 46) of
                        true -> case (I > 2) of
                            true ->
                                case (al_wrap((I + 1)) < End) of
                                    true ->
                                        host_future_address_loop(S, al_wrap((I + 1)), End);
                                    false -> nil
                                end;
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end;
        false -> nil
    end.

%% Reuses TLS's IPv6 parser via exact IP identity matching rather than accepting malformed literals.
% local
% -spec host_ip_literal_p(string(), integer()) -> boolean().
host_ip_literal_p(S, End) ->
    First = al_at(S, 1),
    case ((First =:= 86) orelse (First =:= 118)) of
        true -> host_future_version_loop(S, 2, End);
        false ->
            Literal = al_sub(S, 0, al_wrap((End + 1))),
            case (bytes_find_byte(Literal, 1, 58) >= 0) of
                true ->
                    acr_tls:acr_tls_hostname_match(Literal, [Literal], "", true);
                false -> nil
            end
    end.

%% Detects an explicit target authority, for which an empty Host field is not valid.
% local
% -spec target_authority_p(string(), string()) -> boolean().
target_authority_p(Method, Path) ->
    case (Method =:= "CONNECT") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not al_truthy(starts_with_p(Path, "/"))) of
                true ->
                    begin
                        Colon = bytes_find_byte(Path, 0, 58),
                        First = al_wrap((Colon + 3)),
                        case (Colon > 0) of
                            true ->
                                case al_truthy(string_eq_at(Path, Colon, "://")) of
                                    true ->
                                        ((First < al_len(Path)) andalso (not (al_at(Path, First) =:= 47)));
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end;
                false -> nil
            end
    end.

%% Validates the single Host field. HTTP/1.0 may omit it, and a target with no authority
%% may carry an explicitly empty value. The header parser has already removed outer OWS.
% local
% -spec request_host_ok_p(string(), string(), string(), #{string() => string()}) -> boolean().
request_host_ok_p(Version, Method, Path, Headers) ->
    Host = maps:get("host", Headers, nil),
    case (Host =:= nil orelse Host =:= []) of
        true -> (Version =:= "HTTP/1.0");
        false ->
            N = al_len(Host),
            case (N =:= 0) of
                true -> (not al_truthy(target_authority_p(Method, Path)));
                false -> case (al_at(Host, 0) =:= 91) of
                    true -> End = bytes_find_byte(Host, 1, 93),
                    After = al_wrap((End + 1)),
                    case (End > 1) of
                        true ->
                            case al_truthy(host_ip_literal_p(Host, End)) of
                                true ->
                                    case (After =:= N) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case (al_at(Host, After) =:= 58) of
                                                true ->
                                                    host_port_loop(Host, al_wrap((After + 1)), N);
                                                false -> nil
                                            end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                    false -> Colon = bytes_find_byte(Host, 0, 58),
                    End_1 = case (Colon < 0) of
                        true -> N;
                        false -> Colon
                    end,
                    case (End_1 > 0) of
                        true ->
                            case al_truthy(host_name_loop(Host, 0, End_1)) of
                                true ->
                                    case (End_1 =:= N) of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            host_port_loop(Host, al_wrap((End_1 + 1)), N)
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
                end
            end
    end.

%% Finds the delimiter from a pipeline cursor without copying the head. The returned start belongs
%% to the returned buffer: a split read compacts the unread suffix before appending new bytes.
% local
% !caps: !io
% -spec read_header_range(integer(), string(), integer(), integer(), integer(), integer()) -> {atom(), string(), integer(), integer()}.
read_header_range(Fd, Buf, Start, MaxBytes, TimeoutMs, ScanFrom) ->
    Blen = al_len(Buf),
    Pending = al_wrap((Blen - Start)),
    Idx = case (Pending =:= 0) of
        true -> -1;
        false -> string_find(Buf, "\r\n\r\n", ScanFrom)
    end,
    case (Idx >= 0) of
        true -> case (al_wrap((Idx - Start)) > MaxBytes) of
            true -> al_vec(['too-large', "header too large", 0, 0]);
            false -> al_vec([ok, Buf, Idx, Start])
        end;
        false -> case (Pending >= al_wrap((MaxBytes + 4))) of
            true -> al_vec(['too-large', "header too large", 0, 0]);
            false -> Rem = al_wrap((al_wrap((MaxBytes + 4)) - Pending)),
            Want = case (Rem < 4096) of
                true -> Rem;
                false -> 4096
            end,
            Chunk = acr_net:acr_tcp_read_opt(Fd, Want, TimeoutMs),
            case (Chunk =:= nil orelse Chunk =:= []) of
                true -> al_vec([timeout, "header read timeout", 0, 0]);
                false -> case (al_len(Chunk) =:= 0) of
                    true -> case (Pending =:= 0) of
                        true -> al_vec([eof, "clean eof", 0, 0]);
                        false -> al_vec(['eof-partial', "unexpected eof in headers", 0, 0])
                    end;
                    false -> case (Pending =:= 0) of
                        true -> read_header_range(Fd, Chunk, 0, MaxBytes, TimeoutMs, 0);
                        false -> NextBuf = (case (Start =:= 0) of
    true -> Buf;
    false -> al_sub(Buf, Start, Blen)
end ++ Chunk),
                        NextScan = case (Pending > 3) of
                            true -> al_wrap((Pending - 3));
                            false -> 0
                        end,
                        read_header_range(Fd, NextBuf, 0, MaxBytes, TimeoutMs, NextScan)
                    end
                end
            end
        end
    end.

%% Extracts the body or pipeline bytes after the delimiter, sharing the empty string when possible.
% local
% -spec after_header(string(), integer()) -> string().
after_header(Buf, Idx) ->
    Start = al_wrap((Idx + 4)),
    N = al_len(Buf),
    case (Start =:= N) of
        true -> "";
        false -> al_sub(Buf, Start, N)
    end.

%% Materializes both parts for consumers that need an independent header string.
% local
% !caps: !io
% -spec read_header_block(integer(), string(), integer(), integer(), integer()) -> rdres().
read_header_block(Fd, Buf, MaxBytes, TimeoutMs, ScanFrom) ->
    Hr = read_header_range(Fd, Buf, 0, MaxBytes, TimeoutMs, ScanFrom),
    case (al_at(Hr, 0) =:= ok) of
        true -> al_vec([ok, al_sub(al_at(Hr, 1), 0, al_at(Hr, 2)), after_header(al_at(Hr, 1), al_at(Hr, 2))]);
        false -> al_vec([al_at(Hr, 0), al_at(Hr, 1), ""])
    end.

%% Reads remaining bytes into reversed chunk list until exactly want bytes are collected.
% local
% !caps: !io
% -spec read_exact_loop(integer(), integer(), integer(), integer(), list(string())) -> rdres().
read_exact_loop(Fd, Want, Got, TimeoutMs, Chunks) ->
    case (Got >= Want) of
        true -> al_vec([ok, bytes_concat(lists:reverse(Chunks)), ""]);
        false ->
            Rem = al_wrap((Want - Got)),
            Ask = case (Rem < 16384) of
                true -> Rem;
                false -> 16384
            end,
            Chunk = acr_net:acr_tcp_read_opt(Fd, Ask, TimeoutMs),
            case ((Chunk =:= nil orelse Chunk =:= []) orelse (al_len(Chunk) =:= 0)) of
                true -> al_vec([err, "unexpected eof or timeout reading body", ""]);
                false -> read_exact_loop(Fd, Want, al_wrap((Got + al_len(Chunk))), TimeoutMs, al_cons(Chunk, Chunks))
            end
    end.

%% Reads exactly want bytes starting from buf then fd, returning #('ok body rest-buf) or #('err detail "").
% local
% !caps: !io
% -spec read_exact_body(integer(), string(), integer(), integer()) -> rdres().
read_exact_body(Fd, Buf, Want, TimeoutMs) ->
    Blen = al_len(Buf),
    case (Want =< 0) of
        true -> al_vec([ok, "", Buf]);
        false -> case (Blen >= Want) of
            true -> al_vec([ok, al_sub(Buf, 0, Want), al_sub(Buf, Want, Blen)]);
            false -> case (Blen =:= 0) of
                true -> read_exact_loop(Fd, Want, 0, TimeoutMs, nil);
                false -> read_exact_loop(Fd, Want, Blen, TimeoutMs, [Buf])
            end
        end
    end.

%% Reads bytes until "\r\n" (bounded by max-line), returning #('ok line rest-buf) or #('err detail "").
% local
% !caps: !io
% -spec read_line_crlf(integer(), string(), integer(), integer(), integer()) -> rdres().
read_line_crlf(Fd, Buf, MaxLine, TimeoutMs, ScanFrom) ->
    Idx = string_find(Buf, "\r\n", ScanFrom),
    case (Idx >= 0) of
        true ->
            case (Idx > MaxLine) of
                true -> al_vec([err, "line too long", ""]);
                false -> al_vec([ok, al_sub(Buf, 0, Idx), al_sub(Buf, al_wrap((Idx + 2)), al_len(Buf))])
            end;
        false ->
            Blen = al_len(Buf),
            case (Blen >= al_wrap((MaxLine + 2))) of
                true -> al_vec([err, "line too long", ""]);
                false ->
                    Rem = al_wrap((al_wrap((MaxLine + 2)) - Blen)),
                    Want = case (Rem < 1024) of
                        true -> Rem;
                        false -> 1024
                    end,
                    Chunk = acr_net:acr_tcp_read_opt(Fd, Want, TimeoutMs),
                    case ((Chunk =:= nil orelse Chunk =:= []) orelse (al_len(Chunk) =:= 0)) of
                        true -> al_vec([err, "unexpected eof or timeout reading line", ""]);
                        false ->
                            NextBuf = case (Blen =:= 0) of
                                true -> Chunk;
                                false -> (Buf ++ Chunk)
                            end,
                            NextScan = case (Blen > 1) of
                                true -> al_wrap((Blen - 1));
                                false -> 0
                            end,
                            read_line_crlf(Fd, NextBuf, MaxLine, TimeoutMs, NextScan)
                    end
            end
    end.

%% Consumes trailing chunked headers until an empty CRLF line, returning #('ok "" rest-buf) or #('err detail "").
%% Trailer lines holding control bytes (a bare CR or LF line end) are rejected so the trailer section
%% cannot end at a different offset for a recipient that honors bare LF.
% local
% !caps: !io
% -spec consume_trailers(integer(), string(), integer(), integer()) -> rdres().
consume_trailers(Fd, Buf, TimeoutMs, MaxLines) ->
    case (MaxLines =< 0) of
        true -> al_vec([err, "too many trailer lines", ""]);
        false ->
            Lr = read_line_crlf(Fd, Buf, 8192, TimeoutMs, 0),
            case (not (al_at(Lr, 0) =:= ok)) of
                true -> Lr;
                false ->
                    Line = al_at(Lr, 1),
                    Rest = al_at(Lr, 2),
                    case (al_len(Line) =:= 0) of
                        true -> al_vec([ok, "", Rest]);
                        false -> case (not al_truthy(no_ctl_loop(Line, 0, al_len(Line)))) of
                            true -> al_vec([err, "invalid trailer line", ""]);
                            false -> consume_trailers(Fd, Rest, TimeoutMs, al_wrap((MaxLines - 1)))
                        end
                    end
            end
    end.

%% Reads HTTP/1.1 chunked transfer-encoded body chunks, returning #('ok body rest-buf),
%% #('body-too-large detail ""), or #('err detail ""). Checks 61-bit sum wrap before max-body - total.
% local
% !caps: !io
% -spec read_chunked_loop(integer(), string(), integer(), integer(), integer(), list(string())) -> rdres().
read_chunked_loop(Fd, Buf, MaxBody, TimeoutMs, Total, Parts) ->
    Lr = read_line_crlf(Fd, Buf, 1024, TimeoutMs, 0),
    case (not (al_at(Lr, 0) =:= ok)) of
        true -> Lr;
        false ->
            SzLine = al_at(Lr, 1),
            Buf1 = al_at(Lr, 2),
            Sz = parse_hex_int(SzLine),
            case (Sz < 0) of
                true -> al_vec([err, "invalid chunk size", ""]);
                false -> case (Sz =:= 0) of
                    true -> Tr = consume_trailers(Fd, Buf1, TimeoutMs, 64),
                    case (not (al_at(Tr, 0) =:= ok)) of
                        true -> Tr;
                        false -> al_vec([ok, bytes_concat(lists:reverse(Parts)), al_at(Tr, 2)])
                    end;
                    false -> case (Sz > al_wrap((1152921504606846975 - Total))) of
                        true -> al_vec([err, "chunk size overflow", ""]);
                        false -> case (Sz > al_wrap((MaxBody - Total))) of
                            true -> al_vec(['body-too-large', "chunked body too large", ""]);
                            false -> Br = read_exact_body(Fd, Buf1, Sz, TimeoutMs),
                            case (not (al_at(Br, 0) =:= ok)) of
                                true -> Br;
                                false ->
                                    ChunkData = al_at(Br, 1),
                                    Buf2 = al_at(Br, 2),
                                    Cr = read_exact_body(Fd, Buf2, 2, TimeoutMs),
                                    case (not (al_at(Cr, 0) =:= ok)) of
                                        true -> Cr;
                                        false -> case (not (al_at(Cr, 1) =:= "\r\n")) of
                                            true -> al_vec([err, "missing chunk CRLF", ""]);
                                            false -> read_chunked_loop(
                                                Fd,
                                                al_at(Cr, 2),
                                                MaxBody,
                                                TimeoutMs,
                                                al_wrap((Total + Sz)),
                                                al_cons(ChunkData, Parts)
                                            )
                                        end
                                    end
                            end
                        end
                    end
                end
            end
    end.

%% Reads all remaining bytes from fd until clean EOF, bounded by max-body.
% local
% !caps: !io
% -spec read_until_eof_loop(integer(), integer(), integer(), integer(), list(string())) -> rdres().
read_until_eof_loop(Fd, MaxBody, TimeoutMs, Total, Chunks) ->
    case (Total >= MaxBody) of
        true -> al_vec([err, "body too large", ""]);
        false ->
            Rem = al_wrap((MaxBody - Total)),
            Ask = case (Rem < 16384) of
                true -> Rem;
                false -> 16384
            end,
            Chunk = acr_net:acr_tcp_read_opt(Fd, Ask, TimeoutMs),
            case (Chunk =:= nil orelse Chunk =:= []) of
                true -> al_vec([err, "timeout reading body", ""]);
                false -> case (al_len(Chunk) =:= 0) of
                    true -> al_vec([ok, bytes_concat(lists:reverse(Chunks)), ""]);
                    false -> read_until_eof_loop(
                        Fd,
                        MaxBody,
                        TimeoutMs,
                        al_wrap((Total + al_len(Chunk))),
                        al_cons(Chunk, Chunks)
                    )
                end
            end
    end.

%% Absolute monotonic deadline for a timeout in milliseconds (a negative timeout waits indefinitely).
% local
% !caps: !io
% -spec tls_chunk_deadline(integer()) -> integer().
tls_chunk_deadline(TimeoutMs) ->
    case (TimeoutMs < 0) of
        true -> -1;
        false ->
            al_wrap((sys_time_ns() + al_wrap((case (TimeoutMs > 86400000) of
    true -> 86400000;
    false -> TimeoutMs
end * 1000000))))
    end.

%% Milliseconds left before deadline-ns: -1 waits forever, 0 once it has expired.
% local
% !caps: !io
% -spec tls_chunk_ms_left(integer()) -> integer().
tls_chunk_ms_left(DeadlineNs) ->
    case (DeadlineNs < 0) of
        true -> -1;
        false ->
            Left = al_wrap((DeadlineNs - sys_time_ns())),
            case (Left =< 0) of
                true -> 0;
                false -> al_wrap((al_wrap(al_div(Left, 1000000)) + 1))
            end
    end.

%% Reads decrypted TLS application data, skipping up to rem-empty zero-length application-data records
%% inside one deadline. RFC 8446 5.1 permits an empty fragment: it carries no data and is NOT end of
%% stream, so it must keep the reader going rather than close the request like an authenticated
%% close_notify would.
% local
% !caps: !io
% -spec tls_read_chunk_loop(acr_tls:tlsconnection(), integer(), integer()) -> a__p().
tls_read_chunk_loop(Conn, DeadlineNs, RemEmpty) ->
    Result_1 = begin
        Rd = acr_tls:acr_tls_read(Conn, tls_chunk_ms_left(DeadlineNs)),
        case (Rd =:= nil orelse Rd =:= []) of
            true -> nil;
            false -> case (al_cdr(Rd) =:= eof) of
                true -> al_cons(al_car(Rd), "");
                false -> case (not is_list(al_cdr(Rd))) of
                    true -> nil;
                    false -> case (al_len(al_cdr(Rd)) =:= 0) of
                        true -> case (RemEmpty =< 0) of
                            true -> nil;
                            false -> tls_read_chunk_loop(al_car(Rd), DeadlineNs, al_wrap((RemEmpty - 1)))
                        end;
                        false -> al_cons(al_car(Rd), al_cdr(Rd))
                    end
                end
            end
        end
    end,
    al_assert(al_truthy(pair('tls/tlsconnection', str)), "ensures"),
    Result_1.

%% Reads one decrypted TLS application data chunk, returning (? (pair TLSConnection str)) where ""
%% means authenticated close_notify EOF (never an empty record).
% local
% !caps: !io
% -spec tls_read_chunk(acr_tls:tlsconnection(), integer()) -> a__p().
tls_read_chunk(Conn, TimeoutMs) ->
    Result_1 = tls_read_chunk_loop(Conn, tls_chunk_deadline(TimeoutMs), 16),
    al_assert(al_truthy(pair('tls/tlsconnection', str)), "ensures"),
    Result_1.

%% Reads bytes over TLS until "\r\n\r\n" is found (bounded by max-bytes), returning TlsHdrRes.
% local
% !caps: !io
% -spec tls_read_header_block(acr_tls:tlsconnection(), string(), integer(), integer(), integer()) -> tlshdrres().
tls_read_header_block(Conn, Buf, MaxBytes, TimeoutMs, ScanFrom) ->
    Blen = al_len(Buf),
    case (Blen =:= 0) of
        true ->
            Rd = tls_read_chunk(Conn, TimeoutMs),
            case (Rd =:= nil orelse Rd =:= []) of
                true -> {tlshdrerr, Conn, timeout, "header read timeout"};
                false -> case (al_len(al_cdr(Rd)) =:= 0) of
                    true -> {tlshdrerr, al_car(Rd), eof, "clean eof"};
                    false -> tls_read_header_block(al_car(Rd), al_cdr(Rd), MaxBytes, TimeoutMs, 0)
                end
            end;
        false ->
            Idx = string_find(Buf, "\r\n\r\n", ScanFrom),
            case (Idx >= 0) of
                true -> case (Idx > MaxBytes) of
                    true -> {tlshdrerr, Conn, 'too-large', "header too large"};
                    false ->
                        After = al_wrap((Idx + 4)),
                        {tlshdrok, Conn, al_sub(Buf, 0, Idx), case (After =:= Blen) of
    true -> "";
    false -> al_sub(Buf, After, Blen)
end}
                end;
                false -> case (Blen >= al_wrap((MaxBytes + 4))) of
                    true -> {tlshdrerr, Conn, 'too-large', "header too large"};
                    false -> Rd_1 = tls_read_chunk(Conn, TimeoutMs),
                    case (Rd_1 =:= nil orelse Rd_1 =:= []) of
                        true -> {tlshdrerr, Conn, timeout, "header read timeout"};
                        false -> case (al_len(al_cdr(Rd_1)) =:= 0) of
                            true -> {tlshdrerr, al_car(Rd_1), 'eof-partial', "unexpected eof in headers"};
                            false -> NextBuf = (Buf ++ al_cdr(Rd_1)),
                            NextScan = case (Blen > 3) of
                                true -> al_wrap((Blen - 3));
                                false -> 0
                            end,
                            tls_read_header_block(al_car(Rd_1), NextBuf, MaxBytes, TimeoutMs, NextScan)
                        end
                    end
                end
            end
    end.

%% Reads remaining TLS bytes into reversed chunk list until at least want bytes are collected.
% local
% !caps: !io
% -spec tls_read_exact_loop(acr_tls:tlsconnection(), integer(), integer(), integer(), list(string())) -> tlsbufres().
tls_read_exact_loop(Conn, Want, Got, TimeoutMs, Chunks) ->
    case (Got >= Want) of
        true ->
            Joined = bytes_concat(lists:reverse(Chunks)),
            Jlen = al_len(Joined),
            {tlsbufok, Conn, al_sub(Joined, 0, Want), case (Jlen =:= Want) of
    true -> "";
    false -> al_sub(Joined, Want, Jlen)
end};
        false ->
            Rd = tls_read_chunk(Conn, TimeoutMs),
            case (Rd =:= nil orelse Rd =:= []) of
                true -> {tlsbuferr, Conn, "unexpected eof or timeout reading body"};
                false -> case (al_len(al_cdr(Rd)) =:= 0) of
                    true -> {tlsbuferr, al_car(Rd), "unexpected eof reading body"};
                    false -> tls_read_exact_loop(
                        al_car(Rd),
                        Want,
                        al_wrap((Got + al_len(al_cdr(Rd)))),
                        TimeoutMs,
                        al_cons(al_cdr(Rd), Chunks)
                    )
                end
            end
    end.

%% Reads exactly want bytes starting from buf then TLS connection conn, preserving excess bytes.
% local
% !caps: !io
% -spec tls_read_exact_body(acr_tls:tlsconnection(), string(), integer(), integer()) -> tlsbufres().
tls_read_exact_body(Conn, Buf, Want, TimeoutMs) ->
    Blen = al_len(Buf),
    case (Want =< 0) of
        true -> {tlsbufok, Conn, "", Buf};
        false -> case (Blen >= Want) of
            true -> {tlsbufok, Conn, al_sub(Buf, 0, Want), al_sub(Buf, Want, Blen)};
            false -> case (Blen =:= 0) of
                true -> tls_read_exact_loop(Conn, Want, 0, TimeoutMs, nil);
                false -> tls_read_exact_loop(Conn, Want, Blen, TimeoutMs, [Buf])
            end
        end
    end.

%% Reads bytes over TLS until "\r\n" (bounded by max-line), returning TlsBufRes.
% local
% !caps: !io
% -spec tls_read_line_crlf(acr_tls:tlsconnection(), string(), integer(), integer(), integer()) -> tlsbufres().
tls_read_line_crlf(Conn, Buf, MaxLine, TimeoutMs, ScanFrom) ->
    Idx = string_find(Buf, "\r\n", ScanFrom),
    case (Idx >= 0) of
        true ->
            case (Idx > MaxLine) of
                true -> {tlsbuferr, Conn, "line too long"};
                false -> {tlsbufok, Conn, al_sub(Buf, 0, Idx), al_sub(Buf, al_wrap((Idx + 2)), al_len(Buf))}
            end;
        false ->
            Blen = al_len(Buf),
            case (Blen >= al_wrap((MaxLine + 2))) of
                true -> {tlsbuferr, Conn, "line too long"};
                false ->
                    Rd = tls_read_chunk(Conn, TimeoutMs),
                    case (Rd =:= nil orelse Rd =:= []) of
                        true -> {tlsbuferr, Conn, "unexpected eof or timeout reading line"};
                        false -> case (al_len(al_cdr(Rd)) =:= 0) of
                            true -> {tlsbuferr, al_car(Rd), "unexpected eof reading line"};
                            false -> NextBuf = case (Blen =:= 0) of
                                true -> al_cdr(Rd);
                                false -> (Buf ++ al_cdr(Rd))
                            end,
                            NextScan = case (Blen > 1) of
                                true -> al_wrap((Blen - 1));
                                false -> 0
                            end,
                            tls_read_line_crlf(al_car(Rd), NextBuf, MaxLine, TimeoutMs, NextScan)
                        end
                    end
            end
    end.

%% Consumes trailing chunked headers over TLS until an empty CRLF line.
% local
% !caps: !io
% -spec tls_consume_trailers(acr_tls:tlsconnection(), string(), integer(), integer()) -> tlsbufres().
tls_consume_trailers(Conn, Buf, TimeoutMs, MaxLines) ->
    case (MaxLines =< 0) of
        true -> {tlsbuferr, Conn, "too many trailer lines"};
        false ->
            case tls_read_line_crlf(Conn, Buf, 8192, TimeoutMs, 0) of
                {tlsbuferr, C1, Msg} -> {tlsbuferr, C1, Msg};
                {tlsbuftoolarge, C1_1, Msg_1} -> {tlsbuftoolarge, C1_1, Msg_1};
                {tlsbufok, C1_2, Line, Rest} -> case (al_len(Line) =:= 0) of
                    true -> {tlsbufok, C1_2, "", Rest};
                    false -> case (not al_truthy(no_ctl_loop(Line, 0, al_len(Line)))) of
                        true -> {tlsbuferr, C1_2, "invalid trailer line"};
                        false -> tls_consume_trailers(C1_2, Rest, TimeoutMs, al_wrap((MaxLines - 1)))
                    end
                end;
                _ -> nil
            end
    end.

%% Reads HTTP/1.1 chunked transfer-encoded body chunks over TLS 1.3.
%% Checks 61-bit sum wrap before max-body - total and distinguishes body-too-large (413) from parse errors.
% local
% !caps: !io
% -spec tls_read_chunked_loop(acr_tls:tlsconnection(), string(), integer(), integer(), integer(), list(string())) -> tlsbufres().
tls_read_chunked_loop(Conn, Buf, MaxBody, TimeoutMs, Total, Parts) ->
    case tls_read_line_crlf(Conn, Buf, 1024, TimeoutMs, 0) of
        {tlsbuferr, C1, Msg} -> {tlsbuferr, C1, Msg};
        {tlsbuftoolarge, C1_1, Msg_1} -> {tlsbuftoolarge, C1_1, Msg_1};
        {tlsbufok, C1_2, SzLine, Buf1} -> Sz = parse_hex_int(SzLine),
        case (Sz < 0) of
            true -> {tlsbuferr, C1_2, "invalid chunk size"};
            false -> case (Sz =:= 0) of
                true -> case tls_consume_trailers(C1_2, Buf1, TimeoutMs, 64) of
                    {tlsbuferr, C2, Msg_2} -> {tlsbuferr, C2, Msg_2};
                    {tlsbuftoolarge, C2_1, Msg_3} -> {tlsbuftoolarge, C2_1, Msg_3};
                    {tlsbufok, C2_2, _, Rest} -> {tlsbufok, C2_2, bytes_concat(lists:reverse(Parts)), Rest};
                    _ -> nil
                end;
                false -> case (Sz > al_wrap((1152921504606846975 - Total))) of
                    true -> {tlsbuferr, C1_2, "chunk size overflow"};
                    false -> case (Sz > al_wrap((MaxBody - Total))) of
                        true -> {tlsbuftoolarge, C1_2, "chunked body too large"};
                        false -> case tls_read_exact_body(C1_2, Buf1, Sz, TimeoutMs) of
                            {tlsbuferr, C2_3, Msg_4} -> {tlsbuferr, C2_3, Msg_4};
                            {tlsbuftoolarge, C2_4, Msg_5} -> {tlsbuftoolarge, C2_4, Msg_5};
                            {tlsbufok, C2_5, ChunkData, Buf2} -> case tls_read_exact_body(C2_5, Buf2, 2, TimeoutMs) of
                                {tlsbuferr, C3, Msg_6} -> {tlsbuferr, C3, Msg_6};
                                {tlsbuftoolarge, C3_1, Msg_7} -> {tlsbuftoolarge, C3_1, Msg_7};
                                {tlsbufok, C3_2, Crlf, Buf3} -> case (not (Crlf =:= "\r\n")) of
                                    true -> {tlsbuferr, C3_2, "missing chunk CRLF"};
                                    false ->
                                        tls_read_chunked_loop(
                                            C3_2,
                                            Buf3,
                                            MaxBody,
                                            TimeoutMs,
                                            al_wrap((Total + Sz)),
                                            al_cons(ChunkData, Parts)
                                        )
                                end;
                                _ -> nil
                            end;
                            _ -> nil
                        end
                    end
                end
            end
        end;
        _ -> nil
    end.

%% Reads all remaining TLS application data until authenticated close_notify EOF, bounded by max-body.
% local
% !caps: !io
% -spec tls_read_until_eof_loop(acr_tls:tlsconnection(), integer(), integer(), integer(), list(string())) -> tlsbufres().
tls_read_until_eof_loop(Conn, MaxBody, TimeoutMs, Total, Chunks) ->
    case (Total >= MaxBody) of
        true -> {tlsbuftoolarge, Conn, "body too large"};
        false ->
            Rd = tls_read_chunk(Conn, TimeoutMs),
            case (Rd =:= nil orelse Rd =:= []) of
                true -> {tlsbuferr, Conn, "timeout reading body"};
                false -> case (al_len(al_cdr(Rd)) =:= 0) of
                    true -> {tlsbufok, al_car(Rd), bytes_concat(lists:reverse(Chunks)), ""};
                    false -> C1 = al_car(Rd),
                    D1 = al_cdr(Rd),
                    case (al_wrap((Total + al_len(D1))) > MaxBody) of
                        true -> {tlsbuftoolarge, C1, "body too large"};
                        false -> tls_read_until_eof_loop(C1, MaxBody, TimeoutMs, al_wrap((Total + al_len(D1))), al_cons(D1, Chunks))
                    end
                end
            end
    end.

%% Builds an HTTP response map with :status, :headers, and :body fields.
% -spec acr_http_response(integer(), #{K => U} | nil, string()) -> #{atom() => V}.
acr_http_response(Status, Headers, Body) ->
    hrec(
        #{':status' => Status, ':headers' => case is_map(Headers) of
            true -> Headers;
            false -> #{}
        end, ':body' => case is_list(Body) of
            true -> Body;
            false -> ""
        end}
    ).

%% Builds a JSON HTTP response with Content-Type: application/json; charset=utf-8.
% -spec acr_http_json(integer(), string()) -> #{atom() => V}.
acr_http_json(Status, Body) ->
    acr_http_response(Status, #{"content-type" => "application/json; charset=utf-8"}, Body).

%% Builds a plain-text HTTP response with Content-Type: text/plain; charset=utf-8.
% -spec acr_http_text(integer(), string()) -> #{atom() => V}.
acr_http_text(Status, Body) ->
    acr_http_response(Status, #{"content-type" => "text/plain; charset=utf-8"}, Body).

%% Strip CR/LF/NUL bytes from header names/values to prevent HTTP response splitting / CRLF injection.
% local
% -spec strip_crlf_loop(string(), integer(), integer(), list(string())) -> string().
strip_crlf_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(S, I),
            case ((C =:= 13) orelse (C =:= 10) orelse (C =:= 0)) of
                true -> strip_crlf_loop(S, al_wrap((I + 1)), N, Acc);
                false -> strip_crlf_loop(S, al_wrap((I + 1)), N, al_cons(bytes_byte(C), Acc))
            end
    end.

%% Sanitize a header token or value string by removing any CR, LF, or NUL bytes (zero-copy when clean).
%% bytes-find-byte takes (s start byte): each probe scans the whole string from index 0.
% local
% -spec sanitize_hdr_str(string()) -> string().
sanitize_hdr_str(S) ->
    case ((bytes_find_byte(S, 0, 13) < 0) andalso
        (bytes_find_byte(S, 0, 10) < 0) andalso
        (bytes_find_byte(S, 0, 0) < 0)) of
        true -> S;
        false -> strip_crlf_loop(S, 0, al_len(S), nil)
    end.

%% Serializes one reversed "Name: cookie" line per element of cookies (none for an empty list), because a
%% cookie's Expires attribute holds a comma and repeated Set-Cookie fields cannot be joined.
% local
% -spec format_cookies_loop(string(), C, list(string())) -> list(string()).
format_cookies_loop(Ks, Cookies0, Acc) ->
    Cookies = case (0 =:= 1) of
        true -> cs;
        false -> Cookies0
    end,
    case (is_list(Cookies) andalso Cookies =/= []) of
        true ->
            format_cookies_loop(
                Ks,
                al_cdr(Cookies),
                al_cons((Ks ++ ": " ++ sanitize_hdr_str(al_str(al_car(Cookies))) ++ "\r\n"), Acc)
            );
        false -> Acc
    end.

%% Emit only valid field names, and use the same OWS-trimmed spelling for wire output and framing.
%% Return #(chunks has-cl has-conn has-te has-host), with at most one caller-supplied Content-Length.
% local
% -spec format_headers_tracked(#{K => U}, list(K), list(string()), boolean(), boolean(), boolean(), boolean(), boolean(), boolean()) -> hdrstate().
format_headers_tracked(Hdrs, Keys, Acc, HasCl, HasConn, HasTe, HasHost, DropCl, DropTe) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> al_vec([Acc, HasCl, HasConn, HasTe, HasHost]);
        false ->
            K0 = al_car(Keys),
            Name = trim_ows(al_str(K0)),
            N = al_len(Name),
            Cl = case (N =:= 14) of true -> eq_ci_slice_p(Name, 0, 14, "content-length"); false -> nil end,
            Te = case (N =:= 17) of true -> eq_ci_slice_p(Name, 0, 17, "transfer-encoding"); false -> nil end,
            case ((al_truthy(Cl) andalso (al_truthy(DropCl) orelse al_truthy(HasCl))) orelse
                (al_truthy(Te) andalso al_truthy(DropTe)) orelse
                (not al_truthy(token_range_p(Name, 0, N)))) of
                true -> format_headers_tracked(Hdrs, al_cdr(Keys), Acc, HasCl, HasConn, HasTe, HasHost, DropCl, DropTe);
                false ->
                    V = case (0 =:= 1) of
                        true -> v;
                        false -> maps:get(K0, Hdrs, nil)
                    end,
                    Lines = case ((N =:= 10) andalso
                        al_truthy(eq_ci_slice_p(Name, 0, 10, "set-cookie")) andalso
                        ((V =:= nil orelse V =:= []) orelse (is_list(V) andalso V =/= []))) of
                        true -> format_cookies_loop(Name, V, Acc);
                        false -> al_cons((Name ++ ": " ++ sanitize_hdr_str(al_str(V)) ++ "\r\n"), Acc)
                    end,
                    format_headers_tracked(
                        Hdrs,
                        al_cdr(Keys),
                        Lines,
                        case HasCl of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Cl end,
                        case HasConn of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                case (N =:= 10) of true -> eq_ci_slice_p(Name, 0, 10, "connection"); false -> nil end
                        end,
                        case HasTe of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> Te end,
                        case HasHost of
                            AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                            _ ->
                                case (N =:= 4) of true -> eq_ci_slice_p(Name, 0, 4, "host"); false -> nil end
                        end,
                        DropCl,
                        DropTe
                    )
            end
    end.

%% Returns t if status forbids a response body and an implied Content-Length (1xx, 204, 304).
% local
% -spec status_no_body_p(A) -> boolean().
status_no_body_p(Status) ->
    S = case (0 =:= 1) of
        true -> status;
        false -> Status
    end,
    (is_number(S) andalso
        (not is_float(S)) andalso
        (((S >= 100) andalso (S < 200)) orelse (S =:= 204) orelse (S =:= 304))).

%% Returns t if status is informational (1xx), which a client never takes as the final response to a request.
% local
% -spec status_interim_p(A) -> boolean().
status_interim_p(Status) ->
    S = case (0 =:= 1) of
        true -> status;
        false -> Status
    end,
    (is_number(S) andalso (not is_float(S)) andalso (S >= 100) andalso (S < 200)).

%% Returns t if any header entry in hdrs specifies Connection containing exact token "close".
% local
% -spec headers_close_loop(#{K => U}, list(K)) -> boolean().
headers_close_loop(Hdrs, Keys) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> nil;
        false ->
            K0 = al_car(Keys),
            Name = trim_ows(al_str(K0)),
            case ((al_len(Name) =:= 10) andalso
                al_truthy(eq_ci_slice_p(Name, 0, 10, "connection")) andalso
                al_truthy(header_has_token_ci_p(sanitize_hdr_str(al_str(maps:get(K0, Hdrs, nil))), "close"))) of
                true -> true;
                false -> headers_close_loop(Hdrs, al_cdr(Keys))
            end
    end.

%% Returns t if headers map hdrs explicitly sets a Connection header with exact token "close".
% local
% -spec headers_closes_conn_p(#{K => U}) -> boolean().
headers_closes_conn_p(Hdrs) ->
    headers_close_loop(Hdrs, maps:keys(Hdrs)).

%% Returns t if response map resp explicitly sets a Connection header with exact token "close".
% local
% -spec resp_closes_conn_p(#{atom() => V}) -> boolean().
resp_closes_conn_p(Resp0) ->
    Resp = case (0 =:= 1) of
        true -> resp;
        false -> Resp0
    end,
    Hdrs = maps:get(':headers', Resp, nil),
    case is_map(Hdrs) of
        true ->
            case (al_len(Hdrs) > 0) of
                true ->
                    case (not ((al_len(Hdrs) =:= 1) andalso maps:is_key("content-type", Hdrs))) of
                        true ->
                            headers_closes_conn_p(Hdrs);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Returns a complete wire line for either built-in media type without converting or sanitizing it.
% local
% -spec canonical_content_type_line(U) -> string() | nil.
canonical_content_type_line(Ct) ->
    case (Ct =:= "application/json; charset=utf-8") of
        true -> "content-type: application/json; charset=utf-8\r\n";
        false -> case (Ct =:= "text/plain; charset=utf-8") of
            true -> "content-type: text/plain; charset=utf-8\r\n";
            false -> nil
        end
    end.

%% Small responses can reuse decimal length strings instead of allocating a conversion per write.
% local
% -spec body_length_text(integer()) -> string().
body_length_text(Size) ->
    case (Size < 100) of
        true ->
            al_at(al_vec([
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
    "99"
]), Size);
        false -> al_str(Size)
    end.

%% Emits default framing and a canonical Content-Type (or no type) directly into one buffer.
% local
% -spec format_simple_response(string(), string(), string(), string(), integer(), boolean()) -> string().
format_simple_response(StatusLine, TypeLine, ConnLine, Body, BodySize, NoBody) ->
    case al_truthy(NoBody) of
        true -> (StatusLine ++ TypeLine ++ ConnLine);
        false -> (StatusLine ++ TypeLine ++ "content-length: " ++ body_length_text(BodySize) ++ "\r\n" ++ ConnLine ++ Body)
    end.

%% Serializes a complete non-chunked HTTP/1.1 response map into a single wire string. For HEAD
%% requests (head-p) the body is omitted while Content-Length still reports its size; 1xx/204/304 never
%% carry a body or an implied Content-Length, so a keep-alive peer cannot read body bytes as the next
%% response; a handler's Transfer-Encoding (and Content-Length, except on HEAD and 304) is dropped.
% local
% -spec format_http_response_wire(#{atom() => V}, boolean(), boolean()) -> string().
format_http_response_wire(Resp0, KeepAlive, HeadP) ->
    Resp = case (0 =:= 1) of
        true -> resp;
        false -> Resp0
    end,
    Status0 = maps:get(':status', Resp, nil),
    Status = case ((Status0 =:= nil orelse Status0 =:= []) andalso (not maps:is_key(':status', Resp))) of
        true -> 200;
        false -> Status0
    end,
    Hdrs = maps:get(':headers', Resp, nil),
    RawBody = maps:get(':body', Resp, nil),
    Body0 = case is_list(RawBody) of
        true -> RawBody;
        false -> ""
    end,
    NoBody = status_no_body_p(Status),
    Body = case (al_truthy(HeadP) orelse al_truthy(NoBody)) of
        true -> "";
        false -> Body0
    end,
    StatusLine = format_status_line(Status),
    Hlen = case is_map(Hdrs) of
        true -> al_len(Hdrs);
        false -> 0
    end,
    ConnHdr = case al_truthy(KeepAlive) of
        true -> "connection: keep-alive\r\n\r\n";
        false -> "connection: close\r\n\r\n"
    end,
    case (Hlen =:= 0) of
        true -> format_simple_response(StatusLine, "", ConnHdr, Body, al_len(Body0), NoBody);
        false -> case ((Hlen =:= 1) andalso maps:is_key("content-type", Hdrs)) of
            true -> Ct = maps:get("content-type", Hdrs, nil),
            Line = canonical_content_type_line(Ct),
            format_simple_response(
                StatusLine,
                case (Line =:= nil orelse Line =:= []) of
                    true -> ("content-type: " ++ sanitize_hdr_str(al_str(Ct)) ++ "\r\n");
                    false -> Line
                end,
                ConnHdr,
                Body,
                al_len(Body0),
                NoBody
            );
            false -> KeepCl = case case al_truthy(HeadP) of true -> (not al_truthy(NoBody)); false -> nil end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (is_number(Status) andalso (not is_float(Status)) andalso (Status =:= 304))
            end,
            Ft = format_headers_tracked(
                Hdrs,
                maps:keys(Hdrs),
                [StatusLine],
                nil,
                nil,
                nil,
                nil,
                (not al_truthy(KeepCl)),
                true
            ),
            H1 = al_at(Ft, 0),
            HasCl = al_at(Ft, 1),
            HasConn = al_at(Ft, 2),
            HasTe = al_at(Ft, 3),
            H2 = case (al_truthy(NoBody) orelse al_truthy(HasCl) orelse al_truthy(HasTe)) of
                true -> H1;
                false -> al_cons(("content-length: " ++ al_str(al_len(Body0)) ++ "\r\n"), H1)
            end,
            H3 = case al_truthy(HasConn) of
                true -> H2;
                false ->
                    al_cons(case al_truthy(KeepAlive) of
    true -> "connection: keep-alive\r\n";
    false -> "connection: close\r\n"
end, H2)
            end,
            Parts = case (al_len(Body) > 0) of
                true -> [Body | al_cons("\r\n", H3)];
                false -> al_cons("\r\n", H3)
            end,
            bytes_concat(lists:reverse(Parts))
        end
    end.

%% Writes an already framed response, checking that no partial write is reported as success.
% local
% !caps: !io
% -spec write_http_wire(integer(), string(), integer()) -> boolean().
write_http_wire(Fd, Wire, TimeoutMs) ->
    Nw = acr_net:acr_tcp_write_opt(Fd, Wire, TimeoutMs),
    ((not (Nw =:= nil orelse Nw =:= [])) andalso (Nw =:= al_len(Wire))).

%% Serializes and writes a complete non-chunked HTTP/1.1 response to fd in a single write.
% local
% !caps: !io
% -spec write_http_response(integer(), #{atom() => V}, boolean(), integer(), boolean()) -> boolean().
write_http_response(Fd, Resp0, KeepAlive, TimeoutMs, HeadP) ->
    write_http_wire(Fd, format_http_response_wire(Resp0, KeepAlive, HeadP), TimeoutMs).

%% Serializes and writes a complete non-chunked HTTP/1.1 response over TLS 1.3, returning updated TLSConnection or nil.
% local
% !caps: !io
% -spec tls_write_http_response(acr_tls:tlsconnection(), #{atom() => V}, boolean(), boolean()) -> acr_tls:tlsconnection() | nil.
tls_write_http_response(Conn, Resp0, KeepAlive, HeadP) ->
    Wire = format_http_response_wire(Resp0, KeepAlive, HeadP),
    acr_tls:acr_tls_write(Conn, Wire).

%% Close a TLSConnection's underlying TCP fd directly without emitting a TLS record.
% local
% !caps: !io
% -spec tls_close_raw_fd(acr_tls:tlsconnection() | nil) -> boolean().
tls_close_raw_fd(Conn) ->
    case (not (Conn =:= nil orelse Conn =:= [])) of
        true -> acr_net:acr_tcp_close(tls_conn_fd(Conn));
        false -> true
    end.

%% Per-stream TLS writer actor advancing TLSConnection sequence numbers across chunked/SSE writes.
%% Monitors owner and honors TlsStreamCancel so timeouts or orphaned streams never leak an open TLS socket.
%% When reaper-owned is nil, closes the raw fd on any owner exit (normal or crash); when reaper-owned is t,
%% closes on normal exit while the HTTPS reaper owns crash cleanup so the fd is closed exactly once.
% local
% !caps: (!io !actors)
% -spec tls_stream_writer_loop(acr_tls:tlsconnection() | nil, pid(), boolean()) -> atom().
tls_stream_writer_loop(Conn, Owner, ReaperOwned) ->
    Wself = self(),
    receive
        [down, P, Reason] when (P =:= Owner) -> case ((not al_truthy(ReaperOwned)) orelse (Reason =:= normal)) of
            true -> tls_close_raw_fd(Conn);
            false -> nil
        end,
        'owner-down';
        {tlsstreamcancel} -> tls_close_raw_fd(Conn),
        cancelled;
        {tlsstreamwrite, ReplyTo, Wire} -> case (Conn =:= nil orelse Conn =:= []) of
            true ->
                (ReplyTo ! {tlsstreamwriteres, Wself, nil}),
                tls_stream_writer_loop(nil, Owner, ReaperOwned);
            false ->
                C2 = acr_tls:acr_tls_write(Conn, Wire),
                (ReplyTo ! {tlsstreamwriteres, Wself, (not (C2 =:= nil orelse C2 =:= []))}),
                tls_stream_writer_loop(C2, Owner, ReaperOwned)
        end;
        {tlsstreamfinish, ReplyTo_1, Wire_1} -> C2_1 = case (Conn =:= nil orelse Conn =:= []) of
            true -> nil;
            false -> case (al_len(Wire_1) =:= 0) of
                true -> Conn;
                false -> acr_tls:acr_tls_write(Conn, Wire_1)
            end
        end,
        case (C2_1 =:= nil orelse C2_1 =:= []) of
            true ->
                (ReplyTo_1 ! {tlsstreamfinishres, Wself, nil, nil}),
                done;
            false ->
                (ReplyTo_1 ! {tlsstreamfinishres, Wself, true, C2_1}),
                receive
                    {tlsstreamfinishack} -> done;
                    {tlsstreamcancel} -> tls_close_raw_fd(C2_1),
                    cancelled;
                    [down, P_1, Reason_1] when (P_1 =:= Owner) -> case ((not al_truthy(ReaperOwned)) orelse (Reason_1 =:= normal)) of
                        true -> tls_close_raw_fd(C2_1);
                        false -> nil
                    end,
                    'owner-down'
                end
        end;
        _ -> tls_stream_writer_loop(Conn, Owner, ReaperOwned)
    end.

%% A stream wait consumed writer wpid's one down notice: leave a TlsStreamGone marker in its place so every later
%% wait on this stream fails at once instead of timing out, and fail this one (nil).
% local
% !caps: !actors
% -spec tls_writer_gone(pid(), pid()) -> boolean().
tls_writer_gone(Me, Wpid) ->
    (Me ! {tlsstreamgone, Wpid}),
    nil.

%% Consume writer wpid's down notice (or the TlsStreamGone marker standing in for it) once the writer is exiting,
%% so a finished or cancelled stream leaves nothing behind in the connection actor's mailbox.
% local
% !caps: !actors
% -spec tls_writer_reap(pid()) -> boolean().
tls_writer_reap(Wpid) ->
    receive
        [down, P, _] when (P =:= Wpid) -> true;
        {tlsstreamgone, W} when (W =:= Wpid) -> true
    after 2000 ->
        nil
    end.

%% Consume a one-shot non-starter stream proxy's single down notice once it has replied.
% local
% !caps: !actors
% -spec tls_proxy_reap(pid()) -> boolean().
tls_proxy_reap(Proxy) ->
    receive
        [down, P, _] when (P =:= Proxy) -> true
    after 2000 ->
        nil
    end.

%% Wait for a linked stream writer's exit signal once it has been finished or cancelled.
% local
% !caps: !actors
% -spec tls_proxy_await_exit(pid()) -> boolean().
tls_proxy_await_exit(Wpid) ->
    receive
        [exit, P, _] when (P =:= Wpid) -> true
    after 2000 ->
        nil
    end.

%% One-shot proxy for a non-starter actor's HTTPS stream chunk write: links wpid while trapping exits
%% so writer death wakes immediately, then unlinks before exiting so neither wpid's link/monitor list
%% nor the caller's mailbox accumulates state across chunks.
% local
% !caps: !actors
% -spec tls_stream_proxy_write(pid(), pid(), integer()) -> atom().
tls_stream_proxy_write(Wpid, Caller, WaitMs) ->
    acr_supervisor:trap_exit(true),
    acr_supervisor:link(Wpid),
    Pself = self(),
    Ok = receive
        {tlsstreamwriteres, From, Wok} when (From =:= Wpid) -> case al_truthy(Wok) of
            true -> true;
            false ->
                (Wpid ! {tlsstreamcancel}),
                nil
        end;
        [exit, P, _] when (P =:= Wpid) -> nil
    after WaitMs ->
        (Wpid ! {tlsstreamcancel}),
        nil
    end,
    acr_supervisor:unlink(Wpid),
    (Caller ! {tlsstreamproxywrite, Pself, Ok}),
    done.

%% One-shot proxy for a non-starter actor's HTTPS stream finish (or cancel when cancel-only is set),
%% waiting for wpid to exit before unlinking and replying so FD cleanup and keep-alive handoff stay prompt.
% local
% !caps: !actors
% -spec tls_stream_proxy_finish(pid(), pid(), integer(), boolean()) -> atom().
tls_stream_proxy_finish(Wpid, Caller, WaitMs, CancelOnly) ->
    acr_supervisor:trap_exit(true),
    acr_supervisor:link(Wpid),
    Pself = self(),
    case al_truthy(CancelOnly) of
        true ->
            (Wpid ! {tlsstreamcancel}),
            tls_proxy_await_exit(Wpid),
            acr_supervisor:unlink(Wpid),
            (Caller ! {tlsstreamproxyfinish, Pself, nil, nil}),
            done;
        false ->
            receive
                {tlsstreamfinishres, From, Ok, FinalConn} when (From =:= Wpid) -> case (not (FinalConn =:= nil orelse FinalConn =:= [])) of
                    true -> (Wpid ! {tlsstreamfinishack});
                    false -> nil
                end,
                tls_proxy_await_exit(Wpid),
                acr_supervisor:unlink(Wpid),
                (Caller ! {tlsstreamproxyfinish, Pself, Ok, FinalConn}),
                done;
                [exit, P, _] when (P =:= Wpid) -> acr_supervisor:unlink(Wpid),
                (Caller ! {tlsstreamproxyfinish, Pself, nil, nil}),
                done
            after WaitMs ->
                (Wpid ! {tlsstreamcancel}),
                tls_proxy_await_exit(Wpid),
                acr_supervisor:unlink(Wpid),
                (Caller ! {tlsstreamproxyfinish, Pself, nil, nil}),
                done
            end
    end.

%% Start a chunked/SSE response, or a header-only response when the method or status forbids a body.
%% Handler framing fields are replaced; an informational status never keeps the connection alive.
%% For HTTPS requests, only the connection actor may call acr-http-stream-start, passing the unmodified
%% map of the current request (missing or mismatched :tls-owner is refused fail-closed without writing);
%% the returned stream handle may then be written and ended from another actor.
%% RFC 9112 Section 6.1: an HTTP/1.0 request never gets Transfer-Encoding, so its body streams raw and the
%% connection closes to delimit it (:raw), while HTTP/1.1 (and any bare fd) keeps chunked framing.
% !caps: (!io !actors)
% -spec acr_http_stream_start(A, integer(), #{K => U} | nil) -> #{atom() => V}.
acr_http_stream_start(ReqOrFd, Status, Headers) ->
    Rq = case (0 =:= 1) of
        true -> req;
        false -> ReqOrFd
    end,
    IsReq = is_map(Rq),
    Fd = case al_truthy(IsReq) of
        true -> maps:get(':fd', Rq, nil);
        false -> Rq
    end,
    NoBody = case status_no_body_p(Status) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_truthy(IsReq) of true -> (maps:get(':method', Rq, nil) =:= "HEAD"); false -> nil end
    end,
    Raw = case al_truthy(IsReq) of
        true ->
            ((not al_truthy(NoBody)) andalso (maps:get(':version', Rq, nil) =:= "HTTP/1.0"));
        false -> nil
    end,
    Ka = case (al_truthy(IsReq) andalso
        maps:is_key(':keep-alive', Rq) andalso
        (not al_truthy(status_interim_p(Status)))) of
        true -> maps:get(':keep-alive', Rq, nil);
        false -> nil
    end,
    Tmo = case (al_truthy(IsReq) andalso maps:is_key(':write-timeout-ms', Rq)) of
        true -> maps:get(':write-timeout-ms', Rq, nil);
        false -> 15000
    end,
    Hdrs = case is_map(Headers) of
        true -> Headers;
        false -> #{}
    end,
    KaEff = case al_truthy(Ka) of
        true ->
            ((not al_truthy(Raw)) andalso (not al_truthy(headers_closes_conn_p(Hdrs))));
        false -> nil
    end,
    StatusLine = format_status_line(Status),
    HdrsOut = case al_truthy(Raw) of
        true -> strip_framing_loop(Hdrs, maps:keys(Hdrs));
        false -> Hdrs
    end,
    Ft = format_headers_tracked(HdrsOut, maps:keys(HdrsOut), [StatusLine], nil, nil, nil, nil, true, true),
    H1 = al_at(Ft, 0),
    HasConn = al_at(Ft, 2),
    H2 = case (al_truthy(NoBody) orelse al_truthy(Raw)) of
        true -> H1;
        false -> al_cons("transfer-encoding: chunked\r\n", H1)
    end,
    H3 = case al_truthy(HasConn) of
        true -> H2;
        false ->
            al_cons(case al_truthy(KaEff) of
    true -> "connection: keep-alive\r\n";
    false -> "connection: close\r\n"
end, H2)
    end,
    Wire = bytes_concat(lists:reverse(al_cons("\r\n", H3))),
    case (al_truthy(IsReq) andalso maps:is_key(':tls-conn', Rq)) of
        true ->
            Me = self(),
            case ((not maps:is_key(':tls-owner', Rq)) orelse (not (Me =:= maps:get(':tls-owner', Rq, nil)))) of
                true -> hrec(#{':fd' => Fd, ':keep-alive' => nil, ':timeout-ms' => Tmo, ':ok' => nil, ':no-body' => NoBody});
                false ->
                    Prior = receive
                        {tlsstreamtaken, W} -> W
                    after 0 ->
                        nil
                    end,
                    case (not (Prior =:= nil orelse Prior =:= [])) of
                        true ->
                            (Me ! {tlsstreamtaken, Prior}),
                            hrec(#{':fd' => Fd, ':keep-alive' => nil, ':timeout-ms' => Tmo, ':ok' => nil, ':no-body' => NoBody});
                        false ->
                            TlsConn = maps:get(':tls-conn', Rq, nil),
                            ReaperOpt = case (maps:is_key(':tls-reaper', Rq) andalso is_pid(maps:get(':tls-reaper', Rq, nil))) of
                                true -> maps:get(':tls-reaper', Rq, nil);
                                false -> nil
                            end,
                            ReaperOwned = (not (ReaperOpt =:= nil orelse ReaperOpt =:= [])),
                            WaitMs = case (Tmo > 0) of
                                true -> Tmo;
                                false -> 15000
                            end,
                            Wpid = spawn(fun() -> al_apply(fun() -> erlang:monitor(process, Me),
    tls_stream_writer_loop(TlsConn, Me, ReaperOwned) end, nil) end),
                            _Reg = case al_truthy(ReaperOwned) of
                                true -> (ReaperOpt ! ['track-writer', Wpid]);
                                false -> nil
                            end,
                            _M = erlang:monitor(process, Wpid),
                            _Taken = (Me ! {tlsstreamtaken, Wpid}),
                            _S = (Wpid ! {tlsstreamwrite, Me, Wire}),
                            Ok = receive
                                {tlsstreamwriteres, From, Wok} when (From =:= Wpid) -> case al_truthy(Wok) of
                                    true -> true;
                                    false ->
                                        (Wpid ! {tlsstreamcancel}),
                                        nil
                                end;
                                [down, P, _] when (P =:= Wpid) -> tls_writer_gone(Me, Wpid)
                            after WaitMs ->
                                (Wpid ! {tlsstreamcancel}),
                                nil
                            end,
                            hrec(#{':fd' => Fd, ':keep-alive' => KaEff, ':timeout-ms' => Tmo, ':ok' => Ok, ':no-body' => NoBody, ':raw' => Raw, ':tls-writer' => Wpid, ':tls-starter' => Me})
                    end
            end;
        false ->
            Nw = acr_net:acr_tcp_write_opt(Fd, Wire, Tmo),
            Ok_1 = ((not (Nw =:= nil orelse Nw =:= [])) andalso (Nw =:= al_len(Wire))),
            hrec(#{':fd' => Fd, ':keep-alive' => KaEff, ':timeout-ms' => Tmo, ':ok' => Ok_1, ':no-body' => NoBody, ':raw' => Raw})
    end.

%% Writes one HTTP/1.1 chunked transfer-encoding frame (raw bytes for an HTTP/1.0 :raw stream) to stream
%% handle st (HTTP or HTTPS), returning t on success.
% !caps: (!io !actors)
% -spec acr_http_stream_chunk(#{atom() => V}, string()) -> boolean().
acr_http_stream_chunk(St0, Data) ->
    St = case (0 =:= 1) of
        true -> stream;
        false -> St0
    end,
    case (not al_truthy(maps:get(':ok', St, nil))) of
        true -> nil;
        false ->
            N = al_len(Data),
            case (al_truthy(maps:get(':no-body', St, nil)) orelse (N =:= 0)) of
                true -> true;
                false ->
                    Tmo = maps:get(':timeout-ms', St, nil),
                    Frame = case al_truthy(maps:get(':raw', St, nil)) of
                        true -> Data;
                        false -> (int_to_hex(N) ++ "\r\n" ++ Data ++ "\r\n")
                    end,
                    case maps:is_key(':tls-writer', St) of
                        true ->
                            Me = self(),
                            Wpid = maps:get(':tls-writer', St, nil),
                            Own = (maps:is_key(':tls-starter', St) andalso (Me =:= maps:get(':tls-starter', St, nil))),
                            WaitMs = case (Tmo > 0) of
                                true -> Tmo;
                                false -> 15000
                            end,
                            case al_truthy(Own) of
                                true ->
                                    (Wpid ! {tlsstreamwrite, Me, Frame}),
                                    receive
                                        {tlsstreamwriteres, From, Wok} when (From =:= Wpid) -> case al_truthy(Wok) of
                                            true -> true;
                                            false ->
                                                (Wpid ! {tlsstreamcancel}),
                                                nil
                                        end;
                                        [down, P, _] when (P =:= Wpid) -> tls_writer_gone(Me, Wpid);
                                        {tlsstreamgone, W} when (W =:= Wpid) -> tls_writer_gone(Me, Wpid)
                                    after WaitMs ->
                                        (Wpid ! {tlsstreamcancel}),
                                        nil
                                    end;
                                false ->
                                    Proxy = spawn(fun() -> al_apply(fun() -> tls_stream_proxy_write(Wpid, Me, WaitMs) end, nil) end),
                                    _M = erlang:monitor(process, Proxy),
                                    (Wpid ! {tlsstreamwrite, Proxy, Frame}),
                                    receive
                                        {tlsstreamproxywrite, From_1, Wok_1} when (From_1 =:= Proxy) -> tls_proxy_reap(Proxy),
                                        Wok_1;
                                        [down, P_1, _] when (P_1 =:= Proxy) -> nil
                                    end
                            end;
                        false ->
                            Fd = maps:get(':fd', St, nil),
                            Nw = acr_net:acr_tcp_write_opt(Fd, Frame, Tmo),
                            ((not (Nw =:= nil orelse Nw =:= [])) andalso (Nw =:= al_len(Frame)))
                    end
            end
    end.

%% Finish a chunked stream (no terminator on header-only or HTTP/1.0 :raw responses, whose close ends the
%% body) and hand back any TLS state. Returns a streamed completion marker map so handlers can return it directly.
% !caps: (!io !actors)
% -spec acr_http_stream_end(#{atom() => U}) -> #{atom() => V}.
acr_http_stream_end(St0) ->
    St = case (0 =:= 1) of
        true -> stream;
        false -> St0
    end,
    case maps:is_key(':tls-writer', St) of
        true -> Me = self(),
        Wpid = maps:get(':tls-writer', St, nil),
        Own = (maps:is_key(':tls-starter', St) andalso (Me =:= maps:get(':tls-starter', St, nil))),
        Tmo = maps:get(':timeout-ms', St, nil),
        case (al_truthy(Own) andalso (not al_truthy(maps:get(':ok', St, nil)))) of
            true -> (Wpid ! {tlsstreamcancel}),
            tls_writer_reap(Wpid),
            hrec(#{':streamed' => true, ':keep-alive' => nil, ':ok' => nil, ':tls-conn' => nil});
            false -> case al_truthy(Own) of
                true -> WaitMs = case (Tmo > 0) of
                    true -> Tmo;
                    false -> 15000
                end,
                (Wpid ! {tlsstreamfinish, Me, case (al_truthy(maps:get(':no-body', St, nil)) orelse al_truthy(maps:get(':raw', St, nil))) of
    true -> "";
    false -> "0\r\n\r\n"
end}),
                receive
                    {tlsstreamfinishres, From, Ok, FinalConn} when (From =:= Wpid) -> case (not (FinalConn =:= nil orelse FinalConn =:= [])) of
                        true -> (Wpid ! {tlsstreamfinishack});
                        false -> nil
                    end,
                    tls_writer_reap(Wpid),
                    hrec(#{':streamed' => true, ':keep-alive' => case al_truthy(Ok) of true -> maps:get(':keep-alive', St, nil); false -> nil end, ':ok' => Ok, ':tls-conn' => FinalConn, ':tls-reaped' => true});
                    [down, P, _] when (P =:= Wpid) -> hrec(#{':streamed' => true, ':keep-alive' => nil, ':ok' => nil, ':tls-conn' => nil});
                    {tlsstreamgone, W} when (W =:= Wpid) -> hrec(#{':streamed' => true, ':keep-alive' => nil, ':ok' => nil, ':tls-conn' => nil})
                after WaitMs ->
                    (Wpid ! {tlsstreamcancel}),
                    tls_writer_reap(Wpid),
                    hrec(#{':streamed' => true, ':keep-alive' => nil, ':ok' => nil, ':tls-conn' => nil})
                end;
                false -> case (not al_truthy(maps:get(':ok', St, nil))) of
                    true -> Proxy = spawn(fun() -> al_apply(fun() -> tls_stream_proxy_finish(Wpid, Me, 0, true) end, nil) end),
                    _M = erlang:monitor(process, Proxy),
                    receive
                        {tlsstreamproxyfinish, From_1, _Ok, _Fc} when (From_1 =:= Proxy) -> tls_proxy_reap(Proxy),
                        hrec(#{':streamed' => true, ':keep-alive' => nil, ':ok' => nil, ':tls-conn' => nil});
                        [down, P_1, _] when (P_1 =:= Proxy) -> hrec(#{':streamed' => true, ':keep-alive' => nil, ':ok' => nil, ':tls-conn' => nil})
                    end;
                    false -> WaitMs_1 = case (Tmo > 0) of
                        true -> Tmo;
                        false -> 15000
                    end,
                    Proxy_1 = spawn(fun() -> al_apply(fun() -> tls_stream_proxy_finish(Wpid, Me, WaitMs_1, nil) end, nil) end),
                    _M_1 = erlang:monitor(process, Proxy_1),
                    (Wpid ! {tlsstreamfinish, Proxy_1, case (al_truthy(maps:get(':no-body', St, nil)) orelse al_truthy(maps:get(':raw', St, nil))) of
    true -> "";
    false -> "0\r\n\r\n"
end}),
                    receive
                        {tlsstreamproxyfinish, From_2, Ok_1, FinalConn_1} when (From_2 =:= Proxy_1) -> tls_proxy_reap(Proxy_1),
                        hrec(#{':streamed' => true, ':keep-alive' => case al_truthy(Ok_1) of true -> maps:get(':keep-alive', St, nil); false -> nil end, ':ok' => Ok_1, ':tls-conn' => FinalConn_1, ':tls-reaped' => nil});
                        [down, P_2, _] when (P_2 =:= Proxy_1) -> hrec(#{':streamed' => true, ':keep-alive' => nil, ':ok' => nil, ':tls-conn' => nil})
                    end
                end
            end
        end;
        false -> case (not al_truthy(maps:get(':ok', St, nil))) of
            true -> hrec(#{':streamed' => true, ':keep-alive' => nil, ':ok' => nil});
            false -> case (al_truthy(maps:get(':no-body', St, nil)) orelse al_truthy(maps:get(':raw', St, nil))) of
                true -> hrec(#{':streamed' => true, ':keep-alive' => maps:get(':keep-alive', St, nil), ':ok' => true});
                false -> Fd = maps:get(':fd', St, nil),
                Tmo_1 = maps:get(':timeout-ms', St, nil),
                Nw = acr_net:acr_tcp_write_opt(Fd, "0\r\n\r\n", Tmo_1),
                Ok_2 = ((not (Nw =:= nil orelse Nw =:= [])) andalso (Nw =:= 5)),
                hrec(#{':streamed' => true, ':keep-alive' => case al_truthy(Ok_2) of true -> maps:get(':keep-alive', St, nil); false -> nil end, ':ok' => Ok_2})
            end
        end
    end.

%% Drops Content-Length, Transfer-Encoding and every Connection header variant from handler headers
%% hdrs, so a send-file response emits one canonical Connection value across plain TCP and HTTPS.
% local
% -spec strip_framing_loop(#{K => U}, list(K)) -> #{K => U}.
strip_framing_loop(Hdrs, Keys) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Hdrs;
        false ->
            K0 = al_car(Keys),
            Name = trim_ows(al_str(K0)),
            N = al_len(Name),
            Drop = case case (N =:= 14) of true -> eq_ci_slice_p(Name, 0, 14, "content-length"); false -> nil end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case case (N =:= 17) of true -> eq_ci_slice_p(Name, 0, 17, "transfer-encoding"); false -> nil end of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (N =:= 10) of true -> eq_ci_slice_p(Name, 0, 10, "connection"); false -> nil end
                    end
            end,
            strip_framing_loop(
                case al_truthy(Drop) of
                    true -> maps:remove(K0, Hdrs);
                    false -> Hdrs
                end,
                al_cdr(Keys)
            )
    end.

%% Copy headers into a canonical (map str str) so HTTPS fallback can attach canonical framing headers.
% local
% -spec copy_str_headers(#{K => U}, list(K), #{string() => string()}) -> #{string() => string()}.
copy_str_headers(Hdrs, Keys, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K0 = al_car(Keys),
            copy_str_headers(Hdrs, al_cdr(Keys), al_put(Acc, al_str(K0), al_str(maps:get(K0, Hdrs, nil))))
    end.

%% Serves regular file path as a complete response from inside a handler. Handler Content-Length,
%% Transfer-Encoding and Connection entries are normalized (one canonical Connection: close is emitted
%% if closing), on both transports. Over plain TCP (including HEAD/304) the runtime reopens path
%% non-blocking and validates regular-file mode & size before writing headers + zero-copy body; over
%% HTTPS the fallback catches open/read failures cleanly as 404. A missing, unreadable, or non-regular
%% path (directory, FIFO, socket, device) yields a 404 map; a size beyond the fixnum range yields 500.
% !caps: (!io !actors !fs-ro !try)
% -spec acr_http_send_file(#{atom() => V}, integer(), #{K => U} | nil, string()) -> #{atom() => V}.
acr_http_send_file(Req, Status, Headers, Path) ->
    Rq = case (0 =:= 1) of
        true -> req;
        false -> Req
    end,
    St = sys_stat(Path),
    Hdrs0 = case is_map(Headers) of
        true -> Headers;
        false -> #{}
    end,
    Closes = headers_closes_conn_p(Hdrs0),
    Hdrs = strip_framing_loop(Hdrs0, maps:keys(Hdrs0)),
    case ((St =:= nil orelse St =:= []) orelse (not ((al_nth(2, St) band 61440) =:= 32768))) of
        true -> acr_http_text(404, "Not Found");
        false -> case (al_car(St) > 1152921504606846975) of
            true -> acr_http_text(500, "Internal Server Error");
            false -> case (maps:is_key(':tls-conn', Rq) orelse (not maps:is_key(':fd', Rq))) of
                true -> Rd = al_try(fun() -> read_file(Path) end),
                HdrsTls = copy_str_headers(
                    Hdrs,
                    maps:keys(Hdrs),
                    case al_truthy(Closes) of
                        true -> #{"connection" => "close"};
                        false -> #{}
                    end
                ),
                case ((is_tuple(Rd) andalso element(1, Rd) =:= al_vec) andalso
                    (al_at(Rd, 0) =:= ok) andalso
                    is_list(al_at(Rd, 1))) of
                    true -> acr_http_response(Status, HdrsTls, al_at(Rd, 1));
                    false -> acr_http_text(404, "Not Found")
                end;
                false -> Size = al_car(St),
                Fd = maps:get(':fd', Rq, nil),
                Bodyless = case status_no_body_p(Status) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (maps:get(':method', Rq, nil) =:= "HEAD")
                end,
                Ka = case (maps:is_key(':keep-alive', Rq) andalso (not al_truthy(status_interim_p(Status)))) of
                    true -> maps:get(':keep-alive', Rq, nil);
                    false -> nil
                end,
                Tmo = case maps:is_key(':write-timeout-ms', Rq) of
                    true -> maps:get(':write-timeout-ms', Rq, nil);
                    false -> 15000
                end,
                KaEff = case al_truthy(Ka) of true -> (not al_truthy(Closes)); false -> nil end,
                Ft = format_headers_tracked(
                    Hdrs,
                    maps:keys(Hdrs),
                    [format_status_line(Status)],
                    nil,
                    nil,
                    nil,
                    nil,
                    true,
                    true
                ),
                H1 = al_at(Ft, 0),
                H2 = case al_truthy(status_no_body_p(Status)) of
                    true -> H1;
                    false -> al_cons(("content-length: " ++ al_str(Size) ++ "\r\n"), H1)
                end,
                H3 = al_cons(case al_truthy(KaEff) of
    true -> "connection: keep-alive\r\n";
    false -> "connection: close\r\n"
end, H2),
                Wire = bytes_concat(lists:reverse(al_cons("\r\n", H3))),
                BodyCnt = case al_truthy(Bodyless) of
                    true -> 0;
                    false -> Size
                end,
                case ((BodyCnt + al_len(Wire)) > 1152921504606846975) of
                    true -> acr_http_text(500, "Internal Server Error");
                    false ->
                        Nw = acr_net:acr_net_sendfile_status(Fd, Wire, Path, 0, BodyCnt, Tmo),
                        case ((not (Nw =:= nil orelse Nw =:= [])) andalso (Nw < 0)) of
                            true -> acr_http_text(404, "Not Found");
                            false ->
                                Ok = ((not (Nw =:= nil orelse Nw =:= [])) andalso (Nw =:= al_wrap((al_len(Wire) + BodyCnt)))),
                                hrec(#{':streamed' => true, ':keep-alive' => case al_truthy(Ok) of true -> KaEff; false -> nil end, ':ok' => Ok})
                        end
                end
            end
        end
    end.

%% Checks whether route method matches request method ("*" matches any method).
% local
% -spec route_method_ok_p(string(), string()) -> boolean().
route_method_ok_p(RouteMethod, ReqMethod) ->
    ((RouteMethod =:= "*") orelse (RouteMethod =:= ReqMethod)).

make_route(Method, Path, Prefix, Handler) -> #route{method = Method, path = Path, prefix = Prefix, handler = Handler}.
route_p(X) -> is_record(X, route).
route_method(#route{method = Val}) -> Val.
route_with_method(Rec, Val) -> Rec#route{method = Val}.
route_path(#route{path = Val}) -> Val.
route_with_path(Rec, Val) -> Rec#route{path = Val}.
route_prefix(#route{prefix = Val}) -> Val.
route_with_prefix(Rec, Val) -> Rec#route{prefix = Val}.
route_handler(#route{handler = Val}) -> Val.
route_with_handler(Rec, Val) -> Rec#route{handler = Val}.

%% Builds an exact-path route for acr-http-router-typed ("*" as the method matches every method).
% !caps: !e
% -spec acr_http_route(string(), string(), fun((#{atom() => V}) -> #{atom() => W})) -> route(V, W).
acr_http_route(Method, Path, Handler) ->
    make_route(Method, Path, nil, Handler).

%% Builds a prefix route matching every request path that starts with path.
% !caps: !e
% -spec acr_http_route_prefix(string(), string(), fun((#{atom() => V}) -> #{atom() => W})) -> route(V, W).
acr_http_route_prefix(Method, Path, Handler) ->
    make_route(Method, Path, true, Handler).

%% Index exact routes once, retaining the first declaration for each method/path pair.
%% Two map levels avoid allocating a composite string at dispatch or conflating keys with spaces.
% local
% !caps: !e
% -spec index_routes(list(route(V, W)), integer(), exactroutes(), list(integer())) -> {exactroutes(), list(integer())}.
index_routes(Routes, Rank, Exact, Dynamic) ->
    case (Routes =:= nil orelse Routes =:= []) of
        true -> al_cons(Exact, lists:reverse(Dynamic));
        false ->
            R = al_car(Routes),
            Method = route_method(R),
            Path = route_path(R),
            case (al_truthy(route_prefix(R)) orelse (Method =:= "*")) of
                true -> index_routes(al_cdr(Routes), al_wrap((Rank + 1)), Exact, al_cons(Rank, Dynamic));
                false ->
                    Old = maps:get(Method, Exact, nil),
                    Paths = case (Old =:= nil orelse Old =:= []) of
                        true -> #{};
                        false -> Old
                    end,
                    index_routes(
                        al_cdr(Routes),
                        al_wrap((Rank + 1)),
                        case maps:is_key(Path, Paths) of
                            true -> Exact;
                            false -> al_put(Exact, Method, al_put(Paths, Path, Rank))
                        end,
                        Dynamic
                    )
            end
    end.

%% Only prefix or wildcard routes declared before an exact match can override it.
% local
% !caps: (!io !actors !e)
% -spec route_dispatch_loop(list(route(V, W)), list(integer()), #{atom() => V}, string(), string(), integer() | nil) -> #{atom() => W}.
route_dispatch_loop(Routes, Dynamic, Req, Method, Path, Exact) ->
    case ((Dynamic =:= nil orelse Dynamic =:= []) orelse
        ((not (Exact =:= nil orelse Exact =:= [])) andalso (al_car(Dynamic) >= Exact))) of
        true ->
            case (Exact =:= nil orelse Exact =:= []) of
                true -> acr_http_text(404, "Not Found");
                false -> (route_handler(al_at(Routes, Exact)))(Req)
            end;
        false ->
            R = al_at(Routes, al_car(Dynamic)),
            case (al_truthy(route_method_ok_p(route_method(R), Method)) andalso
                al_truthy(case al_truthy(route_prefix(R)) of
                    true -> starts_with_p(Path, route_path(R));
                    false -> (Path =:= route_path(R))
                end)) of
                true -> (route_handler(R))(Req);
                false -> route_dispatch_loop(Routes, al_cdr(Dynamic), Req, Method, Path, Exact)
            end
    end.

%% Builds a typed handler with constant-time exact lookup and declaration-order fallback.
% !caps: (!io !actors !e)
% -spec acr_http_router_typed(list(route(V, W))) -> fun((#{atom() => V}) -> #{atom() => W}).
acr_http_router_typed(Routes) ->
    case ((not (Routes =:= nil orelse Routes =:= [])) andalso
        al_null(al_cdr(Routes)) andalso
        (not al_truthy(route_prefix(al_car(Routes))))) of
        true ->
            R = al_car(Routes),
            Method = route_method(R),
            Path = route_path(R),
            Action = route_handler(R),
            AnyMethod = (Method =:= "*"),
            fun(Req) -> Rq = case (0 =:= 1) of
                    true -> req;
                    false -> Req
                end,
                case ((al_truthy(AnyMethod) orelse (Method =:= maps:get(':method', Rq, nil))) andalso
                    (Path =:= maps:get(':path', Rq, nil))) of
                    true -> Action(Req);
                    false -> acr_http_text(404, "Not Found")
                end end;
        false ->
            Table = index_routes(Routes, 0, #{}, nil),
            Exact = al_car(Table),
            Dynamic = al_cdr(Table),
            Entries = al_apply(vec, Routes),
            fun(Req_1) -> Rq_1 = case (0 =:= 1) of
                    true -> req;
                    false -> Req_1
                end,
                Method_1 = maps:get(':method', Rq_1, nil),
                Path_1 = maps:get(':path', Rq_1, nil),
                ByPath = maps:get(Method_1, Exact, nil),
                Hit = case (ByPath =:= nil orelse ByPath =:= []) of
                    true -> nil;
                    false -> maps:get(Path_1, ByPath, nil)
                end,
                route_dispatch_loop(Entries, Dynamic, Req_1, Method_1, Path_1, Hit) end
    end.

%% Keeps a legacy route's method/path typed: a non-string field can never match a request.
% local
% -spec route_field_str(A) -> string().
route_field_str(Field0) ->
    Field = case (0 =:= 1) of
        true -> field;
        false -> Field0
    end,
    case is_list(Field) of
        true -> Field;
        false -> ""
    end.

%% Converts one legacy (method path handler) or ('prefix method path handler) list into a Route,
%% normalizing a trailing-star pattern to a prefix match; nil for a malformed entry.
% local
% !caps: !dyn
% -spec legacy_route(R) -> legacyroute(V, W) | nil.
legacy_route(Route0) ->
    Route = case (0 =:= 1) of
        true -> route;
        false -> Route0
    end,
    case (not (is_list(Route) andalso Route =/= [])) of
        true -> nil;
        false -> case (al_car(Route) =:= prefix) of
            true -> make_route(
                route_field_str(al_nth(1, Route)),
                route_field_str(al_nth(2, Route)),
                true,
                al_nth(3, Route)
            );
            false -> Pattern = route_field_str(al_nth(1, Route)),
            N = al_len(Pattern),
            case ((N > 0) andalso (al_at(Pattern, al_wrap((N - 1))) =:= 42)) of
                true ->
                    make_route(
                        route_field_str(al_nth(0, Route)),
                        al_sub(Pattern, 0, al_wrap((N - 1))),
                        true,
                        al_nth(2, Route)
                    );
                false -> make_route(route_field_str(al_nth(0, Route)), Pattern, nil, al_nth(2, Route))
            end
        end
    end.

%% Builds the typed route table of a legacy route list, preserving declaration order and
%% skipping malformed entries exactly as the untyped dispatcher used to skip them.
% local
% !caps: !dyn
% -spec legacy_routes(list(R), list(legacyroute(V, W))) -> list(legacyroute(V, W)).
legacy_routes(Routes, Acc) ->
    case (Routes =:= nil orelse Routes =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Rt = legacy_route(al_car(Routes)),
            legacy_routes(
                al_cdr(Routes),
                case (Rt =:= nil orelse Rt =:= []) of
                    true -> Acc;
                    false -> al_cons(Rt, Acc)
                end
            )
    end.

%% Builds an HTTP request handler closure dispatching exact and prefix routes with 404 fallback.
%% Legacy route lists carry untyped handlers, so their effects stay dynamic; acr-http-router-typed
%% takes the same tables statically.
% !caps: (!io !actors !dyn)
% -spec acr_http_router(list(R)) -> fun((#{atom() => V}) -> #{atom() => W}).
acr_http_router(Routes) ->
    acr_http_router_typed(legacy_routes(Routes, nil)).

%% Reports a framing failure without retaining the rejected input.
% local
% -spec tcp_req_error(atom(), string()) -> tcpreq(V).
tcp_req_error(Tag, Detail) ->
    al_vec([Tag, Detail, nil, "", 0, nil]).

%% Resolves framing before reading a request body. An empty field still counts as present.
% local
% !caps: !io
% -spec read_tcp_request_body(integer(), string(), string() | nil, string() | nil, integer(), integer()) -> rdres().
read_tcp_request_body(Fd, Rest, Te, Cl, MaxBody, TimeoutMs) ->
    case ((not (Te =:= nil orelse Te =:= [])) andalso (not (Cl =:= nil orelse Cl =:= []))) of
        true -> al_vec(['bad-request', "conflicting transfer-encoding and content-length", ""]);
        false -> case (not (Te =:= nil orelse Te =:= [])) of
            true -> case (ascii_lower(trim_ows(Te)) =:= "chunked") of
                true -> read_chunked_loop(Fd, Rest, MaxBody, TimeoutMs, 0, nil);
                false -> al_vec(['bad-request', "unsupported transfer-encoding", ""])
            end;
            false -> case (not (Cl =:= nil orelse Cl =:= [])) of
                true -> Size = parse_nonneg_int(Cl),
                case (Size < 0) of
                    true -> al_vec(['bad-request', "invalid content-length", ""]);
                    false -> case (Size > MaxBody) of
                        true -> al_vec(['body-too-large', "body too large", ""]);
                        false -> read_exact_body(Fd, Rest, Size, TimeoutMs)
                    end
                end;
                false -> al_vec([ok, "", Rest])
            end
        end
    end.

%% Validates a delimited head and copies the unread suffix only for a framed body.
% local
% !caps: !io
% -spec parse_tcp_request(integer(), string(), integer(), integer(), integer(), #{atom() => integer()}) -> tcpreq(V).
parse_tcp_request(Fd, Raw, Base, End, RdTmo, Cfg) ->
    RlineEnd = string_find(Raw, "\r\n", Base),
    Rl = parse_request_line_range(Raw, Base, RlineEnd),
    Headers = case (al_at(Rl, 0) =:= ok) of
        true -> parse_headers_loop(Raw, al_wrap((RlineEnd + 2)), End, #{}, #{}, 0, true);
        false -> nil
    end,
    case (not (al_at(Rl, 0) =:= ok)) of
        true -> tcp_req_error('bad-request', al_at(Rl, 1));
        false -> case (Headers =:= nil orelse Headers =:= []) of
            true -> tcp_req_error('bad-request', "invalid header field");
            false -> case (not al_truthy(request_host_ok_p(al_at(Rl, 4), al_at(Rl, 1), al_at(Rl, 2), Headers))) of
                true -> tcp_req_error('bad-request', "missing or invalid Host");
                false -> Method = al_at(Rl, 1),
                Version = al_at(Rl, 4),
                Te = maps:get("transfer-encoding", Headers, nil),
                HasTe = (not (Te =:= nil orelse Te =:= [])),
                Ka = case (al_truthy(HasTe) andalso (Version =:= "HTTP/1.0")) of
                    true -> nil;
                    false -> should_keep_alive_p(Version, Headers)
                end,
                Cl = maps:get("content-length", Headers, nil),
                Framed = case HasTe of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (not (Cl =:= nil orelse Cl =:= []))
                end,
                Next = al_wrap((End + 4)),
                Br = case al_truthy(Framed) of
                    true ->
                        read_tcp_request_body(
                            Fd,
                            after_header(Raw, End),
                            Te,
                            Cl,
                            maps:get(':max-body-bytes', Cfg, nil),
                            RdTmo
                        );
                    false -> nil
                end,
                case ((not (Br =:= nil orelse Br =:= [])) andalso (not (al_at(Br, 0) =:= ok))) of
                    true ->
                        tcp_req_error(
                            case (al_at(Br, 0) =:= 'body-too-large') of
                                true -> 'body-too-large';
                                false -> 'bad-request'
                            end,
                            al_at(Br, 1)
                        );
                    false ->
                        al_vec([
                            ok,
                            "",
                            hrec(
                                #{':method' => Method, ':path' => al_at(Rl, 2), ':query' => al_at(Rl, 3), ':version' => Version, ':headers' => Headers, ':body' => case (Br =:= nil orelse Br =:= []) of
                                    true -> "";
                                    false -> al_at(Br, 1)
                                end, ':fd' => Fd, ':keep-alive' => Ka, ':write-timeout-ms' => maps:get(':write-timeout-ms', Cfg, nil)}
                            ),
                            case (Br =:= nil orelse Br =:= []) of
                                true -> Raw;
                                false -> al_at(Br, 2)
                            end,
                            case (Br =:= nil orelse Br =:= []) of
                                true -> Next;
                                false -> 0
                            end,
                            case (not al_truthy(Framed)) of
                                true ->
                                    case al_truthy(Ka) of
                                        true ->
                                            ((Base =:= 0) andalso
                                                (Next =< 256) andalso
                                                (Next =:= al_len(Raw)) andalso
                                                (Version =:= "HTTP/1.1") andalso
                                                ((Method =:= "GET") orelse (Method =:= "HEAD")));
                                        false -> nil
                                    end;
                                false -> nil
                            end
                        ])
                end
            end
        end
    end.

%% Delimits the current request and dispatches it to the strict parser without copying the head.
% local
% !caps: !io
% -spec read_http_request(integer(), string(), integer(), #{atom() => integer()}) -> tcpreq(V).
read_http_request(Fd, Buf, Start, Cfg) ->
    RdTmo = maps:get(':read-timeout-ms', Cfg, nil),
    Hr = read_header_range(Fd, Buf, Start, maps:get(':max-header-bytes', Cfg, nil), RdTmo, Start),
    case (al_at(Hr, 0) =:= ok) of
        true -> parse_tcp_request(Fd, al_at(Hr, 1), al_at(Hr, 3), al_at(Hr, 2), RdTmo, Cfg);
        false -> tcp_req_error(al_at(Hr, 0), al_at(Hr, 1))
    end.

%% Invokes the handler on every request, including cache hits, and reports whether to read again.
% local
% !caps: (!io !actors !e)
% -spec serve_tcp_request(integer(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => V}, boolean(), boolean(), integer()) -> boolean().
serve_tcp_request(Fd, Handler, Req, Ka, HeadP, WrTmo) ->
    serve_response(
        Fd,
        case (0 =:= 1) of
            true -> resp;
            false -> Handler(Req)
        end,
        Ka,
        HeadP,
        WrTmo
    ).

%% Writes one handler response and reports whether to read again.
%% An informational response ends the connection: it cannot be followed by another final response.
% local
% !caps: !io
% -spec serve_response(integer(), #{atom() => W}, boolean(), boolean(), integer()) -> boolean().
serve_response(Fd, Resp0, Ka, HeadP, WrTmo) ->
    Resp = case (0 =:= 1) of
        true -> resp;
        false -> Resp0
    end,
    case (not is_map(Resp)) of
        true -> write_http_response(Fd, acr_http_text(500, "Invalid Handler Response"), nil, WrTmo, nil),
        nil;
        false -> case al_truthy(maps:get(':streamed', Resp, nil)) of
            true -> case (al_truthy(Ka) andalso al_truthy(maps:get(':keep-alive', Resp, nil))) of
                true -> true;
                false -> nil
            end;
            false -> Status = maps:get(':status', Resp, nil),
            Line = case (Status =:= 200) of
                true -> "HTTP/1.1 200 OK\r\n";
                false -> case (Status =:= 404) of
                    true -> "HTTP/1.1 404 Not Found\r\n";
                    false -> nil
                end
            end,
            Hdrs = maps:get(':headers', Resp, nil),
            TypeLine = case ((not (Line =:= nil orelse Line =:= [])) andalso is_map(Hdrs) andalso (al_len(Hdrs) =:= 1)) of
                true -> canonical_content_type_line(maps:get("content-type", Hdrs, nil));
                false -> nil
            end,
            case ((not (TypeLine =:= nil orelse TypeLine =:= [])) andalso
                (not (Line =:= nil orelse Line =:= []))) of
                true ->
                    Body0 = maps:get(':body', Resp, nil),
                    Body = case is_list(Body0) of
                        true -> Body0;
                        false -> ""
                    end,
                    Conn = case al_truthy(Ka) of
                        true -> "connection: keep-alive\r\n\r\n";
                        false -> "connection: close\r\n\r\n"
                    end,
                    Wire = format_simple_response(
                        Line,
                        TypeLine,
                        Conn,
                        case al_truthy(HeadP) of
                            true -> "";
                            false -> Body
                        end,
                        al_len(Body),
                        nil
                    ),
                    case al_truthy(write_http_wire(Fd, Wire, WrTmo)) of true -> Ka; false -> nil end;
                false ->
                    Keep = case al_truthy(Ka) of
                        true ->
                            ((not al_truthy(status_interim_p(Status))) andalso (not al_truthy(resp_closes_conn_p(Resp))));
                        false -> nil
                    end,
                    case al_truthy(write_http_response(Fd, Resp, Keep, WrTmo, HeadP)) of
                        true ->
                            Keep;
                        false -> nil
                    end
            end
        end
    end.

%% Placeholder cache that never matches: an empty wire marks it unused.
% local
% -spec empty_wire_cache() -> wirecache().
empty_wire_cache() ->
    al_vec([0, "", "", ""]).

%% Runs the handler for a repeated keep-alive request (every request still reaches it) and writes the response.
%% A response with the identical status, body string and content-type objects as the cached one reuses its wire
%% bytes: strings are immutable, so the framing is byte-identical. Returns the next cache, or nil to stop.
% local
% !caps: (!io !actors !e)
% -spec serve_repeat_request(integer(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => V}, boolean(), integer(), wirecache()) -> wirecache() | nil.
serve_repeat_request(Fd, Handler, Req, HeadP, WrTmo, Cache) ->
    Resp = case (0 =:= 1) of
        true -> resp;
        false -> Handler(Req)
    end,
    case ((not is_map(Resp)) orelse al_truthy(maps:get(':streamed', Resp, nil))) of
        true ->
            case al_truthy(serve_response(Fd, Resp, true, HeadP, WrTmo)) of
                true -> Cache;
                false -> nil
            end;
        false ->
            Status = maps:get(':status', Resp, nil),
            Hdrs = maps:get(':headers', Resp, nil),
            Body0 = maps:get(':body', Resp, nil),
            Ct = case (is_map(Hdrs) andalso (al_len(Hdrs) =:= 1)) of
                true -> maps:get("content-type", Hdrs, nil);
                false -> nil
            end,
            case ((al_len(al_at(Cache, 3)) > 0) andalso
                (Status =:= al_at(Cache, 0)) andalso
                (Body0 =:= al_at(Cache, 1)) andalso
                (Ct =:= al_at(Cache, 2))) of
                true ->
                    case al_truthy(write_http_wire(Fd, al_at(Cache, 3), WrTmo)) of
                        true -> Cache;
                        false -> nil
                    end;
                false ->
                    Line = case (Status =:= 200) of
                        true -> "HTTP/1.1 200 OK\r\n";
                        false -> case (Status =:= 404) of
                            true -> "HTTP/1.1 404 Not Found\r\n";
                            false -> nil
                        end
                    end,
                    TypeLine = case ((not (Line =:= nil orelse Line =:= [])) andalso (not (Ct =:= nil orelse Ct =:= []))) of
                        true -> canonical_content_type_line(Ct);
                        false -> nil
                    end,
                    case ((not (Line =:= nil orelse Line =:= [])) andalso
                        (not (TypeLine =:= nil orelse TypeLine =:= [])) andalso
                        is_list(Body0) andalso
                        is_list(Ct)) of
                        true -> Wire = format_simple_response(
                            Line,
                            TypeLine,
                            "connection: keep-alive\r\n\r\n",
                            case al_truthy(HeadP) of
                                true -> "";
                                false -> Body0
                            end,
                            al_len(Body0),
                            nil
                        ),
                        case al_truthy(write_http_wire(Fd, Wire, WrTmo)) of
                            true ->
                                al_vec([
                                    case (Status =:= 200) of
                                        true -> 200;
                                        false -> 404
                                    end,
                                    Body0,
                                    Ct,
                                    Wire
                                ]);
                            false -> nil
                        end;
                        false -> case al_truthy(serve_response(Fd, Resp, true, HeadP, WrTmo)) of
                            true -> Cache;
                            false -> nil
                        end
                    end
            end
    end.

%% Byte-identical, standalone GET/HEAD heads need no reparsing. On a miss the entire read falls
%% back to the cursor loop, including pipelined requests and partial headers, without discarding bytes.
% local
% !caps: (!io !actors !e)
% -spec conn_serve_repeated(integer(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => integer()}, integer(), string(), #{atom() => V}, boolean(), integer(), integer(), integer(), wirecache()) -> atom().
conn_serve_repeated(Fd, Handler, Cfg, RemReqs, Wire, Req, HeadP, Want, RdTmo, WrTmo, Cache) ->
    Chunk = acr_net:acr_tcp_read_opt(Fd, Want, RdTmo),
    case (Chunk =:= nil orelse Chunk =:= []) of
        true -> timeout;
        false -> case (al_len(Chunk) =:= 0) of
            true -> eof;
            false -> case ((RemReqs > 1) andalso (Chunk =:= Wire)) of
                true -> Next = serve_repeat_request(Fd, Handler, Req, HeadP, WrTmo, Cache),
                case (Next =:= nil orelse Next =:= []) of
                    true -> done;
                    false ->
                        conn_serve_repeated(
                            Fd,
                            Handler,
                            Cfg,
                            al_wrap((RemReqs - 1)),
                            Wire,
                            Req,
                            HeadP,
                            Want,
                            RdTmo,
                            WrTmo,
                            Next
                        )
                end;
                false -> conn_serve_loop(Fd, Chunk, 0, Handler, Cfg, RemReqs)
            end
        end
    end.

%% Serves sequential requests, retaining an unread pipeline suffix via its cursor.
% local
% !caps: (!io !actors !e)
% -spec conn_serve_loop(integer(), string(), integer(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => integer()}, integer()) -> atom().
conn_serve_loop(Fd, Buf, Start, Handler, Cfg, RemReqs) ->
    case (RemReqs =< 0) of
        true -> 'max-requests';
        false ->
            Rr = read_http_request(Fd, Buf, Start, Cfg),
            Req0 = al_at(Rr, 2),
            case ((not (al_at(Rr, 0) =:= ok)) orelse (Req0 =:= nil orelse Req0 =:= [])) of
                true ->
                    Tag = al_at(Rr, 0),
                    WrTmo = maps:get(':write-timeout-ms', Cfg, nil),
                    case (Tag =:= 'too-large') of
                        true -> write_http_response(Fd, acr_http_text(431, "Request Header Fields Too Large"), nil, WrTmo, nil);
                        false -> case (Tag =:= 'body-too-large') of
                            true -> write_http_response(Fd, acr_http_text(413, "Content Too Large"), nil, WrTmo, nil);
                            false -> case (Tag =:= 'bad-request') of
                                true -> write_http_response(Fd, acr_http_text(400, "Bad Request"), nil, WrTmo, nil);
                                false -> nil
                            end
                        end
                    end,
                    Tag;
                false ->
                    Req1 = case (0 =:= 1) of
                        true -> req;
                        false -> Req0
                    end,
                    NextBuf = al_at(Rr, 3),
                    NextStart = al_at(Rr, 4),
                    ReqKa = maps:get(':keep-alive', Req1, nil),
                    Ka = case al_truthy(ReqKa) of true -> (RemReqs > 1); false -> nil end,
                    Req = case (ReqKa =:= Ka) of
                        true -> Req1;
                        false -> al_put(Req1, ':keep-alive', Ka)
                    end,
                    WrTmo_1 = maps:get(':write-timeout-ms', Cfg, nil),
                    HeadP = (maps:get(':method', Req, nil) =:= "HEAD"),
                    case (not al_truthy(serve_tcp_request(Fd, Handler, Req, Ka, HeadP, WrTmo_1))) of
                        true -> done;
                        false -> case al_truthy(al_at(Rr, 5)) of
                            true -> Lim = al_wrap((maps:get(':max-header-bytes', Cfg, nil) + 4)),
                            conn_serve_repeated(
                                Fd,
                                Handler,
                                Cfg,
                                al_wrap((RemReqs - 1)),
                                NextBuf,
                                Req,
                                HeadP,
                                case (Lim < 4096) of
                                    true -> Lim;
                                    false -> 4096
                                end,
                                maps:get(':read-timeout-ms', Cfg, nil),
                                WrTmo_1,
                                empty_wire_cache()
                            );
                            false -> conn_serve_loop(Fd, NextBuf, NextStart, Handler, Cfg, al_wrap((RemReqs - 1)))
                        end
                    end
            end
    end.

%% Per-connection green actor: serves requests, closes fd cleanly, and notifies reaper before exiting.
% local
% !caps: (!io !actors !e)
% -spec conn_actor(integer(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => integer()}, pid()) -> atom().
conn_actor(Fd, Handler, Cfg, Reaper) ->
    conn_serve_loop(Fd, "", 0, Handler, Cfg, maps:get(':max-keep-alive-requests', Cfg, nil)),
    acr_net:acr_tcp_close(Fd),
    (Reaper ! [closed | [self()]]),
    ok.

%% Close every active connection socket (when fd >= 0) and forcefully kill its actor during server shutdown.
% local
% !caps: (!io !actors)
% -spec reaper_kill_all(#{pid() => integer()}, list(pid())) -> boolean().
reaper_kill_all(Active, Pids) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> true;
        false ->
            Cpid = al_car(Pids),
            Cfd = maps:get(Cpid, Active, nil),
            case (Cfd >= 0) of
                true -> acr_net:acr_tcp_close(Cfd);
                false -> nil
            end,
            acr_supervisor:exit_actor(Cpid, kill),
            reaper_kill_all(Active, al_cdr(Pids))
    end.

%% Wait for 'down from every killed plain-HTTP connection actor (or deadline), closing any late accepted sockets.
% local
% !caps: (!io !actors)
% -spec reaper_await_downs(#{pid() => integer()}, integer()) -> boolean().
reaper_await_downs(Active, DeadlineNs) ->
    case (al_len(Active) =:= 0) of
        true -> true;
        false ->
            RemMs = al_div((DeadlineNs - sys_time_ns()), 1000000),
            case (RemMs =< 0) of
                true -> nil;
                false ->
                    Got = receive AlMsg_1 -> AlMsg_1 after RemMs -> nil end,
                    case (Got =:= nil orelse Got =:= []) of
                        true -> nil;
                        false ->
                            Msg = al_cdr(Got),
                            case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= down)) of
                                true -> Cpid = al_nth(1, Msg),
                                reaper_await_downs(
                                    case (is_pid(Cpid) andalso maps:is_key(Cpid, Active)) of
                                        true -> maps:remove(Cpid, Active);
                                        false -> Active
                                    end,
                                    DeadlineNs
                                );
                                false -> case (is_number(Msg) andalso (not is_float(Msg))) of
                                    true -> acr_net:acr_tcp_close(Msg),
                                    reaper_await_downs(Active, DeadlineNs);
                                    false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= accept)) of
                                        true -> acr_net:acr_tcp_close(al_nth(1, Msg)),
                                        reaper_await_downs(Active, DeadlineNs);
                                        false -> reaper_await_downs(Active, DeadlineNs)
                                    end
                                end
                            end
                    end
            end
    end.

%% Ends a reaper drain: in their original order, every request set aside while draining is re-queued, except
%% that a concurrent stop's own drain request is answered at once (this drain has just covered it).
% local
% !caps: !actors
% -spec reaper_drain_finish(list(H)) -> boolean().
reaper_drain_finish(Held) ->
    case (Held =:= nil orelse Held =:= []) of
        true -> true;
        false ->
            Msg = case (0 =:= 1) of
                true -> held;
                false -> al_car(Held)
            end,
            case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= drain)) of
                true -> (al_nth(2, Msg) ! ['reaper-drained', self()]);
                false -> (self() ! Msg)
            end,
            reaper_drain_finish(al_cdr(Held))
    end.

%% Stop-time drain of a plain or HTTPS reaper (acr-http-stop): until pending distinct acceptors have reported
%% 'drained (each after handing over its last accepted fd; acked lists them, so a repeated report never counts
%% twice) or deadline-ns passes, every accepted socket still arriving is closed instead of served, and connection
%% exits and stream writers are tracked as usual. Other requests are set aside for reaper-drain-finish.
%% Returns the updated active map.
% local
% !caps: (!io !actors)
% -spec reaper_drain(#{pid() => integer()}, integer(), list(A), integer(), list(H)) -> #{pid() => integer()}.
reaper_drain(Active, Pending, Acked, DeadlineNs, Held) ->
    RemMs = al_div((DeadlineNs - sys_time_ns()), 1000000),
    case ((Pending =< 0) orelse (RemMs =< 0)) of
        true ->
            reaper_drain_finish(lists:reverse(Held)),
            Active;
        false ->
            Got = receive AlMsg_1 -> AlMsg_1 after RemMs -> nil end,
            case (Got =:= nil orelse Got =:= []) of
                true ->
                    reaper_drain_finish(lists:reverse(Held)),
                    Active;
                false ->
                    Msg = al_cdr(Got),
                    case (is_number(Msg) andalso (not is_float(Msg))) of
                        true -> acr_net:acr_tcp_close(Msg),
                        reaper_drain(Active, Pending, Acked, DeadlineNs, Held);
                        false -> case ((is_list(Msg) andalso Msg =/= []) andalso
                            ((al_car(Msg) =:= accept) orelse (al_car(Msg) =:= 'accept-fd'))) of
                            true -> acr_net:acr_tcp_close(al_nth(1, Msg)),
                            reaper_drain(Active, Pending, Acked, DeadlineNs, Held);
                            false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= drained)) of
                                true -> From = al_nth(1, Msg),
                                case al_truthy(member(From, Acked)) of
                                    true -> reaper_drain(Active, Pending, Acked, DeadlineNs, Held);
                                    false -> reaper_drain(Active, al_wrap((Pending - 1)), al_cons(From, Acked), DeadlineNs, Held)
                                end;
                                false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= closed)) of
                                    true -> Cpid = al_nth(1, Msg),
                                    reaper_drain(
                                        case maps:is_key(Cpid, Active) of
                                            true -> maps:remove(Cpid, Active);
                                            false -> Active
                                        end,
                                        Pending,
                                        Acked,
                                        DeadlineNs,
                                        Held
                                    );
                                    false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= down)) of
                                        true -> Cpid_1 = al_nth(1, Msg),
                                        case maps:is_key(Cpid_1, Active) of
                                            true ->
                                                Cfd = maps:get(Cpid_1, Active, nil),
                                                case ((not (al_nth(2, Msg) =:= normal)) andalso (Cfd >= 0)) of
                                                    true -> acr_net:acr_tcp_close(Cfd);
                                                    false -> nil
                                                end,
                                                reaper_drain(maps:remove(Cpid_1, Active), Pending, Acked, DeadlineNs, Held);
                                            false -> reaper_drain(Active, Pending, Acked, DeadlineNs, Held)
                                        end;
                                        false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= 'track-writer')) of
                                            true -> Wpid = al_nth(1, Msg),
                                            erlang:monitor(process, Wpid),
                                            reaper_drain(al_put(Active, Wpid, -1), Pending, Acked, DeadlineNs, Held);
                                            false -> reaper_drain(Active, Pending, Acked, DeadlineNs, al_cons(Msg, Held))
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Connection spawner & crash-cleanup reaper: spawns unlinked connection actors, monitors them,
%% and immediately closes any client fd whose connection actor crashed before normal cleanup.
% local
% !caps: (!io !actors !e)
% -spec conn_reaper_loop(fun((#{atom() => V}) -> #{atom() => W}), #{atom() => integer()}, pid(), #{pid() => integer()}) -> atom().
conn_reaper_loop(Handler, Cfg, ReaperSelf, Active) ->
    Msg = receive AlMsg_1 -> AlMsg_1 end,
    case (is_number(Msg) andalso (not is_float(Msg))) of
        true -> Cfd = Msg,
        Cpid = spawn(fun() -> al_apply(fun() -> conn_actor(Cfd, Handler, Cfg, ReaperSelf) end, nil) end),
        erlang:monitor(process, Cpid),
        conn_reaper_loop(Handler, Cfg, ReaperSelf, al_put(Active, Cpid, Cfd));
        false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= accept)) of
            true -> Cfd_1 = al_nth(1, Msg),
            Cpid_1 = spawn(fun() -> al_apply(fun() -> conn_actor(Cfd_1, Handler, Cfg, ReaperSelf) end, nil) end),
            erlang:monitor(process, Cpid_1),
            conn_reaper_loop(Handler, Cfg, ReaperSelf, al_put(Active, Cpid_1, Cfd_1));
            false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= closed)) of
                true -> Cpid_2 = al_nth(1, Msg),
                NextActive = case maps:is_key(Cpid_2, Active) of
                    true -> maps:remove(Cpid_2, Active);
                    false -> Active
                end,
                conn_reaper_loop(Handler, Cfg, ReaperSelf, NextActive);
                false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= down)) of
                    true -> Cpid_3 = al_nth(1, Msg),
                    Reason = al_nth(2, Msg),
                    case maps:is_key(Cpid_3, Active) of
                        true ->
                            case (not (Reason =:= normal)) of
                                true -> acr_net:acr_tcp_close(maps:get(Cpid_3, Active, nil));
                                false -> nil
                            end,
                            conn_reaper_loop(Handler, Cfg, ReaperSelf, maps:remove(Cpid_3, Active));
                        false -> conn_reaper_loop(Handler, Cfg, ReaperSelf, Active)
                    end;
                    false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= drain)) of
                        true -> NextActive_1 = reaper_drain(Active, al_nth(1, Msg), nil, (sys_time_ns() + 3000000000), nil),
                        (al_nth(2, Msg) ! ['reaper-drained', ReaperSelf]),
                        conn_reaper_loop(Handler, Cfg, ReaperSelf, NextActive_1);
                        false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= stop)) of
                            true -> reaper_kill_all(Active, maps:keys(Active)),
                            reaper_await_downs(Active, (sys_time_ns() + 2000000000)),
                            (al_nth(1, Msg) ! ['reaper-stopped', ReaperSelf]),
                            stopped;
                            false -> conn_reaper_loop(Handler, Cfg, ReaperSelf, Active)
                        end
                    end
                end
            end
        end
    end.

%% True once listener handle lfd has been closed (acr-http-stop closes every listener before its acceptors drain).
%% A zero-byte read only borrows the handle, never touching the socket: "" while it is open, nil once closed.
% local
% !caps: !io
% -spec listener_closed_p(integer()) -> boolean().
listener_closed_p(Lfd) ->
    al_null(acr_net:acr_tcp_read_opt(Lfd, 0, 0)).

%% A drained acceptor holds no socket and only waits for the supervisor to terminate it.
% local
% !caps: !actors
% -spec acceptor_park() -> atom().
acceptor_park() ->
    _M = receive AlMsg_1 -> AlMsg_1 end,
    acceptor_park().

%% Supervised TCP accept loop forwarding each accepted client fd to the connection reaper. It drains on its own
%% once its listener is closed: every fd it accepted has then been handed over, so it reports (drained self) to
%% the reaper behind its last fd and parks, and the supervisor's stop never kills it while it holds a socket.
% local
% !caps: (!io !actors)
% -spec accept_loop_actor(integer(), pid(), integer()) -> atom().
accept_loop_actor(Lfd, Reaper, PollMs) ->
    Cfd = acr_net:acr_tcp_accept_opt(Lfd, PollMs),
    case (not (Cfd =:= nil orelse Cfd =:= [])) of
        true -> (Reaper ! Cfd),
        accept_loop_actor(Lfd, Reaper, PollMs);
        false -> case al_truthy(listener_closed_p(Lfd)) of
            true -> (Reaper ! [drained | [self()]]),
            acceptor_park();
            false -> accept_loop_actor(Lfd, Reaper, PollMs)
        end
    end.

%% Closes every listener acquired by this server, including partial groups on bind failure.
% local
% !caps: !io
% -spec close_http_listeners(list(integer())) -> boolean().
close_http_listeners(Listeners) ->
    case (Listeners =:= nil orelse Listeners =:= []) of
        true -> true;
        false ->
            acr_net:acr_tcp_close(al_car(Listeners)),
            close_http_listeners(al_cdr(Listeners))
    end.

%% Binds the rest of a reuseport group to the first socket's address and actual port.
% local
% !caps: !io
% -spec bind_http_listeners(integer(), integer(), list(integer())) -> list(integer()).
bind_http_listeners(Port, Remaining, Listeners) ->
    case (Remaining =< 0) of
        true -> lists:reverse(Listeners);
        false ->
            Lp = acr_net:acr_tcp_listen_reuseport_opt(Port),
            case (Lp =:= nil orelse Lp =:= []) of
                true ->
                    close_http_listeners(Listeners),
                    nil;
                false -> bind_http_listeners(Port, al_wrap((Remaining - 1)), al_cons(al_car(Lp), Listeners))
            end
    end.

%% Repeats a shared listener for concurrent accept actors without binding the port again.
% local
% -spec http_shared_listeners(integer(), integer()) -> list(integer()).
http_shared_listeners(Fd, N) ->
    case (N =< 0) of
        true -> nil;
        false -> al_cons(Fd, http_shared_listeners(Fd, al_wrap((N - 1))))
    end.

%% Builds supervisor specs for all listeners so shutdown covers the entire group; each listener child gets a
%% distinct id (http-listener-<i>) because the supervisor rejects duplicate child ids.
%% Each spec carries the listener's accept-actor thunk, so the supervisor starts it statically.
% local
% !caps: (!io !actors !e)
% -spec http_listener_specs(list(integer()), pid(), integer(), integer()) -> list().
http_listener_specs(Listeners, Reaper, PollMs, Idx) ->
    Result_1 = case (Listeners =:= nil orelse Listeners =:= []) of
        true -> nil;
        false ->
            al_cons(acr_supervisor:acr_child_spec(
    al_sym(("http-listener-" ++ al_str(Idx))),
    fun() -> accept_loop_actor(al_car(Listeners), Reaper, PollMs) end
), http_listener_specs(al_cdr(Listeners), Reaper, PollMs, al_wrap((Idx + 1))))
    end,
    al_assert(al_truthy(acr_supervisor:childspec(sym, sym, '!e')), "ensures"),
    Result_1.

%% Acquires all listeners before starting actors, returning nil if any bind fails.
% local
% !caps: (!io !actors !e)
% -spec http_start_impl(integer(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => U} | nil, integer(), boolean()) -> #{atom() => X} | nil.
http_start_impl(Port, Handler, Opts, N, Reuseport) ->
    Lp = case al_truthy(Reuseport) of
        true -> acr_net:acr_tcp_listen_reuseport_opt(Port);
        false -> acr_net:acr_tcp_listen_opt(Port)
    end,
    case (Lp =:= nil orelse Lp =:= []) of
        true -> nil;
        false ->
            Lfd = al_car(Lp),
            BoundPort = al_cdr(Lp),
            Listeners = case al_truthy(Reuseport) of
                true ->
                    bind_http_listeners(
                        case (Port < 0) of
                            true -> al_wrap((0 - BoundPort));
                            false -> BoundPort
                        end,
                        al_wrap((N - 1)),
                        [Lfd]
                    );
                false -> [Lfd]
            end,
            AcceptListeners = case al_truthy(Reuseport) of
                true -> Listeners;
                false -> http_shared_listeners(Lfd, N)
            end,
            case (Listeners =:= nil orelse Listeners =:= []) of
                true -> nil;
                false ->
                    Cfg = #{':read-timeout-ms' => opt_i64(Opts, ':read-timeout-ms', 15000), ':write-timeout-ms' => opt_i64(Opts, ':write-timeout-ms', 15000), ':max-header-bytes' => opt_i64(Opts, ':max-header-bytes', 65536), ':max-body-bytes' => opt_i64(Opts, ':max-body-bytes', 16777216), ':max-keep-alive-requests' => opt_i64(Opts, ':max-keep-alive-requests', 1000)},
                    PollMs = opt_i64(Opts, ':accept-poll-ms', 200),
                    Reaper = spawn(fun() -> al_apply(fun() -> conn_reaper_loop(Handler, Cfg, self(), #{}) end, nil) end),
                    Specs = http_listener_specs(AcceptListeners, Reaper, PollMs, 0),
                    SupPid = acr_supervisor:start_supervisor_typed_opts('one-for-one', Specs, 100, 60),
                    Handle = hrec(#{':lfd' => Lfd, ':listeners' => Listeners, ':port' => BoundPort, ':sup' => SupPid, ':reaper' => Reaper, ':acceptors' => al_len(AcceptListeners)}),
                    receive
                        ['sup-ready', P, _] when (P =:= SupPid) -> Handle
                    after 5000 ->
                        acr_http_stop(Handle),
                        nil
                    end
            end
    end.

%% Starts an exclusive HTTP server with concurrent acceptors sharing one listener by default.
%% :reuseport t explicitly permits kernel port sharing; :acceptors sets the count (1..16).
% !caps: (!io !actors !e)
% -spec acr_http_start(integer(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => U} | nil) -> R.
acr_http_start(Port, Handler, Opts) ->
    N = opt_i64(
        Opts,
        ':acceptors',
        case (Port < 0) of
            true -> 1;
            false -> 4
        end
    ),
    Reuseport = (is_map(Opts) andalso
        maps:is_key(':reuseport', Opts) andalso
        (not al_null(maps:get(':reuseport', Opts, nil)))),
    Srv = case (0 =:= 1) of
        true -> server;
        false ->
            http_start_impl(
                Port,
                Handler,
                Opts,
                case (N < 1) of
                    true -> 1;
                    false ->
                        case (N > 16) of
                            true -> 16;
                            false -> N
                        end
                end,
                Reuseport
            )
    end,
    Srv.

%% Starts a green-actor HTTP/1.1 server on port with default options, returning a server handle map.
% !caps: (!io !actors !e)
% -spec acr_http_listen(integer(), fun((#{atom() => V}) -> #{atom() => W})) -> R.
acr_http_listen(Port, Handler) ->
    acr_http_start(Port, Handler, #{}).

%% Alias for acr-http-listen starting a green-actor HTTP/1.1 server on port with default options.
% !caps: (!io !actors !e)
% -spec acr_http_serve(integer(), fun((#{atom() => V}) -> #{atom() => W})) -> R.
acr_http_serve(Port, Handler) ->
    acr_http_start(Port, Handler, #{}).

%% Returns the bound TCP port number of a running HTTP server handle.
% -spec acr_http_port(#{atom() => V}) -> integer().
acr_http_port(Handle) ->
    H = case (0 =:= 1) of
        true -> handle;
        false -> Handle
    end,
    maps:get(':port', H, nil).

%% Drains the acceptors, then requests supervisor/reaper shutdown, returning t after bounded acknowledgement waits.
%% Every accepted socket reaches the reaper (which closes the late ones) before any acceptor is killed: the reaper
%% learns how many 'drained reports to await before the listeners close, closing them wakes acceptors parked in
%% accept and makes each drain (accept-loop-actor), and the supervisor's kill follows the reaper's acknowledgement.
% !caps: (!io !actors)
% -spec acr_http_stop(#{atom() => V}) -> boolean().
acr_http_stop(Handle0) ->
    Handle = case (0 =:= 1) of
        true -> handle;
        false -> Handle0
    end,
    SupPid = maps:get(':sup', Handle, nil),
    Lfd = maps:get(':lfd', Handle, nil),
    Reaper = maps:get(':reaper', Handle, nil),
    Me = self(),
    (Reaper ! [
    drain,
    case maps:is_key(':acceptors', Handle) of
        true -> maps:get(':acceptors', Handle, nil);
        false -> 1
    end,
    Me
]),
    case maps:is_key(':listeners', Handle) of
        true -> close_http_listeners(maps:get(':listeners', Handle, nil));
        false -> acr_net:acr_tcp_close(Lfd)
    end,
    receive
        ['reaper-drained', P] when (P =:= Reaper) -> true
    after 5000 ->
        nil
    end,
    (SupPid ! [stop, Me]),
    AcceptorsStopped = receive
        ['sup-stopped', P_1] when (P_1 =:= SupPid) -> true
    after 5000 ->
        nil
    end,
    (Reaper ! [stop, Me]),
    ReaperStopped = receive
        ['reaper-stopped', P_2] when (P_2 =:= Reaper) -> true
    after 5000 ->
        nil
    end,
    true.

%% Parses one complete HTTP/1.1 request over TLS 1.3, returning #('ok "" req next-buf conn1)
%% or #(err-tag detail nil "" conn1). Enforces identical strict RFC 9112 validation as plain HTTP.
% local
% !caps: !io
% -spec tls_read_http_request(acr_tls:tlsconnection(), string(), #{atom() => integer()}) -> {atom(), string(), #{atom() => V} | nil, string(), acr_tls:tlsconnection()}.
tls_read_http_request(Conn, Buf, Cfg) ->
    MaxHdr = maps:get(':max-header-bytes', Cfg, nil),
    MaxBody = maps:get(':max-body-bytes', Cfg, nil),
    RdTmo = maps:get(':read-timeout-ms', Cfg, nil),
    WrTmo = maps:get(':write-timeout-ms', Cfg, nil),
    case tls_read_header_block(Conn, Buf, MaxHdr, RdTmo, 0) of
        {tlshdrerr, C1, Tag, Detail} -> al_vec([Tag, Detail, nil, "", C1]);
        {tlshdrok, C1_1, HdrBlock, Rest0} -> Hblen = al_len(HdrBlock),
        FirstCrlf = string_find(HdrBlock, "\r\n", 0),
        RlineEnd = case (FirstCrlf >= 0) of
            true -> FirstCrlf;
            false -> Hblen
        end,
        HdrStart = case (FirstCrlf >= 0) of
            true -> al_wrap((FirstCrlf + 2));
            false -> Hblen
        end,
        Rl = case al_truthy(head_framing_ok_p(HdrBlock)) of
            true -> parse_request_line_range(HdrBlock, 0, RlineEnd);
            false -> al_vec([err, "invalid header framing", "", "", ""])
        end,
        Headers = case (al_at(Rl, 0) =:= ok) of
            true -> parse_headers_loop(HdrBlock, HdrStart, Hblen, #{}, #{}, 0, true);
            false -> nil
        end,
        case (not (al_at(Rl, 0) =:= ok)) of
            true -> al_vec(['bad-request', al_at(Rl, 1), nil, "", C1_1]);
            false -> case (Headers =:= nil orelse Headers =:= []) of
                true -> al_vec(['bad-request', "invalid header field", nil, "", C1_1]);
                false -> case (not al_truthy(request_host_ok_p(al_at(Rl, 4), al_at(Rl, 1), al_at(Rl, 2), Headers))) of
                    true -> al_vec(['bad-request', "missing or invalid Host", nil, "", C1_1]);
                    false -> Method = al_at(Rl, 1),
                    Path = al_at(Rl, 2),
                    Query = al_at(Rl, 3),
                    Version = al_at(Rl, 4),
                    HasTe = maps:is_key("transfer-encoding", Headers),
                    Ka = case (al_truthy(HasTe) andalso (Version =:= "HTTP/1.0")) of
                        true -> nil;
                        false -> should_keep_alive_p(Version, Headers)
                    end,
                    Te = case al_truthy(HasTe) of
                        true -> maps:get("transfer-encoding", Headers, nil);
                        false -> ""
                    end,
                    HasCl = maps:is_key("content-length", Headers),
                    case (al_truthy(HasTe) andalso al_truthy(HasCl)) of
                        true -> al_vec(['bad-request', "conflicting transfer-encoding and content-length", nil, "", C1_1]);
                        false -> case al_truthy(HasTe) of
                            true -> case (not (ascii_lower(trim_ows(Te)) =:= "chunked")) of
                                true -> al_vec(['bad-request', "unsupported transfer-encoding", nil, "", C1_1]);
                                false ->
                                    case tls_read_chunked_loop(C1_1, Rest0, MaxBody, RdTmo, 0, nil) of
                                        {tlsbuftoolarge, C2, Msg} -> al_vec(['body-too-large', Msg, nil, "", C2]);
                                        {tlsbuferr, C2_1, Msg_1} -> al_vec(['bad-request', Msg_1, nil, "", C2_1]);
                                        {tlsbufok, C2_2, Body, Rest1} -> al_vec([
                                            ok,
                                            "",
                                            hrec(#{':method' => Method, ':path' => Path, ':query' => Query, ':version' => Version, ':headers' => Headers, ':body' => Body, ':fd' => -1, ':tls-conn' => C2_2, ':keep-alive' => Ka, ':write-timeout-ms' => WrTmo}),
                                            Rest1,
                                            C2_2
                                        ]);
                                        _ -> nil
                                    end
                            end;
                            false -> case al_truthy(HasCl) of
                                true -> Cl = parse_nonneg_int(maps:get("content-length", Headers, nil)),
                                case (Cl < 0) of
                                    true -> al_vec(['bad-request', "invalid content-length", nil, "", C1_1]);
                                    false -> case (Cl > MaxBody) of
                                        true -> al_vec(['body-too-large', "body too large", nil, "", C1_1]);
                                        false -> case tls_read_exact_body(C1_1, Rest0, Cl, RdTmo) of
                                            {tlsbuftoolarge, C2_3, Msg_2} -> al_vec(['body-too-large', Msg_2, nil, "", C2_3]);
                                            {tlsbuferr, C2_4, Msg_3} -> al_vec(['bad-request', Msg_3, nil, "", C2_4]);
                                            {tlsbufok, C2_5, Body_1, Rest1_1} -> al_vec([
                                                ok,
                                                "",
                                                hrec(#{':method' => Method, ':path' => Path, ':query' => Query, ':version' => Version, ':headers' => Headers, ':body' => Body_1, ':fd' => -1, ':tls-conn' => C2_5, ':keep-alive' => Ka, ':write-timeout-ms' => WrTmo}),
                                                Rest1_1,
                                                C2_5
                                            ]);
                                            _ -> nil
                                        end
                                    end
                                end;
                                false -> al_vec([
                                    ok,
                                    "",
                                    hrec(#{':method' => Method, ':path' => Path, ':query' => Query, ':version' => Version, ':headers' => Headers, ':body' => "", ':fd' => -1, ':tls-conn' => C1_1, ':keep-alive' => Ka, ':write-timeout-ms' => WrTmo}),
                                    Rest0,
                                    C1_1
                                ])
                            end
                        end
                    end
                end
            end
        end;
        _ -> nil
    end.

%% Drain every TlsStreamTaken marker acr-http-stream-start left in this actor's mailbox, returning the
%% most recent stream writer that took over the connection's TLS state (nil when none did). The serve
%% loop's own TLSConnection is stale from that moment on: reusing it would repeat an AES-GCM nonce.
% local
% !caps: !actors
% -spec tls_drain_taken(pid() | nil) -> pid() | nil.
tls_drain_taken(Last) ->
    W = receive
        {tlsstreamtaken, Wpid} -> Wpid
    after 0 ->
        nil
    end,
    case (W =:= nil orelse W =:= []) of
        true -> Last;
        false -> tls_drain_taken(W)
    end.

%% Serves sequential HTTP/1.1 keep-alive requests over one accepted TLS 1.3 connection.
%% Returns the latest usable TLSConnection for authenticated close_notify, or nil if already closed.
% local
% !caps: (!io !actors !e)
% -spec https_conn_serve_loop(acr_tls:tlsconnection(), string(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => integer()}, integer(), pid()) -> acr_tls:tlsconnection() | nil.
https_conn_serve_loop(Conn, Buf, Handler, Cfg, RemReqs, Reaper) ->
    case (RemReqs =< 0) of
        true -> Conn;
        false ->
            Rr = tls_read_http_request(Conn, Buf, Cfg),
            Req0 = al_at(Rr, 2),
            C1 = al_at(Rr, 4),
            case ((not (al_at(Rr, 0) =:= ok)) orelse (Req0 =:= nil orelse Req0 =:= [])) of
                true ->
                    Tag = al_at(Rr, 0),
                    case (Tag =:= 'too-large') of
                        true -> tls_write_http_response(C1, acr_http_text(431, "Request Header Fields Too Large"), nil, nil);
                        false -> case (Tag =:= 'body-too-large') of
                            true -> tls_write_http_response(C1, acr_http_text(413, "Content Too Large"), nil, nil);
                            false -> case (Tag =:= 'bad-request') of
                                true -> tls_write_http_response(C1, acr_http_text(400, "Bad Request"), nil, nil);
                                false -> C1
                            end
                        end
                    end;
                false ->
                    Req1 = case (0 =:= 1) of
                        true -> req;
                        false -> Req0
                    end,
                    NextBuf = al_at(Rr, 3),
                    Ka = case al_truthy(maps:get(':keep-alive', Req1, nil)) of true -> (RemReqs > 1); false -> nil end,
                    Req2 = case (maps:get(':keep-alive', Req1, nil) =:= Ka) of
                        true -> Req1;
                        false -> al_put(Req1, ':keep-alive', Ka)
                    end,
                    Req = al_put(al_put(Req2, ':tls-reaper', Reaper), ':tls-owner', self()),
                    HeadP = (maps:get(':method', Req, nil) =:= "HEAD"),
                    Resp = case (0 =:= 1) of
                        true -> resp;
                        false -> Handler(Req)
                    end,
                    Taken = tls_drain_taken(nil),
                    case (is_map(Resp) andalso al_truthy(maps:get(':streamed', Resp, nil))) of
                        true -> C2 = case maps:is_key(':tls-conn', Resp) of
                            true -> maps:get(':tls-conn', Resp, nil);
                            false -> nil
                        end,
                        case (al_truthy(Ka) andalso
                            al_truthy(maps:get(':keep-alive', Resp, nil)) andalso
                            (not (C2 =:= nil orelse C2 =:= []))) of
                            true -> case ((not (Taken =:= nil orelse Taken =:= [])) andalso
                                (not (maps:is_key(':tls-reaped', Resp) andalso al_truthy(maps:get(':tls-reaped', Resp, nil))))) of
                                true -> tls_writer_reap(Taken);
                                false -> nil
                            end,
                            https_conn_serve_loop(C2, NextBuf, Handler, Cfg, al_wrap((RemReqs - 1)), Reaper);
                            false -> case (not (C2 =:= nil orelse C2 =:= [])) of
                                true -> C2;
                                false -> case (not (Taken =:= nil orelse Taken =:= [])) of
                                    true -> (Taken ! {tlsstreamcancel});
                                    false -> nil
                                end,
                                nil
                            end
                        end;
                        false -> case (not (Taken =:= nil orelse Taken =:= [])) of
                            true -> (Taken ! {tlsstreamcancel}),
                            nil;
                            false -> case is_map(Resp) of
                                true -> Ka2 = case al_truthy(Ka) of
                                    true ->
                                        ((not al_truthy(status_interim_p(maps:get(':status', Resp, nil)))) andalso
                                            (not al_truthy(resp_closes_conn_p(Resp))));
                                    false -> nil
                                end,
                                C2_1 = tls_write_http_response(C1, Resp, Ka2, HeadP),
                                case (C2_1 =:= nil orelse C2_1 =:= []) of
                                    true -> nil;
                                    false -> case al_truthy(Ka2) of
                                        true -> https_conn_serve_loop(C2_1, NextBuf, Handler, Cfg, al_wrap((RemReqs - 1)), Reaper);
                                        false -> C2_1
                                    end
                                end;
                                false -> tls_write_http_response(C1, acr_http_text(500, "Invalid Handler Response"), nil, nil)
                            end
                        end
                    end
            end
    end.

%% Per-connection green actor for HTTPS: runs the TLS 1.3 handshake on the raw socket the reaper
%% already tracks (so one slow or idle client blocks only itself, never the accept loop), then serves
%% keep-alive requests, sends close_notify, and notifies the reaper.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec https_conn_actor(integer(), string(), string(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => integer()}, pid()) -> atom().
https_conn_actor(Cfd, CertDer, PrivSeed, Handler, Cfg, Reaper) ->
    Conn = acr_tls:acr_tls_accept_fd(Cfd, CertDer, PrivSeed, maps:get(':handshake-timeout-ms', Cfg, nil)),
    case (Conn =:= nil orelse Conn =:= []) of
        true ->
            acr_net:acr_tcp_close(Cfd),
            (Reaper ! [closed | [self()]]),
            'bad-handshake';
        false ->
            FinalConn = https_conn_serve_loop(
                Conn,
                "",
                Handler,
                Cfg,
                maps:get(':max-keep-alive-requests', Cfg, nil),
                Reaper
            ),
            case (not (FinalConn =:= nil orelse FinalConn =:= [])) of
                true -> acr_tls:acr_tls_close(FinalConn);
                false -> acr_net:acr_tcp_close(Cfd)
            end,
            (Reaper ! [closed | [self()]]),
            ok
    end.

%% Wait for 'down from every killed HTTPS connection actor (or deadline), closing any late accepted sockets.
% local
% !caps: (!io !actors)
% -spec https_reaper_await_downs(#{pid() => integer()}, integer()) -> boolean().
https_reaper_await_downs(Active, DeadlineNs) ->
    case (al_len(Active) =:= 0) of
        true -> true;
        false ->
            RemMs = al_div((DeadlineNs - sys_time_ns()), 1000000),
            case (RemMs =< 0) of
                true -> nil;
                false ->
                    Got = receive AlMsg_1 -> AlMsg_1 after RemMs -> nil end,
                    case (Got =:= nil orelse Got =:= []) of
                        true -> nil;
                        false ->
                            Msg = al_cdr(Got),
                            case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= down)) of
                                true -> Cpid = al_nth(1, Msg),
                                https_reaper_await_downs(
                                    case (is_pid(Cpid) andalso maps:is_key(Cpid, Active)) of
                                        true -> maps:remove(Cpid, Active);
                                        false -> Active
                                    end,
                                    DeadlineNs
                                );
                                false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= 'accept-fd')) of
                                    true -> acr_net:acr_tcp_close(al_nth(1, Msg)),
                                    https_reaper_await_downs(Active, DeadlineNs);
                                    false -> https_reaper_await_downs(Active, DeadlineNs)
                                end
                            end
                    end
            end
    end.

%% Connection spawner & crash-cleanup reaper for HTTPS connections.
%% Tracks only raw TCP fds (never stale TLSConnection seq state) so crash/stop cleanup cannot reuse an AEAD nonce.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec https_reaper_loop(string(), string(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => integer()}, pid(), #{pid() => integer()}) -> atom().
https_reaper_loop(CertDer, PrivSeed, Handler, Cfg, ReaperSelf, Active) ->
    Msg = receive AlMsg_1 -> AlMsg_1 end,
    case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= 'accept-fd')) of
        true -> Cfd = al_nth(1, Msg),
        Cpid = spawn(fun() -> al_apply(fun() -> https_conn_actor(Cfd, CertDer, PrivSeed, Handler, Cfg, ReaperSelf) end, nil) end),
        erlang:monitor(process, Cpid),
        https_reaper_loop(CertDer, PrivSeed, Handler, Cfg, ReaperSelf, al_put(Active, Cpid, Cfd));
        false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= 'track-writer')) of
            true -> Wpid = al_nth(1, Msg),
            erlang:monitor(process, Wpid),
            https_reaper_loop(CertDer, PrivSeed, Handler, Cfg, ReaperSelf, al_put(Active, Wpid, -1));
            false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= closed)) of
                true -> Cpid_1 = al_nth(1, Msg),
                NextActive = case maps:is_key(Cpid_1, Active) of
                    true -> maps:remove(Cpid_1, Active);
                    false -> Active
                end,
                https_reaper_loop(CertDer, PrivSeed, Handler, Cfg, ReaperSelf, NextActive);
                false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= down)) of
                    true -> Cpid_2 = al_nth(1, Msg),
                    Reason = al_nth(2, Msg),
                    case maps:is_key(Cpid_2, Active) of
                        true ->
                            Cfd_1 = maps:get(Cpid_2, Active, nil),
                            case ((not (Reason =:= normal)) andalso (Cfd_1 >= 0)) of
                                true -> acr_net:acr_tcp_close(Cfd_1);
                                false -> nil
                            end,
                            https_reaper_loop(CertDer, PrivSeed, Handler, Cfg, ReaperSelf, maps:remove(Cpid_2, Active));
                        false -> https_reaper_loop(CertDer, PrivSeed, Handler, Cfg, ReaperSelf, Active)
                    end;
                    false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= drain)) of
                        true -> NextActive_1 = reaper_drain(Active, al_nth(1, Msg), nil, (sys_time_ns() + 3000000000), nil),
                        (al_nth(2, Msg) ! ['reaper-drained', ReaperSelf]),
                        https_reaper_loop(CertDer, PrivSeed, Handler, Cfg, ReaperSelf, NextActive_1);
                        false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= stop)) of
                            true -> reaper_kill_all(Active, maps:keys(Active)),
                            https_reaper_await_downs(Active, (sys_time_ns() + 2000000000)),
                            (al_nth(1, Msg) ! ['reaper-stopped', ReaperSelf]),
                            stopped;
                            false -> https_reaper_loop(CertDer, PrivSeed, Handler, Cfg, ReaperSelf, Active)
                        end
                    end
                end
            end
        end
    end.

%% Supervised TCP accept loop handing each accepted socket to the HTTPS reaper. Only the raw accept
%% happens here: the TLS handshake runs in the per-connection actor, so an idle or stalled client
%% cannot hold up every other connection for the handshake timeout. Drains like accept-loop-actor.
% local
% !caps: (!io !actors)
% -spec https_accept_loop_actor(integer(), pid(), integer()) -> atom().
https_accept_loop_actor(Lfd, Reaper, PollMs) ->
    Cfd = acr_net:acr_tcp_accept_opt(Lfd, PollMs),
    case (not (Cfd =:= nil orelse Cfd =:= [])) of
        true -> (Reaper ! ['accept-fd' | [Cfd]]),
        https_accept_loop_actor(Lfd, Reaper, PollMs);
        false -> case al_truthy(listener_closed_p(Lfd)) of
            true -> (Reaper ! [drained | [self()]]),
            acceptor_park();
            false -> https_accept_loop_actor(Lfd, Reaper, PollMs)
        end
    end.

%% Binds, supervises and wires the server actors for acr-https-serve-opts, returning handle map or nil.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec https_start_impl(integer(), fun((#{atom() => V}) -> #{atom() => W}), string(), string(), #{atom() => U} | nil) -> #{atom() => X} | nil.
https_start_impl(Port, Handler, CertDer, PrivSeed, Opts) ->
    Lp = acr_net:acr_tcp_listen_opt(Port),
    case (Lp =:= nil orelse Lp =:= []) of
        true -> nil;
        false ->
            Lfd = al_car(Lp),
            BoundPort = al_cdr(Lp),
            RdTmo = opt_i64(Opts, ':read-timeout-ms', 15000),
            Cfg = #{':read-timeout-ms' => RdTmo, ':write-timeout-ms' => opt_i64(Opts, ':write-timeout-ms', 15000), ':max-header-bytes' => opt_i64(Opts, ':max-header-bytes', 65536), ':max-body-bytes' => opt_i64(Opts, ':max-body-bytes', 16777216), ':max-keep-alive-requests' => opt_i64(Opts, ':max-keep-alive-requests', 1000), ':handshake-timeout-ms' => opt_i64(Opts, ':handshake-timeout-ms', RdTmo)},
            PollMs = opt_i64(Opts, ':accept-poll-ms', 200),
            Reaper = spawn(fun() -> al_apply(fun() -> https_reaper_loop(CertDer, PrivSeed, Handler, Cfg, self(), #{}) end, nil) end),
            Specs = [
                acr_supervisor:acr_child_spec(
                    'https-listener',
                    fun() -> https_accept_loop_actor(Lfd, Reaper, PollMs) end
                )
            ],
            SupPid = acr_supervisor:start_supervisor_typed_opts('one-for-one', Specs, 100, 60),
            _Ready = receive
                ['sup-ready', P, _] when (P =:= SupPid) -> ok
            after 5000 ->
                timeout
            end,
            hrec(#{':lfd' => Lfd, ':port' => BoundPort, ':sup' => SupPid, ':reaper' => Reaper, ':acceptors' => 1})
    end.

%% Starts a supervised green-actor HTTPS (TLS 1.3) server on port with handler, Ed25519 cert/seed, and opts.
%% Returned server handle works with acr-http-port and acr-http-stop.
% !caps: (!io !fs-ro !actors !e)
% -spec acr_https_serve_opts(integer(), fun((#{atom() => V}) -> #{atom() => W}), string(), string(), #{atom() => U} | nil) -> R.
acr_https_serve_opts(Port, Handler, CertDer, PrivSeed, Opts) ->
    Srv = case (0 =:= 1) of
        true -> server;
        false -> https_start_impl(Port, Handler, CertDer, PrivSeed, Opts)
    end,
    Srv.

%% Starts a supervised green-actor HTTPS (TLS 1.3) server on port with default options.
% !caps: (!io !fs-ro !actors !e)
% -spec acr_https_serve(integer(), fun((#{atom() => V}) -> #{atom() => W}), string(), string()) -> R.
acr_https_serve(Port, Handler, CertDer, PrivSeed) ->
    acr_https_serve_opts(Port, Handler, CertDer, PrivSeed, #{}).

%% Starts a supervised HTTPS server dispatching routes via acr-http-router with custom options.
% !caps: (!io !fs-ro !actors !dyn)
% -spec acr_https_serve_routes_opts(integer(), list(E), string(), string(), #{atom() => U} | nil) -> R.
acr_https_serve_routes_opts(Port, Routes, CertDer, PrivSeed, Opts) ->
    acr_https_serve_opts(Port, acr_http_router(Routes), CertDer, PrivSeed, Opts).

%% Starts a supervised HTTPS server dispatching routes via acr-http-router with default options.
% !caps: (!io !fs-ro !actors !dyn)
% -spec acr_https_serve_routes(integer(), list(E), string(), string()) -> R.
acr_https_serve_routes(Port, Routes, CertDer, PrivSeed) ->
    acr_https_serve_opts(Port, acr_http_router(Routes), CertDer, PrivSeed, #{}).

%% Formats a validated HTTP/1.1 request wire message with sanitized headers, Host, Connection, and Content-Length.
%% Suppresses Content-Length when Transfer-Encoding is already supplied.
% local
% -spec format_http_request_wire(string(), integer(), string(), string(), #{K => U} | nil, string(), boolean()) -> string().
format_http_request_wire(Host, Port, Method, ReqPath, Headers, Body, KeepAlive) ->
    Hdrs = case is_map(Headers) of
        true -> Headers;
        false -> #{}
    end,
    ReqBody = case is_list(Body) of
        true -> Body;
        false -> ""
    end,
    ReqLine = (Method ++ " " ++ ReqPath ++ " HTTP/1.1\r\n"),
    Ft = format_headers_tracked(Hdrs, maps:keys(Hdrs), [ReqLine], nil, nil, nil, nil, true, nil),
    H1 = al_at(Ft, 0),
    HasCl = al_at(Ft, 1),
    HasConn = al_at(Ft, 2),
    HasTe = al_at(Ft, 3),
    HasHost = al_at(Ft, 4),
    H2 = case al_truthy(HasHost) of
        true -> H1;
        false -> al_cons(("Host: " ++ Host ++ ":" ++ al_str(Port) ++ "\r\n"), H1)
    end,
    H3 = case al_truthy(HasConn) of
        true -> H2;
        false ->
            al_cons(case al_truthy(KeepAlive) of
    true -> "Connection: keep-alive\r\n";
    false -> "Connection: close\r\n"
end, H2)
    end,
    H4 = case (al_truthy(HasCl) orelse
        al_truthy(HasTe) orelse
        ((al_len(ReqBody) =:= 0) andalso ((Method =:= "GET") orelse (Method =:= "HEAD")))) of
        true -> H3;
        false -> al_cons(("Content-Length: " ++ al_str(al_len(ReqBody)) ++ "\r\n"), H3)
    end,
    Parts = case (al_len(ReqBody) > 0) of
        true -> [ReqBody | al_cons("\r\n", H4)];
        false -> al_cons("\r\n", H4)
    end,
    bytes_concat(lists:reverse(Parts)).

%% Reads and parses an HTTP/1.1 response from connected socket fd, skipping bounded 1xx interim
%% responses (other than 101 Switching Protocols) per RFC 9110/9112 before parsing the final response.
% local
% !caps: !io
% -spec read_http_response_loop(integer(), string(), string(), integer(), integer()) -> {#{atom() => V} | nil, boolean()}.
read_http_response_loop(Fd, Buf, Method, TimeoutMs, Rem1xx) ->
    Hr = read_header_block(Fd, Buf, 65536, TimeoutMs, 0),
    case (not (al_at(Hr, 0) =:= ok)) of
        true -> [nil];
        false ->
            HdrBlock = al_at(Hr, 1),
            Rest0 = al_at(Hr, 2),
            Hblen = al_len(HdrBlock),
            FirstCrlf = string_find(HdrBlock, "\r\n", 0),
            Sline = case (FirstCrlf >= 0) of
                true -> al_sub(HdrBlock, 0, FirstCrlf);
                false -> HdrBlock
            end,
            HdrStart = case (FirstCrlf >= 0) of
                true -> al_wrap((FirstCrlf + 2));
                false -> Hblen
            end,
            Sl = parse_status_line(Sline),
            case (not (al_at(Sl, 0) =:= ok)) of
                true -> [nil];
                false ->
                    Version = al_at(Sl, 1),
                    Status = al_at(Sl, 2),
                    Reason = al_at(Sl, 3),
                    Headers0 = parse_headers_loop(HdrBlock, HdrStart, Hblen, #{}, #{}, 0, nil),
                    Headers = case (Headers0 =:= nil orelse Headers0 =:= []) of
                        true -> #{};
                        false -> Headers0
                    end,
                    HasTe = maps:is_key("transfer-encoding", Headers),
                    Te = case al_truthy(HasTe) of
                        true -> maps:get("transfer-encoding", Headers, nil);
                        false -> ""
                    end,
                    HasCl = maps:is_key("content-length", Headers),
                    IsInterim = ((Status >= 100) andalso (Status < 200) andalso (not (Status =:= 101))),
                    Upgrade = ((Status =:= 101) orelse
                        ((Method =:= "CONNECT") andalso (Status >= 200) andalso (Status < 300))),
                    NoBody = case Upgrade of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            ((Method =:= "HEAD") orelse (Status =:= 204) orelse (Status =:= 304))
                    end,
                    case al_truthy(IsInterim) of
                        true -> case (Rem1xx =< 0) of
                            true -> [nil];
                            false -> read_http_response_loop(Fd, Rest0, Method, TimeoutMs, al_wrap((Rem1xx - 1)))
                        end;
                        false -> case (Headers0 =:= nil orelse Headers0 =:= []) of
                            true -> [nil];
                            false -> case al_truthy(NoBody) of
                                true -> [hrec(#{':status' => Status, ':reason' => Reason, ':version' => Version, ':headers' => Headers, ':body' => ""})];
                                false -> case (al_truthy(HasTe) andalso al_truthy(HasCl)) of
                                    true -> [nil];
                                    false -> Cl = case al_truthy(HasCl) of
                                        true -> parse_nonneg_int(maps:get("content-length", Headers, nil));
                                        false -> -1
                                    end,
                                    Br = case al_truthy(HasTe) of
                                        true -> case (ascii_lower(trim_ows(Te)) =:= "chunked") of
                                            true -> read_chunked_loop(Fd, Rest0, 16777216, TimeoutMs, 0, nil);
                                            false -> al_vec([err, "unsupported transfer encoding", ""])
                                        end;
                                        false -> case al_truthy(HasCl) of
                                            true -> case ((Cl >= 0) andalso (Cl =< 16777216)) of
                                                true -> read_exact_body(Fd, Rest0, Cl, TimeoutMs);
                                                false -> al_vec([err, "invalid content length", ""])
                                            end;
                                            false -> case (al_len(Rest0) > 0) of
                                                true -> read_until_eof_loop(Fd, 16777216, TimeoutMs, al_len(Rest0), [Rest0]);
                                                false -> read_until_eof_loop(Fd, 16777216, TimeoutMs, 0, nil)
                                            end
                                        end
                                    end,
                                    case (not (al_at(Br, 0) =:= ok)) of
                                        true -> [nil];
                                        false ->
                                            al_cons(hrec(#{':status' => Status, ':reason' => Reason, ':version' => Version, ':headers' => Headers, ':body' => al_at(Br, 1)}), case (al_truthy(HasTe) orelse al_truthy(HasCl)) of
    true ->
        case (al_len(al_at(Br, 2)) =:= 0) of
            true ->
                case (not (al_truthy(HasTe) andalso (Version =:= "HTTP/1.0"))) of
                    true ->
                        should_keep_alive_p(Version, Headers);
                    false -> nil
                end;
            false -> nil
        end;
    false -> nil
end)
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Reads and parses an HTTP/1.1 response from connected socket fd, returning response map or nil.
% local
% !caps: !io
% -spec read_http_response(integer(), string(), integer()) -> #{atom() => V} | nil.
read_http_response(Fd, Method, TimeoutMs) ->
    al_car(read_http_response_loop(Fd, "", Method, TimeoutMs, 16)).

%% Validates the request target and performs the request for acr-http-request, returning the response or nil.
% local
% !caps: !io
% -spec http_request_impl(string(), integer(), string(), string(), #{K => U} | nil, string(), integer()) -> #{atom() => V} | nil.
http_request_impl(Host, Port, Method, Path, Headers, Body, TimeoutMs) ->
    ReqPath = case (is_list(Path) andalso (al_len(Path) > 0)) of
        true -> Path;
        false -> "/"
    end,
    case (not (is_list(Method) andalso
        al_truthy(token_range_p(Method, 0, al_len(Method))) andalso
        al_truthy(wire_atom_p(ReqPath)) andalso
        al_truthy(wire_atom_p(Host)))) of
        true -> nil;
        false -> acr_http_send_request(Host, Port, Method, ReqPath, Headers, Body, TimeoutMs)
    end.

%% Performs an HTTP/1.1 request to host:port with method, path, headers map, body, and timeout-ms.
%% Supports Content-Length and Transfer-Encoding: chunked responses; returns response map or nil
%% (a gradual result, like acr_net's compat API, so callers keep using it without a nil check).
%% Returns nil without connecting when method is not a token or path/host hold SP, CTL, or DEL bytes,
%% so caller-supplied strings can never inject extra header lines or a second pipelined request.
% !caps: !io
% -spec acr_http_request(string(), integer(), string(), string(), #{K => U} | nil, string(), integer()) -> R.
acr_http_request(Host, Port, Method, Path, Headers, Body, TimeoutMs) ->
    Resp = case (0 =:= 1) of
        true -> resp;
        false -> http_request_impl(Host, Port, Method, Path, Headers, Body, TimeoutMs)
    end,
    Resp.

%% Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request.
% local
% !caps: !io
% -spec acr_http_send_request(string(), integer(), string(), string(), #{K => U} | nil, string(), integer()) -> #{atom() => V} | nil.
acr_http_send_request(Host, Port, Method, ReqPath, Headers, Body, TimeoutMs) ->
    Fd = acr_net:acr_tcp_connect_opt(Host, Port, TimeoutMs),
    case (Fd =:= nil orelse Fd =:= []) of
        true -> nil;
        false ->
            Wire = format_http_request_wire(Host, Port, Method, ReqPath, Headers, Body, nil),
            Nw = acr_net:acr_tcp_write_opt(Fd, Wire, TimeoutMs),
            case ((Nw =:= nil orelse Nw =:= []) orelse (not (Nw =:= al_len(Wire)))) of
                true ->
                    acr_net:acr_tcp_close(Fd),
                    nil;
                false ->
                    Resp = read_http_response(Fd, Method, TimeoutMs),
                    acr_net:acr_tcp_close(Fd),
                    Resp
            end
    end.

%% Convenience HTTP/1.1 GET client returning response map or nil on error.
% !caps: !io
% -spec acr_http_get(string(), integer(), string()) -> R.
acr_http_get(Host, Port, Path) ->
    acr_http_request(Host, Port, "GET", Path, #{}, "", 10000).

%% Convenience HTTP/1.1 POST client returning response map or nil on error.
% !caps: !io
% -spec acr_http_post(string(), integer(), string(), #{K => U} | nil, string()) -> R.
acr_http_post(Host, Port, Path, Headers, Body) ->
    acr_http_request(Host, Port, "POST", Path, Headers, Body, 10000).

%% Reads and parses an HTTP/1.1 response over TLS 1.3, skipping bounded 1xx interim responses
%% (other than 101 Switching Protocols) per RFC 9110/9112. Returns #('ok resp-map next-buf conn1)
%% or #('err nil "" conn1).
% local
% !caps: !io
% -spec tls_read_http_response_loop(acr_tls:tlsconnection(), string(), string(), integer(), integer()) -> {atom(), #{atom() => V} | nil, string(), acr_tls:tlsconnection()}.
tls_read_http_response_loop(Conn, Buf, Method, TimeoutMs, Rem1xx) ->
    case tls_read_header_block(Conn, Buf, 65536, TimeoutMs, 0) of
        {tlshdrerr, C1, _, _} -> al_vec([err, nil, "", C1]);
        {tlshdrok, C1_1, HdrBlock, Rest0} -> Hblen = al_len(HdrBlock),
        FirstCrlf = string_find(HdrBlock, "\r\n", 0),
        Sline = case (FirstCrlf >= 0) of
            true -> al_sub(HdrBlock, 0, FirstCrlf);
            false -> HdrBlock
        end,
        HdrStart = case (FirstCrlf >= 0) of
            true -> al_wrap((FirstCrlf + 2));
            false -> Hblen
        end,
        Sl = parse_status_line(Sline),
        case (not (al_at(Sl, 0) =:= ok)) of
            true -> al_vec([err, nil, "", C1_1]);
            false ->
                Version = al_at(Sl, 1),
                Status = al_at(Sl, 2),
                Reason = al_at(Sl, 3),
                Headers0 = parse_headers_loop(HdrBlock, HdrStart, Hblen, #{}, #{}, 0, nil),
                Headers = case (Headers0 =:= nil orelse Headers0 =:= []) of
                    true -> #{};
                    false -> Headers0
                end,
                HasTe = maps:is_key("transfer-encoding", Headers),
                Te = case al_truthy(HasTe) of
                    true -> maps:get("transfer-encoding", Headers, nil);
                    false -> ""
                end,
                HasCl = maps:is_key("content-length", Headers),
                IsInterim = ((Status >= 100) andalso (Status < 200) andalso (not (Status =:= 101))),
                NoBody = ((Method =:= "HEAD") orelse (Status =:= 101) orelse (Status =:= 204) orelse (Status =:= 304)),
                case al_truthy(IsInterim) of
                    true -> case (Rem1xx =< 0) of
                        true -> al_vec([err, nil, "", C1_1]);
                        false -> tls_read_http_response_loop(C1_1, Rest0, Method, TimeoutMs, al_wrap((Rem1xx - 1)))
                    end;
                    false -> case al_truthy(NoBody) of
                        true -> al_vec([
                            ok,
                            hrec(#{':status' => Status, ':reason' => Reason, ':version' => Version, ':headers' => Headers, ':body' => ""}),
                            Rest0,
                            C1_1
                        ]);
                        false -> case (al_truthy(HasTe) andalso al_truthy(HasCl)) of
                            true -> al_vec([err, nil, "", C1_1]);
                            false -> case al_truthy(HasTe) of
                                true -> case (not (ascii_lower(trim_ows(Te)) =:= "chunked")) of
                                    true -> al_vec([err, nil, "", C1_1]);
                                    false ->
                                        case tls_read_chunked_loop(C1_1, Rest0, 16777216, TimeoutMs, 0, nil) of
                                            {tlsbuferr, C2, _} -> al_vec([err, nil, "", C2]);
                                            {tlsbuftoolarge, C2_1, _} -> al_vec([err, nil, "", C2_1]);
                                            {tlsbufok, C2_2, Body, Rest1} -> al_vec([
                                                ok,
                                                hrec(#{':status' => Status, ':reason' => Reason, ':version' => Version, ':headers' => Headers, ':body' => Body}),
                                                Rest1,
                                                C2_2
                                            ]);
                                            _ -> nil
                                        end
                                end;
                                false -> case al_truthy(HasCl) of
                                    true -> Cl = parse_nonneg_int(maps:get("content-length", Headers, nil)),
                                    case ((Cl < 0) orelse (Cl > 16777216)) of
                                        true -> al_vec([err, nil, "", C1_1]);
                                        false ->
                                            case tls_read_exact_body(C1_1, Rest0, Cl, TimeoutMs) of
                                                {tlsbuferr, C2_3, _} -> al_vec([err, nil, "", C2_3]);
                                                {tlsbuftoolarge, C2_4, _} -> al_vec([err, nil, "", C2_4]);
                                                {tlsbufok, C2_5, Body_1, Rest1_1} -> al_vec([
                                                    ok,
                                                    hrec(#{':status' => Status, ':reason' => Reason, ':version' => Version, ':headers' => Headers, ':body' => Body_1}),
                                                    Rest1_1,
                                                    C2_5
                                                ]);
                                                _ -> nil
                                            end
                                    end;
                                    false -> Br = case (al_len(Rest0) > 0) of
                                        true -> tls_read_until_eof_loop(C1_1, 16777216, TimeoutMs, al_len(Rest0), [Rest0]);
                                        false -> tls_read_until_eof_loop(C1_1, 16777216, TimeoutMs, 0, nil)
                                    end,
                                    case Br of
                                        {tlsbuferr, C2_6, _} -> al_vec([err, nil, "", C2_6]);
                                        {tlsbuftoolarge, C2_7, _} -> al_vec([err, nil, "", C2_7]);
                                        {tlsbufok, C2_8, Body_2, Rest1_2} -> al_vec([
                                            ok,
                                            hrec(#{':status' => Status, ':reason' => Reason, ':version' => Version, ':headers' => Headers, ':body' => Body_2}),
                                            Rest1_2,
                                            C2_8
                                        ]);
                                        _ -> nil
                                    end
                                end
                            end
                        end
                    end
                end
        end;
        _ -> nil
    end.

%% Internal implementation of acr-https-fetch-pinned returning (? (map sym v)).
% local
% !caps: (!io !fs-ro)
% -spec https_fetch_pinned_impl(string(), integer(), string(), string(), #{K => U} | nil, string(), string(), integer()) -> #{atom() => V} | nil.
https_fetch_pinned_impl(Host, Port, Method, Path, Headers, Body, ExpectedPub, TimeoutMs) ->
    ReqPath = case (is_list(Path) andalso (al_len(Path) > 0)) of
        true -> Path;
        false -> "/"
    end,
    case (not (is_list(Method) andalso
        al_truthy(token_range_p(Method, 0, al_len(Method))) andalso
        al_truthy(wire_atom_p(ReqPath)) andalso
        al_truthy(wire_atom_p(Host)) andalso
        (al_len(ExpectedPub) =:= 32))) of
        true -> nil;
        false ->
            Conn = acr_tls:acr_tls_connect_pinned(Host, Port, ExpectedPub, TimeoutMs),
            case (Conn =:= nil orelse Conn =:= []) of
                true -> nil;
                false ->
                    Wire = format_http_request_wire(Host, Port, Method, ReqPath, Headers, Body, nil),
                    C2 = acr_tls:acr_tls_write(Conn, Wire),
                    case (C2 =:= nil orelse C2 =:= []) of
                        true -> nil;
                        false ->
                            Rr = tls_read_http_response_loop(C2, "", Method, TimeoutMs, 16),
                            acr_tls:acr_tls_close(al_at(Rr, 3)),
                            case (al_at(Rr, 0) =:= ok) of
                                true -> al_at(Rr, 1);
                                false -> nil
                            end
                    end
            end
    end.

%% Performs a one-shot pinned HTTPS/1.1 request returning the full HTTP response map or nil.
%% Pins server identity to the 32-byte Ed25519 public key expected-pub and validates request inputs.
% !caps: (!io !fs-ro)
% -spec acr_https_fetch_pinned(string(), integer(), string(), string(), #{K => U} | nil, string(), string(), integer()) -> R.
acr_https_fetch_pinned(Host, Port, Method, Path, Headers, Body, ExpectedPub, TimeoutMs) ->
    Resp = case (0 =:= 1) of
        true -> resp;
        false -> https_fetch_pinned_impl(Host, Port, Method, Path, Headers, Body, ExpectedPub, TimeoutMs)
    end,
    Resp.

%% Opens a persistent pinned TLS 1.3 HTTPS keep-alive session to host:port.
% !caps: (!io !fs-ro)
% -spec acr_https_connect_pinned(string(), integer(), string(), integer()) -> httpssession() | nil.
acr_https_connect_pinned(Host, Port, ExpectedPub, TimeoutMs) ->
    case (not (al_truthy(wire_atom_p(Host)) andalso (al_len(ExpectedPub) =:= 32))) of
        true -> nil;
        false ->
            Conn = acr_tls:acr_tls_connect_pinned(Host, Port, ExpectedPub, TimeoutMs),
            case (Conn =:= nil orelse Conn =:= []) of
                true -> nil;
                false -> make_httpssession(Conn, Host, Port, "")
            end
    end.

%% Internal implementation of acr-https-session-request returning (? (pair HttpsSession (map sym v))).
%% Always closes the session TLS connection on invalid inputs or framing/read error before returning nil.
% local
% !caps: !io
% -spec https_session_request_impl(httpssession(), string(), string(), #{K => U} | nil, string(), integer()) -> {httpssession(), #{atom() => V}} | nil.
https_session_request_impl(Sess, Method, Path, Headers, Body, TimeoutMs) ->
    ReqPath = case (is_list(Path) andalso (al_len(Path) > 0)) of
        true -> Path;
        false -> "/"
    end,
    case (not (is_list(Method) andalso
        al_truthy(token_range_p(Method, 0, al_len(Method))) andalso
        al_truthy(wire_atom_p(ReqPath)))) of
        true ->
            acr_tls:acr_tls_close(httpssession_conn(Sess)),
            nil;
        false ->
            Conn = httpssession_conn(Sess),
            Host = httpssession_host(Sess),
            Port = httpssession_port(Sess),
            Buf = httpssession_buf(Sess),
            Wire = format_http_request_wire(Host, Port, Method, ReqPath, Headers, Body, true),
            C2 = acr_tls:acr_tls_write(Conn, Wire),
            case (C2 =:= nil orelse C2 =:= []) of
                true -> nil;
                false ->
                    Rr = tls_read_http_response_loop(C2, Buf, Method, TimeoutMs, 16),
                    Resp = al_at(Rr, 1),
                    case ((al_at(Rr, 0) =:= ok) andalso (not (Resp =:= nil orelse Resp =:= []))) of
                        true -> al_cons(make_httpssession(al_at(Rr, 3), Host, Port, al_at(Rr, 2)), Resp);
                        false ->
                            acr_tls:acr_tls_close(al_at(Rr, 3)),
                            nil
                    end
            end
    end.

%% Sends one HTTP/1.1 keep-alive request on an open pinned HttpsSession.
%% Returns (cons updated-session response-map) on success, or nil on error (closing the session socket).
% !caps: !io
% -spec acr_https_session_request(httpssession(), string(), string(), #{K => U} | nil, string(), integer()) -> R.
acr_https_session_request(Sess, Method, Path, Headers, Body, TimeoutMs) ->
    Res = case (0 =:= 1) of
        true -> res;
        false -> https_session_request_impl(Sess, Method, Path, Headers, Body, TimeoutMs)
    end,
    Res.

%% Cleanly closes a persistent pinned HttpsSession with authenticated TLS 1.3 close_notify.
% !caps: !io
% -spec acr_https_session_close(httpssession()) -> boolean().
acr_https_session_close(Sess) ->
    acr_tls:acr_tls_close(httpssession_conn(Sess)).

%% Starts a supervised HTTP/1.1 server with 1..16 listeners on the same bind address.
% !caps: (!io !actors !e)
% -spec acr_http_serve_multi(integer(), fun((#{atom() => V}) -> #{atom() => W}), integer(), #{atom() => U} | nil) -> R.
acr_http_serve_multi(Port, Handler, NAcceptors, Opts) ->
    Srv = case (0 =:= 1) of
        true -> server;
        false ->
            http_start_impl(
                Port,
                Handler,
                Opts,
                case (NAcceptors < 1) of
                    true -> 1;
                    false ->
                        case (NAcceptors > 16) of
                            true -> 16;
                            false -> NAcceptors
                        end
                end,
                true
            )
    end,
    Srv.

%% Closes expired entries without probing TCP or waiting for network activity.
% local
% !caps: !io
% -spec pool_expire_entries(list({integer(), integer()}), integer(), boolean()) -> list({integer(), integer()}).
pool_expire_entries(Entries, Now, Stop) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> nil;
        false -> case (al_truthy(Stop) orelse (al_cdr(al_car(Entries)) =< Now)) of
            true -> acr_net:acr_tcp_close(al_car(al_car(Entries))),
            pool_expire_entries(al_cdr(Entries), Now, Stop);
            false -> al_cons(al_car(Entries), pool_expire_entries(al_cdr(Entries), Now, Stop))
        end
    end.

%% Sweeps unclaimed checkouts 30 s after their deadline so queued claims have time to land.
%% Checkout reconciliation, explicit release and graceful stop still close immediately.
% local
% !caps: !io
% -spec pool_expire_pending(httppoolpending(), list(pid()), integer(), boolean()) -> httppoolpending().
pool_expire_pending(Pending, Keys, Now, Stop) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Pending;
        false ->
            Entry = maps:get(al_car(Keys), Pending, nil),
            case (al_truthy(Stop) orelse (al_wrap((al_at(Entry, 1) + 30000000000)) =< Now)) of
                true ->
                    acr_net:acr_tcp_close(al_at(Entry, 0)),
                    pool_expire_pending(maps:remove(al_car(Keys), Pending), al_cdr(Keys), Now, Stop);
                false -> pool_expire_pending(Pending, al_cdr(Keys), Now, Stop)
            end
    end.

%% Counts sockets rather than origins for the public idle statistic.
% local
% -spec pool_idle_count(httppoolidle(), list(string())) -> integer().
pool_idle_count(Idle, Keys) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> 0;
        false -> al_wrap((al_len(maps:get(al_car(Keys), Idle, nil)) + pool_idle_count(Idle, al_cdr(Keys))))
    end.

%% Releases expired sockets during a sweep, or all sockets on graceful stop.
% local
% !caps: !io
% -spec pool_expire_idle(httppoolidle(), list(string()), integer(), boolean()) -> httppoolidle().
pool_expire_idle(Idle, Keys, NowNs, Stop) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Idle;
        false ->
            Key = al_car(Keys),
            Entries = pool_expire_entries(maps:get(Key, Idle, nil), NowNs, Stop),
            pool_expire_idle(
                case (Entries =:= nil orelse Entries =:= []) of
                    true -> maps:remove(Key, Idle);
                    false -> al_put(Idle, Key, Entries)
                end,
                al_cdr(Keys),
                NowNs,
                Stop
            )
    end.

%% Reports write completion separately so stale-cache failures are not counted as hits.
% local
% !caps: !io
% -spec pool_exchange(integer(), string(), string(), integer()) -> {#{atom() => httpresponsevalue()} | nil, boolean(), boolean()}.
pool_exchange(Fd, Wire, Method, TimeoutMs) ->
    Nw = acr_net:acr_tcp_write_opt(Fd, Wire, TimeoutMs),
    case ((not (Nw =:= nil orelse Nw =:= [])) andalso (Nw =:= al_len(Wire))) of
        true ->
            Result = case (0 =:= 1) of
                true -> response;
                false -> read_http_response_loop(Fd, "", Method, TimeoutMs, 16)
            end,
            al_vec([al_car(Result), al_cdr(Result), true]);
        false -> al_vec([nil, nil, nil])
    end.

%% Pops the first non-expired idle socket for an origin, closing any expired entries found.
% local
% !caps: !io
% -spec pool_pop_live(list({integer(), integer()}), integer()) -> {integer() | nil, list({integer(), integer()})}.
pool_pop_live(Entries, Now) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> [nil];
        false -> case (al_cdr(al_car(Entries)) =< Now) of
            true -> acr_net:acr_tcp_close(al_car(al_car(Entries))),
            pool_pop_live(al_cdr(Entries), Now);
            false -> al_cons(al_car(al_car(Entries)), al_cdr(Entries))
        end
    end.

%% Only manages idle ownership and statistics; no connect/read/write can stall other callers.
%% Full map sweeps run on idle timeout, every 64 messages, or on stats/stop; checkout and
%% full-origin checkin still enforce exact per-entry expiry and pending reconciliation immediately.
% local
% !caps: (!io !actors)
% -spec pool_actor_loop(integer(), integer(), httppoolidle(), httppoolpending(), integer(), integer(), integer(), integer()) -> atom().
pool_actor_loop(Limit, IdleNs, OldIdle, OldPending, Hits, Misses, SweepCnt, Seq) ->
    Got = receive AlMsg_1 -> AlMsg_1 after 1000 -> nil end,
    Now = acr_net:acr_monotonic_ns(),
    SweepDue = ((Got =:= nil orelse Got =:= []) orelse (SweepCnt >= 63)),
    NextSweep = case al_truthy(SweepDue) of
        true -> 0;
        false -> al_wrap((SweepCnt + 1))
    end,
    Idle = case (al_truthy(SweepDue) andalso (al_len(OldIdle) > 0)) of
        true -> pool_expire_idle(OldIdle, maps:keys(OldIdle), Now, nil);
        false -> OldIdle
    end,
    Pending = case (al_truthy(SweepDue) andalso (al_len(OldPending) > 0)) of
        true -> pool_expire_pending(OldPending, maps:keys(OldPending), Now, nil);
        false -> OldPending
    end,
    case case (Got =:= nil orelse Got =:= []) of
    true -> nil;
    false -> al_cdr(Got)
end of
        {httppoolcheckout, ReplyTo, Nonce, Key, Deadline} -> Entries = al_map_get_or(Idle, Key, nil),
        Popped = case ((Entries =:= nil orelse Entries =:= []) orelse (Now >= Deadline)) of
            true -> al_cons(nil, Entries);
            false -> pool_pop_live(Entries, Now)
        end,
        Cached = al_car(Popped),
        RemEntries = al_cdr(Popped),
        Rest = case (Entries =:= nil orelse Entries =:= []) of
            true -> Idle;
            false -> case (RemEntries =:= nil orelse RemEntries =:= []) of
                true -> maps:remove(Key, Idle);
                false -> case ((Cached =:= nil orelse Cached =:= []) andalso (Now >= Deadline)) of
                    true -> Idle;
                    false -> al_put(Idle, Key, RemEntries)
                end
            end
        end,
        PrevPend = al_map_get_or(Pending, ReplyTo, nil),
        Pending1 = case (PrevPend =:= nil orelse PrevPend =:= []) of
            true -> Pending;
            false ->
                acr_net:acr_tcp_close(al_at(PrevPend, 0)),
                maps:remove(ReplyTo, Pending)
        end,
        NextSeq = case (Cached =:= nil orelse Cached =:= []) of
            true -> Seq;
            false -> al_wrap((Seq + 1))
        end,
        NextPending = case (Cached =:= nil orelse Cached =:= []) of
            true -> Pending1;
            false -> al_put(Pending1, ReplyTo, al_vec([Cached, Deadline, NextSeq]))
        end,
        (ReplyTo ! {httppoolsocket, self(), Nonce, case (Cached =:= nil orelse Cached =:= []) of
    true -> 0;
    false -> NextSeq
end, Cached}),
        pool_actor_loop(Limit, IdleNs, Rest, NextPending, Hits, Misses, NextSweep, NextSeq);
        {httppoolclaim, ReplyTo_1, ClaimNonce} -> Cur = al_map_get_or(Pending, ReplyTo_1, nil),
        pool_actor_loop(
            Limit,
            IdleNs,
            Idle,
            case ((not (Cur =:= nil orelse Cur =:= [])) andalso (al_at(Cur, 2) =:= ClaimNonce)) of
                true -> maps:remove(ReplyTo_1, Pending);
                false -> Pending
            end,
            Hits,
            Misses,
            NextSweep,
            Seq
        );
        {httppoolrelease, ReplyTo_2, ClaimNonce_1} -> Cur_1 = al_map_get_or(Pending, ReplyTo_2, nil),
        case ((not (Cur_1 =:= nil orelse Cur_1 =:= [])) andalso (al_at(Cur_1, 2) =:= ClaimNonce_1)) of
            true ->
                acr_net:acr_tcp_close(al_at(Cur_1, 0)),
                pool_actor_loop(Limit, IdleNs, Idle, maps:remove(ReplyTo_2, Pending), Hits, Misses, NextSweep, Seq);
            false -> pool_actor_loop(Limit, IdleNs, Idle, Pending, Hits, Misses, NextSweep, Seq)
        end;
        {httppoolcheckin, ReplyTo_3, Nonce_1, Key_1, Fd, Hit, Miss} -> Entries_1 = al_map_get_or(Idle, Key_1, nil),
        Live = case ((not (Fd =:= nil orelse Fd =:= [])) andalso (IdleNs > 0) andalso (al_len(Entries_1) >= Limit)) of
            true -> pool_expire_entries(Entries_1, Now, nil);
            false -> Entries_1
        end,
        Retain = ((not (Fd =:= nil orelse Fd =:= [])) andalso (IdleNs > 0) andalso (al_len(Live) < Limit)),
        NextIdle = case al_truthy(Retain) of
            true -> al_put(Idle, Key_1, al_cons(al_cons(Fd, al_wrap((Now + IdleNs))), Live));
            false -> case ((not (Entries_1 =:= nil orelse Entries_1 =:= [])) andalso (Live =:= nil orelse Live =:= [])) of
                true -> maps:remove(Key_1, Idle);
                false -> case ((not (Entries_1 =:= nil orelse Entries_1 =:= [])) andalso (al_len(Live) < al_len(Entries_1))) of
                    true -> al_put(Idle, Key_1, Live);
                    false -> Idle
                end
            end
        end,
        case ((not (Fd =:= nil orelse Fd =:= [])) andalso (not al_truthy(Retain))) of
            true -> acr_net:acr_tcp_close(Fd);
            false -> nil
        end,
        (ReplyTo_3 ! {httppoolreturned, self(), Nonce_1}),
        pool_actor_loop(
            Limit,
            IdleNs,
            NextIdle,
            Pending,
            case al_truthy(Hit) of
                true -> al_wrap((Hits + 1));
                false -> Hits
            end,
            case al_truthy(Miss) of
                true -> al_wrap((Misses + 1));
                false -> Misses
            end,
            NextSweep,
            Seq
        );
        {httppoolstats, ReplyTo_4, Nonce_2} -> SIdle = case ((not al_truthy(SweepDue)) andalso (al_len(Idle) > 0)) of
            true -> pool_expire_idle(Idle, maps:keys(Idle), Now, nil);
            false -> Idle
        end,
        SPending = case ((not al_truthy(SweepDue)) andalso (al_len(Pending) > 0)) of
            true -> pool_expire_pending(Pending, maps:keys(Pending), Now, nil);
            false -> Pending
        end,
        (ReplyTo_4 ! {httppoolcounts, self(), Nonce_2, #{hits => Hits, misses => Misses, idle => pool_idle_count(SIdle, maps:keys(SIdle))}}),
        pool_actor_loop(Limit, IdleNs, SIdle, SPending, Hits, Misses, 0, Seq);
        {httppoolstop, ReplyTo_5, Nonce_3} -> pool_expire_idle(Idle, maps:keys(Idle), Now, true),
        pool_expire_pending(Pending, maps:keys(Pending), Now, true),
        (ReplyTo_5 ! {httppoolstopped, self(), Nonce_3}),
        stopped;
        _ -> pool_actor_loop(Limit, IdleNs, Idle, Pending, Hits, Misses, NextSweep, Seq)
    end.

%% Rejects caller-controlled framing and connection headers, including case aliases and lists.
% local
% -spec pool_headers_safe_p(#{K => U}, list(K)) -> boolean().
pool_headers_safe_p(Headers, Keys) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> true;
        false ->
            Name = ascii_lower(trim_ows(al_str(al_car(Keys)))),
            case (not ((Name =:= "transfer-encoding") orelse
                (Name =:= "content-length") orelse
                (Name =:= "connection"))) of
                true ->
                    pool_headers_safe_p(Headers, al_cdr(Keys));
                false -> nil
            end
    end.

%% Runs caller-owned I/O and retries a failed cached exchange once, only for GET/HEAD/OPTIONS.
% local
% !caps: (!io !actors)
% -spec pool_caller_exchange(pid(), string(), integer() | nil, string(), integer(), string(), string(), integer()) -> #{atom() => httpresponsevalue()} | nil.
pool_caller_exchange(Pool, Key, Cached, Host, Port, Method, Wire, TimeoutMs) ->
    Clean = ((not (Cached =:= nil orelse Cached =:= [])) andalso
        al_null(acr_net:acr_tcp_read_opt(Cached, 1, 0))),
    Fd = case al_truthy(Clean) of
        true -> Cached;
        false ->
            case (not (Cached =:= nil orelse Cached =:= [])) of
                true -> acr_net:acr_tcp_close(Cached);
                false -> nil
            end,
            acr_net:acr_tcp_connect_opt(Host, Port, TimeoutMs)
    end,
    First = case (Fd =:= nil orelse Fd =:= []) of
        true -> al_vec([nil, nil, nil]);
        false -> pool_exchange(Fd, Wire, Method, TimeoutMs)
    end,
    Retry = case al_truthy(Clean) of
        true ->
            (((not al_truthy(al_at(First, 2))) orelse al_null(al_at(First, 0))) andalso
                ((Method =:= "GET") orelse (Method =:= "HEAD") orelse (Method =:= "OPTIONS")));
        false -> nil
    end,
    Fresh = case al_truthy(Retry) of
        true ->
            case (not (Fd =:= nil orelse Fd =:= [])) of
                true -> acr_net:acr_tcp_close(Fd);
                false -> nil
            end,
            acr_net:acr_tcp_connect_opt(Host, Port, TimeoutMs);
        false -> Fd
    end,
    Result = case al_truthy(Retry) of
        true ->
            case (Fresh =:= nil orelse Fresh =:= []) of
                true -> al_vec([nil, nil, nil]);
                false -> pool_exchange(Fresh, Wire, Method, TimeoutMs)
            end;
        false -> First
    end,
    Retain = case (not (Fresh =:= nil orelse Fresh =:= [])) of true -> al_at(Result, 1); false -> nil end,
    Hit = case al_truthy(Clean) of
        true ->
            case al_truthy(al_at(First, 2)) of true -> (not al_null(al_at(First, 0))); false -> nil end;
        false -> nil
    end,
    case ((not (Fresh =:= nil orelse Fresh =:= [])) andalso (not al_truthy(Retain))) of
        true -> acr_net:acr_tcp_close(Fresh);
        false -> nil
    end,
    begin
        Nonce = acr_net:acr_monotonic_ns(),
        (Pool ! {httppoolcheckin, self(), Nonce, Key, case al_truthy(Retain) of
    true -> Fresh;
    false -> nil
end, Hit, case (not al_truthy(Clean)) of
    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
    _ ->
        Retry
end}),
        receive
            {httppoolreturned, From, Tag} when ((From =:= Pool) andalso (Tag =:= Nonce)) -> true
        after 2000 ->
            case (al_truthy(Retain) andalso (not (Fresh =:= nil orelse Fresh =:= []))) of
                true -> acr_net:acr_tcp_close(Fresh);
                false -> nil
            end,
            nil
        end
    end,
    al_at(Result, 0).

%% Starts a bounded per-origin idle pool; caller actors perform exchanges concurrently.
% !caps: (!io !actors)
% -spec acr_http_pool_start(integer(), integer()) -> pid().
acr_http_pool_start(MaxIdlePerHost, IdleTimeoutMs) ->
    IdleMs = case ((MaxIdlePerHost =< 0) orelse (IdleTimeoutMs < 0)) of
        true -> 0;
        false -> case (IdleTimeoutMs > 86400000) of
            true -> 86400000;
            false -> IdleTimeoutMs
        end
    end,
    spawn(fun() -> al_apply(fun() -> pool_actor_loop(MaxIdlePerHost, al_wrap((IdleMs * 1000000)), #{}, #{}, 0, 0, 0, 0) end, nil) end).

%% Validates framing, checks out an idle socket, then performs TCP I/O in the caller.
% local
% !caps: (!io !actors)
% -spec pool_request_impl(pid(), string(), integer(), string(), string(), #{K => U} | nil, string(), integer()) -> #{atom() => httpresponsevalue()} | nil.
pool_request_impl(Pool, Host, Port, Method, Path, Headers, Body, TimeoutMs) ->
    ReqPath = case (al_len(Path) > 0) of
        true -> Path;
        false -> "/"
    end,
    case (not (al_truthy(token_range_p(Method, 0, al_len(Method))) andalso
        al_truthy(wire_atom_p(ReqPath)) andalso
        al_truthy(wire_atom_p(Host)) andalso
        ((Headers =:= nil orelse Headers =:= []) orelse
            al_truthy(pool_headers_safe_p(Headers, maps:keys(Headers)))))) of
        true -> nil;
        false ->
            Wire = format_http_request_wire(Host, Port, Method, ReqPath, Headers, Body, true),
            Nonce = acr_net:acr_monotonic_ns(),
            Key = (Host ++ ":" ++ al_str(Port)),
            IoMs = case (TimeoutMs < 0) of
                true -> 15000;
                false -> case (TimeoutMs > 86400000) of
                    true -> 86400000;
                    false -> TimeoutMs
                end
            end,
            Deadline = al_wrap((Nonce + 2000000000)),
            (Pool ! {httppoolcheckout, self(), Nonce, Key, Deadline}),
            receive
                {httppoolsocket, From, Tag, ClaimNonce, Fd} when ((From =:= Pool) andalso (Tag =:= Nonce)) -> case (acr_net:acr_monotonic_ns() >= al_wrap((Deadline - 50000000))) of
                    true ->
                        case (not (Fd =:= nil orelse Fd =:= [])) of
                            true -> (Pool ! {httppoolrelease, self(), ClaimNonce});
                            false -> nil
                        end,
                        nil;
                    false ->
                        case (not (Fd =:= nil orelse Fd =:= [])) of
                            true -> (Pool ! {httppoolclaim, self(), ClaimNonce});
                            false -> nil
                        end,
                        pool_caller_exchange(Pool, Key, Fd, Host, Port, Method, Wire, IoMs)
                end
            after 2000 ->
                nil
            end
    end.

%% Returns the response or nil; rejects caller Transfer-Encoding, Content-Length and Connection headers.
% !caps: (!io !actors)
% -spec acr_http_pool_request(pid(), string(), integer(), string(), string(), #{K => U} | nil, string(), integer()) -> R.
acr_http_pool_request(Pool, Host, Port, Method, Path, Headers, Body, TimeoutMs) ->
    Response = case (0 =:= 1) of
        true -> response;
        false -> pool_request_impl(Pool, Host, Port, Method, Path, Headers, Body, TimeoutMs)
    end,
    Response.

%% Returns counts of reused, newly opened, and currently cached sockets.
% !caps: (!io !actors)
% -spec acr_http_pool_stats(pid()) -> #{atom() => integer()}.
acr_http_pool_stats(Pool) ->
    Nonce = sys_time_ns(),
    (Pool ! {httppoolstats, self(), Nonce}),
    receive
        {httppoolcounts, From, Tag, Counts} when ((From =:= Pool) andalso (Tag =:= Nonce)) -> Counts
    after 2000 ->
        #{hits => 0, misses => 0, idle => 0}
    end.

%% Stops the pool, releasing idle sockets before acknowledging completion.
% !caps: (!io !actors)
% -spec acr_http_pool_stop(pid()) -> boolean().
acr_http_pool_stop(Pool) ->
    Nonce = sys_time_ns(),
    (Pool ! {httppoolstop, self(), Nonce}),
    receive
        {httppoolstopped, From, Tag} when ((From =:= Pool) andalso (Tag =:= Nonce)) -> true
    after 2000 ->
        nil
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

