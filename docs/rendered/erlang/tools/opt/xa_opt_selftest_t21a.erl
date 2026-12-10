% [Alien pure view (erlang) | 4 fns, 0 structs | 4 effectful]
-module(alien_mod).
-export([xao_st_test_t21a/1]).

%% Check that `newtype` is reserved for macros and rejected as a `->>` step head.
% local
% !caps: !io
% -spec xao_st_t21a_reserved() -> boolean().
xao_st_t21a_reserved() ->
    BadTh = xao_parse_program("(def f ((x i64)) -> i64 (->> x (newtype UserId)))"),
    Ok = case al_truthy(xao_macro_reserved_p(newtype)) of
        true ->
            case al_truthy(xao_thread_bad_head_p("newtype")) of
                true ->
                    al_null(al_car(BadTh));
                false -> nil
            end;
        false -> nil
    end,
    xao_st_report(
        "t21a-newtype-reserved-and-thread-bad-head",
        Ok,
        "newtype reserved in xao-macro-reserved-p, xao-thread-bad-head-p, and rejected in ->>"
    ).

%% Check that top-level and module newtypes pass through untouched and helper calls stay opaque while pure args optimize.
% local
% !caps: (!io !fs-ro !try)
% -spec xao_st_t21a_passthrough(any()) -> boolean().
xao_st_t21a_passthrough(Laws) ->
    xao_st_t15_chk(
        "t21a-newtype-passthrough-and-opaque-helpers",
        ("(newtype UserId i64)\n" ++ "(newtype Price f64 amount)\n" ++ "(newtype (Id a) i64)\n" ++ "(newtype (Cb !e) (fn (i64) i64 !e))\n" ++ "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" ++ "(newtype Buf (!vec i64))\n" ++ "(module acct (export UserId make-userid userid-val) (newtype UserId i64))\n" ++ "(def use-nt ((u UserId) (p Price)) -> i64 (fx+ (userid-val (make-userid (fx+ 1 2))) (fx+ (userid-val u) 0)))\n" ++ "(def use-buf ((b !Buf)) -> Buf (buf-with-val b (buf-val b)))\n"),
        [
            "(newtype userid i64)",
            "(newtype price f64 amount)",
            "(newtype (id a) i64)",
            "(newtype (cb !e) (fn (i64) i64 !e))",
            "(newtype port (i64 p (and (>= p 1) (<= p 65535))))",
            "(newtype buf (!vec i64))",
            "(make-userid 3)",
            "(userid-val u)",
            "(buf-with-val b (buf-val b))"
        ],
        ["(fx+ 1 2)"],
        1,
        Laws
    ).

%% Check that a newtype over exact `int` taints its accessor so fixnum-only laws do not rewrite across it.
% local
% !caps: (!io !fs-ro !try)
% -spec xao_st_t21a_taint(any()) -> boolean().
xao_st_t21a_taint(Laws) ->
    xao_st_t15_chk(
        "t21a-newtype-int-accessor-tainted",
        ("(newtype BigId int)\n" ++ "(def bad ((x BigId)) -> i64 (fx* (bigid-val x) 8))\n" ++ "(def ok ((n i64)) -> i64 (fx+ n 0))\n"),
        ["(newtype bigid int)", "(fx* (bigid-val x) 8)", "(def ok ((n i64)) -> i64 n)"],
        ["(fx+ n 0)"],
        1,
        Laws
    ).

%% Run all Wave-T21 Pillar A optimizer self-tests.
% !caps: (!io !fs-ro !try)
% -spec xao_st_test_t21a(any()) -> boolean().
xao_st_test_t21a(Laws) ->
    xao_all_pass(xao_st_t21a_reserved(), xao_st_t21a_passthrough(Laws), xao_st_t21a_taint(Laws)).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_car([H | _]) -> H;
al_car(_) -> nil.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

