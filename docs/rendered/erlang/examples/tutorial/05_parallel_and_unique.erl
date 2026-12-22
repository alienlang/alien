% [Alien pure view (erlang) | 5 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([par_sum_batch/1, fill_buckets/3, analyze_parallel/0, main/0]).

%% Sums elements in [i, n) of a borrowed &i64-vec without copying.
% local
% &borrow: V: &i64-vec
% -spec sum_range(list(integer()), integer(), integer(), integer()) -> integer().
sum_range(V, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> sum_range(V, (I + 1), N, (Acc + al_at(V, I)))
    end.

%% Pure helper summing a borrowed batch of expense amounts via pure par-let (scheduled across available cores when beneficial).
% &borrow: V: &i64-vec
% -spec par_sum_batch(list(integer())) -> integer().
par_sum_batch(V) ->
    N = al_len(V),
    Mid = al_div(N, 2),
    % par-let
    Lo = sum_range(V, 0, Mid, 0),
    Hi = sum_range(V, Mid, N, 0),
    (Lo + Hi).

%% Fills a uniquely owned !i64-vec in place (zero extra copies; each i64-vec-set returns the unique handle).
% !unique: Buf: !i64-vec, -> !i64-vec
% -spec fill_buckets(list(integer()), integer(), integer()) -> list(integer()).
fill_buckets(Buf, I, N) ->
    case (I >= N) of
        true -> Buf;
        false -> fill_buckets(i64_vec_set(Buf, I, ((I + 1) * 100)), (I + 1), N)
    end.

%% Builds two unique !i64-vec buffers in place, sums both concurrently with pure par-let,
%% then updates slot 0 of buffer a in place (FBIP) and re-sums with zero copies.
% -spec analyze_parallel() -> {integer(), integer(), integer()}.
analyze_parallel() ->
    A = fill_buckets(al_vec(lists:duplicate(4, 0)), 0, 4),
    B = fill_buckets(al_vec(lists:duplicate(6, 0)), 0, 6),
    Totals = begin
        % par-let
        Ta = par_sum_batch(A),
        Tb = par_sum_batch(B),
        al_vec([Ta, Tb])
    end,
    A2 = i64_vec_set(A, 0, 500),
    AfterA = par_sum_batch(A2),
    al_vec([al_at(Totals, 0), al_at(Totals, 1), AfterA]).

%% Prints deterministic parallel totals and post-FBIP sum.
% !caps: !io
% -spec main() -> integer().
main() ->
    Res = analyze_parallel(),
    print(("Batch A=" ++ al_str(al_at(Res, 0)) ++ " Batch B=" ++ al_str(al_at(Res, 1)) ++ " After in-place update=" ++ al_str(al_at(Res, 2)))),
    0.

%% Alien semantics helpers

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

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

al_str({'$al_nf', pos_inf}) -> "inf";
al_str({'$al_nf', neg_inf}) -> "-inf";
al_str({'$al_nf', nan}) -> "nan";
al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

