% [Alien pure view (erlang) | 326 fns, 0 structs | 0 effectful]
% effects: pmap=2
-module(alien_mod).
-export([xa_cap_one_mask/1, xa_caps_to_mask_loop/2, xa_caps_to_mask/1, xa_mask_to_caps/1, xa_fncap_add_cap/2, xa_fncap_cap_member_p/2, xa_fncap_union_caps/2, xa_fncap_split_dyn/3, xa_fncap_ext_lookup/2, xa_fncap_push_cond/3, xa_fncap_push_case/3, xa_fncap_push_let_rhss/3, xa_fncap_push_letstar/3, xa_fncap_st_new/1, xa_fncap_st_cap/2, xa_fncap_st_mask/2, xa_fncap_st_evars/2, xa_fncap_st_targ/2, xa_fncap_st_callee/2, xa_fncap_st_ind/1, xa_fncap_st_ind_tracked/1, xa_fncap_ind_join/2, xa_fncap_st_escbi/3, xa_fncap_st_escpv/3, xa_fncap_st_escfn/2, xa_fncap_st_esclam/3, xa_fncap_st_pmapfn/2, xa_fncap_st_pmaplam/3, xa_fncap_st_uniq_bit/2, xa_fncap_st_uniq/1, xa_fncap_rawt_fn_eff/1, xa_fncap_rawt_or_fn_eff/1, xa_fncap_put_bnd/3, xa_fncap_init_bnd/3, xa_fncap_rawt_cont_eff/1, xa_fncap_bind_lam_params/2, xa_fncap_stub_params_ok_p/1, xa_fncap_pure_err_lam_p/3, xa_fncap_let_bnd_peff/4, xa_fncap_bind_let_bnds/3, xa_fncap_push_letstar_eff/4, xa_fncap_rawt_arg_eff/1, xa_fncap_rawt_arg_eff_list/2, xa_fncap_param_eff/2, xa_fncap_evars_all_in_p/2, xa_fncap_eff_params_loop/4, xa_fncap_callee_eff_params/2, xa_fncap_eff_param_at/2, xa_fncap_bnd_peff/2, xa_fncap_bnd_peff_any/2, xa_fncap_proj_bi_p/1, xa_fncap_fn_ret_evars_p/2, xa_fncap_rawt_calls_eff_p/1, xa_fncap_rawt_scalar_p/1, xa_fncap_rawt_nom_evars/2, xa_fncap_fn_nom_evars_p/2, xa_fncap_eff_tracked_p/4, xa_fncap_noret/2, xa_fncap_ret_ctor_p/2, xa_fncap_eff_tracked_ctx_p/3, xa_fncap_let_bnd_val/5, xa_fncap_chk_evars_decl/4, xa_fncap_fmt_mask_loop/2, xa_fncap_fmt_mask/1, xa_fncap_any_in_list_p/2, xa_fncap_ho_kind/1, xa_fncap_ho_req/1, xa_fncap_is_inline_lam_p/1, xa_fncap_pure_worker_kind_p/1, xa_fncap_scan_pure_arg/7, xa_fncap_scan_par_vec/7, xa_fncap_scan_ho/7, xa_fncap_scan_eff_args/10, xa_fncap_expand_eff_args/7, xa_fncap_scan_eff_args_loop/10, xa_fncap_cont_kind/2, xa_fncap_container_ctor_p/2, xa_fncap_cont_items/2, xa_fncap_cont_split_loop/5, xa_fncap_cont_split/2, xa_fncap_all_eff_eps/4, xa_fncap_cb_target/4, xa_fncap_dyn_eff_params/4, xa_fncap_scan_ho_cb/8, xa_fncap_push_exprs/3, xa_fncap_mark_uq_name/3, xa_fncap_names_in_up_p/2, xa_fncap_targs_in_up_p/2, xa_fncap_build_upstr_loop/4, xa_fncap_build_upstr/1, xa_fncap_rec_needs_uq_p/2, xa_fncap_scan_call/7, xa_fncap_sym_in_list_p/2, xa_fncap_dup_bnd_p/3, xa_fncap_lam_has_eff_param_p/1, xa_fncap_direct_push_let_rhss/3, xa_fncap_direct_let_shadows_p/2, xa_fncap_direct_push_letstar/5, xa_fncap_direct_push_cond/3, xa_fncap_direct_push_case/3, xa_fncap_var_direct_loop/2, xa_fncap_scan_let_bnds/9, xa_fncap_scan_letstar_bnds/7, xa_fncap_values_comps/1, xa_fncap_push_values_loop/6, xa_fncap_push_values/4, xa_fncap_scan_loop/4, xa_fncap_targs_lams/2, xa_fncap_escbis_mask/3, xa_fncap_analyze_lam_work/15, xa_fncap_analyze_targs_loop/12, xa_fncap_analyze_lams/12, xa_fncap_has_unknown_ext_p/3, xa_fncap_collect_plams_loop/8, xa_fncap_push_body_loop/4, xa_fncap_push_body/3, xa_fncap_scan_exprs/5, xa_fncap_rawt_evars/2, xa_fncap_rawt_has_evar_p/1, xa_fncap_rawps_has_pair_p/1, xa_fncap_index_stypes/5, xa_fncap_build_epm/4, xa_fncap_build_idx/2, xa_fncap_init_one/7, xa_fncap_rec_needs_la_p/2, xa_fncap_init_info_seq/13, xa_fncap_init_chunk_loop/8, xa_fncap_init_chunk_worker/1, xa_fncap_mk_init_tasks/8, xa_fncap_merge_init_items/13, xa_fncap_merge_init_vec/15, xa_fncap_init_info_par/8, xa_fncap_init_info/9, xa_fncap_merge_deps/4, xa_fncap_targ_mask_work/5, xa_fncap_targs_has_dyn_p/1, xa_fncap_targs_has_poly_or_ind_p/5, xa_fncap_merge_targs/6, xa_fncap_check_targs_loop/8, xa_fncap_targs_dyn_ee_p/6, xa_fncap_targs_cont_ee_p/6, xa_fncap_targ_repub_p/6, xa_fncap_ret_pubs_evars_p/3, xa_fncap_any_cont_ee_p/5, xa_fncap_fp_step/6, xa_fncap_fp_loop/5, xa_fncap_chk_decl_allowed/3, xa_fncap_chk_inf_caps/5, xa_fncap_fn_mask/3, xa_fncap_unknown_ext_p/4, xa_fncap_fn_hasdyn_p/4, xa_fncap_check_pmapfns/5, xa_fncap_any_dep_eff_p/6, xa_fncap_targs_has_poly_or_unk_p/4, xa_fncap_lam_eff_p/6, xa_fncap_check_pelams/7, xa_fncap_esc_what/1, xa_fncap_check_escbis/5, xa_fncap_check_escfns/8, xa_fncap_check_elams/10, xa_fncap_deps_ext_dyneff_p/3, xa_fncap_pass1_loop/10, xa_fncap_pelams_ind_p/3, xa_fncap_deps_poly_or_ind_p/3, xa_fncap_dep_poly_or_ind_p/3, xa_fncap_pmapfns_ind_p/3, xa_fncap_check_pmap_ind/7, xa_fncap_param_idx_map/3, xa_fncap_int_in_list_p/2, xa_fncap_param_ind_loop/8, xa_fncap_init_cands/7, xa_fncap_s_push/4, xa_fncap_s_push_let_rhss/4, xa_fncap_s_push_letstar/4, xa_fncap_s_push_cond/4, xa_fncap_s_push_case/4, xa_fncap_pure_ho_arg_p/12, xa_fncap_cand_args_ok_p/12, xa_fncap_verify_sites_loop/9, xa_fncap_verify_all_fns/7, xa_fncap_safe_ind_info/7, xa_fncap_pass2_loop/7, xa_fncap_mark_targs_clo_ok/4, xa_fncap_mark_all_clo_ok/4, xa_fncap_mark_safe/3, xa_check_fn_caps_mod/2, xa_uq_dead_has_p/2, xa_uq_dead_mark/2, xa_uq_dead_join/3, xa_uq_env_vars/1, xa_uq_env_ldepth/1, xa_uq_env_adepth/1, xa_uq_env_lamfloor/1, xa_uq_env_set_vars/2, xa_uq_bind_shared_list/5, xa_uq_bind_params/4, xa_uq_consume_any/4, xa_uq_consume_to_uniq/5, xa_uq_join_vals/2, xa_uq_ro_1arg_p/1, xa_uq_ro_2arg_p/1, xa_uq_fresh_prod_type/2, xa_uq_fresh_ro_p/2, xa_uq_upd_result_base/2, xa_uq_upd_target_idx/2, xa_uq_sym_readable_ent/4, xa_uq_any_nonnull_p/1, xa_uq_utbl_get/2, xa_uq_has_uniq_param_p/2, xa_uq_chk_fn_val/3, xa_uq_chk_quote_fn/3, xa_uq_eval_seq/6, xa_uq_eval/7, xa_uq_par_ref_form_p/1, xa_uq_eval_form/8, xa_uq_eval_let/7, xa_uq_eval_letstar/7, xa_uq_eval_if/6, xa_uq_eval_cond/9, xa_uq_eval_case/6, xa_uq_eval_case_cls/9, xa_uq_eval_andor/8, xa_uq_eval_setq/6, xa_uq_eval_fn_args/9, xa_uq_collect_ro_borrows/3, xa_uq_check_borrows/2, xa_uq_eval_ro_args_loop/6, xa_uq_eval_ro_args/6, xa_uq_eval_call/8, xa_uq_eval_upd/9, xa_uq_cont/5, xa_uq_cont2/7, xa_uq_cont3/7, xa_uq_cont4/7, xa_uq_bind_let_list/5, xa_uq_fn_has_uparam_p/2, xa_uq_upset_add/3, xa_uq_upset_from_list/4, xa_uq_upset_from_keys/4, xa_uq_build_upset/1, xa_uq_sym_in_upset_p/3, xa_uq_mentions_spine/4, xa_uq_mentions_loop/3, xa_uq_check_funs_fast/8, xa_uq_check_chunk_worker/1, xa_uq_mk_check_tasks/9, xa_uq_check_funs_par/6, xa_uq_check_funs_loop/5, xa_uq_check_tops_loop/7, xa_uq_mask_to_pu/4, xa_uq_build_tbl_loop/4, xa_uq_build_tbl/3, xa_uq_utbl_any_nonnil_p/2, xa_uq_utbl_nonempty_p/1, xa_uq_ps_has_uniq_p/1, xa_uq_scan_exprs_p/1, xa_uq_scan_funs_uses_p/2, xa_check_unique_mod/1, xa_rstl_get/2, xa_rstl_k/1, xa_rstl_mask/2, xa_rstl_mask_binder/2, xa_rstl_mask_binders/2, xa_rstl_strip_loop/2, xa_rstl_strip_params/1, xa_rstl_lam_ridx/1, xa_rstl_pack/1, xa_rstl_split/3, xa_rstl_nths/4, xa_rstl_cdrs/2, xa_rstl_rebuild/2, xa_rstl_tail_proper_p/2, xa_rstl_apply_raise/0, xa_rstl_apply_guard/2, xa_rstl_apply_wide/4, xa_rstl_tmp_sym/1, xa_rstl_apply_bnds/3, xa_rstl_apply_names/3, xa_rstl_apply_err/3, xa_rstl_apply_narrow/5, xa_rstl_mk_apply/4, xa_rstl_mk_call/3, xa_rstl_escape_err/0, xa_rstl_list/3, xa_rstl_callee/3, xa_rstl_lambda/3, xa_nth_cdr_safe/2, xa_rstl_let/7, xa_rstl_uniq_inner/1, xa_rstl_init_ridx/1, xa_rstl_init/3, xa_rstl_bind_var/3, xa_rstl_case_cls/5, xa_rstl_cond_cls/5, xa_rstl_callee_k/2, xa_rstl_callee_shape/3, xa_rstl_thread_chk/2, xa_rstl_expr/3, xa_rstl_shadowed_p/2, xa_rstl_form/5, xa_rstl_cont/2, xa_rstl_body/2, xa_rstl_collect/3, xa_rstl_has_rest_loop/1, xa_rstl_has_rest_qq/3, xa_rstl_has_rest_case/2, xa_rstl_push_forms/2, xa_rstl_has_rest_spine/2, xa_rstl_datum_form_p/1, xa_rstl_any_lam_rest_p/3, xa_rstl_fn_loop/3, xa_rstl_mask_user_name/4, xa_rstl_mask_user_builtins/3, xa_rstl_lower_cmod/1, xa_chk_trait_args/2, xa_gtyp_ev_neff/2, xa_gtyp_ev_nparams/2, xa_num_exact_join/2, xa_num_exact_err/2, xa_gtyp_num_fold/3, xa_gtyp_chk_num_ops/4, xa_typ_num_fold/4, xa_typ_bi_argk/6, xa_tr_lows/2, xa_tr_bimpl_cons/2, xa_tr_valid_impl_cons_p/1]).

%% Maps one capability name to its bitmask (`io`=1, `fs-ro`=2, `fs-rw`=4, `fs`=6, `net`=8, `exec`=16,
%% `actors`=32, `jit`=64, `try`=128, `dyn`=256, `ffi`=512; composites `io+ffi`, `io+fs-ro`, `io+fs-rw` OR theirs).
xa_cap_one_mask(C) ->
    xa_str_case(
        C,
        ("io")(1),
        ("fs-ro")(2),
        ("fs-rw")(4),
        ("fs")(6),
        ("net")(8),
        ("exec")(16),
        ("actors")(32),
        ("jit")(64),
        ("try")(128),
        ("dyn")(256),
        ("ffi")(512),
        ("io+ffi")(513),
        ("io+fs-ro")(3),
        ("io+fs-rw")(5),
        t(0)
    ).

%% Folds a list of capability names into a combined capability bitmask.
xa_caps_to_mask_loop(Caps, Acc) ->
    case (Caps =:= nil orelse Caps =:= []) of
        true -> Acc;
        false -> xa_caps_to_mask_loop(al_cdr(Caps), (Acc bor xa_cap_one_mask(al_car(Caps))))
    end.

%% Converts a list of capability name strings into a single integer bitmask.
xa_caps_to_mask(Caps) ->
    xa_caps_to_mask_loop(Caps, 0).

%% Decodes a capability bitmask back into its ordered list of capability name strings.
xa_mask_to_caps(Mask) ->
    C9 = case (not ((Mask band 512) =:= 0)) of
        true -> ["ffi"];
        false -> nil
    end,
    C8 = case (not ((Mask band 256) =:= 0)) of
        true -> al_cons("dyn", C9);
        false -> C9
    end,
    C7 = case (not ((Mask band 128) =:= 0)) of
        true -> al_cons("try", C8);
        false -> C8
    end,
    C6 = case (not ((Mask band 64) =:= 0)) of
        true -> al_cons("jit", C7);
        false -> C7
    end,
    C5 = case (not ((Mask band 32) =:= 0)) of
        true -> al_cons("actors", C6);
        false -> C6
    end,
    C4 = case (not ((Mask band 16) =:= 0)) of
        true -> al_cons("exec", C5);
        false -> C5
    end,
    C3 = case (not ((Mask band 8) =:= 0)) of
        true -> al_cons("net", C4);
        false -> C4
    end,
    C2 = case (not ((Mask band 4) =:= 0)) of
        true -> al_cons("fs-rw", C3);
        false -> C3
    end,
    C1 = case (not ((Mask band 2) =:= 0)) of
        true -> al_cons("fs-ro", C2);
        false -> C2
    end,
    case (not ((Mask band 1) =:= 0)) of
        true -> al_cons("io", C1);
        false -> C1
    end.

%% Inserts a non-nil string into a small deduplicated capability/callee list.
xa_fncap_add_cap(C, Acc) ->
    case (C =:= nil orelse C =:= []) of
        true -> Acc;
        false -> case is_list(C) of
            true -> case al_truthy(xa_str_in_list_p(C, Acc)) of
                true -> Acc;
                false -> al_cons(C, Acc)
            end;
            false -> case al_truthy(xa_fncap_cap_member_p(C, Acc)) of
                true -> Acc;
                false -> al_cons(C, Acc)
            end
        end
    end.

%% Structural membership test for a non-string capability item, so an instantiated call-site effect
%% variable `("euv" e)` merges into an effect union without tripping the string-only fast path.
xa_fncap_cap_member_p(C, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= C) of
            true -> true;
            false -> xa_fncap_cap_member_p(C, al_cdr(Xs))
        end
    end.

%% Unions two deduplicated string lists used during per-function capability and escape scanning.
xa_fncap_union_caps(Cs, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Acc;
        false -> xa_fncap_union_caps(al_cdr(Cs), xa_fncap_add_cap(al_car(Cs), Acc))
    end.

%% Separates `"dyn"` from concrete capability names in a function's declared capability list.
xa_fncap_split_dyn(Cs, Hasdyn, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> al_cons(Hasdyn, lists:reverse(Acc));
        false -> case (al_car(Cs) =:= "dyn") of
            true -> xa_fncap_split_dyn(al_cdr(Cs), true, Acc);
            false -> xa_fncap_split_dyn(al_cdr(Cs), Hasdyn, al_cons(al_car(Cs), Acc))
        end
    end.

%% Looks up an external `.xao2` function's recorded capability bitmask under `" ?xc <name>"` in `globs`.
xa_fncap_ext_lookup(Nm, Globs) ->
    case (Globs =:= nil orelse Globs =:= []) of
        true -> nil;
        false ->
            H1 = xa_sb_get((" ?xc " ++ string:lowercase(Nm)), Globs),
            case al_null((H1 =:= nil orelse H1 =:= [])) of
                true -> H1;
                false -> xa_sb_get((" ?xc " ++ Nm), Globs)
            end
    end.

%% Pushes all test and body expressions of `cond` clauses onto the per-function capability scan stack.
xa_fncap_push_cond(Cls, Bnd, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            S1 = case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_push_exprs_with(Bnd, Stk, Cl);
                false -> Stk
            end,
            xa_fncap_push_cond(al_cdr(Cls), Bnd, S1)
    end.

%% Pushes all `case` clause bodies onto the per-function capability scan stack.
xa_fncap_push_case(Cls, Bnd, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            S1 = case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_push_exprs_with(Bnd, Stk, al_cdr(Cl));
                false -> Stk
            end,
            xa_fncap_push_case(al_cdr(Cls), Bnd, S1)
    end.

%% Pushes `let` initializer RHS expressions onto the per-function capability scan stack.
xa_fncap_push_let_rhss(Bnds, Bnd, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Stk;
        false ->
            B = al_car(Bnds),
            S1 = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_cons(al_cons(al_nth(1, B), Bnd), Stk);
                false -> Stk
            end,
            xa_fncap_push_let_rhss(al_cdr(Bnds), Bnd, S1)
    end.

%% Sequentially pushes `let*` initializer RHSs while extending lexical shadowing `bnd` for capability scanning.
xa_fncap_push_letstar(Bnds, Bnd, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(Bnd, Stk);
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(al_pairp(al_cdr(B)))) of
                true -> xa_fncap_push_letstar(al_cdr(Bnds), Bnd, Stk);
                false ->
                    S1 = al_cons(al_cons(al_nth(1, B), Bnd), Stk),
                    Nm = al_str(xa_mac_bnd_var(B)),
                    xa_fncap_push_letstar(al_cdr(Bnds), xa_avl_put(Nm, true, Bnd), S1)
            end
    end.

%% Scan state: (caps_mask calset callist ind effesc escfns esclams pmapfns pmaplams escbis hasu targs evars)
%% Allocates an empty 13-slot capability scan state seeded with initial capability mask `caps0`.
xa_fncap_st_new(Caps0) ->
    [Caps0, nil, nil, nil, nil, nil, nil, nil, nil, nil, 0, nil, nil].

%% Sets a required capability's bit in slot 0 of the capability scan state.
xa_fncap_st_cap(St, Rc) ->
    case (Rc =:= nil orelse Rc =:= []) of
        true -> St;
        false ->
            Cm = xa_cap_one_mask(Rc),
            Oldm = al_nth(0, St),
            case ((Oldm band Cm) =:= Cm) of
                true -> St;
                false ->
                    [
                        (Oldm bor Cm),
                        al_nth(1, St),
                        al_nth(2, St),
                        al_nth(3, St),
                        al_nth(4, St),
                        al_nth(5, St),
                        al_nth(6, St),
                        al_nth(7, St),
                        al_nth(8, St),
                        al_nth(9, St),
                        al_nth(10, St),
                        al_nth(11, St),
                        al_nth(12, St)
                    ]
            end
    end.

%% Bitwise-ORs a capability bitmask directly into slot 0 of the capability scan state.
xa_fncap_st_mask(St, Mask) ->
    Oldm = al_nth(0, St),
    case ((Oldm band Mask) =:= Mask) of
        true -> St;
        false ->
            [
                (Oldm bor Mask),
                al_nth(1, St),
                al_nth(2, St),
                al_nth(3, St),
                al_nth(4, St),
                al_nth(5, St),
                al_nth(6, St),
                al_nth(7, St),
                al_nth(8, St),
                al_nth(9, St),
                al_nth(10, St),
                al_nth(11, St),
                al_nth(12, St)
            ]
    end.

%% Unions invoked polymorphic effect variable names `evs` into slot 12 (`evars`) of the capability scan state.
xa_fncap_st_evars(St, Evs) ->
    case (Evs =:= nil orelse Evs =:= []) of
        true -> St;
        false ->
            [
                al_nth(0, St),
                al_nth(1, St),
                al_nth(2, St),
                al_nth(3, St),
                al_nth(4, St),
                al_nth(5, St),
                al_nth(6, St),
                al_nth(7, St),
                al_nth(8, St),
                al_nth(9, St),
                al_nth(10, St),
                al_nth(11, St),
                xa_fncap_union_caps(Evs, al_nth(12, St))
            ]
    end.

%% Records a typed-effect call-site argument entry in slot 11 (`targs`) of the capability scan state.
xa_fncap_st_targ(St, Item) ->
    [
        al_nth(0, St),
        al_nth(1, St),
        al_nth(2, St),
        al_nth(3, St),
        al_nth(4, St),
        al_nth(5, St),
        al_nth(6, St),
        al_nth(7, St),
        al_nth(8, St),
        al_nth(9, St),
        al_nth(10, St),
        al_cons(Item, al_nth(11, St)),
        al_nth(12, St)
    ].

%% Records a direct user-function call dependency in slots 1–2 of the capability scan state.
xa_fncap_st_callee(St, Hn) ->
    case (not al_null(xa_sb_has_p(Hn, al_nth(1, St)))) of
        true -> St;
        false ->
            [
                al_nth(0, St),
                xa_avl_put(Hn, true, al_nth(1, St)),
                al_cons(Hn, al_nth(2, St)),
                al_nth(3, St),
                al_nth(4, St),
                al_nth(5, St),
                al_nth(6, St),
                al_nth(7, St),
                al_nth(8, St),
                al_nth(9, St),
                al_nth(10, St),
                al_nth(11, St),
                al_nth(12, St)
            ]
    end.

%% Marks slot 3 (`ind`) when a function performs an indirect/dynamic closure call whose target carries no
%% tracked effect; `t` always wins over an earlier effect-tracked `'tracked` marker.
xa_fncap_st_ind(St) ->
    case (al_nth(3, St) =:= true) of
        true -> St;
        false ->
            [
                al_nth(0, St),
                al_nth(1, St),
                al_nth(2, St),
                true,
                al_nth(4, St),
                al_nth(5, St),
                al_nth(6, St),
                al_nth(7, St),
                al_nth(8, St),
                al_nth(9, St),
                al_nth(10, St),
                al_nth(11, St),
                al_nth(12, St)
            ]
    end.

%% Marks slot 3 (`ind`) as an EFFECT-TRACKED dynamic closure call: the target's effect is published by a
%% type the effect checker already charges the caller for (a callback read out of an `(Router !e)` field,
%% say), so `!dyn` isolation does not have to cover it even when the module has escaping effectful closures.
xa_fncap_st_ind_tracked(St) ->
    case al_null(al_nth(3, St)) of
        true ->
            [
                al_nth(0, St),
                al_nth(1, St),
                al_nth(2, St),
                tracked,
                al_nth(4, St),
                al_nth(5, St),
                al_nth(6, St),
                al_nth(7, St),
                al_nth(8, St),
                al_nth(9, St),
                al_nth(10, St),
                al_nth(11, St),
                al_nth(12, St)
            ];
        false -> St
    end.

%% Joins two indirection markers: an untracked call (`t`) wins over an effect-tracked one (`'tracked`),
%% which wins over no indirection at all.
xa_fncap_ind_join(A, B) ->
    case ((A =:= true) orelse (B =:= true)) of
        true -> true;
        false -> case ((A =:= nil orelse A =:= []) andalso (B =:= nil orelse B =:= [])) of
            true -> nil;
            false -> case (((A =:= nil orelse A =:= []) orelse (A =:= tracked)) andalso
                ((B =:= nil orelse B =:= []) orelse (B =:= tracked))) of
                true -> tracked;
                false -> true
            end
        end
    end.

%% Records an effectful builtin escaping as a first-class value (setting `effesc`, `caps_mask`, and `escbis`).
xa_fncap_st_escbi(St, Nm, Rc) ->
    Nc = (al_nth(0, St) bor xa_cap_one_mask(Rc)),
    Nb = xa_fncap_add_cap(Nm, al_nth(9, St)),
    [
        Nc,
        al_nth(1, St),
        al_nth(2, St),
        al_nth(3, St),
        true,
        al_nth(5, St),
        al_nth(6, St),
        al_nth(7, St),
        al_nth(8, St),
        Nb,
        al_nth(10, St),
        al_nth(11, St),
        al_nth(12, St)
    ].

%% Records an effect-carrying parameter or binding escaping as a first-class value: same bookkeeping as
%% `xa-fncap-st-escbi`, but tagged so the `!dyn` diagnostic does not call it an effectful builtin.
xa_fncap_st_escpv(St, Nm, Rc) ->
    xa_fncap_st_escbi(St, (" ?pv " ++ Nm), Rc).

%% Records a user function escaping as a first-class value in `escfns` (slot 5) for post-fixpoint effect checks.
xa_fncap_st_escfn(St, Nm) ->
    Nf = xa_fncap_add_cap(Nm, al_nth(5, St)),
    [
        al_nth(0, St),
        al_nth(1, St),
        al_nth(2, St),
        al_nth(3, St),
        al_nth(4, St),
        Nf,
        al_nth(6, St),
        al_nth(7, St),
        al_nth(8, St),
        al_nth(9, St),
        al_nth(10, St),
        al_nth(11, St),
        al_nth(12, St)
    ].

%% Records an escaping `lambda` `(bnd body)` in `esclams` (slot 6) for deferred nested effect analysis.
xa_fncap_st_esclam(St, Nbnd, Lbody) ->
    [
        al_nth(0, St),
        al_nth(1, St),
        al_nth(2, St),
        al_nth(3, St),
        al_nth(4, St),
        al_nth(5, St),
        al_cons([Nbnd, Lbody], al_nth(6, St)),
        al_nth(7, St),
        al_nth(8, St),
        al_nth(9, St),
        al_nth(10, St),
        al_nth(11, St),
        al_nth(12, St)
    ].

%% Records a user function passed as a parallel worker (`pmap`/`pmap-vec`/`pfold`/`par-let`/`future`) for
%% purity verification.
xa_fncap_st_pmapfn(St, Nm) ->
    Np = xa_fncap_add_cap(Nm, al_nth(7, St)),
    [
        al_nth(0, St),
        al_nth(1, St),
        al_nth(2, St),
        al_nth(3, St),
        al_nth(4, St),
        al_nth(5, St),
        al_nth(6, St),
        Np,
        al_nth(8, St),
        al_nth(9, St),
        al_nth(10, St),
        al_nth(11, St),
        al_nth(12, St)
    ].

%% Records an inline lambda passed as a parallel worker in `pmaplams` (slot 8) for worker-purity verification.
xa_fncap_st_pmaplam(St, Nbnd, Lbody) ->
    [
        al_nth(0, St),
        al_nth(1, St),
        al_nth(2, St),
        al_nth(3, St),
        al_nth(4, St),
        al_nth(5, St),
        al_nth(6, St),
        al_nth(7, St),
        al_cons([Nbnd, Lbody], al_nth(8, St)),
        al_nth(9, St),
        al_nth(10, St),
        al_nth(11, St),
        al_nth(12, St)
    ].

%% Sets bitmask flags in `hasu` (slot 10): bit 1 marks real uniqueness/arena use, bit 2 marks a typed
%% `let`/`let*`/`lambda`/`bind` annotation wrapper requiring `xa-gtyp-check-mod-lim` and post-typecheck stripping.
xa_fncap_st_uniq_bit(St, Bit) ->
    Old = al_nth(10, St),
    case ((Old band Bit) =:= Bit) of
        true -> St;
        false ->
            [
                al_nth(0, St),
                al_nth(1, St),
                al_nth(2, St),
                al_nth(3, St),
                al_nth(4, St),
                al_nth(5, St),
                al_nth(6, St),
                al_nth(7, St),
                al_nth(8, St),
                al_nth(9, St),
                (Old bor Bit),
                al_nth(11, St),
                al_nth(12, St)
            ]
    end.

%% Sets bit 1 of `hasu` (slot 10) when `__xa_uniq`, `with-arena`, or a `!T` lambda param is encountered to
%% trigger uniqueness checking.
xa_fncap_st_uniq(St) ->
    xa_fncap_st_uniq_bit(St, 1).

%% Parses a raw parameter type as an explicit effect-annotated `(fn (A ...) R eff)` (unwrapping `(? ...)`), returning `("eff" mask evars)` or `nil`.
xa_fncap_rawt_fn_eff(Rawt) ->
    case ((is_list(Rawt) andalso Rawt =/= []) andalso
        al_truthy(xa_proper_list_p(Rawt)) andalso
        is_atom(al_car(Rawt)) andalso
        (string:lowercase(al_str(al_car(Rawt))) =:= "?") andalso
        (xa_list_len(al_cdr(Rawt)) =:= 1)) of
        true -> xa_fncap_rawt_fn_eff(al_nth(1, Rawt));
        false -> case ((is_list(Rawt) andalso Rawt =/= []) andalso
            al_truthy(xa_proper_list_p(Rawt)) andalso
            is_atom(al_car(Rawt)) andalso
            (string:lowercase(al_str(al_car(Rawt))) =:= "or")) of
            true -> xa_fncap_rawt_or_fn_eff(al_cdr(Rawt));
            false -> case ((is_list(Rawt) andalso Rawt =/= []) andalso
                al_truthy(xa_proper_list_p(Rawt)) andalso
                is_atom(al_car(Rawt)) andalso
                (string:lowercase(al_str(al_car(Rawt))) =:= "fn") andalso
                (xa_list_len(al_cdr(Rawt)) =:= 3)) of
                true -> xa_parse_fn_type_eff(al_nth(3, Rawt), nil, nil);
                false -> nil
            end
        end
    end.

%% Returns the effect spec of the first effect-annotated `(fn ...)` member of a union annotation, so a
%% union-wrapped callback (`(or (fn (i64) i64 !e) i64)`) still counts as an effect-carrying parameter.
xa_fncap_rawt_or_fn_eff(Ms) ->
    case al_null((is_list(Ms) andalso Ms =/= [])) of
        true -> nil;
        false ->
            Pe = xa_fncap_rawt_fn_eff(al_car(Ms)),
            case (Pe =:= nil orelse Pe =:= []) of
                true -> xa_fncap_rawt_or_fn_eff(al_cdr(Ms));
                false -> Pe
            end
    end.

%% Builds initial lexical binding map `bnd0` mapping each parameter to `("eff" mask evars)` if effect-annotated,
%% to `("eff" mask evars "cont")` if it is a CONTAINER of effect-polymorphic callbacks, else `t`. A `"cont"`
%% entry is read only by the effect-tracking test (`xa-fncap-eff-tracked-p`): every escape rule keeps
%% ignoring it, because merely projecting a callback out of such a parameter is not an escape.
%% Binds `nm` to `val` in `bnd`, recording `" ?has_eff_bnd"` whenever `val` carries an effect or tracked status.
xa_fncap_put_bnd(Nm, Val, Bnd) ->
    case (Val =:= true) of
        true -> xa_avl_put(Nm, true, Bnd);
        false -> xa_avl_put(" ?has_eff_bnd", true, xa_avl_put(Nm, Val, Bnd))
    end.

%% Seeds the capability scanner's lexical binding map `bnd` from function parameters with effect-annotated entries marked.
xa_fncap_init_bnd(Params, Rawps, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            Nm = al_str(al_car(Params)),
            Rt = case (is_list(Rawps) andalso Rawps =/= []) of
                true -> al_car(Rawps);
                false -> nil
            end,
            Pe = xa_fncap_rawt_fn_eff(Rt),
            Ce = case (Pe =:= nil orelse Pe =:= []) of
                true -> xa_fncap_rawt_cont_eff(Rt);
                false -> nil
            end,
            Rnext = case (is_list(Rawps) andalso Rawps =/= []) of
                true -> al_cdr(Rawps);
                false -> nil
            end,
            xa_fncap_init_bnd(
                al_cdr(Params),
                Rnext,
                xa_fncap_put_bnd(
                    Nm,
                    case (not (Pe =:= nil orelse Pe =:= [])) of
                        true -> Pe;
                        false -> case (not (Ce =:= nil orelse Ce =:= [])) of
                            true -> Ce;
                            false -> true
                        end
                    end,
                    Acc
                )
            )
    end.

%% Effect spec of a parameter whose effect-polymorphic callbacks sit inside a container type
%% (`(list (fn (A) R !e))`, `(map K (fn (A) R !e))`), tagged `"cont"`, or `nil` when it carries none or when any
%% other slot of it could hold an unannotated callable (`xa-fncap-rawt-calls-eff-p`), which a projection could read.
xa_fncap_rawt_cont_eff(Rawt) ->
    Pe = xa_fncap_rawt_arg_eff(Rawt),
    case ((is_list(Pe) andalso Pe =/= []) andalso
        (not al_null(al_nth(2, Pe))) andalso
        al_truthy(xa_fncap_rawt_calls_eff_p([Rawt]))) of
        true -> ["eff", al_nth(1, Pe), al_nth(2, Pe), "cont"];
        false -> nil
    end.

%% Extends `bnd` with lambda parameters from `rawps` as plain opaque bindings, never trusting a `(fn ... eff)`
%% annotation on them: nothing verifies what a caller passes to a lambda, so calling one must stay an `ind`/`!dyn` call.
xa_fncap_bind_lam_params(Rawps, Bnd) ->
    case (Rawps =:= nil orelse Rawps =:= []) of
        true -> Bnd;
        false ->
            P = al_car(Rawps),
            case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso al_pairp(al_cdr(P))) of
                true -> xa_fncap_bind_lam_params(al_cdr(Rawps), xa_avl_put(al_str(al_car(P)), true, Bnd));
                false -> case is_atom(P) of
                    true -> xa_fncap_bind_lam_params(al_cdr(Rawps), xa_avl_put(al_str(P), true, Bnd));
                    false -> xa_fncap_bind_lam_params(al_cdr(Rawps), Bnd)
                end
            end
    end.

%% True when `ps` is a proper list of plain 2-element `(param type)` pairs with no `&rest`, refinements, or
%% `error` parameter shadowing the builtin `error`.
xa_fncap_stub_params_ok_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> nil;
            false -> P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso
                al_truthy(xa_proper_list_p(P)) andalso
                (xa_list_len(P) =:= 2) andalso
                is_atom(al_car(P)) andalso
                (not (string:lowercase(al_str(al_car(P))) =:= "error")) andalso
                (not (string:lowercase(al_str(al_car(P))) =:= "&rest"))) of
                true -> xa_fncap_stub_params_ok_p(al_cdr(Ps));
                false -> nil
            end
        end
    end.

%% True when `val` is a literal 5-element `(lambda ((p0 T0) ...) -> R (error "<msg>"))` stub with no header
%% contracts/refinements and unshadowed builtin `error` (not in `bnd`, `funs`, or its own parameters), so its
%% declared effect annotation stays sound even under `--no-typecheck`.
xa_fncap_pure_err_lam_p(Val, Bnd, Funs) ->
    case (is_list(Val) andalso Val =/= []) of
        true ->
            case al_truthy(xa_proper_list_p(Val)) of
                true ->
                    case (xa_list_len(Val) =:= 5) of
                        true ->
                            case is_atom(al_car(Val)) of
                                true ->
                                    case (string:lowercase(al_str(al_car(Val))) =:= "lambda") of
                                        true ->
                                            case al_truthy(xa_fncap_stub_params_ok_p(al_nth(1, Val))) of
                                                true ->
                                                    case is_atom(al_nth(2, Val)) of
                                                        true ->
                                                            case (al_str(al_nth(2, Val)) =:= "->") of
                                                                true ->
                                                                    case al_null(xa_sb_has_p("error", Bnd)) of
                                                                        true ->
                                                                            case al_null(xa_sb_has_p("error", Funs)) of
                                                                                true ->
                                                                                    begin
                                                                                        Body = al_nth(4, Val),
                                                                                        case (is_list(Body) andalso Body =/= []) of
                                                                                            true ->
                                                                                                case al_truthy(xa_proper_list_p(Body)) of
                                                                                                    true ->
                                                                                                        ((xa_list_len(Body) =:= 2) andalso
                                                                                                            is_atom(al_car(Body)) andalso
                                                                                                            (al_str(al_car(Body)) =:= "error") andalso
                                                                                                            is_list(al_nth(1, Body)));
                                                                                                    false -> nil
                                                                                                end;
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
    end.

%% Extracts an explicit `(fn ... eff)` effect annotation from a typed `let` binding's 3-arg `(__xa_uniq _ rhs (quote T))`
%% RHS, trusting it only for a literal lambda whose body the checker itself walks (or an unshadowed pure
%% `(error "<msg>")` stub when `--no-typecheck` is set), never for an opaque value.
xa_fncap_let_bnd_peff(B, Notc, Bnd, Funs) ->
    case (al_null((is_list(B) andalso B =/= [])) orelse al_null(al_pairp(al_cdr(B)))) of
        true -> nil;
        false ->
            Rhs = al_nth(1, B),
            case ((is_list(Rhs) andalso Rhs =/= []) andalso
                is_atom(al_car(Rhs)) andalso
                (al_str(al_car(Rhs)) =:= "__xa_uniq") andalso
                al_pairp(al_cdr(Rhs)) andalso
                al_pairp(al_cdr(al_cdr(Rhs))) andalso
                al_pairp(al_cdr(al_cdr(al_cdr(Rhs)))) andalso
                al_pairp(al_nth(3, Rhs)) andalso
                (al_car(al_nth(3, Rhs)) =:= quote) andalso
                al_pairp(al_cdr(al_nth(3, Rhs)))) of
                true ->
                    Pe = xa_fncap_rawt_fn_eff(al_nth(1, al_nth(3, Rhs))),
                    Val = al_nth(2, Rhs),
                    case ((is_list(Val) andalso Val =/= []) andalso
                        is_atom(al_car(Val)) andalso
                        (string:lowercase(al_str(al_car(Val))) =:= "lambda") andalso
                        ((Notc =:= nil orelse Notc =:= []) orelse
                            ((not (Funs =:= 'no-funs')) andalso al_truthy(xa_fncap_pure_err_lam_p(Val, Bnd, Funs))))) of
                        true -> Pe;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Extends `bnd` with parallel `let` bindings, preserving typed `(fn ... eff)` annotations when typechecking is enabled.
xa_fncap_bind_let_bnds(Bnds, Bnd, Notc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Bnd;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true ->
                    Nm = al_str(xa_mac_bnd_var(B)),
                    Pe = xa_fncap_let_bnd_peff(B, Notc, Bnd, 'no-funs'),
                    xa_fncap_bind_let_bnds(
                        al_cdr(Bnds),
                        xa_fncap_put_bnd(
                            Nm,
                            case (Pe =:= nil orelse Pe =:= []) of
                                true -> true;
                                false -> Pe
                            end,
                            Bnd
                        ),
                        Notc
                    );
                false -> xa_fncap_bind_let_bnds(al_cdr(Bnds), Bnd, Notc)
            end
    end.

%% Sequentially pushes `let*` initializer RHSs while extending `bnd` with explicit `(fn ... eff)` annotations when typechecking is enabled.
xa_fncap_push_letstar_eff(Bnds, Bnd, Stk, Notc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(Bnd, Stk);
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(al_pairp(al_cdr(B)))) of
                true -> xa_fncap_push_letstar_eff(al_cdr(Bnds), Bnd, Stk, Notc);
                false ->
                    S1 = al_cons(al_cons(al_nth(1, B), Bnd), Stk),
                    Nm = al_str(xa_mac_bnd_var(B)),
                    Pe = xa_fncap_let_bnd_peff(B, Notc, Bnd, 'no-funs'),
                    xa_fncap_push_letstar_eff(
                        al_cdr(Bnds),
                        xa_fncap_put_bnd(
                            Nm,
                            case (Pe =:= nil orelse Pe =:= []) of
                                true -> true;
                                false -> Pe
                            end,
                            Bnd
                        ),
                        S1,
                        Notc
                    )
            end
    end.

%% Effect carried by a parameter whose EFFECT-POLYMORPHIC callbacks sit INSIDE a container
%% (`(list (fn (A) R !e))`, `(map K (fn (A) R !e))`, `(tuple i64 (fn (A) R !e))`), so an effectful function
%% may be built into such an argument exactly as it may be passed directly, bounded by the effect the call
%% site instantiates. Only the argument-checking path uses this wider search; a parameter's own binding
%% keeps the narrow `xa-fncap-rawt-fn-eff` reading, and a nominal effect argument such as `(Router !e)` is
%% left to the precise generic checker.
xa_fncap_rawt_arg_eff(Rawt) ->
    Direct = xa_fncap_rawt_fn_eff(Rawt),
    case (not (Direct =:= nil orelse Direct =:= [])) of
        true -> Direct;
        false -> case (al_null((is_list(Rawt) andalso Rawt =/= [])) orelse
            al_null(xa_proper_list_p(Rawt)) orelse
            al_null(is_atom(al_car(Rawt)))) of
            true -> nil;
            false -> Hs = string:lowercase(al_str(al_car(Rawt))),
            case (Hs =:= "fn") of
                true -> nil;
                false -> xa_fncap_rawt_arg_eff_list(al_cdr(Rawt), nil)
            end
        end
    end.

%% Returns the single EFFECT-POLYMORPHIC callback effect a container type's arguments agree on, `nil` when
%% there is none, or `'multi` when two different ones appear (which no single positional effect can
%% describe). Only an effect variable widens the escape rule: a container of concretely effectful callbacks
%% keeps the historical "cannot escape as first-class value without !dyn" treatment.
xa_fncap_rawt_arg_eff_list(Xs, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false ->
            Pe = xa_fncap_rawt_arg_eff(al_car(Xs)),
            case (Pe =:= multi) of
                true -> multi;
                false -> case ((Pe =:= nil orelse Pe =:= []) orelse al_null(al_nth(2, Pe))) of
                    true -> xa_fncap_rawt_arg_eff_list(al_cdr(Xs), Acc);
                    false -> case (Acc =:= nil orelse Acc =:= []) of
                        true -> xa_fncap_rawt_arg_eff_list(al_cdr(Xs), Pe);
                        false -> case (Acc =:= Pe) of
                            true -> xa_fncap_rawt_arg_eff_list(al_cdr(Xs), Acc);
                            false -> multi
                        end
                    end
                end
            end
    end.

%% Collects `(idx . ("eff" mask evars))` entries for all effect-carrying parameters of `rawps`.
%% Effect an argument at this parameter must satisfy. A direct `(fn ... eff)` annotation always counts; a
%% container's element effect counts only when the callee itself declares every effect variable it names,
%% because only then can the callee propagate that effect to its own caller.
xa_fncap_param_eff(Rawt, Decl) ->
    Direct = xa_fncap_rawt_fn_eff(Rawt),
    case (not (Direct =:= nil orelse Direct =:= [])) of
        true -> Direct;
        false ->
            Pe = xa_fncap_rawt_arg_eff(Rawt),
            case ((is_list(Pe) andalso Pe =/= []) andalso
                al_truthy(xa_fncap_evars_all_in_p(al_nth(2, Pe), Decl))) of
                true -> Pe;
                false -> nil
            end
    end.

%% Tests whether every effect variable name in `evs` is declared in `target`.
xa_fncap_evars_all_in_p(Evs, Target) ->
    case (Evs =:= nil orelse Evs =:= []) of
        true -> true;
        false -> case (is_list(al_car(Evs)) andalso al_truthy(xa_str_in_list_p(al_car(Evs), Target))) of
            true -> xa_fncap_evars_all_in_p(al_cdr(Evs), Target);
            false -> nil
        end
    end.

xa_fncap_eff_params_loop(Rawps, Idx, Decl, Acc) ->
    case (Rawps =:= nil orelse Rawps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Pe = xa_fncap_param_eff(al_car(Rawps), Decl),
            xa_fncap_eff_params_loop(
                al_cdr(Rawps),
                (Idx + 1),
                Decl,
                case (Pe =:= nil orelse Pe =:= []) of
                    true -> Acc;
                    false -> al_cons(al_cons(Idx, Pe), Acc)
                end
            )
    end.

%% Looks up the list of effect-annotated `(idx . eff)` parameters for `callee` from `stypes` (`nil` if none).
xa_fncap_callee_eff_params(Callee, Stypes) ->
    case (Stypes =:= nil orelse Stypes =:= []) of
        true -> nil;
        false ->
            Ghit = xa_sb_get_val((" ?gfn:" ++ Callee), Stypes),
            case (Ghit =:= nil orelse Ghit =:= []) of
                true -> nil;
                false -> xa_fncap_eff_params_loop(al_car(Ghit), 0, xa_sb_get_val((" ?fneffdecl:" ++ Callee), Stypes), nil)
            end
    end.

%% Returns the `("eff" mask evars)` spec for positional index `idx` from an `eps` alist, or `nil`.
xa_fncap_eff_param_at(Idx, Eps) ->
    case (Eps =:= nil orelse Eps =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Eps)) =:= Idx) of
            true -> al_cdr(al_car(Eps));
            false -> xa_fncap_eff_param_at(Idx, al_cdr(Eps))
        end
    end.

%% Checks whether `bnd` binds `nm` to an unshadowed effect-annotated parameter `("eff" mask evars)`, returning it or `nil`.
%% A `"cont"` container binding is deliberately NOT returned here: projecting a callback out of a container
%% is not a call of it and not an escape of it, so every caller of this lookup keeps its previous behavior.
xa_fncap_bnd_peff(Nm, Bnd) ->
    Pe = xa_fncap_bnd_peff_any(Nm, Bnd),
    case ((not (Pe =:= nil orelse Pe =:= [])) andalso al_null(xa_nth_safe(3, Pe))) of
        true -> Pe;
        false -> nil
    end.

%% Same lookup as `xa-fncap-bnd-peff`, but container (`"cont"`) bindings count too: used only to decide
%% whether a dynamic call target is effect-tracked.
xa_fncap_bnd_peff_any(Nm, Bnd) ->
    Bh = xa_avl_get(Nm, Bnd),
    case ((not (Bh =:= nil orelse Bh =:= [])) andalso
        al_pairp(al_cdr(Bh)) andalso
        (al_car(al_cdr(Bh)) =:= "eff")) of
        true -> al_cdr(Bh);
        false -> nil
    end.

%% Builtins that read a callback back out of a container: the effect an effect-tracked container publishes
%% travels with the element, so calling that element is still an accounted dynamic call.
xa_fncap_proj_bi_p(Bn) ->
    xa_str_in(
        Bn,
        "car",
        "cdr",
        "at",
        "vec-ref",
        "pvec-get",
        "get",
        "get-or",
        "map-get",
        "map-get-or",
        "vec-get-or",
        "pvec-get-or",
        "list-head-or",
        "first",
        "second",
        "third",
        "last",
        "rest"
    ).

%% True when module function `fn` publishes an effect variable in its declared return type, EVERY such variable
%% also occurs in one of its parameter types, and every callable slot of that return type is an effect-annotated
%% function type (`xa-fncap-rawt-calls-eff-p`), so whatever a projection reads out of the result carries an effect
%% the call site binds from an argument (a generated `Router-routes` field accessor, say). A return effect variable
%% no parameter mentions is bound by nothing at a call site (`(def (get-h !e) ((r any)) -> (fn (map) map !e) ...)`),
%% and an `any` or effect-less slot (`(pair (fn (i64) i64 !e) any)`) charges no effect, so neither makes a dynamic
%% call through the result effect-tracked.
xa_fncap_fn_ret_evars_p(Fn, Stypes) ->
    Ghit = case (Stypes =:= nil orelse Stypes =:= []) of
        true -> nil;
        false -> xa_sb_get_val((" ?gfn:" ++ Fn), Stypes)
    end,
    case (Ghit =:= nil orelse Ghit =:= []) of
        true -> nil;
        false ->
            Revs = xa_fncap_rawt_evars([al_cdr(Ghit)], nil),
            case (not (Revs =:= nil orelse Revs =:= [])) of
                true ->
                    case al_truthy(xa_fncap_evars_all_in_p(Revs, xa_fncap_rawt_evars(al_car(Ghit), nil))) of
                        true ->
                            xa_fncap_rawt_calls_eff_p([al_cdr(Ghit)]);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% True when every component of the raw types in worklist `stk` that can hold a callable is a function type with an
%% explicit effect annotation. Scalars qualify; `any`, a bare `fn`, an effect-less `(fn (A) R)`, a bare container
%% name, a type parameter and a nominal type do not, since a call through such a slot charges no known effect.
xa_fncap_rawt_calls_eff_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_number(X) of
                true -> xa_fncap_rawt_calls_eff_p(Rem);
                false -> case is_atom(X) of
                    true -> case al_truthy(xa_fncap_rawt_scalar_p(string:lowercase(al_str(X)))) of
                        true -> xa_fncap_rawt_calls_eff_p(Rem);
                        false -> nil
                    end;
                    false -> case (al_null((is_list(X) andalso X =/= [])) orelse
                        al_null(xa_proper_list_p(X)) orelse
                        al_null(is_atom(al_car(X)))) of
                        true -> nil;
                        false -> Hs = string:lowercase(al_str(al_car(X))),
                        case (Hs =:= "fn") of
                            true -> case al_null(xa_fncap_rawt_fn_eff(X)) of
                                true -> nil;
                                false -> xa_fncap_rawt_calls_eff_p(Rem)
                            end;
                            false -> case al_truthy(xa_str_in(Hs, "list", "vec", "pvec", "pair", "tuple", "?", "or", "values", "map", "future")) of
                                true -> xa_fncap_rawt_calls_eff_p(xa_rev_prepend(al_cdr(X), Rem));
                                false -> case al_truthy(xa_fncap_rawt_scalar_p(Hs)) of
                                    true -> xa_fncap_rawt_calls_eff_p(Rem);
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Base type names whose values are never callable (numbers, strings, symbols, actor handles, strbuf, packed vectors).
xa_fncap_rawt_scalar_p(S) ->
    case xa_str_in(
        S,
        "i64",
        "f64",
        "f32",
        "i32",
        "u8",
        "bool",
        "str",
        "sym",
        "nil",
        "slice",
        "strbuf",
        "pid"
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_str_in(S, "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec")
    end.

%% Collects the effect variables a worklist of raw types passes as NOMINAL effect arguments (the `!e` of
%% `(r (Router !e))` or `(r (Router (!e !io)))`). A function type's own effect slot is skipped: the typed-effect
%% argument checks already cover a callback passed there, while nothing outside the type checker sees a nominal arg.
xa_fncap_rawt_nom_evars(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> Ev = xa_eff_token_name(X),
                xa_fncap_rawt_nom_evars(
                    Rem,
                    case is_list(Ev) of
                        true -> xa_fncap_add_cap(Ev, Acc);
                        false -> Acc
                    end
                );
                false -> case (al_null((is_list(X) andalso X =/= [])) orelse al_null(xa_proper_list_p(X))) of
                    true -> xa_fncap_rawt_nom_evars(Rem, Acc);
                    false -> case (is_atom(al_car(X)) andalso (string:lowercase(al_str(al_car(X))) =:= "fn")) of
                        true -> Ps = xa_nth_safe(1, X),
                        R1 = al_cons(xa_nth_safe(2, X), Rem),
                        xa_fncap_rawt_nom_evars(
                            case al_truthy(xa_proper_list_p(Ps)) of
                                true -> xa_rev_prepend(Ps, R1);
                                false -> R1
                            end,
                            Acc
                        );
                        false -> case al_truthy(xa_eff_list_targ_p(X)) of
                            true -> xa_fncap_rawt_nom_evars(xa_rev_prepend(X, Rem), Acc);
                            false -> xa_fncap_rawt_nom_evars(xa_rev_prepend(al_cdr(X), Rem), Acc)
                        end
                    end
                end
            end
    end.

%% True when module function `fn` declares an effect variable that one of its parameters takes as a nominal
%% effect argument (`(r (Router !e))`). Only a DIRECT call lets the type checker instantiate that variable from
%% the argument and charge the caller for it, so a `funcall`/`apply`/`spawn` naming `fn` is an unaccounted
%% dynamic call (`(funcall dispatch io-router req)` would otherwise run the `!io` handler uncharged).
xa_fncap_fn_nom_evars_p(Fn, Stypes) ->
    Ghit = case (Stypes =:= nil orelse Stypes =:= []) of
        true -> nil;
        false -> xa_sb_get_val((" ?gfn:" ++ Fn), Stypes)
    end,
    ((not (Ghit =:= nil orelse Ghit =:= [])) andalso
        (not al_null(xa_sb_get_val((" ?fneffdecl:" ++ Fn), Stypes))) andalso
        (not al_null(xa_fncap_rawt_nom_evars(al_car(Ghit), nil)))).

%% Tests whether a dynamic call target expression is EFFECT-TRACKED: an effect-annotated binding, a
%% projection out of one, or a call to a function whose declared return type publishes an effect variable.
%% The effect checker already charges the caller for such a call, so it is not the unaccounted `any`-typed
%% dynamic call that `!dyn` isolation exists to catch; `xa-fncap-pass2-loop` exempts it.
xa_fncap_eff_tracked_p(E, Bnd, Stypes, Depth) ->
    case (Depth > 8) of
        true -> nil;
        false -> case is_atom(E) of
            true -> Bh = xa_avl_get(al_str(E), Bnd),
            ((not (Bh =:= nil orelse Bh =:= [])) andalso
                ((al_cdr(Bh) =:= 'tracked-val') orelse (not al_null(xa_fncap_bnd_peff_any(al_str(E), Bnd)))));
            false -> case (al_null((is_list(E) andalso E =/= [])) orelse
                al_null(xa_proper_list_p(E)) orelse
                al_null(is_atom(al_car(E))) orelse
                al_null(al_pairp(al_cdr(E)))) of
                true -> nil;
                false -> case (not al_null(xa_sb_has_p(al_str(al_car(E)), Bnd))) of
                    true -> nil;
                    false -> Hn = string:lowercase(al_str(al_car(E))),
                    case al_truthy(xa_fncap_fn_ret_evars_p(Hn, Stypes)) of
                        true -> true;
                        false -> case (xa_bi_name(Hn) =:= "nth") of
                            true -> xa_fncap_eff_tracked_p(xa_nth_safe(2, E), Bnd, Stypes, (Depth + 1));
                            false -> case al_truthy(xa_fncap_proj_bi_p(xa_bi_name(Hn))) of
                                true -> xa_fncap_eff_tracked_p(al_nth(1, E), Bnd, Stypes, (Depth + 1));
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Marks `bnd` as being OUTSIDE the enclosing function's return position, so an effect-polymorphic value
%% escaping here is not covered by the declared return type's effect variables. Only a function whose return
%% type publishes an effect variable pays for the marker, so the common path allocates nothing.
xa_fncap_noret(Bnd, Effctx) ->
    case (al_null(xa_nth_safe(4, Effctx)) orelse (not al_null(xa_sb_has_p(" ?noret", Bnd)))) of
        true -> Bnd;
        false -> xa_avl_put(" ?noret", true, Bnd)
    end.

%% Pure constructors that build the returned value itself (including the in-place field update a generated
%% struct updater emits): return-position status propagates into their arguments and into nothing else, so a
%% callback reaching the return value through one of them is still published by the declared return type.
%% `values` is excluded on purpose: nothing here says WHICH component a callback lands in, and C2's
%% `(values (NoBox 0) (vec-set slot 0 f))` hides `f` in the component that publishes no effect.
xa_fncap_ret_ctor_p(Hn, Bnd) ->
    case al_null(xa_sb_has_p(Hn, Bnd)) of
        true ->
            xa_str_in(
                xa_bi_name(Hn),
                "list",
                "vec",
                "__xa_vec_lit",
                "cons",
                "tuple",
                "pair",
                "vec-set",
                "put",
                "map-put",
                "__xa_raw_i64_struct",
                "__xa_raw_f64_struct"
            );
        false -> nil
    end.

%% Fast-guarded wrapper around `xa-fncap-eff-tracked-p` skipping the walk when neither `bnd` has effect-tracked
%% bindings nor the module declares any return-effect-polymorphic functions.
xa_fncap_eff_tracked_ctx_p(Rhs, Bnd, Effctx) ->
    Idx = xa_nth_safe(6, Effctx),
    case ((not (Idx =:= nil orelse Idx =:= [])) andalso
        al_null(al_at(Idx, 3)) andalso
        al_null(xa_sb_has_p(" ?has_eff_bnd", Bnd))) of
        true -> nil;
        false -> xa_fncap_eff_tracked_p(Rhs, Bnd, al_nth(0, Effctx), 0)
    end.

%% Binding value a `let`/`let*` name takes in the capability scanner: a trusted explicit `(fn ... eff)`
%% annotation when there is one, `'tracked-val` when the initializer is an effect-tracked projection (so
%% calling the name later stays an accounted dynamic call), else an opaque `t`.
xa_fncap_let_bnd_val(B, Rhs, Bnd, Funs, Effctx) ->
    Pe = xa_fncap_let_bnd_peff(B, xa_nth_safe(3, Effctx), Bnd, Funs),
    case (not (Pe =:= nil orelse Pe =:= [])) of
        true -> Pe;
        false -> case al_truthy(xa_fncap_eff_tracked_ctx_p(Rhs, Bnd, Effctx)) of
            true -> 'tracked-val';
            false -> true
        end
    end.

%% Verifies every effect variable in `evars` is declared in `effdecl-set` on `curfn`, raising a capability error if missing.
xa_fncap_chk_evars_decl(Evars, EffdeclSet, Curfn, What) ->
    case (Evars =:= nil orelse Evars =:= []) of
        true -> true;
        false -> case ((not (EffdeclSet =:= nil orelse EffdeclSet =:= [])) andalso
            al_truthy(xa_sb_has_p(al_car(Evars), EffdeclSet))) of
            true -> xa_fncap_chk_evars_decl(al_cdr(Evars), EffdeclSet, Curfn, What);
            false -> error(("Capability error in " ++ (Curfn ++ (": " ++ (What ++ (" requires effect !" ++ (al_car(Evars) ++ (" not declared on " ++ Curfn))))))))
        end
    end.

%% Formats a capability bitmask as `()`, `!cap`, or `(!c1 !c2 ...)` for effect error diagnostics.
xa_fncap_fmt_mask_loop(Cs, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> (Acc ++ ")");
        false ->
            Sep = case (al_len(Acc) =:= 1) of
                true -> "";
                false -> " "
            end,
            xa_fncap_fmt_mask_loop(al_cdr(Cs), (Acc ++ (Sep ++ ("!" ++ al_car(Cs)))))
    end.

%% Formats a capability bitmask into readable surface syntax (`()`, `!io`, `(!io !fs)`).
xa_fncap_fmt_mask(Mask) ->
    case (Mask =:= 0) of
        true -> "()";
        false ->
            Cs = xa_mask_to_caps(Mask),
            case al_null(al_cdr(Cs)) of
                true -> ("!" ++ al_car(Cs));
                false -> xa_fncap_fmt_mask_loop(Cs, "(")
            end
    end.

%% Tests whether any effect variable in `evs` appears in `target-list`.
xa_fncap_any_in_list_p(Evs, TargetList) ->
    case ((Evs =:= nil orelse Evs =:= []) orelse (TargetList =:= nil orelse TargetList =:= [])) of
        true -> nil;
        false -> case al_truthy(xa_str_in_list_p(al_car(Evs), TargetList)) of
            true -> true;
            false -> xa_fncap_any_in_list_p(al_cdr(Evs), TargetList)
        end
    end.

%% Classifies higher-order builtins (`spawn`=0, `xa-try`=1, `pmap`=2, `funcall`/`apply`=3, `pmap-vec`=4,
%% `pfold`=5, `__xa_future`=6, `__xa_par_run`=7), stripping `__xa_b_` builtin aliases.
xa_fncap_ho_kind(Hn0) ->
    Hn = xa_bi_name(Hn0),
    case (al_len(Hn) < 4) of
        true -> nil;
        false ->
            case al_at(Hn, 0) of
                95 -> case (Hn =:= "__xa_future") of
                    true -> 6;
                    false -> case (Hn =:= "__xa_par_run") of
                        true -> 7;
                        false -> nil
                    end
                end;
                97 -> case (Hn =:= "apply") of
                    true -> 3;
                    false -> nil
                end;
                102 -> case (Hn =:= "funcall") of
                    true -> 3;
                    false -> nil
                end;
                112 -> case (Hn =:= "pmap") of
                    true -> 2;
                    false -> case (Hn =:= "pmap-vec") of
                        true -> 4;
                        false -> case (Hn =:= "pfold") of
                            true -> 5;
                            false -> nil
                        end
                    end
                end;
                115 -> case (Hn =:= "spawn") of
                    true -> 0;
                    false -> nil
                end;
                120 -> case (Hn =:= "xa-try") of
                    true -> 1;
                    false -> nil
                end;
                _ -> nil
            end
    end.

%% Returns the capability required directly by a higher-order op (`"actors"` for `spawn`/`pmap`, `"try"` for `xa-try`).
xa_fncap_ho_req(Kind) ->
    case ((Kind =:= 0) orelse (Kind =:= 2)) of
        true -> "actors";
        false -> case (Kind =:= 1) of
            true -> "try";
            false -> nil
        end
    end.

%% Recognizes an inline `(lambda ...)` argument so higher-order calls can analyze its body directly.
xa_fncap_is_inline_lam_p(X) ->
    ((is_list(X) andalso X =/= []) andalso
        is_atom(al_car(X)) andalso
        (al_str(al_car(X)) =:= "lambda") andalso
        al_pairp(al_cdr(X))).

%% Identifies parallel worker forms (`pmap`, `pmap-vec`, `pfold`, `__xa_future`, `__xa_par_run`) whose
%% worker must be pure.
xa_fncap_pure_worker_kind_p(Kind) ->
    ((Kind =:= 2) orelse (Kind =:= 4) orelse (Kind =:= 5) orelse (Kind =:= 6) orelse (Kind =:= 7)).

%% Validates a worker argument passed to a parallel form, rejecting effectful builtins and `extern-c` foreign
%% functions (`stypes`) and recording user fns/lambdas for purity checks.
xa_fncap_scan_pure_arg(Targ, Kind, Bnd, Funs, Stypes, St, Sr) ->
    case (is_atom(Targ) andalso al_null(xa_sb_has_p(al_str(Targ), Bnd))) of
        true -> Tn = al_str(Targ),
        case al_truthy(xa_sb_has_p(Tn, Funs)) of
            true -> al_cons(xa_fncap_st_pmapfn(St, Tn), Sr);
            false ->
                ExtP = xa_extern_c_p(Tn, Stypes),
                Rc = case al_truthy(ExtP) of
                    true -> "ffi";
                    false -> xa_op_required_cap(Tn)
                end,
                Thk = case al_truthy(ExtP) of
                    true -> nil;
                    false -> xa_fncap_ho_kind(Tn)
                end,
                case (not (Rc =:= nil orelse Rc =:= [])) of
                    true -> error(case (Kind =:= 2) of
    true -> "Capability error: pmap worker function must be pure";
    false -> "Capability error: worker function must be pure"
end);
                    false -> case ((Thk =:= 4) orelse (Thk =:= 5) orelse (Thk =:= 6) orelse (Thk =:= 7)) of
                        true -> error(("Capability error: " ++ (Tn ++ " cannot be used as first-class value (worker purity requires direct call)")));
                        false -> case (Thk =:= 2) of
                            true -> error("Capability error: indirect pmap call cannot verify worker purity");
                            false -> case ((not (Thk =:= nil orelse Thk =:= [])) orelse al_null(xa_builtin_info(Tn))) of
                                true -> al_cons(xa_fncap_st_pmaplam(St, Bnd, [[funcall, nil]]), Sr);
                                false -> al_cons(St, Sr)
                            end
                        end
                    end
                end
        end;
        false -> case (is_atom(Targ) andalso (not al_null(xa_fncap_bnd_peff(al_str(Targ), Bnd)))) of
            true -> Pe = xa_fncap_bnd_peff(al_str(Targ), Bnd),
            case ((al_nth(1, Pe) =:= 0) andalso al_null(al_nth(2, Pe))) of
                true -> al_cons(St, Sr);
                false ->
                    error(case (Kind =:= 2) of
    true -> "Capability error: pmap worker function must be pure";
    false -> "Capability error: worker function must be pure"
end)
            end;
            false -> case al_truthy(xa_fncap_is_inline_lam_p(Targ)) of
                true -> Lh = xa_parse_lambda_hdr(al_cdr(Targ)),
                _Lhok = xa_chk_lam_hdr_types(Lh),
                Nbnd = xa_sym_set_add_list(al_nth(1, Lh), Bnd),
                Lbody = al_nth(4, Lh),
                St1 = case al_truthy(xa_uq_ps_has_uniq_p(al_nth(0, Lh))) of
                    true -> xa_fncap_st_uniq(St);
                    false -> St
                end,
                St2 = case (al_truthy(xa_pure_typed_binder_p(al_nth(0, Lh))) orelse al_truthy(al_nth(2, Lh))) of
                    true -> xa_fncap_st_uniq_bit(St1, 2);
                    false -> St1
                end,
                al_cons(xa_fncap_st_pmaplam(St2, Nbnd, Lbody), Sr);
                false -> [xa_fncap_st_pmaplam(St, Bnd, [[funcall, nil]]) | al_cons(al_cons(Targ, Bnd), Sr)]
            end
        end
    end.

%% Scans every thunk inside `(__xa_par_vec ...)` for `par-let` worker purity.
xa_fncap_scan_par_vec(Elems, Kind, Bnd, Funs, Stypes, St, Sr) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> al_cons(St, Sr);
        false ->
            Res = xa_fncap_scan_pure_arg(al_car(Elems), Kind, Bnd, Funs, Stypes, St, Sr),
            xa_fncap_scan_par_vec(al_cdr(Elems), Kind, Bnd, Funs, Stypes, al_car(Res), al_cdr(Res))
    end.

%% Analyzes higher-order calls (`spawn`, `xa-try`, `funcall`/`apply`, `pmap*`, `pfold`, `par-let`, `future`)
%% for caps, indirection, and worker purity.
xa_fncap_scan_ho(Kind, Args, Bnd, Rem, Funs, St, Effctx) ->
    St0 = xa_fncap_st_cap(St, xa_fncap_ho_req(Kind)),
    Nbd = xa_fncap_noret(Bnd, Effctx),
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> case (Kind =:= 7) of
            true -> xa_fncap_scan_loop(Rem, Funs, xa_fncap_st_pmaplam(St0, Bnd, [[funcall, nil]]), Effctx);
            false -> xa_fncap_scan_loop(Rem, Funs, St0, Effctx)
        end;
        false -> case (Kind =:= 7) of
            true -> A0 = al_car(Args),
            case (al_null(al_cdr(Args)) andalso
                (is_list(A0) andalso A0 =/= []) andalso
                is_atom(al_car(A0)) andalso
                (al_str(al_car(A0)) =:= "__xa_par_vec")) of
                true ->
                    Pr = xa_fncap_scan_par_vec(al_cdr(A0), Kind, Bnd, Funs, al_nth(0, Effctx), St0, Rem),
                    xa_fncap_scan_loop(al_cdr(Pr), Funs, al_car(Pr), Effctx);
                false ->
                    xa_fncap_scan_loop(
                        xa_push_exprs_with(Nbd, Rem, Args),
                        Funs,
                        xa_fncap_st_pmaplam(St0, Bnd, [[funcall, nil]]),
                        Effctx
                    )
            end;
            false -> case (Kind =:= 5) of
                true -> Rest1 = al_cdr(Args),
                case (is_list(Rest1) andalso Rest1 =/= []) of
                    true ->
                        Sr0 = xa_push_exprs_with(Nbd, Rem, al_cdr(Rest1)),
                        P0 = xa_fncap_scan_pure_arg(al_car(Args), Kind, Bnd, Funs, al_nth(0, Effctx), St0, Sr0),
                        P1 = xa_fncap_scan_pure_arg(al_car(Rest1), Kind, Bnd, Funs, al_nth(0, Effctx), al_car(P0), al_cdr(P0)),
                        xa_fncap_scan_loop(al_cdr(P1), Funs, al_car(P1), Effctx);
                    false ->
                        P0_1 = xa_fncap_scan_pure_arg(al_car(Args), Kind, Bnd, Funs, al_nth(0, Effctx), St0, Rem),
                        xa_fncap_scan_loop(al_cdr(P0_1), Funs, al_car(P0_1), Effctx)
                end;
                false -> case al_truthy(xa_fncap_pure_worker_kind_p(Kind)) of
                    true -> Sr0_1 = xa_push_exprs_with(Nbd, Rem, al_cdr(Args)),
                    P0_2 = xa_fncap_scan_pure_arg(al_car(Args), Kind, Bnd, Funs, al_nth(0, Effctx), St0, Sr0_1),
                    xa_fncap_scan_loop(al_cdr(P0_2), Funs, al_car(P0_2), Effctx);
                    false -> Targ = al_car(Args),
                    Sr = xa_push_exprs_with(Nbd, Rem, al_cdr(Args)),
                    case (is_atom(Targ) andalso (not al_null(xa_fncap_bnd_peff(al_str(Targ), Bnd)))) of
                        true -> Pe = xa_fncap_bnd_peff(al_str(Targ), Bnd),
                        _Evok = xa_fncap_chk_evars_decl(
                            al_nth(2, Pe),
                            al_nth(2, Effctx),
                            al_nth(1, Effctx),
                            ("calling " ++ al_str(Targ))
                        ),
                        xa_fncap_scan_loop(
                            Sr,
                            Funs,
                            xa_fncap_st_evars(xa_fncap_st_mask(St0, al_nth(1, Pe)), al_nth(2, Pe)),
                            Effctx
                        );
                        false -> case (is_atom(Targ) andalso al_null(xa_sb_has_p(al_str(Targ), Bnd))) of
                            true -> Tn = al_str(Targ),
                            case al_truthy(xa_sb_has_p(Tn, Funs)) of
                                true ->
                                    xa_fncap_scan_loop(
                                        Sr,
                                        Funs,
                                        xa_fncap_st_callee(
                                            case al_truthy(xa_fncap_fn_nom_evars_p(Tn, al_nth(0, Effctx))) of
                                                true -> xa_fncap_st_ind(St0);
                                                false -> St0
                                            end,
                                            Tn
                                        ),
                                        Effctx
                                    );
                                false ->
                                    ExtP = xa_extern_c_p(Tn, al_nth(0, Effctx)),
                                    Rc = case al_truthy(ExtP) of
                                        true -> "ffi";
                                        false -> xa_op_required_cap(Tn)
                                    end,
                                    Thk = case al_truthy(ExtP) of
                                        true -> nil;
                                        false -> xa_fncap_ho_kind(Tn)
                                    end,
                                    case (not (Rc =:= nil orelse Rc =:= [])) of
                                        true -> case (Thk =:= 2) of
                                            true -> error("Capability error: indirect pmap call cannot verify worker purity");
                                            false ->
                                                St1 = xa_fncap_st_cap(St0, Rc),
                                                St2 = case (al_truthy(ExtP) orelse (not (Thk =:= nil orelse Thk =:= []))) of
                                                    true -> xa_fncap_st_ind(St1);
                                                    false -> St1
                                                end,
                                                xa_fncap_scan_loop(Sr, Funs, St2, Effctx)
                                        end;
                                        false -> case ((Thk =:= 4) orelse (Thk =:= 5) orelse (Thk =:= 6) orelse (Thk =:= 7)) of
                                            true -> error(("Capability error: " ++ (Tn ++ " cannot be used as first-class value (worker purity requires direct call)")));
                                            false -> case ((not (Thk =:= nil orelse Thk =:= [])) orelse al_null(xa_builtin_info(Tn))) of
                                                true -> xa_fncap_scan_loop(Sr, Funs, xa_fncap_st_ind(St0), Effctx);
                                                false -> xa_fncap_scan_loop(Sr, Funs, St0, Effctx)
                                            end
                                        end
                                    end
                            end;
                            false -> case al_truthy(xa_fncap_is_inline_lam_p(Targ)) of
                                true -> Lh = xa_parse_lambda_hdr(al_cdr(Targ)),
                                _Lhok = xa_chk_lam_hdr_types(Lh),
                                Nbnd = xa_sym_set_add_list(al_nth(1, Lh), Bnd),
                                Lbody = al_nth(4, Lh),
                                St1_1 = case al_truthy(xa_uq_ps_has_uniq_p(al_nth(0, Lh))) of
                                    true -> xa_fncap_st_uniq(St0);
                                    false -> St0
                                end,
                                St2_1 = xa_fncap_st_uniq_bit(
                                    St1_1,
                                    case (al_truthy(xa_pure_typed_binder_p(al_nth(0, Lh))) orelse al_truthy(al_nth(2, Lh))) of
                                        true -> 10;
                                        false -> 8
                                    end
                                ),
                                xa_fncap_scan_loop(xa_push_exprs_with(Nbnd, Sr, Lbody), Funs, St2_1, Effctx);
                                false -> xa_fncap_scan_loop(
                                    al_cons(al_cons(Targ, Nbd), Sr),
                                    Funs,
                                    case ((Kind =:= 3) andalso
                                        al_null(xa_nth_safe(3, Effctx)) andalso
                                        al_truthy(xa_fncap_eff_tracked_ctx_p(Targ, Bnd, Effctx))) of
                                        true -> xa_fncap_st_ind_tracked(St0);
                                        false -> xa_fncap_st_ind(St0)
                                    end,
                                    Effctx
                                )
                            end
                        end
                    end
                end
            end
        end
    end.

%% Checks direct call arguments against a callee's effect-annotated parameters, expanding an inline
%% container constructor in an effect-checked position first so its elements are checked one by one.
xa_fncap_scan_eff_args(Callee, Args, Idx, Eps, Bnd, Funs, Stypes, Notc, St, Sr) ->
    Ex = xa_fncap_expand_eff_args(Args, Idx, Eps, Bnd, nil, nil, Idx),
    xa_fncap_scan_eff_args_loop(Callee, al_car(Ex), Idx, al_cdr(Ex), Bnd, Funs, Stypes, Notc, St, Sr).

%% Expands an inline container constructor sitting in an effect-checked argument position into its own
%% elements (each inheriting the container's element effect), returning `(args . eps)` for one flat
%% tail-recursive scan. The non-element parts of the constructor (a `put` receiver and key) follow the
%% elements with no effect entry, so they are still scanned as ordinary arguments. Everything else is
%% passed through unchanged.
xa_fncap_expand_eff_args(Args, Idx, Eps, Bnd, Aacc, Eacc, Nidx) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(lists:reverse(Aacc), Eacc);
        false ->
            A = al_car(Args),
            Pe = xa_fncap_eff_param_at(Idx, Eps),
            Sp = case (Pe =:= nil orelse Pe =:= []) of
                true -> nil;
                false -> xa_fncap_cont_split(A, Bnd)
            end,
            case (not (Sp =:= nil orelse Sp =:= [])) of
                true ->
                    Es = al_car(Sp),
                    Os = al_cdr(Sp),
                    Ne = xa_list_len(Es),
                    xa_fncap_expand_eff_args(
                        al_cdr(Args),
                        (Idx + 1),
                        Eps,
                        Bnd,
                        xa_rev_prepend(Os, xa_rev_prepend(Es, Aacc)),
                        xa_fncap_all_eff_eps(Es, Nidx, Pe, Eacc),
                        (Nidx + (Ne + xa_list_len(Os)))
                    );
                false ->
                    xa_fncap_expand_eff_args(
                        al_cdr(Args),
                        (Idx + 1),
                        Eps,
                        Bnd,
                        al_cons(A, Aacc),
                        case (Pe =:= nil orelse Pe =:= []) of
                            true -> Eacc;
                            false -> al_cons(al_cons(Nidx, Pe), Eacc)
                        end,
                        (Nidx + 1)
                    )
            end
    end.

%% Worker of `xa-fncap-scan-eff-args` partitioning already-expanded call arguments into `targs` vs normal
xa_fncap_scan_eff_args_loop(Callee, Args, Idx, Eps, Bnd, Funs, Stypes, Notc, St, Sr) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(St, Sr);
        false ->
            A = al_car(Args),
            Pe = xa_fncap_eff_param_at(Idx, Eps),
            case (Pe =:= nil orelse Pe =:= []) of
                true ->
                    xa_fncap_scan_eff_args_loop(
                        Callee,
                        al_cdr(Args),
                        (Idx + 1),
                        Eps,
                        Bnd,
                        Funs,
                        Stypes,
                        Notc,
                        St,
                        al_cons(al_cons(A, Bnd), Sr)
                    );
                false ->
                    Emask = al_nth(1, Pe),
                    Eevars = al_nth(2, Pe),
                    Ecnt = xa_nth_safe(3, Pe),
                    case ((A =:= nil orelse A =:= []) orelse is_number(A) orelse is_list(A)) of
                        true -> xa_fncap_scan_eff_args_loop(Callee, al_cdr(Args), (Idx + 1), Eps, Bnd, Funs, Stypes, Notc, St, Sr);
                        false -> case al_truthy(xa_fncap_is_inline_lam_p(A)) of
                            true -> Lh = xa_parse_lambda_hdr(al_cdr(A)),
                            _Lhok = xa_chk_lam_hdr_types(Lh),
                            Nbnd = xa_sym_set_add_list(al_nth(1, Lh), Bnd),
                            St1 = case al_truthy(xa_uq_ps_has_uniq_p(al_nth(0, Lh))) of
                                true -> xa_fncap_st_uniq(St);
                                false -> St
                            end,
                            St2 = case (al_truthy(xa_pure_typed_binder_p(al_nth(0, Lh))) orelse al_truthy(al_nth(2, Lh))) of
                                true -> xa_fncap_st_uniq_bit(St1, 2);
                                false -> St1
                            end,
                            St3 = xa_fncap_st_targ(St2, [Callee, Emask, Eevars, lam, [Nbnd, al_nth(4, Lh)], Ecnt]),
                            xa_fncap_scan_eff_args_loop(Callee, al_cdr(Args), (Idx + 1), Eps, Bnd, Funs, Stypes, Notc, St3, Sr);
                            false -> case (is_atom(A) andalso (not al_null(xa_fncap_bnd_peff(al_str(A), Bnd)))) of
                                true -> St1_1 = xa_fncap_st_targ(St, [Callee, Emask, Eevars, peff, xa_fncap_bnd_peff(al_str(A), Bnd), Ecnt]),
                                xa_fncap_scan_eff_args_loop(
                                    Callee,
                                    al_cdr(Args),
                                    (Idx + 1),
                                    Eps,
                                    Bnd,
                                    Funs,
                                    Stypes,
                                    Notc,
                                    St1_1,
                                    Sr
                                );
                                false -> case (is_atom(A) andalso al_null(xa_sb_has_p(al_str(A), Bnd))) of
                                    true -> Sn = al_str(A),
                                    case al_truthy(xa_sb_has_p(Sn, Funs)) of
                                        true -> xa_fncap_scan_eff_args_loop(
                                            Callee,
                                            al_cdr(Args),
                                            (Idx + 1),
                                            Eps,
                                            Bnd,
                                            Funs,
                                            Stypes,
                                            Notc,
                                            case (not al_null(xa_fncap_callee_eff_params(Sn, Stypes))) of
                                                true -> xa_fncap_st_targ(
                                                    xa_fncap_st_callee(xa_fncap_st_ind(St), Sn),
                                                    [Callee, Emask, Eevars, dyn, nil, Ecnt]
                                                );
                                                false -> case ((not (Stypes =:= nil orelse Stypes =:= [])) andalso
                                                    (not al_null(xa_sb_get_val((" ?fneffdecl:" ++ Sn), Stypes)))) of
                                                    true -> xa_fncap_st_targ(xa_fncap_st_ind(St), [Callee, Emask, Eevars, dyn, nil, Ecnt]);
                                                    false -> xa_fncap_st_targ(St, [Callee, Emask, Eevars, fn, Sn, Ecnt])
                                                end
                                            end,
                                            Sr
                                        );
                                        false -> case (not al_null(xa_builtin_info(xa_bi_name(Sn)))) of
                                            true -> ExtP = xa_extern_c_p(Sn, Stypes),
                                            Rc = case al_truthy(ExtP) of
                                                true -> "ffi";
                                                false -> xa_op_required_cap(Sn)
                                            end,
                                            Thk = case al_truthy(ExtP) of
                                                true -> nil;
                                                false -> xa_fncap_ho_kind(Sn)
                                            end,
                                            Bm = case (Rc =:= nil orelse Rc =:= []) of
                                                true -> 0;
                                                false -> xa_cap_one_mask(Rc)
                                            end,
                                            case ((Thk =:= 2) orelse (Thk =:= 4) orelse (Thk =:= 5) orelse (Thk =:= 6) orelse (Thk =:= 7)) of
                                                true -> error(("Capability error: " ++ (Sn ++ " cannot be used as first-class value (worker purity requires direct call)")));
                                                false -> case (not (Thk =:= nil orelse Thk =:= [])) of
                                                    true -> xa_fncap_scan_eff_args_loop(
                                                        Callee,
                                                        al_cdr(Args),
                                                        (Idx + 1),
                                                        Eps,
                                                        Bnd,
                                                        Funs,
                                                        Stypes,
                                                        Notc,
                                                        xa_fncap_st_targ(xa_fncap_st_mask(xa_fncap_st_ind(St), Bm), [Callee, Emask, Eevars, dyn, nil, Ecnt]),
                                                        Sr
                                                    );
                                                    false -> xa_fncap_scan_eff_args_loop(
                                                        Callee,
                                                        al_cdr(Args),
                                                        (Idx + 1),
                                                        Eps,
                                                        Bnd,
                                                        Funs,
                                                        Stypes,
                                                        Notc,
                                                        xa_fncap_st_targ(St, [Callee, Emask, Eevars, bi, al_cons(Sn, Bm), Ecnt]),
                                                        Sr
                                                    )
                                                end
                                            end;
                                            false -> xa_fncap_scan_eff_args_loop(
                                                Callee,
                                                al_cdr(Args),
                                                (Idx + 1),
                                                Eps,
                                                Bnd,
                                                Funs,
                                                Stypes,
                                                Notc,
                                                xa_fncap_st_targ(xa_fncap_st_ind(St), [Callee, Emask, Eevars, dyn, nil, Ecnt]),
                                                al_cons(al_cons(A, Bnd), Sr)
                                            )
                                        end
                                    end;
                                    false -> xa_fncap_scan_eff_args_loop(
                                        Callee,
                                        al_cdr(Args),
                                        (Idx + 1),
                                        Eps,
                                        Bnd,
                                        Funs,
                                        Stypes,
                                        Notc,
                                        xa_fncap_st_targ(
                                            case ((Notc =:= nil orelse Notc =:= []) andalso al_truthy(xa_fncap_eff_tracked_p(A, Bnd, Stypes, 0))) of
                                                true -> xa_fncap_st_ind_tracked(St);
                                                false -> xa_fncap_st_ind(St)
                                            end,
                                            [Callee, Emask, Eevars, dyn, nil, Ecnt]
                                        ),
                                        al_cons(al_cons(A, Bnd), Sr)
                                    )
                                end
                            end
                        end
                    end
            end
    end.

%% Classifies an inline container constructor argument whose elements land in a parameter whose element
%% type carries the callee's effect: `1` for a `list`/`vec` literal (every argument is an element), `2` for
%% a `put`/`map-put` insertion (only the value is), `0` for anything else.
xa_fncap_cont_kind(A, Bnd) ->
    case (al_null((is_list(A) andalso A =/= [])) orelse
        al_null(is_atom(al_car(A))) orelse
        al_null(xa_proper_list_p(A)) orelse
        al_null(al_pairp(al_cdr(A))) orelse
        (not al_null(xa_sb_has_p(al_str(al_car(A)), Bnd)))) of
        true -> 0;
        false ->
            Bn = xa_bi_name(al_str(al_car(A))),
            case al_truthy(xa_str_in(Bn, "list", "vec", "__xa_vec_lit")) of
                true -> 1;
                false -> case (al_truthy(xa_str_in(Bn, "put", "map-put")) andalso (xa_list_len(al_cdr(A)) =:= 3)) of
                    true -> 2;
                    false -> 0
                end
            end
    end.

%% Recognizes an inline container constructor argument (`(list ...)`, `(vec ...)`, `#(...)`,
%% `(put m k v)`) whose elements land in a parameter whose element type carries the callee's effect, so
%% each element is checked against that effect instead of counting as an unconstrained escape.
xa_fncap_container_ctor_p(A, Bnd) ->
    (xa_fncap_cont_kind(A, Bnd) > 0).

%% Tags each argument of a `list`/`vec` literal as an element candidate for `xa-fncap-cont-split-loop`.
xa_fncap_cont_items(Xs, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false -> xa_fncap_cont_items(al_cdr(Xs), al_cons(al_cons(al_car(Xs), true), Acc))
    end.

%% Worklist flattening nested container constructors into `(elems . others)`: an item marked an element
%% candidate becomes an element unless it is itself a container, in which case its own parts are queued.
%% `n` bounds the work so a pathological literal cannot blow up the scan; exceeding it gives up (`nil`),
%% which leaves the argument opaque exactly as before this expansion existed.
xa_fncap_cont_split_loop(Stk, Bnd, Elems, Others, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(lists:reverse(Elems), lists:reverse(Others));
        false -> case (N > 512) of
            true -> nil;
            false -> It = al_car(Stk),
            X = al_car(It),
            Rem = al_cdr(Stk),
            K = xa_fncap_cont_kind(X, Bnd),
            case (K =:= 1) of
                true -> xa_fncap_cont_split_loop(
                    xa_append_fast(xa_fncap_cont_items(al_cdr(X), nil), Rem),
                    Bnd,
                    Elems,
                    Others,
                    (N + 1)
                );
                false -> case (K =:= 2) of
                    true -> As = al_cdr(X),
                    xa_fncap_cont_split_loop(
                        [[al_nth(0, As)] | [[al_nth(1, As)] | al_cons(al_cons(al_nth(2, As), true), Rem)]],
                        Bnd,
                        Elems,
                        Others,
                        (N + 1)
                    );
                    false -> case al_null(al_cdr(It)) of
                        true -> xa_fncap_cont_split_loop(Rem, Bnd, Elems, al_cons(X, Others), (N + 1));
                        false -> xa_fncap_cont_split_loop(Rem, Bnd, al_cons(X, Elems), Others, (N + 1))
                    end
                end
            end
        end
    end.

%% Splits a container-constructor argument into the element expressions that inherit the parameter's
%% element effect and the remaining sub-expressions that stay ordinary arguments, flattening nested
%% containers so `(list (list io-fn))` and `(put (make-map) "k" io-fn)` are checked element by element.
%% Returns `(elems . others)`, or `nil` when the argument is not a container constructor.
xa_fncap_cont_split(A, Bnd) ->
    case al_null(xa_fncap_container_ctor_p(A, Bnd)) of
        true -> nil;
        false -> xa_fncap_cont_split_loop([al_cons(A, true)], Bnd, nil, nil, 0)
    end.

%% Prepends onto `acc` a positional effect entry for EVERY element of a container constructor, each
%% carrying the element effect `pe` of the parameter the container flows into, tagged `"cont"` so the
%% module-wide laundering check can tell a closure built into a container from one passed directly.
xa_fncap_all_eff_eps(Xs, Idx, Pe, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            xa_fncap_all_eff_eps(
                al_cdr(Xs),
                (Idx + 1),
                Pe,
                al_cons([Idx | ["eff", al_nth(1, Pe), al_nth(2, Pe), "cont"]], Acc)
            )
    end.

%% Returns `(name . eps)` when the target of a `funcall`/`apply`/`spawn` is an unshadowed user function with
%% effect-typed callback parameters (whose arguments must be checked like a direct call's), else `nil`.
xa_fncap_cb_target(Args, Bnd, Funs, Stypes) ->
    case ((is_list(Args) andalso Args =/= []) andalso
        is_atom(al_car(Args)) andalso
        (not al_null(al_car(Args))) andalso
        al_null(xa_sb_has_p(al_str(al_car(Args)), Bnd))) of
        true ->
            Tn = al_str(al_car(Args)),
            case al_truthy(xa_sb_has_p(Tn, Funs)) of
                true ->
                    Eps = xa_fncap_callee_eff_params(Tn, Stypes),
                    case (Eps =:= nil orelse Eps =:= []) of
                        true -> nil;
                        false -> al_cons(Tn, Eps)
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Records an unchecked dynamic (`'dyn`, plus `ind`) argument for every effect-typed parameter at index >= `from`
%% (the ones an `apply`/`spawn` feeds from a runtime list).
xa_fncap_dyn_eff_params(Callee, Eps, From, St) ->
    case (Eps =:= nil orelse Eps =:= []) of
        true -> St;
        false -> case (al_car(al_car(Eps)) >= From) of
            true -> Pe = al_cdr(al_car(Eps)),
            xa_fncap_dyn_eff_params(
                Callee,
                al_cdr(Eps),
                From,
                xa_fncap_st_targ(xa_fncap_st_ind(St), [Callee, al_nth(1, Pe), al_nth(2, Pe), dyn, nil])
            );
            false -> xa_fncap_dyn_eff_params(Callee, al_cdr(Eps), From, St)
        end
    end.

%% Scans `(funcall F a ...)`, `(apply F a ... xs)` or `(spawn F xs)` for a user function F with effect-typed
%% callback parameters: positional arguments get the direct-call typed-effect checks, list-fed ones count as `'dyn`.
xa_fncap_scan_ho_cb(Bn, Cbt, Args, Bnd, Rem, Funs, St, Effctx) ->
    Tn = al_car(Cbt),
    Eps = al_cdr(Cbt),
    Rest = al_cdr(Args),
    Nrest = xa_list_len(Rest),
    Abnd = xa_fncap_noret(Bnd, Effctx),
    Npos = case (Bn =:= "funcall") of
        true -> Nrest;
        false -> case ((Bn =:= "apply") andalso (Nrest > 0)) of
            true -> (Nrest - 1);
            false -> 0
        end
    end,
    Td = xa_take_drop(Rest, Npos, nil),
    Pr = xa_fncap_scan_eff_args(
        Tn,
        al_car(Td),
        0,
        Eps,
        Abnd,
        Funs,
        al_nth(0, Effctx),
        xa_nth_safe(3, Effctx),
        xa_fncap_st_callee(St, Tn),
        xa_push_exprs_with(Abnd, Rem, al_cdr(Td))
    ),
    St1 = case (Bn =:= "funcall") of
        true -> al_car(Pr);
        false -> xa_fncap_dyn_eff_params(Tn, Eps, Npos, al_car(Pr))
    end,
    St2 = case al_truthy(xa_fncap_fn_nom_evars_p(Tn, al_nth(0, Effctx))) of
        true -> xa_fncap_st_ind(St1);
        false -> St1
    end,
    xa_fncap_scan_loop(al_cdr(Pr), Funs, St2, Effctx).

%% Pushes only compound expressions and symbols from `xs` paired with `bnd` onto the capability scan stack,
%% skipping inert literals (numbers, strings, `nil`, `t`, floats).
xa_fncap_push_exprs(Bnd, Acc, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            X = al_car(Xs),
            xa_fncap_push_exprs(
                Bnd,
                case ((is_list(X) andalso X =/= []) orelse is_atom(X)) of
                    true -> al_cons(al_cons(X, Bnd), Acc);
                    false -> Acc
                end,
                al_cdr(Xs)
            )
    end.

%% Sets `hasu` bit 16 on capability scan state `st` when `nm` names a function with `!unique` parameters in `fidx`.
xa_fncap_mark_uq_name(St, Nm, Effctx) ->
    Idx = xa_nth_safe(6, Effctx),
    case ((Idx =:= nil orelse Idx =:= []) orelse (al_len(Idx) < 5)) of
        true -> St;
        false ->
            Up = al_at(Idx, 4),
            case (Up =:= nil orelse Up =:= []) of
                true -> St;
                false -> case maps:is_key(Nm, al_car(Up)) of
                    true -> xa_fncap_st_uniq_bit(St, 16);
                    false -> case (al_truthy(xa_str_has_upper_p(Nm, 0, al_len(Nm))) andalso
                        maps:is_key(string:lowercase(Nm), al_cdr(Up))) of
                        true -> xa_fncap_st_uniq_bit(St, 16);
                        false -> St
                    end
                end
            end
    end.

%% True when any name in list `nms` matches an entry in string-keyed uniqueness table `up` `(exact-map . low-map)`.
xa_fncap_names_in_up_p(Nms, Up) ->
    case (Nms =:= nil orelse Nms =:= []) of
        true -> nil;
        false ->
            Nm = al_car(Nms),
            case (maps:is_key(Nm, al_car(Up)) orelse
                (al_truthy(xa_str_has_upper_p(Nm, 0, al_len(Nm))) andalso
                    maps:is_key(string:lowercase(Nm), al_cdr(Up)))) of
                true -> true;
                false -> xa_fncap_names_in_up_p(al_cdr(Nms), Up)
            end
    end.

%% True when any typed-effect argument in `targs` (recursing into `'lamrec`) references a `!unique`-param function in `up`.
xa_fncap_targs_in_up_p(Stk, Up) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Ta = al_car(Stk),
            Rem = al_cdr(Stk),
            Kind = al_nth(3, Ta),
            Aval = al_nth(4, Ta),
            case (Kind =:= fn) of
                true -> case (maps:is_key(Aval, al_car(Up)) orelse
                    (al_truthy(xa_str_has_upper_p(Aval, 0, al_len(Aval))) andalso
                        maps:is_key(string:lowercase(Aval), al_cdr(Up)))) of
                    true -> true;
                    false -> xa_fncap_targs_in_up_p(Rem, Up)
                end;
                false -> case (Kind =:= lamrec) of
                    true -> xa_fncap_targs_in_up_p(xa_append_fast(al_nth(9, Aval), Rem), Up);
                    false -> xa_fncap_targs_in_up_p(Rem, Up)
                end
            end
    end.

%% Builds a string-keyed `(exact-map . low-map)` of `!unique`-parameter function names from `utbl` for fused scanning.
xa_fncap_build_upstr_loop(Ks, Utbl, Em, Lm) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true ->
            case (al_len(Em) =:= 0) of
                true -> nil;
                false -> al_cons(Em, Lm)
            end;
        false ->
            Fn = al_car(Ks),
            Uhit = xa_sb_get_val(Fn, Utbl),
            case ((is_list(Uhit) andalso Uhit =/= []) andalso (not al_null(al_car(Uhit)))) of
                true ->
                    xa_fncap_build_upstr_loop(
                        al_cdr(Ks),
                        Utbl,
                        al_put(Em, Fn, true),
                        al_put(Lm, string:lowercase(Fn), true)
                    );
                false -> xa_fncap_build_upstr_loop(al_cdr(Ks), Utbl, Em, Lm)
            end
    end.

%% Builds the string-keyed `!unique`-parameter set from `utbl`'s `" ?uq_pfns"` list (falling back to all `utbl` keys).
xa_fncap_build_upstr(Utbl) ->
    case (Utbl =:= nil orelse Utbl =:= []) of
        true -> nil;
        false ->
            Pfns = xa_sb_get_val(" ?uq_pfns", Utbl),
            case (not (Pfns =:= nil orelse Pfns =:= [])) of
                true -> xa_fncap_build_upstr_loop(Pfns, Utbl, #{}, #{});
                false -> xa_fncap_build_upstr_loop(maps:keys(Utbl), Utbl, #{}, #{})
            end
    end.

%% True when capability summary `rec1` needs uniqueness checking (uses `with-arena`/`__xa_uniq`/unique lambda or
%% references any `!unique`-parameter function via calls, escapes, parallel workers, or typed-effect args).
xa_fncap_rec_needs_uq_p(Rec1, Fidx) ->
    H = al_nth(9, Rec1),
    case (not ((H band 17) =:= 0)) of
        true -> true;
        false -> case ((Fidx =:= nil orelse Fidx =:= []) orelse (al_len(Fidx) < 5) orelse al_null(al_at(Fidx, 4))) of
            true -> nil;
            false -> Up = al_at(Fidx, 4),
            case xa_fncap_names_in_up_p(al_nth(2, Rec1), Up) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_fncap_names_in_up_p(al_nth(6, Rec1), Up) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (not al_null(al_nth(10, Rec1))) of
                                true ->
                                    xa_fncap_targs_in_up_p(al_nth(10, Rec1), Up);
                                false -> nil
                            end
                    end
            end
        end
    end.

%% Scans a non-special call form `(hn args...)`, validating `xa-try` thunk arity, higher-order calls,
%% `extern-c` calls, local effect variables, and callee typed-effect arguments.
xa_fncap_scan_call(Hn, Args, Bnd, Rem, Funs, St, Effctx) ->
    Abnd = case (al_null(xa_nth_safe(4, Effctx)) orelse al_truthy(xa_fncap_ret_ctor_p(Hn, Bnd))) of
        true -> Bnd;
        false -> xa_fncap_noret(Bnd, Effctx)
    end,
    S1 = xa_fncap_push_exprs(Abnd, Rem, Args),
    St_1 = xa_fncap_mark_uq_name(St, Hn, Effctx),
    case (((Hn =:= "__xa_b_xa-try") orelse
            ((Hn =:= "xa-try") andalso
                al_null(xa_sb_has_p(Hn, Bnd)) andalso
                al_null(xa_sb_get_val(Hn, Funs)) andalso
                al_null(xa_extern_c_p(Hn, al_nth(0, Effctx))))) andalso
        (is_list(Args) andalso Args =/= []) andalso
        al_null(al_cdr(Args)) andalso
        al_truthy(xa_fncap_is_inline_lam_p(al_car(Args))) andalso
        al_pairp(al_car(al_cdr(al_car(Args))))) of
        true -> error(("Type error: xa-try expects a 0-argument thunk, got " ++ (al_str(xa_list_len(al_car(al_cdr(al_car(Args))))) ++ "-arg lambda")));
        false -> case ((Hn =:= "__xa_par_run") orelse (Hn =:= "__xa_future")) of
            true -> xa_fncap_scan_ho(xa_fncap_ho_kind(Hn), Args, Bnd, Rem, Funs, St_1, Effctx);
            false -> case ((Hn =:= "__xa_par_vec") orelse (Hn =:= "__xa_par_ref")) of
                true -> xa_fncap_scan_loop(S1, Funs, St_1, Effctx);
                false -> Bh = xa_avl_get(Hn, Bnd),
                case (not (Bh =:= nil orelse Bh =:= [])) of
                    true -> Bv = al_cdr(Bh),
                    case ((is_list(Bv) andalso Bv =/= []) andalso
                        (al_car(Bv) =:= "eff") andalso
                        al_null(xa_nth_safe(3, Bv))) of
                        true -> _Evok = xa_fncap_chk_evars_decl(al_nth(2, Bv), al_nth(2, Effctx), al_nth(1, Effctx), ("calling " ++ Hn)),
                        St1 = xa_fncap_st_evars(xa_fncap_st_mask(St_1, al_nth(1, Bv)), al_nth(2, Bv)),
                        xa_fncap_scan_loop(S1, Funs, St1, Effctx);
                        false -> case (Bv =:= 'local-lam') of
                            true -> xa_fncap_scan_loop(S1, Funs, St_1, Effctx);
                            false -> xa_fncap_scan_loop(S1, Funs, xa_fncap_st_ind(St_1), Effctx)
                        end
                    end;
                    false -> case al_truthy(xa_extern_c_p(Hn, al_nth(0, Effctx))) of
                        true -> xa_fncap_scan_loop(S1, Funs, xa_fncap_st_cap(St_1, "ffi"), Effctx);
                        false -> Frec = xa_sb_get_val(Hn, Funs),
                        case (not (Frec =:= nil orelse Frec =:= [])) of
                            true ->
                                case (xa_list_len(Args) =:= al_nth(1, Frec)) of
                                    true ->
                                        St1_1 = xa_fncap_st_callee(St_1, Hn),
                                        Idx = xa_nth_safe(6, Effctx),
                                        Eps = case (not (Idx =:= nil orelse Idx =:= [])) of
                                            true ->
                                                Epm = al_at(Idx, 2),
                                                case (Epm =:= nil orelse Epm =:= []) of
                                                    true -> nil;
                                                    false -> maps:get(Hn, Epm, nil)
                                                end;
                                            false -> xa_fncap_callee_eff_params(Hn, al_nth(0, Effctx))
                                        end,
                                        case (Eps =:= nil orelse Eps =:= []) of
                                            true -> xa_fncap_scan_loop(S1, Funs, St1_1, Effctx);
                                            false ->
                                                Pr = xa_fncap_scan_eff_args(
                                                    Hn,
                                                    Args,
                                                    0,
                                                    Eps,
                                                    Abnd,
                                                    Funs,
                                                    al_nth(0, Effctx),
                                                    xa_nth_safe(3, Effctx),
                                                    St1_1,
                                                    Rem
                                                ),
                                                xa_fncap_scan_loop(al_cdr(Pr), Funs, al_car(Pr), Effctx)
                                        end;
                                    false -> xa_fncap_scan_loop(S1, Funs, xa_fncap_st_ind(St_1), Effctx)
                                end;
                            false ->
                                Hk = xa_fncap_ho_kind(Hn),
                                Cbt = case ((Hk =:= 0) orelse (Hk =:= 3)) of
                                    true -> xa_fncap_cb_target(Args, Bnd, Funs, al_nth(0, Effctx));
                                    false -> nil
                                end,
                                case (not (Cbt =:= nil orelse Cbt =:= [])) of
                                    true -> xa_fncap_scan_ho_cb(
                                        xa_bi_name(Hn),
                                        Cbt,
                                        Args,
                                        Bnd,
                                        Rem,
                                        Funs,
                                        xa_fncap_st_cap(St_1, xa_fncap_ho_req(Hk)),
                                        Effctx
                                    );
                                    false -> case (not (Hk =:= nil orelse Hk =:= [])) of
                                        true -> xa_fncap_scan_ho(Hk, Args, Bnd, Rem, Funs, St_1, Effctx);
                                        false -> Bn = xa_bi_name(Hn),
                                        S2 = case (((Bn =:= "null") orelse (Bn =:= "not") orelse (Bn =:= "functionp")) andalso
                                            (is_list(Args) andalso Args =/= []) andalso
                                            al_null(al_cdr(Args)) andalso
                                            is_atom(al_car(Args)) andalso
                                            al_truthy(xa_sb_has_p(" ?has_eff_bnd", Bnd)) andalso
                                            (not al_null(xa_fncap_bnd_peff(al_str(al_car(Args)), Bnd)))) of
                                            true -> Rem;
                                            false -> S1
                                        end,
                                        xa_fncap_scan_loop(S2, Funs, xa_fncap_st_cap(St_1, xa_op_call_required_cap(Hn, Args)), Effctx)
                                    end
                                end
                        end
                    end
                end
            end
        end
    end.

%% Tests whether symbol name `nm` appears in a list of binding symbols `syms`.
xa_fncap_sym_in_list_p(Nm, Syms) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> nil;
        false -> case (is_atom(al_car(Syms)) andalso (al_str(al_car(Syms)) =:= Nm)) of
            true -> true;
            false -> xa_fncap_sym_in_list_p(Nm, al_cdr(Syms))
        end
    end.

%% Counts bindings in `bnds` whose bound variable name equals `nm` to detect duplicate parallel `let` binders.
xa_fncap_dup_bnd_p(Nm, Bnds, Cnt) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> (Cnt > 1);
        false -> case (al_pairp(al_car(Bnds)) andalso
            is_atom(xa_mac_bnd_var(al_car(Bnds))) andalso
            (al_str(xa_mac_bnd_var(al_car(Bnds))) =:= Nm)) of
            true -> xa_fncap_dup_bnd_p(Nm, al_cdr(Bnds), (Cnt + 1));
            false -> xa_fncap_dup_bnd_p(Nm, al_cdr(Bnds), Cnt)
        end
    end.

%% Tests whether any parameter spec in a lambda's `rawps` carries an explicit `(fn ... eff)` effect annotation.
xa_fncap_lam_has_eff_param_p(Rawps) ->
    case al_null((is_list(Rawps) andalso Rawps =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Rawps)) andalso
            al_pairp(al_cdr(al_car(Rawps))) andalso
            (not al_null(xa_fncap_rawt_fn_eff(al_nth(1, al_car(Rawps)))))) of
            true -> true;
            false -> xa_fncap_lam_has_eff_param_p(al_cdr(Rawps))
        end
    end.

%% Pushes every RHS of a `let` binding list onto the direct-call escape-check stack, returning `'bad` on malformed entries.
xa_fncap_direct_push_let_rhss(Bnds, InLam, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Stk;
        false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
            true -> bad;
            false -> B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(al_pairp(al_cdr(B)))) of
                true -> bad;
                false -> xa_fncap_direct_push_let_rhss(al_cdr(Bnds), InLam, al_cons(al_cons(al_nth(1, B), InLam), Stk))
            end
        end
    end.

%% Checks whether any binding in a `let` binding list shadows `nm`, returning `'bad` on malformed binding lists.
xa_fncap_direct_let_shadows_p(Bnds, Nm) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> nil;
        false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
            true -> bad;
            false -> case (al_null(al_pairp(al_car(Bnds))) orelse al_null(is_atom(xa_mac_bnd_var(al_car(Bnds))))) of
                true -> bad;
                false -> case (al_str(xa_mac_bnd_var(al_car(Bnds))) =:= Nm) of
                    true -> true;
                    false -> xa_fncap_direct_let_shadows_p(al_cdr(Bnds), Nm)
                end
            end
        end
    end.

%% Sequentially pushes `let*` RHSs (and `body` if `nm` is never shadowed) onto the direct-call escape-check stack.
xa_fncap_direct_push_letstar(Bnds, Body, Nm, InLam, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_push_exprs_with(InLam, Stk, Body);
        false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
            true -> bad;
            false -> B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse
                al_null(al_pairp(al_cdr(B))) orelse
                al_null(is_atom(xa_mac_bnd_var(B)))) of
                true -> bad;
                false ->
                    S1 = al_cons(al_cons(al_nth(1, B), InLam), Stk),
                    case (al_str(xa_mac_bnd_var(B)) =:= Nm) of
                        true -> S1;
                        false -> xa_fncap_direct_push_letstar(al_cdr(Bnds), Body, Nm, InLam, S1)
                    end
            end
        end
    end.

%% Pushes all `cond` clause expressions onto the direct-call escape-check stack, returning `'bad` on malformed clauses.
xa_fncap_direct_push_cond(Cls, InLam, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false -> case (al_null((is_list(Cls) andalso Cls =/= [])) orelse
            al_null(al_pairp(al_car(Cls))) orelse
            al_null(xa_proper_list_p(al_car(Cls)))) of
            true -> bad;
            false -> xa_fncap_direct_push_cond(al_cdr(Cls), InLam, xa_push_exprs_with(InLam, Stk, al_car(Cls)))
        end
    end.

%% Pushes all `case` clause bodies (skipping key datums) onto the direct-call escape-check stack, returning `'bad` on malformed clauses.
xa_fncap_direct_push_case(Cls, InLam, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false -> case (al_null((is_list(Cls) andalso Cls =/= [])) orelse
            al_null(al_pairp(al_car(Cls))) orelse
            al_null(xa_proper_list_p(al_car(Cls)))) of
            true -> bad;
            false -> xa_fncap_direct_push_case(al_cdr(Cls), InLam, xa_push_exprs_with(InLam, Stk, al_cdr(al_car(Cls))))
        end
    end.

%% Explicit-stack escape verifier proving local binding `nm` is never mutated, never captured by any nested `lambda`,
%% and never referenced outside direct same-level call head position `(nm arg ...)`.
xa_fncap_var_direct_loop(Stk, Nm) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(It),
            InLam = al_cdr(It),
            case is_atom(Expr) of
                true -> case (al_str(Expr) =:= Nm) of
                    true -> nil;
                    false -> xa_fncap_var_direct_loop(Rem, Nm)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_fncap_var_direct_loop(Rem, Nm);
                    false -> case al_null(xa_proper_list_p(Expr)) of
                        true -> nil;
                        false -> Hd = al_car(Expr),
                        Args = al_cdr(Expr),
                        case al_null(is_atom(Hd)) of
                            true -> xa_fncap_var_direct_loop(xa_push_exprs_with(InLam, Rem, Expr), Nm);
                            false ->
                                case Hd of
                                    quote -> xa_fncap_var_direct_loop(Rem, Nm);
                                    'let' -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                        true -> nil;
                                        false ->
                                            S1 = xa_fncap_direct_push_let_rhss(al_car(Args), InLam, Rem),
                                            Sh = xa_fncap_direct_let_shadows_p(al_car(Args), Nm),
                                            case ((S1 =:= bad) orelse (Sh =:= bad)) of
                                                true -> nil;
                                                false ->
                                                    xa_fncap_var_direct_loop(
                                                        case al_truthy(Sh) of
                                                            true -> S1;
                                                            false -> xa_push_exprs_with(InLam, S1, al_cdr(Args))
                                                        end,
                                                        Nm
                                                    )
                                            end
                                    end;
                                    'let*' -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                        true -> nil;
                                        false ->
                                            S1_1 = xa_fncap_direct_push_letstar(al_car(Args), al_cdr(Args), Nm, InLam, Rem),
                                            case (S1_1 =:= bad) of
                                                true -> nil;
                                                false -> xa_fncap_var_direct_loop(S1_1, Nm)
                                            end
                                    end;
                                    AlCase_1 when AlCase_1 =:= 'mv-let'; AlCase_1 =:= bind -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                        al_null(al_pairp(al_cdr(Args))) orelse
                                        al_null(al_pairp(al_cdr(al_cdr(Args)))) orelse
                                        al_null(xa_proper_list_p(al_car(Args)))) of
                                        true -> nil;
                                        false ->
                                            Sh_1 = xa_fncap_sym_in_list_p(Nm, xa_pure_param_names(al_car(Args), nil)),
                                            S1_2 = al_cons(al_cons(al_nth(1, Args), InLam), case al_truthy(Sh_1) of
    true -> Rem;
    false -> xa_push_exprs_with(InLam, Rem, al_cdr(al_cdr(Args)))
end),
                                            xa_fncap_var_direct_loop(S1_2, Nm)
                                    end;
                                    lambda -> case al_null((is_list(Args) andalso Args =/= [])) of
                                        true -> nil;
                                        false ->
                                            Lh = xa_parse_lambda_hdr(Args),
                                            case al_truthy(xa_fncap_sym_in_list_p(Nm, al_nth(1, Lh))) of
                                                true -> xa_fncap_var_direct_loop(Rem, Nm);
                                                false -> xa_fncap_var_direct_loop(xa_push_exprs_with(true, Rem, al_nth(4, Lh)), Nm)
                                            end
                                    end;
                                    'cond' -> S1_3 = xa_fncap_direct_push_cond(Args, InLam, Rem),
                                    case (S1_3 =:= bad) of
                                        true -> nil;
                                        false -> xa_fncap_var_direct_loop(S1_3, Nm)
                                    end;
                                    'case' -> case al_null((is_list(Args) andalso Args =/= [])) of
                                        true -> nil;
                                        false ->
                                            S1_4 = xa_fncap_direct_push_case(al_cdr(Args), InLam, al_cons(al_cons(al_car(Args), InLam), Rem)),
                                            case (S1_4 =:= bad) of
                                                true -> nil;
                                                false -> xa_fncap_var_direct_loop(S1_4, Nm)
                                            end
                                    end;
                                    AlCase_2 when AlCase_2 =:= 'if'; AlCase_2 =:= 'and'; AlCase_2 =:= 'or'; AlCase_2 =:= progn; AlCase_2 =:= 'catch-return'; AlCase_2 =:= 'return-val'; AlCase_2 =:= values; AlCase_2 =:= 'with-arena' -> xa_fncap_var_direct_loop(xa_push_exprs_with(InLam, Rem, Args), Nm);
                                    _ -> Hn = al_str(Hd),
                                    case (Hn =:= "__xa_vec_lit") of
                                        true -> xa_fncap_var_direct_loop(Rem, Nm);
                                        false -> case (Hn =:= "__xa_setq") of
                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                al_null(al_pairp(al_cdr(Args))) orelse
                                                al_null(is_atom(al_car(Args)))) of
                                                true -> nil;
                                                false -> case (al_str(al_car(Args)) =:= Nm) of
                                                    true -> nil;
                                                    false -> xa_fncap_var_direct_loop(al_cons(al_cons(al_nth(1, Args), InLam), Rem), Nm)
                                                end
                                            end;
                                            false -> case (Hn =:= "__xa_uniq") of
                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                    true -> nil;
                                                    false -> xa_fncap_var_direct_loop(al_cons(al_cons(al_nth(1, Args), InLam), Rem), Nm)
                                                end;
                                                false -> case (Hn =:= "__xa_while") of
                                                    true -> xa_fncap_var_direct_loop(xa_push_exprs_with(InLam, Rem, Args), Nm);
                                                    false -> case (Hn =:= Nm) of
                                                        true -> case al_truthy(InLam) of
                                                            true -> nil;
                                                            false -> xa_fncap_var_direct_loop(xa_push_exprs_with(InLam, Rem, Args), Nm)
                                                        end;
                                                        false -> xa_fncap_var_direct_loop(xa_push_exprs_with(InLam, Rem, Args), Nm)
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

%% Processes parallel `let` bindings for `xa-fncap-scan-loop`: inlines non-escaping local lambda bodies directly into
%% the enclosing scan state (binding `'local-lam` in `nbnd`) so direct calls require no `!dyn`. An initializer is
%% scanned outside return position, and a name bound to an effect-tracked projection keeps that status.
xa_fncap_scan_let_bnds(Bnds, Allb, Body, Obnd, Nbnd, Funs, St, Stk, Effctx) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> [Nbnd, St, Stk];
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(al_pairp(al_cdr(B)))) of
                true -> xa_fncap_scan_let_bnds(al_cdr(Bnds), Allb, Body, Obnd, Nbnd, Funs, St, Stk, Effctx);
                false ->
                    V0 = al_car(B),
                    Rhs = al_nth(1, B),
                    Nm = al_str(xa_mac_bnd_var(B)),
                    case (is_atom(V0) andalso
                        (not (V0 =:= nil orelse V0 =:= [])) andalso
                        al_null(al_cdr(al_cdr(B))) andalso
                        al_truthy(xa_fncap_is_inline_lam_p(Rhs)) andalso
                        al_null(xa_fncap_dup_bnd_p(Nm, Allb, 0)) andalso
                        al_truthy(begin
                            Lh = xa_parse_lambda_hdr(al_cdr(Rhs)),
                            case al_null(xa_fncap_lam_has_eff_param_p(al_nth(0, Lh))) of
                                true ->
                                    xa_fncap_var_direct_loop(xa_push_exprs_with(nil, nil, Body), Nm);
                                false -> nil
                            end
                        end)) of
                        true ->
                            Lh_1 = xa_parse_lambda_hdr(al_cdr(Rhs)),
                            Lbnd = xa_fncap_bind_lam_params(al_nth(0, Lh_1), Obnd),
                            St1 = case al_truthy(xa_uq_ps_has_uniq_p(al_nth(0, Lh_1))) of
                                true -> xa_fncap_st_uniq(St);
                                false -> St
                            end,
                            St2 = xa_fncap_st_uniq_bit(
                                St1,
                                case (al_truthy(xa_pure_typed_binder_p(al_nth(0, Lh_1))) orelse al_truthy(al_nth(2, Lh_1))) of
                                    true -> 10;
                                    false -> 8
                                end
                            ),
                            Stk1 = xa_push_exprs_with(Lbnd, Stk, al_nth(4, Lh_1)),
                            xa_fncap_scan_let_bnds(
                                al_cdr(Bnds),
                                Allb,
                                Body,
                                Obnd,
                                xa_avl_put(Nm, 'local-lam', Nbnd),
                                Funs,
                                St2,
                                Stk1,
                                Effctx
                            );
                        false ->
                            xa_fncap_scan_let_bnds(
                                al_cdr(Bnds),
                                Allb,
                                Body,
                                Obnd,
                                xa_fncap_put_bnd(Nm, xa_fncap_let_bnd_val(B, Rhs, Obnd, Funs, Effctx), Nbnd),
                                Funs,
                                St,
                                al_cons(al_cons(Rhs, xa_fncap_noret(Obnd, Effctx)), Stk),
                                Effctx
                            )
                    end
            end
    end.

%% Processes sequential `let*` bindings for `xa-fncap-scan-loop`, inlining non-escaping local lambda bodies directly
%% into the enclosing scan state (binding `'local-lam`) when remaining bindings and body only direct-call it.
xa_fncap_scan_letstar_bnds(Bnds, Body, Cbnd, Funs, St, Stk, Effctx) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> [Cbnd, St, Stk];
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(al_pairp(al_cdr(B)))) of
                true -> xa_fncap_scan_letstar_bnds(al_cdr(Bnds), Body, Cbnd, Funs, St, Stk, Effctx);
                false ->
                    V0 = al_car(B),
                    Rhs = al_nth(1, B),
                    Nm = al_str(xa_mac_bnd_var(B)),
                    Tail = al_cdr(Bnds),
                    case (is_atom(V0) andalso
                        (not (V0 =:= nil orelse V0 =:= [])) andalso
                        al_null(al_cdr(al_cdr(B))) andalso
                        al_truthy(xa_fncap_is_inline_lam_p(Rhs)) andalso
                        al_truthy(begin
                            Lh = xa_parse_lambda_hdr(al_cdr(Rhs)),
                            case al_null(xa_fncap_lam_has_eff_param_p(al_nth(0, Lh))) of
                                true ->
                                    begin
                                        S0 = xa_fncap_direct_push_letstar(Tail, Body, Nm, nil, nil),
                                        case (not (S0 =:= bad)) of true -> xa_fncap_var_direct_loop(S0, Nm); false -> nil end
                                    end;
                                false -> nil
                            end
                        end)) of
                        true ->
                            Lh_1 = xa_parse_lambda_hdr(al_cdr(Rhs)),
                            Lbnd = xa_fncap_bind_lam_params(al_nth(0, Lh_1), Cbnd),
                            St1 = case al_truthy(xa_uq_ps_has_uniq_p(al_nth(0, Lh_1))) of
                                true -> xa_fncap_st_uniq(St);
                                false -> St
                            end,
                            St2 = xa_fncap_st_uniq_bit(
                                St1,
                                case (al_truthy(xa_pure_typed_binder_p(al_nth(0, Lh_1))) orelse al_truthy(al_nth(2, Lh_1))) of
                                    true -> 10;
                                    false -> 8
                                end
                            ),
                            Stk1 = xa_push_exprs_with(Lbnd, Stk, al_nth(4, Lh_1)),
                            xa_fncap_scan_letstar_bnds(Tail, Body, xa_avl_put(Nm, 'local-lam', Cbnd), Funs, St2, Stk1, Effctx);
                        false ->
                            xa_fncap_scan_letstar_bnds(
                                Tail,
                                Body,
                                xa_fncap_put_bnd(Nm, xa_fncap_let_bnd_val(B, Rhs, Cbnd, Funs, Effctx), Cbnd),
                                Funs,
                                St,
                                al_cons(al_cons(Rhs, xa_fncap_noret(Cbnd, Effctx)), Stk),
                                Effctx
                            )
                    end
            end
    end.

%% Component types of a declared `(values T0 T1 ...)` return type, or `nil` for any other return type.
xa_fncap_values_comps(Rawret) ->
    case ((is_list(Rawret) andalso Rawret =/= []) andalso
        al_truthy(xa_proper_list_p(Rawret)) andalso
        is_atom(al_car(Rawret)) andalso
        (string:lowercase(al_str(al_car(Rawret))) =:= "values")) of
        true -> al_cdr(Rawret);
        false -> nil
    end.

%% Pushes the operands of a `(values ...)`, keeping return-position status only on the components whose
%% declared return-type slot publishes an effect variable. C2 hid an effectful callback in the `(vec any)`
%% component of a `(values (Box !e) (vec any))` return, which publishes none and must not be covered.
xa_fncap_push_values_loop(Args, Idx, Comps, Bnd, Nbnd, Stk) ->
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> Stk;
        false ->
            xa_fncap_push_values_loop(
                al_cdr(Args),
                (Idx + 1),
                Comps,
                Bnd,
                Nbnd,
                al_cons(al_cons(al_car(Args), case al_null(xa_fncap_rawt_evars([xa_nth_safe(Idx, Comps)], nil)) of
                    true -> Nbnd;
                    false -> Bnd
                end), Stk)
            )
    end.

%% Entry point of `xa-fncap-push-values-loop`, skipped when the function publishes no effect variable at all.
xa_fncap_push_values(Args, Bnd, Rem, Effctx) ->
    case al_null(xa_nth_safe(4, Effctx)) of
        true -> xa_push_exprs_with(Bnd, Rem, Args);
        false ->
            xa_fncap_push_values_loop(
                Args,
                0,
                xa_fncap_values_comps(xa_nth_safe(5, Effctx)),
                Bnd,
                xa_fncap_noret(Bnd, Effctx),
                Rem
            )
    end.

%% Explicit-stack per-function capability/effect scanner tracking caps, callees, escapes (escaping `!e` callbacks need
%% `!e` declared), parallel workers, typed-effect args, and `!T`/typed binders (alias-expanded `!` binders rejected).
xa_fncap_scan_loop(Stk, Funs, St, Effctx) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> St;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(It),
            Bnd = al_cdr(It),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                Bh = xa_avl_get(Nm, Bnd),
                case (Bh =:= nil orelse Bh =:= []) of
                    true -> case (((al_len(Nm) > 0) andalso
                            (al_at(Nm, 0) =:= 95) andalso
                            ((Nm =:= "__xa_par_run") orelse (Nm =:= "__xa_future"))) orelse
                        (Expr =:= pmap) orelse
                        (Expr =:= 'pmap-vec') orelse
                        (Expr =:= pfold)) of
                        true -> error(("Capability error: " ++ (Nm ++ " cannot be used as first-class value (worker purity requires direct call)")));
                        false ->
                            St0 = xa_fncap_mark_uq_name(St, Nm, Effctx),
                            Rc = case al_truthy(xa_extern_c_p(Nm, al_nth(0, Effctx))) of
                                true -> "ffi";
                                false -> xa_op_required_cap(Nm)
                            end,
                            case (not (Rc =:= nil orelse Rc =:= [])) of
                                true -> xa_fncap_scan_loop(Rem, Funs, xa_fncap_st_escbi(St0, Nm, Rc), Effctx);
                                false -> case al_truthy(xa_sb_has_p(Nm, Funs)) of
                                    true -> xa_fncap_scan_loop(Rem, Funs, xa_fncap_st_escfn(St0, Nm), Effctx);
                                    false -> xa_fncap_scan_loop(Rem, Funs, St0, Effctx)
                                end
                            end
                    end;
                    false -> case al_null(xa_sb_has_p(" ?has_eff_bnd", Bnd)) of
                        true -> xa_fncap_scan_loop(Rem, Funs, St, Effctx);
                        false -> Bv = al_cdr(Bh),
                        case ((is_list(Bv) andalso Bv =/= []) andalso
                            (al_car(Bv) =:= "eff") andalso
                            al_null(xa_nth_safe(3, Bv)) andalso
                            ((not (al_nth(1, Bv) =:= 0)) orelse (not al_null(al_nth(2, Bv))))) of
                            true ->
                                _Evok = xa_fncap_chk_evars_decl(al_nth(2, Bv), al_nth(2, Effctx), al_nth(1, Effctx), ("escaping " ++ Nm)),
                                Retok = case al_null(xa_sb_has_p(" ?noret", Bnd)) of
                                    true ->
                                        xa_fncap_evars_all_in_p(al_nth(2, Bv), xa_nth_safe(4, Effctx));
                                    false -> nil
                                end,
                                St1 = xa_fncap_st_evars(xa_fncap_st_mask(St, al_nth(1, Bv)), al_nth(2, Bv)),
                                xa_fncap_scan_loop(
                                    Rem,
                                    Funs,
                                    case (not (al_nth(1, Bv) =:= 0)) of
                                        true -> xa_fncap_st_escpv(St1, Nm, al_car(xa_mask_to_caps(al_nth(1, Bv))));
                                        false -> case al_truthy(Retok) of
                                            true -> St1;
                                            false -> xa_fncap_st_escpv(St1, Nm, "dyn")
                                        end
                                    end,
                                    Effctx
                                );
                            false -> xa_fncap_scan_loop(Rem, Funs, St, Effctx)
                        end
                    end
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_fncap_scan_loop(Rem, Funs, St, Effctx);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_fncap_scan_loop(xa_push_exprs_with(Bnd, Rem, Expr), Funs, xa_fncap_st_ind(St), Effctx);
                        false ->
                            case Hd of
                                quote -> xa_fncap_scan_loop(Rem, Funs, St, Effctx);
                                'let' -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                    true -> xa_fncap_scan_loop(Rem, Funs, St, Effctx);
                                    false ->
                                        Bnds = al_car(Args),
                                        Body = al_cdr(Args),
                                        Lr = xa_fncap_scan_let_bnds(Bnds, Bnds, Body, Bnd, Bnd, Funs, St, Rem, Effctx),
                                        xa_fncap_scan_loop(
                                            xa_push_exprs_with(al_nth(0, Lr), al_nth(2, Lr), Body),
                                            Funs,
                                            al_nth(1, Lr),
                                            Effctx
                                        )
                                end;
                                'let*' -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                    true -> xa_fncap_scan_loop(Rem, Funs, St, Effctx);
                                    false ->
                                        Body_1 = al_cdr(Args),
                                        Lr_1 = xa_fncap_scan_letstar_bnds(al_car(Args), Body_1, Bnd, Funs, St, Rem, Effctx),
                                        xa_fncap_scan_loop(
                                            xa_push_exprs_with(al_nth(0, Lr_1), al_nth(2, Lr_1), Body_1),
                                            Funs,
                                            al_nth(1, Lr_1),
                                            Effctx
                                        )
                                end;
                                AlCase_1 when AlCase_1 =:= 'mv-let'; AlCase_1 =:= bind -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                    al_null(al_pairp(al_cdr(Args))) orelse
                                    al_null(al_pairp(al_cdr(al_cdr(Args))))) of
                                    true -> xa_fncap_scan_loop(Rem, Funs, St, Effctx);
                                    false ->
                                        _Uqok = xa_chk_binder_uniq_loop(al_car(Args)),
                                        _Nvok = xa_chk_binder_not_values_loop(al_car(Args)),
                                        Nbnd = xa_sym_set_add_list(xa_pure_param_names(al_car(Args), nil), Bnd),
                                        St1_1 = case al_truthy(xa_pure_typed_binder_p(al_car(Args))) of
                                            true -> xa_fncap_st_uniq_bit(St, 10);
                                            false -> St
                                        end,
                                        S1 = al_cons(al_cons(al_nth(1, Args), xa_fncap_noret(Bnd, Effctx)), xa_push_exprs_with(Nbnd, Rem, al_cdr(al_cdr(Args)))),
                                        xa_fncap_scan_loop(S1, Funs, St1_1, Effctx)
                                end;
                                lambda -> case al_null((is_list(Args) andalso Args =/= [])) of
                                    true -> xa_fncap_scan_loop(Rem, Funs, St, Effctx);
                                    false ->
                                        Lh = xa_parse_lambda_hdr(Args),
                                        _Rtok = case (al_truthy(al_nth(2, Lh)) andalso al_truthy(xa_lam_ret_has_uniq_p(al_nth(3, Lh)))) of
                                            true -> error("Type error: uniqueness annotation ! is not supported in lambda return type");
                                            false -> true
                                        end,
                                        _Lhok = xa_chk_lam_hdr_types(Lh),
                                        Nbnd_1 = xa_sym_set_add_list(al_nth(1, Lh), Bnd),
                                        St1_2 = case al_truthy(xa_uq_ps_has_uniq_p(al_nth(0, Lh))) of
                                            true -> xa_fncap_st_uniq(St);
                                            false -> St
                                        end,
                                        St2 = xa_fncap_st_uniq_bit(
                                            St1_2,
                                            case (al_truthy(xa_pure_typed_binder_p(al_nth(0, Lh))) orelse al_truthy(al_nth(2, Lh))) of
                                                true -> 10;
                                                false -> 8
                                            end
                                        ),
                                        xa_fncap_scan_loop(Rem, Funs, xa_fncap_st_esclam(St2, Nbnd_1, al_nth(4, Lh)), Effctx)
                                end;
                                'cond' -> xa_fncap_scan_loop(xa_fncap_push_cond(Args, Bnd, Rem), Funs, St, Effctx);
                                'case' -> case al_null((is_list(Args) andalso Args =/= [])) of
                                    true -> xa_fncap_scan_loop(Rem, Funs, St, Effctx);
                                    false ->
                                        S1_1 = al_cons(al_cons(al_car(Args), Bnd), Rem),
                                        xa_fncap_scan_loop(xa_fncap_push_case(al_cdr(Args), Bnd, S1_1), Funs, St, Effctx)
                                end;
                                'if' -> S1_2 = case ((is_list(Args) andalso Args =/= []) andalso
                                    is_atom(al_car(Args)) andalso
                                    al_truthy(xa_sb_has_p(" ?has_eff_bnd", Bnd)) andalso
                                    (not al_null(xa_fncap_bnd_peff(al_str(al_car(Args)), Bnd)))) of
                                    true -> xa_fncap_push_exprs(Bnd, Rem, al_cdr(Args));
                                    false -> xa_fncap_push_exprs(Bnd, Rem, Args)
                                end,
                                xa_fncap_scan_loop(S1_2, Funs, St, Effctx);
                                AlCase_2 when AlCase_2 =:= 'and'; AlCase_2 =:= 'or'; AlCase_2 =:= progn; AlCase_2 =:= 'catch-return'; AlCase_2 =:= 'return-val' -> xa_fncap_scan_loop(xa_fncap_push_exprs(Bnd, Rem, Args), Funs, St, Effctx);
                                values -> xa_fncap_scan_loop(xa_fncap_push_values(Args, Bnd, Rem, Effctx), Funs, St, Effctx);
                                'with-arena' -> xa_fncap_scan_loop(xa_push_exprs_with(Bnd, Rem, Args), Funs, xa_fncap_st_uniq(St), Effctx);
                                _ -> Hn = al_str(Hd),
                                case ((al_len(Hn) > 0) andalso (al_at(Hn, 0) =:= 95)) of
                                    true ->
                                        case (Hn =:= "__xa_vec_lit") of
                                            true -> xa_fncap_scan_loop(Rem, Funs, St, Effctx);
                                            false -> case (Hn =:= "__xa_setq") of
                                                true -> S1_3 = case al_pairp(al_cdr(Args)) of
                                                    true -> al_cons(al_cons(al_nth(1, Args), Bnd), Rem);
                                                    false -> Rem
                                                end,
                                                xa_fncap_scan_loop(S1_3, Funs, xa_fncap_st_uniq_bit(St, 4), Effctx);
                                                false -> case (Hn =:= "__xa_uniq") of
                                                    true -> S1_4 = case al_pairp(al_cdr(Args)) of
                                                        true -> al_cons(al_cons(al_nth(1, Args), Bnd), Rem);
                                                        false -> Rem
                                                    end,
                                                    B1 = case ((is_list(Args) andalso Args =/= []) andalso (not al_null(al_car(Args)))) of
                                                        true -> 1;
                                                        false -> 0
                                                    end,
                                                    B2 = case (al_pairp(al_cdr(Args)) andalso al_pairp(al_cdr(al_cdr(Args)))) of
                                                        true -> 2;
                                                        false -> 0
                                                    end,
                                                    Bits = (8 bor (B1 bor B2)),
                                                    St1_3 = xa_fncap_st_uniq_bit(St, Bits),
                                                    xa_fncap_scan_loop(S1_4, Funs, St1_3, Effctx);
                                                    false -> case (Hn =:= "__xa_while") of
                                                        true -> xa_fncap_scan_loop(xa_push_exprs_with(Bnd, Rem, Args), Funs, St, Effctx);
                                                        false -> xa_fncap_scan_call(Hn, Args, Bnd, Rem, Funs, St, Effctx)
                                                    end
                                                end
                                            end
                                        end;
                                    false -> xa_fncap_scan_call(Hn, Args, Bnd, Rem, Funs, St, Effctx)
                                end
                            end
                    end
                end
            end
    end.

%% Extracts `'lam` payload `(nbnd lbody)` entries from `targs` onto `acc` for transitive worklist scanning.
xa_fncap_targs_lams(Targs, Acc) ->
    case (Targs =:= nil orelse Targs =:= []) of
        true -> Acc;
        false ->
            Ta = al_car(Targs),
            xa_fncap_targs_lams(
                al_cdr(Targs),
                case (al_nth(3, Ta) =:= lam) of
                    true -> al_cons(al_nth(4, Ta), Acc);
                    false -> Acc
                end
            )
    end.

%% Bitwise-ORs required capability masks of escaping effectful builtins from typed-effect callbacks into `mask`;
%% a name an `(extern-c ...)` of the module binds (`stypes`) is a foreign function, charged `!ffi`.
xa_fncap_escbis_mask(Escbis, Stypes, Mask) ->
    case (Escbis =:= nil orelse Escbis =:= []) of
        true -> Mask;
        false ->
            Rc = case al_truthy(xa_extern_c_p(al_car(Escbis), Stypes)) of
                true -> "ffi";
                false -> xa_op_required_cap(al_car(Escbis))
            end,
            xa_fncap_escbis_mask(
                al_cdr(Escbis),
                Stypes,
                case (Rc =:= nil orelse Rc =:= []) of
                    true -> Mask;
                    false -> (Mask bor xa_cap_one_mask(Rc))
                end
            )
    end.

%% Explicit-worklist analyzer computing transitive caps, indirection, escaping/worker refs, nested typed-effect
%% args, invoked effect variables, and nested escaping lambdas of an escaping or worker lambda.
xa_fncap_analyze_lam_work(Work, Funs, Caps, Ind, Effesc, Callist, Escfns, Pmapfns, Pmaplams, Escbis, Hasu, Targs, Evars, Esclams, Effctx) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> [Caps, Ind, Effesc, Callist, Escfns, Pmapfns, Pmaplams, Escbis, Hasu, Targs, Evars, Esclams];
        false ->
            Lam = al_car(Work),
            Nbnd = al_nth(0, Lam),
            Lbody = al_nth(1, Lam),
            Lst = xa_fncap_scan_loop(xa_push_exprs_with(Nbnd, nil, Lbody), Funs, xa_fncap_st_new(0), Effctx),
            Nwork0 = xa_append_fast(al_nth(6, Lst), al_cdr(Work)),
            Nwork = xa_fncap_targs_lams(al_nth(11, Lst), Nwork0),
            xa_fncap_analyze_lam_work(
                Nwork,
                Funs,
                (al_nth(0, Lst) bor Caps),
                case Ind of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(3, Lst) end,
                case Effesc of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> al_nth(4, Lst) end,
                xa_fncap_union_caps(al_nth(2, Lst), Callist),
                xa_fncap_union_caps(al_nth(5, Lst), Escfns),
                xa_fncap_union_caps(al_nth(7, Lst), Pmapfns),
                xa_append_fast(al_nth(8, Lst), Pmaplams),
                xa_fncap_union_caps(al_nth(9, Lst), Escbis),
                (Hasu bor al_nth(10, Lst)),
                xa_append_fast(al_nth(11, Lst), Targs),
                xa_fncap_union_caps(al_nth(12, Lst), Evars),
                xa_append_fast(al_nth(6, Lst), Esclams),
                Effctx
            )
    end.

%% Analyzes all typed-effect call-site arguments (`'lam` entries scanned into `'lamrec` records that keep slot 5, the
%% container-expansion flag `xa-fncap-targs-cont-ee-p` reads), propagating worker-purity targets, indirection, `hasu`,
%% and nested escaping closures/fns/builtins while keeping outer callbacks out of `esclams`.
xa_fncap_analyze_targs_loop(Todo, Funs, Effctx, Ind, Effesc, Escfns, Pmapfns, Pmaplams, Escbis, Hasu, Esclams, Acc) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true -> [Ind, Pmapfns, Pmaplams, Hasu, lists:reverse(Acc), Effesc, Escfns, Escbis, Esclams];
        false ->
            Ta = al_car(Todo),
            Kind = al_nth(3, Ta),
            case (Kind =:= lam) of
                true ->
                    Lr = xa_fncap_analyze_lam_work(
                        [al_nth(4, Ta)],
                        Funs,
                        0,
                        nil,
                        nil,
                        nil,
                        nil,
                        nil,
                        nil,
                        nil,
                        0,
                        nil,
                        nil,
                        nil,
                        Effctx
                    ),
                    Ntodo = xa_append_fast(al_nth(9, Lr), al_cdr(Todo)),
                    Nta = [al_nth(0, Ta), al_nth(1, Ta), al_nth(2, Ta), lamrec, Lr, xa_nth_safe(5, Ta)],
                    xa_fncap_analyze_targs_loop(
                        Ntodo,
                        Funs,
                        Effctx,
                        case Ind of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(1, Lr) end,
                        case Effesc of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> al_nth(2, Lr) end,
                        xa_fncap_union_caps(al_nth(4, Lr), Escfns),
                        xa_fncap_union_caps(al_nth(5, Lr), Pmapfns),
                        xa_append_fast(al_nth(6, Lr), Pmaplams),
                        xa_fncap_union_caps(al_nth(7, Lr), Escbis),
                        (Hasu bor al_nth(8, Lr)),
                        xa_append_fast(al_nth(11, Lr), Esclams),
                        al_cons(Nta, Acc)
                    );
                false ->
                    xa_fncap_analyze_targs_loop(
                        al_cdr(Todo),
                        Funs,
                        Effctx,
                        Ind,
                        Effesc,
                        Escfns,
                        Pmapfns,
                        Pmaplams,
                        Escbis,
                        Hasu,
                        Esclams,
                        al_cons(Ta, Acc)
                    )
            end
    end.

%% Analyzes a list of captured lambdas individually (including nested typed-effect call args) and aggregates
%% their combined capabilities, dependencies, uniqueness flags, and analyzed typed-effect arguments.
xa_fncap_analyze_lams(Lams, Funs, Caps, Ind, Callist, Escfns, Pmapfns, Pmaplams, Hasu, Targs, Effctx, Acc) ->
    case (Lams =:= nil orelse Lams =:= []) of
        true -> [Caps, Ind, Callist, Escfns, Pmapfns, Pmaplams, Hasu, lists:reverse(Acc), Targs];
        false ->
            R0 = xa_fncap_analyze_lam_work(
                [al_car(Lams)],
                Funs,
                0,
                nil,
                nil,
                nil,
                nil,
                nil,
                nil,
                nil,
                0,
                nil,
                nil,
                nil,
                Effctx
            ),
            Tr = case al_null(al_nth(9, R0)) of
                true -> [nil, nil, nil, 0, nil, nil, nil, nil, nil];
                false -> xa_fncap_analyze_targs_loop(al_nth(9, R0), Funs, Effctx, nil, nil, nil, nil, nil, nil, 0, nil, nil)
            end,
            Atargs = al_nth(4, Tr),
            R = [
                al_nth(0, R0),
                case al_nth(1, R0) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        al_nth(0, Tr)
                end,
                case al_nth(2, R0) of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        al_nth(5, Tr)
                end,
                al_nth(3, R0),
                xa_fncap_union_caps(al_nth(6, Tr), al_nth(4, R0)),
                xa_fncap_union_caps(al_nth(1, Tr), al_nth(5, R0)),
                xa_append_fast(al_nth(2, Tr), al_nth(6, R0)),
                xa_fncap_union_caps(al_nth(7, Tr), al_nth(7, R0)),
                (al_nth(8, R0) bor al_nth(3, Tr)),
                Atargs,
                al_nth(10, R0)
            ],
            xa_fncap_analyze_lams(
                al_cdr(Lams),
                Funs,
                (al_nth(0, R) bor Caps),
                case Ind of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> al_nth(1, R) end,
                xa_fncap_union_caps(al_nth(3, R), Callist),
                xa_fncap_union_caps(al_nth(4, R), Escfns),
                xa_fncap_union_caps(al_nth(5, R), Pmapfns),
                xa_append_fast(al_nth(6, R), Pmaplams),
                (Hasu bor al_nth(8, R)),
                xa_append_fast(Atargs, Targs),
                Effctx,
                al_cons(R, Acc)
            )
    end.

%% Tests whether any callee dependency is an external declaration lacking `.xao2` capability metadata
%% (forcing conservative `ind`).
xa_fncap_has_unknown_ext_p(Deps, Funs, Globs) ->
    case (Deps =:= nil orelse Deps =:= []) of
        true -> nil;
        false ->
            D = al_car(Deps),
            Frec = xa_sb_get_val(D, Funs),
            case ((not (Frec =:= nil orelse Frec =:= [])) andalso
                al_null(al_nth(3, Frec)) andalso
                al_null(xa_fncap_ext_lookup(D, Globs))) of
                true -> true;
                false -> xa_fncap_has_unknown_ext_p(al_cdr(Deps), Funs, Globs)
            end
    end.

%% Transitively analyzes nested parallel-worker lambdas discovered inside outer parallel workers,
%% preserving all nested typed-effect arguments for capability propagation and checking.
xa_fncap_collect_plams_loop(Todo, Funs, Ind, Pmapfns, Pelams, Hasu, Ptargs, Effctx) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true -> [Ind, Pmapfns, Pelams, Hasu, Ptargs];
        false ->
            Pr = xa_fncap_analyze_lams(Todo, Funs, 0, nil, nil, nil, nil, nil, 0, nil, Effctx, nil),
            xa_fncap_collect_plams_loop(
                al_nth(5, Pr),
                Funs,
                case Ind of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(1, Pr) end,
                xa_fncap_union_caps(al_nth(4, Pr), Pmapfns),
                xa_append_fast(al_nth(7, Pr), Pelams),
                (Hasu bor al_nth(6, Pr)),
                xa_append_fast(al_nth(8, Pr), Ptargs),
                Effctx
            )
    end.

%% Pushes a function body onto the scan stack, marking every form but the last as outside return position:
%% only the value the function actually returns is published by its declared return type, so a callback
%% escaping into an earlier statement is not covered by the return type's effect variables.
xa_fncap_push_body_loop(Bnd, Nbnd, Exprs, Acc) ->
    case al_null((is_list(Exprs) andalso Exprs =/= [])) of
        true -> Acc;
        false -> case al_null(al_pairp(al_cdr(Exprs))) of
            true -> al_cons(al_cons(al_car(Exprs), Bnd), Acc);
            false -> xa_fncap_push_body_loop(Bnd, Nbnd, al_cdr(Exprs), al_cons(al_cons(al_car(Exprs), Nbnd), Acc))
        end
    end.

%% Entry point of `xa-fncap-push-body-loop`, skipped entirely when the function publishes no effect
%% variable in its return type (then no escape is ever covered and the marker would only cost work).
xa_fncap_push_body(Bnd, Exprs, Effctx) ->
    case al_null(xa_nth_safe(4, Effctx)) of
        true -> xa_push_exprs_with(Bnd, nil, Exprs);
        false -> xa_fncap_push_body_loop(Bnd, xa_fncap_noret(Bnd, Effctx), Exprs, nil)
    end.

%% Scans an expression list and all nested escaping/worker/typed-effect lambdas into an 11-slot function capability summary record.
xa_fncap_scan_exprs(Exprs, Bnd0, Funs, Globs, Effctx) ->
    St0 = xa_fncap_scan_loop(xa_fncap_push_body(Bnd0, Exprs, Effctx), Funs, xa_fncap_st_new(0), Effctx),
    case (al_null(al_nth(6, St0)) andalso al_null(al_nth(8, St0)) andalso al_null(al_nth(11, St0))) of
        true ->
            Prop0 = xa_fncap_union_caps(al_nth(5, St0), al_nth(2, St0)),
            OwnInd = xa_fncap_ind_join(
                al_nth(3, St0),
                case al_truthy(xa_fncap_has_unknown_ext_p(Prop0, Funs, Globs)) of
                    true -> true;
                    false -> nil
                end
            ),
            [
                al_nth(0, St0),
                OwnInd,
                Prop0,
                al_nth(4, St0),
                al_nth(5, St0),
                nil,
                al_nth(7, St0),
                nil,
                al_nth(9, St0),
                al_nth(10, St0),
                nil
            ];
        false ->
            Tr = xa_fncap_analyze_targs_loop(
                al_nth(11, St0),
                Funs,
                Effctx,
                nil,
                nil,
                nil,
                nil,
                nil,
                nil,
                0,
                nil,
                nil
            ),
            AllElamRaw = xa_append_fast(al_nth(8, Tr), al_nth(6, St0)),
            Er = xa_fncap_analyze_lams(AllElamRaw, Funs, 0, nil, nil, nil, nil, nil, 0, nil, Effctx, nil),
            AllPlams = xa_append_fast(al_nth(2, Tr), xa_append_fast(al_nth(8, St0), al_nth(5, Er))),
            Pr = xa_fncap_collect_plams_loop(AllPlams, Funs, nil, nil, nil, 0, nil, Effctx),
            AllTargs = xa_append_fast(al_nth(4, Tr), xa_append_fast(al_nth(8, Er), al_nth(4, Pr))),
            AllEffesc = case al_nth(4, St0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    al_nth(5, Tr)
            end,
            AllEscfns = xa_fncap_union_caps(al_nth(6, Tr), al_nth(5, St0)),
            AllEscbis = xa_fncap_union_caps(al_nth(7, Tr), al_nth(9, St0)),
            Prop0_1 = xa_fncap_union_caps(
                al_nth(3, Er),
                xa_fncap_union_caps(al_nth(2, Er), xa_fncap_union_caps(AllEscfns, al_nth(2, St0)))
            ),
            OwnInd_1 = xa_fncap_ind_join(
                al_nth(3, St0),
                xa_fncap_ind_join(
                    al_nth(1, Er),
                    xa_fncap_ind_join(
                        al_nth(0, Tr),
                        xa_fncap_ind_join(
                            al_nth(0, Pr),
                            case al_truthy(xa_fncap_has_unknown_ext_p(Prop0_1, Funs, Globs)) of
                                true -> true;
                                false -> nil
                            end
                        )
                    )
                )
            ),
            Caps0 = (xa_fncap_escbis_mask(al_nth(7, Tr), al_nth(0, Effctx), 0) bor (al_nth(0, Er) bor al_nth(0, St0))),
            AllPfns = xa_fncap_union_caps(
                al_nth(1, Tr),
                xa_fncap_union_caps(al_nth(1, Pr), xa_fncap_union_caps(al_nth(4, Er), al_nth(7, St0)))
            ),
            Hasu = (al_nth(10, St0) bor (al_nth(6, Er) bor (al_nth(3, Tr) bor al_nth(3, Pr)))),
            [
                Caps0,
                OwnInd_1,
                Prop0_1,
                AllEffesc,
                AllEscfns,
                al_nth(7, Er),
                AllPfns,
                al_nth(2, Pr),
                AllEscbis,
                Hasu,
                AllTargs
            ]
    end.

%% Collects every effect variable a raw type expression mentions, so an escaping effect-polymorphic value
%% is allowed exactly when the function's declared return type publishes that effect to its caller.
xa_fncap_rawt_evars(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> Ev = xa_eff_token_name(X),
                xa_fncap_rawt_evars(
                    Rem,
                    case is_list(Ev) of
                        true -> xa_fncap_add_cap(Ev, Acc);
                        false -> Acc
                    end
                );
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_fncap_rawt_evars([al_car(X) | al_cons(al_cdr(X), Rem)], Acc);
                    false -> xa_fncap_rawt_evars(Rem, Acc)
                end
            end
    end.

%% Early-out predicate testing whether a raw type expression tree contains any `!e` effect variable token.
xa_fncap_rawt_has_evar_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> case is_list(xa_eff_token_name(X)) of
                    true -> true;
                    false -> xa_fncap_rawt_has_evar_p(Rem)
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_fncap_rawt_has_evar_p([al_car(X) | al_cons(al_cdr(X), Rem)]);
                    false -> xa_fncap_rawt_has_evar_p(Rem)
                end
            end
    end.

%% True when any element of a raw parameter type list is a compound list (only compound types can carry `(fn ... eff)`).
xa_fncap_rawps_has_pair_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false -> case al_pairp(al_car(Ps)) of
            true -> true;
            false -> xa_fncap_rawps_has_pair_p(al_cdr(Ps))
        end
    end.

%% Single pass over `stypes` keys indexing `" ?gfn:"` and `" ?fneffdecl:"` entries and detecting return-effect polymorphism.
xa_fncap_index_stypes(Ks, Stypes, Gfn, Fneff, Retp) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> [Gfn, Fneff, Retp];
        false ->
            K = al_car(Ks),
            N = al_len(K),
            case ((N >= 6) andalso al_truthy(string_eq_at(K, 0, " ?gfn:"))) of
                true -> Fn = al_sub(K, 6, N),
                G = maps:get(K, Stypes, nil),
                Nretp = case (al_truthy(Retp) orelse al_null(al_cdr(G))) of
                    true -> Retp;
                    false -> xa_fncap_rawt_has_evar_p([al_cdr(G)])
                end,
                xa_fncap_index_stypes(al_cdr(Ks), Stypes, al_put(Gfn, Fn, G), Fneff, Nretp);
                false -> case ((N >= 12) andalso al_truthy(string_eq_at(K, 0, " ?fneffdecl:"))) of
                    true -> xa_fncap_index_stypes(
                        al_cdr(Ks),
                        Stypes,
                        Gfn,
                        al_put(Fneff, al_sub(K, 12, N), maps:get(K, Stypes, nil)),
                        Retp
                    );
                    false -> xa_fncap_index_stypes(al_cdr(Ks), Stypes, Gfn, Fneff, Retp)
                end
            end
    end.

%% Precomputes effect-annotated parameter lists for every function in `gfn` that declares compound parameter types.
xa_fncap_build_epm(Ks, Gfn, Fneff, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Ks),
            Rawps = al_car(maps:get(Fn, Gfn, nil)),
            case al_truthy(xa_fncap_rawps_has_pair_p(Rawps)) of
                true ->
                    Eps = xa_fncap_eff_params_loop(
                        Rawps,
                        0,
                        case (Fneff =:= nil orelse Fneff =:= []) of
                            true -> nil;
                            false -> maps:get(Fn, Fneff, nil)
                        end,
                        nil
                    ),
                    xa_fncap_build_epm(
                        al_cdr(Ks),
                        Gfn,
                        Fneff,
                        case (Eps =:= nil orelse Eps =:= []) of
                            true -> Acc;
                            false -> al_put(Acc, Fn, Eps)
                        end
                    );
                false -> xa_fncap_build_epm(al_cdr(Ks), Gfn, Fneff, Acc)
            end
    end.

%% Builds compact lookup tables `#(gfn-idx fneff-idx eff-params-idx has-ret-evars-p upstr)` once per `xa-check-fn-caps-mod`.
xa_fncap_build_idx(Stypes, Upstr) ->
    case ((Stypes =:= nil orelse Stypes =:= []) orelse
        (al_null(xa_sb_has_p(" ?has_gen", Stypes)) andalso
            al_null(xa_sb_has_p(" ?has_fneffdecl", Stypes)))) of
        true -> al_vec([nil, nil, nil, nil, Upstr]);
        false ->
            Ir = xa_fncap_index_stypes(maps:keys(Stypes), Stypes, #{}, #{}, nil),
            Gfn0 = al_nth(0, Ir),
            Fneff0 = al_nth(1, Ir),
            Retp = al_nth(2, Ir),
            Gfn = case (al_len(Gfn0) =:= 0) of
                true -> nil;
                false -> Gfn0
            end,
            Fneff = case (al_len(Fneff0) =:= 0) of
                true -> nil;
                false -> Fneff0
            end,
            Epm0 = case (Gfn =:= nil orelse Gfn =:= []) of
                true -> nil;
                false -> xa_fncap_build_epm(maps:keys(Gfn), Gfn, Fneff, #{})
            end,
            Epm = case ((Epm0 =:= nil orelse Epm0 =:= []) orelse (al_len(Epm0) =:= 0)) of
                true -> nil;
                false -> Epm0
            end,
            al_vec([Gfn, Fneff, Epm, Retp, Upstr])
    end.

%% Scans one function into `(rec1 . has5-p)`, or `nil` for extern/bodyless declarations, using precomputed `fidx`.
xa_fncap_init_one(Fn, Fncaps, Funs, Globs, Stypes, Notc, Fidx) ->
    Frec = xa_sb_get_val(Fn, Funs),
    case ((Frec =:= nil orelse Frec =:= []) orelse al_null(al_nth(3, Frec))) of
        true -> nil;
        false ->
            Params = al_nth(2, Frec),
            Body = al_nth(3, Frec),
            Gfn = case (Fidx =:= nil orelse Fidx =:= []) of
                true -> nil;
                false -> al_at(Fidx, 0)
            end,
            Fneff = case (Fidx =:= nil orelse Fidx =:= []) of
                true -> nil;
                false -> al_at(Fidx, 1)
            end,
            Ghit = case (not (Fidx =:= nil orelse Fidx =:= [])) of
                true -> case (Gfn =:= nil orelse Gfn =:= []) of
                    true -> nil;
                    false -> maps:get(Fn, Gfn, nil)
                end;
                false -> case (Stypes =:= nil orelse Stypes =:= []) of
                    true -> nil;
                    false -> xa_sb_get_val((" ?gfn:" ++ Fn), Stypes)
                end
            end,
            Rawps = case (Ghit =:= nil orelse Ghit =:= []) of
                true -> nil;
                false -> al_car(Ghit)
            end,
            Bnd0 = xa_fncap_init_bnd(Params, Rawps, nil),
            Efdecl = case (not (Fidx =:= nil orelse Fidx =:= [])) of
                true -> case (Fneff =:= nil orelse Fneff =:= []) of
                    true -> nil;
                    false -> maps:get(Fn, Fneff, nil)
                end;
                false -> case ((Stypes =:= nil orelse Stypes =:= []) orelse al_null(xa_sb_has_p(" ?has_fneffdecl", Stypes))) of
                    true -> nil;
                    false -> xa_sb_get_val((" ?fneffdecl:" ++ Fn), Stypes)
                end
            end,
            Efset = case (Efdecl =:= nil orelse Efdecl =:= []) of
                true -> nil;
                false -> xa_str_list_to_avl(Efdecl, nil)
            end,
            Retefs = case ((Ghit =:= nil orelse Ghit =:= []) orelse
                al_null(al_cdr(Ghit)) orelse
                ((not (Fidx =:= nil orelse Fidx =:= [])) andalso al_null(al_at(Fidx, 3)))) of
                true -> nil;
                false -> xa_fncap_rawt_evars([al_cdr(Ghit)], nil)
            end,
            Effctx = [
                Stypes,
                Fn,
                Efset,
                Notc,
                Retefs,
                case (Ghit =:= nil orelse Ghit =:= []) of
                    true -> nil;
                    false -> al_cdr(Ghit)
                end,
                Fidx
            ],
            Rec = xa_fncap_scan_exprs(Body, Bnd0, Funs, Globs, Effctx),
            Chit = xa_sb_get(Fn, Fncaps),
            Cspec = case ((Chit =:= nil orelse Chit =:= []) orelse al_null(al_cdr(Chit))) of
                true -> nil;
                false -> al_cdr(Chit)
            end,
            Dcaps = case (Cspec =:= nil orelse Cspec =:= []) of
                true -> nil;
                false -> al_car(Cspec)
            end,
            Rec1 = case al_truthy(xa_str_in_list_p("dyn", Dcaps)) of
                true ->
                    C1 = (256 bor al_nth(0, Rec)),
                    [
                        C1,
                        al_nth(1, Rec),
                        al_nth(2, Rec),
                        al_nth(3, Rec),
                        al_nth(4, Rec),
                        al_nth(5, Rec),
                        al_nth(6, Rec),
                        al_nth(7, Rec),
                        al_nth(8, Rec),
                        al_nth(9, Rec),
                        al_nth(10, Rec)
                    ];
                false -> Rec
            end,
            al_cons(Rec1, (not al_null(al_cdr(al_cdr(al_cdr(al_cdr(Frec)))))))
    end.

%% True when a scanned function summary may need post-typecheck let/lambda annotation stripping.
xa_fncap_rec_needs_la_p(Rec1, Has5) ->
    case Has5 of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((not ((al_nth(9, Rec1) band 10) =:= 0)) orelse
                (not al_null(al_nth(5, Rec1))) orelse
                (not al_null(al_nth(7, Rec1))) orelse
                (not al_null(al_nth(10, Rec1))))
    end.

%% Sequential capability-summary scanner over `names`, collecting `tbl`, `depnames`, `hasu`, and per-feature function sets.
xa_fncap_init_info_seq(Names, Fncaps, Funs, Globs, Stypes, Notc, Fidx, Tbl, Depnames, Hasu, Uqfns, Lafns, Sqfns) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> [Tbl, lists:reverse(Depnames), Hasu, Uqfns, lists:reverse(Lafns), lists:reverse(Sqfns)];
        false ->
            Fn = al_car(Names),
            R = xa_fncap_init_one(Fn, Fncaps, Funs, Globs, Stypes, Notc, Fidx),
            case (R =:= nil orelse R =:= []) of
                true ->
                    xa_fncap_init_info_seq(
                        al_cdr(Names),
                        Fncaps,
                        Funs,
                        Globs,
                        Stypes,
                        Notc,
                        Fidx,
                        Tbl,
                        Depnames,
                        Hasu,
                        Uqfns,
                        Lafns,
                        Sqfns
                    );
                false ->
                    Rec1 = al_car(R),
                    Has5 = al_cdr(R),
                    H = al_nth(9, Rec1),
                    Ndep = case (al_null(al_nth(2, Rec1)) andalso al_null(al_nth(10, Rec1))) of
                        true -> Depnames;
                        false -> al_cons(Fn, Depnames)
                    end,
                    Nuq = case al_truthy(xa_fncap_rec_needs_uq_p(Rec1, Fidx)) of
                        true -> al_put(Uqfns, Fn, true);
                        false -> Uqfns
                    end,
                    Nla = case al_truthy(xa_fncap_rec_needs_la_p(Rec1, Has5)) of
                        true -> al_cons(Fn, Lafns);
                        false -> Lafns
                    end,
                    Nsq = case ((H band 4) =:= 0) of
                        true -> Sqfns;
                        false -> al_cons(Fn, Sqfns)
                    end,
                    xa_fncap_init_info_seq(
                        al_cdr(Names),
                        Fncaps,
                        Funs,
                        Globs,
                        Stypes,
                        Notc,
                        Fidx,
                        xa_sb_put(Fn, Rec1, Tbl),
                        Ndep,
                        (Hasu bor H),
                        Nuq,
                        Nla,
                        Nsq
                    )
            end
    end.

%% Worker loop scanning one slice of function names into IPC-safe `(fn rec1 has5)` or `('deep . fn)` entries.
xa_fncap_init_chunk_loop(Names, Fncaps, Funs, Globs, Stypes, Notc, Fidx, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Names),
            R = xa_fncap_init_one(Fn, Fncaps, Funs, Globs, Stypes, Notc, Fidx),
            case (R =:= nil orelse R =:= []) of
                true -> xa_fncap_init_chunk_loop(al_cdr(Names), Fncaps, Funs, Globs, Stypes, Notc, Fidx, Acc);
                false ->
                    Rec1 = al_car(R),
                    Has5 = al_cdr(R),
                    xa_fncap_init_chunk_loop(
                        al_cdr(Names),
                        Fncaps,
                        Funs,
                        Globs,
                        Stypes,
                        Notc,
                        Fidx,
                        al_cons(case al_truthy(xa_ast_exceeds_depth_p(Rec1, 200)) of
                            true -> al_cons(deep, Fn);
                            false -> [Fn, Rec1, Has5]
                        end, Acc)
                    )
            end
    end.

%% `pmap-vec` worker entry scanning one slice of functions for `xa-fncap-init-info-par`.
xa_fncap_init_chunk_worker(Task) ->
    xa_fncap_init_chunk_loop(
        al_at(Task, 0),
        al_at(Task, 1),
        al_at(Task, 2),
        al_at(Task, 3),
        al_at(Task, 4),
        al_at(Task, 5),
        al_at(Task, 6),
        nil
    ).

%% Builds the vector of chunk tasks for parallel `xa-fncap-init-info-par`.
xa_fncap_mk_init_tasks(Chunks, Fncaps, Funs, Globs, Stypes, Notc, Fidx, Acc) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_fncap_mk_init_tasks(
                al_cdr(Chunks),
                Fncaps,
                Funs,
                Globs,
                Stypes,
                Notc,
                Fidx,
                al_cons(al_vec([al_car(Chunks), Fncaps, Funs, Globs, Stypes, Notc, Fidx]), Acc)
            )
    end.

%% Merges one chunk's `(fn rec1 has5)` / `('deep . fn)` records into the capability summary tables in exact order.
xa_fncap_merge_init_items(Items, Tbl, Depnames, Hasu, Uqfns, Lafns, Sqfns, Fncaps, Funs, Globs, Stypes, Notc, Fidx) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> [Tbl, Depnames, Hasu, Uqfns, Lafns, Sqfns];
        false ->
            It = al_car(Items),
            case (al_car(It) =:= deep) of
                true ->
                    Fn = al_cdr(It),
                    R = xa_fncap_init_one(Fn, Fncaps, Funs, Globs, Stypes, Notc, Fidx),
                    Rec1 = al_car(R),
                    Has5 = al_cdr(R),
                    H = al_nth(9, Rec1),
                    Ndep = case (al_null(al_nth(2, Rec1)) andalso al_null(al_nth(10, Rec1))) of
                        true -> Depnames;
                        false -> al_cons(Fn, Depnames)
                    end,
                    Nuq = case al_truthy(xa_fncap_rec_needs_uq_p(Rec1, Fidx)) of
                        true -> al_put(Uqfns, Fn, true);
                        false -> Uqfns
                    end,
                    Nla = case al_truthy(xa_fncap_rec_needs_la_p(Rec1, Has5)) of
                        true -> al_cons(Fn, Lafns);
                        false -> Lafns
                    end,
                    Nsq = case ((H band 4) =:= 0) of
                        true -> Sqfns;
                        false -> al_cons(Fn, Sqfns)
                    end,
                    xa_fncap_merge_init_items(
                        al_cdr(Items),
                        xa_sb_put(Fn, Rec1, Tbl),
                        Ndep,
                        (Hasu bor H),
                        Nuq,
                        Nla,
                        Nsq,
                        Fncaps,
                        Funs,
                        Globs,
                        Stypes,
                        Notc,
                        Fidx
                    );
                false ->
                    Fn_1 = al_nth(0, It),
                    Rec1_1 = al_nth(1, It),
                    Has5_1 = al_nth(2, It),
                    H_1 = al_nth(9, Rec1_1),
                    Ndep_1 = case (al_null(al_nth(2, Rec1_1)) andalso al_null(al_nth(10, Rec1_1))) of
                        true -> Depnames;
                        false -> al_cons(Fn_1, Depnames)
                    end,
                    Nuq_1 = case al_truthy(xa_fncap_rec_needs_uq_p(Rec1_1, Fidx)) of
                        true -> al_put(Uqfns, Fn_1, true);
                        false -> Uqfns
                    end,
                    Nla_1 = case al_truthy(xa_fncap_rec_needs_la_p(Rec1_1, Has5_1)) of
                        true -> al_cons(Fn_1, Lafns);
                        false -> Lafns
                    end,
                    Nsq_1 = case ((H_1 band 4) =:= 0) of
                        true -> Sqfns;
                        false -> al_cons(Fn_1, Sqfns)
                    end,
                    xa_fncap_merge_init_items(
                        al_cdr(Items),
                        xa_sb_put(Fn_1, Rec1_1, Tbl),
                        Ndep_1,
                        (Hasu bor H_1),
                        Nuq_1,
                        Nla_1,
                        Nsq_1,
                        Fncaps,
                        Funs,
                        Globs,
                        Stypes,
                        Notc,
                        Fidx
                    )
            end
    end.

%% Merges all parallel chunk vectors from `xa-fncap-init-info-par` in exact chunk order.
xa_fncap_merge_init_vec(ResVec, Idx, N, Tbl, Depnames, Hasu, Uqfns, Lafns, Sqfns, Fncaps, Funs, Globs, Stypes, Notc, Fidx) ->
    case (Idx >= N) of
        true -> [Tbl, lists:reverse(Depnames), Hasu, Uqfns, lists:reverse(Lafns), lists:reverse(Sqfns)];
        false ->
            M = xa_fncap_merge_init_items(
                al_at(ResVec, Idx),
                Tbl,
                Depnames,
                Hasu,
                Uqfns,
                Lafns,
                Sqfns,
                Fncaps,
                Funs,
                Globs,
                Stypes,
                Notc,
                Fidx
            ),
            xa_fncap_merge_init_vec(
                ResVec,
                al_wrap((Idx + 1)),
                N,
                al_nth(0, M),
                al_nth(1, M),
                al_nth(2, M),
                al_nth(3, M),
                al_nth(4, M),
                al_nth(5, M),
                Fncaps,
                Funs,
                Globs,
                Stypes,
                Notc,
                Fidx
            )
    end.

%% Scans all module functions to build initial capability records using precomputed `fidx`, parallelizing via
%% `pmap-vec` only for large non-sandbox modules (>=1024 defs) so small/medium compiles stay single-threaded with no extra GC.
xa_fncap_init_info_par(Names, Fncaps, Funs, Globs, Stypes, Notc, Fidx, Sb) ->
    N = xa_list_len(Names),
    case ((Sb =:= nil orelse Sb =:= []) andalso (N >= 1024)) of
        true ->
            Nw = 8,
            Chunks = xa_o2_split_names_loop(Names, Nw, al_wrap(al_div(N, Nw)), al_mod(N, Nw), nil),
            Tasks = xa_fncap_mk_init_tasks(Chunks, Fncaps, Funs, Globs, Stypes, Notc, Fidx, nil),
            Rv = pmap_vec(fun xa_fncap_init_chunk_worker/1, Tasks),
            xa_fncap_merge_init_vec(
                Rv,
                0,
                al_len(Rv),
                #{},
                nil,
                0,
                #{},
                nil,
                nil,
                Fncaps,
                Funs,
                Globs,
                Stypes,
                Notc,
                Fidx
            );
        false -> xa_fncap_init_info_seq(Names, Fncaps, Funs, Globs, Stypes, Notc, Fidx, #{}, nil, 0, #{}, nil, nil)
    end.

%% Scans all module functions to build initial capability records (adding bit 256 for `!dyn`, seeding effect-annotated
%% params in `bnd0`) and tracks uniqueness/typed-binder usage.
xa_fncap_init_info(Names, Fncaps, Funs, Globs, Stypes, Tbl, Depnames, Hasu, Notc) ->
    Fidx = xa_fncap_build_idx(Stypes, nil),
    R = xa_fncap_init_info_seq(
        Names,
        Fncaps,
        Funs,
        Globs,
        Stypes,
        Notc,
        Fidx,
        case (Tbl =:= nil orelse Tbl =:= []) of
            true -> #{};
            false -> Tbl
        end,
        Depnames,
        Hasu,
        #{},
        nil,
        nil
    ),
    [al_nth(0, R), al_nth(1, R), al_nth(2, R)].

%% Bitwise-ORs inferred capability masks from all direct and external `.xao2` dependencies into `mask`.
xa_fncap_merge_deps(Deps, Info, Globs, Mask) ->
    case (Deps =:= nil orelse Deps =:= []) of
        true -> Mask;
        false ->
            D = al_car(Deps),
            Irec = xa_sb_get_val(D, Info),
            case (not (Irec =:= nil orelse Irec =:= [])) of
                true -> xa_fncap_merge_deps(al_cdr(Deps), Info, Globs, (al_nth(0, Irec) bor Mask));
                false ->
                    Xhit = xa_fncap_ext_lookup(D, Globs),
                    case (Xhit =:= nil orelse Xhit =:= []) of
                        true -> xa_fncap_merge_deps(al_cdr(Deps), Info, Globs, Mask);
                        false -> xa_fncap_merge_deps(al_cdr(Deps), Info, Globs, (al_cdr(Xhit) bor Mask))
                    end
            end
    end.

%% Explicit-worklist helper computing the transitive capability bitmask of analyzed typed-effect arguments.
xa_fncap_targ_mask_work(Stk, Info, Globs, Stypes, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            Ta = al_car(Stk),
            Rem = al_cdr(Stk),
            Kind = al_nth(3, Ta),
            Aval = al_nth(4, Ta),
            case (Kind =:= fn) of
                true -> xa_fncap_targ_mask_work(Rem, Info, Globs, Stypes, (Acc bor xa_fncap_fn_mask(Aval, Info, Globs)));
                false -> case (Kind =:= bi) of
                    true -> xa_fncap_targ_mask_work(Rem, Info, Globs, Stypes, (Acc bor al_cdr(Aval)));
                    false -> case (Kind =:= peff) of
                        true -> xa_fncap_targ_mask_work(Rem, Info, Globs, Stypes, (Acc bor al_nth(1, Aval)));
                        false -> case (Kind =:= lamrec) of
                            true -> M1 = xa_fncap_merge_deps(al_nth(3, Aval), Info, Globs, al_nth(0, Aval)),
                            M2 = xa_fncap_merge_deps(al_nth(4, Aval), Info, Globs, M1),
                            Nrem = xa_append_fast(al_nth(9, Aval), Rem),
                            xa_fncap_targ_mask_work(Nrem, Info, Globs, Stypes, (Acc bor M2));
                            false -> xa_fncap_targ_mask_work(Rem, Info, Globs, Stypes, Acc)
                        end
                    end
                end
            end
    end.

%% Explicit-worklist predicate testing whether any typed-effect arg (including those nested in analyzed lambda
%% arguments) passes an unchecked dynamic value (`'dyn`).
xa_fncap_targs_has_dyn_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Ta = al_car(Stk),
            Kind = al_nth(3, Ta),
            case (Kind =:= dyn) of
                true -> true;
                false -> case (Kind =:= lamrec) of
                    true -> xa_fncap_targs_has_dyn_p(xa_append_fast(al_nth(9, al_nth(4, Ta)), al_cdr(Stk)));
                    false -> xa_fncap_targs_has_dyn_p(al_cdr(Stk))
                end
            end
    end.

%% Explicit-worklist predicate testing whether any typed-effect arg invokes a polymorphic effect var, effect-poly fn, or dynamic call (`ind`).
xa_fncap_targs_has_poly_or_ind_p(Stk, Funs, Info, Globs, Stypes) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Ta = al_car(Stk),
            Rem = al_cdr(Stk),
            Kind = al_nth(3, Ta),
            Aval = al_nth(4, Ta),
            case (Kind =:= dyn) of
                true -> true;
                false -> case ((Kind =:= peff) andalso (not al_null(al_nth(2, Aval)))) of
                    true -> true;
                    false -> case (Kind =:= fn) of
                        true -> Irec = xa_sb_get_val(Aval, Info),
                        case (((not (Stypes =:= nil orelse Stypes =:= [])) andalso
                                (not al_null(xa_sb_get_val((" ?fneffdecl:" ++ Aval), Stypes)))) orelse
                            al_truthy(xa_fncap_unknown_ext_p(Aval, Funs, Info, Globs)) orelse
                            ((not (Irec =:= nil orelse Irec =:= [])) andalso al_truthy(al_nth(1, Irec)))) of
                            true -> true;
                            false -> xa_fncap_targs_has_poly_or_ind_p(Rem, Funs, Info, Globs, Stypes)
                        end;
                        false -> case (Kind =:= lamrec) of
                            true -> case (al_truthy(al_nth(1, Aval)) orelse (not al_null(al_nth(10, Aval)))) of
                                true -> true;
                                false -> xa_fncap_targs_has_poly_or_ind_p(xa_append_fast(al_nth(9, Aval), Rem), Funs, Info, Globs, Stypes)
                            end;
                            false -> xa_fncap_targs_has_poly_or_ind_p(Rem, Funs, Info, Globs, Stypes)
                        end
                    end
                end
            end
    end.

%% Propagates polymorphic call-site argument capability masks into the caller's bitmask when `callee` declares `!e` or `!dyn`.
xa_fncap_merge_targs(Targs, Fncaps, Info, Globs, Stypes, Mask) ->
    case (Targs =:= nil orelse Targs =:= []) of
        true -> Mask;
        false ->
            Ta = al_car(Targs),
            Callee = al_nth(0, Ta),
            Eevars = al_nth(2, Ta),
            Cdecl = case ((Eevars =:= nil orelse Eevars =:= []) orelse (Stypes =:= nil orelse Stypes =:= [])) of
                true -> nil;
                false -> xa_sb_get_val((" ?fneffdecl:" ++ Callee), Stypes)
            end,
            Prop = case xa_fncap_any_in_list_p(Eevars, Cdecl) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (not (Eevars =:= nil orelse Eevars =:= [])) of
                        true ->
                            xa_fncap_fn_hasdyn_p(Callee, Fncaps, Info, Globs);
                        false -> nil
                    end
            end,
            case al_truthy(Prop) of
                true ->
                    Am = xa_fncap_targ_mask_work([Ta], Info, Globs, Stypes, 0),
                    xa_fncap_merge_targs(al_cdr(Targs), Fncaps, Info, Globs, Stypes, (Mask bor Am));
                false -> xa_fncap_merge_targs(al_cdr(Targs), Fncaps, Info, Globs, Stypes, Mask)
            end
    end.

%% Enforces monomorphic and polymorphic capability bounds on all typed-effect call-site arguments in `targs`.
xa_fncap_check_targs_loop(Fn, EffdeclSet, Targs, Funs, Fncaps, Info, Globs, Stypes) ->
    case (Targs =:= nil orelse Targs =:= []) of
        true -> true;
        false ->
            Ta = al_car(Targs),
            Callee = al_nth(0, Ta),
            Emask = al_nth(1, Ta),
            Eevars = al_nth(2, Ta),
            Kind = al_nth(3, Ta),
            Aval = al_nth(4, Ta),
            Amask = xa_fncap_targ_mask_work([Ta], Info, Globs, Stypes, 0),
            case (Eevars =:= nil orelse Eevars =:= []) of
                true -> case (not ((Amask band Emask) =:= Amask)) of
                    true -> error(("Capability error in " ++ (Fn ++ (": argument to " ++ (Callee ++ (" has effect " ++ (xa_fncap_fmt_mask(Amask) ++ (" exceeding expected " ++ xa_fncap_fmt_mask(Emask)))))))));
                    false -> case al_truthy(xa_fncap_targs_has_poly_or_ind_p([Ta], Funs, Info, Globs, Stypes)) of
                        true -> error(("Capability error in " ++ (Fn ++ (": polymorphic or dynamic effect argument to " ++ (Callee ++ (" exceeds expected " ++ xa_fncap_fmt_mask(Emask)))))));
                        false -> xa_fncap_check_targs_loop(Fn, EffdeclSet, al_cdr(Targs), Funs, Fncaps, Info, Globs, Stypes)
                    end
                end;
                false -> Cdecl = case (Stypes =:= nil orelse Stypes =:= []) of
                    true -> nil;
                    false -> xa_sb_get_val((" ?fneffdecl:" ++ Callee), Stypes)
                end,
                Prop = case xa_fncap_any_in_list_p(Eevars, Cdecl) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xa_fncap_fn_hasdyn_p(Callee, Fncaps, Info, Globs)
                end,
                _Evok = case ((Kind =:= peff) andalso al_truthy(Prop)) of
                    true -> xa_fncap_chk_evars_decl(al_nth(2, Aval), EffdeclSet, Fn, ("call to " ++ Callee));
                    false -> case ((Kind =:= lamrec) andalso al_truthy(Prop) andalso (not al_null(al_nth(10, Aval)))) of
                        true -> xa_fncap_chk_evars_decl(al_nth(10, Aval), EffdeclSet, Fn, ("call to " ++ Callee));
                        false -> true
                    end
                end,
                xa_fncap_check_targs_loop(Fn, EffdeclSet, al_cdr(Targs), Funs, Fncaps, Info, Globs, Stypes)
            end
    end.

%% Tests whether any typed-effect call-site argument passes an effectful callable into a `!dyn` callee (escaping effects).
xa_fncap_targs_dyn_ee_p(Targs, Funs, Fncaps, Info, Globs, Stypes) ->
    case (Targs =:= nil orelse Targs =:= []) of
        true -> nil;
        false ->
            Ta = al_car(Targs),
            Callee = al_nth(0, Ta),
            Eevars = al_nth(2, Ta),
            case ((not (Eevars =:= nil orelse Eevars =:= [])) andalso
                al_truthy(xa_fncap_fn_hasdyn_p(Callee, Fncaps, Info, Globs)) andalso
                ((not (xa_fncap_targ_mask_work([Ta], Info, Globs, Stypes, 0) =:= 0)) orelse
                    al_truthy(xa_fncap_targs_has_poly_or_unk_p([Ta], Funs, Info, Globs)))) of
                true -> true;
                false -> xa_fncap_targs_dyn_ee_p(al_cdr(Targs), Funs, Fncaps, Info, Globs, Stypes)
            end
    end.

%% Tests whether any typed-effect call-site argument admitted an EFFECTFUL (or effect-unknown) callable where it
%% becomes a first-class value the callee hands back: a container expanded at an effect-checked parameter, or a
%% parameter whose effect variable the callee publishes in its declared return type, so the callable may come
%% back out through the return value (a generated constructor such as `make-Router` or `HBox` always does, and
%% so does `(def (wrap !e) ((f (fn (i64) i64 !e))) -> (fn (i64) i64 !e) !e f)`). Either way the closure can reach
%% an `any`-typed or otherwise untyped slot, where an unaccounted dynamic call invokes it with no effect charged.
%% Marking the module `has-ee` forces every such unaccounted dynamic call to declare `!dyn` (and every parallel
%% worker to stay free of dynamic calls), while an effect-tracked one stays legal. `encl` names the function whose
%% arguments `targs` are (nil at top level): a merely polymorphic argument it re-publishes is left to its callers.
xa_fncap_targs_cont_ee_p(Targs, Encl, Funs, Info, Globs, Stypes) ->
    case (Targs =:= nil orelse Targs =:= []) of
        true -> nil;
        false ->
            Ta = al_car(Targs),
            Cont = (not al_null(xa_nth_safe(5, Ta))),
            case ((al_truthy(Cont) orelse
                    al_truthy(xa_fncap_ret_pubs_evars_p(al_nth(0, Ta), al_nth(2, Ta), Stypes))) andalso
                ((not (xa_fncap_targ_mask_work([Ta], Info, Globs, Stypes, 0) =:= 0)) orelse
                    (al_truthy(xa_fncap_targs_has_poly_or_unk_p([Ta], Funs, Info, Globs)) andalso
                        (al_truthy(Cont) orelse al_null(xa_fncap_targ_repub_p(Ta, Encl, Funs, Info, Globs, Stypes)))))) of
                true -> true;
                false -> xa_fncap_targs_cont_ee_p(al_cdr(Targs), Encl, Funs, Info, Globs, Stypes)
            end
    end.

%% True when a polymorphic typed-effect argument `ta` carries only effect variables (a parameter's own `!e`, or
%% those a lambda calls through) that the enclosing function `encl` publishes in its declared return type, as
%% `(acr-child-spec id start)` does passing `start` on to `make-ChildSpec`. The callable then leaves `encl` only
%% with a value whose type names those variables, so every caller instantiating them with an effectful callable
%% is itself marked by `xa-fncap-targs-cont-ee-p`, the same rule that lets `encl` return such a value at all.
xa_fncap_targ_repub_p(Ta, Encl, Funs, Info, Globs, Stypes) ->
    Kind = al_nth(3, Ta),
    Aval = al_nth(4, Ta),
    Evs = case (Kind =:= peff) of
        true -> al_nth(2, Aval);
        false -> case ((Kind =:= lamrec) andalso
            al_null(xa_fncap_targs_has_poly_or_unk_p(al_nth(9, Aval), Funs, Info, Globs))) of
            true -> al_nth(10, Aval);
            false -> nil
        end
    end,
    Ghit = case ((Encl =:= nil orelse Encl =:= []) orelse (Stypes =:= nil orelse Stypes =:= [])) of
        true -> nil;
        false -> xa_sb_get_val((" ?gfn:" ++ Encl), Stypes)
    end,
    ((not (Evs =:= nil orelse Evs =:= [])) andalso
        (not (Ghit =:= nil orelse Ghit =:= [])) andalso
        al_null(xa_gtyp_evars_minus(Evs, xa_fncap_rawt_evars([al_cdr(Ghit)], nil), nil))).

%% True when `callee`'s declared return type mentions one of the effect variables `evs` that a typed-effect
%% parameter of it carries, so a callable passed at that parameter may be returned or built into the result.
xa_fncap_ret_pubs_evars_p(Callee, Evs, Stypes) ->
    case ((Evs =:= nil orelse Evs =:= []) orelse (Stypes =:= nil orelse Stypes =:= [])) of
        true -> nil;
        false ->
            Ghit = xa_sb_get_val((" ?gfn:" ++ Callee), Stypes),
            case (not (Ghit =:= nil orelse Ghit =:= [])) of
                true ->
                    xa_fncap_any_in_list_p(Evs, xa_fncap_rawt_evars([al_cdr(Ghit)], nil));
                false -> nil
            end
    end.

%% Module-wide `xa-fncap-targs-cont-ee-p` sweep across every analyzed function record.
xa_fncap_any_cont_ee_p(Names, Funs, Info, Globs, Stypes) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false ->
            Rec = xa_sb_get_val(al_car(Names), Info),
            case ((not (Rec =:= nil orelse Rec =:= [])) andalso
                al_truthy(xa_fncap_targs_cont_ee_p(al_nth(10, Rec), al_car(Names), Funs, Info, Globs, Stypes))) of
                true -> true;
                false -> xa_fncap_any_cont_ee_p(al_cdr(Names), Funs, Info, Globs, Stypes)
            end
    end.

%% Runs one inter-procedural capability propagation sweep across functions with dependencies or polymorphic effect calls.
xa_fncap_fp_step(Names, Fncaps, Info, Globs, Stypes, Changed) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(Changed, Info);
        false ->
            Fn = al_car(Names),
            Rec = xa_sb_get_val(Fn, Info),
            case (Rec =:= nil orelse Rec =:= []) of
                true -> xa_fncap_fp_step(al_cdr(Names), Fncaps, Info, Globs, Stypes, Changed);
                false ->
                    Ocaps = al_nth(0, Rec),
                    Ncaps0 = xa_fncap_merge_deps(al_nth(2, Rec), Info, Globs, Ocaps),
                    Ncaps = xa_fncap_merge_targs(al_nth(10, Rec), Fncaps, Info, Globs, Stypes, Ncaps0),
                    case (not (Ncaps =:= Ocaps)) of
                        true ->
                            Nrec = [
                                Ncaps,
                                al_nth(1, Rec),
                                al_nth(2, Rec),
                                al_nth(3, Rec),
                                al_nth(4, Rec),
                                al_nth(5, Rec),
                                al_nth(6, Rec),
                                al_nth(7, Rec),
                                al_nth(8, Rec),
                                al_nth(9, Rec),
                                al_nth(10, Rec)
                            ],
                            xa_fncap_fp_step(al_cdr(Names), Fncaps, xa_sb_put(Fn, Nrec, Info), Globs, Stypes, true);
                        false -> xa_fncap_fp_step(al_cdr(Names), Fncaps, Info, Globs, Stypes, Changed)
                    end
            end
    end.

%% Iterates `xa-fncap-fp-step` to a least fixpoint computing transitive capability masks across the call graph.
xa_fncap_fp_loop(Names, Fncaps, Info, Globs, Stypes) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Info;
        false ->
            St = xa_fncap_fp_step(Names, Fncaps, Info, Globs, Stypes, nil),
            case al_truthy(al_car(St)) of
                true -> xa_fncap_fp_loop(Names, Fncaps, al_cdr(St), Globs, Stypes);
                false -> al_cdr(St)
            end
    end.

%% Verifies every capability declared on a function (other than `!dyn`) is permitted by the module's `--caps` allowlist.
xa_fncap_chk_decl_allowed(Fn, Dcaps, Allowed) ->
    case (Dcaps =:= nil orelse Dcaps =:= []) of
        true -> true;
        false ->
            Dc = al_car(Dcaps),
            case ((Dc =:= "dyn") orelse al_truthy(xa_cap_allowed_p(Dc, Allowed))) of
                true -> xa_fncap_chk_decl_allowed(Fn, al_cdr(Dcaps), Allowed);
                false -> error(("Capability error in " ++ (Fn ++ (": declared !" ++ (Dc ++ " not allowed by module --caps")))))
            end
    end.

%% Verifies every transitively required capability is declared on the function (enforcing pure-by-default semantics).
xa_fncap_chk_inf_caps(Fn, Icaps, Deffcaps, Hasdecl, Rawstr) ->
    case (Icaps =:= nil orelse Icaps =:= []) of
        true -> true;
        false ->
            Ic = al_car(Icaps),
            case al_truthy(xa_cap_allowed_p(Ic, Deffcaps)) of
                true -> xa_fncap_chk_inf_caps(Fn, al_cdr(Icaps), Deffcaps, Hasdecl, Rawstr);
                false -> case al_truthy(Hasdecl) of
                    true -> error(("Capability error in " ++ (Fn ++ (": requires !" ++ (Ic ++ (" not in " ++ Rawstr))))));
                    false -> error(("Capability error in " ++ (Fn ++ (": requires !" ++ (Ic ++ (" (functions are pure by default; annotate !" ++ (Ic ++ " if intended)")))))))
                end
            end
    end.

%% Looks up a function's transitive capability bitmask from local `info` or external `.xao2` `globs`.
xa_fncap_fn_mask(Nm, Info, Globs) ->
    Irec = xa_sb_get_val(Nm, Info),
    case (not (Irec =:= nil orelse Irec =:= [])) of
        true -> al_nth(0, Irec);
        false ->
            Xhit = xa_fncap_ext_lookup(Nm, Globs),
            case (Xhit =:= nil orelse Xhit =:= []) of
                true -> 0;
                false -> al_cdr(Xhit)
            end
    end.

%% Checks whether a function is an external declaration with no `.xao2` capability summary (treated as
%% potentially effectful).
xa_fncap_unknown_ext_p(Nm, Funs, Info, Globs) ->
    case al_null(xa_sb_has_p(Nm, Info)) of
        true ->
            case al_null(xa_fncap_ext_lookup(Nm, Globs)) of
                true ->
                    begin
                        Frec = xa_sb_get_val(Nm, Funs),
                        ((not (Frec =:= nil orelse Frec =:= [])) andalso al_null(al_nth(3, Frec)))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Tests whether a local or external function carries the `!dyn` dynamic-effect permission.
xa_fncap_fn_hasdyn_p(Nm, Fncaps, Info, Globs) ->
    Irec = xa_sb_get_val(Nm, Info),
    case (not (Irec =:= nil orelse Irec =:= [])) of
        true ->
            case (not ((al_nth(0, Irec) band 256) =:= 0)) of
                true -> true;
                false ->
                    Chit = xa_sb_get(Nm, Fncaps),
                    case ((Chit =:= nil orelse Chit =:= []) orelse al_null(al_cdr(Chit))) of
                        true -> nil;
                        false -> al_car(xa_fncap_split_dyn(al_car(al_cdr(Chit)), nil, nil))
                    end
            end;
        false ->
            Xhit = xa_fncap_ext_lookup(Nm, Globs),
            case (Xhit =:= nil orelse Xhit =:= []) of
                true -> nil;
                false -> (not ((al_cdr(Xhit) band 256) =:= 0))
            end
    end.

%% Enforces that every user function passed as a parallel worker
%% (`pmap`/`pmap-vec`/`pfold`/`par-let`/`future`) is strictly pure.
xa_fncap_check_pmapfns(Fn, Pmapfns, Funs, Info, Globs) ->
    case (Pmapfns =:= nil orelse Pmapfns =:= []) of
        true -> true;
        false ->
            Pfn = al_car(Pmapfns),
            case ((not (xa_fncap_fn_mask(Pfn, Info, Globs) =:= 0)) orelse
                al_truthy(xa_fncap_unknown_ext_p(Pfn, Funs, Info, Globs))) of
                true -> error(("Capability error in " ++ (Fn ++ (": pmap target " ++ (Pfn ++ " must be pure")))));
                false -> xa_fncap_check_pmapfns(Fn, al_cdr(Pmapfns), Funs, Info, Globs)
            end
    end.

%% Tests whether any dependency of a lambda is effectful, unknown-extern, or (when `chk-dyn`) carries `!dyn`.
xa_fncap_any_dep_eff_p(Deps, Funs, Info, Globs, ChkDyn, Fncaps) ->
    case (Deps =:= nil orelse Deps =:= []) of
        true -> nil;
        false ->
            D = al_car(Deps),
            case ((not (xa_fncap_fn_mask(D, Info, Globs) =:= 0)) orelse
                al_truthy(xa_fncap_unknown_ext_p(D, Funs, Info, Globs)) orelse
                (al_truthy(ChkDyn) andalso al_truthy(xa_fncap_fn_hasdyn_p(D, Fncaps, Info, Globs)))) of
                true -> true;
                false -> xa_fncap_any_dep_eff_p(al_cdr(Deps), Funs, Info, Globs, ChkDyn, Fncaps)
            end
    end.

%% Explicit-worklist predicate testing whether any typed-effect arg inside an escaping or worker lambda
%% invokes a polymorphic effect var or passes an unknown external function (excluding plain `'dyn` indirection,
%% which already sets `ind` and is enforced by pass 2 and `xa-fncap-check-pmap-ind`).
xa_fncap_targs_has_poly_or_unk_p(Stk, Funs, Info, Globs) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Ta = al_car(Stk),
            Rem = al_cdr(Stk),
            Kind = al_nth(3, Ta),
            Aval = al_nth(4, Ta),
            case ((Kind =:= peff) andalso (not al_null(al_nth(2, Aval)))) of
                true -> true;
                false -> case ((Kind =:= fn) andalso al_truthy(xa_fncap_unknown_ext_p(Aval, Funs, Info, Globs))) of
                    true -> true;
                    false -> case (Kind =:= lamrec) of
                        true -> case (not al_null(al_nth(10, Aval))) of
                            true -> true;
                            false -> xa_fncap_targs_has_poly_or_unk_p(xa_append_fast(al_nth(9, Aval), Rem), Funs, Info, Globs)
                        end;
                        false -> xa_fncap_targs_has_poly_or_unk_p(Rem, Funs, Info, Globs)
                    end
                end
            end
    end.

%% Decides whether a lambda record can perform or escape any side effect (directly or via callees,
%% polymorphic effect vars, nested typed-effect calls, or nested escapes).
xa_fncap_lam_eff_p(Lam, Funs, Info, Globs, Fncaps, Stypes) ->
    case (not (al_nth(0, Lam) =:= 0)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_nth(2, Lam) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (not al_null(al_nth(7, Lam))) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (not al_null(xa_nth_safe(10, Lam))) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (not (xa_fncap_targ_mask_work(al_nth(9, Lam), Info, Globs, Stypes, 0) =:= 0)) of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case xa_fncap_targs_has_poly_or_unk_p(al_nth(9, Lam), Funs, Info, Globs) of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case xa_fncap_any_dep_eff_p(al_nth(3, Lam), Funs, Info, Globs, true, Fncaps) of
                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                        _ ->
                                                            case xa_fncap_any_dep_eff_p(al_nth(4, Lam), Funs, Info, Globs, true, Fncaps) of
                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                _ ->
                                                                    xa_fncap_any_dep_eff_p(al_nth(5, Lam), Funs, Info, Globs, true, Fncaps)
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Enforces that every inline parallel-worker lambda is strictly pure.
xa_fncap_check_pelams(Fn, Pelams, Funs, Info, Globs, Fncaps, Stypes) ->
    case (Pelams =:= nil orelse Pelams =:= []) of
        true -> true;
        false -> case al_truthy(xa_fncap_lam_eff_p(al_car(Pelams), Funs, Info, Globs, Fncaps, Stypes)) of
            true -> error(("Capability error in " ++ (Fn ++ ": pmap worker function must be pure")));
            false -> xa_fncap_check_pelams(Fn, al_cdr(Pelams), Funs, Info, Globs, Fncaps, Stypes)
        end
    end.

%% Describes an escaping first-class value in the `!dyn` diagnostic: an effect-carrying parameter or
%% binding recorded by `xa-fncap-st-escpv` reads as one (a struct field carrying both `!e` and a concrete
%% effect is not a builtin), every other entry is an effectful builtin.
xa_fncap_esc_what(Nm) ->
    case ((al_len(Nm) > 5) andalso (al_sub(Nm, 0, 5) =:= " ?pv ")) of
        true -> ("effect-carrying value " ++ al_sub(Nm, 5, al_len(Nm)));
        false -> ("effectful builtin " ++ Nm)
    end.

%% Enforces that effectful builtins cannot escape as first-class values from non-`!dyn` functions and tracks
%% module-wide `has-ee`.
xa_fncap_check_escbis(Fn, Hasdyn, Istop, Escbis, HasEe) ->
    case (Escbis =:= nil orelse Escbis =:= []) of
        true -> HasEe;
        false -> case ((Istop =:= nil orelse Istop =:= []) andalso (Hasdyn =:= nil orelse Hasdyn =:= [])) of
            true -> error(("Capability error in " ++ (Fn ++ (": " ++ (xa_fncap_esc_what(al_car(Escbis)) ++ " cannot escape as first-class value without !dyn")))));
            false -> true
        end
    end.

%% Enforces that effectful user functions cannot escape as first-class values from non-`!dyn` functions and
%% updates `has-ee`.
xa_fncap_check_escfns(Fn, Hasdyn, Istop, Escfns, Funs, Info, Globs, HasEe) ->
    case (Escfns =:= nil orelse Escfns =:= []) of
        true -> HasEe;
        false ->
            Efn = al_car(Escfns),
            case ((not (xa_fncap_fn_mask(Efn, Info, Globs) =:= 0)) orelse
                al_truthy(xa_fncap_unknown_ext_p(Efn, Funs, Info, Globs))) of
                true ->
                    case ((Istop =:= nil orelse Istop =:= []) andalso (Hasdyn =:= nil orelse Hasdyn =:= [])) of
                        true -> error(("Capability error in " ++ (Fn ++ (": effectful function " ++ (Efn ++ " cannot escape as first-class value without !dyn")))));
                        false -> xa_fncap_check_escfns(Fn, Hasdyn, Istop, al_cdr(Escfns), Funs, Info, Globs, true)
                    end;
                false -> xa_fncap_check_escfns(Fn, Hasdyn, Istop, al_cdr(Escfns), Funs, Info, Globs, HasEe)
            end
    end.

%% Enforces that effectful closures cannot escape as first-class values from non-`!dyn` functions and updates `has-ee`.
xa_fncap_check_elams(Fn, Hasdyn, Istop, Elams, Funs, Info, Globs, Fncaps, Stypes, HasEe) ->
    case (Elams =:= nil orelse Elams =:= []) of
        true -> HasEe;
        false -> case al_truthy(xa_fncap_lam_eff_p(al_car(Elams), Funs, Info, Globs, Fncaps, Stypes)) of
            true -> case ((Istop =:= nil orelse Istop =:= []) andalso (Hasdyn =:= nil orelse Hasdyn =:= [])) of
                true -> error(("Capability error in " ++ (Fn ++ ": effectful closure cannot escape as first-class value without !dyn")));
                false -> xa_fncap_check_elams(Fn, Hasdyn, Istop, al_cdr(Elams), Funs, Info, Globs, Fncaps, Stypes, true)
            end;
            false -> xa_fncap_check_elams(Fn, Hasdyn, Istop, al_cdr(Elams), Funs, Info, Globs, Fncaps, Stypes, HasEe)
        end
    end.

%% Checks whether any external `.xao2` dependency carries `!dyn` (bit 256), propagating `has-ee` across
%% compilation units.
xa_fncap_deps_ext_dyneff_p(Deps, Info, Globs) ->
    case (Deps =:= nil orelse Deps =:= []) of
        true -> nil;
        false ->
            D = al_car(Deps),
            case al_null(xa_sb_has_p(D, Info)) of
                true ->
                    Xhit = xa_fncap_ext_lookup(D, Globs),
                    case ((not (Xhit =:= nil orelse Xhit =:= [])) andalso
                        is_number(al_cdr(Xhit)) andalso
                        (not ((al_cdr(Xhit) band 256) =:= 0))) of
                        true -> true;
                        false -> xa_fncap_deps_ext_dyneff_p(al_cdr(Deps), Info, Globs)
                    end;
                false -> xa_fncap_deps_ext_dyneff_p(al_cdr(Deps), Info, Globs)
            end
    end.

%% Pass 1 of capability enforcement: checks declared caps, typed-effect call-site bounds, parallel-worker purity,
%% effectful escapes, and records ` ?xf <fn>` masks.
xa_fncap_pass1_loop(Names, Fncaps, Funs, Info, Globs, Stypes, CheckModP, AllowedMod, HasModcaps, HasEe) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(HasEe, Globs);
        false ->
            Fn = al_car(Names),
            Rec = xa_sb_get_val(Fn, Info),
            case (Rec =:= nil orelse Rec =:= []) of
                true ->
                    xa_fncap_pass1_loop(
                        al_cdr(Names),
                        Fncaps,
                        Funs,
                        Info,
                        Globs,
                        Stypes,
                        CheckModP,
                        AllowedMod,
                        HasModcaps,
                        HasEe
                    );
                false ->
                    Chit = xa_sb_get(Fn, Fncaps),
                    Cspec = case ((Chit =:= nil orelse Chit =:= []) orelse al_null(al_cdr(Chit))) of
                        true -> nil;
                        false -> al_cdr(Chit)
                    end,
                    Hasdecl = (not (Cspec =:= nil orelse Cspec =:= [])),
                    Dcaps = case al_truthy(Hasdecl) of
                        true -> al_car(Cspec);
                        false -> nil
                    end,
                    Rawstr = case al_truthy(Hasdecl) of
                        true -> al_cdr(Cspec);
                        false -> ""
                    end,
                    Hasdyn = xa_str_in_list_p("dyn", Dcaps),
                    Efdecl = case ((Stypes =:= nil orelse Stypes =:= []) orelse al_null(xa_sb_has_p(" ?has_fneffdecl", Stypes))) of
                        true -> nil;
                        false -> xa_sb_get_val((" ?fneffdecl:" ++ Fn), Stypes)
                    end,
                    Efset = case (Efdecl =:= nil orelse Efdecl =:= []) of
                        true -> nil;
                        false -> xa_str_list_to_avl(Efdecl, nil)
                    end,
                    _Mck = case (al_truthy(CheckModP) andalso al_truthy(HasModcaps)) of
                        true -> xa_fncap_chk_decl_allowed(Fn, Dcaps, AllowedMod);
                        false -> true
                    end,
                    _Tck = xa_fncap_check_targs_loop(Fn, Efset, al_nth(10, Rec), Funs, Fncaps, Info, Globs, Stypes),
                    _Pfk = xa_fncap_check_pmapfns(Fn, al_nth(6, Rec), Funs, Info, Globs),
                    _Plk = xa_fncap_check_pelams(Fn, al_nth(7, Rec), Funs, Info, Globs, Fncaps, Stypes),
                    Ee1 = xa_fncap_check_escbis(Fn, Hasdyn, nil, al_nth(8, Rec), HasEe),
                    Ee2 = xa_fncap_check_escfns(Fn, Hasdyn, nil, al_nth(4, Rec), Funs, Info, Globs, Ee1),
                    Ee3 = xa_fncap_check_elams(Fn, Hasdyn, nil, al_nth(5, Rec), Funs, Info, Globs, Fncaps, Stypes, Ee2),
                    Imask = al_nth(0, Rec),
                    _Cck = case (Imask =:= 0) of
                        true -> true;
                        false -> xa_fncap_chk_inf_caps(Fn, xa_mask_to_caps(Imask), Dcaps, Hasdecl, Rawstr)
                    end,
                    Ee4 = case Ee3 of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case xa_fncap_targs_dyn_ee_p(al_nth(10, Rec), Funs, Fncaps, Info, Globs, Stypes) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xa_fncap_deps_ext_dyneff_p(al_nth(2, Rec), Info, Globs)
                            end
                    end,
                    Dmask = xa_caps_to_mask(Dcaps),
                    Globs1 = xa_sb_put(
                        (" ?xd " ++ string:lowercase(Fn)),
                        Dmask,
                        xa_sb_put((" ?xf " ++ string:lowercase(Fn)), Imask, Globs)
                    ),
                    xa_fncap_pass1_loop(
                        al_cdr(Names),
                        Fncaps,
                        Funs,
                        Info,
                        Globs1,
                        Stypes,
                        CheckModP,
                        AllowedMod,
                        HasModcaps,
                        Ee4
                    )
            end
    end.

%% Checks whether any parallel-worker lambda performs an indirect/dynamic closure call, directly or through a callee
%% it calls (`xa-fncap-deps-poly-or-ind-p`).
xa_fncap_pelams_ind_p(Pelams, Info, Stypes) ->
    case (Pelams =:= nil orelse Pelams =:= []) of
        true -> nil;
        false -> case al_truthy(al_nth(1, al_car(Pelams))) of
            true -> true;
            false -> case al_truthy(xa_fncap_deps_poly_or_ind_p(al_nth(3, al_car(Pelams)), Info, Stypes)) of
                true -> true;
                false -> xa_fncap_pelams_ind_p(al_cdr(Pelams), Info, Stypes)
            end
        end
    end.

%% True when one of the direct callees `deps` of a parallel worker is effect-polymorphic (` ?fneffdecl:`), so its
%% effect at the call depends on arguments this pass cannot see (`(dispatch r x)` on an `(Router !io)`), or makes an
%% effect-tracked dynamic call of its own (`ind` = `'tracked`), whose callback the type checker charges only to that
%% callee's caller. Once effectful closures escape, either can run one inside the worker, which must stay pure. A
%% callee with an untracked dynamic call is left to pass 2, which requires `!dyn` of it (and so purity checks reject it).
xa_fncap_deps_poly_or_ind_p(Deps, Info, Stypes) ->
    case (Deps =:= nil orelse Deps =:= []) of
        true -> nil;
        false -> case al_truthy(xa_fncap_dep_poly_or_ind_p(al_car(Deps), Info, Stypes)) of
            true -> true;
            false -> xa_fncap_deps_poly_or_ind_p(al_cdr(Deps), Info, Stypes)
        end
    end.

%% One callee of `xa-fncap-deps-poly-or-ind-p`.
xa_fncap_dep_poly_or_ind_p(D, Info, Stypes) ->
    Irec = xa_sb_get_val(D, Info),
    (((not (Irec =:= nil orelse Irec =:= [])) andalso (al_nth(1, Irec) =:= tracked)) orelse
        ((not (Stypes =:= nil orelse Stypes =:= [])) andalso
            (not al_null(xa_sb_get_val((" ?fneffdecl:" ++ D), Stypes))))).

%% Checks whether any parallel-worker target function performs an indirect/dynamic or effect-polymorphic call, itself
%% or through a direct callee (`xa-fncap-deps-poly-or-ind-p`); a worker with effect-typed callback parameters counts
%% too, since its arguments (list elements, fold accumulators) are unchecked.
xa_fncap_pmapfns_ind_p(Pmapfns, Info, Stypes) ->
    case (Pmapfns =:= nil orelse Pmapfns =:= []) of
        true -> nil;
        false ->
            Pfn = al_car(Pmapfns),
            Irec = xa_sb_get_val(Pfn, Info),
            case (((not (Irec =:= nil orelse Irec =:= [])) andalso al_truthy(al_nth(1, Irec))) orelse
                ((not (Irec =:= nil orelse Irec =:= [])) andalso
                    al_truthy(xa_fncap_deps_poly_or_ind_p(al_nth(2, Irec), Info, Stypes))) orelse
                ((not (Stypes =:= nil orelse Stypes =:= [])) andalso
                    (not al_null(xa_sb_get_val((" ?fneffdecl:" ++ Pfn), Stypes)))) orelse
                (not al_null(xa_fncap_callee_eff_params(Pfn, Stypes)))) of
                true -> true;
                false -> xa_fncap_pmapfns_ind_p(al_cdr(Pmapfns), Info, Stypes)
            end
    end.

%% Rejects dynamic closure calls inside parallel workers whenever the module has escaping effectful closures (`has-ee`).
xa_fncap_check_pmap_ind(Fn, Pmapfns, Pelams, Info, Stypes, HasEe, HasPi) ->
    case ((Pmapfns =:= nil orelse Pmapfns =:= []) andalso (Pelams =:= nil orelse Pelams =:= [])) of
        true -> HasPi;
        false ->
            LInd = xa_fncap_pelams_ind_p(Pelams, Info, Stypes),
            FInd = xa_fncap_pmapfns_ind_p(Pmapfns, Info, Stypes),
            case (al_truthy(LInd) andalso al_truthy(HasEe)) of
                true -> error("Capability error: pmap worker lambda cannot perform dynamic closure call when module has escaping effectful closures");
                false -> case (al_truthy(FInd) andalso al_truthy(HasEe)) of
                    true -> error(("Capability error in " ++ (Fn ++ ": pmap target cannot perform dynamic closure call when module has escaping effectful closures")));
                    false -> case HasPi of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case LInd of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> FInd end
                    end
                end
            end
    end.

%% Maps each parameter symbol of a function to its 0-based positional index (keyed by name string) in an AVL table.
xa_fncap_param_idx_map(Pnames, Idx, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> Acc;
        false -> xa_fncap_param_idx_map(al_cdr(Pnames), (Idx + 1), xa_avl_put(al_str(al_car(Pnames)), Idx, Acc))
    end.

%% Checks whether an integer parameter index is already recorded in `xs`.
xa_fncap_int_in_list_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xa_fncap_int_in_list_p(X, al_cdr(Xs))
        end
    end.

%% Walks a function body to verify all dynamic calls target unshadowed parameters of the function directly,
%% returning the list of invoked parameter indices or `'bad` if any other indirect call occurs.
xa_fncap_param_ind_loop(Stk, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Pidxs;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(It),
            Sh = al_cdr(It),
            case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xa_fncap_param_ind_loop(Rem, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs);
                false ->
                    Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> bad;
                        false ->
                            case Hd of
                                quote -> xa_fncap_param_ind_loop(Rem, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs);
                                'let' -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                    true -> xa_fncap_param_ind_loop(Rem, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs);
                                    false ->
                                        Bnds = al_car(Args),
                                        S1 = xa_fncap_push_let_rhss(Bnds, Sh, Rem),
                                        Nsh = xa_sym_set_add_list(xa_o2_let_bnd_names(Bnds, nil), Sh),
                                        xa_fncap_param_ind_loop(
                                            xa_push_exprs_with(Nsh, S1, al_cdr(Args)),
                                            Pmap,
                                            Pset,
                                            Funs,
                                            Info,
                                            Globs,
                                            Stypes,
                                            Pidxs
                                        )
                                end;
                                'let*' -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                    true -> xa_fncap_param_ind_loop(Rem, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs);
                                    false ->
                                        Lr = xa_fncap_push_letstar(al_car(Args), Sh, Rem),
                                        xa_fncap_param_ind_loop(
                                            xa_push_exprs_with(al_car(Lr), al_cdr(Lr), al_cdr(Args)),
                                            Pmap,
                                            Pset,
                                            Funs,
                                            Info,
                                            Globs,
                                            Stypes,
                                            Pidxs
                                        )
                                end;
                                AlCase_1 when AlCase_1 =:= 'mv-let'; AlCase_1 =:= bind -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                    al_null(al_pairp(al_cdr(Args))) orelse
                                    al_null(al_pairp(al_cdr(al_cdr(Args))))) of
                                    true -> xa_fncap_param_ind_loop(Rem, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs);
                                    false ->
                                        Nsh_1 = xa_sym_set_add_list(xa_pure_param_names(al_car(Args), nil), Sh),
                                        S1_1 = al_cons(al_cons(al_nth(1, Args), Sh), xa_push_exprs_with(Nsh_1, Rem, al_cdr(al_cdr(Args)))),
                                        xa_fncap_param_ind_loop(S1_1, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs)
                                end;
                                lambda -> case al_null((is_list(Args) andalso Args =/= [])) of
                                    true -> xa_fncap_param_ind_loop(Rem, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs);
                                    false ->
                                        Lh = xa_parse_lambda_hdr(Args),
                                        Allb = xa_sym_set_add_list(al_nth(1, Lh), xa_sym_set_add_list(Pset, Sh)),
                                        Lr_1 = xa_fncap_analyze_lam_work(
                                            [[Allb, al_nth(4, Lh)]],
                                            Funs,
                                            0,
                                            nil,
                                            nil,
                                            nil,
                                            nil,
                                            nil,
                                            nil,
                                            nil,
                                            0,
                                            nil,
                                            nil,
                                            nil,
                                            [Stypes, "", nil]
                                        ),
                                        case (al_truthy(al_nth(1, Lr_1)) orelse
                                            al_truthy(xa_fncap_has_unknown_ext_p(al_nth(3, Lr_1), Funs, Globs))) of
                                            true -> bad;
                                            false -> xa_fncap_param_ind_loop(Rem, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs)
                                        end
                                end;
                                'cond' -> xa_fncap_param_ind_loop(
                                    xa_fncap_push_cond(Args, Sh, Rem),
                                    Pmap,
                                    Pset,
                                    Funs,
                                    Info,
                                    Globs,
                                    Stypes,
                                    Pidxs
                                );
                                'case' -> case al_null((is_list(Args) andalso Args =/= [])) of
                                    true -> xa_fncap_param_ind_loop(Rem, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs);
                                    false ->
                                        xa_fncap_param_ind_loop(
                                            al_cons(al_cons(al_car(Args), Sh), xa_fncap_push_case(al_cdr(Args), Sh, Rem)),
                                            Pmap,
                                            Pset,
                                            Funs,
                                            Info,
                                            Globs,
                                            Stypes,
                                            Pidxs
                                        )
                                end;
                                AlCase_2 when AlCase_2 =:= 'if'; AlCase_2 =:= 'and'; AlCase_2 =:= 'or'; AlCase_2 =:= progn; AlCase_2 =:= 'catch-return'; AlCase_2 =:= 'return-val'; AlCase_2 =:= values; AlCase_2 =:= 'with-arena' -> xa_fncap_param_ind_loop(
                                    xa_push_exprs_with(Sh, Rem, Args),
                                    Pmap,
                                    Pset,
                                    Funs,
                                    Info,
                                    Globs,
                                    Stypes,
                                    Pidxs
                                );
                                _ -> Hn = al_str(Hd),
                                case (Hn =:= "__xa_vec_lit") of
                                    true -> xa_fncap_param_ind_loop(Rem, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs);
                                    false -> case ((Hn =:= "__xa_setq") orelse (Hn =:= "__xa_uniq")) of
                                        true -> S1_2 = case al_pairp(al_cdr(Args)) of
                                            true -> al_cons(al_cons(al_nth(1, Args), Sh), Rem);
                                            false -> Rem
                                        end,
                                        xa_fncap_param_ind_loop(S1_2, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs);
                                        false -> case (Hn =:= "__xa_while") of
                                            true -> xa_fncap_param_ind_loop(
                                                xa_push_exprs_with(Sh, Rem, Args),
                                                Pmap,
                                                Pset,
                                                Funs,
                                                Info,
                                                Globs,
                                                Stypes,
                                                Pidxs
                                            );
                                            false -> case al_truthy(xa_sb_has_p(Hn, Sh)) of
                                                true -> bad;
                                                false -> case (not al_null(xa_avl_get(Hn, Pmap))) of
                                                    true -> Pidx = al_cdr(xa_avl_get(Hn, Pmap)),
                                                    Np = case al_truthy(xa_fncap_int_in_list_p(Pidx, Pidxs)) of
                                                        true -> Pidxs;
                                                        false -> al_cons(Pidx, Pidxs)
                                                    end,
                                                    xa_fncap_param_ind_loop(
                                                        xa_push_exprs_with(Sh, Rem, Args),
                                                        Pmap,
                                                        Pset,
                                                        Funs,
                                                        Info,
                                                        Globs,
                                                        Stypes,
                                                        Np
                                                    );
                                                    false -> case (not al_null(xa_sb_get_val(Hn, Funs))) of
                                                        true -> Frec = xa_sb_get_val(Hn, Funs),
                                                        case ((xa_list_len(Args) =:= al_nth(1, Frec)) andalso
                                                            al_null(xa_fncap_unknown_ext_p(Hn, Funs, Info, Globs)) andalso
                                                            al_null(xa_fncap_callee_eff_params(Hn, Stypes)) andalso
                                                            ((Stypes =:= nil orelse Stypes =:= []) orelse
                                                                al_null(xa_sb_get_val((" ?fneffdecl:" ++ Hn), Stypes)))) of
                                                            true ->
                                                                xa_fncap_param_ind_loop(
                                                                    xa_push_exprs_with(Sh, Rem, Args),
                                                                    Pmap,
                                                                    Pset,
                                                                    Funs,
                                                                    Info,
                                                                    Globs,
                                                                    Stypes,
                                                                    Pidxs
                                                                );
                                                            false -> bad
                                                        end;
                                                        false -> Hk = xa_fncap_ho_kind(Hn),
                                                        case (Hk =:= nil orelse Hk =:= []) of
                                                            true -> xa_fncap_param_ind_loop(
                                                                xa_push_exprs_with(Sh, Rem, Args),
                                                                Pmap,
                                                                Pset,
                                                                Funs,
                                                                Info,
                                                                Globs,
                                                                Stypes,
                                                                Pidxs
                                                            );
                                                            false -> case (Hk =:= 3) of
                                                                true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                                    true -> bad;
                                                                    false ->
                                                                        T0 = al_car(Args),
                                                                        S1_3 = xa_push_exprs_with(Sh, Rem, al_cdr(Args)),
                                                                        case (is_atom(T0) andalso al_null(xa_sb_has_p(al_str(T0), Sh))) of
                                                                            true -> Tn = al_str(T0),
                                                                            Ph = xa_avl_get(Tn, Pmap),
                                                                            case (not (Ph =:= nil orelse Ph =:= [])) of
                                                                                true -> Pidx_1 = al_cdr(Ph),
                                                                                Np_1 = case al_truthy(xa_fncap_int_in_list_p(Pidx_1, Pidxs)) of
                                                                                    true -> Pidxs;
                                                                                    false -> al_cons(Pidx_1, Pidxs)
                                                                                end,
                                                                                xa_fncap_param_ind_loop(S1_3, Pmap, Pset, Funs, Info, Globs, Stypes, Np_1);
                                                                                false -> case (al_truthy(xa_sb_has_p(Tn, Funs)) andalso
                                                                                    al_null(xa_fncap_unknown_ext_p(Tn, Funs, Info, Globs)) andalso
                                                                                    ((Stypes =:= nil orelse Stypes =:= []) orelse
                                                                                        al_null(xa_sb_get_val((" ?fneffdecl:" ++ Tn), Stypes)))) of
                                                                                    true -> xa_fncap_param_ind_loop(S1_3, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs);
                                                                                    false -> case ((not al_null(xa_builtin_info(xa_bi_name(Tn)))) andalso
                                                                                        al_null(xa_fncap_ho_kind(Tn)) andalso
                                                                                        al_null(xa_extern_c_p(Tn, Stypes))) of
                                                                                        true -> xa_fncap_param_ind_loop(S1_3, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs);
                                                                                        false -> bad
                                                                                    end
                                                                                end
                                                                            end;
                                                                            false -> case al_truthy(xa_fncap_is_inline_lam_p(T0)) of
                                                                                true -> Lh_1 = xa_parse_lambda_hdr(al_cdr(T0)),
                                                                                Nsh_2 = xa_sym_set_add_list(al_nth(1, Lh_1), Sh),
                                                                                xa_fncap_param_ind_loop(
                                                                                    xa_push_exprs_with(Nsh_2, S1_3, al_nth(4, Lh_1)),
                                                                                    Pmap,
                                                                                    Pset,
                                                                                    Funs,
                                                                                    Info,
                                                                                    Globs,
                                                                                    Stypes,
                                                                                    Pidxs
                                                                                );
                                                                                false -> bad
                                                                            end
                                                                        end
                                                                end;
                                                                false -> case ((Hk =:= 0) orelse (Hk =:= 1)) of
                                                                    true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                                        true -> bad;
                                                                        false ->
                                                                            T0_1 = al_car(Args),
                                                                            S1_4 = xa_push_exprs_with(Sh, Rem, al_cdr(Args)),
                                                                            case al_truthy(xa_fncap_is_inline_lam_p(T0_1)) of
                                                                                true -> Lh_2 = xa_parse_lambda_hdr(al_cdr(T0_1)),
                                                                                Nsh_3 = xa_sym_set_add_list(al_nth(1, Lh_2), Sh),
                                                                                xa_fncap_param_ind_loop(
                                                                                    xa_push_exprs_with(Nsh_3, S1_4, al_nth(4, Lh_2)),
                                                                                    Pmap,
                                                                                    Pset,
                                                                                    Funs,
                                                                                    Info,
                                                                                    Globs,
                                                                                    Stypes,
                                                                                    Pidxs
                                                                                );
                                                                                false -> case (is_atom(T0_1) andalso
                                                                                    al_null(xa_sb_has_p(al_str(T0_1), Sh)) andalso
                                                                                    al_truthy(xa_sb_has_p(al_str(T0_1), Funs)) andalso
                                                                                    al_null(xa_fncap_unknown_ext_p(al_str(T0_1), Funs, Info, Globs)) andalso
                                                                                    ((Stypes =:= nil orelse Stypes =:= []) orelse
                                                                                        al_null(xa_sb_get_val((" ?fneffdecl:" ++ al_str(T0_1)), Stypes)))) of
                                                                                    true -> xa_fncap_param_ind_loop(S1_4, Pmap, Pset, Funs, Info, Globs, Stypes, Pidxs);
                                                                                    false -> bad
                                                                                end
                                                                            end
                                                                    end;
                                                                    false -> xa_fncap_param_ind_loop(
                                                                        xa_push_exprs_with(Sh, Rem, Args),
                                                                        Pmap,
                                                                        Pset,
                                                                        Funs,
                                                                        Info,
                                                                        Globs,
                                                                        Stypes,
                                                                        Pidxs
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
    end.

%% Seeds candidate non-`!dyn` indirect-calling functions whose only dynamic calls target unshadowed parameters
%% (a function passing an unchecked `'dyn` value to an effect-typed callback parameter never qualifies).
xa_fncap_init_cands(Names, Fncaps, Funs, Info, Globs, Stypes, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Names),
            Rec = xa_sb_get_val(Fn, Info),
            case ((Rec =:= nil orelse Rec =:= []) orelse
                al_null(al_nth(1, Rec)) orelse
                al_truthy(xa_fncap_targs_has_dyn_p(al_nth(10, Rec)))) of
                true -> xa_fncap_init_cands(al_cdr(Names), Fncaps, Funs, Info, Globs, Stypes, Acc);
                false ->
                    Chit = xa_sb_get(Fn, Fncaps),
                    Cspec = case ((Chit =:= nil orelse Chit =:= []) orelse al_null(al_cdr(Chit))) of
                        true -> nil;
                        false -> al_cdr(Chit)
                    end,
                    Dcaps = case (Cspec =:= nil orelse Cspec =:= []) of
                        true -> nil;
                        false -> al_car(Cspec)
                    end,
                    Hasdyn = xa_str_in_list_p("dyn", Dcaps),
                    case al_truthy(Hasdyn) of
                        true -> xa_fncap_init_cands(al_cdr(Names), Fncaps, Funs, Info, Globs, Stypes, Acc);
                        false ->
                            Frec = xa_sb_get_val(Fn, Funs),
                            case ((Frec =:= nil orelse Frec =:= []) orelse al_null(al_nth(3, Frec))) of
                                true -> xa_fncap_init_cands(al_cdr(Names), Fncaps, Funs, Info, Globs, Stypes, Acc);
                                false ->
                                    Pnames = xa_pure_param_names(al_nth(2, Frec), nil),
                                    Pmap = xa_fncap_param_idx_map(Pnames, 0, nil),
                                    Pidxs = xa_fncap_param_ind_loop(
                                        xa_push_exprs_with(nil, nil, al_nth(3, Frec)),
                                        Pmap,
                                        Pnames,
                                        Funs,
                                        Info,
                                        Globs,
                                        Stypes,
                                        nil
                                    ),
                                    case ((Pidxs =:= bad) orelse (Pidxs =:= nil orelse Pidxs =:= [])) of
                                        true -> xa_fncap_init_cands(al_cdr(Names), Fncaps, Funs, Info, Globs, Stypes, Acc);
                                        false ->
                                            xa_fncap_init_cands(
                                                al_cdr(Names),
                                                Fncaps,
                                                Funs,
                                                Info,
                                                Globs,
                                                Stypes,
                                                xa_sb_put(Fn, al_cons(true, Pidxs), Acc)
                                            )
                                    end
                            end
                    end
            end
    end.

%% Pushes a list of expressions tagged with `(sh . all-lex)` onto the call-site verification stack.
xa_fncap_s_push(Exprs, Sh, AllLex, Stk) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> Stk;
        false -> xa_fncap_s_push(al_cdr(Exprs), Sh, AllLex, al_cons([al_car(Exprs), Sh, AllLex], Stk))
    end.

%% Pushes `let` RHS expressions onto the call-site verification stack.
xa_fncap_s_push_let_rhss(Bnds, Sh, AllLex, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Stk;
        false ->
            B = al_car(Bnds),
            S1 = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_cons([al_nth(1, B), Sh, AllLex], Stk);
                false -> Stk
            end,
            xa_fncap_s_push_let_rhss(al_cdr(Bnds), Sh, AllLex, S1)
    end.

%% Pushes sequential `let*` RHS expressions onto the call-site verification stack, returning `(final-sh final-lex . stk)`.
xa_fncap_s_push_letstar(Bnds, Sh, AllLex, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(al_cons(Sh, AllLex), Stk);
        false ->
            B = al_car(Bnds),
            S1 = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_cons([al_nth(1, B), Sh, AllLex], Stk);
                false -> Stk
            end,
            Bns = xa_o2_let_bnd_names([B], nil),
            Nsh = xa_sym_set_add_list(Bns, Sh),
            Nlex = xa_sym_set_add_list(Bns, AllLex),
            xa_fncap_s_push_letstar(al_cdr(Bnds), Nsh, Nlex, S1)
    end.

%% Pushes `cond` clause expressions onto the call-site verification stack.
xa_fncap_s_push_cond(Cls, Sh, AllLex, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            S1 = case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_fncap_s_push(Cl, Sh, AllLex, Stk);
                false -> Stk
            end,
            xa_fncap_s_push_cond(al_cdr(Cls), Sh, AllLex, S1)
    end.

%% Pushes `case` arm bodies onto the call-site verification stack.
xa_fncap_s_push_case(Cls, Sh, AllLex, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            S1 = case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_fncap_s_push(al_cdr(Cl), Sh, AllLex, Stk);
                false -> Stk
            end,
            xa_fncap_s_push_case(al_cdr(Cls), Sh, AllLex, S1)
    end.

%% Tests whether one argument passed to a candidate pure HO function is statically pure and indirection-free (a function
%% with effect-typed callback parameters never is: the candidate calls it with unchecked arguments).
xa_fncap_pure_ho_arg_p(Arg, Sh, AllLex, CurFn, CurPmap, TargetFn, TargetIdx, Funs, Info, Globs, Fncaps, Stypes) ->
    case ((not (CurFn =:= nil orelse CurFn =:= [])) andalso
        (CurFn =:= TargetFn) andalso
        is_atom(Arg) andalso
        al_null(xa_sb_has_p(al_str(Arg), Sh))) of
        true -> Ph = xa_avl_get(al_str(Arg), CurPmap),
        ((not (Ph =:= nil orelse Ph =:= [])) andalso (al_cdr(Ph) =:= TargetIdx));
        false -> case al_truthy(xa_fncap_is_inline_lam_p(Arg)) of
            true -> Lh = xa_parse_lambda_hdr(al_cdr(Arg)),
            Nbnd = xa_sym_set_add_list(al_nth(1, Lh), AllLex),
            Lr = xa_fncap_analyze_lam_work(
                [[Nbnd, al_nth(4, Lh)]],
                Funs,
                0,
                nil,
                nil,
                nil,
                nil,
                nil,
                nil,
                nil,
                0,
                nil,
                nil,
                nil,
                [
                    Stypes,
                    case (CurFn =:= nil orelse CurFn =:= []) of
                        true -> "<top-level>";
                        false -> CurFn
                    end,
                    nil
                ]
            ),
            (al_null(al_nth(1, Lr)) andalso
                al_null(xa_fncap_lam_eff_p(Lr, Funs, Info, Globs, Fncaps, Stypes)) andalso
                al_null(xa_fncap_has_unknown_ext_p(al_nth(3, Lr), Funs, Globs)));
            false -> case (is_atom(Arg) andalso al_null(xa_sb_has_p(al_str(Arg), AllLex))) of
                true -> Anm = al_str(Arg),
                case al_truthy(xa_sb_has_p(Anm, Funs)) of
                    true ->
                        Arec = xa_sb_get_val(Anm, Info),
                        ((xa_fncap_fn_mask(Anm, Info, Globs) =:= 0) andalso
                            al_null(xa_fncap_unknown_ext_p(Anm, Funs, Info, Globs)) andalso
                            al_null(xa_fncap_fn_hasdyn_p(Anm, Fncaps, Info, Globs)) andalso
                            ((Stypes =:= nil orelse Stypes =:= []) orelse
                                al_null(xa_sb_get_val((" ?fneffdecl:" ++ Anm), Stypes))) andalso
                            (not (Arec =:= nil orelse Arec =:= [])) andalso
                            al_null(al_nth(1, Arec)) andalso
                            al_null(xa_fncap_callee_eff_params(Anm, Stypes)));
                    false ->
                        ((not al_null(xa_builtin_info(xa_bi_name(Anm)))) andalso
                            al_null(xa_extern_c_p(Anm, Stypes)) andalso
                            al_null(xa_op_required_cap(Anm)) andalso
                            al_null(xa_fncap_ho_kind(Anm)))
                end;
                false -> nil
            end
        end
    end.

%% Verifies every dynamically-called parameter index of `target-fn` receives a statically pure argument at one call site.
xa_fncap_cand_args_ok_p(Pidxs, Args, Sh, AllLex, CurFn, CurPmap, TargetFn, Funs, Info, Globs, Fncaps, Stypes) ->
    case (Pidxs =:= nil orelse Pidxs =:= []) of
        true -> true;
        false -> case al_truthy(xa_fncap_pure_ho_arg_p(
            al_nth(al_car(Pidxs), Args),
            Sh,
            AllLex,
            CurFn,
            CurPmap,
            TargetFn,
            al_car(Pidxs),
            Funs,
            Info,
            Globs,
            Fncaps,
            Stypes
        )) of
            true -> xa_fncap_cand_args_ok_p(
                al_cdr(Pidxs),
                Args,
                Sh,
                AllLex,
                CurFn,
                CurPmap,
                TargetFn,
                Funs,
                Info,
                Globs,
                Fncaps,
                Stypes
            );
            false -> nil
        end
    end.

%% Walks expressions to disqualify any candidate HO function that escapes as a value or receives a non-pure arg.
xa_fncap_verify_sites_loop(Stk, CurFn, CurPmap, Funs, Info, Globs, Fncaps, Stypes, Cands) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (Cands =:= nil orelse Cands =:= [])) of
        true -> Cands;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Sh = al_nth(1, It),
            AllLex = al_nth(2, It),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                case (al_null(xa_sb_has_p(Nm, AllLex)) andalso (not al_null(xa_sb_get_val(Nm, Cands)))) of
                    true ->
                        xa_fncap_verify_sites_loop(
                            Rem,
                            CurFn,
                            CurPmap,
                            Funs,
                            Info,
                            Globs,
                            Fncaps,
                            Stypes,
                            xa_sb_put(Nm, nil, Cands)
                        );
                    false -> xa_fncap_verify_sites_loop(Rem, CurFn, CurPmap, Funs, Info, Globs, Fncaps, Stypes, Cands)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_fncap_verify_sites_loop(Rem, CurFn, CurPmap, Funs, Info, Globs, Fncaps, Stypes, Cands);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true ->
                            xa_fncap_verify_sites_loop(
                                xa_fncap_s_push(Expr, Sh, AllLex, Rem),
                                CurFn,
                                CurPmap,
                                Funs,
                                Info,
                                Globs,
                                Fncaps,
                                Stypes,
                                Cands
                            );
                        false ->
                            case Hd of
                                quote -> xa_fncap_verify_sites_loop(Rem, CurFn, CurPmap, Funs, Info, Globs, Fncaps, Stypes, Cands);
                                'let' -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                    true -> xa_fncap_verify_sites_loop(Rem, CurFn, CurPmap, Funs, Info, Globs, Fncaps, Stypes, Cands);
                                    false ->
                                        Bnds = al_car(Args),
                                        S1 = xa_fncap_s_push_let_rhss(Bnds, Sh, AllLex, Rem),
                                        Bns = xa_o2_let_bnd_names(Bnds, nil),
                                        Nsh = xa_sym_set_add_list(Bns, Sh),
                                        Nlex = xa_sym_set_add_list(Bns, AllLex),
                                        xa_fncap_verify_sites_loop(
                                            xa_fncap_s_push(al_cdr(Args), Nsh, Nlex, S1),
                                            CurFn,
                                            CurPmap,
                                            Funs,
                                            Info,
                                            Globs,
                                            Fncaps,
                                            Stypes,
                                            Cands
                                        )
                                end;
                                'let*' -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                    true -> xa_fncap_verify_sites_loop(Rem, CurFn, CurPmap, Funs, Info, Globs, Fncaps, Stypes, Cands);
                                    false ->
                                        Lr = xa_fncap_s_push_letstar(al_car(Args), Sh, AllLex, Rem),
                                        Nsh_1 = al_car(al_car(Lr)),
                                        Nlex_1 = al_cdr(al_car(Lr)),
                                        xa_fncap_verify_sites_loop(
                                            xa_fncap_s_push(al_cdr(Args), Nsh_1, Nlex_1, al_cdr(Lr)),
                                            CurFn,
                                            CurPmap,
                                            Funs,
                                            Info,
                                            Globs,
                                            Fncaps,
                                            Stypes,
                                            Cands
                                        )
                                end;
                                AlCase_1 when AlCase_1 =:= 'mv-let'; AlCase_1 =:= bind -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                    al_null(al_pairp(al_cdr(Args))) orelse
                                    al_null(al_pairp(al_cdr(al_cdr(Args))))) of
                                    true -> xa_fncap_verify_sites_loop(Rem, CurFn, CurPmap, Funs, Info, Globs, Fncaps, Stypes, Cands);
                                    false ->
                                        Pns = xa_pure_param_names(al_car(Args), nil),
                                        Nsh_2 = xa_sym_set_add_list(Pns, Sh),
                                        Nlex_2 = xa_sym_set_add_list(Pns, AllLex),
                                        S1_1 = al_cons([al_nth(1, Args), Sh, AllLex], xa_fncap_s_push(al_cdr(al_cdr(Args)), Nsh_2, Nlex_2, Rem)),
                                        xa_fncap_verify_sites_loop(S1_1, CurFn, CurPmap, Funs, Info, Globs, Fncaps, Stypes, Cands)
                                end;
                                lambda -> case al_null((is_list(Args) andalso Args =/= [])) of
                                    true -> xa_fncap_verify_sites_loop(Rem, CurFn, CurPmap, Funs, Info, Globs, Fncaps, Stypes, Cands);
                                    false ->
                                        Lh = xa_parse_lambda_hdr(Args),
                                        Pns_1 = al_nth(1, Lh),
                                        Nsh_3 = xa_sym_set_add_list(Pns_1, Sh),
                                        Nlex_3 = xa_sym_set_add_list(Pns_1, AllLex),
                                        xa_fncap_verify_sites_loop(
                                            xa_fncap_s_push(al_nth(4, Lh), Nsh_3, Nlex_3, Rem),
                                            CurFn,
                                            CurPmap,
                                            Funs,
                                            Info,
                                            Globs,
                                            Fncaps,
                                            Stypes,
                                            Cands
                                        )
                                end;
                                'cond' -> xa_fncap_verify_sites_loop(
                                    xa_fncap_s_push_cond(Args, Sh, AllLex, Rem),
                                    CurFn,
                                    CurPmap,
                                    Funs,
                                    Info,
                                    Globs,
                                    Fncaps,
                                    Stypes,
                                    Cands
                                );
                                'case' -> case al_null((is_list(Args) andalso Args =/= [])) of
                                    true -> xa_fncap_verify_sites_loop(Rem, CurFn, CurPmap, Funs, Info, Globs, Fncaps, Stypes, Cands);
                                    false ->
                                        xa_fncap_verify_sites_loop(
                                            al_cons([al_car(Args), Sh, AllLex], xa_fncap_s_push_case(al_cdr(Args), Sh, AllLex, Rem)),
                                            CurFn,
                                            CurPmap,
                                            Funs,
                                            Info,
                                            Globs,
                                            Fncaps,
                                            Stypes,
                                            Cands
                                        )
                                end;
                                AlCase_2 when AlCase_2 =:= 'if'; AlCase_2 =:= 'and'; AlCase_2 =:= 'or'; AlCase_2 =:= progn; AlCase_2 =:= 'catch-return'; AlCase_2 =:= 'return-val'; AlCase_2 =:= values; AlCase_2 =:= 'with-arena' -> xa_fncap_verify_sites_loop(
                                    xa_fncap_s_push(Args, Sh, AllLex, Rem),
                                    CurFn,
                                    CurPmap,
                                    Funs,
                                    Info,
                                    Globs,
                                    Fncaps,
                                    Stypes,
                                    Cands
                                );
                                _ -> Hn = al_str(Hd),
                                case (Hn =:= "__xa_vec_lit") of
                                    true -> xa_fncap_verify_sites_loop(Rem, CurFn, CurPmap, Funs, Info, Globs, Fncaps, Stypes, Cands);
                                    false -> case ((Hn =:= "__xa_setq") orelse (Hn =:= "__xa_uniq")) of
                                        true -> S1_2 = case al_pairp(al_cdr(Args)) of
                                            true -> al_cons([al_nth(1, Args), Sh, AllLex], Rem);
                                            false -> Rem
                                        end,
                                        xa_fncap_verify_sites_loop(S1_2, CurFn, CurPmap, Funs, Info, Globs, Fncaps, Stypes, Cands);
                                        false -> case (Hn =:= "__xa_while") of
                                            true -> xa_fncap_verify_sites_loop(
                                                xa_fncap_s_push(Args, Sh, AllLex, Rem),
                                                CurFn,
                                                CurPmap,
                                                Funs,
                                                Info,
                                                Globs,
                                                Fncaps,
                                                Stypes,
                                                Cands
                                            );
                                            false -> case (al_null(xa_sb_has_p(Hn, AllLex)) andalso (not al_null(xa_sb_get_val(Hn, Cands)))) of
                                                true -> Ce = xa_sb_get_val(Hn, Cands),
                                                Frec = xa_sb_get_val(Hn, Funs),
                                                Ok = case (not (Frec =:= nil orelse Frec =:= [])) of
                                                    true ->
                                                        case (xa_list_len(Args) =:= al_nth(1, Frec)) of
                                                            true ->
                                                                xa_fncap_cand_args_ok_p(
                                                                    al_cdr(Ce),
                                                                    Args,
                                                                    Sh,
                                                                    AllLex,
                                                                    CurFn,
                                                                    CurPmap,
                                                                    Hn,
                                                                    Funs,
                                                                    Info,
                                                                    Globs,
                                                                    Fncaps,
                                                                    Stypes
                                                                );
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end,
                                                Cands1 = case al_truthy(Ok) of
                                                    true -> Cands;
                                                    false -> xa_sb_put(Hn, nil, Cands)
                                                end,
                                                xa_fncap_verify_sites_loop(
                                                    xa_fncap_s_push(Args, Sh, AllLex, Rem),
                                                    CurFn,
                                                    CurPmap,
                                                    Funs,
                                                    Info,
                                                    Globs,
                                                    Fncaps,
                                                    Stypes,
                                                    Cands1
                                                );
                                                false -> xa_fncap_verify_sites_loop(
                                                    xa_fncap_s_push(Args, Sh, AllLex, Rem),
                                                    CurFn,
                                                    CurPmap,
                                                    Funs,
                                                    Info,
                                                    Globs,
                                                    Fncaps,
                                                    Stypes,
                                                    Cands
                                                )
                                            end
                                        end
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% Runs call-site and escape verification for candidate pure HO functions across all module function bodies.
xa_fncap_verify_all_fns(Names, Funs, Info, Globs, Fncaps, Stypes, Cands) ->
    case ((Names =:= nil orelse Names =:= []) orelse (Cands =:= nil orelse Cands =:= [])) of
        true -> Cands;
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            case ((Frec =:= nil orelse Frec =:= []) orelse al_null(al_nth(3, Frec))) of
                true -> xa_fncap_verify_all_fns(al_cdr(Names), Funs, Info, Globs, Fncaps, Stypes, Cands);
                false ->
                    Pnames = xa_pure_param_names(al_nth(2, Frec), nil),
                    Pmap = xa_fncap_param_idx_map(Pnames, 0, nil),
                    Plex = xa_sym_set_add_list(Pnames, nil),
                    Cands1 = xa_fncap_verify_sites_loop(
                        xa_fncap_s_push(al_nth(3, Frec), nil, Plex, nil),
                        Fn,
                        Pmap,
                        Funs,
                        Info,
                        Globs,
                        Fncaps,
                        Stypes,
                        Cands
                    ),
                    xa_fncap_verify_all_fns(al_cdr(Names), Funs, Info, Globs, Fncaps, Stypes, Cands1)
            end
    end.

%% Computes verified pure-HO candidates for whole-program `has-ee` builds (functions whose only dynamic calls
%% target unshadowed parameters, never escape as values, and receive only statically pure indirection-free args).
xa_fncap_safe_ind_info(Names, Funs, Info, Globs, Fncaps, Stypes, Xcmtops) ->
    _Th1 = nil,
    _Th2 = xa_fncap_init_cands(Names, Fncaps, Funs, Info, Globs, Stypes, _Th1),
    _Th3 = xa_fncap_verify_all_fns(Names, Funs, Info, Globs, Fncaps, Stypes, _Th2),
    xa_fncap_verify_sites_loop(
        xa_fncap_s_push(Xcmtops, nil, nil, nil),
        nil,
        nil,
        Funs,
        Info,
        Globs,
        Fncaps,
        Stypes,
        _Th3
    ).

%% Pass 2 of capability enforcement: requires `!dyn` on any function making an UNACCOUNTED dynamic closure
%% call when `has-ee` is set. A call whose target the effect checker already charges (`'tracked`, a callback
%% read out of an effect-parameterized container or struct field) is exempt, and never counts as the
%% `PURE_IND_CALL` an escaping effectful closure may not be linked against.
xa_fncap_pass2_loop(Names, Fncaps, Info, Stypes, HasEe, HasPi, SafeInfo) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> HasPi;
        false ->
            Fn = al_car(Names),
            Rec = xa_sb_get_val(Fn, Info),
            case (Rec =:= nil orelse Rec =:= []) of
                true -> xa_fncap_pass2_loop(al_cdr(Names), Fncaps, Info, Stypes, HasEe, HasPi, SafeInfo);
                false ->
                    Pi0 = xa_fncap_check_pmap_ind(Fn, al_nth(6, Rec), al_nth(7, Rec), Info, Stypes, HasEe, HasPi),
                    case al_null(al_nth(1, Rec)) of
                        true -> xa_fncap_pass2_loop(al_cdr(Names), Fncaps, Info, Stypes, HasEe, Pi0, SafeInfo);
                        false ->
                            Chit = xa_sb_get(Fn, Fncaps),
                            Cspec = case ((Chit =:= nil orelse Chit =:= []) orelse al_null(al_cdr(Chit))) of
                                true -> nil;
                                false -> al_cdr(Chit)
                            end,
                            Dcaps = case (Cspec =:= nil orelse Cspec =:= []) of
                                true -> nil;
                                false -> al_car(Cspec)
                            end,
                            Trkd = (al_nth(1, Rec) =:= tracked),
                            Hasdyn = xa_str_in_list_p("dyn", Dcaps),
                            case al_truthy(HasEe) of
                                true ->
                                    case (al_truthy(Hasdyn) orelse
                                        al_truthy(Trkd) orelse
                                        ((not (SafeInfo =:= nil orelse SafeInfo =:= [])) andalso
                                            (not al_null(xa_sb_get_val(Fn, SafeInfo))))) of
                                        true -> xa_fncap_pass2_loop(al_cdr(Names), Fncaps, Info, Stypes, HasEe, Pi0, SafeInfo);
                                        false -> error(("Capability error in " ++ (Fn ++ ": dynamic closure call requires !dyn when module has escaping effectful closures")))
                                    end;
                                false ->
                                    xa_fncap_pass2_loop(
                                        al_cdr(Names),
                                        Fncaps,
                                        Info,
                                        Stypes,
                                        HasEe,
                                        case Pi0 of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                ((Hasdyn =:= nil orelse Hasdyn =:= []) andalso (Trkd =:= nil orelse Trkd =:= []))
                                        end,
                                        SafeInfo
                                    )
                            end
                    end
            end
    end.

%% Collects verified non-escaping `'fn` target names from `targs` (recursing into `'lamrec`) into `globs` as `" ?xcok <name>" -> mask`.
xa_fncap_mark_targs_clo_ok(Stk, Info, Globs, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            Ta = al_car(Stk),
            Rem = al_cdr(Stk),
            Kind = al_nth(3, Ta),
            Aval = al_nth(4, Ta),
            case (Kind =:= fn) of
                true -> M = xa_fncap_fn_mask(Aval, Info, Globs),
                xa_fncap_mark_targs_clo_ok(
                    Rem,
                    Info,
                    Globs,
                    case (not (M =:= 0)) of
                        true -> xa_sb_put((" ?xcok " ++ string:lowercase(Aval)), M, Acc);
                        false -> Acc
                    end
                );
                false -> case (Kind =:= lamrec) of
                    true -> xa_fncap_mark_targs_clo_ok(xa_append_fast(al_nth(9, Aval), Rem), Info, Globs, Acc);
                    false -> xa_fncap_mark_targs_clo_ok(Rem, Info, Globs, Acc)
                end
            end
    end.

%% Records `" ?xcok <name>"` for every verified effect-typed/effect-poly `'fn` argument across all functions in `info`.
xa_fncap_mark_all_clo_ok(Names, Info, Globs, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Rec = xa_sb_get_val(al_car(Names), Info),
            xa_fncap_mark_all_clo_ok(
                al_cdr(Names),
                Info,
                Globs,
                case ((Rec =:= nil orelse Rec =:= []) orelse al_null(al_nth(10, Rec))) of
                    true -> Acc;
                    false -> xa_fncap_mark_targs_clo_ok(al_nth(10, Rec), Info, Globs, Acc)
                end
            )
    end.

%% Records `" ?xsafe <fn>" -> pidxs` in `globs` for every verified pure higher-order candidate in `safe-info` (its
%% dynamically called parameter indices), so `xa-gtyp-chk-pure-ho-args` checks each argument passed there against the
%% types the checker inferred, including the parameters of an unannotated lambda, which this pass cannot see.
xa_fncap_mark_safe(Names, SafeInfo, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Ce = xa_sb_get_val(al_car(Names), SafeInfo),
            xa_fncap_mark_safe(
                al_cdr(Names),
                SafeInfo,
                case ((is_list(Ce) andalso Ce =/= []) andalso al_pairp(al_cdr(Ce))) of
                    true -> xa_sb_put((" ?xsafe " ++ string:lowercase(al_car(Names))), al_cdr(Ce), Acc);
                    false -> Acc
                end
            )
    end.

%% Top-level per-function capability verifier enforcing pure-by-default, effect-annotated/polymorphic function
%% bounds, `!dyn` isolation, worker purity, and `.xao2` ` ?xf`/` ?xe`/` ?xi` metadata.
xa_check_fn_caps_mod(Mod, CheckModP) ->
    "Enforce pure-by-default functions, effect-checked closures, !dyn, and cross-XAO2 caps across module.",
    _Cbv = xa_ffi_check_callbacks_early(Mod),
    Names = xa_cmod_xcmfunord(Mod),
    Funs = xa_cmod_xcmfuns(Mod),
    Globs0 = xa_cmod_xcmglobs(Mod),
    Fncaps = xa_cmod_fncaps(Mod),
    Tt0 = xa_cmod_typtbl(Mod),
    Stypes = case (Tt0 =:= nil orelse Tt0 =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt0))
    end,
    Modcaps = xa_cmod_caps(Mod),
    Hasmc = (not (Modcaps =:= nil orelse Modcaps =:= [])),
    Allowed = case al_truthy(Hasmc) of
        true -> al_cdr(Modcaps);
        false -> nil
    end,
    Notc = (not al_null(xa_nth_safe(6, xa_cmod_cflags(Mod)))),
    UtPre = xa_uq_build_tbl(Funs, xa_cmod_utbl(Mod), Globs0),
    Upstr = xa_fncap_build_upstr(UtPre),
    Fidx = xa_fncap_build_idx(Stypes, Upstr),
    Ir = xa_fncap_init_info_par(Names, Fncaps, Funs, Globs0, Stypes, Notc, Fidx, xa_cmod_sandbox_p(Mod)),
    Info0 = al_nth(0, Ir),
    Depnames = al_nth(1, Ir),
    Hasu0 = al_nth(2, Ir),
    Uqfns = al_nth(3, Ir),
    Lafns = al_nth(4, Ir),
    Sqfns = al_nth(5, Ir),
    Info1 = xa_fncap_fp_loop(Depnames, Fncaps, Info0, Globs0, Stypes),
    Trec = xa_fncap_scan_exprs(
        xa_cmod_xcmtops(Mod),
        nil,
        Funs,
        Globs0,
        [Stypes, "<top-level>", nil, Notc, nil, nil, Fidx]
    ),
    Hasu = (Hasu0 bor al_nth(9, Trec)),
    P1 = xa_fncap_pass1_loop(Names, Fncaps, Funs, Info1, Globs0, Stypes, CheckModP, Allowed, Hasmc, nil),
    Ee1 = al_car(P1),
    Globs1 = al_cdr(P1),
    _Ttg = xa_fncap_check_targs_loop("<top-level>", nil, al_nth(10, Trec), Funs, Fncaps, Info1, Globs0, Stypes),
    _Tpf = xa_fncap_check_pmapfns("<top-level>", al_nth(6, Trec), Funs, Info1, Globs0),
    _Tpl = xa_fncap_check_pelams("<top-level>", al_nth(7, Trec), Funs, Info1, Globs0, Fncaps, Stypes),
    Ee2 = xa_fncap_check_escbis("<top-level>", nil, true, al_nth(8, Trec), Ee1),
    Ee3 = xa_fncap_check_escfns("<top-level>", nil, true, al_nth(4, Trec), Funs, Info1, Globs0, Ee2),
    Ee4 = xa_fncap_check_elams(
        "<top-level>",
        nil,
        true,
        al_nth(5, Trec),
        Funs,
        Info1,
        Globs0,
        Fncaps,
        Stypes,
        Ee3
    ),
    HasEe = case Ee4 of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_fncap_targs_dyn_ee_p(al_nth(10, Trec), Funs, Fncaps, Info1, Globs0, Stypes) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xa_fncap_deps_ext_dyneff_p(al_nth(2, Trec), Info1, Globs0) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xa_fncap_targs_cont_ee_p(al_nth(10, Trec), nil, Funs, Info1, Globs0, Stypes) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    xa_fncap_any_cont_ee_p(Names, Funs, Info1, Globs0, Stypes)
                            end
                    end
            end
    end,
    Pi0 = xa_fncap_check_pmap_ind("<top-level>", al_nth(6, Trec), al_nth(7, Trec), Info1, Stypes, HasEe, nil),
    _Tind = case ((al_nth(1, Trec) =:= true) andalso al_truthy(HasEe)) of
        true -> error("Capability error: top-level dynamic closure call not allowed when module has escaping effectful closures");
        false ->
            Tmask0 = xa_fncap_merge_deps(al_nth(2, Trec), Info1, Globs0, al_nth(0, Trec)),
            Tmask = xa_fncap_merge_targs(al_nth(10, Trec), Fncaps, Info1, Globs0, Stypes, Tmask0),
            case (not ((Tmask band 256) =:= 0)) of
                true -> error("Capability error in <top-level>: requires !dyn (top-level has no !dyn declaration)");
                false -> true
            end
    end,
    SafeInfo = case (al_truthy(HasEe) andalso (xa_cmod_xcmobjpfx(Mod) =:= "")) of
        true -> xa_fncap_safe_ind_info(Names, Funs, Info1, Globs0, Fncaps, Stypes, xa_cmod_xcmtops(Mod));
        false -> nil
    end,
    Pi1 = xa_fncap_pass2_loop(Names, Fncaps, Info1, Stypes, HasEe, Pi0, SafeInfo),
    HasPi = case Pi1 of
        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
        _ ->
            (al_nth(1, Trec) =:= true)
    end,
    Globs1b = xa_fncap_mark_targs_clo_ok(
        al_nth(10, Trec),
        Info1,
        Globs0,
        xa_fncap_mark_all_clo_ok(Names, Info1, Globs0, Globs1)
    ),
    Globs1c = case (SafeInfo =:= nil orelse SafeInfo =:= []) of
        true -> Globs1b;
        false -> xa_fncap_mark_safe(maps:keys(SafeInfo), SafeInfo, Globs1b)
    end,
    Globs2 = xa_sb_put(
        " ?xi ",
        case al_truthy(HasPi) of
            true -> 1;
            false -> 0
        end,
        xa_sb_put(
            " ?xe ",
            case al_truthy(HasEe) of
                true -> 1;
                false -> 0
            end,
            Globs1c
        )
    ),
    Mod1 = xa_cmod_with_v(Mod, al_put(al_cdr(al_cdr(al_cdr(Mod))), 2, Globs2)),
    HasRealU = (not ((Hasu band 1) =:= 0)),
    HasLetAnn = (not ((Hasu band 2) =:= 0)),
    Ut0 = xa_cmod_utbl(Mod1),
    Ut1 = case al_truthy(xa_sb_has_p(" ?saw_uq_scan", Ut0)) of
        true -> Ut0;
        false -> xa_sb_put(" ?saw_uq_scan", true, Ut0)
    end,
    Ut2 = case (al_truthy(HasRealU) andalso al_null(xa_sb_has_p(" ?has_uniq_use", Ut1))) of
        true -> xa_sb_put(" ?has_uniq_use", true, Ut1);
        false -> Ut1
    end,
    Ut3 = case ((Globs0 =:= nil orelse Globs0 =:= []) andalso al_null(xa_sb_has_p(" ?no_xu", Ut2))) of
        true -> xa_sb_put(" ?no_xu", true, Ut2);
        false -> Ut2
    end,
    Ut4 = xa_sb_put(
        " ?saw_uq_mentions",
        true,
        xa_sb_put(
            " ?uq_hasu_funs",
            case (al_len(Uqfns) =:= 0) of
                true -> nil;
                false -> Uqfns
            end,
            xa_sb_put(
                " ?saw_uq_hasu",
                true,
                xa_sb_put(" ?setq_fns", Sqfns, xa_sb_put(" ?saw_setq_scan", true, Ut3))
            )
        )
    ),
    Mod2 = xa_cmod_set_utbl(Mod1, Ut4),
    case al_truthy(HasLetAnn) of
        true ->
            Tt = xa_cmod_typtbl(Mod2),
            Ft = case (Tt =:= nil orelse Tt =:= []) of
                true -> nil;
                false -> al_car(Tt)
            end,
            _Th1 = case (Tt =:= nil orelse Tt =:= []) of
                true -> nil;
                false -> al_car(al_cdr(Tt))
            end,
            _Th2 = xa_sb_put(" ?has_gen", true, _Th1),
            _Th3 = xa_sb_put(" ?has_let_ann", true, _Th2),
            _Th4 = xa_sb_put(" ?let_ann_fns", Lafns, _Th3),
            _Th5 = [Ft, _Th4],
            xa_cmod_set_typtbl(Mod2, _Th5);
        false -> Mod2
    end.

%% Tests whether unique variable id `uid` has already been consumed in the `dead` state `(map . uid-list)`.
xa_uq_dead_has_p(Uid, Dead) ->
    xa_sb_has_p(Uid, al_car(Dead)).

%% Marks unique variable id `uid` as consumed in `dead` (idempotently recording it in both map and branch log).
xa_uq_dead_mark(Uid, Dead) ->
    case al_truthy(xa_uq_dead_has_p(Uid, Dead)) of
        true -> Dead;
        false -> [xa_sb_put(Uid, true, al_car(Dead)) | al_cons(Uid, al_cdr(Dead))]
    end.

%% Joins consumed uids produced inside a branch (stopping at pre-branch tail) into acc.
xa_uq_dead_join(BrUids, StopUids, Acc) ->
    case ((BrUids =:= nil orelse BrUids =:= []) orelse (BrUids =:= StopUids)) of
        true -> Acc;
        false -> xa_uq_dead_join(al_cdr(BrUids), StopUids, xa_uq_dead_mark(al_car(BrUids), Acc))
    end.

%% Extracts the lexical variable ownership AVL map from slot 0 of a uniqueness environment.
xa_uq_env_vars(Env) ->
    al_nth(0, Env).

%% Extracts the enclosing `__xa_while` loop nesting depth from slot 1 of a uniqueness environment.
xa_uq_env_ldepth(Env) ->
    al_nth(1, Env).

%% Extracts the enclosing `with-arena` nesting depth from slot 2 of a uniqueness environment.
xa_uq_env_adepth(Env) ->
    al_nth(2, Env).

%% Extracts the closure-entry `uid` floor from slot 3 of a uniqueness environment to reject capturing outer
%% `!T` variables.
xa_uq_env_lamfloor(Env) ->
    al_nth(3, Env).

%% Replaces slot 0 (`vars`) in a uniqueness environment while preserving loop/arena/lambda depths.
xa_uq_env_set_vars(Env, Nvars) ->
    [Nvars, xa_uq_env_ldepth(Env), xa_uq_env_adepth(Env), xa_uq_env_lamfloor(Env)].

%% Binds a list of non-unique (shared) variables into `vars` with monotonically increasing uids.
xa_uq_bind_shared_list(Syms, Vars, Ld, Ad, Uid) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> al_cons(Vars, Uid);
        false ->
            Nm = al_str(al_car(Syms)),
            xa_uq_bind_shared_list(al_cdr(Syms), xa_avl_put(Nm, [nil, Ld, Ad, Uid], Vars), Ld, Ad, (Uid + 1))
    end.

%% Binds a function's formal parameters with their optional `!T` unique container base types at depth 0.
xa_uq_bind_params(Params, Puniques, Vars, Uid) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> al_cons(Vars, Uid);
        false ->
            Nm = al_str(al_car(Params)),
            Ub = case (Puniques =:= nil orelse Puniques =:= []) of
                true -> nil;
                false -> al_car(Puniques)
            end,
            Rpu = case (Puniques =:= nil orelse Puniques =:= []) of
                true -> nil;
                false -> al_cdr(Puniques)
            end,
            Ent = [Ub, 0, 0, Uid],
            xa_uq_bind_params(al_cdr(Params), Rpu, xa_avl_put(Nm, Ent, Vars), (Uid + 1))
    end.

%% Consumes a `'uvar` ownership token into `'ufresh` (rejecting double-use or consuming outer unique vars inside loops).
xa_uq_consume_any(Val, Env, Dead, Fn) ->
    case ((is_list(Val) andalso Val =/= []) andalso (al_car(Val) =:= uvar)) of
        true ->
            Ubase = al_nth(1, Val),
            Vuid = al_nth(2, Val),
            Vnm = al_nth(3, Val),
            Vbld = al_nth(4, Val),
            case al_truthy(xa_uq_dead_has_p(Vuid, Dead)) of
                true -> error(("Uniqueness error: aliased/double use of unique variable " ++ Vnm));
                false -> case (Vbld < xa_uq_env_ldepth(Env)) of
                    true -> error(("Uniqueness error: cannot consume outer unique variable " ++ (Vnm ++ " inside loop")));
                    false -> al_cons([ufresh, Ubase], xa_uq_dead_mark(Vuid, Dead))
                end
            end;
        false -> al_cons(Val, Dead)
    end.

%% Requires a value to be an unconsumed unique handle matching `want` (or `"!any"`), consuming `'uvar` and
%% verifying container base type.
xa_uq_consume_to_uniq(Val, Want, Msg, Env, Dead) ->
    case (Val =:= err) of
        true -> al_cons(case (Want =:= "!any") of
    true -> err;
    false -> [ufresh, Want]
end, Dead);
        false -> case ((is_list(Val) andalso Val =/= []) andalso (al_car(Val) =:= uvar)) of
            true -> Ubase = al_nth(1, Val),
            Vuid = al_nth(2, Val),
            Vnm = al_nth(3, Val),
            Vbld = al_nth(4, Val),
            case (not ((Want =:= "!any") orelse (Ubase =:= Want))) of
                true -> error((Msg ++ (" (expected !" ++ (Want ++ (", got !" ++ (Ubase ++ ")"))))));
                false -> case al_truthy(xa_uq_dead_has_p(Vuid, Dead)) of
                    true -> error(("Uniqueness error: aliased/double use of unique variable " ++ Vnm));
                    false -> case (Vbld < xa_uq_env_ldepth(Env)) of
                        true -> error(("Uniqueness error: cannot consume outer unique variable " ++ (Vnm ++ " inside loop")));
                        false -> al_cons([ufresh, Ubase], xa_uq_dead_mark(Vuid, Dead))
                    end
                end
            end;
            false -> case ((is_list(Val) andalso Val =/= []) andalso (al_car(Val) =:= ufresh)) of
                true -> Ubase_1 = al_nth(1, Val),
                case ((Want =:= "!any") orelse (Ubase_1 =:= Want)) of
                    true -> al_cons(Val, Dead);
                    false -> error((Msg ++ (" (expected !" ++ (Want ++ (", got !" ++ (Ubase_1 ++ ")"))))))
                end;
                false -> error(Msg)
            end
        end
    end.

%% Joins uniqueness ownership results across control-flow branches: preserves `'ufresh` only when both
%% reachable branches yield the same `!T`.
xa_uq_join_vals(V1, V2) ->
    case (V1 =:= err) of
        true -> V2;
        false -> case (V2 =:= err) of
            true -> V1;
            false -> case ((is_list(V1) andalso V1 =/= []) andalso
                (is_list(V2) andalso V2 =/= []) andalso
                (al_car(V1) =:= ufresh) andalso
                (al_car(V2) =:= ufresh) andalso
                (al_nth(1, V1) =:= al_nth(1, V2))) of
                true -> V1;
                false -> shared
            end
        end
    end.

%% Unary read-only builtins (predicates, lengths, sums) that borrow a `!T` argument without consuming ownership.
xa_uq_ro_1arg_p(Hn) ->
    xa_str_in(
        Hn,
        "null",
        "not",
        "pairp",
        "symbolp",
        "stringp",
        "numberp",
        "functionp",
        "futurep",
        "vecp",
        "pvecp",
        "__xa_plain_vec_p",
        "mapp",
        "pidp",
        "slicep",
        "f64p",
        "i64-vecp",
        "f64-vecp",
        "f32-vecp",
        "i32-vecp",
        "u8-vecp",
        "len",
        "length",
        "vec-len",
        "i64-vec-len",
        "f64-vec-len",
        "f32-vec-len",
        "i32-vec-len",
        "u8-vec-len",
        "map-len",
        "map-keys",
        "strbuf-len",
        "strbuf-to-str",
        "strbufp",
        "i64-vec-sum",
        "f64-vec-sum",
        "f32-vec-sum",
        "i32-vec-sum",
        "u8-vec-sum"
    ).

%% Binary read-only builtins (indexing, map lookups, equality, dot products) that borrow `!T` arguments
%% without consuming ownership.
xa_uq_ro_2arg_p(Hn) ->
    xa_str_in(
        Hn,
        "vec-ref",
        "__xa_par_ref",
        "i64-vec-ref",
        "f64-vec-ref",
        "f32-vec-ref",
        "i32-vec-ref",
        "u8-vec-ref",
        "at",
        "get",
        "has",
        "map-get",
        "map-has",
        "eq",
        "equal",
        "f64-vec-dot",
        "f32-vec-dot",
        "i32-vec-dot",
        "__xa_raw_f64_ref",
        "__xa_raw_i64_ref"
    ).

%% Maps fresh-allocating container constructors (`vec`, `make-map`, `*-vec-make`/`from-list`/`add`/`scale`)
%% to their `!T` base type.
xa_uq_fresh_prod_type(Hn, Argc) ->
    case ((Argc =:= 1) andalso (Hn =:= "strbuf-new")) of
        true -> "strbuf";
        false -> case al_truthy(xa_str_in(Hn, "vec", "__xa_par_vec")) of
            true -> "vec";
            false -> case (al_truthy(xa_str_in(Hn, "make-map", "map")) andalso (Argc =:= 0)) of
                true -> "map";
                false -> case (((Argc =:= 2) andalso al_truthy(xa_str_in(Hn, "i64-vec-make", "ffi-read-i64-vec"))) orelse
                    ((Argc =:= 1) andalso (Hn =:= "i64-vec-from-list"))) of
                    true -> "i64-vec";
                    false -> case (((Argc =:= 1) andalso (Hn =:= "f64-vec-from-list")) orelse
                        ((Argc =:= 2) andalso
                            al_truthy(xa_str_in(Hn, "f64-vec-add", "f64-vec-mul", "f64-vec-scale", "ffi-read-f64-vec")))) of
                        true -> "f64-vec";
                        false -> case (((Argc =:= 1) andalso (Hn =:= "f32-vec-from-list")) orelse
                            ((Argc =:= 2) andalso al_truthy(xa_str_in(Hn, "f32-vec-make", "f32-vec-add", "f32-vec-scale")))) of
                            true -> "f32-vec";
                            false -> case (((Argc =:= 1) andalso (Hn =:= "i32-vec-from-list")) orelse
                                ((Argc =:= 2) andalso al_truthy(xa_str_in(Hn, "i32-vec-make", "i32-vec-add")))) of
                                true -> "i32-vec";
                                false -> case (((Argc =:= 1) andalso (Hn =:= "u8-vec-from-list")) orelse
                                    ((Argc =:= 2) andalso
                                        al_truthy(xa_str_in(Hn, "u8-vec-make", "ffi-read-bytes", "sys-fd-read-bytes")))) of
                                    true -> "u8-vec";
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Recognizes fresh-allocating SIMD builtins that only borrow their input vectors read-only.
xa_uq_fresh_ro_p(Hn, Argc) ->
    case (Argc =:= 2) of
        true ->
            xa_str_in(
                Hn,
                "f64-vec-add",
                "f64-vec-mul",
                "f64-vec-scale",
                "f32-vec-add",
                "f32-vec-scale",
                "i32-vec-add"
            );
        false -> nil
    end.

%% Maps an in-place container updater (`*-vec-set`, `f64-vec-axpy`, `map-put`, `map-del`, `put`) to the `!T`
%% base type it returns.
xa_uq_upd_result_base(Hn, Vbase) ->
    case (Hn =:= "i64-vec-set") of
        true -> "i64-vec";
        false -> case ((Hn =:= "f64-vec-set") orelse (Hn =:= "f64-vec-axpy") orelse (Hn =:= "ffi-read-f64-vec-into!")) of
            true -> "f64-vec";
            false -> case (Hn =:= "f32-vec-set") of
                true -> "f32-vec";
                false -> case (Hn =:= "i32-vec-set") of
                    true -> "i32-vec";
                    false -> case al_truthy(xa_str_in(Hn, "u8-vec-set", "u8-vec-copy-str")) of
                        true -> "u8-vec";
                        false -> case (Hn =:= "vec-set") of
                            true -> "vec";
                            false -> case ((Hn =:= "map-put") orelse (Hn =:= "map-del") orelse (Hn =:= "del")) of
                                true -> "map";
                                false -> Vbase
                            end
                        end
                    end
                end
            end
        end
    end.

%% Returns the argument index of the consumed container target for an in-place updater (`2` for
%% `f64-vec-axpy`, `0` for `*-set`/`put`/`del`, else `-1`).
xa_uq_upd_target_idx(Hn, Argc) ->
    case (al_truthy(xa_strbuf_update_p(Hn, Argc)) orelse ((Argc =:= 1) andalso (Hn =:= "strbuf-clear!"))) of
        true -> 0;
        false -> case ((Argc =:= 3) andalso (Hn =:= "f64-vec-axpy")) of
            true -> 2;
            false -> case (((Argc =:= 3) andalso
                    ((Hn =:= "put") orelse
                        (Hn =:= "vec-set") orelse
                        (Hn =:= "i64-vec-set") orelse
                        (Hn =:= "f64-vec-set") orelse
                        (Hn =:= "f32-vec-set") orelse
                        (Hn =:= "i32-vec-set") orelse
                        (Hn =:= "u8-vec-set") orelse
                        (Hn =:= "u8-vec-copy-str") orelse
                        (Hn =:= "map-put") orelse
                        (Hn =:= "ffi-read-f64-vec-into!"))) orelse
                ((Argc =:= 2) andalso ((Hn =:= "map-del") orelse (Hn =:= "del")))) of
                true -> 0;
                false -> -1
            end
        end
    end.

%% Looks up a variable in the uniqueness env, rejecting use-after-consume and closure capture, returning
%% `'shared` on borrow or `'uvar` on move.
xa_uq_sym_readable_ent(Nm, BorrowP, Env, Dead) ->
    Hit = xa_avl_get(Nm, xa_uq_env_vars(Env)),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> shared;
        false ->
            Ent = al_cdr(Hit),
            Ubase = al_nth(0, Ent),
            case (Ubase =:= nil orelse Ubase =:= []) of
                true -> shared;
                false ->
                    Vbld = al_nth(1, Ent),
                    Vbad = al_nth(2, Ent),
                    Vuid = al_nth(3, Ent),
                    case al_truthy(xa_uq_dead_has_p(Vuid, Dead)) of
                        true -> error((case al_truthy(BorrowP) of
    true -> "Uniqueness error: use after consume of ";
    false -> "Uniqueness error: aliased/double use of unique variable "
end ++ Nm));
                        false -> case (Vuid =< xa_uq_env_lamfloor(Env)) of
                            true -> error(("Uniqueness error: cannot capture unique variable in closure: " ++ Nm));
                            false -> case al_truthy(BorrowP) of
                                true -> shared;
                                false -> [uvar, Ubase, Vuid, Nm, Vbld, Vbad]
                            end
                        end
                    end
            end
    end.

%% Tests whether a function's parameter-uniqueness list contains at least one `!T` parameter.
xa_uq_any_nonnull_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_null(al_null(al_car(Xs))) of
            true -> true;
            false -> xa_uq_any_nonnull_p(al_cdr(Xs))
        end
    end.

%% Looks up a function's uniqueness signature in `utbl` (trying exact name then lowercased name).
xa_uq_utbl_get(Fname, Utbl) ->
    H = xa_sb_get(Fname, Utbl),
    case (H =:= nil orelse H =:= []) of
        true -> xa_sb_get(string:lowercase(Fname), Utbl);
        false -> H
    end.

%% Checks whether a named function requires any `!unique` parameter in `utbl`.
xa_uq_has_uniq_param_p(Fname, State) ->
    Uhit = xa_uq_utbl_get(Fname, al_nth(1, State)),
    case (not (Uhit =:= nil orelse Uhit =:= [])) of
        true ->
            case (not al_null(al_cdr(Uhit))) of
                true ->
                    xa_uq_any_nonnull_p(al_car(al_cdr(Uhit)));
                false -> nil
            end;
        false -> nil
    end.

%% Rejects first-class value references to functions with `!unique` parameters (which cannot be checked
%% across `funcall`/`apply`).
xa_uq_chk_fn_val(Sym, Env, State) ->
    Nm = al_str(Sym),
    case (al_null(xa_sb_has_p(Nm, xa_uq_env_vars(Env))) andalso
        al_truthy(xa_uq_has_uniq_param_p(Nm, State))) of
        true -> error(("Uniqueness error: function with !unique parameter cannot escape as a first-class value or be called via funcall/apply: " ++ Nm));
        false -> true
    end.

%% Rejects `(function 'fn)` references to functions with `!unique` parameters.
xa_uq_chk_quote_fn(Arg, Env, State) ->
    case ((is_list(Arg) andalso Arg =/= []) andalso
        is_atom(al_car(Arg)) andalso
        (al_str(al_car(Arg)) =:= "quote") andalso
        al_pairp(al_cdr(Arg)) andalso
        is_atom(al_nth(1, Arg))) of
        true ->
            Qnm = al_str(al_nth(1, Arg)),
            case al_truthy(xa_uq_has_uniq_param_p(Qnm, State)) of
                true -> error(("Uniqueness error: function with !unique parameter cannot escape as a first-class value or be called via funcall/apply: " ++ Qnm));
                false -> true
            end;
        false -> true
    end.

%% Evaluates a sequence of forms in the uniqueness checker, forwarding only the final form's ownership result.
xa_uq_eval_seq(Forms, Env, Dead, Uid, Kstk, State) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
        false -> case al_null(al_cdr(Forms)) of
            true -> xa_uq_eval(al_car(Forms), nil, Env, Dead, Uid, Kstk, State);
            false -> xa_uq_eval(al_car(Forms), nil, Env, Dead, Uid, al_cons([seq, al_cdr(Forms), Env], Kstk), State)
        end
    end.

%% Core explicit-stack affine/linear uniqueness checker evaluating literals, variable borrows/moves, and
%% special/call forms.
xa_uq_eval(Expr, BorrowP, Env, Dead, Uid, Kstk, State) ->
    case ((Expr =:= nil orelse Expr =:= []) orelse
        is_number(Expr) orelse
        is_list(Expr) orelse
        (Expr =:= true)) of
        true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
        false -> case is_atom(Expr) of
            true -> _Fchk = xa_uq_chk_fn_val(Expr, Env, State),
            xa_uq_cont(xa_uq_sym_readable_ent(al_str(Expr), BorrowP, Env, Dead), Dead, Uid, Kstk, State);
            false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
                false -> Hd = al_car(Expr),
                Args = al_cdr(Expr),
                case al_null(is_atom(Hd)) of
                    true -> xa_uq_eval_fn_args(Expr, 0, nil, nil, Env, Dead, Uid, Kstk, State);
                    false ->
                        Hn = al_str(Hd),
                        case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                            true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
                            false -> xa_uq_eval_form(Hn, Args, BorrowP, Env, Dead, Uid, Kstk, State)
                        end
                end
            end
        end
    end.

%% Recognizes compiler-generated `(__xa_par_ref gsym idx)` extraction forms inside `par-let` to restore `!T`
%% fresh ownership.
xa_uq_par_ref_form_p(Rhs) ->
    ((is_list(Rhs) andalso Rhs =/= []) andalso
        is_atom(al_car(Rhs)) andalso
        (al_str(al_car(Rhs)) =:= "__xa_par_ref") andalso
        al_pairp(al_cdr(Rhs)) andalso
        is_atom(al_car(al_cdr(Rhs))) andalso
        al_pairp(al_cdr(al_cdr(Rhs))) andalso
        is_number(al_car(al_cdr(al_cdr(Rhs)))) andalso
        al_null(al_cdr(al_cdr(al_cdr(Rhs))))).

%% Special-form dispatcher for the uniqueness checker handling `__xa_uniq`, `with-arena`, `let*`, `mv-let`,
%% `lambda`, loops, branches, and calls.
xa_uq_eval_form(Hn, Args, BorrowP, Env, Dead, Uid, Kstk, State) ->
    case (Hn =:= "__xa_uniq") of
        true -> Ubase = case (is_list(Args) andalso Args =/= []) of
            true -> al_car(Args);
            false -> nil
        end,
        Rhs = case al_pairp(al_cdr(Args)) of
            true -> al_nth(1, Args);
            false -> nil
        end,
        case al_truthy(xa_cc_copy_tag_p(xa_nth_safe(2, Args))) of
            true -> xa_uq_eval(Rhs, nil, Env, Dead, Uid, al_cons(['ret-fresh', Ubase], Kstk), State);
            false -> case ((Ubase =:= nil orelse Ubase =:= []) andalso (xa_nth_safe(2, Args) =:= 'cc-borrow')) of
                true -> xa_uq_eval(Rhs, true, Env, Dead, Uid, al_cons(['ret-shared'], Kstk), State);
                false -> case (Ubase =:= nil orelse Ubase =:= []) of
                    true -> case al_pairp(al_cdr(Args)) of
                        true -> xa_uq_eval(Rhs, BorrowP, Env, Dead, Uid, Kstk, State);
                        false -> xa_uq_cont(shared, Dead, Uid, Kstk, State)
                    end;
                    false -> case (al_pairp(al_cdr(Args)) andalso al_truthy(xa_uq_par_ref_form_p(Rhs))) of
                        true -> xa_uq_eval_ro_args(al_cdr(Rhs), Env, Dead, Uid, al_cons(['ret-fresh', Ubase], Kstk), State);
                        false -> xa_uq_eval(Rhs, nil, Env, Dead, Uid, al_cons(['uniq-cast', Ubase, Env], Kstk), State)
                    end
                end
            end
        end;
        false -> case (Hn =:= "progn") of
            true -> xa_uq_eval_seq(Args, Env, Dead, Uid, Kstk, State);
            false -> case (Hn =:= "with-arena") of
                true -> Aenv = [xa_uq_env_vars(Env), xa_uq_env_ldepth(Env), (xa_uq_env_adepth(Env) + 1), xa_uq_env_lamfloor(Env)],
                xa_uq_eval_seq(Args, Aenv, Dead, Uid, Kstk, State);
                false -> case (Hn =:= "let") of
                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                        true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
                        false -> xa_uq_eval_let(al_car(Args), al_cdr(Args), Env, Dead, Uid, Kstk, State)
                    end;
                    false -> case (Hn =:= "let*") of
                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                            true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
                            false -> xa_uq_eval_letstar(al_car(Args), al_cdr(Args), Env, Dead, Uid, Kstk, State)
                        end;
                        false -> case (Hn =:= "mv-let") of
                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                al_null(al_pairp(al_cdr(Args))) orelse
                                al_null(al_pairp(al_cdr(al_cdr(Args))))) of
                                true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
                                false ->
                                    xa_uq_eval(
                                        al_nth(1, Args),
                                        nil,
                                        Env,
                                        Dead,
                                        Uid,
                                        al_cons([mvlet, al_car(Args), al_cdr(al_cdr(Args)), Env], Kstk),
                                        State
                                    )
                            end;
                            false -> case (Hn =:= "lambda") of
                                true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                    true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
                                    false ->
                                        Lh = xa_parse_lambda_hdr(Args),
                                        Ps = al_nth(0, Lh),
                                        _Lchk = case al_truthy(al_cdr(xa_parse_param_uniques(Ps, nil, nil))) of
                                            true -> error("Uniqueness error: lambda cannot have !unique parameters");
                                            false -> true
                                        end,
                                        Pnames = al_nth(1, Lh),
                                        Pr = xa_uq_bind_shared_list(
                                            Pnames,
                                            xa_uq_env_vars(Env),
                                            xa_uq_env_ldepth(Env),
                                            xa_uq_env_adepth(Env),
                                            Uid
                                        ),
                                        Lenv = [al_car(Pr), xa_uq_env_ldepth(Env), xa_uq_env_adepth(Env), Uid],
                                        xa_uq_eval_seq(al_nth(4, Lh), Lenv, Dead, al_cdr(Pr), al_cons(['lambda-done'], Kstk), State)
                                end;
                                false -> case (Hn =:= "__xa_while") of
                                    true -> Wenv = [xa_uq_env_vars(Env), (xa_uq_env_ldepth(Env) + 1), xa_uq_env_adepth(Env), xa_uq_env_lamfloor(Env)],
                                    case al_null((is_list(Args) andalso Args =/= [])) of
                                        true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
                                        false ->
                                            Tst = al_car(Args),
                                            xa_uq_eval(
                                                Tst,
                                                is_atom(Tst),
                                                Wenv,
                                                Dead,
                                                Uid,
                                                al_cons(['while-body', al_cdr(Args), Wenv], Kstk),
                                                State
                                            )
                                    end;
                                    false -> case (Hn =:= "if") of
                                        true -> xa_uq_eval_if(Args, Env, Dead, Uid, Kstk, State);
                                        false -> case (Hn =:= "cond") of
                                            true -> xa_uq_eval_cond(Args, Env, Dead, al_cdr(Dead), nil, err, Uid, Kstk, State);
                                            false -> case (Hn =:= "case") of
                                                true -> xa_uq_eval_case(Args, Env, Dead, Uid, Kstk, State);
                                                false -> case (Hn =:= "and") of
                                                    true -> xa_uq_eval_andor(true, Args, BorrowP, Env, Dead, Uid, Kstk, State);
                                                    false -> case (Hn =:= "or") of
                                                        true -> xa_uq_eval_andor(nil, Args, nil, Env, Dead, Uid, Kstk, State);
                                                        false -> case (Hn =:= "__xa_setq") of
                                                            true -> xa_uq_eval_setq(Args, Env, Dead, Uid, Kstk, State);
                                                            false -> case (Hn =:= "function") of
                                                                true -> _Fnchk = case (is_list(Args) andalso Args =/= []) of
                                                                    true ->
                                                                        case is_atom(al_car(Args)) of
                                                                            true -> xa_uq_chk_fn_val(al_car(Args), Env, State);
                                                                            false -> xa_uq_chk_quote_fn(al_car(Args), Env, State)
                                                                        end;
                                                                    false -> true
                                                                end,
                                                                xa_uq_cont(shared, Dead, Uid, Kstk, State);
                                                                false -> case ((Hn =:= "catch-return") orelse (Hn =:= "return-val") orelse (Hn =:= "values")) of
                                                                    true -> case (Hn =:= "return-val") of
                                                                        true -> xa_uq_eval_fn_args(Args, 0, nil, nil, Env, Dead, Uid, al_cons(['ret-err'], Kstk), State);
                                                                        false -> xa_uq_eval_fn_args(Args, 0, nil, nil, Env, Dead, Uid, al_cons(['drop-shared', Env], Kstk), State)
                                                                    end;
                                                                    false -> xa_uq_eval_call(Hn, Args, BorrowP, Env, Dead, Uid, Kstk, State)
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

%% Initiates parallel `let` uniqueness checking by evaluating initializers sequentially under outer `env`
%% before binding all vars.
xa_uq_eval_let(Bnds, Body, Env, Dead, Uid, Kstk, State) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_uq_eval_seq(Body, Env, Dead, Uid, Kstk, State);
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse al_null(al_pairp(al_cdr(B0)))) of
                true -> xa_uq_eval_let(al_cdr(Bnds), Body, Env, Dead, Uid, Kstk, State);
                false ->
                    xa_uq_eval(
                        al_nth(1, B0),
                        nil,
                        Env,
                        Dead,
                        Uid,
                        al_cons(['let-bnd', B0, nil, al_cdr(Bnds), Body, Env], Kstk),
                        State
                    )
            end
    end.

%% Initiates sequential `let*` uniqueness checking binding each initializer's ownership before evaluating the next.
xa_uq_eval_letstar(Bnds, Body, Env, Dead, Uid, Kstk, State) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_uq_eval_seq(Body, Env, Dead, Uid, Kstk, State);
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse al_null(al_pairp(al_cdr(B0)))) of
                true -> xa_uq_eval_letstar(al_cdr(Bnds), Body, Env, Dead, Uid, Kstk, State);
                false ->
                    xa_uq_eval(
                        al_nth(1, B0),
                        nil,
                        Env,
                        Dead,
                        Uid,
                        al_cons(['letstar-bnd', B0, al_cdr(Bnds), Body, Env], Kstk),
                        State
                    )
            end
    end.

%% Uniqueness checker step for `if`: borrows bare-symbol conditions and branches on the pre-branch `dead` state.
xa_uq_eval_if(Args, Env, Dead, Uid, Kstk, State) ->
    Argc = xa_list_len(Args),
    case ((Argc < 2) orelse (Argc > 3)) of
        true -> xa_uq_eval_fn_args(Args, 0, nil, nil, Env, Dead, Uid, al_cons(['drop-shared', Env], Kstk), State);
        false ->
            Tst = al_car(Args),
            Els = case (Argc =:= 3) of
                true -> al_nth(2, Args);
                false -> nil
            end,
            xa_uq_eval(
                Tst,
                is_atom(Tst),
                Env,
                Dead,
                Uid,
                al_cons(['if-thn', al_nth(1, Args), Els, (Argc =:= 3), Env], Kstk),
                State
            )
    end.

%% Uniqueness checker driver for `cond` threading test-consumed `dead` states and joining consumed uids across arms.
xa_uq_eval_cond(Cls, Env, Tdead, Rootuids, Accdead, Accval, Uid, Kstk, State) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true ->
            Fdead = case (Accdead =:= nil orelse Accdead =:= []) of
                true -> Tdead;
                false -> xa_uq_dead_join(al_cdr(Tdead), Rootuids, Accdead)
            end,
            xa_uq_cont(
                case (Accdead =:= nil orelse Accdead =:= []) of
                    true -> shared;
                    false -> xa_uq_join_vals(Accval, shared)
                end,
                Fdead,
                Uid,
                Kstk,
                State
            );
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> xa_uq_eval_cond(al_cdr(Cls), Env, Tdead, Rootuids, Accdead, Accval, Uid, Kstk, State);
                false ->
                    Tst = al_car(Cl),
                    Hasb = al_pairp(al_cdr(Cl)),
                    Isdef = case al_truthy(Hasb) of
                        true ->
                            case al_null(al_cdr(Cls)) of
                                true ->
                                    xa_typ_cond_catch_all_p(Tst, xa_uq_env_vars(Env), al_nth(0, State));
                                false -> nil
                            end;
                        false -> nil
                    end,
                    xa_uq_eval(
                        Tst,
                        case al_truthy(Hasb) of
                            true -> is_atom(Tst);
                            false -> nil
                        end,
                        Env,
                        Tdead,
                        Uid,
                        al_cons(['cond-tst', Cl, al_cdr(Cls), Isdef, Env, Rootuids, Accdead, Accval], Kstk),
                        State
                    )
            end
    end.

%% Uniqueness checker entry for `case`: borrows bare-symbol keys before branching across arms via `xa-uq-eval-case-cls`.
xa_uq_eval_case(Args, Env, Dead, Uid, Kstk, State) ->
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
        false ->
            Keye = al_car(Args),
            xa_uq_eval(
                Keye,
                is_atom(Keye),
                Env,
                Dead,
                Uid,
                al_cons(['case-key', al_cdr(Args), Env], Kstk),
                State
            )
    end.

%% Evaluates every `case` clause against the pre-branch `dead` state and joins their consumed sets and ownership values.
xa_uq_eval_case_cls(Cls, Hasdef, Predead, Accdead, Accval, Env, Uid, Kstk, State) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true ->
            Fdead = case (Accdead =:= nil orelse Accdead =:= []) of
                true -> Predead;
                false -> case al_truthy(Hasdef) of
                    true -> Accdead;
                    false -> xa_uq_dead_join(al_cdr(Predead), al_cdr(Predead), Accdead)
                end
            end,
            Fval = case (Accdead =:= nil orelse Accdead =:= []) of
                true -> shared;
                false -> case al_truthy(Hasdef) of
                    true -> Accval;
                    false -> xa_uq_join_vals(Accval, shared)
                end
            end,
            xa_uq_cont(Fval, Fdead, Uid, Kstk, State);
        false ->
            Cl = al_car(Cls),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(al_pairp(al_cdr(Cl)))) of
                true -> xa_uq_eval_case_cls(al_cdr(Cls), Hasdef, Predead, Accdead, Accval, Env, Uid, Kstk, State);
                false ->
                    Nd = case Hasdef of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_case_is_def_head_p(al_car(Cl))
                    end,
                    xa_uq_eval_seq(
                        al_cdr(Cl),
                        Env,
                        Predead,
                        Uid,
                        al_cons(['case-cl', al_cdr(Cls), Nd, Predead, Accdead, Accval, Env], Kstk),
                        State
                    )
            end
    end.

%% Uniqueness checker step for short-circuiting `and`/`or` (borrowing prefix symbol tests in `and` and
%% joining consumed sets).
xa_uq_eval_andor(Isand, Args, BorrowP, Env, Dead, Uid, Kstk, State) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
        false -> case al_null(al_cdr(Args)) of
            true -> xa_uq_eval(
                al_car(Args),
                case al_truthy(Isand) of
                    true -> BorrowP;
                    false -> nil
                end,
                Env,
                Dead,
                Uid,
                Kstk,
                State
            );
            false -> E0 = al_car(Args),
            xa_uq_eval(
                E0,
                case al_truthy(Isand) of
                    true -> is_atom(E0);
                    false -> nil
                end,
                Env,
                Dead,
                Uid,
                al_cons([
                    andor,
                    Isand,
                    al_cdr(Args),
                    case al_truthy(Isand) of
                        true -> BorrowP;
                        false -> nil
                    end,
                    Env
                ], Kstk),
                State
            )
        end
    end.

%% Enforces `with-arena` outer-mutation bans and rejects assigning to `!unique` variables in `__xa_setq`.
xa_uq_eval_setq(Args, Env, Dead, Uid, Kstk, State) ->
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
        false ->
            V = al_car(Args),
            case is_atom(V) of
                true -> Vn = al_str(V),
                Hit = xa_avl_get(Vn, xa_uq_env_vars(Env)),
                case ((xa_uq_env_adepth(Env) > 0) andalso
                    ((Hit =:= nil orelse Hit =:= []) orelse (al_nth(2, al_cdr(Hit)) < xa_uq_env_adepth(Env)))) of
                    true -> error("with-arena forbids mutating outer/global state");
                    false -> case ((not (Hit =:= nil orelse Hit =:= [])) andalso (not al_null(al_nth(0, al_cdr(Hit))))) of
                        true -> error(("Uniqueness error: cannot assign to unique variable " ++ Vn));
                        false -> case al_pairp(al_cdr(Args)) of
                            true -> xa_uq_eval(al_nth(1, Args), nil, Env, Dead, Uid, al_cons(['drop-shared', Env], Kstk), State);
                            false -> xa_uq_cont(shared, Dead, Uid, Kstk, State)
                        end
                    end
                end;
                false -> case al_pairp(al_cdr(Args)) of
                    true -> xa_uq_eval(al_nth(1, Args), nil, Env, Dead, Uid, al_cons(['drop-shared', Env], Kstk), State);
                    false -> xa_uq_cont(shared, Dead, Uid, Kstk, State)
                end
            end
    end.

%% Evaluates call arguments left-to-right in the uniqueness checker, validating each `!T` parameter slot via `call-arg`.
xa_uq_eval_fn_args(Args, Idx, Pu, Fname, Env, Dead, Uid, Kstk, State) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
        false ->
            Pt = case (Pu =:= nil orelse Pu =:= []) of
                true -> nil;
                false -> al_car(Pu)
            end,
            Rpu = case (Pu =:= nil orelse Pu =:= []) of
                true -> nil;
                false -> al_cdr(Pu)
            end,
            xa_uq_eval(
                al_car(Args),
                nil,
                Env,
                Dead,
                Uid,
                al_cons(['call-arg', Pt, al_cdr(Args), (Idx + 1), Rpu, Fname, Env], Kstk),
                State
            )
    end.

%% Collects `(vuid . var-name)` pairs for every bare-symbol `!T` argument borrowed by a call so sibling args cannot consume them.
xa_uq_collect_ro_borrows(Args, Env, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Acc;
        false ->
            A0 = al_car(Args),
            case is_atom(A0) of
                true ->
                    Nm = al_str(A0),
                    Hit = xa_avl_get(Nm, xa_uq_env_vars(Env)),
                    case ((not (Hit =:= nil orelse Hit =:= [])) andalso (not al_null(al_nth(0, al_cdr(Hit))))) of
                        true -> xa_uq_collect_ro_borrows(al_cdr(Args), Env, al_cons(al_cons(al_nth(3, al_cdr(Hit)), Nm), Acc));
                        false -> xa_uq_collect_ro_borrows(al_cdr(Args), Env, Acc)
                    end;
                false -> xa_uq_collect_ro_borrows(al_cdr(Args), Env, Acc)
            end
    end.

%% Verifies that no `!T` variable borrowed by an earlier argument of a call was consumed by a later sibling argument.
xa_uq_check_borrows(Borrows, Dead) ->
    case (Borrows =:= nil orelse Borrows =:= []) of
        true -> true;
        false ->
            B = al_car(Borrows),
            case al_truthy(xa_uq_dead_has_p(al_car(B), Dead)) of
                true -> error(("Uniqueness error: cannot consume borrowed unique variable " ++ (al_cdr(B) ++ " in sibling argument")));
                false -> xa_uq_check_borrows(al_cdr(Borrows), Dead)
            end
    end.

%% Evaluates read-only builtin arguments, borrowing bare-symbol `!T` variables while rejecting consumption in sibling args.
xa_uq_eval_ro_args_loop(Args, Env, Dead, Uid, Kstk, State) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> xa_uq_cont(shared, Dead, Uid, Kstk, State);
        false ->
            A0 = al_car(Args),
            xa_uq_eval(A0, is_atom(A0), Env, Dead, Uid, al_cons(['ro-arg', al_cdr(Args), Env], Kstk), State)
    end.

%% Entry point for read-only builtin argument evaluation that guards all borrowed `!T` symbols against sibling consumption.
xa_uq_eval_ro_args(Args, Env, Dead, Uid, Kstk, State) ->
    Bs = xa_uq_collect_ro_borrows(Args, Env, nil),
    xa_uq_eval_ro_args_loop(
        Args,
        Env,
        Dead,
        Uid,
        case (Bs =:= nil orelse Bs =:= []) of
            true -> Kstk;
            false -> al_cons(['chk-borrows', Bs], Kstk)
        end,
        State
    ).

%% Call dispatcher for the uniqueness checker handling parallel ops, user fns with `!T` params/returns,
%% read-only borrows, updaters, and fresh constructors.
xa_uq_eval_call(Hn, Args, BorrowP, Env, Dead, Uid, Kstk, State) ->
    case (Hn =:= "__xa_par_vec") of
        true -> xa_uq_eval_fn_args(Args, 0, nil, nil, Env, Dead, Uid, al_cons(['ret-fresh', "vec"], Kstk), State);
        false -> case (Hn =:= "__xa_par_ref") of
            true -> case (xa_list_len(Args) =:= 2) of
                true -> xa_uq_eval_ro_args(Args, Env, Dead, Uid, Kstk, State);
                false -> xa_uq_eval_fn_args(Args, 0, nil, nil, Env, Dead, Uid, al_cons(['ret-shared'], Kstk), State)
            end;
            false -> case ((Hn =:= "__xa_par_run") orelse (Hn =:= "__xa_future")) of
                true -> xa_uq_eval_fn_args(Args, 0, nil, nil, Env, Dead, Uid, al_cons(['ret-shared'], Kstk), State);
                false -> IsBi = xa_bi_alias_p(Hn),
                Bhn = case al_truthy(IsBi) of
                    true -> xa_bi_name(Hn);
                    false -> Hn
                end,
                Vars = xa_uq_env_vars(Env),
                Funs = al_nth(0, State),
                case ((IsBi =:= nil orelse IsBi =:= []) andalso (not al_null(xa_sb_has_p(Hn, Vars)))) of
                    true ->
                        _Chk = xa_uq_sym_readable_ent(Hn, nil, Env, Dead),
                        xa_uq_eval_fn_args(Args, 0, nil, nil, Env, Dead, Uid, al_cons(['ret-shared'], Kstk), State);
                    false ->
                        Stypes = xa_nth_safe(4, State),
                        case (((Bhn =:= "map-get-or") orelse (Bhn =:= "get-or") orelse (Bhn =:= "vec-get-or")) andalso
                            (xa_list_len(Args) =:= 3) andalso
                            (al_truthy(IsBi) orelse
                                (Stypes =:= nil orelse Stypes =:= []) orelse
                                al_null(xa_sb_get_val((" ?user_std:" ++ Bhn), Stypes)))) of
                            true ->
                                RoPair = [al_nth(0, Args), al_nth(1, Args)],
                                Bs = xa_uq_collect_ro_borrows(RoPair, Env, nil),
                                K1 = al_cons(['ret-shared'], Kstk),
                                K2 = case (Bs =:= nil orelse Bs =:= []) of
                                    true -> K1;
                                    false -> al_cons(['chk-borrows', Bs], K1)
                                end,
                                xa_uq_eval_ro_args_loop(
                                    RoPair,
                                    Env,
                                    Dead,
                                    Uid,
                                    al_cons(['call-arg', nil, [al_nth(2, Args)], 2, nil, Bhn, Env], K2),
                                    State
                                );
                            false ->
                                Frec = case al_truthy(IsBi) of
                                    true -> nil;
                                    false ->
                                        Fh0 = xa_sb_get_val(Hn, Funs),
                                        case (Fh0 =:= nil orelse Fh0 =:= []) of
                                            true -> xa_sb_get_val(string:lowercase(Hn), Funs);
                                            false -> Fh0
                                        end
                                end,
                                case (not (Frec =:= nil orelse Frec =:= [])) of
                                    true ->
                                        Utbl = al_nth(1, State),
                                        Uhit = xa_uq_utbl_get(Hn, Utbl),
                                        Pu = case ((Uhit =:= nil orelse Uhit =:= []) orelse al_null(al_cdr(Uhit))) of
                                            true -> nil;
                                            false -> al_car(al_cdr(Uhit))
                                        end,
                                        Ru = case ((Uhit =:= nil orelse Uhit =:= []) orelse al_null(al_cdr(Uhit))) of
                                            true -> nil;
                                            false -> al_cdr(al_cdr(Uhit))
                                        end,
                                        xa_uq_eval_fn_args(Args, 0, Pu, Hn, Env, Dead, Uid, al_cons(['ret-fn', Ru], Kstk), State);
                                    false ->
                                        Argc = xa_list_len(Args),
                                        case ((Bhn =:= "error") orelse (Bhn =:= "__xa_contract_fail")) of
                                            true -> xa_uq_eval_fn_args(Args, 0, nil, nil, Env, Dead, Uid, al_cons(['ret-err'], Kstk), State);
                                            false -> case (((Argc =:= 1) andalso al_truthy(xa_uq_ro_1arg_p(Bhn))) orelse
                                                ((Argc =:= 2) andalso al_truthy(xa_uq_ro_2arg_p(Bhn))) orelse
                                                ((Argc =:= 3) andalso
                                                    al_truthy(xa_str_in(Bhn, "u8-vec-find", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p")))) of
                                                true -> xa_uq_eval_ro_args(Args, Env, Dead, Uid, Kstk, State);
                                                false -> Tidx = xa_uq_upd_target_idx(Bhn, Argc),
                                                case (Tidx >= 0) of
                                                    true -> xa_uq_eval_upd(Bhn, Args, Argc, Tidx, Env, Dead, Uid, Kstk, State);
                                                    false ->
                                                        Fprod = xa_uq_fresh_prod_type(Bhn, Argc),
                                                        case (not (Fprod =:= nil orelse Fprod =:= [])) of
                                                            true ->
                                                                case al_truthy(xa_uq_fresh_ro_p(Bhn, Argc)) of
                                                                    true -> xa_uq_eval_ro_args(Args, Env, Dead, Uid, al_cons(['ret-fresh', Fprod], Kstk), State);
                                                                    false -> xa_uq_eval_fn_args(Args, 0, nil, nil, Env, Dead, Uid, al_cons(['ret-fresh', Fprod], Kstk), State)
                                                                end;
                                                            false ->
                                                                _Qchk = case (((Bhn =:= "funcall") orelse (Bhn =:= "apply")) andalso (is_list(Args) andalso Args =/= [])) of
                                                                    true -> xa_uq_chk_quote_fn(al_car(Args), Env, State);
                                                                    false -> true
                                                                end,
                                                                xa_uq_eval_fn_args(Args, 0, nil, nil, Env, Dead, Uid, al_cons(['ret-shared'], Kstk), State)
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

%% Evaluates in-place container updaters (`*-vec-set`, `f64-vec-axpy`, `map-put`, `map-del`, `put`),
%% consuming the target and propagating `'ufresh`.
xa_uq_eval_upd(Hn, Args, Argc, Tidx, Env, Dead, Uid, Kstk, State) ->
    Targ = al_nth(Tidx, Args),
    case is_atom(Targ) of
        true -> _Fchk = xa_uq_chk_fn_val(Targ, Env, State),
        _Alive = xa_uq_sym_readable_ent(al_str(Targ), nil, Env, Dead),
        case (Hn =:= "f64-vec-axpy") of
            true ->
                xa_uq_eval(
                    al_nth(0, Args),
                    nil,
                    Env,
                    Dead,
                    Uid,
                    al_cons(['upd-sym-axpy', Targ, al_nth(1, Args), Env], Kstk),
                    State
                );
            false ->
                xa_uq_eval_fn_args(
                    al_cdr(Args),
                    0,
                    nil,
                    nil,
                    Env,
                    Dead,
                    Uid,
                    al_cons(['upd-sym-finish', Hn, Targ, Env], Kstk),
                    State
                )
        end;
        false -> case (Hn =:= "f64-vec-axpy") of
            true -> xa_uq_eval(
                al_nth(0, Args),
                nil,
                Env,
                Dead,
                Uid,
                al_cons(['upd-cmpd-axpy', al_nth(1, Args), al_nth(2, Args), Env], Kstk),
                State
            );
            false -> xa_uq_eval(
                al_car(Args),
                nil,
                Env,
                Dead,
                Uid,
                al_cons(['upd-cmpd-target', Hn, al_cdr(Args), Env], Kstk),
                State
            )
        end
    end.

%% Primary continuation handler for `xa-uq-eval` managing sequences, `__xa_uniq` casts, `let`/`let*`,
%% `mv-let`, `lambda`, and loops.
xa_uq_cont(Val, Dead, Uid, Kstk, State) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> [Val, Dead, Uid];
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Kind = al_car(Fr),
            case (Kind =:= seq) of
                true -> C = xa_uq_consume_any(Val, al_nth(2, Fr), Dead, al_nth(3, State)),
                xa_uq_eval_seq(al_nth(1, Fr), al_nth(2, Fr), al_cdr(C), Uid, Rem, State);
                false -> case (Kind =:= 'uniq-cast') of
                    true -> Ubase = al_nth(1, Fr),
                    Msg = ("Uniqueness error: non-unique value bound to !" ++ Ubase),
                    C_1 = xa_uq_consume_to_uniq(Val, Ubase, Msg, al_nth(2, Fr), Dead),
                    xa_uq_cont(al_car(C_1), al_cdr(C_1), Uid, Rem, State);
                    false -> case (Kind =:= 'let-bnd') of
                        true -> B0 = al_nth(1, Fr),
                        Done = al_nth(2, Fr),
                        Btodo = al_nth(3, Fr),
                        Body = al_nth(4, Fr),
                        Env = al_nth(5, Fr),
                        C_2 = xa_uq_consume_any(Val, Env, Dead, al_nth(3, State)),
                        Vn = al_str(xa_mac_bnd_var(B0)),
                        Rhs = al_nth(1, B0),
                        Isuniq = ((is_list(Rhs) andalso Rhs =/= []) andalso
                            is_atom(al_car(Rhs)) andalso
                            (al_str(al_car(Rhs)) =:= "__xa_uniq")),
                        Ubase_1 = case al_truthy(Isuniq) of
                            true -> al_car(al_cdr(Rhs));
                            false -> nil
                        end,
                        Ndone = al_cons([Vn, Ubase_1], Done),
                        case (Btodo =:= nil orelse Btodo =:= []) of
                            true ->
                                Pr = xa_uq_bind_let_list(
                                    lists:reverse(Ndone),
                                    xa_uq_env_vars(Env),
                                    xa_uq_env_ldepth(Env),
                                    xa_uq_env_adepth(Env),
                                    Uid
                                ),
                                xa_uq_eval_seq(Body, xa_uq_env_set_vars(Env, al_car(Pr)), al_cdr(C_2), al_cdr(Pr), Rem, State);
                            false ->
                                Bn = al_car(Btodo),
                                xa_uq_eval(
                                    al_nth(1, Bn),
                                    nil,
                                    Env,
                                    al_cdr(C_2),
                                    Uid,
                                    al_cons(['let-bnd', Bn, Ndone, al_cdr(Btodo), Body, Env], Rem),
                                    State
                                )
                        end;
                        false -> case (Kind =:= 'letstar-bnd') of
                            true -> B0_1 = al_nth(1, Fr),
                            Btodo_1 = al_nth(2, Fr),
                            Body_1 = al_nth(3, Fr),
                            Env_1 = al_nth(4, Fr),
                            C_3 = xa_uq_consume_any(Val, Env_1, Dead, al_nth(3, State)),
                            Vn_1 = al_str(xa_mac_bnd_var(B0_1)),
                            Rhs_1 = al_nth(1, B0_1),
                            Ubase_2 = case ((is_list(Rhs_1) andalso Rhs_1 =/= []) andalso
                                is_atom(al_car(Rhs_1)) andalso
                                (al_str(al_car(Rhs_1)) =:= "__xa_uniq")) of
                                true -> al_car(al_cdr(Rhs_1));
                                false -> nil
                            end,
                            Ent = [Ubase_2, xa_uq_env_ldepth(Env_1), xa_uq_env_adepth(Env_1), Uid],
                            Nenv = xa_uq_env_set_vars(Env_1, xa_avl_put(Vn_1, Ent, xa_uq_env_vars(Env_1))),
                            xa_uq_eval_letstar(Btodo_1, Body_1, Nenv, al_cdr(C_3), (Uid + 1), Rem, State);
                            false -> case (Kind =:= mvlet) of
                                true -> Env_2 = al_nth(3, Fr),
                                C_4 = xa_uq_consume_any(Val, Env_2, Dead, al_nth(3, State)),
                                Pnames = xa_pure_param_names(al_nth(1, Fr), nil),
                                Pr_1 = xa_uq_bind_shared_list(
                                    Pnames,
                                    xa_uq_env_vars(Env_2),
                                    xa_uq_env_ldepth(Env_2),
                                    xa_uq_env_adepth(Env_2),
                                    Uid
                                ),
                                xa_uq_eval_seq(
                                    al_nth(2, Fr),
                                    xa_uq_env_set_vars(Env_2, al_car(Pr_1)),
                                    al_cdr(C_4),
                                    al_cdr(Pr_1),
                                    Rem,
                                    State
                                );
                                false -> case (Kind =:= 'lambda-done') of
                                    true -> xa_uq_cont(shared, Dead, Uid, Rem, State);
                                    false -> case (Kind =:= 'while-body') of
                                        true -> Wenv = al_nth(2, Fr),
                                        C_5 = xa_uq_consume_any(Val, Wenv, Dead, al_nth(3, State)),
                                        xa_uq_eval_seq(al_nth(1, Fr), Wenv, al_cdr(C_5), Uid, al_cons(['drop-shared', Wenv], Rem), State);
                                        false -> case (Kind =:= 'drop-shared') of
                                            true -> C_6 = xa_uq_consume_any(Val, al_nth(1, Fr), Dead, al_nth(3, State)),
                                            xa_uq_cont(shared, al_cdr(C_6), Uid, Rem, State);
                                            false -> xa_uq_cont2(Kind, Fr, Val, Dead, Uid, Rem, State)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Branch continuation handler for `xa-uq-eval` joining consumed uid sets and ownership tokens across `if`,
%% `cond`, and `case` arms.
xa_uq_cont2(Kind, Fr, Val, Dead, Uid, Rem, State) ->
    case (Kind =:= 'if-thn') of
        true -> Env = al_nth(4, Fr),
        C = xa_uq_consume_any(Val, Env, Dead, al_nth(3, State)),
        Predead = al_cdr(C),
        xa_uq_eval(
            al_nth(1, Fr),
            nil,
            Env,
            Predead,
            Uid,
            al_cons(['if-els', al_nth(2, Fr), al_nth(3, Fr), Predead, Env], Rem),
            State
        );
        false -> case (Kind =:= 'if-els') of
            true -> Env_1 = al_nth(4, Fr),
            C_1 = xa_uq_consume_any(Val, Env_1, Dead, al_nth(3, State)),
            Predead_1 = al_nth(3, Fr),
            case al_truthy(al_nth(2, Fr)) of
                true ->
                    xa_uq_eval(
                        al_nth(1, Fr),
                        nil,
                        Env_1,
                        Predead_1,
                        Uid,
                        al_cons(['if-done', al_car(C_1), al_cdr(C_1), Predead_1, Env_1], Rem),
                        State
                    );
                false -> xa_uq_cont(xa_uq_join_vals(al_car(C_1), shared), al_cdr(C_1), Uid, Rem, State)
            end;
            false -> case (Kind =:= 'if-done') of
                true -> Env_2 = al_nth(4, Fr),
                C_2 = xa_uq_consume_any(Val, Env_2, Dead, al_nth(3, State)),
                Predead_2 = al_nth(3, Fr),
                Jdead = xa_uq_dead_join(al_cdr(al_cdr(C_2)), al_cdr(Predead_2), al_nth(2, Fr)),
                xa_uq_cont(xa_uq_join_vals(al_nth(1, Fr), al_car(C_2)), Jdead, Uid, Rem, State);
                false -> case (Kind =:= 'cond-tst') of
                    true -> Cl = al_nth(1, Fr),
                    Rest = al_nth(2, Fr),
                    Isdef = al_nth(3, Fr),
                    Env_3 = al_nth(4, Fr),
                    Rootuids = al_nth(5, Fr),
                    Accdead = al_nth(6, Fr),
                    Accval = al_nth(7, Fr),
                    Hasb = al_pairp(al_cdr(Cl)),
                    Ctst = case al_truthy(Hasb) of
                        true -> al_cons(Val, Dead);
                        false -> xa_uq_consume_any(Val, Env_3, Dead, al_nth(3, State))
                    end,
                    Ntdead = al_cdr(Ctst),
                    case al_truthy(Hasb) of
                        true ->
                            xa_uq_eval_seq(
                                al_cdr(Cl),
                                Env_3,
                                Ntdead,
                                Uid,
                                al_cons(['cond-arm', Rest, Isdef, Ntdead, Rootuids, Accdead, Accval, Env_3], Rem),
                                State
                            );
                        false ->
                            Naccdead = case (Accdead =:= nil orelse Accdead =:= []) of
                                true -> Ntdead;
                                false -> xa_uq_dead_join(al_cdr(Ntdead), Rootuids, Accdead)
                            end,
                            Naccval = case (Accdead =:= nil orelse Accdead =:= []) of
                                true -> shared;
                                false -> xa_uq_join_vals(Accval, shared)
                            end,
                            xa_uq_eval_cond(Rest, Env_3, Ntdead, Rootuids, Naccdead, Naccval, Uid, Rem, State)
                    end;
                    false -> case (Kind =:= 'cond-arm') of
                        true -> Rest_1 = al_nth(1, Fr),
                        Isdef_1 = al_nth(2, Fr),
                        Ntdead_1 = al_nth(3, Fr),
                        Rootuids_1 = al_nth(4, Fr),
                        Accdead_1 = al_nth(5, Fr),
                        Accval_1 = al_nth(6, Fr),
                        Env_4 = al_nth(7, Fr),
                        C_3 = xa_uq_consume_any(Val, Env_4, Dead, al_nth(3, State)),
                        Naccdead_1 = case (Accdead_1 =:= nil orelse Accdead_1 =:= []) of
                            true -> al_cdr(C_3);
                            false -> xa_uq_dead_join(al_cdr(al_cdr(C_3)), Rootuids_1, Accdead_1)
                        end,
                        Naccval_1 = case (Accdead_1 =:= nil orelse Accdead_1 =:= []) of
                            true -> al_car(C_3);
                            false -> xa_uq_join_vals(Accval_1, al_car(C_3))
                        end,
                        case al_truthy(Isdef_1) of
                            true ->
                                Fdead = xa_uq_dead_join(al_cdr(Ntdead_1), Rootuids_1, Naccdead_1),
                                xa_uq_cont(Naccval_1, Fdead, Uid, Rem, State);
                            false -> xa_uq_eval_cond(Rest_1, Env_4, Ntdead_1, Rootuids_1, Naccdead_1, Naccval_1, Uid, Rem, State)
                        end;
                        false -> case (Kind =:= 'case-key') of
                            true -> Env_5 = al_nth(2, Fr),
                            C_4 = xa_uq_consume_any(Val, Env_5, Dead, al_nth(3, State)),
                            xa_uq_eval_case_cls(al_nth(1, Fr), nil, al_cdr(C_4), nil, err, Env_5, Uid, Rem, State);
                            false -> case (Kind =:= 'case-cl') of
                                true -> Env_6 = al_nth(6, Fr),
                                C_5 = xa_uq_consume_any(Val, Env_6, Dead, al_nth(3, State)),
                                Predead_3 = al_nth(3, Fr),
                                Accdead_2 = al_nth(4, Fr),
                                Accval_2 = al_nth(5, Fr),
                                Naccdead_2 = case (Accdead_2 =:= nil orelse Accdead_2 =:= []) of
                                    true -> al_cdr(C_5);
                                    false -> xa_uq_dead_join(al_cdr(al_cdr(C_5)), al_cdr(Predead_3), Accdead_2)
                                end,
                                Naccval_2 = case (Accdead_2 =:= nil orelse Accdead_2 =:= []) of
                                    true -> al_car(C_5);
                                    false -> xa_uq_join_vals(Accval_2, al_car(C_5))
                                end,
                                xa_uq_eval_case_cls(
                                    al_nth(1, Fr),
                                    al_nth(2, Fr),
                                    Predead_3,
                                    Naccdead_2,
                                    Naccval_2,
                                    Env_6,
                                    Uid,
                                    Rem,
                                    State
                                );
                                false -> xa_uq_cont3(Kind, Fr, Val, Dead, Uid, Rem, State)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Call/short-circuit continuation handler for `xa-uq-eval` managing `and`/`or`, `!T` call arguments,
%% borrows, and return-ownership frames.
xa_uq_cont3(Kind, Fr, Val, Dead, Uid, Rem, State) ->
    case (Kind =:= andor) of
        true -> Isand = al_nth(1, Fr),
        Rest = al_nth(2, Fr),
        BorrowP = al_nth(3, Fr),
        Env = al_nth(4, Fr),
        C = case al_truthy(Isand) of
            true -> al_cons(Val, Dead);
            false -> xa_uq_consume_any(Val, Env, Dead, al_nth(3, State))
        end,
        case al_null(al_cdr(Rest)) of
            true ->
                xa_uq_eval(
                    al_car(Rest),
                    BorrowP,
                    Env,
                    al_cdr(C),
                    Uid,
                    case al_truthy(BorrowP) of
                        true -> Rem;
                        false -> al_cons(['drop-shared', Env], Rem)
                    end,
                    State
                );
            false -> xa_uq_eval_andor(Isand, Rest, BorrowP, Env, al_cdr(C), Uid, Rem, State)
        end;
        false -> case (Kind =:= 'call-arg') of
            true -> Pt = al_nth(1, Fr),
            Rest_1 = al_nth(2, Fr),
            Idx = al_nth(3, Fr),
            Rpu = al_nth(4, Fr),
            Fname = al_nth(5, Fr),
            Env_1 = al_nth(6, Fr),
            C_1 = case (Pt =:= nil orelse Pt =:= []) of
                true -> xa_uq_consume_any(Val, Env_1, Dead, al_nth(3, State));
                false ->
                    Emsg = case (Pt =:= "!any") of
                        true -> ("Uniqueness error: non-unique value passed to !T param of " ++ Fname);
                        false -> ("Uniqueness error: non-unique value passed to !param of " ++ (Fname ++ (" (expected !" ++ (Pt ++ ")"))))
                    end,
                    xa_uq_consume_to_uniq(Val, Pt, Emsg, Env_1, Dead)
            end,
            xa_uq_eval_fn_args(Rest_1, Idx, Rpu, Fname, Env_1, al_cdr(C_1), Uid, Rem, State);
            false -> case (Kind =:= 'ro-arg') of
                true -> Rest_2 = al_nth(1, Fr),
                Env_2 = al_nth(2, Fr),
                C_2 = xa_uq_consume_any(Val, Env_2, Dead, al_nth(3, State)),
                xa_uq_eval_ro_args_loop(Rest_2, Env_2, al_cdr(C_2), Uid, Rem, State);
                false -> case (Kind =:= 'chk-borrows') of
                    true -> _Ok = xa_uq_check_borrows(al_nth(1, Fr), Dead),
                    xa_uq_cont(Val, Dead, Uid, Rem, State);
                    false -> case (Kind =:= 'ret-shared') of
                        true -> xa_uq_cont(shared, Dead, Uid, Rem, State);
                        false -> case (Kind =:= 'ret-err') of
                            true -> xa_uq_cont(err, Dead, Uid, Rem, State);
                            false -> case (Kind =:= 'ret-fresh') of
                                true -> xa_uq_cont([ufresh, al_nth(1, Fr)], Dead, Uid, Rem, State);
                                false -> case (Kind =:= 'ret-fn') of
                                    true -> Ru = al_nth(1, Fr),
                                    xa_uq_cont(
                                        case (Ru =:= nil orelse Ru =:= []) of
                                            true -> shared;
                                            false -> [ufresh, Ru]
                                        end,
                                        Dead,
                                        Uid,
                                        Rem,
                                        State
                                    );
                                    false -> xa_uq_cont4(Kind, Fr, Val, Dead, Uid, Rem, State)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Updater continuation handler for `xa-uq-eval` completing symbol and compound-target `f64-vec-axpy` and
%% `*-set`/`put` ownership transfers.
xa_uq_cont4(Kind, Fr, Val, Dead, Uid, Rem, State) ->
    case (Kind =:= 'upd-sym-axpy') of
        true -> Targ = al_nth(1, Fr),
        A1 = al_nth(2, Fr),
        Env = al_nth(3, Fr),
        C = xa_uq_consume_any(Val, Env, Dead, al_nth(3, State)),
        xa_uq_eval(
            A1,
            is_atom(A1),
            Env,
            al_cdr(C),
            Uid,
            al_cons(['upd-sym-finish', "f64-vec-axpy", Targ, Env], Rem),
            State
        );
        false -> case (Kind =:= 'upd-sym-finish') of
            true -> Hn = al_nth(1, Fr),
            Targ_1 = al_nth(2, Fr),
            Env_1 = al_nth(3, Fr),
            Cs = case (Hn =:= "f64-vec-axpy") of
                true -> al_cons(Val, Dead);
                false -> xa_uq_consume_any(Val, Env_1, Dead, al_nth(3, State))
            end,
            C1 = xa_uq_sym_readable_ent(al_str(Targ_1), nil, Env_1, al_cdr(Cs)),
            case ((is_list(C1) andalso C1 =/= []) andalso (al_car(C1) =:= uvar)) of
                true ->
                    Cu = xa_uq_consume_any(C1, Env_1, al_cdr(Cs), al_nth(3, State)),
                    xa_uq_cont([ufresh, xa_uq_upd_result_base(Hn, al_nth(1, C1))], al_cdr(Cu), Uid, Rem, State);
                false -> xa_uq_cont(shared, al_cdr(Cs), Uid, Rem, State)
            end;
            false -> case (Kind =:= 'upd-cmpd-axpy') of
                true -> A1_1 = al_nth(1, Fr),
                A2 = al_nth(2, Fr),
                Env_2 = al_nth(3, Fr),
                C_1 = xa_uq_consume_any(Val, Env_2, Dead, al_nth(3, State)),
                Bs = xa_uq_collect_ro_borrows([A1_1], Env_2, nil),
                xa_uq_eval(
                    A1_1,
                    is_atom(A1_1),
                    Env_2,
                    al_cdr(C_1),
                    Uid,
                    al_cons(['upd-cmpd-axpy2', A2, Env_2, Bs], Rem),
                    State
                );
                false -> case (Kind =:= 'upd-cmpd-axpy2') of
                    true -> Env_3 = al_nth(2, Fr),
                    Bs_1 = al_nth(3, Fr),
                    C_2 = xa_uq_consume_any(Val, Env_3, Dead, al_nth(3, State)),
                    K3 = al_cons(['upd-cmpd-axpy3', Env_3], Rem),
                    xa_uq_eval(
                        al_nth(1, Fr),
                        nil,
                        Env_3,
                        al_cdr(C_2),
                        Uid,
                        case (Bs_1 =:= nil orelse Bs_1 =:= []) of
                            true -> K3;
                            false -> al_cons(['chk-borrows', Bs_1], K3)
                        end,
                        State
                    );
                    false -> case (Kind =:= 'upd-cmpd-axpy3') of
                        true -> Env_4 = al_nth(1, Fr),
                        C_3 = xa_uq_consume_any(Val, Env_4, Dead, al_nth(3, State)),
                        Wasu = (al_pairp(al_car(C_3)) andalso (al_car(al_car(C_3)) =:= ufresh)),
                        xa_uq_cont(
                            case al_truthy(Wasu) of
                                true -> [ufresh, "f64-vec"];
                                false -> shared
                            end,
                            al_cdr(C_3),
                            Uid,
                            Rem,
                            State
                        );
                        false -> case (Kind =:= 'upd-cmpd-target') of
                            true -> Hn_1 = al_nth(1, Fr),
                            Rest = al_nth(2, Fr),
                            Env_5 = al_nth(3, Fr),
                            C_4 = xa_uq_consume_any(Val, Env_5, Dead, al_nth(3, State)),
                            V0 = al_car(C_4),
                            Resbase = case ((is_list(V0) andalso V0 =/= []) andalso (al_car(V0) =:= ufresh)) of
                                true -> xa_uq_upd_result_base(Hn_1, al_nth(1, V0));
                                false -> nil
                            end,
                            xa_uq_eval_fn_args(
                                Rest,
                                0,
                                nil,
                                nil,
                                Env_5,
                                al_cdr(C_4),
                                Uid,
                                al_cons(['upd-cmpd-done', Resbase], Rem),
                                State
                            );
                            false -> Resbase_1 = al_nth(1, Fr),
                            xa_uq_cont(
                                case (Resbase_1 =:= nil orelse Resbase_1 =:= []) of
                                    true -> shared;
                                    false -> [ufresh, Resbase_1]
                                end,
                                Dead,
                                Uid,
                                Rem,
                                State
                            )
                        end
                    end
                end
            end
        end
    end.

%% Binds all parallel `let` variables (shared or `!T`) into `vars` with fresh monotonic uids.
xa_uq_bind_let_list(Pairs, Vars, Ld, Ad, Uid) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> al_cons(Vars, Uid);
        false ->
            P = al_car(Pairs),
            Vn = al_nth(0, P),
            Ub = al_nth(1, P),
            Ent = [Ub, Ld, Ad, Uid],
            xa_uq_bind_let_list(al_cdr(Pairs), xa_avl_put(Vn, Ent, Vars), Ld, Ad, (Uid + 1))
    end.

%% Checks whether a function name in `utbl` declares at least one `!unique` parameter.
xa_uq_fn_has_uparam_p(Nm, Utbl) ->
    Uhit = xa_uq_utbl_get(Nm, Utbl),
    case (not (Uhit =:= nil orelse Uhit =:= [])) of
        true ->
            case (not al_null(al_cdr(Uhit))) of
                true ->
                    xa_uq_any_nonnull_p(al_car(al_cdr(Uhit)));
                false -> nil
            end;
        false -> nil
    end.

%% Inserts `nm` and its lowercased spelling into the `(sym-map . low-map)` lookup pair for `!unique`-param functions.
xa_uq_upset_add(Nm, Sm, Lm) ->
    Low = string:lowercase(Nm),
    Sm1 = al_put(Sm, al_sym(Nm), true),
    Sm2 = case (Low =:= Nm) of
        true -> Sm1;
        false -> al_put(Sm1, al_sym(Low), true)
    end,
    al_cons(Sm2, al_put(Lm, Low, true)).

%% Builds the `(sym-map . low-map)` pair from an explicit list of candidate `!unique`-param function names.
xa_uq_upset_from_list(Fns, Utbl, Sm, Lm) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true ->
            case (al_len(Sm) =:= 0) of
                true -> nil;
                false -> al_cons(Sm, Lm)
            end;
        false ->
            Fn = al_car(Fns),
            case al_truthy(xa_uq_fn_has_uparam_p(Fn, Utbl)) of
                true ->
                    Pr = xa_uq_upset_add(Fn, Sm, Lm),
                    xa_uq_upset_from_list(al_cdr(Fns), Utbl, al_car(Pr), al_cdr(Pr));
                false -> xa_uq_upset_from_list(al_cdr(Fns), Utbl, Sm, Lm)
            end
    end.

%% Fallback builder scanning all non-metadata keys of `utbl` for `!unique`-param functions.
xa_uq_upset_from_keys(Ks, Utbl, Sm, Lm) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true ->
            case (al_len(Sm) =:= 0) of
                true -> nil;
                false -> al_cons(Sm, Lm)
            end;
        false ->
            K = al_car(Ks),
            case (is_list(K) andalso
                (not ((al_len(K) >= 2) andalso al_truthy(string_eq_at(K, 0, " ?")))) andalso
                al_truthy(xa_uq_fn_has_uparam_p(K, Utbl))) of
                true ->
                    Pr = xa_uq_upset_add(K, Sm, Lm),
                    xa_uq_upset_from_keys(al_cdr(Ks), Utbl, al_car(Pr), al_cdr(Pr));
                false -> xa_uq_upset_from_keys(al_cdr(Ks), Utbl, Sm, Lm)
            end
    end.

%% Builds the module's `(sym-map . low-map)` of `!unique`-param functions (or `nil` when none exist).
xa_uq_build_upset(Utbl) ->
    case (Utbl =:= nil orelse Utbl =:= []) of
        true -> nil;
        false -> case al_truthy(xa_sb_has_p(" ?saw_fnmeta", Utbl)) of
            true -> xa_uq_upset_from_list(xa_sb_get_val(" ?uq_pfns", Utbl), Utbl, #{}, #{});
            false -> xa_uq_upset_from_keys(maps:keys(Utbl), Utbl, #{}, #{})
        end
    end.

%% Tests whether symbol `a` matches any `!unique`-param function name (exact or case-folded).
xa_uq_sym_in_upset_p(A, Sm, Lm) ->
    case maps:is_key(A, Sm) of
        true -> true;
        false ->
            S = al_str(A),
            N = al_len(S),
            case al_truthy(xa_str_has_upper_p(S, 0, N)) of
                true ->
                    maps:is_key(string:lowercase(S), Lm);
                false -> nil
            end
    end.

%% Spine-walking step testing whether any symbol in a non-datum expression list mentions a `!unique`-param function.
xa_uq_mentions_spine(E, Stk, Sm, Lm) ->
    case (is_list(E) andalso E =/= []) of
        true -> A = al_car(E),
        case (is_list(A) andalso A =/= []) of
            true -> xa_uq_mentions_spine(al_cdr(E), al_cons(A, Stk), Sm, Lm);
            false -> case is_atom(A) of
                true -> case al_truthy(xa_uq_sym_in_upset_p(A, Sm, Lm)) of
                    true -> true;
                    false -> xa_uq_mentions_spine(al_cdr(E), Stk, Sm, Lm)
                end;
                false -> xa_uq_mentions_spine(al_cdr(E), Stk, Sm, Lm)
            end
        end;
        false -> case (is_atom(E) andalso al_truthy(xa_uq_sym_in_upset_p(E, Sm, Lm))) of
            true -> true;
            false -> xa_uq_mentions_loop(Stk, Sm, Lm)
        end
    end.

%% Explicit-stack scan testing whether an expression list mentions any `!unique`-param function (including `(quote f)`).
xa_uq_mentions_loop(Stk, Sm, Lm) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> case (is_atom(E) andalso al_truthy(xa_uq_sym_in_upset_p(E, Sm, Lm))) of
                    true -> true;
                    false -> xa_uq_mentions_loop(al_cdr(Stk), Sm, Lm)
                end;
                false -> case (al_car(E) =:= quote) of
                    true -> case (al_pairp(al_cdr(E)) andalso
                        is_atom(al_car(al_cdr(E))) andalso
                        al_truthy(xa_uq_sym_in_upset_p(al_car(al_cdr(E)), Sm, Lm))) of
                        true -> true;
                        false -> xa_uq_mentions_loop(al_cdr(Stk), Sm, Lm)
                    end;
                    false -> case (al_car(E) =:= '__xa_vec_lit') of
                        true -> xa_uq_mentions_loop(al_cdr(Stk), Sm, Lm);
                        false -> xa_uq_mentions_spine(E, al_cdr(Stk), Sm, Lm)
                    end
                end
            end
    end.

%% Runs affine/linear uniqueness and `with-arena` purity checking on a slice of function names, skipping functions
%% proven free of `!unique` signatures, `with-arena`/`__xa_uniq`/unique lambdas, and `!unique`-param references.
xa_uq_check_funs_fast(Names, Funs, Utbl, Globs, Stypes, SawHasu, HasuMap, Upset) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            case ((Frec =:= nil orelse Frec =:= []) orelse al_null(al_nth(3, Frec))) of
                true -> xa_uq_check_funs_fast(al_cdr(Names), Funs, Utbl, Globs, Stypes, SawHasu, HasuMap, Upset);
                false ->
                    Params = al_nth(2, Frec),
                    Body = al_nth(3, Frec),
                    Uhit = xa_uq_utbl_get(Fn, Utbl),
                    Pu = case ((Uhit =:= nil orelse Uhit =:= []) orelse al_null(al_cdr(Uhit))) of
                        true -> nil;
                        false -> al_car(al_cdr(Uhit))
                    end,
                    Ru = case ((Uhit =:= nil orelse Uhit =:= []) orelse al_null(al_cdr(Uhit))) of
                        true -> nil;
                        false -> al_cdr(al_cdr(Uhit))
                    end,
                    Need = case (not (Pu =:= nil orelse Pu =:= [])) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (not (Ru =:= nil orelse Ru =:= [])) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case case al_truthy(SawHasu) of
                                        true -> ((not (HasuMap =:= nil orelse HasuMap =:= [])) andalso maps:is_key(Fn, HasuMap));
                                        false -> xa_uq_scan_exprs_p(Body)
                                    end of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            case (not (Upset =:= nil orelse Upset =:= [])) of
                                                true ->
                                                    xa_uq_mentions_loop(Body, al_car(Upset), al_cdr(Upset));
                                                false -> nil
                                            end
                                    end
                            end
                    end,
                    case (Need =:= nil orelse Need =:= []) of
                        true -> xa_uq_check_funs_fast(al_cdr(Names), Funs, Utbl, Globs, Stypes, SawHasu, HasuMap, Upset);
                        false ->
                            Bp = xa_uq_bind_params(Params, Pu, nil, 1),
                            Env0 = [al_car(Bp), 0, 0, 0],
                            Res = xa_uq_eval_seq(Body, Env0, [nil], al_cdr(Bp), nil, [Funs, Utbl, Globs, Fn, Stypes]),
                            _Rchk = case (Ru =:= nil orelse Ru =:= []) of
                                true -> true;
                                false ->
                                    xa_uq_consume_to_uniq(
                                        al_nth(0, Res),
                                        Ru,
                                        ("Uniqueness error in " ++ (Fn ++ (": return must be unique !" ++ Ru))),
                                        Env0,
                                        al_nth(1, Res)
                                    )
                            end,
                            xa_uq_check_funs_fast(al_cdr(Names), Funs, Utbl, Globs, Stypes, SawHasu, HasuMap, Upset)
                    end
            end
    end.

%% `pmap-vec` worker entry checking uniqueness over one slice of functions (returns `t` or raises on first error).
xa_uq_check_chunk_worker(Task) ->
    xa_uq_check_funs_fast(
        al_at(Task, 0),
        al_at(Task, 1),
        al_at(Task, 2),
        al_at(Task, 3),
        al_at(Task, 4),
        al_at(Task, 5),
        al_at(Task, 6),
        al_at(Task, 7)
    ).

%% Builds the vector of chunk tasks for parallel `xa-uq-check-funs-par`.
xa_uq_mk_check_tasks(Chunks, Funs, Utbl, Globs, Stypes, SawHasu, HasuMap, Upset, Acc) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_uq_mk_check_tasks(
                al_cdr(Chunks),
                Funs,
                Utbl,
                Globs,
                Stypes,
                SawHasu,
                HasuMap,
                Upset,
                al_cons(al_vec([al_car(Chunks), Funs, Utbl, Globs, Stypes, SawHasu, HasuMap, Upset]), Acc)
            )
    end.

%% Runs uniqueness checking across `names`, parallelizing via `pmap-vec` only for large modules (>=1024 non-sandbox
%% functions) so smaller compiles never pay an early multicore promotion barrier.
xa_uq_check_funs_par(Names, Funs, Utbl, Globs, Stypes, Sb) ->
    SawHasu = xa_sb_has_p(" ?saw_uq_hasu", Utbl),
    SawMent = xa_sb_has_p(" ?saw_uq_mentions", Utbl),
    HasuMap = case al_truthy(SawHasu) of
        true -> xa_sb_get_val(" ?uq_hasu_funs", Utbl);
        false -> nil
    end,
    Upset = case al_truthy(SawMent) of
        true -> nil;
        false -> xa_uq_build_upset(Utbl)
    end,
    N = xa_list_len(Names),
    case ((Sb =:= nil orelse Sb =:= []) andalso
        (not (Upset =:= nil orelse Upset =:= [])) andalso
        (N >= 1024)) of
        true ->
            Nw = 8,
            Chunks = xa_o2_split_names_loop(Names, Nw, al_wrap(al_div(N, Nw)), al_mod(N, Nw), nil),
            Tasks = xa_uq_mk_check_tasks(Chunks, Funs, Utbl, Globs, Stypes, SawHasu, HasuMap, Upset, nil),
            _Rv = pmap_vec(fun xa_uq_check_chunk_worker/1, Tasks),
            true;
        false -> xa_uq_check_funs_fast(Names, Funs, Utbl, Globs, Stypes, SawHasu, HasuMap, Upset)
    end.

%% Runs affine/linear uniqueness and `with-arena` purity checking on every function body, verifying `!T`
%% return annotations.
xa_uq_check_funs_loop(Names, Funs, Utbl, Globs, Stypes) ->
    xa_uq_check_funs_par(Names, Funs, Utbl, Globs, Stypes, true).

%% Runs affine/linear uniqueness and `with-arena` purity checking across top-level expressions.
xa_uq_check_tops_loop(Tops, Funs, Utbl, Globs, Stypes, Dead, Uid) ->
    case (Tops =:= nil orelse Tops =:= []) of
        true -> true;
        false ->
            E = al_car(Tops),
            Res = xa_uq_eval(E, nil, [nil, 0, 0, 0], Dead, Uid, nil, [Funs, Utbl, Globs, "<top-level>", Stypes]),
            C = xa_uq_consume_any(al_nth(0, Res), [nil, 0, 0, 0], al_nth(1, Res), "<top-level>"),
            xa_uq_check_tops_loop(al_cdr(Tops), Funs, Utbl, Globs, Stypes, al_cdr(C), al_nth(2, Res))
    end.

%% Decodes an external `.xao2` ` ?xu <fn>` bitmask into a parameter-uniqueness list (`"!any"` for set bits).
xa_uq_mask_to_pu(Umask, Idx, Ar, Acc) ->
    case (Idx >= Ar) of
        true -> lists:reverse(Acc);
        false ->
            IsU = case (Idx < 60) of
                true -> (not ((Umask band al_wrap((1 bsl (Idx band 63)))) =:= 0));
                false -> nil
            end,
            xa_uq_mask_to_pu(
                Umask,
                (Idx + 1),
                Ar,
                al_cons(case al_truthy(IsU) of
                    true -> "!any";
                    false -> nil
                end, Acc)
            )
    end.

%% Populates `utbl` with external `.xao2` ` ?xu <fn>` uniqueness parameter masks so cross-module calls
%% enforce `!T` ownership.
xa_uq_build_tbl_loop(Ks, Globs, Funs, Utbl) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Utbl;
        false ->
            K = al_car(Ks),
            case ((al_len(K) >= 6) andalso (al_sub(K, 0, 5) =:= " ?xu ")) of
                true ->
                    Nm = al_sub(K, 5, al_len(K)),
                    Vhit = xa_sb_get(K, Globs),
                    Umask = case (Vhit =:= nil orelse Vhit =:= []) of
                        true -> 0;
                        false -> al_cdr(Vhit)
                    end,
                    case (is_number(Umask) andalso (Umask > 0)) of
                        true ->
                            Fhit = xa_sb_get(Nm, Funs),
                            case ((not (Fhit =:= nil orelse Fhit =:= [])) andalso al_null(xa_sb_has_p(Nm, Utbl))) of
                                true ->
                                    Ar = al_nth(1, al_cdr(Fhit)),
                                    case (Ar > 0) of
                                        true ->
                                            Pu = xa_uq_mask_to_pu(Umask, 0, Ar, nil),
                                            Ut1 = xa_sb_put(" ?has_uniq", true, xa_sb_put(Nm, [Pu], Utbl)),
                                            Ut2 = case al_truthy(xa_sb_has_p(" ?saw_fnmeta", Ut1)) of
                                                true -> xa_sb_put(" ?uq_pfns", al_cons(Nm, xa_sb_get_val(" ?uq_pfns", Ut1)), Ut1);
                                                false -> Ut1
                                            end,
                                            xa_uq_build_tbl_loop(al_cdr(Ks), Globs, Funs, Ut2);
                                        false -> xa_uq_build_tbl_loop(al_cdr(Ks), Globs, Funs, Utbl)
                                    end;
                                false -> xa_uq_build_tbl_loop(al_cdr(Ks), Globs, Funs, Utbl)
                            end;
                        false -> xa_uq_build_tbl_loop(al_cdr(Ks), Globs, Funs, Utbl)
                    end;
                false -> xa_uq_build_tbl_loop(al_cdr(Ks), Globs, Funs, Utbl)
            end
    end.

%% Augments the module's uniqueness table with external `.xao2` uniqueness metadata from `globs`.
xa_uq_build_tbl(Funs, Utbl, Globs) ->
    case ((Globs =:= nil orelse Globs =:= []) orelse al_truthy(xa_sb_has_p(" ?no_xu", Utbl))) of
        true -> Utbl;
        false -> xa_uq_build_tbl_loop(maps:keys(Globs), Globs, Funs, Utbl)
    end.

%% Fallback scan checking whether any entry in `utbl` holds a non-nil uniqueness signature.
xa_uq_utbl_any_nonnil_p(Ks, Utbl) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case (not al_null(xa_sb_get_val(al_car(Ks), Utbl))) of
            true -> true;
            false -> xa_uq_utbl_any_nonnil_p(al_cdr(Ks), Utbl)
        end
    end.

%% Fast-path check testing whether the module has any `!T`-annotated function signatures.
xa_uq_utbl_nonempty_p(Utbl) ->
    case (Utbl =:= nil orelse Utbl =:= []) of
        true -> nil;
        false -> case (al_truthy(xa_sb_has_p(" ?saw_fnmeta", Utbl)) orelse
            al_truthy(xa_sb_has_p(" ?saw_uq_scan", Utbl))) of
            true -> xa_sb_has_p(" ?has_uniq", Utbl);
            false -> xa_uq_utbl_any_nonnil_p(maps:keys(Utbl), Utbl)
        end
    end.

%% Checks whether a `lambda` parameter list contains any `!T` uniqueness annotation (which triggers
%% uniqueness checking to reject it).
xa_uq_ps_has_uniq_p(Ps) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso
                al_pairp(al_cdr(P)) andalso
                al_truthy(xa_type_is_unique_p(al_nth(1, P)))) of
                true -> true;
                false -> xa_uq_ps_has_uniq_p(al_cdr(Ps))
            end
    end.

%% Fast-path scan detecting whether an expression tree uses `__xa_uniq`, `with-arena`, or `!T` lambda params.
xa_uq_scan_exprs_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> xa_uq_scan_exprs_p(Rem);
                false ->
                    Hd = al_car(E),
                    Args = al_cdr(E),
                    case is_atom(Hd) of
                        true ->
                            Hn = al_str(Hd),
                            case (Hn =:= "with-arena") of
                                true -> true;
                                false -> case (Hn =:= "__xa_uniq") of
                                    true -> case ((is_list(Args) andalso Args =/= []) andalso (not al_null(al_car(Args)))) of
                                        true -> true;
                                        false ->
                                            xa_uq_scan_exprs_p(
                                                case al_pairp(al_cdr(Args)) of
                                                    true -> al_cons(al_nth(1, Args), Rem);
                                                    false -> Rem
                                                end
                                            )
                                    end;
                                    false -> case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                        true -> xa_uq_scan_exprs_p(Rem);
                                        false -> case (Hn =:= "lambda") of
                                            true -> case ((is_list(Args) andalso Args =/= []) andalso al_truthy(xa_uq_ps_has_uniq_p(al_car(Args)))) of
                                                true -> true;
                                                false ->
                                                    Lbody = case (is_list(Args) andalso Args =/= []) of
                                                        true -> al_nth(4, xa_parse_lambda_hdr(Args));
                                                        false -> nil
                                                    end,
                                                    xa_uq_scan_exprs_p(
                                                        case (is_list(Lbody) andalso Lbody =/= []) of
                                                            true -> al_cons(Lbody, Rem);
                                                            false -> Rem
                                                        end
                                                    )
                                            end;
                                            false -> xa_uq_scan_exprs_p(
                                                case (is_list(Args) andalso Args =/= []) of
                                                    true -> al_cons(Args, Rem);
                                                    false -> Rem
                                                end
                                            )
                                        end
                                    end
                                end
                            end;
                        false ->
                            S1 = case (is_list(Args) andalso Args =/= []) of
                                true -> al_cons(Args, Rem);
                                false -> Rem
                            end,
                            S2 = case (is_list(Hd) andalso Hd =/= []) of
                                true -> al_cons(Hd, S1);
                                false -> S1
                            end,
                            xa_uq_scan_exprs_p(S2)
                    end
            end
    end.

%% Fast-path scan checking whether any function body in the module requires running the uniqueness/arena checker.
xa_uq_scan_funs_uses_p(Names, Funs) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false ->
            Frec = xa_sb_get_val(al_car(Names), Funs),
            case ((not (Frec =:= nil orelse Frec =:= [])) andalso
                (not al_null(al_nth(3, Frec))) andalso
                al_truthy(xa_uq_scan_exprs_p(al_nth(3, Frec)))) of
                true -> true;
                false -> xa_uq_scan_funs_uses_p(al_cdr(Names), Funs)
            end
    end.

%% Top-level uniqueness (`!vec`/`!map`/`!*-vec`) and `with-arena` purity verifier, fast-skipping modules
%% with no unique or arena constructs.
xa_check_unique_mod(Mod) ->
    "Enforce linear uniqueness (!vec/!map/!*-vec) and with-arena purity across module.",
    Names = xa_cmod_xcmfunord(Mod),
    Funs = xa_cmod_xcmfuns(Mod),
    Globs = xa_cmod_xcmglobs(Mod),
    Utbl = xa_uq_build_tbl(Funs, xa_cmod_utbl(Mod), Globs),
    Tops = xa_cmod_xcmtops(Mod),
    case (al_null(xa_uq_utbl_nonempty_p(Utbl)) andalso
        al_truthy(case al_truthy(xa_sb_has_p(" ?saw_uq_scan", Utbl)) of
            true -> al_null(xa_sb_has_p(" ?has_uniq_use", Utbl));
            false -> (al_null(xa_uq_scan_funs_uses_p(Names, Funs)) andalso al_null(xa_uq_scan_exprs_p(Tops)))
        end)) of
        true -> Mod;
        false ->
            Tt = xa_cmod_typtbl(Mod),
            Stypes = case (Tt =:= nil orelse Tt =:= []) of
                true -> nil;
                false -> al_car(al_cdr(Tt))
            end,
            _Ok1 = xa_uq_check_funs_par(Names, Funs, Utbl, Globs, Stypes, xa_cmod_sandbox_p(Mod)),
            _Ok2 = xa_uq_check_tops_loop(Tops, Funs, Utbl, Globs, Stypes, [nil], 1),
            Mod
    end.

%% Rest-map entry of a name: `(fixed-count . lambda-p)`, or `nil` when the name is not a variadic callee.
xa_rstl_get(Nm, Rmap) ->
    Hit = xa_sb_get(Nm, Rmap),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false -> al_cdr(Hit)
    end.

%% Fixed-parameter count of a rest-map entry, or `-1` for a plain or shadowed name.
xa_rstl_k(Ent) ->
    case (Ent =:= nil orelse Ent =:= []) of
        true -> -1;
        false -> al_car(Ent)
    end.

%% Shadows a binder name so a local binding of a variadic function name never packs its call sites.
xa_rstl_mask(Nm, Rmap) ->
    xa_sb_put(Nm, [-1], Rmap).

%% Shadows one binder spec (bare `x` or typed `(x T)`) in the rest map.
xa_rstl_mask_binder(B, Rmap) ->
    Nm = xa_chk_binder_name(B),
    case (Nm =:= nil orelse Nm =:= []) of
        true -> Rmap;
        false -> xa_rstl_mask(al_str(Nm), Rmap)
    end.

%% Shadows every binder of a `lambda`, `bind`, or `mv-let` parameter list.
xa_rstl_mask_binders(Bs, Rmap) ->
    case al_null((is_list(Bs) andalso Bs =/= [])) of
        true -> Rmap;
        false -> xa_rstl_mask_binders(al_cdr(Bs), xa_rstl_mask_binder(al_car(Bs), Rmap))
    end.

%% Drops the `&rest` marker from a parameter list, leaving the rest binder as the final fixed parameter.
xa_rstl_strip_loop(Ps, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_rest_marker_p(al_car(Ps))) of
            true -> xa_rstl_strip_loop(al_cdr(Ps), Acc);
            false -> xa_rstl_strip_loop(al_cdr(Ps), al_cons(al_car(Ps), Acc))
        end
    end.

%% Compiled parameter list of a variadic function or lambda: the `&rest` marker names no slot of its own.
xa_rstl_strip_params(Ps) ->
    case (xa_rest_marker_idx(Ps, 0) < 0) of
        true -> Ps;
        false -> xa_rstl_strip_loop(Ps, nil)
    end.

%% Fixed-parameter count a `(lambda ...)` literal declares before `&rest`, or `-1` when it is not variadic.
xa_rstl_lam_ridx(E) ->
    case ((is_list(E) andalso E =/= []) andalso
        al_truthy(xa_proper_list_p(E)) andalso
        is_atom(al_car(E)) andalso
        (string:lowercase(al_str(al_car(E))) =:= "lambda") andalso
        al_pairp(al_cdr(E)) andalso
        al_truthy(xa_proper_list_p(al_nth(1, E)))) of
        true -> xa_rest_marker_idx(al_nth(1, E), 0);
        false -> -1
    end.

%% Builds the rest list of one call site: `nil` for no extra arguments, else a shadow-proof `list` call.
xa_rstl_pack(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> al_cons('__xa_b_list', Xs)
    end.

%% Splits a call's argument list after the `k` fixed arguments, returning `(fixed . extra)`.
xa_rstl_split(Args, K, Acc) ->
    case ((K =< 0) orelse al_null((is_list(Args) andalso Args =/= []))) of
        true -> al_cons(lists:reverse(Acc), Args);
        false -> xa_rstl_split(al_cdr(Args), (K - 1), al_cons(al_car(Args), Acc))
    end.

%% Builds `(nth i tmp)` accessors for the fixed arguments an `apply` rest list still has to supply.
xa_rstl_nths(Tmp, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_rstl_nths(Tmp, (I + 1), N, al_cons(['__xa_b_nth', I, Tmp], Acc))
    end.

%% Builds `(cdr (cdr ... tmp))` dropping the `n` leading elements an `apply` rest list spends on fixed arguments.
xa_rstl_cdrs(E, N) ->
    case (N =< 0) of
        true -> E;
        false -> xa_rstl_cdrs(['__xa_b_cdr', E], (N - 1))
    end.

%% Rebuilds a variadic call from its final argument list: `("d" . hd)` is a direct call and
%% `("f" hd . callee)` a `funcall`/`apply` head whose callee expression is already rewritten.
xa_rstl_rebuild(Shape, Args) ->
    case (al_car(Shape) =:= "d") of
        true -> al_cons(al_cdr(Shape), Args);
        false -> [al_car(al_cdr(Shape)) | al_cons(al_cdr(al_cdr(Shape)), Args)]
    end.

%% True when a rewritten `apply` tail is syntactically a proper list, so the lowering can skip the runtime
%% check: the shadow-proof `__xa_b_list` the packer emits, a literal `nil`, a `list` call naming the builtin
%% (no local binder and no module function or global called `list`, see `xa-rstl-mask-user-builtins`), and
%% a quoted proper list are the only shapes proven here.
xa_rstl_tail_proper_p(E, Rmap) ->
    case (E =:= nil orelse E =:= []) of
        true -> true;
        false -> case al_null((is_list(E) andalso E =/= [])) of
            true -> nil;
            false -> case al_null(xa_proper_list_p(E)) of
                true -> nil;
                false -> case al_null(is_atom(al_car(E))) of
                    true -> nil;
                    false -> Hn = string:lowercase(al_str(al_car(E))),
                    case (Hn =:= "__xa_b_list") of
                        true -> true;
                        false -> case (Hn =:= "quote") of
                            true -> case al_pairp(al_cdr(E)) of true -> xa_proper_list_p(al_nth(1, E)); false -> nil end;
                            false -> case (Hn =:= "list") of
                                true -> al_null(xa_rstl_get("list", Rmap));
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Re-raises `apply`'s own diagnostic for a tail the guard has just proved is not a proper list. The packed
%% call shape has no runtime `apply` op left to raise it, so the runtime one is called on a tail that is
%% certain to fail, which words the error exactly as the evaluator does. `error` and `str` never run: they
%% only give this branch the diverging type the call's result type needs.
xa_rstl_apply_raise() ->
    ['__xa_b_error', ['__xa_b_str', ['__xa_b_apply', '__xa_b_list', '__xa_rest_apply_tail']]].

%% Wraps a lowered `apply` body in the proper-list guard, leaving a statically proven tail untouched.
xa_rstl_apply_guard(Body, Proper) ->
    case al_truthy(Proper) of
        true -> Body;
        false -> ['if', ['xa-std-proper-list-p', '__xa_rest_apply_tail'], Body, xa_rstl_apply_raise()]
    end.

%% Rewrites `(apply f a1 ... an L)` when every fixed argument is supplied syntactically: the surplus
%% leading arguments are appended in front of `L` to form the packed rest list.
xa_rstl_apply_wide(Shape, Lead, K, Tail) ->
    Sp = xa_rstl_split(Lead, K, nil),
    Extra = al_cdr(Sp),
    Rst = case (Extra =:= nil orelse Extra =:= []) of
        true -> Tail;
        false -> ['__xa_b_append', xa_rstl_pack(Extra), Tail]
    end,
    xa_rstl_rebuild(Shape, xa_append_fast(al_car(Sp), [Rst])).

%% Temporary name holding the i-th leading argument of a narrow `apply` rewrite.
xa_rstl_tmp_sym(I) ->
    al_sym(("__xa_rest_apply_a" ++ al_str(I))).

%% Binds each leading `apply` argument to its own temporary, in source order, so hoisting the rest list
%% out in front of them cannot reorder their side effects.
xa_rstl_apply_bnds(Lead, I, Acc) ->
    case al_null((is_list(Lead) andalso Lead =/= [])) of
        true -> lists:reverse(Acc);
        false -> xa_rstl_apply_bnds(al_cdr(Lead), (I + 1), al_cons([xa_rstl_tmp_sym(I), al_car(Lead)], Acc))
    end.

%% The temporaries standing in for the leading `apply` arguments, in order.
xa_rstl_apply_names(Lead, I, Acc) ->
    case al_null((is_list(Lead) andalso Lead =/= [])) of
        true -> lists:reverse(Acc);
        false -> xa_rstl_apply_names(al_cdr(Lead), (I + 1), al_cons(xa_rstl_tmp_sym(I), Acc))
    end.

%% Diagnostic for an `apply` whose rest list is too short to cover the callee's fixed parameters, worded
%% exactly as the evaluator and the runtime's own arity errors word it, trailing newline included, so an
%% `xa-try` sees the same message in every mode. A tail that is not a proper list never reaches here:
%% `xa-rstl-apply-guard` has already raised `apply`'s own diagnostic for it.
xa_rstl_apply_err(Shape, K, Nlead) ->
    [
        '__xa_b_error',
        [
            '__xa_b_cat',
            [
                '__xa_b_cat',
                ("Arity mismatch: " ++ (case (al_car(Shape) =:= "d") of
                    true -> al_str(al_cdr(Shape));
                    false -> "function"
                end ++ (" expects at least " ++ (al_str(K) ++ case (K =:= 1) of
                    true -> " argument, got ";
                    false -> " arguments, got "
                end)))),
                ['__xa_b_number-to-string', ['__xa_b_fx+', Nlead, ['__xa_b_len', '__xa_rest_apply_tail']]]
            ],
            "\n"
        ]
    ].

%% Rewrites `(apply f a1 ... an L)` when `L` still has to supply `need` fixed arguments: temporaries bind
%% the leading arguments and then `L`, the proper-list guard rejects a tail `apply` would reject, a second
%% guard rejects a list too short to cover the fixed parameters, and the remaining elements of `L` become
%% the missing fixed arguments plus the packed rest list.
xa_rstl_apply_narrow(Shape, Lead, Need, Tail, Proper) ->
    Nlead = xa_list_len(Lead),
    Bnds = xa_append_fast(xa_rstl_apply_bnds(Lead, 0, nil), [['__xa_rest_apply_tail', Tail]]),
    Call = xa_rstl_rebuild(
        Shape,
        xa_append_fast(
            xa_rstl_apply_names(Lead, 0, nil),
            xa_append_fast(
                xa_rstl_nths('__xa_rest_apply_tail', 0, Need, nil),
                [xa_rstl_cdrs('__xa_rest_apply_tail', Need)]
            )
        )
    ),
    Short = [
        'if',
        ['__xa_b_pairp', xa_rstl_cdrs('__xa_rest_apply_tail', (Need - 1))],
        Call,
        xa_rstl_apply_err(Shape, (Nlead + Need), Nlead)
    ],
    ['let*', Bnds, xa_rstl_apply_guard(Short, Proper)].

%% Rewrites one `apply` argument list `(a1 ... an L)` against a variadic callee with `k` fixed parameters.
%% A tail that is not statically a proper list is bound to a temporary and checked once before it is
%% sliced or forwarded: the packed call shape replaces the runtime `apply` op, so without that check a
%% non-list or dotted tail would silently land in the rest slot instead of raising.
xa_rstl_mk_apply(Shape, Args, K, Rmap) ->
    N = (xa_list_len(Args) - 1),
    Sp = xa_rstl_split(Args, N, nil),
    Lead = al_car(Sp),
    Tl = al_car(al_cdr(Sp)),
    Proper = xa_rstl_tail_proper_p(Tl, Rmap),
    case (N < K) of
        true -> xa_rstl_apply_narrow(Shape, Lead, (K - N), Tl, Proper);
        false -> case al_truthy(Proper) of
            true -> xa_rstl_apply_wide(Shape, Lead, K, Tl);
            false -> [
                'let*',
                xa_append_fast(xa_rstl_apply_bnds(Lead, 0, nil), [['__xa_rest_apply_tail', Tl]]),
                xa_rstl_apply_guard(
                    xa_rstl_apply_wide(Shape, xa_rstl_apply_names(Lead, 0, nil), K, '__xa_rest_apply_tail'),
                    nil
                )
            ]
        end
    end.

%% Packs a direct or `funcall` variadic call site from its rewritten argument list.
xa_rstl_mk_call(Shape, Args, K) ->
    Sp = xa_rstl_split(Args, K, nil),
    xa_rstl_rebuild(Shape, xa_append_fast(al_car(Sp), [xa_rstl_pack(al_cdr(Sp))])).

%% Raises the diagnostic for a `&rest` function or lambda value that leaves the statically packable call
%% positions. Its compiled signature is the packed `fixed + 1` one, so letting the reference escape would
%% call it against the un-packed source shape.
xa_rstl_escape_err() ->
    error(("Type error: a &rest function or lambda must be called directly, through funcall/apply, " ++ "or bound by let/let*; it cannot escape as a value")).

%% Rewrites a list of expressions, then hands the rebuilt list to the frame on top of the stack.
xa_rstl_list(Xs, Rmap, Kstk) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> xa_rstl_cont(nil, Kstk);
        false -> xa_rstl_expr(al_car(Xs), Rmap, al_cons([0, nil, al_cdr(Xs), Rmap], Kstk))
    end.

%% Rewrites the callee of a `funcall`/`apply`, where a `&rest` lambda name or literal is a legal operand.
xa_rstl_callee(E, Rmap, Kstk) ->
    case is_atom(E) of
        true -> xa_rstl_cont(E, Kstk);
        false -> case (xa_rstl_lam_ridx(E) >= 0) of
            true -> xa_rstl_lambda(E, Rmap, Kstk);
            false -> xa_rstl_expr(E, Rmap, Kstk)
        end
    end.

%% Rewrites a `(lambda params . body)` literal, dropping its `&rest` marker and masking its parameters.
%% The marker is validated here because stripping it runs before the typechecker sees the lambda. The
%% `-> RetType` and capability prefixes are spliced back untouched: a type expression is not an expression,
%% so walking it would pack or reject a type whose head happens to name a variadic function.
xa_rstl_lambda(E, Rmap, Kstk) ->
    Ps = al_nth(1, E),
    Ridx = xa_rest_marker_idx(Ps, 0),
    _Sh = case (Ridx < 0) of
        true -> true;
        false -> xa_chk_rest_tail(xa_nth_cdr_safe((Ridx + 1), Ps))
    end,
    _Ty = case (Ridx < 0) of
        true -> true;
        false -> xa_chk_rest_tail_type(xa_nth_cdr_safe((Ridx + 1), Ps))
    end,
    Sig = xa_split_defun_sig(al_cdr(al_cdr(E))),
    Pre0 = [al_car(E), xa_rstl_strip_params(Ps)],
    Pre1 = case al_truthy(al_car(Sig)) of
        true -> xa_append_fast(Pre0, ['->', al_nth(1, Sig)]);
        false -> Pre0
    end,
    Pre = case al_truthy(al_nth(2, Sig)) of
        true -> xa_append_fast(Pre1, [al_nth(3, Sig)]);
        false -> Pre1
    end,
    xa_rstl_list(al_nth(4, Sig), xa_rstl_mask_binders(Ps, Rmap), al_cons([1, Pre], Kstk)).

%% The `n`-th tail of a list, or `nil` when the list is shorter (used to reach a `&rest` tail).
xa_nth_cdr_safe(N, Xs) ->
    case (N =< 0) of
        true -> Xs;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_nth_cdr_safe((N - 1), al_cdr(Xs));
            false -> nil
        end
    end.

%% Rewrites `let`/`let*` bindings left to right, threading `&rest` lambda bindings into the body scope.
xa_rstl_let(Hd, Bnds, Body, RmapInit, RmapBody, Star, Kstk) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> xa_rstl_list(Body, RmapBody, al_cons([1, [Hd, nil]], Kstk));
        false ->
            B0 = al_car(Bnds),
            xa_rstl_init(
                al_nth(1, B0),
                RmapInit,
                al_cons([
                    2,
                    Hd,
                    nil,
                    al_cdr(Bnds),
                    Body,
                    RmapInit,
                    RmapBody,
                    Star,
                    al_car(B0),
                    xa_rstl_init_ridx(al_nth(1, B0))
                ], Kstk)
            )
    end.

%% Unwraps the `__xa_uniq` tag the macro rewriter puts around a typed `let`/`let*` initializer, returning
%% the initializer it wraps or `nil` when the expression is not such a wrapper.
xa_rstl_uniq_inner(E) ->
    case ((is_list(E) andalso E =/= []) andalso
        al_truthy(xa_proper_list_p(E)) andalso
        is_atom(al_car(E)) andalso
        (al_str(al_car(E)) =:= "__xa_uniq") andalso
        (xa_list_len(E) =:= 4)) of
        true -> al_nth(2, E);
        false -> nil
    end.

%% Fixed-parameter count a `let`/`let*` initializer declares, seen through the `__xa_uniq` tag a typed
%% binder adds, or `-1` when the initializer is not a `&rest` lambda.
xa_rstl_init_ridx(E) ->
    K = xa_rstl_lam_ridx(E),
    case (K >= 0) of
        true -> K;
        false -> xa_rstl_lam_ridx(xa_rstl_uniq_inner(E))
    end.

%% Rewrites a `let` binding initializer, where a `&rest` lambda literal is a legal right-hand side, both
%% bare and inside the `__xa_uniq` tag a typed binder wraps it in.
xa_rstl_init(E, Rmap, Kstk) ->
    Inner = xa_rstl_uniq_inner(E),
    case (xa_rstl_lam_ridx(E) >= 0) of
        true -> xa_rstl_lambda(E, Rmap, Kstk);
        false -> case (xa_rstl_lam_ridx(Inner) >= 0) of
            true -> xa_rstl_lambda(Inner, Rmap, al_cons([9, [al_car(E), al_nth(1, E)], [al_nth(3, E)]], Kstk));
            false -> xa_rstl_expr(E, Rmap, Kstk)
        end
    end.

%% Binds one `let`/`let*` variable in the body scope: a `&rest` lambda initializer records its fixed
%% count so its call sites pack, every other initializer only shadows the name.
xa_rstl_bind_var(Bvar, K, Rmap) ->
    Nm = xa_chk_binder_name(Bvar),
    case (Nm =:= nil orelse Nm =:= []) of
        true -> Rmap;
        false -> case (K >= 0) of
            true -> xa_sb_put(al_str(Nm), al_cons(K, true), Rmap);
            false -> xa_rstl_mask(al_str(Nm), Rmap)
        end
    end.

%% Rewrites `case` clause bodies, keeping each clause's datum head intact.
xa_rstl_case_cls(Pfx, Done, Todo, Rmap, Kstk) ->
    case al_null((is_list(Todo) andalso Todo =/= [])) of
        true -> xa_rstl_cont(xa_append_fast(Pfx, lists:reverse(Done)), Kstk);
        false ->
            Cl = al_car(Todo),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> xa_rstl_case_cls(Pfx, al_cons(Cl, Done), al_cdr(Todo), Rmap, Kstk);
                false -> xa_rstl_list(al_cdr(Cl), Rmap, al_cons([5, Pfx, Done, al_cdr(Todo), Rmap, al_car(Cl)], Kstk))
            end
    end.

%% Rewrites `cond` clauses, where the test and every body form is an ordinary expression.
xa_rstl_cond_cls(Pfx, Done, Todo, Rmap, Kstk) ->
    case al_null((is_list(Todo) andalso Todo =/= [])) of
        true -> xa_rstl_cont(xa_append_fast(Pfx, lists:reverse(Done)), Kstk);
        false ->
            Cl = al_car(Todo),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> xa_rstl_cond_cls(Pfx, al_cons(Cl, Done), al_cdr(Todo), Rmap, Kstk);
                false -> xa_rstl_list(Cl, Rmap, al_cons([7, Pfx, Done, al_cdr(Todo), Rmap], Kstk))
            end
    end.

%% Fixed-parameter count of a `funcall`/`apply` callee expression, or `-1` when it is not variadic.
xa_rstl_callee_k(E, Rmap) ->
    case is_atom(E) of
        true -> xa_rstl_k(xa_rstl_get(al_str(E), Rmap));
        false -> case (is_list(E) andalso E =/= []) of
            true -> xa_rstl_lam_ridx(E);
            false -> -1
        end
    end.

%% Call shape a rewritten variadic callee rebuilds into: a direct call for a module function named by a
%% symbol, otherwise a shadow-proof `funcall` on the closure value.
xa_rstl_callee_shape(Orig, Rewritten, Rmap) ->
    Ent = case is_atom(Orig) of
        true -> xa_rstl_get(al_str(Orig), Rmap);
        false -> nil
    end,
    case (is_atom(Orig) andalso (not (Ent =:= nil orelse Ent =:= [])) andalso al_null(al_cdr(Ent))) of
        true -> al_cons("d", Orig);
        false -> ["f" | al_cons('__xa_b_funcall', Rewritten)]
    end.

%% Rejects a `&rest` function used as a `->>` pipeline step, where the threaded value would silently
%% become one more fixed argument instead of a packed rest element.
xa_rstl_thread_chk(Steps, Rmap) ->
    case al_null((is_list(Steps) andalso Steps =/= [])) of
        true -> true;
        false ->
            S = al_car(Steps),
            Nm = case is_atom(S) of
                true -> al_str(S);
                false -> case ((is_list(S) andalso S =/= []) andalso is_atom(al_car(S))) of
                    true -> al_str(al_car(S));
                    false -> nil
                end
            end,
            case ((not (Nm =:= nil orelse Nm =:= [])) andalso (xa_rstl_k(xa_rstl_get(Nm, Rmap)) >= 0)) of
                true -> error(("Type error: &rest function " ++ (Nm ++ " cannot be a ->> pipeline step")));
                false -> xa_rstl_thread_chk(al_cdr(Steps), Rmap)
            end
    end.

%% Rewrites one expression, packing every statically known variadic call site it contains. A `&rest`
%% lambda literal in head position is an immediate application, so it packs like a `funcall` instead of
%% being walked as an escaping operand.
xa_rstl_expr(E, Rmap, Kstk) ->
    case is_atom(E) of
        true -> case (xa_rstl_k(xa_rstl_get(al_str(E), Rmap)) >= 0) of
            true -> xa_rstl_escape_err();
            false -> xa_rstl_cont(E, Kstk)
        end;
        false -> case al_null((is_list(E) andalso E =/= [])) of
            true -> xa_rstl_cont(E, Kstk);
            false -> case al_null(xa_proper_list_p(E)) of
                true -> xa_rstl_cont(E, Kstk);
                false -> case (xa_rstl_lam_ridx(al_car(E)) >= 0) of
                    true -> xa_rstl_callee(
                        al_car(E),
                        Rmap,
                        al_cons([8, al_cdr(E), Rmap, xa_rstl_lam_ridx(al_car(E)), nil, al_car(E)], Kstk)
                    );
                    false -> case al_null(is_atom(al_car(E))) of
                        true -> xa_rstl_list(E, Rmap, Kstk);
                        false -> xa_rstl_form(al_car(E), al_str(al_car(E)), al_cdr(E), Rmap, Kstk)
                    end
                end
            end
        end
    end.

%% True when a name is bound by an enclosing binder or masked as a module definition, so a head spelled
%% `funcall` or `apply` names that value instead of the builtin.
xa_rstl_shadowed_p(Nm, Rmap) ->
    (not al_null(xa_sb_get(Nm, Rmap))).

%% Dispatches one compound form: `quote` and `#(...)` literals are data and stay untouched, binding forms
%% rescope the rest map, an unshadowed `funcall`/`apply` resolves its callee first, and every other head
%% falls through to a plain argument rewrite. A shadowed `funcall`/`apply` (a local binder, or a module
%% function masked by `xa-rstl-mask-user-builtins`) names that value, not the builtin: the call is an
%% ordinary call whose operands are all ordinary arguments, so a `&rest` name among them escapes exactly
%% as it would into any other function.
xa_rstl_form(Hd, Hn, Args, Rmap, Kstk) ->
    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
        true -> xa_rstl_cont(al_cons(Hd, Args), Kstk);
        false -> case (Hn =:= "lambda") of
            true -> case (xa_rest_marker_idx(
                case (is_list(Args) andalso Args =/= []) of
                    true -> al_car(Args);
                    false -> nil
                end,
                0
            ) >= 0) of
                true -> xa_rstl_escape_err();
                false -> xa_rstl_lambda(al_cons(Hd, Args), Rmap, Kstk)
            end;
            false -> case (((Hn =:= "let") orelse (Hn =:= "let*")) andalso (is_list(Args) andalso Args =/= [])) of
                true -> xa_rstl_let(Hd, al_car(Args), al_cdr(Args), Rmap, Rmap, (Hn =:= "let*"), Kstk);
                false -> case (((Hn =:= "bind") orelse (Hn =:= "mv-let")) andalso
                    (is_list(Args) andalso Args =/= []) andalso
                    al_pairp(al_cdr(Args))) of
                    true -> xa_rstl_expr(
                        al_nth(1, Args),
                        Rmap,
                        al_cons([6, Hd, al_car(Args), al_cdr(al_cdr(Args)), Rmap], Kstk)
                    );
                    false -> case ((Hn =:= "case") andalso (is_list(Args) andalso Args =/= [])) of
                        true -> xa_rstl_expr(al_car(Args), Rmap, al_cons([4, Hd, al_cdr(Args), Rmap], Kstk));
                        false -> case (Hn =:= "cond") of
                            true -> xa_rstl_cond_cls([Hd], nil, Args, Rmap, Kstk);
                            false -> case (Hn =:= "->>") of
                                true -> _Ok = xa_rstl_thread_chk(
                                    case (is_list(Args) andalso Args =/= []) of
                                        true -> al_cdr(Args);
                                        false -> nil
                                    end,
                                    Rmap
                                ),
                                xa_rstl_list(Args, Rmap, al_cons([1, [Hd]], Kstk));
                                false -> case (((Hn =:= "funcall") orelse (Hn =:= "apply")) andalso
                                    (is_list(Args) andalso Args =/= []) andalso
                                    al_null(xa_rstl_shadowed_p(Hn, Rmap)) andalso
                                    (xa_rstl_callee_k(al_car(Args), Rmap) >= 0) andalso
                                    ((Hn =:= "funcall") orelse al_pairp(al_cdr(Args)))) of
                                    true -> xa_rstl_callee(
                                        al_car(Args),
                                        Rmap,
                                        al_cons([8, al_cdr(Args), Rmap, xa_rstl_callee_k(al_car(Args), Rmap), (Hn =:= "apply"), al_car(Args)], Kstk)
                                    );
                                    false -> K = xa_rstl_k(xa_rstl_get(Hn, Rmap)),
                                    case (K < 0) of
                                        true -> xa_rstl_list(Args, Rmap, al_cons([1, [Hd]], Kstk));
                                        false -> xa_rstl_list(Args, Rmap, al_cons([3, al_cons("d", Hd), K, nil, Rmap], Kstk))
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Continuation handler rebuilding each rewritten form and packing the variadic call sites.
xa_rstl_cont(Val, Kstk) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Kind = al_car(Fr),
            case (Kind =:= 0) of
                true -> Ndone = al_cons(Val, al_nth(1, Fr)),
                Todo = al_nth(2, Fr),
                case al_null((is_list(Todo) andalso Todo =/= [])) of
                    true -> xa_rstl_cont(lists:reverse(Ndone), Rem);
                    false -> xa_rstl_expr(al_car(Todo), al_nth(3, Fr), al_cons([0, Ndone, al_cdr(Todo), al_nth(3, Fr)], Rem))
                end;
                false -> case (Kind =:= 1) of
                    true -> xa_rstl_cont(xa_append_fast(al_nth(1, Fr), Val), Rem);
                    false -> case (Kind =:= 2) of
                        true -> Hd = al_nth(1, Fr),
                        Bvar = al_nth(8, Fr),
                        Ndone_1 = al_cons([Bvar, Val], al_nth(2, Fr)),
                        Btodo = al_nth(3, Fr),
                        Body = al_nth(4, Fr),
                        Star = al_nth(7, Fr),
                        NbodyMap = xa_rstl_bind_var(Bvar, al_nth(9, Fr), al_nth(6, Fr)),
                        NinitMap = case al_truthy(Star) of
                            true -> NbodyMap;
                            false -> al_nth(5, Fr)
                        end,
                        case al_null((is_list(Btodo) andalso Btodo =/= [])) of
                            true -> xa_rstl_list(Body, NbodyMap, al_cons([1, [Hd, lists:reverse(Ndone_1)]], Rem));
                            false ->
                                xa_rstl_init(
                                    al_nth(1, al_car(Btodo)),
                                    NinitMap,
                                    al_cons([
                                        2,
                                        Hd,
                                        Ndone_1,
                                        al_cdr(Btodo),
                                        Body,
                                        NinitMap,
                                        NbodyMap,
                                        Star,
                                        al_car(al_car(Btodo)),
                                        xa_rstl_init_ridx(al_nth(1, al_car(Btodo)))
                                    ], Rem)
                                )
                        end;
                        false -> case (Kind =:= 3) of
                            true -> xa_rstl_cont(
                                case al_null(al_nth(3, Fr)) of
                                    true -> xa_rstl_mk_call(al_nth(1, Fr), Val, al_nth(2, Fr));
                                    false -> xa_rstl_mk_apply(al_nth(1, Fr), Val, al_nth(2, Fr), al_nth(4, Fr))
                                end,
                                Rem
                            );
                            false -> case (Kind =:= 4) of
                                true -> xa_rstl_case_cls([al_nth(1, Fr), Val], nil, al_nth(2, Fr), al_nth(3, Fr), Rem);
                                false -> case (Kind =:= 5) of
                                    true -> xa_rstl_case_cls(
                                        al_nth(1, Fr),
                                        al_cons(al_cons(al_nth(5, Fr), Val), al_nth(2, Fr)),
                                        al_nth(3, Fr),
                                        al_nth(4, Fr),
                                        Rem
                                    );
                                    false -> case (Kind =:= 6) of
                                        true -> xa_rstl_list(
                                            al_nth(3, Fr),
                                            xa_rstl_mask_binders(al_nth(2, Fr), al_nth(4, Fr)),
                                            al_cons([1, [al_nth(1, Fr), al_nth(2, Fr), Val]], Rem)
                                        );
                                        false -> case (Kind =:= 7) of
                                            true -> xa_rstl_cond_cls(al_nth(1, Fr), al_cons(Val, al_nth(2, Fr)), al_nth(3, Fr), al_nth(4, Fr), Rem);
                                            false -> case (Kind =:= 8) of
                                                true -> xa_rstl_list(
                                                    al_nth(1, Fr),
                                                    al_nth(2, Fr),
                                                    al_cons([
                                                        3,
                                                        xa_rstl_callee_shape(al_nth(5, Fr), Val, al_nth(2, Fr)),
                                                        al_nth(3, Fr),
                                                        al_nth(4, Fr),
                                                        al_nth(2, Fr)
                                                    ], Rem)
                                                );
                                                false -> xa_rstl_cont(xa_append_fast(al_nth(1, Fr), al_cons(Val, al_nth(2, Fr))), Rem)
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

%% Rewrites one top-level expression or function body form list.
xa_rstl_body(Body, Rmap) ->
    xa_rstl_list(Body, Rmap, nil).

%% Collects variadic functions as rest-map entries keyed by function name, reading the fixed-parameter
%% counts `xa-scan-record-rest` (own definitions) and `xa-xif-apply-sig-if` (imported sibling signatures)
%% stored under `" ?rest:<name>"`. A name already in `acc` that carries no entry is masked, so a local
%% non-variadic definition shadows a same-named imported variadic one instead of packing its call sites.
xa_rstl_collect(Names, St0, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Names),
            Rhit = xa_sb_get((" ?rest:" ++ Fn), St0),
            xa_rstl_collect(
                al_cdr(Names),
                St0,
                case (not (Rhit =:= nil orelse Rhit =:= [])) of
                    true -> xa_sb_put(Fn, [al_cdr(Rhit)], Acc);
                    false -> case al_null(xa_rstl_get(Fn, Acc)) of
                        true -> Acc;
                        false -> xa_rstl_mask(Fn, Acc)
                    end
                end
            )
    end.

%% Cheap structural pre-check for a `&rest` marker anywhere in code, so a module with no variadic function
%% and no `&rest` lambda skips the rewrite entirely. `quote` and `#(...)` data are skipped: a datum is never a
%% parameter list, and `quote` / `__xa_vec_lit` are rejected as binder names, so no parameter list starts
%% with them. A `quasiquote` template is not data (its unquoted operands are code), so `xa-rstl-has-rest-qq`
%% searches it whole. Atoms are tested in place by the spine walker below (the inline `eq` is
%% `xa-rest-marker-p`), so the scan allocates one stack cell per nested list rather than two per cons.
xa_rstl_has_rest_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> case (E =:= '&rest') of
                    true -> true;
                    false -> xa_rstl_has_rest_loop(al_cdr(Stk))
                end;
                false -> case al_truthy(xa_rstl_datum_form_p(E)) of
                    true -> xa_rstl_has_rest_loop(al_cdr(Stk));
                    false -> case (al_car(E) =:= quasiquote) of
                        true -> xa_rstl_has_rest_qq(al_cdr(E), nil, al_cdr(Stk));
                        false -> case ((al_car(E) =:= 'case') andalso al_pairp(al_cdr(E))) of
                            true -> xa_rstl_has_rest_case(al_cdr(al_cdr(E)), al_cons(al_car(al_cdr(E)), al_cdr(Stk)));
                            false -> xa_rstl_has_rest_spine(E, al_cdr(Stk))
                        end
                    end
                end
            end
    end.

%% Searches an unexpanded `quasiquote` template for `xa-rstl-has-rest-loop`, then resumes its stack `stk`.
%% The pre-check of `xa-air-rest-apply-plp-p` runs before quasiquote expansion, and a `,`/`,@` operand is code
%% even inside a `quote` or `#(...)` sub-template (`` `#(,x) `` and `` `(quote ,x) `` both evaluate `x`), so
%% nothing in the template is skipped as a datum: every atom is tested, and nested lists and raw vectors wait on
%% the template's own worklist `qs`. A `&rest` symbol that is only template data is a harmless false positive.
xa_rstl_has_rest_qq(E, Qs, Stk) ->
    case (is_list(E) andalso E =/= []) of
        true -> A = al_car(E),
        case ((is_list(A) andalso A =/= []) orelse (is_tuple(A) andalso element(1, A) =:= al_vec)) of
            true -> xa_rstl_has_rest_qq(al_cdr(E), al_cons(A, Qs), Stk);
            false -> case (A =:= '&rest') of
                true -> true;
                false -> xa_rstl_has_rest_qq(al_cdr(E), Qs, Stk)
            end
        end;
        false -> case (is_tuple(E) andalso element(1, E) =:= al_vec) of
            true -> xa_rstl_has_rest_qq(xa_qq_vec_to_list(E, (al_len(E) - 1), nil), Qs, Stk);
            false -> case (E =:= '&rest') of
                true -> true;
                false -> case (is_list(Qs) andalso Qs =/= []) of
                    true -> xa_rstl_has_rest_qq(al_car(Qs), al_cdr(Qs), Stk);
                    false -> xa_rstl_has_rest_loop(Stk)
                end
            end
        end
    end.

%% Walks the clauses of a `case` form for `xa-rstl-has-rest-loop`, mirroring `xa-rstl-case-cls`: a clause head
%% is a datum, possibly the symbol `quote` (a clause written `'(...)` matches the symbol `quote`), so only that
%% head is skipped and every body form is pushed as code instead of the clause being skipped as a quoted list.
xa_rstl_has_rest_case(Cls, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> case (Cls =:= '&rest') of
            true -> true;
            false -> xa_rstl_has_rest_loop(Stk)
        end;
        false -> case al_pairp(al_car(Cls)) of
            true -> xa_rstl_has_rest_case(al_cdr(Cls), xa_rstl_push_forms(al_cdr(al_car(Cls)), Stk));
            false -> case (al_car(Cls) =:= '&rest') of
                true -> true;
                false -> xa_rstl_has_rest_case(al_cdr(Cls), Stk)
            end
        end
    end.

%% Pushes every form of a body list (and a dotted tail atom) onto the `xa-rstl-has-rest-loop` stack.
xa_rstl_push_forms(Xs, Stk) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xa_rstl_push_forms(al_cdr(Xs), al_cons(al_car(Xs), Stk));
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> Stk;
            false -> al_cons(Xs, Stk)
        end
    end.

%% Walks one list spine for `xa-rstl-has-rest-loop`: an atom element or dotted tail is tested on the spot and
%% every nested list is pushed for the outer loop.
xa_rstl_has_rest_spine(E, Stk) ->
    case (is_list(E) andalso E =/= []) of
        true -> A = al_car(E),
        case (is_list(A) andalso A =/= []) of
            true -> xa_rstl_has_rest_spine(al_cdr(E), al_cons(A, Stk));
            false -> case (A =:= '&rest') of
                true -> true;
                false -> xa_rstl_has_rest_spine(al_cdr(E), Stk)
            end
        end;
        false -> case (E =:= '&rest') of
            true -> true;
            false -> xa_rstl_has_rest_loop(Stk)
        end
    end.

%% True for a `(quote ...)` or `(__xa_vec_lit ...)` literal, whose contents are data rather than code.
xa_rstl_datum_form_p(E) ->
    H = al_car(E),
    ((H =:= quote) orelse (H =:= '__xa_vec_lit')).

%% True when any function body or top-level form still contains a `&rest` lambda.
xa_rstl_any_lam_rest_p(Names, Funs, Tops) ->
    case al_truthy(xa_rstl_has_rest_loop(Tops)) of
        true -> true;
        false -> case (Names =:= nil orelse Names =:= []) of
            true -> nil;
            false -> Frec = xa_sb_get_val(al_car(Names), Funs),
            case ((not (Frec =:= nil orelse Frec =:= [])) andalso
                al_truthy(xa_rstl_has_rest_loop(al_nth(3, Frec)))) of
                true -> true;
                false -> xa_rstl_any_lam_rest_p(al_cdr(Names), Funs, Tops)
            end
        end
    end.

%% Lowers one function record: compiled parameters lose the `&rest` marker, the recorded arity becomes
%% `fixed + 1`, and the body's variadic call sites pack their extra arguments.
xa_rstl_fn_loop(Names, Funs, Rmap) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Funs;
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            case (Frec =:= nil orelse Frec =:= []) of
                true -> xa_rstl_fn_loop(al_cdr(Names), Funs, Rmap);
                false ->
                    Ps = xa_rstl_strip_params(al_nth(2, Frec)),
                    Nbody = xa_rstl_body(al_nth(3, Frec), xa_rstl_mask_binders(al_nth(2, Frec), Rmap)),
                    Nrec = [al_nth(0, Frec), xa_list_len(Ps), Ps, Nbody],
                    xa_rstl_fn_loop(al_cdr(Names), xa_sb_put(Fn, Nrec, Funs), Rmap)
            end
    end.

%% Masks one builtin name the module redefines as a function or global (a variadic user definition keeps its
%% own rest-map entry).
xa_rstl_mask_user_name(Nm, Funs, Globs, Rmap) ->
    case ((al_truthy(xa_sb_has_p(Nm, Funs)) orelse al_truthy(xa_sb_has_p(Nm, Globs))) andalso
        al_null(xa_rstl_get(Nm, Rmap))) of
        true -> xa_rstl_mask(Nm, Rmap);
        false -> Rmap
    end.

%% Rest map the rewrite runs with: a module function or global named `list`, `apply` or `funcall` shadows
%% the builtin, so the name is masked. `xa-rstl-tail-proper-p` then stops taking a `(list ...)` tail of
%% `apply` as a proven proper list, and a call through a user `apply`/`funcall` is an ordinary call.
xa_rstl_mask_user_builtins(Funs, Globs, Rmap) ->
    xa_rstl_mask_user_name(
        "funcall",
        Funs,
        Globs,
        xa_rstl_mask_user_name("apply", Funs, Globs, xa_rstl_mask_user_name("list", Funs, Globs, Rmap))
    ).

%% Lowers every `&rest` function, lambda and call site of a scanned module to fixed arity, leaving the
%% module unchanged when it declares no variadic function, imports none, and contains no `&rest` lambda.
%% Imported variadic siblings (` ?rest_ext`, filled from their XIF1 stubs) are collected first so a
%% cross-unit call packs exactly like a same-file one; the module's own definitions override them. The
%% pass runs once per module: `" ?rest_lowered"` records that its variadic call sites are packed, so the
%% safety-net call in `xa-air-l-scan-cmod` never packs a second rest list around the first, and the soft
%% `" ?rest_none"` (which `xa-typ-st-has-only-ho-p` ignores, so no typing decision changes) records that the
%% scan found nothing, so that call does not rescan the module either.
xa_rstl_lower_cmod(Cmod) ->
    Tt = xa_cmod_typtbl(Cmod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St0 = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    case (al_truthy(xa_sb_has_p(" ?rest_lowered", St0)) orelse
        al_truthy(xa_sb_has_p(" ?rest_none", St0))) of
        true -> Cmod;
        false ->
            Names = xa_cmod_xcmfunord(Cmod),
            Funs = xa_cmod_xcmfuns(Cmod),
            Tops = xa_cmod_xcmtops(Cmod),
            Rmap = case al_truthy(xa_rest_any_p(St0)) of
                true -> xa_rstl_collect(Names, St0, xa_rstl_collect(xa_sb_get_val(" ?rest_ext", St0), St0, nil));
                false -> nil
            end,
            case ((not (Rmap =:= nil orelse Rmap =:= [])) orelse
                al_truthy(xa_rstl_any_lam_rest_p(Names, Funs, Tops))) of
                true -> Rmap1 = xa_rstl_mask_user_builtins(Funs, xa_cmod_xcmglobs(Cmod), Rmap),
                xa_cmod_upd(
                    xa_cmod_set_typtbl(Cmod, [Ft, xa_sb_put(" ?rest_lowered", true, St0)]),
                    ':funs',
                    xa_rstl_fn_loop(Names, Funs, Rmap1),
                    ':tops',
                    xa_rstl_body(Tops, Rmap1)
                );
                false -> case (St0 =:= nil orelse St0 =:= []) of
                    true -> Cmod;
                    false -> xa_cmod_set_typtbl(Cmod, [Ft, xa_sb_put(" ?rest_none", true, St0)])
                end
            end
    end.

%% Splits a `(trait ...)` form's arguments for `xa-check-internal-loop`: validates the header, `:super` clauses
%% and body-less method headers with `xa-chk-decl-loop`, while pushing default `(def ...)` / `(defun ...)`
%% members onto `rem` as top-level forms so quoted literals (`'ok`) and expressions in their bodies are checked
%% as code rather than rejected as declaration binders.
xa_chk_trait_args(Args, Rem) ->
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> Rem;
        false ->
            It = al_car(Args),
            case ((is_list(It) andalso It =/= []) andalso
                is_atom(al_car(It)) andalso
                al_truthy(begin
                    H = string:lowercase(al_str(al_car(It))),
                    ((H =:= "def") orelse (H =:= "defun"))
                end)) of
                true -> xa_chk_trait_args(al_cdr(Args), al_cons(al_cons(It, true), Rem));
                false ->
                    _Dok = xa_chk_decl_loop([It]),
                    xa_chk_trait_args(al_cdr(Args), Rem)
            end
    end.

%% Counts the `!`-prefixed effect parameters of one declaration's type-parameter list.
xa_gtyp_ev_neff(Tps, N) ->
    case al_null((is_list(Tps) andalso Tps =/= [])) of
        true -> N;
        false ->
            xa_gtyp_ev_neff(
                al_cdr(Tps),
                case (is_list(al_car(Tps)) andalso (al_len(al_car(Tps)) > 1) andalso (al_at(al_car(Tps), 0) =:= 33)) of
                    true -> (N + 1);
                    false -> N
                end
            )
    end.

%% Total effect parameters across every variance declaration: each changing fixpoint pass demotes at least one of
%% them, so this count plus one bounds `xa-gtyp-ev-fix` without ever truncating a converging iteration.
xa_gtyp_ev_nparams(Decls, N) ->
    case (Decls =:= nil orelse Decls =:= []) of
        true -> N;
        false -> xa_gtyp_ev_nparams(al_cdr(Decls), xa_gtyp_ev_neff(al_nth(1, al_car(Decls)), N))
    end.

%% Folds one normalized operand base into the exactness class of an arithmetic or comparison call: `exact` while
%% every known operand is `i64`/`int`, `f64` while every one is `f64`, nil while none is known, and `bad` on a
%% `num` operand or an exact-with-float mix, both of which the runtime, `alien-verify` and Lean 4 reject.
xa_num_exact_join(Acc, T0) ->
    case (Acc =:= bad) of
        true -> bad;
        false -> case (T0 =:= "num") of
            true -> bad;
            false -> case ((T0 =:= "i64") orelse (T0 =:= "int")) of
                true -> case ((Acc =:= nil orelse Acc =:= []) orelse (Acc =:= exact)) of
                    true -> exact;
                    false -> bad
                end;
                false -> case (T0 =:= "f64") of
                    true -> case ((Acc =:= nil orelse Acc =:= []) orelse (Acc =:= f64)) of
                        true -> f64;
                        false -> bad
                    end;
                    false -> Acc
                end
            end
        end
    end.

%% The one diagnostic both passes raise when an arithmetic or comparison call mixes exactness.
xa_num_exact_err(Fname, Hn) ->
    error(("Type error in " ++ (Fname ++ (": operands of " ++ (Hn ++ " must be all exact integers or all f64"))))).

%% Exactness class of a generic-pass builtin call's already-inferred argument types.
xa_gtyp_num_fold(Args, Subst, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Acc;
        false -> xa_gtyp_num_fold(al_cdr(Args), Subst, xa_num_exact_join(Acc, xa_gtyp_deref(al_car(Args), Subst)))
    end.

%% Argument gate of the generic arithmetic and comparison builtins: the exactness rule, then the known-non-numeric
%% check (`=` keeps its gradual argument contract and is held only to exactness).
xa_gtyp_chk_num_ops(Hn, Args, State, Dyn) ->
    _X = case (xa_gtyp_num_fold(Args, al_car(Dyn), nil) =:= bad) of
        true -> xa_num_exact_err(al_at(State, 0), Hn);
        false -> true
    end,
    case (Hn =:= "=") of
        true -> Dyn;
        false -> xa_gtyp_chk_num_args(Hn, Args, State, Dyn)
    end.

%% Exactness class of a Pass A builtin call's operands, read through the generic checker's base normalization.
xa_typ_num_fold(Args, Env, State, Acc) ->
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> Acc;
        false ->
            xa_typ_num_fold(
                al_cdr(Args),
                Env,
                State,
                xa_num_exact_join(Acc, xa_gtyp_norm_base(xa_typ_infer_val(al_car(Args), Env, State)))
            )
    end.

%% Expected argument type at position `idx` of a builtin call, gated by the all-operand exactness rule of the
%% arithmetic and comparison builtins: at position 0 a `num` operand or an exact-with-float mix is rejected
%% before any single position is checked, because the runtime traps on both.
xa_typ_bi_argk(Hn, Argc, Args, Idx, Env, State) ->
    _X = case ((Idx =:= 0) andalso
        al_truthy(xa_str_in(Hn, "+", "-", "*", "/", "<", "<=", ">", ">=", "=")) andalso
        (xa_typ_num_fold(Args, Env, State, nil) =:= bad)) of
        true -> xa_num_exact_err(al_car(State), Hn);
        false -> true
    end,
    xa_typ_builtin_arg_type(Hn, Argc, Idx).

%% Lowercase names of a symbol list, dropping every element that is not a symbol.
xa_tr_lows(Xs, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_tr_lows(
                al_cdr(Xs),
                case is_atom(al_car(Xs)) of
                    true -> al_cons(string:lowercase(al_str(al_car(Xs))), Acc);
                    false -> Acc
                end
            )
    end.

%% Constraint slot of a blanket-impl coherence record: one `("<tparam>" "<trait>" ...)` entry per constrained type
%% parameter, the shape `xal-xif-impl-constraints-p` validates (an unconstrained parameter contributes none).
xa_tr_bimpl_cons(Xs, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            E = case (al_pairp(al_car(Xs)) andalso al_truthy(xa_proper_list_p(al_car(Xs)))) of
                true -> xa_tr_lows(al_car(Xs), nil);
                false -> nil
            end,
            xa_tr_bimpl_cons(
                al_cdr(Xs),
                case (xa_list_len(E) >= 2) of
                    true -> al_cons(E, Acc);
                    false -> Acc
                end
            )
    end.

%% Validates the optional constraint slot of a seeded `__xa_impl_meta` record, mirroring
%% `xal-xif-impl-constraints-p` in `tools/xa_xao_linker.aln` so both ends accept the same records.
xa_tr_valid_impl_cons_p(Cs) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> true;
        false -> case al_null((is_list(Cs) andalso Cs =/= [])) of
            true -> nil;
            false -> case (al_pairp(al_car(Cs)) andalso
                al_truthy(xa_proper_list_p(al_car(Cs))) andalso
                (xa_list_len(al_car(Cs)) >= 2) andalso
                al_truthy(xa_tr_valid_supers_p(al_car(Cs)))) of
                true -> xa_tr_valid_impl_cons_p(al_cdr(Cs));
                false -> nil
            end
        end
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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

