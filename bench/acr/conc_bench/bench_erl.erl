%%% bench/acr/conc_bench/bench_erl.erl -- Multi-language concurrency & HTTP benchmark (Erlang/BEAM)
-module(bench_erl).
-export([main/0]).

main() ->
    Args = init:get_plain_arguments(),
    case Args of
        ["pingpong" | Rest] ->
            cmd_pingpong(Rest),
            init:stop(0);
        ["ring" | Rest] ->
            cmd_ring(Rest),
            init:stop(0);
        ["fanout" | Rest] ->
            cmd_fanout(Rest),
            init:stop(0);
        ["churn" | Rest] ->
            cmd_churn(Rest),
            init:stop(0);
        ["http_server" | Rest] ->
            cmd_http_server(Rest);
        _ ->
            io:format(standard_error,
                      "Usage: bench_erl <pingpong|ring|fanout|churn|http_server> [args...]~n", []),
            init:stop(2)
    end.

parse_pos_or(Args, Idx, Default) ->
    case length(Args) >= Idx of
        true ->
            case string:to_integer(lists:nth(Idx, Args)) of
                {V, []} when V > 0 -> V;
                _ -> Default
            end;
        false ->
            Default
    end.

parse_nonneg_or(Args, Idx, Default) ->
    case length(Args) >= Idx of
        true ->
            case string:to_integer(lists:nth(Idx, Args)) of
                {V, []} when V >= 0 -> V;
                _ -> Default
            end;
        false ->
            Default
    end.

%% ---------------------------------------------------------------------------
%% Workload 1: pingpong [rounds]
%% ---------------------------------------------------------------------------

cmd_pingpong(Args) ->
    Rounds = parse_pos_or(Args, 1, 100000),
    Hops = Rounds * 2,
    Self = self(),
    Pong = spawn(fun() -> pp_pong_init(Self, Rounds) end),
    receive ready -> ok end,
    T0 = erlang:monotonic_time(nanosecond),
    Final = pp_ping_loop(Pong, Rounds, 0),
    T1 = erlang:monotonic_time(nanosecond),
    DtNs = max(1, T1 - T0),
    case Final =:= Rounds of
        true -> ok;
        false ->
            io:format(standard_error, "bench_erl pingpong FAIL: ~p != ~p~n", [Final, Rounds]),
            init:stop(1)
    end,
    io:format("RESULT workload=pingpong rounds=~p hops=~p elapsed_ns=~p elapsed_ms=~.2f ns_per_hop=~.2f checksum=~p~n",
              [Rounds, Hops, DtNs, DtNs / 1.0e6, DtNs / Hops, Final]).

pp_pong_init(Peer, Rounds) ->
    Peer ! ready,
    pp_pong_loop(Peer, Rounds).

pp_pong_loop(_Peer, 0) ->
    ok;
pp_pong_loop(Peer, Rem) ->
    receive
        Tok ->
            Peer ! (Tok + 1),
            pp_pong_loop(Peer, Rem - 1)
    end.

pp_ping_loop(_Pong, 0, Tok) ->
    Tok;
pp_ping_loop(Pong, Rem, Tok) ->
    Pong ! Tok,
    receive
        Rep when Rep =:= Tok + 1 ->
            pp_ping_loop(Pong, Rem - 1, Rep);
        Other ->
            io:format(standard_error, "bench_erl pingpong FAIL: expected ~p got ~p~n", [Tok + 1, Other]),
            init:stop(1)
    end.

%% ---------------------------------------------------------------------------
%% Workload 2: ring [N] [M]
%% ---------------------------------------------------------------------------

cmd_ring(Args) ->
    N = parse_pos_or(Args, 1, 1000),
    M = parse_pos_or(Args, 2, 100),
    Hops = N * M,
    Self = self(),
    TStart = erlang:monotonic_time(nanosecond),
    FirstNext = spawn_ring(N - 1, Self, M),
    FirstNext ! 0,
    receive
        0 -> ok;
        BadSync ->
            io:format(standard_error, "bench_erl ring FAIL: sync got ~p~n", [BadSync]),
            init:stop(1)
    end,
    T0 = erlang:monotonic_time(nanosecond),
    Final = ring_drive(FirstNext, M, 0),
    T1 = erlang:monotonic_time(nanosecond),
    DtNs = max(1, T1 - T0),
    TotNs = max(1, T1 - TStart),
    case Final =:= Hops of
        true -> ok;
        false ->
            io:format(standard_error, "bench_erl ring FAIL: ~p != ~p~n", [Final, Hops]),
            init:stop(1)
    end,
    io:format("RESULT workload=ring n=~p m=~p hops=~p elapsed_ns=~p elapsed_ms=~.2f total_ms=~.2f ns_per_hop=~.2f checksum=~p~n",
              [N, M, Hops, DtNs, DtNs / 1.0e6, TotNs / 1.0e6, DtNs / Hops, Final]).

spawn_ring(0, NextPid, _Revs) ->
    NextPid;
spawn_ring(Rem, NextPid, Revs) ->
    P = spawn(fun() -> ring_node_init(NextPid, Revs) end),
    spawn_ring(Rem - 1, P, Revs).

ring_node_init(NextPid, Revs) ->
    receive
        InitTok ->
            NextPid ! InitTok,
            ring_node_loop(NextPid, Revs)
    end.

ring_node_loop(_NextPid, 0) ->
    ok;
ring_node_loop(NextPid, Rem) ->
    receive
        Tok ->
            NextPid ! (Tok + 1),
            ring_node_loop(NextPid, Rem - 1)
    end.

ring_drive(_FirstNext, 0, Tok) ->
    Tok;
ring_drive(FirstNext, Rem, Tok) ->
    FirstNext ! (Tok + 1),
    receive
        Rep ->
            ring_drive(FirstNext, Rem - 1, Rep)
    end.

%% ---------------------------------------------------------------------------
%% Workload 3: fanout [N]
%% ---------------------------------------------------------------------------

cmd_fanout(Args) ->
    N = parse_pos_or(Args, 1, 50000),
    Expected = (N * (N + 1)) div 2,
    Self = self(),
    T0 = erlang:monotonic_time(nanosecond),
    Pids = spawn_fanout(Self, 1, N, []),
    recv_all_ready(N),
    broadcast_go(Pids),
    Sum = recv_sum_ids(N, 0),
    T1 = erlang:monotonic_time(nanosecond),
    DtNs = max(1, T1 - T0),
    case Sum =:= Expected of
        true -> ok;
        false ->
            io:format(standard_error, "bench_erl fanout FAIL: ~p != ~p~n", [Sum, Expected]),
            init:stop(1)
    end,
    io:format("RESULT workload=fanout n=~p elapsed_ns=~p elapsed_ms=~.2f checksum=~p~n",
              [N, DtNs, DtNs / 1.0e6, Sum]).

fanout_worker(Parent, Id) ->
    Parent ! ready,
    receive
        go -> Parent ! {id, Id}
    end.

spawn_fanout(_Parent, I, N, Acc) when I > N ->
    Acc;
spawn_fanout(Parent, I, N, Acc) ->
    P = spawn(fun() -> fanout_worker(Parent, I) end),
    spawn_fanout(Parent, I + 1, N, [P | Acc]).

recv_all_ready(0) ->
    ok;
recv_all_ready(Rem) ->
    receive
        ready -> recv_all_ready(Rem - 1)
    end.

broadcast_go([]) ->
    ok;
broadcast_go([P | Rest]) ->
    P ! go,
    broadcast_go(Rest).

recv_sum_ids(0, Acc) ->
    Acc;
recv_sum_ids(Rem, Acc) ->
    receive
        {id, Id} -> recv_sum_ids(Rem - 1, Acc + Id)
    end.

%% ---------------------------------------------------------------------------
%% Workload 4: churn [N] [batch]
%% ---------------------------------------------------------------------------

cmd_churn(Args) ->
    N = parse_pos_or(Args, 1, 10000),
    Batch = parse_pos_or(Args, 2, 64),
    Expected = (3 * N * (N - 1)) div 2 + 7 * N,
    Self = self(),
    T0 = erlang:monotonic_time(nanosecond),
    Chk = run_churn_waves(Self, 0, N, Batch, 0),
    T1 = erlang:monotonic_time(nanosecond),
    DtNs = max(1, T1 - T0),
    case Chk =:= Expected of
        true -> ok;
        false ->
            io:format(standard_error, "bench_erl churn FAIL: ~p != ~p~n", [Chk, Expected]),
            init:stop(1)
    end,
    io:format("RESULT workload=churn n=~p batch=~p elapsed_ns=~p elapsed_ms=~.2f us_per_actor=~.2f checksum=~p~n",
              [N, Batch, DtNs, DtNs / 1.0e6, DtNs / (N * 1000.0), Chk]).

run_churn_waves(_Parent, Done, Total, _Batch, Acc) when Done >= Total ->
    Acc;
run_churn_waves(Parent, Done, Total, Batch, Acc) ->
    K = min(Batch, Total - Done),
    spawn_churn_batch(Parent, Done, K),
    Acc2 = collect_churn_batch(K, K, Acc),
    run_churn_waves(Parent, Done + K, Total, Batch, Acc2).

spawn_churn_batch(_Parent, _NextId, 0) ->
    ok;
spawn_churn_batch(Parent, NextId, K) ->
    spawn_monitor(fun() -> Parent ! {val, 3 * NextId + 7} end),
    spawn_churn_batch(Parent, NextId + 1, K - 1).

collect_churn_batch(0, 0, Acc) ->
    Acc;
collect_churn_batch(RemVals, RemDowns, Acc) ->
    receive
        {val, V} ->
            collect_churn_batch(RemVals - 1, RemDowns, Acc + V);
        {'DOWN', _Ref, process, _Pid, normal} ->
            collect_churn_batch(RemVals, RemDowns - 1, Acc);
        {'DOWN', _Ref, process, _Pid, noproc} ->
            collect_churn_batch(RemVals, RemDowns - 1, Acc);
        Other ->
            io:format(standard_error, "bench_erl churn FAIL: unexpected ~p~n", [Other]),
            init:stop(1)
    end.

%% ---------------------------------------------------------------------------
%% Workload 5: http_server [port]
%% ---------------------------------------------------------------------------

-define(RESP_200_KA,
    <<"HTTP/1.1 200 OK\r\n"
      "Content-Type: application/json\r\n"
      "Content-Length: 34\r\n"
      "Connection: keep-alive\r\n\r\n"
      "{\"ok\":true,\"service\":\"conc_bench\"}">>).

-define(RESP_200_CLOSE,
    <<"HTTP/1.1 200 OK\r\n"
      "Content-Type: application/json\r\n"
      "Content-Length: 34\r\n"
      "Connection: close\r\n\r\n"
      "{\"ok\":true,\"service\":\"conc_bench\"}">>).

-define(RESP_404_KA,
    <<"HTTP/1.1 404 Not Found\r\n"
      "Content-Type: text/plain\r\n"
      "Content-Length: 9\r\n"
      "Connection: keep-alive\r\n\r\n"
      "Not Found">>).

cmd_http_server(Args) ->
    Port = parse_nonneg_or(Args, 1, 0),
    {ok, LSock} = gen_tcp:listen(Port, [
        binary,
        {ip, {127, 0, 0, 1}},
        {active, false},
        {reuseaddr, true},
        {nodelay, true},
        {backlog, 1024},
        {packet, http_bin}
    ]),
    {ok, BoundPort} = inet:port(LSock),
    io:format("READY ~p~n", [BoundPort]),
    accept_loop(LSock).

accept_loop(LSock) ->
    case gen_tcp:accept(LSock) of
        {ok, Sock} ->
            spawn(fun() -> conn_loop(Sock) end),
            accept_loop(LSock);
        {error, closed} ->
            ok;
        {error, _} ->
            accept_loop(LSock)
    end.

conn_loop(Sock) ->
    case gen_tcp:recv(Sock, 0, 15000) of
        {ok, {http_request, 'GET', {abs_path, <<"/bench">>}, _Vsn}} ->
            case drain_headers(Sock, true) of
                {ok, true} ->
                    case gen_tcp:send(Sock, ?RESP_200_KA) of
                        ok -> conn_loop(Sock);
                        {error, _} -> gen_tcp:close(Sock)
                    end;
                {ok, false} ->
                    _ = gen_tcp:send(Sock, ?RESP_200_CLOSE),
                    gen_tcp:close(Sock);
                error ->
                    gen_tcp:close(Sock)
            end;
        {ok, {http_request, _Method, _Uri, _Vsn}} ->
            case drain_headers(Sock, true) of
                {ok, true} ->
                    _ = gen_tcp:send(Sock, ?RESP_404_KA),
                    conn_loop(Sock);
                {ok, false} ->
                    _ = gen_tcp:send(Sock, ?RESP_404_KA),
                    gen_tcp:close(Sock);
                error ->
                    gen_tcp:close(Sock)
            end;
        {error, _} ->
            gen_tcp:close(Sock)
    end.

drain_headers(Sock, KeepAlive) ->
    case gen_tcp:recv(Sock, 0, 15000) of
        {ok, http_eoh} ->
            {ok, KeepAlive};
        {ok, {http_header, _, 'Connection', _, Val}} ->
            Lower = string:lowercase(Val),
            KA = (Lower =/= <<"close">>),
            drain_headers(Sock, KA);
        {ok, {http_header, _, _, _, _}} ->
            drain_headers(Sock, KeepAlive);
        _ ->
            error
    end.
