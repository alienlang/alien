% [Alien pure view (erlang) | 541 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_tr_depth_cap/0, xa_tr_mangle_ok_p/1, xa_tr_hex_digit/1, xa_tr_zenc_loop/4, xa_tr_zenc/1, xa_tr_hex_val/1, xa_tr_zdec_loop/4, xa_tr_helper_trait/1, xa_tr_base_name/1, xa_tr_name_mod/1, xa_tr_qual_name_ok_p/1, xa_tr_impl_name_c/3, xa_tr_impl_name/3, xa_tr_bimpl_name/3, xa_tr_bimpl_name_p/1, xa_tr_spec_sfx/2, xa_tr_spec_name/2, xa_tr_chk_name/1, xa_tr_prim_type_p/1, xa_tr_struct_ref_p/1, xa_tr_tyname/1, xa_tr_ty_show/1, xa_tr_ty_key/1, xa_tr_unstruct/2, xa_tr_unstruct_list/3, xa_tr_ty_ident/1, xa_tr_ty_comp/1, xa_tr_ty_comp_args/2, xa_tr_ty_comp_join/2, xa_tr_ctor_arity/1, xa_tr_ctor_arity_err/4, xa_tr_chk_ctor/5, xa_tr_alias_env/2, xa_tr_exp_seeded/2, xa_tr_exp_ty/3, xa_tr_exp_params/4, xa_tr_exp_recs/4, xa_tr_hdr_tvs/2, xa_tr_has_bang_loop/1, xa_tr_has_bang_p/1, xa_tr_subst_tp/3, xa_tr_subst_tp1/3, xa_tr_subst_env/2, xa_tr_subst_one/2, xa_tr_norm_effs_loop/2, xa_tr_norm_effs/2, xa_tr_eff_member_p/2, xa_tr_eff_subset_p/2, xa_tr_eff_same_p/2, xa_tr_parse_param/3, xa_tr_params_bind_result_p/1, xa_tr_parse_params/5, xa_tr_disp_idx/3, xa_tr_builtin_name_p/1, xa_tr_cap_spec_p/1, xa_tr_chk_contracts/3, xa_tr_parse_method/3, xa_tr_dmethod_p/1, xa_tr_split_ctrs/2, xa_tr_parse_dmethod/3, xa_tr_trait_def_head_p/1, xa_tr_chk_trait_entry/2, xa_tr_parse_methods/6, xa_tr_add_methods/3, xa_tr_chk_method_mods/3, xa_tr_super_cap/0, xa_tr_super_kw_p/1, xa_tr_split_super/2, xa_tr_super_name/5, xa_tr_super_names/6, xa_tr_supers_of/2, xa_tr_super_close/5, xa_tr_all_supers/2, xa_tr_trait_disp/2, xa_tr_add_trait/2, xa_tr_add_fields/4, xa_tr_add_variants/4, xa_tr_hdr_disp/1, xa_tr_collect_types/2, xa_tr_collect_traits/2, xa_tr_type_disp/2, xa_tr_find_method/2, xa_tr_chk_params/9, xa_tr_method_sym/4, xa_tr_method_hdr/2, xa_tr_lower_method/10, xa_tr_ctr_binds/3, xa_tr_rev_onto/2, xa_tr_wrap_preds/3, xa_tr_carry_ctrs/3, xa_tr_lower_methods/11, xa_tr_default_params/4, xa_tr_dm_subst/3, xa_tr_dm_list/4, xa_tr_dm_expr/3, xa_tr_dm_bnds/4, xa_tr_dm_bnd/3, xa_tr_dm_binder/3, xa_tr_dm_binders/4, xa_tr_dm_lambda/3, xa_tr_dm_lam_rest/3, xa_tr_default_caps/1, xa_tr_default_def/7, xa_tr_inherit_methods/11, xa_tr_chk_impl_name_uniq/3, xa_tr_reg_impl_methods/5, xa_tr_note_impl/6, xa_tr_impl_notes/1, xa_tr_lower_impl/2, xa_tr_pimpl_form_p/1, xa_tr_pimpl_tps/4, xa_tr_pimpl_hps/2, xa_tr_targ_names/4, xa_tr_chk_pimpl_tps/3, xa_tr_lower_pimpl/2, xa_tr_cparam_list_p/1, xa_tr_cparam_hdr_p/1, xa_tr_def_name/1, xa_tr_reserved_name_p/1, xa_tr_field_names/2, xa_tr_variant_names/2, xa_tr_method_names/2, xa_tr_cons_method_name/2, xa_tr_binder_names/1, xa_tr_first_reserved/1, xa_tr_chk_reserved/1, xa_tr_prepared_p/1, xa_tr_needs_loop/1, xa_tr_needs_p/1, xa_tr_ifm_needs_p/1, xa_tr_impl_owner/1, xa_tr_impl_owner_loop/1, xa_tr_note_owners/3, xa_tr_note_inherited/3, xa_tr_lower_loop/3, xa_tr_has_any_impl_p/3, xa_tr_chk_super_list/3, xa_tr_super_ok_p/3, xa_tr_psuper_ok_p/4, xa_tr_entail_args/4, xa_tr_entail_one/4, xa_tr_cp_assoc/2, xa_tr_traits_cover_p/2, xa_tr_chk_supers/2, xa_tr_pass_a/2, xa_tr_meta_methods/2, xa_tr_meta_params/2, xa_tr_seed_params/2, xa_tr_trait_meta/2, xa_tr_impl_meta/4, xa_tr_impl_meta_methods/5, xa_tr_metas_loop/3, xa_tr_cons_meta/2, xa_tr_metas/1, xa_tr_decl_p/1, xa_tr_seed_trait/2, xa_tr_seed_supers/2, xa_tr_seed_methods/3, xa_tr_seed_impl/2, xa_tr_meta_str_p/1, xa_tr_valid_params_p/1, xa_tr_valid_effs_p/1, xa_tr_valid_ctrs_p/1, xa_tr_valid_supers_p/1, xa_tr_valid_methods_p/1, xa_tr_valid_impl_methods_p/1, xa_tr_valid_meta_p/1, xa_tr_seed_ctx/2, xa_tr_seed_variants/3, xa_tr_seed_loop/2, xa_tr_env_ty/2, xa_tr_env_has_p/2, xa_tr_chk_local/1, xa_tr_params_env/2, xa_tr_pat_env/2, xa_tr_ty_args/2, xa_tr_bind_ty_args/3, xa_tr_vecref_head_p/1, xa_tr_vecref_var/1, xa_tr_case_tag_var/1, xa_tr_case_arm_env/3, xa_tr_name_low/1, xa_tr_rawvar_tys/2, xa_tr_meta_tps/2, xa_tr_add_vtags/5, xa_tr_collect_dmeta/2, xa_tr_rawvar_list/2, xa_tr_collect_dmetas/2, xa_tr_ty_head/1, xa_tr_common_field_ty/4, xa_tr_vtag_field/2, xa_tr_dv_field/3, xa_tr_adt_field_ty/3, xa_tr_unbound_loop/3, xa_tr_inst_ty/3, xa_tr_join_ty/2, xa_tr_quote_ty/1, xa_tr_elem_ty/1, xa_tr_slot_tys/1, xa_tr_pair_tys/1, xa_tr_lit_idx/1, xa_tr_elem_read_head_p/1, xa_tr_elem_read_ty/2, xa_tr_car_ty/1, xa_tr_cdr_ty/1, xa_tr_list_ty_p/1, xa_tr_all_ty_p/2, xa_tr_uniform_ty/2, xa_tr_builtin_ty/2, xa_tr_call_ty/4, xa_tr_inst_ret/4, xa_tr_unify/4, xa_tr_unify1/4, xa_tr_unify_l/4, xa_tr_unify_params/4, xa_tr_cp_types/4, xa_tr_cp_idents/4, xa_tr_cp_comps/4, xa_tr_zip_env/3, xa_tr_env_tys/3, xa_tr_has_impl_p/4, xa_tr_has_pimpl_p/4, xa_tr_has_cps_p/4, xa_tr_has_traits_p/4, xa_tr_ty_disp_of/2, xa_tr_chk_one_impl/3, xa_tr_chk_impls/3, xa_tr_bind_cps/3, xa_tr_cp_member_p/2, xa_tr_free_tps/3, xa_tr_syms/2, xa_tr_eff_syms/2, xa_tr_subst_params/3, xa_tr_spec_owner_loop/2, xa_tr_enqueue/7, xa_tr_sub_of/1, xa_tr_abs_p/1, xa_tr_tv_bound_p/3, xa_tr_subst_binder/2, xa_tr_subst_plist/2, xa_tr_rw_args/7, xa_tr_rw_body/6, xa_tr_rw_bnds/8, xa_tr_rw_cls/8, xa_tr_rw_case_cls/7, xa_tr_rw_match_cls/6, xa_tr_chk_args/6, xa_tr_stub_ptys/4, xa_tr_stub_params/3, xa_tr_stub_tmps/3, xa_tr_stub_caps/1, xa_tr_stub_call/4, xa_tr_binder_syms/2, xa_tr_impl_hit/4, xa_tr_rw_method/6, xa_tr_rw_bmethod/11, xa_tr_chk_conc_supers/4, xa_tr_chk_tv_traits/3, xa_tr_chk_abs_traits/3, xa_tr_chk_abs_loop/4, xa_tr_chk_entail/5, xa_tr_rw_generic/6, xa_tr_ty_open_p/2, xa_tr_ty_open_loop/2, xa_tr_rw_call/6, xa_tr_rw_lambda/6, xa_tr_rw_bind/7, xa_tr_rw_uniq/6, xa_tr_rw_form/8, xa_tr_lit_ty/1, xa_tr_rw_expr/5, xa_tr_cnames/4, xa_tr_hdr_cparams/3, xa_tr_chk_traits/4, xa_tr_chk_cparams/3, xa_tr_close_bounds/2, xa_tr_close_bounds_loop/3, xa_tr_push_supers/3, xa_tr_cps_with_supers/3, xa_tr_add_sig/2, xa_tr_collect_sigs/2, xa_tr_macro_names/2, xa_tr_macro_hit/2, xa_tr_macro_hit_ms/4, xa_tr_chk_macro_set/3, xa_tr_chk_macro_collide/2, xa_tr_chk_unqual_imports/3, xa_tr_chk_collisions/2, xa_tr_split_ret/1, xa_tr_rw_prefs/6, xa_tr_rw_ctrs/7, xa_tr_rw_sig_body/8, xa_tr_rw_def/4, xa_tr_make_spec/3, xa_tr_bounds_of/2, xa_tr_low_list/2, xa_tr_abs_tps/3, xa_tr_make_chk/3, xa_tr_drain/3, xa_tr_rw_top/4, xa_tr_rw_top1/3, xa_tr_last_xat/3, xa_tr_gen_qual_names/2, xa_tr_auth_counts/2, xa_tr_auth_priv/2, xa_tr_own_privs/2, xa_tr_auth_mod_loop/5, xa_tr_auth_mod/3, xa_tr_spec_owner_ks/3, xa_tr_own_ks/3, xa_tr_pass_b/2, xa_mac_seed_struct_meta/2, xa_mac_seed_data_meta/2, xa_mac_meta_tparams/1, xa_mac_seed_is_priv_p/2, xa_mac_seed_pub_vmeta/3, xa_mac_seed_data_meta_vis/3, xa_mac_seed_metas_loop/4, xa_mac_seed_metas/3, xa_expand_macros_seeded/2, xa_prep_std_name_p/1, xa_std_twin_name_p/1, xa_prep_std_private_names/2, xa_prep_first_private_def/2, xa_prep_def_head_p/1, xa_prep_user_std_defs/2, xa_prep_std_missing/2, xa_prep_first_std_def/1, xa_prep_shadow_names/2, xa_prep_delim_p/2, xa_prep_rename_loop/4, xa_prep_rename_all/2, xa_bi_alias_p/1, xa_bi_name/1, xa_extern_c_p/2, xa_prep_rename_sub_loop/5, xa_prep_std_forms/1, xa_prep_has_xa_def_p/1, xa_prep_check_reserved_std/1, xa_prep_embed_std/1, xa_nvl_has_vec_list/2, xa_nvl_has_vec/1, xa_nvl_push_vec_elems/4, xa_nvl_rev_kids/2, xa_nvl_pk3/6, xa_nvl_list_len/2, xa_nvl_list_tail/1, xa_nvl_pop_n/3, xa_nvl_same_p/2, xa_nvl_f64_atom/2, xa_nvl_vec_mode/1, xa_nvl_modes/2, xa_nvl_visit_qq_pair/4, xa_nvl_visit_pair/4, xa_nvl_visit/4, xa_nvl_loop/2, xa_norm_vec_lits/1, xa_pub_std_name_p/1, xa_forms_use_std_p/1, xa_fe_flag_set/3, xa_fe_case_keys_has_vec/2, xa_fe_match_pats_has_vec/2, xa_chk_let_bnds_raw/2, xa_chk_cond_cls_raw/2, xa_chk_case_cls_raw/2, xa_fe_scan_expr/2, xa_fe_scan_defun/4, xa_fe_scan_form_b/6, xa_fe_scan_form/6, xa_nvl_forms_loop/3, xa_nvl_forms/1, xa_fe_scan_loop/2, xa_fe_scan_forms_opts/2, xa_fe_scan_rev_forms/4, xa_nvl_apply_tagged/2, xa_prep_forms_opts/3, xa_prep_forms_with/2, xa_vecn_packed_head_p/1, xa_raw_type_has_param_loop/1, xa_raw_type_has_param_p/1, xa_raw_data_vars_has_param_p/1, xa_scan_pre_params_has_param_p/1, xa_scan_pre_defun_has_param_p/2, xa_scan_pre_mark_gen/1, xa_scan_pre_struct_meta/2, xa_data_vars_raw_types/2, xa_scan_pre_data_meta/2, xa_scan_pre_mark_user_std/2, xa_scan_pre_has_typed_p/1, xa_scan_pre_ho_loop/2, xa_scan_pre_add_syms/2, xa_scan_pre_push_lex/3, xa_scan_pre_push_case/3, xa_scan_pre_push_cond/3, xa_scan_pre_ho_let/7, xa_scan_pre_defun_ho/1, xa_scan_pre_mark_ho/1, xa_scan_pre_mark_ho_strong/1, xa_scan_pre_mark_let_ann/1, xa_scan_pre_st_put/3, xa_scan_pre_st_cons/3, xa_data_genfn_count/2, xa_scan_pre_metas_loop/5, xa_scan_pre_metas/2, xa_cflags_drop_strict/1, xa_scan_top_loop_if/3, xa_scan_top_loop/2, xa_scan_top_loop_pre/2, xa_scan_top_raw/2, xa_scan_ffi_cb_spine/2, xa_scan_has_ffi_cb_p/1, xa_scan_cb_rewrite_top/1, xa_scan_cb_note/2, xa_scan_ffi_param_norms/2, xa_scan_extern_c/3, xa_scan_export_c/3, xa_scan_data_put_tags/3, xa_scan_export/3, xa_parse_typed_params_tp/8, xa_scan_record_fntype/5, xa_scan_record_rest/3, xa_rest_any_p/1, xa_scan_record_raw_fntype/5, xa_scan_record_fntparams/3, xa_parse_param_uniques/3, xa_scan_record_fnmeta/5, xa_cmod_declared_retcnt/2, xa_validate_fn_type_effs/2, xa_validate_tdecl_effs/2, xa_scan_record_fneff/4, xa_scan_record_ffi_raw_fntype/5, xa_scan_record_declared_retcnt/4, xa_scan_record_pending_contract/3, xa_contract_retcnt_defs/4, xa_wrap_pending_contracts_loop/6, xa_scan_finish_pending_contracts/1, xa_scan_record_raw_i64_fn/4, xa_list_has_nonnil_p/1, xa_scan_defun/4, xa_scan_defun_locflag/3, xa_scan_defun_update/7, xa_scan_defvar/3, xa_sym_set_add_list/2, xa_let_bind_names/2, xa_push_exprs_with/3, xa_push_let_rhss/3, xa_push_letstar/3, xa_push_cond_clauses/3, xa_free_vars_loop/4, xa_free_var_sym/6, xa_push_case_clauses/3, xa_free_var_form/7, xa_free_var_mvlet/6, xa_free_var_case/6, xa_free_var_let/6, xa_free_var_letstar/6, xa_free_var_lambda/6, xa_free_var_setq/6, xa_scan_mutcap_loop/3, xa_scan_mc_case/5, xa_scan_mc_case_cls/5, xa_scan_mc_setq/5, xa_scan_mc_lam/5, xa_add_names_to_set/2, xa_scan_mc_let/5, xa_scan_mc_letstar/5, xa_push_mc_rhss/2, xa_push_mc_rhss_safe/2, xa_scan_mc_cond/5, xa_intersect_sets/3, xa_avl_keys_stk/2, xa_analyze_fn_body_with/2, xa_param_names_list/2, xa_str_in_list_p/2, xa_op_required_cap/1, xa_op_stdio_fd_lit_p/1, xa_op_stdio_fd_call_p/2, xa_op_call_required_cap/2, xa_caps_drop_jit/2, xa_cap_allowed_p/2, xa_split_comma_loop/5, xa_split_comma/1, xa_caps_to_strs/2, xa_parse_caps_spec/1, xa_sandbox_caps_spec/1, xa_macro_scratch_caps/0, xa_macro_scratch_caps_p/1, xa_cap_let_names/2, xa_cap_push_letstar/3, xa_cap_check_let/6, xa_cap_check_letstar/6, xa_cap_check_mvlet/6, xa_cap_check_lambda/6, xa_cap_check_form/8, xa_cap_check_loop/4, xa_cap_check_funs/4, xa_caps_from_deny_mask/1, xa_caps_eff_deny_mask/1, xa_check_caps_mod/1, xa_leaf_cond_push/2, xa_inline_compound_quote_p/1, xa_ref_scan_push_case/2, xa_ref_scan_loop/4, xa_ref_scan_let/5, xa_ref_scan_sym/5, xa_shake_bfs_loop/3, xa_shake_seed_names/4, xa_shake_collect_pub/3, xa_shake_filter_ord/3, xa_shake_mod_opts/3, xa_shake_mod/2, xa_shake_mod_pub/2, xa_shake_mod_finish/3, xa_static_fix_expr_p/3, xa_fp_std_hook_p/1, xa_fp_build_exp_set/2, xa_fp_can_seed_p/4, xa_fp_seed_locals/5, xa_fp_init_flags/3, xa_fp_pfix_has_p/2, xa_fp_arg_fix_p/3, xa_fp_merge_args/7, xa_fp_mark_escape/2, xa_fp_record_call/6, xa_fp_shadow_syms/2, xa_fp_seed_pfix/3, xa_fp_let_body_pfix/5, xa_fp_push_letstar/5, xa_fp_push_exprs_tbl/4, xa_fp_scan_loop/5, xa_fp_scan_let/7, xa_fp_scan_letstar/7, xa_fp_scan_mvlet/7, xa_fp_scan_lam/7, xa_fp_prepare_defuns_with/5, xa_fp_scan_defuns/4, xa_fp_finalize/3, xa_fp_run_pass/6, xa_infer_fixparams_with/2, xa_infer_fixparams/1]).

%% Caps the monomorphization chain so mutually instantiating constrained generics fail closed instead of
%% specializing forever.
xa_tr_depth_cap() ->
    16.

%% Tests whether a character code is ASCII lowercase or a digit, the bytes a z-encoded component keeps verbatim
%% (`z` itself excepted, which `xa-tr-zenc-loop` doubles).
xa_tr_mangle_ok_p(C) ->
    (((C >= 97) andalso (C =< 122)) orelse ((C >= 48) andalso (C =< 57))).

%% Lowercase hex digit of one nibble, the alphabet of the `z<hh>` byte escape.
xa_tr_hex_digit(V) ->
    al_sub("0123456789abcdef", V, (V + 1)).

%% Z-encodes a lowercased component byte by byte: `z` doubles to `zz`, `[a-y0-9]` is kept and any other byte
%% becomes `z` plus its two hex digits. Decoding is left to right and unambiguous (a `z` is followed by `z` or by
%% a hex digit), and the result never contains `_`, the separator of every generated name.
xa_tr_zenc_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            xa_tr_zenc_loop(
                S,
                (I + 1),
                N,
                (Acc ++ case (C =:= 122) of
                    true -> "zz";
                    false -> case al_truthy(xa_tr_mangle_ok_p(C)) of
                        true -> al_sub(S, I, (I + 1));
                        false -> ("z" ++ (xa_tr_hex_digit(al_div(C, 16)) ++ xa_tr_hex_digit((C - (16 * al_div(C, 16))))))
                    end
                end)
            )
    end.

%% Lowercases a trait, type or method name and z-encodes it into one component of a generated name.
xa_tr_zenc(S) ->
    Low = string:lowercase(S),
    xa_tr_zenc_loop(Low, 0, al_len(Low), "").

%% Value of one lowercase hex digit of a `z<hh>` escape, or -1 for any other byte.
xa_tr_hex_val(C) ->
    case ((C >= 48) andalso (C =< 57)) of
        true -> (C - 48);
        false -> case ((C >= 97) andalso (C =< 102)) of
            true -> (C - 87);
            false -> -1
        end
    end.

%% Decodes one z-encoded component left to right, the inverse of `xa-tr-zenc-loop` (`zz` is `z`, `z<hh>` the byte
%% with those hex digits, any other byte itself); nil when the component is not a well-formed encoding.
xa_tr_zdec_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> case (not (al_at(S, I) =:= 122)) of
            true -> xa_tr_zdec_loop(S, (I + 1), N, (Acc ++ al_sub(S, I, (I + 1))));
            false -> case (((I + 1) < N) andalso (al_at(S, (I + 1)) =:= 122)) of
                true -> xa_tr_zdec_loop(S, (I + 2), N, (Acc ++ "z"));
                false -> case ((I + 2) >= N) of
                    true -> nil;
                    false -> Hi = xa_tr_hex_val(al_at(S, (I + 1))),
                    Lo = xa_tr_hex_val(al_at(S, (I + 2))),
                    case ((Hi < 0) orelse (Lo < 0)) of
                        true -> nil;
                        false -> xa_tr_zdec_loop(S, (I + 3), N, (Acc ++ bytes_byte(((Hi * 16) + Lo))))
                    end
                end
            end
        end
    end.

%% Trait an impl helper `__xat_impl_<trait>_<type>_<method>` implements a method of, decoded from the first component
%% (`mz2ford` -> `m/ord`), or nil for any other name: a z-encoded component never contains `_`, so the first `_` after
%% the prefix ends it. Module privacy checks a helper reference as this trait (`xa-mod-priv-fail`).
xa_tr_helper_trait(Nm) ->
    case ((al_len(Nm) > 11) andalso
        (al_at(Nm, 0) =:= 95) andalso
        (al_at(Nm, 4) =:= 116) andalso
        (al_sub(Nm, 0, 11) =:= "__xat_impl_")) of
        true ->
            E = string_find(Nm, "_", 11),
            case (E < 12) of
                true -> nil;
                false -> xa_tr_zdec_loop(al_sub(Nm, 11, E), 0, (E - 11), "")
            end;
        false -> nil
    end.

%% Base name of a possibly module-qualified lowercase name: everything after the last `/`, the name itself when
%% it carries no module prefix.
xa_tr_base_name(Nm) ->
    Sl = xa_mod_last_slash(Nm, 0, -1),
    case (Sl < 0) of
        true -> Nm;
        false -> al_sub(Nm, (Sl + 1), al_len(Nm))
    end.

%% Module a qualified lowercase name belongs to, or nil for an unqualified one.
xa_tr_name_mod(Nm) ->
    Sl = xa_mod_last_slash(Nm, 0, -1),
    case (Sl =< 0) of
        true -> nil;
        false -> al_sub(Nm, 0, Sl)
    end.

%% Tests whether a declared trait or trait-method name is a plain name, or the `mod/name` form module flattening
%% gives a declaration written inside `(module ...)`: one `/`, a valid module name before it and a non-empty base
%% name after it. User source can spell neither (`xa-mod-rw-mem-name` rejects a `/` in a declared name), so this
%% keeps a forged qualified name out of the trait table.
xa_tr_qual_name_ok_p(Nm) ->
    Sl = xa_mod_last_slash(Nm, 0, -1),
    case (al_len(Nm) =:= 0) of
        true -> nil;
        false -> case (Sl < 0) of
            true -> true;
            false -> case ((Sl =:= 0) orelse (Sl =:= (al_len(Nm) - 1))) of
                true -> nil;
                false -> case (string_find(al_sub(Nm, 0, Sl), "/", 0) >= 0) of
                    true -> nil;
                    false -> xa_mod_valid_name_p(al_sub(Nm, 0, Sl))
                end
            end
        end
    end.

%% Builds the impl helper name `__xat_impl_<trait>_<type>_<method>` of the shared naming contract from an
%% already-mangled type component, which is one z-encoded name for a named target and the `_`-joined components
%% of the constructor and its arguments for a structured one (`list_i64`).
xa_tr_impl_name_c(Tr, Comp, M) ->
    ("__xat_impl_" ++ (xa_tr_zenc(Tr) ++ ("_" ++ (Comp ++ ("_" ++ xa_tr_zenc(xa_tr_base_name(M))))))).

%% Builds the impl helper name `__xat_impl_<trait>_<type>_<method>` of the shared naming contract. The method
%% component is the trait's own base name: a trait declared inside `(module m ...)` names its methods `m/cmp`
%% and an impl written inside another module defines them under its own prefix, while both describe the one
%% method `cmp` of the one trait `m/Ord`, whose qualified name already keeps the helper apart from every other
%% trait's.
xa_tr_impl_name(Tr, Ty, M) ->
    xa_tr_impl_name_c(Tr, xa_tr_zenc(Ty), M).

%% Name of the template definition one method of a parameterized impl lowers to. The template is an ordinary
%% constrained generic over the impl's own type parameters, from which Pass B monomorphizes the
%% `__xat_impl_<trait>_<target>_<method>` helper of each concrete target type it is asked for.
xa_tr_bimpl_name(Tr, Hcomp, M) ->
    ("__xat_bimpl_" ++ (xa_tr_zenc(Tr) ++ ("_" ++ (Hcomp ++ ("_" ++ xa_tr_zenc(xa_tr_base_name(M))))))).

%% Tests whether a lowered name is a parameterized impl's method template. Pass B registers one as a
%% constrained generic even when the impl constrains none of its type parameters, so an unconstrained blanket
%% impl is monomorphized through the same worklist as a constrained one.
xa_tr_bimpl_name_p(Nm) ->
    ((not (Nm =:= nil orelse Nm =:= [])) andalso
        (al_len(Nm) > 12) andalso
        (al_sub(Nm, 0, 12) =:= "__xat_bimpl_")).

%% Appends one `_<component>` per concrete type argument of a monomorphized instance.
xa_tr_spec_sfx(Comps, Acc) ->
    case (Comps =:= nil orelse Comps =:= []) of
        true -> Acc;
        false -> xa_tr_spec_sfx(al_cdr(Comps), (Acc ++ ("_" ++ al_car(Comps))))
    end.

%% Builds the specialization name `<fn>__xat_<type>...` of the shared naming contract from the mangled
%% components of its concrete type arguments.
xa_tr_spec_name(Fn, Comps) ->
    (string:lowercase(Fn) ++ ("__xat" ++ xa_tr_spec_sfx(Comps, ""))).

%% Builds the name `<fn>__xat__chk` of a template's abstract check copy. Its empty first type component sets it
%% apart from every specialization, whose components are never empty.
xa_tr_chk_name(Fn) ->
    (string:lowercase(Fn) ++ "__xat__chk").

%% Primitive types a trait may be implemented for, alongside named struct and ADT types. `int` and `num` are the
%% long-form spellings of the numeric builtins: an impl may target either, and a trait method signature or a
%% specialization may name either. Each keys as itself, so `int` and `i64` never share one impl.
xa_tr_prim_type_p(S) ->
    xa_str_in(S, "i64", "f64", "str", "sym", "bool", "int", "num").

%% Tests whether a type expression is a `(struct X)` reference, the spelling the alias expander gives a bare struct
%% or ADT name inside an alias body.
xa_tr_struct_ref_p(Ty) ->
    ((is_list(Ty) andalso Ty =/= []) andalso
        is_atom(al_car(Ty)) andalso
        (not al_null(al_car(Ty))) andalso
        (string:lowercase(al_str(al_car(Ty))) =:= "struct") andalso
        al_pairp(al_cdr(Ty)) andalso
        al_null(al_cdr(al_cdr(Ty))) andalso
        is_atom(al_car(al_cdr(Ty))) andalso
        (not al_null(al_car(al_cdr(Ty))))).

%% Returns the lowercase name of a named type expression (a `(struct X)` reference names `x`), or nil for compound
%% and non-type shapes.
xa_tr_tyname(Ty) ->
    case (Ty =:= nil orelse Ty =:= []) of
        true -> nil;
        false -> case is_atom(Ty) of
            true -> string:lowercase(al_str(Ty));
            false -> case al_truthy(xa_tr_struct_ref_p(Ty)) of
                true -> string:lowercase(al_str(al_car(al_cdr(Ty))));
                false -> nil
            end
        end
    end.

%% Renders a type expression for an error message or for structural type comparison.
xa_tr_ty_show(Ty) ->
    case (Ty =:= nil orelse Ty =:= []) of
        true -> "?";
        false -> case is_atom(Ty) of
            true -> al_str(Ty);
            false -> case is_list(Ty) of
                true -> Ty;
                false -> format_sexp(Ty)
            end
        end
    end.

%% Case-insensitive structural key of a type expression, the comparison used by every signature check. A
%% `(struct X)` reference left by alias expansion keys as `x`, the type it names.
xa_tr_ty_key(Ty) ->
    string:lowercase(xa_tr_ty_show(xa_tr_unstruct(Ty, nil))).

%% Replaces every `(struct X)` reference inside a type expression with `X` itself, unless `X` is one of the type
%% variables `tvs` in scope (there the reference is what keeps the struct apart from the variable).
xa_tr_unstruct(Ty, Tvs) ->
    case al_null((is_list(Ty) andalso Ty =/= [])) of
        true -> Ty;
        false -> case al_truthy(xa_tr_struct_ref_p(Ty)) of
            true -> case al_truthy(xa_str_in_list_p(string:lowercase(al_str(al_car(al_cdr(Ty)))), Tvs)) of
                true -> Ty;
                false -> al_car(al_cdr(Ty))
            end;
            false -> xa_tr_unstruct_list(Ty, Tvs, nil)
        end
    end.

%% Spine walk of `xa-tr-unstruct`, preserving a dotted tail.
xa_tr_unstruct_list(Xs, Tvs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
            true -> xa_tr_rev_onto(Acc, Xs);
            false -> xa_tr_unstruct_list(al_cdr(Xs), Tvs, al_cons(xa_tr_unstruct(al_car(Xs), Tvs), Acc))
        end
    end.

%% Canonical identity of an impl target type: the lowercase name of a named type, or the structural key of a
%% constructor application such as `(list i64)`. It keys the `i:` impl table and the `im:` method table, so a
%% concrete impl and the call site that dispatches to it always agree on one spelling for one type.
xa_tr_ty_ident(Ty) ->
    Nm = xa_tr_tyname(Ty),
    case (not (Nm =:= nil orelse Nm =:= [])) of
        true -> Nm;
        false -> case (is_list(Ty) andalso Ty =/= []) of
            true -> xa_tr_ty_key(Ty);
            false -> nil
        end
    end.

%% Mangled name component of a type expression: a named type gives its own z-encoding, and a constructor
%% application joins the z-encoded head and arguments with `_`, so `(list i64)` reads `list_i64` and
%% `(pair i64 str)` reads `pair_i64_str`. A `_` separator is the one byte a component may contain that a
%% z-encoded name may not, so two types of different nesting could in principle share a component;
%% `xa-tr-chk-impl-name-uniq` and `xa-tr-enqueue` compare the canonical owner key and reject that fail-closed,
%% which keeps one generated helper from silently answering two targets. nil for a non-type shape.
xa_tr_ty_comp(Ty) ->
    Nm = xa_tr_tyname(Ty),
    case (not (Nm =:= nil orelse Nm =:= [])) of
        true -> xa_tr_zenc(Nm);
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso
            al_truthy(xa_proper_list_p(Ty)) andalso
            is_atom(al_car(Ty)) andalso
            (not al_null(al_car(Ty))) andalso
            al_pairp(al_cdr(Ty))) of
            true -> xa_tr_ty_comp_args(al_cdr(Ty), xa_tr_zenc(al_str(al_car(Ty))));
            false -> nil
        end
    end.

%% Appends one `_<component>` per type argument of a constructor application, nil when any argument has none.
xa_tr_ty_comp_args(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (al_null((is_list(Xs) andalso Xs =/= [])) orelse (Acc =:= nil orelse Acc =:= [])) of
            true -> nil;
            false -> xa_tr_ty_comp_args(al_cdr(Xs), xa_tr_ty_comp_join(Acc, xa_tr_ty_comp(al_car(Xs))))
        end
    end.

%% Joins one more mangled component onto a constructor's, propagating the nil of an unmangleable argument.
xa_tr_ty_comp_join(Acc, C) ->
    case (C =:= nil orelse C =:= []) of
        true -> nil;
        false -> (Acc ++ ("_" ++ C))
    end.

%% Arity of a built-in impl target constructor, or -1 when the head names no built-in container. These are the
%% container types a parameterized or structured impl may target besides the program's own generic types.
xa_tr_ctor_arity(H) ->
    case al_truthy(xa_str_in(H, "list", "vec", "pvec", "?")) of
        true -> 1;
        false -> case (H =:= "pair") of
            true -> 2;
            false -> -1
        end
    end.

%% Diagnostic for a structured impl target whose constructor is applied to the wrong number of arguments.
xa_tr_ctor_arity_err(H, N, Tdisp, Tydisp) ->
    error(("Impl error: target " ++ (Tydisp ++ (" of trait " ++ (Tdisp ++ (" applies " ++ (H ++ (" to " ++ (al_str(N) ++ " type arguments"))))))))).

%% Validates the constructor of a structured impl target: one of the built-in containers at its own arity, or a
%% declared generic struct or ADT at its declared arity. A type seeded from a sibling interface publishes no
%% arity, so any non-empty one is accepted there and the typechecker reports a wrong one.
xa_tr_chk_ctor(H, N, Tdisp, Tydisp, Ctx) ->
    A = xa_tr_ctor_arity(H),
    Hit = xa_avl_get(("tyn:" ++ H), Ctx),
    case (A >= 0) of
        true -> case (A =:= N) of
            true -> true;
            false -> xa_tr_ctor_arity_err(H, N, Tdisp, Tydisp)
        end;
        false -> case al_null(xa_sb_has_p(("ty:" ++ H), Ctx)) of
            true -> error(("Impl error: unknown target constructor " ++ (H ++ (" in " ++ (Tydisp ++ (" for trait " ++ Tdisp))))));
            false -> case ((Hit =:= nil orelse Hit =:= []) orelse (al_cdr(Hit) =:= N)) of
                true -> true;
                false -> xa_tr_ctor_arity_err(H, N, Tdisp, Tydisp)
            end
        end
    end.

%% Records the program's type aliases in the trait table when it has any: its own `(type ...)` declarations and the
%% `__xa_type_meta` records of the sibling interface `xa-tr-seed-ctx` stashed, with the struct and ADT names they
%% may not shadow. Pass A runs before the alias pass, so it expands trait signatures, impl signatures and field
%% types with the same tables the alias pass then applies to the rest of the program.
xa_tr_alias_env(Forms, Ctx) ->
    Hit = xa_avl_get(" ?ifm", Ctx),
    Ifm = case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false -> al_cdr(Hit)
    end,
    case al_null(xa_ta_has_alias_p(Forms, Ifm)) of
        true -> Ctx;
        false ->
            Sdmap = xa_ta_collect_sd_loop(Ifm, xa_ta_collect_sd_loop(Forms, nil)),
            Tamap = al_car(xa_ta_collect_aliases(Forms, Sdmap, xa_ta_seed_metas(Ifm, Sdmap, nil), nil)),
            Ctx1 = xa_avl_put(" ?ta", al_cons(Sdmap, Tamap), Ctx),
            xa_tr_exp_seeded(xa_avl_keys_stk([Ctx1], nil), Ctx1)
    end.

%% Re-reads every trait seeded from a sibling interface through the alias tables, so a sibling's signature written
%% against an alias it exports compares like this unit's own (expansion is idempotent on expanded types).
xa_tr_exp_seeded(Ks, Ctx) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Ctx;
        false ->
            K = al_car(Ks),
            Hit = case (is_list(K) andalso (al_len(K) > 2) andalso (al_sub(K, 0, 2) =:= "t:")) of
                true -> xa_avl_get(K, Ctx);
                false -> nil
            end,
            xa_tr_exp_seeded(
                al_cdr(Ks),
                case (Hit =:= nil orelse Hit =:= []) of
                    true -> Ctx;
                    false ->
                        Rec = al_cdr(Hit),
                        xa_avl_put(
                            K,
                            [al_nth(0, Rec), al_nth(1, Rec), xa_tr_exp_recs(al_nth(2, Rec), al_nth(1, Rec), Ctx, nil)],
                            Ctx
                        )
                end
            )
    end.

%% Expands the type aliases of one type expression the trait passes compare, the type variables `tvs` in scope
%% shadowing aliases of the same name, and unwraps the `(struct X)` references expansion writes. The identity
%% when the program declares no alias.
xa_tr_exp_ty(Ty, Tvs, Ctx) ->
    Ta = xa_avl_get(" ?ta", Ctx),
    case ((Ta =:= nil orelse Ta =:= []) orelse (Ty =:= nil orelse Ty =:= [])) of
        true -> Ty;
        false ->
            xa_tr_unstruct(
                xa_ta_rw_type(
                    Ty,
                    xa_ta_tpset_submap(Tvs, nil),
                    al_car(al_cdr(Ta)),
                    al_cdr(al_cdr(Ta)),
                    xa_ta_type_lim(0)
                ),
                Tvs
            )
    end.

%% Expands the declared type of every `(name . type)` parameter pair.
xa_tr_exp_params(Ps, Tvs, Ctx, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_tr_exp_params(
                al_cdr(Ps),
                Tvs,
                Ctx,
                al_cons(al_cons(al_car(al_car(Ps)), xa_tr_exp_ty(al_cdr(al_car(Ps)), Tvs, Ctx)), Acc)
            )
    end.

%% Re-reads a trait's method signatures after alias expansion (the trait parameter shadowing any alias of the same
%% name), so call sites, impl checks and interface metadata all see the types the alias pass gives the program: a
%% `(k Num)` parameter under `(type Num i64)` then accepts an `i64` argument as an ordinary function does. A
%% defaulted method keeps its body in the eighth slot untouched: only its signature is expanded.
xa_tr_exp_recs(Recs, Tp, Ctx, Acc) ->
    case al_null(xa_avl_get(" ?ta", Ctx)) of
        true -> Recs;
        false -> case (Recs =:= nil orelse Recs =:= []) of
            true -> lists:reverse(Acc);
            false -> R = al_car(Recs),
            xa_tr_exp_recs(
                al_cdr(Recs),
                Tp,
                Ctx,
                al_cons([
                    al_nth(0, R),
                    al_nth(1, R),
                    xa_tr_exp_params(al_nth(2, R), [Tp], Ctx, nil),
                    xa_tr_exp_ty(al_nth(3, R), [Tp], Ctx),
                    al_nth(4, R),
                    al_nth(5, R),
                    xa_nth_safe(6, R),
                    xa_nth_safe(7, R)
                ], Acc)
            )
        end
    end.

%% Lowercase names of the type parameters of a struct or ADT header `(Name a ...)`, nil for a plain name.
xa_tr_hdr_tvs(Hdr, Acc) ->
    case al_null((is_list(Hdr) andalso Hdr =/= [])) of
        true -> lists:reverse(Acc);
        false -> case (is_atom(al_car(Hdr)) andalso (not al_null(al_car(Hdr)))) of
            true -> xa_tr_hdr_tvs(al_cdr(Hdr), al_cons(string:lowercase(al_str(al_car(Hdr))), Acc));
            false -> xa_tr_hdr_tvs(al_cdr(Hdr), Acc)
        end
    end.

%% Tests whether any `!`-prefixed uniqueness or effect token appears inside a type expression.
xa_tr_has_bang_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (X =:= nil orelse X =:= []) of
                true -> xa_tr_has_bang_loop(Rem);
                false -> case is_atom(X) of
                    true -> case al_truthy(xa_sym_bang_p(X)) of
                        true -> true;
                        false -> xa_tr_has_bang_loop(Rem)
                    end;
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> xa_tr_has_bang_loop([al_car(X) | al_cons(al_cdr(X), Rem)]);
                        false -> xa_tr_has_bang_loop(Rem)
                    end
                end
            end
    end.

%% Entry point of the `!unique` / `!effect` ban inside trait method parameter and return types.
xa_tr_has_bang_p(X) ->
    xa_tr_has_bang_loop([X]).

%% Substitutes one type-parameter name with a concrete type inside a declared type expression.
xa_tr_subst_tp(Ty, Tp, Tysym) ->
    case (Ty =:= nil orelse Ty =:= []) of
        true -> Ty;
        false -> case is_atom(Ty) of
            true -> case (string:lowercase(al_str(Ty)) =:= Tp) of
                true -> Tysym;
                false -> Ty
            end;
            false -> case (is_list(Ty) andalso Ty =/= []) of
                true -> al_cons(xa_tr_subst_tp1(al_car(Ty), Tp, Tysym), xa_tr_subst_tp1(al_cdr(Ty), Tp, Tysym));
                false -> Ty
            end
        end
    end.

%% Indirection keeping `xa-tr-subst-tp` free of non-tail direct self-recursion.
xa_tr_subst_tp1(Ty, Tp, Tysym) ->
    xa_tr_subst_tp(Ty, Tp, Tysym).

%% Substitutes a whole type-parameter environment inside a declared type expression.
xa_tr_subst_env(Ty, Tyenv) ->
    case (Ty =:= nil orelse Ty =:= []) of
        true -> Ty;
        false -> case is_atom(Ty) of
            true -> Hit = xa_avl_get(string:lowercase(al_str(Ty)), Tyenv),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> Ty;
                false -> al_cdr(Hit)
            end;
            false -> case (is_list(Ty) andalso Ty =/= []) of
                true -> al_cons(xa_tr_subst_one(al_car(Ty), Tyenv), xa_tr_subst_one(al_cdr(Ty), Tyenv));
                false -> Ty
            end
        end
    end.

%% Indirection keeping `xa-tr-subst-env` free of non-tail direct self-recursion.
xa_tr_subst_one(Ty, Tyenv) ->
    xa_tr_subst_env(Ty, Tyenv).

%% Flattens a `(!io !fs)` capability list into lowercase names for order-insensitive comparison.
xa_tr_norm_effs_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_tr_norm_effs_loop(al_cdr(Xs), al_cons(string:lowercase(al_str(al_car(Xs))), Acc));
            false -> lists:reverse(Acc)
        end
    end.

%% Normalizes the optional effect clause of a trait or impl method into a comparable name list.
xa_tr_norm_effs(Has, Raw) ->
    case (Has =:= nil orelse Has =:= []) of
        true -> nil;
        false -> case is_atom(Raw) of
            true -> [string:lowercase(al_str(Raw))];
            false -> xa_tr_norm_effs_loop(Raw, nil)
        end
    end.

%% Tests membership of one effect name inside a normalized clause.
xa_tr_eff_member_p(E, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (E =:= al_car(Xs)) of
            true -> true;
            false -> xa_tr_eff_member_p(E, al_cdr(Xs))
        end
    end.

%% Tests that every effect of the first clause appears in the second.
xa_tr_eff_subset_p(As, Bs) ->
    case (As =:= nil orelse As =:= []) of
        true -> true;
        false -> case al_truthy(xa_tr_eff_member_p(al_car(As), Bs)) of
            true -> xa_tr_eff_subset_p(al_cdr(As), Bs);
            false -> nil
        end
    end.

%% Compares two effect clauses as sets so declaration order never changes acceptance.
xa_tr_eff_same_p(As, Bs) ->
    case al_truthy(xa_tr_eff_subset_p(As, Bs)) of
        true ->
            xa_tr_eff_subset_p(Bs, As);
        false -> nil
    end.

%% Validates one typed trait method parameter, returning `(name . type)`. A parameter may not be named `result`,
%% the name a contract gives the return value: carried onto an impl, an `ensures` clause would read the argument.
xa_tr_parse_param(P, Mdisp, Tdisp) ->
    case ((is_list(P) andalso P =/= []) andalso
        al_truthy(xa_proper_list_p(P)) andalso
        is_atom(al_car(P)) andalso
        al_pairp(al_cdr(P)) andalso
        al_null(al_cdr(al_cdr(P)))) of
        true ->
            case (string:lowercase(al_str(al_car(P))) =:= "result") of
                true -> error(("Trait error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ " may not name a parameter result (result names the return value in contracts)")))));
                false -> al_cons(string:lowercase(al_str(al_car(P))), al_nth(1, P))
            end;
        false -> error(("Trait error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ " requires typed parameters ((x a) ...)")))))
    end.

%% Tests whether a parameter list binds the name `result`.
xa_tr_params_bind_result_p(Ps) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false -> case (is_atom(al_car(Ps)) andalso (string:lowercase(al_str(al_car(Ps))) =:= "result")) of
            true -> true;
            false -> case (al_pairp(al_car(Ps)) andalso
                is_atom(al_car(al_car(Ps))) andalso
                (string:lowercase(al_str(al_car(al_car(Ps)))) =:= "result")) of
                true -> true;
                false -> xa_tr_params_bind_result_p(al_cdr(Ps))
            end
        end
    end.

%% Collects and validates the typed parameter list of one trait method.
xa_tr_parse_params(Ps, Mdisp, Tdisp, Seen, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> error(("Trait error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ " has a malformed parameter list")))));
            false -> Pr = xa_tr_parse_param(al_car(Ps), Mdisp, Tdisp),
            _Dup = case al_truthy(xa_sb_has_p(al_car(Pr), Seen)) of
                true -> error(("Trait error: duplicate parameter " ++ (al_car(Pr) ++ (" in method " ++ (Mdisp ++ (" of trait " ++ Tdisp))))));
                false -> true
            end,
            xa_tr_parse_params(al_cdr(Ps), Mdisp, Tdisp, xa_avl_put(al_car(Pr), true, Seen), al_cons(Pr, Acc))
        end
    end.

%% Index of the first parameter declared with the trait's own type parameter: the dispatch position.
xa_tr_disp_idx(Ps, Tp, I) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> -1;
        false -> case (xa_tr_tyname(al_cdr(al_car(Ps))) =:= Tp) of
            true -> I;
            false -> xa_tr_disp_idx(al_cdr(Ps), Tp, (I + 1))
        end
    end.

%% Tests whether a lowercase name belongs to the language itself: a runtime builtin, a special form or definition
%% keyword, a builtin type, a public embedded-stdlib helper, or a contract or declaration keyword. Calls resolve
%% by head name, so a trait method so named would redirect every ordinary call of the builtin (in this unit and in
%% every sibling seeded with the trait) to an impl of the trait author's choosing.
xa_tr_builtin_name_p(Nm) ->
    case (not al_null(xa_builtin_info(Nm))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_mac_thread_bad_head_p(Nm) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xa_chk_shape_special_p(Nm) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xa_builtin_type_name_p(Nm) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case xa_pub_std_name_p(Nm) of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            xa_str_in(
                                                Nm,
                                                "t",
                                                "nil",
                                                "result",
                                                "requires",
                                                "ensures",
                                                "decreases",
                                                "trait",
                                                "impl",
                                                "type",
                                                "extern-c",
                                                "export-c",
                                                "law",
                                                "bidi-law",
                                                "verify-theorem",
                                                "->"
                                            )
                                    end
                            end
                    end
            end
    end.

%% Tests whether a datum is a capability clause: a `!cap` symbol or a list headed by one.
xa_tr_cap_spec_p(X) ->
    case xa_sym_bang_p(X) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(X) andalso X =/= []) of true -> xa_sym_bang_p(al_car(X)); false -> nil end
    end.

%% Validates the contract clauses that may follow a trait method's return type and effect clause: each must be a
%% `(requires e)`, `(ensures e)` or `(decreases e ...)` form; anything else is a malformed effect clause.
xa_tr_chk_contracts(Cs, Mdisp, Tdisp) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> true;
        false -> case ((is_list(Cs) andalso Cs =/= []) andalso
            al_pairp(al_car(Cs)) andalso
            al_truthy(xa_proper_list_p(al_car(Cs))) andalso
            is_atom(al_car(al_car(Cs))) andalso
            al_pairp(al_cdr(al_car(Cs))) andalso
            al_truthy(xa_str_in(string:lowercase(al_str(al_car(al_car(Cs)))), "requires", "ensures", "decreases"))) of
            true -> xa_tr_chk_contracts(al_cdr(Cs), Mdisp, Tdisp);
            false -> error(("Trait error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ " has a malformed effect clause")))))
        end
    end.

%% Validates one trait method form `(m ((x a) ...) -> R [!eff] [(requires ...) (ensures ...) ...])` into
%% `(mlow mdisp params ret effs dispatch-index contracts)`. The method name may not contain `/`, take a reserved
%% `__xat_` name, or name a builtin, so a trait can never capture a module helper or a builtin call.
xa_tr_parse_method(M, Tdisp, Tp) ->
    _Sh = case ((is_list(M) andalso M =/= []) andalso
        al_truthy(xa_proper_list_p(M)) andalso
        is_atom(al_car(M)) andalso
        (not al_null(al_car(M))) andalso
        al_pairp(al_cdr(M))) of
        true -> true;
        false -> error(("Trait error: malformed method in trait " ++ Tdisp))
    end,
    Mdisp = al_str(al_car(M)),
    Mlow = string:lowercase(Mdisp),
    _Nm = case ((al_len(Mdisp) =:= 0) orelse
        al_null(xa_tr_qual_name_ok_p(Mlow)) orelse
        al_truthy(xa_sym_bang_p(al_car(M)))) of
        true -> error(("Trait error: invalid method name " ++ (Mdisp ++ (" in trait " ++ Tdisp))));
        false -> case al_truthy(xa_tr_reserved_name_p(Mlow)) of
            true -> error(("Trait error: forbidden internal compiler name " ++ (Mlow ++ ": the __xat_ prefix is reserved for trait lowering")));
            false -> case al_truthy(xa_tr_builtin_name_p(xa_tr_base_name(Mlow))) of
                true -> error(("Trait error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ " may not take the name of a builtin, special form or keyword")))));
                false -> true
            end
        end
    end,
    Ps = al_nth(1, M),
    Rest = al_cdr(al_cdr(M)),
    _Ret = case ((is_list(Rest) andalso Rest =/= []) andalso
        is_atom(al_car(Rest)) andalso
        (al_str(al_car(Rest)) =:= "->") andalso
        al_pairp(al_cdr(Rest))) of
        true -> true;
        false -> error(("Trait error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ " must declare a return type")))))
    end,
    Ret = al_nth(1, Rest),
    Tail = al_cdr(al_cdr(Rest)),
    Has = case (is_list(Tail) andalso Tail =/= []) of
        true ->
            xa_tr_cap_spec_p(al_car(Tail));
        false -> nil
    end,
    Ctrs = case al_truthy(Has) of
        true -> al_cdr(Tail);
        false -> Tail
    end,
    _Eok = xa_tr_chk_contracts(Ctrs, Mdisp, Tdisp),
    Effs = xa_tr_norm_effs(
        Has,
        case al_truthy(Has) of
            true -> al_car(Tail);
            false -> nil
        end
    ),
    _Bang = case (al_truthy(xa_tr_has_bang_p(Ps)) orelse al_truthy(xa_tr_has_bang_p(Ret))) of
        true -> error(("Trait error: uniqueness annotation ! is not supported in the signature of method " ++ (Mdisp ++ (" of trait " ++ Tdisp))));
        false -> true
    end,
    Params = xa_tr_parse_params(Ps, Mdisp, Tdisp, nil, nil),
    Idx = xa_tr_disp_idx(Params, Tp, 0),
    _Idx = case (Idx < 0) of
        true -> error(("Trait error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ (" must take a parameter of type " ++ Tp))))));
        false -> true
    end,
    [Mlow, Mdisp, Params, Ret, Effs, Idx, Ctrs].

%% Tests whether a trait body entry is a default method definition rather than a body-less method header. The
%% head is matched by base name: module flattening qualifies the method name (`m/le`) and leaves the `def`
%% keyword bare, but a lowered form carrying an older qualified head (`m/def`) still reads as a default.
xa_tr_dmethod_p(M) ->
    case (is_list(M) andalso M =/= []) of
        true ->
            case al_truthy(xa_proper_list_p(M)) of
                true ->
                    case is_atom(al_car(M)) of
                        true ->
                            case (not al_null(al_car(M))) of
                                true ->
                                    case al_truthy(xa_str_in(xa_tr_base_name(string:lowercase(al_str(al_car(M)))), "def", "defun")) of
                                        true ->
                                            (al_pairp(al_cdr(M)) andalso
                                                is_atom(al_nth(1, M)) andalso
                                                (not al_null(al_nth(1, M))) andalso
                                                al_pairp(al_cdr(al_cdr(M))));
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

%% Splits the leading `requires` / `ensures` / `decreases` clauses off a default method body, returning
%% `(contract-clauses . remaining-body)`.
xa_tr_split_ctrs(Body, Acc) ->
    case ((is_list(Body) andalso Body =/= []) andalso
        al_pairp(al_car(Body)) andalso
        is_atom(al_car(al_car(Body))) andalso
        (not al_null(al_car(al_car(Body)))) andalso
        al_truthy(xa_str_in(string:lowercase(al_str(al_car(al_car(Body)))), "requires", "ensures", "decreases"))) of
        true -> xa_tr_split_ctrs(al_cdr(Body), al_cons(al_car(Body), Acc));
        false -> al_cons(lists:reverse(Acc), Body)
    end.

%% Validates one default method `(def m ((x a) ...) -> R [!eff] [contracts] body ...)` written inside a trait.
%% Its signature is rebuilt into the body-less header shape and validated by `xa-tr-parse-method`, so a default
%% is held to the same rules as a required method (declared return type, typed parameters, no `!unique`, a
%% parameter at the trait's own type parameter). The record's eighth slot keeps the body, which an impl that
%% omits the method inherits at its own target type.
xa_tr_parse_dmethod(M, Tdisp, Tp) ->
    Mdisp = al_str(al_nth(1, M)),
    Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(M)))),
    _R = case al_truthy(al_nth(0, Sig)) of
        true -> true;
        false -> error(("Trait error: default method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ " must declare a return type")))))
    end,
    Sp = xa_tr_split_ctrs(al_nth(4, Sig), nil),
    Body = al_cdr(Sp),
    _B = case (is_list(Body) andalso Body =/= []) of
        true -> true;
        false -> error(("Trait error: default method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ " has no body")))))
    end,
    Hdr = xa_append_fast(
        [al_nth(1, M), al_nth(2, M), '->', al_nth(1, Sig)],
        xa_append_fast(
            case al_truthy(al_nth(2, Sig)) of
                true -> [al_nth(3, Sig)];
                false -> nil
            end,
            al_car(Sp)
        )
    ),
    xa_append_fast(xa_tr_parse_method(Hdr, Tdisp, Tp), [Body]).

%% Validates every method of one trait, rejecting duplicates and collisions with other traits in scope. A
%% `(def m ...)` entry declares a default method, a bare `(m ((x a) ...) -> R)` entry a required one.
%% True for the two definition heads a `(trait ...)` body may use to introduce a default method. A trait method
%% is always a member of the trait, so the private `def-` and `defun-local` heads are not among them. Module
%% flattening, the interface scanner, the CLI scanners, the self-test audit and Stage-0 all answer this same
%% question, so none of them ever reads an entry as a default method that Pass A then rejects.
xa_tr_trait_def_head_p(Hn) ->
    xa_str_in(xa_tr_base_name(Hn), "def", "defun").

%% Rejects a `def-` or `defun-local` entry in a trait body by name, instead of letting it fall through to the
%% bare-signature parser and be reported as a method called `def-`.
xa_tr_chk_trait_entry(M, Tdisp) ->
    case ((is_list(M) andalso M =/= []) andalso
        is_atom(al_car(M)) andalso
        (not al_null(al_car(M))) andalso
        al_truthy(xa_str_in(xa_tr_base_name(string:lowercase(al_str(al_car(M)))), "def-", "defun-local"))) of
        true -> error(("Trait error: trait " ++ (Tdisp ++ (" may not declare a private " ++ (al_str(al_car(M)) ++ " method; every method of a trait is a member of it, so a default method is written (def ...)")))));
        false -> true
    end.

xa_tr_parse_methods(Ms, Tdisp, Tp, Ctx, Seen, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Ms) andalso Ms =/= [])) of
            true -> error(("Trait error: malformed trait " ++ Tdisp));
            false -> _Pv = xa_tr_chk_trait_entry(al_car(Ms), Tdisp),
            Rec = case al_truthy(xa_tr_dmethod_p(al_car(Ms))) of
                true -> xa_tr_parse_dmethod(al_car(Ms), Tdisp, Tp);
                false -> xa_tr_parse_method(al_car(Ms), Tdisp, Tp)
            end,
            Mlow = al_nth(0, Rec),
            _Dup = case al_truthy(xa_sb_has_p(Mlow, Seen)) of
                true -> error(("Trait error: duplicate method " ++ (al_nth(1, Rec) ++ (" in trait " ++ Tdisp))));
                false -> true
            end,
            Hit = xa_avl_get(("m:" ++ Mlow), Ctx),
            _Col = case (Hit =:= nil orelse Hit =:= []) of
                true -> true;
                false -> error(("Trait error: method " ++ (al_nth(1, Rec) ++ (" of trait " ++ (Tdisp ++ (" collides with trait " ++ al_cdr(Hit)))))))
            end,
            xa_tr_parse_methods(al_cdr(Ms), Tdisp, Tp, Ctx, xa_avl_put(Mlow, true, Seen), al_cons(Rec, Acc))
        end
    end.

%% Registers each method of a trait in the global method-to-trait index.
xa_tr_add_methods(Recs, Tlow, Ctx) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> Ctx;
        false -> xa_tr_add_methods(al_cdr(Recs), Tlow, xa_avl_put(("m:" ++ al_nth(0, al_car(Recs))), Tlow, Ctx))
    end.

%% Fails closed when a trait method is not owned by the trait's own module: module flattening qualifies every
%% method of a trait declared inside `(module m ...)` with that module, so a record naming another module (or a
%% qualified method on an unqualified trait) could only come from a forged lowered form. A default method is
%% the one exception: module flattening puts the module prefix on the `def` keyword that heads its entry
%% rather than on the method name, so its name arrives unqualified and stays a plain global call name.
xa_tr_chk_method_mods(Recs, Tmod, Tdisp) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> true;
        false -> case (xa_tr_name_mod(al_nth(0, al_car(Recs))) =:= Tmod) of
            true -> xa_tr_chk_method_mods(al_cdr(Recs), Tmod, Tdisp);
            false -> case ((not al_null(xa_nth_safe(7, al_car(Recs)))) andalso
                al_null(xa_tr_name_mod(al_nth(0, al_car(Recs))))) of
                true -> xa_tr_chk_method_mods(al_cdr(Recs), Tmod, Tdisp);
                false -> error(("Trait error: method " ++ (al_nth(1, al_car(Recs)) ++ (" of trait " ++ (Tdisp ++ " is not owned by the module declaring the trait")))))
            end
        end
    end.

%% Bound on the supertrait closure walk, so a forged or future cyclic trait table stops instead of looping.
xa_tr_super_cap() ->
    256.

%% Tests whether a trait body entry is the `:super` keyword introducing the supertrait clause.
xa_tr_super_kw_p(X) ->
    (is_atom(X) andalso
        (not (X =:= nil orelse X =:= [])) andalso
        (string:lowercase(al_str(X)) =:= ":super")).

%% Splits an optional `:super <spec>` clause off a trait body, returning `(spec-entries . remaining-methods)`.
%% A single supertrait may be written `(Eq a)` and several `((Eq a) (Show a))`; the two are told apart by
%% whether the first element of the spec is the trait name or a nested clause.
xa_tr_split_super(Xs, Disp) ->
    case al_null(case (is_list(Xs) andalso Xs =/= []) of true -> xa_tr_super_kw_p(al_car(Xs)); false -> nil end) of
        true -> al_cons(nil, Xs);
        false ->
            _P = case al_pairp(al_cdr(Xs)) of
                true -> true;
                false -> error(("Trait error: trait " ++ (Disp ++ " declares :super with no supertrait")))
            end,
            Spec = al_nth(1, Xs),
            _S = case ((is_list(Spec) andalso Spec =/= []) andalso al_truthy(xa_proper_list_p(Spec))) of
                true -> true;
                false -> error(("Trait error: trait " ++ (Disp ++ " has a malformed :super clause")))
            end,
            Entries = case is_atom(al_car(Spec)) of
                true -> [Spec];
                false -> Spec
            end,
            al_cons(Entries, al_cdr(al_cdr(Xs)))
    end.

%% Validates one `(Super a)` entry of a `:super` clause into the supertrait's lowercase name: the name must be
%% a trait already declared (a module-qualified `m/Eq` included) and must be applied to the declaring trait's
%% own type parameter, so a supertrait can never constrain an unrelated type.
xa_tr_super_name(E, Disp, Tp, Low, Ctx) ->
    _Sh = case ((is_list(E) andalso E =/= []) andalso
        al_truthy(xa_proper_list_p(E)) andalso
        is_atom(al_car(E)) andalso
        (not al_null(al_car(E))) andalso
        al_pairp(al_cdr(E)) andalso
        al_null(al_cdr(al_cdr(E))) andalso
        is_atom(al_nth(1, E)) andalso
        (not al_null(al_nth(1, E)))) of
        true -> true;
        false -> error(("Trait error: trait " ++ (Disp ++ " has a malformed :super clause")))
    end,
    Sdisp = al_str(al_car(E)),
    Slow = string:lowercase(Sdisp),
    _Tv = case (string:lowercase(al_str(al_nth(1, E))) =:= Tp) of
        true -> true;
        false -> error(("Trait error: supertrait " ++ (Sdisp ++ (" of trait " ++ (Disp ++ (" must be applied to the type parameter " ++ Tp))))))
    end,
    _Self = case (Slow =:= Low) of
        true -> error(("Trait error: trait " ++ (Disp ++ " is its own supertrait")));
        false -> true
    end,
    _K = case al_truthy(xa_sb_has_p(("t:" ++ Slow), Ctx)) of
        true -> true;
        false -> error(("Trait error: unknown supertrait " ++ (Sdisp ++ (" of trait " ++ Disp))))
    end,
    _Cy = case al_truthy(xa_tr_eff_member_p(Low, xa_tr_all_supers(Slow, Ctx))) of
        true -> error(("Trait error: supertrait cycle between " ++ (Disp ++ (" and " ++ Sdisp))));
        false -> true
    end,
    Slow.

%% Validates every entry of a `:super` clause, dropping a repeated supertrait.
xa_tr_super_names(Es, Disp, Tp, Low, Ctx, Acc) ->
    case al_null((is_list(Es) andalso Es =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            S = xa_tr_super_name(al_car(Es), Disp, Tp, Low, Ctx),
            xa_tr_super_names(
                al_cdr(Es),
                Disp,
                Tp,
                Low,
                Ctx,
                case al_truthy(xa_tr_eff_member_p(S, Acc)) of
                    true -> Acc;
                    false -> al_cons(S, Acc)
                end
            )
    end.

%% Direct supertraits recorded for one trait, nil for a trait with none and for one seeded from a sibling
%% interface (the XIF1 metadata carries no supertrait slot, so a seeded trait is read as having none).
xa_tr_supers_of(Tlow, Ctx) ->
    H = xa_avl_get(("t:" ++ Tlow), Ctx),
    case (H =:= nil orelse H =:= []) of
        true -> nil;
        false -> xa_nth_safe(3, al_cdr(H))
    end.

%% Breadth-first supertrait closure of a work list, each trait visited once and the walk bounded.
xa_tr_super_close(Work, Ctx, Seen, Acc, N) ->
    case (al_null((is_list(Work) andalso Work =/= [])) orelse (N > xa_tr_super_cap())) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_sb_has_p(al_car(Work), Seen)) of
            true -> xa_tr_super_close(al_cdr(Work), Ctx, Seen, Acc, (N + 1));
            false -> xa_tr_super_close(
                xa_append_fast(al_cdr(Work), xa_tr_supers_of(al_car(Work), Ctx)),
                Ctx,
                xa_avl_put(al_car(Work), true, Seen),
                al_cons(al_car(Work), Acc),
                (N + 1)
            )
        end
    end.

%% Every supertrait of one trait, transitively and without the trait itself: the constraints a `(a Ord)` bound
%% implies and the impls an `(impl (Ord T) ...)` must find for `T`.
xa_tr_all_supers(Tlow, Ctx) ->
    xa_tr_super_close(xa_tr_supers_of(Tlow, Ctx), Ctx, xa_avl_put(Tlow, true, nil), nil, 0).

%% Display name of a declared trait, falling back to its lowercase name for one seeded without a record.
xa_tr_trait_disp(Tlow, Ctx) ->
    H = xa_avl_get(("t:" ++ Tlow), Ctx),
    case (H =:= nil orelse H =:= []) of
        true -> Tlow;
        false -> al_nth(0, al_cdr(H))
    end.

%% Validates one `(trait (Name a) [:super ...] (method ...) ...)` declaration into the shared trait table.
xa_tr_add_trait(F, Ctx) ->
    Hdr = case al_pairp(al_cdr(F)) of
        true -> al_nth(1, F);
        false -> nil
    end,
    _Sh = case (al_truthy(xa_proper_list_p(F)) andalso
        (is_list(Hdr) andalso Hdr =/= []) andalso
        al_truthy(xa_proper_list_p(Hdr)) andalso
        is_atom(al_car(Hdr))) of
        true -> true;
        false -> error("Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...)")
    end,
    Disp = al_str(al_car(Hdr)),
    Low = string:lowercase(Disp),
    Tps = al_cdr(Hdr),
    _Np = case ((is_list(Tps) andalso Tps =/= []) andalso al_null(al_cdr(Tps)) andalso is_atom(al_car(Tps))) of
        true -> true;
        false -> error(("Trait error: trait " ++ (Disp ++ " expects exactly 1 type parameter")))
    end,
    _Eff = case al_truthy(xa_sym_bang_p(al_car(Tps))) of
        true -> error(("Trait error: effect parameters are not supported in the header of trait " ++ Disp));
        false -> true
    end,
    Tpraw = al_str(al_car(Tps)),
    Tp = string:lowercase(Tpraw),
    _Tpok = case (al_truthy(xa_prim_type_name_p(Tp)) orelse (string_find(Tpraw, "/", 0) >= 0)) of
        true -> error(("Trait error: invalid type parameter " ++ (Tpraw ++ (" in trait " ++ Disp))));
        false -> true
    end,
    _Nmok = case (al_truthy(xa_builtin_type_name_p(xa_tr_base_name(Low))) orelse
        al_null(xa_tr_qual_name_ok_p(Low))) of
        true -> error(("Trait error: invalid trait name " ++ Disp));
        false -> true
    end,
    _Dup = case al_truthy(xa_sb_has_p(("t:" ++ Low), Ctx)) of
        true -> error(("Trait error: duplicate trait " ++ Disp));
        false -> true
    end,
    Sp = xa_tr_split_super(al_cdr(al_cdr(F)), Disp),
    Supers = xa_tr_super_names(al_car(Sp), Disp, Tp, Low, Ctx, nil),
    Ms = al_cdr(Sp),
    _M0 = case (is_list(Ms) andalso Ms =/= []) of
        true -> true;
        false -> error(("Trait error: trait " ++ (Disp ++ " declares no methods")))
    end,
    Recs = xa_tr_exp_recs(xa_tr_parse_methods(Ms, Disp, Tp, Ctx, nil, nil), Tp, Ctx, nil),
    _Mm = xa_tr_chk_method_mods(Recs, xa_tr_name_mod(Low), Disp),
    Ctx1 = xa_avl_put(("t:" ++ Low), [Disp, Tp, Recs, Supers], Ctx),
    xa_tr_add_methods(Recs, Low, Ctx1).

%% Records a struct or variant field accessor so monomorphization can infer the type it reads back (after alias
%% expansion, the owner's type parameters `tvs` shadowing aliases of the same name).
xa_tr_add_fields(Owner, Fields, Tvs, Ctx) ->
    case al_null((is_list(Fields) andalso Fields =/= [])) of
        true -> Ctx;
        false ->
            Fl = al_car(Fields),
            Fname = case is_atom(Fl) of
                true -> string:lowercase(al_str(Fl));
                false -> case ((is_list(Fl) andalso Fl =/= []) andalso is_atom(al_car(Fl))) of
                    true -> string:lowercase(al_str(al_car(Fl)));
                    false -> nil
                end
            end,
            Fty = case ((is_list(Fl) andalso Fl =/= []) andalso al_pairp(al_cdr(Fl))) of
                true -> xa_tr_exp_ty(al_nth(1, Fl), Tvs, Ctx);
                false -> nil
            end,
            Ctx1 = case (Fname =:= nil orelse Fname =:= []) of
                true -> Ctx;
                false -> xa_avl_put(("acc:" ++ (Owner ++ ("-" ++ Fname))), Fty, Ctx)
            end,
            xa_tr_add_fields(Owner, al_cdr(Fields), Tvs, Ctx1)
    end.

%% Records every ADT variant constructor and its accessors under the owning data type.
xa_tr_add_variants(Tlow, Vars, Tvs, Ctx) ->
    case al_null((is_list(Vars) andalso Vars =/= [])) of
        true -> Ctx;
        false ->
            V = al_car(Vars),
            Vlow = case is_atom(V) of
                true -> string:lowercase(al_str(V));
                false -> case ((is_list(V) andalso V =/= []) andalso is_atom(al_car(V))) of
                    true -> string:lowercase(al_str(al_car(V)));
                    false -> nil
                end
            end,
            Ctx1 = case (Vlow =:= nil orelse Vlow =:= []) of
                true -> Ctx;
                false -> xa_avl_put(("var:" ++ Vlow), Tlow, Ctx)
            end,
            Ctx2 = case (al_truthy(Vlow) andalso (is_list(V) andalso V =/= [])) of
                true -> xa_tr_add_fields(Vlow, al_cdr(V), Tvs, Ctx1);
                false -> Ctx1
            end,
            xa_tr_add_variants(Tlow, al_cdr(Vars), Tvs, Ctx2)
    end.

%% Display name of a user type header, or nil when the header is malformed.
xa_tr_hdr_disp(Hdr) ->
    case (Hdr =:= nil orelse Hdr =:= []) of
        true -> nil;
        false -> case is_atom(Hdr) of
            true -> al_str(Hdr);
            false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr))) of
                true -> al_str(al_car(Hdr));
                false -> nil
            end
        end
    end.

%% Collects every user type name, constructor and accessor a trait impl or type inference may name.
xa_tr_collect_types(Forms, Ctx) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Ctx;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    Disp = xa_tr_hdr_disp(al_nth(1, F)),
                    case (al_truthy(Disp) andalso ((Hn =:= "struct") orelse (Hn =:= "defstruct"))) of
                        true -> Low = string:lowercase(Disp),
                        Tvs = xa_tr_hdr_tvs(
                            case al_pairp(al_nth(1, F)) of
                                true -> al_cdr(al_nth(1, F));
                                false -> nil
                            end,
                            nil
                        ),
                        C1 = xa_avl_put(("ty:" ++ Low), Disp, Ctx),
                        C2 = xa_avl_put(("tyn:" ++ Low), xa_list_len(Tvs), xa_avl_put(("mk:make-" ++ Low), Low, C1)),
                        xa_tr_collect_types(al_cdr(Forms), xa_tr_add_fields(Low, al_cdr(al_cdr(F)), Tvs, C2));
                        false -> case (al_truthy(Disp) andalso (Hn =:= "data")) of
                            true -> Low_1 = string:lowercase(Disp),
                            Tvs_1 = xa_tr_hdr_tvs(
                                case al_pairp(al_nth(1, F)) of
                                    true -> al_cdr(al_nth(1, F));
                                    false -> nil
                                end,
                                nil
                            ),
                            C1_1 = xa_avl_put(("tyn:" ++ Low_1), xa_list_len(Tvs_1), xa_avl_put(("ty:" ++ Low_1), Disp, Ctx)),
                            xa_tr_collect_types(al_cdr(Forms), xa_tr_add_variants(Low_1, al_cdr(al_cdr(F)), Tvs_1, C1_1));
                            false -> case ((Hn =:= "__xa_struct_meta") andalso is_list(al_nth(1, F))) of
                                true -> Low_2 = string:lowercase(al_nth(1, F)),
                                xa_tr_collect_types(
                                    al_cdr(Forms),
                                    xa_avl_put(("mk:make-" ++ Low_2), Low_2, xa_avl_put(("ty:" ++ Low_2), Low_2, Ctx))
                                );
                                false -> case ((Hn =:= "__xa_data_meta") andalso is_list(al_nth(1, F))) of
                                    true -> Low_3 = string:lowercase(al_nth(1, F)),
                                    xa_tr_collect_types(al_cdr(Forms), xa_avl_put(("ty:" ++ Low_3), Low_3, Ctx));
                                    false -> xa_tr_collect_types(al_cdr(Forms), Ctx)
                                end
                            end
                        end
                    end;
                false -> xa_tr_collect_types(al_cdr(Forms), Ctx)
            end
    end.

%% Collects and validates every `(trait ...)` declaration of the program.
xa_tr_collect_traits(Forms, Ctx) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Ctx;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (string:lowercase(al_str(al_car(F))) =:= "trait")) of
                true -> xa_tr_collect_traits(al_cdr(Forms), xa_tr_add_trait(F, Ctx));
                false -> xa_tr_collect_traits(al_cdr(Forms), Ctx)
            end
    end.

%% Display name of an impl target type, falling back to the lowercase name for primitives.
xa_tr_type_disp(Tylow, Ctx) ->
    Hit = case (Tylow =:= nil orelse Tylow =:= []) of
        true -> nil;
        false -> xa_avl_get(("ty:" ++ Tylow), Ctx)
    end,
    case (Hit =:= nil orelse Hit =:= []) of
        true ->
            case (Tylow =:= nil orelse Tylow =:= []) of
                true -> "?";
                false -> Tylow
            end;
        false -> al_cdr(Hit)
    end.

%% Looks up one declared method of a trait by its lowercase name.
xa_tr_find_method(Recs, Mlow) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Recs)) =:= Mlow) of
            true -> al_car(Recs);
            false -> case (xa_tr_base_name(al_nth(0, al_car(Recs))) =:= xa_tr_base_name(Mlow)) of
                true -> al_car(Recs);
                false -> xa_tr_find_method(al_cdr(Recs), Mlow)
            end
        end
    end.

%% Validates that an impl method's declared parameters match the trait signature at the target type, both sides
%% compared after type alias expansion.
xa_tr_chk_params(Ips, Tps, Tp, Tysym, Mdisp, Tdisp, Tydisp, I, Ctx) ->
    case ((Ips =:= nil orelse Ips =:= []) andalso (Tps =:= nil orelse Tps =:= [])) of
        true -> true;
        false -> case ((Ips =:= nil orelse Ips =:= []) orelse (Tps =:= nil orelse Tps =:= [])) of
            true -> error(("Impl error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ (" for " ++ (Tydisp ++ " has the wrong parameter count")))))));
            false -> Ip = al_car(Ips),
            Want = xa_tr_subst_tp(al_cdr(al_car(Tps)), Tp, Tysym),
            _Sh = case ((is_list(Ip) andalso Ip =/= []) andalso
                al_truthy(xa_proper_list_p(Ip)) andalso
                is_atom(al_car(Ip)) andalso
                al_pairp(al_cdr(Ip))) of
                true -> true;
                false -> error(("Impl error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ (" for " ++ (Tydisp ++ " requires typed parameters")))))))
            end,
            _Ty = case (xa_tr_ty_key(xa_tr_exp_ty(al_nth(1, Ip), nil, Ctx)) =:= xa_tr_ty_key(Want)) of
                true -> true;
                false -> error(("Impl error: parameter " ++ (al_str(al_car(Ip)) ++ (" of method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ (" for " ++ (Tydisp ++ (" must have type " ++ xa_tr_ty_show(Want)))))))))))
            end,
            xa_tr_chk_params(al_cdr(Ips), al_cdr(Tps), Tp, Tysym, Mdisp, Tdisp, Tydisp, (I + 1), Ctx)
        end
    end.

%% Generated name of one lowered impl method: the shared `__xat_impl_` contract for a concrete target, or the
%% `__xat_bimpl_` template name when `hps` names the type parameters of a parameterized impl.
xa_tr_method_sym(Tlow, Tycomp, Mlow, Hps) ->
    al_sym(case (Hps =:= nil orelse Hps =:= []) of
    true -> xa_tr_impl_name_c(Tlow, Tycomp, Mlow);
    false -> xa_tr_bimpl_name(Tlow, Tycomp, Mlow)
end).

%% Header of one lowered impl method: the bare helper name, or a constrained generic header over the type
%% parameters of a parameterized impl.
xa_tr_method_hdr(Nm, Hps) ->
    case (Hps =:= nil orelse Hps =:= []) of
        true -> Nm;
        false -> al_cons(Nm, Hps)
    end.

%% Lowers one impl method `def` to its mangled definition after checking it against the trait signature.
xa_tr_lower_method(D, Trec, Tlow, Tdisp, Tycomp, Tydisp, Tysym, Hps, Seen, Ctx) ->
    _Sh = case ((is_list(D) andalso D =/= []) andalso
        is_atom(al_car(D)) andalso
        al_truthy(xa_proper_list_p(D)) andalso
        al_truthy(xa_str_in(string:lowercase(al_str(al_car(D))), "def", "defun")) andalso
        al_pairp(al_cdr(D)) andalso
        is_atom(al_nth(1, D)) andalso
        al_pairp(al_cdr(al_cdr(D)))) of
        true -> true;
        false -> error(("Impl error: expected (def method ((x T) ...) -> R body) in impl of trait " ++ (Tdisp ++ (" for " ++ Tydisp))))
    end,
    Mdisp = al_str(al_nth(1, D)),
    Mlow0 = string:lowercase(Mdisp),
    Tp = al_nth(1, Trec),
    Mrec = xa_tr_find_method(al_nth(2, Trec), Mlow0),
    Mlow = case (Mrec =:= nil orelse Mrec =:= []) of
        true -> Mlow0;
        false -> al_nth(0, Mrec)
    end,
    _Known = case (Mrec =:= nil orelse Mrec =:= []) of
        true -> error(("Impl error: trait " ++ (Tdisp ++ (" has no method " ++ Mdisp))));
        false -> true
    end,
    _Dup = case al_truthy(xa_sb_has_p(Mlow, Seen)) of
        true -> error(("Impl error: duplicate method " ++ (Mdisp ++ (" in impl of trait " ++ (Tdisp ++ (" for " ++ Tydisp))))));
        false -> true
    end,
    Ips = al_nth(2, D),
    Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(D)))),
    Hasret = al_nth(0, Sig),
    Rawret = al_nth(1, Sig),
    Hascap = al_nth(2, Sig),
    Rawcap = al_nth(3, Sig),
    Body = al_nth(4, Sig),
    _R = case al_truthy(Hasret) of
        true -> true;
        false -> error(("Impl error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ (" for " ++ (Tydisp ++ " must declare a return type")))))))
    end,
    _B = case (is_list(Body) andalso Body =/= []) of
        true -> true;
        false -> error(("Impl error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ (" for " ++ (Tydisp ++ " has no body")))))))
    end,
    _Res = case al_truthy(xa_tr_params_bind_result_p(Ips)) of
        true -> error(("Impl error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ (" for " ++ (Tydisp ++ " may not name a parameter result (result names the return value in contracts)")))))));
        false -> true
    end,
    _P = xa_tr_chk_params(Ips, al_nth(2, Mrec), Tp, Tysym, Mdisp, Tdisp, Tydisp, 0, Ctx),
    Want = xa_tr_subst_tp(al_nth(3, Mrec), Tp, Tysym),
    _Rt = case (xa_tr_ty_key(xa_tr_exp_ty(Rawret, nil, Ctx)) =:= xa_tr_ty_key(Want)) of
        true -> true;
        false -> error(("Impl error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ (" for " ++ (Tydisp ++ (" must return " ++ xa_tr_ty_show(Want)))))))))
    end,
    _Ef = case al_truthy(xa_tr_eff_same_p(xa_tr_norm_effs(Hascap, Rawcap), al_nth(4, Mrec))) of
        true -> true;
        false -> error(("Impl error: method " ++ (Mdisp ++ (" of trait " ++ (Tdisp ++ (" for " ++ (Tydisp ++ " declares effects that differ from the trait")))))))
    end,
    Nm = xa_tr_method_sym(Tlow, Tycomp, Mlow, Hps),
    Tctr = xa_tr_carry_ctrs(xa_nth_safe(6, Mrec), xa_tr_ctr_binds(al_nth(2, Mrec), Ips, nil), nil),
    Body2 = xa_append_fast(Tctr, Body),
    Tail = case al_truthy(Hascap) of
        true -> al_cons(Rawcap, Body2);
        false -> Body2
    end,
    [Mlow | [def | [xa_tr_method_hdr(Nm, Hps) | [Ips | ['->' | al_cons(Rawret, Tail)]]]]].

%% Positional `let` bindings carrying a trait method's parameters onto one impl's: `(x n)` binds the trait's name
%% `x` to the impl parameter `n` in the same slot. Slots whose names agree, and `result`, need no binding.
xa_tr_ctr_binds(Tps, Ips, Acc) ->
    case (al_null((is_list(Tps) andalso Tps =/= [])) orelse al_null((is_list(Ips) andalso Ips =/= []))) of
        true -> lists:reverse(Acc);
        false ->
            Tn = al_car(al_car(Tps)),
            Ip = al_car(Ips),
            In = case ((is_list(Ip) andalso Ip =/= []) andalso is_atom(al_car(Ip)) andalso (not al_null(al_car(Ip)))) of
                true -> al_car(Ip);
                false -> nil
            end,
            xa_tr_ctr_binds(
                al_cdr(Tps),
                al_cdr(Ips),
                case ((In =:= nil orelse In =:= []) orelse
                    (Tn =:= nil orelse Tn =:= []) orelse
                    (Tn =:= string:lowercase(al_str(In))) orelse
                    (Tn =:= "result")) of
                    true -> Acc;
                    false -> al_cons([al_sym(Tn), In], Acc)
                end
            )
    end.

%% Pushes the reversed prefix back onto a list tail, rebuilding a list in source order.
xa_tr_rev_onto(Acc, Tail) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> Tail;
        false -> xa_tr_rev_onto(al_cdr(Acc), al_cons(al_car(Acc), Tail))
    end.

%% Wraps every predicate of one contract clause in the `let` of `binds`.
xa_tr_wrap_preds(Ps, Binds, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false -> xa_tr_wrap_preds(al_cdr(Ps), Binds, al_cons(['let', Binds, al_car(Ps)], Acc))
    end.

%% The `requires`/`ensures` clauses of a trait method carried onto one impl, in declaration order, every predicate
%% in scope of the trait's parameter names bound to the impl's: capture-free by construction (a local binder of the
%% contract shadows nothing it should not), the meaning alien-lean's capture-avoiding substitution gives the same
%% contract. They precede the impl's own contracts in its lowered body, so `--check-contracts` checks every impl
%% against the trait; a `decreases` clause only describes the trait and is skipped.
xa_tr_carry_ctrs(Cs, Binds, Acc) ->
    case al_null((is_list(Cs) andalso Cs =/= [])) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_str_in(string:lowercase(al_str(al_car(al_car(Cs)))), "requires", "ensures")) of
            true -> xa_tr_carry_ctrs(
                al_cdr(Cs),
                Binds,
                al_cons(case (Binds =:= nil orelse Binds =:= []) of
                    true -> al_car(Cs);
                    false -> al_cons(al_car(al_car(Cs)), xa_tr_wrap_preds(al_cdr(al_car(Cs)), Binds, nil))
                end, Acc)
            );
            false -> xa_tr_carry_ctrs(al_cdr(Cs), Binds, Acc)
        end
    end.

%% Lowers each method of one impl, returning `(lowered-defs . implemented-method-set)`.
xa_tr_lower_methods(Ds, Trec, Tlow, Tdisp, Tycomp, Tydisp, Tysym, Hps, Seen, Acc, Ctx) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> al_cons(lists:reverse(Acc), Seen);
        false ->
            R = xa_tr_lower_method(al_car(Ds), Trec, Tlow, Tdisp, Tycomp, Tydisp, Tysym, Hps, Seen, Ctx),
            xa_tr_lower_methods(
                al_cdr(Ds),
                Trec,
                Tlow,
                Tdisp,
                Tycomp,
                Tydisp,
                Tysym,
                Hps,
                xa_avl_put(al_car(R), true, Seen),
                al_cons(al_cdr(R), Acc),
                Ctx
            )
    end.

%% Typed parameters of an inherited default method at one impl's target type: the trait's own parameter names
%% keep their spelling, so the default body binds exactly the names it was written against.
xa_tr_default_params(Ps, Tp, Tysym, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_tr_default_params(
                al_cdr(Ps),
                Tp,
                Tysym,
                al_cons([al_sym(al_car(al_car(Ps))), xa_tr_subst_tp(al_cdr(al_car(Ps)), Tp, Tysym)], Acc)
            )
    end.

%% Substitutes the trait's type parameter `tp` with one impl's target type inside every type annotation of an
%% inherited default method body. Module flattening already qualified the body's member references when the
%% trait was declared inside `(module m ...)` (`xa-mod-rw-trait-method` rewrites a default entry exactly as an
%% impl method), so nothing here touches a call head, a binder name or quoted data: re-qualifying them here
%% renamed the `cmp` of `(let ((cmp ...)) ...)` into a module member and unbound the body's own local.
xa_tr_dm_subst(Xs, Tp, Tysym) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> Xs;
        false -> xa_tr_dm_list(Xs, Tp, Tysym, nil)
    end.

%% Rewrites each element of a form's spine, preserving a dotted tail.
xa_tr_dm_list(Xs, Tp, Tysym, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
            true -> xa_tr_rev_onto(Acc, Xs);
            false -> xa_tr_dm_list(al_cdr(Xs), Tp, Tysym, al_cons(xa_tr_dm_expr(al_car(Xs), Tp, Tysym), Acc))
        end
    end.

%% Rewrites one expression, descending into the binding forms that carry type annotations and stopping at
%% quoted data.
xa_tr_dm_expr(X, Tp, Tysym) ->
    case al_null((is_list(X) andalso X =/= [])) of
        true -> X;
        false ->
            Hn = case is_atom(al_car(X)) of
                true -> string:lowercase(al_str(al_car(X)));
                false -> nil
            end,
            case (Hn =:= nil orelse Hn =:= []) of
                true -> xa_tr_dm_list(X, Tp, Tysym, nil);
                false -> case al_truthy(xa_str_in(Hn, "quote", "quasiquote", "__xa_vec_lit")) of
                    true -> X;
                    false -> case (al_truthy(xa_str_in(Hn, "let", "let*", "par-let")) andalso
                        al_pairp(al_cdr(X)) andalso
                        al_pairp(al_nth(1, X))) of
                        true -> [al_car(X) | al_cons(xa_tr_dm_bnds(al_nth(1, X), Tp, Tysym, nil), xa_tr_dm_list(al_cdr(al_cdr(X)), Tp, Tysym, nil))];
                        false -> case ((Hn =:= "lambda") andalso al_pairp(al_cdr(X))) of
                            true -> xa_tr_dm_lambda(X, Tp, Tysym);
                            false -> case (al_truthy(xa_str_in(Hn, "bind", "mv-let")) andalso
                                al_pairp(al_cdr(X)) andalso
                                al_pairp(al_cdr(al_cdr(X)))) of
                                true -> [al_car(X) | al_cons(xa_tr_dm_binders(al_nth(1, X), Tp, Tysym, nil), xa_tr_dm_list(al_cdr(al_cdr(X)), Tp, Tysym, nil))];
                                false -> xa_tr_dm_list(X, Tp, Tysym, nil)
                            end
                        end
                    end
                end
            end
    end.

%% Rewrites one `let`/`let*`/`par-let` binding list: a typed `((x T) init)` binder substitutes `T` and every
%% initializer is rewritten, while the binder's own name is left exactly as written.
xa_tr_dm_bnds(Bs, Tp, Tysym, Acc) ->
    case al_null((is_list(Bs) andalso Bs =/= [])) of
        true -> lists:reverse(Acc);
        false -> xa_tr_dm_bnds(al_cdr(Bs), Tp, Tysym, al_cons(xa_tr_dm_bnd(al_car(Bs), Tp, Tysym), Acc))
    end.

%% Rewrites one binding entry's binder and initializer.
xa_tr_dm_bnd(B, Tp, Tysym) ->
    case al_null((is_list(B) andalso B =/= [])) of
        true -> B;
        false -> al_cons(xa_tr_dm_binder(al_car(B), Tp, Tysym), xa_tr_dm_list(al_cdr(B), Tp, Tysym, nil))
    end.

%% Rewrites one binder: `(x T)` and `(x T pred)` substitute `T` (and rewrite the refinement predicate); a bare
%% `x` is a value name and is never substituted, so a local spelled like the type parameter keeps its name.
xa_tr_dm_binder(V, Tp, Tysym) ->
    case ((is_list(V) andalso V =/= []) andalso al_pairp(al_cdr(V))) of
        true -> [al_car(V) | al_cons(xa_tr_subst_tp(al_nth(1, V), Tp, Tysym), xa_tr_dm_list(al_cdr(al_cdr(V)), Tp, Tysym, nil))];
        false -> V
    end.

%% Rewrites a typed binder list (`lambda` parameters, `bind` and `mv-let` binders).
xa_tr_dm_binders(Ps, Tp, Tysym, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> xa_tr_rev_onto(Acc, Ps);
            false -> xa_tr_dm_binders(al_cdr(Ps), Tp, Tysym, al_cons(xa_tr_dm_binder(al_car(Ps), Tp, Tysym), Acc))
        end
    end.

%% Rewrites a nested `lambda`: its typed parameters, then its optional `-> R` return annotation and body.
xa_tr_dm_lambda(X, Tp, Tysym) ->
    [al_car(X) | al_cons(xa_tr_dm_binders(al_nth(1, X), Tp, Tysym, nil), xa_tr_dm_lam_rest(al_cdr(al_cdr(X)), Tp, Tysym))].

%% Rewrites a lambda's optional `-> R` return annotation and then everything after it.
xa_tr_dm_lam_rest(Rest, Tp, Tysym) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso
        is_atom(al_car(Rest)) andalso
        (al_str(al_car(Rest)) =:= "->") andalso
        al_pairp(al_cdr(Rest))) of
        true -> [al_car(Rest) | al_cons(xa_tr_subst_tp(al_nth(1, Rest), Tp, Tysym), xa_tr_dm_list(al_cdr(al_cdr(Rest)), Tp, Tysym, nil))];
        false -> xa_tr_dm_list(Rest, Tp, Tysym, nil)
    end.

%% Capability clause of an inherited default method, or nil when the trait declares it pure: the clause a `def`
%% takes, which names no capability at all for a pure method.
xa_tr_default_caps(Effs) ->
    case (Effs =:= nil orelse Effs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Effs)) of
            true -> al_sym(al_car(Effs));
            false -> xa_tr_syms(Effs, nil)
        end
    end.

%% Builds the lowered definition one impl inherits for a defaulted trait method it omits: the trait's own
%% parameter names, signature, contracts and body at the impl's target type, under the impl helper name of the
%% shared naming contract. Every parameter is concrete there, so Pass B resolves the sibling and supertrait
%% method calls of the body to the target's own impls and the inherited method dispatches no more than a
%% written one. The trait's `requires`/`ensures`/`decreases` clauses travel with the body, exactly as
%% `xa-tr-lower-method` carries them onto a written impl method, and the trait's type parameter is substituted
%% through every type annotation the body declares.
xa_tr_default_def(Mrec, Tlow, Tp, Tycomp, Tysym, Hps, Ctx) ->
    Nm = xa_tr_method_sym(Tlow, Tycomp, al_nth(0, Mrec), Hps),
    Ps = xa_tr_default_params(al_nth(2, Mrec), Tp, Tysym, nil),
    Ret = xa_tr_subst_tp(al_nth(3, Mrec), Tp, Tysym),
    Cap = xa_tr_default_caps(al_nth(4, Mrec)),
    Ctrs = xa_tr_dm_subst(xa_tr_carry_ctrs(xa_nth_safe(6, Mrec), nil, nil), Tp, Tysym),
    Body = xa_tr_dm_subst(al_nth(7, Mrec), Tp, Tysym),
    Body2 = xa_append_fast(Ctrs, Body),
    Tail = case (Cap =:= nil orelse Cap =:= []) of
        true -> Body2;
        false -> al_cons(Cap, Body2)
    end,
    [def | [xa_tr_method_hdr(Nm, Hps) | [Ps | ['->' | al_cons(Ret, Tail)]]]].

%% Fails closed when an impl leaves a required trait method unimplemented, and generates the inherited
%% definition of every defaulted method it omits.
xa_tr_inherit_methods(Recs, Seen, Tlow, Tp, Tdisp, Tycomp, Tydisp, Tysym, Hps, Ctx, Acc) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_sb_has_p(al_nth(0, al_car(Recs)), Seen)) of
            true -> xa_tr_inherit_methods(al_cdr(Recs), Seen, Tlow, Tp, Tdisp, Tycomp, Tydisp, Tysym, Hps, Ctx, Acc);
            false -> case al_null(xa_nth_safe(7, al_car(Recs))) of
                true -> error(("Impl error: impl of trait " ++ (Tdisp ++ (" for " ++ (Tydisp ++ (" is missing method " ++ al_nth(1, al_car(Recs))))))));
                false -> xa_tr_inherit_methods(
                    al_cdr(Recs),
                    Seen,
                    Tlow,
                    Tp,
                    Tdisp,
                    Tycomp,
                    Tydisp,
                    Tysym,
                    Hps,
                    Ctx,
                    al_cons(xa_tr_default_def(al_car(Recs), Tlow, Tp, Tycomp, Tysym, Hps, Ctx), Acc)
                )
            end
        end
    end.

%% Fail-closed backstop for the naming contract: rejects two distinct `(trait, type, method)` triples that would
%% generate one `__xat_impl_` name. The z-encoding of `xa-tr-zenc` is injective, so `(impl (Ord A-B) ...)` and
%% `(impl (Ord A_B) ...)` lower to `__xat_impl_ord_az2db_cmp` and `__xat_impl_ord_az5fb_cmp` and this never fires;
%% it keeps a later generated `def` from silently answering both dispatch sites should the encoding ever regress.
xa_tr_chk_impl_name_uniq(Mangled, Owner, Ctx) ->
    Prev = xa_avl_get(("mn:" ++ Mangled), Ctx),
    case ((Prev =:= nil orelse Prev =:= []) orelse (al_cdr(Prev) =:= Owner)) of
        true -> xa_avl_put(("mn:" ++ Mangled), Owner, Ctx);
        false -> error(("Impl error: trait impl methods " ++ (al_cdr(Prev) ++ (" and " ++ (Owner ++ (" both generate " ++ (Mangled ++ "; rename one so the generated names stay distinct")))))))
    end.

%% Binds each of a trait's methods for one impl target to its generated helper name, checking first that no
%% other impl method already claims that name.
xa_tr_reg_impl_methods(Recs, Tlow, Tyident, Tycomp, Ctx) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> Ctx;
        false ->
            M = al_nth(0, al_car(Recs)),
            Owner = (Tlow ++ ("|" ++ (Tyident ++ ("|" ++ M)))),
            Mangled = xa_tr_impl_name_c(Tlow, Tycomp, M),
            Ctx1 = xa_tr_chk_impl_name_uniq(Mangled, Owner, Ctx),
            xa_tr_reg_impl_methods(
                al_cdr(Recs),
                Tlow,
                Tyident,
                Tycomp,
                xa_avl_put(("im:" ++ Owner), Mangled, Ctx1)
            )
    end.

%% Records one impl of the program for the supertrait check that runs once the whole top level is lowered.
xa_tr_note_impl(Tlow, Tdisp, Tysym, Tydisp, Pat, Ctx) ->
    xa_avl_put(" ?impls", al_cons([Tlow, Tdisp, Tysym, Tydisp, Pat], xa_tr_impl_notes(Ctx)), Ctx).

%% The impl records noted so far, in reverse declaration order.
xa_tr_impl_notes(Ctx) ->
    H = xa_avl_get(" ?impls", Ctx),
    case (H =:= nil orelse H =:= []) of
        true -> nil;
        false -> al_cdr(H)
    end.

%% Validates one `(impl (Trait Type) (def method ...) ...)` and returns `(lowered-defs . ctx)`. The target is a
%% named type: a structured one such as `(list i64)` is implemented through a parameterized impl of its
%% constructor (`xa-tr-lower-pimpl`), which keeps one impl per trait and constructor and so keeps coherence
%% decidable without an overlap search.
xa_tr_lower_impl(F, Ctx) ->
    Hdr = case al_pairp(al_cdr(F)) of
        true -> al_nth(1, F);
        false -> nil
    end,
    _Sh = case (al_truthy(xa_proper_list_p(F)) andalso
        (is_list(Hdr) andalso Hdr =/= []) andalso
        al_truthy(xa_proper_list_p(Hdr)) andalso
        is_atom(al_car(Hdr)) andalso
        al_pairp(al_cdr(Hdr)) andalso
        al_null(al_cdr(al_cdr(Hdr)))) of
        true -> true;
        false -> error("Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)")
    end,
    Tdisp = al_str(al_car(Hdr)),
    Tlow = string:lowercase(Tdisp),
    Trhit = xa_avl_get(("t:" ++ Tlow), Ctx),
    _Tk = case (Trhit =:= nil orelse Trhit =:= []) of
        true -> error(("Impl error: unknown trait " ++ Tdisp));
        false -> true
    end,
    Trec = al_cdr(Trhit),
    Tysym = al_nth(1, Hdr),
    Tydisp = xa_tr_ty_show(Tysym),
    Tylow = xa_tr_tyname(Tysym),
    Tyhit = case (Tylow =:= nil orelse Tylow =:= []) of
        true -> nil;
        false -> xa_avl_get(("ty:" ++ Tylow), Ctx)
    end,
    _Tyk = case ((al_truthy(Tylow) andalso al_truthy(xa_tr_prim_type_p(Tylow))) orelse
        (not (Tyhit =:= nil orelse Tyhit =:= []))) of
        true -> true;
        false -> error(("Impl error: invalid target type " ++ (Tydisp ++ (" for trait " ++ (Tdisp ++ "; a structured target is implemented by (impl ((a Trait) ...) (Trait (C a ...)) ...)")))))
    end,
    Tycomp = xa_tr_zenc(Tylow),
    Ikey = ("i:" ++ (Tlow ++ ("|" ++ Tylow))),
    _Dup = case al_truthy(xa_sb_has_p(Ikey, Ctx)) of
        true -> error(("Impl error: duplicate impl of trait " ++ (Tdisp ++ (" for " ++ Tydisp))));
        false -> true
    end,
    Ds = al_cdr(al_cdr(F)),
    _D0 = case (is_list(Ds) andalso Ds =/= []) of
        true -> true;
        false -> error(("Impl error: impl of trait " ++ (Tdisp ++ (" for " ++ (Tydisp ++ " has no methods")))))
    end,
    Lr = xa_tr_lower_methods(Ds, Trec, Tlow, Tdisp, Tycomp, Tydisp, Tysym, nil, nil, nil, Ctx),
    Inh = xa_tr_inherit_methods(
        al_nth(2, Trec),
        al_cdr(Lr),
        Tlow,
        al_nth(1, Trec),
        Tdisp,
        Tycomp,
        Tydisp,
        Tysym,
        nil,
        Ctx,
        nil
    ),
    Ctx1 = xa_avl_put(Ikey, Tydisp, Ctx),
    al_cons(xa_append_fast(al_car(Lr), Inh), xa_tr_reg_impl_methods(
    al_nth(2, Trec),
    Tlow,
    Tylow,
    Tycomp,
    xa_tr_note_impl(
        Tlow,
        Tdisp,
        Tysym,
        Tydisp,
        nil,
        xa_tr_note_inherited(Inh, xa_tr_name_mod(Tlow), Ctx1)
    )
)).

%% Tests whether an `(impl ...)` form is parameterized: its second element is the trait application and its
%% first the type-parameter list, where a concrete impl already holds a method definition.
xa_tr_pimpl_form_p(F) ->
    (al_pairp(al_cdr(F)) andalso
        al_pairp(al_cdr(al_cdr(F))) andalso
        al_pairp(al_nth(1, F)) andalso
        al_pairp(al_nth(2, F)) andalso
        is_atom(al_car(al_nth(2, F))) andalso
        (not al_null(al_car(al_nth(2, F)))) andalso
        al_null(xa_str_in(string:lowercase(al_str(al_car(al_nth(2, F)))), "def", "defun"))).

%% Parses the type-parameter list of a parameterized impl into `((name Trait ...) ...)` in declaration order,
%% accepting a bare `a` for an unconstrained parameter and `(a Ord ...)` for a constrained one.
xa_tr_pimpl_tps(Xs, Disp, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
            true -> error(("Impl error: malformed type parameter list of impl of trait " ++ Disp));
            false -> P = al_car(Xs),
            S = case (is_atom(P) andalso (not (P =:= nil orelse P =:= []))) of
                true -> P;
                false -> case ((is_list(P) andalso P =/= []) andalso
                    al_truthy(xa_proper_list_p(P)) andalso
                    is_atom(al_car(P)) andalso
                    (not al_null(al_car(P)))) of
                    true -> al_car(P);
                    false -> error(("Impl error: malformed type parameter list of impl of trait " ++ Disp))
                end
            end,
            Nm = string:lowercase(al_str(S)),
            _V = case (al_truthy(xa_prim_type_name_p(Nm)) orelse
                al_truthy(xa_sym_bang_p(S)) orelse
                (string_find(al_str(S), "/", 0) >= 0) orelse
                al_truthy(xa_sb_has_p(Nm, Seen))) of
                true -> error(("Impl error: invalid type parameter " ++ (al_str(S) ++ (" of impl of trait " ++ Disp))));
                false -> true
            end,
            Ts = case (is_list(P) andalso P =/= []) of
                true -> xa_tr_cnames(al_cdr(P), ("impl of trait " ++ Disp), al_str(S), nil);
                false -> nil
            end,
            xa_tr_pimpl_tps(al_cdr(Xs), Disp, xa_avl_put(Nm, true, Seen), al_cons(al_cons(Nm, Ts), Acc))
        end
    end.

%% Header type parameters of the templates one parameterized impl lowers to, mirroring its own declaration.
xa_tr_pimpl_hps(Tps, Acc) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Tps),
            xa_tr_pimpl_hps(
                al_cdr(Tps),
                al_cons(case al_null(al_cdr(P)) of
                    true -> al_sym(al_car(P));
                    false -> al_cons(al_sym(al_car(P)), xa_tr_syms(al_cdr(P), nil))
                end, Acc)
            )
    end.

%% Lowercase names of the target arguments of a parameterized impl `(C a b)`, or nil when any argument is not a
%% distinct type parameter the impl declares: a blanket impl abstracts over its whole target, never over part.
xa_tr_targ_names(Xs, Tps, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case al_null((is_atom(al_car(Xs)) andalso (not al_null(al_car(Xs))))) of
                true -> nil;
                false -> Nm = string:lowercase(al_str(al_car(Xs))),
                case (al_null(xa_tr_cp_member_p(Nm, Tps)) orelse al_truthy(xa_sb_has_p(Nm, Seen))) of
                    true -> nil;
                    false -> xa_tr_targ_names(al_cdr(Xs), Tps, xa_avl_put(Nm, true, Seen), al_cons(Nm, Acc))
                end
            end
        end
    end.

%% Validates every constraint of a parameterized impl's type parameters against the declared traits.
xa_tr_chk_pimpl_tps(Tps, Disp, Ctx) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> true;
        false ->
            _C = xa_tr_chk_traits(al_cdr(al_car(Tps)), al_car(al_car(Tps)), ("impl of trait " ++ Disp), Ctx),
            xa_tr_chk_pimpl_tps(al_cdr(Tps), Disp, Ctx)
    end.

%% Validates one `(impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)` and returns
%% `(method-templates . ctx)`. Coherence is enforced here: one parameterized impl per trait and constructor,
%% and never alongside a concrete impl of the same trait for a target of that constructor.
xa_tr_lower_pimpl(F, Ctx) ->
    Tpsraw = al_nth(1, F),
    Hdr = al_nth(2, F),
    _Sh = case (al_truthy(xa_proper_list_p(F)) andalso
        al_truthy(xa_proper_list_p(Hdr)) andalso
        is_atom(al_car(Hdr)) andalso
        al_pairp(al_cdr(Hdr)) andalso
        al_null(al_cdr(al_cdr(Hdr)))) of
        true -> true;
        false -> error("Impl error: expected (impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)")
    end,
    Tdisp = al_str(al_car(Hdr)),
    Tlow = string:lowercase(Tdisp),
    Trhit = xa_avl_get(("t:" ++ Tlow), Ctx),
    _Tk = case (Trhit =:= nil orelse Trhit =:= []) of
        true -> error(("Impl error: unknown trait " ++ Tdisp));
        false -> true
    end,
    Trec = al_cdr(Trhit),
    Tps = xa_tr_pimpl_tps(Tpsraw, Tdisp, nil, nil),
    _Ct = xa_tr_chk_pimpl_tps(Tps, Tdisp, Ctx),
    Tysym = al_nth(1, Hdr),
    Tydisp = xa_tr_ty_show(Tysym),
    _Tc = case ((is_list(Tysym) andalso Tysym =/= []) andalso
        al_truthy(xa_proper_list_p(Tysym)) andalso
        is_atom(al_car(Tysym)) andalso
        (not al_null(al_car(Tysym))) andalso
        al_pairp(al_cdr(Tysym))) of
        true -> true;
        false -> error(("Impl error: invalid target type " ++ (Tydisp ++ (" for trait " ++ Tdisp))))
    end,
    Chead = string:lowercase(al_str(al_car(Tysym))),
    Targs = xa_tr_targ_names(al_cdr(Tysym), Tps, nil, nil),
    _Ta = case (al_truthy(Targs) andalso (xa_list_len(Targs) =:= xa_list_len(Tps))) of
        true -> true;
        false -> error(("Impl error: target " ++ (Tydisp ++ (" of trait " ++ (Tdisp ++ " must apply its constructor to each declared type parameter exactly once")))))
    end,
    _Ca = xa_tr_chk_ctor(Chead, xa_list_len(Targs), Tdisp, Tydisp, Ctx),
    Pkey = ("p:" ++ (Tlow ++ ("|" ++ Chead))),
    _Dup = case al_truthy(xa_sb_has_p(Pkey, Ctx)) of
        true -> error(("Impl error: overlapping impls of trait " ++ (Tdisp ++ (" for " ++ (Tydisp ++ " and for an earlier target of the same constructor")))));
        false -> true
    end,
    Hps = xa_tr_pimpl_hps(Tps, nil),
    Hcomp = xa_tr_zenc(Chead),
    Ds = al_cdr(al_cdr(al_cdr(F))),
    _D0 = case (is_list(Ds) andalso Ds =/= []) of
        true -> true;
        false -> error(("Impl error: impl of trait " ++ (Tdisp ++ (" for " ++ (Tydisp ++ " has no methods")))))
    end,
    Lr = xa_tr_lower_methods(Ds, Trec, Tlow, Tdisp, Hcomp, Tydisp, Tysym, Hps, nil, nil, Ctx),
    Inh = xa_tr_inherit_methods(
        al_nth(2, Trec),
        al_cdr(Lr),
        Tlow,
        al_nth(1, Trec),
        Tdisp,
        Hcomp,
        Tydisp,
        Tysym,
        Hps,
        Ctx,
        nil
    ),
    Ctx1 = xa_avl_put(Pkey, [Tps, Targs, Tysym, Tydisp], Ctx),
    al_cons(xa_append_fast(al_car(Lr), Inh), xa_tr_note_impl(
    Tlow,
    Tdisp,
    Tysym,
    Tydisp,
    Tps,
    xa_tr_note_inherited(Inh, xa_tr_name_mod(Tlow), Ctx1)
)).

%% Tests whether any header parameter carries a `(a Trait ...)` constraint list.
xa_tr_cparam_list_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> nil;
            false -> case al_pairp(al_car(Ps)) of
                true -> true;
                false -> xa_tr_cparam_list_p(al_cdr(Ps))
            end
        end
    end.

%% Tests whether a `def` header declares at least one trait-constrained type parameter.
xa_tr_cparam_hdr_p(Hdr) ->
    case ((is_list(Hdr) andalso Hdr =/= []) andalso al_truthy(xa_proper_list_p(Hdr))) of
        true -> xa_tr_cparam_list_p(al_cdr(Hdr));
        false -> nil
    end.

%% Lowercase name a `def`/`def-`/`defun`/`defun-local` header declares, or nil for a malformed header; both the
%% plain `(def f ...)` and the generic `(def (f a) ...)` spellings are accepted without validating them yet.
xa_tr_def_name(F) ->
    Nm = xa_def_hdr_name(al_nth(1, F)),
    case ((Nm =:= nil orelse Nm =:= []) orelse al_null(is_atom(Nm))) of
        true -> nil;
        false -> string:lowercase(al_str(Nm))
    end.

%% Tests whether a name intrudes on the `__xat_` namespace the trait lowering owns (impl helpers
%% `__xat_impl_<trait>_<type>_<method>`, specializations `<fn>__xat_<type>...` and template checks).
xa_tr_reserved_name_p(Nm) ->
    case (Nm =:= nil orelse Nm =:= []) of
        true -> nil;
        false -> (string_find(Nm, "__xat_", 0) >= 0)
    end.

%% Lowercase names of the fields of a struct or of one ADT variant (`f` or `(f T)` entries): every generated
%% accessor and updater name is derived from one of them.
xa_tr_field_names(Fields, Acc) ->
    case al_null((is_list(Fields) andalso Fields =/= [])) of
        true -> Acc;
        false ->
            Fl = al_car(Fields),
            Nm = case (is_atom(Fl) andalso (not (Fl =:= nil orelse Fl =:= []))) of
                true -> string:lowercase(al_str(Fl));
                false -> case ((is_list(Fl) andalso Fl =/= []) andalso is_atom(al_car(Fl)) andalso (not al_null(al_car(Fl)))) of
                    true -> string:lowercase(al_str(al_car(Fl)));
                    false -> nil
                end
            end,
            xa_tr_field_names(
                al_cdr(Fields),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Acc;
                    false -> al_cons(Nm, Acc)
                end
            )
    end.

%% Lowercase names the variants of one `data` declaration bind: each constructor and its field names.
xa_tr_variant_names(Vars, Acc) ->
    case al_null((is_list(Vars) andalso Vars =/= [])) of
        true -> Acc;
        false ->
            V = al_car(Vars),
            xa_tr_variant_names(
                al_cdr(Vars),
                case (is_atom(V) andalso (not (V =:= nil orelse V =:= []))) of
                    true -> al_cons(string:lowercase(al_str(V)), Acc);
                    false -> case ((is_list(V) andalso V =/= []) andalso is_atom(al_car(V)) andalso (not al_null(al_car(V)))) of
                        true -> xa_tr_field_names(al_cdr(V), al_cons(string:lowercase(al_str(al_car(V))), Acc));
                        false -> Acc
                    end
                end
            )
    end.

%% Lowercase names of the methods a trait declaration introduces as global call names, a default method's own
%% name included (its entry is headed by the `def` keyword, not by the method name).
xa_tr_method_names(Ms, Acc) ->
    case al_null((is_list(Ms) andalso Ms =/= [])) of
        true -> Acc;
        false -> xa_tr_method_names(al_cdr(Ms), xa_tr_cons_method_name(al_car(Ms), Acc))
    end.

%% Name one trait body entry binds as a global call name, or the accumulator unchanged for an entry that binds
%% none (the `:super` keyword and the supertrait clauses that follow it).
xa_tr_cons_method_name(M, Acc) ->
    case al_truthy(xa_tr_dmethod_p(M)) of
        true -> al_cons(string:lowercase(al_str(al_nth(1, M))), Acc);
        false -> case ((is_list(M) andalso M =/= []) andalso is_atom(al_car(M)) andalso (not al_null(al_car(M)))) of
            true -> al_cons(string:lowercase(al_str(al_car(M))), Acc);
            false -> Acc
        end
    end.

%% Lowercase names one top-level form binds: a definition, macro, FFI import or `defvar` name, a struct or ADT
%% with its fields, variants and variant fields, a type alias, or a trait with its methods. A form left wrapped
%% by module flattening is read through its `__xa_mod_top` wrapper. Every name a generated helper (`make-`, `-p`,
%% accessor, updater, constructor) can be derived from is included.
xa_tr_binder_names(F) ->
    case al_null(((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F)))) of
        true -> nil;
        false ->
            Hn = string:lowercase(al_str(al_car(F))),
            Disp = xa_tr_hdr_disp(al_nth(1, F)),
            case (Hn =:= "__xa_mod_top") of
                true -> case al_pairp(al_cdr(al_cdr(F))) of
                    true -> xa_tr_binder_names(al_nth(2, F));
                    false -> nil
                end;
                false -> case al_truthy(xa_str_in(Hn, "def", "def-", "defun", "defun-local")) of
                    true -> Nm = xa_tr_def_name(F),
                    case (Nm =:= nil orelse Nm =:= []) of
                        true -> nil;
                        false -> [Nm]
                    end;
                    false -> case al_truthy(xa_str_in(Hn, "defmacro", "extern-c", "defvar")) of
                        true -> case (is_atom(al_nth(1, F)) andalso (not al_null(al_nth(1, F)))) of
                            true -> [string:lowercase(al_str(al_nth(1, F)))];
                            false -> nil
                        end;
                        false -> case (Disp =:= nil orelse Disp =:= []) of
                            true -> nil;
                            false -> case al_truthy(xa_str_in(Hn, "struct", "defstruct")) of
                                true -> xa_tr_field_names(al_cdr(al_cdr(F)), [string:lowercase(Disp)]);
                                false -> case (Hn =:= "data") of
                                    true -> xa_tr_variant_names(al_cdr(al_cdr(F)), [string:lowercase(Disp)]);
                                    false -> case (Hn =:= "type") of
                                        true -> [string:lowercase(Disp)];
                                        false -> case (Hn =:= "trait") of
                                            true -> xa_tr_method_names(al_cdr(al_cdr(F)), [string:lowercase(Disp)]);
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% First name of a list that intrudes on the reserved `__xat_` namespace, or nil.
xa_tr_first_reserved(Nms) ->
    case (Nms =:= nil orelse Nms =:= []) of
        true -> nil;
        false -> case al_truthy(xa_tr_reserved_name_p(al_car(Nms))) of
            true -> al_car(Nms);
            false -> xa_tr_first_reserved(al_cdr(Nms))
        end
    end.

%% Fails closed before the trait passes lower anything when user source binds a `__xat_` name at the top level:
%% a definition, an ADT constructor or field, a struct, macro, FFI import or alias so named would otherwise
%% silently take the place of a generated impl helper or specialization. Only binders are rejected, so a program
%% may still call a generated name by the shared naming contract.
xa_tr_chk_reserved(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> true;
        false ->
            Bad = xa_tr_first_reserved(xa_tr_binder_names(al_car(Forms))),
            case (Bad =:= nil orelse Bad =:= []) of
                true -> xa_tr_chk_reserved(al_cdr(Forms));
                false -> error(("Trait error: forbidden internal compiler name " ++ (Bad ++ ": the __xat_ prefix is reserved for trait lowering")))
            end
    end.

%% Detects forms the compiler itself prepared: the embedded stdlib region `(__xa_std_begin)` is only added by
%% `xa-prep-std-forms` after a full expansion, and user source can never spell an `__xa_` form. The sandbox and
%% JIT front ends re-scan their own expansion through `xa-scan-top-loop`, so this marks a second run in which
%% every `__xat_` definition is a helper the first run generated.
xa_tr_prepared_p(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Forms)) andalso (al_car(al_car(Forms)) =:= '__xa_std_begin')) of
            true -> true;
            false -> xa_tr_prepared_p(al_cdr(Forms))
        end
    end.

%% Scans the top level for trait syntax, constrained generic headers, or a binder taking a reserved name.
xa_tr_needs_loop(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "trait") orelse (Hn =:= "impl")) of
                        true -> true;
                        false -> case (al_truthy(xa_str_in(Hn, "def", "def-", "defun", "defun-local")) andalso
                            al_truthy(xa_tr_cparam_hdr_p(al_nth(1, F)))) of
                            true -> true;
                            false -> case (not al_null(xa_tr_first_reserved(xa_tr_binder_names(F)))) of
                                true -> true;
                                false -> xa_tr_needs_loop(al_cdr(Forms))
                            end
                        end
                    end;
                false -> xa_tr_needs_loop(al_cdr(Forms))
            end
    end.

%% Whole-program gate: both trait passes are skipped unless the program uses the feature at all. A binder taking
%% a reserved `__xat_` name counts, so Pass A reaches it and rejects it even in a trait-free program. Forms the
%% compiler already expanded (`xa-tr-prepared-p`) never need the passes again: re-running Pass A there would
%% reject the impl helpers and specializations the first run generated, so the passes are idempotent.
xa_tr_needs_p(Forms) ->
    case al_truthy(xa_tr_prepared_p(Forms)) of
        true -> nil;
        false -> xa_tr_needs_loop(Forms)
    end.

%% Separate-compilation gate: a unit with no trait syntax of its own still needs both passes when a sibling's
%% XIF1 preamble carries trait or impl metadata, which is the only way its trait-method calls resolve.
xa_tr_ifm_needs_p(Ifm) ->
    case (Ifm =:= nil orelse Ifm =:= []) of
        true -> nil;
        false ->
            F = al_car(Ifm),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                al_truthy(xa_str_in(string:lowercase(al_str(al_car(F))), "__xa_trait_meta", "__xa_impl_meta"))) of
                true -> true;
                false -> xa_tr_ifm_needs_p(al_cdr(Ifm))
            end
    end.

%% Module a surface `(impl ...)` block was written in: the prefix module flattening gave its method definitions,
%% or nil for an impl written at the top level. The lowered helpers of a module's impl keep that module's
%% privacy, so its methods may call the module's own private helpers exactly as its functions do.
xa_tr_impl_owner(F) ->
    xa_tr_impl_owner_loop(al_cdr(F)).

%% First module prefix a method definition inside an impl block carries, skipping the header forms that
%% precede it (a parameterized impl writes its type parameters and target before the first `def`).
xa_tr_impl_owner_loop(Xs) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Xs)) andalso
            is_atom(al_car(al_car(Xs))) andalso
            (not al_null(al_car(al_car(Xs)))) andalso
            al_truthy(xa_str_in(string:lowercase(al_str(al_car(al_car(Xs)))), "def", "defun")) andalso
            al_pairp(al_cdr(al_car(Xs))) andalso
            is_atom(al_nth(1, al_car(Xs))) andalso
            (not al_null(al_nth(1, al_car(Xs))))) of
            true -> xa_tr_name_mod(string:lowercase(al_str(al_nth(1, al_car(Xs)))));
            false -> xa_tr_impl_owner_loop(al_cdr(Xs))
        end
    end.

%% Records the module that wrote one impl against each helper its methods lowered to, under the `io:` keys
%% `xa-tr-own-privs` reads back. The helpers carry the shared global naming contract, so their own names cannot
%% say which module's private helpers their bodies may call.
xa_tr_note_owners(Ds, Owner, Ctx) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Ctx;
        false ->
            Nm = xa_tr_def_name(al_car(Ds)),
            xa_tr_note_owners(
                al_cdr(Ds),
                Owner,
                case ((Nm =:= nil orelse Nm =:= []) orelse al_truthy(xa_sb_has_p(("io:" ++ Nm), Ctx))) of
                    true -> Ctx;
                    false -> xa_avl_put(("io:" ++ Nm), Owner, Ctx)
                end
            )
    end.

%% Records the trait's own module as the owner of every default method body an impl inherits. That body is the
%% trait declaration's code, copied verbatim from inside `(module m ...)`, so it keeps the privacy of the
%% module that wrote it and may call that module's `def-` helpers even when the impl itself is written outside
%% `m`. A written impl method records the module that wrote the impl instead, which `xa-tr-lower-loop` does
%% afterwards and which never overwrites an owner recorded here.
xa_tr_note_inherited(Ds, Tmod, Ctx) ->
    case (Tmod =:= nil orelse Tmod =:= []) of
        true -> Ctx;
        false -> xa_tr_note_owners(Ds, Tmod, Ctx)
    end.

%% Rewrites the program, dropping trait declarations and replacing each impl with its lowered methods.
xa_tr_lower_loop(Forms, Ctx, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(lists:reverse(Acc), Ctx);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (Hn =:= "trait") of
                        true -> xa_tr_lower_loop(al_cdr(Forms), Ctx, Acc);
                        false -> case (Hn =:= "impl") of
                            true -> R = case al_truthy(xa_tr_pimpl_form_p(F)) of
                                true -> xa_tr_lower_pimpl(F, Ctx);
                                false -> xa_tr_lower_impl(F, Ctx)
                            end,
                            Own = xa_tr_impl_owner(F),
                            Ctx1 = case (Own =:= nil orelse Own =:= []) of
                                true -> al_cdr(R);
                                false -> xa_tr_note_owners(al_car(R), Own, al_cdr(R))
                            end,
                            xa_tr_lower_loop(al_cdr(Forms), Ctx1, xa_append_fast(lists:reverse(al_car(R)), Acc));
                            false -> xa_tr_lower_loop(al_cdr(Forms), Ctx, al_cons(F, Acc))
                        end
                    end;
                false -> xa_tr_lower_loop(al_cdr(Forms), Ctx, al_cons(F, Acc))
            end
    end.

%% Tests whether a type implements a trait through a registered impl of its exact shape, or through the
%% parameterized impl of its constructor: the structural coherence question a supertrait obligation asks.
xa_tr_has_any_impl_p(Tlow, Ty, Ctx) ->
    Ident = xa_tr_ty_ident(Ty),
    Head = xa_tr_ty_head(Ty),
    case case al_truthy(Ident) of
        true ->
            xa_sb_has_p(("i:" ++ (Tlow ++ ("|" ++ Ident))), Ctx);
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(Ty) andalso Ty =/= []) of
                true ->
                    case al_truthy(Head) of
                        true ->
                            xa_sb_has_p(("p:" ++ (Tlow ++ ("|" ++ Head))), Ctx);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Fails closed when one impl's target type implements the trait but not every supertrait the trait requires.
xa_tr_chk_super_list(Ss, Rec, Ctx) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> true;
        false -> case al_truthy(xa_tr_super_ok_p(al_car(Ss), Rec, Ctx)) of
            true -> xa_tr_chk_super_list(al_cdr(Ss), Rec, Ctx);
            false -> error(("Impl error: type " ++ (al_nth(3, Rec) ++ (" must implement supertrait " ++ (xa_tr_trait_disp(al_car(Ss), Ctx) ++ (" required by " ++ al_nth(1, Rec)))))))
        end
    end.

%% Tests one supertrait obligation of one impl. A concrete impl asks only whether its target implements the
%% supertrait; a parameterized impl is held to the same obligation structurally, over its whole constructor.
xa_tr_super_ok_p(Slow, Rec, Ctx) ->
    Ty = al_nth(2, Rec),
    Cps = xa_nth_safe(4, Rec),
    case (Cps =:= nil orelse Cps =:= []) of
        true -> xa_tr_has_any_impl_p(Slow, Ty, Ctx);
        false -> xa_tr_psuper_ok_p(Slow, Ty, Cps, Ctx)
    end.

%% Tests the supertrait obligation of a parameterized impl `(impl ((a Bounds) ...) (Trait (C a ...)) ...)`.
%% A concrete impl of the exact target satisfies it; otherwise the supertrait needs a parameterized impl of
%% the same constructor whose own element constraints this impl's bounds already entail. That is what rejects
%% `(impl (a) (Ord (list a)) ...)` beside `(impl ((a Eq)) (Eq (list a)) ...)`: the unconstrained `a` cannot
%% promise the `Eq a` the supertrait's impl demands, so no `Eq (list a)` exists for every `a`.
xa_tr_psuper_ok_p(Slow, Ty, Cps, Ctx) ->
    Ident = xa_tr_ty_ident(Ty),
    Head = case ((is_list(Ty) andalso Ty =/= []) andalso al_truthy(xa_proper_list_p(Ty))) of
        true -> xa_tr_ty_head(Ty);
        false -> nil
    end,
    Hit = case (Head =:= nil orelse Head =:= []) of
        true -> nil;
        false -> xa_avl_get(("p:" ++ (Slow ++ ("|" ++ Head))), Ctx)
    end,
    case (al_truthy(Ident) andalso al_truthy(xa_sb_has_p(("i:" ++ (Slow ++ ("|" ++ Ident))), Ctx))) of
        true -> true;
        false -> case (Hit =:= nil orelse Hit =:= []) of
            true -> nil;
            false -> xa_tr_entail_args(al_nth(0, al_cdr(Hit)), al_cdr(Ty), Cps, Ctx)
        end
    end.

%% Tests that every element constraint the supertrait's parameterized impl places on its type argument in one
%% position is already carried by the bound this impl declares on the parameter in that position.
xa_tr_entail_args(Stps, Targs, Cps, Ctx) ->
    case (Stps =:= nil orelse Stps =:= []) of
        true -> true;
        false -> case al_null((is_list(Targs) andalso Targs =/= [])) of
            true -> nil;
            false -> case al_truthy(xa_tr_entail_one(al_cdr(al_car(Stps)), al_car(Targs), Cps, Ctx)) of
                true -> xa_tr_entail_args(al_cdr(Stps), al_cdr(Targs), Cps, Ctx);
                false -> nil
            end
        end
    end.

%% Tests that the bounds this impl declares on one of its type parameters cover every trait `need` lists, the
%% supertrait closure of those bounds included.
xa_tr_entail_one(Need, A, Cps, Ctx) ->
    Nm = case (is_atom(A) andalso (not (A =:= nil orelse A =:= []))) of
        true -> string:lowercase(al_str(A));
        false -> nil
    end,
    Hit = case (Nm =:= nil orelse Nm =:= []) of
        true -> nil;
        false -> xa_tr_cp_assoc(Nm, Cps)
    end,
    Have = case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false -> xa_tr_low_list(xa_tr_close_bounds(al_cdr(Hit), Ctx), nil)
    end,
    xa_tr_traits_cover_p(xa_tr_low_list(Need, nil), Have).

%% The `(name . bounds)` entry one type parameter has in a constraint list, or nil when it is not there.
xa_tr_cp_assoc(Nm, Cps) ->
    case (Cps =:= nil orelse Cps =:= []) of
        true -> nil;
        false -> case (Nm =:= al_car(al_car(Cps))) of
            true -> al_car(Cps);
            false -> xa_tr_cp_assoc(Nm, al_cdr(Cps))
        end
    end.

%% Tests that every lowercase trait name of `need` occurs in `have`.
xa_tr_traits_cover_p(Need, Have) ->
    case (Need =:= nil orelse Need =:= []) of
        true -> true;
        false -> case al_truthy(xa_tr_eff_member_p(al_car(Need), Have)) of
            true -> xa_tr_traits_cover_p(al_cdr(Need), Have);
            false -> nil
        end
    end.

%% Checks the supertrait obligation of every impl the unit lowered, concrete and parameterized alike. It runs
%% once the whole top level is lowered, so an `(impl (Eq T) ...)` may be written after the `(impl (Ord T) ...)`
%% whose supertrait it satisfies, and a parameterized target is satisfied by a parameterized supertrait impl of
%% the same constructor.
xa_tr_chk_supers(Notes, Ctx) ->
    case (Notes =:= nil orelse Notes =:= []) of
        true -> true;
        false ->
            _C = xa_tr_chk_super_list(xa_tr_all_supers(al_nth(0, al_car(Notes)), Ctx), al_car(Notes), Ctx),
            xa_tr_chk_supers(al_cdr(Notes), Ctx)
    end.

%% Pass A entry point: `(forms . ctx)` with traits validated, impls lowered and declarations removed.
xa_tr_pass_a(Forms, Seedctx) ->
    _Rsv = xa_tr_chk_reserved(Forms),
    Ctx0 = xa_tr_alias_env(Forms, Seedctx),
    R = xa_tr_lower_loop(Forms, xa_tr_collect_traits(Forms, xa_tr_collect_types(Forms, Ctx0)), nil),
    _Sup = xa_tr_chk_supers(xa_tr_impl_notes(al_cdr(R)), al_cdr(R)),
    R.

%% Renders one trait method as its metadata tuple `(<method> ((<param> <type>) ...) <ret> (<effect> ...))`, with a
%% fifth `((requires ...) (ensures ...) ...)` slot when the method declares contracts, so an impl in a sibling
%% unit carries the trait's contracts exactly as an impl in the declaring unit does.
xa_tr_meta_methods(Recs, Acc) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            R = al_car(Recs),
            Ctrs = xa_nth_safe(6, R),
            Base = [al_nth(1, R), xa_tr_meta_params(al_nth(2, R), nil), al_nth(3, R), al_nth(4, R)],
            xa_tr_meta_methods(
                al_cdr(Recs),
                al_cons(case (Ctrs =:= nil orelse Ctrs =:= []) of
                    true -> Base;
                    false -> xa_append_fast(Base, [Ctrs])
                end, Acc)
            )
    end.

%% Renders a trait method's parameters as `(<name> <type>)` lists, the one shape the XIF1 line protocol, the
%% linker's validator and `xa-tr-seed-params` all agree on (the trait table's own `(name . type)` pairs never
%% cross a unit boundary).
xa_tr_meta_params(Ps, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false -> xa_tr_meta_params(al_cdr(Ps), al_cons([al_car(al_car(Ps)), al_cdr(al_car(Ps))], Acc))
    end.

%% Rebuilds the `(name . type)` parameter pairs of a seeded trait method from its metadata tuple.
xa_tr_seed_params(Ps, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false -> xa_tr_seed_params(al_cdr(Ps), al_cons(al_cons(al_nth(0, al_car(Ps)), al_nth(1, al_car(Ps))), Acc))
    end.

%% Metadata record of one trait the unit declares itself, read back from the validated trait table. A trait
%% with supertraits carries them in a sixth slot, so a sibling unit's `(impl (Ord T) ...)` is held to the same
%% supertrait obligation as one written beside the declaration; a trait with none keeps the five-slot record.
xa_tr_trait_meta(Tlow, Ctx) ->
    Hit = xa_avl_get(("t:" ++ Tlow), Ctx),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false ->
            V = al_cdr(Hit),
            Sup = xa_nth_safe(3, V),
            Base = ['__xa_trait_meta', Tlow, al_nth(0, V), al_nth(1, V), xa_tr_meta_methods(al_nth(2, V), nil)],
            case (Sup =:= nil orelse Sup =:= []) of
                true -> Base;
                false -> xa_append_fast(Base, [Sup])
            end
    end.

%% Metadata record of one impl the unit provides, naming each method it defines under the shared mangling contract,
%% read from the impl block itself rather than the trait table. A parameterized impl passes its type-parameter list as `bp`: its record names the target CONSTRUCTOR, lists the `__xat_bimpl_` templates and carries a fifth constraint slot, so the linker rejects two units implementing one trait for one whole constructor.
xa_tr_impl_meta(F, Tlow, Tylow, Bp) ->
    Ms = case (Tylow =:= nil orelse Tylow =:= []) of
        true -> nil;
        false ->
            xa_tr_impl_meta_methods(
                case al_truthy(Bp) of
                    true -> al_cdr(al_cdr(al_cdr(F)));
                    false -> al_cdr(al_cdr(F))
                end,
                Tlow,
                Tylow,
                Bp,
                nil
            )
    end,
    case (Ms =:= nil orelse Ms =:= []) of
        true -> nil;
        false -> case al_truthy(Bp) of
            true -> ['__xa_impl_meta', Tlow, Tylow, Ms, xa_tr_bimpl_cons(Bp, nil)];
            false -> ['__xa_impl_meta', Tlow, Tylow, Ms]
        end
    end.

%% Collects the `(<method> <mangled>)` pairs of the methods one impl block defines.
xa_tr_impl_meta_methods(Ds, Tlow, Tylow, Bp, Acc) ->
    case al_null((is_list(Ds) andalso Ds =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Ds),
            Nm = case ((is_list(D) andalso D =/= []) andalso
                is_atom(al_car(D)) andalso
                al_pairp(al_cdr(D)) andalso
                is_atom(al_nth(1, D)) andalso
                al_truthy(xa_str_in(string:lowercase(al_str(al_car(D))), "def", "defun"))) of
                true -> xa_tr_base_name(string:lowercase(al_str(al_nth(1, D))));
                false -> nil
            end,
            xa_tr_impl_meta_methods(
                al_cdr(Ds),
                Tlow,
                Tylow,
                Bp,
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Acc;
                    false ->
                        al_cons([
                    Nm,
                    case al_truthy(Bp) of
                        true -> xa_tr_bimpl_name(Tlow, xa_tr_zenc(Tylow), Nm);
                        false -> xa_tr_impl_name(Tlow, Tylow, Nm)
                    end
                ], Acc)
                end
            )
    end.

%% Walks the unit's own top level, emitting one metadata record per `trait` and per `impl` it declares. A trait
%% or impl seeded from a sibling's interface is deliberately not re-emitted: exactly one unit owns each, which
%% is what lets the linker reject a duplicate across units.
xa_tr_metas_loop(Forms, Ctx, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    Hdr = al_nth(1, F),
                    Hok = ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr))),
                    case ((Hn =:= "trait") andalso al_truthy(Hok)) of
                        true -> xa_tr_metas_loop(
                            al_cdr(Forms),
                            Ctx,
                            xa_tr_cons_meta(xa_tr_trait_meta(string:lowercase(al_str(al_car(Hdr))), Ctx), Acc)
                        );
                        false -> case (Hn =:= "impl") of
                            true -> xa_tr_metas_loop(al_cdr(Forms), Ctx, xa_tr_cons_meta(xa_tr_impl_any_meta(F, Hdr), Acc));
                            false -> xa_tr_metas_loop(al_cdr(Forms), Ctx, Acc)
                        end
                    end;
                false -> xa_tr_metas_loop(al_cdr(Forms), Ctx, Acc)
            end
    end.

%% Accumulates one metadata record, dropping the nil a malformed declaration yields (the unit's own compile
%% reports it; interface derivation never turns a diagnostic into a crash).
xa_tr_cons_meta(M, Acc) ->
    case (M =:= nil orelse M =:= []) of
        true -> Acc;
        false -> al_cons(M, Acc)
    end.

%% Exposes a unit's own trait and impl metadata for cross-unit seeding, nil for the common unit that declares
%% neither. `xa-xao-iface` emits each record as an XIF1 `M` line.
xa_tr_metas(Forms) ->
    case al_null(xa_tr_decl_p(Forms)) of
        true -> nil;
        false -> xa_tr_metas_loop(Forms, xa_tr_collect_traits(Forms, xa_tr_alias_env(Forms, nil)), nil)
    end.

%% Cheap gate: does the unit declare any `trait` or `impl` of its own?
xa_tr_decl_p(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Forms)) andalso
            is_atom(al_car(al_car(Forms))) andalso
            al_pairp(al_cdr(al_car(Forms))) andalso
            al_truthy(xa_str_in(string:lowercase(al_str(al_car(al_car(Forms)))), "trait", "impl"))) of
            true -> true;
            false -> xa_tr_decl_p(al_cdr(Forms))
        end
    end.

%% Rebuilds the trait table of a sibling unit from its `__xa_trait_meta` records, the supertraits of its
%% optional sixth slot included, so a supertrait obligation a sibling unit declared is enforced on an impl
%% written here exactly as on one written beside the declaration.
xa_tr_seed_trait(F, Ctx) ->
    Tlow = al_nth(1, F),
    Recs = xa_tr_seed_methods(al_nth(4, F), al_nth(3, F), nil),
    Sup = xa_tr_seed_supers(xa_nth_safe(5, F), nil),
    Ctx1 = xa_avl_put(("t:" ++ Tlow), [al_nth(2, F), al_nth(3, F), Recs, Sup], Ctx),
    xa_tr_add_methods(Recs, Tlow, Ctx1).

%% Lowercases the supertrait names of a seeded trait record; the trait table holds every trait name lowercased.
xa_tr_seed_supers(Ss, Acc) ->
    case al_null((is_list(Ss) andalso Ss =/= [])) of
        true -> lists:reverse(Acc);
        false -> case is_list(al_car(Ss)) of
            true -> xa_tr_seed_supers(al_cdr(Ss), al_cons(string:lowercase(al_car(Ss)), Acc));
            false -> xa_tr_seed_supers(al_cdr(Ss), Acc)
        end
    end.

%% Rebuilds the method records of a seeded trait, recomputing each dispatch index and keeping the contracts its
%% optional fifth slot carries.
xa_tr_seed_methods(Ms, Tp, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            M = al_car(Ms),
            Ps = xa_tr_seed_params(al_nth(1, M), nil),
            xa_tr_seed_methods(
                al_cdr(Ms),
                Tp,
                al_cons([
                    string:lowercase(al_nth(0, M)),
                    al_nth(0, M),
                    Ps,
                    al_nth(2, M),
                    al_nth(3, M),
                    xa_tr_disp_idx(Ps, Tp, 0),
                    xa_nth_safe(4, M)
                ], Acc)
            )
    end.

%% Registers one seeded `__xa_impl_meta` record so its methods dispatch like a local impl. Seeded impls always name a
%% plain type, so the mangled component is that name's own z-encoding; a 5-slot blanket-impl coherence record names a constructor, not a type, and seeds nothing (the linker alone enforces it).
xa_tr_seed_impl(F, Ctx) ->
    Trhit = xa_avl_get(("t:" ++ al_nth(1, F)), Ctx),
    case ((Trhit =:= nil orelse Trhit =:= []) orelse (xa_list_len(F) =:= 5)) of
        true -> Ctx;
        false ->
            xa_tr_reg_impl_methods(
                al_nth(2, al_cdr(Trhit)),
                al_nth(1, F),
                al_nth(2, F),
                xa_tr_zenc(al_nth(2, F)),
                xa_avl_put(("i:" ++ (al_nth(1, F) ++ ("|" ++ al_nth(2, F)))), al_nth(2, F), Ctx)
            )
    end.

%% Tests whether a metadata slot holds a non-empty string, the shape every name slot of a trait or impl record
%% must take before it may seed this unit's trait table.
xa_tr_meta_str_p(X) ->
    (is_list(X) andalso (al_len(X) > 0)).

%% Validates the `(("<param>" <type>) ...)` parameter list of one seeded trait method.
xa_tr_valid_params_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> nil;
            false -> case (al_pairp(al_car(Ps)) andalso
                al_truthy(xa_proper_list_p(al_car(Ps))) andalso
                (xa_list_len(al_car(Ps)) =:= 2) andalso
                al_truthy(xa_tr_meta_str_p(al_car(al_car(Ps))))) of
                true -> xa_tr_valid_params_p(al_cdr(Ps));
                false -> nil
            end
        end
    end.

%% Validates the effect clause of one seeded trait method: a list of lowercase effect names.
xa_tr_valid_effs_p(Es) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> true;
        false -> case al_null((is_list(Es) andalso Es =/= [])) of
            true -> nil;
            false -> case al_truthy(xa_tr_meta_str_p(al_car(Es))) of
                true -> xa_tr_valid_effs_p(al_cdr(Es));
                false -> nil
            end
        end
    end.

%% Validates the optional contract slot of a seeded trait method: a non-empty proper list of `requires` / `ensures`
%% / `decreases` clauses, each a proper list with at least one predicate.
xa_tr_valid_ctrs_p(Cs) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> true;
        false -> case al_null((is_list(Cs) andalso Cs =/= [])) of
            true -> nil;
            false -> case (al_pairp(al_car(Cs)) andalso
                al_truthy(xa_proper_list_p(al_car(Cs))) andalso
                is_atom(al_car(al_car(Cs))) andalso
                al_pairp(al_cdr(al_car(Cs))) andalso
                al_truthy(xa_str_in(string:lowercase(al_str(al_car(al_car(Cs)))), "requires", "ensures", "decreases"))) of
                true -> xa_tr_valid_ctrs_p(al_cdr(Cs));
                false -> nil
            end
        end
    end.

%% Validates the optional supertrait slot of a seeded `__xa_trait_meta` record: a proper list of non-empty
%% trait names. It mirrors `xal-xif-trait-supers-p` in `tools/xa_xao_linker.aln` exactly, so both ends of the
%% XIF1 interface accept the same records.
xa_tr_valid_supers_p(Ss) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> true;
        false -> case al_null((is_list(Ss) andalso Ss =/= [])) of
            true -> nil;
            false -> case al_truthy(xa_tr_meta_str_p(al_car(Ss))) of
                true -> xa_tr_valid_supers_p(al_cdr(Ss));
                false -> nil
            end
        end
    end.

%% Validates the method list of a seeded `__xa_trait_meta` record (four slots, or five with contracts).
xa_tr_valid_methods_p(Ms) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> true;
        false -> case al_null((is_list(Ms) andalso Ms =/= [])) of
            true -> nil;
            false -> case (al_pairp(al_car(Ms)) andalso
                al_truthy(xa_proper_list_p(al_car(Ms))) andalso
                ((xa_list_len(al_car(Ms)) =:= 4) orelse
                    ((xa_list_len(al_car(Ms)) =:= 5) andalso
                        al_pairp(al_nth(4, al_car(Ms))) andalso
                        al_truthy(xa_tr_valid_ctrs_p(al_nth(4, al_car(Ms)))))) andalso
                al_truthy(xa_tr_meta_str_p(al_nth(0, al_car(Ms)))) andalso
                al_truthy(xa_tr_valid_params_p(al_nth(1, al_car(Ms)))) andalso
                (not al_null(al_nth(2, al_car(Ms)))) andalso
                al_truthy(xa_tr_valid_effs_p(al_nth(3, al_car(Ms))))) of
                true -> xa_tr_valid_methods_p(al_cdr(Ms));
                false -> nil
            end
        end
    end.

%% Validates the `(("<method>" "<mangled>") ...)` list of a seeded `__xa_impl_meta` record.
xa_tr_valid_impl_methods_p(Ms) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> true;
        false -> case al_null((is_list(Ms) andalso Ms =/= [])) of
            true -> nil;
            false -> case (al_pairp(al_car(Ms)) andalso
                al_truthy(xa_proper_list_p(al_car(Ms))) andalso
                (xa_list_len(al_car(Ms)) =:= 2) andalso
                al_truthy(xa_tr_meta_str_p(al_nth(0, al_car(Ms)))) andalso
                al_truthy(xa_tr_meta_str_p(al_nth(1, al_car(Ms))))) of
                true -> xa_tr_valid_impl_methods_p(al_cdr(Ms));
                false -> nil
            end
        end
    end.

%% Tests whether a sibling unit's interface record is a well-formed trait or impl record; `xa-xao-chk-ifitems`
%% fails closed on anything else, so `xa-tr-seed-ctx` only ever walks shapes it can trust. The checks mirror
%% `xal-xif-valid-meta-p` in `tools/xa_xao_linker.aln` exactly, so both ends accept the same records.
xa_tr_valid_meta_p(M) ->
    H = string:lowercase(al_str(al_car(M))),
    case (H =:= "__xa_trait_meta") of
        true -> case al_truthy(xa_proper_list_p(M)) of
            true ->
                case (xa_list_len(M) >= 5) of
                    true ->
                        case (xa_list_len(M) =< 6) of
                            true ->
                                case al_truthy(xa_tr_meta_str_p(al_nth(1, M))) of
                                    true ->
                                        case al_truthy(xa_tr_meta_str_p(al_nth(2, M))) of
                                            true ->
                                                case al_truthy(xa_tr_meta_str_p(al_nth(3, M))) of
                                                    true ->
                                                        case al_pairp(al_nth(4, M)) of
                                                            true ->
                                                                case al_truthy(xa_proper_list_p(al_nth(4, M))) of
                                                                    true ->
                                                                        case al_truthy(xa_tr_valid_methods_p(al_nth(4, M))) of
                                                                            true ->
                                                                                case (xa_list_len(M) =:= 5) of
                                                                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                    _ ->
                                                                                        case al_truthy(xa_proper_list_p(al_nth(5, M))) of
                                                                                            true ->
                                                                                                xa_tr_valid_supers_p(al_nth(5, M));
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
        false -> case (H =:= "__xa_impl_meta") of
            true -> case al_truthy(xa_proper_list_p(M)) of
                true ->
                    case (xa_list_len(M) >= 4) of
                        true ->
                            case (xa_list_len(M) =< 5) of
                                true ->
                                    case al_truthy(xa_tr_meta_str_p(al_nth(1, M))) of
                                        true ->
                                            case al_truthy(xa_tr_meta_str_p(al_nth(2, M))) of
                                                true ->
                                                    case al_pairp(al_nth(3, M)) of
                                                        true ->
                                                            case al_truthy(xa_proper_list_p(al_nth(3, M))) of
                                                                true ->
                                                                    case al_truthy(xa_tr_valid_impl_methods_p(al_nth(3, M))) of
                                                                        true ->
                                                                            case (xa_list_len(M) =:= 4) of
                                                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                                                _ ->
                                                                                    xa_tr_valid_impl_cons_p(al_nth(4, M))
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
        end
    end.

%% Seeds the trait table from a sibling unit's interface metadata before Pass A validates this unit, stashing the
%% interface forms themselves so `xa-tr-alias-env` can read the type aliases they export.
xa_tr_seed_ctx(Forms, Ctx) ->
    xa_tr_seed_loop(Forms, xa_avl_put(" ?ifm", Forms, Ctx)).

%% Records the variant constructors of a sibling ADT (`(("<variant>" tag (field ...) ...) ...)` of its
%% `__xa_data_meta`) so a constructor call there infers the data type, as for a local `data` declaration.
xa_tr_seed_variants(Vs, Tlow, Ctx) ->
    case al_null((is_list(Vs) andalso Vs =/= [])) of
        true -> Ctx;
        false -> case (al_pairp(al_car(Vs)) andalso is_list(al_car(al_car(Vs)))) of
            true -> xa_tr_seed_variants(
                al_cdr(Vs),
                Tlow,
                xa_avl_put(("var:" ++ string:lowercase(al_car(al_car(Vs)))), Tlow, Ctx)
            );
            false -> xa_tr_seed_variants(al_cdr(Vs), Tlow, Ctx)
        end
    end.

%% Seeds the trait table with every trait and impl the sibling interface exports, and with the struct and ADT types
%% its `__xa_struct_meta` / `__xa_data_meta` records declare, so this unit may implement a trait for a sibling's type.
xa_tr_seed_loop(Forms, Ctx) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Ctx;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (Hn =:= "__xa_trait_meta") of
                        true -> xa_tr_seed_loop(al_cdr(Forms), xa_tr_seed_trait(F, Ctx));
                        false -> case (Hn =:= "__xa_impl_meta") of
                            true -> xa_tr_seed_loop(al_cdr(Forms), xa_tr_seed_impl(F, Ctx));
                            false -> case ((Hn =:= "__xa_struct_meta") andalso is_list(al_nth(1, F))) of
                                true -> Low = string:lowercase(al_nth(1, F)),
                                xa_tr_seed_loop(
                                    al_cdr(Forms),
                                    xa_avl_put(("mk:make-" ++ Low), Low, xa_avl_put(("ty:" ++ Low), Low, Ctx))
                                );
                                false -> case ((Hn =:= "__xa_data_meta") andalso is_list(al_nth(1, F))) of
                                    true -> Low_1 = string:lowercase(al_nth(1, F)),
                                    xa_tr_seed_loop(
                                        al_cdr(Forms),
                                        xa_tr_seed_variants(
                                            case al_pairp(al_cdr(al_cdr(al_cdr(F)))) of
                                                true -> al_nth(3, F);
                                                false -> nil
                                            end,
                                            Low_1,
                                            xa_avl_put(("ty:" ++ Low_1), Low_1, Ctx)
                                        )
                                    );
                                    false -> xa_tr_seed_loop(al_cdr(Forms), Ctx)
                                end
                            end
                        end
                    end;
                false -> xa_tr_seed_loop(al_cdr(Forms), Ctx)
            end
    end.

%% Returns the recorded gradual type of a local binding, or nil when it is unknown.
xa_tr_env_ty(Nm, Env) ->
    Hit = xa_avl_get(Nm, Env),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false -> al_cdr(Hit)
    end.

%% Tests whether a name is bound by an enclosing parameter, `let` or `lambda` binder, which shadows
%% both trait methods and constrained generics in head position.
xa_tr_env_has_p(Nm, Env) ->
    (not al_null(xa_avl_get(Nm, Env))).

%% Rejects a local binder taking a reserved `__xat_` name: locals shadow globals in head position, so such a
%% binder would capture the impl helper or specialization calls Pass B writes inside its scope.
xa_tr_chk_local(Nm) ->
    case al_truthy(xa_tr_reserved_name_p(Nm)) of
        true -> error(("Trait error: forbidden internal compiler name " ++ (Nm ++ ": the __xat_ prefix is reserved for trait lowering")));
        false -> Nm
    end.

%% Binds every parameter of a definition or lambda to its declared type for call-site inference.
xa_tr_params_env(Ps, Env) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> Env;
        false ->
            P = al_car(Ps),
            Nm = case is_atom(P) of
                true -> xa_tr_chk_local(string:lowercase(al_str(P)));
                false -> case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P))) of
                    true -> xa_tr_chk_local(string:lowercase(al_str(al_car(P))));
                    false -> nil
                end
            end,
            Ty = case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P))) of
                true -> al_nth(1, P);
                false -> nil
            end,
            xa_tr_params_env(
                al_cdr(Ps),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Env;
                    false -> xa_avl_put(Nm, Ty, Env)
                end
            )
    end.

%% Binds every symbol of a `match` pattern as an unknown local so pattern binders shadow trait methods.
xa_tr_pat_env(Stk, Env) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Env;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (X =:= nil orelse X =:= []) of
                true -> xa_tr_pat_env(Rem, Env);
                false -> case is_atom(X) of
                    true -> xa_tr_pat_env(Rem, xa_avl_put(xa_tr_chk_local(string:lowercase(al_str(X))), nil, Env));
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> xa_tr_pat_env([al_car(X) | al_cons(al_cdr(X), Rem)], Env);
                        false -> xa_tr_pat_env(Rem, Env)
                    end
                end
            end
    end.

%% Type arguments a scrutinee type supplies to its own declared type parameters: `(Box i64)` at owner `box`
%% yields `(i64)`, a bare `Box` or an unrelated type yields nil, leaving every parameter unbound.
xa_tr_ty_args(Ty, Owner) ->
    case ((is_list(Ty) andalso Ty =/= []) andalso
        al_truthy(xa_proper_list_p(Ty)) andalso
        is_atom(al_car(Ty)) andalso
        (string:lowercase(al_str(al_car(Ty))) =:= Owner)) of
        true -> al_cdr(Ty);
        false -> nil
    end.

%% Binds a user type's declared parameters to the scrutinee's type arguments, stopping at the shorter list.
xa_tr_bind_ty_args(Tps, Tys, Acc) ->
    case (al_null((is_list(Tps) andalso Tps =/= [])) orelse al_null((is_list(Tys) andalso Tys =/= []))) of
        true -> Acc;
        false -> xa_tr_bind_ty_args(al_cdr(Tps), al_cdr(Tys), xa_avl_put(al_car(Tps), al_car(Tys), Acc))
    end.

%% Tests whether a call head reads a vector slot, the shape the ADT `match` expansion emits for a field.
xa_tr_vecref_head_p(Hn) ->
    xa_str_in(Hn, "vec-ref", "__xa_b_vec-ref").

%% Lowercase name of the variable a constant-index vector read targets, or nil for any other expression.
xa_tr_vecref_var(E) ->
    case ((is_list(E) andalso E =/= []) andalso
        is_atom(al_car(E)) andalso
        al_truthy(xa_proper_list_p(E)) andalso
        al_truthy(xa_tr_vecref_head_p(string:lowercase(al_str(al_car(E))))) andalso
        al_pairp(al_cdr(E)) andalso
        is_atom(al_nth(1, E)) andalso
        (not al_null(al_nth(1, E))) andalso
        al_pairp(al_cdr(al_cdr(E))) andalso
        is_number(al_nth(2, E)) andalso
        al_null(is_float(al_nth(2, E)))) of
        true -> string:lowercase(al_str(al_nth(1, E)));
        false -> nil
    end.

%% Scrutinee variable of the tag-extraction expression the ADT `match` expansion puts in `case` key position
%% (`(if (and (vecp v) ...) (vec-ref v 0) -1)`), or nil for an ordinary `case`.
xa_tr_case_tag_var(E) ->
    case ((is_list(E) andalso E =/= []) andalso
        is_atom(al_car(E)) andalso
        (string:lowercase(al_str(al_car(E))) =:= "if") andalso
        al_pairp(al_cdr(E)) andalso
        al_pairp(al_cdr(al_cdr(E)))) of
        true ->
            V = xa_tr_vecref_var(al_nth(2, E)),
            case (al_truthy(V) andalso (al_nth(2, al_nth(2, E)) =:= 0)) of
                true -> V;
                false -> nil
            end;
        false -> nil
    end.

%% Extends a `case` arm's environment with the single ADT tag it selects, under a key no source name can take.
xa_tr_case_arm_env(Sv, Keys, Env) ->
    case (al_truthy(Sv) andalso
        (is_list(Keys) andalso Keys =/= []) andalso
        al_truthy(xa_proper_list_p(Keys)) andalso
        is_number(al_car(Keys)) andalso
        al_null(is_float(al_car(Keys))) andalso
        al_null(al_cdr(Keys))) of
        true -> xa_avl_put((" ?tag:" ++ Sv), al_car(Keys), Env);
        false -> Env
    end.

%% Lowercase name of a metadata entry's variant, which arrives as a string or a symbol.
xa_tr_name_low(X) ->
    case (X =:= nil orelse X =:= []) of
        true -> nil;
        false -> case is_list(X) of
            true -> string:lowercase(X);
            false -> case is_atom(X) of
                true -> string:lowercase(al_str(X));
                false -> nil
            end
        end
    end.

%% Declared field types of one variant of an expanded `__xa_data_meta`, by variant name.
xa_tr_rawvar_tys(Vname, Rvs) ->
    case al_null((is_list(Rvs) andalso Rvs =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Rvs)) andalso (xa_tr_name_low(al_car(al_car(Rvs))) =:= Vname)) of
            true -> al_cdr(al_car(Rvs));
            false -> xa_tr_rawvar_tys(Vname, al_cdr(Rvs))
        end
    end.

%% Normalizes a metadata type-parameter list into lowercase names.
xa_tr_meta_tps(Xs, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false -> xa_tr_meta_tps(al_cdr(Xs), al_cons(xa_tr_name_low(al_car(Xs)), Acc))
    end.

%% Records `(owner tparams field-types)` under each variant's runtime tag.
xa_tr_add_vtags(Vm, Rvs, Owner, Tps, Ctx) ->
    case al_null((is_list(Vm) andalso Vm =/= [])) of
        true -> Ctx;
        false ->
            Ve = al_car(Vm),
            Vname = case (is_list(Ve) andalso Ve =/= []) of
                true -> xa_tr_name_low(al_nth(0, Ve));
                false -> nil
            end,
            Tag = case ((is_list(Ve) andalso Ve =/= []) andalso
                al_pairp(al_cdr(Ve)) andalso
                is_number(al_nth(1, Ve)) andalso
                al_null(is_float(al_nth(1, Ve)))) of
                true -> al_nth(1, Ve);
                false -> nil
            end,
            xa_tr_add_vtags(
                al_cdr(Vm),
                Rvs,
                Owner,
                Tps,
                case ((Vname =:= nil orelse Vname =:= []) orelse (Tag =:= nil orelse Tag =:= [])) of
                    true -> Ctx;
                    false -> xa_avl_put(("vtag:" ++ al_str(Tag)), [Owner, Tps, xa_tr_rawvar_tys(Vname, Rvs)], Ctx)
                end
            )
    end.

%% Indexes one expanded `__xa_data_meta` by variant tag, the only handle Pass B has on a lowered ADT pattern,
%% and by owning type so a field read the arm's tag does not cover can still resolve when every variant
%% declares the same type there (always so for the single-variant ADTs a nested pattern leaves untagged).
xa_tr_collect_dmeta(F, Ctx) ->
    Owner = xa_tr_name_low(al_nth(1, F)),
    Tps = xa_tr_meta_tps(
        case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F)))))) of
            true -> al_nth(5, F);
            false -> nil
        end,
        nil
    ),
    Rvs = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F))))))) of
        true -> al_nth(6, F);
        false -> nil
    end,
    case (Owner =:= nil orelse Owner =:= []) of
        true -> Ctx;
        false ->
            xa_tr_add_vtags(
                al_nth(3, F),
                Rvs,
                Owner,
                Tps,
                xa_avl_put(("dv:" ++ Owner), [Tps, xa_tr_rawvar_list(Rvs, nil)], Ctx)
            )
    end.

%% Field-type lists of every variant of an expanded `__xa_data_meta`, in declaration order.
xa_tr_rawvar_list(Rvs, Acc) ->
    case al_null((is_list(Rvs) andalso Rvs =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_tr_rawvar_list(
                al_cdr(Rvs),
                al_cons(case al_pairp(al_car(Rvs)) of
                    true -> al_cdr(al_car(Rvs));
                    false -> nil
                end, Acc)
            )
    end.

%% Collects every expanded ADT's variant tags before Pass B rewrites the program.
xa_tr_collect_dmetas(Forms, Ctx) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Ctx;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                al_pairp(al_cdr(F)) andalso
                is_list(al_nth(1, F)) andalso
                (string:lowercase(al_str(al_car(F))) =:= "__xa_data_meta") andalso
                al_pairp(al_cdr(al_cdr(al_cdr(F))))) of
                true -> xa_tr_collect_dmetas(al_cdr(Forms), xa_tr_collect_dmeta(F, Ctx));
                false -> xa_tr_collect_dmetas(al_cdr(Forms), Ctx)
            end
    end.

%% Lowercase head name of a type expression: `box` for both `Box` and `(Box i64)`.
xa_tr_ty_head(Ty) ->
    case (Ty =:= nil orelse Ty =:= []) of
        true -> nil;
        false -> case is_atom(Ty) of
            true -> string:lowercase(al_str(Ty));
            false -> case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty)) andalso (not al_null(al_car(Ty)))) of
                true -> string:lowercase(al_str(al_car(Ty)));
                false -> nil
            end
        end
    end.

%% Field type every variant declares at index `i`, or nil when one lacks that field or they disagree.
xa_tr_common_field_ty(Vs, I, Cur, First) ->
    case al_null((is_list(Vs) andalso Vs =/= [])) of
        true -> case al_truthy(First) of
            true -> nil;
            false -> Cur
        end;
        false -> Fty = xa_nth_safe(I, al_car(Vs)),
        case (Fty =:= nil orelse Fty =:= []) of
            true -> nil;
            false -> case ((First =:= nil orelse First =:= []) andalso al_null((xa_tr_ty_key(Fty) =:= xa_tr_ty_key(Cur)))) of
                true -> nil;
                false -> xa_tr_common_field_ty(al_cdr(Vs), I, Fty, nil)
            end
        end
    end.

%% `(owner tparams field-type)` of the field at index `i` of the variant the arm's tag selected.
xa_tr_vtag_field(Vt, I) ->
    Fty = xa_nth_safe(I, al_nth(2, Vt)),
    case (Fty =:= nil orelse Fty =:= []) of
        true -> nil;
        false -> [al_nth(0, Vt), al_nth(1, Vt), Fty]
    end.

%% The same, resolved from the scrutinee's own ADT type when every variant agrees at index `i`.
xa_tr_dv_field(Owner, I, Ctx) ->
    H = case (Owner =:= nil orelse Owner =:= []) of
        true -> nil;
        false -> xa_avl_get(("dv:" ++ Owner), Ctx)
    end,
    case (H =:= nil orelse H =:= []) of
        true -> nil;
        false ->
            Fty = xa_tr_common_field_ty(al_nth(1, al_cdr(H)), I, nil, true),
            case (Fty =:= nil orelse Fty =:= []) of
                true -> nil;
                false -> [Owner, al_nth(0, al_cdr(H)), Fty]
            end
    end.

%% Type of the ADT field a lowered `match` arm reads with `(vec-ref <scrutinee> <k>)`: the arm's tag names the
%% variant and the scrutinee's own type supplies its type arguments. nil whenever the shape, the variant or
%% the instantiation is unknown, which leaves the binding untyped exactly as before.
xa_tr_adt_field_ty(E, Env, Ctx) ->
    V = xa_tr_vecref_var(E),
    I = case (V =:= nil orelse V =:= []) of
        true -> -1;
        false -> (al_nth(2, E) - 1)
    end,
    case (I < 0) of
        true -> nil;
        false ->
            Vty = xa_tr_env_ty(V, Env),
            Th = xa_avl_get((" ?tag:" ++ V), Env),
            Vt = case (Th =:= nil orelse Th =:= []) of
                true -> nil;
                false -> xa_avl_get(("vtag:" ++ al_str(al_cdr(Th))), Ctx)
            end,
            Fr = case (Vt =:= nil orelse Vt =:= []) of
                true -> xa_tr_dv_field(xa_tr_ty_head(Vty), I, Ctx);
                false -> xa_tr_vtag_field(al_cdr(Vt), I)
            end,
            case (Fr =:= nil orelse Fr =:= []) of
                true -> nil;
                false ->
                    Tps = al_nth(1, Fr),
                    xa_tr_inst_ty(
                        al_nth(2, Fr),
                        xa_tr_bind_ty_args(Tps, xa_tr_ty_args(Vty, al_nth(0, Fr)), nil),
                        xa_str_list_to_avl(Tps, nil)
                    )
            end
    end.

%% Keeps the type parameters of `tpset` that `tyenv` leaves unbound.
xa_tr_unbound_loop(Ks, Tyenv, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> case al_null(xa_avl_get(al_car(Ks), Tyenv)) of
            true -> xa_tr_unbound_loop(al_cdr(Ks), Tyenv, xa_avl_put(al_car(Ks), true, Acc));
            false -> xa_tr_unbound_loop(al_cdr(Ks), Tyenv, Acc)
        end
    end.

%% Instantiates a declared type over its own type parameters `tpset` bound by `tyenv`, or nil when it mentions a
%% parameter that stays unbound. Openness is decided before substitution, so an argument type that is one of
%% the caller's own type variables (a constrained generic's template check, where `a` may meet an ADT's `a`) is
%% never mistaken for an unbound parameter of the callee.
xa_tr_inst_ty(Raw, Tyenv, Tpset) ->
    case al_truthy(xa_tr_ty_open_p(Raw, xa_tr_unbound_loop(xa_avl_keys_stk([Tpset], nil), Tyenv, nil))) of
        true -> nil;
        false -> xa_tr_subst_env(Raw, Tyenv)
    end.

%% Joins the result types of two branches: identical types survive, anything else widens to unknown.
xa_tr_join_ty(A, B) ->
    case (A =:= nil orelse A =:= []) of
        true -> nil;
        false -> case (B =:= nil orelse B =:= []) of
            true -> nil;
            false -> case (xa_tr_ty_key(A) =:= xa_tr_ty_key(B)) of
                true -> A;
                false -> nil
            end
        end
    end.

%% Type of a quoted datum, so dispatch resolves on quoted literal arguments too. `'t` is the boolean `t` and types
%% as `bool`, exactly as the typechecker (`xa-gtyp-quote-eval`) and the evaluator see it, never as `sym`.
xa_tr_quote_ty(Args) ->
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> nil;
        false ->
            Q = al_car(Args),
            case (Q =:= nil orelse Q =:= []) of
                true -> nil;
                false -> case (Q =:= true) of
                    true -> bool;
                    false -> case is_list(Q) of
                        true -> str;
                        false -> case is_float(Q) of
                            true -> f64;
                            false -> case is_number(Q) of
                                true -> case al_truthy(xa_fixnum_fits(Q)) of
                                    true -> i64;
                                    false -> nil
                                end;
                                false -> case is_atom(Q) of
                                    true -> sym;
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Element type of a `(list T)`, `(vec T)`, `(vec T N)` or `(pvec T)` container, used to see through `car` and
%% every constant-index element read. A fixed-size `(vec T N)` carries the same element type as `(vec T)`.
xa_tr_elem_ty(Ty) ->
    case ((is_list(Ty) andalso Ty =/= []) andalso
        al_truthy(xa_proper_list_p(Ty)) andalso
        is_atom(al_car(Ty)) andalso
        al_truthy(xa_str_in(string:lowercase(al_str(al_car(Ty))), "list", "vec", "pvec")) andalso
        ((xa_list_len(Ty) =:= 2) orelse
            ((xa_list_len(Ty) =:= 3) andalso (string:lowercase(al_str(al_car(Ty))) =:= "vec")))) of
        true -> al_nth(1, Ty);
        false -> nil
    end.

%% Component types of a positionally typed container: the two sides of a `(pair A B)` or the slots of a
%% `(tuple T0 T1 ...)`. nil for every other type expression, element containers included.
xa_tr_slot_tys(Ty) ->
    case ((is_list(Ty) andalso Ty =/= []) andalso
        al_truthy(xa_proper_list_p(Ty)) andalso
        is_atom(al_car(Ty)) andalso
        (not al_null(al_car(Ty))) andalso
        al_truthy(xa_str_in(string:lowercase(al_str(al_car(Ty))), "pair", "tuple")) andalso
        al_pairp(al_cdr(Ty))) of
        true -> al_cdr(Ty);
        false -> nil
    end.

%% The two component types of a `(pair A B)`, nil for anything else: the shape `car` and `cdr` take apart.
xa_tr_pair_tys(Ty) ->
    case ((is_list(Ty) andalso Ty =/= []) andalso
        al_truthy(xa_proper_list_p(Ty)) andalso
        is_atom(al_car(Ty)) andalso
        (not al_null(al_car(Ty))) andalso
        (string:lowercase(al_str(al_car(Ty))) =:= "pair") andalso
        (xa_list_len(Ty) =:= 3)) of
        true -> al_cdr(Ty);
        false -> nil
    end.

%% Literal index of a constant-index element read `(at v 0)`, or -1 when the second argument is not a
%% non-negative fixnum literal; only a literal index can name a slot of a `pair` or `tuple`.
xa_tr_lit_idx(Args) ->
    I = xa_nth_safe(1, Args),
    case (is_number(I) andalso al_null(is_float(I)) andalso (I >= 0)) of
        true -> I;
        false -> -1
    end.

%% Call heads that read one element of a typed container: the slot readers `alien-verify` sees through, so a
%% receiver inferred here matches the one the verifier infers for the same call. `pvec-ref` is the persistent
%% vector's own reader, which `at` is statically rejected on.
xa_tr_elem_read_head_p(Hn) ->
    xa_str_in(Hn, "vec-ref", "at", "vec-get-or", "pvec-ref", "pvec-get", "pvec-get-or", "list-head-or").

%% Type one element read yields: the element type of a `(list T)` / `(vec T)` / `(vec T N)` / `(pvec T)`, or the
%% component a literal index selects inside a `(pair A B)` or `(tuple T0 ...)`. nil when the container type, or
%% the index into a positional one, is unknown, which leaves the call untyped exactly as before.
xa_tr_elem_read_ty(Cty, Args) ->
    E = xa_tr_elem_ty(Cty),
    case (not (E =:= nil orelse E =:= [])) of
        true -> E;
        false ->
            Slots = xa_tr_slot_tys(Cty),
            I = xa_tr_lit_idx(Args),
            case ((Slots =:= nil orelse Slots =:= []) orelse (I < 0)) of
                true -> nil;
                false -> xa_nth_safe(I, Slots)
            end
    end.

%% Type `car` reads: the element type of a container, or the left side of a `(pair A B)`.
xa_tr_car_ty(Cty) ->
    E = xa_tr_elem_ty(Cty),
    case (not (E =:= nil orelse E =:= [])) of
        true -> E;
        false ->
            P = xa_tr_pair_tys(Cty),
            case (P =:= nil orelse P =:= []) of
                true -> nil;
                false -> al_nth(0, P)
            end
    end.

%% Type `cdr` reads: a `(list T)` spine keeps its own type and a `(pair A B)` yields `B`. A vector or tuple tail
%% has no type expression of its own, so it stays unknown.
xa_tr_cdr_ty(Cty) ->
    case al_truthy(xa_tr_list_ty_p(Cty)) of
        true -> Cty;
        false ->
            P = xa_tr_pair_tys(Cty),
            case (P =:= nil orelse P =:= []) of
                true -> nil;
                false -> al_nth(1, P)
            end
    end.

%% Tests whether a type expression is a `(list T)` spine that `cdr` preserves.
xa_tr_list_ty_p(Ty) ->
    ((is_list(Ty) andalso Ty =/= []) andalso
        is_atom(al_car(Ty)) andalso
        (string:lowercase(al_str(al_car(Ty))) =:= "list")).

%% Tests whether every type of a list equals `want`, used by the numeric builtin rules.
xa_tr_all_ty_p(Tys, Want) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> true;
        false -> case (al_truthy(al_car(Tys)) andalso (xa_tr_ty_key(al_car(Tys)) =:= Want)) of
            true -> xa_tr_all_ty_p(al_cdr(Tys), Want);
            false -> nil
        end
    end.

%% The one type every element of an argument list shares, or nil when any is unknown or two disagree.
xa_tr_uniform_ty(Tys, First) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> First;
        false -> case al_null(al_car(Tys)) of
            true -> nil;
            false -> case (First =:= nil orelse First =:= []) of
                true -> xa_tr_uniform_ty(al_cdr(Tys), al_car(Tys));
                false -> case (xa_tr_ty_key(al_car(Tys)) =:= xa_tr_ty_key(First)) of
                    true -> xa_tr_uniform_ty(al_cdr(Tys), First);
                    false -> nil
                end
            end
        end
    end.

%% Conservative result types of the builtins monomorphization must see through to resolve dispatch.
xa_tr_builtin_ty(Hn, Tys) ->
    case al_truthy(xa_str_in(Hn, "len", "fx+", "fx-", "fx*", "fx/", "string-find", "int", "byte")) of
        true -> i64;
        false -> case al_truthy(xa_str_in(Hn, "cat", "str", "sub", "string-downcase", "string-upcase", "format-sexp")) of
            true -> str;
            false -> case (Hn =:= "sym") of
                true -> sym;
                false -> case al_truthy(xa_str_in(
                    Hn,
                    "null",
                    "pairp",
                    "vecp",
                    "mapp",
                    "numberp",
                    "stringp",
                    "symbolp",
                    "f64p",
                    "not",
                    "equal",
                    "eq",
                    "<",
                    ">",
                    "<=",
                    ">=",
                    "=",
                    "fx<",
                    "fx>",
                    "fx<=",
                    "fx>=",
                    "fx=",
                    "f64<",
                    "f64>",
                    "f64="
                )) of
                    true -> bool;
                    false -> case al_truthy(xa_str_in(Hn, "f64+", "f64-", "f64*", "f64/", "float")) of
                        true -> f64;
                        false -> case (Hn =:= "list") of
                            true -> U = xa_tr_uniform_ty(Tys, nil),
                            case (U =:= nil orelse U =:= []) of
                                true -> nil;
                                false -> [list, U]
                            end;
                            false -> case al_truthy(xa_str_in(Hn, "+", "-", "*")) of
                                true -> case al_truthy(xa_tr_all_ty_p(Tys, "i64")) of
                                    true -> i64;
                                    false -> case al_truthy(xa_tr_all_ty_p(Tys, "f64")) of
                                        true -> f64;
                                        false -> nil
                                    end
                                end;
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Result type of an ordinary call: a declared return type, a constructor, an accessor, a container element read
%% or a builtin. A plain generic's open return type (an ADT accessor's `a`) is instantiated from the argument
%% types at this call site, so reading a field of a `(Box i64)` yields `i64` and a trait method can dispatch on
%% it. `args` carries the call's own arguments, the only place a literal slot index can be read from.
xa_tr_call_ty(Hn0, Tys, Args, Ctx) ->
    Hn = xa_bi_name(Hn0),
    Fh = xa_avl_get(("f:" ++ Hn0), Ctx),
    Mk = xa_avl_get(("mk:" ++ Hn0), Ctx),
    Vr = xa_avl_get(("var:" ++ Hn0), Ctx),
    Ac = xa_avl_get(("acc:" ++ Hn0), Ctx),
    case (not (Fh =:= nil orelse Fh =:= [])) of
        true -> Rec = al_cdr(Fh),
        case al_null(al_nth(2, Rec)) of
            true -> al_nth(1, Rec);
            false -> xa_tr_inst_ret(al_nth(3, Rec), al_nth(0, Rec), Tys, al_nth(2, Rec))
        end;
        false -> case (not (Mk =:= nil orelse Mk =:= [])) of
            true -> al_sym(al_cdr(Mk));
            false -> case (not (Vr =:= nil orelse Vr =:= [])) of
                true -> al_sym(al_cdr(Vr));
                false -> case (not (Ac =:= nil orelse Ac =:= [])) of
                    true -> al_cdr(Ac);
                    false -> case ((Hn =:= "car") andalso (is_list(Tys) andalso Tys =/= [])) of
                        true -> xa_tr_car_ty(al_car(Tys));
                        false -> case ((Hn =:= "cdr") andalso (is_list(Tys) andalso Tys =/= [])) of
                            true -> xa_tr_cdr_ty(al_car(Tys));
                            false -> case (al_truthy(xa_tr_elem_read_head_p(Hn)) andalso (is_list(Tys) andalso Tys =/= [])) of
                                true -> xa_tr_elem_read_ty(al_car(Tys), Args);
                                false -> xa_tr_builtin_ty(Hn, Tys)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Instantiates a generic function's declared return type from one call site's argument types; nil when the
%% result still mentions an unbound type parameter, exactly as an unannotated return does.
xa_tr_inst_ret(Rawret, Ps, Tys, Tpset) ->
    case (Rawret =:= nil orelse Rawret =:= []) of
        true -> nil;
        false -> xa_tr_inst_ty(Rawret, xa_tr_unify_params(Ps, Tys, Tpset, nil), Tpset)
    end.

%% Binds a type parameter to the first concrete argument type that reaches its declared position.
xa_tr_unify(Pat, Ty, Tpset, Tyenv) ->
    case (Pat =:= nil orelse Pat =:= []) of
        true -> Tyenv;
        false -> case (Ty =:= nil orelse Ty =:= []) of
            true -> Tyenv;
            false -> case is_atom(Pat) of
                true -> S = string:lowercase(al_str(Pat)),
                case (al_truthy(xa_sb_has_p(S, Tpset)) andalso al_null(xa_avl_get(S, Tyenv))) of
                    true -> xa_avl_put(S, Ty, Tyenv);
                    false -> Tyenv
                end;
                false -> case ((is_list(Pat) andalso Pat =/= []) andalso (is_list(Ty) andalso Ty =/= [])) of
                    true -> xa_tr_unify_l(al_cdr(Pat), al_cdr(Ty), Tpset, xa_tr_unify1(al_car(Pat), al_car(Ty), Tpset, Tyenv));
                    false -> Tyenv
                end
            end
        end
    end.

%% Indirection keeping `xa-tr-unify` free of non-tail direct self-recursion.
xa_tr_unify1(Pat, Ty, Tpset, Tyenv) ->
    xa_tr_unify(Pat, Ty, Tpset, Tyenv).

%% Unifies the tails of two type expressions position by position.
xa_tr_unify_l(Ps, Ts, Tpset, Tyenv) ->
    case ((is_list(Ps) andalso Ps =/= []) andalso (is_list(Ts) andalso Ts =/= [])) of
        true -> xa_tr_unify_l(al_cdr(Ps), al_cdr(Ts), Tpset, xa_tr_unify1(al_car(Ps), al_car(Ts), Tpset, Tyenv));
        false -> Tyenv
    end.

%% Unifies every declared parameter type of a constrained generic with its inferred argument type.
xa_tr_unify_params(Ps, Tys, Tpset, Tyenv) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> Tyenv;
        false ->
            Pty = case (al_pairp(al_car(Ps)) andalso al_pairp(al_cdr(al_car(Ps)))) of
                true -> al_nth(1, al_car(Ps));
                false -> nil
            end,
            Aty = case (is_list(Tys) andalso Tys =/= []) of
                true -> al_car(Tys);
                false -> nil
            end,
            xa_tr_unify_params(
                al_cdr(Ps),
                case (is_list(Tys) andalso Tys =/= []) of
                    true -> al_cdr(Tys);
                    false -> nil
                end,
                Tpset,
                xa_tr_unify(Pty, Aty, Tpset, Tyenv)
            )
    end.

%% Resolves each constrained type parameter to the concrete type the call site inferred.
xa_tr_cp_types(Cps, Tyenv, Fname, Acc) ->
    case (Cps =:= nil orelse Cps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(al_car(Cps)),
            Hit = xa_avl_get(Nm, Tyenv),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> error(("Type error: cannot infer type argument " ++ (Nm ++ (" of constrained generic " ++ Fname))));
                false -> xa_tr_cp_types(al_cdr(Cps), Tyenv, Fname, al_cons(al_cdr(Hit), Acc))
            end
    end.

%% Rejects a type argument that cannot key one generated specialization, and returns the canonical identity of
%% each: a named type's own name, or the structural key of a constructor application such as `(list i64)`.
xa_tr_cp_idents(Tys, Cps, Fname, Acc) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = xa_tr_ty_ident(al_car(Tys)),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> error(("Type error: type " ++ (xa_tr_ty_show(al_car(Tys)) ++ (" cannot instantiate type parameter " ++ (al_car(al_car(Cps)) ++ (" of " ++ Fname))))));
                false -> xa_tr_cp_idents(al_cdr(Tys), al_cdr(Cps), Fname, al_cons(Nm, Acc))
            end
    end.

%% The mangled name component of each type argument of one instantiation, in declaration order.
xa_tr_cp_comps(Tys, Cps, Fname, Acc) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> lists:reverse(Acc);
        false ->
            C = xa_tr_ty_comp(al_car(Tys)),
            case (C =:= nil orelse C =:= []) of
                true -> error(("Type error: type " ++ (xa_tr_ty_show(al_car(Tys)) ++ (" cannot instantiate type parameter " ++ (al_car(al_car(Cps)) ++ (" of " ++ Fname))))));
                false -> xa_tr_cp_comps(al_cdr(Tys), al_cdr(Cps), Fname, al_cons(C, Acc))
            end
    end.

%% Binds the type parameters of a parameterized impl to the type arguments of one concrete target.
xa_tr_zip_env(Ns, Tys, Acc) ->
    case ((Ns =:= nil orelse Ns =:= []) orelse al_null((is_list(Tys) andalso Tys =/= []))) of
        true -> Acc;
        false -> xa_tr_zip_env(al_cdr(Ns), al_cdr(Tys), xa_avl_put(al_car(Ns), al_car(Tys), Acc))
    end.

%% The concrete type bound to each type parameter of a parameterized impl, in declaration order.
xa_tr_env_tys(Tps, Tyenv, Acc) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            H = xa_avl_get(al_car(al_car(Tps)), Tyenv),
            xa_tr_env_tys(
                al_cdr(Tps),
                Tyenv,
                al_cons(case (H =:= nil orelse H =:= []) of
                    true -> nil;
                    false -> al_cdr(H)
                end, Acc)
            )
    end.

%% Tests whether `ty` implements trait `tlow`: directly, through a registered impl of its own shape, or through
%% the parameterized impl of its constructor once every element constraint that impl declares holds in turn.
%% The recursion is bounded by the monomorphization depth cap, so a constraint chain that never bottoms out
%% fails closed here exactly as the instantiation it would have driven does.
xa_tr_has_impl_p(Tlow, Ty, Ctx, D) ->
    Ident = xa_tr_ty_ident(Ty),
    case (D > xa_tr_depth_cap()) of
        true -> nil;
        false -> case (al_truthy(Ident) andalso al_truthy(xa_sb_has_p(("i:" ++ (Tlow ++ ("|" ++ Ident))), Ctx))) of
            true -> true;
            false -> xa_tr_has_pimpl_p(Tlow, Ty, Ctx, D)
        end
    end.

%% Resolution of one trait obligation through the parameterized impl of the type's own constructor.
xa_tr_has_pimpl_p(Tlow, Ty, Ctx, D) ->
    Head = case ((is_list(Ty) andalso Ty =/= []) andalso al_truthy(xa_proper_list_p(Ty))) of
        true -> xa_tr_ty_head(Ty);
        false -> nil
    end,
    Pr = case (Head =:= nil orelse Head =:= []) of
        true -> nil;
        false -> xa_avl_get(("p:" ++ (Tlow ++ ("|" ++ Head))), Ctx)
    end,
    case (Pr =:= nil orelse Pr =:= []) of
        true -> nil;
        false ->
            Rec = al_cdr(Pr),
            Args = al_cdr(Ty),
            case al_null((xa_list_len(al_nth(1, Rec)) =:= xa_list_len(Args))) of
                true -> nil;
                false ->
                    xa_tr_has_cps_p(
                        al_nth(0, Rec),
                        xa_tr_env_tys(al_nth(0, Rec), xa_tr_zip_env(al_nth(1, Rec), Args, nil), nil),
                        Ctx,
                        (D + 1)
                    )
            end
    end.

%% Tests every element constraint of a parameterized impl against the types one target binds to it.
xa_tr_has_cps_p(Tps, Tys, Ctx, D) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> true;
        false -> case al_truthy(xa_tr_has_traits_p(al_cdr(al_car(Tps)), al_car(Tys), Ctx, D)) of
            true -> xa_tr_has_cps_p(al_cdr(Tps), al_cdr(Tys), Ctx, D);
            false -> nil
        end
    end.

%% Tests every trait of one bound against a concrete element type; an element whose type stayed unknown
%% satisfies nothing.
xa_tr_has_traits_p(Traits, Ty, Ctx, D) ->
    case (Traits =:= nil orelse Traits =:= []) of
        true -> true;
        false -> case (Ty =:= nil orelse Ty =:= []) of
            true -> nil;
            false -> case al_truthy(xa_tr_has_impl_p(string:lowercase(al_car(Traits)), Ty, Ctx, D)) of
                true -> xa_tr_has_traits_p(al_cdr(Traits), Ty, Ctx, D);
                false -> nil
            end
        end
    end.

%% Display name of a type in a diagnostic: a declared type's own spelling, or the type expression itself.
xa_tr_ty_disp_of(Ty, Ctx) ->
    Nm = xa_tr_tyname(Ty),
    case (Nm =:= nil orelse Nm =:= []) of
        true -> xa_tr_ty_show(Ty);
        false -> xa_tr_type_disp(Nm, Ctx)
    end.

%% Enforces every trait constraint of one type parameter against the registered impls, resolving a structured
%% type argument through the parameterized impl of its constructor.
xa_tr_chk_one_impl(Traits, Ty, Ctx) ->
    case (Traits =:= nil orelse Traits =:= []) of
        true -> true;
        false -> case al_truthy(xa_tr_has_impl_p(string:lowercase(al_car(Traits)), Ty, Ctx, 0)) of
            true -> xa_tr_chk_one_impl(al_cdr(Traits), Ty, Ctx);
            false -> error(("Type error: type " ++ (xa_tr_ty_disp_of(Ty, Ctx) ++ (" does not implement trait " ++ al_car(Traits)))))
        end
    end.

%% Enforces the trait constraints of every type parameter of one instantiation.
xa_tr_chk_impls(Cps, Tys, Ctx) ->
    case (Cps =:= nil orelse Cps =:= []) of
        true -> true;
        false ->
            _C = xa_tr_chk_one_impl(al_cdr(al_car(Cps)), al_car(Tys), Ctx),
            xa_tr_chk_impls(al_cdr(Cps), al_cdr(Tys), Ctx)
    end.

%% Binds the constrained type parameters of a specialization to their concrete type arguments.
xa_tr_bind_cps(Cps, Tys, Tyenv) ->
    case (Cps =:= nil orelse Cps =:= []) of
        true -> Tyenv;
        false -> xa_tr_bind_cps(al_cdr(Cps), al_cdr(Tys), xa_avl_put(al_car(al_car(Cps)), al_car(Tys), Tyenv))
    end.

%% Tests whether one type parameter carries a trait constraint on this generic.
xa_tr_cp_member_p(Nm, Cps) ->
    case (Cps =:= nil orelse Cps =:= []) of
        true -> nil;
        false -> case (Nm =:= al_car(al_car(Cps))) of
            true -> true;
            false -> xa_tr_cp_member_p(Nm, al_cdr(Cps))
        end
    end.

%% Keeps the unconstrained type parameters of a generic, which survive into the specialized header.
xa_tr_free_tps(Alltp, Cps, Acc) ->
    case (Alltp =:= nil orelse Alltp =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_tr_cp_member_p(al_car(Alltp), Cps)) of
            true -> xa_tr_free_tps(al_cdr(Alltp), Cps, Acc);
            false -> xa_tr_free_tps(al_cdr(Alltp), Cps, al_cons(al_car(Alltp), Acc))
        end
    end.

%% Converts a list of type-parameter names back into header symbols.
xa_tr_syms(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_tr_syms(al_cdr(Xs), al_cons(al_sym(al_car(Xs)), Acc))
    end.

%% Converts effect-parameter names back into `!e` header symbols, so a specialization re-declares every effect
%% parameter its inherited capability spec still mentions.
xa_tr_eff_syms(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_tr_eff_syms(al_cdr(Xs), al_cons(al_sym(("!" ++ al_car(Xs))), Acc))
    end.

%% Substitutes the concrete type arguments into the declared parameter list of a specialization.
xa_tr_subst_params(Ps, Tyenv, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            xa_tr_subst_params(
                al_cdr(Ps),
                Tyenv,
                al_cons(case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P))) of
                    true -> [al_car(P) | al_cons(xa_tr_subst_env(al_nth(1, P), Tyenv), al_cdr(al_cdr(P)))];
                    false -> P
                end, Acc)
            )
    end.

%% Builds the canonical owner key `<fn>|<t1>|<t2>...` of a monomorphized instance so two distinct concrete
%% type-argument tuples whose z-encoded `<fn>__xat_...` symbols ever collide are detected as defense in depth.
xa_tr_spec_owner_loop(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false -> xa_tr_spec_owner_loop(al_cdr(Names), (Acc ++ ("|" ++ al_car(Names))))
    end.

%% Queues one monomorphized instance, rejecting z-encoded specialization name collisions and depth cap
%% overflow. `benv` carries the complete type substitution of a parameterized impl's instance, which binds
%% every type parameter of its template rather than only the constrained ones; `owner` names the module that
%% wrote such an impl, so the generated helper keeps that module's privacy.
xa_tr_enqueue(Fnlow, Spec, Names, Tyargs, Benv, Owner, St) ->
    Okey = xa_tr_spec_owner_loop(Names, Fnlow),
    Prev = xa_avl_get(("s:" ++ Spec), al_nth(0, St)),
    case ((not (Prev =:= nil orelse Prev =:= [])) andalso (al_cdr(Prev) =:= Okey)) of
        true -> St;
        false -> case (not (Prev =:= nil orelse Prev =:= [])) of
            true -> error(("Impl error: trait specializations " ++ (al_cdr(Prev) ++ (" and " ++ (Okey ++ (" both generate " ++ (Spec ++ "; rename one so the generated names stay distinct")))))));
            false -> D = (al_nth(2, St) + 1),
            case (D > xa_tr_depth_cap()) of
                true -> error(("Type error: trait specialization depth exceeded while instantiating " ++ Fnlow));
                false ->
                    [
                        xa_avl_put(
                            ("s:" ++ Spec),
                            Okey,
                            case (Owner =:= nil orelse Owner =:= []) of
                                true -> al_nth(0, St);
                                false -> xa_avl_put(("so:" ++ Spec), Owner, al_nth(0, St))
                            end
                        ),
                        al_cons([Fnlow, Spec, Tyargs, D, Benv], al_nth(1, St)),
                        al_nth(2, St)
                    ]
            end
        end
    end.

%% Concrete type-parameter substitution of the specialization being rewritten, or nil outside one.
xa_tr_sub_of(Tps) ->
    H = xa_avl_get(" ?sub", Tps),
    case (H =:= nil orelse H =:= []) of
        true -> nil;
        false -> al_cdr(H)
    end.

%% Tests whether the rewriter is walking a template's abstract check copy.
xa_tr_abs_p(Tps) ->
    xa_sb_has_p(" ?abs", Tps).

%% Tests whether a template type variable carries a given trait among its declared bounds (abstract mode only).
xa_tr_tv_bound_p(Nm, Tlow, Tps) ->
    H = xa_avl_get(Nm, Tps),
    case (not (H =:= nil orelse H =:= [])) of
        true ->
            case al_pairp(al_cdr(H)) of true -> xa_tr_eff_member_p(Tlow, al_cdr(H)); false -> nil end;
        false -> nil
    end.

%% Rewrites the declared type of one `(name T)` / `(name . T)` binder under a specialization's substitution.
xa_tr_subst_binder(V, Sub) ->
    case ((Sub =:= nil orelse Sub =:= []) orelse al_null((is_list(V) andalso V =/= []))) of
        true -> V;
        false -> case al_pairp(al_cdr(V)) of
            true -> [al_car(V) | al_cons(xa_tr_subst_env(al_nth(1, V), Sub), al_cdr(al_cdr(V)))];
            false -> case al_null(al_cdr(V)) of
                true -> V;
                false -> al_cons(al_car(V), xa_tr_subst_env(al_cdr(V), Sub))
            end
        end
    end.

%% Rewrites the declared types of a proper binder list (lambda parameters, `bind` binders) under a substitution.
xa_tr_subst_plist(Ps, Sub) ->
    case (al_truthy(Sub) andalso (is_list(Ps) andalso Ps =/= []) andalso al_truthy(xa_proper_list_p(Ps))) of
        true -> xa_tr_subst_params(Ps, Sub, nil);
        false -> Ps
    end.

%% Rewrites a list of argument expressions, returning `(arguments types state)`.
xa_tr_rw_args(Xs, Env, Tps, Ctx, St, Acc, Tacc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> [lists:reverse(Acc), lists:reverse(Tacc), St];
        false ->
            R = xa_tr_rw_expr(al_car(Xs), Env, Tps, Ctx, St),
            xa_tr_rw_args(
                al_cdr(Xs),
                Env,
                Tps,
                Ctx,
                al_nth(2, R),
                al_cons(al_nth(0, R), Acc),
                al_cons(al_nth(1, R), Tacc)
            )
    end.

%% Rewrites a body form list, returning `(forms type-of-last state)`.
xa_tr_rw_body(Xs, Env, Tps, Ctx, St, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> [lists:reverse(Acc), nil, St];
        false ->
            R = xa_tr_rw_expr(al_car(Xs), Env, Tps, Ctx, St),
            case al_pairp(al_cdr(Xs)) of
                true -> xa_tr_rw_body(al_cdr(Xs), Env, Tps, Ctx, al_nth(2, R), al_cons(al_nth(0, R), Acc));
                false -> [lists:reverse(al_cons(al_nth(0, R), Acc)), al_nth(1, R), al_nth(2, R)]
            end
    end.

%% Rewrites `let` / `let*` / `par-let` bindings, extending the inference environment as it goes. Inside a
%% specialization each binder's declared type is instantiated, so `((tmp a) x)` binds `tmp` at the concrete type.
xa_tr_rw_bnds(Bnds, Ienv, Benv, Seq, Tps, Ctx, St, Acc) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> [lists:reverse(Acc), Benv, St];
        false ->
            B = al_car(Bnds),
            V = xa_tr_subst_binder(
                case (is_list(B) andalso B =/= []) of
                    true -> al_car(B);
                    false -> B
                end,
                xa_tr_sub_of(Tps)
            ),
            Init = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_nth(1, B);
                false -> nil
            end,
            Nm = case is_atom(V) of
                true -> xa_tr_chk_local(string:lowercase(al_str(V)));
                false -> case ((is_list(V) andalso V =/= []) andalso is_atom(al_car(V))) of
                    true -> xa_tr_chk_local(string:lowercase(al_str(al_car(V))));
                    false -> nil
                end
            end,
            Dty = case al_null((is_list(V) andalso V =/= [])) of
                true -> nil;
                false -> case al_pairp(al_cdr(V)) of
                    true -> al_nth(1, V);
                    false -> case al_null(al_cdr(V)) of
                        true -> nil;
                        false -> al_cdr(V)
                    end
                end
            end,
            R = xa_tr_rw_expr(Init, Ienv, Tps, Ctx, St),
            Ity = case al_null(al_nth(1, R)) of
                true -> xa_tr_adt_field_ty(Init, Ienv, Ctx);
                false -> al_nth(1, R)
            end,
            Ty = case (Dty =:= nil orelse Dty =:= []) of
                true -> Ity;
                false -> Dty
            end,
            Benv2 = case (Nm =:= nil orelse Nm =:= []) of
                true -> Benv;
                false -> xa_avl_put(Nm, Ty, Benv)
            end,
            Nb = case (is_list(B) andalso B =/= []) of
                true -> [V | al_cons(al_nth(0, R), al_cdr(al_cdr(B)))];
                false -> B
            end,
            xa_tr_rw_bnds(
                al_cdr(Bnds),
                case al_truthy(Seq) of
                    true -> Benv2;
                    false -> Ienv
                end,
                Benv2,
                Seq,
                Tps,
                Ctx,
                al_nth(2, R),
                al_cons(Nb, Acc)
            )
    end.

%% Rewrites `cond` clauses, joining the result types of every arm.
xa_tr_rw_cls(Cls, Env, Tps, Ctx, St, Acc, Ty, First) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> [lists:reverse(Acc), Ty, St];
        false ->
            C = al_car(Cls),
            R = xa_tr_rw_body(
                case (is_list(C) andalso C =/= []) of
                    true -> C;
                    false -> nil
                end,
                Env,
                Tps,
                Ctx,
                St,
                nil
            ),
            xa_tr_rw_cls(
                al_cdr(Cls),
                Env,
                Tps,
                Ctx,
                al_nth(2, R),
                al_cons(case (is_list(C) andalso C =/= []) of
                    true -> al_nth(0, R);
                    false -> C
                end, Acc),
                case al_truthy(First) of
                    true -> al_nth(1, R);
                    false -> xa_tr_join_ty(Ty, al_nth(1, R))
                end,
                nil
            )
    end.

%% Rewrites `case` clause bodies while leaving the key datums of each clause intact; `sv` names the scrutinee
%% variable when this `case` is a lowered ADT `match`, so each arm knows the variant its tag selects.
xa_tr_rw_case_cls(Cls, Sv, Env, Tps, Ctx, St, Acc) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> [lists:reverse(Acc), St];
        false ->
            C = al_car(Cls),
            Benv = case (is_list(C) andalso C =/= []) of
                true -> xa_tr_case_arm_env(Sv, al_car(C), Env);
                false -> Env
            end,
            R = xa_tr_rw_body(
                case (is_list(C) andalso C =/= []) of
                    true -> al_cdr(C);
                    false -> nil
                end,
                Benv,
                Tps,
                Ctx,
                St,
                nil
            ),
            xa_tr_rw_case_cls(
                al_cdr(Cls),
                Sv,
                Env,
                Tps,
                Ctx,
                al_nth(2, R),
                al_cons(case (is_list(C) andalso C =/= []) of
                    true -> al_cons(al_car(C), al_nth(0, R));
                    false -> C
                end, Acc)
            )
    end.

%% Rewrites `match` clause bodies with every pattern binder bound as an unknown local.
xa_tr_rw_match_cls(Cls, Env, Tps, Ctx, St, Acc) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> [lists:reverse(Acc), St];
        false ->
            C = al_car(Cls),
            Benv = case (is_list(C) andalso C =/= []) of
                true -> xa_tr_pat_env([al_car(C)], Env);
                false -> Env
            end,
            R = xa_tr_rw_body(
                case (is_list(C) andalso C =/= []) of
                    true -> al_cdr(C);
                    false -> nil
                end,
                Benv,
                Tps,
                Ctx,
                St,
                nil
            ),
            xa_tr_rw_match_cls(
                al_cdr(Cls),
                Env,
                Tps,
                Ctx,
                al_nth(2, R),
                al_cons(case (is_list(C) andalso C =/= []) of
                    true -> al_cons(al_car(C), al_nth(0, R));
                    false -> C
                end, Acc)
            )
    end.

%% Checks every argument of a resolved trait method call against the instantiated signature.
xa_tr_chk_args(Ps, Tys, Tp, Dty, Mdisp, I) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false ->
            Want = xa_tr_subst_tp(al_cdr(al_car(Ps)), Tp, Dty),
            Got = case (is_list(Tys) andalso Tys =/= []) of
                true -> al_car(Tys);
                false -> nil
            end,
            case ((Got =:= nil orelse Got =:= []) orelse
                (xa_tr_ty_key(Want) =:= "any") orelse
                (xa_tr_ty_key(Got) =:= xa_tr_ty_key(Want))) of
                true ->
                    xa_tr_chk_args(
                        al_cdr(Ps),
                        case (is_list(Tys) andalso Tys =/= []) of
                            true -> al_cdr(Tys);
                            false -> nil
                        end,
                        Tp,
                        Dty,
                        Mdisp,
                        (I + 1)
                    );
                false -> error(("Type error: argument " ++ (al_str((I + 1)) ++ (" of trait method " ++ (Mdisp ++ (" expects " ++ (xa_tr_ty_show(Want) ++ (" but got " ++ xa_tr_ty_show(Got)))))))))
            end
    end.

%% Declared parameter types of a trait method instantiated at the receiver type.
xa_tr_stub_ptys(Ps, Tp, Dty, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false -> xa_tr_stub_ptys(al_cdr(Ps), Tp, Dty, al_cons(xa_tr_subst_tp(al_cdr(al_car(Ps)), Tp, Dty), Acc))
    end.

%% Typed stub parameters `((p0 T0) (p1 T1) ...)` over a list of parameter types.
xa_tr_stub_params(Ptys, I, Acc) ->
    case al_null((is_list(Ptys) andalso Ptys =/= [])) of
        true -> lists:reverse(Acc);
        false -> xa_tr_stub_params(al_cdr(Ptys), (I + 1), al_cons([al_sym(("p" ++ al_str(I))), al_car(Ptys)], Acc))
    end.

%% Binds each argument of a stubbed call to a fresh `__xat_a<i>` temporary, returning the `let` binding list.
xa_tr_stub_tmps(Args, I, Acc) ->
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_tr_stub_tmps(
                al_cdr(Args),
                (I + 1),
                al_cons([al_sym(("__xat_a" ++ al_str(I))), al_car(Args)], Acc)
            )
    end.

%% Capability clause re-declaring a trait method's normalized effects (lowercase `!cap` names) on its stub type, or
%% `!pure` when it is pure (omitting the 3rd `fn` slot would leave the stub unannotated and require `!dyn` in any
%% module that also has escaping effectful closures).
xa_tr_stub_caps(Effs) ->
    case (Effs =:= nil orelse Effs =:= []) of
        true -> '!pure';
        false -> case al_null(al_cdr(Effs)) of
            true -> al_sym(al_car(Effs));
            false -> xa_tr_syms(Effs, nil)
        end
    end.

%% Stands in for a trait method call on a template type variable inside the template's abstract check copy:
%%   (let ((__xat_a0 arg0) ...)
%%     (let ((__xat_stub (__xa_uniq nil (lambda ((p0 T0) ...) -> R (error ...)) '(fn (T0 ...) R !eff))))
%%       (funcall __xat_stub __xat_a0 ...)))
%% (the typed binder in the shape macro expansion gives every annotated `let`). The arguments are evaluated first,
%% outside every generated binder, and the declared function type carries the method's exact signature and
%% effects (`!pure` when pure) at that type variable, so the typechecker and capability checker see the call the
%% trait declares while no impl is chosen. The copy is never called, so the stub body never runs.
xa_tr_stub_call(Mrec, Tp, Dty, Args) ->
    Ptys = xa_tr_stub_ptys(al_nth(2, Mrec), Tp, Dty, nil),
    Rty = xa_tr_subst_tp(al_nth(3, Mrec), Tp, Dty),
    Fty = [fn, Ptys, Rty, xa_tr_stub_caps(al_nth(4, Mrec))],
    Lam = [
        lambda,
        xa_tr_stub_params(Ptys, 0, nil),
        '->',
        Rty,
        [error, ("unreachable trait method stub " ++ al_nth(1, Mrec))]
    ],
    Tmps = xa_tr_stub_tmps(Args, 0, nil),
    [
        'let',
        Tmps,
        [
            'let',
            [['__xat_stub', ['__xa_uniq', nil, Lam, [quote, Fty]]]],
            [funcall | al_cons('__xat_stub', xa_tr_binder_syms(Tmps, nil))]
        ]
    ].

%% The binder symbols of a `let` binding list, in order.
xa_tr_binder_syms(Bnds, Acc) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> lists:reverse(Acc);
        false -> xa_tr_binder_syms(al_cdr(Bnds), al_cons(al_car(al_car(Bnds)), Acc))
    end.

%% Looks up the generated helper of one trait method at a concrete receiver type, named or structured.
xa_tr_impl_hit(Tlow, Dty, Hn, Ctx) ->
    Ident = xa_tr_ty_ident(Dty),
    case (Ident =:= nil orelse Ident =:= []) of
        true -> nil;
        false -> xa_avl_get(("im:" ++ (Tlow ++ ("|" ++ (Ident ++ ("|" ++ Hn))))), Ctx)
    end.

%% Resolves a concrete trait-method call directly to its impl helper, with zero runtime dispatch. A receiver
%% typed by a type parameter is only legal inside a template's abstract check copy, and only when the trait is
%% among that variable's declared bounds; it becomes a typed stub there (`xa-tr-stub-call`). A structured
%% receiver with no impl of its own shape goes to the parameterized impl of its constructor.
xa_tr_rw_method(Hn, Args, Tys, Tps, Ctx, St) ->
    Tlow = al_cdr(xa_avl_get(("m:" ++ Hn), Ctx)),
    Trec = al_cdr(xa_avl_get(("t:" ++ Tlow), Ctx)),
    Tdisp = al_nth(0, Trec),
    Tp = al_nth(1, Trec),
    Mrec = xa_tr_find_method(al_nth(2, Trec), Hn),
    Ps = al_nth(2, Mrec),
    Mdisp = al_nth(1, Mrec),
    _Ar = case (xa_list_len(Args) =:= xa_list_len(Ps)) of
        true -> true;
        false -> error(("Type error: trait method " ++ (Mdisp ++ (" expects " ++ (al_str(xa_list_len(Ps)) ++ " arguments")))))
    end,
    Dty = al_nth(al_nth(5, Mrec), Tys),
    Dname = xa_tr_tyname(Dty),
    _U = case (Dty =:= nil orelse Dty =:= []) of
        true -> error(("Type error: cannot infer the receiver type of trait method " ++ Mdisp));
        false -> true
    end,
    Tvar = case al_truthy(Dname) of true -> xa_sb_has_p(Dname, Tps); false -> nil end,
    _Tv = case (al_truthy(Tvar) andalso al_null(xa_tr_tv_bound_p(Dname, Tlow, Tps))) of
        true -> error(("Type error: type parameter " ++ (Dname ++ (" lacks required trait constraint " ++ Tdisp))));
        false -> true
    end,
    Rty = xa_tr_subst_tp(al_nth(3, Mrec), Tp, Dty),
    _Ck = xa_tr_chk_args(Ps, Tys, Tp, Dty, Mdisp, 0),
    Impl = case al_truthy(Tvar) of
        true -> nil;
        false -> xa_tr_impl_hit(Tlow, Dty, Hn, Ctx)
    end,
    case al_truthy(Tvar) of
        true -> [xa_tr_stub_call(Mrec, Tp, Dty, Args), Rty, St];
        false -> case (not (Impl =:= nil orelse Impl =:= [])) of
            true -> [al_cons(al_sym(al_cdr(Impl)), Args), Rty, St];
            false -> xa_tr_rw_bmethod(Hn, Args, Tps, Ctx, St, Tlow, Tdisp, Tp, Mrec, Dty, Rty)
        end
    end.

%% Resolves a trait-method call whose receiver is a structured type through the parameterized impl of its
%% constructor: the impl's type parameters are bound from the receiver, every element constraint is enforced,
%% and the method template is monomorphized once per receiver type under the impl helper name of the shared
%% naming contract (`(Ord (list i64))` reaches `__xat_impl_ord_list_i64_cmp`). A recursive call on the same
%% receiver type finds that instance already queued, so the specialized body keeps its own tail recursion.
%% Inside a template's abstract check copy the call becomes a typed stub instead, once the bounds of the
%% template's own type variables are shown to cover the impl's element constraints.
xa_tr_rw_bmethod(Hn, Args, Tps, Ctx, St, Tlow, Tdisp, Tp, Mrec, Dty, Rty) ->
    Head = case ((is_list(Dty) andalso Dty =/= []) andalso al_truthy(xa_proper_list_p(Dty))) of
        true -> xa_tr_ty_head(Dty);
        false -> nil
    end,
    Pr = case (Head =:= nil orelse Head =:= []) of
        true -> nil;
        false -> xa_avl_get(("p:" ++ (Tlow ++ ("|" ++ Head))), Ctx)
    end,
    _Im = case (Pr =:= nil orelse Pr =:= []) of
        true -> error(("Type error: type " ++ (xa_tr_ty_disp_of(Dty, Ctx) ++ (" does not implement trait " ++ Tdisp))));
        false -> true
    end,
    Rec = al_cdr(Pr),
    Targs = al_nth(1, Rec),
    Tas = al_cdr(Dty),
    _Ar = case (xa_list_len(Targs) =:= xa_list_len(Tas)) of
        true -> true;
        false -> error(("Type error: type " ++ (xa_tr_ty_show(Dty) ++ (" does not implement trait " ++ Tdisp))))
    end,
    Tyenv = xa_tr_zip_env(Targs, Tas, nil),
    Itps = al_nth(0, Rec),
    Itys = xa_tr_env_tys(Itps, Tyenv, nil),
    case al_truthy(xa_tr_abs_p(Tps)) of
        true ->
            _En = xa_tr_chk_entail(Itps, Itys, Tps, Ctx, Tdisp),
            [xa_tr_stub_call(Mrec, Tp, Dty, Args), Rty, St];
        false ->
            _El = xa_tr_chk_impls(Itps, Itys, Ctx),
            _Sp = xa_tr_chk_conc_supers(xa_tr_all_supers(Tlow, Ctx), Dty, Tdisp, Ctx),
            Comp = xa_tr_ty_comp(Dty),
            _C = case (Comp =:= nil orelse Comp =:= []) of
                true -> error(("Type error: type " ++ (xa_tr_ty_show(Dty) ++ (" cannot instantiate trait " ++ Tdisp))));
                false -> true
            end,
            Tmpl = xa_tr_bimpl_name(Tlow, xa_tr_zenc(Head), Hn),
            Own = xa_avl_get(("io:" ++ Tmpl), Ctx),
            Spec = xa_tr_impl_name_c(Tlow, Comp, Hn),
            St1 = xa_tr_enqueue(
                Tmpl,
                Spec,
                [xa_tr_ty_ident(Dty)],
                Itys,
                Tyenv,
                case (Own =:= nil orelse Own =:= []) of
                    true -> nil;
                    false -> al_cdr(Own)
                end,
                St
            ),
            [al_cons(al_sym(Spec), Args), Rty, St1]
    end.

%% Re-checks every supertrait obligation at the concrete type one parameterized impl is instantiated for. Pass
%% A proves the obligation structurally over the whole constructor; this proves it again for the exact element
%% types the call supplies, so `(cmp (list (make-NoEq 1)) ...)` is rejected when `NoEq` has no `Eq` impl even
%% though `(list a)` does have one for every `a` that is `Eq`.
xa_tr_chk_conc_supers(Ss, Dty, Tdisp, Ctx) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> true;
        false -> case al_truthy(xa_tr_has_impl_p(al_car(Ss), Dty, Ctx, 0)) of
            true -> xa_tr_chk_conc_supers(al_cdr(Ss), Dty, Tdisp, Ctx);
            false -> error(("Type error: type " ++ (xa_tr_ty_show(Dty) ++ (" must implement supertrait " ++ (xa_tr_trait_disp(al_car(Ss), Ctx) ++ (" required by " ++ Tdisp))))))
        end
    end.

%% Requires every trait of a callee constraint among the bounds of the template type variable bound to it.
xa_tr_chk_tv_traits(Traits, Nm, Tps) ->
    case (Traits =:= nil orelse Traits =:= []) of
        true -> true;
        false -> case al_truthy(xa_tr_tv_bound_p(Nm, string:lowercase(al_car(Traits)), Tps)) of
            true -> xa_tr_chk_tv_traits(al_cdr(Traits), Nm, Tps);
            false -> error(("Type error: type parameter " ++ (Nm ++ (" lacks required trait constraint " ++ al_car(Traits)))))
        end
    end.

%% Entailment of one constraint by an open type argument inside a template's abstract check copy: the type's
%% constructor must carry a parameterized impl of the trait. The impl's own element constraints are enforced
%% when an instance is built, at the concrete types the caller supplies there.
xa_tr_chk_abs_traits(Traits, Ty, Ctx) ->
    H = case ((is_list(Ty) andalso Ty =/= []) andalso al_truthy(xa_proper_list_p(Ty))) of
        true -> xa_tr_ty_head(Ty);
        false -> nil
    end,
    case (H =:= nil orelse H =:= []) of
        true -> error(("Type error: type " ++ (xa_tr_ty_show(Ty) ++ " cannot instantiate a trait-constrained type parameter")));
        false -> xa_tr_chk_abs_loop(Traits, Ty, H, Ctx)
    end.

%% Checks one open type argument against each trait of a bound, by the parameterized impls of its constructor.
xa_tr_chk_abs_loop(Traits, Ty, H, Ctx) ->
    case (Traits =:= nil orelse Traits =:= []) of
        true -> true;
        false -> case al_truthy(xa_sb_has_p(("p:" ++ (string:lowercase(al_car(Traits)) ++ ("|" ++ H))), Ctx)) of
            true -> xa_tr_chk_abs_loop(al_cdr(Traits), Ty, H, Ctx);
            false -> error(("Type error: type " ++ (xa_tr_ty_show(Ty) ++ (" does not implement trait " ++ al_car(Traits)))))
        end
    end.

%% Checks the trait constraints of one constrained generic call made inside a template's abstract check copy: a
%% type argument that is one of the template's own type variables must carry every trait the callee requires
%% (bounded polymorphism), a concrete one must be a named type implementing each of them, and a structured one
%% must have a parameterized impl of each.
xa_tr_chk_entail(Cps, Tys, Tps, Ctx, Fname) ->
    case (Cps =:= nil orelse Cps =:= []) of
        true -> true;
        false ->
            Ty = al_car(Tys),
            Nm = xa_tr_tyname(Ty),
            _C = case (al_truthy(Nm) andalso al_truthy(xa_sb_has_p(Nm, Tps))) of
                true -> xa_tr_chk_tv_traits(al_cdr(al_car(Cps)), Nm, Tps);
                false -> case (not (Nm =:= nil orelse Nm =:= [])) of
                    true -> xa_tr_chk_one_impl(al_cdr(al_car(Cps)), Ty, Ctx);
                    false -> case (is_list(Ty) andalso Ty =/= []) of
                        true -> xa_tr_chk_abs_traits(al_cdr(al_car(Cps)), Ty, Ctx);
                        false -> error(("Type error: type " ++ (xa_tr_ty_show(Ty) ++ (" cannot instantiate type parameter " ++ (al_car(al_car(Cps)) ++ (" of " ++ Fname))))))
                    end
                end
            end,
            xa_tr_chk_entail(al_cdr(Cps), al_cdr(Tys), Tps, Ctx, Fname)
    end.

%% Rewrites a call of a constrained generic to its monomorphized instance, queueing the instance. Inside a
%% template's abstract check copy the call goes to the callee's own check copy instead, once the bounds of the
%% template's type variables are shown to cover the callee's constraints; no instance is queued from there.
xa_tr_rw_generic(Hn, Args, Tys, Tps, Ctx, St) ->
    G = al_cdr(xa_avl_get(("g:" ++ Hn), Ctx)),
    Ps = al_nth(2, G),
    Cps = al_nth(8, G),
    Tpset = al_nth(9, G),
    _Ar = case (xa_list_len(Args) =:= xa_list_len(Ps)) of
        true -> true;
        false -> error(("Type error: constrained generic " ++ (Hn ++ (" expects " ++ (al_str(xa_list_len(Ps)) ++ " arguments")))))
    end,
    Tyenv = xa_tr_unify_params(Ps, Tys, Tpset, nil),
    Tyargs = xa_tr_cp_types(Cps, Tyenv, Hn, nil),
    Rty = case al_truthy(al_nth(3, G)) of
        true -> xa_tr_inst_ty(al_nth(4, G), Tyenv, Tpset);
        false -> nil
    end,
    case al_truthy(xa_tr_abs_p(Tps)) of
        true ->
            _En = xa_tr_chk_entail(Cps, Tyargs, Tps, Ctx, Hn),
            [al_cons(al_sym(xa_tr_chk_name(Hn)), Args), Rty, St];
        false ->
            Idents = xa_tr_cp_idents(Tyargs, Cps, Hn, nil),
            _Im = xa_tr_chk_impls(Cps, Tyargs, Ctx),
            Spec = xa_tr_spec_name(Hn, xa_tr_cp_comps(Tyargs, Cps, Hn, nil)),
            St1 = xa_tr_enqueue(Hn, Spec, Idents, Tyargs, nil, nil, St),
            [al_cons(al_sym(Spec), Args), Rty, St1]
    end.

%% Tests whether a substituted type still mentions an unbound type parameter, making it unusable.
xa_tr_ty_open_p(Ty, Tpset) ->
    xa_tr_ty_open_loop([Ty], Tpset).

%% Explicit-stack scan for leftover type parameters inside a substituted type expression.
xa_tr_ty_open_loop(Stk, Tpset) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (X =:= nil orelse X =:= []) of
                true -> xa_tr_ty_open_loop(Rem, Tpset);
                false -> case is_atom(X) of
                    true -> case al_truthy(xa_sb_has_p(string:lowercase(al_str(X)), Tpset)) of
                        true -> true;
                        false -> xa_tr_ty_open_loop(Rem, Tpset)
                    end;
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> xa_tr_ty_open_loop([al_car(X) | al_cons(al_cdr(X), Rem)], Tpset);
                        false -> xa_tr_ty_open_loop(Rem, Tpset)
                    end
                end
            end
    end.

%% Rewrites one call form, resolving trait methods and constrained generics by their argument types.
xa_tr_rw_call(Hn, E, Env, Tps, Ctx, St) ->
    R = xa_tr_rw_args(al_cdr(E), Env, Tps, Ctx, St, nil, nil),
    case al_truthy(xa_tr_env_has_p(Hn, Env)) of
        true -> [al_cons(al_car(E), al_nth(0, R)), nil, al_nth(2, R)];
        false -> case al_truthy(xa_sb_has_p(("f:" ++ Hn), Ctx)) of
            true -> [al_cons(al_car(E), al_nth(0, R)), xa_tr_call_ty(Hn, al_nth(1, R), al_nth(0, R), Ctx), al_nth(2, R)];
            false -> case al_truthy(xa_sb_has_p(("m:" ++ Hn), Ctx)) of
                true -> xa_tr_rw_method(Hn, al_nth(0, R), al_nth(1, R), Tps, Ctx, al_nth(2, R));
                false -> case al_truthy(xa_sb_has_p(("g:" ++ Hn), Ctx)) of
                    true -> xa_tr_rw_generic(Hn, al_nth(0, R), al_nth(1, R), Tps, Ctx, al_nth(2, R));
                    false -> case (string_find(Hn, "__xat__chk", 0) >= 0) of
                        true -> error(("Trait error: forbidden internal compiler name " ++ (Hn ++ ": a template check copy is never callable")));
                        false -> [al_cons(al_car(E), al_nth(0, R)), xa_tr_call_ty(Hn, al_nth(1, R), al_nth(0, R), Ctx), al_nth(2, R)]
                    end
                end
            end
        end
    end.

%% Rewrites a `lambda`, binding its parameters before walking the body. Inside a specialization the parameter and
%% return annotations are instantiated at the concrete types.
xa_tr_rw_lambda(Hd, Args, Env, Tps, Ctx, St) ->
    Lh = xa_parse_lambda_hdr(Args),
    Sub = xa_tr_sub_of(Tps),
    Lps = xa_tr_subst_plist(al_nth(0, Lh), Sub),
    Lret = case (Sub =:= nil orelse Sub =:= []) of
        true -> al_nth(3, Lh);
        false -> xa_tr_subst_env(al_nth(3, Lh), Sub)
    end,
    Benv = xa_tr_params_env(Lps, Env),
    R = xa_tr_rw_body(al_nth(4, Lh), Benv, Tps, Ctx, St, nil),
    Pfx = case al_truthy(al_nth(2, Lh)) of
        true -> [Hd, Lps, '->', Lret];
        false -> [Hd, Lps]
    end,
    [xa_append_fast(Pfx, al_nth(0, R)), nil, al_nth(2, R)].

%% Rewrites `bind` / `mv-let`: the producer under the enclosing scope, the body with every bare or typed `(x T)`
%% binder in scope at its declared type (instantiated inside a specialization); the form takes the body's type.
xa_tr_rw_bind(Hd, Args, E, Env, Tps, Ctx, St) ->
    case al_null(((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)))) of
        true -> [E, nil, St];
        false ->
            Bnds = xa_tr_subst_plist(al_car(Args), xa_tr_sub_of(Tps)),
            Rp = xa_tr_rw_expr(al_nth(1, Args), Env, Tps, Ctx, St),
            Benv = case al_truthy(xa_proper_list_p(Bnds)) of
                true -> xa_tr_params_env(Bnds, Env);
                false -> xa_tr_pat_env([Bnds], Env)
            end,
            R = xa_tr_rw_body(al_cdr(al_cdr(Args)), Benv, Tps, Ctx, al_nth(2, Rp), nil),
            [[Hd | [Bnds | al_cons(al_nth(0, Rp), al_nth(0, R))]], al_nth(1, R), al_nth(2, R)]
    end.

%% Rewrites `__xa_uniq`, instantiating its quoted type annotation inside a specialization.
xa_tr_rw_uniq(Hd, Args, Env, Tps, Ctx, St) ->
    R = xa_tr_rw_args(Args, Env, Tps, Ctx, St, nil, nil),
    Q0 = xa_nth_safe(2, Args),
    Qq = ((is_list(Q0) andalso Q0 =/= []) andalso
        is_atom(al_car(Q0)) andalso
        (al_str(al_car(Q0)) =:= "quote") andalso
        al_pairp(al_cdr(Q0))),
    Sub = xa_tr_sub_of(Tps),
    Q = case (al_truthy(Qq) andalso al_truthy(Sub)) of
        true -> [quote, xa_tr_subst_env(al_nth(1, Q0), Sub)];
        false -> Q0
    end,
    Ra = al_nth(0, R),
    Na = case (al_truthy(Qq) andalso al_truthy(Sub)) of
        true -> [al_car(Ra) | [al_nth(1, Ra) | al_cons(Q, al_cdr(al_cdr(al_cdr(Ra))))]];
        false -> Ra
    end,
    [
        al_cons(Hd, Na),
        case al_truthy(Qq) of
            true -> al_nth(1, Q);
            false -> xa_nth_safe(1, al_nth(1, R))
        end,
        al_nth(2, R)
    ].

%% Rewrites one compound form, dispatching the binding forms before ordinary calls.
xa_tr_rw_form(Hd, Hn, Args, E, Env, Tps, Ctx, St) ->
    case al_truthy(xa_str_in(Hn, "quote", "__xa_vec_lit")) of
        true -> [
            E,
            case (Hn =:= "quote") of
                true -> xa_tr_quote_ty(Args);
                false -> vec
            end,
            St
        ];
        false -> case al_truthy(xa_str_in(Hn, "let", "let*", "par-let")) of
            true -> Seq = (Hn =:= "let*"),
            Rb = xa_tr_rw_bnds(al_car(Args), Env, Env, Seq, Tps, Ctx, St, nil),
            R = xa_tr_rw_body(al_cdr(Args), al_nth(1, Rb), Tps, Ctx, al_nth(2, Rb), nil),
            [[Hd | al_cons(al_nth(0, Rb), al_nth(0, R))], al_nth(1, R), al_nth(2, R)];
            false -> case (Hn =:= "lambda") of
                true -> xa_tr_rw_lambda(Hd, Args, Env, Tps, Ctx, St);
                false -> case al_truthy(xa_str_in(Hn, "mv-let", "bind")) of
                    true -> xa_tr_rw_bind(Hd, Args, E, Env, Tps, Ctx, St);
                    false -> case (Hn =:= "if") of
                        true -> R_1 = xa_tr_rw_args(Args, Env, Tps, Ctx, St, nil, nil),
                        [
                            al_cons(Hd, al_nth(0, R_1)),
                            case (xa_list_len(Args) =:= 3) of
                                true -> xa_tr_join_ty(al_nth(1, al_nth(1, R_1)), al_nth(2, al_nth(1, R_1)));
                                false -> nil
                            end,
                            al_nth(2, R_1)
                        ];
                        false -> case (Hn =:= "cond") of
                            true -> R_2 = xa_tr_rw_cls(Args, Env, Tps, Ctx, St, nil, nil, true),
                            [al_cons(Hd, al_nth(0, R_2)), al_nth(1, R_2), al_nth(2, R_2)];
                            false -> case (Hn =:= "case") of
                                true -> Rk = xa_tr_rw_expr(al_car(Args), Env, Tps, Ctx, St),
                                R_3 = xa_tr_rw_case_cls(al_cdr(Args), xa_tr_case_tag_var(al_car(Args)), Env, Tps, Ctx, al_nth(2, Rk), nil),
                                [[Hd | al_cons(al_nth(0, Rk), al_nth(0, R_3))], nil, al_nth(1, R_3)];
                                false -> case (Hn =:= "match") of
                                    true -> Rk_1 = xa_tr_rw_expr(al_car(Args), Env, Tps, Ctx, St),
                                    R_4 = xa_tr_rw_match_cls(al_cdr(Args), Env, Tps, Ctx, al_nth(2, Rk_1), nil),
                                    [[Hd | al_cons(al_nth(0, Rk_1), al_nth(0, R_4))], nil, al_nth(1, R_4)];
                                    false -> case (Hn =:= "recv-match") of
                                        true -> R_5 = xa_tr_rw_match_cls(Args, Env, Tps, Ctx, St, nil),
                                        [al_cons(Hd, al_nth(0, R_5)), nil, al_nth(1, R_5)];
                                        false -> case al_truthy(xa_str_in(Hn, "progn", "with-arena", "catch-return")) of
                                            true -> R_6 = xa_tr_rw_body(Args, Env, Tps, Ctx, St, nil),
                                            [al_cons(Hd, al_nth(0, R_6)), al_nth(1, R_6), al_nth(2, R_6)];
                                            false -> case (Hn =:= "__xa_uniq") of
                                                true -> xa_tr_rw_uniq(Hd, Args, Env, Tps, Ctx, St);
                                                false -> xa_tr_rw_call(Hn, E, Env, Tps, Ctx, St)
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

%% Receiver type of an integer literal during trait dispatch, matching `xa-typ-int-lit-type` exactly: a 61-bit
%% fixnum is `i64`; a BigInt literal still inside the signed 64-bit window stays unknown, because the
%% `allowbig` codegen path legitimately takes one where an `i64` is declared; anything wider is the exact
%% `int`, so `(sq 1000000000000000000000000)` dispatches to `(impl (Dbl int) ...)` instead of failing to infer
%% a receiver at all.
xa_tr_lit_ty(E) ->
    case al_truthy(xa_fixnum_fits(E)) of
        true -> i64;
        false -> case ((E >= -9223372036854775808) andalso (E =< 9223372036854775807)) of
            true -> nil;
            false -> int
        end
    end.

%% Rewrites one expression, returning `(rewritten-form inferred-type state)`.
xa_tr_rw_expr(E, Env, Tps, Ctx, St) ->
    case (E =:= nil orelse E =:= []) of
        true -> [E, nil, St];
        false -> case is_list(E) of
            true -> [E, str, St];
            false -> case is_float(E) of
                true -> [E, f64, St];
                false -> case is_number(E) of
                    true -> [E, xa_tr_lit_ty(E), St];
                    false -> case is_atom(E) of
                        true -> S = string:lowercase(al_str(E)),
                        case (al_truthy(xa_sb_has_p(("m:" ++ S), Ctx)) andalso al_null(xa_tr_env_has_p(S, Env))) of
                            true -> error(("Unbound variable: " ++ S));
                            false ->
                                [
                                    E,
                                    case (S =:= "t") of
                                        true -> bool;
                                        false -> xa_tr_env_ty(S, Env)
                                    end,
                                    St
                                ]
                        end;
                        false -> case al_null((is_list(E) andalso E =/= [])) of
                            true -> [E, nil, St];
                            false -> case al_null(is_atom(al_car(E))) of
                                true -> R = xa_tr_rw_args(E, Env, Tps, Ctx, St, nil, nil),
                                [al_nth(0, R), nil, al_nth(2, R)];
                                false -> xa_tr_rw_form(al_car(E), string:lowercase(al_str(al_car(E))), al_cdr(E), E, Env, Tps, Ctx, St)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Validates a `(a Trait ...)` constraint list and returns its trait names.
xa_tr_cnames(Xs, Fname, Nm, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            is_atom(al_car(Xs)) andalso
            al_null(al_null(al_car(Xs)))) of
            true -> xa_tr_cnames(al_cdr(Xs), Fname, Nm, al_cons(al_str(al_car(Xs)), Acc));
            false -> error(("Type error: invalid trait constraint on type parameter " ++ (Nm ++ (" of " ++ Fname))))
        end
    end.

%% Collects the trait-constrained type parameters of one `def` header in declaration order.
xa_tr_hdr_cparams(Ps, Fname, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false -> case al_pairp(al_car(Ps)) of
            true -> xa_tr_hdr_cparams(
                al_cdr(Ps),
                Fname,
                al_cons(al_cons(string:lowercase(al_str(al_car(al_car(Ps)))), xa_tr_cnames(al_cdr(al_car(Ps)), Fname, al_str(al_car(al_car(Ps))), nil)), Acc)
            );
            false -> xa_tr_hdr_cparams(al_cdr(Ps), Fname, Acc)
        end
    end.

%% Fails closed when a constraint names a trait the program never declared.
xa_tr_chk_traits(Traits, Nm, Fname, Ctx) ->
    case (Traits =:= nil orelse Traits =:= []) of
        true -> true;
        false -> case al_truthy(xa_sb_has_p(("t:" ++ string:lowercase(al_car(Traits))), Ctx)) of
            true -> xa_tr_chk_traits(al_cdr(Traits), Nm, Fname, Ctx);
            false -> error(("Type error: unknown trait " ++ (al_car(Traits) ++ (" in constraint on type parameter " ++ (Nm ++ (" of " ++ Fname))))))
        end
    end.

%% Validates every constraint of one constrained generic header.
xa_tr_chk_cparams(Cps, Fname, Ctx) ->
    case (Cps =:= nil orelse Cps =:= []) of
        true -> true;
        false ->
            _C = xa_tr_chk_traits(al_cdr(al_car(Cps)), al_car(al_car(Cps)), Fname, Ctx),
            xa_tr_chk_cparams(al_cdr(Cps), Fname, Ctx)
    end.

%% Bounds of one constrained type parameter with the transitive supertraits of each declared bound appended, so
%% a `(a Ord)` parameter of a generic whose trait declares `:super (Eq a)` also carries `Eq`: its body may call
%% a supertrait method on `a` directly and pass `a` on to a generic constrained by the supertrait alone.
xa_tr_close_bounds(Traits, Ctx) ->
    xa_tr_close_bounds_loop(Traits, Ctx, lists:reverse(Traits)).

%% Appends the supertrait closure of each declared bound onto the reversed bound list.
xa_tr_close_bounds_loop(Todo, Ctx, Acc) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_tr_close_bounds_loop(
                al_cdr(Todo),
                Ctx,
                xa_tr_push_supers(xa_tr_all_supers(string:lowercase(al_car(Todo)), Ctx), Ctx, Acc)
            )
    end.

%% Pushes one supertrait closure onto a reversed bound list, skipping the traits it already names.
xa_tr_push_supers(Ss, Ctx, Acc) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> Acc;
        false ->
            xa_tr_push_supers(
                al_cdr(Ss),
                Ctx,
                case al_truthy(xa_tr_eff_member_p(al_car(Ss), xa_tr_low_list(Acc, nil))) of
                    true -> Acc;
                    false -> al_cons(xa_tr_trait_disp(al_car(Ss), Ctx), Acc)
                end
            )
    end.

%% Closes the bounds of every constrained type parameter of one generic header under supertraits.
xa_tr_cps_with_supers(Cps, Ctx, Acc) ->
    case (Cps =:= nil orelse Cps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_tr_cps_with_supers(
                al_cdr(Cps),
                Ctx,
                al_cons(al_cons(al_car(al_car(Cps)), xa_tr_close_bounds(al_cdr(al_car(Cps)), Ctx)), Acc)
            )
    end.

%% Records one definition as either a constrained generic template or a plain callable signature. Slot 11 keeps
%% the header's effect parameters, which `xa-parse-fn-hdr` reports apart from the type parameters of slot 10 and
%% which every specialization must re-declare for its own `!e` capability spec to parse. A method template of a
%% parameterized impl is always recorded as a template, even when the impl constrains none of its type
%% parameters, so one worklist monomorphizes constrained and unconstrained blanket impls alike.
xa_tr_add_sig(F, Ctx) ->
    Hdr = al_nth(1, F),
    Hi = xa_parse_fn_hdr(Hdr, "Function error"),
    Fname = al_nth(0, Hi),
    Alltp = al_nth(2, Hi),
    Eps = al_nth(3, Hi),
    Tpset = xa_str_list_to_avl(Alltp, nil),
    Cps0 = case (is_list(Hdr) andalso Hdr =/= []) of
        true -> xa_tr_hdr_cparams(al_cdr(Hdr), Fname, nil);
        false -> nil
    end,
    Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
    Ret = case al_truthy(al_nth(0, Sig)) of
        true -> al_nth(1, Sig);
        false -> nil
    end,
    case ((Cps0 =:= nil orelse Cps0 =:= []) andalso al_null(xa_tr_bimpl_name_p(Fname))) of
        true ->
            xa_avl_put(
                ("f:" ++ Fname),
                [
                    al_nth(2, F),
                    case al_truthy(xa_tr_ty_open_p(Ret, Tpset)) of
                        true -> nil;
                        false -> Ret
                    end,
                    Tpset,
                    Ret
                ],
                Ctx
            );
        false ->
            _C = xa_tr_chk_cparams(Cps0, Fname, Ctx),
            xa_avl_put(
                ("g:" ++ Fname),
                [
                    al_car(F),
                    Hdr,
                    al_nth(2, F),
                    al_nth(0, Sig),
                    al_nth(1, Sig),
                    al_nth(2, Sig),
                    al_nth(3, Sig),
                    al_nth(4, Sig),
                    xa_tr_cps_with_supers(Cps0, Ctx, nil),
                    Tpset,
                    Alltp,
                    Eps
                ],
                Ctx
            )
    end.

%% Collects every definition signature of the expanded program before monomorphization runs, reading a definition
%% left wrapped by module flattening through its `__xa_mod_top` wrapper, and records macro and FFI import names
%% (`x:`) so no trait method can take one.
xa_tr_collect_sigs(Forms, Ctx) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Ctx;
        false ->
            F0 = al_car(Forms),
            F = case ((is_list(F0) andalso F0 =/= []) andalso
                (al_car(F0) =:= '__xa_mod_top') andalso
                al_pairp(al_cdr(F0)) andalso
                al_pairp(al_cdr(al_cdr(F0)))) of
                true -> al_nth(2, F0);
                false -> F0
            end,
            Hn = case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true -> string:lowercase(al_str(al_car(F)));
                false -> ""
            end,
            case (al_truthy(xa_str_in(Hn, "defun", "defun-local", "def", "def-")) andalso
                al_pairp(al_cdr(F)) andalso
                al_pairp(al_cdr(al_cdr(F)))) of
                true -> xa_tr_collect_sigs(al_cdr(Forms), xa_tr_add_sig(F, Ctx));
                false -> case (al_truthy(xa_str_in(Hn, "defmacro", "extern-c")) andalso
                    al_pairp(al_cdr(F)) andalso
                    is_atom(al_nth(1, F)) andalso
                    (not al_null(al_nth(1, F)))) of
                    true -> xa_tr_collect_sigs(
                        al_cdr(Forms),
                        xa_avl_put(("x:" ++ string:lowercase(al_str(al_nth(1, F)))), true, Ctx)
                    );
                    false -> xa_tr_collect_sigs(al_cdr(Forms), Ctx)
                end
            end
    end.

%% Lowercase names of the top-level `defmacro` forms of a program.
xa_tr_macro_names(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false -> case (al_pairp(al_car(Forms)) andalso
            is_atom(al_car(al_car(Forms))) andalso
            al_pairp(al_cdr(al_car(Forms))) andalso
            (string:lowercase(al_str(al_car(al_car(Forms)))) =:= "defmacro") andalso
            is_atom(al_nth(1, al_car(Forms))) andalso
            (not al_null(al_nth(1, al_car(Forms))))) of
            true -> xa_tr_macro_names(
                al_cdr(Forms),
                xa_avl_put(string:lowercase(al_str(al_nth(1, al_car(Forms)))), true, Acc)
            );
            false -> xa_tr_macro_names(al_cdr(Forms), Acc)
        end
    end.

%% First `(method . trait)` of the top-level `trait` forms (and of the `__xa_trait_meta` records seeded from sibling
%% interfaces) whose method name is a user macro, or nil.
xa_tr_macro_hit(Forms, Mset) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Forms)) andalso
            is_atom(al_car(al_car(Forms))) andalso
            al_pairp(al_cdr(al_car(Forms)))) of
            true -> F = al_car(Forms),
            Hn = string:lowercase(al_str(al_car(F))),
            Hit = case ((Hn =:= "trait") andalso al_pairp(al_nth(1, F)) andalso is_atom(al_car(al_nth(1, F)))) of
                true -> xa_tr_macro_hit_ms(al_cdr(al_cdr(F)), string:lowercase(al_str(al_car(al_nth(1, F)))), Mset, nil);
                false -> case ((Hn =:= "__xa_trait_meta") andalso
                    al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(F))))) andalso
                    is_list(al_nth(1, F))) of
                    true -> xa_tr_macro_hit_ms(al_nth(4, F), al_nth(1, F), Mset, true);
                    false -> nil
                end
            end,
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_tr_macro_hit(al_cdr(Forms), Mset);
                false -> Hit
            end;
            false -> xa_tr_macro_hit(al_cdr(Forms), Mset)
        end
    end.

%% First method of one trait's method list (source signatures, or metadata tuples when `meta`) named like a macro.
xa_tr_macro_hit_ms(Ms, Tlow, Mset, Meta) ->
    case al_null((is_list(Ms) andalso Ms =/= [])) of
        true -> nil;
        false ->
            M = al_car(Ms),
            Nm = case (al_truthy(Meta) andalso (is_list(M) andalso M =/= []) andalso is_list(al_car(M))) of
                true -> string:lowercase(al_car(M));
                false -> case ((Meta =:= nil orelse Meta =:= []) andalso
                    (is_list(M) andalso M =/= []) andalso
                    is_atom(al_car(M)) andalso
                    (not al_null(al_car(M)))) of
                    true -> string:lowercase(al_str(al_car(M)));
                    false -> nil
                end
            end,
            case (al_truthy(Nm) andalso al_truthy(xa_sb_has_p(Nm, Mset))) of
                true -> al_cons(Nm, Tlow);
                false -> xa_tr_macro_hit_ms(al_cdr(Ms), Tlow, Mset, Meta)
            end
    end.

%% Rejects any top-level `trait` in `forms` or seeded `__xa_trait_meta` in `ifm` whose method name is in `mset`.
xa_tr_chk_macro_set(Forms, Ifm, Mset) ->
    case (Mset =:= nil orelse Mset =:= []) of
        true -> true;
        false ->
            Hit = xa_tr_macro_hit(
                case (Ifm =:= nil orelse Ifm =:= []) of
                    true -> Forms;
                    false -> xa_append_fast(Forms, Ifm)
                end,
                Mset
            ),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> true;
                false -> error(("Trait error: method " ++ (al_car(Hit) ++ (" of trait " ++ (al_cdr(Hit) ++ (" collides with the definition of " ++ (al_car(Hit) ++ " in this unit")))))))
            end
    end.

%% Rejects a trait method named like a user macro before user macros are expanded and stripped: the macro would
%% silently rewrite every call of the method (and, through a seeded trait, a sibling unit's method) into its
%% expansion. Runs on the forms `xa-expand-user-macros-if` receives, with the sibling interface's metadata.
xa_tr_chk_macro_collide(Forms, Ifm) ->
    xa_tr_chk_macro_set(Forms, Ifm, xa_tr_macro_names(Forms, nil)).

%% Rejects any top-level `trait` in `forms` or seeded `__xa_trait_meta` in `ifm` whose method name is bound by an
%% unqualified top-level `(import ...)` in `unqual` (`name -> (mod . "mod/name")`).
xa_tr_chk_unqual_imports(Forms, Ifm, Unqual) ->
    case (Unqual =:= nil orelse Unqual =:= []) of
        true -> true;
        false ->
            Hit = xa_tr_macro_hit(
                case (Ifm =:= nil orelse Ifm =:= []) of
                    true -> Forms;
                    false -> xa_append_fast(Forms, Ifm)
                end,
                Unqual
            ),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> true;
                false ->
                    Uhit = xa_avl_get(al_car(Hit), Unqual),
                    Qn = case (Uhit =:= nil orelse Uhit =:= []) of
                        true -> al_car(Hit);
                        false -> al_cdr(al_cdr(Uhit))
                    end,
                    error(("Trait error: method " ++ (al_car(Hit) ++ (" of trait " ++ (al_cdr(Hit) ++ (" collides with imported " ++ (Qn ++ " in this unit")))))))
            end
    end.

%% Fails closed when a trait method takes the name of a definition, macro or FFI import of this unit (generated
%% struct and ADT helpers included), or a builtin, module-qualified or reserved name. A trait seeded from a
%% sibling unit's interface is checked as well: calls resolve by head name, so such a method would silently
%% capture every call of the existing function in this unit, a private `def-` helper or a builtin alike.
xa_tr_chk_collisions(Ks, Ctx) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false -> case ((al_len(al_car(Ks)) > 2) andalso (al_sub(al_car(Ks), 0, 2) =:= "m:")) of
            true -> Nm = al_sub(al_car(Ks), 2, al_len(al_car(Ks))),
            Tlow = al_cdr(xa_avl_get(al_car(Ks), Ctx)),
            case (al_null(xa_tr_qual_name_ok_p(Nm)) orelse
                al_truthy(xa_tr_reserved_name_p(Nm)) orelse
                al_truthy(xa_tr_builtin_name_p(xa_tr_base_name(Nm)))) of
                true -> error(("Trait error: invalid method name " ++ (Nm ++ (" in trait " ++ Tlow))));
                false -> case (al_truthy(xa_sb_has_p(("f:" ++ Nm), Ctx)) orelse
                    al_truthy(xa_sb_has_p(("g:" ++ Nm), Ctx)) orelse
                    al_truthy(xa_sb_has_p(("x:" ++ Nm), Ctx))) of
                    true -> error(("Trait error: method " ++ (Nm ++ (" of trait " ++ (Tlow ++ (" collides with the definition of " ++ (Nm ++ " in this unit")))))));
                    false -> xa_tr_chk_collisions(al_cdr(Ks), Ctx)
                end
            end;
            false -> xa_tr_chk_collisions(al_cdr(Ks), Ctx)
        end
    end.

%% Splits a declared return spec into `(type . refinement-predicate)`: a two-element `(T pred)` whose predicate
%% mentions `result` or starts with a comparison or type predicate (the shapes `xa-split-ret-refinement-tp` reads as
%% refinements) yields its predicate; any other spec yields `(spec . nil)`.
xa_tr_split_ret(Rawret) ->
    case ((is_list(Rawret) andalso Rawret =/= []) andalso
        al_truthy(xa_proper_list_p(Rawret)) andalso
        al_pairp(al_cdr(Rawret)) andalso
        al_null(al_cdr(al_cdr(Rawret))) andalso
        al_pairp(al_nth(1, Rawret)) andalso
        is_atom(al_car(Rawret)) andalso
        (not al_null(al_car(Rawret))) andalso
        al_null(xa_str_in(string:lowercase(al_str(al_car(Rawret))), "values", "fn", "struct", "?", "tuple")) andalso
        (al_truthy(xa_ret_mentions_result_p(al_nth(1, Rawret))) orelse
            al_truthy(xa_ret_pred_head_p(al_nth(1, Rawret))))) of
        true -> al_cons(al_car(Rawret), al_nth(1, Rawret));
        false -> [Rawret]
    end.

%% Rewrites the refinement predicate of every `(x T pred)` parameter under the parameter environment, so a trait
%% call inside an inline refinement resolves like one in the body.
xa_tr_rw_prefs(Ps, Env, Tps, Ctx, St, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> [lists:reverse(Acc), St];
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso
                al_truthy(xa_proper_list_p(P)) andalso
                al_pairp(al_cdr(P)) andalso
                al_pairp(al_cdr(al_cdr(P)))) of
                true ->
                    R = xa_tr_rw_expr(al_nth(2, P), Env, Tps, Ctx, St),
                    xa_tr_rw_prefs(
                        al_cdr(Ps),
                        Env,
                        Tps,
                        Ctx,
                        al_nth(2, R),
                        al_cons([al_car(P) | [al_nth(1, P) | al_cons(al_nth(0, R), al_cdr(al_cdr(al_cdr(P))))]], Acc)
                    );
                false -> xa_tr_rw_prefs(al_cdr(Ps), Env, Tps, Ctx, St, al_cons(P, Acc))
            end
    end.

%% Rewrites the leading `requires` / `ensures` / `decreases` clauses of a definition body, an `ensures` clause seeing
%% `result` at the declared return type through `renv`; returns `(clauses remaining-body state)`.
xa_tr_rw_ctrs(Body, Env, Renv, Tps, Ctx, St, Acc) ->
    case ((is_list(Body) andalso Body =/= []) andalso
        al_pairp(al_car(Body)) andalso
        is_atom(al_car(al_car(Body))) andalso
        (not al_null(al_car(al_car(Body)))) andalso
        al_truthy(xa_str_in(string:lowercase(al_str(al_car(al_car(Body)))), "requires", "ensures", "decreases"))) of
        true ->
            C = al_car(Body),
            R = xa_tr_rw_args(
                al_cdr(C),
                case (string:lowercase(al_str(al_car(C))) =:= "ensures") of
                    true -> Renv;
                    false -> Env
                end,
                Tps,
                Ctx,
                St,
                nil,
                nil
            ),
            xa_tr_rw_ctrs(
                al_cdr(Body),
                Env,
                Renv,
                Tps,
                Ctx,
                al_nth(2, R),
                al_cons(al_cons(al_car(C), al_nth(0, R)), Acc)
            );
        false -> [lists:reverse(Acc), Body, St]
    end.

%% Rewrites a definition's signature and body: parameter refinements, the return refinement `rpred` and the leading
%% contract clauses (both seeing `result` at the declared return type `rty`), then the body. Returns
%% `(params return-predicate body state)`.
xa_tr_rw_sig_body(Ps, Body, Env, Rty, Rpred, Tps, Ctx, St) ->
    Pr = xa_tr_rw_prefs(Ps, Env, Tps, Ctx, St, nil),
    Renv = xa_avl_put("result", Rty, Env),
    Rr = case (Rpred =:= nil orelse Rpred =:= []) of
        true -> [nil, nil, al_nth(1, Pr)];
        false -> xa_tr_rw_expr(Rpred, Renv, Tps, Ctx, al_nth(1, Pr))
    end,
    Cr = xa_tr_rw_ctrs(Body, Env, Renv, Tps, Ctx, al_nth(2, Rr), nil),
    Br = xa_tr_rw_body(al_nth(1, Cr), Env, Tps, Ctx, al_nth(2, Cr), nil),
    [al_nth(0, Pr), al_nth(0, Rr), xa_append_fast(al_nth(0, Cr), al_nth(0, Br)), al_nth(2, Br)].

%% Rewrites one ordinary definition under its parameter environment: inline refinements, contracts and body.
xa_tr_rw_def(F, Hi, Ctx, St) ->
    Ps = al_nth(2, F),
    Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
    Spl = case al_truthy(al_nth(0, Sig)) of
        true -> xa_tr_split_ret(al_nth(1, Sig));
        false -> [nil]
    end,
    R = xa_tr_rw_sig_body(
        Ps,
        al_nth(4, Sig),
        xa_tr_params_env(Ps, nil),
        al_car(Spl),
        al_cdr(Spl),
        xa_str_list_to_avl(al_nth(2, Hi), nil),
        Ctx,
        St
    ),
    Ret = case al_null(al_cdr(Spl)) of
        true -> al_nth(1, Sig);
        false -> [al_car(Spl), al_nth(1, R)]
    end,
    Tail = case al_truthy(al_nth(2, Sig)) of
        true -> al_cons(al_nth(3, Sig), al_nth(2, R));
        false -> al_nth(2, R)
    end,
    Full = case al_truthy(al_nth(0, Sig)) of
        true -> ['->' | al_cons(Ret, Tail)];
        false -> Tail
    end,
    [[al_car(F) | [al_nth(1, F) | al_cons(al_nth(0, R), Full)]], al_nth(3, R)].

%% Builds one monomorphized instance of a constrained generic, rewriting its body at the bound types. The
%% specialized header keeps the unconstrained type parameters and every effect parameter of the template, so a
%% `!e` capability spec carried over from the template still names a declared effect variable. The body is
%% walked with the concrete substitution in `tps`, so its local `let`, `lambda`, `bind` and `__xa_uniq`
%% annotations are instantiated as well as its header. An instance of a parameterized impl's method template
%% carries its own complete substitution, which binds every type parameter of the template and leaves none
%% abstract in the generated helper.
xa_tr_make_spec(It, Ctx, St) ->
    Fnlow = al_nth(0, It),
    G = al_cdr(xa_avl_get(("g:" ++ Fnlow), Ctx)),
    Cps = al_nth(8, G),
    Benv = xa_nth_safe(4, It),
    Tyenv = case (Benv =:= nil orelse Benv =:= []) of
        true -> xa_tr_bind_cps(Cps, al_nth(2, It), nil);
        false -> Benv
    end,
    Rest = case (Benv =:= nil orelse Benv =:= []) of
        true -> xa_tr_free_tps(al_nth(10, G), Cps, nil);
        false -> nil
    end,
    Hps = xa_append_fast(xa_tr_syms(Rest, nil), xa_tr_eff_syms(al_nth(11, G), nil)),
    Nps = xa_tr_subst_params(al_nth(2, G), Tyenv, nil),
    Nhdr = case (Hps =:= nil orelse Hps =:= []) of
        true -> al_sym(al_nth(1, It));
        false -> al_cons(al_sym(al_nth(1, It)), Hps)
    end,
    Spl = case al_truthy(al_nth(3, G)) of
        true -> xa_tr_split_ret(al_nth(4, G));
        false -> [nil]
    end,
    Rty = xa_tr_subst_env(al_car(Spl), Tyenv),
    R = xa_tr_rw_sig_body(
        Nps,
        al_nth(7, G),
        xa_tr_params_env(Nps, nil),
        Rty,
        al_cdr(Spl),
        xa_avl_put(" ?sub", Tyenv, xa_str_list_to_avl(Rest, nil)),
        Ctx,
        [al_nth(0, St), al_nth(1, St), al_nth(3, It)]
    ),
    Ret = case al_null(al_cdr(Spl)) of
        true -> Rty;
        false -> [Rty, al_nth(1, R)]
    end,
    Tail = case al_truthy(al_nth(5, G)) of
        true -> al_cons(al_nth(6, G), al_nth(2, R));
        false -> al_nth(2, R)
    end,
    Full = case al_truthy(al_nth(3, G)) of
        true -> ['->' | al_cons(Ret, Tail)];
        false -> Tail
    end,
    St2 = al_nth(3, R),
    [[al_nth(0, G) | [Nhdr | al_cons(al_nth(0, R), Full)]] | [al_nth(0, St2), al_nth(1, St2), al_nth(2, St)]].

%% Lowercase trait bounds of one type parameter of a template, or `t` when the template leaves it unconstrained.
xa_tr_bounds_of(Nm, Cps) ->
    case (Cps =:= nil orelse Cps =:= []) of
        true -> true;
        false -> case (Nm =:= al_car(al_car(Cps))) of
            true -> xa_tr_low_list(al_cdr(al_car(Cps)), nil);
            false -> xa_tr_bounds_of(Nm, al_cdr(Cps))
        end
    end.

%% Lowercases every name of a list.
xa_tr_low_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_tr_low_list(al_cdr(Xs), al_cons(string:lowercase(al_car(Xs)), Acc))
    end.

%% Maps every type parameter of a template to its bounds for the abstract-mode rewriter.
xa_tr_abs_tps(Alltp, Cps, Acc) ->
    case (Alltp =:= nil orelse Alltp =:= []) of
        true -> Acc;
        false ->
            xa_tr_abs_tps(
                al_cdr(Alltp),
                Cps,
                xa_avl_put(al_car(Alltp), xa_tr_bounds_of(al_car(Alltp), Cps), Acc)
            )
    end.

%% Builds the abstract check copy `<fn>__xat__chk` of a constrained generic template: the template with its type
%% variables kept abstract (constraints dropped) and its body rewritten in abstract mode, where a trait call on a
%% type variable must be covered by that variable's bounds and becomes a typed stub, and a constrained generic
%% call checks its constraints and calls the callee's own check copy. Emitted as a private definition, the copy
%% is typechecked and capability-checked like any dead code, so a template is checked even when nothing calls
%% it, while the tree shaker drops the copy from the binary; nothing ever calls it.
xa_tr_make_chk(Fnlow, Ctx, St) ->
    G = al_cdr(xa_avl_get(("g:" ++ Fnlow), Ctx)),
    Alltp = al_nth(10, G),
    Tps = xa_avl_put(" ?abs", true, xa_tr_abs_tps(Alltp, al_nth(8, G), nil)),
    Hps = xa_append_fast(xa_tr_syms(Alltp, nil), xa_tr_eff_syms(al_nth(11, G), nil)),
    Nhdr = al_cons(al_sym(xa_tr_chk_name(Fnlow)), Hps),
    Spl = case al_truthy(al_nth(3, G)) of
        true -> xa_tr_split_ret(al_nth(4, G));
        false -> [nil]
    end,
    R = xa_tr_rw_sig_body(
        al_nth(2, G),
        al_nth(7, G),
        xa_tr_params_env(al_nth(2, G), nil),
        al_car(Spl),
        al_cdr(Spl),
        Tps,
        Ctx,
        St
    ),
    Ret = case al_null(al_cdr(Spl)) of
        true -> al_nth(4, G);
        false -> [al_car(Spl), al_nth(1, R)]
    end,
    Tail = case al_truthy(al_nth(5, G)) of
        true -> al_cons(al_nth(6, G), al_nth(2, R));
        false -> al_nth(2, R)
    end,
    Full = case al_truthy(al_nth(3, G)) of
        true -> ['->' | al_cons(Ret, Tail)];
        false -> Tail
    end,
    [['defun-local' | [Nhdr | al_cons(al_nth(0, R), Full)]], al_nth(3, R)].

%% Drains the specialization worklist, emitting each instance and queueing the ones it reaches.
xa_tr_drain(St, Ctx, Acc) ->
    case al_null(al_nth(1, St)) of
        true -> al_cons(lists:reverse(Acc), St);
        false ->
            It = al_car(al_nth(1, St)),
            R = xa_tr_make_spec(It, Ctx, [al_nth(0, St), al_cdr(al_nth(1, St)), al_nth(2, St)]),
            xa_tr_drain(al_cdr(R), Ctx, al_cons(al_car(R), Acc))
    end.

%% Walks the top level, replacing each constrained generic template by its abstract check copy and rewriting
%% every other definition and expression; a form left wrapped by module flattening is rewritten inside its
%% `__xa_mod_top` wrapper the same way.
xa_tr_rw_top(Forms, Ctx, St, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [lists:reverse(Acc), St];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (al_truthy(xa_str_in(Hn, "defun", "defun-local", "def", "def-")) andalso
                        al_pairp(al_cdr(al_cdr(F)))) of
                        true -> Hi = xa_parse_fn_hdr(al_nth(1, F), "Function error"),
                        R = case al_truthy(xa_sb_has_p(("g:" ++ al_nth(0, Hi)), Ctx)) of
                            true -> xa_tr_make_chk(al_nth(0, Hi), Ctx, St);
                            false -> xa_tr_rw_def(F, Hi, Ctx, St)
                        end,
                        xa_tr_rw_top(al_cdr(Forms), Ctx, al_nth(1, R), al_cons(al_nth(0, R), Acc));
                        false -> case al_truthy(xa_str_in(
                            Hn,
                            "export",
                            "extern-c",
                            "export-c",
                            "defmacro",
                            "__xa_mod_priv_meta",
                            "__xa_type_meta",
                            "__xa_struct_meta",
                            "__xa_data_meta"
                        )) of
                            true -> xa_tr_rw_top(al_cdr(Forms), Ctx, St, al_cons(F, Acc));
                            false -> case ((Hn =:= "__xa_mod_top") andalso al_pairp(al_cdr(al_cdr(F)))) of
                                true -> R_1 = xa_tr_rw_top1([al_nth(2, F)], Ctx, St),
                                xa_tr_rw_top(
                                    al_cdr(Forms),
                                    Ctx,
                                    al_nth(1, R_1),
                                    al_cons(['__xa_mod_top', al_nth(1, F), al_car(al_nth(0, R_1))], Acc)
                                );
                                false -> R_2 = xa_tr_rw_expr(F, nil, nil, Ctx, St),
                                xa_tr_rw_top(al_cdr(Forms), Ctx, al_nth(2, R_2), al_cons(al_nth(0, R_2), Acc))
                            end
                        end
                    end;
                false -> xa_tr_rw_top(al_cdr(Forms), Ctx, St, al_cons(F, Acc))
            end
    end.

%% Indirection keeping `xa-tr-rw-top` free of non-tail direct self-recursion.
xa_tr_rw_top1(Forms, Ctx, St) ->
    xa_tr_rw_top(Forms, Ctx, St, nil).

%% Start index of the last `__xat_` marker of a generated name: the split point between `<fn>` and its suffix.
xa_tr_last_xat(S, I, Best) ->
    J = string_find(S, "__xat_", I),
    case (J < 0) of
        true -> Best;
        false -> xa_tr_last_xat(S, (J + 1), J)
    end.

%% Lowercase names of the module-qualified definitions the trait passes generated (the specializations and check
%% copy of a module's constrained generic): exactly the `__xat_` names containing `/`, since user code can bind
%% no `__xat_` name and an impl helper name never contains `/`.
xa_tr_gen_qual_names(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            Nm = case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                al_pairp(al_cdr(F)) andalso
                al_truthy(xa_str_in(string:lowercase(al_str(al_car(F))), "defun", "defun-local", "def", "def-"))) of
                true -> xa_tr_def_name(F);
                false -> nil
            end,
            xa_tr_gen_qual_names(
                al_cdr(Forms),
                case (al_truthy(Nm) andalso
                    al_truthy(xa_tr_reserved_name_p(Nm)) andalso
                    (string_find(Nm, "/", 0) >= 0)) of
                    true -> al_cons(Nm, Acc);
                    false -> Acc
                end
            )
    end.

%% Grants one module authorization slot per generated module-qualified name.
xa_tr_auth_counts(Names, Ac) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Ac;
        false -> xa_tr_auth_counts(al_cdr(Names), xa_mod_ac_inc(("fn:" ++ al_car(Names)), Ac))
    end.

%% Gives each generated module-qualified name the privacy of its template: a specialization or check copy of a
%% module-private generic stays private to that module.
xa_tr_auth_priv(Names, Pm) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Pm;
        false ->
            Nm = al_car(Names),
            Tm = xa_avl_get(al_sub(Nm, 0, xa_tr_last_xat(Nm, 0, 0)), Pm),
            xa_tr_auth_priv(
                al_cdr(Names),
                case (Tm =:= nil orelse Tm =:= []) of
                    true -> Pm;
                    false -> xa_avl_put(Nm, al_cdr(Tm), Pm)
                end
            )
    end.

%% Carries the owning module of every impl helper Pass A lowered into the module privacy map, under the
%% `__xat_own:<helper>` keys the enforcement pass reads. A key of that shape names no symbol a program can
%% reference, so it extends the map without changing what it says about any name.
xa_tr_own_privs(Owners, Pm) ->
    case (Owners =:= nil orelse Owners =:= []) of
        true -> Pm;
        false ->
            xa_tr_own_privs(
                al_cdr(Owners),
                xa_avl_put(("__xat_own:" ++ al_car(al_car(Owners))), al_cdr(al_car(Owners)), Pm)
            )
    end.

%% Rewrites the first module privacy record with the generated names authorized and every module impl helper's
%% owning module recorded.
xa_tr_auth_mod_loop(Forms, Names, Owners, Done, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case ((Done =:= nil orelse Done =:= []) andalso
                (is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= '__xa_mod_priv_meta') andalso
                al_pairp(al_cdr(F))) of
                true ->
                    xa_tr_auth_mod_loop(
                        al_cdr(Forms),
                        Names,
                        Owners,
                        true,
                        al_cons([
                            '__xa_mod_priv_meta',
                            xa_tr_auth_priv(Names, xa_tr_own_privs(Owners, al_nth(1, F))),
                            xa_tr_auth_counts(Names, xa_nth_safe(2, F))
                        ], Acc)
                    );
                false -> xa_tr_auth_mod_loop(al_cdr(Forms), Names, Owners, Done, al_cons(F, Acc))
            end
    end.

%% Module flattening authorizes every `mod/name` definition it emits, and the enforcement pass rejects any other
%% one as forged. A constrained generic declared inside a `(module ...)` is specialized under its qualified
%% name, so the generated names are authorized here, keeping each owned by its module for privacy; the impl
%% helpers of a module's `(impl ...)` keep that module's privacy through their recorded owner, and `extra`
%% carries the same record for the helpers a module's parameterized impl was monomorphized into.
xa_tr_auth_mod(Forms, Ctx, Extra) ->
    Names = xa_tr_gen_qual_names(Forms, nil),
    Owners = xa_append_fast(xa_tr_own_ks(xa_avl_keys_stk([Ctx], nil), Ctx, nil), Extra),
    case ((Names =:= nil orelse Names =:= []) andalso (Owners =:= nil orelse Owners =:= [])) of
        true -> Forms;
        false -> xa_tr_auth_mod_loop(Forms, Names, Owners, nil, nil)
    end.

%% The owning module of every specialization Pass B built from a module's parameterized impl, read back from
%% the `so:` keys of the worklist state. Such a helper is named only when its instance is queued, so its owner
%% is carried through the worklist rather than through the trait table.
xa_tr_spec_owner_ks(Ks, Seen, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Ks),
            xa_tr_spec_owner_ks(
                al_cdr(Ks),
                Seen,
                case ((al_len(K) > 3) andalso (al_sub(K, 0, 3) =:= "so:")) of
                    true -> al_cons(al_cons(al_sub(K, 3, al_len(K)), al_cdr(xa_avl_get(K, Seen))), Acc);
                    false -> Acc
                end
            )
    end.

%% The impl helpers a module's impl lowered to, each paired with the module that wrote it, read back from the
%% `io:` keys of the trait table.
xa_tr_own_ks(Ks, Ctx, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Ks),
            xa_tr_own_ks(
                al_cdr(Ks),
                Ctx,
                case ((al_len(K) > 3) andalso (al_sub(K, 0, 3) =:= "io:")) of
                    true -> al_cons(al_cons(al_sub(K, 3, al_len(K)), al_cdr(xa_avl_get(K, Ctx))), Acc);
                    false -> Acc
                end
            )
    end.

%% Pass B entry point: rejects trait methods that would capture an existing name, then direct dispatch, one
%% abstract check copy per template, and every reachable monomorphized instance, appended in order.
xa_tr_pass_b(Forms, Ctx0) ->
    Ctx = xa_tr_collect_sigs(Forms, xa_tr_collect_dmetas(Forms, Ctx0)),
    _Col = xa_tr_chk_collisions(xa_avl_keys_stk([Ctx], nil), Ctx),
    R = xa_tr_rw_top(Forms, Ctx, [nil, nil, 0], nil),
    D = xa_tr_drain(al_nth(1, R), Ctx, nil),
    Seen = al_nth(0, al_cdr(D)),
    xa_tr_auth_mod(
        xa_append_fast(al_nth(0, R), al_car(D)),
        Ctx,
        xa_tr_spec_owner_ks(xa_avl_keys_stk([Seen], nil), Seen, nil)
    ).

%% Seeds the macro table with a sibling module's `__xa_struct_meta` declaration for separate `.xao` compilation.
xa_mac_seed_struct_meta(F, Stbl) ->
    Nstr = al_nth(1, F),
    Nf = al_nth(2, F),
    Ftypes = case al_pairp(al_cdr(al_cdr(al_cdr(F)))) of
        true -> al_nth(3, F);
        false -> nil
    end,
    Ntparams = case (al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(F))))) andalso is_number(al_nth(4, F))) of
        true -> al_nth(4, F);
        false -> 0
    end,
    Tparams = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F))))))) of
        true -> al_nth(6, F);
        false -> nil
    end,
    Isf64raw = case (Ntparams =:= 0) of true -> xa_typ_all_f64_fields_p(Ftypes); false -> nil end,
    Isi64raw = case al_truthy(Isf64raw) of
        true -> nil;
        false -> case (Ntparams =:= 0) of true -> xa_typ_all_i64_fields_p(Ftypes); false -> nil end
    end,
    Rk = case al_truthy(Isf64raw) of
        true -> f64;
        false -> case al_truthy(Isi64raw) of
            true -> i64;
            false -> nil
        end
    end,
    St1 = xa_avl_put(("__typ_decl:" ++ Nstr), [nil, Ntparams, Tparams], Stbl),
    St2 = case (Rk =:= nil orelse Rk =:= []) of
        true -> St1;
        false -> xa_avl_put(("__struct_raw:" ++ Nstr), Rk, St1)
    end,
    xa_avl_put(Nstr, al_cons(al_sym(("__struct_" ++ Nstr)), Nf), St2).

%% Seeds the macro table with a sibling module's `__xa_data_meta` ADT tags and variants for separate `.xao` compilation,
%% failing closed when a different type already owns the same tag base (two units must never share a discriminant range).
xa_mac_seed_data_meta(F, Stbl) ->
    Tname = al_nth(1, F),
    Base = al_nth(2, F),
    Owner = xa_avl_get(("__data_base:" ++ al_str(Base)), Stbl),
    _Bchk = case ((Owner =:= nil orelse Owner =:= []) orelse (al_cdr(Owner) =:= Tname)) of
        true -> true;
        false -> error(("Data error: ADT tag base " ++ (al_str(Base) ++ (" is shared by " ++ (al_cdr(Owner) ++ (" and " ++ Tname))))))
    end,
    Vmeta = al_nth(3, F),
    Ntparams = case (al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(F))))) andalso is_number(al_nth(4, F))) of
        true -> al_nth(4, F);
        false -> 0
    end,
    Tparams = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F)))))) of
        true -> al_nth(5, F);
        false -> nil
    end,
    Rawvars = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F))))))) of
        true -> al_nth(6, F);
        false -> nil
    end,
    _Th1 = Stbl,
    _Th2 = xa_avl_put(("__data_base:" ++ al_str(Base)), Tname, _Th1),
    _Th3 = xa_avl_put(("__data_type:" ++ Tname), [Tname, Base, Vmeta, Ntparams, Tparams, Rawvars], _Th2),
    _Th4 = xa_avl_put(("__typ_decl:" ++ Tname), [true, Ntparams, Tparams], _Th3),
    xa_mac_data_put_vars(Vmeta, Tname, Base, Vmeta, _Th4).

%% Extracts the generic type-parameter list from either `__xa_struct_meta` or `__xa_data_meta`.
xa_mac_meta_tparams(F) ->
    case (al_car(F) =:= '__xa_struct_meta') of
        true -> case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F))))))) of
            true -> al_nth(6, F);
            false -> nil
        end;
        false -> case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F)))))) of
            true -> al_nth(5, F);
            false -> nil
        end
    end.

%% Checks whether a qualified name `mod/base` belongs to a sibling module in `seed-mods` that does NOT export `base`.
xa_mac_seed_is_priv_p(Nm, SeedMods) ->
    case (SeedMods =:= nil orelse SeedMods =:= []) of
        true -> nil;
        false ->
            Sl = xa_mod_last_slash(Nm, 0, -1),
            case (Sl =< 0) of
                true -> nil;
                false ->
                    Mhit = xa_avl_get(al_sub(Nm, 0, Sl), SeedMods),
                    case (Mhit =:= nil orelse Mhit =:= []) of
                        true -> nil;
                        false -> al_null(xa_sb_has_p(al_sub(Nm, (Sl + 1), al_len(Nm)), al_nth(0, al_cdr(Mhit))))
                    end
            end
    end.

%% Filters a sibling `__xa_data_meta` variant list to exclude module-private variants before registering `__data_var:` pattern heads.
xa_mac_seed_pub_vmeta(Vmeta, SeedMods, Acc) ->
    case (Vmeta =:= nil orelse Vmeta =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ent = al_car(Vmeta),
            Vname = string:lowercase(al_car(Ent)),
            xa_mac_seed_pub_vmeta(
                al_cdr(Vmeta),
                SeedMods,
                case al_truthy(xa_mac_seed_is_priv_p(Vname, SeedMods)) of
                    true -> Acc;
                    false -> al_cons(Ent, Acc)
                end
            )
    end.

%% Registers a sibling `__xa_data_meta` into `stbl` while omitting module-private variants from pattern matching,
%% failing closed when a different type already owns the same tag base.
xa_mac_seed_data_meta_vis(F, SeedMods, Stbl) ->
    Tname = string:lowercase(al_nth(1, F)),
    Base = al_nth(2, F),
    Owner = xa_avl_get(("__data_base:" ++ al_str(Base)), Stbl),
    _Bchk = case ((Owner =:= nil orelse Owner =:= []) orelse (al_cdr(Owner) =:= Tname)) of
        true -> true;
        false -> error(("Data error: ADT tag base " ++ (al_str(Base) ++ (" is shared by " ++ (al_cdr(Owner) ++ (" and " ++ Tname))))))
    end,
    Vmeta = al_nth(3, F),
    Ntparams = case (al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(F))))) andalso is_number(al_nth(4, F))) of
        true -> al_nth(4, F);
        false -> 0
    end,
    Tparams = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F)))))) of
        true -> al_nth(5, F);
        false -> nil
    end,
    Rawvars = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F))))))) of
        true -> al_nth(6, F);
        false -> nil
    end,
    PubVmeta = case (SeedMods =:= nil orelse SeedMods =:= []) of
        true -> Vmeta;
        false -> xa_mac_seed_pub_vmeta(Vmeta, SeedMods, nil)
    end,
    S0 = xa_avl_put(
        ("__data_base:" ++ al_str(Base)),
        Tname,
        xa_avl_put(
            ("__data_type:" ++ Tname),
            [Tname, Base, Vmeta, Ntparams, Tparams, Rawvars],
            xa_avl_put(("__typ_decl:" ++ Tname), [true, Ntparams, Tparams], Stbl)
        )
    ),
    xa_mac_data_put_vars(PubVmeta, Tname, Base, Vmeta, S0).

%% Tail-recursive worker for `xa-mac-seed-metas` respecting sibling module export privacy from `seed-mods`.
xa_mac_seed_metas_loop(Ms, SeedMods, Stbl, Alltp) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> xa_avl_put("__all_tparams", Alltp, Stbl);
        false ->
            F = al_car(Ms),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= '__xa_struct_meta')) of
                true -> Nm = string:lowercase(al_nth(1, F)),
                S1 = case al_truthy(xa_mac_seed_is_priv_p(Nm, SeedMods)) of
                    true ->
                        xa_avl_put(
                            ("__typ_decl:" ++ Nm),
                            [
                                true,
                                case (al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(F))))) andalso is_number(al_nth(4, F))) of
                                    true -> al_nth(4, F);
                                    false -> 0
                                end,
                                xa_mac_meta_tparams(F)
                            ],
                            Stbl
                        );
                    false -> xa_mac_seed_struct_meta(F, Stbl)
                end,
                xa_mac_seed_metas_loop(al_cdr(Ms), SeedMods, S1, xa_str_list_to_avl(xa_mac_meta_tparams(F), Alltp));
                false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= '__xa_data_meta')) of
                    true -> xa_mac_seed_metas_loop(
                        al_cdr(Ms),
                        SeedMods,
                        xa_mac_seed_data_meta_vis(F, SeedMods, Stbl),
                        xa_str_list_to_avl(xa_mac_meta_tparams(F), Alltp)
                    );
                    false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= '__xa_data_base')) of
                        true -> xa_mac_seed_metas_loop(
                            al_cdr(Ms),
                            SeedMods,
                            xa_avl_put(("__data_base_pin:" ++ string:lowercase(al_nth(1, F))), al_nth(2, F), Stbl),
                            Alltp
                        );
                        false -> xa_mac_seed_metas_loop(al_cdr(Ms), SeedMods, Stbl, Alltp)
                    end
                end
            end
    end.

%% Populates an initial macro table and `__all_tparams` set from cross-module interface metadata forms. A linker
%% `(__xa_data_base "name" base)` pin records the whole-program tag base the unit's own `data name` must take.
xa_mac_seed_metas(Ms, Stbl, Alltp) ->
    xa_mac_seed_metas_loop(Ms, xa_mod_ifm_mods(Ms, nil), Stbl, Alltp).

%% Runs macro expansion seeded with sibling-module `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta` interfaces for
%% incremental `.xao` builds.
xa_expand_macros_seeded(Forms0, Ifm) ->
    case (Ifm =:= nil orelse Ifm =:= []) of
        true -> xa_expand_macros(Forms0);
        false -> case (al_null(xa_mac_top_needs_p(Forms0)) andalso
            al_null(xa_ta_has_alias_p(Forms0, Ifm)) andalso
            al_null(xa_tr_needs_p(Forms0)) andalso
            al_null(xa_tr_ifm_needs_p(Ifm))) of
            true -> Forms0;
            false -> _Pre = xa_mod_chk_privs_pre(Forms0),
            Need = case xa_tr_needs_p(Forms0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_tr_ifm_needs_p(Ifm)
            end,
            Pa = case al_truthy(Need) of
                true -> xa_tr_pass_a(Forms0, xa_tr_seed_ctx(Ifm, nil));
                false -> nil
            end,
            Forms = xa_expand_type_aliases_if(
                case al_truthy(Need) of
                    true -> al_car(Pa);
                    false -> Forms0
                end,
                Ifm
            ),
            Seed = xa_mac_seed_metas(Ifm, nil, nil),
            Alltp = begin
                H = xa_avl_get("__all_tparams", Seed),
                case (H =:= nil orelse H =:= []) of
                    true -> nil;
                    false -> al_cdr(H)
                end
            end,
            St1 = xa_mac_collect_hdrs(Forms, Seed, Alltp),
            Stbl = xa_mac_collect_bodies(Forms, St1),
            Res0 = xa_mac_expand_top_loop(Forms, Stbl, al_cons(1, xa_mac_used_names(Forms, nil)), nil),
            xa_mod_enforce_privs_opts(
                case al_truthy(Need) of
                    true -> xa_tr_pass_b(Res0, al_cdr(Pa));
                    false -> Res0
                end,
                nil
            )
        end
    end.

%% Reserved stdlib names: a program may define xa-std-* only when it carries the
%% complete genuine stdlib itself (the compiler compiling its own sources).
%% Predicate testing whether a symbol name starts with the reserved `xa-std-` embedded-stdlib prefix.
xa_prep_std_name_p(S) ->
    Low = string:lowercase(S),
    ((al_len(Low) >= 7) andalso (al_sub(Low, 0, 7) =:= "xa-std-")).

%% Private embedded-stdlib entry points that library code (`lib/result.aln`) calls directly so a user override of the
%% public name (`pvec-len`, `pvec-ref`, `try-parse-lisp`) cannot hijack it; any reference embeds the stdlib.
xa_std_twin_name_p(Nm) ->
    ((Nm =:= "xa-pvec-ok-p") orelse
        (Nm =:= "xa-pvec-len") orelse
        (Nm =:= "xa-pvec-ref") orelse
        (Nm =:= "xa-std-parse-lisp-try")).

%% Collects (as an AVL set) the lowercase names the embedded stdlib defines that are neither public API (users may
%% override `pvec-len`, `get-or`, ...) nor `xa-std-*` (guarded by the complete-stdlib rule): every private `xa-pvec-*`.
xa_prep_std_private_names(Std, Acc) ->
    case (Std =:= nil orelse Std =:= []) of
        true -> Acc;
        false ->
            F = al_car(Std),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                al_pairp(al_cdr(F)) andalso
                is_atom(al_nth(1, F)) andalso
                al_truthy(xa_prep_def_head_p(string:lowercase(al_str(al_car(F)))))) of
                true ->
                    Nm = string:lowercase(al_str(al_nth(1, F))),
                    xa_prep_std_private_names(
                        al_cdr(Std),
                        case (al_truthy(xa_pub_std_name_p(Nm)) orelse al_truthy(xa_prep_std_name_p(Nm))) of
                            true -> Acc;
                            false -> xa_avl_put(Nm, true, Acc)
                        end
                    );
                false -> xa_prep_std_private_names(al_cdr(Std), Acc)
            end
    end.

%% Returns the first user top-level definition whose name is a private embedded-stdlib helper (which would replace
%% it for every stdlib caller, e.g. `xa-pvec-empty-node` hijacking `pvec-empty`), or nil.
xa_prep_first_private_def(Forms, Priv) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            F0 = al_car(Forms),
            F = case ((is_list(F0) andalso F0 =/= []) andalso
                (al_car(F0) =:= '__xa_mod_top') andalso
                al_pairp(al_cdr(al_cdr(F0)))) of
                true -> al_nth(2, F0);
                false -> F0
            end,
            Nm = case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
                true -> xa_def_hdr_name(al_nth(1, F));
                false -> nil
            end,
            case ((not (Nm =:= nil orelse Nm =:= [])) andalso
                al_truthy(xa_prep_def_head_p(string:lowercase(al_str(al_car(F))))) andalso
                (not al_null(xa_sb_has_p(string:lowercase(al_str(Nm)), Priv)))) of
                true -> al_str(Nm);
                false -> xa_prep_first_private_def(al_cdr(Forms), Priv)
            end
    end.

%% Recognizes top-level value/function definition heads (`defun`, `defun-local`, `def`, `def-`, `defvar`).
xa_prep_def_head_p(Hn) ->
    ((Hn =:= "defun") orelse
        (Hn =:= "defun-local") orelse
        (Hn =:= "def") orelse
        (Hn =:= "def-") orelse
        (Hn =:= "defvar")).

%% Collects all `xa-std-*` definitions written by user code into an AVL set for complete-stdlib verification.
xa_prep_user_std_defs(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F0 = al_car(Forms),
            F = case ((is_list(F0) andalso F0 =/= []) andalso
                (al_car(F0) =:= '__xa_mod_top') andalso
                al_pairp(al_cdr(al_cdr(F0)))) of
                true -> al_nth(2, F0);
                false -> F0
            end,
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    case (al_truthy(xa_prep_def_head_p(string:lowercase(al_str(al_car(F))))) andalso
                        al_pairp(al_cdr(F)) andalso
                        (not al_null(xa_def_hdr_name(al_nth(1, F)))) andalso
                        al_truthy(xa_prep_std_name_p(al_str(xa_def_hdr_name(al_nth(1, F)))))) of
                        true ->
                            xa_prep_user_std_defs(
                                al_cdr(Forms),
                                xa_avl_put(string:lowercase(al_str(xa_def_hdr_name(al_nth(1, F)))), true, Acc)
                            );
                        false -> xa_prep_user_std_defs(al_cdr(Forms), Acc)
                    end;
                false -> xa_prep_user_std_defs(al_cdr(Forms), Acc)
            end
    end.

%% Returns the first embedded-stdlib `xa-std-*` function missing from user code, or nil if the full stdlib is present.
xa_prep_std_missing(Std, Defs) ->
    case (Std =:= nil orelse Std =:= []) of
        true -> nil;
        false ->
            F = al_car(Std),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_nth(1, F)) andalso
                al_truthy(xa_prep_std_name_p(al_str(al_nth(1, F))))) of
                true ->
                    case al_null(xa_sb_has_p(string:lowercase(al_str(al_nth(1, F))), Defs)) of
                        true -> al_str(al_nth(1, F));
                        false -> xa_prep_std_missing(al_cdr(Std), Defs)
                    end;
                false -> xa_prep_std_missing(al_cdr(Std), Defs)
            end
    end.

%% Finds the first user-defined `xa-std-*` symbol name to report in reserved-name diagnostics.
xa_prep_first_std_def(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> "xa-std-";
        false ->
            F0 = al_car(Forms),
            F = case ((is_list(F0) andalso F0 =/= []) andalso
                (al_car(F0) =:= '__xa_mod_top') andalso
                al_pairp(al_cdr(al_cdr(F0)))) of
                true -> al_nth(2, F0);
                false -> F0
            end,
            Nm = case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
                true -> xa_def_hdr_name(al_nth(1, F));
                false -> nil
            end,
            case ((not (Nm =:= nil orelse Nm =:= [])) andalso
                al_truthy(xa_prep_def_head_p(string:lowercase(al_str(al_car(F))))) andalso
                al_truthy(xa_prep_std_name_p(al_str(Nm)))) of
                true -> al_str(Nm);
                false -> xa_prep_first_std_def(al_cdr(Forms))
            end
    end.

%% User programs may redefine builtin names (reverse, get, str, ...), including via generic headers
%% `(def (name tv...) ...)`. The embedded stdlib is compiled in the same namespace, so its calls to such
%% builtins are respelled __xa_b_<name> (always the real builtin) before it is parsed.
%% Collects builtin names redefined by user code so embedded-stdlib calls to them can be respelled `__xa_b_<name>`.
xa_prep_shadow_names(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F0 = al_car(Forms),
            F = case ((is_list(F0) andalso F0 =/= []) andalso
                (al_car(F0) =:= '__xa_mod_top') andalso
                al_pairp(al_cdr(al_cdr(F0)))) of
                true -> al_nth(2, F0);
                false -> F0
            end,
            Nm = case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
                true -> xa_def_hdr_name(al_nth(1, F));
                false -> nil
            end,
            case ((not (Nm =:= nil orelse Nm =:= [])) andalso
                al_truthy(xa_prep_def_head_p(string:lowercase(al_str(al_car(F))))) andalso
                al_null(al_null(xa_builtin_info(string:lowercase(al_str(Nm)))))) of
                true -> xa_prep_shadow_names(al_cdr(Forms), al_cons(string:lowercase(al_str(Nm)), Acc));
                false -> xa_prep_shadow_names(al_cdr(Forms), Acc)
            end
    end.

%% Tests whether the byte following a candidate builtin name in stdlib source text is a Lisp token delimiter.
xa_prep_delim_p(Txt, E) ->
    case (E >= al_len(Txt)) of
        true -> true;
        false ->
            C = al_at(Txt, E),
            ((C =:= 32) orelse (C =:= 10) orelse (C =:= 41) orelse (C =:= 9))
    end.

%% Rewrites all call-position occurrences of `(<builtin>` in embedded-stdlib source text to `(__xa_b_<builtin>`.
xa_prep_rename_loop(Txt, Pat, Pos, Acc) ->
    P = string_find(Txt, Pat, Pos),
    case (P < 0) of
        true -> xa_join_rev(al_cons(al_sub(Txt, Pos, al_len(Txt)), Acc));
        false ->
            E = (P + al_len(Pat)),
            case al_truthy(xa_prep_delim_p(Txt, E)) of
                true ->
                    xa_prep_rename_loop(
                        Txt,
                        Pat,
                        E,
                        [("(__xa_b_" ++ al_sub(Pat, 1, al_len(Pat))) | al_cons(al_sub(Txt, Pos, P), Acc)]
                    );
                false -> xa_prep_rename_loop(Txt, Pat, E, al_cons(al_sub(Txt, Pos, E), Acc))
            end
    end.

%% Applies `__xa_b_` call-site renaming across embedded-stdlib source text for every user-shadowed builtin.
xa_prep_rename_all(Txt, Names) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Txt;
        false -> xa_prep_rename_all(xa_prep_rename_loop(Txt, ("(" ++ al_car(Names)), 0, nil), al_cdr(Names))
    end.

%% Embedded-stdlib call sites (and value refs like (apply vec ...)) that a user definition would otherwise
%% hijack are spelled __xa_b_<builtin>; they always resolve to the real builtin, never a user def.
xa_bi_alias_p(Hname) ->
    ((al_len(Hname) > 7) andalso
        (al_at(Hname, 0) =:= 95) andalso
        (al_at(Hname, 1) =:= 95) andalso
        (al_sub(Hname, 0, 7) =:= "__xa_b_")).

%% Strips the internal `__xa_b_` builtin-alias prefix when present to recover the canonical builtin name.
xa_bi_name(Hname) ->
    case al_truthy(xa_bi_alias_p(Hname)) of
        true -> al_sub(Hname, 7, al_len(Hname));
        false -> Hname
    end.

%% True when `nm` is bound by a top-level `(extern-c ...)` of this module (` ?extern_c:<name>` in the struct table
%% `st`). Lowering resolves such a name before any builtin of the same name (xa-air-l-plan-call-opts), as a call and
%% as a value, so every effect, capability and purity check must read it as a foreign function (`!ffi`), never as the
%% builtin it shadows. A `__xa_b_` alias is never an `extern-c` name, so it keeps the builtin, exactly as in lowering.
xa_extern_c_p(Nm, St) ->
    case (not (St =:= nil orelse St =:= [])) of
        true ->
            case al_truthy(xa_sb_has_p(" ?has_extern_c", St)) of
                true ->
                    xa_sb_has_p((" ?extern_c:" ++ Nm), St);
                false -> nil
            end;
        false -> nil
    end.

%% Literal substring replacement loop used to rewrite `(apply vec ` to `(apply __xa_b_vec ` in embedded stdlib text.
xa_prep_rename_sub_loop(Txt, Pat, Rep, Pos, Acc) ->
    P = string_find(Txt, Pat, Pos),
    case (P < 0) of
        true -> xa_join_rev(al_cons(al_sub(Txt, Pos, al_len(Txt)), Acc));
        false ->
            E = (P + al_len(Pat)),
            xa_prep_rename_sub_loop(Txt, Pat, Rep, E, [Rep | al_cons(al_sub(Txt, Pos, P), Acc)])
    end.

%% Returns parsed embedded-stdlib forms, reparsing with `__xa_b_` aliases only when user code shadows a builtin.
xa_prep_std_forms(Expanded) ->
    Names = xa_prep_shadow_names(Expanded, nil),
    Std0 = case (Names =:= nil orelse Names =:= []) of
        true -> xa_std_embedded_forms();
        false ->
            Txt0 = xa_std_embedded_text(),
            Txt1 = case al_truthy(xa_str_in_list_p("vec", Names)) of
                true -> xa_prep_rename_sub_loop(Txt0, "(apply vec ", "(apply __xa_b_vec ", 0, nil);
                false -> Txt0
            end,
            xa_std_parse_lisp(xa_prep_rename_all(Txt1, Names))
    end,
    al_cons(['__xa_std_begin'], xa_append_fast(Std0, [['__xa_std_end']])).

%% Cheap pre-filter for `xa-prep-check-reserved-std`: does any expanded top-level def name start with `xa-`?
xa_prep_has_xa_def_p(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            F0 = al_car(Forms),
            F = case ((is_list(F0) andalso F0 =/= []) andalso
                (al_car(F0) =:= '__xa_mod_top') andalso
                al_pairp(al_cdr(al_cdr(F0)))) of
                true -> al_nth(2, F0);
                false -> F0
            end,
            Nm = case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                al_pairp(al_cdr(F)) andalso
                al_truthy(xa_prep_def_head_p(string:lowercase(al_str(al_car(F)))))) of
                true -> xa_def_hdr_name(al_nth(1, F));
                false -> nil
            end,
            Ns = case (Nm =:= nil orelse Nm =:= []) of
                true -> "";
                false -> string:lowercase(al_str(Nm))
            end,
            case ((al_len(Ns) >= 3) andalso (al_sub(Ns, 0, 3) =:= "xa-") andalso (not (Ns =:= "xa-cli-main"))) of
                true -> true;
                false -> xa_prep_has_xa_def_p(al_cdr(Forms))
            end
    end.

%% Enforces the same private-stdlib and partial-`xa-std-*` reservation as `xa-prep-embed-std` even when
%% `embed` is nil (e.g. `air-m4b` / JIT fast paths that skip stdlib prepending).
xa_prep_check_reserved_std(Expanded) ->
    case al_null(xa_prep_has_xa_def_p(Expanded)) of
        true -> Expanded;
        false ->
            Defs = xa_prep_user_std_defs(Expanded, nil),
            Std = xa_std_embedded_forms(),
            case (Defs =:= nil orelse Defs =:= []) of
                true ->
                    Pdef = xa_prep_first_private_def(Expanded, xa_prep_std_private_names(Std, nil)),
                    case (Pdef =:= nil orelse Pdef =:= []) of
                        true -> Expanded;
                        false -> error(("Reserved internal name: " ++ (Pdef ++ " (private embedded stdlib helpers such as xa-pvec-* cannot be redefined)")))
                    end;
                false ->
                    Miss = xa_prep_std_missing(Std, Defs),
                    case (Miss =:= nil orelse Miss =:= []) of
                        true -> Expanded;
                        false -> error(("Reserved internal name: " ++ (xa_prep_first_std_def(Expanded) ++ (" (xa-std-* names belong to the embedded stdlib; a program may only define them when it defines the complete stdlib, missing " ++ (Miss ++ ")")))))
                    end
            end
    end.

%% Prepends the embedded stdlib to expanded user forms (rejecting user redefinitions of its private helpers), or
%% validates a complete self-hosted stdlib when user defines `xa-std-*`.
xa_prep_embed_std(Expanded) ->
    Defs = xa_prep_user_std_defs(Expanded, nil),
    Std = xa_prep_std_forms(Expanded),
    case (Defs =:= nil orelse Defs =:= []) of
        true ->
            Pdef = xa_prep_first_private_def(Expanded, xa_prep_std_private_names(Std, nil)),
            case (Pdef =:= nil orelse Pdef =:= []) of
                true -> xa_append_fast(Std, Expanded);
                false -> error(("Reserved internal name: " ++ (Pdef ++ " (private embedded stdlib helpers such as xa-pvec-* cannot be redefined)")))
            end;
        false ->
            Miss = xa_prep_std_missing(Std, Defs),
            case (Miss =:= nil orelse Miss =:= []) of
                true -> Expanded;
                false -> error(("Reserved internal name: " ++ (xa_prep_first_std_def(Expanded) ++ (" (xa-std-* names belong to the embedded stdlib; a program may only define them when it defines the complete stdlib, missing " ++ (Miss ++ ")")))))
            end
    end.

%% Code handed to the compiler as DATA (xa-jit-sandbox / --eval-fast / daemon compile / --jit-aln forms parsed with the
%% stdlib parse-lisp) carries `#(...)` literals as real vector objects, whereas the file reader produces
%% (__xa_vec_lit ...) forms. Normalise them so a vector literal means the same thing on every path (quoted or not).
%% The same pass gives f64 literals (the readers return boxed f64 atoms for 1.5, -0.0, 1e5, ...) their meaning:
%% an f64 atom in code position becomes (quote <f64>) -- a boxed constant built once at init and typed "f64" -- an
%% f64 atom inside quoted data stays as is, and an f64 case key is a compile error (case keys compare with eq/equal
%% semantics that do not exist for floats; use if with f64= instead).
%% Visit kinds: 1 = code, 4 = quoted data, 5 = case clause, 6 = case key; frame kinds 2 / 3 rebuild a list / vec literal.
xa_nvl_has_vec_list(Xs, Rem) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> Hd = al_car(Xs),
        Tl = al_cdr(Xs),
        case ((is_tuple(Hd) andalso element(1, Hd) =:= al_vec) orelse is_float(Hd)) of
            true -> true;
            false -> case (is_list(Hd) andalso Hd =/= []) of
                true -> xa_nvl_has_vec_list(Tl, al_cons(Hd, Rem));
                false -> xa_nvl_has_vec_list(Tl, Rem)
            end
        end;
        false -> case ((is_tuple(Xs) andalso element(1, Xs) =:= al_vec) orelse is_float(Xs)) of
            true -> true;
            false -> xa_nvl_has_vec(Rem)
        end
    end.

%% Fast-path scan detecting whether an AST contains any raw vector or f64 literal atoms needing normalization.
xa_nvl_has_vec(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case (not (is_list(Stk) andalso Stk =/= [])) of
            true -> ((is_tuple(Stk) andalso element(1, Stk) =:= al_vec) orelse is_float(Stk));
            false -> X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_list(X) andalso X =/= []) of
                true -> xa_nvl_has_vec_list(X, Rem);
                false -> case ((is_tuple(X) andalso element(1, X) =:= al_vec) orelse is_float(X)) of
                    true -> true;
                    false -> xa_nvl_has_vec(Rem)
                end
            end
        end
    end.

%% Pushes raw vector literal elements onto the normalization worklist in index order.
xa_nvl_push_vec_elems(V, I, Mode, Acc) ->
    case (I < 0) of
        true -> Acc;
        false -> xa_nvl_push_vec_elems(V, (I - 1), Mode, al_cons(al_cons(Mode, al_at(V, I)), Acc))
    end.

%% Collects proper list spine elements in reverse order for `xa-nvl-pk3` worklist pushing.
xa_nvl_rev_kids(X, Acc) ->
    case (is_list(X) andalso X =/= []) of
        true -> xa_nvl_rev_kids(al_cdr(X), al_cons(al_car(X), Acc));
        false -> Acc
    end.

%% push the kids of list x (first kid ends on top); kid 0 gets visit kind ma, kid 1 mb, the rest mc
xa_nvl_pk3(Rev, I, Ma, Mb, Mc, Stk) ->
    case (Rev =:= nil orelse Rev =:= []) of
        true -> Stk;
        false ->
            M = case (I =:= 0) of
                true -> Ma;
                false -> case (I =:= 1) of
                    true -> Mb;
                    false -> Mc
                end
            end,
            xa_nvl_pk3(al_cdr(Rev), (I - 1), Ma, Mb, Mc, al_cons(al_cons(M, al_car(Rev)), Stk))
    end.

%% Counts the proper prefix length of a possibly dotted list during literal normalization.
xa_nvl_list_len(X, N) ->
    case (is_list(X) andalso X =/= []) of
        true -> xa_nvl_list_len(al_cdr(X), (N + 1));
        false -> N
    end.

%% Returns the terminal cdr (nil or dotted atom) of a list during literal normalization.
xa_nvl_list_tail(X) ->
    case (is_list(X) andalso X =/= []) of
        true -> xa_nvl_list_tail(al_cdr(X));
        false -> X
    end.

%% Pops `n` normalized values off the value stack and conses them onto `acc` to rebuild a list or vector literal.
xa_nvl_pop_n(N, Vals, Acc) ->
    case (N =:= 0) of
        true -> al_cons(Acc, Vals);
        false -> xa_nvl_pop_n((N - 1), al_cdr(Vals), al_cons(al_car(Vals), Acc))
    end.

%% True when rebuilt spine `a` has every element and its terminal tail `eq` to `b` (for O(n) copy-on-write).
xa_nvl_same_p(A, B) ->
    case (A =:= B) of
        true -> true;
        false -> case ((is_list(A) andalso A =/= []) andalso
            (is_list(B) andalso B =/= []) andalso
            (al_car(A) =:= al_car(B))) of
            true -> xa_nvl_same_p(al_cdr(A), al_cdr(B));
            false -> nil
        end
    end.

%% Normalizes an f64 atom: stays bare inside quotes and quasiquote templates, errors as a `case` key,
%% and wraps in `(quote <f64>)` in code.
xa_nvl_f64_atom(Kind, X) ->
    case ((Kind =:= 4) orelse (Kind >= 10)) of
        true -> X;
        false -> case (Kind =:= 6) of
            true -> error("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)");
            false -> [quote, X]
        end
    end.

%% Chooses element visit mode for a raw vector literal (`6` inside `case` keys, same depth inside quasiquote, `4` otherwise).
xa_nvl_vec_mode(Kind) ->
    case (Kind =:= 6) of
        true -> Kind;
        false -> case (Kind >= 10) of
            true -> Kind;
            false -> 4
        end
    end.

%% visit modes of (kid0 kid1 kid2+) for a list visited with `kind` whose head symbol is hn
xa_nvl_modes(Kind, Hn) ->
    case (Kind =:= 4) of
        true -> [4, 4, 4];
        false -> case (Kind =:= 6) of
            true -> [6, 6, 6];
            false -> case (Kind =:= 5) of
                true -> [6, 1, 1];
                false -> case (Hn =:= "quote") of
                    true -> [1, 4, 4];
                    false -> case (Hn =:= "quasiquote") of
                        true -> [1, 10, 10];
                        false -> case (Hn =:= "case") of
                            true -> [1, 1, 5];
                            false -> case (Hn =:= "__xa_vec_lit") of
                                true -> [4, 4, 4];
                                false -> [1, 1, 1]
                            end
                        end
                    end
                end
            end
        end
    end.

%% Schedules child normalization for a cons pair inside a quasiquote template (kind >= 10), keeping
%% `__xa_vec_lit` elements at `kind`, stepping depth on 1-arg `unquote`/`unquote-splicing`/`quasiquote`,
%% and walking ordinary pairs cons-by-cons so dotted tails and tail unquotes normalize accurately.
xa_nvl_visit_qq_pair(Kind, X, Stk, Vals) ->
    Hd = al_car(X),
    Tl = al_cdr(X),
    Hn = case is_atom(Hd) of
        true -> string:lowercase(al_str(Hd));
        false -> ""
    end,
    case (Hn =:= "__xa_vec_lit") of
        true -> N = xa_nvl_list_len(X, 0),
        Dtl = xa_nvl_list_tail(X),
        Stk1 = case (not (Dtl =:= nil orelse Dtl =:= [])) of
            true -> [al_cons(Kind, Dtl) | al_cons([7 | al_cons(N, X)], Stk)];
            false -> al_cons([2 | [N, nil, X]], Stk)
        end,
        xa_nvl_loop(xa_nvl_pk3(xa_nvl_rev_kids(X, nil), (N - 1), Kind, Kind, Kind, Stk1), Vals);
        false -> case (((Hn =:= "unquote") orelse (Hn =:= "unquote-splicing")) andalso
            (is_list(Tl) andalso Tl =/= []) andalso
            al_null(al_cdr(Tl))) of
            true -> Nk = case (Kind =:= 10) of
                true -> 1;
                false -> (Kind - 1)
            end,
            xa_nvl_loop([al_cons(1, Hd) | [al_cons(Nk, al_car(Tl)) | al_cons([2 | [2, nil, X]], Stk)]], Vals);
            false -> case ((Hn =:= "quasiquote") andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                true -> xa_nvl_loop(
                    [al_cons(1, Hd) | [al_cons((Kind + 1), al_car(Tl)) | al_cons([2 | [2, nil, X]], Stk)]],
                    Vals
                );
                false -> xa_nvl_loop([al_cons(Kind, Hd) | [al_cons(Kind, Tl) | al_cons(al_cons(8, X), Stk)]], Vals)
            end
        end
    end.

%% Schedules child normalization for a cons list according to `xa-nvl-modes` and handles improper dotted tails.
xa_nvl_visit_pair(Kind, X, Stk, Vals) ->
    case (Kind >= 10) of
        true -> xa_nvl_visit_qq_pair(Kind, X, Stk, Vals);
        false ->
            N = xa_nvl_list_len(X, 0),
            Tl = xa_nvl_list_tail(X),
            Hn = case is_atom(al_car(X)) of
                true -> string:lowercase(al_str(al_car(X)));
                false -> ""
            end,
            Md = xa_nvl_modes(Kind, Hn),
            Stk1 = case ((not (Tl =:= nil orelse Tl =:= [])) andalso
                ((Kind =:= 4) orelse ((Kind =:= 6) andalso is_float(Tl)))) of
                true -> [al_cons(al_nth(2, Md), Tl) | al_cons([7 | al_cons(N, X)], Stk)];
                false -> al_cons([2 | [N, Tl, X]], Stk)
            end,
            xa_nvl_loop(
                xa_nvl_pk3(xa_nvl_rev_kids(X, nil), (N - 1), al_car(Md), al_nth(1, Md), al_nth(2, Md), Stk1),
                Vals
            )
    end.

%% Dispatches literal normalization on pairs, raw vectors (to `__xa_vec_lit`), f64 atoms, and pass-through atoms.
xa_nvl_visit(Kind, X, Stk, Vals) ->
    case (is_list(X) andalso X =/= []) of
        true -> xa_nvl_visit_pair(Kind, X, Stk, Vals);
        false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
            true -> N = al_len(X),
            xa_nvl_loop(
                xa_nvl_push_vec_elems(X, (N - 1), xa_nvl_vec_mode(Kind), al_cons(al_cons(3, N), Stk)),
                Vals
            );
            false -> case is_float(X) of
                true -> xa_nvl_loop(Stk, al_cons(xa_nvl_f64_atom(Kind, X), Vals));
                false -> xa_nvl_loop(Stk, al_cons(X, Vals))
            end
        end
    end.

%% Explicit-stack driver normalizing raw `#(...)` vectors and f64 literals identically across file and
%% data-reader paths, reusing unchanged pairs by identity (`eq`) so shared datums never split.
xa_nvl_loop(Stk, Vals) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_car(Vals);
        false ->
            Fr = al_car(Stk),
            Kind = al_car(Fr),
            X = al_cdr(Fr),
            case (Kind =:= 2) of
                true -> Pr = xa_nvl_pop_n(al_car(X), Vals, al_nth(1, X)),
                xa_nvl_loop(
                    al_cdr(Stk),
                    al_cons(case al_truthy(xa_nvl_same_p(al_car(Pr), al_nth(2, X))) of
                        true -> al_nth(2, X);
                        false -> al_car(Pr)
                    end, al_cdr(Pr))
                );
                false -> case (Kind =:= 3) of
                    true -> Pr_1 = xa_nvl_pop_n(X, Vals, nil),
                    xa_nvl_loop(al_cdr(Stk), al_cons(al_cons('__xa_vec_lit', al_car(Pr_1)), al_cdr(Pr_1)));
                    false -> case (Kind =:= 7) of
                        true -> Pr_2 = xa_nvl_pop_n(al_car(X), al_cdr(Vals), al_car(Vals)),
                        xa_nvl_loop(
                            al_cdr(Stk),
                            al_cons(case al_truthy(xa_nvl_same_p(al_car(Pr_2), al_cdr(X))) of
                                true -> al_cdr(X);
                                false -> al_car(Pr_2)
                            end, al_cdr(Pr_2))
                        );
                        false -> case (Kind =:= 8) of
                            true -> A = al_car(al_cdr(Vals)),
                            D = al_car(Vals),
                            xa_nvl_loop(
                                al_cdr(Stk),
                                al_cons(case ((A =:= al_car(X)) andalso (D =:= al_cdr(X))) of
                                    true -> X;
                                    false -> al_cons(A, D)
                                end, al_cdr(al_cdr(Vals)))
                            );
                            false -> xa_nvl_visit(Kind, X, al_cdr(Stk), Vals)
                        end
                    end
                end
            end
    end.

%% Entry point normalizing raw vector and f64 literals per top-level form only when `xa-nvl-has-vec` detects them.
xa_norm_vec_lits(Forms) ->
    case al_truthy(xa_nvl_has_vec([Forms])) of
        true -> xa_nvl_forms(Forms);
        false -> Forms
    end.

%% Public embedded-stdlib functions (the only stdlib names user code may call; everything else in the stdlib is
%% xa-std-* internals). --jit-aln / xa-jit-call compile only embeds the stdlib when the program mentions one of them,
%% so an in-process JIT call stays a sub-millisecond operation.
xa_pub_std_name_p(Nm) ->
    ((Nm =:= "pvec-empty") orelse
        (Nm =:= "pvecp") orelse
        (Nm =:= "pvec-len") orelse
        (Nm =:= "pvec-ref") orelse
        (Nm =:= "pvec-set") orelse
        (Nm =:= "pvec-push") orelse
        (Nm =:= "map-get-or") orelse
        (Nm =:= "get-or") orelse
        (Nm =:= "vec-get-or") orelse
        (Nm =:= "pvec-get-or") orelse
        (Nm =:= "list-head-or") orelse
        (Nm =:= "try-parse-lisp")).

%% Fast scan testing whether JIT user forms reference public stdlib (`pvec-*`), its private library entry points
%% (`xa-std-twin-name-p`), or `unquote-splicing`, avoiding unneeded stdlib embedding. Raw `#(...)` vectors in
%% data-built forms (`xa-jit-call` input, not yet normalized) are searched too, since a quasiquoted vector
%% template evaluates its `,`/`,@` elements.
xa_forms_use_std_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            case (is_list(X) andalso X =/= []) of
                true -> xa_forms_use_std_p([al_car(X) | al_cons(al_cdr(X), al_cdr(Stk))]);
                false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                    true -> xa_forms_use_std_p(al_cons(xa_qq_vec_to_list(X, (al_len(X) - 1), nil), al_cdr(Stk)));
                    false -> case (is_atom(X) andalso al_truthy(xa_pub_std_name_p(string:lowercase(al_str(X))))) of
                        true -> true;
                        false -> case (is_atom(X) andalso al_truthy(xa_std_twin_name_p(string:lowercase(al_str(X))))) of
                            true -> true;
                            false -> case (is_atom(X) andalso (string:lowercase(al_str(X)) =:= "unquote-splicing")) of
                                true -> true;
                                false -> xa_forms_use_std_p(al_cdr(Stk))
                            end
                        end
                    end
                end
            end
    end.

%% Fused single-pass frontend scan flags: 1=has_vec/f64, 2=has_mod, 4=needs_mac, 8=has_uniq.
%% Sets a feature bit in the fused frontend scan bitmask when `condp` holds.
xa_fe_flag_set(Flags, Bit, Condp) ->
    case (al_truthy(Condp) andalso ((Flags band Bit) =:= 0)) of
        true -> (Flags bor Bit);
        false -> Flags
    end.

%% Checks `case` datum key lists for raw vector/f64 literals to set frontend bit 1.
xa_fe_case_keys_has_vec(Cls, Flags) ->
    case (not ((Flags band 1) =:= 0)) of
        true -> Flags;
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> Flags;
            false -> Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_nvl_has_vec([al_car(Cl)]))) of
                true -> (Flags bor 1);
                false -> xa_fe_case_keys_has_vec(al_cdr(Cls), Flags)
            end
        end
    end.

%% Checks `match`/`recv-match` patterns for raw vector/f64 literals to set frontend bit 1.
xa_fe_match_pats_has_vec(Cls, Flags) ->
    case (not ((Flags band 1) =:= 0)) of
        true -> Flags;
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> Flags;
            false -> Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_nvl_has_vec([al_car(Cl)]))) of
                true -> (Flags bor 1);
                false -> xa_fe_match_pats_has_vec(al_cdr(Cls), Flags)
            end
        end
    end.

%% Validates `let`/`let*` binding names and type annotations against forbidden internal ops while pushing
%% binding RHS expressions onto the frontend scan stack.
xa_chk_let_bnds_raw(Bnds, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Acc;
        false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
            true -> al_cons(Bnds, Acc);
            false -> B = al_car(Bnds),
            case (is_list(B) andalso B =/= []) of
                true ->
                    V = al_car(B),
                    _Ok = case is_atom(V) of
                        true -> case al_truthy(xa_chk_bad_bind_p(al_str(V), true)) of
                            true -> error(("Forbidden internal compiler op in user code: " ++ al_str(V)));
                            false -> true
                        end;
                        false -> case (is_list(V) andalso V =/= []) of
                            true -> Vn = al_car(V),
                            case is_atom(Vn) of
                                true ->
                                    _Vok = case al_truthy(xa_chk_bad_bind_p(al_str(Vn), true)) of
                                        true -> error(("Forbidden internal compiler op in user code: " ++ al_str(Vn)));
                                        false -> true
                                    end,
                                    xa_chk_decl_loop(xa_chk_push_list(al_cdr(V), nil));
                                false -> xa_chk_decl_loop([V])
                            end;
                            false -> true
                        end
                    end,
                    xa_chk_let_bnds_raw(al_cdr(Bnds), xa_chk_push_list(al_cdr(B), Acc));
                false ->
                    _Ok_1 = case (is_atom(B) andalso al_truthy(xa_chk_bad_bind_p(al_str(B), true))) of
                        true -> error(("Forbidden internal compiler op in user code: " ++ al_str(B)));
                        false -> true
                    end,
                    xa_chk_let_bnds_raw(al_cdr(Bnds), Acc)
            end
        end
    end.

%% Flattens `cond` clause test and body expressions onto the frontend scan stack so `xa-fe-scan-expr` validates every subform.
xa_chk_cond_cls_raw(Cls, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> al_cons(Cls, Acc);
            false -> Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_chk_cond_cls_raw(al_cdr(Cls), xa_chk_push_list(Cl, Acc));
                false -> xa_chk_cond_cls_raw(al_cdr(Cls), al_cons(Cl, Acc))
            end
        end
    end.

%% Pushes `case` clause body expressions (skipping literal key datums) onto the frontend scan stack for `xa-fe-scan-expr`.
xa_chk_case_cls_raw(Cls, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> al_cons(Cls, Acc);
            false -> Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_chk_case_cls_raw(al_cdr(Cls), xa_chk_push_list(al_cdr(Cl), Acc));
                false -> xa_chk_case_cls_raw(al_cdr(Cls), al_cons(Cl, Acc))
            end
        end
    end.

%% Explicit-stack expression validator and feature-flag scanner for non-top-level forms; checks special-form
%% shapes/forbidden symbols and tracks literal-normalization (bit 1) and macro-expansion (bit 4) flags.
xa_fe_scan_expr(Stk, Flags) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Flags;
        false ->
            Expr = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(Expr) of
                true -> Sn = al_str(Expr),
                case al_truthy(xa_chk_bad_val_sym_p(Sn)) of
                    true -> error(("Forbidden internal compiler op in user code: " ++ Sn));
                    false -> xa_fe_scan_expr(Rem, Flags)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_fe_scan_expr(
                        Rem,
                        xa_fe_flag_set(
                            Flags,
                            1,
                            ((is_tuple(Expr) andalso element(1, Expr) =:= al_vec) orelse is_float(Expr))
                        )
                    );
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case is_atom(Hd) of
                        true ->
                            case Hd of
                                'if' -> N = xa_chk_plen(Args, 0),
                                case ((N < 2) orelse (N > 3)) of
                                    true ->
                                        case (N < 0) of
                                            true -> error("Malformed if: improper argument list");
                                            false -> error("Malformed if")
                                        end;
                                    false -> xa_fe_scan_expr(xa_chk_push_list(Args, Rem), Flags)
                                end;
                                'let' -> N_1 = xa_chk_plen(Args, 0),
                                case (N_1 < 0) of
                                    true -> error("Malformed let: improper argument list");
                                    false -> case (N_1 < 2) of
                                        true -> error("Malformed let");
                                        false -> Bnds = al_car(Args),
                                        _Sh = xa_chk_shape_let_bnds(Bnds, "let"),
                                        _Dp = xa_chk_dup_let_bnds(Bnds, nil, "let"),
                                        F1 = xa_fe_flag_set(Flags, 4, xa_mac_bnds_typed_p(Bnds)),
                                        F2 = xa_fe_flag_set(F1, 1, case ((F1 band 1) =:= 0) of true -> xa_nvl_has_vec(Bnds); false -> nil end),
                                        xa_fe_scan_expr(xa_chk_push_list(al_cdr(Args), xa_chk_let_bnds_raw(Bnds, Rem)), F2)
                                    end
                                end;
                                'let*' -> N_2 = xa_chk_plen(Args, 0),
                                case (N_2 < 0) of
                                    true -> error("Malformed let*: improper argument list");
                                    false -> case (N_2 < 2) of
                                        true -> error("Malformed let*");
                                        false -> Bnds_1 = al_car(Args),
                                        _Sh_1 = xa_chk_shape_let_bnds(Bnds_1, "let*"),
                                        F1_1 = xa_fe_flag_set(Flags, 4, xa_mac_bnds_typed_p(Bnds_1)),
                                        F2_1 = xa_fe_flag_set(
                                            F1_1,
                                            1,
                                            case ((F1_1 band 1) =:= 0) of true -> xa_nvl_has_vec(Bnds_1); false -> nil end
                                        ),
                                        xa_fe_scan_expr(xa_chk_push_list(al_cdr(Args), xa_chk_let_bnds_raw(Bnds_1, Rem)), F2_1)
                                    end
                                end;
                                'cond' -> case (xa_chk_plen(Args, 0) < 0) of
                                    true -> error("Malformed cond: improper argument list");
                                    false ->
                                        _Sh_2 = xa_chk_shape_cond_cls(Args),
                                        xa_fe_scan_expr(xa_chk_cond_cls_raw(Args, Rem), Flags)
                                end;
                                'case' -> N_3 = xa_chk_plen(Args, 0),
                                case (N_3 < 0) of
                                    true -> error("Malformed case: improper argument list");
                                    false -> case (N_3 < 1) of
                                        true -> error("case requires a key expression");
                                        false -> _Sh_3 = xa_chk_shape_case_cls(al_cdr(Args), nil),
                                        _Dp_1 = xa_chk_case_dups(al_cdr(Args), nil),
                                        F1_2 = xa_fe_case_keys_has_vec(al_cdr(Args), Flags),
                                        xa_fe_scan_expr(al_cons(al_car(Args), xa_chk_case_cls_raw(al_cdr(Args), Rem)), F1_2)
                                    end
                                end;
                                quote -> N_4 = xa_chk_plen(Args, 0),
                                case (N_4 < 0) of
                                    true -> error("Malformed quote: improper argument list");
                                    false -> case (not (N_4 =:= 1)) of
                                        true -> error("quote expects 1 arg");
                                        false -> F1_3 = xa_fe_flag_set(
                                            Flags,
                                            1,
                                            case ((Flags band 1) =:= 0) of true -> xa_nvl_has_vec(Args); false -> nil end
                                        ),
                                        xa_fe_scan_expr(Rem, F1_3)
                                    end
                                end;
                                AlCase_1 when AlCase_1 =:= 'and'; AlCase_1 =:= 'or'; AlCase_1 =:= progn; AlCase_1 =:= values; AlCase_1 =:= 'catch-return' -> case (xa_chk_plen(Args, 0) < 0) of
                                    true -> error(("Malformed " ++ (al_str(Hd) ++ ": improper argument list")));
                                    false -> xa_fe_scan_expr(xa_chk_push_list(Args, Rem), Flags)
                                end;
                                '->>' -> N_5 = xa_chk_plen(Args, 0),
                                case (N_5 < 0) of
                                    true -> error("Malformed ->>: improper argument list");
                                    false -> case (N_5 < 1) of
                                        true -> error("Syntax error: ->> requires at least 1 argument");
                                        false -> _Sh_4 = xa_chk_shape_thread_steps(al_cdr(Args)),
                                        xa_fe_scan_expr(xa_chk_push_list(Args, Rem), xa_fe_flag_set(Flags, 4, true))
                                    end
                                end;
                                AlCase_2 when AlCase_2 =:= quasiquote; AlCase_2 =:= defmacro; AlCase_2 =:= defvar; AlCase_2 =:= setq; AlCase_2 =:= while; AlCase_2 =:= module; AlCase_2 =:= import; AlCase_2 =:= defstruct; AlCase_2 =:= struct; AlCase_2 =:= data; AlCase_2 =:= type; AlCase_2 =:= export; AlCase_2 =:= defun; AlCase_2 =:= 'defun-local'; AlCase_2 =:= def; AlCase_2 =:= 'def-'; AlCase_2 =:= 'par-let'; AlCase_2 =:= match; AlCase_2 =:= 'recv-match'; AlCase_2 =:= lambda; AlCase_2 =:= 'mv-let'; AlCase_2 =:= bind; AlCase_2 =:= future; AlCase_2 =:= unquote; AlCase_2 =:= 'unquote-splicing'; AlCase_2 =:= map; AlCase_2 =:= 'with-arena'; AlCase_2 =:= 'return-val' -> xa_fe_scan_expr(Rem, xa_fe_scan_form(Hd, al_str(Hd), Args, nil, nil, Flags));
                                _ -> Raw = al_str(Hd),
                                N_6 = al_len(Raw),
                                case (N_6 =:= 0) of
                                    true -> xa_fe_scan_expr(xa_chk_push_proper_list(Args, Rem), Flags);
                                    false -> case (al_at(Raw, 0) =:= 95) of
                                        true -> xa_fe_scan_expr(Rem, xa_fe_scan_form(Hd, string:lowercase(Raw), Args, nil, nil, Flags));
                                        false -> case ((N_6 < 2) orelse (N_6 > 16)) of
                                            true -> xa_fe_scan_expr(xa_chk_push_proper_list(Args, Rem), Flags);
                                            false -> case al_at(Raw, 0) of
                                                AlCase_3 when AlCase_3 =:= 65; AlCase_3 =:= 66; AlCase_3 =:= 67; AlCase_3 =:= 68; AlCase_3 =:= 69; AlCase_3 =:= 70; AlCase_3 =:= 73; AlCase_3 =:= 76; AlCase_3 =:= 77; AlCase_3 =:= 79; AlCase_3 =:= 80; AlCase_3 =:= 81; AlCase_3 =:= 82; AlCase_3 =:= 83; AlCase_3 =:= 85; AlCase_3 =:= 86; AlCase_3 =:= 87 -> xa_fe_scan_expr(Rem, xa_fe_scan_form(Hd, string:lowercase(Raw), Args, nil, nil, Flags));
                                                AlCase_4 when AlCase_4 =:= 97; AlCase_4 =:= 98; AlCase_4 =:= 99; AlCase_4 =:= 100; AlCase_4 =:= 101; AlCase_4 =:= 102; AlCase_4 =:= 105; AlCase_4 =:= 108; AlCase_4 =:= 109; AlCase_4 =:= 111; AlCase_4 =:= 112; AlCase_4 =:= 113; AlCase_4 =:= 114; AlCase_4 =:= 115; AlCase_4 =:= 117; AlCase_4 =:= 118; AlCase_4 =:= 119 -> case al_truthy(xa_str_has_upper_p(Raw, 1, N_6)) of
                                                    true -> xa_fe_scan_expr(Rem, xa_fe_scan_form(Hd, string:lowercase(Raw), Args, nil, nil, Flags));
                                                    false -> xa_fe_scan_expr(xa_chk_push_proper_list(Args, Rem), Flags)
                                                end;
                                                _ -> xa_fe_scan_expr(xa_chk_push_proper_list(Args, Rem), Flags)
                                            end
                                        end
                                    end
                                end
                            end;
                        false -> xa_fe_scan_expr(xa_chk_push_proper_list(Expr, Rem), Flags)
                    end
                end
            end
    end.

%% Fused frontend validator/scanner for top-level `def`/`defun` forms checking internal ops, types, and pass-need flags.
xa_fe_scan_defun(Hn, Args, Rem, Flags) ->
    Isgen = ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_car(Args))),
    Fn = case (is_list(Args) andalso Args =/= []) of
        true -> xa_def_hdr_name(al_car(Args));
        false -> nil
    end,
    F0 = xa_fe_flag_set(
        Flags,
        4,
        case Isgen of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                ((Hn =:= "def") orelse (Hn =:= "def-"))
        end
    ),
    case ((not (Fn =:= nil orelse Fn =:= [])) andalso
        al_pairp(al_cdr(Args)) andalso
        al_truthy(xa_chk_param_list_p(al_nth(1, Args)))) of
        true ->
            _Fnok = case al_truthy(xa_chk_bad_bind_p(al_str(Fn), nil)) of
                true -> error(("Forbidden internal compiler op in user code: " ++ al_str(Fn)));
                false -> true
            end,
            _Hdok = case al_truthy(Isgen) of
                true -> xa_chk_decl_loop([al_car(Args)]);
                false -> true
            end,
            _Pok = xa_chk_typed_params(al_nth(1, Args)),
            Rest = al_cdr(al_cdr(Args)),
            _Rok = case al_truthy(xa_defun_has_ret_p(Rest)) of
                true -> xa_chk_decl_loop([al_nth(1, Rest)]);
                false -> true
            end,
            Sig = xa_split_defun_sig(Rest),
            _Cok = case al_null(al_nth(3, Sig)) of
                true -> true;
                false -> xa_chk_decl_loop([al_nth(3, Sig)])
            end,
            F1 = xa_fe_flag_set(
                F0,
                4,
                case al_nth(2, Sig) of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        xa_mac_ret_needs_p(al_car(Sig), al_nth(1, Sig))
                end
            ),
            F2 = xa_fe_flag_set(
                F1,
                1,
                case ((F1 band 1) =:= 0) of
                    true ->
                        xa_nvl_has_vec([al_nth(1, Args), al_nth(1, Sig)]);
                    false -> nil
                end
            ),
            Fntps = case al_truthy(Isgen) of
                true -> xa_str_list_to_avl(al_nth(2, xa_parse_fn_hdr(al_car(Args), "Function error")), nil);
                false -> nil
            end,
            Sp = case (al_truthy(al_car(Sig)) andalso al_pairp(al_nth(1, Sig))) of
                true -> xa_split_ret_refinement_tp(al_nth(1, Sig), nil, nil, Fntps);
                false -> [nil]
            end,
            S1 = xa_chk_push_list(al_nth(4, Sig), nil),
            S2 = case al_null(al_cdr(Sp)) of
                true -> S1;
                false -> al_cons(al_cdr(Sp), S1)
            end,
            xa_fe_scan_loop(Rem, xa_fe_scan_expr(S2, F2));
        false ->
            F1_1 = case ((not (Fn =:= nil orelse Fn =:= [])) andalso
                al_pairp(al_cdr(Args)) andalso
                al_pairp(al_cdr(al_cdr(Args)))) of
                true ->
                    Sig_1 = xa_split_defun_sig(al_cdr(al_cdr(Args))),
                    xa_fe_flag_set(
                        F0,
                        4,
                        case al_nth(2, Sig_1) of
                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                            _ ->
                                case xa_mac_params_need_p(al_nth(1, Args)) of
                                    AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                    _ ->
                                        xa_mac_ret_needs_p(al_car(Sig_1), al_nth(1, Sig_1))
                                end
                        end
                    );
                false -> F0
            end,
            xa_fe_scan_loop(Rem, xa_fe_scan_expr(xa_chk_push_list(Args, nil), F1_1))
    end.

%% Fused single-pass dispatcher combining internal-op checks, `--pure` bans, module nesting checks, and pass-need flags.
xa_fe_scan_form_b(Hd, Hn, Args, Istop, Rem, Flags) ->
    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
        true -> F1 = xa_fe_flag_set(
            Flags,
            1,
            case ((Flags band 1) =:= 0) of true -> xa_nvl_has_vec(Args); false -> nil end
        ),
        xa_fe_scan_loop(Rem, F1);
        false -> case (Hn =:= "quasiquote") of
            true -> F1_1 = xa_fe_flag_set(Flags, 4, true),
            F2 = xa_fe_flag_set(
                F1_1,
                1,
                case ((F1_1 band 1) =:= 0) of true -> xa_nvl_has_vec(Args); false -> nil end
            ),
            case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                true -> xa_fe_scan_loop(xa_chk_push_qq_unq([al_cons(al_car(Args), 0)], Rem), F2);
                false -> xa_fe_scan_loop(Rem, F2)
            end;
            false -> case (al_truthy(Istop) andalso (Hn =:= "defmacro")) of
                true -> case ((is_list(Args) andalso Args =/= []) andalso
                    al_pairp(al_cdr(Args)) andalso
                    al_pairp(al_cdr(al_cdr(Args)))) of
                    true ->
                        _Mok = case (is_atom(al_car(Args)) andalso al_truthy(xa_chk_bad_bind_p(al_str(al_car(Args)), nil))) of
                            true -> error(("Forbidden internal compiler op in user code: " ++ al_str(al_car(Args))));
                            false -> true
                        end,
                        _Pok = xa_chk_defmacro_params_bad(al_nth(1, Args)),
                        F1_2 = xa_fe_flag_set(
                            Flags,
                            1,
                            case ((Flags band 1) =:= 0) of
                                true ->
                                    xa_nvl_has_vec([al_car(Args), al_nth(1, Args)]);
                                false -> nil
                            end
                        ),
                        xa_fe_scan_loop(xa_chk_push_exprs(al_cdr(al_cdr(Args)), nil, Rem), F1_2);
                    false -> xa_fe_scan_loop(Rem, Flags)
                end;
                false -> case al_truthy(xa_chk_bad_op_head_opts(Hn, (not ((Flags band 16) =:= 0)))) of
                    true -> error(("Forbidden internal compiler op in user code: " ++ al_str(Hd)));
                    false -> case (Hn =:= "defvar") of
                        true -> _Ok = case ((is_list(Args) andalso Args =/= []) andalso
                            is_atom(al_car(Args)) andalso
                            al_truthy(xa_chk_bad_bind_p(al_str(al_car(Args)), nil))) of
                            true -> error(("Forbidden internal compiler op in user code: " ++ al_str(al_car(Args))));
                            false -> true
                        end,
                        error("Pure error: Alien is strictly pure; defvar is not supported");
                        false -> case (Hn =:= "setq") of
                            true -> _Ok_1 = case ((is_list(Args) andalso Args =/= []) andalso
                                is_atom(al_car(Args)) andalso
                                al_truthy(xa_chk_bad_bind_p(al_str(al_car(Args)), true))) of
                                true -> error(("Forbidden internal compiler op in user code: " ++ al_str(al_car(Args))));
                                false -> true
                            end,
                            error("Pure error: Alien is strictly pure; setq is not supported");
                            false -> case (Hn =:= "while") of
                                true -> error("Pure error: Alien is strictly pure; while is not supported");
                                false -> case (Hn =:= "module") of
                                    true -> case (Istop =:= nil orelse Istop =:= []) of
                                        true -> error("Module error: module must be at top level");
                                        false ->
                                            F1_3 = xa_fe_flag_set(Flags, 2, true),
                                            case (is_list(Args) andalso Args =/= []) of
                                                true -> xa_fe_scan_loop(al_cons([al_car(Args)], xa_chk_push_exprs(al_cdr(Args), true, Rem)), F1_3);
                                                false -> xa_fe_scan_loop(Rem, F1_3)
                                            end
                                    end;
                                    false -> case (Hn =:= "import") of
                                        true -> case (Istop =:= nil orelse Istop =:= []) of
                                            true -> error("Module error: (import ...) is only allowed at top level or inside (module ...)");
                                            false ->
                                                _Ok_2 = xa_chk_decl_loop(xa_chk_push_list(Args, nil)),
                                                F1_4 = xa_fe_flag_set(Flags, 2, true),
                                                F2_1 = xa_fe_flag_set(
                                                    F1_4,
                                                    1,
                                                    case ((F1_4 band 1) =:= 0) of true -> xa_nvl_has_vec(Args); false -> nil end
                                                ),
                                                xa_fe_scan_loop(Rem, F2_1)
                                        end;
                                        false -> case (al_truthy(Istop) andalso
                                            ((Hn =:= "defstruct") orelse (Hn =:= "struct") orelse (Hn =:= "data") orelse (Hn =:= "type"))) of
                                            true -> _Dok = xa_chk_decl_loop(xa_chk_push_list(Args, nil)),
                                            F1_5 = xa_fe_flag_set(Flags, 4, true),
                                            F2_2 = xa_fe_flag_set(
                                                F1_5,
                                                1,
                                                case ((F1_5 band 1) =:= 0) of true -> xa_nvl_has_vec(Args); false -> nil end
                                            ),
                                            xa_fe_scan_loop(Rem, F2_2);
                                            false -> case (al_truthy(Istop) andalso (Hn =:= "trait")) of
                                                true -> F1_6 = xa_fe_flag_set(Flags, 4, true),
                                                F2_3 = xa_fe_flag_set(
                                                    F1_6,
                                                    1,
                                                    case ((F1_6 band 1) =:= 0) of true -> xa_nvl_has_vec(Args); false -> nil end
                                                ),
                                                xa_fe_scan_loop(xa_chk_trait_args(Args, Rem), F2_3);
                                                false -> case (al_truthy(Istop) andalso (Hn =:= "impl")) of
                                                    true -> case (is_list(Args) andalso Args =/= []) of
                                                        true ->
                                                            _Dok_1 = xa_chk_decl_loop([al_car(Args)]),
                                                            F1_7 = xa_fe_flag_set(Flags, 4, true),
                                                            F2_4 = xa_fe_flag_set(
                                                                F1_7,
                                                                1,
                                                                case ((F1_7 band 1) =:= 0) of true -> xa_nvl_has_vec(Args); false -> nil end
                                                            ),
                                                            xa_fe_scan_loop(xa_chk_push_exprs(al_cdr(Args), true, Rem), F2_4);
                                                        false -> error("Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)")
                                                    end;
                                                    false -> case (al_truthy(Istop) andalso (Hn =:= "export")) of
                                                        true -> F1_8 = xa_fe_flag_set(
                                                            Flags,
                                                            1,
                                                            case ((Flags band 1) =:= 0) of true -> xa_nvl_has_vec(Args); false -> nil end
                                                        ),
                                                        xa_fe_scan_loop(xa_chk_syms_or_exprs(Args, nil, Rem), F1_8);
                                                        false -> case (al_truthy(Istop) andalso ((Hn =:= "extern-c") orelse (Hn =:= "export-c"))) of
                                                            true -> _Dok_2 = xa_chk_decl_loop(xa_chk_push_list(Args, nil)),
                                                            xa_fe_scan_loop(Rem, Flags);
                                                            false -> case (al_truthy(Istop) andalso
                                                                ((Hn =:= "defun") orelse (Hn =:= "defun-local") orelse (Hn =:= "def") orelse (Hn =:= "def-"))) of
                                                                true -> xa_fe_scan_defun(Hn, Args, Rem, Flags);
                                                                false -> case ((Hn =:= "let") orelse (Hn =:= "par-let") orelse (Hn =:= "let*")) of
                                                                    true -> case (is_list(Args) andalso Args =/= []) of
                                                                        true ->
                                                                            F1_9 = xa_fe_flag_set(
                                                                                Flags,
                                                                                4,
                                                                                case (Hn =:= "par-let") of
                                                                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                    _ ->
                                                                                        xa_mac_bnds_typed_p(al_car(Args))
                                                                                end
                                                                            ),
                                                                            F2_5 = xa_fe_flag_set(
                                                                                F1_9,
                                                                                1,
                                                                                case ((F1_9 band 1) =:= 0) of true -> xa_nvl_has_vec(al_car(Args)); false -> nil end
                                                                            ),
                                                                            xa_fe_scan_loop(xa_chk_push_exprs(al_cdr(Args), nil, xa_chk_let_bnds(al_car(Args), Rem)), F2_5);
                                                                        false -> xa_fe_scan_loop(xa_chk_push_exprs(Args, nil, Rem), xa_fe_flag_set(Flags, 4, (Hn =:= "par-let")))
                                                                    end;
                                                                    false -> case (Hn =:= "cond") of
                                                                        true -> xa_fe_scan_loop(xa_chk_cond_cls(Args, Rem), Flags);
                                                                        false -> case (Hn =:= "case") of
                                                                            true -> case (is_list(Args) andalso Args =/= []) of
                                                                                true ->
                                                                                    F1_10 = xa_fe_case_keys_has_vec(al_cdr(Args), Flags),
                                                                                    xa_fe_scan_loop(al_cons([al_car(Args)], xa_chk_case_cls(al_cdr(Args), Rem)), F1_10);
                                                                                false -> xa_fe_scan_loop(xa_chk_push_exprs(Args, nil, Rem), Flags)
                                                                            end;
                                                                            false -> case (Hn =:= "match") of
                                                                                true -> F1_11 = xa_fe_flag_set(Flags, 4, true),
                                                                                case (is_list(Args) andalso Args =/= []) of
                                                                                    true ->
                                                                                        F2_6 = xa_fe_match_pats_has_vec(al_cdr(Args), F1_11),
                                                                                        xa_fe_scan_loop(al_cons([al_car(Args)], xa_chk_match_cls(al_cdr(Args), Rem)), F2_6);
                                                                                    false -> xa_fe_scan_loop(xa_chk_push_exprs(Args, nil, Rem), F1_11)
                                                                                end;
                                                                                false -> case (Hn =:= "recv-match") of
                                                                                    true -> _Th1 = true,
                                                                                    _Th2 = xa_fe_flag_set(Flags, 4, _Th1),
                                                                                    _Th3 = xa_fe_match_pats_has_vec(Args, _Th2),
                                                                                    xa_fe_scan_loop(xa_chk_recv_cls(Args, Rem), _Th3);
                                                                                    false -> case (Hn =:= "lambda") of
                                                                                        true -> case (is_list(Args) andalso Args =/= []) of
                                                                                            true ->
                                                                                                _Idok = xa_pure_id_chk(al_car(Args)),
                                                                                                _Pok_1 = xa_chk_typed_params(al_car(Args)),
                                                                                                Lh = xa_parse_lambda_hdr(Args),
                                                                                                _Rok = case al_truthy(al_nth(2, Lh)) of
                                                                                                    true -> xa_chk_decl_loop([al_nth(3, Lh)]);
                                                                                                    false -> true
                                                                                                end,
                                                                                                F1_12 = xa_fe_flag_set(
                                                                                                    Flags,
                                                                                                    1,
                                                                                                    case ((Flags band 1) =:= 0) of
                                                                                                        true ->
                                                                                                            xa_nvl_has_vec([al_nth(0, Lh), al_nth(3, Lh)]);
                                                                                                        false -> nil
                                                                                                    end
                                                                                                ),
                                                                                                xa_fe_scan_loop(xa_chk_push_exprs(al_nth(4, Lh), nil, Rem), F1_12);
                                                                                            false -> xa_fe_scan_loop(xa_chk_push_exprs(Args, nil, Rem), Flags)
                                                                                        end;
                                                                                        false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                                                                            true -> F1_13 = xa_fe_flag_set(Flags, 4, (Hn =:= "bind")),
                                                                                            case (is_list(Args) andalso Args =/= []) of
                                                                                                true ->
                                                                                                    _Idok_1 = xa_pure_id_chk(al_car(Args)),
                                                                                                    _Pok_2 = xa_chk_typed_params(al_car(Args)),
                                                                                                    F2_7 = xa_fe_flag_set(
                                                                                                        F1_13,
                                                                                                        1,
                                                                                                        case ((F1_13 band 1) =:= 0) of true -> xa_nvl_has_vec([al_car(Args)]); false -> nil end
                                                                                                    ),
                                                                                                    xa_fe_scan_loop(xa_chk_push_exprs(al_cdr(Args), nil, Rem), F2_7);
                                                                                                false -> xa_fe_scan_loop(xa_chk_push_exprs(Args, nil, Rem), F1_13)
                                                                                            end;
                                                                                            false -> case ((Hn =:= "future") orelse
                                                                                                (Hn =:= "->>") orelse
                                                                                                (Hn =:= "unquote") orelse
                                                                                                (Hn =:= "unquote-splicing") orelse
                                                                                                ((Hn =:= "map") andalso al_truthy(xa_mac_even_len_p(Args)))) of
                                                                                                true -> xa_fe_scan_loop(xa_chk_push_proper_exprs(Args, nil, Rem), xa_fe_flag_set(Flags, 4, true));
                                                                                                false -> case (Hn =:= "with-arena") of
                                                                                                    true -> xa_fe_scan_loop(xa_chk_push_proper_exprs(Args, nil, Rem), xa_fe_flag_set(Flags, 8, true));
                                                                                                    false -> xa_fe_scan_loop(xa_chk_push_proper_exprs(Args, nil, Rem), Flags)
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
        end
    end.

%% Runs shape, duplicate-binder, and fused frontend checks on one compound form.
xa_fe_scan_form(Hd, Hn, Args, Istop, Rem, Flags) ->
    _Shape = xa_chk_shape_form(Hn, Args),
    case (Hn =:= "quote") of
        true -> F1 = xa_fe_flag_set(
            Flags,
            1,
            case ((Flags band 1) =:= 0) of true -> xa_nvl_has_vec(Args); false -> nil end
        ),
        xa_fe_scan_loop(Rem, F1);
        false -> case (Hn =:= "__xa_vec_lit") of
            true -> case (xa_chk_plen(Args, 0) < 0) of
                true -> error("Malformed vector literal: improper argument list");
                false ->
                    F1_1 = xa_fe_flag_set(
                        Flags,
                        1,
                        case ((Flags band 1) =:= 0) of true -> xa_nvl_has_vec(Args); false -> nil end
                    ),
                    xa_fe_scan_loop(Rem, F1_1)
            end;
            false -> _Dup = xa_chk_dup_form(Hn, Args),
            xa_fe_scan_form_b(Hd, Hn, Args, Istop, Rem, Flags)
        end
    end.

%% Selectively normalizes vector/f64 literals per top-level form via `xa-nvl-loop`, skipping forms that
%% contain none and falling back on improper lists.
xa_nvl_forms_loop(Xs, Orig, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> F = al_car(Xs),
            Nf = case al_truthy(xa_nvl_has_vec([F])) of
                true -> xa_nvl_loop([al_cons(1, F)], nil);
                false -> F
            end,
            xa_nvl_forms_loop(al_cdr(Xs), Orig, al_cons(Nf, Acc));
            false -> xa_nvl_loop([al_cons(1, Orig)], nil)
        end
    end.

%% Entry point for vector/f64 literal normalization, dispatching single symbol-headed forms directly to
%% `xa-nvl-loop` and form lists through `xa-nvl-forms-loop`.
xa_nvl_forms(Forms0) ->
    case ((is_list(Forms0) andalso Forms0 =/= []) andalso is_atom(al_car(Forms0))) of
        true -> xa_nvl_loop([al_cons(1, Forms0)], nil);
        false -> xa_nvl_forms_loop(Forms0, Forms0, nil)
    end.

%% Explicit-stack single-pass frontend scan validating user forms and computing `(vec|mod|mac|uniq)` feature flags.
xa_fe_scan_loop(Stk, Flags) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Flags;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Istop = al_cdr(Top),
            case is_atom(Expr) of
                true -> Sn = al_str(Expr),
                case al_truthy(xa_chk_bad_val_sym_p(Sn)) of
                    true -> error(("Forbidden internal compiler op in user code: " ++ Sn));
                    false -> xa_fe_scan_loop(Rem, Flags)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> F1 = xa_fe_flag_set(
                        Flags,
                        1,
                        ((is_tuple(Expr) andalso element(1, Expr) =:= al_vec) orelse is_float(Expr))
                    ),
                    xa_fe_scan_loop(Rem, F1);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case is_atom(Hd) of
                        true ->
                            case Hd of
                                'if' -> N = xa_chk_plen(Args, 0),
                                case ((N < 2) orelse (N > 3)) of
                                    true ->
                                        case (N < 0) of
                                            true -> error("Malformed if: improper argument list");
                                            false -> error("Malformed if")
                                        end;
                                    false -> xa_fe_scan_loop(xa_chk_push_exprs(Args, nil, Rem), Flags)
                                end;
                                AlCase_1 when AlCase_1 =:= 'and'; AlCase_1 =:= 'or'; AlCase_1 =:= progn; AlCase_1 =:= values; AlCase_1 =:= 'catch-return' -> case (xa_chk_plen(Args, 0) < 0) of
                                    true -> error(("Malformed " ++ (al_str(Hd) ++ ": improper argument list")));
                                    false -> xa_fe_scan_loop(xa_chk_push_exprs(Args, nil, Rem), Flags)
                                end;
                                AlCase_2 when AlCase_2 =:= quote; AlCase_2 =:= quasiquote; AlCase_2 =:= defmacro; AlCase_2 =:= defvar; AlCase_2 =:= setq; AlCase_2 =:= while; AlCase_2 =:= module; AlCase_2 =:= import; AlCase_2 =:= defstruct; AlCase_2 =:= struct; AlCase_2 =:= data; AlCase_2 =:= type; AlCase_2 =:= export; AlCase_2 =:= defun; AlCase_2 =:= 'defun-local'; AlCase_2 =:= def; AlCase_2 =:= 'def-'; AlCase_2 =:= trait; AlCase_2 =:= impl; AlCase_2 =:= 'let'; AlCase_2 =:= 'par-let'; AlCase_2 =:= 'let*'; AlCase_2 =:= 'cond'; AlCase_2 =:= 'case'; AlCase_2 =:= match; AlCase_2 =:= 'recv-match'; AlCase_2 =:= lambda; AlCase_2 =:= 'mv-let'; AlCase_2 =:= bind; AlCase_2 =:= future; AlCase_2 =:= '->>'; AlCase_2 =:= unquote; AlCase_2 =:= 'unquote-splicing'; AlCase_2 =:= map; AlCase_2 =:= 'with-arena'; AlCase_2 =:= 'return-val' -> xa_fe_scan_form(Hd, al_str(Hd), Args, Istop, Rem, Flags);
                                _ -> Raw = al_str(Hd),
                                N_1 = al_len(Raw),
                                case ((N_1 > 0) andalso
                                    (not (al_at(Raw, 0) =:= 95)) andalso
                                    al_null(xa_str_has_upper_p(Raw, 0, N_1))) of
                                    true -> xa_fe_scan_loop(xa_chk_push_proper_exprs(Args, nil, Rem), Flags);
                                    false -> xa_fe_scan_form(Hd, string:lowercase(Raw), Args, Istop, Rem, Flags)
                                end
                            end;
                        false -> xa_fe_scan_loop(xa_chk_push_proper_exprs(Expr, nil, Rem), Flags)
                    end
                end
            end
    end.

%% Entry point executing the fused frontend validation and feature-flag scan (flag bit 16 allows host stash ops).
xa_fe_scan_forms_opts(Forms, AllowStash) ->
    xa_fe_scan_loop(
        xa_chk_push_exprs(Forms, true, nil),
        case al_truthy(AllowStash) of
            true -> 16;
            false -> 0
        end
    ).

%% Scans reversed top-level forms one by one in the exact order `xa-chk-push-exprs` pops them, recording which
%% individual forms set flag bit 1 (vector/f64 literal) so `xa-nvl-loop` skips all remaining forms.
xa_fe_scan_rev_forms(Rforms, BaseFlags, AllFlags, Tagged) ->
    case (Rforms =:= nil orelse Rforms =:= []) of
        true -> al_cons(AllFlags, Tagged);
        false ->
            F = al_car(Rforms),
            Ff = xa_fe_scan_loop([al_cons(F, true)], BaseFlags),
            xa_fe_scan_rev_forms(
                al_cdr(Rforms),
                BaseFlags,
                (AllFlags bor Ff),
                al_cons(al_cons(F, (not ((Ff band 1) =:= 0))), Tagged)
            )
    end.

%% Rebuilds top-level forms from `(form . has-vec)` tags, normalizing only forms that flagged bit 1.
xa_nvl_apply_tagged(Tagged, Acc) ->
    case (Tagged =:= nil orelse Tagged =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Tagged),
            F = al_car(It),
            xa_nvl_apply_tagged(
                al_cdr(Tagged),
                al_cons(case al_truthy(al_cdr(It)) of
                    true -> xa_nvl_loop([al_cons(1, F)], nil);
                    false -> F
                end, Acc)
            )
    end.

%% Frontend pipeline running only the passes flagged by `xa-fe-scan-forms-opts`, optionally embedding stdlib
%% and allowing host stash ops in trusted evaluator builds. A program the scan finds nothing to expand in still
%% runs the expansion when `xa-tr-needs-p` sees trait syntax or a binder taking the reserved `__xat_` namespace, so
%% Pass A's reserved-name check covers a program of plain `defun` / `defun-local` / `extern-c` forms too.
xa_prep_forms_opts(Forms0, Embed, AllowStash) ->
    ProperTop = case (is_list(Forms0) andalso Forms0 =/= []) of
        true ->
            case al_pairp(al_cdr(Forms0)) of
                true ->
                    case (not is_atom(al_car(Forms0))) of true -> xa_proper_list_p(Forms0); false -> nil end;
                false -> nil
            end;
        false -> nil
    end,
    Sr = case al_truthy(ProperTop) of
        true ->
            xa_fe_scan_rev_forms(
                lists:reverse(Forms0),
                case al_truthy(AllowStash) of
                    true -> 16;
                    false -> 0
                end,
                case al_truthy(AllowStash) of
                    true -> 16;
                    false -> 0
                end,
                nil
            );
        false -> nil
    end,
    Flags = case al_truthy(ProperTop) of
        true -> al_car(Sr);
        false -> xa_fe_scan_forms_opts(Forms0, AllowStash)
    end,
    Forms = case ((Flags band 1) =:= 0) of
        true -> Forms0;
        false -> case al_truthy(ProperTop) of
            true -> xa_nvl_apply_tagged(al_cdr(Sr), nil);
            false -> xa_nvl_forms(Forms0)
        end
    end,
    Hasmod = (not ((Flags band 2) =:= 0)),
    Modded = case al_truthy(Hasmod) of
        true -> xa_expand_modules(Forms);
        false -> Forms
    end,
    Expanded = case al_truthy(Hasmod) of
        true -> xa_expand_macros(Modded);
        false -> case (not ((Flags band 4) =:= 0)) of
            true -> xa_expand_macros_body(Modded, 0);
            false -> case al_truthy(xa_tr_needs_p(Modded)) of
                true -> xa_expand_macros_body(Modded, 0);
                false -> Modded
            end
        end
    end,
    case al_truthy(Embed) of
        true -> xa_prep_embed_std(Expanded);
        false -> xa_prep_check_reserved_std(Expanded)
    end.

%% Standard frontend pipeline running only the passes flagged by `xa-fe-scan-forms-opts`, optionally embedding the stdlib.
xa_prep_forms_with(Forms0, Embed) ->
    xa_prep_forms_opts(Forms0, Embed, nil).

%% Recognizes an applied packed vector head (`(f64-vec N)`, `(!u8-vec N)`), the only shape in which a packed
%% vector carries a compile-time length index and therefore needs its raw signature kept.
xa_vecn_packed_head_p(Hs) ->
    case ((al_len(Hs) > 1) andalso (al_at(Hs, 0) =:= 33)) of
        true -> xa_vecn_packed_kind_p(al_sub(Hs, 1, al_len(Hs)));
        false -> xa_vecn_packed_kind_p(Hs)
    end.

%% Explicit-stack scan testing whether a raw type expression tree contains any parameterized container
%% constructor (`vec`, `list`, `pvec`, `map`, `pair`, `!vec`, `!map`) that requires `xa-gtyp-check-mod-lim`.
xa_raw_type_has_param_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case ((is_list(X) andalso X =/= []) andalso is_atom(al_car(X))) of
                true -> Hs = string:lowercase(al_str(al_car(X))),
                case ((Hs =:= "vec") orelse
                    (Hs =:= "list") orelse
                    (Hs =:= "pvec") orelse
                    (Hs =:= "map") orelse
                    (Hs =:= "pair") orelse
                    (Hs =:= "!vec") orelse
                    (Hs =:= "!map") orelse
                    (Hs =:= "fn") orelse
                    (Hs =:= "values") orelse
                    (Hs =:= "?") orelse
                    (Hs =:= "tuple") orelse
                    (Hs =:= "pid") orelse
                    (Hs =:= "or") orelse
                    al_truthy(xa_vecn_packed_head_p(Hs)) orelse
                    (Hs =:= "future")) of
                    true -> true;
                    false -> xa_raw_type_has_param_loop(xa_rev_prepend_safe(al_cdr(X), Rem))
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_raw_type_has_param_loop([al_car(X) | al_cons(al_cdr(X), Rem)]);
                    false -> xa_raw_type_has_param_loop(Rem)
                end
            end
    end.

%% Predicate checking whether a single raw type expression mentions a parameterized container type.
xa_raw_type_has_param_p(Rawt) ->
    xa_raw_type_has_param_loop([Rawt]).

%% Checks whether any ADT variant's raw field type list uses a parameterized container type.
xa_raw_data_vars_has_param_p(Rawvars) ->
    case (Rawvars =:= nil orelse Rawvars =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Rawvars)) andalso
            al_truthy(xa_raw_type_has_param_loop(al_cdr(al_car(Rawvars))))) of
            true -> true;
            false -> xa_raw_data_vars_has_param_p(al_cdr(Rawvars))
        end
    end.

%% Checks whether any parameter in a `defun` parameter list carries a parameterized container annotation.
xa_scan_pre_params_has_param_p(Ps) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso
                al_pairp(al_cdr(P)) andalso
                al_truthy(xa_raw_type_has_param_p(al_nth(1, P)))) of
                true -> true;
                false -> xa_scan_pre_params_has_param_p(al_cdr(Ps))
            end
    end.

%% Checks whether a `defun`/`defun-local` signature uses function-level type parameters or any parameterized
%% container/function type so `" ?has_gen"` can be set before `xa-scan-top-raw` scans any function.
xa_scan_pre_defun_has_param_p(F, Stypes) ->
    case (not (al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))))) of
        true -> nil;
        false -> case al_pairp(al_nth(1, F)) of
            true -> true;
            false -> case al_truthy(xa_scan_pre_params_has_param_p(al_nth(2, F))) of
                true -> true;
                false -> Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
                case (al_truthy(al_car(Sig)) andalso al_pairp(al_nth(1, Sig))) of
                    true ->
                        Retsp = xa_split_ret_refinement_in(al_nth(1, Sig), Stypes, true),
                        xa_raw_type_has_param_p(al_car(Retsp));
                    false -> nil
                end
            end
        end
    end.

%% Idempotently sets the `" ?has_gen"` flag in `mod`'s `stypes` table to enable `xa-gtyp-check-mod-lim`.
xa_scan_pre_mark_gen(Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    case ((not (St =:= nil orelse St =:= [])) andalso al_truthy(xa_sb_has_p(" ?has_gen", St))) of
        true -> Mod;
        false -> xa_cmod_set_typtbl(Mod, [Ft, xa_sb_put(" ?has_gen", true, St)])
    end.

%% Registers a `__xa_struct_meta` form into `xa-cmod`'s `stypes` table, interning its tag symbol and generic metadata.
xa_scan_pre_struct_meta(F, Mod) ->
    Nstr = al_nth(1, F),
    Nf = al_nth(2, F),
    Ftypes = al_nth(3, F),
    Ntparams = case (al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(F))))) andalso is_number(al_nth(4, F))) of
        true -> al_nth(4, F);
        false -> 0
    end,
    Rawftypes = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F)))))) of
        true -> al_nth(5, F);
        false -> nil
    end,
    Tparams = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F))))))) of
        true -> al_nth(6, F);
        false -> nil
    end,
    Sname = ("struct:" ++ Nstr),
    Sp = xa_cmod_intern_sym(("__struct_" ++ Nstr), Mod),
    Mod1 = al_cdr(Sp),
    Tt = xa_cmod_typtbl(Mod1),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    St1 = xa_sb_put(Sname, al_cons(Nf, Ftypes), St),
    _Effok = xa_validate_tdecl_effs(Rawftypes, xa_hdr_effparams_only(Tparams, nil)),
    Hasgen = case (Ntparams > 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_raw_type_has_param_loop(Rawftypes)
    end,
    St2a = xa_sb_put((" ?typmeta:" ++ Nstr), [Ntparams, Tparams, Rawftypes, nil], St1),
    St2 = case al_truthy(Hasgen) of
        true -> xa_sb_put(" ?has_gen", true, St2a);
        false -> St2a
    end,
    Oldall = begin
        Ah = xa_sb_get(" ?all_tparams", St2),
        case (Ah =:= nil orelse Ah =:= []) of
            true -> nil;
            false -> al_cdr(Ah)
        end
    end,
    Newall = xa_str_list_to_avl(Tparams, Oldall),
    St3 = xa_sb_put(" ?all_tparams", Newall, St2),
    xa_cmod_set_typtbl(Mod1, [Ft, St3]).

%% Flattens an ADT's `(VariantName FieldType ...)` list into one list of raw field type expressions.
xa_data_vars_raw_types(Rawvars, Acc) ->
    case (Rawvars =:= nil orelse Rawvars =:= []) of
        true -> Acc;
        false ->
            xa_data_vars_raw_types(
                al_cdr(Rawvars),
                case al_pairp(al_car(Rawvars)) of
                    true -> xa_rev_prepend(al_cdr(al_car(Rawvars)), Acc);
                    false -> Acc
                end
            )
    end.

%% Registers a `__xa_data_meta` ADT into `stypes` (data record, negative-arity struct entry, variant tags,
%% and generic metadata).
xa_scan_pre_data_meta(F, Mod) ->
    Tname = al_nth(1, F),
    Base = al_nth(2, F),
    Vmeta = al_nth(3, F),
    Ntparams = case (al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(F))))) andalso is_number(al_nth(4, F))) of
        true -> al_nth(4, F);
        false -> 0
    end,
    Tparams = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F)))))) of
        true -> al_nth(5, F);
        false -> nil
    end,
    Rawvars = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F))))))) of
        true -> al_nth(6, F);
        false -> nil
    end,
    Dkey = ("data:" ++ Tname),
    Skey = ("struct:" ++ Tname),
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    Rec = [Base, Vmeta],
    St1 = xa_sb_put(Dkey, Rec, St),
    St2 = xa_sb_put(Skey, al_cons(-1, Rec), St1),
    St3 = xa_scan_data_put_tags(Vmeta, Skey, St2),
    _Effok = xa_validate_tdecl_effs(xa_data_vars_raw_types(Rawvars, nil), xa_hdr_effparams_only(Tparams, nil)),
    Hasgen = case (Ntparams > 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_raw_data_vars_has_param_p(Rawvars)
    end,
    St4a = xa_sb_put((" ?typmeta:" ++ Tname), [Ntparams, Tparams, Rawvars, true], St3),
    St4 = case al_truthy(Hasgen) of
        true -> xa_sb_put(" ?has_gen", true, St4a);
        false -> St4a
    end,
    Oldall = begin
        Ah = xa_sb_get(" ?all_tparams", St4),
        case (Ah =:= nil orelse Ah =:= []) of
            true -> nil;
            false -> al_cdr(Ah)
        end
    end,
    Newall = xa_str_list_to_avl(Tparams, Oldall),
    St5 = xa_sb_put(" ?all_tparams", Newall, St4),
    xa_cmod_set_typtbl(Mod, [Ft, St5]).

%% Records that user code defined a function shadowing a public stdlib name so polymorphic stdlib typing
%% does not override the user's definition.
xa_scan_pre_mark_user_std(Fname, Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    xa_cmod_set_typtbl(Mod, [Ft, xa_sb_put((" ?user_std:" ++ Fname), true, St)]).

%% Explicit-stack scan testing whether any nested expression (e.g. inside `xa-try`) contains a typed
%% `lambda` or typed `mv-let` binder without triggering `has_ho` / `has_ho_strong` on untyped `xa-try` thunks.
xa_scan_pre_has_typed_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> xa_scan_pre_has_typed_p(Rem);
                false ->
                    Hd = al_car(E),
                    Args = al_cdr(E),
                    case al_null(is_atom(Hd)) of
                        true -> xa_scan_pre_has_typed_p(xa_rev_prepend(E, Rem));
                        false ->
                            Hn = xa_bi_name(al_str(Hd)),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_scan_pre_has_typed_p(Rem);
                                false -> case ((Hn =:= "lambda") andalso (is_list(Args) andalso Args =/= [])) of
                                    true -> Lh = xa_parse_lambda_hdr(Args),
                                    case (al_truthy(xa_pure_typed_binder_p(al_nth(0, Lh))) orelse al_truthy(al_nth(2, Lh))) of
                                        true -> true;
                                        false -> xa_scan_pre_has_typed_p(xa_rev_prepend(al_nth(4, Lh), Rem))
                                    end;
                                    false -> case ((Hn =:= "mv-let") andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                        true -> case al_truthy(xa_pure_typed_binder_p(al_car(Args))) of
                                            true -> true;
                                            false -> xa_scan_pre_has_typed_p(al_cons(al_nth(1, Args), xa_rev_prepend(al_cdr(al_cdr(Args)), Rem)))
                                        end;
                                        false -> xa_scan_pre_has_typed_p(xa_rev_prepend(Args, Rem))
                                    end
                                end
                            end
                    end
            end
    end.

%% Explicit-stack scan classifying user higher-order constructs: `3` for typed lambda/mv-let, `2` for strong HO,
%% `1` for soft HO, `0` for none; keeps scanning past `2` so nested typed binders still trigger `" ?has_gen"`.
xa_scan_pre_ho_loop(Stk, Best) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Best;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_car(It),
            Lex = al_cdr(It),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> xa_scan_pre_ho_loop(Rem, Best);
                false ->
                    Hd = al_car(E),
                    Args = al_cdr(E),
                    case al_null(is_atom(Hd)) of
                        true ->
                            Nb = case ((is_list(Hd) andalso Hd =/= []) andalso
                                is_atom(al_car(Hd)) andalso
                                (al_str(al_car(Hd)) =:= "lambda")) of
                                true -> case (Best < 2) of
                                    true -> 2;
                                    false -> Best
                                end;
                                false -> case (Best < 1) of
                                    true -> 1;
                                    false -> Best
                                end
                            end,
                            xa_scan_pre_ho_loop(al_cons(al_cons(Hd, Lex), xa_scan_pre_push_lex(Args, Lex, Rem)), Nb);
                        false ->
                            Hn = xa_bi_name(al_str(Hd)),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_scan_pre_ho_loop(Rem, Best);
                                false -> case (Hn =:= "xa-try") of
                                    true -> case al_truthy(xa_scan_pre_has_typed_p(Args)) of
                                        true -> 3;
                                        false -> xa_scan_pre_ho_loop(Rem, Best)
                                    end;
                                    false -> case ((Hn =:= "funcall") orelse (Hn =:= "pfold") orelse (Hn =:= "pmap") orelse (Hn =:= "pmap-vec")) of
                                        true -> xa_scan_pre_ho_loop(
                                            xa_scan_pre_push_lex(Args, Lex, Rem),
                                            case (Best < 2) of
                                                true -> 2;
                                                false -> Best
                                            end
                                        );
                                        false -> case (not al_null(xa_sb_has_p(al_str(Hd), Lex))) of
                                            true -> xa_scan_pre_ho_loop(
                                                xa_scan_pre_push_lex(Args, Lex, Rem),
                                                case (Best < 2) of
                                                    true -> 2;
                                                    false -> Best
                                                end
                                            );
                                            false -> case (Hn =:= "lambda") of
                                                true -> case (is_list(Args) andalso Args =/= []) of
                                                    true ->
                                                        Lh = xa_parse_lambda_hdr(Args),
                                                        case (al_truthy(xa_pure_typed_binder_p(al_nth(0, Lh))) orelse al_truthy(al_nth(2, Lh))) of
                                                            true -> 3;
                                                            false ->
                                                                Nlex = xa_scan_pre_add_syms(al_nth(1, Lh), Lex),
                                                                xa_scan_pre_ho_loop(
                                                                    xa_scan_pre_push_lex(al_nth(4, Lh), Nlex, Rem),
                                                                    case (Best < 1) of
                                                                        true -> 1;
                                                                        false -> Best
                                                                    end
                                                                )
                                                        end;
                                                    false ->
                                                        xa_scan_pre_ho_loop(
                                                            Rem,
                                                            case (Best < 1) of
                                                                true -> 1;
                                                                false -> Best
                                                            end
                                                        )
                                                end;
                                                false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                                    true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                        true -> xa_scan_pre_ho_loop(Rem, Best);
                                                        false -> xa_scan_pre_ho_let(al_car(Args), (Hn =:= "let*"), Lex, Lex, al_cdr(Args), Rem, Best)
                                                    end;
                                                    false -> case (Hn =:= "mv-let") of
                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                            true -> xa_scan_pre_ho_loop(Rem, Best);
                                                            false -> case al_truthy(xa_pure_typed_binder_p(al_car(Args))) of
                                                                true -> 3;
                                                                false -> Nlex_1 = xa_scan_pre_add_syms(al_car(Args), Lex),
                                                                xa_scan_pre_ho_loop(
                                                                    al_cons(al_cons(al_nth(1, Args), Lex), xa_scan_pre_push_lex(al_cdr(al_cdr(Args)), Nlex_1, Rem)),
                                                                    Best
                                                                )
                                                            end
                                                        end;
                                                        false -> case (Hn =:= "case") of
                                                            true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                                true -> xa_scan_pre_ho_loop(Rem, Best);
                                                                false ->
                                                                    xa_scan_pre_ho_loop(
                                                                        al_cons(al_cons(al_car(Args), Lex), xa_scan_pre_push_case(al_cdr(Args), Lex, Rem)),
                                                                        Best
                                                                    )
                                                            end;
                                                            false -> case (Hn =:= "cond") of
                                                                true -> xa_scan_pre_ho_loop(xa_scan_pre_push_cond(Args, Lex, Rem), Best);
                                                                false -> case ((Hn =:= "if") andalso
                                                                    (is_list(Args) andalso Args =/= []) andalso
                                                                    al_pairp(al_cdr(Args)) andalso
                                                                    al_null(al_cdr(al_cdr(Args)))) of
                                                                    true -> xa_scan_pre_ho_loop(
                                                                        xa_scan_pre_push_lex(Args, Lex, Rem),
                                                                        case (Best < 1) of
                                                                            true -> 1;
                                                                            false -> Best
                                                                        end
                                                                    );
                                                                    false -> case (Hn =:= "__xa_uniq") of
                                                                        true -> case al_pairp(al_cdr(Args)) of
                                                                            true -> xa_scan_pre_ho_loop(al_cons(al_cons(al_nth(1, Args), Lex), Rem), Best);
                                                                            false -> xa_scan_pre_ho_loop(Rem, Best)
                                                                        end;
                                                                        false -> case (Hn =:= "__xa_setq") of
                                                                            true -> case al_pairp(al_cdr(Args)) of
                                                                                true -> xa_scan_pre_ho_loop(al_cons(al_cons(al_nth(1, Args), Lex), Rem), Best);
                                                                                false -> xa_scan_pre_ho_loop(Rem, Best)
                                                                            end;
                                                                            false -> xa_scan_pre_ho_loop(xa_scan_pre_push_lex(Args, Lex, Rem), Best)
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

%% Adds bare or typed parameter names into an AVL lexical set for `xa-scan-pre-ho-loop`.
xa_scan_pre_add_syms(Ps, Lex) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> Lex;
        false ->
            P = al_car(Ps),
            S = case (is_list(P) andalso P =/= []) of
                true -> al_car(P);
                false -> P
            end,
            xa_scan_pre_add_syms(
                al_cdr(Ps),
                case is_atom(S) of
                    true -> xa_avl_put(al_str(S), true, Lex);
                    false -> Lex
                end
            )
    end.

%% Pushes a list of expressions paired with `lex` onto the higher-order pre-scan stack.
xa_scan_pre_push_lex(Xs, Lex, Stk) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> Stk;
        false -> xa_scan_pre_push_lex(al_cdr(Xs), Lex, al_cons(al_cons(al_car(Xs), Lex), Stk))
    end.

%% Pushes `case` clause bodies (skipping key datums) onto the higher-order pre-scan stack.
xa_scan_pre_push_case(Cls, Lex, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            xa_scan_pre_push_case(
                al_cdr(Cls),
                Lex,
                case (is_list(Cl) andalso Cl =/= []) of
                    true -> xa_scan_pre_push_lex(al_cdr(Cl), Lex, Stk);
                    false -> Stk
                end
            )
    end.

%% Pushes `cond` clause tests and bodies onto the higher-order pre-scan stack.
xa_scan_pre_push_cond(Cls, Lex, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            xa_scan_pre_push_cond(
                al_cdr(Cls),
                Lex,
                case (is_list(Cl) andalso Cl =/= []) of
                    true -> xa_scan_pre_push_lex(Cl, Lex, Stk);
                    false -> Stk
                end
            )
    end.

%% Pushes `let`/`let*` initializers and body onto the higher-order pre-scan stack with accurate local scoping.
xa_scan_pre_ho_let(Bnds, Isstar, Olex, Clex, Body, Stk, Best) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> xa_scan_pre_ho_loop(xa_scan_pre_push_lex(Body, Clex, Stk), Best);
        false ->
            B = al_car(Bnds),
            Vn = case (is_list(B) andalso B =/= []) of
                true -> xa_mac_bnd_var(B);
                false -> nil
            end,
            Nlex = case is_atom(Vn) of
                true -> xa_avl_put(al_str(Vn), true, Clex);
                false -> Clex
            end,
            Evallex = case al_truthy(Isstar) of
                true -> Clex;
                false -> Olex
            end,
            Nstk = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_cons(al_cons(al_nth(1, B), Evallex), Stk);
                false -> Stk
            end,
            xa_scan_pre_ho_let(al_cdr(Bnds), Isstar, Olex, Nlex, Body, Nstk, Best)
    end.

%% Classifies higher-order constructs inside a `defun`/`defun-local` body (`2` strong, `1` soft, `0` none).
xa_scan_pre_defun_ho(F) ->
    case (not (al_pairp(al_cdr(F)) andalso
        al_pairp(al_cdr(al_cdr(F))) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(F)))))) of
        true -> 0;
        false ->
            Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
            Lex0 = xa_scan_pre_add_syms(al_nth(2, F), nil),
            xa_scan_pre_ho_loop(xa_scan_pre_push_lex(al_nth(4, Sig), Lex0, nil), 0)
    end.

%% Records `" ?has_ho"` in the module's struct table so typed modules with lambdas/non-sym calls run `xa-gtyp-check-mod-lim`.
xa_scan_pre_mark_ho(Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    case ((not (St =:= nil orelse St =:= [])) andalso
        (al_truthy(xa_sb_has_p(" ?has_gen", St)) orelse al_truthy(xa_sb_has_p(" ?has_ho", St)))) of
        true -> Mod;
        false -> xa_cmod_set_typtbl(Mod, [Ft, xa_sb_put(" ?has_ho", true, St)])
    end.

%% Records `" ?has_ho_strong"` (without setting `" ?has_gen"`) for modules using `funcall`, `pmap`, `pfold`, or local-var calls.
xa_scan_pre_mark_ho_strong(Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    case ((not (St =:= nil orelse St =:= [])) andalso
        (al_truthy(xa_sb_has_p(" ?has_gen", St)) orelse al_truthy(xa_sb_has_p(" ?has_ho_strong", St)))) of
        true -> Mod;
        false -> xa_cmod_set_typtbl(Mod, [Ft, xa_sb_put(" ?has_ho_strong", true, St)])
    end.

%% Records `" ?has_gen"` and `" ?has_let_ann"` in `stypes` so typed `lambda`/`bind`/`mv-let` always run generic checking and stripping.
xa_scan_pre_mark_let_ann(Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    xa_cmod_set_typtbl(Mod, [Ft, xa_sb_put(" ?has_let_ann", true, xa_sb_put(" ?has_gen", true, St))]).

%% Records one key->val metadata flag in `mod`'s `stypes` table during pre-scanning.
xa_scan_pre_st_put(K, V, Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    xa_cmod_set_typtbl(Mod, [Ft, xa_sb_put(K, V, St)]).

%% Appends one entry onto a list-valued metadata key in `mod`'s `stypes` table.
xa_scan_pre_st_cons(K, Item, Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    Old = case (St =:= nil orelse St =:= []) of
        true -> nil;
        false -> xa_sb_get_val(K, St)
    end,
    xa_cmod_set_typtbl(Mod, [Ft, xa_sb_put(K, al_cons(Item, Old), St)]).

%% Counts the total compiler-generated `defun`s emitted after a `__xa_data_meta` (type predicate plus per-variant ctors/preds/accessors).
xa_data_genfn_count(Vmeta, Acc) ->
    case (Vmeta =:= nil orelse Vmeta =:= []) of
        true -> Acc;
        false -> xa_data_genfn_count(al_cdr(Vmeta), (Acc + (2 + xa_list_len(al_nth(2, al_car(Vmeta))))))
    end.

%% Tail-recursive pre-pass registering `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta`, tracking stdlib/generated defs
%% under `--strict-types`, and setting `" ?has_gen"` / `" ?has_let_ann"` / `" ?has_ho"` / `" ?has_ho_strong"`.
xa_scan_pre_metas_loop(Forms, Mod, Instd, Genleft, StrictP) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Mod;
        false ->
            F0 = al_car(Forms),
            F = case ((is_list(F0) andalso F0 =/= []) andalso
                (al_car(F0) =:= '__xa_mod_top') andalso
                al_pairp(al_cdr(al_cdr(F0)))) of
                true -> al_nth(2, F0);
                false -> F0
            end,
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= '__xa_std_begin')) of
                true -> xa_scan_pre_metas_loop(al_cdr(Forms), Mod, true, 0, StrictP);
                false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= '__xa_std_end')) of
                    true -> xa_scan_pre_metas_loop(al_cdr(Forms), Mod, nil, 0, StrictP);
                    false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= '__xa_type_meta')) of
                        true -> M1 = case (al_truthy(StrictP) andalso
                            (Instd =:= nil orelse Instd =:= []) andalso
                            al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(F)))))) of
                            true -> xa_scan_pre_st_cons(" ?user_taliases", al_cons(al_nth(1, F), al_nth(4, F)), Mod);
                            false -> Mod
                        end,
                        xa_scan_pre_metas_loop(al_cdr(Forms), M1, Instd, 0, StrictP);
                        false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= '__xa_struct_meta')) of
                            true -> M1_1 = xa_scan_pre_struct_meta(F, Mod),
                            M2 = case (al_truthy(StrictP) andalso (Instd =:= nil orelse Instd =:= [])) of
                                true -> xa_scan_pre_st_cons(" ?user_types", al_nth(1, F), M1_1);
                                false -> M1_1
                            end,
                            Nf = case (al_pairp(al_cdr(al_cdr(F))) andalso is_number(al_nth(2, F))) of
                                true -> al_nth(2, F);
                                false -> 0
                            end,
                            xa_scan_pre_metas_loop(
                                al_cdr(Forms),
                                M2,
                                Instd,
                                case al_truthy(StrictP) of
                                    true -> (2 + (2 * Nf));
                                    false -> 0
                                end,
                                StrictP
                            );
                            false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= '__xa_data_meta')) of
                                true -> M1_2 = xa_scan_pre_data_meta(F, Mod),
                                M2_1 = case (al_truthy(StrictP) andalso (Instd =:= nil orelse Instd =:= [])) of
                                    true -> xa_scan_pre_st_cons(" ?user_types", al_nth(1, F), M1_2);
                                    false -> M1_2
                                end,
                                Vm = case al_pairp(al_cdr(al_cdr(al_cdr(F)))) of
                                    true -> al_nth(3, F);
                                    false -> nil
                                end,
                                xa_scan_pre_metas_loop(
                                    al_cdr(Forms),
                                    M2_1,
                                    Instd,
                                    case al_truthy(StrictP) of
                                        true -> (1 + xa_data_genfn_count(Vm, 0));
                                        false -> 0
                                    end,
                                    StrictP
                                );
                                false -> case ((is_list(F) andalso F =/= []) andalso
                                    ((al_car(F) =:= defun) orelse (al_car(F) =:= 'defun-local'))) of
                                    true -> Fn0 = case al_pairp(al_cdr(F)) of
                                        true -> xa_def_hdr_name(al_nth(1, F));
                                        false -> nil
                                    end,
                                    Mod0a = case (al_truthy(StrictP) andalso al_truthy(Instd) andalso (not (Fn0 =:= nil orelse Fn0 =:= []))) of
                                        true -> xa_scan_pre_st_put((" ?std_fn:" ++ al_str(Fn0)), true, Mod);
                                        false -> case (al_truthy(StrictP) andalso
                                            (Instd =:= nil orelse Instd =:= []) andalso
                                            (Genleft =:= 0) andalso
                                            (not (Fn0 =:= nil orelse Fn0 =:= []))) of
                                            true -> xa_scan_pre_st_put((" ?std_fn:" ++ al_str(Fn0)), nil, Mod);
                                            false -> Mod
                                        end
                                    end,
                                    Mod0b = case (al_truthy(StrictP) andalso (Genleft > 0) andalso (not (Fn0 =:= nil orelse Fn0 =:= []))) of
                                        true -> xa_scan_pre_st_put((" ?genfn:" ++ al_str(Fn0)), true, Mod0a);
                                        false -> case (al_truthy(StrictP) andalso
                                            (Instd =:= nil orelse Instd =:= []) andalso
                                            (Genleft =:= 0) andalso
                                            (not (Fn0 =:= nil orelse Fn0 =:= []))) of
                                            true -> xa_scan_pre_st_put((" ?genfn:" ++ al_str(Fn0)), nil, Mod0a);
                                            false -> Mod0a
                                        end
                                    end,
                                    Ngl = case (Genleft > 0) of
                                        true -> (Genleft - 1);
                                        false -> 0
                                    end,
                                    Mod1 = case ((Instd =:= nil orelse Instd =:= []) andalso
                                        (not (Fn0 =:= nil orelse Fn0 =:= [])) andalso
                                        al_truthy(xa_pub_std_name_p(al_str(Fn0)))) of
                                        true -> xa_scan_pre_mark_user_std(al_str(Fn0), Mod0b);
                                        false -> Mod0b
                                    end,
                                    Tt = xa_cmod_typtbl(Mod1),
                                    St = case (Tt =:= nil orelse Tt =:= []) of
                                        true -> nil;
                                        false -> al_car(al_cdr(Tt))
                                    end,
                                    Hasg = case (not (St =:= nil orelse St =:= [])) of
                                        true ->
                                            xa_sb_has_p(" ?has_gen", St);
                                        false -> nil
                                    end,
                                    Hasla = case (not (St =:= nil orelse St =:= [])) of
                                        true ->
                                            xa_sb_has_p(" ?has_let_ann", St);
                                        false -> nil
                                    end,
                                    case (al_truthy(Hasg) andalso al_truthy(Hasla)) of
                                        true -> xa_scan_pre_metas_loop(al_cdr(Forms), Mod1, Instd, Ngl, StrictP);
                                        false -> case ((Hasg =:= nil orelse Hasg =:= []) andalso al_truthy(xa_scan_pre_defun_has_param_p(F, St))) of
                                            true -> Mod2 = xa_scan_pre_mark_gen(Mod1),
                                            Mod3 = case ((Instd =:= nil orelse Instd =:= []) andalso
                                                (Hasla =:= nil orelse Hasla =:= []) andalso
                                                (xa_scan_pre_defun_ho(F) =:= 3)) of
                                                true -> xa_scan_pre_mark_let_ann(Mod2);
                                                false -> Mod2
                                            end,
                                            xa_scan_pre_metas_loop(al_cdr(Forms), Mod3, Instd, Ngl, StrictP);
                                            false -> case (Instd =:= nil orelse Instd =:= []) of
                                                true -> Hk = xa_scan_pre_defun_ho(F),
                                                case (Hk =:= 3) of
                                                    true -> xa_scan_pre_metas_loop(al_cdr(Forms), xa_scan_pre_mark_let_ann(Mod1), Instd, Ngl, StrictP);
                                                    false -> case al_truthy(Hasg) of
                                                        true -> xa_scan_pre_metas_loop(al_cdr(Forms), Mod1, Instd, Ngl, StrictP);
                                                        false -> case (Hk =:= 2) of
                                                            true -> xa_scan_pre_metas_loop(al_cdr(Forms), xa_scan_pre_mark_ho_strong(Mod1), Instd, Ngl, StrictP);
                                                            false -> case (Hk =:= 1) of
                                                                true -> xa_scan_pre_metas_loop(al_cdr(Forms), xa_scan_pre_mark_ho(Mod1), Instd, Ngl, StrictP);
                                                                false -> xa_scan_pre_metas_loop(al_cdr(Forms), Mod1, Instd, Ngl, StrictP)
                                                            end
                                                        end
                                                    end
                                                end;
                                                false -> xa_scan_pre_metas_loop(al_cdr(Forms), Mod1, Instd, Ngl, StrictP)
                                            end
                                        end
                                    end;
                                    false -> Tt_1 = xa_cmod_typtbl(Mod),
                                    St_1 = case (Tt_1 =:= nil orelse Tt_1 =:= []) of
                                        true -> nil;
                                        false -> al_car(al_cdr(Tt_1))
                                    end,
                                    Hasg_1 = case (not (St_1 =:= nil orelse St_1 =:= [])) of
                                        true ->
                                            xa_sb_has_p(" ?has_gen", St_1);
                                        false -> nil
                                    end,
                                    Hasla_1 = case (not (St_1 =:= nil orelse St_1 =:= [])) of
                                        true ->
                                            xa_sb_has_p(" ?has_let_ann", St_1);
                                        false -> nil
                                    end,
                                    case ((Instd =:= nil orelse Instd =:= []) andalso
                                        ((Hasg_1 =:= nil orelse Hasg_1 =:= []) orelse (Hasla_1 =:= nil orelse Hasla_1 =:= []))) of
                                        true ->
                                            Hk_1 = xa_scan_pre_ho_loop([[F]], 0),
                                            case (Hk_1 =:= 3) of
                                                true -> xa_scan_pre_metas_loop(al_cdr(Forms), xa_scan_pre_mark_let_ann(Mod), Instd, 0, StrictP);
                                                false -> case al_truthy(Hasg_1) of
                                                    true -> xa_scan_pre_metas_loop(al_cdr(Forms), Mod, Instd, 0, StrictP);
                                                    false -> case (Hk_1 =:= 2) of
                                                        true -> xa_scan_pre_metas_loop(al_cdr(Forms), xa_scan_pre_mark_ho_strong(Mod), Instd, 0, StrictP);
                                                        false -> case (Hk_1 =:= 1) of
                                                            true -> xa_scan_pre_metas_loop(al_cdr(Forms), xa_scan_pre_mark_ho(Mod), Instd, 0, StrictP);
                                                            false -> xa_scan_pre_metas_loop(al_cdr(Forms), Mod, Instd, 0, StrictP)
                                                        end
                                                    end
                                                end
                                            end;
                                        false -> xa_scan_pre_metas_loop(al_cdr(Forms), Mod, Instd, 0, StrictP)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Pre-pass populating struct/data metas, user-shadowed stdlib names, and `" ?has_gen"` before scanning signatures; the
%% defmacro expander's scratch sandbox compile (`xa-macro-scratch-caps`) drops the host's `--strict-types`.
xa_scan_pre_metas(Forms, Mod00) ->
    _Chk = xa_check_strict_notc_conflict(Mod00),
    Cspec = xa_cmod_caps(Mod00),
    Mod = case (al_truthy(xa_cmod_strict_types_p(Mod00)) andalso
        al_truthy(xa_cmod_sandbox_p(Mod00)) andalso
        (is_list(Cspec) andalso Cspec =/= []) andalso
        (al_car(Cspec) =:= 'xa-macro-scratch')) of
        true -> xa_cmod_set_cflags(Mod00, xa_cflags_drop_strict(xa_cmod_cflags(Mod00)));
        false -> Mod00
    end,
    StrictP = xa_cmod_strict_types_p(Mod),
    Mod0 = case al_truthy(StrictP) of
        true -> xa_scan_pre_mark_gen(Mod);
        false -> Mod
    end,
    xa_scan_pre_metas_loop(Forms, Mod0, nil, 0, StrictP).

%% Returns `cflags` with slot 8 (`strict-tc`) cleared, preserving slots 0..7 (`no-tc` and `pend` included).
xa_cflags_drop_strict(Cf) ->
    [
        xa_nth_safe(0, Cf),
        xa_nth_safe(1, Cf),
        xa_nth_safe(2, Cf),
        xa_nth_safe(3, Cf),
        xa_nth_safe(4, Cf),
        xa_nth_safe(5, Cf),
        xa_nth_safe(6, Cf),
        xa_nth_safe(7, Cf)
    ].

%% Full compiler scan entry point running pure/module/seeded-macro expansion before collecting functions and metadata.
xa_scan_top_loop_if(Forms, Mod, Ifm) ->
    _Pchk = xa_check_pure_syntax(Forms),
    _Nchk = xa_mod_chk_nested_modimp(Forms),
    Mforms = case al_truthy(xa_mod_has_forms_p(Forms)) of
        true -> xa_expand_modules_if(Forms, Ifm);
        false -> Forms
    end,
    Xforms = xa_expand_macros_seeded(Mforms, Ifm),
    xa_scan_top_raw(Xforms, xa_scan_pre_metas(Xforms, Mod)).

%% Whole-program compiler scan entry point expanding modules/macros and building the `xa-cmod` symbol/function tables.
xa_scan_top_loop(Forms, Mod) ->
    xa_scan_top_loop_if(Forms, Mod, nil).

%% Fast entry when FORMS is already the exact output of xa-prep-forms-opts /
%% xa-prep-forms-with (pure-syntax, nested-modimp,
%% module expansion, and macro expansion have already run).
xa_scan_top_loop_pre(Forms, Mod) ->
    xa_scan_top_raw(Forms, xa_scan_pre_metas(Forms, Mod)).

%% Walks already-expanded top-level forms to register functions, exports, FFI declarations, and top-level expressions in `xa-cmod`.
xa_scan_top_raw(Forms, Mod) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true ->
            V = al_cdr(al_cdr(al_cdr(Mod))),
            Ffi0 = xa_cmod_ffi(Mod),
            Mod0 = xa_cmod_with_v(
                Mod,
                al_put(al_put(al_put(V, 1, lists:reverse(al_at(V, 1))), 4, lists:reverse(al_at(V, 4))), 16, lists:reverse(al_at(V, 16)))
            ),
            Mod1 = case (is_list(Ffi0) andalso Ffi0 =/= []) of
                true -> xa_cmod_set_ffi(Mod0, al_cons(lists:reverse(al_car(Ffi0)), lists:reverse(al_cdr(Ffi0))));
                false -> Mod0
            end,
            xa_scan_finish_pending_contracts(Mod1);
        false ->
            Rw = xa_scan_cb_rewrite_top(al_car(Forms)),
            case (not al_null(al_cdr(Rw))) of
                true -> xa_scan_top_raw(al_cons(al_car(Rw), al_cdr(Forms)), xa_scan_cb_note(al_cdr(Rw), Mod));
                false ->
                    F = al_car(Forms),
                    Rem = al_cdr(Forms),
                    case ((is_list(F) andalso F =/= []) andalso
                        ((al_car(F) =:= '__xa_struct_meta') orelse
                            (al_car(F) =:= '__xa_type_meta') orelse
                            (al_car(F) =:= '__xa_mod_priv_meta') orelse
                            (al_car(F) =:= '__xa_std_begin') orelse
                            (al_car(F) =:= '__xa_std_end'))) of
                        true -> xa_scan_top_raw(Rem, Mod);
                        false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= '__xa_data_meta')) of
                            true -> xa_scan_top_raw(Rem, Mod);
                            false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= '__xa_mod_top')) of
                                true -> xa_scan_top_raw(al_cons(al_nth(2, F), Rem), Mod);
                                false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= defun)) of
                                    true -> xa_scan_defun(F, nil, Rem, Mod);
                                    false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= 'defun-local')) of
                                        true -> xa_scan_defun(F, true, Rem, Mod);
                                        false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= export)) of
                                            true -> xa_scan_export(al_cdr(F), Rem, Mod);
                                            false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= 'extern-c')) of
                                                true -> xa_scan_extern_c(F, Rem, Mod);
                                                false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= 'export-c')) of
                                                    true -> xa_scan_export_c(F, Rem, Mod);
                                                    false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= defvar)) of
                                                        true -> xa_scan_defvar(F, Rem, Mod);
                                                        false -> V_1 = al_cdr(al_cdr(al_cdr(Mod))),
                                                        Mod2 = xa_cmod_with_v(Mod, al_put(V_1, 4, al_cons(F, al_at(V_1, 4)))),
                                                        xa_scan_top_raw(Rem, Mod2)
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

%% Zero-allocation spine-walking step for `xa-scan-has-ffi-cb-p`, pushing only nested compound subforms.
xa_scan_ffi_cb_spine(E, Stk) ->
    case (is_list(E) andalso E =/= []) of
        true ->
            A = al_car(E),
            xa_scan_ffi_cb_spine(
                al_cdr(E),
                case (is_list(A) andalso A =/= []) of
                    true -> al_cons(A, Stk);
                    false -> Stk
                end
            );
        false -> xa_scan_has_ffi_cb_p(Stk)
    end.

%% Fast explicit-stack predicate testing whether any raw `(ffi-callback ...)` form occurs outside quoted data.
xa_scan_has_ffi_cb_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> xa_scan_has_ffi_cb_p(Rem);
                false ->
                    Hd = al_car(E),
                    case is_atom(Hd) of
                        true -> case ((Hd =:= quote) orelse (Hd =:= '__xa_vec_lit')) of
                            true -> xa_scan_has_ffi_cb_p(Rem);
                            false -> case (Hd =:= 'ffi-callback') of
                                true -> true;
                                false -> S = al_str(Hd),
                                N = al_len(S),
                                case ((N > 0) andalso al_truthy(xa_str_has_upper_p(S, 0, N))) of
                                    true ->
                                        Low = string:lowercase(S),
                                        case ((Low =:= "quote") orelse (Low =:= "__xa_vec_lit")) of
                                            true -> xa_scan_has_ffi_cb_p(Rem);
                                            false -> case (Low =:= "ffi-callback") of
                                                true -> true;
                                                false -> xa_scan_ffi_cb_spine(al_cdr(E), Rem)
                                            end
                                        end;
                                    false -> xa_scan_ffi_cb_spine(al_cdr(E), Rem)
                                end
                            end
                        end;
                        false -> case (is_list(Hd) andalso Hd =/= []) of
                            true -> xa_scan_ffi_cb_spine(al_cdr(E), al_cons(Hd, Rem));
                            false -> xa_scan_ffi_cb_spine(al_cdr(E), Rem)
                        end
                    end
            end
    end.

%% Rewrites raw `(ffi-callback ...)` forms in the code of top-level form `f` into opaque `__xa_ffi_cb` forms,
%% returning `(new-form . callback-target-names)` (names nil when nothing was rewritten).
xa_scan_cb_rewrite_top(F) ->
    case al_null((is_list(F) andalso F =/= [])) of
        true -> [F];
        false -> case (((al_car(F) =:= defun) orelse (al_car(F) =:= 'defun-local')) andalso
            al_pairp(al_cdr(F)) andalso
            al_pairp(al_cdr(al_cdr(F)))) of
            true -> Bd = al_cdr(al_cdr(al_cdr(F))),
            case al_null(xa_scan_has_ffi_cb_p(Bd)) of
                true -> [F];
                false ->
                    R = xa_ffi_cb_rewrite_body(Bd),
                    case al_null(al_cdr(R)) of
                        true -> [F];
                        false -> al_cons([al_car(F) | [al_nth(1, F) | al_cons(al_nth(2, F), al_car(R))]], al_cdr(R))
                    end
            end;
            false -> case ((al_car(F) =:= 'extern-c') orelse
                (al_car(F) =:= 'export-c') orelse
                (al_car(F) =:= export) orelse
                (al_car(F) =:= '__xa_struct_meta') orelse
                (al_car(F) =:= '__xa_type_meta') orelse
                (al_car(F) =:= '__xa_data_meta') orelse
                (al_car(F) =:= '__xa_mod_priv_meta') orelse
                (al_car(F) =:= '__xa_std_begin') orelse
                (al_car(F) =:= '__xa_std_end')) of
                true -> [F];
                false -> case (al_car(F) =:= '__xa_mod_top') of
                    true -> [F];
                    false -> case al_null(xa_scan_has_ffi_cb_p([F])) of
                        true -> [F];
                        false ->
                            R_1 = xa_ffi_cb_rewrite_body([F]),
                            case al_null(al_cdr(R_1)) of
                                true -> [F];
                                false -> al_cons(al_car(al_car(R_1)), al_cdr(R_1))
                            end
                    end
                end
            end
        end
    end.

%% Records callback target functions as export roots (kept by tree shaking, excluded from closed-world rewrites)
%% and sets the `" ?ffi_cb_used"` marker in `stypes` so callback collection can skip callback-free modules.
xa_scan_cb_note(Afns, Mod) ->
    V = al_cdr(al_cdr(al_cdr(Mod))),
    Mod1 = xa_cmod_with_v(Mod, al_put(V, 16, xa_rev_prepend(Afns, al_at(V, 16)))),
    Tt = xa_cmod_typtbl(Mod1),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    xa_cmod_set_typtbl(Mod1, [Ft, xa_sb_put(" ?ffi_cb_used", true, St)]).

%% Maps FFI parameter descriptors `((name . ffi-ty) ...)` into normalized gradual parameter types for `ftypes`.
xa_scan_ffi_param_norms(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_scan_ffi_param_norms(al_cdr(Ps), al_cons(xa_ffi_type_to_alien_norm(al_cdr(al_car(Ps))), Acc))
    end.

%% Parses and registers a top-level `(extern-c ...)` declaration in `xa-cmod`'s FFI list, `ftypes`, and `stypes`.
xa_scan_extern_c(F, Rem, Mod) ->
    Decl = xa_ffi_parse_extern(F),
    Anm = xa_ffi_ext_alien_name(Decl),
    Ps = xa_ffi_ext_params(Decl),
    Rty = xa_ffi_ext_ret(Decl),
    Ffi0 = xa_cmod_ffi(Mod),
    Exts0 = case (is_list(Ffi0) andalso Ffi0 =/= []) of
        true -> al_car(Ffi0);
        false -> nil
    end,
    Exps0 = case (is_list(Ffi0) andalso Ffi0 =/= []) of
        true -> al_cdr(Ffi0);
        false -> nil
    end,
    Mod1 = xa_cmod_set_ffi(Mod, al_cons(al_cons(Decl, Exts0), Exps0)),
    Pnorms = xa_scan_ffi_param_norms(Ps, nil),
    Rnorm = xa_ffi_type_to_alien_norm(Rty),
    Mod2 = xa_scan_record_fntype(Anm, Pnorms, Rnorm, true, Mod1),
    Tt = xa_cmod_typtbl(Mod2),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    _Th1 = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    _Th2 = xa_sb_put(" ?has_extern_c", true, _Th1),
    _Th3 = xa_sb_put((" ?extern_c:" ++ Anm), true, _Th2),
    _Th4 = [Ft, _Th3],
    _Th5 = xa_cmod_set_typtbl(Mod2, _Th4),
    xa_scan_top_raw(Rem, _Th5).

%% Parses and registers a top-level `(export-c ...)` declaration in `xa-cmod`'s FFI list and export roots.
xa_scan_export_c(F, Rem, Mod) ->
    Decl = xa_ffi_parse_export(F),
    Afn = xa_ffi_exp_alien_fn(Decl),
    Ffi0 = xa_cmod_ffi(Mod),
    Exts0 = case (is_list(Ffi0) andalso Ffi0 =/= []) of
        true -> al_car(Ffi0);
        false -> nil
    end,
    Exps0 = case (is_list(Ffi0) andalso Ffi0 =/= []) of
        true -> al_cdr(Ffi0);
        false -> nil
    end,
    Mod1 = xa_cmod_set_ffi(Mod, [Exts0 | al_cons(Decl, Exps0)]),
    V = al_cdr(al_cdr(al_cdr(Mod1))),
    Mod2 = xa_cmod_with_v(Mod1, al_put(V, 16, al_cons(Afn, al_at(V, 16)))),
    xa_scan_top_raw(Rem, Mod2).

%% Maps each ADT variant's integer discriminant tag under `"datatag:<tag>"` in `stypes` for type inference.
xa_scan_data_put_tags(Vmeta, Tkey, St) ->
    case (Vmeta =:= nil orelse Vmeta =:= []) of
        true -> St;
        false ->
            Tagk = al_nth(1, al_car(Vmeta)),
            xa_scan_data_put_tags(al_cdr(Vmeta), Tkey, xa_sb_put(("datatag:" ++ al_str(Tagk)), Tkey, St))
    end.

%% Appends symbols from an `(export ...)` form into `xa-cmod`'s export list (slot 16).
xa_scan_export(Syms, Rem, Mod) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> xa_scan_top_raw(Rem, Mod);
        false ->
            Sname = al_str(al_car(Syms)),
            V = al_cdr(al_cdr(al_cdr(Mod))),
            Mod2 = xa_cmod_with_v(Mod, al_put(V, 16, al_cons(Sname, al_at(V, 16)))),
            xa_scan_export(al_cdr(Syms), Rem, Mod2)
    end.

%% Parses bare, typed `(x T)`, and refined `(x T pred)` `defun` parameters under an optional function `tpset`
%% into names, normalized types, preds, and raw types.
xa_parse_typed_params_tp(Ps, Stypes, Tpset, Nacc, Tacc, Reqacc, Rawacc, Hastyp) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [lists:reverse(Nacc), lists:reverse(Tacc), Hastyp, lists:reverse(Reqacc), lists:reverse(Rawacc)];
        false ->
            P = al_car(Ps),
            case (is_list(P) andalso P =/= []) of
                true -> case (al_null(xa_proper_list_p(P)) orelse
                    al_null(is_atom(al_car(P))) orelse
                    al_null(al_pairp(al_cdr(P)))) of
                    true -> error("Invalid parameter specification");
                    false ->
                        Nm = al_car(P),
                        Rawt = al_nth(1, P),
                        _Vchk = xa_chk_not_values_type(Rawt),
                        Tp = xa_norm_type_val_in(Rawt, Stypes, true, Tpset, true),
                        Tl2 = al_cdr(al_cdr(P)),
                        case (Tl2 =:= nil orelse Tl2 =:= []) of
                            true -> xa_parse_typed_params_tp(
                                al_cdr(Ps),
                                Stypes,
                                Tpset,
                                al_cons(Nm, Nacc),
                                al_cons(Tp, Tacc),
                                Reqacc,
                                al_cons(Rawt, Rawacc),
                                case Hastyp of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not (Tp =:= 0)) end
                            );
                            false -> case ((is_list(Tl2) andalso Tl2 =/= []) andalso al_null(al_cdr(Tl2))) of
                                true -> xa_parse_typed_params_tp(
                                    al_cdr(Ps),
                                    Stypes,
                                    Tpset,
                                    al_cons(Nm, Nacc),
                                    al_cons(Tp, Tacc),
                                    al_cons(al_car(Tl2), Reqacc),
                                    al_cons(Rawt, Rawacc),
                                    case Hastyp of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (not (Tp =:= 0)) end
                                );
                                false -> error("Invalid parameter specification")
                            end
                        end
                end;
                false -> case al_truthy(xa_rest_marker_p(P)) of
                    true -> _Rok = xa_chk_rest_tail_type(al_cdr(Ps)),
                    xa_parse_typed_params_tp(al_cdr(Ps), Stypes, Tpset, Nacc, Tacc, Reqacc, Rawacc, Hastyp);
                    false -> xa_parse_typed_params_tp(
                        al_cdr(Ps),
                        Stypes,
                        Tpset,
                        al_cons(P, Nacc),
                        al_cons(0, Tacc),
                        Reqacc,
                        al_cons(nil, Rawacc),
                        Hastyp
                    )
                end
            end
    end.

%% Stores or clears a function's normalized `(param-types . ret-type)` signature in `xa-cmod`'s gradual type table.
xa_scan_record_fntype(Fname, Ptypes, Rtype, Hastyp, Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    case (al_truthy(Hastyp) orelse (not (Rtype =:= 0))) of
        true -> xa_cmod_set_typtbl(Mod, [xa_sb_put(Fname, al_cons(Ptypes, Rtype), Ft), St]);
        false -> case ((not (Ft =:= nil orelse Ft =:= [])) andalso (not al_null(xa_sb_get(Fname, Ft)))) of
            true -> xa_cmod_set_typtbl(Mod, [xa_sb_put(Fname, al_cons(Ptypes, 0), Ft), St]);
            false -> Mod
        end
    end.

%% Records the 0-based `&rest` marker position of a variadic function under `" ?rest:<name>"` and marks
%% `" ?has_gen"` so its raw signature is kept and the precise checker drives its call sites, plus
%% `" ?has_rest"` so `xa-rest-any-p` lets every later `&rest` lookup run. A later non-variadic
%% redefinition of the same name clears the entry instead of leaving the stale one behind, so the
%% redefinition's call sites stop packing a rest list the new parameter list has no slot for.
xa_scan_record_rest(Fname, Rawps, Mod) ->
    Ridx = xa_rest_marker_idx(Rawps, 0),
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    case (Ridx >= 0) of
        true -> _Th1 = St,
        _Th2 = xa_sb_put((" ?rest:" ++ Fname), Ridx, _Th1),
        _Th3 = xa_sb_put(" ?has_gen", true, _Th2),
        _Th4 = xa_sb_put(" ?has_rest", true, _Th3),
        _Th5 = [Ft, _Th4],
        xa_cmod_set_typtbl(Mod, _Th5);
        false -> case (al_truthy(xa_rest_any_p(St)) andalso al_truthy(xa_sb_has_p((" ?rest:" ++ Fname), St))) of
            true -> xa_cmod_set_typtbl(Mod, [Ft, maps:remove((" ?rest:" ++ Fname), St)]);
            false -> Mod
        end
    end.

%% True when a module's struct table may hold a `" ?rest:<name>"` entry: the scanner recorded a variadic
%% definition (`" ?has_rest"`) or an imported variadic sibling was registered (`" ?rest_ext"`). Without either,
%% the `&rest` lookups are skipped, so a module without `&rest` builds no `" ?rest:"` key strings at all.
xa_rest_any_p(St) ->
    case xa_sb_has_p(" ?has_rest", St) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_sb_has_p(" ?rest_ext", St)
    end.

%% Records un-erased raw parameter/return types under `" ?gfn:<name>"` when the module defines generic structs, ADTs, or functions.
xa_scan_record_raw_fntype(Fname, Rawptypes, Rawrtype, Hasret, Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    case ((St =:= nil orelse St =:= []) orelse al_null(xa_sb_get(" ?has_gen", St))) of
        true -> Mod;
        false ->
            Nst = xa_sb_put(
                (" ?gfn:" ++ Fname),
                al_cons(Rawptypes, case al_truthy(Hasret) of
                    true -> Rawrtype;
                    false -> nil
                end),
                St
            ),
            xa_cmod_set_typtbl(Mod, [Ft, Nst])
    end.

%% Records explicit function-level type parameters under `" ?gfntp:<name>"` and marks `" ?has_gen"` in `stypes`.
xa_scan_record_fntparams(Fname, Fntparams, Mod) ->
    case (Fntparams =:= nil orelse Fntparams =:= []) of
        true -> Mod;
        false ->
            Tt = xa_cmod_typtbl(Mod),
            Ft = case (Tt =:= nil orelse Tt =:= []) of
                true -> nil;
                false -> al_car(Tt)
            end,
            _Th1 = case (Tt =:= nil orelse Tt =:= []) of
                true -> nil;
                false -> al_car(al_cdr(Tt))
            end,
            _Th2 = xa_sb_put((" ?gfntp:" ++ Fname), Fntparams, _Th1),
            _Th3 = xa_sb_put(" ?has_gen", true, _Th2),
            _Th4 = [Ft, _Th3],
            xa_cmod_set_typtbl(Mod, _Th4)
    end.

%% Extracts per-parameter `!T` uniqueness base types from a `defun` parameter list for affine ownership checking.
xa_parse_param_uniques(Ps, Uacc, Hasu) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> al_cons(lists:reverse(Uacc), Hasu);
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P))) of
                true ->
                    Rawt = al_nth(1, P),
                    case al_truthy(xa_type_is_unique_p(Rawt)) of
                        true -> xa_parse_param_uniques(al_cdr(Ps), al_cons(xa_type_unique_base(Rawt), Uacc), true);
                        false -> xa_parse_param_uniques(al_cdr(Ps), al_cons(nil, Uacc), Hasu)
                    end;
                false -> xa_parse_param_uniques(al_cdr(Ps), al_cons(nil, Uacc), Hasu)
            end
    end.

%% Records a function's uniqueness signature in `utbl` (marking `?has_uniq` when used) and its capability
%% spec in `fncaps`.
xa_scan_record_fnmeta(Fname, Paramu, Runiq, Cspec, Mod) ->
    Haspu = al_car(Paramu),
    Hasu = case Haspu of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not (Runiq =:= nil orelse Runiq =:= []))
    end,
    Uval = case al_truthy(Hasu) of
        true -> al_cons(al_cdr(Paramu), Runiq);
        false -> nil
    end,
    Ut0 = xa_sb_put(Fname, Uval, xa_cmod_utbl(Mod)),
    Low = string:lowercase(Fname),
    Ut1 = case (Low =:= Fname) of
        true -> Ut0;
        false -> xa_sb_put(Low, Uval, Ut0)
    end,
    Ut2 = case al_truthy(xa_sb_has_p(" ?saw_fnmeta", Ut1)) of
        true -> Ut1;
        false -> xa_sb_put(" ?saw_fnmeta", true, Ut1)
    end,
    Ut3 = case (al_truthy(Hasu) andalso al_null(xa_sb_has_p(" ?has_uniq", Ut2))) of
        true -> xa_sb_put(" ?has_uniq", true, Ut2);
        false -> Ut2
    end,
    Ut4 = case al_truthy(Haspu) of
        true -> xa_sb_put(" ?uq_pfns", al_cons(Fname, xa_sb_get_val(" ?uq_pfns", Ut3)), Ut3);
        false -> Ut3
    end,
    Mod1 = xa_cmod_set_utbl(Mod, Ut4),
    xa_cmod_set_fncaps(Mod1, xa_sb_put(Fname, Cspec, xa_cmod_fncaps(Mod1))).

%% The inferred type describes the primary value independently of its arity.
%% Returns the declared multi-value return count for a function from `cflags` slot 5, or nil if single/undeclared.
xa_cmod_declared_retcnt(Fname, Mod) ->
    xa_sb_get_val(Fname, xa_nth_safe(5, xa_cmod_cflags(Mod))).

%% Explicit-stack validator checking that every `(fn (A ...) R eff)` and effect-list type argument inside `stk`
%% only references effect variables declared in `effset`.
xa_validate_fn_type_effs(Stk, Effset) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case ((is_list(X) andalso X =/= []) andalso
                al_truthy(xa_proper_list_p(X)) andalso
                is_atom(al_car(X))) of
                true ->
                    Hs = string:lowercase(al_str(al_car(X))),
                    Args = al_cdr(X),
                    case ((Hs =:= "fn") andalso
                        (xa_list_len(Args) =:= 3) andalso
                        al_truthy(xa_proper_list_p(al_car(Args)))) of
                        true -> _Eok = xa_parse_fn_type_eff(al_nth(2, Args), Effset, true),
                        xa_validate_fn_type_effs(xa_rev_prepend(al_car(Args), al_cons(al_nth(1, Args), Rem)), Effset);
                        false -> case ((Hs =:= "fn") andalso
                            (xa_list_len(Args) =:= 2) andalso
                            al_truthy(xa_proper_list_p(al_car(Args)))) of
                            true -> xa_validate_fn_type_effs(xa_rev_prepend(al_car(Args), al_cons(al_nth(1, Args), Rem)), Effset);
                            false -> case al_truthy(xa_eff_list_targ_p(X)) of
                                true -> _Eok_1 = xa_parse_fn_type_eff(X, Effset, true),
                                xa_validate_fn_type_effs(Rem, Effset);
                                false -> xa_validate_fn_type_effs(xa_rev_prepend(Args, Rem), Effset)
                            end
                        end
                    end;
                false ->
                    Ev = xa_eff_token_name(X),
                    case (is_list(Ev) andalso
                        ((Effset =:= nil orelse Effset =:= []) orelse al_null(xa_sb_has_p(Ev, Effset)))) of
                        true -> error(("Capability error: undeclared effect variable !" ++ Ev));
                        false -> xa_validate_fn_type_effs(Rem, Effset)
                    end
            end
    end.

%% Validates that a `struct`/`data`/`type` body only mentions effect variables its header declares,
%% rejecting a stray `!e` in a field, variant, or alias type with the same error a `def` signature raises.
xa_validate_tdecl_effs(Rawts, Effparams) ->
    xa_validate_fn_type_effs(
        Rawts,
        case (Effparams =:= nil orelse Effparams =:= []) of
            true -> nil;
            false -> xa_str_list_to_avl(Effparams, nil)
        end
    ).

%% Records function-level effect parameters (` ?gfneff:`) and declared effect-var caps (` ?fneffdecl:`) in `stypes`.
xa_scan_record_fneff(Fname, Fneffparams, Fneffdecl, Mod) ->
    case ((Fneffparams =:= nil orelse Fneffparams =:= []) andalso
        (Fneffdecl =:= nil orelse Fneffdecl =:= [])) of
        true -> Mod;
        false ->
            Tt = xa_cmod_typtbl(Mod),
            Ft = case (Tt =:= nil orelse Tt =:= []) of
                true -> nil;
                false -> al_car(Tt)
            end,
            St0 = case (Tt =:= nil orelse Tt =:= []) of
                true -> nil;
                false -> al_car(al_cdr(Tt))
            end,
            St1 = case (Fneffparams =:= nil orelse Fneffparams =:= []) of
                true -> St0;
                false -> xa_sb_put(" ?has_gen", true, xa_sb_put((" ?gfneff:" ++ Fname), Fneffparams, St0))
            end,
            St2 = case (Fneffdecl =:= nil orelse Fneffdecl =:= []) of
                true -> St1;
                false -> xa_sb_put(" ?has_fneffdecl", true, xa_sb_put((" ?fneffdecl:" ++ Fname), Fneffdecl, St1))
            end,
            xa_cmod_set_typtbl(Mod, [Ft, St2])
    end.

%% Records raw parameter and return type annotations under `" ?ffi_raw:<name>"` in `stypes` for exact `export-c` checking.
xa_scan_record_ffi_raw_fntype(Fname, Rawptypes, Rawrtype, Hasret, Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    _Th1 = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    _Th2 = xa_sb_put(
        (" ?ffi_raw:" ++ Fname),
        al_cons(Rawptypes, case al_truthy(Hasret) of
            true -> Rawrtype;
            false -> nil
        end),
        _Th1
    ),
    _Th3 = [Ft, _Th2],
    xa_cmod_set_typtbl(Mod, _Th3).

%% Records a function's declared `values` return arity in `cflags` slot 5 while preserving slots 6..9 (`no-tc`, `pend`, `strict-tc`, `mt-opts`).
xa_scan_record_declared_retcnt(Fname, Hasret, Rawret, Mod) ->
    Cf = xa_cmod_cflags(Mod),
    Declared = xa_nth_safe(5, Cf),
    Pend = xa_nth_safe(7, Cf),
    Strict = xa_nth_safe(8, Cf),
    Mt = xa_nth_safe(9, Cf),
    case ((Hasret =:= nil orelse Hasret =:= []) andalso (not al_truthy(xa_sb_has_p(Fname, Declared)))) of
        true -> Mod;
        false ->
            Arity = case al_truthy(Hasret) of
                true -> xa_air_l_ret_count_from_type(Rawret);
                false -> nil
            end,
            Updated = xa_sb_put(Fname, Arity, Declared),
            Ncf = case (not (Mt =:= nil orelse Mt =:= [])) of
                true -> [
                    xa_nth_safe(0, Cf),
                    xa_nth_safe(1, Cf),
                    xa_nth_safe(2, Cf),
                    xa_nth_safe(3, Cf),
                    nil,
                    Updated,
                    xa_nth_safe(6, Cf),
                    Pend,
                    Strict,
                    Mt
                ];
                false -> case (not (Strict =:= nil orelse Strict =:= [])) of
                    true -> [
                        xa_nth_safe(0, Cf),
                        xa_nth_safe(1, Cf),
                        xa_nth_safe(2, Cf),
                        xa_nth_safe(3, Cf),
                        nil,
                        Updated,
                        xa_nth_safe(6, Cf),
                        Pend,
                        Strict
                    ];
                    false -> case (not (Pend =:= nil orelse Pend =:= [])) of
                        true -> [
                            xa_nth_safe(0, Cf),
                            xa_nth_safe(1, Cf),
                            xa_nth_safe(2, Cf),
                            xa_nth_safe(3, Cf),
                            nil,
                            Updated,
                            xa_nth_safe(6, Cf),
                            Pend
                        ];
                        false -> [
                            xa_nth_safe(0, Cf),
                            xa_nth_safe(1, Cf),
                            xa_nth_safe(2, Cf),
                            xa_nth_safe(3, Cf),
                            nil,
                            Updated,
                            xa_nth_safe(6, Cf)
                        ]
                    end
                end
            end,
            xa_cmod_set_cflags(Mod, Ncf)
    end.

%% Records or clears a deferred multi-value `ensures` contract spec in `cflags` slot 7 while preserving slots 8..9 (`strict-tc`, `mt-opts`).
xa_scan_record_pending_contract(Fname, Spec, Mod) ->
    Cf = xa_cmod_cflags(Mod),
    Pend = xa_nth_safe(7, Cf),
    Strict = xa_nth_safe(8, Cf),
    Mt = xa_nth_safe(9, Cf),
    case ((Spec =:= nil orelse Spec =:= []) andalso
        ((Pend =:= nil orelse Pend =:= []) orelse (not al_truthy(xa_sb_has_p(Fname, Pend))))) of
        true -> Mod;
        false ->
            Updated = xa_sb_put(Fname, Spec, Pend),
            xa_cmod_set_cflags(
                Mod,
                case (not (Mt =:= nil orelse Mt =:= [])) of
                    true -> [
                        xa_nth_safe(0, Cf),
                        xa_nth_safe(1, Cf),
                        xa_nth_safe(2, Cf),
                        xa_nth_safe(3, Cf),
                        xa_nth_safe(4, Cf),
                        xa_nth_safe(5, Cf),
                        xa_nth_safe(6, Cf),
                        Updated,
                        Strict,
                        Mt
                    ];
                    false -> case (not (Strict =:= nil orelse Strict =:= [])) of
                        true -> [
                            xa_nth_safe(0, Cf),
                            xa_nth_safe(1, Cf),
                            xa_nth_safe(2, Cf),
                            xa_nth_safe(3, Cf),
                            xa_nth_safe(4, Cf),
                            xa_nth_safe(5, Cf),
                            xa_nth_safe(6, Cf),
                            Updated,
                            Strict
                        ];
                        false -> [
                            xa_nth_safe(0, Cf),
                            xa_nth_safe(1, Cf),
                            xa_nth_safe(2, Cf),
                            xa_nth_safe(3, Cf),
                            xa_nth_safe(4, Cf),
                            xa_nth_safe(5, Cf),
                            xa_nth_safe(6, Cf),
                            Updated
                        ]
                    end
                end
            )
    end.

%% Builds AIR return-arity definition records from scanned module functions for deferred multi-value contract wrapping.
xa_contract_retcnt_defs(Names, Funs, Declarations, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Name = al_car(Names),
            Fn = xa_sb_get_val(Name, Funs),
            Body = al_nth(3, Fn),
            ExternP = (Body =:= nil orelse Body =:= []),
            Params = xa_param_names_list(al_nth(2, Fn), nil),
            ScalarP = (xa_sb_get_val(Name, Declarations) =:= 1),
            Arity = case (al_truthy(ExternP) andalso (not al_truthy(ScalarP))) of
                true -> -1;
                false -> 1
            end,
            Item = [
                Name,
                nil,
                Arity,
                0,
                Body,
                nil,
                nil,
                nil,
                case ExternP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ScalarP end,
                Params
            ],
            xa_contract_retcnt_defs(al_cdr(Names), Funs, Declarations, al_cons(Item, Acc))
    end.

%% Wrap deferred `ensures` after all ownership signatures and return counts are known.
xa_wrap_pending_contracts_loop(Names, Pend, Counts, Declarations, State, Funs) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Funs;
        false ->
            Fname = al_car(Names),
            Spec = xa_sb_get_val(Fname, Pend),
            case (Spec =:= nil orelse Spec =:= []) of
                true -> xa_wrap_pending_contracts_loop(al_cdr(Names), Pend, Counts, Declarations, State, Funs);
                false ->
                    Frec = xa_sb_get_val(Fname, Funs),
                    Params = al_nth(2, Frec),
                    RealBody = al_nth(3, Frec),
                    Decl = xa_sb_get_val(Fname, Declarations),
                    InfRc = xa_air_l_retcnt_capacity(xa_air_l_infer_fn_retcnt(RealBody, xa_param_names_list(Params, nil), Counts)),
                    Retcnt = case (Decl =:= 1) of
                        true -> 1;
                        false -> case ((not (Decl =:= nil orelse Decl =:= [])) andalso (Decl > InfRc)) of
                            true -> Decl;
                            false -> InfRc
                        end
                    end,
                    Enss = al_nth(1, Spec),
                    Results = xa_contract_result_names(
                        case (Retcnt > 8) of
                            true -> 8;
                            false -> Retcnt
                        end,
                        0,
                        nil
                    ),
                    Copies = xa_cc_copy_binds(Fname, Params, al_nth(3, Spec), Enss, RealBody, Results, State),
                    Wbody = xa_wrap_contracts_mv_uq(
                        Fname,
                        al_nth(0, Spec),
                        Enss,
                        al_nth(2, Spec),
                        RealBody,
                        Retcnt,
                        Copies,
                        al_nth(4, Spec)
                    ),
                    Nfrec = [al_nth(0, Frec), al_nth(1, Frec), Params, Wbody],
                    xa_wrap_pending_contracts_loop(
                        al_cdr(Names),
                        Pend,
                        Counts,
                        Declarations,
                        State,
                        xa_sb_put(Fname, Nfrec, Funs)
                    )
            end
    end.

%% Wraps deferred `ensures` contracts once all module functions and return declarations are scanned, clearing slot 7 and preserving slot 8 (`strict-tc`).
xa_scan_finish_pending_contracts(Mod) ->
    Cf = xa_cmod_cflags(Mod),
    Pend = xa_nth_safe(7, Cf),
    Strict = xa_nth_safe(8, Cf),
    case (Pend =:= nil orelse Pend =:= []) of
        true -> Mod;
        false ->
            Funs = xa_cmod_xcmfuns(Mod),
            Names = xa_cmod_xcmfunord(Mod),
            Declarations = xa_nth_safe(5, Cf),
            Defs = xa_contract_retcnt_defs(Names, Funs, Declarations, nil),
            Seed = xa_air_l_fnsigs_to_retmap_defs(Defs, #{}),
            Counts = xa_air_l_retcnt_fp_loop(Defs, Seed, al_wrap((xa_list_len(Defs) + 2))),
            Globs = xa_cmod_xcmglobs(Mod),
            Utbl = xa_uq_build_tbl(Funs, xa_cmod_utbl(Mod), Globs),
            Stypes = al_nth(1, xa_cmod_typtbl(Mod)),
            Nfuns = xa_wrap_pending_contracts_loop(Names, Pend, Counts, Declarations, [Funs, Utbl, Globs, Stypes], Funs),
            V = al_cdr(al_cdr(al_cdr(Mod))),
            Mod1 = xa_cmod_with_v(Mod, al_put(V, 0, Nfuns)),
            xa_cmod_set_cflags(
                Mod1,
                case (not (Strict =:= nil orelse Strict =:= [])) of
                    true ->
                        [
                            xa_nth_safe(0, Cf),
                            xa_nth_safe(1, Cf),
                            xa_nth_safe(2, Cf),
                            xa_nth_safe(3, Cf),
                            xa_nth_safe(4, Cf),
                            Declarations,
                            xa_nth_safe(6, Cf),
                            nil,
                            Strict
                        ];
                    false ->
                        [
                            xa_nth_safe(0, Cf),
                            xa_nth_safe(1, Cf),
                            xa_nth_safe(2, Cf),
                            xa_nth_safe(3, Cf),
                            xa_nth_safe(4, Cf),
                            Declarations,
                            xa_nth_safe(6, Cf)
                        ]
                end
            )
    end.

%% Records pre-`-O2` compiler-generated raw-i64 struct accessors and constructors/updaters in `stypes` so
%% downstream `-O2` body rewrites on user wrapper functions never drop 61-bit `i64` runtime guards.
xa_scan_record_raw_i64_fn(Fname, Body, Rtype, Mod) ->
    Isref = xa_typ_body_is_raw_i64_ref_p(Body),
    Isctor = case (not al_truthy(Isref)) of
        true ->
            case al_truthy(xa_typ_struct_all_i64_p(Rtype, Mod)) of
                true ->
                    xa_typ_body_is_raw_i64_ctor_p(Body);
                false -> nil
            end;
        false -> nil
    end,
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St0 = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    Rk = (" ?ri64ref:" ++ Fname),
    Ck = (" ?ri64ctor:" ++ Fname),
    case (al_truthy(Isref) orelse al_truthy(Isctor)) of
        true -> _Th1 = St0,
        _Th2 = xa_sb_put(" ?ri64_tracked", true, _Th1),
        _Th3 = xa_sb_put(
            Rk,
            case al_truthy(Isref) of
                true -> true;
                false -> nil
            end,
            _Th2
        ),
        _Th4 = xa_sb_put(
            Ck,
            case al_truthy(Isctor) of
                true -> true;
                false -> nil
            end,
            _Th3
        ),
        _Th5 = [Ft, _Th4],
        xa_cmod_set_typtbl(Mod, _Th5);
        false -> case ((not (St0 =:= nil orelse St0 =:= [])) andalso
            (al_truthy(xa_sb_has_p(Rk, St0)) orelse al_truthy(xa_sb_has_p(Ck, St0)))) of
            true -> St1 = case al_truthy(xa_sb_has_p(Rk, St0)) of
                true -> xa_sb_put(Rk, nil, St0);
                false -> St0
            end,
            St2 = case al_truthy(xa_sb_has_p(Ck, St1)) of
                true -> xa_sb_put(Ck, nil, St1);
                false -> St1
            end,
            xa_cmod_set_typtbl(Mod, [Ft, St2]);
            false -> Mod
        end
    end.

%% True when list `xs` contains at least one non-nil element (e.g. a raw parameter type normalizing to `any`).
xa_list_has_nonnil_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (not al_null(al_car(Xs))) of
            true -> true;
            false -> xa_list_has_nonnil_p(al_cdr(Xs))
        end
    end.

%% Register a function after validating its name, parameters, contracts, and capabilities.
xa_scan_defun(F, Isloc, Rem, Mod) ->
    Hdr = al_nth(1, F),
    Isgenfn = (is_list(Hdr) andalso Hdr =/= []),
    Hinfo = case al_truthy(Isgenfn) of
        true -> xa_parse_fn_hdr(Hdr, "Function error");
        false -> nil
    end,
    Fname = case al_truthy(Isgenfn) of
        true -> al_str(al_car(Hdr));
        false -> al_str(Hdr)
    end,
    _Fok = case ((al_len(Fname) =:= 12) andalso (string:lowercase(Fname) =:= "ffi-callback")) of
        true -> error("Cannot define ffi-callback: it is a reserved form");
        false -> true
    end,
    Fntparams = case al_truthy(Isgenfn) of
        true -> al_nth(2, Hinfo);
        false -> nil
    end,
    Fneffparams = case al_truthy(Isgenfn) of
        true -> al_nth(3, Hinfo);
        false -> nil
    end,
    Fntpset = case (Fntparams =:= nil orelse Fntparams =:= []) of
        true -> nil;
        false -> xa_str_list_to_avl(Fntparams, nil)
    end,
    Fneffset = case (Fneffparams =:= nil orelse Fneffparams =:= []) of
        true -> nil;
        false -> xa_str_list_to_avl(Fneffparams, nil)
    end,
    _Sbok = case al_truthy(xa_cmod_sandbox_p(Mod)) of
        true ->
            Low = string:lowercase(Fname),
            case ((al_len(Low) >= 5) andalso (al_sub(Low, 0, 5) =:= "__xa_")) of
                true -> error("Sandbox forbids redefining stdlib/internal functions");
                false -> case ((al_len(Low) >= 7) andalso
                    ((al_sub(Low, 0, 7) =:= "xa-std-") orelse
                        ((al_len(Low) >= 8) andalso (al_sub(Low, 0, 8) =:= "xa-pvec-"))) andalso
                    (not al_null(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))))) of
                    true -> error("Sandbox forbids redefining stdlib/internal functions");
                    false -> true
                end
            end;
        false -> true
    end,
    Tt0 = xa_cmod_typtbl(Mod),
    Stypes = case (Tt0 =:= nil orelse Tt0 =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt0))
    end,
    Pr = xa_parse_typed_params_tp(al_nth(2, F), Stypes, Fntpset, nil, nil, nil, nil, nil),
    Pu = xa_parse_param_uniques(al_nth(2, F), nil, nil),
    Params = al_car(Pr),
    Ptypes = al_nth(1, Pr),
    Hastyp = al_nth(2, Pr),
    Preqs = al_nth(3, Pr),
    Rawptypes = al_nth(4, Pr),
    Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
    Retsp = case al_truthy(al_car(Sig)) of
        true -> xa_split_ret_refinement_tp(al_nth(1, Sig), Stypes, true, Fntpset);
        false -> [nil]
    end,
    Rawret = al_car(Retsp),
    Retpred = al_cdr(Retsp),
    Rtype = case al_truthy(al_car(Sig)) of
        true -> xa_norm_type_val_in(Rawret, Stypes, true, Fntpset, true);
        false -> 0
    end,
    _Effok = case (al_truthy(Hastyp) orelse
        al_truthy(al_car(Sig)) orelse
        al_truthy(xa_list_has_nonnil_p(Rawptypes))) of
        true ->
            xa_validate_fn_type_effs(
                case al_truthy(al_car(Sig)) of
                    true -> al_cons(Rawret, Rawptypes);
                    false -> Rawptypes
                end,
                Fneffset
            );
        false -> true
    end,
    Runiq = case (al_truthy(al_car(Sig)) andalso al_truthy(xa_type_is_unique_p(Rawret))) of
        true -> xa_type_unique_base(Rawret);
        false -> nil
    end,
    Cres = case al_truthy(al_nth(2, Sig)) of
        true -> xa_parse_fn_cap_spec_in(al_nth(3, Sig), Fneffset);
        false -> nil
    end,
    Cspec = case (Cres =:= nil orelse Cres =:= []) of
        true -> nil;
        false -> al_nth(0, Cres)
    end,
    Fneffdecl = case (Cres =:= nil orelse Cres =:= []) of
        true -> nil;
        false -> al_nth(1, Cres)
    end,
    Cr = xa_split_defun_contracts(al_nth(4, Sig), nil, nil, nil),
    Reqs = xa_append_fast(Preqs, al_car(Cr)),
    Enss = case (Retpred =:= nil orelse Retpred =:= []) of
        true -> al_nth(1, Cr);
        false -> al_cons(Retpred, al_nth(1, Cr))
    end,
    Decs = al_nth(2, Cr),
    RealBody = al_nth(3, Cr),
    Hascon = ((not (Reqs =:= nil orelse Reqs =:= [])) orelse
        (not (Enss =:= nil orelse Enss =:= [])) orelse
        (not (Decs =:= nil orelse Decs =:= []))),
    DeclRc = case al_truthy(al_car(Sig)) of
        true -> xa_air_l_ret_count_from_type(Rawret);
        false -> nil
    end,
    Puniq = case al_truthy(al_cdr(Pu)) of
        true -> al_car(Pu);
        false -> nil
    end,
    DeferEns = case al_truthy(xa_cmod_contracts_p(Mod)) of
        true ->
            case (not (Enss =:= nil orelse Enss =:= [])) of
                true ->
                    case Puniq of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            (not (DeclRc =:= 1))
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Body = case (al_truthy(xa_cmod_contracts_p(Mod)) andalso
        al_truthy(Hascon) andalso
        (DeferEns =:= nil orelse DeferEns =:= [])) of
        true -> xa_wrap_contracts_mv_uq(Fname, Reqs, Enss, Decs, RealBody, 1, nil, Runiq);
        false -> RealBody
    end,
    Arity = case (xa_rest_marker_idx(Params, 0) < 0) of
        true -> xa_list_len(Params);
        false -> -1
    end,
    V0 = al_cdr(al_cdr(al_cdr(Mod))),
    Isnew = al_null(xa_sb_get(Fname, al_at(V0, 0))),
    Nlocs = xa_scan_defun_locflag(Fname, Isloc, al_at(V0, 15)),
    Mod0a0 = xa_cmod_with_v(Mod, al_put(V0, 15, Nlocs)),
    Mod0a = case ((Isnew =:= nil orelse Isnew =:= []) orelse al_truthy(Hastyp) orelse (not (Rtype =:= 0))) of
        true -> xa_scan_record_fntype(Fname, Ptypes, Rtype, Hastyp, Mod0a0);
        false -> Mod0a0
    end,
    Mod0r = case (al_truthy(Isnew) andalso (Rtype =:= 0)) of
        true -> Mod0a;
        false -> xa_scan_record_raw_i64_fn(Fname, RealBody, Rtype, Mod0a)
    end,
    Mod0gt = case (al_truthy(Isnew) andalso (Fntparams =:= nil orelse Fntparams =:= [])) of
        true -> Mod0r;
        false -> xa_scan_record_fntparams(Fname, Fntparams, Mod0r)
    end,
    Mod0g = case (al_truthy(Isnew) andalso
        (Fneffparams =:= nil orelse Fneffparams =:= []) andalso
        (Fneffdecl =:= nil orelse Fneffdecl =:= [])) of
        true -> Mod0gt;
        false -> xa_scan_record_fneff(Fname, Fneffparams, Fneffdecl, Mod0gt)
    end,
    Mod0gr = xa_scan_record_rest(Fname, al_nth(2, F), Mod0g),
    Mod0b = xa_scan_record_raw_fntype(Fname, Rawptypes, Rawret, al_car(Sig), Mod0gr),
    Mod0f = case (al_truthy(Hastyp) orelse al_truthy(al_car(Sig))) of
        true -> xa_scan_record_ffi_raw_fntype(Fname, Rawptypes, Rawret, al_car(Sig), Mod0b);
        false -> Mod0b
    end,
    Mod0t = case (al_truthy(Isnew) andalso al_null(al_car(Sig))) of
        true -> Mod0f;
        false -> xa_scan_record_declared_retcnt(Fname, al_car(Sig), Rawret, Mod0f)
    end,
    Mod0p = case (al_truthy(Isnew) andalso (DeferEns =:= nil orelse DeferEns =:= [])) of
        true -> Mod0t;
        false ->
            xa_scan_record_pending_contract(
                Fname,
                case al_truthy(DeferEns) of
                    true -> [Reqs, Enss, Decs, Puniq, Runiq];
                    false -> nil
                end,
                Mod0t
            )
    end,
    Mod0 = xa_scan_record_fnmeta(Fname, al_cons(al_cdr(Pu), al_car(Pu)), Runiq, Cspec, Mod0p),
    Hit = xa_sb_get(Fname, xa_cmod_xcmfuns(Mod0)),
    case al_null((Hit =:= nil orelse Hit =:= [])) of
        true -> xa_scan_defun_update(Fname, al_cdr(Hit), Arity, Params, Body, Rem, Mod0);
        false ->
            Pair = xa_cmod_next_id(Mod0),
            Fid = al_car(Pair),
            Mod2 = al_cdr(Pair),
            Rec = [Fid, Arity, Params, Body],
            V2 = al_cdr(al_cdr(al_cdr(Mod2))),
            Nfuns = xa_sb_put(Fname, Rec, al_at(V2, 0)),
            _Th1 = 1,
            _Th2 = al_at(V2, _Th1),
            _Th3 = al_cons(Fname, _Th2),
            _Th4 = al_put(al_put(V2, 0, Nfuns), 1, _Th3),
            _Th5 = xa_cmod_with_v(Mod2, _Th4),
            xa_scan_top_raw(Rem, _Th5)
    end.

%% Updates the module's local-function visibility table (`xcmlocals`) for `defun` vs `defun-local`.
xa_scan_defun_locflag(Fname, Isloc, Locs) ->
    case al_truthy(Isloc) of
        true -> xa_sb_put(Fname, true, Locs);
        false -> xa_sb_put(Fname, nil, Locs)
    end.

%% Updates an already-registered function's arity, params, and body in place while preserving its assigned function id.
xa_scan_defun_update(Fname, Oldrec, Arity, Params, Body, Rem, Mod) ->
    Fid = al_car(Oldrec),
    Rec = [Fid, Arity, Params, Body],
    V = al_cdr(al_cdr(al_cdr(Mod))),
    _Th1 = 0,
    _Th2 = al_at(V, _Th1),
    _Th3 = xa_sb_put(Fname, Rec, _Th2),
    _Th4 = al_put(V, 0, _Th3),
    _Th5 = xa_cmod_with_v(Mod, _Th4),
    xa_scan_top_raw(Rem, _Th5).

%% Rejects `defvar` during top-level scanning because Alien enforces strict purity.
xa_scan_defvar(F, Rem, Mod) ->
    error("Pure error: Alien is strictly pure; defvar is not supported").

%% Inserts a list of symbols (by string name) into a lexical-binding AVL set.
xa_sym_set_add_list(Syms, Set) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Set;
        false ->
            Nm = al_str(al_car(Syms)),
            xa_sym_set_add_list(al_cdr(Syms), xa_avl_put(Nm, true, Set))
    end.

%% Extracts the ordered list of variable symbols from a `let`/`let*` binding list.
xa_let_bind_names(Bnds, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Bnds),
            xa_let_bind_names(al_cdr(Bnds), al_cons(al_car(B), Acc))
    end.

%% Pushes expressions paired with their active lexical bound-var set onto an explicit analysis stack.
xa_push_exprs_with(Bnd, Stk, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false ->
            Item = al_cons(al_car(Xs), Bnd),
            xa_push_exprs_with(Bnd, al_cons(Item, Stk), al_cdr(Xs))
    end.

%% Pushes `let` initializer RHS expressions paired with the outer lexical scope onto an analysis stack.
xa_push_let_rhss(Bnds, Bnd, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Stk;
        false ->
            B = al_car(Bnds),
            Item = al_cons(al_nth(1, B), Bnd),
            xa_push_let_rhss(al_cdr(Bnds), Bnd, al_cons(Item, Stk))
    end.

%% Pushes `let*` initializer RHSs with incrementally extended lexical scope and returns `(final-bnd . stack)`.
xa_push_letstar(Bnds, Bnd, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(Bnd, Stk);
        false ->
            B = al_car(Bnds),
            Item = al_cons(al_nth(1, B), Bnd),
            Nbnd = xa_avl_put(al_str(al_car(B)), true, Bnd),
            xa_push_letstar(al_cdr(Bnds), Nbnd, al_cons(Item, Stk))
    end.

%% Pushes all test and body expressions of `cond` clauses onto an analysis stack under `bnd`.
xa_push_cond_clauses(Cls, Bnd, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            _Th1 = Cls,
            _Th2 = al_car(_Th1),
            _Th3 = xa_push_exprs_with(Bnd, Stk, _Th2),
            xa_push_cond_clauses(al_cdr(Cls), Bnd, _Th3)
    end.

%% Explicit-stack free-variable collector returning `(free-set . ordered-free-names)` for closure capture analysis.
xa_free_vars_loop(Stk, Outer, Fset, Forder) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(Fset, lists:reverse(Forder));
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Bnd = al_cdr(Top),
            case is_atom(Expr) of
                true -> xa_free_var_sym(al_str(Expr), Bnd, Rem, Outer, Fset, Forder);
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_free_vars_loop(Rem, Outer, Fset, Forder);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case is_atom(Hd) of
                        true -> xa_free_var_form(al_str(Hd), Args, Bnd, Rem, Outer, Fset, Forder);
                        false ->
                            S1 = xa_push_exprs_with(Bnd, Rem, Expr),
                            xa_free_vars_loop(S1, Outer, Fset, Forder)
                    end
                end
            end
    end.

%% Records a symbol as free if unbound locally (ignoring unshadowed `t`/`nil` constants) and not yet collected.
xa_free_var_sym(Nm, Bnd, Rem, Outer, Fset, Forder) ->
    case al_null(al_null(xa_sb_has_p(Nm, Bnd))) of
        true -> xa_free_vars_loop(Rem, Outer, Fset, Forder);
        false -> case (((Nm =:= "t") orelse (Nm =:= "nil")) andalso al_null(xa_sb_has_p(Nm, Outer))) of
            true -> xa_free_vars_loop(Rem, Outer, Fset, Forder);
            false -> case al_null(al_null(xa_sb_has_p(Nm, Fset))) of
                true -> xa_free_vars_loop(Rem, Outer, Fset, Forder);
                false -> Nfset = xa_avl_put(Nm, true, Fset),
                xa_free_vars_loop(Rem, Outer, Nfset, al_cons(Nm, Forder))
            end
        end
    end.

%% Pushes `case` clause bodies onto the free-variable analysis stack while skipping literal keys.
xa_push_case_clauses(Cls, Bnd, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            _Th1 = Cls,
            _Th2 = al_car(_Th1),
            _Th3 = al_cdr(_Th2),
            _Th4 = xa_push_exprs_with(Bnd, Stk, _Th3),
            xa_push_case_clauses(al_cdr(Cls), Bnd, _Th4)
    end.

%% Special-form dispatcher for explicit-stack free-variable analysis across `let*`, `mv-let`, `lambda`,
%% `case`, and calls.
xa_free_var_form(Hname, Args, Bnd, Rem, Outer, Fset, Forder) ->
    case ((Hname =:= "quote") orelse (Hname =:= "__xa_vec_lit")) of
        true -> xa_free_vars_loop(Rem, Outer, Fset, Forder);
        false -> case (Hname =:= "let") of
            true -> xa_free_var_let(Args, Bnd, Rem, Outer, Fset, Forder);
            false -> case (Hname =:= "let*") of
                true -> xa_free_var_letstar(Args, Bnd, Rem, Outer, Fset, Forder);
                false -> case (Hname =:= "mv-let") of
                    true -> xa_free_var_mvlet(Args, Bnd, Rem, Outer, Fset, Forder);
                    false -> case (Hname =:= "lambda") of
                        true -> xa_free_var_lambda(Args, Bnd, Rem, Outer, Fset, Forder);
                        false -> case (Hname =:= "cond") of
                            true -> xa_free_vars_loop(xa_push_cond_clauses(Args, Bnd, Rem), Outer, Fset, Forder);
                            false -> case (Hname =:= "case") of
                                true -> xa_free_var_case(Args, Bnd, Rem, Outer, Fset, Forder);
                                false -> case (Hname =:= "__xa_setq") of
                                    true -> xa_free_var_setq(Args, Bnd, Rem, Outer, Fset, Forder);
                                    false -> case (Hname =:= "__xa_uniq") of
                                        true -> xa_free_vars_loop(
                                            xa_push_exprs_with(
                                                Bnd,
                                                Rem,
                                                case al_pairp(al_cdr(Args)) of
                                                    true -> [al_nth(1, Args)];
                                                    false -> nil
                                                end
                                            ),
                                            Outer,
                                            Fset,
                                            Forder
                                        );
                                        false -> case ((Hname =:= "if") orelse
                                            (Hname =:= "and") orelse
                                            (Hname =:= "or") orelse
                                            (Hname =:= "progn") orelse
                                            (Hname =:= "__xa_while") orelse
                                            (Hname =:= "catch-return") orelse
                                            (Hname =:= "return-val") orelse
                                            (Hname =:= "values") orelse
                                            (Hname =:= "with-arena")) of
                                            true -> xa_free_vars_loop(xa_push_exprs_with(Bnd, Rem, Args), Outer, Fset, Forder);
                                            false -> S1 = xa_push_exprs_with(Bnd, Rem, Args),
                                            Hsym = al_sym(Hname),
                                            Hpair = al_cons(Hsym, Bnd),
                                            S2 = al_cons(Hpair, S1),
                                            xa_free_vars_loop(S2, Outer, Fset, Forder)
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

%% Free-variable step for `mv-let`: analyzes producer in outer scope and body with bound multi-value vars added.
xa_free_var_mvlet(Args, Bnd, Rem, Outer, Fset, Forder) ->
    Vars = xa_pure_param_names(al_car(Args), nil),
    Prod = al_nth(1, Args),
    Body = al_cdr(al_cdr(Args)),
    S1 = al_cons(al_cons(Prod, Bnd), Rem),
    Nbnd = xa_sym_set_add_list(Vars, Bnd),
    S2 = xa_push_exprs_with(Nbnd, S1, Body),
    xa_free_vars_loop(S2, Outer, Fset, Forder).

%% Free-variable step for `case`: queues scrutinee and all clause bodies under `bnd`.
xa_free_var_case(Args, Bnd, Rem, Outer, Fset, Forder) ->
    Keye = al_car(Args),
    Cls = al_cdr(Args),
    S1 = al_cons(al_cons(Keye, Bnd), Rem),
    S2 = xa_push_case_clauses(Cls, Bnd, S1),
    xa_free_vars_loop(S2, Outer, Fset, Forder).

%% Free-variable step for `let`: analyzes initializers in outer scope and body with all bound names added.
xa_free_var_let(Args, Bnd, Rem, Outer, Fset, Forder) ->
    Bnds = al_car(Args),
    Body = al_cdr(Args),
    S1 = xa_push_let_rhss(Bnds, Bnd, Rem),
    Bnames = xa_let_bind_names(Bnds, nil),
    Nbnd = xa_sym_set_add_list(Bnames, Bnd),
    S2 = xa_push_exprs_with(Nbnd, S1, Body),
    xa_free_vars_loop(S2, Outer, Fset, Forder).

%% Free-variable step for `let*`: analyzes initializers sequentially and body in the final extended scope.
xa_free_var_letstar(Args, Bnd, Rem, Outer, Fset, Forder) ->
    Bnds = al_car(Args),
    Body = al_cdr(Args),
    Res = xa_push_letstar(Bnds, Bnd, Rem),
    Nbnd = al_car(Res),
    S1 = al_cdr(Res),
    S2 = xa_push_exprs_with(Nbnd, S1, Body),
    xa_free_vars_loop(S2, Outer, Fset, Forder).

%% Free-variable step for nested `lambda`: extends `bnd` with its parameters before queueing its body.
xa_free_var_lambda(Args, Bnd, Rem, Outer, Fset, Forder) ->
    Lh = xa_parse_lambda_hdr(Args),
    Ps = al_nth(1, Lh),
    Body = al_nth(4, Lh),
    Nbnd = xa_sym_set_add_list(Ps, Bnd),
    S1 = xa_push_exprs_with(Nbnd, Rem, Body),
    xa_free_vars_loop(S1, Outer, Fset, Forder).

%% Free-variable step for `__xa_setq`: treats both target variable and RHS expression as variable references.
xa_free_var_setq(Args, Bnd, Rem, Outer, Fset, Forder) ->
    V = al_car(Args),
    Rhs = al_nth(1, Args),
    S1 = al_cons(al_cons(Rhs, Bnd), Rem),
    S2 = al_cons(al_cons(V, Bnd), S1),
    xa_free_vars_loop(S2, Outer, Fset, Forder).

%% Explicit-stack scan collecting mutated (`__xa_setq`) and closure-captured variable sets within a function body.
xa_scan_mutcap_loop(Stk, Mset, Cset) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(Mset, Cset);
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Outer = al_cdr(Top),
            case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xa_scan_mutcap_loop(Rem, Mset, Cset);
                false ->
                    Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_scan_mutcap_loop(xa_push_exprs_with(Outer, Rem, Expr), Mset, Cset);
                        false ->
                            case Hd of
                                quote -> xa_scan_mutcap_loop(Rem, Mset, Cset);
                                lambda -> xa_scan_mc_lam(Args, Outer, Rem, Mset, Cset);
                                'let' -> xa_scan_mc_let(Args, Outer, Rem, Mset, Cset);
                                'let*' -> xa_scan_mc_letstar(Args, Outer, Rem, Mset, Cset);
                                'mv-let' -> Nouter = xa_sym_set_add_list(xa_pure_param_names(al_car(Args), nil), Outer),
                                S1 = xa_push_exprs_with(Nouter, Rem, al_cdr(al_cdr(Args))),
                                xa_scan_mutcap_loop(al_cons(al_cons(al_nth(1, Args), Outer), S1), Mset, Cset);
                                'cond' -> xa_scan_mc_cond(Args, Outer, Rem, Mset, Cset);
                                'case' -> xa_scan_mc_case(Args, Outer, Rem, Mset, Cset);
                                _ -> Hname = al_str(Hd),
                                case ((al_len(Hname) > 0) andalso (al_at(Hname, 0) =:= 95)) of
                                    true ->
                                        case (Hname =:= "__xa_vec_lit") of
                                            true -> xa_scan_mutcap_loop(Rem, Mset, Cset);
                                            false -> case (Hname =:= "__xa_setq") of
                                                true -> xa_scan_mc_setq(Args, Outer, Rem, Mset, Cset);
                                                false -> xa_scan_mutcap_loop(xa_push_exprs_with(Outer, Rem, Args), Mset, Cset)
                                            end
                                        end;
                                    false -> xa_scan_mutcap_loop(xa_push_exprs_with(Outer, Rem, Args), Mset, Cset)
                                end
                            end
                    end
            end
    end.

%% Mutated/captured scan step for `case`, queueing scrutinee and clause bodies.
xa_scan_mc_case(Args, Outer, Rem, Mset, Cset) ->
    S1 = al_cons(al_cons(al_car(Args), Outer), Rem),
    xa_scan_mc_case_cls(al_cdr(Args), Outer, S1, Mset, Cset).

%% Queues every `case` clause body onto the mutated/captured scan worklist.
xa_scan_mc_case_cls(Cls, Outer, Rem, Mset, Cset) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_scan_mutcap_loop(Rem, Mset, Cset);
        false ->
            Cl = al_car(Cls),
            S1 = xa_push_exprs_with(Outer, Rem, al_cdr(Cl)),
            xa_scan_mc_case_cls(al_cdr(Cls), Outer, S1, Mset, Cset)
    end.

%% Records an `__xa_setq` target variable in the mutated-variables set and queues its RHS.
xa_scan_mc_setq(Args, Outer, Rem, Mset, Cset) ->
    Vname = al_str(al_car(Args)),
    Nmset = xa_avl_put(Vname, true, Mset),
    xa_scan_mutcap_loop(al_cons(al_cons(al_nth(1, Args), Outer), Rem), Nmset, Cset).

%% Records a nested `lambda`'s outer free variables in the captured set and continues scanning its body.
xa_scan_mc_lam(Args, Outer, Rem, Mset, Cset) ->
    Lh = xa_parse_lambda_hdr(Args),
    Ps = al_nth(1, Lh),
    Body = al_nth(4, Lh),
    Bnd = xa_sym_set_add_list(Ps, nil),
    Fstk = xa_push_exprs_with(Bnd, nil, Body),
    Fres = xa_free_vars_loop(Fstk, Outer, nil, nil),
    Ncset = xa_add_names_to_set(al_cdr(Fres), Cset),
    Nouter = xa_sym_set_add_list(Ps, Outer),
    xa_scan_mutcap_loop(xa_push_exprs_with(Nouter, Rem, Body), Mset, Ncset).

%% Inserts a list of variable-name strings into an AVL set.
xa_add_names_to_set(Names, Set) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Set;
        false -> xa_add_names_to_set(al_cdr(Names), xa_avl_put(al_car(Names), true, Set))
    end.

%% Mutated/captured scan step for `let` tracking outer lexical scope across RHSs and body.
xa_scan_mc_let(Args, Outer, Rem, Mset, Cset) ->
    Bnds = al_car(Args),
    Body = al_cdr(Args),
    S1 = xa_push_let_rhss(Bnds, Outer, Rem),
    Nouter = xa_sym_set_add_list(xa_let_bind_names(Bnds, nil), Outer),
    xa_scan_mutcap_loop(xa_push_exprs_with(Nouter, S1, Body), Mset, Cset).

%% Mutated/captured scan step for `let*` extending outer scope sequentially across bindings.
xa_scan_mc_letstar(Args, Outer, Rem, Mset, Cset) ->
    Bnds = al_car(Args),
    Body = al_cdr(Args),
    Res = xa_push_letstar(Bnds, Outer, Rem),
    xa_scan_mutcap_loop(xa_push_exprs_with(al_car(Res), al_cdr(Res), Body), Mset, Cset).

%% Pushes all binding RHS expressions of a well-formed `let` onto a flat analysis stack.
xa_push_mc_rhss(Bnds, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Stk;
        false ->
            B = al_car(Bnds),
            xa_push_mc_rhss(al_cdr(Bnds), al_cons(al_nth(1, B), Stk))
    end.

%% Malformed-tolerant helper pushing binding RHSs of `(var init)` pairs onto a flat analysis stack.
xa_push_mc_rhss_safe(Bnds, Stk) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> Stk;
        false ->
            B = al_car(Bnds),
            Ns = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_cons(al_nth(1, B), Stk);
                false -> Stk
            end,
            xa_push_mc_rhss_safe(al_cdr(Bnds), Ns)
    end.

%% Queues all expressions in `cond` clauses onto the mutated/captured scan stack.
xa_scan_mc_cond(Cls, Outer, Rem, Mset, Cset) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_scan_mutcap_loop(Rem, Mset, Cset);
        false ->
            Cl = al_car(Cls),
            S1 = xa_push_exprs_with(Outer, Rem, Cl),
            xa_scan_mc_cond(al_cdr(Cls), Outer, S1, Mset, Cset)
    end.

%% Computes the AVL intersection of a key list against a second AVL set (used to detect mutated captures).
xa_intersect_sets(Names, S2, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Names),
            case al_null(al_null(xa_sb_has_p(Nm, S2))) of
                true -> xa_intersect_sets(al_cdr(Names), S2, xa_avl_put(Nm, true, Acc));
                false -> xa_intersect_sets(al_cdr(Names), S2, Acc)
            end
    end.

%% Explicit-stack traversal collecting all keys from an AVL tree without recursion depth risk.
xa_avl_keys_stk(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            Tr = al_car(Stk),
            Rem = al_cdr(Stk),
            case (Tr =:= nil orelse Tr =:= []) of
                true -> xa_avl_keys_stk(Rem, Acc);
                false -> xa_avl_keys_stk(Rem, xa_rev_prepend(maps:keys(Tr), Acc))
            end
    end.

%% Analyzes a function body for mutations and captures, rejecting any mutated-and-captured variable
%% (`TAG_CELL` forbidden).
xa_analyze_fn_body_with(Params, Body) ->
    Outer0 = xa_sym_set_add_list(Params, nil),
    Res = xa_scan_mutcap_loop(xa_push_exprs_with(Outer0, nil, Body), nil, nil),
    Mset = al_car(Res),
    Cset = al_cdr(Res),
    case ((Mset =:= nil orelse Mset =:= []) orelse (Cset =:= nil orelse Cset =:= [])) of
        true -> [nil, Cset, Mset];
        false ->
            Ckeys = maps:keys(Cset),
            Boxed = xa_intersect_sets(Ckeys, Mset, nil),
            case (Boxed =:= nil orelse Boxed =:= []) of
                true -> [nil, Cset, Mset];
                false -> error("Pure error: TAG_CELL mutable closure box is not supported")
            end
    end.

%% Converts a list of formal parameter symbols into an ordered list of parameter name strings.
xa_param_names_list(Params, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_param_names_list(al_cdr(Params), al_cons(al_str(al_car(Params)), Acc))
    end.

%% Linear string membership test used by capability allowlists and stdlib shadow detection.
% -spec xa_str_in_list_p(string(), xa_comp_ana_str_list()) -> boolean().
xa_str_in_list_p(S, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (S =:= al_car(Xs)) of
            true -> true;
            false -> xa_str_in_list_p(S, al_cdr(Xs))
        end
    end.

%% Maps a builtin (or `__xa_b_` alias) to its required static capability (`io`, `fs-ro`, `fs-rw`, `net`,
%% `exec`, `actors`, `jit`, `try`).
xa_op_required_cap(Hname0) ->
    Nm = xa_bi_name(Hname0),
    N = al_len(Nm),
    case (N < 4) of
        true -> nil;
        false ->
            case al_at(Nm, 0) of
                95 -> case ((Nm =:= "__xa_recv_stash_take") orelse
                    (Nm =:= "__xa_recv_stash_put") orelse
                    (Nm =:= "__xa_recv_deadline") orelse
                    (Nm =:= "__xa_recv_mbox_raw")) of
                    true -> "actors";
                    false -> case (Nm =:= "__xa_ffi_cb") of
                        true -> "ffi";
                        false -> nil
                    end
                end;
                97 -> case (Nm =:= "append-file") of
                    true -> "fs-rw";
                    false -> nil
                end;
                98 -> case (Nm =:= "bytes-write-file") of
                    true -> "fs-rw";
                    false -> nil
                end;
                99 -> case (Nm =:= "cli-args") of
                    true -> "io";
                    false -> nil
                end;
                102 -> case ((Nm =:= "ffi-ptr-add") orelse
                    (Nm =:= "ffi-read-bytes") orelse
                    (Nm =:= "ffi-write-bytes") orelse
                    (Nm =:= "ffi-read-str") orelse
                    (Nm =:= "ffi-read-cstr") orelse
                    (Nm =:= "ffi-read-i64") orelse
                    (Nm =:= "ffi-write-i64") orelse
                    (Nm =:= "ffi-read-f64") orelse
                    (Nm =:= "ffi-write-f64") orelse
                    (Nm =:= "ffi-alloc-buf") orelse
                    (Nm =:= "ffi-free-buf") orelse
                    (Nm =:= "ffi-read-u8") orelse
                    (Nm =:= "ffi-write-u8") orelse
                    (Nm =:= "ffi-memcpy") orelse
                    (Nm =:= "ffi-copy-at") orelse
                    (Nm =:= "ffi-memset") orelse
                    (Nm =:= "ffi-find-json-special") orelse
                    (Nm =:= "ffi-skip-json-ws") orelse
                    (Nm =:= "ffi-span-eq") orelse
                    (Nm =:= "ffi-scan-copy-json-str") orelse
                    (Nm =:= "ffi-parse-i64-to") orelse
                    (Nm =:= "ffi-parse-f64-to") orelse
                    (Nm =:= "ffi-read-f64-vec") orelse
                    (Nm =:= "ffi-read-f64-vec-into!") orelse
                    (Nm =:= "ffi-write-f64-vec") orelse
                    (Nm =:= "ffi-read-i64-vec") orelse
                    (Nm =:= "ffi-write-i64-vec") orelse
                    (Nm =:= "ffi-f64-dot-ptr") orelse
                    (Nm =:= "ffi-f64-dot-norm-ptr")) of
                    true -> "ffi";
                    false -> case ((Nm =:= "fd-pread") orelse
                        (Nm =:= "fd-pread-u8") orelse
                        (Nm =:= "fd-size") orelse
                        (Nm =:= "fd-mmap-ro") orelse
                        (Nm =:= "fd-munmap") orelse
                        (Nm =:= "fd-mmap-len") orelse
                        (Nm =:= "fd-mmap-read-u8") orelse
                        (Nm =:= "fd-mmap-read-i64") orelse
                        (Nm =:= "fd-mmap-read-i64-vec") orelse
                        (Nm =:= "fd-mmap-read-f64-vec")) of
                        true -> "fs-ro";
                        false -> case ((Nm =:= "fd-open") orelse
                            (Nm =:= "fd-close") orelse
                            (Nm =:= "fd-pwrite") orelse
                            (Nm =:= "fd-write-append") orelse
                            (Nm =:= "fd-pwrite-u8") orelse
                            (Nm =:= "fd-fdatasync") orelse
                            (Nm =:= "fd-ftruncate") orelse
                            (Nm =:= "fd-fsync-dir") orelse
                            (Nm =:= "fd-flock")) of
                            true -> "fs-rw";
                            false -> nil
                        end
                    end
                end;
                109 -> case (Nm =:= "mmap-file") of
                    true -> "fs-ro";
                    false -> case (Nm =:= "make-pid") of
                        true -> "net";
                        false -> case (Nm =:= "monitor") of
                            true -> "actors";
                            false -> nil
                        end
                    end
                end;
                110 -> case ((Nm =:= "node-listen") orelse (Nm =:= "node-connect")) of
                    true -> "net";
                    false -> nil
                end;
                112 -> case ((Nm =:= "print") orelse (Nm =:= "print-err")) of
                    true -> "io";
                    false -> case (Nm =:= "pmap") of
                        true -> "actors";
                        false -> case ((Nm =:= "proc-spawn") orelse
                            (Nm =:= "proc-write") orelse
                            (Nm =:= "proc-read-line") orelse
                            (Nm =:= "proc-wait")) of
                            true -> "exec";
                            false -> nil
                        end
                    end
                end;
                114 -> case (Nm =:= "read-line") of
                    true -> "io";
                    false -> case (Nm =:= "read-file") of
                        true -> "fs-ro";
                        false -> case ((Nm =:= "recv") orelse (Nm =:= "recv-timeout")) of
                            true -> "actors";
                            false -> nil
                        end
                    end
                end;
                115 -> case ((Nm =:= "sys-argv") orelse (Nm =:= "sys-time-ns")) of
                    true -> "io";
                    false -> case (Nm =:= "sys-fd-read-bytes") of
                        true -> "io+fs-ro";
                        false -> case (Nm =:= "sys-fd-write-bytes") of
                            true -> "io+fs-rw";
                            false -> case ((Nm =:= "sys-fd-read-ptr") orelse
                                (Nm =:= "sys-fd-read-exact-ptr") orelse
                                (Nm =:= "sys-fd-write-ptr")) of
                                true -> "io+ffi";
                                false -> case ((Nm =:= "sys-stat") orelse
                                    (Nm =:= "sys-readdir") orelse
                                    (Nm =:= "sys-lstat") orelse
                                    (Nm =:= "sys-readlink") orelse
                                    (Nm =:= "sys-getcwd") orelse
                                    (Nm =:= "sys-random-bytes")) of
                                    true -> "fs-ro";
                                    false -> case ((Nm =:= "sys-mkdir") orelse (Nm =:= "sys-rename") orelse (Nm =:= "sys-unlink")) of
                                        true -> "fs-rw";
                                        false -> case (Nm =:= "sys-exec") of
                                            true -> "exec";
                                            false -> case ((Nm =:= "spawn") orelse (Nm =:= "self") orelse (Nm =:= "send")) of
                                                true -> "actors";
                                                false -> case ((Nm =:= "shm-ring-attach") orelse (Nm =:= "shm-ring-call") orelse (Nm =:= "shm-ring-close")) of
                                                    true -> "net";
                                                    false -> nil
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end;
                117 -> case ((Nm =:= "unix-listen") orelse
                    (Nm =:= "unix-accept") orelse
                    (Nm =:= "unix-connect") orelse
                    (Nm =:= "unix-read-line") orelse
                    (Nm =:= "unix-read-line-bounded") orelse
                    (Nm =:= "unix-write") orelse
                    (Nm =:= "unix-write-bounded") orelse
                    (Nm =:= "unix-close")) of
                    true -> "net";
                    false -> case ((Nm =:= "uring-probe") orelse (Nm =:= "uring-batch-pread-u8")) of
                        true -> "fs-ro";
                        false -> case (Nm =:= "uring-batch-pwrite-sync") of
                            true -> "fs-rw";
                            false -> nil
                        end
                    end
                end;
                119 -> case (Nm =:= "write-file") of
                    true -> "fs-rw";
                    false -> case (Nm =:= "write-stdout") of
                        true -> "io";
                        false -> nil
                    end
                end;
                120 -> case (Nm =:= "xa-try") of
                    true -> "try";
                    false -> case (Nm =:= "xa-write-elf-raw") of
                        true -> "fs-rw";
                        false -> case ((Nm =:= "xa-jit-call") orelse
                            (Nm =:= "xa-jit-sandbox") orelse
                            (Nm =:= "xa-jit-sandbox-stats") orelse
                            (Nm =:= "xa-jit-sandbox-isolated")) of
                            true -> "jit";
                            false -> nil
                        end
                    end
                end;
                _ -> nil
            end
    end.

%% Literal stdio fd test for a raw-fd byte builtin call: the first argument is the fixnum 0, 1 or 2.
xa_op_stdio_fd_lit_p(Args) ->
    case (is_list(Args) andalso Args =/= []) of
        true ->
            begin
                A = al_car(Args),
                (is_number(A) andalso (not is_float(A)) andalso ((A =:= 0) orelse (A =:= 1) orelse (A =:= 2)))
            end;
        false -> nil
    end.

%% Whether `(nm . args)` is a `sys-fd-read-bytes` / `sys-fd-write-bytes` call on a literal stdin, stdout or stderr fd.
xa_op_stdio_fd_call_p(Nm, Args) ->
    case ((Nm =:= "sys-fd-read-bytes") orelse (Nm =:= "sys-fd-write-bytes")) of
        true ->
            xa_op_stdio_fd_lit_p(Args);
        false -> nil
    end.

%% Call-site capability of builtin `hname0` on `args`: a raw-fd byte call on a literal stdio fd needs only `io`; any other
%% call or first-class reference keeps `xa-op-required-cap` (`io+fs-ro` / `io+fs-rw` contain `io`, so -O2 only weakens it).
xa_op_call_required_cap(Hname0, Args) ->
    case al_truthy(xa_op_stdio_fd_call_p(xa_bi_name(Hname0), Args)) of
        true -> "io";
        false -> xa_op_required_cap(Hname0)
    end.

%% A sandbox can never be granted "jit" or "ffi" (both escape sandbox containment), nor an unknown or internal composite
%% token (`io+ffi`): only the single capability names the Tier-1 runtime parser (rt_sb_parse_cap_tok) grants survive.
% -spec xa_caps_drop_jit(xa_comp_ana_str_list(), xa_comp_ana_str_list()) -> xa_comp_ana_str_list().
xa_caps_drop_jit(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((al_car(Xs) =:= "jit") orelse
            (al_car(Xs) =:= "ffi") orelse
            (not al_truthy(xa_cap_name_valid_p(al_car(Xs))))) of
            true -> xa_caps_drop_jit(al_cdr(Xs), Acc);
            false -> xa_caps_drop_jit(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Checks whether a required capability is granted by an allowlist, including hierarchy rules (`fs` implies
%% `fs-ro`/`fs-rw`). A composite requirement (`io+ffi`, `io+fs-ro`, `io+fs-rw`) is always split into its parts first, so a
%% literal composite token in a caller-supplied allowlist (an `xa-jit-sandbox` caps string) never grants it.
% -spec xa_cap_allowed_p(string(), xa_comp_ana_str_list()) -> boolean().
xa_cap_allowed_p(Reqcap, AllowedList) ->
    case (Reqcap =:= "io+ffi") of
        true -> case al_truthy(xa_str_in_list_p("io", AllowedList)) of
            true ->
                xa_str_in_list_p("ffi", AllowedList);
            false -> nil
        end;
        false -> case (Reqcap =:= "io+fs-ro") of
            true -> case al_truthy(xa_str_in_list_p("io", AllowedList)) of
                true ->
                    case xa_str_in_list_p("fs-ro", AllowedList) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case xa_str_in_list_p("fs", AllowedList) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xa_str_in_list_p("fs-rw", AllowedList)
                            end
                    end;
                false -> nil
            end;
            false -> case (Reqcap =:= "io+fs-rw") of
                true -> case al_truthy(xa_str_in_list_p("io", AllowedList)) of
                    true ->
                        case xa_str_in_list_p("fs-rw", AllowedList) of
                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                            _ ->
                                xa_str_in_list_p("fs", AllowedList)
                        end;
                    false -> nil
                end;
                false -> case al_truthy(xa_str_in_list_p(Reqcap, AllowedList)) of
                    true -> true;
                    false -> case (Reqcap =:= "fs-ro") of
                        true -> case xa_str_in_list_p("fs", AllowedList) of
                            AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                            _ ->
                                xa_str_in_list_p("fs-rw", AllowedList)
                        end;
                        false -> case (Reqcap =:= "fs-rw") of
                            true -> xa_str_in_list_p("fs", AllowedList);
                            false -> case (Reqcap =:= "fs") of
                                true ->
                                    case al_truthy(xa_str_in_list_p("fs-ro", AllowedList)) of
                                        true ->
                                            xa_str_in_list_p("fs-rw", AllowedList);
                                        false -> nil
                                    end;
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Tail-recursive splitter breaking a comma-delimited `--caps` string into non-empty capability tokens.
% -spec xa_split_comma_loop(string(), integer(), integer(), integer(), xa_comp_ana_str_list()) -> xa_comp_ana_str_list().
xa_split_comma_loop(S, N, Start, I, Acc) ->
    case (I >= N) of
        true -> Part = al_sub(S, Start, N),
        case (al_len(Part) > 0) of
            true -> lists:reverse(al_cons(Part, Acc));
            false -> lists:reverse(Acc)
        end;
        false -> case (al_at(S, I) =:= 44) of
            true -> Part_1 = al_sub(S, Start, I),
            Nacc = case (al_len(Part_1) > 0) of
                true -> al_cons(Part_1, Acc);
                false -> Acc
            end,
            xa_split_comma_loop(S, N, (I + 1), (I + 1), Nacc);
            false -> xa_split_comma_loop(S, N, Start, (I + 1), Acc)
        end
    end.

%% Splits a comma-separated capability specification string into a list of capability names.
% -spec xa_split_comma(string()) -> xa_comp_ana_str_list().
xa_split_comma(S) ->
    xa_split_comma_loop(S, al_len(S), 0, 0, nil).

%% Converts a list of capability symbols or strings into plain strings.
% -spec xa_caps_to_strs(any(), xa_comp_ana_str_list()) -> xa_comp_ana_str_list().
xa_caps_to_strs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            S = case is_list(X) of
                true -> X;
                false -> al_str(X)
            end,
            xa_caps_to_strs(al_cdr(Xs), al_cons(S, Acc))
    end.

%% Parses a `--caps` flag (`all`/`*` -> nil unchecked, `none`/`""` -> `(t)`, or allowlist `(t . caps)`).
xa_parse_caps_spec(Caps) ->
    case (Caps =:= nil orelse Caps =:= []) of
        true -> [true];
        false -> case (is_list(Caps) orelse is_atom(Caps)) of
            true -> S = case is_list(Caps) of
                true -> Caps;
                false -> al_str(Caps)
            end,
            case ((S =:= "all") orelse (S =:= "*")) of
                true -> nil;
                false -> case ((S =:= "") orelse (S =:= "none")) of
                    true -> [true];
                    false -> al_cons(true, xa_split_comma(S))
                end
            end;
            false -> case (is_list(Caps) andalso Caps =/= []) of
                true -> Lst = xa_caps_to_strs(Caps, nil),
                case ((is_list(Lst) andalso Lst =/= []) andalso al_null(al_cdr(Lst))) of
                    true ->
                        S0 = al_car(Lst),
                        case ((S0 =:= "all") orelse (S0 =:= "*")) of
                            true -> nil;
                            false -> case ((S0 =:= "") orelse (S0 =:= "none")) of
                                true -> [true];
                                false -> al_cons(true, Lst)
                            end
                        end;
                    false -> al_cons(true, Lst)
                end;
                false -> [true]
            end
        end
    end.

%% "all" / "*" parse to nil (= no static checks); for a sandbox they become an explicit allow-list that
%% still omits "jit", so the static check rejects xa-jit-call / xa-jit-sandbox(-stats) under every caps value.
%% The defmacro expander's `xa-macro-scratch-caps` also grants nothing but tags the spec (car `'xa-macro-scratch`).
xa_sandbox_caps_spec(Caps) ->
    case al_truthy(xa_macro_scratch_caps_p(Caps)) of
        true -> ['xa-macro-scratch'];
        false ->
            Cspec = xa_parse_caps_spec(Caps),
            case (Cspec =:= nil orelse Cspec =:= []) of
                true -> [true | ["io", "fs-ro", "fs", "net", "exec", "actors", "try"]];
                false -> al_cons(true, xa_caps_drop_jit(al_cdr(Cspec), nil))
            end
    end.

%% Unforgeable compiler-private sentinel closure for defmacro scratch sandbox compiles (never exported).
% local
xa_macro_scratch_sentinel() ->
    nil.

%% Returns the unforgeable compiler-private sentinel closure for defmacro scratch sandboxes: the runtime treats
%% non-string/non-list caps as "none" (zero capabilities), and untrusted callers cannot forge `eq` identity with it.
xa_macro_scratch_caps() ->
    fun xa_macro_scratch_sentinel/0.

%% Recognizes `xa-macro-scratch-caps` by exact static closure pointer identity (`eq`).
xa_macro_scratch_caps_p(Caps) ->
    (Caps =:= fun xa_macro_scratch_sentinel/0).

%% Extracts bound variable symbols from `let` bindings for lexical shadowing during static capability checking.
xa_cap_let_names(Bnds, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_cap_let_names(al_cdr(Bnds), al_cons(xa_mac_bnd_var(al_car(Bnds)), Acc))
    end.

%% Queues `let*` initializer RHSs with incrementally shadowed lexical scope for static capability checking.
xa_cap_push_letstar(Bnds, Bnd, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(Bnd, Stk);
        false ->
            B = al_car(Bnds),
            Item = al_cons(al_nth(1, B), Bnd),
            Nbnd = xa_avl_put(al_str(xa_mac_bnd_var(B)), true, Bnd),
            xa_cap_push_letstar(al_cdr(Bnds), Nbnd, al_cons(Item, Stk))
    end.

%% Static `--caps` checker step for `let`: checks RHSs in outer scope and body with bound names shadowing builtins.
xa_cap_check_let(Args, Bnd, Rem, Allowed, Exts, Fnname) ->
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> xa_cap_check_loop(Rem, Allowed, Exts, Fnname);
        false ->
            Bnds = al_car(Args),
            Body = al_cdr(Args),
            S1 = xa_push_let_rhss(Bnds, Bnd, Rem),
            Bnames = xa_cap_let_names(Bnds, nil),
            Nbnd = xa_sym_set_add_list(Bnames, Bnd),
            S2 = xa_push_exprs_with(Nbnd, S1, Body),
            xa_cap_check_loop(S2, Allowed, Exts, Fnname)
    end.

%% Static `--caps` checker step for `let*` propagating lexical shadowing across sequential bindings.
xa_cap_check_letstar(Args, Bnd, Rem, Allowed, Exts, Fnname) ->
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> xa_cap_check_loop(Rem, Allowed, Exts, Fnname);
        false ->
            Bnds = al_car(Args),
            Body = al_cdr(Args),
            Res = xa_cap_push_letstar(Bnds, Bnd, Rem),
            Nbnd = al_car(Res),
            S1 = al_cdr(Res),
            S2 = xa_push_exprs_with(Nbnd, S1, Body),
            xa_cap_check_loop(S2, Allowed, Exts, Fnname)
    end.

%% Static `--caps` checker step for `mv-let`, shadowing bound variables inside the body.
xa_cap_check_mvlet(Args, Bnd, Rem, Allowed, Exts, Fnname) ->
    case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
        true -> xa_cap_check_loop(Rem, Allowed, Exts, Fnname);
        false ->
            Vars = xa_pure_param_names(al_car(Args), nil),
            Prod = al_nth(1, Args),
            Body = al_cdr(al_cdr(Args)),
            S1 = al_cons(al_cons(Prod, Bnd), Rem),
            Nbnd = xa_sym_set_add_list(Vars, Bnd),
            S2 = xa_push_exprs_with(Nbnd, S1, Body),
            xa_cap_check_loop(S2, Allowed, Exts, Fnname)
    end.

%% Static `--caps` checker step for `lambda`, shadowing parameter names inside the body.
xa_cap_check_lambda(Args, Bnd, Rem, Allowed, Exts, Fnname) ->
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> xa_cap_check_loop(Rem, Allowed, Exts, Fnname);
        false ->
            Lh = xa_parse_lambda_hdr(Args),
            Ps = al_nth(1, Lh),
            Body = al_nth(4, Lh),
            Nbnd = xa_sym_set_add_list(Ps, Bnd),
            S1 = xa_push_exprs_with(Nbnd, Rem, Body),
            xa_cap_check_loop(S1, Allowed, Exts, Fnname)
    end.

%% Per-special-form dispatcher for static `--caps` verification; checks call heads as value/op references.
xa_cap_check_form(Hd, Hname, Args, Bnd, Rem, Allowed, Exts, Fnname) ->
    case ((Hname =:= "quote") orelse (Hname =:= "__xa_vec_lit")) of
        true -> xa_cap_check_loop(Rem, Allowed, Exts, Fnname);
        false -> case (Hname =:= "let") of
            true -> xa_cap_check_let(Args, Bnd, Rem, Allowed, Exts, Fnname);
            false -> case (Hname =:= "let*") of
                true -> xa_cap_check_letstar(Args, Bnd, Rem, Allowed, Exts, Fnname);
                false -> case (Hname =:= "mv-let") of
                    true -> xa_cap_check_mvlet(Args, Bnd, Rem, Allowed, Exts, Fnname);
                    false -> case (Hname =:= "lambda") of
                        true -> xa_cap_check_lambda(Args, Bnd, Rem, Allowed, Exts, Fnname);
                        false -> case (Hname =:= "cond") of
                            true -> xa_cap_check_loop(xa_push_cond_clauses(Args, Bnd, Rem), Allowed, Exts, Fnname);
                            false -> case (Hname =:= "case") of
                                true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                    true -> xa_cap_check_loop(Rem, Allowed, Exts, Fnname);
                                    false ->
                                        S1 = al_cons(al_cons(al_car(Args), Bnd), Rem),
                                        xa_cap_check_loop(xa_push_case_clauses(al_cdr(Args), Bnd, S1), Allowed, Exts, Fnname)
                                end;
                                false -> case (Hname =:= "__xa_setq") of
                                    true -> case al_pairp(al_cdr(Args)) of
                                        true -> xa_cap_check_loop(al_cons(al_cons(al_nth(1, Args), Bnd), Rem), Allowed, Exts, Fnname);
                                        false -> xa_cap_check_loop(Rem, Allowed, Exts, Fnname)
                                    end;
                                    false -> case (Hname =:= "__xa_uniq") of
                                        true -> xa_cap_check_loop(
                                            xa_push_exprs_with(
                                                Bnd,
                                                Rem,
                                                case al_pairp(al_cdr(Args)) of
                                                    true -> [al_nth(1, Args)];
                                                    false -> nil
                                                end
                                            ),
                                            Allowed,
                                            Exts,
                                            Fnname
                                        );
                                        false -> case ((Hname =:= "if") orelse
                                            (Hname =:= "and") orelse
                                            (Hname =:= "or") orelse
                                            (Hname =:= "progn") orelse
                                            (Hname =:= "__xa_while") orelse
                                            (Hname =:= "catch-return") orelse
                                            (Hname =:= "return-val") orelse
                                            (Hname =:= "values") orelse
                                            (Hname =:= "with-arena")) of
                                            true -> xa_cap_check_loop(xa_push_exprs_with(Bnd, Rem, Args), Allowed, Exts, Fnname);
                                            false -> case (al_truthy(xa_op_stdio_fd_call_p(xa_bi_name(Hname), Args)) andalso
                                                (al_truthy(xa_bi_alias_p(Hname)) orelse
                                                    (al_null(xa_sb_has_p(Hname, Bnd)) andalso al_null(xa_extern_c_p(Hname, Exts))))) of
                                                true -> case al_truthy(xa_cap_allowed_p("io", Allowed)) of
                                                    true -> xa_cap_check_loop(xa_push_exprs_with(Bnd, Rem, Args), Allowed, Exts, Fnname);
                                                    false -> error(("Capability error in " ++ (Fnname ++ (": " ++ (Hname ++ " requires capability io")))))
                                                end;
                                                false -> S1_1 = xa_push_exprs_with(Bnd, Rem, Args),
                                                xa_cap_check_loop(al_cons(al_cons(Hd, Bnd), S1_1), Allowed, Exts, Fnname)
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

%% Explicit-stack static `--caps` verifier rejecting any unshadowed reference to a builtin lacking its capability.
%% A name bound by an `(extern-c ...)` of this module (`exts`) is a foreign function, not the builtin it shadows, so
%% it carries no builtin capability here: `xa-check-caps-mod` already gates every `extern-c` module on `ffi`.
xa_cap_check_loop(Stk, Allowed, Exts, Fnname) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Bnd = al_cdr(Top),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                case (al_null(xa_sb_has_p(Nm, Bnd)) andalso al_null(xa_extern_c_p(Nm, Exts))) of
                    true ->
                        Rc = xa_op_required_cap(Nm),
                        case ((not (Rc =:= nil orelse Rc =:= [])) andalso al_null(xa_cap_allowed_p(Rc, Allowed))) of
                            true -> error(("Capability error in " ++ (Fnname ++ (": " ++ (Nm ++ (" requires capability " ++ Rc))))));
                            false -> xa_cap_check_loop(Rem, Allowed, Exts, Fnname)
                        end;
                    false -> xa_cap_check_loop(Rem, Allowed, Exts, Fnname)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_cap_check_loop(Rem, Allowed, Exts, Fnname);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case is_atom(Hd) of
                        true -> xa_cap_check_form(Hd, al_str(Hd), Args, Bnd, Rem, Allowed, Exts, Fnname);
                        false -> xa_cap_check_loop(xa_push_exprs_with(Bnd, Rem, Expr), Allowed, Exts, Fnname)
                    end
                end
            end
    end.

%% Runs static `--caps` verification across every compiled function body in the module.
xa_cap_check_funs(Names, Funs, Allowed, Exts) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false ->
            Fname = al_car(Names),
            Hit = xa_sb_get(Fname, Funs),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_cap_check_funs(al_cdr(Names), Funs, Allowed, Exts);
                false ->
                    Frec = al_cdr(Hit),
                    Params = al_nth(2, Frec),
                    Body = al_nth(3, Frec),
                    Bnd0 = xa_sym_set_add_list(Params, nil),
                    Stk0 = xa_push_exprs_with(Bnd0, nil, Body),
                    Ok = xa_cap_check_loop(Stk0, Allowed, Exts, Fname),
                    case al_truthy(Ok) of
                        true -> xa_cap_check_funs(al_cdr(Names), Funs, Allowed, Exts);
                        false -> nil
                    end
            end
    end.

%% Compute an allowlist of all non-denied capabilities from a target `deny-mask` (10-bit mask 0..1023).
xa_caps_from_deny_mask(DenyMask) ->
    xa_mask_to_caps((1023 band (1023 bxor DenyMask))).

%% Return the target-level capability deny mask enforced on mod. Static zero-libc ELF builds allow PAL-backed
%% `!ffi` raw-buffer/FD builtins (while `extern-c` / `export-c` remain strictly gated on `--out-obj` / `--lib`).
xa_caps_eff_deny_mask(Mod) ->
    xa_tgt_caps_deny(xa_cmod_target_desc(Mod)).

%% Module-level static `--caps`, target-denied capability, and FFI validation gate. Target denial walks every function
%% body and the top-level forms for builtin references the target denies: declared capabilities alone are not enough,
%% since a denied builtin passed as a value to a callee that never invokes it (an effect-polymorphic `!e` or typed
%% `!ffi` callback parameter) adds no capability to the caller yet still links its runtime closure.
xa_check_caps_mod(Mod) ->
    _Fok = xa_ffi_validate_mod(Mod),
    EffDeny = xa_caps_eff_deny_mask(Mod),
    Tt0 = xa_cmod_typtbl(Mod),
    Exts = case (Tt0 =:= nil orelse Tt0 =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt0))
    end,
    _Tok = case (EffDeny =:= 0) of
        true -> true;
        false ->
            Tallow = xa_caps_from_deny_mask(EffDeny),
            _T1 = xa_cap_check_funs(xa_cmod_xcmfunord(Mod), xa_cmod_xcmfuns(Mod), Tallow, Exts),
            _T2 = xa_cap_check_loop(xa_push_exprs_with(nil, nil, xa_cmod_xcmtops(Mod)), Tallow, Exts, "<top-level>"),
            true
    end,
    Cspec = xa_cmod_caps(Mod),
    case (Cspec =:= nil orelse Cspec =:= []) of
        true -> Mod;
        false ->
            Allowed = al_cdr(Cspec),
            Tfn = xa_cmod_trace_fn(Mod),
            Ffi = xa_cmod_ffi(Mod),
            HasExts = ((is_list(Ffi) andalso Ffi =/= []) andalso (not al_null(al_car(Ffi)))),
            case ((not (Tfn =:= nil orelse Tfn =:= [])) andalso al_null(xa_cap_allowed_p("io", Allowed))) of
                true -> error("Capability error: --trace requires capability io");
                false -> case (al_truthy(HasExts) andalso al_null(xa_cap_allowed_p("ffi", Allowed))) of
                    true -> error("Capability error: extern-c requires capability ffi");
                    false -> Ok1 = xa_cap_check_funs(xa_cmod_xcmfunord(Mod), xa_cmod_xcmfuns(Mod), Allowed, Exts),
                    Ok2 = xa_cap_check_loop(xa_push_exprs_with(nil, nil, xa_cmod_xcmtops(Mod)), Allowed, Exts, "<top-level>"),
                    case (al_truthy(Ok1) andalso al_truthy(Ok2)) of
                        true -> Mod;
                        false -> Mod
                    end
                end
            end
    end.

%% Pushes all test and body forms of `cond` clauses onto a flat analysis stack.
xa_leaf_cond_push(Cls, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            xa_leaf_cond_push(al_cdr(Cls), xa_rev_prepend(Cl, Stk))
    end.

%% Detects quoted pairs/vectors/maps whose static construction disqualifies a function from simple AST inlining.
xa_inline_compound_quote_p(Args) ->
    ((is_list(Args) andalso Args =/= []) andalso
        (al_pairp(al_car(Args)) orelse al_vecp(al_car(Args)) orelse is_map(al_car(Args)))).

%% Pushes `case` clause bodies onto the reachability/reference scan stack while skipping datum keys.
xa_ref_scan_push_case(Cls, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            xa_ref_scan_push_case(al_cdr(Cls), xa_rev_prepend(al_cdr(Cl), Stk))
    end.

%% Explicit-stack reachability scanner finding all defined functions referenced by an expression or function body.
xa_ref_scan_loop(Stk, Funs, Vis, Work) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(Vis, Work);
        false ->
            Expr = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(Expr) of
                true -> xa_ref_scan_sym(al_str(Expr), Rem, Funs, Vis, Work);
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_ref_scan_loop(Rem, Funs, Vis, Work);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_ref_scan_loop(xa_rev_prepend(Expr, Rem), Funs, Vis, Work);
                        false ->
                            Hname = al_str(Hd),
                            case ((Hname =:= "quote") orelse (Hname =:= "__xa_vec_lit")) of
                                true -> xa_ref_scan_loop(Rem, Funs, Vis, Work);
                                false -> case ((Hname =:= "__xa_ffi_cb") andalso
                                    (is_list(Args) andalso Args =/= []) andalso
                                    is_list(al_car(Args))) of
                                    true -> xa_ref_scan_sym(al_car(Args), Rem, Funs, Vis, Work);
                                    false -> case (Hname =:= "__xa_uniq") of
                                        true -> xa_ref_scan_loop(
                                            case al_pairp(al_cdr(Args)) of
                                                true -> al_cons(al_nth(1, Args), Rem);
                                                false -> Rem
                                            end,
                                            Funs,
                                            Vis,
                                            Work
                                        );
                                        false -> case (Hname =:= "case") of
                                            true -> xa_ref_scan_loop(al_cons(al_car(Args), xa_ref_scan_push_case(al_cdr(Args), Rem)), Funs, Vis, Work);
                                            false -> case ((Hname =:= "let") orelse (Hname =:= "let*")) of
                                                true -> xa_ref_scan_let(Args, Rem, Funs, Vis, Work);
                                                false -> case (Hname =:= "mv-let") of
                                                    true -> xa_ref_scan_loop(xa_rev_prepend(al_cdr(Args), Rem), Funs, Vis, Work);
                                                    false -> case (Hname =:= "lambda") of
                                                        true -> xa_ref_scan_loop(xa_rev_prepend(al_nth(4, xa_parse_lambda_hdr(Args)), Rem), Funs, Vis, Work);
                                                        false -> case (Hname =:= "cond") of
                                                            true -> xa_ref_scan_loop(xa_leaf_cond_push(Args, Rem), Funs, Vis, Work);
                                                            false -> S1 = xa_rev_prepend(Args, Rem),
                                                            xa_ref_scan_sym(Hname, S1, Funs, Vis, Work)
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

%% Queues `let`/`let*` RHSs and body forms during tree-shaking reference scanning.
xa_ref_scan_let(Args, Rem, Funs, Vis, Work) ->
    Bnds = al_car(Args),
    Body = al_cdr(Args),
    S1 = xa_push_mc_rhss(Bnds, Rem),
    xa_ref_scan_loop(xa_rev_prepend(Body, S1), Funs, Vis, Work).

%% Marks a referenced defined function visited and enqueues it onto the tree-shaking BFS worklist.
xa_ref_scan_sym(Nm, Rem, Funs, Vis, Work) ->
    case al_null(xa_sb_has_p(Nm, Funs)) of
        true -> xa_ref_scan_loop(Rem, Funs, Vis, Work);
        false -> case al_truthy(xa_sb_has_p(Nm, Vis)) of
            true -> xa_ref_scan_loop(Rem, Funs, Vis, Work);
            false -> Nvis = xa_sb_put(Nm, true, Vis),
            xa_ref_scan_loop(Rem, Funs, Nvis, al_cons(Nm, Work))
        end
    end.

%% BFS reachability closure over the module call graph for dead-function elimination (tree shaking).
xa_shake_bfs_loop(Work, Funs, Vis) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> Vis;
        false ->
            Fname = al_car(Work),
            Rem = al_cdr(Work),
            Frec = xa_sb_get_val(Fname, Funs),
            case (Frec =:= nil orelse Frec =:= []) of
                true -> xa_shake_bfs_loop(Rem, Funs, Vis);
                false ->
                    Body = al_nth(3, Frec),
                    Res = xa_ref_scan_loop(Body, Funs, Vis, Rem),
                    xa_shake_bfs_loop(al_cdr(Res), Funs, al_car(Res))
            end
    end.

%% Seeds the tree-shaking visited set and BFS queue with root function names present in `funs`.
xa_shake_seed_names(Names, Funs, Vis, Work) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(Vis, Work);
        false ->
            Nm = al_car(Names),
            case al_null(xa_sb_has_p(Nm, Funs)) of
                true -> xa_shake_seed_names(al_cdr(Names), Funs, Vis, Work);
                false -> case al_truthy(xa_sb_has_p(Nm, Vis)) of
                    true -> xa_shake_seed_names(al_cdr(Names), Funs, Vis, Work);
                    false -> Nvis = xa_sb_put(Nm, true, Vis),
                    xa_shake_seed_names(al_cdr(Names), Funs, Nvis, al_cons(Nm, Work))
                end
            end
    end.

%% Collects all non-`defun-local` functions as default roots when no explicit `(export ...)` list is given.
xa_shake_collect_pub(Names, Locs, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Names),
            Hit = xa_sb_get(Nm, Locs),
            case (al_null((Hit =:= nil orelse Hit =:= [])) andalso al_truthy(al_cdr(Hit))) of
                true -> xa_shake_collect_pub(al_cdr(Names), Locs, Acc);
                false -> xa_shake_collect_pub(al_cdr(Names), Locs, al_cons(Nm, Acc))
            end
    end.

%% Filters `xcmfunord` down to reachable functions while preserving original deterministic emission order.
xa_shake_filter_ord(Names, Vis, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Names),
            case al_truthy(xa_sb_has_p(Nm, Vis)) of
                true -> xa_shake_filter_ord(al_cdr(Names), Vis, al_cons(Nm, Acc));
                false -> xa_shake_filter_ord(al_cdr(Names), Vis, Acc)
            end
    end.

%% Tree-shaking pass pruning unreachable functions from `xcmfunord` while keeping exports, top-levels, and
%% runtime/trace stdlib hooks.
xa_shake_mod_opts(Mod, Force, IncludeStdRoots) ->
    Exps = xa_cmod_xcmexports(Mod),
    case ((Exps =:= nil orelse Exps =:= []) andalso (Force =:= nil orelse Force =:= [])) of
        true -> Mod;
        false ->
            Funs = xa_cmod_xcmfuns(Mod),
            Stds0 = case al_truthy(IncludeStdRoots) of
                true ->
                    [
                        "xa-std-parse-lisp",
                        "xa-std-format-sexp",
                        "xa-std-format-program",
                        "xa-std-sort-keys",
                        "xa-std-f64-parse"
                    ];
                false -> nil
            end,
            Tfn = xa_cmod_trace_fn(Mod),
            Stds = case ((not (Tfn =:= nil orelse Tfn =:= [])) andalso (al_len(Tfn) > 0)) of
                true -> al_cons("xa-std-json-str", Stds0);
                false -> Stds0
            end,
            R0 = xa_shake_seed_names(Stds, Funs, nil, nil),
            Roots = Exps,
            case (Roots =:= nil orelse Roots =:= []) of
                true -> xa_shake_mod_pub(Mod, R0);
                false -> xa_shake_mod_finish(Mod, Roots, R0)
            end
    end.

%% Default tree-shaking entry point including mandatory stdlib runtime hooks (`parse-lisp`, `format-*`,
%% `sort-keys`, `f64-parse`).
xa_shake_mod(Mod, Force) ->
    xa_shake_mod_opts(Mod, Force, true).

%% Finishes tree shaking using all public (non-local) functions as roots when no explicit exports exist.
xa_shake_mod_pub(Mod, R0) ->
    Pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(Mod), xa_cmod_xcmlocals(Mod), nil),
    xa_shake_mod_finish(Mod, Pubs, R0).

%% Runs BFS reachability from root names plus top-level forms and installs the pruned `xcmfunord` in `xa-cmod`.
xa_shake_mod_finish(Mod, Roots, R0) ->
    Funs = xa_cmod_xcmfuns(Mod),
    R1 = xa_shake_seed_names(Roots, Funs, al_car(R0), al_cdr(R0)),
    R2 = xa_ref_scan_loop(xa_cmod_xcmtops(Mod), Funs, al_car(R1), al_cdr(R1)),
    Vis = xa_shake_bfs_loop(al_cdr(R2), Funs, al_car(R2)),
    Kept = xa_shake_filter_ord(xa_cmod_xcmfunord(Mod), Vis, nil),
    V = al_cdr(al_cdr(al_cdr(Mod))),
    xa_cmod_with_v(Mod, al_put(V, 1, Kept)).

%% Identifies expressions statically guaranteed to evaluate to a 61-bit tagged fixnum (literals and
%% unshadowed fixnum builtins).
xa_static_fix_expr_p(Expr, Pfix, Funs) ->
    case is_number(Expr) of
        true -> xa_fixnum_fits(Expr);
        false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
            true -> nil;
            false -> Hd = al_car(Expr),
            case al_null(is_atom(Hd)) of
                true -> nil;
                false ->
                    Hn = al_str(Hd),
                    case ((not al_null(xa_sb_has_p(Hn, Pfix))) orelse al_truthy(xa_sb_has_p(Hn, Funs))) of
                        true -> nil;
                        false ->
                            xa_str_in(
                                Hn,
                                "fx+",
                                "fx-",
                                "fx*",
                                "fx/",
                                "fxmod",
                                "fxand",
                                "fxor",
                                "fxxor",
                                "fxshl",
                                "fxshr",
                                "string-length",
                                "char-code",
                                "char-code-at",
                                "byte",
                                "length",
                                "len",
                                "vec-len",
                                "map-len",
                                "string-find",
                                "bytes-skip-ws",
                                "bytes-scan-atom",
                                "bytes-find-byte",
                                "slice-len",
                                "slice-ref",
                                "f64-vec-len",
                                "i64-vec-len",
                                "f32-vec-len",
                                "i32-vec-len",
                                "i32-vec-ref",
                                "u8-vec-len",
                                "u8-vec-ref",
                                "u8-vec-sum"
                            )
                    end
            end
        end
    end.

%% Identifies runtime-invoked stdlib hook functions excluded from internal fixnum-parameter specialization.
xa_fp_std_hook_p(Fn) ->
    ((Fn =:= "xa-std-parse-lisp") orelse
        (Fn =:= "xa-std-format-sexp") orelse
        (Fn =:= "xa-std-sort-keys") orelse
        (Fn =:= "xa-std-format-program") orelse
        (Fn =:= "xa-std-f64-parse")).

%% Builds an AVL set of exported function names whose calling conventions must stay polymorphic.
xa_fp_build_exp_set(Exps, Set) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> Set;
        false -> xa_fp_build_exp_set(al_cdr(Exps), xa_avl_put(al_car(Exps), true, Set))
    end.

%% Decides whether a function has closed call sites (local or unexported in whole-program build) eligible
%% for fixparam inference.
xa_fp_can_seed_p(Fn, Mod, Hasexps, Expset) ->
    case (al_truthy(Hasexps) andalso al_null(al_null(xa_sb_has_p(Fn, Expset)))) of
        true -> nil;
        false ->
            Lhit = xa_sb_get(Fn, xa_cmod_xcmlocals(Mod)),
            case (al_null((Lhit =:= nil orelse Lhit =:= [])) andalso al_truthy(al_cdr(Lhit))) of
                true -> true;
                false -> case (al_truthy(Hasexps) andalso (al_len(xa_cmod_xcmobjpfx(Mod)) =:= 0)) of
                    true -> case al_truthy(xa_fp_std_hook_p(Fn)) of
                        true -> nil;
                        false -> true
                    end;
                    false -> nil
                end
            end
    end.

%% Seeds candidate internal functions into the fixparam table with initial per-parameter flags (1 if
%% unmutated, 0 if mutated).
xa_fp_seed_locals(Names, Mod, Hasexps, Expset, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false ->
            Fn = al_car(Names),
            case al_null(xa_fp_can_seed_p(Fn, Mod, Hasexps, Expset)) of
                true -> xa_fp_seed_locals(al_cdr(Names), Mod, Hasexps, Expset, Tbl);
                false ->
                    Frec = xa_sb_get_val(Fn, xa_cmod_xcmfuns(Mod)),
                    Arity = al_nth(1, Frec),
                    case (Arity =:= 0) of
                        true -> xa_fp_seed_locals(al_cdr(Names), Mod, Hasexps, Expset, Tbl);
                        false ->
                            Body = al_nth(3, Frec),
                            Mres = xa_analyze_fn_body_with(al_nth(2, Frec), Body),
                            Mset = al_nth(2, Mres),
                            Flags = xa_fp_init_flags(al_nth(2, Frec), Mset, nil),
                            Ent = [0, 0, Flags],
                            xa_fp_seed_locals(al_cdr(Names), Mod, Hasexps, Expset, xa_sb_put(Fn, Ent, Tbl))
                    end
            end
    end.

%% Initializes per-parameter fixnum candidate flags to `1` for unmutated parameters and `0` for mutated ones.
xa_fp_init_flags(Params, Mset, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Pn = al_str(al_car(Params)),
            case al_null(xa_sb_has_p(Pn, Mset)) of
                true -> xa_fp_init_flags(al_cdr(Params), Mset, al_cons(1, Acc));
                false -> xa_fp_init_flags(al_cdr(Params), Mset, al_cons(0, Acc))
            end
    end.

%% Checks whether a variable name is currently proven fixnum in the local `pfix` AVL map.
xa_fp_pfix_has_p(Nm, Pfix) ->
    Hit = xa_avl_get(Nm, Pfix),
    case al_null((Hit =:= nil orelse Hit =:= [])) of true -> al_cdr(Hit); false -> nil end.

%% Tests whether a call argument is statically a fixnum expression or a known fixnum local variable.
xa_fp_arg_fix_p(Expr, Pfix, Funs) ->
    case al_truthy(xa_static_fix_expr_p(Expr, Pfix, Funs)) of
        true -> true;
        false -> case is_atom(Expr) of
            true -> xa_fp_pfix_has_p(al_str(Expr), Pfix);
            false -> nil
        end
    end.

%% Intersects a call site's argument fixnum-ness with the callee's parameter flags (preserving self-passing
%% params in self-recursion).
xa_fp_merge_args(Args, Pnames, Flags, Isself, Pfix, Funs, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            case (Flg =:= 0) of
                true -> xa_fp_merge_args(al_cdr(Args), al_cdr(Pnames), al_cdr(Flags), Isself, Pfix, Funs, al_cons(0, Acc));
                false ->
                    A0 = al_car(Args),
                    Pn = al_car(Pnames),
                    case (al_truthy(Isself) andalso is_atom(A0) andalso (al_str(A0) =:= Pn)) of
                        true -> xa_fp_merge_args(al_cdr(Args), al_cdr(Pnames), al_cdr(Flags), Isself, Pfix, Funs, al_cons(1, Acc));
                        false -> case al_truthy(xa_fp_arg_fix_p(A0, Pfix, Funs)) of
                            true -> xa_fp_merge_args(al_cdr(Args), al_cdr(Pnames), al_cdr(Flags), Isself, Pfix, Funs, al_cons(1, Acc));
                            false -> xa_fp_merge_args(al_cdr(Args), al_cdr(Pnames), al_cdr(Flags), Isself, Pfix, Funs, al_cons(0, Acc))
                        end
                    end
            end
    end.

%% Marks a function as escaped (first-class value or arity mismatch) so none of its parameters are assumed fixnum.
xa_fp_mark_escape(Nm, Tbl) ->
    Ent = xa_sb_get_val(Nm, Tbl),
    case (Ent =:= nil orelse Ent =:= []) of
        true -> Tbl;
        false ->
            Nent = [al_car(Ent), 1, al_nth(2, Ent)],
            xa_sb_put(Nm, Nent, Tbl)
    end.

%% Records a direct call site against the fixparam table, intersecting argument fixnum proofs or marking
%% escape on arity mismatch.
xa_fp_record_call(Hname, Args, Curfn, Pfix, Mod, Tbl) ->
    Ent = xa_sb_get_val(Hname, Tbl),
    case (Ent =:= nil orelse Ent =:= []) of
        true -> Tbl;
        false -> case (al_nth(1, Ent) =:= 1) of
            true -> Tbl;
            false -> Funs = xa_cmod_xcmfuns(Mod),
            Frec = xa_sb_get_val(Hname, Funs),
            case (not (xa_list_len(Args) =:= al_nth(1, Frec))) of
                true -> xa_fp_mark_escape(Hname, Tbl);
                false ->
                    Pnames = xa_param_names_list(al_nth(2, Frec), nil),
                    Isself = (Hname =:= Curfn),
                    Nflags = xa_fp_merge_args(Args, Pnames, al_nth(2, Ent), Isself, Pfix, Funs, nil),
                    case ((al_car(Ent) =:= 1) andalso (Nflags =:= al_nth(2, Ent))) of
                        true -> Tbl;
                        false -> xa_sb_put(Hname, [1, 0, Nflags], Tbl)
                    end
            end
        end
    end.

%% Clears fixnum knowledge for newly bound local variables (`mv-let`/`lambda`) that shadow outer bindings.
xa_fp_shadow_syms(Syms, Pfix) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Pfix;
        false -> xa_fp_shadow_syms(al_cdr(Syms), xa_avl_put(al_str(al_car(Syms)), nil, Pfix))
    end.

%% Seeds a function's local `pfix` map from the previous pass's proven fixnum-parameter flags.
xa_fp_seed_pfix(Params, Flags, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            Pn = al_str(al_car(Params)),
            Is1 = ((is_list(Flags) andalso Flags =/= []) andalso (al_car(Flags) =:= 1)),
            Rflags = case (is_list(Flags) andalso Flags =/= []) of
                true -> al_cdr(Flags);
                false -> nil
            end,
            xa_fp_seed_pfix(al_cdr(Params), Rflags, xa_avl_put(Pn, Is1, Acc))
    end.

%% Extends `pfix` for a `let` body with unmutated bindings whose RHS expressions are proven fixnums.
xa_fp_let_body_pfix(Bnds, Outerpfix, Mset, Funs, Npfix) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Npfix;
        false ->
            B = al_car(Bnds),
            Vn = al_str(al_car(B)),
            Rhs = al_nth(1, B),
            case (al_null(xa_sb_has_p(Vn, Mset)) andalso al_truthy(xa_fp_arg_fix_p(Rhs, Outerpfix, Funs))) of
                true -> xa_fp_let_body_pfix(al_cdr(Bnds), Outerpfix, Mset, Funs, xa_avl_put(Vn, true, Npfix));
                false -> xa_fp_let_body_pfix(al_cdr(Bnds), Outerpfix, Mset, Funs, xa_avl_put(Vn, nil, Npfix))
            end
    end.

%% Queues `let*` RHSs and incrementally propagates proven fixnum bindings into `pfix`.
xa_fp_push_letstar(Bnds, Curpfix, Mset, Funs, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(Curpfix, Stk);
        false ->
            B = al_car(Bnds),
            Vn = al_str(al_car(B)),
            Rhs = al_nth(1, B),
            S1 = al_cons(al_cons(Rhs, Curpfix), Stk),
            Npfix = case (al_null(xa_sb_has_p(Vn, Mset)) andalso al_truthy(xa_fp_arg_fix_p(Rhs, Curpfix, Funs))) of
                true -> xa_avl_put(Vn, true, Curpfix);
                false -> xa_avl_put(Vn, nil, Curpfix)
            end,
            xa_fp_push_letstar(al_cdr(Bnds), Npfix, Mset, Funs, S1)
    end.

%% Pushes only compound forms and symbols present in `tbl` paired with `pfix` onto the fixparam scan stack.
xa_fp_push_exprs_tbl(Pfix, Tbl, Acc, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            X = al_car(Xs),
            xa_fp_push_exprs_tbl(
                Pfix,
                Tbl,
                case ((is_list(X) andalso X =/= []) orelse
                    (is_atom(X) andalso al_truthy(xa_sb_has_p(al_str(X), Tbl)))) of
                    true -> al_cons(al_cons(X, Pfix), Acc);
                    false -> Acc
                end,
                al_cdr(Xs)
            )
    end.

%% Explicit-stack call-site and escape scanner driving inter-procedural fixnum-parameter inference.
xa_fp_scan_loop(Stk, Curfn, Mset, Mod, Tbl) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Tbl;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Pfix = al_cdr(Top),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                xa_fp_scan_loop(
                    Rem,
                    Curfn,
                    Mset,
                    Mod,
                    case al_truthy(xa_sb_has_p(Nm, Tbl)) of
                        true -> xa_fp_mark_escape(Nm, Tbl);
                        false -> Tbl
                    end
                );
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_fp_scan_loop(Rem, Curfn, Mset, Mod, Tbl);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_fp_scan_loop(xa_fp_push_exprs_tbl(Pfix, Tbl, Rem, Expr), Curfn, Mset, Mod, Tbl);
                        false ->
                            case Hd of
                                quote -> xa_fp_scan_loop(Rem, Curfn, Mset, Mod, Tbl);
                                'case' -> xa_fp_scan_loop(
                                    al_cons(al_cons(al_car(Args), Pfix), xa_push_case_clauses(al_cdr(Args), Pfix, Rem)),
                                    Curfn,
                                    Mset,
                                    Mod,
                                    Tbl
                                );
                                'let' -> xa_fp_scan_let(Args, Pfix, Rem, Curfn, Mset, Mod, Tbl);
                                'let*' -> xa_fp_scan_letstar(Args, Pfix, Rem, Curfn, Mset, Mod, Tbl);
                                'mv-let' -> xa_fp_scan_mvlet(Args, Pfix, Rem, Curfn, Mset, Mod, Tbl);
                                lambda -> xa_fp_scan_lam(Args, Pfix, Rem, Curfn, Mset, Mod, Tbl);
                                'cond' -> xa_fp_scan_loop(xa_push_cond_clauses(Args, Pfix, Rem), Curfn, Mset, Mod, Tbl);
                                _ -> Hname = al_str(Hd),
                                case ((al_len(Hname) > 0) andalso (al_at(Hname, 0) =:= 95)) of
                                    true ->
                                        case (Hname =:= "__xa_vec_lit") of
                                            true -> xa_fp_scan_loop(Rem, Curfn, Mset, Mod, Tbl);
                                            false -> case (Hname =:= "__xa_uniq") of
                                                true -> xa_fp_scan_loop(
                                                    case al_pairp(al_cdr(Args)) of
                                                        true -> al_cons(al_cons(al_nth(1, Args), Pfix), Rem);
                                                        false -> Rem
                                                    end,
                                                    Curfn,
                                                    Mset,
                                                    Mod,
                                                    Tbl
                                                );
                                                false -> Tbl2 = case (al_truthy(xa_sb_has_p(Hname, Tbl)) andalso al_null(xa_sb_has_p(Hname, Pfix))) of
                                                    true -> xa_fp_record_call(Hname, Args, Curfn, Pfix, Mod, Tbl);
                                                    false -> Tbl
                                                end,
                                                xa_fp_scan_loop(xa_fp_push_exprs_tbl(Pfix, Tbl2, Rem, Args), Curfn, Mset, Mod, Tbl2)
                                            end
                                        end;
                                    false ->
                                        Tbl2_1 = case (al_truthy(xa_sb_has_p(Hname, Tbl)) andalso al_null(xa_sb_has_p(Hname, Pfix))) of
                                            true -> xa_fp_record_call(Hname, Args, Curfn, Pfix, Mod, Tbl);
                                            false -> Tbl
                                        end,
                                        xa_fp_scan_loop(xa_fp_push_exprs_tbl(Pfix, Tbl2_1, Rem, Args), Curfn, Mset, Mod, Tbl2_1)
                                end
                            end
                    end
                end
            end
    end.

%% Fixparam scan step for `let`: scans RHSs in outer `pfix` and body with inferred fixnum bindings.
xa_fp_scan_let(Args, Pfix, Rem, Curfn, Mset, Mod, Tbl) ->
    Bnds = al_car(Args),
    Body = al_cdr(Args),
    S1 = xa_push_let_rhss(Bnds, Pfix, Rem),
    Bpfix = xa_fp_let_body_pfix(Bnds, Pfix, Mset, xa_cmod_xcmfuns(Mod), Pfix),
    xa_fp_scan_loop(xa_push_exprs_with(Bpfix, S1, Body), Curfn, Mset, Mod, Tbl).

%% Fixparam scan step for `let*` threading sequential fixnum binding facts through RHSs and body.
xa_fp_scan_letstar(Args, Pfix, Rem, Curfn, Mset, Mod, Tbl) ->
    Bnds = al_car(Args),
    Body = al_cdr(Args),
    Res = xa_fp_push_letstar(Bnds, Pfix, Mset, xa_cmod_xcmfuns(Mod), Rem),
    xa_fp_scan_loop(xa_push_exprs_with(al_car(Res), al_cdr(Res), Body), Curfn, Mset, Mod, Tbl).

%% Fixparam scan step for `mv-let`, shadowing multi-value bound names to unknown in the body.
xa_fp_scan_mvlet(Args, Pfix, Rem, Curfn, Mset, Mod, Tbl) ->
    Vars = xa_pure_param_names(al_car(Args), nil),
    Prod = al_nth(1, Args),
    Body = al_cdr(al_cdr(Args)),
    S1 = al_cons(al_cons(Prod, Pfix), Rem),
    Npfix = xa_fp_shadow_syms(Vars, Pfix),
    xa_fp_scan_loop(xa_push_exprs_with(Npfix, S1, Body), Curfn, Mset, Mod, Tbl).

%% Fixparam scan step for `lambda`, shadowing parameter names to unknown in the body.
xa_fp_scan_lam(Args, Pfix, Rem, Curfn, Mset, Mod, Tbl) ->
    Lh = xa_parse_lambda_hdr(Args),
    Ps = al_nth(1, Lh),
    Body = al_nth(4, Lh),
    Npfix = xa_fp_shadow_syms(Ps, Pfix),
    xa_fp_scan_loop(xa_push_exprs_with(Npfix, Rem, Body), Curfn, Mset, Mod, Tbl).

%% Precomputes `(fn params body mset)` records for functions mentioning any candidate in `raw0`, reusing `mres-tbl`.
xa_fp_prepare_defuns_with(Names, Funs, Raw0, MresTbl, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            Body = al_nth(3, Frec),
            case ((Body =:= nil orelse Body =:= []) orelse al_null(xa_o2_body_mentions_tbl_loop(Body, Raw0))) of
                true -> xa_fp_prepare_defuns_with(al_cdr(Names), Funs, Raw0, MresTbl, Acc);
                false ->
                    Params = al_nth(2, Frec),
                    Mhit = xa_sb_get_val(Fn, MresTbl),
                    Mset = case (not (Mhit =:= nil orelse Mhit =:= [])) of
                        true -> al_nth(2, Mhit);
                        false -> al_nth(2, xa_analyze_fn_body_with(Params, Body))
                    end,
                    xa_fp_prepare_defuns_with(
                        al_cdr(Names),
                        Funs,
                        Raw0,
                        MresTbl,
                        al_cons([Fn, Params, Body, Mset], Acc)
                    )
            end
    end.

%% Scans all prepared function bodies using the current known fixparam table to refine callee parameter flags.
xa_fp_scan_defuns(Defs, Known, Mod, Tbl) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Tbl;
        false ->
            Rec = al_car(Defs),
            Fn = al_car(Rec),
            Params = al_nth(1, Rec),
            Body = al_nth(2, Rec),
            Mset = al_nth(3, Rec),
            Pfix0 = xa_fp_seed_pfix(Params, xa_sb_get_val(Fn, Known), nil),
            Stk0 = xa_push_exprs_with(Pfix0, nil, Body),
            xa_fp_scan_defuns(al_cdr(Defs), Known, Mod, xa_fp_scan_loop(Stk0, Fn, Mset, Mod, Tbl))
    end.

%% Extracts proven fixparam flag lists for non-escaped functions that were called at least once.
xa_fp_finalize(Names, Rawtbl, Out) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Out;
        false ->
            Fn = al_car(Names),
            Ent = xa_sb_get_val(Fn, Rawtbl),
            case (Ent =:= nil orelse Ent =:= []) of
                true -> xa_fp_finalize(al_cdr(Names), Rawtbl, Out);
                false -> case ((al_car(Ent) =:= 1) andalso (al_nth(1, Ent) =:= 0)) of
                    true -> xa_fp_finalize(al_cdr(Names), Rawtbl, xa_sb_put(Fn, al_nth(2, Ent), Out));
                    false -> xa_fp_finalize(al_cdr(Names), Rawtbl, Out)
                end
            end
    end.

%% Executes one full fixparam analysis sweep over all functions and top-level forms and finalizes proven flags.
xa_fp_run_pass(Names, Defs, Tops, Known, Mod, Raw0) ->
    R1 = xa_fp_scan_defuns(Defs, Known, Mod, Raw0),
    R2 = case ((Tops =:= nil orelse Tops =:= []) orelse al_null(xa_o2_body_mentions_tbl_loop(Tops, R1))) of
        true -> R1;
        false -> xa_fp_scan_loop(xa_push_exprs_with(nil, nil, Tops), "", nil, Mod, R1)
    end,
    xa_fp_finalize(Names, R2, nil).

%% Up-to-3-pass inter-procedural fixnum-parameter inference reusing precomputed `mres-tbl` entries.
xa_infer_fixparams_with(Mod, MresTbl) ->
    Exps = xa_cmod_xcmexports(Mod),
    Hasexps = al_null((Exps =:= nil orelse Exps =:= [])),
    Expset = xa_fp_build_exp_set(Exps, nil),
    Names = xa_cmod_xcmfunord(Mod),
    Raw0 = xa_fp_seed_locals(Names, Mod, Hasexps, Expset, nil),
    case (Raw0 =:= nil orelse Raw0 =:= []) of
        true -> Mod;
        false ->
            Tops = xa_cmod_xcmtops(Mod),
            Defs = xa_fp_prepare_defuns_with(Names, xa_cmod_xcmfuns(Mod), Raw0, MresTbl, nil),
            Fix1 = xa_fp_run_pass(Names, Defs, Tops, nil, Mod, Raw0),
            Fix2 = case (Fix1 =:= nil orelse Fix1 =:= []) of
                true -> nil;
                false -> xa_fp_run_pass(Names, Defs, Tops, Fix1, Mod, Raw0)
            end,
            Fix3 = case (Fix1 =:= Fix2) of
                true -> Fix2;
                false -> xa_fp_run_pass(Names, Defs, Tops, Fix2, Mod, Raw0)
            end,
            V = al_cdr(al_cdr(al_cdr(Mod))),
            xa_cmod_with_v(Mod, al_put(V, 17, Fix3))
    end.

%% Up-to-3-pass inter-procedural fixnum-parameter inference populating `xcmfixparams` (slot 17) to skip
%% fixnum tag checks.
xa_infer_fixparams(Mod) ->
    xa_infer_fixparams_with(Mod, nil).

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

al_vecp({al_vec, _}) -> true;
al_vecp(_) -> false.

