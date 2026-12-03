% [Alien pure view (erlang) | 8 fns, 1 structs | 6 effectful]
% effects: spawn=3
-module(alien_mod).
-export([demo/0]).
-export_type([workerid/0, workerpids/0, echotuple/0]).

%% Integer identifier assigned to each spawned Fibonacci worker actor.
-type workerid() :: integer().

%% Ordered list of spawned worker actor PIDs.
-type workerpids() :: list(pid()).

%% Summary tuple carrying echoed byte count, sample byte, string, and SIMD vectors.
-type echotuple() :: list(any()).

%% Message protocol ADT exchanged between the demo parent and worker/echo actors.
%% -type actormsg() :: {workresult, workerid(), integer()} | {binbatch, string(), list(float()), list(integer())} | {echoreply, integer(), integer(), string(), list(float()), list(integer())}.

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
%% Actor entry point that computes fib(n) on its own thread and sends WorkResult to parent.
% local
% !caps: !actors
% -spec worker(pid(), workerid(), integer()) -> any().
worker(Parent, Id, N) ->
    (Parent ! {workresult, Id, fib(N, 0, 1)}).

%% Spawns one Fibonacci worker actor per worker id and returns their collected pids.
% local
% !caps: !actors
% -spec spawn_fib_workers(pid(), list(workerid()), integer(), workerpids()) -> workerpids().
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
% -spec echo_bin(pid()) -> any().
echo_bin(Parent) ->
    receive
        {binbatch, B, Fv, Uv} -> (Parent ! {echoreply, al_len(B), al_at(B, 0), B, Fv, Uv})
    after 5000 ->
        error("Timed out waiting for BinBatch")
    end.

%% Awaits a non-empty EchoReply (5-second timeout) and unpacks its fields for identity and sum checks.
% local
% !caps: !actors
% -spec recv_echo() -> echotuple().
recv_echo() ->
    receive
        {echoreply, Nb, B0, Buf, Fv, Uv} when (Nb > 0) -> [Nb, B0, Buf, Fv, Uv]
    after 5000 ->
        error("Timed out waiting for EchoReply")
    end.

%% Runs 4 parallel Fibonacci workers and a 2-actor zero-copy 1 MiB SHARED_BIN + SIMD fan-out check.
% !caps: !actors
demo() ->
    Me = self(),
    _Workers = spawn_fib_workers(Me, [1, 2, 3, 4], 30, nil),
    Total = collect_results(4, 0),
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
    B1 = al_nth(2, R1),
    B2 = al_nth(2, R2),
    Fv1 = al_nth(3, R1),
    Uv1 = al_nth(4, R1),
    [
        'actors-ok',
        [workers, 4, fib30x4, Total],
        [
            'zerocopy-bytes',
            al_nth(0, R1),
            'ptr-eq-1',
            (Sb =:= B1),
            'ptr-eq-2',
            (B1 =:= B2),
            'f32-sum',
            trunc(al_vec_sum(Fv1)),
            'u8-sum',
            al_vec_sum(Uv1)
        ]
    ].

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

al_vec_sum({al_vec, L}) -> lists:sum(L);
al_vec_sum(L) when is_list(L) -> lists:sum(L).

