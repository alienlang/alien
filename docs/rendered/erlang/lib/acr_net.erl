% [Alien pure view (erlang) | 95 fns, 0 structs | 55 effectful]
-module(acr_net).
-export([acr_monotonic_ns/0, acr_tcp_listen_opt/1, acr_tcp_accept_opt/2, acr_tcp_connect_opt/3, acr_tcp_read_opt/3, acr_tcp_write_opt/3, acr_tcp_listen_reuseport_opt/1, acr_tcp_listen_reuseport/1, acr_tcp6_listen_opt/1, acr_tcp6_connect_opt/3, acr_tcp6_listen_reuseport_opt/1, acr_tcp6_listen_reuseport/1, acr_udp_bind_opt/2, acr_udp_send_to_opt/5, acr_udp_recv_from_opt/3, acr_tcp_listen/1, acr_tcp_accept/2, acr_tcp_connect/3, acr_tcp_read/3, acr_tcp_write/3, acr_tcp_close/1, acr_tcp6_listen/1, acr_tcp6_connect/3, acr_udp_bind/2, acr_udp_send_to/5, acr_udp_recv_from/3, acr_udp_close/1, acr_dns_query_server/5, acr_dns_resolve/2, acr_net_sendfile/5, acr_net_sendfile_with_head/6, acr_net_sendfile_status/6, acr_net_splice/4, acr_net_uring_probe/0]).
-export_type([fdport/0, udpdatagram/0, parseposval/0, dnsparsedresp/0, xferspec/0]).

%% Bound socket descriptor and port pair returned by TCP/UDP listen and bind calls.
-type fdport() :: {integer(), integer()}.

%% UDP datagram list carrying payload string, peer IP string, and peer port integer.
-type udpdatagram() :: {string(), {string(), list(integer())}}.

%% Numeric scanner result pairing next byte offset (or run start) with parsed value (or run length).
-type parseposval() :: {integer(), integer()}.

%% Parsed RFC-1035 DNS response pairing status symbol 'ok with resolved IP strings.
-type dnsparsedresp() :: {atom(), list(string())}.

%% Zero-copy transfer spec #(op path a b head): __acr_rt_tcp_sendfile takes op 1 (write head, then
%% sendfile b bytes of path from offset a); __acr_rt_tcp_write accepts op 2 (splice b bytes from TCP
%% handle a) and op 3 (probe io_uring) in place of bytes.
-type xferspec() :: {integer(), string(), integer(), integer(), string()}.

% module acr_net

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp_listen(integer()) -> fdport() | nil.
a___acr_rt_tcp_listen(Port) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> al_cons(Port, 0)
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_accept) lfd timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp_accept(integer(), integer()) -> integer() | nil.
a___acr_rt_tcp_accept(Lfd, TimeoutMs) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> case (TimeoutMs < 0) of
            true -> Lfd;
            false -> 0
        end
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_connect) host port timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp_connect(string(), integer(), integer()) -> integer() | nil.
a___acr_rt_tcp_connect(Host, Port, TimeoutMs) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> case (is_list(Host) andalso (TimeoutMs >= -1)) of
            true -> Port;
            false -> 0
        end
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_read) fd max-bytes timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp_read(integer(), integer(), integer()) -> string() | nil.
a___acr_rt_tcp_read(Fd, MaxBytes, TimeoutMs) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> case ((Fd >= 0) andalso (MaxBytes >= 0) andalso (TimeoutMs >= -1)) of
            true -> "";
            false -> nil
        end
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_write) fd data timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp_write(integer(), string() | xferspec(), integer()) -> integer() | nil.
a___acr_rt_tcp_write(Fd, Data, TimeoutMs) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> case ((Fd >= 0) andalso is_list(Data) andalso (TimeoutMs >= -1)) of
            true -> 0;
            false -> nil
        end
    end.

%% Non-inlinable file transfer hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_sendfile) fd
%% spec timeout-ms). It opens paths, so acr-pass requires it (and so every caller) to hold !io and !fs-ro.
% local
% !caps: (!io !fs-ro)
% -spec a___acr_rt_tcp_sendfile(integer(), xferspec(), integer()) -> integer() | nil.
a___acr_rt_tcp_sendfile(Fd, Spec, TimeoutMs) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> case ((Fd >= 0) andalso (al_at(Spec, 0) =:= 1) andalso (TimeoutMs >= -1)) of
            true -> 0;
            false -> nil
        end
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp_close(integer()) -> boolean().
a___acr_rt_tcp_close(Fd) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> (Fd >= 0)
    end.

%% Non-inlinable clock hook rewritten to the ACR CLOCK_MONOTONIC runtime routine.
% local
% !caps: !io
% -spec a___acr_rt_monotonic_ns(integer()) -> integer().
a___acr_rt_monotonic_ns(Unused) ->
    al_wrap((sys_time_ns() + Unused)).

%% Returns monotonic nanoseconds for idle expiry and deadlines, never wall-clock time.
% !caps: !io
% -spec acr_monotonic_ns() -> integer().
acr_monotonic_ns() ->
    a___acr_rt_monotonic_ns(0).

%% Non-inlinable hook stub for SO_REUSEPORT IPv4 TCP listen.
% local
% !caps: !io
% -spec a___acr_rt_tcp_listen_reuseport(integer()) -> fdport() | nil.
a___acr_rt_tcp_listen_reuseport(Port) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> al_cons(Port, 0)
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_listen) port).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp6_listen(integer()) -> fdport() | nil.
a___acr_rt_tcp6_listen(Port) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> al_cons(Port, 0)
    end.

%% Non-inlinable hook stub for SO_REUSEPORT IPv6 TCP listen.
% local
% !caps: !io
% -spec a___acr_rt_tcp6_listen_reuseport(integer()) -> fdport() | nil.
a___acr_rt_tcp6_listen_reuseport(Port) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> al_cons(Port, 0)
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_connect) host port timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp6_connect(string(), integer(), integer()) -> integer() | nil.
a___acr_rt_tcp6_connect(Host, Port, TimeoutMs) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> case (is_list(Host) andalso (TimeoutMs >= -1)) of
            true -> Port;
            false -> 0
        end
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_bind) host port).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_udp_bind(string(), integer()) -> fdport() | nil.
a___acr_rt_udp_bind(Host, Port) ->
    _T = sys_time_ns(),
    case ((_T =:= 0) orelse (not is_list(Host))) of
        true -> nil;
        false -> al_cons(Port, 0)
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_to) fd host port data timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_udp_send_to(integer(), string(), integer(), string(), integer()) -> integer() | nil.
a___acr_rt_udp_send_to(Fd, Host, Port, Data, TimeoutMs) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> case ((Fd >= 0) andalso
            is_list(Host) andalso
            (Port > 0) andalso
            is_list(Data) andalso
            (TimeoutMs >= -1)) of
            true -> 0;
            false -> nil
        end
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_from) fd max-bytes timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_udp_recv_from(integer(), integer(), integer()) -> udpdatagram() | nil.
a___acr_rt_udp_recv_from(Fd, MaxBytes, TimeoutMs) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> case ((Fd >= 0) andalso (MaxBytes >= 0) andalso (TimeoutMs >= -1)) of
            true -> ["" | ["" | [0]]];
            false -> nil
        end
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_close) fd).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_udp_close(integer()) -> boolean().
a___acr_rt_udp_close(Fd) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> (Fd >= 0)
    end.

%% Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
%% Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
% !caps: !io
% -spec acr_tcp_listen_opt(integer()) -> fdport() | nil.
acr_tcp_listen_opt(Port) ->
    a___acr_rt_tcp_listen(Port).

%% Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
%% Strict Wave-T7 nullable variant returning (? i64).
% !caps: !io
% -spec acr_tcp_accept_opt(integer(), integer()) -> integer() | nil.
acr_tcp_accept_opt(Lfd, TimeoutMs) ->
    a___acr_rt_tcp_accept(Lfd, TimeoutMs).

%% Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
%% Strict Wave-T7 nullable variant returning (? i64).
% !caps: !io
% -spec acr_tcp_connect_opt(string(), integer(), integer()) -> integer() | nil.
acr_tcp_connect_opt(Host, Port, TimeoutMs) ->
    a___acr_rt_tcp_connect(Host, Port, TimeoutMs).

%% Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
%% Strict Wave-T7 nullable variant returning (? str) ("" on EOF, nil on timeout/error).
% !caps: !io
% -spec acr_tcp_read_opt(integer(), integer(), integer()) -> string() | nil.
acr_tcp_read_opt(Fd, MaxBytes, TimeoutMs) ->
    a___acr_rt_tcp_read(Fd, MaxBytes, TimeoutMs).

%% Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
%% Strict Wave-T7 nullable variant returning (? i64).
% !caps: !io
% -spec acr_tcp_write_opt(integer(), string(), integer()) -> integer() | nil.
acr_tcp_write_opt(Fd, Data, TimeoutMs) ->
    a___acr_rt_tcp_write(Fd, Data, TimeoutMs).

%% Listen on IPv4 TCP with SO_REUSEPORT, allowing multiple sockets on the same port.
%% Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
% !caps: !io
% -spec acr_tcp_listen_reuseport_opt(integer()) -> fdport() | nil.
acr_tcp_listen_reuseport_opt(Port) ->
    a___acr_rt_tcp_listen_reuseport(Port).

%% Listen on IPv4 TCP with SO_REUSEPORT (gradual result).
% !caps: !io
% -spec acr_tcp_listen_reuseport(integer()) -> R.
acr_tcp_listen_reuseport(Port) ->
    V = case (0 =:= 1) of
        true -> compat;
        false -> a___acr_rt_tcp_listen_reuseport(Port)
    end,
    V.

%% Listen on IPv6 TCP [::1]:port (or [::]:abs(port) when port < 0; 0 picks an ephemeral port).
%% Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
% !caps: !io
% -spec acr_tcp6_listen_opt(integer()) -> fdport() | nil.
acr_tcp6_listen_opt(Port) ->
    a___acr_rt_tcp6_listen(Port).

%% Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
%% Strict Wave-T7 nullable variant returning (? i64).
% !caps: !io
% -spec acr_tcp6_connect_opt(string(), integer(), integer()) -> integer() | nil.
acr_tcp6_connect_opt(Host, Port, TimeoutMs) ->
    a___acr_rt_tcp6_connect(Host, Port, TimeoutMs).

%% Listen on IPv6 TCP with SO_REUSEPORT, allowing multiple sockets on the same port.
%% Strict Wave-T7 nullable variant.
% !caps: !io
% -spec acr_tcp6_listen_reuseport_opt(integer()) -> fdport() | nil.
acr_tcp6_listen_reuseport_opt(Port) ->
    a___acr_rt_tcp6_listen_reuseport(Port).

%% Listen on IPv6 TCP with SO_REUSEPORT (gradual result).
% !caps: !io
% -spec acr_tcp6_listen_reuseport(integer()) -> R.
acr_tcp6_listen_reuseport(Port) ->
    V = case (0 =:= 1) of
        true -> compat;
        false -> a___acr_rt_tcp6_listen_reuseport(Port)
    end,
    V.

%% Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
%% Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
% !caps: !io
% -spec acr_udp_bind_opt(string(), integer()) -> fdport() | nil.
acr_udp_bind_opt(Host, Port) ->
    a___acr_rt_udp_bind(Host, Port).

%% Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
%% Strict Wave-T7 nullable variant returning (? i64).
% !caps: !io
% -spec acr_udp_send_to_opt(integer(), string(), integer(), string(), integer()) -> integer() | nil.
acr_udp_send_to_opt(Fd, Host, Port, Data, TimeoutMs) ->
    a___acr_rt_udp_send_to(Fd, Host, Port, Data, TimeoutMs).

%% Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
%% Strict Wave-T7 nullable variant returning (? (pair str (pair str (list i64)))).
% !caps: !io
% -spec acr_udp_recv_from_opt(integer(), integer(), integer()) -> udpdatagram() | nil.
acr_udp_recv_from_opt(Fd, MaxBytes, TimeoutMs) ->
    a___acr_rt_udp_recv_from(Fd, MaxBytes, TimeoutMs).

%% Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
%% Returns (cons listener-fd bound-port) on success, or nil on error.
% !caps: !io
% -spec acr_tcp_listen(integer()) -> R.
acr_tcp_listen(Port) ->
    V = case (0 =:= 1) of
        true -> compat;
        false -> a___acr_rt_tcp_listen(Port)
    end,
    V.

%% Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
%% Returns client fd on success, or nil on timeout/error.
% !caps: !io
% -spec acr_tcp_accept(integer(), integer()) -> R.
acr_tcp_accept(Lfd, TimeoutMs) ->
    V = case (0 =:= 1) of
        true -> compat;
        false -> a___acr_rt_tcp_accept(Lfd, TimeoutMs)
    end,
    V.

%% Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
%% Returns connected client fd on success, or nil on timeout/error.
% !caps: !io
% -spec acr_tcp_connect(string(), integer(), integer()) -> R.
acr_tcp_connect(Host, Port, TimeoutMs) ->
    V = case (0 =:= 1) of
        true -> compat;
        false -> a___acr_rt_tcp_connect(Host, Port, TimeoutMs)
    end,
    V.

%% Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
%% Returns a string ("" on EOF), or nil on timeout/error.
% !caps: !io
% -spec acr_tcp_read(integer(), integer(), integer()) -> R.
acr_tcp_read(Fd, MaxBytes, TimeoutMs) ->
    V = case (0 =:= 1) of
        true -> compat;
        false -> a___acr_rt_tcp_read(Fd, MaxBytes, TimeoutMs)
    end,
    V.

%% Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
%% Returns total bytes written on success, or nil on timeout/error.
% !caps: !io
% -spec acr_tcp_write(integer(), string(), integer()) -> R.
acr_tcp_write(Fd, Data, TimeoutMs) ->
    V = case (0 =:= 1) of
        true -> compat;
        false -> a___acr_rt_tcp_write(Fd, Data, TimeoutMs)
    end,
    V.

%% Remove TCP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
% !caps: !io
% -spec acr_tcp_close(integer()) -> boolean().
acr_tcp_close(Fd) ->
    a___acr_rt_tcp_close(Fd).

%% Listen on IPv6 TCP [::1]:port (or [::]:abs(port) when port < 0; 0 picks an ephemeral port).
%% Returns (cons listener-fd bound-port) on success, or nil on error.
% !caps: !io
% -spec acr_tcp6_listen(integer()) -> R.
acr_tcp6_listen(Port) ->
    V = case (0 =:= 1) of
        true -> compat;
        false -> a___acr_rt_tcp6_listen(Port)
    end,
    V.

%% Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
%% Returns connected client fd on success, or nil on timeout/error.
% !caps: !io
% -spec acr_tcp6_connect(string(), integer(), integer()) -> R.
acr_tcp6_connect(Host, Port, TimeoutMs) ->
    V = case (0 =:= 1) of
        true -> compat;
        false -> a___acr_rt_tcp6_connect(Host, Port, TimeoutMs)
    end,
    V.

%% Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
%% Returns (cons fd bound-port) on success, or nil on error.
% !caps: !io
% -spec acr_udp_bind(string(), integer()) -> R.
acr_udp_bind(Host, Port) ->
    V = case (0 =:= 1) of
        true -> compat;
        false -> a___acr_rt_udp_bind(Host, Port)
    end,
    V.

%% Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
%% Returns bytes sent on success, or nil on timeout/error.
% !caps: !io
% -spec acr_udp_send_to(integer(), string(), integer(), string(), integer()) -> R.
acr_udp_send_to(Fd, Host, Port, Data, TimeoutMs) ->
    V = case (0 =:= 1) of
        true -> compat;
        false -> a___acr_rt_udp_send_to(Fd, Host, Port, Data, TimeoutMs)
    end,
    V.

%% Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
%% Returns (list payload-str peer-ip-str peer-port) on success, or nil on timeout/error.
% !caps: !io
% -spec acr_udp_recv_from(integer(), integer(), integer()) -> R.
acr_udp_recv_from(Fd, MaxBytes, TimeoutMs) ->
    V = case (0 =:= 1) of
        true -> compat;
        false -> a___acr_rt_udp_recv_from(Fd, MaxBytes, TimeoutMs)
    end,
    V.

%% Remove UDP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
% !caps: !io
% -spec acr_udp_close(integer()) -> boolean().
acr_udp_close(Fd) ->
    a___acr_rt_udp_close(Fd).

%% Parse one decimal IPv4 octet starting at pos, returning (cons next-pos val) or nil.
% local
% -spec ipv4_parse_oct(string(), integer(), integer(), integer(), integer()) -> parseposval() | nil.
ipv4_parse_oct(S, Pos, N, Acc, Nd) ->
    case (Pos >= N) of
        true ->
            case (Nd > 0) of
                true -> al_cons(Pos, Acc);
                false -> nil
            end;
        false ->
            C = al_at(S, Pos),
            case ((C >= 48) andalso (C =< 57)) of
                true -> Nv = al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48)))),
                case ((Nv > 255) orelse (Nd >= 3)) of
                    true -> nil;
                    false -> ipv4_parse_oct(S, al_wrap((Pos + 1)), N, Nv, al_wrap((Nd + 1)))
                end;
                false -> case (Nd > 0) of
                    true -> al_cons(Pos, Acc);
                    false -> nil
                end
            end
    end.

%% Check whether s[pos..n) consists of rem remaining dotted-decimal IPv4 octets.
% local
% -spec ipv4_lit_loop(string(), integer(), integer(), integer()) -> boolean().
ipv4_lit_loop(S, Pos, N, Oct) ->
    R = ipv4_parse_oct(S, Pos, N, 0, 0),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false ->
            Npos = al_car(R),
            case (Oct =:= 3) of
                true -> (Npos =:= N);
                false -> case ((Npos < N) andalso (al_at(S, Npos) =:= 46)) of
                    true -> ipv4_lit_loop(S, al_wrap((Npos + 1)), N, al_wrap((Oct + 1)));
                    false -> nil
                end
            end
    end.

%% Return t iff s is a valid dotted-decimal IPv4 literal (e.g. "127.0.0.1").
% local
% -spec ipv4_literal_p(string()) -> boolean().
ipv4_literal_p(S) ->
    N = al_len(S),
    case ((N < 7) orelse (N > 15)) of
        true -> nil;
        false -> ipv4_lit_loop(S, 0, N, 0)
    end.

%% Return t iff byte c is an ASCII hexadecimal digit.
% local
% -spec hex_digit_p(integer()) -> boolean().
hex_digit_p(C) ->
    (((C >= 48) andalso (C =< 57)) orelse
        ((C >= 97) andalso (C =< 102)) orelse
        ((C >= 65) andalso (C =< 70))).

%% Scan 1..4 hex digits starting at pos, returning (cons next-pos count) or nil if > 4 digits.
% local
% -spec ipv6_scan_hex(string(), integer(), integer(), integer()) -> parseposval() | nil.
ipv6_scan_hex(S, Pos, N, Nd) ->
    case (Pos >= N) of
        true -> case (Nd > 0) of
            true -> al_cons(Pos, Nd);
            false -> nil
        end;
        false -> case al_truthy(hex_digit_p(al_at(S, Pos))) of
            true -> case (Nd >= 4) of
                true -> nil;
                false -> ipv6_scan_hex(S, al_wrap((Pos + 1)), N, al_wrap((Nd + 1)))
            end;
            false -> case (Nd > 0) of
                true -> al_cons(Pos, Nd);
                false -> nil
            end
        end
    end.

%% Validate IPv6 groups starting at pos with ng groups seen and has-dc tracking "::".
% local
% -spec ipv6_lit_loop(string(), integer(), integer(), integer(), boolean()) -> boolean().
ipv6_lit_loop(S, Pos, N, Ng, HasDc) ->
    case (Pos >= N) of
        true -> case al_truthy(HasDc) of
            true -> (Ng < 8);
            false -> (Ng =:= 8)
        end;
        false -> case (Ng >= 8) of
            true -> nil;
            false -> R = ipv6_scan_hex(S, Pos, N, 0),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false ->
                    Npos = al_car(R),
                    case ((Npos < N) andalso (al_at(S, Npos) =:= 46)) of
                        true -> case ((Ng > 0) orelse al_truthy(HasDc)) of
                            true ->
                                case (Ng =< 6) of
                                    true ->
                                        case al_truthy(ipv4_literal_p(al_sub(S, Pos, N))) of
                                            true ->
                                                case al_truthy(HasDc) of
                                                    true -> (al_wrap((Ng + 2)) < 8);
                                                    false -> (al_wrap((Ng + 2)) =:= 8)
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                        false -> case (Npos =:= N) of
                            true -> case al_truthy(HasDc) of
                                true -> (al_wrap((Ng + 1)) < 8);
                                false -> (al_wrap((Ng + 1)) =:= 8)
                            end;
                            false -> case (not (al_at(S, Npos) =:= 58)) of
                                true -> nil;
                                false -> case (al_wrap((Npos + 1)) =:= N) of
                                    true -> nil;
                                    false -> case (al_at(S, al_wrap((Npos + 1))) =:= 58) of
                                        true -> case al_truthy(HasDc) of
                                            true -> nil;
                                            false -> ipv6_lit_loop(S, al_wrap((Npos + 2)), N, al_wrap((Ng + 1)), true)
                                        end;
                                        false -> ipv6_lit_loop(S, al_wrap((Npos + 1)), N, al_wrap((Ng + 1)), HasDc)
                                    end
                                end
                            end
                        end
                    end
            end
        end
    end.

%% Return t iff s is a valid IPv6 literal (full, compressed ::, or IPv4-mapped).
% local
% -spec ipv6_literal_p(string()) -> boolean().
ipv6_literal_p(S) ->
    N = al_len(S),
    case ((N < 2) orelse (N > 45)) of
        true -> nil;
        false -> case (al_at(S, 0) =:= 58) of
            true -> case (al_at(S, 1) =:= 58) of
                true -> ipv6_lit_loop(S, 2, N, 0, true);
                false -> nil
            end;
            false -> ipv6_lit_loop(S, 0, N, 0, nil)
        end
    end.

%% Collect the decimal octet values of a validated dotted-decimal IPv4 literal s[pos..n).
% local
% -spec ipv4_octets(string(), integer(), integer(), list(integer())) -> list(integer()).
ipv4_octets(S, Pos, N, Acc) ->
    R = ipv4_parse_oct(S, Pos, N, 0, 0),
    case (R =:= nil orelse R =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Npos = al_car(R),
            Acc1 = al_cons(al_cdr(R), Acc),
            case (Npos < N) of
                true -> ipv4_octets(S, al_wrap((Npos + 1)), N, Acc1);
                false -> lists:reverse(Acc1)
            end
    end.

%% Safely read a file via ACR dirty-pool read-file, returning "" on I/O error.
% local
% !caps: (!fs-ro !try)
% -spec dns_read_file_safe(string()) -> string().
dns_read_file_safe(Path) ->
    R = al_try(fun() -> read_file(Path) end),
    case ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso
        (al_at(R, 0) =:= ok) andalso
        is_list(al_at(R, 1))) of
        true -> al_at(R, 1);
        false -> ""
    end.

%% Return t iff byte c is horizontal whitespace (space, tab, or CR).
% local
% -spec dns_ws_p(integer()) -> boolean().
dns_ws_p(C) ->
    ((C =:= 32) orelse (C =:= 9) orelse (C =:= 13)).

%% Skip horizontal whitespace in s[pos..end).
% local
% -spec dns_skip_ws(string(), integer(), integer()) -> integer().
dns_skip_ws(S, Pos, End) ->
    case ((Pos >= End) orelse (not al_truthy(dns_ws_p(al_at(S, Pos))))) of
        true -> Pos;
        false -> dns_skip_ws(S, al_wrap((Pos + 1)), End)
    end.

%% Scan one non-whitespace token in s[pos..end).
% local
% -spec dns_scan_tok(string(), integer(), integer()) -> integer().
dns_scan_tok(S, Pos, End) ->
    case ((Pos >= End) orelse al_truthy(dns_ws_p(al_at(S, Pos)))) of
        true -> Pos;
        false -> dns_scan_tok(S, al_wrap((Pos + 1)), End)
    end.

%% Find the comment cutoff (# or optionally ;) within s[pos..end).
% local
% -spec dns_strip_comment(string(), integer(), integer(), boolean()) -> integer().
dns_strip_comment(S, Pos, End, SemiP) ->
    case (Pos >= End) of
        true -> End;
        false ->
            C = al_at(S, Pos),
            case ((C =:= 35) orelse (al_truthy(SemiP) andalso (C =:= 59))) of
                true -> Pos;
                false -> dns_strip_comment(S, al_wrap((Pos + 1)), End, SemiP)
            end
    end.

%% Split s[pos..end) on horizontal whitespace into a list of non-empty tokens.
% local
% -spec dns_split_ws(string(), integer(), integer(), list(string())) -> list(string()).
dns_split_ws(S, Pos, End, Acc) ->
    P0 = dns_skip_ws(S, Pos, End),
    case (P0 >= End) of
        true -> lists:reverse(Acc);
        false ->
            P1 = dns_scan_tok(S, P0, End),
            dns_split_ws(S, P1, End, al_cons(al_sub(S, P0, P1), Acc))
    end.

%% Find the next newline byte (10) in s[pos..n), returning n if none.
% local
% -spec dns_find_nl(string(), integer(), integer()) -> integer().
dns_find_nl(S, Pos, N) ->
    Idx = bytes_find_byte(S, Pos, 10),
    case (Idx < 0) of
        true -> N;
        false -> Idx
    end.

%% Return t iff string x already appears in xs.
% local
% -spec dns_str_mem_p(string(), list(string())) -> boolean().
dns_str_mem_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> dns_str_mem_p(X, al_cdr(Xs))
        end
    end.

%% Return t iff any hostname token in names matches target-lc case-insensitively.
% local
% -spec dns_host_match_p(string(), list(string())) -> boolean().
dns_host_match_p(TargetLc, Names) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false -> case (TargetLc =:= string:lowercase(al_car(Names))) of
            true -> true;
            false -> dns_host_match_p(TargetLc, al_cdr(Names))
        end
    end.

%% Scan /etc/hosts lines collecting all IP addresses matching target-lc.
% local
% -spec dns_hosts_loop(string(), integer(), integer(), string(), list(string())) -> list(string()).
dns_hosts_loop(Txt, Pos, N, TargetLc, Acc) ->
    case (Pos >= N) of
        true -> lists:reverse(Acc);
        false ->
            Nl = dns_find_nl(Txt, Pos, N),
            Lim = dns_strip_comment(Txt, Pos, Nl, nil),
            Toks = dns_split_ws(Txt, Pos, Lim, nil),
            NextPos = case (Nl < N) of
                true -> al_wrap((Nl + 1));
                false -> N
            end,
            case ((is_list(Toks) andalso Toks =/= []) andalso
                al_pairp(al_cdr(Toks)) andalso
                (al_truthy(ipv4_literal_p(al_car(Toks))) orelse al_truthy(ipv6_literal_p(al_car(Toks)))) andalso
                al_truthy(dns_host_match_p(TargetLc, al_cdr(Toks))) andalso
                (not al_truthy(dns_str_mem_p(al_car(Toks), Acc)))) of
                true -> dns_hosts_loop(Txt, NextPos, N, TargetLc, al_cons(al_car(Toks), Acc));
                false -> dns_hosts_loop(Txt, NextPos, N, TargetLc, Acc)
            end
    end.

%% Look up host in /etc/hosts via ACR dirty read-file, returning matching IP strings or nil.
% local
% !caps: (!fs-ro !try)
% -spec dns_lookup_hosts(string()) -> list(string()).
dns_lookup_hosts(Host) ->
    Txt = dns_read_file_safe("/etc/hosts"),
    case (al_len(Txt) =:= 0) of
        true -> nil;
        false -> dns_hosts_loop(Txt, 0, al_len(Txt), string:lowercase(Host), nil)
    end.

%% Scan /etc/resolv.conf lines collecting valid nameserver IP strings.
% local
% -spec dns_resolv_loop(string(), integer(), integer(), list(string())) -> list(string()).
dns_resolv_loop(Txt, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> lists:reverse(Acc);
        false ->
            Nl = dns_find_nl(Txt, Pos, N),
            Lim = dns_strip_comment(Txt, Pos, Nl, true),
            Toks = dns_split_ws(Txt, Pos, Lim, nil),
            NextPos = case (Nl < N) of
                true -> al_wrap((Nl + 1));
                false -> N
            end,
            case ((is_list(Toks) andalso Toks =/= []) andalso
                al_pairp(al_cdr(Toks)) andalso
                (al_car(Toks) =:= "nameserver") andalso
                (al_truthy(ipv4_literal_p(al_nth(1, Toks))) orelse al_truthy(ipv6_literal_p(al_nth(1, Toks)))) andalso
                (not al_truthy(dns_str_mem_p(al_nth(1, Toks), Acc)))) of
                true -> dns_resolv_loop(Txt, NextPos, N, al_cons(al_nth(1, Toks), Acc));
                false -> dns_resolv_loop(Txt, NextPos, N, Acc)
            end
    end.

%% Parse nameserver IPs from /etc/resolv.conf via ACR dirty read-file.
% local
% !caps: (!fs-ro !try)
% -spec dns_parse_resolv_conf() -> list(string()).
dns_parse_resolv_conf() ->
    Txt = dns_read_file_safe("/etc/resolv.conf"),
    case (al_len(Txt) =:= 0) of
        true -> nil;
        false -> dns_resolv_loop(Txt, 0, al_len(Txt), nil)
    end.

%% Encode an unsigned 16-bit integer as a 2-byte big-endian string.
% local
% -spec dns_u16_bytes(integer()) -> string().
dns_u16_bytes(V) ->
    bytes_concat([bytes_byte(((V bsr 8) band 255)), bytes_byte((V band 255))]).

%% Read an unsigned 16-bit big-endian integer from pkt at byte offset off.
% local
% -spec dns_read_u16(string(), integer()) -> integer().
dns_read_u16(Pkt, Off) ->
    (al_wrap((al_at(Pkt, Off) bsl 8)) bor al_at(Pkt, al_wrap((Off + 1)))).

%% Encode dot-separated hostname labels into RFC-1035 wire QNAME chunks.
% local
% -spec dns_encode_labels(string(), integer(), integer(), list(string())) -> string() | nil.
dns_encode_labels(S, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> bytes_concat(lists:reverse(al_cons(bytes_byte(0), Acc)));
        false ->
            Dot0 = bytes_find_byte(S, Pos, 46),
            Dot = case ((Dot0 >= 0) andalso (Dot0 < N)) of
                true -> Dot0;
                false -> -1
            end,
            End = case (Dot < 0) of
                true -> N;
                false -> Dot
            end,
            Llen = al_wrap((End - Pos)),
            case ((Llen =< 0) orelse (Llen > 63)) of
                true -> nil;
                false ->
                    Acc1 = [al_sub(S, Pos, End) | al_cons(bytes_byte(Llen), Acc)],
                    case (Dot < 0) of
                        true -> bytes_concat(lists:reverse(al_cons(bytes_byte(0), Acc1)));
                        false -> dns_encode_labels(S, al_wrap((Dot + 1)), N, Acc1)
                    end
            end
    end.

%% Encode host into an RFC-1035 wire QNAME, returning nil on invalid hostname or empty labels.
% local
% -spec dns_encode_qname(string()) -> string() | nil.
dns_encode_qname(Host) ->
    N0 = al_len(Host),
    N = case ((N0 > 0) andalso (al_at(Host, al_wrap((N0 - 1))) =:= 46)) of
        true -> al_wrap((N0 - 1));
        false -> N0
    end,
    case ((N =< 0) orelse (N > 253) orelse (al_at(Host, al_wrap((N - 1))) =:= 46)) of
        true -> nil;
        false -> dns_encode_labels(Host, 0, N, nil)
    end.

%% Build a complete RFC-1035 standard recursive DNS query packet (RD=1, QDCOUNT=1).
% local
% -spec dns_build_query(integer(), string(), integer()) -> string() | nil.
dns_build_query(Txid, Host, Qtype) ->
    Qname = dns_encode_qname(Host),
    case (Qname =:= nil orelse Qname =:= []) of
        true -> nil;
        false ->
            bytes_concat(
                [
                    dns_u16_bytes(Txid),
                    dns_u16_bytes(256),
                    dns_u16_bytes(1),
                    dns_u16_bytes(0),
                    dns_u16_bytes(0),
                    dns_u16_bytes(0),
                    Qname,
                    dns_u16_bytes(Qtype),
                    dns_u16_bytes(1)
                ]
            )
    end.

%% Validate a DNS name chain at off (>= 12, outside header) with bounded compression jumps (max 16).
% local
% -spec dns_validate_name(string(), integer(), integer(), integer()) -> boolean().
dns_validate_name(Pkt, Off, Plen, Jumps) ->
    case ((Off < 12) orelse (Off >= Plen) orelse (Jumps > 16)) of
        true -> nil;
        false -> B = al_at(Pkt, Off),
        case (B =:= 0) of
            true -> true;
            false -> case ((B band 192) =:= 192) of
                true -> case (al_wrap((Off + 1)) >= Plen) of
                    true -> nil;
                    false ->
                        Ptr = (al_wrap(((B band 63) bsl 8)) bor al_at(Pkt, al_wrap((Off + 1)))),
                        dns_validate_name(Pkt, Ptr, Plen, al_wrap((Jumps + 1)))
                end;
                false -> case ((B band 192) =:= 0) of
                    true -> Next = al_wrap((al_wrap((Off + 1)) + B)),
                    case (Next > Plen) of
                        true -> nil;
                        false -> dns_validate_name(Pkt, Next, Plen, Jumps)
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Skip an RFC-1035 domain name (handling 0xC0 compression pointers safely), returning next offset or -1.
% local
% -spec dns_skip_name(string(), integer(), integer(), integer()) -> integer().
dns_skip_name(Pkt, Off, Plen, Jumps) ->
    case ((Off < 12) orelse (Off >= Plen) orelse (Jumps > 16)) of
        true -> -1;
        false -> B = al_at(Pkt, Off),
        case (B =:= 0) of
            true -> al_wrap((Off + 1));
            false -> case ((B band 192) =:= 192) of
                true -> case (al_wrap((Off + 1)) >= Plen) of
                    true -> -1;
                    false ->
                        Ptr = (al_wrap(((B band 63) bsl 8)) bor al_at(Pkt, al_wrap((Off + 1)))),
                        case al_truthy(dns_validate_name(Pkt, Ptr, Plen, al_wrap((Jumps + 1)))) of
                            true -> al_wrap((Off + 2));
                            false -> -1
                        end
                end;
                false -> case ((B band 192) =:= 0) of
                    true -> Next = al_wrap((al_wrap((Off + 1)) + B)),
                    case (Next > Plen) of
                        true -> -1;
                        false -> dns_skip_name(Pkt, Next, Plen, Jumps)
                    end;
                    false -> -1
                end
            end
        end
    end.

%% Skip rem DNS question entries starting at off, returning next offset or -1 on error.
% local
% -spec dns_skip_questions(string(), integer(), integer(), integer()) -> integer().
dns_skip_questions(Pkt, Off, Plen, Rem) ->
    case (Rem =< 0) of
        true -> Off;
        false ->
            Off1 = dns_skip_name(Pkt, Off, Plen, 0),
            case ((Off1 < 0) orelse (al_wrap((Off1 + 4)) > Plen)) of
                true -> -1;
                false -> dns_skip_questions(Pkt, al_wrap((Off1 + 4)), Plen, al_wrap((Rem - 1)))
            end
    end.

%% Format 4 bytes of A-record RDATA at pkt[off..off+4) as dotted-decimal IPv4 string.
% local
% -spec dns_fmt_ipv4_rdata(string(), integer()) -> string().
dns_fmt_ipv4_rdata(Pkt, Off) ->
    (al_str(al_at(Pkt, Off)) ++ "." ++ al_str(al_at(Pkt, al_wrap((Off + 1)))) ++ "." ++ al_str(al_at(Pkt, al_wrap((Off + 2)))) ++ "." ++ al_str(al_at(Pkt, al_wrap((Off + 3))))).

%% Format a 16-bit integer v in lowercase hexadecimal without leading zeros.
% local
% -spec dns_hex16_loop(integer(), integer(), boolean(), list(string())) -> string().
dns_hex16_loop(V, Sh, Started, Acc) ->
    case (Sh < 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Nib = ((V bsr (Sh band 63)) band 15),
            case ((not (Nib =:= 0)) orelse al_truthy(Started) orelse (Sh =:= 0)) of
                true ->
                    Ch = case (Nib < 10) of
                        true -> al_wrap((48 + Nib));
                        false -> al_wrap((87 + Nib))
                    end,
                    dns_hex16_loop(V, al_wrap((Sh - 4)), true, al_cons(bytes_byte(Ch), Acc));
                false -> dns_hex16_loop(V, al_wrap((Sh - 4)), nil, Acc)
            end
    end.

%% Extract the 8 big-endian 16-bit groups of an AAAA record at pkt[off..off+16).
% local
% -spec dns_ipv6_words(string(), integer(), integer(), list(integer())) -> list(integer()).
dns_ipv6_words(Pkt, Off, I, Acc) ->
    case (I >= 8) of
        true -> lists:reverse(Acc);
        false ->
            dns_ipv6_words(
                Pkt,
                Off,
                al_wrap((I + 1)),
                al_cons(dns_read_u16(Pkt, al_wrap((Off + al_wrap((I * 2))))), Acc)
            )
    end.

%% Find the longest zero-word run of length >= 2 in ws, returning (cons best-pos best-len).
% local
% -spec dns_ipv6_best_run(list(integer()), integer(), integer(), integer(), integer(), integer()) -> parseposval().
dns_ipv6_best_run(Ws, I, CurPos, CurLen, BestPos, BestLen) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> al_cons(BestPos, BestLen);
        false -> case (al_car(Ws) =:= 0) of
            true -> Cp = case (CurPos < 0) of
                true -> I;
                false -> CurPos
            end,
            Cl = al_wrap((CurLen + 1)),
            Better = ((Cl >= 2) andalso (Cl > BestLen)),
            dns_ipv6_best_run(
                al_cdr(Ws),
                al_wrap((I + 1)),
                Cp,
                Cl,
                case al_truthy(Better) of
                    true -> Cp;
                    false -> BestPos
                end,
                case al_truthy(Better) of
                    true -> Cl;
                    false -> BestLen
                end
            );
            false -> dns_ipv6_best_run(al_cdr(Ws), al_wrap((I + 1)), -1, 0, BestPos, BestLen)
        end
    end.

%% Emit canonical RFC-5952 IPv6 text chunks from 8 16-bit groups.
% local
% -spec dns_fmt_ipv6_loop(list(integer()), integer(), integer(), integer(), list(string())) -> string().
dns_fmt_ipv6_loop(Ws, I, Bpos, Blen, Acc) ->
    case (I >= 8) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> case ((Blen >= 2) andalso (I =:= Bpos)) of
            true -> dns_fmt_ipv6_loop(Ws, al_wrap((I + Blen)), Bpos, Blen, al_cons("::", Acc));
            false -> Sep = case ((I > 0) andalso (not ((Blen >= 2) andalso (I =:= al_wrap((Bpos + Blen)))))) of
                true -> ":";
                false -> ""
            end,
            Grp = dns_hex16_loop(al_nth(I, Ws), 12, nil, nil),
            Acc1 = case (al_len(Sep) > 0) of
                true -> [Grp | al_cons(Sep, Acc)];
                false -> al_cons(Grp, Acc)
            end,
            dns_fmt_ipv6_loop(Ws, al_wrap((I + 1)), Bpos, Blen, Acc1)
        end
    end.

%% Format 16 bytes of AAAA-record RDATA at pkt[off..off+16) as a canonical IPv6 string.
% local
% -spec dns_fmt_ipv6_rdata(string(), integer()) -> string().
dns_fmt_ipv6_rdata(Pkt, Off) ->
    Ws = dns_ipv6_words(Pkt, Off, 0, nil),
    Br = dns_ipv6_best_run(Ws, 0, -1, 0, -1, 0),
    dns_fmt_ipv6_loop(Ws, 0, al_car(Br), al_cdr(Br), nil).

%% Parse rem DNS answer RRs starting at off, collecting matching A/AAAA IP strings.
%% Rejects the whole response (returns nil) if any answer RR is truncated or malformed.
% local
% -spec dns_parse_answers(string(), integer(), integer(), integer(), integer(), list(string())) -> list(string()).
dns_parse_answers(Pkt, Off, Plen, Rem, WantQtype, Acc) ->
    case (Rem =< 0) of
        true -> lists:reverse(Acc);
        false ->
            Off1 = dns_skip_name(Pkt, Off, Plen, 0),
            case ((Off1 < 0) orelse (al_wrap((Off1 + 10)) > Plen)) of
                true -> nil;
                false ->
                    Rtype = dns_read_u16(Pkt, Off1),
                    Rclass = dns_read_u16(Pkt, al_wrap((Off1 + 2))),
                    Rdlen = dns_read_u16(Pkt, al_wrap((Off1 + 8))),
                    Rdata = al_wrap((Off1 + 10)),
                    Next = al_wrap((Rdata + Rdlen)),
                    case (Next > Plen) of
                        true -> nil;
                        false ->
                            Acc1 = case ((Rclass =:= 1) andalso
                                (Rtype =:= 1) andalso
                                (Rdlen =:= 4) andalso
                                ((WantQtype =:= 0) orelse (WantQtype =:= 1))) of
                                true -> Ip = dns_fmt_ipv4_rdata(Pkt, Rdata),
                                case al_truthy(dns_str_mem_p(Ip, Acc)) of
                                    true -> Acc;
                                    false -> al_cons(Ip, Acc)
                                end;
                                false -> case ((Rclass =:= 1) andalso
                                    (Rtype =:= 28) andalso
                                    (Rdlen =:= 16) andalso
                                    ((WantQtype =:= 0) orelse (WantQtype =:= 28))) of
                                    true -> Ip_1 = dns_fmt_ipv6_rdata(Pkt, Rdata),
                                    case al_truthy(dns_str_mem_p(Ip_1, Acc)) of
                                        true -> Acc;
                                        false -> al_cons(Ip_1, Acc)
                                    end;
                                    false -> Acc
                                end
                            end,
                            dns_parse_answers(Pkt, Next, Plen, al_wrap((Rem - 1)), WantQtype, Acc1)
                    end
            end
    end.

%% Parse an RFC-1035 DNS response packet, returning (cons 'ok ips) on matching txid or nil on mismatch.
%% Rejects truncated (TC=1) and error (RCODE != 0) packets with empty result.
% local
% -spec dns_parse_response(string(), integer(), integer()) -> dnsparsedresp() | nil.
dns_parse_response(Pkt, ExpectedTxid, WantQtype) ->
    Plen = al_len(Pkt),
    case (Plen < 12) of
        true -> nil;
        false ->
            Txid = dns_read_u16(Pkt, 0),
            Flags = dns_read_u16(Pkt, 2),
            case ((not (Txid =:= ExpectedTxid)) orelse ((Flags band 32768) =:= 0)) of
                true -> nil;
                false -> case ((not ((Flags band 15) =:= 0)) orelse (not ((Flags band 512) =:= 0))) of
                    true -> [ok];
                    false -> Qdcount = dns_read_u16(Pkt, 4),
                    Ancount = dns_read_u16(Pkt, 6),
                    Aoff = dns_skip_questions(Pkt, 12, Plen, Qdcount),
                    case (Aoff < 0) of
                        true -> [ok];
                        false -> al_cons(ok, dns_parse_answers(Pkt, Aoff, Plen, Ancount, WantQtype, nil))
                    end
                end
            end
    end.

%% Parse one hexadecimal value in s[pos..end) into an i64.
% local
% -spec dns_parse_hex_val(string(), integer(), integer(), integer()) -> integer().
dns_parse_hex_val(S, Pos, End, Acc) ->
    case (Pos >= End) of
        true -> Acc;
        false ->
            C = al_at(S, Pos),
            D = case ((C >= 48) andalso (C =< 57)) of
                true -> al_wrap((C - 48));
                false -> case ((C >= 97) andalso (C =< 102)) of
                    true -> al_wrap((C - 87));
                    false -> al_wrap((C - 55))
                end
            end,
            dns_parse_hex_val(S, al_wrap((Pos + 1)), End, (al_wrap((Acc bsl 4)) bor D))
    end.

%% Prepend n zero 16-bit words onto acc.
% local
% -spec dns_prepend_zeros(integer(), list(integer())) -> list(integer()).
dns_prepend_zeros(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> dns_prepend_zeros(al_wrap((N - 1)), al_cons(0, Acc))
    end.

%% Parse a dotted-decimal IPv4 tail starting at pos into two 16-bit big-endian words.
% local
% -spec dns_parse_ipv4_words(string(), integer(), integer()) -> list(integer()).
dns_parse_ipv4_words(S, Pos, N) ->
    R0 = ipv4_parse_oct(S, Pos, N, 0, 0),
    case (R0 =:= nil orelse R0 =:= []) of
        true -> [0, 0];
        false ->
            R1 = ipv4_parse_oct(S, al_wrap((al_car(R0) + 1)), N, 0, 0),
            case (R1 =:= nil orelse R1 =:= []) of
                true -> [0, 0];
                false ->
                    R2 = ipv4_parse_oct(S, al_wrap((al_car(R1) + 1)), N, 0, 0),
                    case (R2 =:= nil orelse R2 =:= []) of
                        true -> [0, 0];
                        false ->
                            R3 = ipv4_parse_oct(S, al_wrap((al_car(R2) + 1)), N, 0, 0),
                            case (R3 =:= nil orelse R3 =:= []) of
                                true -> [0, 0];
                                false -> [(al_wrap((al_cdr(R0) bsl 8)) bor al_cdr(R1)), (al_wrap((al_cdr(R2) bsl 8)) bor al_cdr(R3))]
                            end
                    end
            end
    end.

%% Parse colon-separated IPv6 groups in s[pos..n) into (cons head-words-rev tail-words-rev).
% local
% -spec dns_parse_ipv6_groups(string(), integer(), integer(), boolean(), list(integer()), list(integer())) -> {list(integer()), list(integer())}.
dns_parse_ipv6_groups(S, Pos, N, InTail, Head, Tail) ->
    case (Pos >= N) of
        true -> al_cons(Head, Tail);
        false ->
            R = ipv6_scan_hex(S, Pos, N, 0),
            case (R =:= nil orelse R =:= []) of
                true -> al_cons(Head, Tail);
                false ->
                    Npos = al_car(R),
                    case ((Npos < N) andalso (al_at(S, Npos) =:= 46)) of
                        true -> Ws = dns_parse_ipv4_words(S, Pos, N),
                        W0 = al_nth(0, Ws),
                        W1 = al_nth(1, Ws),
                        case al_truthy(InTail) of
                            true -> [Head | [W1 | al_cons(W0, Tail)]];
                            false -> al_cons([W1 | al_cons(W0, Head)], Tail)
                        end;
                        false -> W = dns_parse_hex_val(S, Pos, Npos, 0),
                        Head1 = case al_truthy(InTail) of
                            true -> Head;
                            false -> al_cons(W, Head)
                        end,
                        Tail1 = case al_truthy(InTail) of
                            true -> al_cons(W, Tail);
                            false -> Tail
                        end,
                        case (Npos >= N) of
                            true -> al_cons(Head1, Tail1);
                            false -> case ((al_wrap((Npos + 1)) < N) andalso (al_at(S, al_wrap((Npos + 1))) =:= 58)) of
                                true -> dns_parse_ipv6_groups(S, al_wrap((Npos + 2)), N, true, Head1, Tail1);
                                false -> dns_parse_ipv6_groups(S, al_wrap((Npos + 1)), N, InTail, Head1, Tail1)
                            end
                        end
                    end
            end
    end.

%% Canonicalize a nameserver literal into the text rt_acr_fmt_ipv4 / rt_acr_fmt_ipv6 report for its
%% replies: dotted decimal without leading zeros for IPv4 ("localhost" as 127.0.0.1) and RFC-5952
%% lowercase form for IPv6. Non-literals are returned unchanged.
% local
% -spec dns_canonical_ip(string()) -> string().
dns_canonical_ip(Ip) ->
    case (Ip =:= "localhost") of
        true -> "127.0.0.1";
        false -> case al_truthy(ipv4_literal_p(Ip)) of
            true -> Os = ipv4_octets(Ip, 0, al_len(Ip), nil),
            (al_str(al_nth(0, Os)) ++ "." ++ al_str(al_nth(1, Os)) ++ "." ++ al_str(al_nth(2, Os)) ++ "." ++ al_str(al_nth(3, Os)));
            false -> case (not al_truthy(ipv6_literal_p(Ip))) of
                true -> Ip;
                false -> N = al_len(Ip),
                StartsDc = ((N >= 2) andalso (al_at(Ip, 0) =:= 58) andalso (al_at(Ip, 1) =:= 58)),
                Parsed = case al_truthy(StartsDc) of
                    true -> dns_parse_ipv6_groups(Ip, 2, N, true, nil, nil);
                    false -> dns_parse_ipv6_groups(Ip, 0, N, nil, nil, nil)
                end,
                Head = lists:reverse(al_car(Parsed)),
                Tail = lists:reverse(al_cdr(Parsed)),
                Zcnt = al_wrap((8 - al_wrap((al_len(Head) + al_len(Tail))))),
                Ws = (Head ++ dns_prepend_zeros(Zcnt, Tail)),
                Br = dns_ipv6_best_run(Ws, 0, -1, 0, -1, 0),
                dns_fmt_ipv6_loop(Ws, 0, al_car(Br), al_cdr(Br), nil)
            end
        end
    end.

%% Receive loop on UDP fd waiting for a matching DNS response before deadline-ns.
%% Accepts only datagrams whose peer equals server-ip (already canonicalized) and server-port.
% local
% !caps: !io
% -spec dns_recv_loop(integer(), integer(), integer(), string(), integer(), integer()) -> list(string()).
dns_recv_loop(Fd, Txid, Qtype, ServerIp, ServerPort, DeadlineNs) ->
    Now = sys_time_ns(),
    RemNs = al_wrap((DeadlineNs - Now)),
    case (RemNs =< 0) of
        true -> nil;
        false ->
            RemMs0 = al_wrap(al_div(al_wrap((RemNs + 999999)), 1000000)),
            RemMs = case (RemMs0 < 1) of
                true -> 1;
                false -> RemMs0
            end,
            Rec = acr_udp_recv_from_opt(Fd, 4096, RemMs),
            case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false ->
                    PeerIp = al_nth(1, Rec),
                    PeerPort = al_nth(2, Rec),
                    case ((not (PeerIp =:= ServerIp)) orelse (not (PeerPort =:= ServerPort))) of
                        true -> dns_recv_loop(Fd, Txid, Qtype, ServerIp, ServerPort, DeadlineNs);
                        false ->
                            Parsed = dns_parse_response(al_car(Rec), Txid, Qtype),
                            case (is_list(Parsed) andalso Parsed =/= []) of
                                true -> al_cdr(Parsed);
                                false -> dns_recv_loop(Fd, Txid, Qtype, ServerIp, ServerPort, DeadlineNs)
                            end
                    end
            end
    end.

%% Send one non-blocking RFC-1035 DNS query (qtype 1=A, 28=AAAA) to server-ip:server-port over UDP.
%% Returns a list of resolved IP strings, or nil on timeout/NXDOMAIN/error.
% !caps: !io
% -spec acr_dns_query_server(string(), string(), integer(), integer(), integer()) -> list(string()).
acr_dns_query_server(Host, ServerIp, ServerPort, Qtype, TimeoutMs) ->
    Tmo = case (TimeoutMs =< 0) of
        true -> 2000;
        false -> TimeoutMs
    end,
    Now = sys_time_ns(),
    Txid0 = ((Now bsr 4) band 65535),
    Txid = case (Txid0 =:= 0) of
        true -> 1;
        false -> Txid0
    end,
    Pkt = dns_build_query(Txid, Host, Qtype),
    case (Pkt =:= nil orelse Pkt =:= []) of
        true -> nil;
        false ->
            CanonSrv = dns_canonical_ip(ServerIp),
            BindHost = case al_truthy(ipv6_literal_p(ServerIp)) of
                true -> "::";
                false -> "0.0.0.0"
            end,
            Bp = acr_udp_bind_opt(BindHost, 0),
            case (Bp =:= nil orelse Bp =:= []) of
                true -> nil;
                false ->
                    Fd = al_car(Bp),
                    Sent = acr_udp_send_to_opt(Fd, ServerIp, ServerPort, Pkt, Tmo),
                    case (Sent =:= nil orelse Sent =:= []) of
                        true ->
                            acr_udp_close(Fd),
                            nil;
                        false ->
                            Res = dns_recv_loop(
                                Fd,
                                Txid,
                                Qtype,
                                CanonSrv,
                                ServerPort,
                                al_wrap((sys_time_ns() + al_wrap((Tmo * 1000000))))
                            ),
                            acr_udp_close(Fd),
                            Res
                    end
            end
    end.

%% Append elements of ys not already in xs (preserving order).
% local
% -spec dns_merge_ips(list(string()), list(string())) -> list(string()).
dns_merge_ips(Xs, Ys) ->
    case (Ys =:= nil orelse Ys =:= []) of
        true -> Xs;
        false -> case al_truthy(dns_str_mem_p(al_car(Ys), Xs)) of
            true -> dns_merge_ips(Xs, al_cdr(Ys));
            false -> dns_merge_ips((Xs ++ [al_car(Ys)]), al_cdr(Ys))
        end
    end.

%% Query a list of /etc/resolv.conf nameservers for A and AAAA records until one succeeds,
%% splitting the remaining timeout budget across all remaining servers so failover can proceed.
% local
% !caps: !io
% -spec dns_try_servers(string(), list(string()), integer()) -> list(string()).
dns_try_servers(Host, Servers, DeadlineNs) ->
    case (Servers =:= nil orelse Servers =:= []) of
        true -> nil;
        false ->
            RemNs = al_wrap((DeadlineNs - sys_time_ns())),
            case (RemNs =< 0) of
                true -> nil;
                false ->
                    Nsrv = al_len(Servers),
                    Slots4 = al_wrap((Nsrv * 2)),
                    PerMs0 = al_wrap(al_div(al_wrap((RemNs + al_wrap((al_wrap((Slots4 * 1000000)) - 1)))), al_wrap((Slots4 * 1000000)))),
                    PerMs = case (PerMs0 < 1) of
                        true -> 1;
                        false -> PerMs0
                    end,
                    Srv = al_car(Servers),
                    Ips4 = acr_dns_query_server(Host, Srv, 53, 1, PerMs),
                    Rem2Ns = al_wrap((DeadlineNs - sys_time_ns())),
                    Slots6 = al_wrap((Slots4 - 1)),
                    Ips6 = case (Rem2Ns > 0) of
                        true ->
                            M2 = al_wrap(al_div(al_wrap((Rem2Ns + al_wrap((al_wrap((Slots6 * 1000000)) - 1)))), al_wrap((Slots6 * 1000000)))),
                            T2 = case (M2 < 1) of
                                true -> 1;
                                false -> M2
                            end,
                            acr_dns_query_server(Host, Srv, 53, 28, T2);
                        false -> nil
                    end,
                    Merged = dns_merge_ips(Ips4, Ips6),
                    case (is_list(Merged) andalso Merged =/= []) of
                        true -> Merged;
                        false -> dns_try_servers(Host, al_cdr(Servers), DeadlineNs)
                    end
            end
    end.

%% Resolve host to a list of IPv4/IPv6 address strings without blocking OS worker threads.
%% Checks: (1) direct IPv4/IPv6 literal, (2) /etc/hosts, (3) RFC-1035 UDP queries to /etc/resolv.conf.
% !caps: (!io !fs-ro !try)
% -spec acr_dns_resolve(string(), integer()) -> list(string()).
acr_dns_resolve(Host, TimeoutMs) ->
    case (al_truthy(ipv4_literal_p(Host)) orelse al_truthy(ipv6_literal_p(Host))) of
        true -> [Host];
        false -> FromHosts = dns_lookup_hosts(Host),
        case (is_list(FromHosts) andalso FromHosts =/= []) of
            true -> FromHosts;
            false ->
                Servers = dns_parse_resolv_conf(),
                case (Servers =:= nil orelse Servers =:= []) of
                    true -> nil;
                    false ->
                        Tmo = case (TimeoutMs =< 0) of
                            true -> 3000;
                            false -> TimeoutMs
                        end,
                        dns_try_servers(Host, Servers, al_wrap((sys_time_ns() + al_wrap((Tmo * 1000000)))))
                end
        end
    end.

%% Zero-copy send of count bytes (count < 0 = to EOF) of regular file path from byte offset onto TCP
%% socket fd via sendfile(2), with one timeout-ms deadline for the whole transfer (< 0 infinite).
%% Returns bytes sent (fewer only if the file shrank meanwhile), or nil when path cannot be opened as a
%% regular file holding count bytes past offset (nothing is sent then), or the socket fails, times
%% out or the actor is killed. FIFOs and devices are rejected without blocking; cold files may still
%% block the worker on disk reads, as with any sendfile(2) server.
% !caps: (!io !fs-ro)
% -spec acr_net_sendfile(integer(), string(), integer(), integer(), integer()) -> integer() | nil.
acr_net_sendfile(Fd, Path, Offset, Count, TimeoutMs) ->
    acr_net_sendfile_with_head(Fd, "", Path, Offset, Count, TimeoutMs).

%% Like acr-net-sendfile, but first writes head (e.g. HTTP response headers) corked with MSG_MORE so
%% it shares packets with the file bytes. head is only written once path proved to be a regular file
%% holding count bytes past offset. Returns head length plus file bytes sent, or nil.
% !caps: (!io !fs-ro)
% -spec acr_net_sendfile_with_head(integer(), string(), string(), integer(), integer(), integer()) -> integer() | nil.
acr_net_sendfile_with_head(Fd, Head, Path, Offset, Count, TimeoutMs) ->
    R = acr_net_sendfile_status(Fd, Head, Path, Offset, Count, TimeoutMs),
    case ((not (R =:= nil orelse R =:= [])) andalso (R < 0)) of
        true -> nil;
        false -> R
    end.

%% Like acr-net-sendfile-with-head, but tells a file that cannot be served apart from a socket failure:
%% returns head length plus file bytes sent, -1 when path is not a regular file holding count bytes past
%% offset (or the total would not fit a fixnum) and nothing was written, so the caller may still send an
%% error response, or nil when the socket fails, times out or the actor is killed.
% !caps: (!io !fs-ro)
% -spec acr_net_sendfile_status(integer(), string(), string(), integer(), integer(), integer()) -> integer() | nil.
acr_net_sendfile_status(Fd, Head, Path, Offset, Count, TimeoutMs) ->
    case ((Offset < 0) orelse (al_len(Path) =:= 0)) of
        true -> -1;
        false -> a___acr_rt_tcp_sendfile(Fd, al_vec([1, Path, Offset, Count, Head]), TimeoutMs)
    end.

%% Zero-copy relay of up to count bytes (count < 0 = until EOF) from TCP socket src-fd onto TCP socket
%% dst-fd through a kernel pipe via splice(2), with one timeout-ms deadline for the whole relay (< 0
%% infinite). Closing either socket ends the relay. Returns bytes delivered (fewer when src-fd reached
%% EOF first), or nil on error, timeout or a kill of the relaying actor.
% !caps: !io
% -spec acr_net_splice(integer(), integer(), integer(), integer()) -> integer() | nil.
acr_net_splice(SrcFd, DstFd, Count, TimeoutMs) ->
    case (SrcFd =:= DstFd) of
        true -> nil;
        false -> a___acr_rt_tcp_write(DstFd, al_vec([2, "", SrcFd, Count, ""]), TimeoutMs)
    end.

%% Probe whether the kernel grants io_uring rings to this process: 1 when it does, else the negative
%% errno io_uring_setup(2) returned (-38 ENOSYS, -1 EPERM under a sysctl/seccomp policy, ...).
%% The ACR reactor always uses epoll, so this is informational and needs no fallback.
% !caps: !io
% -spec acr_net_uring_probe() -> integer().
acr_net_uring_probe() ->
    R = a___acr_rt_tcp_write(0, al_vec([3, "", 0, 0, ""]), 0),
    case (R =:= nil orelse R =:= []) of
        true -> -38;
        false -> R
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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

