% [Alien pure view (erlang) | 13 fns, 1 structs | 0 effectful]
-module(alien_mod).
-export([join_tracks/2, push_sample/2, drop_first/1, split_left/3, split_right/3, window_mid/3, split_rejoin/3, shift_window/2, double_len_check/2, par_sum_borrowed/1, par_borrow_fbip/3, main/0]).

%% Structured summary returned by main so both compiled modes and Lean 4 share a typed result.
-record(linearreport, {joined_len, tail_len, left_len, right_len, mid_len, mid_head, rejoin_len, shifted_tail, double_len, fbip_total}).

make_linearreport(JoinedLen, TailLen, LeftLen, RightLen, MidLen, MidHead, RejoinLen, ShiftedTail, DoubleLen, FbipTotal) -> #linearreport{joined_len = JoinedLen, tail_len = TailLen, left_len = LeftLen, right_len = RightLen, mid_len = MidLen, mid_head = MidHead, rejoin_len = RejoinLen, shifted_tail = ShiftedTail, double_len = DoubleLen, fbip_total = FbipTotal}.
linearreport_p(X) -> is_record(X, linearreport).
linearreport_joined_len(#linearreport{joined_len = Val}) -> Val.
linearreport_with_joined_len(Rec, Val) -> Rec#linearreport{joined_len = Val}.
linearreport_tail_len(#linearreport{tail_len = Val}) -> Val.
linearreport_with_tail_len(Rec, Val) -> Rec#linearreport{tail_len = Val}.
linearreport_left_len(#linearreport{left_len = Val}) -> Val.
linearreport_with_left_len(Rec, Val) -> Rec#linearreport{left_len = Val}.
linearreport_right_len(#linearreport{right_len = Val}) -> Val.
linearreport_with_right_len(Rec, Val) -> Rec#linearreport{right_len = Val}.
linearreport_mid_len(#linearreport{mid_len = Val}) -> Val.
linearreport_with_mid_len(Rec, Val) -> Rec#linearreport{mid_len = Val}.
linearreport_mid_head(#linearreport{mid_head = Val}) -> Val.
linearreport_with_mid_head(Rec, Val) -> Rec#linearreport{mid_head = Val}.
linearreport_rejoin_len(#linearreport{rejoin_len = Val}) -> Val.
linearreport_with_rejoin_len(Rec, Val) -> Rec#linearreport{rejoin_len = Val}.
linearreport_shifted_tail(#linearreport{shifted_tail = Val}) -> Val.
linearreport_with_shifted_tail(Rec, Val) -> Rec#linearreport{shifted_tail = Val}.
linearreport_double_len(#linearreport{double_len = Val}) -> Val.
linearreport_with_double_len(Rec, Val) -> Rec#linearreport{double_len = Val}.
linearreport_fbip_total(#linearreport{fbip_total = Val}) -> Val.
linearreport_with_fbip_total(Rec, Val) -> Rec#linearreport{fbip_total = Val}.

%% Concatenates two length-indexed i64 vectors into one of exact static length (+ M N).
% -spec join_tracks(list(integer()), list(integer())) -> list(integer()).
join_tracks(A, B) ->
    al_assert(((al_len(A) + al_len(B)) =< 33554432), "requires"),
    al_vec_append(A, B).

%% Appends one sample to a length-N vector, producing exact static length (+ N 1).
% -spec push_sample(list(integer()), integer()) -> list(integer()).
push_sample(V, X) ->
    al_assert((al_len(V) < 33554432), "requires"),
    al_i64_vec_push(V, X).

%% Drops the leading element of a length-N vector, producing exact static length (- N 1).
% -spec drop_first(list(integer())) -> list(integer()).
drop_first(V) ->
    al_vec_tail(V).

%% Extracts the left length-M prefix from a combined (+ M N) vector via vec-take.
% -spec split_left(list(integer()), list(integer()), list(integer())) -> list(integer()).
split_left(Ab, A, B) ->
    al_vec_take(Ab, al_len(A)).

%% Extracts the right length-N suffix from a combined (+ M N) vector via vec-drop.
% -spec split_right(list(integer()), list(integer()), list(integer())) -> list(integer()).
split_right(Ab, A, B) ->
    al_vec_drop(Ab, al_len(A)).

%% Extracts an interior length-N window from a (+ M N 2) buffer via vec-sub.
% -spec window_mid(list(integer()), list(integer()), list(integer())) -> list(integer()).
window_mid(V, A, B) ->
    al_vec_sub(V, (al_len(A) + 1), ((al_len(A) + al_len(B)) + 1)).

%% Splits a combined (+ M N) vector at (len a) and rejoins both halves, preserving (+ M N).
% -spec split_rejoin(list(integer()), list(integer()), list(integer())) -> list(integer()).
split_rejoin(Ab, A, B) ->
    al_assert(((al_len(A) + al_len(B)) =< 33554432), "requires"),
    al_vec_append(al_vec_take(Ab, al_len(A)), al_vec_drop(Ab, al_len(A))).

%% Pushes one value and drops the head, statically returning to length N.
% -spec shift_window(list(integer()), integer()) -> list(integer()).
shift_window(V, X) ->
    al_assert((al_len(V) < 33554432), "requires"),
    al_vec_tail(al_i64_vec_push(V, X)).

%% Verifies a 2*N length relationship anchored by parameter a of length N.
% -spec double_len_check(list(integer()), list(integer())) -> integer().
double_len_check(A, B) ->
    Result_1 = al_len(B),
    al_assert((Result_1 == (2 * al_len(A))), "ensures"),
    Result_1.

%% Sums positive elements in [i, i+rem) of a borrowed &i64-vec, proving non-negativity and termination.
% local
% &borrow: V: &i64-vec
% -spec sum_pos_range(list(integer()), integer(), integer(), integer()) -> integer().
sum_pos_range(V, I, Rem, Acc) ->
    % decreases: Rem
    al_assert(((I >= 0) andalso
    (Rem >= 0) andalso
    ((I + Rem) =< al_len(V)) andalso
    ((I + Rem) =< 33554432) andalso
    (Acc >= 0)), "requires"),
    Result_1 = case (Rem =< 0) of
        true -> Acc;
        false -> case (I < al_len(V)) of
            true -> X = al_at(V, I),
            case (X > 0) of
                true -> sum_pos_range(V, (I + 1), (Rem - 1), (Acc + X));
                false -> sum_pos_range(V, (I + 1), (Rem - 1), Acc)
            end;
            false -> Acc
        end
    end,
    al_assert((Result_1 >= 0), "ensures"),
    Result_1.

%% Reads both halves of a borrowed &i64-vec concurrently inside pure par-let without copying.
% &borrow: V: &i64-vec
% -spec par_sum_borrowed(list(integer())) -> integer().
par_sum_borrowed(V) ->
    N = al_len(V),
    case (N =< 33554432) of
        true ->
            Mid = al_div(N, 2),
            % par-let
            Lo = sum_pos_range(V, 0, Mid, 0),
            Hi = sum_pos_range(V, Mid, (N - Mid), 0),
            (Lo + Hi);
        false -> 0
    end.

%% Borrows a unique !i64-vec concurrently in par-let, updates slot idx in place via FBIP, and re-sums in parallel.
% !unique: V: !i64-vec
% -spec par_borrow_fbip(list(integer()), integer(), integer()) -> integer().
par_borrow_fbip(V, Idx, Val) ->
    al_assert(((Idx >= 0) andalso (Idx < al_len(V)) andalso (al_len(V) =< 33554432)), "requires"),
    N = al_len(V),
    Before = begin
        % par-let
        S = sum_pos_range(V, 0, N, 0),
        Cur = al_at(V, Idx),
        (S + Cur)
    end,
    V2 = i64_vec_set(V, Idx, Val),
    After = par_sum_borrowed(V2),
    (Before + After).

%% Runs the linear-length vector algebra and zero-copy par-let borrow + FBIP reuse showcase.
% -spec main() -> linearreport().
main() ->
    A = i64_vec_set(al_vec(lists:duplicate(2, 10)), 1, 20),
    B = i64_vec_set(i64_vec_set(al_vec(lists:duplicate(3, 30)), 1, 40), 2, 50),
    Ab = join_tracks(A, B),
    AbP = push_sample(Ab, 60),
    TailV = drop_first(AbP),
    LeftV = split_left(Ab, A, B),
    RightV = split_right(Ab, A, B),
    Padded = push_sample(push_sample(Ab, 70), 80),
    MidV = window_mid(Padded, A, B),
    Rejoined = split_rejoin(Ab, A, B),
    Shifted = shift_window(A, 99),
    DblN = double_len_check(A, join_tracks(A, A)),
    U0 = al_vec(lists:duplicate(6, 1)),
    U1 = i64_vec_set(i64_vec_set(i64_vec_set(U0, 1, 2), 2, 3), 3, 4),
    Uniq = i64_vec_set(i64_vec_set(U1, 4, 5), 5, 6),
    FbipTotal = par_borrow_fbip(Uniq, 2, 13),
    make_linearreport(
        al_len(Ab),
        al_len(TailV),
        al_len(LeftV),
        al_len(RightV),
        al_len(MidV),
        case (al_len(MidV) > 0) of
            true -> al_at(MidV, 0);
            false -> 0
        end,
        al_len(Rejoined),
        case (al_len(Shifted) > 1) of
            true -> al_at(Shifted, 1);
            false -> 0
        end,
        DblN,
        FbipTotal
    ).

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

al_vec_append_max({al_vec, A}, {al_vec, B}, Max) when is_list(A), is_list(B) ->
    case length(A) + length(B) =< Max of true -> {al_vec, A ++ B}; false -> erlang:error(badarg) end;
al_vec_append_max(_, _, _) -> erlang:error(badarg).

al_vec_append(A, B) -> al_vec_append_max(A, B, 33554432).

al_i64_vec_push({al_vec, V}, X) when is_list(V), is_integer(X), X >= -9223372036854775808, X =< 9223372036854775807 ->
    case length(V) < 33554432 of true -> {al_vec, V ++ [X]}; false -> erlang:error(badarg) end;
al_i64_vec_push(_, _) -> erlang:error(badarg).

al_vec_sub({al_vec, V}, Lo, Hi) when is_list(V), is_integer(Lo), is_integer(Hi), Lo >= 0, Lo =< Hi ->
    case Hi =< length(V) of true -> {al_vec, lists:sublist(V, Lo + 1, Hi - Lo)}; false -> erlang:error(badarg) end;
al_vec_sub(_, _, _) -> erlang:error(badarg).

al_vec_take({al_vec, V}, K) when is_list(V), is_integer(K) -> al_vec_sub({al_vec, V}, 0, K);
al_vec_take(_, _) -> erlang:error(badarg).

al_vec_drop({al_vec, V}, K) when is_list(V), is_integer(K) -> al_vec_sub({al_vec, V}, K, length(V));
al_vec_drop(_, _) -> erlang:error(badarg).

al_vec_tail({al_vec, V}) when is_list(V) -> al_vec_sub({al_vec, V}, 1, length(V));
al_vec_tail(_) -> erlang:error(badarg).

