% [Alien pure view (erlang) | 27 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_gtyp_eff_claim_neg_p/2, xa_gtyp_any_claim_push/3, xa_gtyp_any_claim_pair_bad_p/3, xa_gtyp_eff_cast_bad_at_p/3, xa_gtyp_claim_any_args_bad_p/6, xa_gtyp_inv_args_claim_ok_p/5, xa_gtyp_tvar_push_map/3, xa_gtyp_eff_claim_either_p/2, xa_gtyp_arg_skip_p/3, xa_gtyp_erase_neg_p/2, xa_gtyp_erase_neg_args_p/5, xa_gtyp_any_neg_p/2, xa_gtyp_join_keep_neg/4, xa_gtyp_join_top_keep_neg/3, xa_gtyp_vecref_neg_chk/5, xa_gtyp_nom_at_type/5, xa_gtyp_adt_held_slots/5, xa_gtyp_chk_apply_unk_callee/6, xa_gtyp_any_params/2, xa_gtyp_join_any_claim/3, xa_gtyp_join_any_keep/2, xa_gtyp_fold_unk_join/2, xa_gtyp_tp_fn_neg_chk/4, xa_gtyp_or_refine_mem/3, xa_gtyp_gen_pred_call_p/3, xa_gtyp_chk_any_args/4, xa_gtyp_chk_any_args_loop/4]).

%% True when `t0` claims in the NEGATIVE reading: its holder must SUPPLY a value carrying a definite effect contract, so letting it flow into `any` or a bare `fn` hands that obligation to code nothing checks. A bare
%% nominal name claims through the negative table (`xa-gtyp-nom-negclaim-p`).
xa_gtyp_eff_claim_neg_p(T0, Subst) ->
    case is_list(T0) of
        true -> xa_gtyp_nom_negclaim_p(T0, Subst);
        false ->
            case (is_list(T0) andalso T0 =/= []) of
                true ->
                    xa_gtyp_eff_claim_pol_p([[T0]], Subst, 0);
                false -> nil
            end
    end.

%% Worklist step of `xa-gtyp-any-claim-pair-bad-p`: pushes the paired children of two same-shaped terms.
xa_gtyp_any_claim_push(A, B, Rem) ->
    case (al_null((is_list(A) andalso A =/= [])) orelse al_null((is_list(B) andalso B =/= []))) of
        true -> Rem;
        false -> case (al_truthy(xa_gtrec_term_p(A)) andalso al_truthy(xa_gtrec_term_p(B))) of
            true -> xa_gtrec_claim_pairs(A, B, Rem);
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

%% True when collapsing `t1` (`("g"/"m" name args)`) to a bare container or nominal name drops a negative effect
%% obligation that its readers would then see as `any`: one owed through a covariant argument or a literal slot
%% (`(list pure-g)` as `list`), or a user nominal's own fields. Invariant and contravariant arguments are left to the
%% either-polarity erasure rule (`xa-gtyp-eff-erase-args-bad-p`), so a typed pure-protocol pid still meets a bare pid.
xa_gtyp_erase_neg_p(T1, Subst) ->
    case (is_list(T1) andalso T1 =/= []) of
        true ->
            case ((al_car(T1) =:= "g") orelse (al_car(T1) =:= "m")) of
                true ->
                    case xa_gtyp_nom_negclaim_p(T1, Subst) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case xa_gtyp_erase_neg_args_p(al_nth(1, T1), xa_gtyp_inv_mode(al_nth(1, T1)), al_nth(2, T1), 0, Subst) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xa_gtyp_any_neg_p(xa_nth_safe(3, T1), Subst)
                            end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Worker of `xa-gtyp-erase-neg-p` over the type arguments `args` of `name` from position `idx`.
xa_gtyp_erase_neg_args_p(Name, Mode, Args, Idx, Subst) ->
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> nil;
        false ->
            M = xa_gtyp_inv_mode_at(Name, Mode, Idx, Subst),
            case ((not (M =:= strict)) andalso
                (not (M =:= contra)) andalso
                al_truthy(xa_gtyp_eff_claim_neg_p(al_car(Args), Subst))) of
                true -> true;
                false -> xa_gtyp_erase_neg_args_p(Name, Mode, al_cdr(Args), (Idx + 1), Subst)
            end
    end.

%% True when a type of the list `ts` (nil or not a list: none) owes a negative effect obligation.
xa_gtyp_any_neg_p(Ts, Subst) ->
    case al_null((is_list(Ts) andalso Ts =/= [])) of
        true -> nil;
        false -> case al_truthy(xa_gtyp_eff_claim_neg_p(al_car(Ts), Subst)) of
            true -> true;
            false -> xa_gtyp_any_neg_p(al_cdr(Ts), Subst)
        end
    end.

%% Join result `r` of two branch types, kept as their closed union when a side owes a negative effect obligation that
%% `r` no longer owes (the gradual join widened it to `any`, a bare `fn` or a bare container): `(if c 1 pure-g)` is no
%% `any` for `funcall` to feed, and `(if c (vec 1 2) (make-Box pure-g))` no bare `vec` for `at` to read. A result
%% demanding bottom where a side owed the obligation (a function meet taking `(Opt __err__)`) accepts nothing there,
%% so it stands.
xa_gtyp_join_keep_neg(R, D1, D2, Subst) ->
    case ((al_truthy(xa_gtyp_eff_claim_neg_p(D1, Subst)) orelse
            al_truthy(xa_gtyp_eff_claim_neg_p(D2, Subst))) andalso
        al_null(xa_gtyp_eff_claim_neg_p(R, Subst)) andalso
        al_null(xa_gtyp_bot_pos_loop([[R]], Subst, 0, nil))) of
        true -> xa_gtyp_mk_or([D1, D2]);
        false -> R
    end.

%% `xa-gtyp-join-keep-neg` over a whole branch join of `t1` and `t2`, whose `(type . dyn)` answer is `res`, so every
%% arm of `xa-gtyp-join-eval` (`values`, fixed-length vectors, failed variable joins included) keeps the obligation.
xa_gtyp_join_top_keep_neg(T1, T2, Res) ->
    Subst = al_car(al_cdr(Res)),
    case (al_truthy(xa_gtyp_eff_claim_neg_p(T1, Subst)) orelse
        al_truthy(xa_gtyp_eff_claim_neg_p(T2, Subst))) of
        true ->
            al_cons(xa_gtyp_join_keep_neg(
    al_car(Res),
    xa_gtyp_resolve_eval(T1, Subst, nil),
    xa_gtyp_resolve_eval(T2, Subst, nil),
    Subst
), al_cdr(Res));
        false -> Res
    end.

%% Element type answer `res` (`(type . dyn)`) of `at`/`vec-ref` on `t0` at index form `idx`, refused when it is `any`
%% while `t0` owes a negative effect obligation: a dynamic index into a `(struct Box (f (fn ((fn (i64) i64 !pure))
%% i64)))`, or an index into a union holding one, would read `f` as `any` for `funcall` to feed an impure callback.
%% Slot 0 of a struct or ADT is its tag, which every generated predicate and accessor reads.
xa_gtyp_vecref_neg_chk(Hn, T0, Idx, State, Res) ->
    case (al_null(al_car(Res)) andalso
        (not ((Idx =:= 0) andalso is_list(T0) andalso al_truthy(xa_typ_is_struct_p(T0)))) andalso
        al_truthy(xa_gtyp_eff_claim_neg_p(T0, al_car(al_cdr(Res))))) of
        true -> error(("Type error in " ++ (al_at(State, 0) ++ (": " ++ (Hn ++ (" cannot type an element of " ++ (xa_gtyp_fmt_eval(T0, al_car(al_cdr(Res)), nil) ++ (", which holds a value owing an effect obligation (give it a precise type, or read a struct field" ++ " with a literal index or its accessor)"))))))));
        false -> Res
    end.

%% `(type . dyn1)` of `(at x idx)`, literal `idx >= 1`, on a struct or ADT `t0` the declared-field path does not type
%% (type metadata `tm`): a slot of an ADT owing a negative effect obligation is the closed union of that slot over
%% the variants holding it, so `(at (Live pure-g) 1)` keeps its callback contract; otherwise the slot's base type.
xa_gtyp_nom_at_type(T0, Idx, Tm, St0, Dyn1) ->
    Nt = case ((not (Tm =:= nil orelse Tm =:= [])) andalso
        al_truthy(al_nth(3, Tm)) andalso
        al_truthy(xa_gtyp_nom_negclaim_p(T0, al_car(Dyn1)))) of
        true -> xa_gtyp_adt_held_slots(al_nth(2, Tm), Idx, xa_gtyp_tm_own_tmap(Tm), St0, nil);
        false -> nil
    end,
    al_cons(case (Nt =:= nil orelse Nt =:= []) of
    true -> xa_gtyp_norm_base(xa_typ_st_field(T0, Idx, St0));
    false -> xa_gtyp_mk_or(Nt)
end, Dyn1).

%% Declared types of slot `idx` over the variants `vars` of an ADT that hold it (nil when none does), its own
%% parameters read through `tmap`.
xa_gtyp_adt_held_slots(Vars, Idx, Tmap, St0, Acc) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_null(al_pairp(al_car(Vars))) orelse (xa_list_len(al_cdr(al_car(Vars))) < Idx)) of
            true -> xa_gtyp_adt_held_slots(al_cdr(Vars), Idx, Tmap, St0, Acc);
            false -> xa_gtyp_adt_held_slots(
                al_cdr(Vars),
                Idx,
                Tmap,
                St0,
                al_cons(xa_gtyp_raw_eval(al_nth((Idx - 1), al_cdr(al_car(Vars))), Tmap, St0, nil), Acc)
            )
        end
    end.

%% At `(apply f a1 ... an xs)` or `(spawn f xs)` with `f` of unknown or bare `fn` type, or a `functionp`-refined type
%% parameter, checks every argument and spread element as one filling an `any` parameter (`xa-gtyp-chk-apply-claims`):
%% nothing checks what such a callee does with a value owing a negative effect obligation, so `(apply f (list
%% pure-g))` is refused as `(id-untyped pure-g)` is.
xa_gtyp_chk_apply_unk_callee(Hn, ArgVals, ArgsOrig, Env, State, Dyn) ->
    case (((Hn =:= "apply") orelse ((Hn =:= "spawn") andalso (xa_list_len(ArgVals) =:= 2))) andalso
        (is_list(ArgVals) andalso ArgVals =/= []) andalso
        al_pairp(al_cdr(ArgVals)) andalso
        al_truthy(begin
            Ft0 = xa_gtyp_deref(al_car(ArgVals), al_car(Dyn)),
            ((Ft0 =:= nil orelse Ft0 =:= []) orelse
                (Ft0 =:= "fn") orelse
                (xa_gtyp_tp_ref_kind(Ft0) =:= "fn"))
        end)) of
        true ->
            Lo = case (is_list(ArgsOrig) andalso ArgsOrig =/= []) of
                true -> al_car(lists:reverse(ArgsOrig));
                false -> nil
            end,
            N = (xa_list_len(ArgVals) + case ((is_list(Lo) andalso Lo =/= []) andalso al_truthy(xa_proper_list_p(Lo))) of
    true -> xa_list_len(Lo);
    false -> 1
end),
            xa_gtyp_chk_apply_claims(
                Hn,
                al_cdr(ArgVals),
                case (is_list(ArgsOrig) andalso ArgsOrig =/= []) of
                    true -> al_cdr(ArgsOrig);
                    false -> nil
                end,
                xa_gtyp_any_params(N, nil),
                Env,
                State,
                Dyn
            );
        false -> Dyn
    end.

%% `n` parameters of unknown type (`any`), as a parameter type list.
xa_gtyp_any_params(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_gtyp_any_params((N - 1), al_cons(nil, Acc))
    end.

%% Join of a gradual `any` with the other branch's type: the claiming side when that side owes an effect obligation (widening it away would drop it), else `any` as before.
xa_gtyp_join_any_claim(D1, D2, Subst) ->
    case ((D1 =:= nil orelse D1 =:= []) andalso al_truthy(xa_gtyp_eff_claim_neg_p(D2, Subst))) of
        true -> xa_gtyp_join_any_keep(D2, Subst);
        false -> case ((D2 =:= nil orelse D2 =:= []) andalso al_truthy(xa_gtyp_eff_claim_neg_p(D1, Subst))) of
            true -> xa_gtyp_join_any_keep(D1, Subst);
            false -> nil
        end
    end.

%% The claiming side `d` a join with `any` keeps, once message 18 admits the unknown side flowing into it
%% (`xa-nt-gchk-refined-in`): the joined value may be the unknown one, so `(if c x use2)`, with `use2` taking and
%% returning a `Port`, must not read `x`'s result as a `Port`. A `d` that also makes a positive effect claim or holds
%% bottom (`xa-gtyp-eff-cast-bad-p`, a `(Router !pure)` field beside a `Port`-taking one) is refused: keeping it would
%% cast the unknown side into that claim, and widening it to `any` would drop the obligation.
xa_gtyp_join_any_keep(D, Subst) ->
    _R = xa_nt_gchk_refined_in(nil, D, xa_sb_get_val(" ?st0", Subst), Subst),
    case al_truthy(xa_gtyp_eff_cast_bad_p(D, Subst)) of
        true -> error(("Type error: a value of type any cannot be joined with " ++ (xa_gtyp_fmt_eval(D, Subst, nil) ++ ", which owes an effect obligation and makes an effect claim (give the unknown side a precise type)")));
        false -> D
    end.

%% Result of a fold (`map-fold`, `pfold`) whose initial value or step result `d` meets an unknown other side: `d` when
%% it owes a negative effect obligation (the join with `any` keeps it, `xa-gtyp-join-any-claim`), `any` when it makes a
%% positive claim or holds bottom (the unknown side may be returned), else `d`.
xa_gtyp_fold_unk_join(D, Subst) ->
    case al_truthy(xa_gtyp_eff_claim_neg_p(D, Subst)) of
        true -> xa_gtyp_join_any_claim(nil, D, Subst);
        false -> case al_truthy(xa_gtyp_claim_bot_p([D], Subst)) of
            true -> nil;
            false -> D
        end
    end.

%% Refuses calling (`funcall`, `apply`, `spawn` or a direct call, named `hn`) the `functionp`-refined type parameter
%% `ft` once a generic re-check marks it as owing a negative effect obligation: its instance takes a refined newtype or
%% trusts a pure callback, while neither the arguments nor the result are typed here. Returns t otherwise.
xa_gtyp_tp_fn_neg_chk(Hn, Ft, State, Subst) ->
    case al_truthy(xa_gtyp_eff_claim_neg_p(Ft, Subst)) of
        true -> error(("Type error in " ++ (al_at(State, 0) ++ (": " ++ (Hn ++ (" cannot call functionp-refined type parameter of type " ++ (xa_gtyp_fmt_eval(Ft, Subst, nil) ++ ", whose instance owes an effect obligation (give the parameter a precise function type)")))))));
        false -> true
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

%% True when `hn` called with one argument is an unmodified compiler-generated struct or ADT predicate
%% (`xa-gtyp-gen-pred-p`): it only tests its argument's tag, so a value owing a negative effect obligation may
%% reach its `any` parameter without escaping, as `(Box-p u)` does when it narrows a `(or str Box)` union.
xa_gtyp_gen_pred_call_p(Hn, Argc, State) ->
    N = case is_list(Hn) of
        true -> al_len(Hn);
        false -> 0
    end,
    case (Argc =:= 1) of
        true ->
            case (N > 2) of
                true ->
                    case (al_at(Hn, al_wrap((N - 2))) =:= 45) of
                        true ->
                            case ((al_at(Hn, al_wrap((N - 1))) =:= 112) orelse (al_at(Hn, al_wrap((N - 1))) =:= 80)) of
                                true ->
                                    begin
                                        St0 = al_at(State, 3),
                                        Base = al_sub(string:lowercase(Hn), 0, al_wrap((N - 2))),
                                        case (al_truthy(xa_sb_has_p(("struct:" ++ Base), St0)) orelse
                                            al_truthy(xa_sb_has_p(("data:" ++ Base), St0))) of
                                            true ->
                                                xa_gtyp_gen_pred_p(Hn, Base, al_at(State, 1), St0);
                                            false -> nil
                                        end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Checks call arguments passed to an all-`any` signature: every actual must owe no negative effect obligation (`xa-gtyp-eff-claim-neg-p`), matching `xa-gtyp-chk-arg-pairs` on expected `nil` slots, and no function taking a refined newtype may meet the `any` parameter (message 18, `xa-nt-gchk-refined-unk`); a generated struct or ADT predicate is exempt (`xa-gtyp-gen-pred-call-p`).
xa_gtyp_chk_any_args(Hn, Args, State, Dyn) ->
    case al_truthy(xa_gtyp_gen_pred_call_p(Hn, xa_list_len(Args), State)) of
        true -> Dyn;
        false ->
            _Nt = xa_nt_gchk_refined_unk(Args, State, Dyn),
            xa_gtyp_chk_any_args_loop(Hn, Args, State, Dyn)
    end.

%% Worker of `xa-gtyp-chk-any-args` raising the direct call's type error on the first obligated actual.
xa_gtyp_chk_any_args_loop(Hn, Args, State, Dyn) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Dyn;
        false ->
            Ta = al_car(Args),
            case al_truthy(xa_gtyp_eff_claim_neg_p(Ta, al_car(Dyn))) of
                true -> error(("Type error in " ++ (al_at(State, 0) ++ (": argument to " ++ (Hn ++ (" expected any, got " ++ xa_gtyp_fmt_eval(Ta, al_car(Dyn), nil)))))));
                false -> xa_gtyp_chk_any_args_loop(Hn, al_cdr(Args), State, Dyn)
            end
    end.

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

