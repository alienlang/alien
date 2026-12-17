% [Alien pure view (erlang) | 23 fns, 3 structs | 1 effectful]
-module(alien_mod).
-export([adt_core__unwrap_or/2, adt_core__score_result/1, swap/1, score_or/2, keep_seed/2, demo/0]).
-export_type([optscore/0, scorepair/0, arenareport/0, arenastats/0, adtstats/0, simdstats/0, headerinfo/0, demoresult/0]).

%% Generic single-field immutable wrapper struct.
-record(adt_core__box, {val}).

%% Optional value ADT representing either absence (`None`) or a present payload (`Some`).
%% -type adt_core__option(A) :: {none} | {some, A}.

%% Fallible outcome ADT representing either a success value (`Ok`) or an error message (`Err`).
%% -type adt_core__result(Ok, Err) :: {ok, Ok} | {err, Err}.

%% Non-negative 61-bit integer refinement alias.
% refine n: (>= n 0)
%% -type nonnegi64() :: integer().

%% Strictly positive 61-bit integer refinement alias.
% refine n: (> n 0)
%% -type posi64() :: integer().

%% Closed singleton symbol union tagging the outcome of demo.
%% -type purestatus() :: pure_ok | pure_degraded.

%% Optional integer score returning nil outside the supported tier range.
-type optscore() :: integer() | nil.

%% Fixed 2-tuple pairing quotient and remainder scores.
-type scorepair() :: {integer(), integer()}.

%% Fixed 6-tuple carrying budget, entry, and ADT scores produced inside the arena pass.
-type arenareport() :: {integer(), integer(), integer(), integer(), integer(), integer()}.

%% Fixed 4-tuple summarizing arena budget quotient, remainder, entry id, and squared id.
-type arenastats() :: {integer(), integer(), integer(), integer()}.

%% Fixed 2-tuple pairing scored Some/Ok and None fallback ADT outcomes.
-type adtstats() :: {integer(), integer()}.

%% Fixed 4-tuple summarizing packed i32-vec and u8-vec SIMD dot, sum, and find results.
-type simdstats() :: {integer(), integer(), integer(), integer()}.

%% Fixed 3-tuple packing magic tag, version number, and payload value.
-type headerinfo() :: {string(), integer(), integer()}.

%% Top-level result tuple returned by demo combining status, arena, ADT, SIMD, and header summaries.
-type demoresult() :: {atom(), arenastats(), adtstats(), simdstats(), headerinfo()}.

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
        {some, Res} -> case Res of
            {ok, N} when ((N > 10) andalso (N =< 1000000)) -> (N * 2);
            {ok, N_1} when (N_1 > 0) -> N_1;
            {ok, _} -> 0;
            {err, _Msg} -> 0;
            _ -> nil
        end;
        _ -> nil
    end,
    al_assert((Result_1 >= 0), "ensures"),
    Result_1.

%% Generic polymorphic tuple swap demonstrating explicit function-level type parameters.
% -spec swap({A, B}) -> {B, A}.
swap(P) ->
    al_vec([al_at(P, 1), al_at(P, 0)]).

%% Computes an optional tier bonus returning nil outside the supported 1..100 range.
% local
% -spec lookup_bonus(integer()) -> optscore().
lookup_bonus(Tier) ->
    case ((Tier > 0) andalso (Tier =< 100)) of
        true -> (Tier * 7);
        false -> nil
    end.

%% Unwraps a nullable score via flow-sensitive narrowing to a guaranteed i64.
% -spec score_or(optscore(), integer()) -> integer().
score_or(Opt, Fallback) ->
    case (not (Opt =:= nil orelse Opt =:= [])) of
        true -> Opt;
        false -> Fallback
    end.

%% Accepts any effect-annotated endomorphism and returns its seed value while preserving effect !e.
% !caps: !e
% -spec keep_seed(fun((A) -> A), A) -> A.
keep_seed(_F, X) ->
    X.

%% Caps a refined positive integer at 100 while preserving the >= 0 postcondition.
% local
% -spec clamp_pos(posi64()) -> nonnegi64().
clamp_pos(X) ->
    case (X > 100) of
        true -> 100;
        false -> X
    end.

%% Maps a closed PureStatus tag to its status code via exhaustive bare-key case (no catch-all arm).
% local
% -spec status_code(purestatus()) -> integer().
status_code(St) ->
    case St of
        'pure-ok' -> 1;
        'pure-degraded' -> 0;
        _ -> nil
    end.

%% Computes a boxed, clamped, and scored ADT value from a seed integer with verified refinements.
% local
% -spec compute_adt_score(integer()) -> integer().
compute_adt_score(Seed) ->
    Clamped = case (Seed > 0) of
        true -> clamp_pos(Seed);
        false -> 0
    end,
    Boxed = adt_core__make_box(Clamped),
    adt_core__score_result({some, {ok, adt_core__box_val(Boxed)}}).

%% Unwraps an empty Option against a non-negative fallback with verified refinements.
% local
% -spec compute_adt_none(integer()) -> integer().
compute_adt_none(Fallback) ->
    adt_core__unwrap_or(
        {none},
        case (Fallback >= 0) of
            true -> Fallback;
            false -> 0
        end
    ).

%% Increments elements [0, rem) of a linear 4-lane !i32-vec in place with verified bounds and termination.
% local
% -spec bump_i32(list(integer()), nonnegi64()) -> list(integer()).
bump_i32(Iv, Rem) ->
    % decreases: Rem
    case (Rem =< 0) of
        true -> Iv;
        false ->
            Idx = (Rem - 1),
            case ((Idx >= 0) andalso (Idx < al_len(Iv))) of
                true ->
                    Cur = al_at(Iv, Idx),
                    bump_i32(
                        i32_vec_set(
                            Iv,
                            Idx,
                            case ((Cur >= -1000000) andalso (Cur =< 1000000)) of
                                true -> (Cur + 1);
                                false -> Cur
                            end
                        ),
                        Idx
                    );
                false -> Iv
            end
    end.

%% Polymorphic bounded dot product requiring both packed i32 vectors to share the same static length N.
% local
% -spec dot_i32(list(integer()), list(integer())) -> nonnegi64().
dot_i32(A, B) ->
    Raw = i32_vec_dot(A, B),
    case ((Raw >= 0) andalso (Raw =< 1000000)) of
        true -> Raw;
        false -> 0
    end.

%% Allocates a 4-element !i32-vec initialized to 10 and increments every slot in place.
% local
% -spec make_bumped_i32() -> list(integer()).
make_bumped_i32() ->
    bump_i32(al_vec(lists:duplicate(4, 10)), 4).

%% Allocates the 4-lane packed i32 weight vector consumed by the dot product.
% local
% -spec make_weights_i32() -> list(integer()).
make_weights_i32() ->
    al_vec(lists:duplicate(4, 2)).

%% Builds the 5-byte u8 tag buffer carrying a marker byte at index 2.
% local
% -spec make_tags_u8() -> list(integer()).
make_tags_u8() ->
    u8_vec_set(al_vec(lists:duplicate(5, 65)), 2, 73).

%% Exercises packed length-indexed !i32-vec and u8-vec SIMD primitives and returns a fixed-arity SimdStats tuple.
% local
% -spec simd_summary() -> simdstats().
simd_summary() ->
    W0 = make_weights_i32(),
    Iv1 = make_bumped_i32(),
    Idot = dot_i32(W0, Iv1),
    IsumRaw = al_vec_sum(Iv1),
    Isum = case ((IsumRaw >= 0) andalso (IsumRaw =< 1000000)) of
        true -> IsumRaw;
        false -> 0
    end,
    Uv1 = make_tags_u8(),
    UidxRaw = u8_vec_find(Uv1, 73, 0),
    Uidx = case ((UidxRaw >= -1) andalso (UidxRaw =< 1000000)) of
        true -> UidxRaw;
        false -> -1
    end,
    UsumRaw = al_vec_sum(Uv1),
    Usum = case ((UsumRaw >= 0) andalso (UsumRaw =< 1000000)) of
        true -> UsumRaw;
        false -> 0
    end,
    al_vec([Idot, Isum, Uidx, Usum]).

%% Packs a fixed-arity heterogeneous header record as (tuple str i64 i64).
% local
% -spec make_header(string(), integer(), integer()) -> headerinfo().
make_header(Magic, Ver, Val) ->
    al_vec([Magic, Ver, Val]).

%% Returns a pure typed closure incrementing bounded integers by 2.
% local
% -spec make_stepper() -> fun((integer()) -> integer()).
make_stepper() ->
    fun(N) -> case ((N >= -1000) andalso (N =< 1000)) of
            true -> (N + 2);
            false -> 0
        end end.

%% Splits a bounded total into quotient and remainder via typed bind over (values ...).
% local
% -spec split_budget(integer()) -> scorepair().
split_budget(Total) ->
    case ((Total >= 0) andalso (Total =< 10000)) of
        true ->
            {values, Q, R} = {values, al_div(Total, 4), al_mod(Total, 4)},
            al_vec([Q, R]);
        false -> al_vec([0, 0])
    end.

%% Builds a 2-element length-indexed (vec i64 2) holding (id, id^2) for bounded id values.
% local
% -spec make_entry(integer()) -> list(integer()).
make_entry(Id) ->
    case ((Id >= 0) andalso (Id =< 100000)) of
        true -> al_vec([Id, (Id * Id)]);
        false -> al_vec([0, 0])
    end.

%% Packs the 6 arena-pass integers into a fixed-arity ArenaReport tuple.
% local
% -spec pack_arena_report(integer(), integer(), integer(), integer(), integer(), integer()) -> arenareport().
pack_arena_report(Q, R, Id, Sq, SScore, SNone) ->
    al_vec([Q, R, Id, Sq, SScore, SNone]).

%% Runs the arena-scoped budget split, ADT scoring, and entry lookup, returning an ArenaReport tuple.
% local
% -spec run_arena_pass(integer(), integer()) -> arenareport().
run_arena_pass(SeedVal, Fallback) ->
    % with-arena
    Budget = split_budget(170),
    SScore = compute_adt_score(SeedVal),
    SNone = compute_adt_none(Fallback),
    Entry = make_entry(42),
    {values, Q, R, Id, Sq} = {values, al_at(Budget, 0), al_at(Budget, 1), al_vec_get_or(Entry, 0, 0), al_vec_get_or(Entry, 1, 0)},
    pack_arena_report(Q, R, Id, Sq, SScore, SNone).

%% End-to-end pure showcase combining qualified ADTs, strict types, nullable narrowing,
%% heterogeneous tuples, typed bind/lambda, effect polymorphism, arenas, and SIMD vecs.
% -spec demo() -> demoresult().
demo() ->
    SeedPair = swap(al_vec([0, 19])),
    _Stepper = make_stepper(),
    S0 = al_at(SeedPair, 0),
    SeedVal = case ((S0 > 0) andalso (S0 =< 1000)) of
        true -> (S0 + 2);
        false -> 1
    end,
    Fallback = score_or(lookup_bonus(1), 0),
    ArenaRes = run_arena_pass(SeedVal, Fallback),
    Simd = simd_summary(),
    Hdr = make_header("ALIEN", 2, al_at(ArenaRes, 2)),
    St = case (status_code('pure-ok') == 1) of
        true -> 'pure-ok';
        false -> 'pure-degraded'
    end,
    al_vec([
        St,
        al_vec([al_at(ArenaRes, 0), al_at(ArenaRes, 1), al_at(ArenaRes, 2), al_at(ArenaRes, 3)]),
        al_vec([al_at(ArenaRes, 4), al_at(ArenaRes, 5)]),
        Simd,
        Hdr
    ]).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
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

al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    case K >= 0 andalso K < Len of
        true -> lists:nth(K + 1, L);
        false -> D
    end;
al_vec_get_or(_, _, _) -> erlang:error(badarg).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_vec_sum({al_vec, L}) -> lists:sum(L);
al_vec_sum(L) when is_list(L) -> lists:sum(L).

