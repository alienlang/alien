% [Alien pure view (erlang) | 3 fns, 0 structs | 3 effectful]
-module(alien_mod).
-export([xao_st_test_t18b/1]).

%% Check that the optimizer separates type positions, effect arguments and expression positions.
% local
% !caps: !io
% -spec xao_st_t18b_shapes() -> boolean().
xao_st_t18b_shapes() ->
    xao_st_report(
        "t18b-effect-arguments-and-reservations",
        case al_truthy(xao_fn_hdr_valid_p([lookup, a, '!e', ':where', [store, a, '!e']])) of
            true ->
                case al_truthy(xao_fn_hdr_valid_p([lookup, a, ':where', [store, a, ['!io', '!fs']]])) of
                    true ->
                        case (not al_truthy(xao_fn_hdr_valid_p([lookup, a, ':where', [store, '!io']]))) of
                            true ->
                                case (not al_truthy(xao_fn_hdr_valid_p([lookup, a, ':where', [store, a, '!io', b]]))) of
                                    true ->
                                        case al_truthy(xao_opt_trait_form_p([trait, [store, s, '!e'], [fetch, [[x, s]], '->', str, '!e']])) of
                                            true ->
                                                case al_truthy(xao_opt_param_impl_form_p([impl, [s, '!e', ':where', [store, s, '!e']], [store, [cached, s], '!e']])) of
                                                    true ->
                                                        case al_truthy(xao_opt_impl_form_p([impl, [store, db, ['!io', '!fs']]])) of
                                                            true ->
                                                                case al_truthy(xao_type_expr_p_with([dyn, [store, '!io', ['=', [item], i64]]], nil, true)) of
                                                                    true ->
                                                                        case al_truthy(xao_macro_reserved_p('pack-dyn')) of
                                                                            true ->
                                                                                xao_thread_bad_head_p("pack-dyn");
                                                                            false -> nil
                                                                        end;
                                                                    false -> nil
                                                                end;
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end,
        "effectful trait headers, dyn associated bindings, and reserved pack-dyn"
    ).

%% Exercise the ordinary program path: a pack's receiver optimizes, but its spec and impl bodies do not.
% local
% !caps: (!io !fs-ro !try)
% -spec xao_st_t18b_opaque(any()) -> boolean().
xao_st_t18b_opaque(Laws) ->
    xao_st_t15_chk(
        "t18b-pack-rewrites-only-operand",
        ("(trait (store s !e) (fetch ((x s)) -> i64 !e))\n" ++ "(impl (store i64) (def fetch ((x i64)) -> i64 (fx+ 5 6)))\n" ++ "(impl (store str (!io !fs)) (def fetch ((x str)) -> i64 (!io !fs) (fx+ 7 8)))\n" ++ "(impl (a !e :where (store a !e)) (store (list a) !e) (def fetch ((x (list a))) -> i64 !e (fx+ 9 10)))\n" ++ "(def wrapped () -> (dyn store) (pack-dyn (store !pure) (fx+ 1 2)))\n"),
        ["(trait (store s !e)", "(fx+ 5 6)", "(fx+ 7 8)", "(fx+ 9 10)", "(pack-dyn (store !pure) 3)"],
        ["(fx+ 1 2)"],
        1,
        Laws
    ).

%% Run both syntax and non-vacuous rewrite regressions for the T18B optimizer path.
% !caps: (!io !fs-ro !try)
% -spec xao_st_test_t18b(any()) -> boolean().
xao_st_test_t18b(Laws) ->
    xao_all_pass(xao_st_t18b_shapes(), xao_st_t18b_opaque(Laws)).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

