% [Alien pure view (erlang) | 125 fns, 0 structs | 74 effectful]
-module(acr_net).
-export([acr_monotonic_ns/0, acr_tcp_peer_addr/1, acr_signal_arm/0, acr_signal_wait/1, acr_tcp_listen_opt/1, acr_tcp_accept_opt/2, acr_tcp_connect_opt/3, acr_tcp_read_opt/3, acr_tcp_write_opt/3, acr_tcp_listen_reuseport_opt/1, acr_tcp_listen_reuseport/1, acr_tcp6_listen_opt/1, acr_tcp6_connect_opt/3, acr_tcp6_listen_reuseport_opt/1, acr_tcp6_listen_reuseport/1, acr_udp_bind_opt/2, acr_udp_send_to_opt/5, acr_udp_recv_from_opt/3, udp_recv_batch/4, udp_send_batch/5, acr_udp_set_gro/2, acr_udp_send_gso/6, acr_udp_recv_gro/3, acr_tcp_listen/1, acr_tcp_accept/2, acr_tcp_connect/3, acr_tcp_read/3, acr_tcp_write/3, acr_tcp_owner_cas/4, acr_tcp_close/1, acr_tcp6_listen/1, acr_tcp6_connect/3, acr_udp_bind/2, acr_udp_send_to/5, acr_udp_recv_from/3, acr_udp_close/1, acr_dns_query_server/5, acr_dns_resolve/2, acr_net_sendfile/5, acr_net_sendfile_with_head/6, acr_net_sendfile_status/6, acr_net_splice/4, acr_net_uring_probe/0, acr_net_uring_shards/0]).
-export_type([fdport/0, udpdatagram/0, parseposval/0, dnsanswersres/0, dnsparsedresp/0, xferspec/0]).

%% Bound socket descriptor and port pair returned by TCP/UDP listen and bind calls.
-type fdport() :: {integer(), integer()}.

%% UDP datagram list carrying payload string, peer IP string, and peer port integer.
-type udpdatagram() :: {string(), {string(), list(integer())}}.

%% Numeric scanner result pairing next byte offset (or run start) with parsed value (or run length).
-type parseposval() :: {integer(), integer()}.

%% Parsed RFC-1035 DNS answer section pairing next byte offset with resolved IP strings.
-type dnsanswersres() :: {integer(), list(string())}.

%% Parsed RFC-1035 DNS response pairing status symbol 'ok with resolved IP strings.
-type dnsparsedresp() :: {atom(), list(string())}.

%% Zero-copy transfer spec #(op path a b head): __acr_rt_tcp_sendfile takes op 1 (write head, then
%% sendfile b bytes of path from offset a); __acr_rt_tcp_write accepts op 2 (splice b bytes from TCP
%% handle a) and op 3 (probe io_uring) in place of bytes.
-type xferspec() :: {integer(), string(), integer(), integer(), string()}.

% module acr_net

%% Expand to the exact gradual `compat` wrapper body for one hook call, preserving its dead branch.
% @macro
acr_net_compat(Call) ->
    ['let', [['v#', ['if', ['fx=', 0, 1], [quote, compat], Call]]], 'v#'].

%% Expand to the exact `if` hook stub body, adding the caller's extra nil condition when given.
%% Splicing sys-time-ns dynamically keeps the builtin name unqualified in the expanded AST.
% @macro
acr_net_hook_if(Extra, Success) ->
    case (Extra =:= nil orelse Extra =:= []) of
        true -> ['let', [['_t#', [al_sym("sys-time-ns")]]], ['if', ['fx=', '_t#', 0], nil, Success]];
        false -> ['let', [['_t#', [al_sym("sys-time-ns")]]], ['if', ['or', ['fx=', '_t#', 0], Extra], nil, Success]]
    end.

%% Expand to the exact `cond` hook stub body, guarding the success value and falling back otherwise.
%% Splicing sys-time-ns dynamically keeps the builtin name unqualified in the expanded AST.
% @macro
acr_net_hook_cond(Guard, Success, Failure) ->
    ['let', [['_t#', [al_sym("sys-time-ns")]]], ['cond', [['fx=', '_t#', 0], nil], [Guard, Success], [true, Failure]]].

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp_listen(integer()) -> fdport() | nil.
a___acr_rt_tcp_listen(Port) ->
    acr_net_hook_if(nil, al_cons(Port, 0)).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_accept) lfd timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp_accept(integer(), integer()) -> integer() | nil.
a___acr_rt_tcp_accept(Lfd, TimeoutMs) ->
    acr_net_hook_cond((TimeoutMs < 0), Lfd, 0).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_connect) host port timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp_connect(string(), integer(), integer()) -> integer() | nil.
a___acr_rt_tcp_connect(Host, Port, TimeoutMs) ->
    acr_net_hook_cond((is_list(Host) andalso (TimeoutMs >= -1)), Port, 0).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_read) fd max-bytes timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp_read(integer(), integer(), integer()) -> string() | nil.
a___acr_rt_tcp_read(Fd, MaxBytes, TimeoutMs) ->
    acr_net_hook_cond(((Fd >= 0) andalso (MaxBytes >= 0) andalso (TimeoutMs >= -1)), "", nil).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_write) fd data timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp_write(integer(), string() | xferspec(), integer()) -> integer() | nil.
a___acr_rt_tcp_write(Fd, Data, TimeoutMs) ->
    acr_net_hook_cond(((Fd >= 0) andalso is_list(Data) andalso (TimeoutMs >= -1)), 0, nil).

%% Non-inlinable file transfer hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_sendfile) fd
%% spec timeout-ms). It opens paths, so acr-pass requires it (and so every caller) to hold !io and !fs-ro.
% local
% !caps: (!io !fs-ro)
% -spec a___acr_rt_tcp_sendfile(integer(), xferspec(), integer()) -> integer() | nil.
a___acr_rt_tcp_sendfile(Fd, Spec, TimeoutMs) ->
    acr_net_hook_cond(((Fd >= 0) andalso (al_at(Spec, 0) =:= 1) andalso (TimeoutMs >= -1)), 0, nil).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp_close(integer()) -> boolean().
a___acr_rt_tcp_close(Fd) ->
    acr_net_hook_if(nil, (Fd >= 0)).

%% Late-bound address lookup. Keep the effectful call site available to ACR; stock fails closed.
% local
% !caps: !io
% -spec a___acr_rt_tcp_peer_addr(integer()) -> string() | nil.
a___acr_rt_tcp_peer_addr(_Fd) ->
    _Clock = sys_time_ns(),
    nil.

%% Late-bound opt-in signal handling. Stock never changes process signal dispositions.
% local
% !caps: !io
% -spec a___acr_rt_signal_arm() -> boolean().
a___acr_rt_signal_arm() ->
    _Clock = sys_time_ns(),
    nil.

%% Late-bound cooperative wait. Stock has no ACR timer and returns nil without waiting.
% local
% !caps: !io
% -spec a___acr_rt_signal_wait(integer()) -> integer() | nil.
a___acr_rt_signal_wait(_TimeoutMs) ->
    _Clock = sys_time_ns(),
    nil.

%% Non-inlinable runtime hook. Without ACR it fails closed rather than claiming an unchecked owner epoch.
% local
% !caps: !io
% -spec a___acr_rt_tcp_owner_cas(integer(), integer(), integer(), integer()) -> boolean().
a___acr_rt_tcp_owner_cas(Fd, Lane, Expect, New) ->
    acr_net_hook_cond(((Fd < -1) andalso (Lane =:= 9) andalso (Expect =:= New)), true, nil).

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

%% Return the remote IP and port of a live ACR TCP handle, or nil if no IP peer is available.
% !caps: !io
% -spec acr_tcp_peer_addr(integer()) -> string() | nil.
acr_tcp_peer_addr(Fd) ->
    a___acr_rt_tcp_peer_addr(Fd).

%% Opt in process-wide to collecting SIGINT and SIGTERM until process exit. Call before advertising readiness.
% !caps: !io
% -spec acr_signal_arm() -> boolean().
acr_signal_arm() ->
    a___acr_rt_signal_arm().

%% Consume a pending SIGINT (2) or SIGTERM (15), waiting cooperatively if needed.
%% Negative waits indefinitely, zero polls, and expiration or error returns nil.
% !caps: !io
% -spec acr_signal_wait(integer()) -> integer() | nil.
acr_signal_wait(TimeoutMs) ->
    a___acr_rt_signal_wait(TimeoutMs).

%% Non-inlinable hook stub for SO_REUSEPORT IPv4 TCP listen.
% local
% !caps: !io
% -spec a___acr_rt_tcp_listen_reuseport(integer()) -> fdport() | nil.
a___acr_rt_tcp_listen_reuseport(Port) ->
    acr_net_hook_if(nil, al_cons(Port, 0)).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_listen) port).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp6_listen(integer()) -> fdport() | nil.
a___acr_rt_tcp6_listen(Port) ->
    acr_net_hook_if(nil, al_cons(Port, 0)).

%% Non-inlinable hook stub for SO_REUSEPORT IPv6 TCP listen.
% local
% !caps: !io
% -spec a___acr_rt_tcp6_listen_reuseport(integer()) -> fdport() | nil.
a___acr_rt_tcp6_listen_reuseport(Port) ->
    acr_net_hook_if(nil, al_cons(Port, 0)).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_connect) host port timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_tcp6_connect(string(), integer(), integer()) -> integer() | nil.
a___acr_rt_tcp6_connect(Host, Port, TimeoutMs) ->
    acr_net_hook_cond((is_list(Host) andalso (TimeoutMs >= -1)), Port, 0).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_bind) host port).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_udp_bind(string(), integer()) -> fdport() | nil.
a___acr_rt_udp_bind(Host, Port) ->
    acr_net_hook_if((not is_list(Host)), al_cons(Port, 0)).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_to) fd host port data timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_udp_send_to(integer(), string(), integer(), string(), integer()) -> integer() | nil.
a___acr_rt_udp_send_to(Fd, Host, Port, Data, TimeoutMs) ->
    acr_net_hook_cond(
        ((Fd >= 0) andalso
            is_list(Host) andalso
            (Port > 0) andalso
            is_list(Data) andalso
            (TimeoutMs >= -1)),
        0,
        nil
    ).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_from) fd max-bytes timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_udp_recv_from(integer(), integer(), integer()) -> udpdatagram() | nil.
a___acr_rt_udp_recv_from(Fd, MaxBytes, TimeoutMs) ->
    acr_net_hook_cond(
        ((Fd >= 0) andalso (MaxBytes >= 0) andalso (TimeoutMs >= -1)),
        ["" | ["" | [0]]],
        nil
    ).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_batch) fd max-bytes max-count timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_udp_recv_batch(integer(), integer(), integer(), integer()) -> list(udpdatagram()).
a___acr_rt_udp_recv_batch(Fd, MaxBytes, MaxCount, TimeoutMs) ->
    acr_net_hook_cond(
        ((Fd >= 0) andalso (MaxBytes >= 0) andalso (MaxCount > 0) andalso (TimeoutMs >= -1)),
        [["" | ["" | [0]]]],
        nil
    ).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_batch) fd host port pkts timeout-ms).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_udp_send_batch(integer(), string(), integer(), list(string()), integer()) -> integer().
a___acr_rt_udp_send_batch(Fd, Host, Port, Pkts, TimeoutMs) ->
    _T = sys_time_ns(),
    case ((_T =:= 0) orelse
        (Fd < 0) orelse
        (not is_list(Host)) orelse
        (Port =< 0) orelse
        (TimeoutMs < -1)) of
        true -> -1;
        false -> case (Pkts =:= nil orelse Pkts =:= []) of
            true -> 0;
            false -> 1
        end
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_set_gro) fd enable).
% local
% !caps: !io
% -spec a___acr_rt_udp_set_gro(integer(), boolean()) -> boolean().
a___acr_rt_udp_set_gro(Fd, Enable) ->
    acr_net_hook_if(Enable, (Fd >= 0)).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_gso) fd host port data seg-size timeout-ms).
% local
% !caps: !io
% -spec a___acr_rt_udp_send_gso(integer(), string(), integer(), string(), integer(), integer()) -> integer().
a___acr_rt_udp_send_gso(Fd, Host, Port, Data, SegSize, TimeoutMs) ->
    _T = sys_time_ns(),
    case ((_T =:= 0) orelse
        (Fd < 0) orelse
        (not is_list(Host)) orelse
        (Port =< 0) orelse
        (not is_list(Data)) orelse
        (SegSize =< 0) orelse
        (TimeoutMs < -1)) of
        true -> -22;
        false -> al_len(Data)
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_gro) fd max-bytes timeout-ms).
% local
% !caps: !io
% -spec a___acr_rt_udp_recv_gro(integer(), integer(), integer()) -> list(udpdatagram()).
a___acr_rt_udp_recv_gro(Fd, MaxBytes, TimeoutMs) ->
    acr_net_hook_cond(
        ((Fd >= 0) andalso (MaxBytes > 0) andalso (TimeoutMs >= -1)),
        [["" | ["" | [0]]]],
        nil
    ).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_close) fd).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
% -spec a___acr_rt_udp_close(integer()) -> boolean().
a___acr_rt_udp_close(Fd) ->
    acr_net_hook_if(nil, (Fd >= 0)).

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
    acr_net_compat(a___acr_rt_tcp_listen_reuseport(Port)).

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
    acr_net_compat(a___acr_rt_tcp6_listen_reuseport(Port)).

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

%% Receive up to max-count (1..64) UDP datagrams in one recvmmsg(2) syscall (recvfrom fallback on non-Linux).
%% Returns datagrams in arrival order as (list (list payload peer-ip peer-port)), or nil on timeout/error.
% !caps: !io
% -spec udp_recv_batch(integer(), integer(), integer(), integer()) -> list(udpdatagram()).
udp_recv_batch(Fd, MaxBytes, MaxCount, TimeoutMs) ->
    a___acr_rt_udp_recv_batch(Fd, MaxBytes, MaxCount, TimeoutMs).

%% Send a list of UDP datagram payloads to host:port via sendmmsg(2) (sendto fallback on non-Linux).
%% Returns the count of datagrams transmitted (>= 0), or -1 on invalid socket/address.
% !caps: !io
% -spec udp_send_batch(integer(), string(), integer(), list(string()), integer()) -> integer().
udp_send_batch(Fd, Host, Port, Pkts, TimeoutMs) ->
    a___acr_rt_udp_send_batch(Fd, Host, Port, Pkts, TimeoutMs).

%% Enable or disable Linux UDP_GRO (SOL_UDP=17, UDP_GRO=104) on socket fd; nil when unsupported.
% !caps: !io
% -spec acr_udp_set_gro(integer(), boolean()) -> boolean().
acr_udp_set_gro(Fd, Enable) ->
    a___acr_rt_udp_set_gro(Fd, Enable).

%% Send a coalesced UDP GSO payload via sendmsg(2) with UDP_SEGMENT=seg-size; returns bytes sent or negative errno.
% !caps: !io
% -spec acr_udp_send_gso(integer(), string(), integer(), string(), integer(), integer()) -> integer().
acr_udp_send_gso(Fd, Host, Port, Data, SegSize, TimeoutMs) ->
    a___acr_rt_udp_send_gso(Fd, Host, Port, Data, SegSize, TimeoutMs).

%% Receive one UDP datagram or coalesced UDP_GRO super-datagram, splitting segments into arrival-order UdpDatagrams.
% !caps: !io
% -spec acr_udp_recv_gro(integer(), integer(), integer()) -> list(udpdatagram()).
acr_udp_recv_gro(Fd, MaxBytes, TimeoutMs) ->
    a___acr_rt_udp_recv_gro(Fd, MaxBytes, TimeoutMs).

%% Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
%% Returns (cons listener-fd bound-port) on success, or nil on error.
% !caps: !io
% -spec acr_tcp_listen(integer()) -> R.
acr_tcp_listen(Port) ->
    acr_net_compat(a___acr_rt_tcp_listen(Port)).

%% Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
%% Returns client fd on success, or nil on timeout/error.
% !caps: !io
% -spec acr_tcp_accept(integer(), integer()) -> R.
acr_tcp_accept(Lfd, TimeoutMs) ->
    acr_net_compat(a___acr_rt_tcp_accept(Lfd, TimeoutMs)).

%% Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
%% Returns connected client fd on success, or nil on timeout/error.
% !caps: !io
% -spec acr_tcp_connect(string(), integer(), integer()) -> R.
acr_tcp_connect(Host, Port, TimeoutMs) ->
    acr_net_compat(a___acr_rt_tcp_connect(Host, Port, TimeoutMs)).

%% Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
%% Returns a string ("" on EOF), or nil on timeout/error.
% !caps: !io
% -spec acr_tcp_read(integer(), integer(), integer()) -> R.
acr_tcp_read(Fd, MaxBytes, TimeoutMs) ->
    acr_net_compat(a___acr_rt_tcp_read(Fd, MaxBytes, TimeoutMs)).

%% Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
%% Returns total bytes written on success, or nil on timeout/error.
% !caps: !io
% -spec acr_tcp_write(integer(), string(), integer()) -> R.
acr_tcp_write(Fd, Data, TimeoutMs) ->
    acr_net_compat(a___acr_rt_tcp_write(Fd, Data, TimeoutMs)).

%% Atomically claim, split or retire the socket epoch. Lane 0 is the original owner; lanes 1 (TX) and 2 (RX)
%% are reserved for owners after a duplex handoff. Stale or invalid transitions return nil.
% !caps: !io
% -spec acr_tcp_owner_cas(integer(), integer(), integer(), integer()) -> boolean().
acr_tcp_owner_cas(Fd, Lane, Expect, New) ->
    a___acr_rt_tcp_owner_cas(Fd, Lane, Expect, New).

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
    acr_net_compat(a___acr_rt_tcp6_listen(Port)).

%% Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
%% Returns connected client fd on success, or nil on timeout/error.
% !caps: !io
% -spec acr_tcp6_connect(string(), integer(), integer()) -> R.
acr_tcp6_connect(Host, Port, TimeoutMs) ->
    acr_net_compat(a___acr_rt_tcp6_connect(Host, Port, TimeoutMs)).

%% Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
%% Returns (cons fd bound-port) on success, or nil on error.
% !caps: !io
% -spec acr_udp_bind(string(), integer()) -> R.
acr_udp_bind(Host, Port) ->
    acr_net_compat(a___acr_rt_udp_bind(Host, Port)).

%% Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
%% Returns bytes sent on success, or nil on timeout/error.
% !caps: !io
% -spec acr_udp_send_to(integer(), string(), integer(), string(), integer()) -> R.
acr_udp_send_to(Fd, Host, Port, Data, TimeoutMs) ->
    acr_net_compat(a___acr_rt_udp_send_to(Fd, Host, Port, Data, TimeoutMs)).

%% Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
%% Returns (list payload-str peer-ip-str peer-port) on success, or nil on timeout/error.
% !caps: !io
% -spec acr_udp_recv_from(integer(), integer(), integer()) -> R.
acr_udp_recv_from(Fd, MaxBytes, TimeoutMs) ->
    acr_net_compat(a___acr_rt_udp_recv_from(Fd, MaxBytes, TimeoutMs)).

%% Remove UDP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
% !caps: !io
% -spec acr_udp_close(integer()) -> boolean().
acr_udp_close(Fd) ->
    a___acr_rt_udp_close(Fd).

%% Scan dotted-decimal IPv4 octets in s[pos..end) without allocating intermediate pairs.
% local
% -spec ipv4_lit_scan(string(), integer(), integer(), integer(), integer(), integer()) -> boolean().
ipv4_lit_scan(S, Pos, End, Oct, Acc, Nd) ->
    case (Pos >= End) of
        true -> ((Oct =:= 3) andalso (Nd > 0));
        false ->
            C = al_at(S, Pos),
            case ((C >= 48) andalso (C =< 57)) of
                true -> Nv = al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48)))),
                case ((Nv > 255) orelse (Nd >= 3)) of
                    true -> nil;
                    false -> ipv4_lit_scan(S, al_wrap((Pos + 1)), End, Oct, Nv, al_wrap((Nd + 1)))
                end;
                false -> case ((C =:= 46) andalso (Nd > 0) andalso (Oct < 3)) of
                    true -> ipv4_lit_scan(S, al_wrap((Pos + 1)), End, al_wrap((Oct + 1)), 0, 0);
                    false -> nil
                end
            end
    end.

%% Return t iff s[start..end) is a valid dotted-decimal IPv4 literal without allocating substrings.
% local
% -spec ipv4_lit_range_p(string(), integer(), integer()) -> boolean().
ipv4_lit_range_p(S, Start, End) ->
    N = al_wrap((End - Start)),
    case ((N < 7) orelse (N > 15)) of
        true -> nil;
        false -> ipv4_lit_scan(S, Start, End, 0, 0, 0)
    end.

%% Return t iff already-validated IPv4 literal s has no leading zeros in any octet (already canonical).
% local
% -spec ipv4_canonical_p(string(), integer(), integer(), boolean()) -> boolean().
ipv4_canonical_p(S, Pos, N, AtStart) ->
    case (Pos >= N) of
        true -> true;
        false ->
            C = al_at(S, Pos),
            case (C =:= 46) of
                true -> ipv4_canonical_p(S, al_wrap((Pos + 1)), N, true);
                false -> case (al_truthy(AtStart) andalso
                    (C =:= 48) andalso
                    (al_wrap((Pos + 1)) < N) andalso
                    (not (al_at(S, al_wrap((Pos + 1))) =:= 46))) of
                    true -> nil;
                    false -> ipv4_canonical_p(S, al_wrap((Pos + 1)), N, nil)
                end
            end
    end.

%% Return t iff s contains any ASCII uppercase letter A..Z.
% local
% -spec dns_has_upper_p(string(), integer(), integer()) -> boolean().
dns_has_upper_p(S, Pos, N) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            C = al_at(S, Pos),
            case ((C >= 65) andalso (C =< 90)) of
                true -> true;
                false -> dns_has_upper_p(S, al_wrap((Pos + 1)), N)
            end
    end.

%% Return t iff s is a valid dotted-decimal IPv4 literal (e.g. "127.0.0.1").
% local
% -spec ipv4_literal_p(string()) -> boolean().
ipv4_literal_p(S) ->
    ipv4_lit_range_p(S, 0, al_len(S)).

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

%% Return t iff byte c is an ASCII hexadecimal digit.
% local
% -spec hex_digit_p(integer()) -> boolean().
hex_digit_p(C) ->
    (((C >= 48) andalso (C =< 57)) orelse
        ((C >= 97) andalso (C =< 102)) orelse
        ((C >= 65) andalso (C =< 70))).

%% Scan 1..4 ASCII hex digits in s[pos..end), returning the next byte offset or -1 if invalid.
% local
% -spec ipv6_scan_hex_end(string(), integer(), integer(), integer()) -> integer().
ipv6_scan_hex_end(S, Pos, End, Nd) ->
    case (Pos >= End) of
        true -> case (Nd > 0) of
            true -> Pos;
            false -> -1
        end;
        false -> case al_truthy(hex_digit_p(al_at(S, Pos))) of
            true -> case (Nd >= 4) of
                true -> -1;
                false -> ipv6_scan_hex_end(S, al_wrap((Pos + 1)), End, al_wrap((Nd + 1)))
            end;
            false -> case (Nd > 0) of
                true -> Pos;
                false -> -1
            end
        end
    end.

%% Validate IPv6 groups in s[pos..end) with ng groups seen and has-dc tracking "::", zero allocations.
% local
% -spec ipv6_lit_loop(string(), integer(), integer(), integer(), boolean()) -> boolean().
ipv6_lit_loop(S, Pos, End, Ng, HasDc) ->
    case (Pos >= End) of
        true -> case al_truthy(HasDc) of
            true -> (Ng < 8);
            false -> (Ng =:= 8)
        end;
        false -> case (Ng >= 8) of
            true -> nil;
            false -> Npos = ipv6_scan_hex_end(S, Pos, End, 0),
            case (Npos < 0) of
                true -> nil;
                false -> case ((Npos < End) andalso (al_at(S, Npos) =:= 46)) of
                    true -> case ((Ng > 0) orelse al_truthy(HasDc)) of
                        true ->
                            case (Ng =< 6) of
                                true ->
                                    case al_truthy(ipv4_lit_range_p(S, Pos, End)) of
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
                    false -> case (Npos =:= End) of
                        true -> case al_truthy(HasDc) of
                            true -> (al_wrap((Ng + 1)) < 8);
                            false -> (al_wrap((Ng + 1)) =:= 8)
                        end;
                        false -> case (not (al_at(S, Npos) =:= 58)) of
                            true -> nil;
                            false -> case (al_wrap((Npos + 1)) =:= End) of
                                true -> nil;
                                false -> case (al_at(S, al_wrap((Npos + 1))) =:= 58) of
                                    true -> case al_truthy(HasDc) of
                                        true -> nil;
                                        false -> ipv6_lit_loop(S, al_wrap((Npos + 2)), End, al_wrap((Ng + 1)), true)
                                    end;
                                    false -> ipv6_lit_loop(S, al_wrap((Npos + 1)), End, al_wrap((Ng + 1)), HasDc)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Return t iff s[start..end) is a valid IPv6 literal without allocating substrings.
% local
% -spec ipv6_lit_range_p(string(), integer(), integer()) -> boolean().
ipv6_lit_range_p(S, Start, End) ->
    N = al_wrap((End - Start)),
    case ((N < 2) orelse (N > 45)) of
        true -> nil;
        false -> case (al_at(S, Start) =:= 58) of
            true -> case (al_at(S, al_wrap((Start + 1))) =:= 58) of
                true -> ipv6_lit_loop(S, al_wrap((Start + 2)), End, 0, true);
                false -> nil
            end;
            false -> ipv6_lit_loop(S, Start, End, 0, nil)
        end
    end.

%% Return t iff s is a valid IPv6 literal (full, compressed ::, or IPv4-mapped).
% local
% -spec ipv6_literal_p(string()) -> boolean().
ipv6_literal_p(S) ->
    ipv6_lit_range_p(S, 0, al_len(S)).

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

%% Return t iff s[pos..pos+tlen) equals already-lowercased target-lc ASCII case-insensitively.
% local
% -spec dns_ascii_eq_lc_p(string(), integer(), string(), integer(), integer()) -> boolean().
dns_ascii_eq_lc_p(S, Pos, TargetLc, Ti, Tlen) ->
    case (Ti >= Tlen) of
        true -> true;
        false ->
            C0 = al_at(S, al_wrap((Pos + Ti))),
            C = case ((C0 >= 65) andalso (C0 =< 90)) of
                true -> al_wrap((C0 + 32));
                false -> C0
            end,
            case (C =:= al_at(TargetLc, Ti)) of
                true -> dns_ascii_eq_lc_p(S, Pos, TargetLc, al_wrap((Ti + 1)), Tlen);
                false -> nil
            end
    end.

%% Scan whitespace-separated hostname tokens in txt[pos..lim) for an ASCII case-insensitive match to target-lc.
% local
% -spec dns_hosts_line_match_p(string(), integer(), integer(), string(), integer()) -> boolean().
dns_hosts_line_match_p(Txt, Pos, Lim, TargetLc, Tlen) ->
    P0 = dns_skip_ws(Txt, Pos, Lim),
    case (P0 >= Lim) of
        true -> nil;
        false ->
            P1 = dns_scan_tok(Txt, P0, Lim),
            case ((al_wrap((P1 - P0)) =:= Tlen) andalso al_truthy(dns_ascii_eq_lc_p(Txt, P0, TargetLc, 0, Tlen))) of
                true -> true;
                false -> dns_hosts_line_match_p(Txt, P1, Lim, TargetLc, Tlen)
            end
    end.

%% Scan /etc/hosts lines collecting all IP addresses matching target-lc without allocating on skipped lines.
% local
% -spec dns_hosts_loop(string(), integer(), integer(), string(), integer(), list(string())) -> list(string()).
dns_hosts_loop(Txt, Pos, N, TargetLc, Tlen, Acc) ->
    case (Pos >= N) of
        true -> lists:reverse(Acc);
        false ->
            Nl = dns_find_nl(Txt, Pos, N),
            Lim = dns_strip_comment(Txt, Pos, Nl, nil),
            NextPos = case (Nl < N) of
                true -> al_wrap((Nl + 1));
                false -> N
            end,
            Ip0 = dns_skip_ws(Txt, Pos, Lim),
            case (Ip0 >= Lim) of
                true -> dns_hosts_loop(Txt, NextPos, N, TargetLc, Tlen, Acc);
                false ->
                    Ip1 = dns_scan_tok(Txt, Ip0, Lim),
                    case ((Ip1 < Lim) andalso
                        al_truthy(dns_hosts_line_match_p(Txt, Ip1, Lim, TargetLc, Tlen)) andalso
                        (al_truthy(ipv4_lit_range_p(Txt, Ip0, Ip1)) orelse al_truthy(ipv6_lit_range_p(Txt, Ip0, Ip1)))) of
                        true ->
                            Ip = al_sub(Txt, Ip0, Ip1),
                            case al_truthy(dns_str_mem_p(Ip, Acc)) of
                                true -> dns_hosts_loop(Txt, NextPos, N, TargetLc, Tlen, Acc);
                                false -> dns_hosts_loop(Txt, NextPos, N, TargetLc, Tlen, al_cons(Ip, Acc))
                            end;
                        false -> dns_hosts_loop(Txt, NextPos, N, TargetLc, Tlen, Acc)
                    end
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
        false ->
            Hlen = al_len(Host),
            Lc = case al_truthy(dns_has_upper_p(Host, 0, Hlen)) of
                true -> string:lowercase(Host);
                false -> Host
            end,
            dns_hosts_loop(Txt, 0, al_len(Txt), Lc, Hlen, nil)
    end.

%% Scan /etc/resolv.conf lines collecting valid nameserver IP strings without allocating on skipped lines.
% local
% -spec dns_resolv_loop(string(), integer(), integer(), list(string())) -> list(string()).
dns_resolv_loop(Txt, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> lists:reverse(Acc);
        false ->
            Nl = dns_find_nl(Txt, Pos, N),
            Lim = dns_strip_comment(Txt, Pos, Nl, true),
            NextPos = case (Nl < N) of
                true -> al_wrap((Nl + 1));
                false -> N
            end,
            K0 = dns_skip_ws(Txt, Pos, Lim),
            case (K0 >= Lim) of
                true -> dns_resolv_loop(Txt, NextPos, N, Acc);
                false ->
                    K1 = dns_scan_tok(Txt, K0, Lim),
                    case ((al_wrap((K1 - K0)) =:= 10) andalso al_truthy(string_eq_at(Txt, K0, "nameserver"))) of
                        true ->
                            V0 = dns_skip_ws(Txt, K1, Lim),
                            case (V0 >= Lim) of
                                true -> dns_resolv_loop(Txt, NextPos, N, Acc);
                                false ->
                                    V1 = dns_scan_tok(Txt, V0, Lim),
                                    case (al_truthy(ipv4_lit_range_p(Txt, V0, V1)) orelse al_truthy(ipv6_lit_range_p(Txt, V0, V1))) of
                                        true ->
                                            Ip = al_sub(Txt, V0, V1),
                                            case al_truthy(dns_str_mem_p(Ip, Acc)) of
                                                true -> dns_resolv_loop(Txt, NextPos, N, Acc);
                                                false -> dns_resolv_loop(Txt, NextPos, N, al_cons(Ip, Acc))
                                            end;
                                        false -> dns_resolv_loop(Txt, NextPos, N, Acc)
                                    end
                            end;
                        false -> dns_resolv_loop(Txt, NextPos, N, Acc)
                    end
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

%% Read an unsigned 16-bit big-endian integer from pkt at byte offset off.
% local
% -spec dns_read_u16(string(), integer()) -> integer().
dns_read_u16(Pkt, Off) ->
    (al_wrap((al_at(Pkt, Off) bsl 8)) bor al_at(Pkt, al_wrap((Off + 1)))).

%% Return t iff s[pos..end) contains no NUL, ASCII control characters, whitespace, or DEL.
% local
% -spec dns_bytes_clean_p(string(), integer(), integer()) -> boolean().
dns_bytes_clean_p(S, Pos, End) ->
    case (Pos >= End) of
        true -> true;
        false ->
            C = al_at(S, Pos),
            case ((C =< 32) orelse (C =:= 127)) of
                true -> nil;
                false -> dns_bytes_clean_p(S, al_wrap((Pos + 1)), End)
            end
    end.

%% Encode dot-separated hostname labels into RFC-1035 wire QNAME chunks, rejecting empty or control bytes.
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
            case ((Llen =< 0) orelse (Llen > 63) orelse (not al_truthy(dns_bytes_clean_p(S, Pos, End)))) of
                true -> nil;
                false ->
                    Acc1 = [al_sub(S, Pos, End) | al_cons(bytes_byte(Llen), Acc)],
                    case (Dot < 0) of
                        true -> bytes_concat(lists:reverse(al_cons(bytes_byte(0), Acc1)));
                        false -> dns_encode_labels(S, al_wrap((Dot + 1)), N, Acc1)
                    end
            end
    end.

%% Encode host into an RFC-1035 wire QNAME, returning nil on invalid hostname, empty labels, or control bytes.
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

%% Build a complete RFC-1035 standard recursive DNS query packet (RD=1, QDCOUNT=1) from an encoded qname.
% local
% -spec dns_build_query_qname(integer(), string(), integer()) -> string().
dns_build_query_qname(Txid, Qname, Qtype) ->
    Hdr0 = bytes_u32((((Txid bsr 8) band 255) bor (al_wrap(((Txid band 255) bsl 8)) bor 65536))),
    Hdr1 = bytes_u64(256),
    Tail = bytes_u32((((Qtype bsr 8) band 255) bor (al_wrap(((Qtype band 255) bsl 8)) bor 16777216))),
    (Hdr0 ++ Hdr1 ++ Qname ++ Tail).

%% Validate a DNS name chain at off with segment lower bound base, cumulative wire length nlen <= 255,
%% and strictly backward compression pointers (12 <= ptr < base, max 16 hops) preventing loops and forward jumps.
% local
% -spec dns_validate_name(string(), integer(), integer(), integer(), integer(), integer()) -> boolean().
dns_validate_name(Pkt, Off, Base, Plen, Nlen, Jumps) ->
    case ((Off < 12) orelse (Off >= Plen) orelse (Jumps > 16)) of
        true -> nil;
        false -> B = al_at(Pkt, Off),
        case (B =:= 0) of
            true -> (al_wrap((Nlen + 1)) =< 255);
            false -> case ((B band 192) =:= 192) of
                true -> case (al_wrap((Off + 1)) >= Plen) of
                    true -> nil;
                    false ->
                        Ptr = (al_wrap(((B band 63) bsl 8)) bor al_at(Pkt, al_wrap((Off + 1)))),
                        case ((Ptr < 12) orelse (Ptr >= Base)) of
                            true -> nil;
                            false -> dns_validate_name(Pkt, Ptr, Ptr, Plen, Nlen, al_wrap((Jumps + 1)))
                        end
                end;
                false -> case ((B band 192) =:= 0) of
                    true -> Nlen1 = al_wrap((al_wrap((Nlen + 1)) + B)),
                    Next = al_wrap((al_wrap((Off + 1)) + B)),
                    case ((Nlen1 > 254) orelse (Next >= Plen)) of
                        true -> nil;
                        false -> dns_validate_name(Pkt, Next, Base, Plen, Nlen1, Jumps)
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Skip an RFC-1035 domain name starting at off (segment start base, cumulative wire length nlen <= 255),
%% rejecting forward/header/looping compression pointers and truncated labels. Returns next offset or -1.
% local
% -spec dns_skip_name(string(), integer(), integer(), integer(), integer()) -> integer().
dns_skip_name(Pkt, Off, Base, Plen, Nlen) ->
    case ((Off < 12) orelse (Off >= Plen)) of
        true -> -1;
        false -> B = al_at(Pkt, Off),
        case (B =:= 0) of
            true -> case (al_wrap((Nlen + 1)) =< 255) of
                true -> al_wrap((Off + 1));
                false -> -1
            end;
            false -> case ((B band 192) =:= 192) of
                true -> case (al_wrap((Off + 1)) >= Plen) of
                    true -> -1;
                    false ->
                        Ptr = (al_wrap(((B band 63) bsl 8)) bor al_at(Pkt, al_wrap((Off + 1)))),
                        case ((Ptr < 12) orelse (Ptr >= Base)) of
                            true -> -1;
                            false -> case al_truthy(dns_validate_name(Pkt, Ptr, Ptr, Plen, Nlen, 1)) of
                                true -> al_wrap((Off + 2));
                                false -> -1
                            end
                        end
                end;
                false -> case ((B band 192) =:= 0) of
                    true -> Nlen1 = al_wrap((al_wrap((Nlen + 1)) + B)),
                    Next = al_wrap((al_wrap((Off + 1)) + B)),
                    case ((Nlen1 > 254) orelse (Next >= Plen)) of
                        true -> -1;
                        false -> dns_skip_name(Pkt, Next, Base, Plen, Nlen1)
                    end;
                    false -> -1
                end
            end
        end
    end.

%% Compare rem label bytes in pkt[po..) and qname[qo..) ASCII case-insensitively.
% local
% -spec dns_label_eq_ci_p(string(), integer(), string(), integer(), integer()) -> boolean().
dns_label_eq_ci_p(Pkt, Po, Qname, Qo, Rem) ->
    case (Rem =< 0) of
        true -> true;
        false ->
            A0 = al_at(Pkt, Po),
            B0 = al_at(Qname, Qo),
            A = case ((A0 >= 65) andalso (A0 =< 90)) of
                true -> al_wrap((A0 + 32));
                false -> A0
            end,
            B = case ((B0 >= 65) andalso (B0 =< 90)) of
                true -> al_wrap((B0 + 32));
                false -> B0
            end,
            case (A =:= B) of
                true -> dns_label_eq_ci_p(Pkt, al_wrap((Po + 1)), Qname, al_wrap((Qo + 1)), al_wrap((Rem - 1)));
                false -> nil
            end
    end.

%% Verify that the uncompressed Question QNAME at pkt[off..plen) matches wire qname case-insensitively.
%% Returns the byte offset immediately after the Question QNAME, or -1 on mismatch or truncation.
% local
% -spec dns_match_qname(string(), integer(), integer(), string(), integer(), integer()) -> integer().
dns_match_qname(Pkt, Off, Plen, Qname, Qoff, Qlen) ->
    case ((Qoff >= Qlen) orelse (Off >= Plen)) of
        true -> -1;
        false ->
            Qb = al_at(Qname, Qoff),
            Pb = al_at(Pkt, Off),
            case (not (Qb =:= Pb)) of
                true -> -1;
                false -> case (Qb =:= 0) of
                    true -> case (al_wrap((Qoff + 1)) =:= Qlen) of
                        true -> al_wrap((Off + 1));
                        false -> -1
                    end;
                    false -> case ((al_wrap((al_wrap((Qoff + 1)) + Qb)) > Qlen) orelse
                        (al_wrap((al_wrap((Off + 1)) + Pb)) >= Plen)) of
                        true -> -1;
                        false -> case (not al_truthy(dns_label_eq_ci_p(Pkt, al_wrap((Off + 1)), Qname, al_wrap((Qoff + 1)), Qb))) of
                            true -> -1;
                            false -> dns_match_qname(
                                Pkt,
                                al_wrap((al_wrap((Off + 1)) + Pb)),
                                Plen,
                                Qname,
                                al_wrap((al_wrap((Qoff + 1)) + Qb)),
                                Qlen
                            )
                        end
                    end
                end
            end
    end.

%% Format 4 bytes of A-record RDATA at pkt[off..off+4) as dotted-decimal IPv4 string.
% local
% -spec dns_fmt_ipv4_rdata(string(), integer()) -> string().
dns_fmt_ipv4_rdata(Pkt, Off) ->
    (al_str(al_at(Pkt, Off)) ++ "." ++ al_str(al_at(Pkt, al_wrap((Off + 1)))) ++ "." ++ al_str(al_at(Pkt, al_wrap((Off + 2)))) ++ "." ++ al_str(al_at(Pkt, al_wrap((Off + 3))))).

%% Map a 4-bit nibble 0..15 to its lowercase ASCII hex byte code.
% local
% -spec dns_hex_nib(integer()) -> integer().
dns_hex_nib(Nib) ->
    case (Nib < 10) of
        true -> al_wrap((48 + Nib));
        false -> al_wrap((87 + Nib))
    end.

%% Format a 16-bit integer v in lowercase hexadecimal without leading zeros using at most one slice.
% local
% -spec dns_hex16(integer()) -> string().
dns_hex16(V) ->
    case (V < 16) of
        true -> bytes_byte(dns_hex_nib(V));
        false ->
            C0 = dns_hex_nib(((V bsr 12) band 15)),
            C1 = dns_hex_nib(((V bsr 8) band 15)),
            C2 = dns_hex_nib(((V bsr 4) band 15)),
            C3 = dns_hex_nib((V band 15)),
            W4 = bytes_u32((C0 bor (al_wrap((C1 bsl 8)) bor (al_wrap((C2 bsl 16)) bor al_wrap((C3 bsl 24)))))),
            case (V >= 4096) of
                true -> W4;
                false -> case (V >= 256) of
                    true -> al_sub(W4, 1, 4);
                    false -> al_sub(W4, 2, 4)
                end
            end
    end.

%% Drop k leading elements from a list of 16-bit words.
% local
% -spec dns_drop_words(list(integer()), integer()) -> list(integer()).
dns_drop_words(Ws, K) ->
    case ((K =< 0) orelse (Ws =:= nil orelse Ws =:= [])) of
        true -> Ws;
        false -> dns_drop_words(al_cdr(Ws), al_wrap((K - 1)))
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

%% Emit canonical RFC-5952 IPv6 text chunks from remaining 16-bit groups starting at index i.
% local
% -spec dns_fmt_ipv6_loop(list(integer()), integer(), integer(), integer(), list(string())) -> string().
dns_fmt_ipv6_loop(Ws, I, Bpos, Blen, Acc) ->
    case ((I >= 8) orelse (Ws =:= nil orelse Ws =:= [])) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> case ((Blen >= 2) andalso (I =:= Bpos)) of
            true -> dns_fmt_ipv6_loop(dns_drop_words(Ws, Blen), al_wrap((I + Blen)), Bpos, Blen, al_cons("::", Acc));
            false -> NeedSep = ((I > 0) andalso (not ((Blen >= 2) andalso (I =:= al_wrap((Bpos + Blen)))))),
            Grp = dns_hex16(al_car(Ws)),
            Acc1 = case al_truthy(NeedSep) of
                true -> [Grp | al_cons(":", Acc)];
                false -> al_cons(Grp, Acc)
            end,
            dns_fmt_ipv6_loop(al_cdr(Ws), al_wrap((I + 1)), Bpos, Blen, Acc1)
        end
    end.

%% Format 16 bytes of AAAA-record RDATA at pkt[off..off+16) as a canonical IPv6 string.
% local
% -spec dns_fmt_ipv6_rdata(string(), integer()) -> string().
dns_fmt_ipv6_rdata(Pkt, Off) ->
    Ws = dns_ipv6_words(Pkt, Off, 0, nil),
    Br = dns_ipv6_best_run(Ws, 0, -1, 0, -1, 0),
    dns_fmt_ipv6_loop(Ws, 0, al_car(Br), al_cdr(Br), nil).

%% Skip and validate rem Authority/Additional RRs starting at off, returning next offset or -1 on error.
% local
% -spec dns_skip_rrs(string(), integer(), integer(), integer()) -> integer().
dns_skip_rrs(Pkt, Off, Plen, Rem) ->
    case (Rem =< 0) of
        true -> Off;
        false ->
            Off1 = dns_skip_name(Pkt, Off, Off, Plen, 0),
            case ((Off1 < 0) orelse (al_wrap((Off1 + 10)) > Plen)) of
                true -> -1;
                false ->
                    Rdlen = dns_read_u16(Pkt, al_wrap((Off1 + 8))),
                    Next = al_wrap((al_wrap((Off1 + 10)) + Rdlen)),
                    case (Next > Plen) of
                        true -> -1;
                        false -> dns_skip_rrs(Pkt, Next, Plen, al_wrap((Rem - 1)))
                    end
            end
    end.

%% Parse rem DNS answer RRs starting at off, returning (cons next-off ips) or nil on any malformed RR.
%% Rejects truncated RRs, bad names, and IN A / AAAA records with invalid RDLENGTH.
% local
% -spec dns_parse_answers(string(), integer(), integer(), integer(), integer(), list(string())) -> dnsanswersres() | nil.
dns_parse_answers(Pkt, Off, Plen, Rem, WantQtype, Acc) ->
    case (Rem =< 0) of
        true -> al_cons(Off, lists:reverse(Acc));
        false ->
            Off1 = dns_skip_name(Pkt, Off, Off, Plen, 0),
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
                        false -> case ((Rclass =:= 1) andalso (Rtype =:= 1) andalso (not (Rdlen =:= 4))) of
                            true -> nil;
                            false -> case ((Rclass =:= 1) andalso (Rtype =:= 28) andalso (not (Rdlen =:= 16))) of
                                true -> nil;
                                false -> Acc1 = case ((Rclass =:= 1) andalso (Rtype =:= 1) andalso ((WantQtype =:= 0) orelse (WantQtype =:= 1))) of
                                    true -> Ip = dns_fmt_ipv4_rdata(Pkt, Rdata),
                                    case al_truthy(dns_str_mem_p(Ip, Acc)) of
                                        true -> Acc;
                                        false -> al_cons(Ip, Acc)
                                    end;
                                    false -> case ((Rclass =:= 1) andalso (Rtype =:= 28) andalso ((WantQtype =:= 0) orelse (WantQtype =:= 28))) of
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
                    end
            end
    end.

%% Parse an RFC-1035 DNS response packet, returning (cons 'ok ips) on matching txid or nil on mismatch.
%% Rejects non-zero OPCODE/RCODE, TC=1, QDCOUNT > 1, mismatched questions, impossible header counts,
%% and truncated or malformed Answer, Authority, or Additional RRs.
% local
% -spec dns_parse_response(string(), integer(), string(), integer()) -> dnsparsedresp() | nil.
dns_parse_response(Pkt, ExpectedTxid, ExpectedQname, WantQtype) ->
    Plen = al_len(Pkt),
    case (Plen < 12) of
        true -> nil;
        false ->
            Txid = dns_read_u16(Pkt, 0),
            Flags = dns_read_u16(Pkt, 2),
            case ((not (Txid =:= ExpectedTxid)) orelse ((Flags band 32768) =:= 0)) of
                true -> nil;
                false -> case ((not ((Flags band 30720) =:= 0)) orelse
                    (not ((Flags band 15) =:= 0)) orelse
                    (not ((Flags band 512) =:= 0))) of
                    true -> [ok];
                    false -> Qdcount = dns_read_u16(Pkt, 4),
                    Ancount = dns_read_u16(Pkt, 6),
                    Nscount = dns_read_u16(Pkt, 8),
                    Arcount = dns_read_u16(Pkt, 10),
                    Aoff = case (Qdcount =:= 0) of
                        true -> 12;
                        false -> case (Qdcount =:= 1) of
                            true -> Qend = dns_match_qname(Pkt, 12, Plen, ExpectedQname, 0, al_len(ExpectedQname)),
                            case ((Qend < 0) orelse (al_wrap((Qend + 4)) > Plen)) of
                                true -> -1;
                                false ->
                                    Qtype = dns_read_u16(Pkt, Qend),
                                    Qclass = dns_read_u16(Pkt, al_wrap((Qend + 2))),
                                    case ((Qclass =:= 1) andalso ((WantQtype =:= 0) orelse (Qtype =:= WantQtype))) of
                                        true -> al_wrap((Qend + 4));
                                        false -> -1
                                    end
                            end;
                            false -> -1
                        end
                    end,
                    TotalRrs = al_wrap((Ancount + al_wrap((Nscount + Arcount)))),
                    case ((Aoff < 0) orelse (al_wrap((TotalRrs * 11)) > al_wrap((Plen - Aoff)))) of
                        true -> [ok];
                        false ->
                            Ans = dns_parse_answers(Pkt, Aoff, Plen, Ancount, WantQtype, nil),
                            case (Ans =:= nil orelse Ans =:= []) of
                                true -> [ok];
                                false -> case (dns_skip_rrs(Pkt, al_car(Ans), Plen, al_wrap((Nscount + Arcount))) < 0) of
                                    true -> [ok];
                                    false -> al_cons(ok, al_cdr(Ans))
                                end
                            end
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
            Npos = ipv6_scan_hex_end(S, Pos, N, 0),
            case (Npos < 0) of
                true -> al_cons(Head, Tail);
                false -> case ((Npos < N) andalso (al_at(S, Npos) =:= 46)) of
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

%% Canonicalize a validated nameserver literal into rt_acr_fmt_ipv4 / rt_acr_fmt_ipv6 form
%% without re-validating or allocating when already canonical (e.g. "127.0.0.1", "::1", "::").
% local
% -spec dns_canonical_ip(string(), boolean(), boolean()) -> string().
dns_canonical_ip(Ip, IsV4, IsV6) ->
    case (Ip =:= "localhost") of
        true -> "127.0.0.1";
        false -> case al_truthy(IsV4) of
            true -> N = al_len(Ip),
            case al_truthy(ipv4_canonical_p(Ip, 0, N, true)) of
                true -> Ip;
                false ->
                    Os = ipv4_octets(Ip, 0, N, nil),
                    (al_str(al_nth(0, Os)) ++ "." ++ al_str(al_nth(1, Os)) ++ "." ++ al_str(al_nth(2, Os)) ++ "." ++ al_str(al_nth(3, Os)))
            end;
            false -> case (not al_truthy(IsV6)) of
                true -> Ip;
                false -> case ((Ip =:= "::1") orelse (Ip =:= "::")) of
                    true -> Ip;
                    false -> N_1 = al_len(Ip),
                    StartsDc = ((N_1 >= 2) andalso (al_at(Ip, 0) =:= 58) andalso (al_at(Ip, 1) =:= 58)),
                    Parsed = case al_truthy(StartsDc) of
                        true -> dns_parse_ipv6_groups(Ip, 2, N_1, true, nil, nil);
                        false -> dns_parse_ipv6_groups(Ip, 0, N_1, nil, nil, nil)
                    end,
                    Head = lists:reverse(al_car(Parsed)),
                    Tail = lists:reverse(al_cdr(Parsed)),
                    Zcnt = al_wrap((8 - al_wrap((al_len(Head) + al_len(Tail))))),
                    Ws = (Head ++ dns_prepend_zeros(Zcnt, Tail)),
                    Br = dns_ipv6_best_run(Ws, 0, -1, 0, -1, 0),
                    dns_fmt_ipv6_loop(Ws, 0, al_car(Br), al_cdr(Br), nil)
                end
            end
        end
    end.

%% Clamp a positive millisecond timeout to [1, 86400000] (24h) so ns conversion never overflows 61-bit fixnums.
% local
% -spec dns_clamp_timeout(integer(), integer()) -> integer().
dns_clamp_timeout(TimeoutMs, DefaultMs) ->
    case (TimeoutMs =< 0) of
        true -> DefaultMs;
        false -> case (TimeoutMs > 86400000) of
            true -> 86400000;
            false -> TimeoutMs
        end
    end.

%% Receive loop on UDP fd waiting for a matching DNS response before deadline-ns.
%% Accepts only datagrams from server-ip:server-port; counts skips-left only on bad packets from
%% the queried server so spoofed traffic from unrelated ports cannot abort the query early.
% local
% !caps: !io
% -spec dns_recv_loop(integer(), integer(), string(), integer(), string(), integer(), integer(), integer()) -> list(string()).
dns_recv_loop(Fd, Txid, Qname, Qtype, ServerIp, ServerPort, DeadlineNs, SkipsLeft) ->
    Now = sys_time_ns(),
    RemNs = al_wrap((DeadlineNs - Now)),
    case ((RemNs =< 0) orelse (SkipsLeft =< 0)) of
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
                        true -> dns_recv_loop(Fd, Txid, Qname, Qtype, ServerIp, ServerPort, DeadlineNs, SkipsLeft);
                        false ->
                            Parsed = dns_parse_response(al_car(Rec), Txid, Qname, Qtype),
                            case (is_list(Parsed) andalso Parsed =/= []) of
                                true -> al_cdr(Parsed);
                                false -> dns_recv_loop(Fd, Txid, Qname, Qtype, ServerIp, ServerPort, DeadlineNs, al_wrap((SkipsLeft - 1)))
                            end
                    end
            end
    end.

%% Send one non-blocking RFC-1035 DNS query (qtype 1=A, 28=AAAA) to server-ip:server-port over UDP.
%% Returns a list of resolved IP strings, or nil on timeout/NXDOMAIN/malformed input or response.
% !caps: !io
% -spec acr_dns_query_server(string(), string(), integer(), integer(), integer()) -> list(string()).
acr_dns_query_server(Host, ServerIp, ServerPort, Qtype, TimeoutMs) ->
    case ((ServerPort < 1) orelse (ServerPort > 65535) orelse (Qtype < 0) orelse (Qtype > 65535)) of
        true -> nil;
        false ->
            IsV4 = ipv4_literal_p(ServerIp),
            IsV6 = case al_truthy(IsV4) of
                true -> nil;
                false -> ipv6_literal_p(ServerIp)
            end,
            SrvOk = case IsV4 of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case IsV6 of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            (ServerIp =:= "localhost")
                    end
            end,
            case (not al_truthy(SrvOk)) of
                true -> nil;
                false ->
                    Qname = dns_encode_qname(Host),
                    case (Qname =:= nil orelse Qname =:= []) of
                        true -> nil;
                        false ->
                            Tmo = dns_clamp_timeout(TimeoutMs, 2000),
                            Now = sys_time_ns(),
                            Txid0 = (((Now bsr 4) bor (Now bsr 20)) band 65535),
                            Txid = case (Txid0 =:= 0) of
                                true -> 1;
                                false -> Txid0
                            end,
                            Pkt = dns_build_query_qname(Txid, Qname, Qtype),
                            CanonSrv = dns_canonical_ip(ServerIp, IsV4, IsV6),
                            BindHost = case al_truthy(IsV6) of
                                true -> "::";
                                false -> "0.0.0.0"
                            end,
                            Bp = acr_udp_bind_opt(BindHost, 0),
                            case (Bp =:= nil orelse Bp =:= []) of
                                true -> nil;
                                false ->
                                    Fd = al_car(Bp),
                                    Sent = acr_udp_send_to_opt(Fd, CanonSrv, ServerPort, Pkt, Tmo),
                                    case ((Sent =:= nil orelse Sent =:= []) orelse (not (Sent =:= al_len(Pkt)))) of
                                        true ->
                                            acr_udp_close(Fd),
                                            nil;
                                        false ->
                                            Res = dns_recv_loop(
                                                Fd,
                                                Txid,
                                                Qname,
                                                Qtype,
                                                CanonSrv,
                                                ServerPort,
                                                al_wrap((sys_time_ns() + al_wrap((Tmo * 1000000)))),
                                                256
                                            ),
                                            acr_udp_close(Fd),
                                            Res
                                    end
                            end
                    end
            end
    end.

%% Collect elements of ys not present in xs or acc (in reverse order).
% local
% -spec dns_merge_filter(list(string()), list(string()), list(string())) -> list(string()).
dns_merge_filter(Xs, Ys, Acc) ->
    case (Ys =:= nil orelse Ys =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_truthy(dns_str_mem_p(al_car(Ys), Xs)) orelse al_truthy(dns_str_mem_p(al_car(Ys), Acc))) of
            true -> dns_merge_filter(Xs, al_cdr(Ys), Acc);
            false -> dns_merge_filter(Xs, al_cdr(Ys), al_cons(al_car(Ys), Acc))
        end
    end.

%% Append elements of ys not already in xs (preserving order in linear time).
% local
% -spec dns_merge_ips(list(string()), list(string())) -> list(string()).
dns_merge_ips(Xs, Ys) ->
    case (Ys =:= nil orelse Ys =:= []) of
        true -> Xs;
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> dns_merge_filter(nil, Ys, nil);
            false -> Extra = dns_merge_filter(Xs, Ys, nil),
            case (Extra =:= nil orelse Extra =:= []) of
                true -> Xs;
                false -> (Xs ++ Extra)
            end
        end
    end.

%% Split remaining budget rem-ns evenly across slots without overflowing 61-bit fixnums.
% local
% -spec dns_slot_timeout_ms(integer(), integer()) -> integer().
dns_slot_timeout_ms(RemNs, Slots) ->
    RemMs = al_wrap(al_div(al_wrap((RemNs + 999999)), 1000000)),
    S = case (Slots < 1) of
        true -> 1;
        false -> Slots
    end,
    Per = al_wrap(al_div(al_wrap((RemMs + al_wrap((S - 1)))), S)),
    case (Per < 1) of
        true -> 1;
        false -> Per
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
                    PerMs = dns_slot_timeout_ms(RemNs, Slots4),
                    Srv = al_car(Servers),
                    Ips4 = acr_dns_query_server(Host, Srv, 53, 1, PerMs),
                    Rem2Ns = al_wrap((DeadlineNs - sys_time_ns())),
                    Slots6 = al_wrap((Slots4 - 1)),
                    Ips6 = case (Rem2Ns > 0) of
                        true -> acr_dns_query_server(Host, Srv, 53, 28, dns_slot_timeout_ms(Rem2Ns, Slots6));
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
    Hlen = al_len(Host),
    case ((Hlen =< 0) orelse (Hlen > 254) orelse (not al_truthy(dns_bytes_clean_p(Host, 0, Hlen)))) of
        true -> nil;
        false -> case (al_truthy(ipv4_literal_p(Host)) orelse al_truthy(ipv6_literal_p(Host))) of
            true -> [Host];
            false -> FromHosts = dns_lookup_hosts(Host),
            case (is_list(FromHosts) andalso FromHosts =/= []) of
                true -> FromHosts;
                false ->
                    Servers = dns_parse_resolv_conf(),
                    case (Servers =:= nil orelse Servers =:= []) of
                        true -> nil;
                        false ->
                            Tmo = dns_clamp_timeout(TimeoutMs, 3000),
                            dns_try_servers(Host, Servers, al_wrap((sys_time_ns() + al_wrap((Tmo * 1000000)))))
                    end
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
%% This does not select the backend; use acr-net-uring-shards to check what is running.
% !caps: !io
% -spec acr_net_uring_probe() -> integer().
acr_net_uring_probe() ->
    R = a___acr_rt_tcp_write(0, al_vec([3, "", 0, 0, ""]), 0),
    case (R =:= nil orelse R =:= []) of
        true -> -38;
        false -> R
    end.

%% Count active io_uring shards without initializing the reactor (0 = inactive or all epoll).
% !caps: !io
% -spec acr_net_uring_shards() -> integer().
acr_net_uring_shards() ->
    R = a___acr_rt_tcp_write(0, al_vec([4, "", 0, 0, ""]), 0),
    case (R =:= nil orelse R =:= []) of
        true -> 0;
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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

