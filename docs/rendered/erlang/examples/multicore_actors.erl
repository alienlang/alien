% [Alien pure view (erlang) | 10 fns, 1 structs | 8 effectful]
% effects: spawn=3
-module(alien_mod).
-export([demo/0]).
-export_type([workerid/0, echotuple/0, workersummary/0, zerocopysummary/0, actordemoresult/0, parentpid/0, workerpid/0, workerpids/0]).

%% Integer identifier assigned to each spawned Fibonacci worker actor.
-type workerid() :: integer().

%% Summary tuple carrying echoed byte count, sample byte, string, and SIMD vectors.
-type echotuple() :: {integer(), integer(), string(), list(float()), list(integer())}.

%% Summary tuple carrying worker count, worker total, and combined total with future result.
-type workersummary() :: {integer(), integer(), integer()}.

%% Summary tuple carrying echoed byte count, pointer-identity flags, and SIMD vector sums.
-type zerocopysummary() :: {integer(), boolean(), boolean(), integer(), integer()}.

%% Top-level result tuple returned by demo combining worker and zero-copy summaries.
-type actordemoresult() :: {atom(), workersummary(), zerocopysummary()}.

%% Message protocol ADT exchanged between the demo parent and worker/echo actors.
%% -type actormsg() :: {workresult, workerid(), integer()} | {binbatch, string(), list(float()), list(integer())} | {echoreply, integer(), integer(), string(), list(float()), list(integer())}.

%% Parent mailbox protocol: ActorMsg replies plus the raw binary the demo self-sends to promote SHARED_BIN.
%% -type parentmsg() :: actormsg() | string().

%% Handle to the demo parent actor, which accepts ParentMsg.
-type parentpid() :: pid().

%% Handle to a spawned worker or echo actor, which accepts the ActorMsg protocol.
-type workerpid() :: pid().

%% Ordered list of spawned worker actor PIDs.
-type workerpids() :: list(workerpid()).

%% Pure 0-tag compute helpers
%% Tail-recursive Fibonacci accumulator run concurrently across OS-thread worker actors.
% local
% -spec fib(integer(), integer(), integer()) -> integer().
fib(N, A, B) ->
    case (N =< 0) of
        true -> A;
        false -> fib((N - 1), B, (A + B))
    end.

%% Repeatedly self-concatenates a string k times to construct the 1 MiB zero-copy binary payload.
% local
% -spec dbl_str(string(), integer()) -> string().
dbl_str(S, K) ->
    case (K =< 0) of
        true -> S;
        false -> dbl_str((S ++ S), (K - 1))
    end.

%% Actor shell functions (!actors)
%% Launches a typed (future i64) computing fib(n) concurrently alongside actor workers.
% local
% !caps: !actors
% -spec spawn_fib_future(integer()) -> any().
spawn_fib_future(N) ->
    al_future(fun() -> fib(N, 0, 1) end).

%% Forces a nullable future via flow-sensitive futurep narrowing, returning 0 when absent.
% local
% !caps: !actors
% -spec await_opt_future(any() | nil) -> integer().
await_opt_future(F) ->
    case (is_tuple(F) andalso element(1, F) =:= al_future) of
        true -> al_force(F);
        false -> 0
    end.

%% Actor entry point that computes fib(n) on its own thread and sends WorkResult to parent.
% local
% !caps: !actors
% -spec worker(parentpid(), workerid(), integer()) -> atom().
worker(Parent, Id, N) ->
    (Parent ! {workresult, Id, fib(N, 0, 1)}),
    sent.

%% Spawns one Fibonacci worker actor per worker id and returns their collected pids.
% local
% !caps: !actors
% -spec spawn_fib_workers(parentpid(), list(workerid()), integer(), workerpids()) -> workerpids().
spawn_fib_workers(Parent, Ids, N, Acc) ->
    case (Ids =:= nil orelse Ids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            spawn_fib_workers(
                Parent,
                al_cdr(Ids),
                N,
                al_cons(spawn(fun() -> worker(Parent, al_car(Ids), N) end), Acc)
            )
    end.

%% Selectively receives k positive-id WorkResult messages into a sum, erroring on a 5-second timeout.
% local
% !caps: !actors
% -spec collect_results(integer(), integer()) -> integer().
collect_results(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false ->
            receive
                {workresult, Id, Val} when (Id > 0) -> collect_results((K - 1), (Acc + Val))
            after 5000 ->
                error("Timed out waiting for actor worker result")
            end
    end.

%% Receives a BinBatch and echoes its byte length, first byte, and handles back without copying buffers.
% local
% !caps: !actors
% -spec echo_bin(parentpid()) -> atom().
echo_bin(Parent) ->
    receive
        {binbatch, B, Fv, Uv} -> (Parent ! {echoreply, al_len(B), al_at(B, 0), B, Fv, Uv}),
        echoed
    after 5000 ->
        error("Timed out waiting for BinBatch")
    end.

%% Awaits a non-empty EchoReply (5-second timeout) and unpacks its fields into a typed EchoTuple.
% local
% !caps: !actors
% -spec recv_echo() -> echotuple().
recv_echo() ->
    receive
        {echoreply, Nb, B0, Buf, Fv, Uv} when (Nb > 0) -> al_vec([Nb, B0, Buf, Fv, Uv])
    after 5000 ->
        error("Timed out waiting for EchoReply")
    end.

%% Runs 4 parallel Fibonacci workers plus a typed (future i64) and a 2-actor zero-copy 1 MiB SHARED_BIN + SIMD check.
% !caps: !actors
% -spec demo() -> actordemoresult().
demo() ->
    Me = self(),
    FutFib = spawn_fib_future(30),
    _Workers = spawn_fib_workers(Me, [1, 2, 3, 4], 30, nil),
    Total = collect_results(4, 0),
    FutVal = await_opt_future(FutFib),
    Combine = fun(A, B) -> (A + B) end,
    GrandTotal = Combine(Total, FutVal),
    Big = dbl_str("ALIEN001", 17),
    _P = (Me ! Big),
    Sb = receive AlMsg_1 -> AlMsg_1 end,
    Fv = al_vec([1.0, 2.0, 3.0, 4.0]),
    Uv = al_vec([65, 76, 73, 69, 78]),
    W1 = spawn(fun() -> echo_bin(Me) end),
    W2 = spawn(fun() -> echo_bin(Me) end),
    (W1 ! {binbatch, Sb, Fv, Uv}),
    (W2 ! {binbatch, Sb, Fv, Uv}),
    R1 = recv_echo(),
    R2 = recv_echo(),
    B1 = al_at(R1, 2),
    B2 = al_at(R2, 2),
    Fv1 = al_at(R1, 3),
    Uv1 = al_at(R1, 4),
    al_vec([
        'actors-ok',
        al_vec([4, Total, GrandTotal]),
        al_vec([al_at(R1, 0), (Sb =:= B1), (B1 =:= B2), trunc(al_vec_sum(Fv1)), al_vec_sum(Uv1)])
    ]).

%% Alien semantics helpers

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

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_vec_sum({al_vec, L}) -> lists:sum(L);
al_vec_sum(L) when is_list(L) -> lists:sum(L).

al_future(Thunk) ->
    Ref = make_ref(),
    Parent = self(),
    spawn(fun() -> Parent ! {Ref, Thunk()} end),
    {al_future, Ref}.

al_force({al_future, Ref}) ->
    receive {Ref, Val} -> Val end.

