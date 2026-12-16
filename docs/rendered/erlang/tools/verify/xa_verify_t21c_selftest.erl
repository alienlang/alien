% [Alien pure view (erlang) | 6 fns, 0 structs | 3 effectful]
-module(alien_mod).
-export([xan_st_t21c_vecn/0]).

%% Positive Pillar C programs that alien-verify must prove cleanly with certifying kernel checks.
% local
xan_st_t21c_good() ->
    Port = "(type Port (i64 p (and (>= p 1) (<= p 65535))))",
    [
        "(def (join-i64 M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432)) (vec-append a b))",
        "(def join-lit () -> (i64-vec 9) (vec-append (i64-vec-make 4 1) (i64-vec-make 5 2)))",
        "(def (join-i32 M N) ((a (i32-vec M)) (b (i32-vec N))) -> (i32-vec (+ M N)) (requires (<= (+ (i32-vec-len a) (i32-vec-len b)) 134217724)) (vec-append a b))",
        "(def (join-u8 M N) ((a (u8-vec M)) (b (u8-vec N))) -> (u8-vec (+ M N)) (requires (<= (+ (u8-vec-len a) (u8-vec-len b)) 268435456)) (vec-append a b))",
        "(def (join-vec M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N)) (requires (<= (+ (vec-len a) (vec-len b)) 33554432)) (vec-append a b))",
        "(def (push-i64 N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))",
        "(def (push-i64-max N) ((v (i64-vec N))) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 9223372036854775807))",
        "(def (push-i64-min N) ((v (i64-vec N))) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v -9223372036854775808))",
        "(def (push-i64-int N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (and (< (i64-vec-len v) 33554432) (>= x -9223372036854775808) (<= x 9223372036854775807))) (vec-push v x))",
        "(def (push-i32 N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (and (< (i32-vec-len v) 134217724) (>= x -2147483648) (<= x 2147483647))) (vec-push v x))",
        "(def (push-u8 N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (and (< (u8-vec-len v) 268435456) (>= x 0) (<= x 255))) (vec-push v x))",
        "(def push-f32 ((v f32-vec) (x i64)) -> f32-vec (requires (< (f32-vec-len v) 134217724)) (ensures (= (f32-vec-len result) (+ (f32-vec-len v) 1))) (vec-push v x))",
        (Port ++ " (def (push-port N) ((v (vec Port N)) (p Port)) -> (vec Port (+ N 1)) (requires (< (vec-len v) 33554432)) (vec-push v p))"),
        "(def (slice-v N) ((v (i64-vec N)) (lo i64) (hi i64)) -> i64 (requires (and (>= lo 0) (<= lo hi) (<= hi (i64-vec-len v)))) (ensures (= result (- hi lo))) (i64-vec-len (vec-sub v lo hi)))",
        "(def (take-v N) ((v (i64-vec N)) (k i64)) -> i64 (requires (and (>= k 0) (<= k (i64-vec-len v)))) (ensures (= result k)) (i64-vec-len (vec-take v k)))",
        "(def (drop-v N) ((v (i64-vec N)) (k i64)) -> i64 (requires (and (>= k 0) (<= k (i64-vec-len v)))) (ensures (= result (- (i64-vec-len v) k))) (i64-vec-len (vec-drop v k)))",
        "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1)) (vec-tail v))",
        "(def (push-tail N) ((v (i64-vec N)) (x i64)) -> (i64-vec N) (requires (< (i64-vec-len v) 33554432)) (vec-tail (vec-push v x)))",
        "(def (split-join N) ((v (i64-vec N)) (k i64)) -> (i64-vec N) (requires (and (<= (i64-vec-len v) 33554432) (>= k 0) (<= k (i64-vec-len v)))) (vec-append (vec-take v k) (vec-drop v k)))",
        "(def (drop1 N) ((a (i64-vec (+ N 1)))) -> (i64-vec N) (vec-tail a))",
        "(def (grow1 N) ((a (i64-vec (- N 1)))) -> (i64-vec N) (requires (< (i64-vec-len a) 33554432)) (vec-push a 0))",
        "(def (dbl N) ((a (i64-vec N)) (b (i64-vec (* 2 N)))) -> i64 (ensures (= result (* 2 (i64-vec-len a)))) (i64-vec-len b))",
        "(def c5 ((a (i64-vec (+ 2 3)))) -> i64 (ensures (= result 5)) (i64-vec-len a))",
        "(def (lin2 M N) ((a (i64-vec M)) (b (i64-vec N)) (c (i64-vec (+ (* 2 M) N)))) -> i64 (ensures (= result (+ (* 2 (i64-vec-len a)) (i64-vec-len b)))) (i64-vec-len c))",
        "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1)) (vec-tail v)) (def use-tail ((v (i64-vec 4))) -> i64 (ensures (= result 3)) (i64-vec-len (my-tail v)))",
        (Port ++ " (def take0 ((v vec)) -> (vec Port) (vec-take v 0))"),
        (Port ++ " (def sub0 ((v vec)) -> (vec Port) (vec-sub v 0 0))"),
        (Port ++ " (def drop-all ((v vec)) -> (vec Port) (vec-drop v (vec-len v)))"),
        (Port ++ " (def tail1 ((v vec)) -> (vec Port) (requires (= (vec-len v) 1)) (vec-tail v))"),
        (Port ++ " (def push0 ((v vec)) -> (vec Port) (requires (= (vec-len v) 0)) (vec-push v 80))")
    ].

%% Negative Pillar C cases asserting rejection on the EXACT intended definedness obligation.
% local
xan_st_t21c_bad_definedness() ->
    Port = "(type Port (i64 p (and (>= p 1) (<= p 65535))))",
    [
        al_cons("(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (vec-append a b))", "vec-append result length <= max-len"),
        al_cons("(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554433)) (vec-append a b))", "vec-append result length <= max-len"),
        al_cons("(def (bad M N) ((a (i64-vec M)) (b (i32-vec N))) -> i64 (i64-vec-len (vec-append a b)))", "vec-append family mismatch"),
        al_cons("(struct Uid (val i64)) (struct Oid (val i64)) (def (bad M N) ((a (vec Uid M)) (b (vec Oid N))) -> i64 (requires (<= (+ (vec-len a) (vec-len b)) 33554432)) (vec-len (vec-append a b)))", "vec-append element type mismatch"),
        al_cons("(def (bad N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (vec-push v x))", "vec-push result length <= max-len"),
        al_cons("(def (bad N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))", "vec-push i64-vec element i64"),
        al_cons("(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v 9223372036854775808))", "vec-push i64-vec element i64"),
        al_cons("(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v -9223372036854775809))", "vec-push i64-vec element i64"),
        al_cons("(def bad ((v (i64-vec 4)) (x i64)) -> (i64-vec 5) (vec-push v (* 16 x)))", "vec-push i64-vec element i64"),
        al_cons("(def (bad N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (< (i32-vec-len v) 134217724)) (vec-push v x))", "vec-push i32-vec element i32"),
        al_cons("(def bad ((v (i32-vec 4))) -> (i32-vec 5) (vec-push v 2147483648))", "vec-push i32-vec element i32"),
        al_cons("(def (bad N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (< (u8-vec-len v) 268435456)) (vec-push v x))", "vec-push u8-vec element u8"),
        al_cons("(def bad ((v (u8-vec 4))) -> (u8-vec 5) (vec-push v 256))", "vec-push u8-vec element u8"),
        al_cons("(def bad ((v f32-vec)) -> f32-vec (requires (< (f32-vec-len v) 134217724)) (vec-push v \"bad\"))", "vec-push f32-vec element"),
        al_cons((Port ++ " (def (bad N) ((v (vec Port N))) -> (vec Port (+ N 1)) (requires (< (vec-len v) 33554432)) (vec-push v 0))"), "vec-push element"),
        al_cons("(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (requires (and (<= lo hi) (<= hi 4))) (i64-vec-len (vec-sub v lo hi)))", "vec-sub lo >= 0"),
        al_cons("(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (requires (and (>= lo 0) (<= hi 4))) (i64-vec-len (vec-sub v lo hi)))", "vec-sub lo <= hi"),
        al_cons("(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (requires (and (>= lo 0) (<= lo hi))) (i64-vec-len (vec-sub v lo hi)))", "vec-sub hi <= len"),
        al_cons("(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (>= k 0)) (i64-vec-len (vec-take v k)))", "vec-take k <= len"),
        al_cons("(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (<= k 4)) (i64-vec-len (vec-drop v k)))", "vec-drop k >= 0"),
        al_cons("(def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (vec-tail v)))", "vec-tail len >= 1"),
        al_cons("(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1)) (vec-tail v)) (def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (my-tail v)))", "requires"),
        al_cons("(def (bad N) ((v (i64-vec N))) -> (i64-vec (+ N 2)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 1))", "ensures"),
        al_cons((Port ++ " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (vec-tail v))"), "cannot promote non-empty unparameterized vec"),
        al_cons((Port ++ " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 1)) (vec-take v 1))"), "cannot promote non-empty unparameterized vec"),
        al_cons((Port ++ " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (vec-drop v 1))"), "cannot promote non-empty unparameterized vec"),
        al_cons((Port ++ " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (vec-sub v 0 1))"), "cannot promote non-empty unparameterized vec"),
        al_cons((Port ++ " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (let ((w (vec-tail v))) w))"), "requires a modelled vector family"),
        al_cons((Port ++ " (def bad ((c bool) (v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (if c (vec-tail v) (vec 80)))"), "cannot promote non-empty unparameterized vec"),
        al_cons((Port ++ " (def bad ((v vec) (p (vec Port))) -> (vec Port) (requires (<= (+ (vec-len v) (vec-len p)) 100)) (vec-append v p))"), "cannot promote non-empty unparameterized vec"),
        al_cons("(def bad ((v vec)) -> (vec i64) (requires (< (vec-len v) 10)) (vec-push v 1))", "cannot promote non-empty unparameterized vec")
    ].

%% Negative Pillar C cases asserting fail-closed C10 and grammar/budget C1/C2/C7/C8 diagnostics.
% local
xan_st_t21c_bad_c10_and_grammar() ->
    [
        al_cons("(def (bad N) ((a (i64-vec (* 2 N)))) -> (i64-vec N) (vec-take a 0))", "Unmodelled length obligation"),
        al_cons("(def (bad N) ((a (i64-vec (+ 1 (* 3 N))))) -> i64 (i64-vec-len a))", "divisibility"),
        al_cons("(def (bad N) ((a (f64-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))", "Unmodelled length obligation"),
        al_cons("(def (bad N) ((a (f32-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))", "float-lane anchor"),
        al_cons("(def (bad N) ((a (i64-vec N))) -> (f32-vec (+ N 1)) (f32-vec-make 1 0))", "Unmodelled length obligation"),
        al_cons("(def bad ((a f64-vec) (b f64-vec)) -> f64-vec (vec-append a b))", "Unmodelled length obligation"),
        al_cons("(def bad ((a f64-vec)) -> f64-vec (vec-push a 1))", "Unmodelled length obligation"),
        al_cons("(def bad ((a f64-vec)) -> f64-vec (vec-tail a))", "Unmodelled length obligation"),
        al_cons("(def (bad M N) ((a (i64-vec (+ M N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
        al_cons("(def (bad N) ((a (i64-vec (- 5 N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
        al_cons("(def (bad N) ((a (? (i64-vec (+ N 1))))) -> i64 0)", "Unchecked vector length index"),
        al_cons("(def (bad N) ((a (or (i64-vec (+ N 1)) i64))) -> i64 0)", "Unchecked vector length index"),
        al_cons("(def (bad N) ((a (list (i64-vec (+ N 1))))) -> i64 0)", "Unchecked vector length index"),
        al_cons("(def bad ((a (i64-vec (- 1 2)))) -> i64 0)", "is negative"),
        al_cons("(def (bad M N) ((a (i64-vec (* M N)))) -> i64 0)", "nonlinear length"),
        al_cons("(def (bad N) ((a (i64-vec (* 1048576 (* 2 N))))) -> i64 0)", "exceeds the length budget"),
        al_cons("(def (bad N) ((a (i64-vec (/ N 2)))) -> i64 0)", "is not a length operator")
    ].

%% Check every positive Pillar C source verifies cleanly.
% local
% !caps: (!try)
% -spec xan_st_t21c_all_good(any(), integer()) -> any().
xan_st_t21c_all_good(Srcs, N) ->
    case (Srcs =:= nil orelse Srcs =:= []) of
        true -> al_cons(true, N);
        false ->
            R = xan_verify_source(al_car(Srcs)),
            case al_truthy(al_car(R)) of
                true -> xan_st_t21c_all_good(al_cdr(Srcs), al_wrap((N + 1)));
                false -> al_cons(nil, (al_str(al_cdr(R)) ++ " in: " ++ al_car(Srcs)))
            end
    end.

%% Check every negative Pillar C pair fails AND its diagnostic contains the expected obligation substring.
% local
% !caps: (!try)
% -spec xan_st_t21c_all_bad(any(), integer()) -> any().
xan_st_t21c_all_bad(Cases, N) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> al_cons(true, N);
        false ->
            C = al_car(Cases),
            R = xan_verify_source(al_car(C)),
            case al_truthy(al_car(R)) of
                true -> al_cons(nil, ("unexpectedly verified: " ++ al_car(C)));
                false -> case (not al_truthy(xan_str_contains_p(al_str(al_cdr(R)), al_cdr(C)))) of
                    true -> al_cons(nil, ("wrong diagnostic '" ++ al_str(al_cdr(R)) ++ "' (expected '" ++ al_cdr(C) ++ "') in: " ++ al_car(C)));
                    false -> xan_st_t21c_all_bad(al_cdr(Cases), al_wrap((N + 1)))
                end
            end
    end.

%% Run the Wave-T21 Pillar C native verifier self-test suite.
% !caps: (!io !try)
xan_st_t21c_vecn() ->
    Good = xan_st_t21c_good(),
    Bad = xan_append_fast(xan_st_t21c_bad_definedness(), xan_st_t21c_bad_c10_and_grammar()),
    Gr = xan_st_t21c_all_good(Good, 0),
    Br = xan_st_t21c_all_bad(Bad, 0),
    Cnt = xan_verify_source("(def (join M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432)) (vec-append a b))"),
    Ok = case al_truthy(al_car(Gr)) of
        true ->
            case al_truthy(al_car(Br)) of true -> al_car(Cnt); false -> nil end;
        false -> nil
    end,
    xan_st_report(
        "t21c-linear-vecn",
        Ok,
        case (not al_truthy(al_car(Gr))) of
            true -> ("positive failed: " ++ al_str(al_cdr(Gr)));
            false -> case (not al_truthy(al_car(Br))) of
                true -> ("negative failed: " ++ al_str(al_cdr(Br)));
                false -> case (not al_truthy(al_car(Cnt))) of
                    true -> ("counted proof failed: " ++ al_str(al_cdr(Cnt)));
                    false -> ("positive=" ++ al_str(al_cdr(Gr)) ++ " intended_neg=" ++ al_str(al_cdr(Br)) ++ "/" ++ al_str(al_cdr(Br)) ++ " vcs=" ++ al_str(al_at(al_cdr(Cnt), 3)) ++ " kernel_certs=" ++ al_str(al_at(al_cdr(Cnt), 4)))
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

