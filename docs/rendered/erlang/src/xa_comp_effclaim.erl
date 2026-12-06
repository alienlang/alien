% [Alien pure view (erlang) | 12 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_gtyp_eff_claim_neg_p/2, xa_gtyp_any_claim_push/3, xa_gtyp_any_claim_pair_bad_p/3, xa_gtyp_eff_cast_bad_at_p/3, xa_gtyp_claim_any_args_bad_p/6, xa_gtyp_inv_args_claim_ok_p/5, xa_gtyp_tvar_push_map/3, xa_gtyp_eff_claim_either_p/2, xa_gtyp_arg_skip_p/3, xa_gtyp_join_any_claim/3, xa_gtyp_or_refine_mem/3, xa_gtyp_chk_any_args/4]).

%% True when `t0` claims in the NEGATIVE reading: its holder must SUPPLY a value carrying a definite effect contract, so letting it flow into `any` or a bare `fn` hands that obligation to code nothing checks.
xa_gtyp_eff_claim_neg_p(T0, Subst) ->
    case (is_list(T0) andalso T0 =/= []) of
        true ->
            xa_gtyp_eff_claim_pol_p([[T0]], Subst, 0);
        false -> nil
    end.

%% Worklist step of `xa-gtyp-any-claim-pair-bad-p`: pushes the paired children of two same-shaped terms.
xa_gtyp_any_claim_push(A, B, Rem) ->
    case (al_null((is_list(A) andalso A =/= [])) orelse al_null((is_list(B) andalso B =/= []))) of
        true -> Rem;
        false -> case ((al_car(A) =:= "fn") andalso
            (al_car(B) =:= "fn") andalso
            (xa_list_len(al_nth(1, A)) =:= xa_list_len(al_nth(1, B)))) of
            true -> al_cons(al_cons(al_nth(2, A), al_nth(2, B)), xa_gtyp_push_pairs(al_nth(1, A), al_nth(1, B), Rem));
            false -> case (((al_car(A) =:= "g") orelse (al_car(A) =:= "m")) andalso
                ((al_car(B) =:= "g") orelse (al_car(B) =:= "m")) andalso
                (al_nth(1, A) =:= al_nth(1, B)) andalso
                (xa_list_len(al_nth(2, A)) =:= xa_list_len(al_nth(2, B)))) of
                true -> xa_gtyp_push_pairs(al_nth(2, A), al_nth(2, B), Rem);
                false -> case ((al_car(A) =:= "?") andalso (al_car(B) =:= "?")) of
                    true -> al_cons(al_cons(al_nth(1, A), al_nth(1, B)), Rem);
                    false -> case ((al_car(A) =:= "vn") andalso (al_car(B) =:= "vn")) of
                        true -> al_cons(al_cons(al_nth(2, A), al_nth(2, B)), Rem);
                        false -> case ((al_car(A) =:= "u") andalso (al_car(B) =:= "u")) of
                            true -> [al_cons(al_nth(1, A), al_nth(1, B)) | al_cons(al_cons(al_nth(2, A), al_nth(2, B)), Rem)];
                            false -> Rem
                        end
                    end
                end
            end
        end
    end.

%% True when some `(actual . expected)` pair in `stk` puts a gradual `any` against a claiming type ANYWHERE inside the two terms: `(Sink !e (list any))` versus `(Sink !e (list HO))` hides it one level below the top.
xa_gtyp_any_claim_pair_bad_p(Stk, Subst, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Pr = al_car(Stk),
            A = xa_gtyp_deref(al_car(Pr), Subst),
            B = xa_gtyp_deref(al_cdr(Pr), Subst),
            Rem = al_cdr(Stk),
            Effp = (((is_list(A) andalso A =/= []) andalso (al_car(A) =:= "eff")) orelse
                ((is_list(B) andalso B =/= []) andalso (al_car(B) =:= "eff"))),
            case (N > (4 * xa_gtyp_size_lim())) of
                true -> true;
                false -> case al_truthy(Effp) of
                    true -> xa_gtyp_any_claim_pair_bad_p(Rem, Subst, (N + 1));
                    false -> case ((A =:= nil orelse A =:= []) andalso al_truthy(xa_gtyp_eff_cast_bad_at_p(strict, B, Subst))) of
                        true -> true;
                        false -> case ((B =:= nil orelse B =:= []) andalso al_truthy(xa_gtyp_eff_cast_bad_at_p(strict, A, Subst))) of
                            true -> true;
                            false -> case ((A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= [])) of
                                true -> xa_gtyp_any_claim_pair_bad_p(Rem, Subst, (N + 1));
                                false -> xa_gtyp_any_claim_pair_bad_p(xa_gtyp_any_claim_push(A, B, Rem), Subst, (N + 1))
                            end
                        end
                    end
                end
            end
    end.

%% `xa-gtyp-eff-cast-bad-p` for a type-argument position of variance `m`: an invariant or contravariant position reads both polarities, every other keeps the positive one; the bottom-slot half is unchanged.
xa_gtyp_eff_cast_bad_at_p(M, T2, Subst) ->
    case (not (T2 =:= nil orelse T2 =:= [])) of
        true ->
            case (not (T2 =:= "__err__")) of
                true ->
                    case xa_gtyp_eff_claim_p([T2], Subst, 0) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case case ((M =:= strict) orelse (M =:= contra)) of
                                true ->
                                    xa_gtyp_eff_claim_neg_p(T2, Subst);
                                false -> nil
                            end of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xa_gtyp_bot_pos_loop(xa_gtyp_claim_push_pol([T2], true, nil), Subst, 0, nil)
                            end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when an invariant or contravariant argument position of two same-head generic applications pairs a gradual `any` with a claiming type, which let `(Sink !e any)` forge a `(Sink !e HO)`; a nominal `("eff" ...)` argument is exempt, as in `xa-gtyp-push-g-args`.
xa_gtyp_claim_any_args_bad_p(Name, Mode, As, Bs, Subst, Idx) ->
    case ((As =:= nil orelse As =:= []) orelse (Bs =:= nil orelse Bs =:= [])) of
        true -> nil;
        false ->
            M = xa_gtyp_inv_mode_at(Name, Mode, Idx, Subst),
            A = xa_gtyp_deref(al_car(As), Subst),
            B = xa_gtyp_deref(al_car(Bs), Subst),
            Effp = (((is_list(A) andalso A =/= []) andalso (al_car(A) =:= "eff")) orelse
                ((is_list(B) andalso B =/= []) andalso (al_car(B) =:= "eff"))),
            case (((M =:= strict) orelse (M =:= contra) orelse (M =:= inv)) andalso
                (Effp =:= nil orelse Effp =:= []) andalso
                al_truthy(xa_gtyp_any_claim_pair_bad_p([al_cons(A, B)], Subst, 0))) of
                true -> true;
                false -> xa_gtyp_claim_any_args_bad_p(Name, Mode, al_cdr(As), al_cdr(Bs), Subst, (Idx + 1))
            end
    end.

%% Per-position variance check of two same-head generic applications plus the guard above (the direct unification and its deferred re-check both apply them).
xa_gtyp_inv_args_claim_ok_p(Name, Mode, As, Bs, Subst) ->
    case al_truthy(xa_gtyp_inv_args_ok_p(Name, Mode, As, Bs, Subst, 0)) of
        true ->
            al_null(xa_gtyp_claim_any_args_bad_p(Name, Mode, As, Bs, Subst, 0));
        false -> nil
    end.

%% Pushes a `map` field's type arguments onto the variance worklist: the key is invariant for type parameters (`'invt` keeps a nested effect parameter covariant, Wave-T11 Feature 2), the value keeps the enclosing polarity.
xa_gtyp_tvar_push_map(Args, Pol, Rem) ->
    R1 = case (is_list(Args) andalso Args =/= []) of
        true -> al_cons(al_cons(al_car(Args), invt), Rem);
        false -> Rem
    end,
    case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
        true -> al_cons(al_cons(al_car(al_cdr(Args)), Pol), R1);
        false -> R1
    end.

%% True when `a` makes a definite effect claim in either polarity.
xa_gtyp_eff_claim_either_p(A, Subst) ->
    case xa_gtyp_eff_claim_p([A], Subst, 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_gtyp_eff_claim_neg_p(A, Subst)
    end.

%% True when one call argument needs no unification: an expected `any` takes any actual that owes no effect obligation, and an unknown actual meets any expected type that claims nothing.
xa_gtyp_arg_skip_p(Ta, Tk, Dyn) ->
    (((Tk =:= nil orelse Tk =:= []) andalso al_null(xa_gtyp_eff_claim_neg_p(Ta, al_car(Dyn)))) orelse
        ((Ta =:= nil orelse Ta =:= []) andalso
            al_null(xa_gtyp_eff_cast_bad_p(Tk, xa_gtyp_absorb_unk_deep(Tk, al_car(Dyn)))))).

%% Join of a gradual `any` with the other branch's type: the claiming side when that side owes an effect obligation (widening it away would drop it), else `any` as before.
xa_gtyp_join_any_claim(D1, D2, Subst) ->
    case ((D1 =:= nil orelse D1 =:= []) andalso al_truthy(xa_gtyp_eff_claim_neg_p(D2, Subst))) of
        true -> D2;
        false -> case ((D2 =:= nil orelse D2 =:= []) andalso al_truthy(xa_gtyp_eff_claim_neg_p(D1, Subst))) of
            true -> D1;
            false -> nil
        end
    end.

%% Refines a surviving closed-union member under a numeric predicate outcome, matching scalar narrowing: a held
%% `fixnump` makes an `int` or `num` member `i64`, a held `integerp` / `numberp` makes a `num` member `int` and a held
%% `f64p` makes it `f64`, while a failed `f64p` leaves a `num` member `int` and a failed `integerp` / `numberp` `f64`.
xa_gtyp_or_refine_mem(Bn, M, Truth) ->
    case (al_truthy(Truth) andalso (Bn =:= "fixnump") andalso ((M =:= "int") orelse (M =:= "num"))) of
        true -> "i64";
        false -> case (not (M =:= "num")) of
            true -> M;
            false -> case (Bn =:= "f64p") of
                true -> case al_truthy(Truth) of
                    true -> "f64";
                    false -> "int"
                end;
                false -> case ((Bn =:= "integerp") orelse (Bn =:= "numberp")) of
                    true -> case al_truthy(Truth) of
                        true -> "int";
                        false -> "f64"
                    end;
                    false -> M
                end
            end
        end
    end.

%% Checks call arguments passed to an all-`any` signature: every actual must owe no negative effect obligation (`xa-gtyp-eff-claim-neg-p`), matching `xa-gtyp-chk-arg-pairs` on expected `nil` slots.
xa_gtyp_chk_any_args(Hn, Args, State, Dyn) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Dyn;
        false ->
            Ta = al_car(Args),
            case ((is_list(Ta) andalso Ta =/= []) andalso al_truthy(xa_gtyp_eff_claim_neg_p(Ta, al_car(Dyn)))) of
                true -> error(("Type error in " ++ (al_at(State, 0) ++ (": argument to " ++ (Hn ++ (" expected any, got " ++ xa_gtyp_fmt_eval(Ta, al_car(Dyn), nil)))))));
                false -> xa_gtyp_chk_any_args(Hn, al_cdr(Args), State, Dyn)
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

