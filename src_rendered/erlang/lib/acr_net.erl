% [Alien pure view (erlang) | 12 fns, 0 structs | 12 effectful]
-module(acr_net).
-export([acr_tcp_listen/1, acr_tcp_accept/2, acr_tcp_connect/3, acr_tcp_read/3, acr_tcp_write/3, acr_tcp_close/1]).

% module acr_net

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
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
a___acr_rt_tcp_write(Fd, Data, TimeoutMs) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> case ((Fd >= 0) andalso is_list(Data) andalso (TimeoutMs >= -1)) of
            true -> 0;
            false -> nil
        end
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
%% Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !io
a___acr_rt_tcp_close(Fd) ->
    _T = sys_time_ns(),
    case (_T =:= 0) of
        true -> nil;
        false -> (Fd >= 0)
    end.

%% Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
%% Returns (cons listener-fd bound-port) on success, or nil on error.
% !caps: !io
% -spec acr_tcp_listen(integer()) -> any().
acr_tcp_listen(Port) ->
    a___acr_rt_tcp_listen(Port).

%% Accept one IPv4 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
%% Returns client fd on success, or nil on timeout/error.
% !caps: !io
% -spec acr_tcp_accept(integer(), integer()) -> any().
acr_tcp_accept(Lfd, TimeoutMs) ->
    a___acr_rt_tcp_accept(Lfd, TimeoutMs).

%% Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
%% Returns connected client fd on success, or nil on timeout/error.
% !caps: !io
% -spec acr_tcp_connect(string(), integer(), integer()) -> any().
acr_tcp_connect(Host, Port, TimeoutMs) ->
    a___acr_rt_tcp_connect(Host, Port, TimeoutMs).

%% Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
%% Returns a string ("" on EOF), or nil on timeout/error.
% !caps: !io
% -spec acr_tcp_read(integer(), integer(), integer()) -> any().
acr_tcp_read(Fd, MaxBytes, TimeoutMs) ->
    a___acr_rt_tcp_read(Fd, MaxBytes, TimeoutMs).

%% Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
%% Returns total bytes written on success, or nil on timeout/error.
% !caps: !io
% -spec acr_tcp_write(integer(), string(), integer()) -> any().
acr_tcp_write(Fd, Data, TimeoutMs) ->
    a___acr_rt_tcp_write(Fd, Data, TimeoutMs).

%% Remove TCP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
% !caps: !io
% -spec acr_tcp_close(integer()) -> any().
acr_tcp_close(Fd) ->
    a___acr_rt_tcp_close(Fd).

%% Alien semantics helpers

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

