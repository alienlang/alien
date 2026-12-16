% [Alien pure view (erlang) | 165 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_o2_lin_push_seq/5, xa_o2_lin_push_all_nontail/4, xa_o2_lin_push_cond/5, xa_o2_lin_push_case/5, xa_o2_lin_find_cdr_alias/4, xa_o2_lin_other_rhss/4, xa_o2_lin_let/5, xa_o2_lin_letstar/5, xa_o2_lin_self_arg_k/3, xa_o2_lin_push_other_args/6, xa_o2_lin_loop/5, xa_o2_lin_if/9, xa_o2_lin_safe_read_p/4, xa_o2_check_linear_body/6, xa_o2_lin_reads_unshadowed_p/1, xa_o2_lin_init_flags/11, xa_o2_body_mentions_spine/3, xa_o2_body_mentions_tbl_loop/2, xa_o2_fbip_body_mask_loop/3, xa_o2_fresh_spine_p/3, xa_o2_lin_merge_ext/5, xa_o2_lin_record_call/6, xa_o2_lin_scan_loop/4, xa_o2_lin_scan_defuns/3, xa_o2_lin_ops_shadowed_p/1, xa_o2_lin_collect_names/3, xa_o2_lin_finalize/4, xa_o2_fresh_vec_p/3, xa_o2_vlin_push_cond/5, xa_o2_vlin_let_bnds_ok_p/1, xa_o2_vlin_letstar_step/6, xa_o2_vlin_safe_read_push/6, xa_o2_vlin_self_arg_k/4, xa_o2_vlin_loop/6, xa_o2_check_vlin_body/7, xa_o2_vlin_init_flags/11, xa_o2_vlin_merge_ext/5, xa_o2_vlin_merge_self/7, xa_o2_vlin_record_call/7, xa_o2_vlin_scan_loop/4, xa_o2_vlin_scan_defuns/3, xa_lintbl_cons/1, xa_lintbl_vec/1, xa_lintbl_map/1, xa_lintbl_rev/1, xa_lintbl_noalloc/1, xa_lintbl_total/1, xa_lintbl_bce/1, xa_o2_fresh_map_p/3, xa_o2_mlin_push_seq/6, xa_o2_mlin_push_nontail/5, xa_o2_mlin_push_values/5, xa_o2_mlin_push_other_args/6, xa_o2_mlin_push_cond/6, xa_o2_mlin_push_case/6, xa_o2_mlin_letstar_step/7, xa_o2_mlin_safe_read_push/7, xa_o2_join_arg_walk/6, xa_o2_join_form_step/6, xa_o2_join_cond/5, xa_o2_join_case/4, xa_o2_join_let/3, xa_o2_join_bnds_ok_p/2, xa_o2_join_butlast/2, xa_o2_mlin_self_arg_k/4, xa_o2_mlin_loop/6, xa_o2_check_mlin_body/7, xa_o2_mlin_init_flags/11, xa_o2_mlin_merge_ext/5, xa_o2_mlin_merge_self/7, xa_o2_mlin_record_call/7, xa_o2_mlin_scan_loop/4, xa_o2_mlin_scan_defuns/3, xa_o2_rlin_ops_shadowed_p/1, xa_o2_rlin_other_args/4, xa_o2_rlin_rev_of_p/3, xa_o2_rlin_values_split/5, xa_o2_rlin_safe_pred_p/4, xa_o2_rlin_loop/5, xa_o2_check_rlin_body/6, xa_o2_rlin_count_sym/3, xa_o2_rlin_init_flags/10, xa_o2_rlin_push_rhss3/4, xa_o2_rlin_push_cond3/4, xa_o2_rlin_push_case3/4, xa_o2_rlin_scan_letstar/4, xa_o2_rlin_self_pass_p/3, xa_o2_rlin_self_checks/4, xa_o2_rlin_merge_self/7, xa_o2_rlin_record_call/7, xa_o2_rlin_scan_loop/4, xa_o2_rlin_scan_defuns/3, xa_o2_has_raw_struct_loop/1, xa_air_r1_uses_blks/4, xa_air_r1_pure_sink_op_p/1, xa_air_r1_no_val_args_p/2, xa_air_r1_pinned_inst_p/1, xa_air_r1_pinned_uses_var_p/4, xa_air_r1_blk_pinned_uses_p/3, xa_air_r1_prepend_list/2, xa_air_r1_prepend_vec/5, xa_air_r1_sink_apply/7, xa_air_opt_r1_sink_cold_fn/1, xa_air_opt_r1_bce_win_fn/1, xa_air_v_attr_eq_p/3, xa_air_r1_seed_m8_guards/8, xa_air_r1_lt_rec/9, xa_air_r1_lt_imm_ok_p/3, xa_air_opt_sf_edge_lt_ex/8, xa_air_opt_tag0_lim_p/3, xa_air_opt_l_af_bmask_info/5, xa_air_opt_l_af_bmask_emit/8, xa_air_uiv2_sub_hiv/5, xa_air_uiv2_hoist_inv_cmp/12, xa_air_uiv2_collect_fix_ops/4, xa_o2_let_bnd_counts/2, xa_o2_simplify_let_fast/9]).

%% Pushes a sequence onto the FBIP linear-spine verifier stack, passing `tail` only to the final expression.
xa_o2_lin_push_seq(Xs, Tail, Active, Shad, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_cons([al_car(Xs), Tail, Active, Shad], Stk);
            false -> xa_o2_lin_push_seq(al_cdr(Xs), Tail, Active, Shad, al_cons([al_car(Xs), nil, Active, Shad], Stk))
        end
    end.

%% Pushes non-tail expressions onto the FBIP linear-spine verifier stack.
xa_o2_lin_push_all_nontail(Xs, Active, Shad, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_o2_lin_push_all_nontail(al_cdr(Xs), Active, Shad, al_cons([al_car(Xs), nil, Active, Shad], Stk))
    end.

%% Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP linear-spine verifier stack.
xa_o2_lin_push_cond(Cls, Tail, Active, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false -> case al_null(al_cdr(Cl)) of
                    true -> xa_o2_lin_push_cond(al_cdr(Cls), Tail, Active, Shad, al_cons([al_car(Cl), nil, Active, Shad], Stk));
                    false -> xa_o2_lin_push_cond(
                        al_cdr(Cls),
                        Tail,
                        Active,
                        Shad,
                        al_cons([al_car(Cl), nil, Active, Shad], xa_o2_lin_push_seq(al_cdr(Cl), Tail, Active, Shad, Stk))
                    )
                end
            end
    end.

%% Validates and pushes `case` clause bodies onto the FBIP linear-spine verifier stack.
xa_o2_lin_push_case(Cls, Tail, Active, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    xa_o2_lin_push_case(
                        al_cdr(Cls),
                        Tail,
                        Active,
                        Shad,
                        xa_o2_lin_push_seq(al_cdr(Cl), Tail, Active, Shad, Stk)
                    )
            end
    end.

%% Finds a `let` binding `(tl (cdr active))` that transfers linear-spine ownership from `active` to `tl`.
xa_o2_lin_find_cdr_alias(Bnds, Active, Shad, Idx) ->
    case ((Bnds =:= nil orelse Bnds =:= []) orelse (not al_null(xa_sb_has_p("cdr", Shad)))) of
        true -> nil;
        false ->
            B = al_car(Bnds),
            case al_truthy(xa_o2_is_cdr_of_p(al_nth(1, B), Active)) of
                true -> al_cons(Idx, al_str(xa_mac_bnd_var(B)));
                false -> xa_o2_lin_find_cdr_alias(al_cdr(Bnds), Active, Shad, (Idx + 1))
            end
    end.

%% Collects all `let` RHSs other than the `cdr`-transfer binding for non-tail linearity checking.
xa_o2_lin_other_rhss(Bnds, Skip, Idx, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> lists:reverse(Acc);
        false -> case (Idx =:= Skip) of
            true -> xa_o2_lin_other_rhss(al_cdr(Bnds), Skip, (Idx + 1), Acc);
            false -> xa_o2_lin_other_rhss(al_cdr(Bnds), Skip, (Idx + 1), al_cons(al_nth(1, al_car(Bnds)), Acc))
        end
    end.

%% FBIP linear-spine step for `let`: handles ownership transfer via `(tl (cdr active))` when `active` is dead afterward.
xa_o2_lin_let(Args, Tail, Active, Shad, Rem) ->
    case (al_null((is_list(Args) andalso Args =/= [])) orelse
        al_null(al_pairp(al_cdr(Args))) orelse
        al_null(xa_o2_sc_let_bnds_ok_p(al_car(Args)))) of
        true -> nil;
        false ->
            Bnds = al_car(Args),
            Lbody = al_cdr(Args),
            Nshad = xa_sym_set_add_list(xa_cap_let_names(Bnds, nil), Shad),
            Ahit = case al_truthy(Active) of
                true -> xa_o2_lin_find_cdr_alias(Bnds, Active, Shad, 0);
                false -> nil
            end,
            case (Ahit =:= nil orelse Ahit =:= []) of
                true ->
                    Isshad = case al_truthy(Active) of
                        true -> xa_o2_bnd_names_has_p(Bnds, Active);
                        false -> nil
                    end,
                    Nact = case al_truthy(Isshad) of
                        true -> nil;
                        false -> Active
                    end,
                    S1 = xa_o2_lin_push_seq(Lbody, Tail, Nact, Nshad, Rem),
                    al_cons(true, xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(Bnds, nil), Active, Shad, S1));
                false ->
                    Aidx = al_car(Ahit),
                    Aname = al_cdr(Ahit),
                    case al_truthy(xa_o2_let_other_binds_p(Bnds, Aidx, 0, Aname)) of
                        true -> nil;
                        false -> case ((not (Aname =:= Active)) andalso al_truthy(xa_exprs_use_var_p(Lbody, Active))) of
                            true -> nil;
                            false -> Orhs = xa_o2_lin_other_rhss(Bnds, Aidx, 0, nil),
                            S1_1 = xa_o2_lin_push_seq(Lbody, Tail, Aname, Nshad, Rem),
                            al_cons(true, xa_o2_lin_push_all_nontail(Orhs, Active, Shad, S1_1))
                        end
                    end
            end
    end.

%% FBIP linear-spine step for `let*`: tracks sequential `cdr` ownership transfer and variable shadowing.
xa_o2_lin_letstar(Args, Tail, Active, Shad, Rem) ->
    case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
        true -> nil;
        false ->
            Bnds = al_car(Args),
            Lbody = al_cdr(Args),
            case (Bnds =:= nil orelse Bnds =:= []) of
                true -> al_cons(true, xa_o2_lin_push_seq(Lbody, Tail, Active, Shad, Rem));
                false ->
                    B0 = al_car(Bnds),
                    case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                        al_null(al_pairp(al_cdr(B0))) orelse
                        al_null(is_atom(xa_mac_bnd_var(B0)))) of
                        true -> nil;
                        false ->
                            V0 = al_str(xa_mac_bnd_var(B0)),
                            Rhs0 = al_nth(1, B0),
                            Rest = al_cdr(Bnds),
                            Rscope = case (Rest =:= nil orelse Rest =:= []) of
                                true -> Lbody;
                                false -> [['let*' | al_cons(Rest, Lbody)]]
                            end,
                            Nshad = xa_avl_put(V0, true, Shad),
                            case (al_truthy(Active) andalso
                                al_null(xa_sb_has_p("cdr", Shad)) andalso
                                al_truthy(xa_o2_is_cdr_of_p(Rhs0, Active))) of
                                true ->
                                    case ((not (V0 =:= Active)) andalso al_truthy(xa_exprs_use_var_p(Rscope, Active))) of
                                        true -> nil;
                                        false -> al_cons(true, xa_o2_lin_push_seq(Rscope, Tail, V0, Nshad, Rem))
                                    end;
                                false ->
                                    Nact = case (al_truthy(Active) andalso (V0 =:= Active)) of
                                        true -> nil;
                                        false -> Active
                                    end,
                                    S1 = xa_o2_lin_push_seq(Rscope, Tail, Nact, Nshad, Rem),
                                    [true | al_cons([Rhs0, nil, Active, Shad], S1)]
                            end
                    end
            end
    end.

%% Classifies parameter `k` in a self-TCO call as pass-through (`0`), `(cons e active)` (`1`), or reusable
%% `(cons e (cdr active))` (`2`).
xa_o2_lin_self_arg_k(Ak, Active, Shad) ->
    case al_truthy(xa_o2_is_var_p(Ak, Active)) of
        true -> [0];
        false -> case (al_null(xa_sb_has_p("cdr", Shad)) andalso al_truthy(xa_o2_is_cdr_of_p(Ak, Active))) of
            true -> [0];
            false -> case ((is_list(Ak) andalso Ak =/= []) andalso
                is_atom(al_car(Ak)) andalso
                (al_str(al_car(Ak)) =:= "cons") andalso
                al_null(xa_sb_has_p("cons", Shad)) andalso
                (xa_list_len(al_cdr(Ak)) =:= 2)) of
                true -> E = al_nth(1, Ak),
                Tl = al_nth(2, Ak),
                case al_truthy(xa_o2_is_var_p(Tl, Active)) of
                    true -> al_cons(1, E);
                    false -> case (al_null(xa_sb_has_p("cdr", Shad)) andalso al_truthy(xa_o2_is_cdr_of_p(Tl, Active))) of
                        true -> al_cons(2, E);
                        false -> nil
                    end
                end;
                false -> nil
            end
        end
    end.

%% Pushes all self-TCO call arguments other than linear parameter `k` as non-tail escape checks.
xa_o2_lin_push_other_args(Args, Idx, K, Active, Shad, Stk) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Stk;
        false -> case (Idx =:= K) of
            true -> xa_o2_lin_push_other_args(al_cdr(Args), (Idx + 1), K, Active, Shad, Stk);
            false -> xa_o2_lin_push_other_args(
                al_cdr(Args),
                (Idx + 1),
                K,
                Active,
                Shad,
                al_cons([al_car(Args), nil, Active, Shad], Stk)
            )
        end
    end.

%% Explicit-stack FBIP linear-spine checker proving a list parameter never escapes and has at least one
%% reusable `(cons e (cdr xs))` self-TCO.
xa_o2_lin_loop(Stk, Fname, Arity, K, HasReuse) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> HasReuse;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Tail = al_nth(1, It),
            Active = al_nth(2, It),
            Shad = al_nth(3, It),
            case is_atom(Expr) of
                true -> case (al_truthy(Active) andalso (al_str(Expr) =:= Active)) of
                    true -> nil;
                    false -> xa_o2_lin_loop(Rem, Fname, Arity, K, HasReuse)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_lin_loop(Rem, Fname, Arity, K, HasReuse);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_lin_loop(xa_o2_lin_push_all_nontail(Expr, Active, Shad, Rem), Fname, Arity, K, HasReuse);
                        false ->
                            Hn = al_str(Hd),
                            case (al_truthy(Active) andalso (Hn =:= Active)) of
                                true -> nil;
                                false -> case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                    true -> xa_o2_lin_loop(Rem, Fname, Arity, K, HasReuse);
                                    false -> case (Hn =:= "with-arena") of
                                        true -> case (al_truthy(Active) andalso al_truthy(xa_exprs_use_var_p(Args, Active))) of
                                            true -> nil;
                                            false -> xa_o2_lin_loop(xa_o2_lin_push_all_nontail(Args, nil, Shad, Rem), Fname, Arity, K, HasReuse)
                                        end;
                                        false -> case (Hn =:= "__xa_uniq") of
                                            true -> xa_o2_lin_loop(
                                                case al_pairp(al_cdr(Args)) of
                                                    true -> al_cons([al_nth(1, Args), Tail, Active, Shad], Rem);
                                                    false -> Rem
                                                end,
                                                Fname,
                                                Arity,
                                                K,
                                                HasReuse
                                            );
                                            false -> case (Hn =:= "if") of
                                                true -> xa_o2_lin_if(Args, Tail, Active, Shad, Rem, Fname, Arity, K, HasReuse);
                                                false -> case ((Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "progn")) of
                                                    true -> xa_o2_lin_loop(xa_o2_lin_push_seq(Args, Tail, Active, Shad, Rem), Fname, Arity, K, HasReuse);
                                                    false -> case (Hn =:= "cond") of
                                                        true -> Cr = xa_o2_lin_push_cond(Args, Tail, Active, Shad, Rem),
                                                        case (Cr =:= nil orelse Cr =:= []) of
                                                            true -> nil;
                                                            false -> xa_o2_lin_loop(al_cdr(Cr), Fname, Arity, K, HasReuse)
                                                        end;
                                                        false -> case (Hn =:= "case") of
                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                true -> nil;
                                                                false ->
                                                                    Cr_1 = xa_o2_lin_push_case(
                                                                        al_cdr(Args),
                                                                        Tail,
                                                                        Active,
                                                                        Shad,
                                                                        al_cons([al_car(Args), nil, Active, Shad], Rem)
                                                                    ),
                                                                    case (Cr_1 =:= nil orelse Cr_1 =:= []) of
                                                                        true -> nil;
                                                                        false -> xa_o2_lin_loop(al_cdr(Cr_1), Fname, Arity, K, HasReuse)
                                                                    end
                                                            end;
                                                            false -> case (Hn =:= "let") of
                                                                true -> Lr = xa_o2_lin_let(Args, Tail, Active, Shad, Rem),
                                                                case (Lr =:= nil orelse Lr =:= []) of
                                                                    true -> nil;
                                                                    false -> xa_o2_lin_loop(al_cdr(Lr), Fname, Arity, K, HasReuse)
                                                                end;
                                                                false -> case (Hn =:= "let*") of
                                                                    true -> Lr_1 = xa_o2_lin_letstar(Args, Tail, Active, Shad, Rem),
                                                                    case (Lr_1 =:= nil orelse Lr_1 =:= []) of
                                                                        true -> nil;
                                                                        false -> xa_o2_lin_loop(al_cdr(Lr_1), Fname, Arity, K, HasReuse)
                                                                    end;
                                                                    false -> case (Hn =:= "mv-let") of
                                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                            al_null(al_pairp(al_cdr(Args))) orelse
                                                                            al_null(al_pairp(al_cdr(al_cdr(Args)))) orelse
                                                                            al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                                            true -> nil;
                                                                            false ->
                                                                                Vars = al_car(Args),
                                                                                Nact = case (al_truthy(Active) andalso al_truthy(xa_euv_sym_in_list_p(Vars, Active))) of
                                                                                    true -> nil;
                                                                                    false -> Active
                                                                                end,
                                                                                Nshad = xa_sym_set_add_list(Vars, Shad),
                                                                                S1 = xa_o2_lin_push_seq(al_cdr(al_cdr(Args)), Tail, Nact, Nshad, Rem),
                                                                                xa_o2_lin_loop(al_cons([al_nth(1, Args), nil, Active, Shad], S1), Fname, Arity, K, HasReuse)
                                                                        end;
                                                                        false -> case (Hn =:= "lambda") of
                                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                                                true -> nil;
                                                                                false -> case (al_truthy(Active) andalso
                                                                                    (not al_truthy(xa_euv_sym_in_list_p(al_car(Args), Active))) andalso
                                                                                    al_truthy(xa_exprs_use_var_p(al_cdr(Args), Active))) of
                                                                                    true -> nil;
                                                                                    false -> Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                                                    xa_o2_lin_loop(
                                                                                        xa_o2_lin_push_all_nontail(al_cdr(Args), nil, Nshad_1, Rem),
                                                                                        Fname,
                                                                                        Arity,
                                                                                        K,
                                                                                        HasReuse
                                                                                    )
                                                                                end
                                                                            end;
                                                                            false -> case (Hn =:= "__xa_setq") of
                                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                    al_null(is_atom(al_car(Args))) orelse
                                                                                    al_null(al_pairp(al_cdr(Args)))) of
                                                                                    true -> nil;
                                                                                    false -> case (al_truthy(Active) andalso (al_str(al_car(Args)) =:= Active)) of
                                                                                        true -> nil;
                                                                                        false -> xa_o2_lin_loop(al_cons([al_nth(1, Args), nil, Active, Shad], Rem), Fname, Arity, K, HasReuse)
                                                                                    end
                                                                                end;
                                                                                false -> case (al_truthy(Active) andalso al_truthy(xa_o2_lin_safe_read_p(Hn, Args, Active, Shad))) of
                                                                                    true -> xa_o2_lin_loop(Rem, Fname, Arity, K, HasReuse);
                                                                                    false -> case ((Hn =:= Fname) andalso al_null(xa_sb_has_p(Hn, Shad))) of
                                                                                        true -> case ((Tail =:= nil orelse Tail =:= []) orelse
                                                                                            (Active =:= nil orelse Active =:= []) orelse
                                                                                            (not (xa_list_len(Args) =:= Arity))) of
                                                                                            true -> nil;
                                                                                            false ->
                                                                                                Akres = xa_o2_lin_self_arg_k(al_nth(K, Args), Active, Shad),
                                                                                                case (Akres =:= nil orelse Akres =:= []) of
                                                                                                    true -> nil;
                                                                                                    false ->
                                                                                                        Kind = al_car(Akres),
                                                                                                        Nreuse = case (Kind =:= 2) of
                                                                                                            true -> true;
                                                                                                            false -> HasReuse
                                                                                                        end,
                                                                                                        S1_1 = xa_o2_lin_push_other_args(Args, 0, K, Active, Shad, Rem),
                                                                                                        S2 = case (Kind =:= 0) of
                                                                                                            true -> S1_1;
                                                                                                            false -> al_cons([al_cdr(Akres), nil, Active, Shad], S1_1)
                                                                                                        end,
                                                                                                        xa_o2_lin_loop(S2, Fname, Arity, K, Nreuse)
                                                                                                end
                                                                                        end;
                                                                                        false -> xa_o2_lin_loop(xa_o2_lin_push_all_nontail(Args, Active, Shad, Rem), Fname, Arity, K, HasReuse)
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% FBIP linear-spine step for 2- and 3-arg `if`, keeping condition non-tail and propagating `tail` to branches.
xa_o2_lin_if(Args, Tail, Active, Shad, Rem, Fname, Arity, K, HasReuse) ->
    Argc = xa_list_len(Args),
    case (Argc =:= 2) of
        true -> S1 = al_cons([al_nth(1, Args), Tail, Active, Shad], Rem),
        xa_o2_lin_loop(al_cons([al_car(Args), nil, Active, Shad], S1), Fname, Arity, K, HasReuse);
        false -> case (Argc =:= 3) of
            true -> S1_1 = al_cons([al_nth(2, Args), Tail, Active, Shad], Rem),
            S2 = al_cons([al_nth(1, Args), Tail, Active, Shad], S1_1),
            xa_o2_lin_loop(al_cons([al_car(Args), nil, Active, Shad], S2), Fname, Arity, K, HasReuse);
            false -> xa_o2_lin_loop(xa_o2_lin_push_all_nontail(Args, Active, Shad, Rem), Fname, Arity, K, HasReuse)
        end
    end.

%% Whitelist of non-escaping reads (`car`, `null`, `pairp`) permitted on an active FBIP linear-spine variable.
xa_o2_lin_safe_read_p(Hn, Args, Active, Shad) ->
    case ((not al_null(xa_sb_has_p(Hn, Shad))) orelse (not (xa_list_len(Args) =:= 1))) of
        true -> nil;
        false ->
            A0 = al_car(Args),
            case (Hn =:= "car") of
                true -> xa_o2_is_var_p(A0, Active);
                false -> case ((Hn =:= "null") orelse (Hn =:= "pairp")) of
                    true -> case xa_o2_is_var_p(A0, Active) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case al_null(xa_sb_has_p("cdr", Shad)) of
                                true ->
                                    xa_o2_is_cdr_of_p(A0, Active);
                                false -> nil
                            end
                    end;
                    false -> nil
                end
            end
    end.

%% Verifies whether parameter `k` of a function satisfies FBIP linear-spine ownership across its body.
xa_o2_check_linear_body(Fname, Arity, K, Pname, Params, Body) ->
    Shad0 = xa_sym_set_add_list(Params, nil),
    xa_o2_lin_loop(xa_o2_lin_push_seq(Body, true, Pname, Shad0, nil), Fname, Arity, K, nil).

%% Ensures `car`, `cdr`, `null`, and `pairp` are unshadowed before certifying a function for FBIP linear-spine reuse.
xa_o2_lin_reads_unshadowed_p(Bs) ->
    (al_null(xa_o2_shadowed_p("car", Bs)) andalso
        al_null(xa_o2_shadowed_p("cdr", Bs)) andalso
        al_null(xa_o2_shadowed_p("null", Bs)) andalso
        al_null(xa_o2_shadowed_p("pairp", Bs))).

%% Computes initial per-parameter FBIP linear-spine candidate flags for unmutated, uncaptured parameters.
xa_o2_lin_init_flags(Fname, Arity, Params, Idx, Allparams, Body, Mset, Cset, Has1, Acc, Bs) ->
    case (Params =:= nil orelse Params =:= []) of
        true ->
            case al_truthy(Has1) of
                true -> al_cons(true, lists:reverse(Acc));
                false -> nil
            end;
        false ->
            Pn = al_str(al_car(Params)),
            Ok = case al_null(xa_sb_has_p(Pn, Mset)) of
                true ->
                    case al_null(xa_sb_has_p(Pn, Cset)) of
                        true ->
                            case al_truthy(xa_o2_lin_reads_unshadowed_p(Bs)) of
                                true ->
                                    xa_o2_check_linear_body(Fname, Arity, Idx, Pn, Allparams, Body);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Flg = case al_truthy(Ok) of
                true -> 1;
                false -> 0
            end,
            Nh = case al_truthy(Ok) of
                true -> true;
                false -> Has1
            end,
            xa_o2_lin_init_flags(
                Fname,
                Arity,
                al_cdr(Params),
                (Idx + 1),
                Allparams,
                Body,
                Mset,
                Cset,
                Nh,
                al_cons(Flg, Acc),
                Bs
            )
    end.

%% Spine-walking step for `xa-o2-body-mentions-tbl-loop` pushing only nested compound subforms onto `stk`.
xa_o2_body_mentions_spine(E, Stk, Tbl) ->
    case (is_list(E) andalso E =/= []) of
        true -> Hd = al_car(E),
        case is_atom(Hd) of
            true -> case al_truthy(xa_sb_has_p(al_str(Hd), Tbl)) of
                true -> true;
                false -> xa_o2_body_mentions_spine(al_cdr(E), Stk, Tbl)
            end;
            false -> case (is_list(Hd) andalso Hd =/= []) of
                true -> xa_o2_body_mentions_spine(al_cdr(E), al_cons(Hd, Stk), Tbl);
                false -> xa_o2_body_mentions_spine(al_cdr(E), Stk, Tbl)
            end
        end;
        false -> case (is_atom(E) andalso al_truthy(xa_sb_has_p(al_str(E), Tbl))) of
            true -> true;
            false -> xa_o2_body_mentions_tbl_loop(Stk, Tbl)
        end
    end.

%% Fast O(AST) membership scan returning true if any symbol in `stk` appears as a key in `tbl`.
xa_o2_body_mentions_tbl_loop(Stk, Tbl) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_list(E) andalso E =/= []) of
                true -> xa_o2_body_mentions_spine(E, Rem, Tbl);
                false -> case is_atom(E) of
                    true -> case al_truthy(xa_sb_has_p(al_str(E), Tbl)) of
                        true -> true;
                        false -> xa_o2_body_mentions_tbl_loop(Rem, Tbl)
                    end;
                    false -> xa_o2_body_mentions_tbl_loop(Rem, Tbl)
                end
            end
    end.

%% Explicit-stack single-pass bitmask scan of a function body for FBIP eligibility:
%% bit 0 = self-call `fname`, bit 1 = `cons`, bit 2 = vector-set/`put`/`axpy`, bit 3 = `map-put`/`put`, bit 4 = `reverse`.
%% Walks all sub-forms without skipping `quote`/`__xa_vec_lit` heads so executable `(case k (quote ...))` /
%% `(let ((quote ...)))` forms are never missed; exact FBIP verifiers run next on matching candidates.
xa_o2_fbip_body_mask_loop(Stk, Fname, Mask) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (Mask =:= 31)) of
        true -> Mask;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> xa_o2_fbip_body_mask_loop(Rem, Fname, Mask);
                false ->
                    Hd = al_car(E),
                    case is_atom(Hd) of
                        true ->
                            Hn = al_str(Hd),
                            M1 = case (Hn =:= Fname) of
                                true -> (Mask bor 1);
                                false -> Mask
                            end,
                            M2 = case (Hn =:= "cons") of
                                true -> (M1 bor 2);
                                false -> case (Hn =:= "put") of
                                    true -> (M1 bor 12);
                                    false -> case (Hn =:= "map-put") of
                                        true -> (M1 bor 8);
                                        false -> case (Hn =:= "reverse") of
                                            true -> (M1 bor 16);
                                            false -> case ((Hn =:= "i64-vec-set") orelse
                                                (Hn =:= "vec-set") orelse
                                                (Hn =:= "f64-vec-set") orelse
                                                (Hn =:= "f32-vec-set") orelse
                                                (Hn =:= "i32-vec-set") orelse
                                                (Hn =:= "u8-vec-set") orelse
                                                (Hn =:= "u8-vec-set-u16") orelse
                                                (Hn =:= "u8-vec-set-u32") orelse
                                                (Hn =:= "u8-vec-set-u56") orelse
                                                (Hn =:= "f64-vec-axpy")) of
                                                true -> (M1 bor 4);
                                                false -> M1
                                            end
                                        end
                                    end
                                end
                            end,
                            xa_o2_fbip_body_mask_loop(al_cons(al_cdr(E), Rem), Fname, M2);
                        false -> xa_o2_fbip_body_mask_loop([Hd | al_cons(al_cdr(E), Rem)], Fname, Mask)
                    end
            end
    end.

%% Verifies an external call-site argument builds a freshly owned list spine (`nil`, `list`, or nested
%% `cons` ending in fresh spine).
xa_o2_fresh_spine_p(Expr, Shad, Mod) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> true;
        false -> case is_atom(Expr) of
            true -> ((al_str(Expr) =:= "nil") andalso al_null(xa_sb_has_p("nil", Shad)));
            false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> nil;
                false -> Hd = al_car(Expr),
                case al_null(is_atom(Hd)) of
                    true -> nil;
                    false ->
                        Hn = al_str(Hd),
                        case (Hn =:= "list") of
                            true -> (al_null(xa_sb_has_p("list", Shad)) andalso al_null(xa_sb_get("list", xa_cmod_xcmfuns(Mod))));
                            false -> case (Hn =:= "cons") of
                                true -> case (al_null(xa_sb_has_p("cons", Shad)) andalso
                                    al_null(xa_sb_get("cons", xa_cmod_xcmfuns(Mod))) andalso
                                    al_pairp(al_cdr(Expr)) andalso
                                    al_pairp(al_cdr(al_cdr(Expr))) andalso
                                    al_null(al_cdr(al_cdr(al_cdr(Expr))))) of
                                    true -> xa_o2_fresh_spine_p(al_nth(2, Expr), Shad, Mod);
                                    false -> nil
                                end;
                                false -> case (Hn =:= "quote") of
                                    true -> (al_pairp(al_cdr(Expr)) andalso al_null(al_nth(1, Expr)) andalso al_null(al_cdr(al_cdr(Expr))));
                                    false -> nil
                                end
                            end
                        end
                end
            end
        end
    end.

%% Intersects an external call site's fresh-spine proofs against a callee's FBIP linear-spine parameter flags.
xa_o2_lin_merge_ext(Args, Flags, Shad, Mod, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            case (Flg =:= 0) of
                true -> xa_o2_lin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(0, Acc));
                false -> case al_truthy(xa_o2_fresh_spine_p(al_car(Args), Shad, Mod)) of
                    true -> xa_o2_lin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(1, Acc));
                    false -> xa_o2_lin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(0, Acc))
                end
            end
    end.

%% Records a direct call site against the FBIP linear-spine table, marking escape on arity mismatch and
%% skipping self-calls.
xa_o2_lin_record_call(Hname, Args, Curfn, Shad, Mod, Tbl) ->
    Hit = xa_sb_get(Hname, Tbl),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> Tbl;
        false ->
            Ent = al_cdr(Hit),
            case (al_nth(1, Ent) =:= 1) of
                true -> Tbl;
                false ->
                    Frec = al_cdr(xa_sb_get(Hname, xa_cmod_xcmfuns(Mod))),
                    case (not (xa_list_len(Args) =:= al_nth(1, Frec))) of
                        true -> xa_fp_mark_escape(Hname, Tbl);
                        false -> case (Hname =:= Curfn) of
                            true -> Tbl;
                            false -> Nflags = xa_o2_lin_merge_ext(Args, al_nth(2, Ent), Shad, Mod, nil),
                            xa_sb_put(Hname, [1, 0, Nflags], Tbl)
                        end
                    end
            end
    end.

%% Explicit-stack call-site and escape scanner verifying all external callers pass fresh spines to FBIP
%% linear-spine callees.
xa_o2_lin_scan_loop(Stk, Curfn, Mod, Tbl) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Tbl;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Shad = al_cdr(Top),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                case al_null(xa_sb_has_p(Nm, Shad)) of
                    true -> xa_o2_lin_scan_loop(Rem, Curfn, Mod, xa_fp_mark_escape(Nm, Tbl));
                    false -> xa_o2_lin_scan_loop(Rem, Curfn, Mod, Tbl)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_lin_scan_loop(Rem, Curfn, Mod, Tbl);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_lin_scan_loop(xa_push_exprs_with(Shad, Rem, Expr), Curfn, Mod, Tbl);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_lin_scan_loop(Rem, Curfn, Mod, Tbl);
                                false -> case (Hn =:= "case") of
                                    true -> xa_o2_lin_scan_loop(
                                        al_cons(al_cons(al_car(Args), Shad), xa_push_case_clauses(al_cdr(Args), Shad, Rem)),
                                        Curfn,
                                        Mod,
                                        Tbl
                                    );
                                    false -> case (Hn =:= "let") of
                                        true -> Bnds = al_car(Args),
                                        S1 = xa_push_let_rhss(Bnds, Shad, Rem),
                                        Nshad = xa_sym_set_add_list(xa_cap_let_names(Bnds, nil), Shad),
                                        xa_o2_lin_scan_loop(xa_push_exprs_with(Nshad, S1, al_cdr(Args)), Curfn, Mod, Tbl);
                                        false -> case (Hn =:= "let*") of
                                            true -> Res = xa_o2_ord_push_letstar(al_car(Args), Shad, Rem),
                                            xa_o2_lin_scan_loop(xa_push_exprs_with(al_car(Res), al_cdr(Res), al_cdr(Args)), Curfn, Mod, Tbl);
                                            false -> case (Hn =:= "mv-let") of
                                                true -> S1_1 = al_cons(al_cons(al_nth(1, Args), Shad), Rem),
                                                Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                xa_o2_lin_scan_loop(xa_push_exprs_with(Nshad_1, S1_1, al_cdr(al_cdr(Args))), Curfn, Mod, Tbl);
                                                false -> case (Hn =:= "lambda") of
                                                    true -> Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                                    xa_o2_lin_scan_loop(xa_push_exprs_with(Nshad_2, Rem, al_cdr(Args)), Curfn, Mod, Tbl);
                                                    false -> case (Hn =:= "cond") of
                                                        true -> xa_o2_lin_scan_loop(xa_push_cond_clauses(Args, Shad, Rem), Curfn, Mod, Tbl);
                                                        false -> case (Hn =:= "__xa_setq") of
                                                            true -> xa_o2_lin_scan_loop(al_cons(al_cons(al_nth(1, Args), Shad), Rem), Curfn, Mod, Tbl);
                                                            false -> Tbl2 = case al_null(xa_sb_has_p(Hn, Shad)) of
                                                                true -> xa_o2_lin_record_call(Hn, Args, Curfn, Shad, Mod, Tbl);
                                                                false -> Tbl
                                                            end,
                                                            xa_o2_lin_scan_loop(xa_push_exprs_with(Shad, Rem, Args), Curfn, Mod, Tbl2)
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% Scans every function body in the module to validate external callers of FBIP linear-spine candidates.
xa_o2_lin_scan_defuns(Names, Mod, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false ->
            Fn = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fn, xa_cmod_xcmfuns(Mod))),
            Body = al_nth(3, Frec),
            case al_null(xa_o2_body_mentions_tbl_loop(Body, Tbl)) of
                true -> xa_o2_lin_scan_defuns(al_cdr(Names), Mod, Tbl);
                false ->
                    Shad0 = xa_sym_set_add_list(al_nth(2, Frec), nil),
                    Stk0 = xa_push_exprs_with(Shad0, nil, Body),
                    Tbl2 = xa_o2_lin_scan_loop(Stk0, Fn, Mod, Tbl),
                    xa_o2_lin_scan_defuns(al_cdr(Names), Mod, Tbl2)
            end
    end.

%% Rejects FBIP linear-spine analysis module-wide if any user function redefines `car`, `cdr`, `cons`,
%% `null`, or `pairp`.
xa_o2_lin_ops_shadowed_p(Funs) ->
    ((not al_null(xa_sb_get("car", Funs))) orelse
        (not al_null(xa_sb_get("cdr", Funs))) orelse
        (not al_null(xa_sb_get("cons", Funs))) orelse
        (not al_null(xa_sb_get("null", Funs))) orelse
        (not al_null(xa_sb_get("pairp", Funs)))).

%% Collects parameter names whose finalized FBIP linear-ownership flag remained `1`.
xa_o2_lin_collect_names(Params, Flags, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Flags) =:= 1) of
            true -> xa_o2_lin_collect_names(al_cdr(Params), al_cdr(Flags), al_cons(al_str(al_car(Params)), Acc));
            false -> xa_o2_lin_collect_names(al_cdr(Params), al_cdr(Flags), Acc)
        end
    end.

%% Extracts proven linear-spine parameter name lists for called, non-escaped functions into the FBIP table.
xa_o2_lin_finalize(Names, Funs, Rawtbl, Out) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Out;
        false ->
            Fn = al_car(Names),
            Hit = xa_sb_get(Fn, Rawtbl),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_o2_lin_finalize(al_cdr(Names), Funs, Rawtbl, Out);
                false ->
                    Ent = al_cdr(Hit),
                    case ((al_nth(0, Ent) =:= 1) andalso (al_nth(1, Ent) =:= 0)) of
                        true ->
                            Params = al_nth(2, al_cdr(xa_sb_get(Fn, Funs))),
                            Pnames = xa_o2_lin_collect_names(Params, al_nth(2, Ent), nil),
                            case (Pnames =:= nil orelse Pnames =:= []) of
                                true -> xa_o2_lin_finalize(al_cdr(Names), Funs, Rawtbl, Out);
                                false -> xa_o2_lin_finalize(al_cdr(Names), Funs, Rawtbl, xa_sb_put(Fn, Pnames, Out))
                            end;
                        false -> xa_o2_lin_finalize(al_cdr(Names), Funs, Rawtbl, Out)
                    end
            end
    end.

%% Verifies an external argument expression allocates a fresh, unaliased vector (`vec`, `vec-make`, `(apply vec ...)`,
%% `*-vec-make`/`from-list`/`set`/`add`/`scale`/`axpy`).
xa_o2_fresh_vec_p(Expr, Shad, Mod) ->
    Uexpr = case ((is_list(Expr) andalso Expr =/= []) andalso
        is_atom(al_car(Expr)) andalso
        (al_str(al_car(Expr)) =:= "__xa_uniq") andalso
        al_pairp(al_cdr(al_cdr(Expr)))) of
        true -> al_nth(2, Expr);
        false -> Expr
    end,
    case (al_null((is_list(Uexpr) andalso Uexpr =/= [])) orelse al_null(is_atom(al_car(Uexpr)))) of
        true -> nil;
        false ->
            Hn = al_str(al_car(Uexpr)),
            Funs = xa_cmod_xcmfuns(Mod),
            case ((not al_null(xa_sb_has_p(Hn, Shad))) orelse (not al_null(xa_sb_get(Hn, Funs)))) of
                true -> nil;
                false ->
                    Argc = xa_list_len(al_cdr(Uexpr)),
                    case (Hn =:= "vec") of
                        true -> true;
                        false -> case ((Hn =:= "apply") andalso (Argc >= 2) andalso is_atom(al_nth(1, Uexpr))) of
                            true -> Fnm = al_str(al_nth(1, Uexpr)),
                            ((Fnm =:= "__xa_b_vec") orelse
                                ((Fnm =:= "vec") andalso al_null(xa_sb_has_p(Fnm, Shad)) andalso al_null(xa_sb_get(Fnm, Funs))));
                            false -> case (Argc =:= 1) of
                                true -> xa_str_in(
                                    Hn,
                                    "i64-vec-from-list",
                                    "f64-vec-from-list",
                                    "f32-vec-from-list",
                                    "i32-vec-from-list",
                                    "u8-vec-from-list"
                                );
                                false -> case (Argc =:= 2) of
                                    true -> xa_str_in(
                                        Hn,
                                        "vec-make",
                                        "i64-vec-make",
                                        "f64-vec-make",
                                        "f64-vec-add",
                                        "f64-vec-mul",
                                        "f64-vec-scale",
                                        "f32-vec-make",
                                        "f32-vec-add",
                                        "f32-vec-scale",
                                        "i32-vec-make",
                                        "i32-vec-add",
                                        "u8-vec-make"
                                    );
                                    false -> case (Argc =:= 3) of
                                        true -> xa_str_in(
                                            Hn,
                                            "i64-vec-set",
                                            "vec-set",
                                            "f64-vec-set",
                                            "f64-vec-axpy",
                                            "f32-vec-set",
                                            "i32-vec-set",
                                            "u8-vec-set",
                                            "u8-vec-set-u16",
                                            "u8-vec-set-u32",
                                            "u8-vec-set-u56"
                                        );
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP flat-vector linearity stack.
xa_o2_vlin_push_cond(Cls, Tail, Active, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    S1 = case al_pairp(al_cdr(Cl)) of
                        true -> xa_o2_lin_push_seq(al_cdr(Cl), Tail, Active, Shad, Stk);
                        false -> Stk
                    end,
                    xa_o2_vlin_push_cond(al_cdr(Cls), Tail, Active, Shad, al_cons([al_car(Cl), nil, Active, Shad], S1))
            end
    end.

%% Verifies `let` bindings have bare symbol binders before FBIP flat-vector linearity analysis.
xa_o2_vlin_let_bnds_ok_p(Bnds) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> true;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso is_atom(al_car(B)) andalso al_pairp(al_cdr(B))) of
                true -> xa_o2_vlin_let_bnds_ok_p(al_cdr(Bnds));
                false -> nil
            end
    end.

%% Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP flat-vector variable.
xa_o2_vlin_letstar_step(Bnds, Lbody, Tail, Active, Shad, Rem) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(true, xa_o2_lin_push_seq(Lbody, Tail, Active, Shad, Rem));
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                al_null(is_atom(al_car(B0))) orelse
                al_null(al_pairp(al_cdr(B0)))) of
                true -> nil;
                false ->
                    V0 = al_str(al_car(B0)),
                    Nact = case (al_truthy(Active) andalso (V0 =:= Active)) of
                        true -> nil;
                        false -> Active
                    end,
                    Nshad = xa_avl_put(V0, true, Shad),
                    xa_o2_vlin_letstar_step(
                        al_cdr(Bnds),
                        Lbody,
                        Tail,
                        Nact,
                        Nshad,
                        al_cons([al_nth(1, B0), nil, Active, Shad], Rem)
                    )
            end
    end.

%% Whitelist of non-escaping vector reads (`*-vec-len`/`sum`/`ref`/`dot`/`find`/`p`, `at`, `len`) allowed on
%% an active FBIP vector.
xa_o2_vlin_safe_read_push(Hn, Args, Active, Shad, Funs, Rem) ->
    case ((not al_null(xa_sb_has_p(Hn, Shad))) orelse (not al_null(xa_sb_get(Hn, Funs)))) of
        true -> nil;
        false ->
            Argc = xa_list_len(Args),
            case (Argc =:= 1) of
                true -> case (al_truthy(xa_str_in(
                        Hn,
                        "i64-vec-len",
                        "i64-vec-sum",
                        "vec-len",
                        "f64-vec-len",
                        "f64-vec-sum",
                        "f64-vecp",
                        "f32-vec-len",
                        "f32-vec-sum",
                        "f32-vecp",
                        "i32-vec-len",
                        "i32-vec-sum",
                        "i32-vecp",
                        "u8-vec-len",
                        "u8-vec-sum",
                        "u8-vecp",
                        "len",
                        "vecp",
                        "i64-vecp"
                    )) andalso
                    al_truthy(xa_o2_is_var_p(al_car(Args), Active))) of
                    true -> al_cons(true, Rem);
                    false -> nil
                end;
                false -> case (Argc =:= 2) of
                    true -> case al_truthy(xa_str_in(
                        Hn,
                        "i64-vec-ref",
                        "vec-ref",
                        "f64-vec-ref",
                        "f32-vec-ref",
                        "i32-vec-ref",
                        "u8-vec-ref",
                        "u8-vec-u16-at",
                        "u8-vec-u32-at",
                        "u8-vec-u56-at",
                        "at"
                    )) of
                        true -> case al_truthy(xa_o2_is_var_p(al_car(Args), Active)) of
                            true -> [true | al_cons([al_nth(1, Args), nil, Active, Shad], Rem)];
                            false -> nil
                        end;
                        false -> case al_truthy(xa_str_in(Hn, "f64-vec-dot", "f32-vec-dot", "i32-vec-dot")) of
                            true -> A0 = al_car(Args),
                            A1 = al_nth(1, Args),
                            case al_truthy(xa_o2_is_var_p(A0, Active)) of
                                true -> case al_truthy(xa_o2_is_var_p(A1, Active)) of
                                    true -> al_cons(true, Rem);
                                    false -> [true | al_cons([A1, nil, Active, Shad], Rem)]
                                end;
                                false -> case al_truthy(xa_o2_is_var_p(A1, Active)) of
                                    true -> [true | al_cons([A0, nil, Active, Shad], Rem)];
                                    false -> nil
                                end
                            end;
                            false -> nil
                        end
                    end;
                    false -> case ((Argc =:= 3) andalso
                        (Hn =:= "u8-vec-find") andalso
                        al_truthy(xa_o2_is_var_p(al_car(Args), Active))) of
                        true -> [true | [[al_nth(1, Args), nil, Active, Shad] | al_cons([al_nth(2, Args), nil, Active, Shad], Rem)]];
                        false -> case ((Argc =:= 5) andalso (Hn =:= "u8-vec-eq-range")) of
                            true -> A0_1 = al_car(Args),
                            A2 = al_nth(2, Args),
                            O1 = [al_nth(1, Args), nil, Active, Shad],
                            O3 = [al_nth(3, Args), nil, Active, Shad],
                            O4 = [al_nth(4, Args), nil, Active, Shad],
                            Base = [O1 | [O3 | al_cons(O4, Rem)]],
                            case al_truthy(xa_o2_is_var_p(A0_1, Active)) of
                                true -> case al_truthy(xa_o2_is_var_p(A2, Active)) of
                                    true -> al_cons(true, Base);
                                    false -> [true | al_cons([A2, nil, Active, Shad], Base)]
                                end;
                                false -> case al_truthy(xa_o2_is_var_p(A2, Active)) of
                                    true -> [true | al_cons([A0_1, nil, Active, Shad], Base)];
                                    false -> nil
                                end
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Recognizes pass-through (`0`) or in-place updatable (`1`: `*-vec-set`, `put`, `f64-vec-axpy`) self-TCO
%% arguments for flat-vector FBIP.
xa_o2_vlin_self_arg_k(Ak, Active, Shad, Funs) ->
    case al_truthy(xa_o2_is_var_p(Ak, Active)) of
        true -> [0];
        false -> case (al_null((is_list(Ak) andalso Ak =/= [])) orelse al_null(is_atom(al_car(Ak)))) of
            true -> nil;
            false -> Op = al_str(al_car(Ak)),
            Args = al_cdr(Ak),
            case ((not al_null(xa_sb_has_p(Op, Shad))) orelse (not al_null(xa_sb_get(Op, Funs)))) of
                true -> nil;
                false -> case (not (xa_list_len(Args) =:= 3)) of
                    true -> nil;
                    false -> case ((Op =:= "i64-vec-set") orelse
                        (Op =:= "vec-set") orelse
                        (Op =:= "f64-vec-set") orelse
                        (Op =:= "put") orelse
                        (Op =:= "f32-vec-set") orelse
                        (Op =:= "i32-vec-set") orelse
                        (Op =:= "u8-vec-set") orelse
                        (Op =:= "u8-vec-set-u16") orelse
                        (Op =:= "u8-vec-set-u32") orelse
                        (Op =:= "u8-vec-set-u56")) of
                        true -> case al_truthy(xa_o2_is_var_p(al_car(Args), Active)) of
                            true -> [1 | [al_nth(1, Args), al_nth(2, Args)]];
                            false -> nil
                        end;
                        false -> case ((Op =:= "f64-vec-axpy") andalso al_truthy(xa_o2_is_var_p(al_nth(2, Args), Active))) of
                            true -> [1 | [al_car(Args), al_nth(1, Args)]];
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Explicit-stack FBIP flat-vector linearity checker proving a vector parameter never escapes and has an
%% in-place self-TCO update.
xa_o2_vlin_loop(Stk, Fname, Arity, K, Funs, HasReuse) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> HasReuse;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Tail = al_nth(1, It),
            Active = al_nth(2, It),
            Shad = al_nth(3, It),
            case is_atom(Expr) of
                true -> case (al_truthy(Active) andalso (al_str(Expr) =:= Active)) of
                    true ->
                        case al_truthy(Tail) of
                            true -> xa_o2_vlin_loop(Rem, Fname, Arity, K, Funs, HasReuse);
                            false -> nil
                        end;
                    false -> xa_o2_vlin_loop(Rem, Fname, Arity, K, Funs, HasReuse)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_vlin_loop(Rem, Fname, Arity, K, Funs, HasReuse);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true ->
                            xa_o2_vlin_loop(
                                xa_o2_lin_push_all_nontail(Expr, Active, Shad, Rem),
                                Fname,
                                Arity,
                                K,
                                Funs,
                                HasReuse
                            );
                        false ->
                            Hn = al_str(Hd),
                            case (al_truthy(Active) andalso (Hn =:= Active)) of
                                true -> nil;
                                false -> case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                    true -> xa_o2_vlin_loop(Rem, Fname, Arity, K, Funs, HasReuse);
                                    false -> case (Hn =:= "with-arena") of
                                        true -> case (al_truthy(Active) andalso al_truthy(xa_exprs_use_var_p(Args, Active))) of
                                            true -> nil;
                                            false -> xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(Args, nil, Shad, Rem), Fname, Arity, K, Funs, HasReuse)
                                        end;
                                        false -> case (Hn =:= "__xa_uniq") of
                                            true -> xa_o2_vlin_loop(
                                                case al_pairp(al_cdr(Args)) of
                                                    true -> al_cons([al_nth(1, Args), Tail, Active, Shad], Rem);
                                                    false -> Rem
                                                end,
                                                Fname,
                                                Arity,
                                                K,
                                                Funs,
                                                HasReuse
                                            );
                                            false -> case (Hn =:= "if") of
                                                true -> Argc = xa_list_len(Args),
                                                case (Argc =:= 2) of
                                                    true -> S1 = al_cons([al_nth(1, Args), Tail, Active, Shad], Rem),
                                                    xa_o2_vlin_loop(al_cons([al_car(Args), nil, Active, Shad], S1), Fname, Arity, K, Funs, HasReuse);
                                                    false -> case (Argc =:= 3) of
                                                        true -> S1_1 = al_cons([al_nth(2, Args), Tail, Active, Shad], Rem),
                                                        S2 = al_cons([al_nth(1, Args), Tail, Active, Shad], S1_1),
                                                        xa_o2_vlin_loop(al_cons([al_car(Args), nil, Active, Shad], S2), Fname, Arity, K, Funs, HasReuse);
                                                        false -> xa_o2_vlin_loop(
                                                            xa_o2_lin_push_all_nontail(Args, Active, Shad, Rem),
                                                            Fname,
                                                            Arity,
                                                            K,
                                                            Funs,
                                                            HasReuse
                                                        )
                                                    end
                                                end;
                                                false -> case ((Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "progn")) of
                                                    true -> xa_o2_vlin_loop(xa_o2_lin_push_seq(Args, Tail, Active, Shad, Rem), Fname, Arity, K, Funs, HasReuse);
                                                    false -> case (Hn =:= "cond") of
                                                        true -> Cr = xa_o2_vlin_push_cond(Args, Tail, Active, Shad, Rem),
                                                        case (Cr =:= nil orelse Cr =:= []) of
                                                            true -> nil;
                                                            false -> xa_o2_vlin_loop(al_cdr(Cr), Fname, Arity, K, Funs, HasReuse)
                                                        end;
                                                        false -> case (Hn =:= "case") of
                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                true -> nil;
                                                                false ->
                                                                    Cr_1 = xa_o2_lin_push_case(
                                                                        al_cdr(Args),
                                                                        Tail,
                                                                        Active,
                                                                        Shad,
                                                                        al_cons([al_car(Args), nil, Active, Shad], Rem)
                                                                    ),
                                                                    case (Cr_1 =:= nil orelse Cr_1 =:= []) of
                                                                        true -> nil;
                                                                        false -> xa_o2_vlin_loop(al_cdr(Cr_1), Fname, Arity, K, Funs, HasReuse)
                                                                    end
                                                            end;
                                                            false -> case (Hn =:= "let") of
                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                    al_null(al_pairp(al_cdr(Args))) orelse
                                                                    al_null(xa_o2_vlin_let_bnds_ok_p(al_car(Args)))) of
                                                                    true -> nil;
                                                                    false ->
                                                                        Bnds = al_car(Args),
                                                                        Nact = case (al_truthy(Active) andalso al_truthy(xa_euv_bnds_has_p(Bnds, Active))) of
                                                                            true -> nil;
                                                                            false -> Active
                                                                        end,
                                                                        Nshad = xa_sym_set_add_list(xa_let_bind_names(Bnds, nil), Shad),
                                                                        S1_2 = xa_o2_lin_push_seq(al_cdr(Args), Tail, Nact, Nshad, Rem),
                                                                        xa_o2_vlin_loop(
                                                                            xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(Bnds, nil), Active, Shad, S1_2),
                                                                            Fname,
                                                                            Arity,
                                                                            K,
                                                                            Funs,
                                                                            HasReuse
                                                                        )
                                                                end;
                                                                false -> case (Hn =:= "let*") of
                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                        true -> nil;
                                                                        false ->
                                                                            Lr = xa_o2_vlin_letstar_step(al_car(Args), al_cdr(Args), Tail, Active, Shad, Rem),
                                                                            case (Lr =:= nil orelse Lr =:= []) of
                                                                                true -> nil;
                                                                                false -> xa_o2_vlin_loop(al_cdr(Lr), Fname, Arity, K, Funs, HasReuse)
                                                                            end
                                                                    end;
                                                                    false -> case (Hn =:= "mv-let") of
                                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                            al_null(al_pairp(al_cdr(Args))) orelse
                                                                            al_null(al_pairp(al_cdr(al_cdr(Args))))) of
                                                                            true -> nil;
                                                                            false ->
                                                                                Nact_1 = case (al_truthy(Active) andalso al_truthy(xa_euv_sym_in_list_p(al_car(Args), Active))) of
                                                                                    true -> nil;
                                                                                    false -> Active
                                                                                end,
                                                                                Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                                                S1_3 = xa_o2_lin_push_seq(al_cdr(al_cdr(Args)), Tail, Nact_1, Nshad_1, Rem),
                                                                                xa_o2_vlin_loop(
                                                                                    al_cons([al_nth(1, Args), nil, Active, Shad], S1_3),
                                                                                    Fname,
                                                                                    Arity,
                                                                                    K,
                                                                                    Funs,
                                                                                    HasReuse
                                                                                )
                                                                        end;
                                                                        false -> case (Hn =:= "lambda") of
                                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                (al_truthy(Active) andalso
                                                                                    (not al_truthy(xa_euv_sym_in_list_p(al_car(Args), Active))) andalso
                                                                                    al_truthy(xa_exprs_use_var_p(al_cdr(Args), Active)))) of
                                                                                true -> nil;
                                                                                false ->
                                                                                    Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                                                                    xa_o2_vlin_loop(
                                                                                        xa_o2_lin_push_all_nontail(al_cdr(Args), nil, Nshad_2, Rem),
                                                                                        Fname,
                                                                                        Arity,
                                                                                        K,
                                                                                        Funs,
                                                                                        HasReuse
                                                                                    )
                                                                            end;
                                                                            false -> case (Hn =:= "__xa_setq") of
                                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                    al_null(is_atom(al_car(Args))) orelse
                                                                                    al_null(al_pairp(al_cdr(Args)))) of
                                                                                    true -> nil;
                                                                                    false -> case (al_truthy(Active) andalso (al_str(al_car(Args)) =:= Active)) of
                                                                                        true -> nil;
                                                                                        false -> xa_o2_vlin_loop(al_cons([al_nth(1, Args), nil, Active, Shad], Rem), Fname, Arity, K, Funs, HasReuse)
                                                                                    end
                                                                                end;
                                                                                false -> Sr = case al_truthy(Active) of
                                                                                    true -> xa_o2_vlin_safe_read_push(Hn, Args, Active, Shad, Funs, Rem);
                                                                                    false -> nil
                                                                                end,
                                                                                case al_null((Sr =:= nil orelse Sr =:= [])) of
                                                                                    true -> xa_o2_vlin_loop(al_cdr(Sr), Fname, Arity, K, Funs, HasReuse);
                                                                                    false -> case ((Hn =:= Fname) andalso al_null(xa_sb_has_p(Hn, Shad))) of
                                                                                        true -> case ((Tail =:= nil orelse Tail =:= []) orelse
                                                                                            (Active =:= nil orelse Active =:= []) orelse
                                                                                            (not (xa_list_len(Args) =:= Arity))) of
                                                                                            true -> nil;
                                                                                            false ->
                                                                                                Akres = xa_o2_vlin_self_arg_k(al_nth(K, Args), Active, Shad, Funs),
                                                                                                case (Akres =:= nil orelse Akres =:= []) of
                                                                                                    true -> nil;
                                                                                                    false ->
                                                                                                        Kind = al_car(Akres),
                                                                                                        Nreuse = case (Kind =:= 1) of
                                                                                                            true -> true;
                                                                                                            false -> HasReuse
                                                                                                        end,
                                                                                                        S1_4 = xa_o2_lin_push_other_args(Args, 0, K, Active, Shad, Rem),
                                                                                                        S2_1 = case (Kind =:= 0) of
                                                                                                            true -> S1_4;
                                                                                                            false -> xa_o2_lin_push_all_nontail(al_cdr(Akres), Active, Shad, S1_4)
                                                                                                        end,
                                                                                                        xa_o2_vlin_loop(S2_1, Fname, Arity, K, Funs, Nreuse)
                                                                                                end
                                                                                        end;
                                                                                        false -> xa_o2_vlin_loop(
                                                                                            xa_o2_lin_push_all_nontail(Args, Active, Shad, Rem),
                                                                                            Fname,
                                                                                            Arity,
                                                                                            K,
                                                                                            Funs,
                                                                                            HasReuse
                                                                                        )
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% Verifies whether parameter `k` of a function satisfies FBIP flat-vector linear ownership across its body.
xa_o2_check_vlin_body(Fname, Arity, K, Pname, Params, Body, Funs) ->
    Shad0 = xa_sym_set_add_list(Params, nil),
    xa_o2_vlin_loop(xa_o2_lin_push_seq(Body, true, Pname, Shad0, nil), Fname, Arity, K, Funs, nil).

%% Computes initial per-parameter FBIP flat-vector candidate flags for unmutated, uncaptured parameters.
xa_o2_vlin_init_flags(Fname, Arity, Params, Idx, Allparams, Body, Mset, Cset, Has1, Funs, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true ->
            case al_truthy(Has1) of
                true -> al_cons(true, lists:reverse(Acc));
                false -> nil
            end;
        false ->
            Pn = al_str(al_car(Params)),
            Ok = case al_null(xa_sb_has_p(Pn, Mset)) of
                true ->
                    case al_null(xa_sb_has_p(Pn, Cset)) of
                        true ->
                            xa_o2_check_vlin_body(Fname, Arity, Idx, Pn, Allparams, Body, Funs);
                        false -> nil
                    end;
                false -> nil
            end,
            Flg = case al_truthy(Ok) of
                true -> 1;
                false -> 0
            end,
            Nh = case al_truthy(Ok) of
                true -> true;
                false -> Has1
            end,
            xa_o2_vlin_init_flags(
                Fname,
                Arity,
                al_cdr(Params),
                (Idx + 1),
                Allparams,
                Body,
                Mset,
                Cset,
                Nh,
                Funs,
                al_cons(Flg, Acc)
            )
    end.

%% Intersects an external call site's fresh-vector proofs against a callee's flat-vector FBIP parameter flags.
xa_o2_vlin_merge_ext(Args, Flags, Shad, Mod, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            case (Flg =:= 0) of
                true -> xa_o2_vlin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(0, Acc));
                false -> case al_truthy(xa_o2_fresh_vec_p(al_car(Args), Shad, Mod)) of
                    true -> xa_o2_vlin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(1, Acc));
                    false -> xa_o2_vlin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(0, Acc))
                end
            end
    end.

%% Intersects self-call arguments against flat-vector FBIP flags, accepting fresh vectors or unshadowed
%% parameter pass-through/in-place updates.
xa_o2_vlin_merge_self(Args, Params, Flags, Shad, Lshad, Mod, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            A0 = al_car(Args),
            Pn = al_str(al_car(Params)),
            case (Flg =:= 0) of
                true -> xa_o2_vlin_merge_self(
                    al_cdr(Args),
                    al_cdr(Params),
                    al_cdr(Flags),
                    Shad,
                    Lshad,
                    Mod,
                    al_cons(0, Acc)
                );
                false -> case (al_truthy(xa_o2_fresh_vec_p(A0, Shad, Mod)) orelse
                    (al_null(xa_sb_has_p(Pn, Lshad)) andalso
                        (not al_null(xa_o2_vlin_self_arg_k(A0, Pn, Shad, xa_cmod_xcmfuns(Mod)))))) of
                    true -> xa_o2_vlin_merge_self(
                        al_cdr(Args),
                        al_cdr(Params),
                        al_cdr(Flags),
                        Shad,
                        Lshad,
                        Mod,
                        al_cons(1, Acc)
                    );
                    false -> xa_o2_vlin_merge_self(
                        al_cdr(Args),
                        al_cdr(Params),
                        al_cdr(Flags),
                        Shad,
                        Lshad,
                        Mod,
                        al_cons(0, Acc)
                    )
                end
            end
    end.

%% Records a direct call site against the flat-vector FBIP table, marking escape on arity mismatch and
%% validating both external and self-calls.
xa_o2_vlin_record_call(Hname, Args, Curfn, Shad, Lshad, Mod, Tbl) ->
    Hit = xa_sb_get(Hname, Tbl),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> Tbl;
        false ->
            Ent = al_cdr(Hit),
            case (al_nth(1, Ent) =:= 1) of
                true -> Tbl;
                false ->
                    Frec = al_cdr(xa_sb_get(Hname, xa_cmod_xcmfuns(Mod))),
                    case (not (xa_list_len(Args) =:= al_nth(1, Frec))) of
                        true -> xa_fp_mark_escape(Hname, Tbl);
                        false -> case (Hname =:= Curfn) of
                            true -> Nflags = xa_o2_vlin_merge_self(Args, al_nth(2, Frec), al_nth(2, Ent), Shad, Lshad, Mod, nil),
                            xa_sb_put(Hname, [al_nth(0, Ent), 0, Nflags], Tbl);
                            false -> Nflags_1 = xa_o2_vlin_merge_ext(Args, al_nth(2, Ent), Shad, Mod, nil),
                            xa_sb_put(Hname, [1, 0, Nflags_1], Tbl)
                        end
                    end
            end
    end.

%% Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear vectors to
%% flat-vector FBIP callees.
xa_o2_vlin_scan_loop(Stk, Curfn, Mod, Tbl) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Tbl;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, Top),
            Shad = al_nth(1, Top),
            Lshad = al_nth(2, Top),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                case al_null(xa_sb_has_p(Nm, Shad)) of
                    true -> xa_o2_vlin_scan_loop(Rem, Curfn, Mod, xa_fp_mark_escape(Nm, Tbl));
                    false -> xa_o2_vlin_scan_loop(Rem, Curfn, Mod, Tbl)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_vlin_scan_loop(Rem, Curfn, Mod, Tbl);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_vlin_scan_loop(xa_pure_push_items(Expr, Shad, Lshad, Rem), Curfn, Mod, Tbl);
                        false ->
                            case Hd of
                                quote -> xa_o2_vlin_scan_loop(Rem, Curfn, Mod, Tbl);
                                'case' -> xa_o2_vlin_scan_loop(
                                    al_cons([al_car(Args), Shad, Lshad], xa_o2_rlin_push_case3(al_cdr(Args), Shad, Lshad, Rem)),
                                    Curfn,
                                    Mod,
                                    Tbl
                                );
                                'let' -> Bnds = al_car(Args),
                                S1 = xa_o2_rlin_push_rhss3(Bnds, Shad, Lshad, Rem),
                                Bnames = xa_cap_let_names(Bnds, nil),
                                Nshad = xa_sym_set_add_list(Bnames, Shad),
                                Nlshad = xa_sym_set_add_list(Bnames, Lshad),
                                xa_o2_vlin_scan_loop(xa_pure_push_items(al_cdr(Args), Nshad, Nlshad, S1), Curfn, Mod, Tbl);
                                'let*' -> Res = xa_o2_rlin_scan_letstar(al_car(Args), Shad, Lshad, Rem),
                                xa_o2_vlin_scan_loop(
                                    xa_pure_push_items(al_cdr(Args), al_nth(0, Res), al_nth(1, Res), al_nth(2, Res)),
                                    Curfn,
                                    Mod,
                                    Tbl
                                );
                                'mv-let' -> S1_1 = al_cons([al_nth(1, Args), Shad, Lshad], Rem),
                                Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                Nlshad_1 = xa_sym_set_add_list(al_car(Args), Lshad),
                                xa_o2_vlin_scan_loop(
                                    xa_pure_push_items(al_cdr(al_cdr(Args)), Nshad_1, Nlshad_1, S1_1),
                                    Curfn,
                                    Mod,
                                    Tbl
                                );
                                lambda -> Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                Nlshad_2 = xa_sym_set_add_list(al_car(Args), Lshad),
                                xa_o2_vlin_scan_loop(xa_pure_push_items(al_cdr(Args), Nshad_2, Nlshad_2, Rem), Curfn, Mod, Tbl);
                                'cond' -> xa_o2_vlin_scan_loop(xa_o2_rlin_push_cond3(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl);
                                _ -> Hn = al_str(Hd),
                                case ((al_len(Hn) > 0) andalso (al_at(Hn, 0) =:= 95)) of
                                    true ->
                                        case (Hn =:= "__xa_vec_lit") of
                                            true -> xa_o2_vlin_scan_loop(Rem, Curfn, Mod, Tbl);
                                            false -> case (Hn =:= "__xa_setq") of
                                                true -> xa_o2_vlin_scan_loop(al_cons([al_nth(1, Args), Shad, Lshad], Rem), Curfn, Mod, Tbl);
                                                false -> Tbl2 = case al_null(xa_sb_has_p(Hn, Shad)) of
                                                    true -> xa_o2_vlin_record_call(Hn, Args, Curfn, Shad, Lshad, Mod, Tbl);
                                                    false -> Tbl
                                                end,
                                                xa_o2_vlin_scan_loop(xa_pure_push_items(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl2)
                                            end
                                        end;
                                    false ->
                                        Tbl2_1 = case al_null(xa_sb_has_p(Hn, Shad)) of
                                            true -> xa_o2_vlin_record_call(Hn, Args, Curfn, Shad, Lshad, Mod, Tbl);
                                            false -> Tbl
                                        end,
                                        xa_o2_vlin_scan_loop(xa_pure_push_items(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl2_1)
                                end
                            end
                    end
                end
            end
    end.

%% Scans every function body in the module to validate callers of flat-vector FBIP candidates.
xa_o2_vlin_scan_defuns(Names, Mod, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false ->
            Fn = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fn, xa_cmod_xcmfuns(Mod))),
            Body = al_nth(3, Frec),
            case al_null(xa_o2_body_mentions_tbl_loop(Body, Tbl)) of
                true -> xa_o2_vlin_scan_defuns(al_cdr(Names), Mod, Tbl);
                false ->
                    Shad0 = xa_sym_set_add_list(al_nth(2, Frec), nil),
                    Stk0 = xa_pure_push_items(Body, Shad0, nil, nil),
                    Tbl2 = xa_o2_vlin_scan_loop(Stk0, Fn, Mod, Tbl),
                    xa_o2_vlin_scan_defuns(al_cdr(Names), Mod, Tbl2)
            end
    end.

%% Extracts the FBIP linear-spine (cons-list) ownership map from slot 0 of `lintbl`.
xa_lintbl_cons(Ltbl) ->
    case (is_list(Ltbl) andalso Ltbl =/= []) of
        true -> al_car(Ltbl);
        false -> nil
    end.

%% Extracts the FBIP flat-vector ownership map from slot 1 of `lintbl`.
xa_lintbl_vec(Ltbl) ->
    case ((is_list(Ltbl) andalso Ltbl =/= []) andalso al_pairp(al_cdr(Ltbl))) of
        true -> al_car(al_cdr(Ltbl));
        false -> nil
    end.

%% Extracts the FBIP HAMT map ownership map from slot 2 of `lintbl`.
xa_lintbl_map(Ltbl) ->
    case ((is_list(Ltbl) andalso Ltbl =/= []) andalso
        al_pairp(al_cdr(Ltbl)) andalso
        al_pairp(al_cdr(al_cdr(Ltbl)))) of
        true -> al_car(al_cdr(al_cdr(Ltbl)));
        false -> nil
    end.

%% Extracts the FBIP in-place `reverse` ownership map (`rlin`) from slot 3 of `lintbl`.
xa_lintbl_rev(Ltbl) ->
    case ((is_list(Ltbl) andalso Ltbl =/= []) andalso
        al_pairp(al_cdr(Ltbl)) andalso
        al_pairp(al_cdr(al_cdr(Ltbl))) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(Ltbl))))) of
        true -> al_car(al_cdr(al_cdr(al_cdr(Ltbl))));
        false -> nil
    end.

%% Extracts the non-allocating function set (`noalloc`) from slot 4 of `lintbl`.
xa_lintbl_noalloc(Ltbl) ->
    case ((is_list(Ltbl) andalso Ltbl =/= []) andalso
        al_pairp(al_cdr(Ltbl)) andalso
        al_pairp(al_cdr(al_cdr(Ltbl))) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(Ltbl)))) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(Ltbl)))))) of
        true -> al_car(al_cdr(al_cdr(al_cdr(al_cdr(Ltbl)))));
        false -> nil
    end.

%% Extracts the total/trap-free pure function set (`totaltbl`) from slot 5 of `lintbl`.
xa_lintbl_total(Lt) ->
    xa_nth_safe(5, Lt).

%% Extracts the inter-procedural bounds-check-elimination table (`bcetbl`) from slot 6 of `lintbl`.
xa_lintbl_bce(Lt) ->
    xa_nth_safe(6, Lt).

%% Verifies an external call-site argument allocates a fresh empty map (`make-map` or `map`).
xa_o2_fresh_map_p(Expr, Shad, Mod) ->
    Uexpr = case ((is_list(Expr) andalso Expr =/= []) andalso
        is_atom(al_car(Expr)) andalso
        (al_str(al_car(Expr)) =:= "__xa_uniq") andalso
        al_pairp(al_cdr(al_cdr(Expr)))) of
        true -> al_nth(2, Expr);
        false -> Expr
    end,
    case (al_null((is_list(Uexpr) andalso Uexpr =/= [])) orelse
        al_null(is_atom(al_car(Uexpr))) orelse
        (not al_null(al_cdr(Uexpr)))) of
        true -> nil;
        false ->
            Hn = al_str(al_car(Uexpr)),
            Funs = xa_cmod_xcmfuns(Mod),
            case ((not al_null(xa_sb_has_p(Hn, Shad))) orelse (not al_null(xa_sb_get(Hn, Funs)))) of
                true -> nil;
                false -> ((Hn =:= "make-map") orelse (Hn =:= "map"))
            end
    end.

%% Pushes a sequence onto the FBIP HAMT map linearity stack, forwarding `tail` only to the final expression.
xa_o2_mlin_push_seq(Xs, Tail, Active, Shad, Canread, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_cons([al_car(Xs), Tail, Active, Shad, Canread], Stk);
            false -> xa_o2_mlin_push_seq(
                al_cdr(Xs),
                Tail,
                Active,
                Shad,
                Canread,
                al_cons([al_car(Xs), nil, Active, Shad, Canread], Stk)
            )
        end
    end.

%% Pushes non-tail expressions onto the FBIP HAMT map linearity stack.
xa_o2_mlin_push_nontail(Xs, Active, Shad, Canread, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false ->
            xa_o2_mlin_push_nontail(
                al_cdr(Xs),
                Active,
                Shad,
                Canread,
                al_cons([al_car(Xs), nil, Active, Shad, Canread], Stk)
            )
    end.

%% Allows returning the active HAMT map at most once inside a tail `(values ...)` form without aliasing.
xa_o2_mlin_push_values(Args, Active, Shad, Stk, Seen) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Stk;
        false ->
            A = al_car(Args),
            case ((Seen =:= nil orelse Seen =:= []) andalso al_truthy(xa_o2_is_var_p(A, Active))) of
                true ->
                    xa_o2_mlin_push_values(
                        al_cdr(Args),
                        Active,
                        Shad,
                        al_cons([A, true, Active, Shad, true], Stk),
                        true
                    );
                false -> xa_o2_mlin_push_values(al_cdr(Args), Active, Shad, al_cons([A, nil, Active, Shad, true], Stk), Seen)
            end
    end.

%% Pushes non-linear self-TCO arguments with `canread=nil` so the map cannot be read or leaked in sibling args.
xa_o2_mlin_push_other_args(Args, Idx, K, Active, Shad, Stk) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Stk;
        false -> case (Idx =:= K) of
            true -> xa_o2_mlin_push_other_args(al_cdr(Args), (Idx + 1), K, Active, Shad, Stk);
            false -> xa_o2_mlin_push_other_args(
                al_cdr(Args),
                (Idx + 1),
                K,
                Active,
                Shad,
                al_cons([al_car(Args), nil, Active, Shad, nil], Stk)
            )
        end
    end.

%% Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP HAMT map linearity stack.
xa_o2_mlin_push_cond(Cls, Tail, Active, Shad, Canread, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    S1 = case al_pairp(al_cdr(Cl)) of
                        true -> xa_o2_mlin_push_seq(al_cdr(Cl), Tail, Active, Shad, Canread, Stk);
                        false -> Stk
                    end,
                    xa_o2_mlin_push_cond(
                        al_cdr(Cls),
                        Tail,
                        Active,
                        Shad,
                        Canread,
                        al_cons([al_car(Cl), nil, Active, Shad, Canread], S1)
                    )
            end
    end.

%% Validates and pushes `case` clause bodies onto the FBIP HAMT map linearity stack.
xa_o2_mlin_push_case(Cls, Tail, Active, Shad, Canread, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    xa_o2_mlin_push_case(
                        al_cdr(Cls),
                        Tail,
                        Active,
                        Shad,
                        Canread,
                        xa_o2_mlin_push_seq(al_cdr(Cl), Tail, Active, Shad, Canread, Stk)
                    )
            end
    end.

%% Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP HAMT map parameter.
xa_o2_mlin_letstar_step(Bnds, Lbody, Tail, Active, Shad, Canread, Rem) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(true, xa_o2_mlin_push_seq(Lbody, Tail, Active, Shad, Canread, Rem));
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                al_null(is_atom(al_car(B0))) orelse
                al_null(al_pairp(al_cdr(B0)))) of
                true -> nil;
                false ->
                    V0 = al_str(al_car(B0)),
                    Nact = case (al_truthy(Active) andalso (V0 =:= Active)) of
                        true -> nil;
                        false -> Active
                    end,
                    Nshad = xa_avl_put(V0, true, Shad),
                    xa_o2_mlin_letstar_step(
                        al_cdr(Bnds),
                        Lbody,
                        Tail,
                        Nact,
                        Nshad,
                        Canread,
                        al_cons([al_nth(1, B0), nil, Active, Shad, Canread], Rem)
                    )
            end
    end.

%% Whitelist of non-escaping map reads (`map-len`, `len`, `map-get`, `get`, `map-has`, `has`) allowed when
%% `canread` is true.
xa_o2_mlin_safe_read_push(Hn, Args, Active, Shad, Funs, Canread, Rem) ->
    case ((Canread =:= nil orelse Canread =:= []) orelse
        (not al_null(xa_sb_has_p(Hn, Shad))) orelse
        (not al_null(xa_sb_get(Hn, Funs)))) of
        true -> nil;
        false ->
            Argc = xa_list_len(Args),
            case (Argc =:= 1) of
                true -> case (((Hn =:= "map-len") orelse (Hn =:= "len")) andalso
                    al_truthy(xa_o2_is_var_p(al_car(Args), Active))) of
                    true -> al_cons(true, Rem);
                    false -> nil
                end;
                false -> case ((Argc =:= 2) andalso
                    ((Hn =:= "map-get") orelse (Hn =:= "get") orelse (Hn =:= "map-has") orelse (Hn =:= "has")) andalso
                    al_truthy(xa_o2_is_var_p(al_car(Args), Active))) of
                    true -> [true | al_cons([al_nth(1, Args), nil, Active, Shad, nil], Rem)];
                    false -> nil
                end
            end
    end.

%% Explicit-stack walk of a self-call argument of an `-O2` linear candidate `active` over `(expr . shad)` items:
%% accepts the parameter itself, an update chain on it (`mode` `'m`: `put`/`map-put` target slot 0; `'r`: the `cons`
%% tail) and joins of those (`if`, catch-all `cond`/`case`, `let`/`let*`, `progn`, diverging arms). Returns
%% `(kind . checks)`, kind 1 when some arm updates and 0 when every arm passes the parameter through, `checks` every
%% other subexpression (tests, keys, values, binder right-hand sides, diverging arms) the caller's linearity scan
%% proves never mentions `active`; nil when the argument has any other shape.
xa_o2_join_arg_walk(Stk, Mode, Active, Funs, Upd, Checks) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true ->
            al_cons(case al_truthy(Upd) of
    true -> 1;
    false -> 0
end, Checks);
        false ->
            E = al_car(al_car(Stk)),
            Sh = al_cdr(al_car(Stk)),
            case is_atom(E) of
                true -> case al_truthy(xa_o2_is_var_p(E, Active)) of
                    true -> xa_o2_join_arg_walk(al_cdr(Stk), Mode, Active, Funs, Upd, Checks);
                    false -> nil
                end;
                false -> case (not ((is_list(E) andalso E =/= []) andalso
                    is_atom(al_car(E)) andalso
                    (not al_null(al_car(E))) andalso
                    al_truthy(xa_asm_proper_list_p(E)))) of
                    true -> nil;
                    false -> R = xa_o2_join_form_step(al_str(al_car(E)), al_cdr(E), Sh, Mode, Active, Funs),
                    case (R =:= nil orelse R =:= []) of
                        true -> nil;
                        false ->
                            xa_o2_join_arg_walk(
                                xa_append_fast(al_car(R), al_cdr(Stk)),
                                Mode,
                                Active,
                                Funs,
                                case Upd of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(1, R) end,
                                xa_append_fast(al_nth(2, R), Checks)
                            )
                    end
                end
            end
    end.

%% One xa-o2-join-arg-walk step for the form `(hn . args)`: `(arms upd-p checks)`, or nil for a shape it rejects (a
%% two-armed `if` or a `cond`/`case` without a catch-all falls through to nil, which is no linear value). `funs` is the
%% module function table, or `'none` when unknown, in which case a shadowable `error` never counts as diverging.
xa_o2_join_form_step(Hn, Args, Sh, Mode, Active, Funs) ->
    Argc = xa_list_len(Args),
    case (Hn =:= "if") of
        true -> case (Argc =:= 3) of
            true -> [[al_cons(al_nth(1, Args), Sh), al_cons(al_nth(2, Args), Sh)], nil, [al_car(Args)]];
            false -> nil
        end;
        false -> case (Hn =:= "progn") of
            true -> case (Argc > 0) of
                true -> [[al_cons(xa_air_l_last_car(Args), Sh)], nil, xa_o2_join_butlast(Args, nil)];
                false -> nil
            end;
            false -> case (Hn =:= "cond") of
                true -> xa_o2_join_cond(Args, Sh, Funs, nil, nil);
                false -> case (Hn =:= "case") of
                    true -> case (Argc > 1) of
                        true -> xa_o2_join_case(al_cdr(Args), Sh, nil, [al_car(Args)]);
                        false -> nil
                    end;
                    false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                        true -> xa_o2_join_let(Args, Sh, Active);
                        false -> case ((Hn =:= "return-val") orelse (Hn =:= "__xa_b_error")) of
                            true -> [nil, nil, Args];
                            false -> case (al_truthy(xa_sb_has_p(Hn, Sh)) orelse
                                (Funs =:= none) orelse
                                (not al_null(xa_sb_get(Hn, Funs)))) of
                                true -> case ((Mode =:= r) andalso (Hn =:= "cons") andalso (Argc =:= 2) andalso al_null(xa_sb_has_p(Hn, Sh))) of
                                    true -> [[al_cons(al_nth(1, Args), Sh)], true, [al_car(Args)]];
                                    false -> nil
                                end;
                                false -> case ((Hn =:= "error") orelse (Hn =:= "__xa_contract_fail")) of
                                    true -> [nil, nil, Args];
                                    false -> case ((Mode =:= m) andalso (Argc =:= 3) andalso ((Hn =:= "put") orelse (Hn =:= "map-put"))) of
                                        true -> [[al_cons(al_car(Args), Sh)], true, al_cdr(Args)];
                                        false -> case ((Mode =:= r) andalso (Argc =:= 2) andalso (Hn =:= "cons")) of
                                            true -> [[al_cons(al_nth(1, Args), Sh)], true, [al_car(Args)]];
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% `cond` step: every clause needs a body and the last test must be a catch-all, else nil. Returns the last body forms
%% as arms and the tests plus the other body forms as checks.
xa_o2_join_cond(Cls, Sh, Funs, Arms, Checks) ->
    case (not ((is_list(Cls) andalso Cls =/= []) andalso
        al_pairp(al_car(Cls)) andalso
        al_truthy(xa_asm_proper_list_p(al_car(Cls))) andalso
        al_pairp(al_cdr(al_car(Cls))))) of
        true -> nil;
        false -> case al_pairp(al_cdr(Cls)) of
            true -> xa_o2_join_cond(
                al_cdr(Cls),
                Sh,
                Funs,
                al_cons(al_cons(xa_air_l_last_car(al_cdr(al_car(Cls))), Sh), Arms),
                al_cons(al_car(al_car(Cls)), xa_o2_join_butlast(al_cdr(al_car(Cls)), Checks))
            );
            false -> case al_truthy(xa_typ_cond_catch_all_p(
                al_car(al_car(Cls)),
                Sh,
                case (Funs =:= none) of
                    true -> nil;
                    false -> Funs
                end
            )) of
                true -> [
                    al_cons(al_cons(xa_air_l_last_car(al_cdr(al_car(Cls))), Sh), Arms),
                    nil,
                    xa_o2_join_butlast(al_cdr(al_car(Cls)), Checks)
                ];
                false -> nil
            end
        end
    end.

%% `case` step: every clause needs a body and the last head must be a `t`/`else` default, else nil. Clause keys are
%% data, so only the key expression (already in `checks`) and the non-final body forms are checks.
xa_o2_join_case(Cls, Sh, Arms, Checks) ->
    case (not ((is_list(Cls) andalso Cls =/= []) andalso
        al_pairp(al_car(Cls)) andalso
        al_truthy(xa_asm_proper_list_p(al_car(Cls))) andalso
        al_pairp(al_cdr(al_car(Cls))))) of
        true -> nil;
        false -> case al_pairp(al_cdr(Cls)) of
            true -> xa_o2_join_case(
                al_cdr(Cls),
                Sh,
                al_cons(al_cons(xa_air_l_last_car(al_cdr(al_car(Cls))), Sh), Arms),
                xa_o2_join_butlast(al_cdr(al_car(Cls)), Checks)
            );
            false -> case al_truthy(xa_case_is_def_head_p(al_car(al_car(Cls)))) of
                true -> [
                    al_cons(al_cons(xa_air_l_last_car(al_cdr(al_car(Cls))), Sh), Arms),
                    nil,
                    xa_o2_join_butlast(al_cdr(al_car(Cls)), Checks)
                ];
                false -> nil
            end
        end
    end.

%% `let`/`let*` step: the body's last form is the arm (its binders shadow operator names), the right-hand sides and
%% the other body forms are checks; nil for a malformed binding or one that rebinds `active`.
xa_o2_join_let(Args, Sh, Active) ->
    case ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_truthy(xa_asm_proper_list_p(al_car(Args))) andalso
        al_truthy(xa_o2_join_bnds_ok_p(al_car(Args), Active))) of
        true ->
            Nsh = xa_sym_set_add_list(xa_cap_let_names(al_car(Args), nil), Sh),
            [
                [al_cons(xa_air_l_last_car(al_cdr(Args)), Nsh)],
                nil,
                xa_o2_collect_rhss(al_car(Args), xa_o2_join_butlast(al_cdr(Args), nil))
            ];
        false -> nil
    end.

%% True when every binding of a walked `let` is `(name rhs)` with a symbol name other than `active`.
xa_o2_join_bnds_ok_p(Bnds, Active) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> true;
        false -> case (al_pairp(al_car(Bnds)) andalso
            is_atom(al_car(al_car(Bnds))) andalso
            (not al_null(al_car(al_car(Bnds)))) andalso
            al_pairp(al_cdr(al_car(Bnds))) andalso
            al_null(al_cdr(al_cdr(al_car(Bnds)))) andalso
            (not al_truthy(xa_o2_is_var_p(al_car(al_car(Bnds)), Active)))) of
            true -> xa_o2_join_bnds_ok_p(al_cdr(Bnds), Active);
            false -> nil
        end
    end.

%% Every element but the last of a non-empty proper list, prepended in reverse onto `acc`.
xa_o2_join_butlast(Xs, Acc) ->
    case al_pairp(al_cdr(Xs)) of
        true -> xa_o2_join_butlast(al_cdr(Xs), al_cons(al_car(Xs), Acc));
        false -> Acc
    end.

%% Recognizes a pass-through (`0`) or in-place updating (`1`: a `map-put`/`put` chain) self-TCO argument for HAMT map
%% FBIP, also through joins (xa-o2-join-arg-walk): `(kind . checks)`, `checks` being the expressions that may not
%% mention the map, or nil.
xa_o2_mlin_self_arg_k(Ak, Active, Shad, Funs) ->
    xa_o2_join_arg_walk([al_cons(Ak, Shad)], m, Active, Funs, nil, nil).

%% Explicit-stack FBIP HAMT map linearity checker proving a map parameter never aliases and has an in-place
%% `map-put` self-TCO.
xa_o2_mlin_loop(Stk, Fname, Arity, K, Funs, HasReuse) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> HasReuse;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Tail = al_nth(1, It),
            Active = al_nth(2, It),
            Shad = al_nth(3, It),
            Canread = al_nth(4, It),
            case is_atom(Expr) of
                true -> case (al_truthy(Active) andalso (al_str(Expr) =:= Active)) of
                    true ->
                        case (al_truthy(Tail) andalso al_truthy(Canread)) of
                            true -> xa_o2_mlin_loop(Rem, Fname, Arity, K, Funs, HasReuse);
                            false -> nil
                        end;
                    false -> xa_o2_mlin_loop(Rem, Fname, Arity, K, Funs, HasReuse)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_mlin_loop(Rem, Fname, Arity, K, Funs, HasReuse);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true ->
                            xa_o2_mlin_loop(
                                xa_o2_mlin_push_nontail(Expr, Active, Shad, Canread, Rem),
                                Fname,
                                Arity,
                                K,
                                Funs,
                                HasReuse
                            );
                        false ->
                            Hn = al_str(Hd),
                            case (al_truthy(Active) andalso (Hn =:= Active)) of
                                true -> nil;
                                false -> case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                    true -> xa_o2_mlin_loop(Rem, Fname, Arity, K, Funs, HasReuse);
                                    false -> case (Hn =:= "with-arena") of
                                        true -> case (al_truthy(Active) andalso al_truthy(xa_exprs_use_var_p(Args, Active))) of
                                            true -> nil;
                                            false ->
                                                xa_o2_mlin_loop(
                                                    xa_o2_mlin_push_nontail(Args, nil, Shad, Canread, Rem),
                                                    Fname,
                                                    Arity,
                                                    K,
                                                    Funs,
                                                    HasReuse
                                                )
                                        end;
                                        false -> case (Hn =:= "__xa_uniq") of
                                            true -> xa_o2_mlin_loop(
                                                case al_pairp(al_cdr(Args)) of
                                                    true -> al_cons([al_nth(1, Args), Tail, Active, Shad, Canread], Rem);
                                                    false -> Rem
                                                end,
                                                Fname,
                                                Arity,
                                                K,
                                                Funs,
                                                HasReuse
                                            );
                                            false -> case (Hn =:= "if") of
                                                true -> Argc = xa_list_len(Args),
                                                case (Argc =:= 2) of
                                                    true -> S1 = al_cons([al_nth(1, Args), Tail, Active, Shad, Canread], Rem),
                                                    xa_o2_mlin_loop(
                                                        al_cons([al_car(Args), nil, Active, Shad, Canread], S1),
                                                        Fname,
                                                        Arity,
                                                        K,
                                                        Funs,
                                                        HasReuse
                                                    );
                                                    false -> case (Argc =:= 3) of
                                                        true -> S1_1 = al_cons([al_nth(2, Args), Tail, Active, Shad, Canread], Rem),
                                                        S2 = al_cons([al_nth(1, Args), Tail, Active, Shad, Canread], S1_1),
                                                        xa_o2_mlin_loop(
                                                            al_cons([al_car(Args), nil, Active, Shad, Canread], S2),
                                                            Fname,
                                                            Arity,
                                                            K,
                                                            Funs,
                                                            HasReuse
                                                        );
                                                        false -> xa_o2_mlin_loop(
                                                            xa_o2_mlin_push_nontail(Args, Active, Shad, Canread, Rem),
                                                            Fname,
                                                            Arity,
                                                            K,
                                                            Funs,
                                                            HasReuse
                                                        )
                                                    end
                                                end;
                                                false -> case ((Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "progn")) of
                                                    true -> xa_o2_mlin_loop(
                                                        xa_o2_mlin_push_seq(Args, Tail, Active, Shad, Canread, Rem),
                                                        Fname,
                                                        Arity,
                                                        K,
                                                        Funs,
                                                        HasReuse
                                                    );
                                                    false -> case (Hn =:= "values") of
                                                        true -> case (al_truthy(Tail) andalso al_truthy(Active) andalso al_truthy(Canread)) of
                                                            true ->
                                                                xa_o2_mlin_loop(
                                                                    xa_o2_mlin_push_values(Args, Active, Shad, Rem, nil),
                                                                    Fname,
                                                                    Arity,
                                                                    K,
                                                                    Funs,
                                                                    HasReuse
                                                                );
                                                            false ->
                                                                xa_o2_mlin_loop(
                                                                    xa_o2_mlin_push_nontail(Args, Active, Shad, Canread, Rem),
                                                                    Fname,
                                                                    Arity,
                                                                    K,
                                                                    Funs,
                                                                    HasReuse
                                                                )
                                                        end;
                                                        false -> case (Hn =:= "cond") of
                                                            true -> Cr = xa_o2_mlin_push_cond(Args, Tail, Active, Shad, Canread, Rem),
                                                            case (Cr =:= nil orelse Cr =:= []) of
                                                                true -> nil;
                                                                false -> xa_o2_mlin_loop(al_cdr(Cr), Fname, Arity, K, Funs, HasReuse)
                                                            end;
                                                            false -> case (Hn =:= "case") of
                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                    true -> nil;
                                                                    false ->
                                                                        Cr_1 = xa_o2_mlin_push_case(
                                                                            al_cdr(Args),
                                                                            Tail,
                                                                            Active,
                                                                            Shad,
                                                                            Canread,
                                                                            al_cons([al_car(Args), nil, Active, Shad, Canread], Rem)
                                                                        ),
                                                                        case (Cr_1 =:= nil orelse Cr_1 =:= []) of
                                                                            true -> nil;
                                                                            false -> xa_o2_mlin_loop(al_cdr(Cr_1), Fname, Arity, K, Funs, HasReuse)
                                                                        end
                                                                end;
                                                                false -> case (Hn =:= "let") of
                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                        al_null(al_pairp(al_cdr(Args))) orelse
                                                                        al_null(xa_o2_vlin_let_bnds_ok_p(al_car(Args)))) of
                                                                        true -> nil;
                                                                        false ->
                                                                            Bnds = al_car(Args),
                                                                            Nact = case (al_truthy(Active) andalso al_truthy(xa_euv_bnds_has_p(Bnds, Active))) of
                                                                                true -> nil;
                                                                                false -> Active
                                                                            end,
                                                                            Nshad = xa_sym_set_add_list(xa_let_bind_names(Bnds, nil), Shad),
                                                                            S1_2 = xa_o2_mlin_push_seq(al_cdr(Args), Tail, Nact, Nshad, Canread, Rem),
                                                                            xa_o2_mlin_loop(
                                                                                xa_o2_mlin_push_nontail(xa_o2_collect_rhss(Bnds, nil), Active, Shad, Canread, S1_2),
                                                                                Fname,
                                                                                Arity,
                                                                                K,
                                                                                Funs,
                                                                                HasReuse
                                                                            )
                                                                    end;
                                                                    false -> case (Hn =:= "let*") of
                                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                            true -> nil;
                                                                            false ->
                                                                                Lr = xa_o2_mlin_letstar_step(al_car(Args), al_cdr(Args), Tail, Active, Shad, Canread, Rem),
                                                                                case (Lr =:= nil orelse Lr =:= []) of
                                                                                    true -> nil;
                                                                                    false -> xa_o2_mlin_loop(al_cdr(Lr), Fname, Arity, K, Funs, HasReuse)
                                                                                end
                                                                        end;
                                                                        false -> case (Hn =:= "mv-let") of
                                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                al_null(al_pairp(al_cdr(Args))) orelse
                                                                                al_null(al_pairp(al_cdr(al_cdr(Args))))) of
                                                                                true -> nil;
                                                                                false ->
                                                                                    Nact_1 = case (al_truthy(Active) andalso al_truthy(xa_euv_sym_in_list_p(al_car(Args), Active))) of
                                                                                        true -> nil;
                                                                                        false -> Active
                                                                                    end,
                                                                                    Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                                                    S1_3 = xa_o2_mlin_push_seq(al_cdr(al_cdr(Args)), Tail, Nact_1, Nshad_1, Canread, Rem),
                                                                                    xa_o2_mlin_loop(
                                                                                        al_cons([al_nth(1, Args), nil, Active, Shad, Canread], S1_3),
                                                                                        Fname,
                                                                                        Arity,
                                                                                        K,
                                                                                        Funs,
                                                                                        HasReuse
                                                                                    )
                                                                            end;
                                                                            false -> case (Hn =:= "lambda") of
                                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                    (al_truthy(Active) andalso
                                                                                        (not al_truthy(xa_euv_sym_in_list_p(al_car(Args), Active))) andalso
                                                                                        al_truthy(xa_exprs_use_var_p(al_cdr(Args), Active)))) of
                                                                                    true -> nil;
                                                                                    false ->
                                                                                        Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                                                                        xa_o2_mlin_loop(
                                                                                            xa_o2_mlin_push_nontail(al_cdr(Args), nil, Nshad_2, Canread, Rem),
                                                                                            Fname,
                                                                                            Arity,
                                                                                            K,
                                                                                            Funs,
                                                                                            HasReuse
                                                                                        )
                                                                                end;
                                                                                false -> case (Hn =:= "__xa_setq") of
                                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                        al_null(is_atom(al_car(Args))) orelse
                                                                                        al_null(al_pairp(al_cdr(Args)))) of
                                                                                        true -> nil;
                                                                                        false -> case (al_truthy(Active) andalso (al_str(al_car(Args)) =:= Active)) of
                                                                                            true -> nil;
                                                                                            false -> xa_o2_mlin_loop(
                                                                                                al_cons([al_nth(1, Args), nil, Active, Shad, Canread], Rem),
                                                                                                Fname,
                                                                                                Arity,
                                                                                                K,
                                                                                                Funs,
                                                                                                HasReuse
                                                                                            )
                                                                                        end
                                                                                    end;
                                                                                    false -> Sr = case al_truthy(Active) of
                                                                                        true -> xa_o2_mlin_safe_read_push(Hn, Args, Active, Shad, Funs, Canread, Rem);
                                                                                        false -> nil
                                                                                    end,
                                                                                    case al_null((Sr =:= nil orelse Sr =:= [])) of
                                                                                        true -> xa_o2_mlin_loop(al_cdr(Sr), Fname, Arity, K, Funs, HasReuse);
                                                                                        false -> case ((Hn =:= Fname) andalso al_null(xa_sb_has_p(Hn, Shad))) of
                                                                                            true -> case ((Tail =:= nil orelse Tail =:= []) orelse
                                                                                                (Active =:= nil orelse Active =:= []) orelse
                                                                                                (Canread =:= nil orelse Canread =:= []) orelse
                                                                                                (not (xa_list_len(Args) =:= Arity))) of
                                                                                                true -> nil;
                                                                                                false ->
                                                                                                    Akres = xa_o2_mlin_self_arg_k(al_nth(K, Args), Active, Shad, Funs),
                                                                                                    case (Akres =:= nil orelse Akres =:= []) of
                                                                                                        true -> nil;
                                                                                                        false ->
                                                                                                            Kind = al_car(Akres),
                                                                                                            Nreuse = case (Kind =:= 1) of
                                                                                                                true -> true;
                                                                                                                false -> HasReuse
                                                                                                            end,
                                                                                                            S1_4 = xa_o2_mlin_push_other_args(Args, 0, K, Active, Shad, Rem),
                                                                                                            S2_1 = xa_o2_mlin_push_nontail(al_cdr(Akres), Active, Shad, nil, S1_4),
                                                                                                            xa_o2_mlin_loop(S2_1, Fname, Arity, K, Funs, Nreuse)
                                                                                                    end
                                                                                            end;
                                                                                            false -> xa_o2_mlin_loop(
                                                                                                xa_o2_mlin_push_nontail(Args, Active, Shad, Canread, Rem),
                                                                                                Fname,
                                                                                                Arity,
                                                                                                K,
                                                                                                Funs,
                                                                                                HasReuse
                                                                                            )
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% Verifies whether parameter `k` of a function satisfies FBIP HAMT map linear ownership across its body.
xa_o2_check_mlin_body(Fname, Arity, K, Pname, Params, Body, Funs) ->
    Shad0 = xa_sym_set_add_list(Params, nil),
    xa_o2_mlin_loop(
        xa_o2_mlin_push_seq(Body, true, Pname, Shad0, true, nil),
        Fname,
        Arity,
        K,
        Funs,
        nil
    ).

%% Computes initial per-parameter FBIP HAMT map candidate flags for unmutated, uncaptured parameters.
xa_o2_mlin_init_flags(Fname, Arity, Params, Idx, Allparams, Body, Mset, Cset, Has1, Funs, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true ->
            case al_truthy(Has1) of
                true -> al_cons(true, lists:reverse(Acc));
                false -> nil
            end;
        false ->
            Pn = al_str(al_car(Params)),
            Ok = case al_null(xa_sb_has_p(Pn, Mset)) of
                true ->
                    case al_null(xa_sb_has_p(Pn, Cset)) of
                        true ->
                            xa_o2_check_mlin_body(Fname, Arity, Idx, Pn, Allparams, Body, Funs);
                        false -> nil
                    end;
                false -> nil
            end,
            Flg = case al_truthy(Ok) of
                true -> 1;
                false -> 0
            end,
            Nh = case al_truthy(Ok) of
                true -> true;
                false -> Has1
            end,
            xa_o2_mlin_init_flags(
                Fname,
                Arity,
                al_cdr(Params),
                (Idx + 1),
                Allparams,
                Body,
                Mset,
                Cset,
                Nh,
                Funs,
                al_cons(Flg, Acc)
            )
    end.

%% Intersects an external call site's fresh-map proofs against a callee's HAMT map FBIP parameter flags.
xa_o2_mlin_merge_ext(Args, Flags, Shad, Mod, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            case (Flg =:= 0) of
                true -> xa_o2_mlin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(0, Acc));
                false -> case al_truthy(xa_o2_fresh_map_p(al_car(Args), Shad, Mod)) of
                    true -> xa_o2_mlin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(1, Acc));
                    false -> xa_o2_mlin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(0, Acc))
                end
            end
    end.

%% Intersects self-call arguments against HAMT map FBIP flags, accepting fresh maps or unshadowed
%% parameter pass-through/`map-put`/`put` updates.
xa_o2_mlin_merge_self(Args, Params, Flags, Shad, Lshad, Mod, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            A0 = al_car(Args),
            Pn = al_str(al_car(Params)),
            case (Flg =:= 0) of
                true -> xa_o2_mlin_merge_self(
                    al_cdr(Args),
                    al_cdr(Params),
                    al_cdr(Flags),
                    Shad,
                    Lshad,
                    Mod,
                    al_cons(0, Acc)
                );
                false -> case (al_truthy(xa_o2_fresh_map_p(A0, Shad, Mod)) orelse
                    (al_null(xa_sb_has_p(Pn, Lshad)) andalso
                        (not al_null(xa_o2_mlin_self_arg_k(A0, Pn, Shad, xa_cmod_xcmfuns(Mod)))))) of
                    true -> xa_o2_mlin_merge_self(
                        al_cdr(Args),
                        al_cdr(Params),
                        al_cdr(Flags),
                        Shad,
                        Lshad,
                        Mod,
                        al_cons(1, Acc)
                    );
                    false -> xa_o2_mlin_merge_self(
                        al_cdr(Args),
                        al_cdr(Params),
                        al_cdr(Flags),
                        Shad,
                        Lshad,
                        Mod,
                        al_cons(0, Acc)
                    )
                end
            end
    end.

%% Records a direct call site against the HAMT map FBIP table, marking escape on arity mismatch and
%% validating both external and self-calls.
xa_o2_mlin_record_call(Hname, Args, Curfn, Shad, Lshad, Mod, Tbl) ->
    Hit = xa_sb_get(Hname, Tbl),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> Tbl;
        false ->
            Ent = al_cdr(Hit),
            case (al_nth(1, Ent) =:= 1) of
                true -> Tbl;
                false ->
                    Frec = al_cdr(xa_sb_get(Hname, xa_cmod_xcmfuns(Mod))),
                    case (not (xa_list_len(Args) =:= al_nth(1, Frec))) of
                        true -> xa_fp_mark_escape(Hname, Tbl);
                        false -> case (Hname =:= Curfn) of
                            true -> Nflags = xa_o2_mlin_merge_self(Args, al_nth(2, Frec), al_nth(2, Ent), Shad, Lshad, Mod, nil),
                            xa_sb_put(Hname, [al_nth(0, Ent), 0, Nflags], Tbl);
                            false -> Nflags_1 = xa_o2_mlin_merge_ext(Args, al_nth(2, Ent), Shad, Mod, nil),
                            xa_sb_put(Hname, [1, 0, Nflags_1], Tbl)
                        end
                    end
            end
    end.

%% Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear maps to HAMT map FBIP callees.
xa_o2_mlin_scan_loop(Stk, Curfn, Mod, Tbl) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Tbl;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, Top),
            Shad = al_nth(1, Top),
            Lshad = al_nth(2, Top),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                case al_null(xa_sb_has_p(Nm, Shad)) of
                    true -> xa_o2_mlin_scan_loop(Rem, Curfn, Mod, xa_fp_mark_escape(Nm, Tbl));
                    false -> xa_o2_mlin_scan_loop(Rem, Curfn, Mod, Tbl)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_mlin_scan_loop(Rem, Curfn, Mod, Tbl);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_mlin_scan_loop(xa_pure_push_items(Expr, Shad, Lshad, Rem), Curfn, Mod, Tbl);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_mlin_scan_loop(Rem, Curfn, Mod, Tbl);
                                false -> case (Hn =:= "case") of
                                    true -> xa_o2_mlin_scan_loop(
                                        al_cons([al_car(Args), Shad, Lshad], xa_o2_rlin_push_case3(al_cdr(Args), Shad, Lshad, Rem)),
                                        Curfn,
                                        Mod,
                                        Tbl
                                    );
                                    false -> case (Hn =:= "let") of
                                        true -> Bnds = al_car(Args),
                                        S1 = xa_o2_rlin_push_rhss3(Bnds, Shad, Lshad, Rem),
                                        Bnames = xa_cap_let_names(Bnds, nil),
                                        Nshad = xa_sym_set_add_list(Bnames, Shad),
                                        Nlshad = xa_sym_set_add_list(Bnames, Lshad),
                                        xa_o2_mlin_scan_loop(xa_pure_push_items(al_cdr(Args), Nshad, Nlshad, S1), Curfn, Mod, Tbl);
                                        false -> case (Hn =:= "let*") of
                                            true -> Res = xa_o2_rlin_scan_letstar(al_car(Args), Shad, Lshad, Rem),
                                            xa_o2_mlin_scan_loop(
                                                xa_pure_push_items(al_cdr(Args), al_nth(0, Res), al_nth(1, Res), al_nth(2, Res)),
                                                Curfn,
                                                Mod,
                                                Tbl
                                            );
                                            false -> case (Hn =:= "mv-let") of
                                                true -> S1_1 = al_cons([al_nth(1, Args), Shad, Lshad], Rem),
                                                Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                Nlshad_1 = xa_sym_set_add_list(al_car(Args), Lshad),
                                                xa_o2_mlin_scan_loop(
                                                    xa_pure_push_items(al_cdr(al_cdr(Args)), Nshad_1, Nlshad_1, S1_1),
                                                    Curfn,
                                                    Mod,
                                                    Tbl
                                                );
                                                false -> case (Hn =:= "lambda") of
                                                    true -> Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                                    Nlshad_2 = xa_sym_set_add_list(al_car(Args), Lshad),
                                                    xa_o2_mlin_scan_loop(xa_pure_push_items(al_cdr(Args), Nshad_2, Nlshad_2, Rem), Curfn, Mod, Tbl);
                                                    false -> case (Hn =:= "cond") of
                                                        true -> xa_o2_mlin_scan_loop(xa_o2_rlin_push_cond3(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl);
                                                        false -> case (Hn =:= "__xa_setq") of
                                                            true -> xa_o2_mlin_scan_loop(al_cons([al_nth(1, Args), Shad, Lshad], Rem), Curfn, Mod, Tbl);
                                                            false -> Tbl2 = case al_null(xa_sb_has_p(Hn, Shad)) of
                                                                true -> xa_o2_mlin_record_call(Hn, Args, Curfn, Shad, Lshad, Mod, Tbl);
                                                                false -> Tbl
                                                            end,
                                                            xa_o2_mlin_scan_loop(xa_pure_push_items(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl2)
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% Scans every function body in the module to validate callers of HAMT map FBIP candidates.
xa_o2_mlin_scan_defuns(Names, Mod, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false ->
            Fn = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fn, xa_cmod_xcmfuns(Mod))),
            Body = al_nth(3, Frec),
            case al_null(xa_o2_body_mentions_tbl_loop(Body, Tbl)) of
                true -> xa_o2_mlin_scan_defuns(al_cdr(Names), Mod, Tbl);
                false ->
                    Shad0 = xa_sym_set_add_list(al_nth(2, Frec), nil),
                    Stk0 = xa_pure_push_items(Body, Shad0, nil, nil),
                    Tbl2 = xa_o2_mlin_scan_loop(Stk0, Fn, Mod, Tbl),
                    xa_o2_mlin_scan_defuns(al_cdr(Names), Mod, Tbl2)
            end
    end.

%% Disables FBIP in-place `reverse` analysis module-wide if any user function shadows `cons`, `reverse`,
%% `null`, `pairp`, `list`, or `values`.
xa_o2_rlin_ops_shadowed_p(Funs) ->
    ((not al_null(xa_sb_get("cons", Funs))) orelse
        (not al_null(xa_sb_get("reverse", Funs))) orelse
        (not al_null(xa_sb_get("null", Funs))) orelse
        (not al_null(xa_sb_get("pairp", Funs))) orelse
        (not al_null(xa_sb_get("list", Funs))) orelse
        (not al_null(xa_sb_get("values", Funs)))).

%% Collects all arguments of a self-TCO call except the accumulator at parameter index `k`.
xa_o2_rlin_other_args(Args, Idx, K, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false -> case (Idx =:= K) of
            true -> xa_o2_rlin_other_args(al_cdr(Args), (Idx + 1), K, Acc);
            false -> xa_o2_rlin_other_args(al_cdr(Args), (Idx + 1), K, al_cons(al_car(Args), Acc))
        end
    end.

%% Recognizes `(reverse active)` in tail position for in-place destructive list reversal.
xa_o2_rlin_rev_of_p(Expr, Active, Shad) ->
    case (is_list(Expr) andalso Expr =/= []) of
        true ->
            case is_atom(al_car(Expr)) of
                true ->
                    case (al_str(al_car(Expr)) =:= "reverse") of
                        true ->
                            case al_null(xa_sb_has_p("reverse", Shad)) of
                                true ->
                                    case (xa_list_len(al_cdr(Expr)) =:= 1) of
                                        true ->
                                            xa_o2_is_var_p(al_nth(1, Expr), Active);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Splits a tail `(values ...)` arg list to verify `(reverse active)` occurs at most once alongside
%% non-aliasing siblings.
xa_o2_rlin_values_split(Args, Active, Shad, Revseen, Others) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(Revseen, lists:reverse(Others));
        false ->
            A = al_car(Args),
            case ((Revseen =:= nil orelse Revseen =:= []) andalso
                al_truthy(xa_o2_rlin_rev_of_p(A, Active, Shad))) of
                true -> xa_o2_rlin_values_split(al_cdr(Args), Active, Shad, true, Others);
                false -> xa_o2_rlin_values_split(al_cdr(Args), Active, Shad, Revseen, al_cons(A, Others))
            end
    end.

%% Whitelist of non-escaping predicates (`null`, `pairp`) permitted on an active `rlin` accumulator.
xa_o2_rlin_safe_pred_p(Hn, Args, Active, Shad) ->
    case al_null(xa_sb_has_p(Hn, Shad)) of
        true ->
            case (xa_list_len(Args) =:= 1) of
                true ->
                    case ((Hn =:= "null") orelse (Hn =:= "pairp")) of
                        true ->
                            xa_o2_is_var_p(al_car(Args), Active);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Explicit-stack FBIP `rlin` verifier proving an accumulator is only extended via `cons`, never escapes,
%% and ends in tail `reverse`.
xa_o2_rlin_loop(Stk, Fname, Arity, K, HasRev) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> HasRev;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Tail = al_nth(1, It),
            Active = al_nth(2, It),
            Shad = al_nth(3, It),
            case (Active =:= nil orelse Active =:= []) of
                true -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev);
                false -> case is_atom(Expr) of
                    true -> case (al_str(Expr) =:= Active) of
                        true -> nil;
                        false -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev)
                    end;
                    false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                        true -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev);
                        false -> Hd = al_car(Expr),
                        Args = al_cdr(Expr),
                        case al_null(is_atom(Hd)) of
                            true -> xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(Expr, Active, Shad, Rem), Fname, Arity, K, HasRev);
                            false ->
                                Hn = al_str(Hd),
                                case (Hn =:= Active) of
                                    true -> nil;
                                    false -> case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                        true -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev);
                                        false -> case (Hn =:= "with-arena") of
                                            true -> case al_truthy(xa_exprs_use_var_p(Args, Active)) of
                                                true -> nil;
                                                false -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev)
                                            end;
                                            false -> case (Hn =:= "__xa_uniq") of
                                                true -> xa_o2_rlin_loop(
                                                    case al_pairp(al_cdr(Args)) of
                                                        true -> al_cons([al_nth(1, Args), Tail, Active, Shad], Rem);
                                                        false -> Rem
                                                    end,
                                                    Fname,
                                                    Arity,
                                                    K,
                                                    HasRev
                                                );
                                                false -> case (Hn =:= "if") of
                                                    true -> Argc = xa_list_len(Args),
                                                    case (Argc =:= 2) of
                                                        true -> S1 = al_cons([al_nth(1, Args), Tail, Active, Shad], Rem),
                                                        xa_o2_rlin_loop(al_cons([al_car(Args), nil, Active, Shad], S1), Fname, Arity, K, HasRev);
                                                        false -> case (Argc =:= 3) of
                                                            true -> S1_1 = al_cons([al_nth(2, Args), Tail, Active, Shad], Rem),
                                                            S2 = al_cons([al_nth(1, Args), Tail, Active, Shad], S1_1),
                                                            xa_o2_rlin_loop(al_cons([al_car(Args), nil, Active, Shad], S2), Fname, Arity, K, HasRev);
                                                            false -> nil
                                                        end
                                                    end;
                                                    false -> case (Hn =:= "progn") of
                                                        true -> xa_o2_rlin_loop(xa_o2_lin_push_seq(Args, Tail, Active, Shad, Rem), Fname, Arity, K, HasRev);
                                                        false -> case (Hn =:= "cond") of
                                                            true -> Cr = xa_o2_vlin_push_cond(Args, Tail, Active, Shad, Rem),
                                                            case (Cr =:= nil orelse Cr =:= []) of
                                                                true -> nil;
                                                                false -> xa_o2_rlin_loop(al_cdr(Cr), Fname, Arity, K, HasRev)
                                                            end;
                                                            false -> case (Hn =:= "case") of
                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                    true -> nil;
                                                                    false ->
                                                                        Cr_1 = xa_o2_lin_push_case(
                                                                            al_cdr(Args),
                                                                            Tail,
                                                                            Active,
                                                                            Shad,
                                                                            al_cons([al_car(Args), nil, Active, Shad], Rem)
                                                                        ),
                                                                        case (Cr_1 =:= nil orelse Cr_1 =:= []) of
                                                                            true -> nil;
                                                                            false -> xa_o2_rlin_loop(al_cdr(Cr_1), Fname, Arity, K, HasRev)
                                                                        end
                                                                end;
                                                                false -> case (Hn =:= "let") of
                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                        al_null(al_pairp(al_cdr(Args))) orelse
                                                                        al_null(xa_o2_vlin_let_bnds_ok_p(al_car(Args)))) of
                                                                        true -> nil;
                                                                        false ->
                                                                            Bnds = al_car(Args),
                                                                            Bnames = xa_cap_let_names(Bnds, nil),
                                                                            Nact = case al_truthy(xa_euv_sym_in_list_p(Bnames, Active)) of
                                                                                true -> nil;
                                                                                false -> Active
                                                                            end,
                                                                            Nshad = xa_sym_set_add_list(Bnames, Shad),
                                                                            S1_2 = xa_o2_lin_push_seq(al_cdr(Args), Tail, Nact, Nshad, Rem),
                                                                            xa_o2_rlin_loop(
                                                                                xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(Bnds, nil), Active, Shad, S1_2),
                                                                                Fname,
                                                                                Arity,
                                                                                K,
                                                                                HasRev
                                                                            )
                                                                    end;
                                                                    false -> case (Hn =:= "let*") of
                                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                            true -> nil;
                                                                            false ->
                                                                                Lr = xa_o2_vlin_letstar_step(al_car(Args), al_cdr(Args), Tail, Active, Shad, Rem),
                                                                                case (Lr =:= nil orelse Lr =:= []) of
                                                                                    true -> nil;
                                                                                    false -> xa_o2_rlin_loop(al_cdr(Lr), Fname, Arity, K, HasRev)
                                                                                end
                                                                        end;
                                                                        false -> case (Hn =:= "mv-let") of
                                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                al_null(al_pairp(al_cdr(Args))) orelse
                                                                                al_null(al_pairp(al_cdr(al_cdr(Args)))) orelse
                                                                                al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                                                true -> nil;
                                                                                false ->
                                                                                    Vars = al_car(Args),
                                                                                    Nact_1 = case al_truthy(xa_euv_sym_in_list_p(Vars, Active)) of
                                                                                        true -> nil;
                                                                                        false -> Active
                                                                                    end,
                                                                                    Nshad_1 = xa_sym_set_add_list(Vars, Shad),
                                                                                    S1_3 = xa_o2_lin_push_seq(al_cdr(al_cdr(Args)), Tail, Nact_1, Nshad_1, Rem),
                                                                                    xa_o2_rlin_loop(al_cons([al_nth(1, Args), nil, Active, Shad], S1_3), Fname, Arity, K, HasRev)
                                                                            end;
                                                                            false -> case (Hn =:= "lambda") of
                                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                                                    true -> nil;
                                                                                    false -> case ((not al_truthy(xa_euv_sym_in_list_p(al_car(Args), Active))) andalso
                                                                                        al_truthy(xa_exprs_use_var_p(al_cdr(Args), Active))) of
                                                                                        true -> nil;
                                                                                        false -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev)
                                                                                    end
                                                                                end;
                                                                                false -> case (Hn =:= "__xa_setq") of
                                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                        al_null(is_atom(al_car(Args))) orelse
                                                                                        al_null(al_pairp(al_cdr(Args)))) of
                                                                                        true -> nil;
                                                                                        false -> case (al_str(al_car(Args)) =:= Active) of
                                                                                            true -> nil;
                                                                                            false -> xa_o2_rlin_loop(al_cons([al_nth(1, Args), nil, Active, Shad], Rem), Fname, Arity, K, HasRev)
                                                                                        end
                                                                                    end;
                                                                                    false -> case (Hn =:= "__xa_while") of
                                                                                        true -> case al_truthy(xa_exprs_use_var_p(Args, Active)) of
                                                                                            true -> nil;
                                                                                            false -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev)
                                                                                        end;
                                                                                        false -> case al_truthy(xa_o2_rlin_safe_pred_p(Hn, Args, Active, Shad)) of
                                                                                            true -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev);
                                                                                            false -> case al_truthy(xa_o2_rlin_rev_of_p(Expr, Active, Shad)) of
                                                                                                true -> case (Tail =:= nil orelse Tail =:= []) of
                                                                                                    true -> nil;
                                                                                                    false -> xa_o2_rlin_loop(Rem, Fname, Arity, K, true)
                                                                                                end;
                                                                                                false -> case ((Hn =:= "values") andalso al_truthy(Tail) andalso al_null(xa_sb_has_p("values", Shad))) of
                                                                                                    true -> Vr = xa_o2_rlin_values_split(Args, Active, Shad, nil, nil),
                                                                                                    case al_truthy(al_car(Vr)) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_exprs_use_var_p(al_cdr(Vr), Active)) of
                                                                                                                true -> nil;
                                                                                                                false -> xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(al_cdr(Vr), Active, Shad, Rem), Fname, Arity, K, true)
                                                                                                            end;
                                                                                                        false -> xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(Args, Active, Shad, Rem), Fname, Arity, K, HasRev)
                                                                                                    end;
                                                                                                    false -> case ((Hn =:= Fname) andalso al_null(xa_sb_has_p(Hn, Shad))) of
                                                                                                        true -> case ((Tail =:= nil orelse Tail =:= []) orelse (not (xa_list_len(Args) =:= Arity))) of
                                                                                                            true -> nil;
                                                                                                            false ->
                                                                                                                Chk = xa_o2_rlin_self_checks(al_nth(K, Args), xa_o2_rlin_other_args(Args, 0, K, nil), Active, Shad),
                                                                                                                case (Chk =:= bad) of
                                                                                                                    true -> nil;
                                                                                                                    false -> xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(Chk, Active, Shad, Rem), Fname, Arity, K, HasRev)
                                                                                                                end
                                                                                                        end;
                                                                                                        false -> xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(Args, Active, Shad, Rem), Fname, Arity, K, HasRev)
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                        end
                    end
                end
            end
    end.

%% Verifies whether parameter `k` qualifies for FBIP in-place `reverse` across its function body.
xa_o2_check_rlin_body(Fname, Arity, K, Pname, Params, Body) ->
    Shad0 = xa_sym_set_add_list(Params, nil),
    xa_o2_rlin_loop(xa_o2_lin_push_seq(Body, true, Pname, Shad0, nil), Fname, Arity, K, nil).

%% Counts occurrences of a parameter name to reject duplicate parameter names in `rlin` candidates.
xa_o2_rlin_count_sym(Pn, Params, Cnt) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Cnt;
        false -> case (al_str(al_car(Params)) =:= Pn) of
            true -> xa_o2_rlin_count_sym(Pn, al_cdr(Params), (Cnt + 1));
            false -> xa_o2_rlin_count_sym(Pn, al_cdr(Params), Cnt)
        end
    end.

%% Computes initial per-parameter `rlin` candidate flags for unique, unmutated, uncaptured parameters.
xa_o2_rlin_init_flags(Fname, Arity, Params, Idx, Allparams, Body, Mset, Cset, Has1, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true ->
            case al_truthy(Has1) of
                true -> al_cons(true, lists:reverse(Acc));
                false -> nil
            end;
        false ->
            Pn = al_str(al_car(Params)),
            Ok = case (not (Pn =:= "nil")) of
                true ->
                    case (not (Pn =:= "t")) of
                        true ->
                            case al_null(xa_sb_has_p(Pn, Mset)) of
                                true ->
                                    case al_null(xa_sb_has_p(Pn, Cset)) of
                                        true ->
                                            case (xa_o2_rlin_count_sym(Pn, Allparams, 0) =:= 1) of
                                                true ->
                                                    xa_o2_check_rlin_body(Fname, Arity, Idx, Pn, Allparams, Body);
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
            Flg = case al_truthy(Ok) of
                true -> 1;
                false -> 0
            end,
            Nh = case al_truthy(Ok) of
                true -> true;
                false -> Has1
            end,
            xa_o2_rlin_init_flags(
                Fname,
                Arity,
                al_cdr(Params),
                (Idx + 1),
                Allparams,
                Body,
                Mset,
                Cset,
                Nh,
                al_cons(Flg, Acc)
            )
    end.

%% Pushes `let` initializer RHSs paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
xa_o2_rlin_push_rhss3(Bnds, Shad, Lshad, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Stk;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> xa_o2_rlin_push_rhss3(al_cdr(Bnds), Shad, Lshad, al_cons([al_nth(1, B), Shad, Lshad], Stk));
                false -> xa_o2_rlin_push_rhss3(al_cdr(Bnds), Shad, Lshad, Stk)
            end
    end.

%% Pushes all `cond` clause expressions paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
xa_o2_rlin_push_cond3(Cls, Shad, Lshad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_o2_rlin_push_cond3(al_cdr(Cls), Shad, Lshad, xa_pure_push_items(Cl, Shad, Lshad, Stk));
                false -> xa_o2_rlin_push_cond3(al_cdr(Cls), Shad, Lshad, Stk)
            end
    end.

%% Pushes all `case` clause bodies paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
xa_o2_rlin_push_case3(Cls, Shad, Lshad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_o2_rlin_push_case3(al_cdr(Cls), Shad, Lshad, xa_pure_push_items(al_cdr(Cl), Shad, Lshad, Stk));
                false -> xa_o2_rlin_push_case3(al_cdr(Cls), Shad, Lshad, Stk)
            end
    end.

%% Queues `let*` RHSs while extending both `shad` and local-shadow `lshad` for `rlin` call-site scanning.
xa_o2_rlin_scan_letstar(Bnds, Shad, Lshad, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [Shad, Lshad, Stk];
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(al_pairp(al_cdr(B)))) of
                true -> xa_o2_rlin_scan_letstar(al_cdr(Bnds), Shad, Lshad, Stk);
                false ->
                    S1 = al_cons([al_nth(1, B), Shad, Lshad], Stk),
                    Vn = al_str(xa_mac_bnd_var(B)),
                    xa_o2_rlin_scan_letstar(al_cdr(Bnds), xa_avl_put(Vn, true, Shad), xa_avl_put(Vn, true, Lshad), S1)
            end
    end.

%% Tests whether a self-call passes accumulator `pn` directly, via `(cons _ pn)` or through a join of those
%% (xa-o2-join-arg-walk).
xa_o2_rlin_self_pass_p(Arg, Pn, Shad) ->
    (not al_null(xa_o2_join_arg_walk([al_cons(Arg, Shad)], r, Pn, none, nil, nil))).

%% Expressions of an `rlin` self-call that may not mention the accumulator `active` (the other arguments and the
%% accumulator argument's join checks), or `'bad` when the accumulator argument has another shape or one mentions it.
xa_o2_rlin_self_checks(Ak, Others, Active, Shad) ->
    Jr = xa_o2_join_arg_walk([al_cons(Ak, Shad)], r, Active, none, nil, nil),
    case (Jr =:= nil orelse Jr =:= []) of
        true -> bad;
        false ->
            Chk = xa_append_fast(al_cdr(Jr), Others),
            case al_truthy(xa_exprs_use_var_p(Chk, Active)) of
                true -> bad;
                false -> Chk
            end
    end.

%% Intersects self-call arguments against `rlin` flags, accepting fresh spines or unshadowed `pn`/`(cons _
%% pn)` pass-through.
xa_o2_rlin_merge_self(Args, Params, Flags, Shad, Lshad, Mod, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            A0 = al_car(Args),
            Pn = al_str(al_car(Params)),
            case (Flg =:= 0) of
                true -> xa_o2_rlin_merge_self(
                    al_cdr(Args),
                    al_cdr(Params),
                    al_cdr(Flags),
                    Shad,
                    Lshad,
                    Mod,
                    al_cons(0, Acc)
                );
                false -> case (al_truthy(xa_o2_fresh_spine_p(A0, Shad, Mod)) orelse
                    (al_null(xa_sb_has_p(Pn, Lshad)) andalso al_truthy(xa_o2_rlin_self_pass_p(A0, Pn, Shad)))) of
                    true -> xa_o2_rlin_merge_self(
                        al_cdr(Args),
                        al_cdr(Params),
                        al_cdr(Flags),
                        Shad,
                        Lshad,
                        Mod,
                        al_cons(1, Acc)
                    );
                    false -> xa_o2_rlin_merge_self(
                        al_cdr(Args),
                        al_cdr(Params),
                        al_cdr(Flags),
                        Shad,
                        Lshad,
                        Mod,
                        al_cons(0, Acc)
                    )
                end
            end
    end.

%% Records a direct call site against the `rlin` table, verifying fresh spines on external calls and
%% pass-through on self-calls.
xa_o2_rlin_record_call(Hname, Args, Curfn, Shad, Lshad, Mod, Tbl) ->
    Hit = xa_sb_get(Hname, Tbl),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> Tbl;
        false ->
            Ent = al_cdr(Hit),
            case (al_nth(1, Ent) =:= 1) of
                true -> Tbl;
                false ->
                    Frec = al_cdr(xa_sb_get(Hname, xa_cmod_xcmfuns(Mod))),
                    case (not (xa_list_len(Args) =:= al_nth(1, Frec))) of
                        true -> xa_fp_mark_escape(Hname, Tbl);
                        false -> case (Hname =:= Curfn) of
                            true -> Nflags = xa_o2_rlin_merge_self(Args, al_nth(2, Frec), al_nth(2, Ent), Shad, Lshad, Mod, nil),
                            xa_sb_put(Hname, [al_nth(0, Ent), 0, Nflags], Tbl);
                            false -> Nflags_1 = xa_o2_lin_merge_ext(Args, al_nth(2, Ent), Shad, Mod, nil),
                            xa_sb_put(Hname, [1, 0, Nflags_1], Tbl)
                        end
                    end
            end
    end.

%% Explicit-stack call-site and escape scanner verifying all callers supply freshly owned spines to `rlin` callees.
xa_o2_rlin_scan_loop(Stk, Curfn, Mod, Tbl) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Tbl;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, Top),
            Shad = al_nth(1, Top),
            Lshad = al_nth(2, Top),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                case al_null(xa_sb_has_p(Nm, Shad)) of
                    true -> xa_o2_rlin_scan_loop(Rem, Curfn, Mod, xa_fp_mark_escape(Nm, Tbl));
                    false -> xa_o2_rlin_scan_loop(Rem, Curfn, Mod, Tbl)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_rlin_scan_loop(Rem, Curfn, Mod, Tbl);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_rlin_scan_loop(xa_pure_push_items(Expr, Shad, Lshad, Rem), Curfn, Mod, Tbl);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_rlin_scan_loop(Rem, Curfn, Mod, Tbl);
                                false -> case (Hn =:= "case") of
                                    true -> xa_o2_rlin_scan_loop(
                                        al_cons([al_car(Args), Shad, Lshad], xa_o2_rlin_push_case3(al_cdr(Args), Shad, Lshad, Rem)),
                                        Curfn,
                                        Mod,
                                        Tbl
                                    );
                                    false -> case (Hn =:= "let") of
                                        true -> Bnds = al_car(Args),
                                        S1 = xa_o2_rlin_push_rhss3(Bnds, Shad, Lshad, Rem),
                                        Bnames = xa_cap_let_names(Bnds, nil),
                                        Nshad = xa_sym_set_add_list(Bnames, Shad),
                                        Nlshad = xa_sym_set_add_list(Bnames, Lshad),
                                        xa_o2_rlin_scan_loop(xa_pure_push_items(al_cdr(Args), Nshad, Nlshad, S1), Curfn, Mod, Tbl);
                                        false -> case (Hn =:= "let*") of
                                            true -> Res = xa_o2_rlin_scan_letstar(al_car(Args), Shad, Lshad, Rem),
                                            xa_o2_rlin_scan_loop(
                                                xa_pure_push_items(al_cdr(Args), al_nth(0, Res), al_nth(1, Res), al_nth(2, Res)),
                                                Curfn,
                                                Mod,
                                                Tbl
                                            );
                                            false -> case (Hn =:= "mv-let") of
                                                true -> S1_1 = al_cons([al_nth(1, Args), Shad, Lshad], Rem),
                                                Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                Nlshad_1 = xa_sym_set_add_list(al_car(Args), Lshad),
                                                xa_o2_rlin_scan_loop(
                                                    xa_pure_push_items(al_cdr(al_cdr(Args)), Nshad_1, Nlshad_1, S1_1),
                                                    Curfn,
                                                    Mod,
                                                    Tbl
                                                );
                                                false -> case (Hn =:= "lambda") of
                                                    true -> Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                                    Nlshad_2 = xa_sym_set_add_list(al_car(Args), Lshad),
                                                    xa_o2_rlin_scan_loop(xa_pure_push_items(al_cdr(Args), Nshad_2, Nlshad_2, Rem), Curfn, Mod, Tbl);
                                                    false -> case (Hn =:= "cond") of
                                                        true -> xa_o2_rlin_scan_loop(xa_o2_rlin_push_cond3(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl);
                                                        false -> case (Hn =:= "__xa_setq") of
                                                            true -> xa_o2_rlin_scan_loop(al_cons([al_nth(1, Args), Shad, Lshad], Rem), Curfn, Mod, Tbl);
                                                            false -> Tbl2 = case al_null(xa_sb_has_p(Hn, Shad)) of
                                                                true -> xa_o2_rlin_record_call(Hn, Args, Curfn, Shad, Lshad, Mod, Tbl);
                                                                false -> Tbl
                                                            end,
                                                            xa_o2_rlin_scan_loop(xa_pure_push_items(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl2)
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% Scans every function body in the module to validate callers of FBIP `rlin` candidates.
xa_o2_rlin_scan_defuns(Names, Mod, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false ->
            Fn = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fn, xa_cmod_xcmfuns(Mod))),
            Body = al_nth(3, Frec),
            case al_null(xa_o2_body_mentions_tbl_loop(Body, Tbl)) of
                true -> xa_o2_rlin_scan_defuns(al_cdr(Names), Mod, Tbl);
                false ->
                    Shad0 = xa_sym_set_add_list(al_nth(2, Frec), nil),
                    Stk0 = xa_pure_push_items(Body, Shad0, nil, nil),
                    Tbl2 = xa_o2_rlin_scan_loop(Stk0, Fn, Mod, Tbl),
                    xa_o2_rlin_scan_defuns(al_cdr(Names), Mod, Tbl2)
            end
    end.

%% Explicit-stack scan checking whether an AST constructs any unboxed `__xa_raw_f64_struct` or `__xa_raw_i64_struct`.
xa_o2_has_raw_struct_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(E) of
                true -> Nm = al_str(E),
                case ((Nm =:= "__xa_raw_f64_struct") orelse (Nm =:= "__xa_raw_i64_struct")) of
                    true -> true;
                    false -> xa_o2_has_raw_struct_loop(Rem)
                end;
                false -> case (is_list(E) andalso E =/= []) of
                    true -> case (is_atom(al_car(E)) andalso
                        ((al_str(al_car(E)) =:= "quote") orelse (al_str(al_car(E)) =:= "__xa_vec_lit"))) of
                        true -> xa_o2_has_raw_struct_loop(Rem);
                        false -> xa_o2_has_raw_struct_loop([al_car(E) | al_cons(al_cdr(E), Rem)])
                    end;
                    false -> xa_o2_has_raw_struct_loop(Rem)
                end
            end
    end.

%% True when integer block id `b` appears in list `xs`.
% local
% -spec xa_air_r1_mem_i64_p(integer(), any()) -> any().
xa_air_r1_mem_i64_p(B, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= B) of
            true -> true;
            false -> xa_air_r1_mem_i64_p(B, al_cdr(Xs))
        end
    end.

%% Track up to 4 distinct using blocks per var (capped at `'many` beyond 4).
% local
% -spec xa_air_r1_mark_use(any(), integer(), any()) -> any().
xa_air_r1_mark_use(V, B, Um) ->
    Cur = maps:get(V, Um, nil),
    case (Cur =:= nil orelse Cur =:= []) of
        true -> al_put(Um, V, [B]);
        false -> case ((Cur =:= many) orelse al_truthy(xa_air_r1_mem_i64_p(B, Cur))) of
            true -> Um;
            false -> case (xa_list_len(Cur) < 4) of
                true -> al_put(Um, V, al_cons(B, Cur));
                false -> al_put(Um, V, many)
            end
        end
    end.

% local
% -spec xa_air_r1_mark_bargs(any(), integer(), any()) -> any().
xa_air_r1_mark_bargs(As, B, Um) ->
    case (As =:= nil orelse As =:= []) of
        true -> Um;
        false ->
            A = al_car(As),
            xa_air_r1_mark_bargs(
                al_cdr(As),
                B,
                case (xa_air_v_op_tag(A) =:= var) of
                    true -> xa_air_r1_mark_use(xa_air_v_op_arg1(A), B, Um);
                    false -> Um
                end
            )
    end.

% local
% -spec xa_air_r1_mark_ops(any(), integer(), any()) -> any().
xa_air_r1_mark_ops(As, B, Um) ->
    case (As =:= nil orelse As =:= []) of
        true -> Um;
        false ->
            A = al_car(As),
            Tg = xa_air_v_op_tag(A),
            case (Tg =:= var) of
                true -> xa_air_r1_mark_ops(al_cdr(As), B, xa_air_r1_mark_use(xa_air_v_op_arg1(A), B, Um));
                false -> case (Tg =:= 'blk-ref') of
                    true -> xa_air_r1_mark_ops(al_cdr(As), B, xa_air_r1_mark_bargs(xa_air_v_op_arg2(A), B, Um));
                    false -> case (Tg =:= 'sw-arm') of
                        true -> Br = xa_air_v_op_arg2(A),
                        xa_air_r1_mark_ops(
                            al_cdr(As),
                            B,
                            case (xa_air_v_op_tag(Br) =:= 'blk-ref') of
                                true -> xa_air_r1_mark_bargs(xa_air_v_op_arg2(Br), B, Um);
                                false -> Um
                            end
                        );
                        false -> xa_air_r1_mark_ops(al_cdr(As), B, Um)
                    end
                end
            end
    end.

% local
% -spec xa_air_r1_uses_insts(list(), integer(), integer(), integer(), any()) -> any().
xa_air_r1_uses_insts(Insts, I, N, B, Um) ->
    case (I >= N) of
        true -> Um;
        false ->
            xa_air_r1_uses_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                B,
                xa_air_r1_mark_ops(xa_air_inst_args(al_at(Insts, I)), B, Um)
            )
    end.

% -spec xa_air_r1_uses_blks(list(), integer(), integer(), any()) -> any().
xa_air_r1_uses_blks(Blocks, B, Nb, Um) ->
    case (B >= Nb) of
        true -> Um;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Tm = xa_air_blk_term(Blk),
            Um1 = xa_air_r1_uses_insts(Insts, 0, al_len(Insts), B, Um),
            Um2 = case (Tm =:= nil orelse Tm =:= []) of
                true -> Um1;
                false -> xa_air_r1_mark_ops(xa_air_term_args(Tm), B, Um1)
            end,
            xa_air_r1_uses_blks(Blocks, al_wrap((B + 1)), Nb, Um2)
    end.

%% Never sink `l.sext`/`l.zext` away from their producing `l.load`/`l.loadx` (preserves fused `movslq`/`movzbl`).
xa_air_r1_pure_sink_op_p(Op) ->
    ((Op =:= "l.add") orelse
        (Op =:= "l.sub") orelse
        (Op =:= "l.and") orelse
        (Op =:= "l.or") orelse
        (Op =:= "l.xor") orelse
        (Op =:= "l.shl") orelse
        (Op =:= "l.sar") orelse
        (Op =:= "l.shr") orelse
        (Op =:= "l.trunc") orelse
        (Op =:= "l.fix.word") orelse
        (Op =:= "h.const")).

%% True when no var operand of `as` has GC-managed `val` type (safe to sink across any block without extending GC roots).
xa_air_r1_no_val_args_p(As, Vt) ->
    case (As =:= nil orelse As =:= []) of
        true -> true;
        false -> case ((xa_air_v_op_tag(al_car(As)) =:= var) andalso
            (al_str(xa_air_v_val_type(xa_air_v_op_arg1(al_car(As)), Vt)) =:= "val")) of
            true -> nil;
            false -> xa_air_r1_no_val_args_p(al_cdr(As), Vt)
        end
    end.

%% True when instruction `ins` is a pinned op (such as `h.refine`) that must stay in the leading prefix of its block.
xa_air_r1_pinned_inst_p(Ins) ->
    Op = xa_air_inst_op(Ins),
    Opstr = case is_list(Op) of
        true -> Op;
        false -> al_str(Op)
    end,
    case (Opstr =:= "h.refine") of
        true -> true;
        false ->
            Info = xa_air_op_info(Opstr),
            ((not (Info =:= nil orelse Info =:= [])) andalso (not ((al_nth(5, Info) band 4) =:= 0)))
    end.

%% Strictly tail-recursive check whether variable name `dn` appears in fact S-expression worklist `wl`.
% local
xa_air_r1_sexp_has_var_wl(Wl, Dn) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> nil;
        false -> case al_pairp(al_car(Wl)) of
            true -> xa_air_r1_sexp_has_var_wl([al_car(al_car(Wl)) | al_cons(al_cdr(al_car(Wl)), al_cdr(Wl))], Dn);
            false -> case ((is_list(al_car(Wl)) orelse is_atom(al_car(Wl))) andalso (al_str(al_car(Wl)) =:= Dn)) of
                true -> true;
                false -> xa_air_r1_sexp_has_var_wl(al_cdr(Wl), Dn)
            end
        end
    end.

%% True when any leading pinned instruction in `v` references `dn` in its operands or facts.
% -spec xa_air_r1_pinned_uses_var_p(list(), integer(), integer(), any()) -> any().
xa_air_r1_pinned_uses_var_p(V, I, N, Dn) ->
    case ((I >= N) orelse (not al_truthy(xa_air_r1_pinned_inst_p(al_at(V, I))))) of
        true -> nil;
        false ->
            Ins = al_at(V, I),
            Hit = case xa_air_sbb_ops_uses_any_p(xa_air_inst_args(Ins), al_put(#{}, Dn, true)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_r1_sexp_has_var_wl(xa_air_inst_facts(Ins), Dn)
            end,
            case al_truthy(Hit) of
                true -> true;
                false -> xa_air_r1_pinned_uses_var_p(V, al_wrap((I + 1)), N, Dn)
            end
    end.

%% True when block `tid`'s leading pinned-op prefix references variable `dn`.
% -spec xa_air_r1_blk_pinned_uses_p(list(), integer(), any()) -> any().
xa_air_r1_blk_pinned_uses_p(Blocks, Tid, Dn) ->
    Insts = xa_air_blk_insts(al_at(Blocks, Tid)),
    xa_air_r1_pinned_uses_var_p(Insts, 0, al_len(Insts), Dn).

%% Push leading pinned instructions `v[i..p)` in reverse onto `acc`, returning `(cons p acc)`.
% local
% -spec xa_air_r1_push_pinned(list(), integer(), integer(), any()) -> any().
xa_air_r1_push_pinned(V, I, N, Acc) ->
    case ((I >= N) orelse (not al_truthy(xa_air_r1_pinned_inst_p(al_at(V, I))))) of
        true -> al_cons(I, Acc);
        false -> xa_air_r1_push_pinned(V, al_wrap((I + 1)), N, al_cons(al_at(V, I), Acc))
    end.

%% True when any instruction in `v[i..n)` references `dn` inside its relational `facts` S-expression.
% local
% -spec xa_air_r1_insts_facts_uses_p(list(), integer(), integer(), any()) -> any().
xa_air_r1_insts_facts_uses_p(V, I, N, Dn) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_r1_sexp_has_var_wl(xa_air_inst_facts(al_at(V, I)), Dn)) of
            true -> true;
            false -> xa_air_r1_insts_facts_uses_p(V, al_wrap((I + 1)), N, Dn)
        end
    end.

%% True when every target block in `ts` is a distinct cold block clean of prior sinks/substs, pinned uses, and fact refs.
% local
% -spec xa_air_r1_cold_tgts_ok_p(any(), integer(), list(), any(), any(), any(), any(), any()) -> any().
xa_air_r1_cold_tgts_ok_p(Ts, B, Blocks, ColdM, SunkFrom, SinkM, CsubM, Dn) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> true;
        false ->
            T0 = al_car(Ts),
            Ti = xa_air_blk_insts(al_at(Blocks, T0)),
            case ((not (T0 =:= B)) andalso
                maps:is_key(T0, ColdM) andalso
                (not maps:is_key(T0, SunkFrom)) andalso
                (not maps:is_key(T0, SinkM)) andalso
                (not maps:is_key(T0, CsubM)) andalso
                (not al_truthy(xa_air_r1_blk_pinned_uses_p(Blocks, T0, Dn))) andalso
                (not al_truthy(xa_air_r1_insts_facts_uses_p(Ti, 0, al_len(Ti), Dn)))) of
                true -> xa_air_r1_cold_tgts_ok_p(al_cdr(Ts), B, Blocks, ColdM, SunkFrom, SinkM, CsubM, Dn);
                false -> nil
            end
    end.

%% Clone `ins` into each extra cold target block `ts` with a fresh dst name and record local `dn -> dn_k` substs.
% local
xa_air_r1_clone_extra(Ts, Ins, Dn, D0, Op, Vt, Taken, SinkM, CsubM) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> [Taken, SinkM, CsubM];
        false ->
            Tk = al_car(Ts),
            Dnk = xa_air_opt_loop_fresh_blk(("_r1c_" ++ Dn ++ "_"), "", Tk, Vt, Taken),
            Insk = xa_air_mk_inst(
                [[Dnk, xa_air_v_param_type(D0)]],
                Op,
                xa_air_inst_args(Ins),
                xa_air_inst_facts(Ins),
                xa_air_inst_src(Ins),
                xa_air_inst_attrs(Ins)
            ),
            Sm1 = al_put(SinkM, Tk, al_cons(Insk, maps:get(Tk, SinkM, nil))),
            Cs1 = al_put(CsubM, Tk, al_put(case maps:is_key(Tk, CsubM) of
    true -> maps:get(Tk, CsubM, nil);
    false -> #{}
end, Dn, [var, Dnk])),
            xa_air_r1_clone_extra(al_cdr(Ts), Ins, Dn, D0, Op, Vt, al_put(Taken, Dnk, true), Sm1, Cs1)
    end.

% local
% -spec xa_air_r1_sink_scan_blk(list(), list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_r1_sink_scan_blk(Blocks, Insts, I, B, ColdM, Um, Vt, Taken, SinkM, CsubM, SunkFrom, Kept, Chg) ->
    case (I < 0) of
        true -> [xa_air_list_to_vec(Kept), Taken, SinkM, CsubM, Chg];
        false ->
            Ins = al_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            Op = al_str(xa_air_inst_op(Ins)),
            Dn = case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end,
            Tgts = case (Dn =:= nil orelse Dn =:= []) of
                true -> nil;
                false -> maps:get(Dn, Um, nil)
            end,
            Can = case (is_list(Tgts) andalso Tgts =/= []) of
                true ->
                    case (not (Tgts =:= many)) of
                        true ->
                            case (not maps:is_key(B, CsubM)) of
                                true ->
                                    case al_truthy(xa_air_r1_pure_sink_op_p(Op)) of
                                        true ->
                                            xa_air_r1_no_val_args_p(xa_air_inst_args(Ins), Vt);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            case (al_truthy(Can) andalso
                al_null(al_cdr(Tgts)) andalso
                (not (al_car(Tgts) =:= B)) andalso
                maps:is_key(al_car(Tgts), ColdM) andalso
                (not maps:is_key(al_car(Tgts), CsubM)) andalso
                (not al_truthy(xa_air_r1_blk_pinned_uses_p(Blocks, al_car(Tgts), Dn)))) of
                true -> T0 = al_car(Tgts),
                xa_air_r1_sink_scan_blk(
                    Blocks,
                    Insts,
                    al_wrap((I - 1)),
                    B,
                    ColdM,
                    Um,
                    Vt,
                    Taken,
                    al_put(SinkM, T0, al_cons(Ins, maps:get(T0, SinkM, nil))),
                    CsubM,
                    SunkFrom,
                    Kept,
                    true
                );
                false -> case (al_truthy(Can) andalso
                    al_pairp(al_cdr(Tgts)) andalso
                    (al_null(al_cdr(al_cdr(Tgts))) orelse (Op =:= "l.fix.word")) andalso
                    al_truthy(xa_air_r1_cold_tgts_ok_p(Tgts, B, Blocks, ColdM, SunkFrom, SinkM, CsubM, Dn))) of
                    true -> T0_1 = al_car(Tgts),
                    Sm1 = al_put(SinkM, T0_1, al_cons(Ins, maps:get(T0_1, SinkM, nil))),
                    Cr = xa_air_r1_clone_extra(al_cdr(Tgts), Ins, Dn, al_car(Ds), Op, Vt, Taken, Sm1, CsubM),
                    xa_air_r1_sink_scan_blk(
                        Blocks,
                        Insts,
                        al_wrap((I - 1)),
                        B,
                        ColdM,
                        Um,
                        Vt,
                        al_nth(0, Cr),
                        al_nth(1, Cr),
                        al_nth(2, Cr),
                        SunkFrom,
                        Kept,
                        true
                    );
                    false -> xa_air_r1_sink_scan_blk(
                        Blocks,
                        Insts,
                        al_wrap((I - 1)),
                        B,
                        ColdM,
                        Um,
                        Vt,
                        Taken,
                        SinkM,
                        CsubM,
                        SunkFrom,
                        al_cons(Ins, Kept),
                        Chg
                    )
                end
            end
    end.

% local
% -spec xa_air_r1_cold_set(list(), integer(), integer(), any()) -> any().
xa_air_r1_cold_set(Blocks, B, Nb, M) ->
    case (B >= Nb) of
        true -> M;
        false ->
            IsC = xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_at(Blocks, B)), "cold"),
            xa_air_r1_cold_set(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                case al_truthy(IsC) of
                    true -> al_put(M, B, true);
                    false -> M
                end
            )
    end.

% local
% -spec xa_air_r1_sink_blks(list(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_r1_sink_blks(Blocks, Rrpo, ColdM, Um, Vt, Taken, SinkM, CsubM, SunkFrom, Edits, Chg) ->
    case (Rrpo =:= nil orelse Rrpo =:= []) of
        true -> [Edits, SinkM, CsubM, Chg];
        false -> case maps:is_key(al_car(Rrpo), ColdM) of
            true -> xa_air_r1_sink_blks(Blocks, al_cdr(Rrpo), ColdM, Um, Vt, Taken, SinkM, CsubM, SunkFrom, Edits, Chg);
            false -> B = al_car(Rrpo),
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            R = xa_air_r1_sink_scan_blk(
                Blocks,
                Insts,
                al_wrap((al_len(Insts) - 1)),
                B,
                ColdM,
                Um,
                Vt,
                Taken,
                SinkM,
                CsubM,
                SunkFrom,
                nil,
                nil
            ),
            Bchg = al_nth(4, R),
            Ed1 = case al_truthy(Bchg) of
                true ->
                    al_put(Edits, B, xa_air_mk_blk(
    B,
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    al_nth(0, R),
    xa_air_blk_term(Blk),
    xa_air_blk_attrs(Blk)
));
                false -> Edits
            end,
            xa_air_r1_sink_blks(
                Blocks,
                al_cdr(Rrpo),
                ColdM,
                Um,
                Vt,
                al_nth(1, R),
                al_nth(2, R),
                al_nth(3, R),
                case al_truthy(Bchg) of
                    true -> al_put(SunkFrom, B, true);
                    false -> SunkFrom
                end,
                Ed1,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Bchg end
            )
        end
    end.

%% Tail-recursively split leading pinned instructions of list `ys` and insert forward-ordered `xs` after them.
% local
xa_air_r1_prepend_list_loop(Xs, Ys, Acc) ->
    case ((is_list(Ys) andalso Ys =/= []) andalso al_truthy(xa_air_r1_pinned_inst_p(al_car(Ys)))) of
        true -> xa_air_r1_prepend_list_loop(Xs, al_cdr(Ys), al_cons(al_car(Ys), Acc));
        false -> xa_rev_prepend(xa_rev_prepend(Xs, Acc), Ys)
    end.

%% Insert forward-ordered instructions `xs` immediately after the leading pinned-op prefix of list `ys`.
xa_air_r1_prepend_list(Xs, Ys) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Ys;
        false -> xa_air_r1_prepend_list_loop(Xs, Ys, nil)
    end.

%% Insert forward-ordered instructions `xs` immediately after the leading pinned-op prefix of `v`.
% -spec xa_air_r1_prepend_vec(any(), list(), integer(), integer(), any()) -> any().
xa_air_r1_prepend_vec(Xs, V, I, N, Acc) ->
    Pr = xa_air_r1_push_pinned(V, I, N, nil),
    P = al_car(Pr),
    A1 = xa_rev_prepend(Xs, al_cdr(Pr)),
    xa_air_opt_ll_vec_slice(V, P, N, A1).

% local
% -spec xa_air_r1_subst_insts(list(), integer(), integer(), any(), any()) -> any().
xa_air_r1_subst_insts(Insts, I, N, Sm, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ins = al_at(Insts, I),
            Nas = xa_air_opt_subst_ops(xa_air_inst_args(Ins), Sm, nil),
            xa_air_r1_subst_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Sm,
                al_cons(xa_air_mk_inst(
                    xa_air_inst_dsts(Ins),
                    xa_air_inst_op(Ins),
                    Nas,
                    xa_air_inst_facts(Ins),
                    xa_air_inst_src(Ins),
                    xa_air_inst_attrs(Ins)
                ), Acc)
            )
    end.

% -spec xa_air_r1_sink_apply(list(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_air_r1_sink_apply(Blocks, B, Nb, Edits, SinkM, CsubM, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            B0 = case maps:is_key(B, Edits) of
                true -> maps:get(B, Edits, nil);
                false -> al_at(Blocks, B)
            end,
            Snk = maps:get(B, SinkM, nil),
            Csm = maps:get(B, CsubM, nil),
            I0 = xa_air_blk_insts(B0),
            I1 = case (Csm =:= nil orelse Csm =:= []) of
                true -> I0;
                false -> xa_air_r1_subst_insts(I0, 0, al_len(I0), Csm, nil)
            end,
            T0 = xa_air_blk_term(B0),
            T1 = case ((Csm =:= nil orelse Csm =:= []) orelse (T0 =:= nil orelse T0 =:= [])) of
                true -> T0;
                false ->
                    xa_air_mk_term(
                        xa_air_term_op(T0),
                        xa_air_opt_subst_ops(xa_air_term_args(T0), Csm, nil),
                        xa_air_term_src(T0),
                        xa_air_term_attrs(T0)
                    )
            end,
            I2 = case (Snk =:= nil orelse Snk =:= []) of
                true -> I1;
                false -> xa_air_r1_prepend_vec(Snk, I1, 0, al_len(I1), lists:reverse(Snk))
            end,
            B1 = case ((Snk =:= nil orelse Snk =:= []) andalso (Csm =:= nil orelse Csm =:= [])) of
                true -> B0;
                false -> xa_air_mk_blk(B, xa_air_blk_name(B0), xa_air_blk_params(B0), I2, T1, xa_air_blk_attrs(B0))
            end,
            xa_air_r1_sink_apply(Blocks, al_wrap((B + 1)), Nb, Edits, SinkM, CsubM, al_cons(B1, Acc))
    end.

%% Public entry R1-B: Sink pure non-val-operand instructions used solely in 1-2 (up to 4 for l.fix.word) cold blocks.
% local
xa_air_opt_r1_sink_once(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    Vt = xa_air_fn_valtbl(Fn),
    ColdM = xa_air_r1_cold_set(Blocks, 0, Nb, #{}),
    case (al_len(ColdM) =:= 0) of
        true -> Fn;
        false ->
            Pri = xa_air_opt_blks_pri(Blocks, xa_air_fn_blkidx(Fn)),
            Rpo = al_nth(1, Pri),
            case (not (xa_list_len(Rpo) =:= Nb)) of
                true -> Fn;
                false ->
                    Um = xa_air_r1_uses_blks(Blocks, 0, Nb, #{}),
                    R = xa_air_r1_sink_blks(Blocks, lists:reverse(Rpo), ColdM, Um, Vt, #{}, #{}, #{}, #{}, #{}, nil),
                    case (not al_truthy(al_nth(3, R))) of
                        true -> Fn;
                        false ->
                            xa_air_opt_rebuild_fn(
                                Fn,
                                xa_air_r1_sink_apply(Blocks, 0, Nb, al_nth(0, R), al_nth(1, R), al_nth(2, R), nil)
                            )
                    end
            end
    end.

xa_air_opt_r1_sink_cold_fn(Fn) ->
    case (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) of
        true -> Fn;
        false ->
            F1 = xa_air_opt_r1_sink_once(Fn),
            case (F1 =:= Fn) of
                true -> Fn;
                false ->
                    F2 = xa_air_opt_r1_sink_once(F1),
                    case (F2 =:= F1) of
                        true -> F1;
                        false -> xa_air_opt_r1_sink_once(F2)
                    end
            end
    end.

%% Match single-pred `B2` with 0 params and 1 inst `(c2 = l.ult (i K2) ln; br c2 B3 Trap)` where `K2 >= k1`.
% local
% -spec xa_air_r1_match_c2(any(), integer(), any(), any()) -> any().
xa_air_r1_match_c2(Blk, K1, Ln, Trap) ->
    Ps = xa_air_blk_params(Blk),
    Insts = xa_air_blk_insts(Blk),
    Tm = xa_air_blk_term(Blk),
    case ((is_list(Ps) andalso Ps =/= []) orelse
        (not (al_len(Insts) =:= 1)) orelse
        (Tm =:= nil orelse Tm =:= []) orelse
        (not (al_str(xa_air_term_op(Tm)) =:= "br"))) of
        true -> nil;
        false ->
            I0 = al_at(Insts, 0),
            D0 = xa_air_inst_dsts(I0),
            A0 = xa_air_inst_args(I0),
            Tas = xa_air_term_args(Tm),
            case ((al_str(xa_air_inst_op(I0)) =:= "l.ult") andalso
                (is_list(D0) andalso D0 =/= []) andalso
                al_null(al_cdr(D0)) andalso
                (xa_list_len(A0) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, A0)) =:= 'imm-i') andalso
                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(0, A0)))) andalso
                (xa_air_v_op_arg1(al_nth(0, A0)) >= K1) andalso
                (xa_air_v_op_arg1(al_nth(0, A0)) =< 1073741823) andalso
                (xa_air_v_op_tag(al_nth(1, A0)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(1, A0)) =:= Ln) andalso
                (xa_list_len(Tas) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Tas)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, Tas)) =:= xa_air_v_dst_name(al_car(D0))) andalso
                (xa_air_v_op_tag(al_nth(1, Tas)) =:= 'blk-ref') andalso
                (xa_air_v_op_tag(al_nth(2, Tas)) =:= 'blk-ref') andalso
                al_null(xa_air_v_op_arg2(al_nth(2, Tas))) andalso
                (xa_air_v_op_arg1(al_nth(2, Tas)) =:= Trap)) of
                true -> [xa_air_v_op_arg1(al_nth(0, A0)), xa_air_v_dst_name(al_car(D0)), al_nth(1, Tas)];
                false -> nil
            end
    end.

%% Match single-pred `B2` with 0 params and 2 insts `(v2 = l.add base (i K2); c2 = l.ult v2 ln; br c2 B3 F2)`
%% where `base` is either `x` (so `d = K2`) or `x`'s base `bx` (`x = l.add bx K1`, so `d = K2 - K1`), `1 <= d <= 16`.
% local
% -spec xa_air_r1_match_bw2(any(), any(), any(), any(), integer()) -> any().
xa_air_r1_match_bw2(Blk, X, Ln, Bx, K1) ->
    Ps = xa_air_blk_params(Blk),
    Insts = xa_air_blk_insts(Blk),
    Tm = xa_air_blk_term(Blk),
    case ((is_list(Ps) andalso Ps =/= []) orelse
        (not (al_len(Insts) =:= 2)) orelse
        (Tm =:= nil orelse Tm =:= []) orelse
        (not (al_str(xa_air_term_op(Tm)) =:= "br"))) of
        true -> nil;
        false ->
            I0 = al_at(Insts, 0),
            I1 = al_at(Insts, 1),
            D0 = xa_air_inst_dsts(I0),
            D1 = xa_air_inst_dsts(I1),
            A0 = xa_air_inst_args(I0),
            A1 = xa_air_inst_args(I1),
            Tas = xa_air_term_args(Tm),
            IsAdd = case (al_str(xa_air_inst_op(I0)) =:= "l.add") of
                true ->
                    case (is_list(D0) andalso D0 =/= []) of
                        true ->
                            case al_null(al_cdr(D0)) of
                                true ->
                                    case (xa_list_len(A0) =:= 2) of
                                        true ->
                                            case (xa_air_v_op_tag(al_nth(0, A0)) =:= var) of
                                                true ->
                                                    case (xa_air_v_op_tag(al_nth(1, A0)) =:= 'imm-i') of
                                                        true ->
                                                            xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, A0)));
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
            B0 = case al_truthy(IsAdd) of
                true -> xa_air_v_op_arg1(al_nth(0, A0));
                false -> nil
            end,
            K2 = case al_truthy(IsAdd) of
                true -> xa_air_v_op_arg1(al_nth(1, A0));
                false -> -1
            end,
            Dk = case (al_truthy(IsAdd) andalso (B0 =:= X)) of
                true -> K2;
                false -> case (al_truthy(IsAdd) andalso (not (Bx =:= nil orelse Bx =:= [])) andalso (B0 =:= Bx)) of
                    true -> al_wrap((K2 - K1));
                    false -> -1
                end
            end,
            case ((Dk >= 1) andalso
                (Dk =< 16) andalso
                (al_str(xa_air_inst_op(I1)) =:= "l.ult") andalso
                (is_list(D1) andalso D1 =/= []) andalso
                al_null(al_cdr(D1)) andalso
                (xa_list_len(A1) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, A1)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, A1)) =:= xa_air_v_dst_name(al_car(D0))) andalso
                (xa_air_v_op_tag(al_nth(1, A1)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(1, A1)) =:= Ln) andalso
                (xa_list_len(Tas) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Tas)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, Tas)) =:= xa_air_v_dst_name(al_car(D1))) andalso
                (xa_air_v_op_tag(al_nth(1, Tas)) =:= 'blk-ref') andalso
                al_null(xa_air_v_op_arg2(al_nth(1, Tas))) andalso
                (xa_air_v_op_tag(al_nth(2, Tas)) =:= 'blk-ref')) of
                true ->
                    [
                        Dk,
                        xa_air_v_dst_name(al_car(D0)),
                        xa_air_v_dst_name(al_car(D1)),
                        xa_air_v_op_arg1(al_nth(1, Tas)),
                        al_nth(2, Tas),
                        I0
                    ];
                false -> nil
            end
    end.

%% Unwrap `x = (l.add bx (i K1))` (`1 <= K1 <= 16`) in `def-m`, returning `(cons bx K1)` or `(cons nil 0)`.
% local
xa_air_r1_addk_of(X, DefM) ->
    Ins = maps:get(X, DefM, nil),
    case ((Ins =:= nil orelse Ins =:= []) orelse (not (al_str(xa_air_inst_op(Ins)) =:= "l.add"))) of
        true -> al_cons(nil, 0);
        false ->
            As = xa_air_inst_args(Ins),
            case ((xa_list_len(As) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, As)))) andalso
                (xa_air_v_op_arg1(al_nth(1, As)) >= 1) andalso
                (xa_air_v_op_arg1(al_nth(1, As)) =< 16)) of
                true -> al_cons(xa_air_v_op_arg1(al_nth(0, As)), xa_air_v_op_arg1(al_nth(1, As)));
                false -> al_cons(nil, 0)
            end
    end.

%% Scan blocks for C1 (const-const same-trap `l.ult`) and C2 (different-fallback `x <u ln` + `x+d <u ln`).
%% Tracks bypassed inner blocks in `skip-m` so a bypassed `B2` can never be chained as a new outer block.
% local
% -spec xa_air_r1_bce_scan(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_r1_bce_scan(Blocks, B, Nb, Blkidx, Idom, PredCnt, LenM, DefM, Vt, Taken, LimM, InsM, PreM, SkipM, Edits, Extra, Chg) ->
    case (B >= Nb) of
        true -> [Edits, InsM, PreM, Extra, Chg];
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            N = al_len(Insts),
            Tm = xa_air_blk_term(Blk),
            case ((N < 1) orelse
                (Tm =:= nil orelse Tm =:= []) orelse
                (not (al_str(xa_air_term_op(Tm)) =:= "br")) orelse
                maps:is_key(B, Edits) orelse
                maps:is_key(B, SkipM)) of
                true ->
                    xa_air_r1_bce_scan(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Blkidx,
                        Idom,
                        PredCnt,
                        LenM,
                        DefM,
                        Vt,
                        Taken,
                        LimM,
                        InsM,
                        PreM,
                        SkipM,
                        Edits,
                        Extra,
                        Chg
                    );
                false ->
                    Last = al_at(Insts, al_wrap((N - 1))),
                    Ld = xa_air_inst_dsts(Last),
                    La = xa_air_inst_args(Last),
                    Tas = xa_air_term_args(Tm),
                    OkUlt = ((al_str(xa_air_inst_op(Last)) =:= "l.ult") andalso
                        (is_list(Ld) andalso Ld =/= []) andalso
                        al_null(al_cdr(Ld)) andalso
                        (xa_list_len(La) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(1, La)) =:= var) andalso
                        (xa_list_len(Tas) =:= 3) andalso
                        (xa_air_v_op_tag(al_nth(0, Tas)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(0, Tas)) =:= xa_air_v_dst_name(al_car(Ld))) andalso
                        (xa_air_v_op_tag(al_nth(1, Tas)) =:= 'blk-ref') andalso
                        al_null(xa_air_v_op_arg2(al_nth(1, Tas))) andalso
                        (xa_air_v_op_tag(al_nth(2, Tas)) =:= 'blk-ref')),
                    B2id = case al_truthy(OkUlt) of
                        true -> maps:get(xa_air_v_op_arg1(al_nth(1, Tas)), Blkidx, nil);
                        false -> nil
                    end,
                    B2Ok = ((not (B2id =:= nil orelse B2id =:= [])) andalso
                        (not (B2id =:= B)) andalso
                        (maps:get(B2id, PredCnt, nil) =:= 1) andalso
                        (not maps:is_key(B2id, Edits)) andalso
                        (not maps:is_key(B2id, SkipM)) andalso
                        (not maps:is_key(B2id, PreM))),
                    Ln = case al_truthy(OkUlt) of
                        true -> xa_air_v_op_arg1(al_nth(1, La));
                        false -> nil
                    end,
                    C1nm = case al_truthy(OkUlt) of
                        true -> xa_air_v_dst_name(al_car(Ld));
                        false -> nil
                    end,
                    case (al_truthy(B2Ok) andalso
                        (xa_air_v_op_tag(al_nth(0, La)) =:= 'imm-i') andalso
                        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(0, La)))) andalso
                        (xa_air_v_op_arg1(al_nth(0, La)) >= 0) andalso
                        al_null(xa_air_v_op_arg2(al_nth(2, Tas))) andalso
                        al_truthy(begin
                            Mc = xa_air_r1_match_c2(
                                al_at(Blocks, B2id),
                                xa_air_v_op_arg1(al_nth(0, La)),
                                Ln,
                                xa_air_v_op_arg1(al_nth(2, Tas))
                            ),
                            case (not (Mc =:= nil orelse Mc =:= [])) of
                                true ->
                                    case (not al_truthy(xa_air_opt_shl3_any_watched_flat_p(
                                        xa_air_v_op_arg2(al_nth(2, Mc)),
                                        al_put(al_put(#{}, C1nm, true), al_nth(1, Mc), true)
                                    ))) of
                                        true ->
                                            xa_air_sbb_no_escape_p(
                                                Blocks,
                                                0,
                                                Nb,
                                                al_put(al_put(#{}, B, true), B2id, true),
                                                al_put(al_put(#{}, C1nm, true), al_nth(1, Mc), true)
                                            );
                                        false -> nil
                                    end;
                                false -> nil
                            end
                        end)) of
                        true -> Mc_1 = xa_air_r1_match_c2(
                            al_at(Blocks, B2id),
                            xa_air_v_op_arg1(al_nth(0, La)),
                            Ln,
                            xa_air_v_op_arg1(al_nth(2, Tas))
                        ),
                        Nlast = xa_air_mk_inst(
                            Ld,
                            "l.ult",
                            [['imm-i', al_nth(0, Mc_1)], al_nth(1, La)],
                            xa_air_inst_facts(Last),
                            xa_air_inst_src(Last),
                            xa_air_inst_attrs(Last)
                        ),
                        Ninsts = xa_air_list_to_vec(lists:reverse(al_cons(Nlast, xa_air_opt_gvn_prefix(Insts, 0, al_wrap((N - 1)), nil)))),
                        Ntm = xa_air_mk_term(
                            "br",
                            [al_nth(0, Tas), al_nth(2, Mc_1), al_nth(2, Tas)],
                            xa_air_term_src(Tm),
                            xa_air_term_attrs(Tm)
                        ),
                        Nblk = xa_air_mk_blk(B, xa_air_blk_name(Blk), xa_air_blk_params(Blk), Ninsts, Ntm, xa_air_blk_attrs(Blk)),
                        xa_air_r1_bce_scan(
                            Blocks,
                            al_wrap((B + 1)),
                            Nb,
                            Blkidx,
                            Idom,
                            PredCnt,
                            LenM,
                            DefM,
                            Vt,
                            Taken,
                            LimM,
                            InsM,
                            PreM,
                            al_put(SkipM, B2id, true),
                            al_put(Edits, B, Nblk),
                            Extra,
                            true
                        );
                        false -> case (al_truthy(B2Ok) andalso
                            (xa_air_v_op_tag(al_nth(0, La)) =:= var) andalso
                            maps:is_key(Ln, LenM) andalso
                            (not al_truthy(xa_air_opt_shl3_any_watched_flat_p(xa_air_v_op_arg2(al_nth(2, Tas)), al_put(#{}, C1nm, true)))) andalso
                            al_truthy(begin
                                X = xa_air_v_op_arg1(al_nth(0, La)),
                                Ak = xa_air_r1_addk_of(X, DefM),
                                Mb = xa_air_r1_match_bw2(al_at(Blocks, B2id), X, Ln, al_car(Ak), al_cdr(Ak)),
                                case (Mb =:= nil orelse Mb =:= []) of
                                    true -> nil;
                                    false ->
                                        B3id = maps:get(al_nth(3, Mb), Blkidx, nil),
                                        V2nm = al_nth(1, Mb),
                                        C2nm = al_nth(2, Mb),
                                        F2r = al_nth(4, Mb),
                                        F2Clean = (not al_truthy(xa_air_opt_shl3_any_watched_flat_p(
                                xa_air_v_op_arg2(F2r),
                                al_put(al_put(al_put(#{}, V2nm, true), C2nm, true), C1nm, true)
                            ))),
                                        V2Dead = xa_air_sbb_no_escape_p(Blocks, 0, Nb, al_put(#{}, B2id, true), al_put(#{}, V2nm, true)),
                                        B3Ok = case (not (B3id =:= nil orelse B3id =:= [])) of
                                            true ->
                                                case (not (B3id =:= B)) of
                                                    true ->
                                                        case (not (B3id =:= B2id)) of
                                                            true ->
                                                                case (maps:get(B3id, PredCnt, nil) =:= 1) of
                                                                    true ->
                                                                        case al_null(xa_air_blk_params(al_at(Blocks, B3id))) of
                                                                            true ->
                                                                                case (not maps:is_key(B3id, PreM)) of
                                                                                    true ->
                                                                                        case (not maps:is_key(B3id, SkipM)) of
                                                                                            true ->
                                                                                                case (not al_truthy(xa_air_r1_blk_pinned_uses_p(Blocks, B3id, V2nm))) of
                                                                                                    true ->
                                                                                                        xa_air_sbb_no_escape_p(
                                                                                                            Blocks,
                                                                                                            0,
                                                                                                            Nb,
                                                                                                            al_put(xa_air_r1_ua_safe_blks(Blocks, 0, Nb, B3id, Idom, #{}), B2id, true),
                                                                                                            al_put(#{}, V2nm, true)
                                                                                                        );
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
                                        case al_truthy(F2Clean) of
                                            true ->
                                                case (al_truthy(V2Dead) orelse al_truthy(B3Ok)) of
                                                    true ->
                                                        xa_air_sbb_no_escape_p(
                                                            Blocks,
                                                            0,
                                                            Nb,
                                                            al_put(al_put(#{}, B, true), B2id, true),
                                                            al_put(al_put(#{}, C1nm, true), C2nm, true)
                                                        );
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end
                                end
                            end)) of
                            true -> X_1 = xa_air_v_op_arg1(al_nth(0, La)),
                            Ak_1 = xa_air_r1_addk_of(X_1, DefM),
                            Mb_1 = xa_air_r1_match_bw2(al_at(Blocks, B2id), X_1, Ln, al_car(Ak_1), al_cdr(Ak_1)),
                            K = al_nth(0, Mb_1),
                            V2nm_1 = al_nth(1, Mb_1),
                            B3nm = al_nth(3, Mb_1),
                            B3id_1 = maps:get(B3nm, Blkidx, nil),
                            F2ref = al_nth(4, Mb_1),
                            I0 = al_nth(5, Mb_1),
                            V2Dead_1 = xa_air_sbb_no_escape_p(Blocks, 0, Nb, al_put(#{}, B2id, true), al_put(#{}, V2nm_1, true)),
                            Lkey = (Ln ++ ":" ++ al_str(K)),
                            Hit = maps:get(Lkey, LimM, nil),
                            LmNm = case (not (Hit =:= nil orelse Hit =:= [])) of
                                true -> Hit;
                                false -> xa_air_opt_loop_fresh_blk(("_r1l_" ++ Ln ++ "_"), "", K, Vt, Taken)
                            end,
                            GeNm = case (not (Hit =:= nil orelse Hit =:= [])) of
                                true -> nil;
                                false -> xa_air_opt_loop_fresh_blk(("_r1g_" ++ Ln ++ "_"), "", K, Vt, al_put(Taken, LmNm, true))
                            end,
                            DmNm = case (not (Hit =:= nil orelse Hit =:= [])) of
                                true -> nil;
                                false ->
                                    xa_air_opt_loop_fresh_blk(
                                        ("_r1d_" ++ Ln ++ "_"),
                                        "",
                                        K,
                                        Vt,
                                        al_put(al_put(Taken, LmNm, true), GeNm, true)
                                    )
                            end,
                            Tk0 = case (not (Hit =:= nil orelse Hit =:= [])) of
                                true -> Taken;
                                false -> al_put(al_put(al_put(Taken, LmNm, true), GeNm, true), DmNm, true)
                            end,
                            CfNm = xa_air_opt_loop_fresh_blk(("_r1f_" ++ al_str(B) ++ "_"), "", K, Vt, Tk0),
                            CsNm = xa_air_opt_loop_fresh_blk(("_r1s_" ++ al_str(B) ++ "_"), "", K, Vt, al_put(Tk0, CfNm, true)),
                            BsNm = xa_air_opt_loop_fresh_blk(
                                ("r1bw_sl_" ++ al_str(B) ++ "_"),
                                "",
                                K,
                                Blkidx,
                                al_put(al_put(Tk0, CfNm, true), CsNm, true)
                            ),
                            Tk1 = al_put(al_put(al_put(Tk0, CfNm, true), CsNm, true), BsNm, true),
                            Ex = case (not (Hit =:= nil orelse Hit =:= [])) of
                                true -> nil;
                                false ->
                                    [
                                        xa_air_mk_inst([[GeNm, "b1"]], "l.uge", [[var, Ln], ['imm-i', K]], nil, nil, nil),
                                        xa_air_mk_inst([[DmNm, "i64"]], "l.sub", [[var, Ln], ['imm-i', K]], nil, nil, nil),
                                        xa_air_mk_inst([[LmNm, "i64"]], "l.select", [[var, GeNm], [var, DmNm], ['imm-i', 0]], nil, nil, nil)
                                    ]
                            end,
                            Db = maps:get(Ln, LenM, nil),
                            InsM1 = case (Ex =:= nil orelse Ex =:= []) of
                                true -> InsM;
                                false -> al_put(InsM, Db, al_cons(al_cons(Ln, Ex), maps:get(Db, InsM, nil)))
                            end,
                            Nlast_1 = xa_air_mk_inst(
                                [[CfNm, "b1"]],
                                "l.ult",
                                [[var, X_1], [var, LmNm]],
                                xa_air_inst_facts(Last),
                                xa_air_inst_src(Last),
                                xa_air_inst_attrs(Last)
                            ),
                            Ninsts_1 = xa_air_list_to_vec(lists:reverse(al_cons(Nlast_1, xa_air_opt_gvn_prefix(Insts, 0, al_wrap((N - 1)), nil)))),
                            Ntm_1 = xa_air_mk_term(
                                "br",
                                [[var, CfNm], ['blk-ref', B3nm, nil], ['blk-ref', BsNm, nil]],
                                xa_air_term_src(Tm),
                                xa_air_term_attrs(Tm)
                            ),
                            Nblk_1 = xa_air_mk_blk(
                                B,
                                xa_air_blk_name(Blk),
                                xa_air_blk_params(Blk),
                                Ninsts_1,
                                Ntm_1,
                                xa_air_blk_attrs(Blk)
                            ),
                            Sins = xa_air_mk_inst([[CsNm, "b1"]], "l.ult", [[var, X_1], [var, Ln]], nil, nil, nil),
                            Stm = xa_air_mk_term(
                                "br",
                                [[var, CsNm], F2ref, al_nth(2, Tas)],
                                xa_air_term_src(Tm),
                                xa_air_term_attrs(Tm)
                            ),
                            Sblk = xa_air_mk_blk(-1, BsNm, nil, xa_air_list_to_vec([Sins]), Stm, ["cold"]),
                            PreM1 = case al_truthy(V2Dead_1) of
                                true -> PreM;
                                false -> al_put(PreM, B3id_1, [I0])
                            end,
                            xa_air_r1_bce_scan(
                                Blocks,
                                al_wrap((B + 1)),
                                Nb,
                                Blkidx,
                                Idom,
                                PredCnt,
                                LenM,
                                DefM,
                                Vt,
                                Tk1,
                                case (Hit =:= nil orelse Hit =:= []) of
                                    true -> al_put(LimM, Lkey, LmNm);
                                    false -> LimM
                                end,
                                InsM1,
                                PreM1,
                                al_put(SkipM, B2id, true),
                                al_put(Edits, B, Nblk_1),
                                al_cons(Sblk, Extra),
                                true
                            );
                            false -> xa_air_r1_bce_scan(
                                Blocks,
                                al_wrap((B + 1)),
                                Nb,
                                Blkidx,
                                Idom,
                                PredCnt,
                                LenM,
                                DefM,
                                Vt,
                                Taken,
                                LimM,
                                InsM,
                                PreM,
                                SkipM,
                                Edits,
                                Extra,
                                Chg
                            )
                        end
                    end
            end
    end.

% local
% -spec xa_air_r1_bce_merge(list(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_air_r1_bce_merge(Blocks, B, Nb, Edits, InsM, PreM, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            B0 = case maps:is_key(B, Edits) of
                true -> maps:get(B, Edits, nil);
                false -> al_at(Blocks, B)
            end,
            Ps = maps:get(B, InsM, nil),
            Pr = maps:get(B, PreM, nil),
            I0 = case (Ps =:= nil orelse Ps =:= []) of
                true -> xa_air_blk_insts(B0);
                false -> xa_air_bp_apply_ins(xa_air_blk_insts(B0), Ps)
            end,
            I1 = case (Pr =:= nil orelse Pr =:= []) of
                true -> I0;
                false -> xa_air_r1_prepend_vec(Pr, I0, 0, al_len(I0), lists:reverse(Pr))
            end,
            B1 = case ((Ps =:= nil orelse Ps =:= []) andalso (Pr =:= nil orelse Pr =:= [])) of
                true -> B0;
                false ->
                    xa_air_mk_blk(
                        xa_air_blk_id(B0),
                        xa_air_blk_name(B0),
                        xa_air_blk_params(B0),
                        I1,
                        xa_air_blk_term(B0),
                        xa_air_blk_attrs(B0)
                    )
            end,
            xa_air_r1_bce_merge(Blocks, al_wrap((B + 1)), Nb, Edits, InsM, PreM, al_cons(B1, Acc))
    end.

%% Public entry R1-C: Consecutive const-ult + different-fallback `(x <u len) && (x+d <u len)` BCE window merge.
xa_air_opt_r1_bce_win_fn(Fn) ->
    case (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) of
        true -> Fn;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            case (Nb < 3) of
                true -> Fn;
                false ->
                    Blkidx = xa_air_fn_blkidx(Fn),
                    Vt = xa_air_fn_valtbl(Fn),
                    Idom = al_nth(2, xa_air_opt_blks_pri(Blocks, Blkidx)),
                    LenM = xa_air_bp_objlen_def_blk(Blocks, 0, Nb, Vt, #{}),
                    Sc = xa_air_r1_scan_blks(Blocks, 0, Nb, #{}, #{}, #{}, #{}),
                    PredCnt = xa_air_opt_l_dp_pred_counts(Blocks, 0, Nb, Blkidx, #{}),
                    R = xa_air_r1_bce_scan(
                        Blocks,
                        0,
                        Nb,
                        Blkidx,
                        Idom,
                        PredCnt,
                        LenM,
                        al_nth(0, Sc),
                        Vt,
                        #{},
                        #{},
                        #{},
                        #{},
                        #{},
                        #{},
                        nil,
                        nil
                    ),
                    case (not al_truthy(al_nth(4, R))) of
                        true -> Fn;
                        false ->
                            Mblks = xa_air_r1_bce_merge(Blocks, 0, Nb, al_nth(0, R), al_nth(1, R), al_nth(2, R), nil),
                            Ex = lists:reverse(al_nth(3, R)),
                            Fblks = case (Ex =:= nil orelse Ex =:= []) of
                                true -> Mblks;
                                false -> xa_air_opt_l_append_blks(Mblks, 0, Nb, Ex, nil)
                            end,
                            xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(Fn, Fblks))
                    end
            end
    end.

%% True when attribute list `attrs` binds `key` to value `val`.
xa_air_v_attr_eq_p(Attrs, Key, Val) ->
    R = xa_air_v_get_attr(Attrs, Key),
    ((is_list(R) andalso R =/= []) andalso (al_cdr(R) =:= Val)).

%% True when instruction vector `iv[i..n)` references SSA variable `v`.
% local
% -spec xa_air_r1_vec_has_p(list(), integer(), integer(), any()) -> any().
xa_air_r1_vec_has_p(Iv, I, N, V) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_uiv2_ops_has_p(xa_air_inst_args(al_at(Iv, I)), V)) of
            true -> true;
            false -> xa_air_r1_vec_has_p(Iv, al_wrap((I + 1)), N, V)
        end
    end.

%% True when block `blk` has no successors and does not reference `v` in its instructions or terminator.
% local
xa_air_r1_blk_dead_trap_p(Blk, V) ->
    Tm = xa_air_blk_term(Blk),
    Iv = xa_air_blk_insts(Blk),
    ((not (Tm =:= nil orelse Tm =:= [])) andalso
        (al_str(xa_air_term_op(Tm)) =:= "trap") andalso
        (not al_truthy(xa_air_uiv2_ops_has_p(xa_air_term_args(Tm), V))) andalso
        (not al_truthy(xa_air_r1_vec_has_p(Iv, 0, al_len(Iv), V)))).

%% True when `v` is used inside `insts[i..n)` ONLY by instruction `and-ins` (`l.and v 7`).
% local
% -spec xa_air_r1_only_and_use_p(list(), integer(), integer(), any(), any()) -> any().
xa_air_r1_only_and_use_p(Insts, I, N, V, AndIns) ->
    case (I >= N) of
        true -> true;
        false ->
            Ins = al_at(Insts, I),
            case ((Ins =:= AndIns) orelse (not al_truthy(xa_air_uiv2_ops_has_p(xa_air_inst_args(Ins), V)))) of
                true -> xa_air_r1_only_and_use_p(Insts, al_wrap((I + 1)), N, V, AndIns);
                false -> nil
            end
    end.

%% Seed `m8-m` from dominating tag-0 entry guards `(br (l.eq (l.and v 7) 0) T trap_blk)` in handler-free functions
%% where `v` and `t1 = (l.and v 7)` are defined in `b`, `t1` has single use (`ucnt[t1] == 1`, consumed only by `ci`),
%% and `v` is never used in `b` (except `l.and v 7`), in `b`'s terminator, or in the terminal trap block `trap_blk`.
% -spec xa_air_r1_seed_m8_guards(list(), integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_r1_seed_m8_guards(Blocks, B, Nb, Blkidx, DefM, DefbM, Ucnt, M8M) ->
    case ((B >= Nb) orelse ((B =:= 0) andalso al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb)))) of
        true -> M8M;
        false ->
            Blk = al_at(Blocks, B),
            Tm = xa_air_blk_term(Blk),
            Tas = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "br")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            Ok0 = ((xa_list_len(Tas) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Tas)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, Tas)) =:= 'blk-ref') andalso
                (xa_air_v_op_tag(al_nth(2, Tas)) =:= 'blk-ref')),
            Ci = case al_truthy(Ok0) of
                true -> maps:get(xa_air_v_op_arg1(al_nth(0, Tas)), DefM, nil);
                false -> nil
            end,
            Cop = case (Ci =:= nil orelse Ci =:= []) of
                true -> "";
                false -> al_str(xa_air_inst_op(Ci))
            end,
            Cas = case (Ci =:= nil orelse Ci =:= []) of
                true -> nil;
                false -> xa_air_inst_args(Ci)
            end,
            IsEq = (((Cop =:= "l.eq") orelse (Cop =:= "l.ne")) andalso
                (xa_list_len(Cas) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, Cas)) =:= var) andalso
                (al_nth(1, Cas) =:= ['imm-i', 0])),
            Ai = case al_truthy(IsEq) of
                true -> maps:get(xa_air_v_op_arg1(al_nth(0, Cas)), DefM, nil);
                false -> nil
            end,
            Aas = case ((not (Ai =:= nil orelse Ai =:= [])) andalso (al_str(xa_air_inst_op(Ai)) =:= "l.and")) of
                true -> xa_air_inst_args(Ai);
                false -> nil
            end,
            V = case ((xa_list_len(Aas) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, Aas)) =:= var) andalso
                (al_nth(1, Aas) =:= ['imm-i', 7])) of
                true -> xa_air_v_op_arg1(al_nth(0, Aas));
                false -> nil
            end,
            T1 = case (V =:= nil orelse V =:= []) of
                true -> nil;
                false -> xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ai)))
            end,
            Fref = case (Cop =:= "l.eq") of
                true -> al_nth(2, Tas);
                false -> al_nth(1, Tas)
            end,
            Fid = case (V =:= nil orelse V =:= []) of
                true -> nil;
                false -> maps:get(xa_air_v_op_arg1(Fref), Blkidx, nil)
            end,
            Dp = case (V =:= nil orelse V =:= []) of
                true -> nil;
                false -> maps:get(V, DefbM, nil)
            end,
            Tdp = case (T1 =:= nil orelse T1 =:= []) of
                true -> nil;
                false -> maps:get(T1, DefbM, nil)
            end,
            Iv = xa_air_blk_insts(Blk),
            Cand = case (not (Fid =:= nil orelse Fid =:= [])) of
                true ->
                    case (is_list(Dp) andalso Dp =/= []) of
                        true ->
                            case (al_car(Dp) =:= B) of
                                true ->
                                    case (is_list(Tdp) andalso Tdp =/= []) of
                                        true ->
                                            case (al_car(Tdp) =:= B) of
                                                true ->
                                                    case al_truthy(xa_air_r1_blk_dead_trap_p(al_at(Blocks, Fid), V)) of
                                                        true ->
                                                            case (not al_truthy(xa_air_uiv2_ops_has_p(Tas, V))) of
                                                                true ->
                                                                    xa_air_r1_only_and_use_p(Iv, 0, al_len(Iv), V, Ai);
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
            Ucnt1 = case (al_truthy(Cand) andalso (Ucnt =:= nil orelse Ucnt =:= [])) of
                true -> al_car(xa_air_r1_ucnt_blks(Blocks, 0, Nb, #{}, #{}));
                false -> Ucnt
            end,
            M1 = case (al_truthy(Cand) andalso (maps:get(T1, Ucnt1, nil) =:= 1)) of
                true -> al_put(M8M, V, true);
                false -> M8M
            end,
            xa_air_r1_seed_m8_guards(Blocks, al_wrap((B + 1)), Nb, Blkidx, DefM, DefbM, Ucnt1, M1)
    end.

%% Record a signed `<` fact (`vx < bound`) at single-pred branch target `tb` into `lt-m` when `bound` is a valid upper bound.
% -spec xa_air_r1_lt_rec(any(), any(), any(), any(), integer(), any(), any(), any(), any()) -> any().
xa_air_r1_lt_rec(Op, A0, A1, Cattrs, Tb, Vt, M8M, SwM, LtM) ->
    Swp = ((Op =:= "l.gt") orelse (Op =:= "l.le")),
    Lo = case al_truthy(Swp) of
        true -> A1;
        false -> A0
    end,
    Hi = case al_truthy(Swp) of
        true -> A0;
        false -> A1
    end,
    HiFix = xa_air_v_attr_eq_p(
        Cattrs,
        case al_truthy(Swp) of
            true -> "k0";
            false -> "k1"
        end,
        "fix"
    ),
    case (not (xa_air_v_op_tag(Lo) =:= var)) of
        true -> LtM;
        false ->
            Vx = xa_air_v_op_arg1(Lo),
            case (not (al_str(xa_air_v_val_type(Vx, Vt)) =:= "i64")) of
                true -> LtM;
                false -> case (xa_air_v_op_tag(Hi) =:= var) of
                    true -> Vy = xa_air_v_op_arg1(Hi),
                    case ((al_str(xa_air_v_val_type(Vy, Vt)) =:= "i64") andalso
                        (al_truthy(HiFix) orelse maps:is_key(Vy, M8M) orelse (xa_air_r1_op_sw([var, Vy], SwM) =< 61))) of
                        true -> al_put(LtM, Vx, al_cons(al_cons(Tb, Vy), maps:get(Vx, LtM, nil)));
                        false -> LtM
                    end;
                    false -> case (xa_air_v_op_tag(Hi) =:= 'imm-i') of
                        true -> Kv = xa_air_v_op_arg1(Hi),
                        case (is_number(Kv) andalso (not is_float(Kv)) andalso (Kv =< 9223372036854775800)) of
                            true -> al_put(LtM, Vx, al_cons([Tb | al_cons(imm, Kv)], maps:get(Vx, LtM, nil)));
                            false -> LtM
                        end;
                        false -> LtM
                    end
                end
            end
    end.

%% True when constant upper bound `kv` on `x < kv` (raw) or `8*x < kv` (tagged) proves `x + k <= 2^60 - 1`.
% -spec xa_air_r1_lt_imm_ok_p(any(), integer(), any()) -> any().
xa_air_r1_lt_imm_ok_p(Kv, K, RawP) ->
    Lim = al_wrap((1152921504606846975 - al_wrap((K - 1)))),
    case al_truthy(RawP) of
        true -> (Kv =< Lim);
        false -> ((al_mod(Kv, 8) == 0) andalso (Kv =< (Lim * 8)))
    end.

%% Derive `(lt-m . ge0-m)` refinements along single-pred edge `from -> tgt` of `br c T F` for shift factoring,
%% including tagged `(l.lt (l.shl x 3) b)` comparisons where `b` has `(attr k1 "fix")` and constant fixnum bounds.
xa_air_opt_sf_edge_lt_ex(Ci, Pol, LtM, Ge0M, F61, Shl0, LenM, AkM) ->
    case (not (is_list(Ci) andalso Ci =/= [])) of
        true -> al_cons(LtM, Ge0M);
        false ->
            Op0 = al_nth(0, Ci),
            Op = case al_truthy(Pol) of
                true -> Op0;
                false -> xa_air_opt_l_dp_neg_cmp(Op0)
            end,
            A = al_nth(1, Ci),
            B = al_nth(2, Ci),
            Cattrs = case al_pairp(al_cdr(al_cdr(al_cdr(Ci)))) of
                true -> al_nth(3, Ci);
                false -> nil
            end,
            Av = case (xa_air_v_op_tag(A) =:= var) of
                true -> xa_air_v_op_arg1(A);
                false -> nil
            end,
            Bv = case (xa_air_v_op_tag(B) =:= var) of
                true -> xa_air_v_op_arg1(B);
                false -> nil
            end,
            case ((Op =:= "l.lt") andalso
                (not (Av =:= nil orelse Av =:= [])) andalso
                (not (Bv =:= nil orelse Bv =:= [])) andalso
                maps:is_key(Av, F61) andalso
                maps:is_key(Bv, F61)) of
                true -> Lt1 = case (maps:is_key(Av, LtM) andalso (maps:get(Av, LtM, nil) >= 1)) of
                    true -> LtM;
                    false -> al_put(LtM, Av, 1)
                end,
                G1 = case maps:is_key(Av, Ge0M) of
                    true -> al_put(Ge0M, Bv, true);
                    false -> Ge0M
                end,
                al_cons(Lt1, G1);
                false -> case ((Op =:= "l.gt") andalso
                    (not (Av =:= nil orelse Av =:= [])) andalso
                    (not (Bv =:= nil orelse Bv =:= [])) andalso
                    maps:is_key(Av, F61) andalso
                    maps:is_key(Bv, F61)) of
                    true -> Lt1_1 = case (maps:is_key(Bv, LtM) andalso (maps:get(Bv, LtM, nil) >= 1)) of
                        true -> LtM;
                        false -> al_put(LtM, Bv, 1)
                    end,
                    G1_1 = case maps:is_key(Bv, Ge0M) of
                        true -> al_put(Ge0M, Av, true);
                        false -> Ge0M
                    end,
                    al_cons(Lt1_1, G1_1);
                    false -> case ((Op =:= "l.lt") andalso
                        (not (Av =:= nil orelse Av =:= [])) andalso
                        maps:is_key(Av, F61) andalso
                        (xa_air_v_op_tag(B) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(B) =< 1152921504606846975)) of
                        true -> Rem = (1152921504606846976 - xa_air_v_op_arg1(B)),
                        Hr = case (Rem > 64) of
                            true -> 64;
                            false -> case (Rem < 1) of
                                true -> 1;
                                false -> Rem
                            end
                        end,
                        Lt1_2 = case (maps:is_key(Av, LtM) andalso (maps:get(Av, LtM, nil) >= Hr)) of
                            true -> LtM;
                            false -> al_put(LtM, Av, Hr)
                        end,
                        al_cons(Lt1_2, Ge0M);
                        false -> case ((Op =:= "l.gt") andalso
                            (not (Bv =:= nil orelse Bv =:= [])) andalso
                            maps:is_key(Bv, F61) andalso
                            (xa_air_v_op_tag(A) =:= 'imm-i') andalso
                            (xa_air_v_op_arg1(A) =< 1152921504606846975)) of
                            true -> Rem_1 = (1152921504606846976 - xa_air_v_op_arg1(A)),
                            Hr_1 = case (Rem_1 > 64) of
                                true -> 64;
                                false -> case (Rem_1 < 1) of
                                    true -> 1;
                                    false -> Rem_1
                                end
                            end,
                            Lt1_3 = case (maps:is_key(Bv, LtM) andalso (maps:get(Bv, LtM, nil) >= Hr_1)) of
                                true -> LtM;
                                false -> al_put(LtM, Bv, Hr_1)
                            end,
                            al_cons(Lt1_3, Ge0M);
                            false -> case ((Op =:= "l.lt") andalso
                                (not (Av =:= nil orelse Av =:= [])) andalso
                                maps:is_key(Av, Shl0) andalso
                                al_truthy(xa_air_v_attr_eq_p(Cattrs, "k1", "fix"))) of
                                true -> S0 = maps:get(Av, Shl0, nil),
                                case ((al_cdr(S0) =:= 3) andalso
                                    (xa_air_v_op_tag(al_car(S0)) =:= var) andalso
                                    maps:is_key(xa_air_v_op_arg1(al_car(S0)), F61)) of
                                    true ->
                                        Xv = xa_air_v_op_arg1(al_car(S0)),
                                        Lt1_4 = case (maps:is_key(Xv, LtM) andalso (maps:get(Xv, LtM, nil) >= 1)) of
                                            true -> LtM;
                                            false -> al_put(LtM, Xv, 1)
                                        end,
                                        al_cons(Lt1_4, Ge0M);
                                    false -> al_cons(LtM, Ge0M)
                                end;
                                false -> case ((Op =:= "l.gt") andalso
                                    (not (Bv =:= nil orelse Bv =:= [])) andalso
                                    maps:is_key(Bv, Shl0) andalso
                                    al_truthy(xa_air_v_attr_eq_p(Cattrs, "k0", "fix"))) of
                                    true -> S1 = maps:get(Bv, Shl0, nil),
                                    case ((al_cdr(S1) =:= 3) andalso
                                        (xa_air_v_op_tag(al_car(S1)) =:= var) andalso
                                        maps:is_key(xa_air_v_op_arg1(al_car(S1)), F61)) of
                                        true ->
                                            Xv_1 = xa_air_v_op_arg1(al_car(S1)),
                                            Lt1_5 = case (maps:is_key(Xv_1, LtM) andalso (maps:get(Xv_1, LtM, nil) >= 1)) of
                                                true -> LtM;
                                                false -> al_put(LtM, Xv_1, 1)
                                            end,
                                            al_cons(Lt1_5, Ge0M);
                                        false -> al_cons(LtM, Ge0M)
                                    end;
                                    false -> case ((Op =:= "l.ult") andalso
                                        (not (Av =:= nil orelse Av =:= [])) andalso
                                        (not (Bv =:= nil orelse Bv =:= [])) andalso
                                        maps:is_key(Bv, LenM)) of
                                        true -> Lt1_6 = case (maps:is_key(Av, LtM) andalso (maps:get(Av, LtM, nil) >= 1)) of
                                            true -> LtM;
                                            false -> al_put(LtM, Av, 1)
                                        end,
                                        G1_2 = al_put(Ge0M, Av, true),
                                        Ak = maps:get(Av, AkM, nil),
                                        case ((is_list(Ak) andalso Ak =/= []) andalso maps:is_key(al_car(Ak), F61)) of
                                            true ->
                                                Mx = al_wrap((al_cdr(Ak) + 1)),
                                                al_cons(case (maps:is_key(al_car(Ak), Lt1_6) andalso (maps:get(al_car(Ak), Lt1_6, nil) >= Mx)) of
    true -> Lt1_6;
    false -> al_put(Lt1_6, al_car(Ak), Mx)
end, G1_2);
                                            false -> al_cons(Lt1_6, G1_2)
                                        end;
                                        false -> al_cons(LtM, Ge0M)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% True when every `(key . blk-ref)` pair in `arms` branches to the exact same `tref` (distinct from `dref`).
% local
xa_air_opt_af_same_tgt_p(Arms, Tref) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> true;
        false -> case (al_cdr(al_car(Arms)) =:= Tref) of
            true -> xa_air_opt_af_same_tgt_p(al_cdr(Arms), Tref);
            false -> nil
        end
    end.

%% Return the last key of non-empty ascending sorted `arms`.
% local
xa_air_opt_af_last_key(Arms) ->
    case al_null(al_cdr(Arms)) of
        true -> al_car(al_car(Arms));
        false -> xa_air_opt_af_last_key(al_cdr(Arms))
    end.

%% True when every key in `arms` is an exact multiple of 8 (tagged fixnum constants).
% local
xa_air_opt_af_all_m8_p(Arms) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> true;
        false -> case (al_mod(al_car(al_car(Arms)), 8) == 0) of
            true -> xa_air_opt_af_all_m8_p(al_cdr(Arms));
            false -> nil
        end
    end.

%% True when `i64` `scrut` is proven tag-0 (multiple of 8) from its defining instruction in `fdef` and `vt`.
% local
xa_air_opt_af_scrut_m8_p(Scrut, Fdef, Vt) ->
    Ins = maps:get(Scrut, Fdef, nil),
    case (Ins =:= nil orelse Ins =:= []) of
        true -> nil;
        false ->
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            case ((Op =:= "l.val.bits") andalso
                (xa_list_len(As) =:= 1) andalso
                (xa_air_v_op_tag(al_nth(0, As)) =:= var)) of
                true -> xa_air_opt_tags_has_p(xa_air_v_val_facts(xa_air_v_op_arg1(al_nth(0, As)), Vt), "fix");
                false -> case ((Op =:= "l.shl") andalso
                    (xa_list_len(As) =:= 2) andalso
                    (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i')) of
                    true -> K = xa_air_v_op_arg1(al_nth(1, As)),
                    (is_number(K) andalso (K >= 3) andalso (K =< 60));
                    false -> nil
                end
            end
    end.

%% Compute exact `2^e` (`0 <= e <= 63`) via arbitrary-precision doubling (Stage-0 safe, never wraps at 61 bits).
% local
% -spec xa_air_opt_af_pow2(integer(), any()) -> any().
xa_air_opt_af_pow2(E, Acc) ->
    case (E =< 0) of
        true -> Acc;
        false -> xa_air_opt_af_pow2(al_wrap((E - 1)), (Acc * 2))
    end.

%% Build exact unsigned 64-bit membership bitmask over sorted unique keys `arms` shifted by `(k/scale) - lo`.
% local
xa_air_opt_af_build_mask(Arms, Lo, Scale, Acc) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true ->
            case (Acc >= 9223372036854775808) of
                true -> (Acc - 18446744073709551616);
                false -> Acc
            end;
        false ->
            K0 = al_car(al_car(Arms)),
            K = case (Scale =:= 8) of
                true -> al_div(K0, 8);
                false -> K0
            end,
            Bit = (K - Lo),
            xa_air_opt_af_build_mask(al_cdr(Arms), Lo, Scale, (Acc + xa_air_opt_af_pow2(Bit, 1)))
    end.

%% True when loop bound `lim` is proven tag-0 (multiple of 8) either from its def or from `(attr k0/k1 "fix")` on `gbid`'s guard.
% -spec xa_air_opt_tag0_lim_p(any(), integer(), any()) -> any().
xa_air_opt_tag0_lim_p(Lim, Gbid, Fx) ->
    case al_truthy(xa_air_opt_tag0_i64_p(Lim, Fx)) of
        true -> true;
        false -> case (not al_truthy(xa_air_opt_licm_var_p(Lim))) of
            true -> nil;
            false -> Blk = al_at(al_at(Fx, 0), Gbid),
            Tm = xa_air_blk_term(Blk),
            Tas = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "br")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            Cn = case ((is_list(Tas) andalso Tas =/= []) andalso (xa_air_v_op_tag(al_nth(0, Tas)) =:= var)) of
                true -> xa_air_v_op_arg1(al_nth(0, Tas));
                false -> nil
            end,
            case (Cn =:= nil orelse Cn =:= []) of
                true -> nil;
                false ->
                    Ci = xa_air_opt_loop_def(Cn, Fx),
                    case (Ci =:= nil orelse Ci =:= []) of
                        true -> nil;
                        false ->
                            As = xa_air_inst_args(Ci),
                            At = xa_air_inst_attrs(Ci),
                            case (xa_list_len(As) =:= 2) of
                                true ->
                                    case case (al_nth(0, As) =:= Lim) of true -> xa_air_v_attr_eq_p(At, "k0", "fix"); false -> nil end of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case (al_nth(1, As) =:= Lim) of true -> xa_air_v_attr_eq_p(At, "k1", "fix"); false -> nil end
                                    end;
                                false -> nil
                            end
                    end
            end
        end
    end.

%% Check whether sorted `arms` (`len >= 3`) folds into a 1-branch 64-bit bitmask test:
%% returns `(list lo span mask scale tref need-tag)` or nil.
xa_air_opt_l_af_bmask_info(Arms, Dref, Scrut, Fdef, Vt) ->
    case ((xa_list_len(Arms) < 3) orelse (Arms =:= nil orelse Arms =:= [])) of
        true -> nil;
        false ->
            Tref = al_cdr(al_car(Arms)),
            case ((Tref =:= Dref) orelse (not al_truthy(xa_air_opt_af_same_tgt_p(al_cdr(Arms), Tref)))) of
                true -> nil;
                false ->
                    Kmin = al_car(al_car(Arms)),
                    Kmax = xa_air_opt_af_last_key(Arms),
                    RawOk = ((Kmax - Kmin) < 64),
                    M8Ok = case (not al_truthy(RawOk)) of
                        true ->
                            case al_truthy(xa_air_opt_af_all_m8_p(Arms)) of
                                true ->
                                    (al_div((Kmax - Kmin), 8) < 64);
                                false -> nil
                            end;
                        false -> nil
                    end,
                    case ((not al_truthy(RawOk)) andalso (not al_truthy(M8Ok))) of
                        true -> nil;
                        false ->
                            Scale = case al_truthy(RawOk) of
                                true -> 1;
                                false -> 8
                            end,
                            NeedTag = case al_truthy(M8Ok) of
                                true ->
                                    (not al_truthy(xa_air_opt_af_scrut_m8_p(Scrut, Fdef, Vt)));
                                false -> nil
                            end,
                            Umin = case al_truthy(RawOk) of
                                true -> Kmin;
                                false -> al_div(Kmin, 8)
                            end,
                            Umax = case al_truthy(RawOk) of
                                true -> Kmax;
                                false -> al_div(Kmax, 8)
                            end,
                            Lo = case ((Umin >= 0) andalso (Umax =< 62)) of
                                true -> 0;
                                false -> Umin
                            end,
                            Span = (Umax - Lo),
                            Mask = xa_air_opt_af_build_mask(Arms, Lo, Scale, 0),
                            [Lo, Span, Mask, Scale, Tref, NeedTag]
                    end
            end
    end.

%% Emit 64-bit bitmask membership test `(d <=u span) && (((mask >> d) & 1) != 0)` with exact `(scrut & 7) == 0` guard
%% folded into `d = (u - lo) | ((scrut & 7) << 6)` when `need-tag` is set: 1-block `l.select` on AArch64/Wasm (`lsr+cmp+csel+tbnz`)
%% and 2-block range-guarded bitmask on x86-64 (skips `shr %cl` on out-of-range bytes and avoids `mov $0` + `cmova`).
xa_air_opt_l_af_bmask_emit(Scrut, Bm, Dref, Src, Vt, Bi, Nbid, TwoBlkP) ->
    Lo = al_nth(0, Bm),
    Span = al_nth(1, Bm),
    Mask = al_nth(2, Bm),
    Scale = al_nth(3, Bm),
    Tref = al_nth(4, Bm),
    NeedTag = al_nth(5, Bm),
    Fu = case (Scale =:= 8) of
        true -> xa_air_opt_l_af_fresh("_afm_", 0, Vt, #{});
        false -> [Scrut, 0, #{}]
    end,
    Uv = al_nth(0, Fu),
    Vk1 = al_nth(1, Fu),
    Vu1 = al_nth(2, Fu),
    Iu = case (Scale =:= 8) of
        true -> [xa_air_mk_inst([[Uv, "i64"]], "l.sar", [[var, Scrut], ['imm-i', 3]], nil, Src, nil)];
        false -> nil
    end,
    Fd = case (Lo == 0) of
        true -> [Uv, Vk1, Vu1];
        false -> xa_air_opt_l_af_fresh("_afm_", Vk1, Vt, Vu1)
    end,
    Dv0 = al_nth(0, Fd),
    Vk2 = al_nth(1, Fd),
    Vu2 = al_nth(2, Fd),
    Id = case (Lo == 0) of
        true -> nil;
        false -> [xa_air_mk_inst([[Dv0, "i64"]], "l.sub", [[var, Uv], ['imm-i', Lo]], nil, Src, nil)]
    end,
    Ft1 = case al_truthy(NeedTag) of
        true -> xa_air_opt_l_af_fresh("_afm_", Vk2, Vt, Vu2);
        false -> [nil, Vk2, Vu2]
    end,
    Ft2 = case al_truthy(NeedTag) of
        true -> xa_air_opt_l_af_fresh("_afm_", al_nth(1, Ft1), Vt, al_nth(2, Ft1));
        false -> [nil, al_nth(1, Ft1), al_nth(2, Ft1)]
    end,
    Ft3 = case al_truthy(NeedTag) of
        true -> xa_air_opt_l_af_fresh("_afm_", al_nth(1, Ft2), Vt, al_nth(2, Ft2));
        false -> [Dv0, al_nth(1, Ft2), al_nth(2, Ft2)]
    end,
    Dv = al_nth(0, Ft3),
    Itg = case al_truthy(NeedTag) of
        true ->
            [
                xa_air_mk_inst([[al_nth(0, Ft1), "i64"]], "l.and", [[var, Scrut], ['imm-i', 7]], nil, Src, nil),
                xa_air_mk_inst(
                    [[al_nth(0, Ft2), "i64"]],
                    "l.shl",
                    [[var, al_nth(0, Ft1)], ['imm-i', 6]],
                    nil,
                    Src,
                    nil
                ),
                xa_air_mk_inst([[Dv, "i64"]], "l.or", [[var, Dv0], [var, al_nth(0, Ft2)]], nil, Src, nil)
            ];
        false -> nil
    end,
    Pref = xa_append_fast(Iu, xa_append_fast(Id, Itg)),
    Fs = xa_air_opt_l_af_fresh("_afm_", al_nth(1, Ft3), Vt, al_nth(2, Ft3)),
    Sv = al_nth(0, Fs),
    Fr = xa_air_opt_l_af_fresh("_afm_", al_nth(1, Fs), Vt, al_nth(2, Fs)),
    Rv = al_nth(0, Fr),
    Fb = xa_air_opt_l_af_fresh("_afm_", al_nth(1, Fr), Vt, al_nth(2, Fr)),
    Bv = al_nth(0, Fb),
    Fc = xa_air_opt_l_af_fresh("_afm_", al_nth(1, Fb), Vt, al_nth(2, Fb)),
    Cv = al_nth(0, Fc),
    case al_truthy(TwoBlkP) of
        true ->
            Mb = xa_air_opt_l_af_fresh_blk(0, Bi, #{}),
            Mnm = al_nth(0, Mb),
            IsRg = xa_air_mk_inst([[Rv, "b1"]], "l.ule", [[var, Dv], ['imm-i', Span]], nil, Src, nil),
            Rtm = xa_air_mk_term("br", [[var, Rv], ['blk-ref', Mnm, nil], Dref], Src, nil),
            IsSh = xa_air_mk_inst([[Sv, "i64"]], "l.shr", [['imm-i', Mask], [var, Dv]], nil, Src, nil),
            IsBt = xa_air_mk_inst([[Bv, "i64"]], "l.and", [[var, Sv], ['imm-i', 1]], nil, Src, nil),
            IsHt = xa_air_mk_inst([[Cv, "b1"]], "l.ne", [[var, Bv], ['imm-i', 0]], nil, Src, nil),
            Mtm = xa_air_mk_term("br", [[var, Cv], Tref, Dref], Src, nil),
            Mblk = xa_air_mk_blk(Nbid, Mnm, nil, xa_air_list_to_vec([IsSh, IsBt, IsHt]), Mtm, nil),
            [xa_append_fast(Pref, [IsRg]), Rtm, [Mblk]];
        false ->
            Fl = xa_air_opt_l_af_fresh("_afm_", al_nth(1, Fc), Vt, al_nth(2, Fc)),
            Lv = al_nth(0, Fl),
            IsSh_1 = xa_air_mk_inst([[Sv, "i64"]], "l.shr", [['imm-i', Mask], [var, Dv]], nil, Src, nil),
            IsRg_1 = xa_air_mk_inst([[Rv, "b1"]], "l.ule", [[var, Dv], ['imm-i', Span]], nil, Src, nil),
            IsSl = xa_air_mk_inst([[Lv, "i64"]], "l.select", [[var, Rv], [var, Sv], ['imm-i', 0]], nil, Src, nil),
            IsBt_1 = xa_air_mk_inst([[Bv, "i64"]], "l.and", [[var, Lv], ['imm-i', 1]], nil, Src, nil),
            IsHt_1 = xa_air_mk_inst([[Cv, "b1"]], "l.ne", [[var, Bv], ['imm-i', 0]], nil, Src, nil),
            Tm = xa_air_mk_term("br", [[var, Cv], Tref, Dref], Src, nil),
            [xa_append_fast(Pref, [IsSh_1, IsRg_1, IsSl, IsBt_1, IsHt_1]), Tm, nil]
    end.

%% Rewrite header-only `hsub` substitutions on `hiv` (never touching blocks not dominated by `pre-b`).
% -spec xa_air_uiv2_sub_hiv(list(), integer(), integer(), any(), any()) -> any().
xa_air_uiv2_sub_hiv(Iv, I, N, Hsub, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ins = al_at(Iv, I),
            Nargs = xa_air_opt_subst_ops(xa_air_inst_args(Ins), Hsub, nil),
            xa_air_uiv2_sub_hiv(
                Iv,
                al_wrap((I + 1)),
                N,
                Hsub,
                al_cons(xa_air_mk_inst(
                    xa_air_inst_dsts(Ins),
                    xa_air_inst_op(Ins),
                    Nargs,
                    xa_air_inst_facts(Ins),
                    xa_air_inst_src(Ins),
                    xa_air_inst_attrs(Ins)
                ), Acc)
            )
    end.

%% Scan header `iv[i..n)` for compares against loop-invariant `i64` operands proven tag-0 via `(attr k0/k1 "fix")`
%% (defined outside `hbid` and dominating `pre-b`), hoisting `(l.sar ov 3); (l.shl _ 3)` into `pre-b` for cmp untagging.
% -spec xa_air_uiv2_hoist_inv_cmp(list(), integer(), integer(), integer(), integer(), any(), any(), any(), integer(), any(), any(), any()) -> any().
xa_air_uiv2_hoist_inv_cmp(Iv, I, N, PreB, Hbid, Valtbl, Idom, ShlByP, Tid, Adds, Hsub, Seen) ->
    case (I >= N) of
        true -> [Adds, Hsub, Tid];
        false ->
            Ins = al_at(Iv, I),
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            At = xa_air_inst_attrs(Ins),
            CmpP = ((xa_list_len(As) =:= 2) andalso
                ((Op =:= "l.ge") orelse
                    (Op =:= "l.lt") orelse
                    (Op =:= "l.gt") orelse
                    (Op =:= "l.le") orelse
                    (Op =:= "l.eq") orelse
                    (Op =:= "l.ne"))),
            case (not al_truthy(CmpP)) of
                true ->
                    xa_air_uiv2_hoist_inv_cmp(
                        Iv,
                        al_wrap((I + 1)),
                        N,
                        PreB,
                        Hbid,
                        Valtbl,
                        Idom,
                        ShlByP,
                        Tid,
                        Adds,
                        Hsub,
                        Seen
                    );
                false ->
                    A0 = al_nth(0, As),
                    A1 = al_nth(1, As),
                    Ov = case ((xa_air_v_op_tag(A1) =:= var) andalso
                        al_truthy(xa_air_v_attr_eq_p(At, "k1", "fix")) andalso
                        (not maps:is_key(xa_air_v_op_arg1(A1), ShlByP))) of
                        true -> xa_air_v_op_arg1(A1);
                        false -> case ((xa_air_v_op_tag(A0) =:= var) andalso
                            al_truthy(xa_air_v_attr_eq_p(At, "k0", "fix")) andalso
                            (not maps:is_key(xa_air_v_op_arg1(A0), ShlByP))) of
                            true -> xa_air_v_op_arg1(A0);
                            false -> nil
                        end
                    end,
                    case ((Ov =:= nil orelse Ov =:= []) orelse maps:is_key(Ov, Seen)) of
                        true ->
                            xa_air_uiv2_hoist_inv_cmp(
                                Iv,
                                al_wrap((I + 1)),
                                N,
                                PreB,
                                Hbid,
                                Valtbl,
                                Idom,
                                ShlByP,
                                Tid,
                                Adds,
                                Hsub,
                                Seen
                            );
                        false ->
                            Oe = xa_air_v_val_entry(Ov, Valtbl),
                            Odef = case (is_list(Oe) andalso Oe =/= []) of
                                true -> al_nth(3, Oe);
                                false -> nil
                            end,
                            Inv = case (al_str(xa_air_v_val_type(Ov, Valtbl)) =:= "i64") of
                                true ->
                                    case is_number(Odef) of
                                        true ->
                                            case (not (Odef =:= Hbid)) of true -> xa_air_v_dom_p(Odef, PreB, Idom); false -> nil end;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            case (not al_truthy(Inv)) of
                                true ->
                                    xa_air_uiv2_hoist_inv_cmp(
                                        Iv,
                                        al_wrap((I + 1)),
                                        N,
                                        PreB,
                                        Hbid,
                                        Valtbl,
                                        Idom,
                                        ShlByP,
                                        Tid,
                                        Adds,
                                        Hsub,
                                        Seen
                                    );
                                false ->
                                    F2 = xa_air_opt_fresh_var("uiv2iu_", Tid, Valtbl),
                                    Un = al_car(F2),
                                    F3 = xa_air_opt_fresh_var("uiv2is_", al_cdr(F2), Valtbl),
                                    Sn = al_car(F3),
                                    I2 = xa_air_mk_inst([[Un, "i64"]], "l.sar", [[var, Ov], ['imm-i', 3]], nil, nil, nil),
                                    I3 = xa_air_mk_inst([[Sn, "i64"]], "l.shl", [[var, Un], ['imm-i', 3]], nil, nil, nil),
                                    xa_air_uiv2_hoist_inv_cmp(
                                        Iv,
                                        al_wrap((I + 1)),
                                        N,
                                        PreB,
                                        Hbid,
                                        Valtbl,
                                        Idom,
                                        ShlByP,
                                        al_cdr(F3),
                                        [I3 | al_cons(I2, Adds)],
                                        al_put(Hsub, Ov, [var, Sn]),
                                        al_put(Seen, Ov, Sn)
                                    )
                            end
                    end
            end
    end.

%% Collect all `var` operands in `iv[i..n)` proven tag-0 via `(attr k0 "fix")` or `(attr k1 "fix")` in one O(H) pass.
% -spec xa_air_uiv2_collect_fix_ops(list(), integer(), integer(), any()) -> any().
xa_air_uiv2_collect_fix_ops(Iv, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = al_at(Iv, I),
            As = xa_air_inst_args(Ins),
            At = xa_air_inst_attrs(Ins),
            case (not (xa_list_len(As) =:= 2)) of
                true -> xa_air_uiv2_collect_fix_ops(Iv, al_wrap((I + 1)), N, M);
                false ->
                    A0 = al_nth(0, As),
                    A1 = al_nth(1, As),
                    M1 = case ((xa_air_v_op_tag(A0) =:= var) andalso al_truthy(xa_air_v_attr_eq_p(At, "k0", "fix"))) of
                        true -> al_put(M, xa_air_v_op_arg1(A0), true);
                        false -> M
                    end,
                    M2 = case ((xa_air_v_op_tag(A1) =:= var) andalso al_truthy(xa_air_v_attr_eq_p(At, "k1", "fix"))) of
                        true -> al_put(M1, xa_air_v_op_arg1(A1), true);
                        false -> M1
                    end,
                    xa_air_uiv2_collect_fix_ops(Iv, al_wrap((I + 1)), N, M2)
            end
    end.

%% Count occurrences of each bound variable name in parallel `let` binding list `bnds` in O(N).
% !unique: M: !map, -> !map
% -spec xa_o2_let_bnd_counts(any(), map()) -> map().
xa_o2_let_bnd_counts(Bnds, M) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> M;
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                al_null(al_pairp(al_cdr(B0))) orelse
                al_null(is_atom(xa_mac_bnd_var(B0)))) of
                true -> xa_o2_let_bnd_counts(al_cdr(Bnds), M);
                false ->
                    Bnm = al_str(xa_mac_bnd_var(B0)),
                    C = maps:get(Bnm, M, nil),
                    xa_o2_let_bnd_counts(
                        al_cdr(Bnds),
                        al_put(M, Bnm, case (C =:= nil orelse C =:= []) of
                            true -> 1;
                            false -> al_wrap((C + 1))
                        end)
                    )
            end
    end.

%% True when `nm` occurs more than once in `bcnt`, or occurs at all when `nm != self`.
% local
xa_o2_let_other_in_bcnt_p(Bcnt, Self, Nm) ->
    C = maps:get(Nm, Bcnt, nil),
    case (not (C =:= nil orelse C =:= [])) of
        true ->
            case (Nm =:= Self) of
                true -> (C > 1);
                false -> true
            end;
        false -> nil
    end.

%% True when no watched variable in `ws` (other than `self`) is bound by the enclosing parallel `let` (`bcnt`).
% local
xa_o2_let_watched_clean_p(Ws, Self, Bcnt) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> true;
        false -> case al_truthy(xa_o2_let_other_in_bcnt_p(Bcnt, Self, al_car(Ws))) of
            true -> nil;
            false -> xa_o2_let_watched_clean_p(al_cdr(Ws), Self, Bcnt)
        end
    end.

%% Build forward list of booleans `spure[k]` (true when every binding RHS strictly after `k` is trap-free pure).
% local
xa_o2_let_suffix_pure(Rbnds, CurPure, Shad, Acc) ->
    case (Rbnds =:= nil orelse Rbnds =:= []) of
        true -> Acc;
        false ->
            Rhs = al_nth(1, al_car(Rbnds)),
            P1 = case al_truthy(CurPure) of true -> xa_o2_trapfree_pure_p(Rhs, Shad); false -> nil end,
            xa_o2_let_suffix_pure(al_cdr(Rbnds), P1, Shad, al_cons(CurPure, Acc))
    end.

%% Single-pass O(N) collector building `(avail . cpenv)` for parallel `let` top-down body copy-prop and CSE.
% local
xa_o2_let_td_scan(Bnds, Sffi, Cex, Bcnt, Avail, Cpenv, Mset, Globs, Shad, Otenv, Ctxinfo) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(Avail, Cpenv);
        false ->
            B = al_car(Bnds),
            Bnm = al_str(xa_mac_bnd_var(B)),
            Rhs = al_nth(1, B),
            Keep = case al_pairp(al_car(B)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_o2_let_other_in_bcnt_p(Bcnt, Bnm, Bnm)
            end,
            Rnm = case al_truthy(Keep) of
                true -> nil;
                false -> xa_o2_copy_prop_sym_name(Rhs)
            end,
            CpOk = case (Keep =:= nil orelse Keep =:= []) of
                true ->
                    case al_null(xa_o2_uniq_sym_p(Rhs, Ctxinfo)) of
                        true ->
                            case al_null(xa_sb_has_p(Bnm, Mset)) of
                                true ->
                                    case al_truthy(xa_o2_copy_prop_rhs_p(Rhs, Bnm, Mset, Globs, xa_sb_has_p("t", Shad), Shad)) of
                                        true ->
                                            ((Rnm =:= nil orelse Rnm =:= []) orelse
                                                (not al_truthy(xa_o2_let_other_in_bcnt_p(Bcnt, Bnm, Rnm))));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Cpenv1 = case al_truthy(CpOk) of
                true -> al_put(Cpenv, Bnm, al_vec([Rhs, 0, Rnm, 0]));
                false -> Cpenv
            end,
            Ck = case (al_truthy(Keep) orelse al_truthy(CpOk) orelse (al_len(Cex) =:= 0)) of
                true -> nil;
                false -> xa_o2_cse_flat_key(Rhs)
            end,
            Watched = case ((Ck =:= nil orelse Ck =:= []) orelse
                (not maps:is_key(Ck, Cex)) orelse
                maps:is_key(Ck, Avail) orelse
                (Bnm =:= "nil") orelse
                (Bnm =:= "t") orelse
                (not al_null(xa_sb_has_p(Bnm, Mset))) orelse
                (not al_null(xa_sb_get(string:lowercase(Bnm), Globs)))) of
                true -> nil;
                false ->
                    Opname = al_str(al_car(Rhs)),
                    Args = al_cdr(Rhs),
                    Argc = xa_list_len(Args),
                    case ((Opname =:= Bnm) orelse
                        al_null(xa_o2_cse_op_ok_p(Opname, Args, Argc, Shad, Otenv, Mset, Ctxinfo)) orelse
                        ((not (Ctxinfo =:= nil orelse Ctxinfo =:= [])) andalso
                            (not al_null(xa_sb_get_val(Opname, al_nth(1, Ctxinfo)))) andalso
                            ((Sffi =:= nil orelse Sffi =:= []) orelse al_truthy(al_car(Sffi))))) of
                        true -> nil;
                        false ->
                            Ai = xa_o2_cse_args_info(Args, Bnm, Otenv, Shad, Mset, Globs, [Bnm, Opname]),
                            case ((not (Ai =:= nil orelse Ai =:= [])) andalso
                                al_truthy(xa_o2_let_watched_clean_p(al_cdr(Ai), Bnm, Bcnt))) of
                                true -> al_cdr(Ai);
                                false -> nil
                            end
                    end
            end,
            xa_o2_let_td_scan(
                al_cdr(Bnds),
                case (Sffi =:= nil orelse Sffi =:= []) of
                    true -> nil;
                    false -> al_cdr(Sffi)
                end,
                Cex,
                Bcnt,
                case (Watched =:= nil orelse Watched =:= []) of
                    true -> Avail;
                    false -> al_put(Avail, Ck, [Bnm, Rhs, xa_o2_cse_td_snap(Watched, #{}, nil)])
                end,
                Cpenv1,
                Mset,
                Globs,
                Shad,
                Otenv,
                Ctxinfo
            )
    end.

%% Explicit-stack symbol collector building an O(1)-lookup `!map` of all existing symbols in scope for batch SRA.
% local
xa_o2_sra_used_map_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> xa_o2_sra_used_map_loop(Rem, al_put(Acc, al_str(X), true));
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_o2_sra_used_map_loop([al_car(X) | al_cons(al_cdr(X), Rem)], Acc);
                    false -> xa_o2_sra_used_map_loop(Rem, Acc)
                end
            end
    end.

%% Allocates a fresh `__sra_<ctr>` temporary symbol disjoint from `used` (`!map`), `eshad`, `funs`, and `globs`.
% local
% -spec xa_o2_sra_fresh_sym_m(integer(), any(), any(), any(), any()) -> any().
xa_o2_sra_fresh_sym_m(Ctr, Used, Eshad, Funs, Globs) ->
    Nm = ("__sra_" ++ al_str(Ctr)),
    case (maps:is_key(Nm, Used) orelse
        (not al_null(xa_sb_has_p(Nm, Eshad))) orelse
        (not al_null(xa_sb_get(Nm, Funs))) orelse
        (not al_null(xa_sb_get(Nm, Globs))) orelse
        (not al_null(xa_sb_get(string:lowercase(Nm), Globs)))) of
        true -> xa_o2_sra_fresh_sym_m(al_wrap((Ctr + 1)), Used, Eshad, Funs, Globs);
        false -> [al_sym(Nm) | al_cons(al_wrap((Ctr + 1)), al_put(Used, Nm, true))]
    end.

%% Allocates one `__sra_<n>` binding per element in `elems`, threading `(ctr, used)` monotonically in O(1) amortized.
% local
% -spec xa_o2_sra_mk_syms_m(any(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_o2_sra_mk_syms_m(Elems, Ctr, Used, Eshad, Funs, Globs, SymsAcc, RevBnds) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> [lists:reverse(SymsAcc), RevBnds, Ctr, Used];
        false ->
            Fr = xa_o2_sra_fresh_sym_m(Ctr, Used, Eshad, Funs, Globs),
            S = al_car(Fr),
            Nctr = al_car(al_cdr(Fr)),
            Nused = al_cdr(al_cdr(Fr)),
            xa_o2_sra_mk_syms_m(
                al_cdr(Elems),
                Nctr,
                Nused,
                Eshad,
                Funs,
                Globs,
                al_cons(S, SymsAcc),
                al_cons([S, al_car(Elems)], RevBnds)
            )
    end.

%% Single-pass O(|body|) non-escape validator for all parallel-`let` SRA candidates in `cands` (`vname -> spec`).
% local
xa_o2_sra_batch_check(Stk, Cands) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (al_len(Cands) =:= 0)) of
        true -> Cands;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Imm = al_nth(1, It),
            Op = al_nth(2, It),
            InLam = al_nth(3, It),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                xa_o2_sra_batch_check(
                    Rem,
                    case (maps:is_key(Nm, Cands) andalso al_null(xa_sb_has_p(Nm, Imm))) of
                        true -> maps:remove(Nm, Cands);
                        false -> Cands
                    end
                );
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_sra_batch_check(Rem, Cands);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_sra_batch_check(xa_o2_tf_push_xs(Expr, Imm, Op, InLam, Rem), Cands);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_sra_batch_check(Rem, Cands);
                                false -> case (maps:is_key(Hn, Cands) andalso al_null(xa_sb_has_p(Hn, Imm))) of
                                    true -> xa_o2_sra_batch_check(xa_o2_tf_push_xs(Args, Imm, Op, InLam, Rem), maps:remove(Hn, Cands));
                                    false -> case (Hn =:= "lambda") of
                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                            true -> #{};
                                            false ->
                                                Nimm = xa_sym_set_add_list(al_car(Args), Imm),
                                                Nop = xa_sym_set_add_list(al_car(Args), Op),
                                                xa_o2_sra_batch_check(xa_o2_tf_push_xs(al_cdr(Args), Nimm, Nop, true, Rem), Cands)
                                        end;
                                        false -> case (Hn =:= "let") of
                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                al_null(al_pairp(al_cdr(Args))) orelse
                                                al_null(xa_o2_sc_let_bnds_ok_p(al_car(Args)))) of
                                                true -> #{};
                                                false ->
                                                    Bnds = al_car(Args),
                                                    Bnames = xa_cap_let_names(Bnds, nil),
                                                    Nimm_1 = xa_sym_set_add_list(Bnames, Imm),
                                                    Nop_1 = xa_sym_set_add_list(Bnames, Op),
                                                    S1 = xa_o2_tf_push_xs(al_cdr(Args), Nimm_1, Nop_1, InLam, Rem),
                                                    xa_o2_sra_batch_check(xa_o2_tf_push_xs(xa_o2_collect_rhss(Bnds, nil), Imm, Op, InLam, S1), Cands)
                                            end;
                                            false -> case (Hn =:= "let*") of
                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                    true -> #{};
                                                    false ->
                                                        Lr = xa_o2_sra_letstar_chk(al_car(Args), al_cdr(Args), Imm, Op, InLam, Rem),
                                                        case (Lr =:= nil orelse Lr =:= []) of
                                                            true -> #{};
                                                            false -> xa_o2_sra_batch_check(al_cdr(Lr), Cands)
                                                        end
                                                end;
                                                false -> case (Hn =:= "mv-let") of
                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                        al_null(al_pairp(al_cdr(Args))) orelse
                                                        al_null(al_pairp(al_cdr(al_cdr(Args)))) orelse
                                                        al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                        true -> #{};
                                                        false ->
                                                            Nimm_2 = xa_sym_set_add_list(al_car(Args), Imm),
                                                            Nop_2 = xa_sym_set_add_list(al_car(Args), Op),
                                                            S1_1 = xa_o2_tf_push_xs(al_cdr(al_cdr(Args)), Nimm_2, Nop_2, InLam, Rem),
                                                            xa_o2_sra_batch_check(al_cons([al_nth(1, Args), Imm, Op, InLam], S1_1), Cands)
                                                    end;
                                                    false -> case (Hn =:= "cond") of
                                                        true -> xa_o2_sra_batch_check(xa_o2_sra_push_cond_chk(Args, Imm, Op, InLam, Rem), Cands);
                                                        false -> case (Hn =:= "case") of
                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                true -> #{};
                                                                false ->
                                                                    xa_o2_sra_batch_check(
                                                                        al_cons([al_car(Args), Imm, Op, InLam], xa_o2_sra_push_case_chk(al_cdr(Args), Imm, Op, InLam, Rem)),
                                                                        Cands
                                                                    )
                                                            end;
                                                            false -> case (Hn =:= "__xa_setq") of
                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                    al_null(is_atom(al_car(Args))) orelse
                                                                    al_null(al_pairp(al_cdr(Args)))) of
                                                                    true -> #{};
                                                                    false ->
                                                                        Sn = al_str(al_car(Args)),
                                                                        C1 = case (maps:is_key(Sn, Cands) andalso al_null(xa_sb_has_p(Sn, Imm))) of
                                                                            true -> maps:remove(Sn, Cands);
                                                                            false -> Cands
                                                                        end,
                                                                        xa_o2_sra_batch_check(xa_o2_tf_push_xs(al_cdr(Args), Imm, Op, InLam, Rem), C1)
                                                                end;
                                                                false -> Argc = xa_list_len(Args),
                                                                A0 = case (is_list(Args) andalso Args =/= []) of
                                                                    true -> al_car(Args);
                                                                    false -> nil
                                                                end,
                                                                A0n = case is_atom(A0) of
                                                                    true -> al_str(A0);
                                                                    false -> nil
                                                                end,
                                                                Sp = case ((not (A0n =:= nil orelse A0n =:= [])) andalso
                                                                    (InLam =:= nil orelse InLam =:= []) andalso
                                                                    al_null(xa_sb_has_p(A0n, Imm))) of
                                                                    true -> maps:get(A0n, Cands, nil);
                                                                    false -> nil
                                                                end,
                                                                case ((not (Sp =:= nil orelse Sp =:= [])) andalso
                                                                    (Hn =:= "if") andalso
                                                                    ((Argc =:= 2) orelse (Argc =:= 3))) of
                                                                    true -> xa_o2_sra_batch_check(xa_o2_tf_push_xs(al_cdr(Args), Imm, Op, InLam, Rem), Cands);
                                                                    false -> case ((not (Sp =:= nil orelse Sp =:= [])) andalso
                                                                        al_null(xa_o2_shadowed_p(Hn, Op)) andalso
                                                                        al_truthy(xa_o2_sra_valid_read_p(al_nth(0, Sp), al_nth(1, Sp), al_nth(2, Sp), al_nth(2, Sp), Hn, Args, Argc))) of
                                                                        true -> xa_o2_sra_batch_check(Rem, Cands);
                                                                        false -> xa_o2_sra_batch_check(xa_o2_tf_push_xs(Args, Imm, Op, InLam, Rem), Cands)
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% Explicit-stack list driver for single-pass batch SRA rewriting across `sra-env` (`vname -> (kind minidx nlen syms)`).
% local
xa_o2_sra_batch_rw_list(Xs, Imm, Op, Kstk, SraEnv) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_o2_sra_batch_rw_cont(nil, Kstk, SraEnv);
        false -> xa_o2_sra_batch_rw_eval(al_car(Xs), Imm, Op, al_cons([0, nil, al_cdr(Xs), Imm, Op], Kstk), SraEnv)
    end.

%% Explicit-stack batch SRA rewriter processing `case` clause bodies.
% local
xa_o2_sra_batch_rw_clauses(Cls, Imm, Op, Kstk, SraEnv) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_o2_sra_batch_rw_cont(nil, Kstk, SraEnv);
        false ->
            Cl0 = al_car(Cls),
            xa_o2_sra_batch_rw_list(
                al_cdr(Cl0),
                Imm,
                Op,
                al_cons([4, nil, al_cdr(Cls), al_car(Cl0), Imm, Op], Kstk),
                SraEnv
            )
    end.

%% Explicit-stack batch SRA rewriter threading shadow sets across `let*` bindings and body.
% local
xa_o2_sra_batch_rw_letstar(Bnds, Body, Imm, Op, Kstk, SraEnv) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_o2_sra_batch_rw_list(Body, Imm, Op, al_cons([1, ['let*', nil]], Kstk), SraEnv);
        false ->
            B0 = al_car(Bnds),
            xa_o2_sra_batch_rw_eval(
                al_nth(1, B0),
                Imm,
                Op,
                al_cons([2, 'let*', nil, al_cdr(Bnds), Body, al_car(B0), Imm, Op, true], Kstk),
                SraEnv
            )
    end.

%% Single-pass O(|body|) batch SRA AST rewriter replacing field reads and `(if v ...)` tests for all `sra-env` vars.
% local
xa_o2_sra_batch_rw_eval(Expr, Imm, Op, Kstk, SraEnv) ->
    case al_null((is_list(Expr) andalso Expr =/= [])) of
        true -> xa_o2_sra_batch_rw_cont(Expr, Kstk, SraEnv);
        false ->
            Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case al_null(is_atom(Hd)) of
                true -> xa_o2_sra_batch_rw_list(Expr, Imm, Op, Kstk, SraEnv);
                false ->
                    Hn = al_str(Hd),
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> xa_o2_sra_batch_rw_cont(Expr, Kstk, SraEnv);
                        false ->
                            Argc = xa_list_len(Args),
                            A0 = case (is_list(Args) andalso Args =/= []) of
                                true -> al_car(Args);
                                false -> nil
                            end,
                            A0n = case is_atom(A0) of
                                true -> al_str(A0);
                                false -> nil
                            end,
                            Ent = case ((not (A0n =:= nil orelse A0n =:= [])) andalso al_null(xa_sb_has_p(A0n, Imm))) of
                                true -> maps:get(A0n, SraEnv, nil);
                                false -> nil
                            end,
                            case ((not (Ent =:= nil orelse Ent =:= [])) andalso
                                al_null(xa_o2_shadowed_p(Hn, Op)) andalso
                                al_truthy(xa_o2_sra_valid_read_p(
                                    al_nth(0, Ent),
                                    al_nth(1, Ent),
                                    al_nth(2, Ent),
                                    al_nth(2, Ent),
                                    Hn,
                                    Args,
                                    Argc
                                ))) of
                                true -> xa_o2_sra_batch_rw_cont(
                                    xa_o2_sra_repl_val(Hn, Args, al_nth(0, Ent), al_nth(2, Ent), al_nth(3, Ent)),
                                    Kstk,
                                    SraEnv
                                );
                                false -> case ((not (Ent =:= nil orelse Ent =:= [])) andalso
                                    (Hn =:= "if") andalso
                                    ((Argc =:= 2) orelse (Argc =:= 3))) of
                                    true -> xa_o2_sra_batch_rw_list(al_cdr(Args), Imm, Op, al_cons([1, ['if', [quote, true]]], Kstk), SraEnv);
                                    false -> case (Hn =:= "let") of
                                        true -> Bnds = al_car(Args),
                                        case (Bnds =:= nil orelse Bnds =:= []) of
                                            true -> xa_o2_sra_batch_rw_list(al_cdr(Args), Imm, Op, al_cons([1, [Hd, nil]], Kstk), SraEnv);
                                            false ->
                                                B0 = al_car(Bnds),
                                                xa_o2_sra_batch_rw_eval(
                                                    al_nth(1, B0),
                                                    Imm,
                                                    Op,
                                                    al_cons([2, Hd, nil, al_cdr(Bnds), al_cdr(Args), al_car(B0), Imm, Op, nil], Kstk),
                                                    SraEnv
                                                )
                                        end;
                                        false -> case (Hn =:= "let*") of
                                            true -> xa_o2_sra_batch_rw_letstar(al_car(Args), al_cdr(Args), Imm, Op, Kstk, SraEnv);
                                            false -> case (Hn =:= "cond") of
                                                true -> case (Args =:= nil orelse Args =:= []) of
                                                    true -> xa_o2_sra_batch_rw_cont([Hd], Kstk, SraEnv);
                                                    false ->
                                                        xa_o2_sra_batch_rw_list(
                                                            al_car(Args),
                                                            Imm,
                                                            Op,
                                                            [[3, nil, al_cdr(Args), Imm, Op] | al_cons([1, [Hd]], Kstk)],
                                                            SraEnv
                                                        )
                                                end;
                                                false -> case (Hn =:= "case") of
                                                    true -> xa_o2_sra_batch_rw_eval(
                                                        al_car(Args),
                                                        Imm,
                                                        Op,
                                                        al_cons([5, Hd, al_cdr(Args), Imm, Op], Kstk),
                                                        SraEnv
                                                    );
                                                    false -> case (Hn =:= "mv-let") of
                                                        true -> Vars = al_car(Args),
                                                        Nimm = xa_sym_set_add_list(Vars, Imm),
                                                        Nop = xa_sym_set_add_list(Vars, Op),
                                                        xa_o2_sra_batch_rw_eval(
                                                            al_nth(1, Args),
                                                            Imm,
                                                            Op,
                                                            al_cons([8, Vars, al_cdr(al_cdr(Args)), Nimm, Nop], Kstk),
                                                            SraEnv
                                                        );
                                                        false -> case (Hn =:= "lambda") of
                                                            true -> Nimm_1 = xa_sym_set_add_list(al_car(Args), Imm),
                                                            Nop_1 = xa_sym_set_add_list(al_car(Args), Op),
                                                            xa_o2_sra_batch_rw_list(al_cdr(Args), Nimm_1, Nop_1, al_cons([1, [Hd, al_car(Args)]], Kstk), SraEnv);
                                                            false -> case (Hn =:= "__xa_setq") of
                                                                true -> xa_o2_sra_batch_rw_list(al_cdr(Args), Imm, Op, al_cons([1, [Hd, al_car(Args)]], Kstk), SraEnv);
                                                                false -> xa_o2_sra_batch_rw_list(Args, Imm, Op, al_cons([1, [Hd]], Kstk), SraEnv)
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                    end
            end
    end.

%% Continuation handler for `xa-o2-sra-batch-rw-eval` rebuilding rewritten forms after batch scalar replacement.
% local
xa_o2_sra_batch_rw_cont(Val, Kstk, SraEnv) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Fk = al_car(Fr),
            case (Fk =:= 0) of
                true -> Ndone = al_cons(Val, al_nth(1, Fr)),
                Todo = al_nth(2, Fr),
                case (Todo =:= nil orelse Todo =:= []) of
                    true -> xa_o2_sra_batch_rw_cont(lists:reverse(Ndone), Rem, SraEnv);
                    false ->
                        xa_o2_sra_batch_rw_eval(
                            al_car(Todo),
                            al_nth(3, Fr),
                            al_nth(4, Fr),
                            al_cons([0, Ndone, al_cdr(Todo), al_nth(3, Fr), al_nth(4, Fr)], Rem),
                            SraEnv
                        )
                end;
                false -> case (Fk =:= 1) of
                    true -> xa_o2_sra_batch_rw_cont(xa_append_fast(al_nth(1, Fr), Val), Rem, SraEnv);
                    false -> case (Fk =:= 2) of
                        true -> Hd = al_nth(1, Fr),
                        Vsym = al_nth(5, Fr),
                        Ndone_1 = al_cons([Vsym, Val], al_nth(2, Fr)),
                        Btodo = al_nth(3, Fr),
                        Body = al_nth(4, Fr),
                        Cimm = al_nth(6, Fr),
                        Cop = al_nth(7, Fr),
                        Isstar = al_nth(8, Fr),
                        Bnm = al_str(xa_mac_bnd_var([Vsym, nil])),
                        Nimm = case al_truthy(Isstar) of
                            true -> xa_avl_put(Bnm, true, Cimm);
                            false -> Cimm
                        end,
                        Nop = case al_truthy(Isstar) of
                            true -> xa_avl_put(Bnm, true, Cop);
                            false -> Cop
                        end,
                        case (Btodo =:= nil orelse Btodo =:= []) of
                            true ->
                                Rbnds = lists:reverse(Ndone_1),
                                Bnames = xa_cap_let_names(Rbnds, nil),
                                Fimm = case al_truthy(Isstar) of
                                    true -> Nimm;
                                    false -> xa_sym_set_add_list(Bnames, Cimm)
                                end,
                                Fop = case al_truthy(Isstar) of
                                    true -> Nop;
                                    false -> xa_sym_set_add_list(Bnames, Cop)
                                end,
                                xa_o2_sra_batch_rw_list(Body, Fimm, Fop, al_cons([1, [Hd, Rbnds]], Rem), SraEnv);
                            false ->
                                Bn = al_car(Btodo),
                                xa_o2_sra_batch_rw_eval(
                                    al_nth(1, Bn),
                                    Nimm,
                                    Nop,
                                    al_cons([2, Hd, Ndone_1, al_cdr(Btodo), Body, al_car(Bn), Nimm, Nop, Isstar], Rem),
                                    SraEnv
                                )
                        end;
                        false -> case (Fk =:= 3) of
                            true -> Ndone_2 = al_cons(Val, al_nth(1, Fr)),
                            Todo_1 = al_nth(2, Fr),
                            case (Todo_1 =:= nil orelse Todo_1 =:= []) of
                                true -> xa_o2_sra_batch_rw_cont(lists:reverse(Ndone_2), Rem, SraEnv);
                                false ->
                                    xa_o2_sra_batch_rw_list(
                                        al_car(Todo_1),
                                        al_nth(3, Fr),
                                        al_nth(4, Fr),
                                        al_cons([3, Ndone_2, al_cdr(Todo_1), al_nth(3, Fr), al_nth(4, Fr)], Rem),
                                        SraEnv
                                    )
                            end;
                            false -> case (Fk =:= 4) of
                                true -> Ndone_3 = al_cons(al_cons(al_nth(3, Fr), Val), al_nth(1, Fr)),
                                Todo_2 = al_nth(2, Fr),
                                case (Todo_2 =:= nil orelse Todo_2 =:= []) of
                                    true -> xa_o2_sra_batch_rw_cont(lists:reverse(Ndone_3), Rem, SraEnv);
                                    false ->
                                        Nxt = al_car(Todo_2),
                                        xa_o2_sra_batch_rw_list(
                                            al_cdr(Nxt),
                                            al_nth(4, Fr),
                                            al_nth(5, Fr),
                                            al_cons([4, Ndone_3, al_cdr(Todo_2), al_car(Nxt), al_nth(4, Fr), al_nth(5, Fr)], Rem),
                                            SraEnv
                                        )
                                end;
                                false -> case (Fk =:= 5) of
                                    true -> xa_o2_sra_batch_rw_clauses(
                                        al_nth(2, Fr),
                                        al_nth(3, Fr),
                                        al_nth(4, Fr),
                                        al_cons([1, [al_nth(1, Fr), Val]], Rem),
                                        SraEnv
                                    );
                                    false -> xa_o2_sra_batch_rw_list(
                                        al_nth(2, Fr),
                                        al_nth(3, Fr),
                                        al_nth(4, Fr),
                                        al_cons([1, ['mv-let', al_nth(1, Fr), Val]], Rem),
                                        SraEnv
                                    )
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Single-pass O(N) pre-filter: drops unused trap-free pure/copy-prop bindings BEFORE SRA and collects SRA candidates.
% local
xa_o2_let_filter_cands(Bnds, Bcnt, Fvs, Mset, Globs, Shad, Otenv, Osf, Ctxinfo, Kept, LiveCands, DeadSra) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [lists:reverse(Kept), LiveCands, DeadSra];
        false ->
            B = al_car(Bnds),
            Vname = al_str(xa_mac_bnd_var(B)),
            Rhs = al_nth(1, B),
            Keep = case al_pairp(al_car(B)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_o2_let_other_in_bcnt_p(Bcnt, Vname, Vname)
            end,
            UsedP = maps:is_key(Vname, Fvs),
            MutP = (not al_null(xa_sb_has_p(Vname, Mset))),
            Rnm = case (al_truthy(Keep) orelse al_truthy(UsedP) orelse al_truthy(MutP)) of
                true -> nil;
                false -> xa_o2_copy_prop_sym_name(Rhs)
            end,
            DeadPure = case (Keep =:= nil orelse Keep =:= []) of
                true ->
                    case (not al_truthy(UsedP)) of
                        true ->
                            case (not al_truthy(MutP)) of
                                true ->
                                    case case al_null(xa_o2_uniq_sym_p(Rhs, Ctxinfo)) of
                                        true ->
                                            case al_truthy(xa_o2_copy_prop_rhs_p(Rhs, Vname, Mset, Globs, xa_sb_has_p("t", Shad), Shad)) of
                                                true ->
                                                    ((Rnm =:= nil orelse Rnm =:= []) orelse
                                                        (not al_truthy(xa_o2_let_other_in_bcnt_p(Bcnt, Vname, Rnm))));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            xa_o2_tf_pure_in_p(Rhs, Shad, Otenv, Osf, Mset, Ctxinfo)
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            case al_truthy(DeadPure) of
                true ->
                    xa_o2_let_filter_cands(
                        al_cdr(Bnds),
                        Bcnt,
                        Fvs,
                        Mset,
                        Globs,
                        Shad,
                        Otenv,
                        Osf,
                        Ctxinfo,
                        Kept,
                        LiveCands,
                        DeadSra
                    );
                false ->
                    Sp = case (al_truthy(Keep) orelse al_truthy(MutP)) of
                        true -> nil;
                        false -> xa_o2_sra_rhs_spec(Rhs, Shad, Otenv, Mset, Ctxinfo)
                    end,
                    case (Sp =:= nil orelse Sp =:= []) of
                        true -> xa_o2_let_filter_cands(
                            al_cdr(Bnds),
                            Bcnt,
                            Fvs,
                            Mset,
                            Globs,
                            Shad,
                            Otenv,
                            Osf,
                            Ctxinfo,
                            al_cons(B, Kept),
                            LiveCands,
                            DeadSra
                        );
                        false -> case al_truthy(UsedP) of
                            true -> xa_o2_let_filter_cands(
                                al_cdr(Bnds),
                                Bcnt,
                                Fvs,
                                Mset,
                                Globs,
                                Shad,
                                Otenv,
                                Osf,
                                Ctxinfo,
                                al_cons(B, Kept),
                                al_put(LiveCands, Vname, Sp),
                                DeadSra
                            );
                            false -> xa_o2_let_filter_cands(
                                al_cdr(Bnds),
                                Bcnt,
                                Fvs,
                                Mset,
                                Globs,
                                Shad,
                                Otenv,
                                Osf,
                                Ctxinfo,
                                al_cons(B, Kept),
                                LiveCands,
                                al_put(DeadSra, Vname, Sp)
                            )
                        end
                    end
            end
    end.

%% Single-pass O(N) binder expansion replacing approved SRA candidates with monotonically fresh `__sra_*` bindings.
% local
% -spec xa_o2_let_expand_sra(any(), any(), any(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_o2_let_expand_sra(Bnds, OkLive, DeadSra, Ctr, Used, Bshad, Funs, Globs, SraEnv, Kept) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(lists:reverse(Kept), SraEnv);
        false ->
            B = al_car(Bnds),
            Vname = al_str(xa_mac_bnd_var(B)),
            Lsp = maps:get(Vname, OkLive, nil),
            Dsp = case (Lsp =:= nil orelse Lsp =:= []) of
                true -> maps:get(Vname, DeadSra, nil);
                false -> nil
            end,
            Sp = case (not (Lsp =:= nil orelse Lsp =:= [])) of
                true -> Lsp;
                false -> Dsp
            end,
            case (Sp =:= nil orelse Sp =:= []) of
                true ->
                    xa_o2_let_expand_sra(
                        al_cdr(Bnds),
                        OkLive,
                        DeadSra,
                        Ctr,
                        Used,
                        Bshad,
                        Funs,
                        Globs,
                        SraEnv,
                        al_cons(B, Kept)
                    );
                false ->
                    Mk = xa_o2_sra_mk_syms_m(al_nth(3, Sp), Ctr, Used, Bshad, Funs, Globs, nil, nil),
                    Syms = al_nth(0, Mk),
                    RevBnds = al_nth(1, Mk),
                    Nctr = al_nth(2, Mk),
                    Nused = al_nth(3, Mk),
                    Env1 = case (Lsp =:= nil orelse Lsp =:= []) of
                        true -> SraEnv;
                        false -> al_put(SraEnv, Vname, [al_nth(0, Sp), al_nth(1, Sp), al_nth(2, Sp), Syms])
                    end,
                    xa_o2_let_expand_sra(
                        al_cdr(Bnds),
                        OkLive,
                        DeadSra,
                        Nctr,
                        Nused,
                        Bshad,
                        Funs,
                        Globs,
                        Env1,
                        xa_append_fast(RevBnds, Kept)
                    )
            end
    end.

%% O(N + |body|) pre-DCE + batched parallel-`let` SRA driver reusing one occupied-name `!map` and monotonic counter.
% local
xa_o2_let_pre_dce_sra(Bnds, Bcnt, Fvs, Mset, Globs, Shad, Bshad, Otenv, Osf, Ctxinfo, Body) ->
    Fl = xa_o2_let_filter_cands(Bnds, Bcnt, Fvs, Mset, Globs, Shad, Otenv, Osf, Ctxinfo, nil, #{}, #{}),
    Kbnds = al_nth(0, Fl),
    LiveCands = al_nth(1, Fl),
    DeadSra = al_nth(2, Fl),
    case ((al_len(LiveCands) =:= 0) andalso (al_len(DeadSra) =:= 0)) of
        true -> [Kbnds, Body, nil];
        false ->
            OkLive = case (al_len(LiveCands) =:= 0) of
                true -> #{};
                false -> xa_o2_sra_batch_check(xa_o2_tf_push_xs(Body, nil, Bshad, nil, nil), LiveCands)
            end,
            case ((al_len(OkLive) =:= 0) andalso (al_len(DeadSra) =:= 0)) of
                true -> [Kbnds, Body, nil];
                false ->
                    Used = xa_o2_sra_used_map_loop([Body, Bnds], #{}),
                    Funs = case (Ctxinfo =:= nil orelse Ctxinfo =:= []) of
                        true -> nil;
                        false -> al_nth(1, Ctxinfo)
                    end,
                    Ex = xa_o2_let_expand_sra(Kbnds, OkLive, DeadSra, 0, Used, Bshad, Funs, Globs, #{}, nil),
                    Nbnds = al_car(Ex),
                    SraEnv = al_cdr(Ex),
                    Nbody = case (al_len(SraEnv) =:= 0) of
                        true -> Body;
                        false -> xa_o2_sra_batch_rw_list(Body, nil, Bshad, nil, SraEnv)
                    end,
                    [Nbnds, Nbody, true]
            end
    end.

%% O(N) binding-level simplification loop for large parallel `let` blocks using pre-DCE, incremental `fvs`/`cex`/`bcnt`/`spure`,
%% and a constant budget `fb-rem` on per-binding body-scanning fallbacks (slice-sinking, fallback copy-prop, fallback CSE).
% local
% -spec xa_o2_simplify_let_fast_loop(any(), any(), integer(), any(), any(), any(), any(), any(), integer(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_o2_simplify_let_fast_loop(Bnds, Allb, Idx, Spure, Body, Bcnt, Fvs, Cex, FbRem, Mset, Globs, Shad, Bshad, Otenv, Osf, Ctxinfo, Kept) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            Rk = lists:reverse(Kept),
            case (Rk =:= nil orelse Rk =:= []) of
                true -> xa_mac_mk_progn(Body);
                false -> ['let' | al_cons(Rk, Body)]
            end;
        false ->
            B = al_car(Bnds),
            Vname = al_str(xa_mac_bnd_var(B)),
            Rhs = al_nth(1, B),
            Keep = case al_pairp(al_car(B)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_o2_let_other_in_bcnt_p(Bcnt, Vname, Vname)
            end,
            UsedP = maps:is_key(Vname, Fvs),
            Rnm = case al_truthy(Keep) of
                true -> nil;
                false -> xa_o2_copy_prop_sym_name(Rhs)
            end,
            CpOk = case (Keep =:= nil orelse Keep =:= []) of
                true ->
                    case al_null(xa_o2_uniq_sym_p(Rhs, Ctxinfo)) of
                        true ->
                            case al_null(xa_sb_has_p(Vname, Mset)) of
                                true ->
                                    case al_truthy(xa_o2_copy_prop_rhs_p(Rhs, Vname, Mset, Globs, xa_sb_has_p("t", Shad), Shad)) of
                                        true ->
                                            ((Rnm =:= nil orelse Rnm =:= []) orelse
                                                (not al_truthy(xa_o2_let_other_in_bcnt_p(Bcnt, Vname, Rnm))));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            case (al_truthy(CpOk) andalso (not al_truthy(UsedP))) of
                true -> xa_o2_simplify_let_fast_loop(
                    al_cdr(Bnds),
                    Allb,
                    al_wrap((Idx + 1)),
                    al_cdr(Spure),
                    Body,
                    Bcnt,
                    Fvs,
                    Cex,
                    FbRem,
                    Mset,
                    Globs,
                    Shad,
                    Bshad,
                    Otenv,
                    Osf,
                    Ctxinfo,
                    Kept
                );
                false -> case ((Keep =:= nil orelse Keep =:= []) andalso
                    (not al_truthy(UsedP)) andalso
                    al_null(xa_sb_has_p(Vname, Mset)) andalso
                    al_truthy(xa_o2_tf_pure_in_p(Rhs, Shad, Otenv, Osf, Mset, Ctxinfo))) of
                    true -> xa_o2_simplify_let_fast_loop(
                        al_cdr(Bnds),
                        Allb,
                        al_wrap((Idx + 1)),
                        al_cdr(Spure),
                        Body,
                        Bcnt,
                        Fvs,
                        Cex,
                        FbRem,
                        Mset,
                        Globs,
                        Shad,
                        Bshad,
                        Otenv,
                        Osf,
                        Ctxinfo,
                        Kept
                    );
                    false -> Sl = case ((FbRem > 0) andalso (Keep =:= nil orelse Keep =:= []) andalso al_truthy(al_car(Spure))) of
                        true -> xa_o2_slice_call_p(Rhs);
                        false -> nil
                    end,
                    TrySl = ((not (Sl =:= nil orelse Sl =:= [])) andalso
                        (not al_truthy(xa_o2_let_other_in_bcnt_p(Bcnt, Vname, xa_o2_imm_name(al_nth(0, Sl))))) andalso
                        (not al_truthy(xa_o2_let_other_in_bcnt_p(Bcnt, Vname, xa_o2_imm_name(al_nth(1, Sl))))) andalso
                        (not al_truthy(xa_o2_let_other_in_bcnt_p(Bcnt, Vname, xa_o2_imm_name(al_nth(2, Sl)))))),
                    Rw = case al_truthy(TrySl) of
                        true -> xa_o2_try_sink_slice(Vname, Rhs, Body, Mset, Globs, Shad, Bshad);
                        false -> nil
                    end,
                    Fb1 = case al_truthy(TrySl) of
                        true -> al_wrap((FbRem - 1));
                        false -> FbRem
                    end,
                    TryCp = case (Rw =:= nil orelse Rw =:= []) of
                        true ->
                            case (Fb1 > 0) of
                                true ->
                                    case al_truthy(CpOk) of true -> UsedP; false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    Cp = case al_truthy(TryCp) of
                        true -> xa_o2_try_copy_prop_let(Vname, Rhs, Allb, Idx, Body, Mset, Globs, xa_sb_has_p("t", Shad), Shad);
                        false -> nil
                    end,
                    Fb2 = case al_truthy(TryCp) of
                        true -> al_wrap((Fb1 - 1));
                        false -> Fb1
                    end,
                    Ck = case ((not (Rw =:= nil orelse Rw =:= [])) orelse
                        (not (Cp =:= nil orelse Cp =:= [])) orelse
                        al_truthy(CpOk) orelse
                        al_truthy(Keep) orelse
                        (Fb2 =< 0)) of
                        true -> nil;
                        false -> xa_o2_cse_flat_key(Rhs)
                    end,
                    TryCse = ((not (Ck =:= nil orelse Ck =:= [])) andalso maps:is_key(Ck, Cex)),
                    Cse = case al_truthy(TryCse) of
                        true -> xa_o2_try_cse_in(Vname, Rhs, Body, Allb, Idx, nil, Shad, Otenv, Mset, Globs, Ctxinfo);
                        false -> nil
                    end,
                    Fb3 = case al_truthy(TryCse) of
                        true -> al_wrap((Fb2 - 1));
                        false -> Fb2
                    end,
                    case ((not (Rw =:= nil orelse Rw =:= [])) orelse
                        (not (Cp =:= nil orelse Cp =:= [])) orelse
                        (not (Cse =:= nil orelse Cse =:= []))) of
                        true ->
                            Nb = case (not (Rw =:= nil orelse Rw =:= [])) of
                                true -> Rw;
                                false -> case (not (Cp =:= nil orelse Cp =:= [])) of
                                    true -> al_cdr(Cp);
                                    false -> Cse
                                end
                            end,
                            Nk = case (not (Cse =:= nil orelse Cse =:= [])) of
                                true -> al_cons(B, Kept);
                                false -> Kept
                            end,
                            xa_o2_simplify_let_fast_loop(
                                al_cdr(Bnds),
                                Allb,
                                al_wrap((Idx + 1)),
                                al_cdr(Spure),
                                Nb,
                                Bcnt,
                                xa_o2_fv_add(xa_push_exprs_with(nil, nil, Nb), #{}),
                                xa_o2_cex_scan(Nb, #{}, #{}, nil),
                                Fb3,
                                Mset,
                                Globs,
                                Shad,
                                Bshad,
                                Otenv,
                                Osf,
                                Ctxinfo,
                                Nk
                            );
                        false ->
                            xa_o2_simplify_let_fast_loop(
                                al_cdr(Bnds),
                                Allb,
                                al_wrap((Idx + 1)),
                                al_cdr(Spure),
                                Body,
                                Bcnt,
                                Fvs,
                                Cex,
                                Fb3,
                                Mset,
                                Globs,
                                Shad,
                                Bshad,
                                Otenv,
                                Osf,
                                Ctxinfo,
                                al_cons(B, Kept)
                            )
                    end
                end
            end
    end.

%% Single-pass O(N + |body|) top-down parallel-`let` copy-prop/CSE step returning `(body' fvs' cex' bcnt rbnds)`.
% local
xa_o2_let_td_pass(Bnds, Body, Mset, Globs, Shad, Otenv, Ctxinfo) ->
    Bcnt = xa_o2_let_bnd_counts(Bnds, #{}),
    Rbnds = lists:reverse(Bnds),
    Cex0 = xa_o2_cex_scan(Body, #{}, #{}, nil),
    Funs = case (Ctxinfo =:= nil orelse Ctxinfo =:= []) of
        true -> nil;
        false -> al_nth(1, Ctxinfo)
    end,
    Sffi = case ((al_len(Cex0) > 0) andalso (not (Funs =:= nil orelse Funs =:= []))) of
        true -> xa_o2_letstar_suffix_ffi(Rbnds, xa_o2_cse_scope_has_ffi_p(Body, Funs, Ctxinfo), Funs, Ctxinfo, nil);
        false -> nil
    end,
    Td = xa_o2_let_td_scan(Bnds, Sffi, Cex0, Bcnt, #{}, #{}, Mset, Globs, Shad, Otenv, Ctxinfo),
    Avail = al_car(Td),
    Cpenv = al_cdr(Td),
    Body1 = case ((al_len(Avail) =:= 0) andalso (al_len(Cpenv) =:= 0)) of
        true -> Body;
        false -> xa_o2_cse_td_list(Body, Avail, Cpenv, #{}, nil)
    end,
    Fvs1 = xa_o2_fv_add(xa_push_exprs_with(nil, nil, Body1), #{}),
    Cex1 = case (Body1 =:= Body) of
        true -> Cex0;
        false -> xa_o2_cex_scan(Body1, #{}, #{}, nil)
    end,
    [Body1, Fvs1, Cex1, Bcnt, Rbnds].

%% Fast O(N) `-O2` optimizer for large parallel `let` blocks (`>= 5` bindings): runs single-pass top-down copy-prop/CSE,
%% pre-DCE + batched O(N + |body|) SRA with one shared occupied-name set, post-SRA top-down copy-prop, and bounded fallback.
xa_o2_simplify_let_fast(Bnds, Body, Mset, Globs, Shad, Bshad, Otenv, Osf, Ctxinfo) ->
    P1 = xa_o2_let_td_pass(Bnds, Body, Mset, Globs, Shad, Otenv, Ctxinfo),
    Body1 = al_nth(0, P1),
    Fvs1 = al_nth(1, P1),
    Cex1 = al_nth(2, P1),
    Bcnt1 = al_nth(3, P1),
    Sr = xa_o2_let_pre_dce_sra(Bnds, Bcnt1, Fvs1, Mset, Globs, Shad, Bshad, Otenv, Osf, Ctxinfo, Body1),
    Bnds2 = al_nth(0, Sr),
    Body2 = al_nth(1, Sr),
    SraFired = al_nth(2, Sr),
    case (Bnds2 =:= nil orelse Bnds2 =:= []) of
        true -> xa_mac_mk_progn(Body2);
        false ->
            P2 = case al_truthy(SraFired) of
                true -> xa_o2_let_td_pass(Bnds2, Body2, Mset, Globs, Shad, Otenv, Ctxinfo);
                false -> [Body2, Fvs1, Cex1, Bcnt1, lists:reverse(Bnds2)]
            end,
            Spure = xa_o2_let_suffix_pure(al_nth(4, P2), true, Shad, nil),
            xa_o2_simplify_let_fast_loop(
                Bnds2,
                Bnds2,
                0,
                Spure,
                al_nth(0, P2),
                al_nth(3, P2),
                al_nth(1, P2),
                al_nth(2, P2),
                16,
                Mset,
                Globs,
                Shad,
                Bshad,
                Otenv,
                Osf,
                Ctxinfo,
                nil
            )
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

