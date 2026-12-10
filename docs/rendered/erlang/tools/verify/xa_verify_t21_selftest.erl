% [Alien pure view (erlang) | 5 fns, 0 structs | 4 effectful]
-module(alien_mod).
-export([xan_st_t21_dyn_refines/0]).

%% alien-verify only: a measured cycle through a dispatcher is still a call-graph cycle, so the Gabow SCC (which
%% sees the dispatcher's edges to every packed impl) classifies it as mutual recursion and fails closed.
% local
xan_st_t21_extra_bad() ->
    [
        al_vec([
            "t21_dyn_rec_measured",
            ("(trait (Get a) (get-val ((x a) (n i64)) -> i64 (requires (>= n 0)))) (struct One (v i64))" ++ " (def walk ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (get-val (pack-dyn Get (make-One 1)) (- n 1))))" ++ " (impl (Get One) (def get-val ((x One) (n i64)) -> i64 (decreases n) (walk n)))" ++ " (def run ((d (dyn Get))) -> (i64 (>= result 0)) (get-val d 3)) (def main () -> i64 (run (pack-dyn Get (make-One 3))))"),
            "Verification error in walk: mutually recursive typed function is not supported"
        ]),
        al_vec([
            "t21_rf_result_param_kind_test",
            "(def f ((result int (funcall (lambda ((q i64)) (> q 0)) result))) -> (i64 (= result 1)) 1) (def g () -> i64 (f 4611686018427387904))",
            "could not prove requires of f"
        ]),
        al_vec([
            "t21_rf_bad_cond_capture",
            "(def f ((y bool) (x (i64 y (cond (y (> y 0)) (t (> y 100)))))) -> (i64 (> result 50)) (if y 51 x))",
            "Non-bool variable used as condition: x"
        ]),
        al_vec([
            "t21_rf_bad_cond_let_capture",
            "(def f ((y bool) (x (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100))))))) -> (i64 (> result 50)) (if y 51 x))",
            "could not prove ensures in f"
        ]),
        al_vec([
            "t21_rf_bad_alias_cond_capture",
            "(type Small (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100)))))) (def f ((y bool) (x Small)) -> (i64 (> result 50)) (if y 51 x))",
            "could not prove ensures in f"
        ]),
        al_vec([
            "t21_rf_bad_callhead_not",
            "(def f ((x (i64 not (not (= not 0))))) -> (i64 (not (= result 0))) x)",
            "Hygiene violation in requires of f: cannot call local variable 'x' in call-head position"
        ]),
        al_vec([
            "t21_rf_bad_callhead_fn",
            "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 max2 (= (max2 max2 0) -1)))) -> (i64 (= result 99)) 5)",
            "Hygiene violation in requires of h: cannot call local variable 'x' in call-head position"
        ]),
        al_vec([
            "t21_rf_bad_rp_callhead",
            "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 b (let ((max2 b)) (= (max2 b 0) -1))))) -> (i64 (= result 99)) 5)",
            "Hygiene violation in requires of h: cannot call local variable '__xa_rf0' in call-head position"
        ])
    ].

%% Run every positive; `(cons ok count-or-detail)`.
% local
% !caps: (!try)
% -spec xan_st_t21_all_good(any(), integer()) -> any().
xan_st_t21_all_good(Cases, N) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> al_cons(true, N);
        false ->
            R = xan_verify_source(al_at(al_car(Cases), 1)),
            case al_truthy(al_car(R)) of
                true -> xan_st_t21_all_good(al_cdr(Cases), al_wrap((N + 1)));
                false -> al_cons(nil, (al_at(al_car(Cases), 0) ++ ": " ++ al_cdr(R)))
            end
    end.

%% Run every kernel negative: each must be rejected by a failed proof obligation, never accepted.
% local
% !caps: (!try)
% -spec xan_st_t21_all_refuted(any(), integer()) -> any().
xan_st_t21_all_refuted(Cases, N) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> al_cons(true, N);
        false ->
            R = xan_verify_source(al_at(al_car(Cases), 1)),
            case al_truthy(al_car(R)) of
                true -> al_cons(nil, ("accepted false contract: " ++ al_at(al_car(Cases), 0)));
                false -> case (not al_truthy(xan_str_contains_p(al_cdr(R), "could not prove"))) of
                    true -> al_cons(nil, (al_at(al_car(Cases), 0) ++ " not refuted: " ++ al_cdr(R)));
                    false -> xan_st_t21_all_refuted(al_cdr(Cases), al_wrap((N + 1)))
                end
            end
    end.

%% Run every fail-closed negative and confirm its exact diagnostic.
% local
% !caps: (!try)
% -spec xan_st_t21_all_bad(any(), integer()) -> any().
xan_st_t21_all_bad(Cases, N) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> al_cons(true, N);
        false ->
            C = al_car(Cases),
            R = xan_verify_source(al_at(C, 1)),
            case al_truthy(al_car(R)) of
                true -> al_cons(nil, ("accepted: " ++ al_at(C, 0)));
                false -> case (not al_truthy(xan_str_contains_p(al_cdr(R), al_at(C, 2)))) of
                    true -> al_cons(nil, (al_at(C, 0) ++ ": wrong reason (" ++ al_cdr(R) ++ ") expected (" ++ al_at(C, 2) ++ ")"));
                    false -> xan_st_t21_all_bad(al_cdr(Cases), al_wrap((N + 1)))
                end
            end
    end.

%% Wave-T21 self-test suite for alien-verify.
% !caps: (!io !try)
xan_st_t21_dyn_refines() ->
    Gr = xan_st_t21_all_good(xat21_st_good(), 0),
    Nr = xan_st_t21_all_refuted(xat21_st_refuted(), 0),
    Br = xan_st_t21_all_bad(xan_append_fast(xat21_st_bad(), xan_st_t21_extra_bad()), 0),
    Ok = case al_truthy(al_car(Gr)) of
        true ->
            case al_truthy(al_car(Nr)) of true -> al_car(Br); false -> nil end;
        false -> nil
    end,
    xan_st_report(
        "t21d-dyn-refines",
        Ok,
        case (not al_truthy(al_car(Gr))) of
            true -> ("positive suite failed: " ++ al_str(al_cdr(Gr)));
            false -> case (not al_truthy(al_car(Nr))) of
                true -> ("kernel-negative suite failed: " ++ al_str(al_cdr(Nr)));
                false -> case (not al_truthy(al_car(Br))) of
                    true -> ("fail-closed suite failed: " ++ al_str(al_cdr(Br)));
                    false -> ("positive=" ++ al_str(al_cdr(Gr)) ++ " refuted=" ++ al_str(al_cdr(Nr)) ++ "/" ++ al_str(al_cdr(Nr)) ++ " rejected=" ++ al_str(al_cdr(Br)) ++ "/" ++ al_str(al_cdr(Br)))
                end
            end
        end
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

