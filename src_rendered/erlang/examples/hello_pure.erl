% [Alien pure view (erlang) | 11 fns, 3 structs | 0 effectful]
-module(alien_mod).
-export([adt_core__unwrap_or/2, adt_core__score_result/1, swap/1, apply_twice/2, demo/0]).
-export_type([entryvec/0, scoremap/0, entryindex/0]).

%% Generic single-field immutable wrapper struct.
-record(adt_core__box, {val}).

%% Optional value ADT representing either absence (`None`) or a present payload (`Some`).
%% -type adt_core__option(A) :: {none} | {some, A}.

%% Fallible outcome ADT representing either a success value (`Ok`) or an error message (`Err`).
%% -type adt_core__result(Ok, Err) :: {ok, Ok} | {err, Err}.

%% Fixed-element integer vector representing one agent's `(index, index^2)` entry.
-type entryvec() :: list(integer()).

%% Map associating string keys with 64-bit integer scores.
-type scoremap() :: #{string() => integer()}.

%% Map indexing agent name strings to their `EntryVec` pairs.
-type entryindex() :: #{string() => entryvec()}.

% module adt.core

adt_core__make_box(Val) -> #adt_core__box{val = Val}.
adt_core__box_p(X) -> is_record(X, adt_core__box).
adt_core__box_val(#adt_core__box{val = Val}) -> Val.
adt_core__box_with_val(Rec, Val) -> Rec#adt_core__box{val = Val}.

%% Extracts a positive Some payload or falls back to preserve the >= 0 refinement postcondition.
% -spec adt_core__unwrap_or(adt_core__option(integer()), integer()) -> integer().
adt_core__unwrap_or(Opt, Fallback) ->
    al_assert((Fallback >= 0), "requires"),
    Result_1 = case Opt of
        {none} -> Fallback;
        {some, V} when (V > 0) -> V;
        {some, _} -> Fallback;
        _ -> nil
    end,
    al_assert((Result_1 >= 0), "ensures"),
    Result_1.

%% Demonstrates nested Option/Result pattern matching with :when guards and a non-negative refinement.
% -spec adt_core__score_result(adt_core__option(adt_core__result(integer(), string()))) -> integer().
adt_core__score_result(Opt) ->
    Result_1 = case Opt of
        {none} -> 0;
        {some, {ok, N}} when (N > 10) -> (N * 2);
        {some, {ok, N_1}} when (N_1 > 0) -> N_1;
        {some, {ok, _}} -> 0;
        {some, {err, _Msg}} -> 0;
        _ -> nil
    end,
    al_assert((Result_1 >= 0), "ensures"),
    Result_1.

%% Generic polymorphic pair swap demonstrating explicit function-level type parameters.
% -spec swap({A, B}) -> {B, A}.
swap(P) ->
    al_cons(al_cdr(P), al_car(P)).

%% Applies a statically checked unary endomorphism twice to a polymorphic value.
% -spec apply_twice(fun((A) -> A), A) -> A.
apply_twice(F, X) ->
    F(F(X)).

%% Caps a refined positive integer at 100 while preserving the >= 0 postcondition.
% local
% -spec clamp_pos(integer()) -> integer().
clamp_pos(X) ->
    al_assert((X > 0), "requires"),
    Result_1 = case (X > 100) of
        true -> 100;
        false -> X
    end,
    al_assert((Result_1 >= 0), "ensures"),
    Result_1.

%% Populates a linear (!map str EntryVec) with "agent-<i>" -> #(i, i^2) entries using in-place (!vec i64) updates.
% local
% !unique: M: (!map str entryvec), -> (!map str entryvec)
% -spec build_unique_index(integer(), integer(), #{string() => entryvec()}) -> #{string() => entryvec()}.
build_unique_index(I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            K = ("agent-" ++ al_str(I)),
            V0 = al_vec([0, 0]),
            V1 = al_put(V0, 0, I),
            V2 = al_put(V1, 1, (I * I)),
            build_unique_index((I + 1), N, al_put(M, K, V2))
    end.

%% Increments every element in [i, n) of a linear !i32-vec in place via tail recursion.
% local
% !unique: Iv: !i32-vec, -> !i32-vec
% -spec bump_i32(list(integer()), integer(), integer()) -> list(integer()).
bump_i32(Iv, I, N) ->
    case (I >= N) of
        true -> Iv;
        false -> bump_i32(al_put(Iv, I, (al_at(Iv, I) + 1)), (I + 1), N)
    end.

%% Exercises packed f32-vec, !i32-vec, and u8-vec SIMD primitives and collects their scalar results.
% local
% -spec simd_summary() -> list(integer()).
simd_summary() ->
    Fv = al_vec([1.0, 2.0, 3.0, 4.0]),
    Fv2 = f32_vec_scale(Fv, 2.0),
    Fdot = trunc(f32_vec_dot(Fv, Fv2)),
    Iv0 = al_vec(lists:duplicate(4, 10)),
    Iv1 = bump_i32(Iv0, 0, 4),
    Isum = al_vec_sum(Iv1),
    Uv = al_vec([65, 76, 73, 69, 78]),
    Uidx = u8_vec_find(Uv, 73, 0),
    Usum = al_vec_sum(Uv),
    [Fdot, Isum, Uidx, Usum].

%% Returns map length along with the indexed id and square for key as multiple return values.
% local
% -spec stats(entryindex(), string()) -> any().
stats(M, Key) ->
    V = al_map_get_or(M, Key, al_vec([0, 0])),
    {values, al_len(M), al_vec_get_or(V, 0, 0), al_vec_get_or(V, 1, 0)}.

%% Looks up a default score from a typed ScoreMap with a non-negative fallback.
% local
% -spec default_score(scoremap(), string()) -> integer().
default_score(M, Key) ->
    al_map_get_or(M, Key, 0).

%% End-to-end pure v2 showcase combining qualified ADTs, parameterized containers, generics,
%% checked fn types, with-arena linear maps, SIMD vecs, and bytes-*.
demo() ->
    SeedPair = swap(al_cons(0, 19)),
    SeedVal = apply_twice(fun(N) -> (N + 1) end, al_car(SeedPair)),
    Boxed = adt_core__make_box(clamp_pos(SeedVal)),
    OptHit = {some, {ok, adt_core__box_val(Boxed)}},
    OptMiss = {none},
    Defaults = #{"fallback" => 7},
    Fallback = default_score(Defaults, "fallback"),
    ArenaRes = begin
        % with-arena
        M0 = #{},
        M1 = build_unique_index(0, 100, M0),
        OrigCnt = al_len(M1),
        M2 = maps:remove("agent-0", M1),
        SScore = adt_core__score_result(OptHit),
        SNone = adt_core__unwrap_or(OptMiss, Fallback),
        {values, Cnt, Id, Sq} = stats(M2, "agent-42"),
        [OrigCnt, Cnt, Id, Sq, SScore, SNone]
    end,
    Hdr = bytes_concat(["ALIN", bytes_u32(1), bytes_u64(42)]),
    Simd = simd_summary(),
    [
        'pure-ok',
        [
            'orig-len',
            al_nth(0, ArenaRes),
            'after-del',
            al_nth(1, ArenaRes),
            id,
            al_nth(2, ArenaRes),
            sq,
            al_nth(3, ArenaRes)
        ],
        ['adt-score', al_nth(4, ArenaRes), 'adt-none', al_nth(5, ArenaRes)],
        [
            'simd-f32-dot',
            al_nth(0, Simd),
            'i32-sum',
            al_nth(1, Simd),
            'u8-find',
            al_nth(2, Simd),
            'u8-sum',
            al_nth(3, Simd)
        ],
        [
            'bytes-len',
            al_len(Hdr),
            magic,
            al_sub(Hdr, 0, 4),
            ver,
            bytes_u32_at(Hdr, 4),
            val,
            bytes_u64_at(Hdr, 8)
        ]
    ].

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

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

al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    case K >= 0 andalso K < Len of
        true -> lists:nth(K + 1, L);
        false -> D
    end;
al_vec_get_or(_, _, _) -> erlang:error(badarg).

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

al_vec_sum({al_vec, L}) -> lists:sum(L);
al_vec_sum(L) when is_list(L) -> lists:sum(L).

