% [Alien pure view (erlang) | 19 fns, 0 structs | 11 effectful]
-module(acr_http_client).
-export([format_http_request_wire/7, read_http_response_loop/5, read_http_response_cap/6, http_request_impl/7, tls_read_http_response_loop/5, tls_read_http_response_cap/6, http_ipv4_literal_p/1, http_authority_split/1, https_fetch_pinned_impl/8, tls_connect_safe/4, https_fetch_dial_impl/9]).
-export_type([httpclientresp/0]).

%% Parsed HTTP/1.1 client response record returned by plain TCP and TLS 1.3 client readers.
-type httpclientresp() :: #{':body' := string(), ':headers' := #{string() => string() | list(string())}, ':reason' := string(), ':status' := integer(), ':version' := string()}.

% module acr_http_client

%% Formats a validated HTTP/1.1 request wire message with sanitized headers, Host, Connection, and Content-Length.
%% Suppresses Content-Length when Transfer-Encoding is already supplied.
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
    HostHdr = case ((al_len(Host) > 0) andalso
        (bytes_find_byte(Host, 0, 58) >= 0) andalso
        (not (al_at(Host, 0) =:= 91))) of
        true -> ("[" ++ Host ++ "]");
        false -> Host
    end,
    H2 = case al_truthy(HasHost) of
        true -> H1;
        false -> al_cons(("Host: " ++ HostHdr ++ ":" ++ al_str(Port) ++ "\r\n"), H1)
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

%% read-http-response-cap with the default 16 MiB response body bound.
% !caps: !io
% -spec read_http_response_loop(integer(), string(), string(), integer(), integer()) -> {httpclientresp() | nil, boolean()}.
read_http_response_loop(Fd, Buf, Method, TimeoutMs, Rem1xx) ->
    read_http_response_cap(Fd, Buf, Method, TimeoutMs, Rem1xx, 16777216).

%% Reads and parses an HTTP/1.1 response from connected socket fd, skipping bounded 1xx interim
%% responses (other than 101 Switching Protocols) per RFC 9110/9112 before parsing the final response;
%% a body (declared or read) over max-body fails the read.
% !caps: !io
% -spec read_http_response_cap(integer(), string(), string(), integer(), integer(), integer()) -> {httpclientresp() | nil, boolean()}.
read_http_response_cap(Fd, Buf, Method, TimeoutMs, Rem1xx, MaxBody) ->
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
            Sl = case al_truthy(http_head_framing_ok_p(HdrBlock)) of
                true -> parse_status_line(Sline);
                false -> al_vec([err, "invalid header framing", 0, ""])
            end,
            case (not (al_at(Sl, 0) =:= ok)) of
                true -> [nil];
                false ->
                    Version = al_at(Sl, 1),
                    Status = al_at(Sl, 2),
                    Reason = al_at(Sl, 3),
                    Headers0 = http_parse_headers(HdrBlock, HdrStart, Hblen),
                    Headers = case (Headers0 =:= nil orelse Headers0 =:= []) of
                        true -> #{};
                        false -> Headers0
                    end,
                    HasTe = maps:is_key("transfer-encoding", Headers),
                    Te0 = case al_truthy(HasTe) of
                        true -> maps:get("transfer-encoding", Headers, nil);
                        false -> ""
                    end,
                    Te = case is_list(Te0) of
                        true -> Te0;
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
                    case (Headers0 =:= nil orelse Headers0 =:= []) of
                        true -> [nil];
                        false -> case al_truthy(IsInterim) of
                            true -> case (Rem1xx =< 0) of
                                true -> [nil];
                                false -> read_http_response_cap(Fd, Rest0, Method, TimeoutMs, al_wrap((Rem1xx - 1)), MaxBody)
                            end;
                            false -> case al_truthy(NoBody) of
                                true -> [#{':status' => Status, ':reason' => Reason, ':version' => Version, ':headers' => Headers, ':body' => ""}];
                                false -> case (al_truthy(HasTe) andalso al_truthy(HasCl)) of
                                    true -> [nil];
                                    false -> Cl0 = case al_truthy(HasCl) of
                                        true -> maps:get("content-length", Headers, nil);
                                        false -> ""
                                    end,
                                    Cl = case (al_truthy(HasCl) andalso is_list(Cl0)) of
                                        true -> http_parse_nonneg_int(Cl0);
                                        false -> -1
                                    end,
                                    Br = case al_truthy(HasTe) of
                                        true -> case (http_ascii_lower(http_trim_ows(Te)) =:= "chunked") of
                                            true -> http_read_chunked(Fd, Rest0, MaxBody, TimeoutMs);
                                            false -> al_vec([err, "unsupported transfer encoding", ""])
                                        end;
                                        false -> case al_truthy(HasCl) of
                                            true -> case ((Cl >= 0) andalso (Cl =< MaxBody)) of
                                                true -> http_read_exact_body(Fd, Rest0, Cl, TimeoutMs);
                                                false -> al_vec([err, "invalid content length", ""])
                                            end;
                                            false -> case (al_len(Rest0) > 0) of
                                                true -> read_until_eof_loop(Fd, MaxBody, TimeoutMs, al_len(Rest0), [Rest0]);
                                                false -> read_until_eof_loop(Fd, MaxBody, TimeoutMs, 0, nil)
                                            end
                                        end
                                    end,
                                    case (not (al_at(Br, 0) =:= ok)) of
                                        true -> [nil];
                                        false ->
                                            al_cons(#{':status' => Status, ':reason' => Reason, ':version' => Version, ':headers' => Headers, ':body' => al_at(Br, 1)}, case (al_truthy(HasTe) orelse al_truthy(HasCl)) of
    true ->
        case (al_len(al_at(Br, 2)) =:= 0) of
            true ->
                case (not (al_truthy(HasTe) andalso (Version =:= "HTTP/1.0"))) of
                    true ->
                        http_should_keep_alive_p(Version, Headers);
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

%% Reads and parses an HTTP/1.1 response from connected socket fd, returning response record or nil.
% local
% !caps: !io
% -spec read_http_response(integer(), string(), integer()) -> httpclientresp() | nil.
read_http_response(Fd, Method, TimeoutMs) ->
    al_car(read_http_response_loop(Fd, "", Method, TimeoutMs, 16)).

%% Validates the request target and performs the request for acr-http-request, returning the response or nil.
% !caps: !io
% -spec http_request_impl(string(), integer(), string(), string(), #{K => U} | nil, string(), integer()) -> httpclientresp() | nil.
http_request_impl(Host, Port, Method, Path, Headers, Body, TimeoutMs) ->
    ReqPath = case (is_list(Path) andalso (al_len(Path) > 0)) of
        true -> Path;
        false -> "/"
    end,
    case (not (is_list(Method) andalso
        al_truthy(http_token_range_p(Method, 0, al_len(Method))) andalso
        al_truthy(wire_atom_p(ReqPath)) andalso
        al_truthy(wire_atom_p(Host)))) of
        true -> nil;
        false -> acr_http_send_request(Host, Port, Method, ReqPath, Headers, Body, TimeoutMs)
    end.

%% Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request.
% local
% !caps: !io
% -spec acr_http_send_request(string(), integer(), string(), string(), #{K => U} | nil, string(), integer()) -> httpclientresp() | nil.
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

%% tls-read-http-response-cap with the default 16 MiB response body bound.
% !caps: !io
% -spec tls_read_http_response_loop(acr_tls:tlsconnection(), string(), string(), integer(), integer()) -> {atom(), httpclientresp() | nil, string(), acr_tls:tlsconnection()}.
tls_read_http_response_loop(Conn, Buf, Method, TimeoutMs, Rem1xx) ->
    tls_read_http_response_cap(Conn, Buf, Method, TimeoutMs, Rem1xx, 16777216).

%% Reads and parses an HTTP/1.1 response over TLS 1.3, skipping bounded 1xx interim responses
%% (other than 101 Switching Protocols) per RFC 9110/9112; a body over max-body fails the read.
%% Returns #('ok resp next-buf conn1) or #('err nil "" conn1).
% !caps: !io
% -spec tls_read_http_response_cap(acr_tls:tlsconnection(), string(), string(), integer(), integer(), integer()) -> {atom(), httpclientresp() | nil, string(), acr_tls:tlsconnection()}.
tls_read_http_response_cap(Conn, Buf, Method, TimeoutMs, Rem1xx, MaxBody) ->
    case tls_read_header_block(Conn, Buf, 65536, TimeoutMs, 0) of
        _ -> al_vec([err, nil, "", c1]);
        _ -> Hblen = al_len('hdr-block'),
        FirstCrlf = string_find('hdr-block', "\r\n", 0),
        Sline = case (FirstCrlf >= 0) of
            true -> al_sub('hdr-block', 0, FirstCrlf);
            false -> 'hdr-block'
        end,
        HdrStart = case (FirstCrlf >= 0) of
            true -> al_wrap((FirstCrlf + 2));
            false -> Hblen
        end,
        Sl = case al_truthy(http_head_framing_ok_p('hdr-block')) of
            true -> parse_status_line(Sline);
            false -> al_vec([err, "invalid header framing", 0, ""])
        end,
        case (not (al_at(Sl, 0) =:= ok)) of
            true -> al_vec([err, nil, "", c1]);
            false ->
                Version = al_at(Sl, 1),
                Status = al_at(Sl, 2),
                Reason = al_at(Sl, 3),
                Headers0 = http_parse_headers('hdr-block', HdrStart, Hblen),
                Headers = case (Headers0 =:= nil orelse Headers0 =:= []) of
                    true -> #{};
                    false -> Headers0
                end,
                HasTe = maps:is_key("transfer-encoding", Headers),
                Te0 = case al_truthy(HasTe) of
                    true -> maps:get("transfer-encoding", Headers, nil);
                    false -> ""
                end,
                Te = case is_list(Te0) of
                    true -> Te0;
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
                case (Headers0 =:= nil orelse Headers0 =:= []) of
                    true -> al_vec([err, nil, "", c1]);
                    false -> case al_truthy(IsInterim) of
                        true -> case (Rem1xx =< 0) of
                            true -> al_vec([err, nil, "", c1]);
                            false -> tls_read_http_response_cap(c1, rest0, Method, TimeoutMs, al_wrap((Rem1xx - 1)), MaxBody)
                        end;
                        false -> case al_truthy(NoBody) of
                            true -> al_vec([
                                ok,
                                #{':status' => Status, ':reason' => Reason, ':version' => Version, ':headers' => Headers, ':body' => ""},
                                rest0,
                                c1
                            ]);
                            false -> case (al_truthy(HasTe) andalso al_truthy(HasCl)) of
                                true -> al_vec([err, nil, "", c1]);
                                false -> case al_truthy(HasTe) of
                                    true -> case (not (http_ascii_lower(http_trim_ows(Te)) =:= "chunked")) of
                                        true -> al_vec([err, nil, "", c1]);
                                        false ->
                                            case tls_read_chunked_loop(c1, rest0, MaxBody, TimeoutMs, 0, nil) of
                                                _ -> al_vec([err, nil, "", c2]);
                                                _ -> al_vec([err, nil, "", c2]);
                                                _ -> al_vec([
                                                    ok,
                                                    #{':status' => Status, ':reason' => Reason, ':version' => Version, ':headers' => Headers, ':body' => body},
                                                    rest1,
                                                    c2
                                                ]);
                                                _ -> nil
                                            end
                                    end;
                                    false -> case al_truthy(HasCl) of
                                        true -> Cl0 = maps:get("content-length", Headers, nil),
                                        Cl = case is_list(Cl0) of
                                            true -> http_parse_nonneg_int(Cl0);
                                            false -> -1
                                        end,
                                        case ((Cl < 0) orelse (Cl > MaxBody)) of
                                            true -> al_vec([err, nil, "", c1]);
                                            false ->
                                                case tls_read_exact_body(c1, rest0, Cl, TimeoutMs) of
                                                    _ -> al_vec([err, nil, "", c2]);
                                                    _ -> al_vec([err, nil, "", c2]);
                                                    _ -> al_vec([
                                                        ok,
                                                        #{':status' => Status, ':reason' => Reason, ':version' => Version, ':headers' => Headers, ':body' => body},
                                                        rest1,
                                                        c2
                                                    ]);
                                                    _ -> nil
                                                end
                                        end;
                                        false -> Br = case (al_len(rest0) > 0) of
                                            true -> tls_read_until_eof_loop(c1, MaxBody, TimeoutMs, al_len(rest0), [rest0]);
                                            false -> tls_read_until_eof_loop(c1, MaxBody, TimeoutMs, 0, nil)
                                        end,
                                        case Br of
                                            _ -> al_vec([err, nil, "", c2]);
                                            _ -> al_vec([err, nil, "", c2]);
                                            _ -> al_vec([
                                                ok,
                                                #{':status' => Status, ':reason' => Reason, ':version' => Version, ':headers' => Headers, ':body' => body},
                                                rest1,
                                                c2
                                            ]);
                                            _ -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
        end;
        _ -> nil
    end.

%% Decimal value of s[i, hi), or -1 when any byte is not an ASCII digit.
% local
% -spec dec_val(string(), integer(), integer(), integer()) -> integer().
dec_val(S, I, Hi, Acc) ->
    case (I >= Hi) of
        true -> Acc;
        false -> case ((al_at(S, I) < 48) orelse (al_at(S, I) > 57)) of
            true -> -1;
            false -> dec_val(S, al_wrap((I + 1)), Hi, al_wrap((al_wrap((Acc * 10)) + al_wrap((al_at(S, I) - 48)))))
        end
    end.

%% True when s[lo, hi) is a canonical decimal (1-5 digits, no leading zero) within [min-v, max-v].
% local
% -spec dec_ok_p(string(), integer(), integer(), integer(), integer()) -> boolean().
dec_ok_p(S, Lo, Hi, MinV, MaxV) ->
    N = al_wrap((Hi - Lo)),
    case (N > 0) of
        true ->
            case (N =< 5) of
                true ->
                    case ((N =:= 1) orelse (not (al_at(S, Lo) =:= 48))) of
                        true ->
                            begin
                                V = dec_val(S, Lo, Hi, 0),
                                ((V >= MinV) andalso (V =< MaxV))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when ip[i..] completes a canonical IPv4 dotted quad.
% local
% -spec ipv4_octets_p(string(), integer(), integer(), integer()) -> boolean().
ipv4_octets_p(Ip, I, N, Parts) ->
    D = bytes_find_byte(Ip, I, 46),
    E = case (D < 0) of
        true -> N;
        false -> D
    end,
    case (not al_truthy(dec_ok_p(Ip, I, E, 0, 255))) of
        true -> nil;
        false -> case (D < 0) of
            true -> (Parts =:= 3);
            false -> case (Parts < 3) of
                true ->
                    ipv4_octets_p(Ip, al_wrap((D + 1)), N, al_wrap((Parts + 1)));
                false -> nil
            end
        end
    end.

%% True when ip is a canonical IPv4 dotted quad (no leading zeros), the only literal ACR TCP and TLS dial verbatim.
% -spec http_ipv4_literal_p(string()) -> boolean().
http_ipv4_literal_p(Ip) ->
    case (al_len(Ip) =< 15) of true -> ipv4_octets_p(Ip, 0, al_len(Ip), 0); false -> nil end.

%% True when every byte of s[i, hi) is an ASCII letter, digit or '.', plus '-'/'_' (reg-name) or ':' (v6).
% local
% -spec host_chars_p(string(), integer(), integer(), boolean()) -> boolean().
host_chars_p(S, I, Hi, V6) ->
    case (I >= Hi) of
        true -> true;
        false ->
            C = al_at(S, I),
            case (((C >= 48) andalso (C =< 57)) orelse
                ((C >= 97) andalso (C =< 122)) orelse
                ((C >= 65) andalso (C =< 90)) orelse
                (C =:= 46) orelse
                al_truthy(case al_truthy(V6) of
                    true -> (C =:= 58);
                    false -> ((C =:= 45) orelse (C =:= 95))
                end)) of
                true ->
                    host_chars_p(S, al_wrap((I + 1)), Hi, V6);
                false -> nil
            end
    end.

%% Split a "host[:port]" or "[v6][:port]" authority into (host . port) with brackets stripped and port 0 when
%% absent; host is "" when the authority is invalid (CTL, space, userinfo, path, bad port, or over 262 bytes).
% -spec http_authority_split(string()) -> {string(), integer()}.
http_authority_split(A) ->
    N = al_len(A),
    case ((N =:= 0) orelse (N > 262)) of
        true -> al_cons("", 0);
        false -> case (al_at(A, 0) =:= 91) of
            true -> Rb = bytes_find_byte(A, 0, 93),
            case (not ((Rb > 1) andalso al_truthy(host_chars_p(A, 1, Rb, true)))) of
                true -> al_cons("", 0);
                false -> case (al_wrap((Rb + 1)) =:= N) of
                    true -> al_cons(al_sub(A, 1, Rb), 0);
                    false -> case ((al_at(A, al_wrap((Rb + 1))) =:= 58) andalso
                        al_truthy(dec_ok_p(A, al_wrap((Rb + 2)), N, 1, 65535))) of
                        true -> al_cons(al_sub(A, 1, Rb), dec_val(A, al_wrap((Rb + 2)), N, 0));
                        false -> al_cons("", 0)
                    end
                end
            end;
            false -> C = bytes_find_byte(A, 0, 58),
            case (C < 0) of
                true -> al_cons(case al_truthy(host_chars_p(A, 0, N, nil)) of
    true -> A;
    false -> ""
end, 0);
                false -> case ((C > 0) andalso
                    al_truthy(host_chars_p(A, 0, C, nil)) andalso
                    al_truthy(dec_ok_p(A, al_wrap((C + 1)), N, 1, 65535))) of
                    true -> al_cons(al_sub(A, 0, C), dec_val(A, al_wrap((C + 1)), N, 0));
                    false -> al_cons("", 0)
                end
            end
        end
    end.

%% Write one request on an established TLS connection, read the response and close the connection.
% local
% !caps: !io
% -spec tls_exchange_once(acr_tls:tlsconnection(), string(), integer(), string(), string(), #{K => U} | nil, string(), integer()) -> httpclientresp() | nil.
tls_exchange_once(Conn, Host, Port, Method, ReqPath, Headers, Body, TimeoutMs) ->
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
    end.

%% True when method and request target are valid for one HTTP/1.1 request line.
% local
% -spec request_target_ok_p(string(), string()) -> boolean().
request_target_ok_p(Method, ReqPath) ->
    case is_list(Method) of
        true ->
            case al_truthy(http_token_range_p(Method, 0, al_len(Method))) of
                true ->
                    wire_atom_p(ReqPath);
                false -> nil
            end;
        false -> nil
    end.

%% Internal implementation of acr-https-fetch-pinned returning (? HttpClientResp).
% !caps: (!io !fs-ro)
% -spec https_fetch_pinned_impl(string(), integer(), string(), string(), #{K => U} | nil, string(), string(), integer()) -> httpclientresp() | nil.
https_fetch_pinned_impl(Host, Port, Method, Path, Headers, Body, ExpectedPub, TimeoutMs) ->
    ReqPath = case (is_list(Path) andalso (al_len(Path) > 0)) of
        true -> Path;
        false -> "/"
    end,
    case (not (al_truthy(request_target_ok_p(Method, ReqPath)) andalso
        al_truthy(wire_atom_p(Host)) andalso
        (al_len(ExpectedPub) =:= 32))) of
        true -> nil;
        false ->
            Conn = acr_tls:acr_tls_connect_pinned(Host, Port, ExpectedPub, TimeoutMs),
            case (Conn =:= nil orelse Conn =:= []) of
                true -> nil;
                false -> tls_exchange_once(Conn, Host, Port, Method, ReqPath, Headers, Body, TimeoutMs)
            end
    end.

%% Fail-closed acr-tls-connect-opts: a CA or client identity load that throws (non-PEM string read as a path,
%% NUL byte, missing or unreadable file) yields nil before any socket is opened instead of unwinding the caller.
% !caps: (!io !fs-ro !try)
% -spec tls_connect_safe(string(), integer(), string(), #{atom() => string()}) -> acr_tls:tlsconnection() | nil.
tls_connect_safe(Host, Port, Sni, Opts) ->
    R = al_try(fun() -> acr_tls:acr_tls_connect_opts(Host, Port, Sni, Opts) end),
    case ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% One-shot DNS-rebind-safe HTTPS: dials the canonical IPv4 dial-ip verbatim while sending the non-empty DNS name
%% sni as TLS server name (and as the default Host). tls-opts are acr-tls-connect-opts options that must carry a
%% 32-byte 'pin or a 'ca-pem (checked against sni) and never 'insecure-skip-verify; returns nil (never throws) on
%% bad input before connecting, on an unloadable 'ca-pem or client identity, or on any TLS/HTTP failure.
% !caps: (!io !fs-ro !try)
% -spec https_fetch_dial_impl(string(), integer(), string(), string(), string(), #{K => U} | nil, string(), #{atom() => string()}, integer()) -> httpclientresp() | nil.
https_fetch_dial_impl(DialIp, Port, Sni, Method, Path, Headers, Body, TlsOpts, TimeoutMs) ->
    ReqPath = case (is_list(Path) andalso (al_len(Path) > 0)) of
        true -> Path;
        false -> "/"
    end,
    Pin = al_map_get_or(TlsOpts, pin, ""),
    case (not (al_truthy(request_target_ok_p(Method, ReqPath)) andalso
        al_truthy(http_ipv4_literal_p(DialIp)) andalso
        (Port > 0) andalso
        (Port =< 65535) andalso
        (al_len(Sni) > 0) andalso
        (http_authority_split(Sni) =:= al_cons(Sni, 0)) andalso
        (al_map_get_or(TlsOpts, 'insecure-skip-verify', "false") =:= "false") andalso
        ((al_len(Pin) =:= 32) orelse
            ((Pin =:= "") andalso (al_len(al_map_get_or(TlsOpts, 'ca-pem', "")) > 0))))) of
        true -> nil;
        false ->
            Conn = tls_connect_safe(DialIp, Port, Sni, al_put(TlsOpts, 'timeout-ms', al_str(TimeoutMs))),
            case (Conn =:= nil orelse Conn =:= []) of
                true -> nil;
                false -> tls_exchange_once(Conn, Sni, Port, Method, ReqPath, Headers, Body, TimeoutMs)
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

