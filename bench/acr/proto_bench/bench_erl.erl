%%% bench/acr/proto_bench/bench_erl.erl -- Erlang/OTP arms of the ACR protocol suite.
%%%
%%% raft [N]   three replica processes plus a router process: the protocol and message flow of
%%%            lib/acr_raft.aln (25 ms ticks, staggered election timeouts, AppendEntries batches of
%%%            at most 128, InstallSnapshot, compaction every 256 applied entries), N serial commits.
%%% scale [N]  N live processes held at a barrier, then released and summed.
%%%
%%% Each prints one RESULT line with the workload timings, the CPU time (ns, all live scheduler
%%% threads, from /proc/self/task/*/schedstat) over the timed interval and VmHWM (KiB).
%%% Run with: erl +S 4:4 +P 1048576 -noshell -pa <dir> -s bench_erl main -extra <workload> [N]
-module(bench_erl).
-export([main/0]).

-define(TICK_MS, 25).
-define(MAX_BATCH, 128).
-define(COMPACT_AFTER, 256).

main() ->
    case init:get_plain_arguments() of
        ["raft" | Rest] -> cmd_raft(arg_int(Rest, 1024)), halt(0);
        ["scale" | Rest] -> cmd_scale(arg_int(Rest, 100000)), halt(0);
        _ ->
            io:format(standard_error, "usage: bench_erl <raft|scale> [N]~n", []),
            halt(2)
    end.

arg_int([S | _], _Default) -> list_to_integer(S);
arg_int([], Default) -> Default.

fail(Fmt, Args) ->
    io:format(standard_error, "bench_erl FAIL: " ++ Fmt ++ "~n", Args),
    halt(1).

%% ---------------------------------------------------------------------------
%% Process measurements shared with the Alien, Go and Node arms
%% ---------------------------------------------------------------------------

cpu_ns() ->
    case file:list_dir("/proc/self/task") of
        {ok, Tids} ->
            lists:foldl(
              fun(T, Acc) ->
                      case file:read_file("/proc/self/task/" ++ T ++ "/schedstat") of
                          {ok, B} -> [F | _] = binary:split(B, <<" ">>), Acc + binary_to_integer(F);
                          _ -> Acc
                      end
              end, 0, Tids);
        _ -> 0
    end.

vmhwm_kb() ->
    {ok, B} = file:read_file("/proc/self/status"),
    [_, Rest] = binary:split(B, <<"VmHWM:">>),
    [Num | _] = binary:split(string:trim(Rest, leading), <<" ">>),
    binary_to_integer(Num).

%% ---------------------------------------------------------------------------
%% Scale: N live processes at a barrier
%% ---------------------------------------------------------------------------

cmd_scale(N) ->
    Self = self(),
    Cpu0 = cpu_ns(),
    T0 = erlang:monotonic_time(nanosecond),
    Pids = spawn_workers(Self, 1, N, []),
    recv_ready(N),
    T1 = erlang:monotonic_time(nanosecond),
    release(Pids),
    Sum = collect(N, N, 0),
    T2 = erlang:monotonic_time(nanosecond),
    Cpu2 = cpu_ns(),
    Sum =:= N * (N + 1) div 2 orelse fail("scale: checksum mismatch", []),
    io:format("RESULT workload=scale n=~b elapsed_ns=~b spawn_ns=~b barrier_sum_ns=~b vmhwm_kb=~b checksum=~b cpu_ns=~b~n",
              [N, T2 - T0, T1 - T0, T2 - T1, vmhwm_kb(), Sum, Cpu2 - Cpu0]).

spawn_workers(_Parent, I, N, Acc) when I > N -> Acc;
spawn_workers(Parent, I, N, Acc) ->
    P = spawn(fun() -> Parent ! ready, receive go -> Parent ! {id, I} end end),
    spawn_workers(Parent, I + 1, N, [P | Acc]).

recv_ready(0) -> ok;
recv_ready(K) -> receive ready -> recv_ready(K - 1) after 15000 -> fail("scale: ready timeout", []) end.

release([]) -> ok;
release([P | Rest]) -> P ! go, release(Rest).

collect(0, _N, Sum) -> Sum;
collect(K, N, Sum) ->
    receive
        {id, Id} when Id > 0, Id =< N -> collect(K - 1, N, Sum + Id);
        {id, _} -> fail("scale: invalid worker ID", [])
    after 15000 -> fail("scale: reply timeout", [])
    end.

%% ---------------------------------------------------------------------------
%% Raft replica
%% ---------------------------------------------------------------------------

-record(nd, {id, n, router, term = 0, role = follower, voted_for = none,
             log = #{}, last_index = 0, last_term = 0, commit = 0, applied = 0,
             snap_index = 0, snap_term = 0, snap_kv = #{}, kv = #{},
             next = #{}, match = #{}, votes = #{}, hint = -1, round = 0, acked = #{},
             pend = #{}, idle = 0, ticker}).

majority(Votes, Total) -> Total > 0 andalso Votes * 2 > Total.

term_at(I, #nd{snap_index = SI}) when I < SI -> -1;
term_at(I, #nd{snap_index = SI, snap_term = ST}) when I =:= SI -> ST;
term_at(I, #nd{last_index = LI}) when I > LI -> -1;
term_at(I, #nd{last_index = LI, last_term = LT}) when I =:= LI -> LT;
term_at(I, #nd{log = L}) -> case L of #{I := {T, _}} -> T; _ -> -1 end.

append_entry(T, I, Cmd, S = #nd{log = L}) ->
    S#nd{log = L#{I => {T, Cmd}}, last_index = I, last_term = T}.

drop_range(L, From, To) when From > To -> L;
drop_range(L, From, To) -> drop_range(maps:remove(From, L), From + 1, To).

copy_range(_Src, From, To, Acc) when From > To -> Acc;
copy_range(Src, From, To, Acc) -> copy_range(Src, From + 1, To, Acc#{From => maps:get(From, Src)}).

truncate_after(Keep, S = #nd{log = L, last_index = Last}) ->
    S#nd{log = drop_range(L, Keep + 1, Last), last_index = Keep, last_term = term_at(Keep, S)}.

step_down(T, S = #nd{term = Cur}) when T > Cur -> S#nd{term = T, role = follower, voted_for = none};
step_down(_T, S) -> S.

send_rpc(To, Rpc, #nd{id = Id, router = R}) -> R ! {rpc, Id, To, Rpc}.

apply_cmd({put, K, V, _}, KV) -> {KV#{K => V}, true};
apply_cmd({del, K, _, _}, KV) -> {maps:remove(K, KV), true};
apply_cmd({cas, K, Exp, New}, KV) ->
    case KV of #{K := Exp} -> {KV#{K => New}, true}; _ -> {KV, false} end;
apply_cmd(_, KV) -> {KV, true}.

%% Apply (applied, commit] and answer the leader's pending writes for those indices.
apply_committed(S = #nd{applied = A, commit = C}) when A >= C -> S;
apply_committed(S = #nd{applied = A, log = L, kv = KV, pend = P}) ->
    Idx = A + 1,
    {T, Cmd} = maps:get(Idx, L),
    {KV1, Ok} = apply_cmd(Cmd, KV),
    P1 = case P of
             #{Idx := {PT, ReplyTo, Ref}} ->
                 ReplyTo ! {reply, Ref, {bool, Ok andalso T =:= PT}},
                 maps:remove(Idx, P);
             _ -> P
         end,
    apply_committed(S#nd{applied = Idx, kv = KV1, pend = P1}).

client_append(Cmd, S = #nd{id = Id, term = T, last_index = Last, next = Nx, match = M}) ->
    Idx = Last + 1,
    S1 = append_entry(T, Idx, Cmd, S),
    S1#nd{next = Nx#{Id => Idx + 1}, match = M#{Id => Idx}}.

entries(_L, I, Hi, Acc) when I > Hi -> lists:reverse(Acc);
entries(L, I, Hi, Acc) -> {T, C} = maps:get(I, L), entries(L, I + 1, Hi, [{T, I, C} | Acc]).

replicate_rpc(Peer, S = #nd{last_index = Last, snap_index = SI}) ->
    Ni = min(maps:get(Peer, S#nd.next, Last + 1), Last + 1),
    case Ni =< SI of
        true -> {snap_req, S#nd.term, SI, S#nd.snap_term, S#nd.snap_kv, S#nd.round};
        false ->
            Prev = Ni - 1,
            Hi = min(Prev + ?MAX_BATCH, Last),
            {append_req, S#nd.term, Prev, term_at(Prev, S), entries(S#nd.log, Ni, Hi, []), S#nd.commit, S#nd.round}
    end.

%% Send each peer its owed AppendEntries, sharing one prebuilt RPC for caught-up peers.
broadcast_append(S = #nd{id = Id, n = N, last_index = Last, snap_index = SI, term = T, commit = C, round = R}) ->
    {FastNi, Fast} =
        case Last > SI of
            true ->
                {T2, Cmd} = maps:get(Last, S#nd.log),
                {Last, {append_req, T, Last - 1, term_at(Last - 1, S), [{T2, Last, Cmd}], C, R}};
            false -> {Last + 1, {append_req, T, Last, S#nd.last_term, [], C, R}}
        end,
    lists:foreach(
      fun(P) when P =:= Id -> ok;
         (P) ->
              Ni = min(maps:get(P, S#nd.next, Last + 1), Last + 1),
              send_rpc(P, case Ni =:= FastNi of true -> Fast; false -> replicate_rpc(P, S) end, S)
      end, lists:seq(0, N - 1)).

leader_round(S = #nd{round = R}) ->
    S1 = S#nd{round = R + 1},
    broadcast_append(S1),
    S1.

maybe_win(S = #nd{role = candidate, votes = V, n = N, id = Id, last_index = Last}) ->
    case majority(map_size(V), N) of
        true ->
            Peers = lists:seq(0, N - 1),
            S1 = S#nd{role = leader, next = maps:from_list([{P, Last + 1} || P <- Peers]),
                      match = maps:from_list([{P, 0} || P <- Peers])},
            S2 = client_append({noop, <<>>, <<>>, <<>>}, S1),
            leader_round(S2#nd{hint = Id, acked = #{}});
        false -> S
    end;
maybe_win(S) -> S.

start_election(S = #nd{id = Id, n = N, term = T}) ->
    S1 = S#nd{term = T + 1, role = candidate, voted_for = Id, votes = #{Id => true}, hint = -1},
    lists:foreach(fun(P) when P =:= Id -> ok;
                     (P) -> send_rpc(P, {vote_req, T + 1, S1#nd.last_index, S1#nd.last_term}, S1)
                  end, lists:seq(0, N - 1)),
    maybe_win(S1).

election_ticks(#nd{id = Id, n = N, term = T}) -> 6 + 2 * ((Id + 3 * T) rem N).

tick(S = #nd{role = leader}) -> leader_round(S);
tick(S = #nd{idle = I}) ->
    case I + 1 >= election_ticks(S) of
        true -> start_election(S#nd{idle = 0});
        false -> S#nd{idle = I + 1}
    end.

figure8(S, Idx) when Idx =< S#nd.commit -> S#nd.commit;
figure8(S = #nd{id = Id, n = N, match = M, last_index = Last, term = T}, Idx) ->
    case term_at(Idx, S) =:= T of
        false -> S#nd.commit;
        true ->
            Count = length([P || P <- lists:seq(0, N - 1),
                                 (case P =:= Id of true -> Last; false -> maps:get(P, M, 0) end) >= Idx]),
            case majority(Count, N) of true -> Idx; false -> figure8(S, Idx - 1) end
    end.

%% Merge contiguous entries after Prev, truncating only on a term conflict above the commit point.
merge([], Expected, S) -> {ok, Expected - 1, S};
merge([{T, I, C} | Rest], Expected, S = #nd{snap_index = SI, last_index = Last}) ->
    if
        I =/= Expected -> error;
        I < SI -> merge(Rest, Expected + 1, S);
        I =:= SI, T =:= S#nd.snap_term -> merge(Rest, Expected + 1, S);
        I =:= SI -> error;
        I > Last + 1 -> error;
        I =:= Last + 1 -> merge(Rest, Expected + 1, append_entry(T, I, C, S));
        true ->
            case term_at(I, S) =:= T of
                true -> merge(Rest, Expected + 1, S);
                false when I =< S#nd.commit -> error;
                false -> merge(Rest, Expected + 1, append_entry(T, I, C, truncate_after(I - 1, S)))
            end
    end.

on_append_req(From, {append_req, T, Prev, PrevT, Ents, LC, Rnd}, S0 = #nd{term = Cur}) ->
    {Ok, S2} =
        case T >= Cur of
            false -> {false, S0};
            true ->
                S1 = (step_down(T, S0))#nd{role = follower},
                PrevOk = Prev >= 0 andalso not (Prev >= S1#nd.snap_index andalso term_at(Prev, S1) =/= PrevT),
                Merged = case {PrevOk, Ents} of
                             {false, _} -> error;
                             {true, []} -> {ok, Prev, S1};
                             {true, _} -> merge(Ents, Prev + 1, S1)
                         end,
                case Merged of
                    error -> {false, S1};
                    {ok, LastNew, Sm} ->
                        Commit = max(Sm#nd.commit, min(LC, LastNew)),
                        {true, apply_committed(Sm#nd{commit = Commit})}
                end
        end,
    Match = case Ok of true -> Prev + length(Ents); false -> S2#nd.last_index end,
    send_rpc(From, {append_resp, S2#nd.term, Ok, Match, Rnd}, S2),
    case T >= Cur of true -> S2#nd{hint = From, idle = 0}; false -> S2 end.

%% After a leader-side reply: record the ack round and keep replicating a lagging peer.
after_reply(From, T, Cur, Rnd, Success, S) ->
    case T =:= Cur andalso S#nd.role =:= leader of
        false -> S;
        true ->
            A = S#nd.acked,
            S1 = case Rnd > maps:get(From, A, 0) of true -> S#nd{acked = A#{From => Rnd}}; false -> S end,
            case (not Success) orelse maps:get(From, S1#nd.match, 0) < S1#nd.last_index of
                true -> send_rpc(From, replicate_rpc(From, S1), S1);
                false -> ok
            end,
            S1
    end.

advance_match(From, MatchIdx, S = #nd{match = M, next = Nx, last_index = Last}) ->
    Old = maps:get(From, M, 0),
    Mx = min(max(MatchIdx, Old), Last),
    S1 = S#nd{next = Nx#{From => Mx + 1}, match = M#{From => Mx}},
    case Mx > Old andalso Mx > S1#nd.commit of
        true -> S1#nd{commit = figure8(S1, Mx)};
        false -> S1
    end.

on_append_resp(From, {append_resp, T, Success, MatchIdx, Rnd}, S = #nd{term = Cur}) ->
    S1 = if
             T > Cur -> step_down(T, S);
             S#nd.role =/= leader; T < Cur -> S;
             Success -> advance_match(From, MatchIdx, S);
             true ->
                 Next0 = maps:get(From, S#nd.next, S#nd.last_index + 1) - 1,
                 Next = max(1, max(maps:get(From, S#nd.match, 0) + 1, min(MatchIdx + 1, Next0))),
                 S#nd{next = (S#nd.next)#{From => Next}}
         end,
    after_reply(From, T, Cur, Rnd, Success, apply_committed(S1)).

on_snap_req(From, {snap_req, T, LI, LT, KV, Rnd}, S0 = #nd{term = Cur}) ->
    {Ok, S2} =
        case T >= Cur andalso LI > 0 andalso LT >= 0 of
            false -> {false, S0};
            true ->
                S1 = (step_down(T, S0))#nd{role = follower},
                case LI =< S1#nd.commit orelse LI =< S1#nd.snap_index of
                    true -> {true, S1};
                    false ->
                        Same = term_at(LI, S1) =:= LT,
                        Log = case Same of
                                  true when LI =:= S1#nd.last_index -> #{};
                                  true -> drop_range(S1#nd.log, S1#nd.snap_index + 1, LI);
                                  false -> #{}
                              end,
                        {Last, LastT} = case Same of
                                            true -> {S1#nd.last_index, S1#nd.last_term};
                                            false -> {LI, LT}
                                        end,
                        {true, S1#nd{log = Log, last_index = Last, last_term = LastT, commit = LI, applied = LI,
                                     snap_index = LI, snap_term = LT, snap_kv = KV, kv = KV}}
                end
        end,
    send_rpc(From, {snap_resp, S2#nd.term, Ok, LI, Rnd}, S2),
    case T >= Cur of true -> S2#nd{hint = From, idle = 0}; false -> S2 end.

on_snap_resp(From, {snap_resp, T, Success, LI, Rnd}, S = #nd{term = Cur}) ->
    S1 = if
             T > Cur -> step_down(T, S);
             S#nd.role =/= leader; T < Cur; not Success -> S;
             true -> advance_match(From, LI, S)
         end,
    after_reply(From, T, Cur, Rnd, true, apply_committed(S1)).

on_rpc(From, {vote_req, T, LI, LT}, S0 = #nd{term = Cur}) ->
    {Granted, S2} =
        case T >= Cur of
            false -> {false, S0};
            true ->
                S1 = step_down(T, S0),
                VoteOk = S1#nd.voted_for =:= none orelse S1#nd.voted_for =:= From,
                LogOk = LT > S1#nd.last_term orelse (LT =:= S1#nd.last_term andalso LI >= S1#nd.last_index),
                case VoteOk andalso LogOk of
                    true when From =:= S1#nd.id -> {true, S1#nd{voted_for = From}};
                    true -> {true, S1#nd{voted_for = From, role = follower}};
                    false -> {false, S1}
                end
        end,
    send_rpc(From, {vote_resp, S2#nd.term, Granted}, S2),
    case Granted of true -> S2#nd{idle = 0}; false -> S2 end;
on_rpc(_From, {vote_resp, T, _}, S = #nd{term = Cur}) when T > Cur -> step_down(T, S);
on_rpc(From, {vote_resp, T, true}, S = #nd{term = T, role = candidate, votes = V}) ->
    maybe_win(S#nd{votes = V#{From => true}});
on_rpc(_From, {vote_resp, _, _}, S) -> S;
on_rpc(From, Rpc = {append_req, _, _, _, _, _, _}, S) -> on_append_req(From, Rpc, S);
on_rpc(From, Rpc = {append_resp, _, _, _, _}, S) -> on_append_resp(From, Rpc, S);
on_rpc(From, Rpc = {snap_req, _, _, _, _, _}, S) -> on_snap_req(From, Rpc, S);
on_rpc(From, Rpc = {snap_resp, _, _, _, _}, S) -> on_snap_resp(From, Rpc, S).

on_client(ReplyTo, Ref, _Cmd, S = #nd{role = Role, hint = H}) when Role =/= leader ->
    ReplyTo ! {reply, Ref, {not_leader, H}},
    S;
on_client(ReplyTo, Ref, Cmd, S) ->
    S1 = client_append(Cmd, S),
    S2 = S1#nd{pend = (S1#nd.pend)#{S1#nd.last_index => {S1#nd.term, ReplyTo, Ref}}},
    broadcast_append(S2),
    S2.

%% Snapshot applied entries once the retained prefix reaches the threshold (O(1) for the immutable kv).
compact(S = #nd{applied = A, snap_index = SI}) when A - SI < ?COMPACT_AFTER -> S;
compact(S = #nd{applied = Idx, snap_index = SI, last_index = Last, log = L}) ->
    Log = if
              Idx =:= Last -> #{};
              Last - Idx < Idx - SI -> copy_range(L, Idx + 1, Last, #{});
              true -> drop_range(L, SI + 1, Idx)
          end,
    S#nd{log = Log, snap_index = Idx, snap_term = term_at(Idx, S), snap_kv = S#nd.kv}.

progress(OldTerm, OldRole, S0) ->
    S1 = apply_committed(S0),
    S2 = case S1#nd.role =/= leader andalso map_size(S1#nd.pend) > 0 of
             true ->
                 maps:foreach(fun(_, {_, ReplyTo, Ref}) -> ReplyTo ! {reply, Ref, {bool, false}} end, S1#nd.pend),
                 S1#nd{pend = #{}};
             false -> S1
         end,
    S3 = compact(S2),
    case S3#nd.term =/= OldTerm orelse S3#nd.role =/= OldRole of
        true -> S3#nd.router ! {role, S3#nd.id, S3#nd.term, S3#nd.role};
        false -> ok
    end,
    S3.

node_loop(S = #nd{term = T, role = R}) ->
    receive
        {rpc, From, Rpc} -> node_loop(progress(T, R, on_rpc(From, Rpc, S)));
        {client, ReplyTo, Ref, Cmd} -> node_loop(progress(T, R, on_client(ReplyTo, Ref, Cmd, S)));
        {inspect, ReplyTo, Ref} ->
            ReplyTo ! {reply, Ref, {state, {S#nd.term, S#nd.last_index, S#nd.commit, S#nd.applied, R, S#nd.kv}}},
            node_loop(S);
        tick -> node_loop(progress(T, R, tick(S)));
        stop -> S#nd.ticker ! stop, ok
    end.

ticker(Node) ->
    receive stop -> ok after ?TICK_MS -> Node ! tick, ticker(Node) end.

node_start(S) ->
    Self = self(),
    node_loop(S#nd{ticker = spawn(fun() -> ticker(Self) end)}).

%% ---------------------------------------------------------------------------
%% Raft router and client
%% ---------------------------------------------------------------------------

-record(rt, {n, nodes, terms = #{}, roles = #{}, leader = -1, next_ref = 1, counter = 0, fwd = 0}).

refresh_leader(R = #rt{n = N, terms = Ts, roles = Rs}) ->
    {Best, _} = lists:foldl(
                  fun(Id, {B, BT}) ->
                          T = maps:get(Id, Ts, 0),
                          case maps:get(Id, Rs, follower) =:= leader andalso majority(N, N) andalso T > BT of
                              true -> {Id, T};
                              false -> {B, BT}
                          end
                  end, {-1, -1}, lists:seq(0, N - 1)),
    R#rt{leader = Best}.

router_loop(R = #rt{nodes = Nodes}) ->
    receive
        {rpc, From, To, Rpc} ->
            element(To + 1, Nodes) ! {rpc, From, Rpc},
            router_loop(R#rt{counter = R#rt.counter + 1, fwd = R#rt.fwd + 1});
        {role, Id, T, Role} ->
            router_loop(refresh_leader(R#rt{terms = (R#rt.terms)#{Id => T}, roles = (R#rt.roles)#{Id => Role}}));
        {attach, Ns} -> router_loop(R#rt{nodes = Ns});
        {new_ref, ReplyTo} ->
            ReplyTo ! {ref_reply, R#rt.next_ref},
            router_loop(R#rt{next_ref = R#rt.next_ref + 1});
        {client, ReplyTo, Ref, Target, Cmd} ->
            Tgt = case Target >= 0 of true -> Target; false -> R#rt.leader end,
            case Tgt >= 0 andalso Tgt < R#rt.n of
                true -> element(Tgt + 1, Nodes) ! {client, ReplyTo, Ref, Cmd};
                false -> ReplyTo ! {reply, Ref, {not_leader, -1}}
            end,
            router_loop(R);
        {inspect, ReplyTo, Ref, Id} ->
            element(Id + 1, Nodes) ! {inspect, ReplyTo, Ref},
            router_loop(R);
        {leader, ReplyTo, Ref} ->
            ReplyTo ! {reply, Ref, {leader, R#rt.leader}},
            router_loop(R);
        {stop, ReplyTo, Ref} ->
            [P ! stop || P <- tuple_to_list(Nodes)],
            ReplyTo ! {reply, Ref, {bool, true}}
    end.

start_cluster(N) ->
    Router = spawn(fun() -> router_loop(#rt{n = N}) end),
    Nodes = [spawn(fun() -> node_start(#nd{id = Id, n = N, router = Router}) end) || Id <- lists:seq(0, N - 1)],
    Router ! {attach, list_to_tuple(Nodes)},
    await_leader(Router, 3000),
    Router.

new_ref(Router) ->
    Router ! {new_ref, self()},
    receive {ref_reply, Ref} -> Ref after 2000 -> -1 end.

drain_stale(Ref) ->
    receive {reply, R, _} when R < Ref -> drain_stale(Ref) after 0 -> ok end.

call(Router, Msg, Timeout) ->
    case new_ref(Router) of
        -1 -> timeout;
        Ref ->
            drain_stale(Ref),
            Router ! setelement(3, Msg, Ref),
            receive {reply, Ref, Res} -> Res after Timeout -> timeout end
    end.

leader(Router) ->
    case call(Router, {leader, self(), 0}, 2000) of {leader, Id} -> Id; _ -> -1 end.

await_leader(Router, Budget) ->
    case leader(Router) of
        L when L >= 0; Budget =< 0 -> L;
        _ -> timer:sleep(10), await_leader(Router, Budget - 10)
    end.

put(Router, K, V, Budget) ->
    case call(Router, {client, self(), 0, -1, {put, K, V, <<>>}}, Budget) of
        {bool, Ok} -> Ok;
        {not_leader, _} when Budget > 20 -> timer:sleep(15), put(Router, K, V, Budget - 20);
        _ -> false
    end.

inspect(Router, Id) ->
    case call(Router, {inspect, self(), 0, Id}, 2000) of {state, St} -> St; _ -> nil end.

commit_all(_Router, I, N) when I > N -> ok;
commit_all(Router, I, N) ->
    B = integer_to_binary(I),
    put(Router, B, B, 2000) orelse fail("raft: commit failed at ~b", [I]),
    commit_all(Router, I + 1, N).

await_applied(Router, Id, Last, Budget) ->
    case inspect(Router, Id) of
        St = {_, Last, Last, Last, _, _} -> St;
        _ when Budget =:= 0 -> fail("raft: replica did not converge: ~b", [Id]);
        _ -> timer:sleep(10), await_applied(Router, Id, Last, Budget - 1)
    end.

sum_values(_KV, I, N, Sum) when I > N -> Sum;
sum_values(KV, I, N, Sum) ->
    B = integer_to_binary(I),
    case KV of
        #{B := B} -> sum_values(KV, I + 1, N, Sum + I);
        _ -> fail("raft: wrong value for key ~b", [I])
    end.

verify(_Router, _Leader, _Term, _N, 3, Sum) -> Sum;
verify(Router, Leader, Term, N, Id, Sum) ->
    {T, _, _, _, Role, KV} = await_applied(Router, Id, N + 1, 200),
    Want = case Id =:= Leader of true -> leader; false -> follower end,
    (T =:= Term andalso Role =:= Want andalso map_size(KV) =:= N) orelse fail("raft: unexpected replica state", []),
    verify(Router, Leader, Term, N, Id + 1, sum_values(KV, 1, N, Sum)).

cmd_raft(N) ->
    T0 = erlang:monotonic_time(nanosecond),
    Router = start_cluster(3),
    Leader = leader(Router),
    {Term, Last0, _, _, Role0, _} = case inspect(Router, Leader) of
                                        nil -> fail("raft: no initial leader", []);
                                        St -> St
                                    end,
    (Role0 =:= leader andalso Last0 =:= 1) orelse fail("raft: no initial leader or wrong startup log", []),
    T1 = erlang:monotonic_time(nanosecond),
    Cpu1 = cpu_ns(),
    commit_all(Router, 1, N),
    T2 = erlang:monotonic_time(nanosecond),
    Cpu2 = cpu_ns(),
    Sum = verify(Router, Leader, Term, N, 0, 0),
    (Sum =:= 3 * N * (N + 1) div 2 andalso call(Router, {stop, self(), 0}, 2000) =:= {bool, true})
        orelse fail("raft: checksum or shutdown failed", []),
    io:format("RESULT workload=raft n=~b elapsed_ns=~b election_ns=~b checksum=~b cpu_ns=~b vmhwm_kb=~b~n",
              [N, T2 - T1, T1 - T0, Sum, Cpu2 - Cpu1, vmhwm_kb()]).
