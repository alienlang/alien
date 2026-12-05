% [Alien pure view (erlang) | 531 fns, 0 structs | 6 effectful]
-module(alien_mod).
-export([xar_write_stdout/1, xar_write_stderr/1, xar_err/1, xar_rev_append/2, xar_append_fast/2, xar_map_list_loop/3, xar_map_list/2, xar_all_p/2, xar_filter_loop/3, xar_filter/2, xar_proper_list_len_loop/2, xar_proper_list_len/1, xar_proper_list_p/1, xar_ms_since/1, xar_format_ms/1, xar_regular_file_p/1, xar_safe_unlink/1, xar_path_join/2, xar_count_lines_loop/4, xar_count_lines/1, xar_str_contains_p/2, xar_spaces_loop/2, xar_indent/1, xar_indent2/1, xar_lang_indent/2, xar_lang_unit/1, xar_indent_cont_loop/6, xar_indent_cont/2, xar_list_needs_wrap_p/3, xar_fmt_delim_items_loop/4, xar_fmt_delim/6, xar_fmt_bin_chain_loop/5, xar_fmt_bin_chain/4, xar_has_depth0_nl_loop/6, xar_wrap_py_cond/1, xar_hex_nibble/1, xar_escape_ctrl/1, xar_escape_str_loop/5, xar_escape_str/1, xar_cont_p/5, xar_utf8_seq_len/3, xar_bad_byte_esc/2, xar_ascii_scan4/3, xar_find_non_ascii/3, xar_find_non_ascii_tail/3, xar_fix_bytes/2, xar_list_to_set_loop/2, xar_list_to_set/1, xar_vec_to_list_loop/3, xar_vec_to_list/1, xar_compact_str_loop/6, xar_sanitize_comment_loop/6, xar_sanitize_comment/2, xar_annotate_line/2, xar_t11_synth_def_p/1, xar_t11_src_view/1, xar_skip_shebang/2, xar_skip_ws/3, xar_find_bs_before/3, xar_bar_end/3, xar_atom_end/4, xar_vl_list/2, xar_vl_vec/3, xar_vl/1, xar_lc_first/1, xar_has_vec_loop/1, xar_parse_lisp/1, xar_kw_py/0, xar_kw_js/0, xar_kw_rust/0, xar_kw_map/1, xar_is_alnum_or_under/1, xar_cap_cc/1, xar_is_camel/1, xar_san_special/3, xar_san_loop/7, xar_fix_ident_head/2, xar_last_slash_loop/4, xar_split_dot_loop/5, xar_fmt_mod_segs/4, xar_fmt_mod_path/3, xar_kw_lang_from_map/1, xar_sanitize_ident/3, xar_qual_prefix_ok/3, xar_top_slash_sym_p/2, xar_sanitize_ident_base/3, xar_pascal_loop/5, xar_pascal_ident/2, xar_mod_flat_segs_loop/4, xar_mod_pascal_segs_loop/3, xar_mod_flat_pfx/3, xar_mod_pascal_pfx/2, xar_inline_mod_p/2, xar_inline_mod_root_p/2, xar_ts_resolve_alias_pfx/3, xar_mod_has_def_p/3, xar_mod_has_type_p/3, xar_top_type_p/2, xar_resolve_mod_sym/4, xar_lookup_pascal_in/5, xar_lookup_pascal/3, xar_env_empty/1, xar_env_empty_s/2, xar_env_rmap/1, xar_env_used/1, xar_env_kw/1, xar_env_curmod/1, xar_env_aliases/1, xar_env_unqual/1, xar_env_with_mod/4, xar_env_with_used/2, xar_merge_used_loop/2, xar_env_fresh_loop/4, xar_env_alloc/4, xar_env_loc_marks_loop/2, xar_env_loc_marks/1, xar_env_alloc_wild/4, xar_env_lookup_in_opt/5, xar_env_lookup_in/4, xar_env_lookup/3, xar_env_lookup_str/3, xar_mangle_fresh/4, xar_mangle_reserved/1, xar_internal_names/0, xar_mangle_marks/2, xar_user_defs_loop/2, xar_qual_mods_loop/2, xar_mangle_marks_pfx/3, xar_mangle_bases_and_map/5, xar_mangle_assign2/10, xar_mark_internal/2, xar_top_slash_mark_one/3, xar_top_slash_field_marks/4, xar_top_slash_marks_loop/3, xar_top_slash_marks/2, xar_synth_ctor_names/3, xar_name_set/2, xar_build_mangle/3, xar_merge_map/2, xar_merge_keys/3, xar_stbl_kw/2, xar_pascal_key_p/1, xar_pascal_ulow/2, xar_pascal_collect/4, xar_pascal_fresh/4, xar_pascal_assign/4, xar_pascal_apply/3, xar_fix_pascal_collisions/1, xar_strip_bang/1, xar_ty_is_unique_p/1, xar_tparam_elt_name/1, xar_sym_raw_strs/2, xar_tparam_elt_constraints/1, xar_tparam_strs/2, xar_split_type_hdr/1, xar_all_syms_p/1, xar_tparam_constrained_p/1, xar_fn_hdr_p/1, xar_hdr_constraints_loop/2, xar_hdr_constraints/1, xar_tparam_bounds/3, xar_any_bounds_p/1, xar_split_fn_hdr/1, xar_stbl_with_tpset/2, xar_str_in_list_p/2, xar_bounds_add_traits/5, xar_stbl_bounds_map/6, xar_stbl_with_bounds_in/5, xar_stbl_with_bounds/4, xar_cur_bound_tvs_in/3, xar_cur_bound_tvs/2, xar_cur_bound_tv_in/3, xar_cur_bound_tv/2, xar_stbl_put_param_tys_loop/2, xar_stbl_with_param_tys/2, xar_ty_is_fn_p/1, xar_ty_sized_len/1, xar_list_last/1, xar_infer_arg_ty/2, xar_stbl_let_tys_loop/3, xar_stbl_letstar_tys_loop/2, xar_stbl_let_tys/4, xar_stbl_lambda_tys/3, xar_stbl_mvlet_tys_loop/4, xar_stbl_mvlet_tys/4, xar_stbl_pat_tys_fields/5, xar_stbl_pat_tys_or/5, xar_stbl_pat_tys_loop/5, xar_stbl_clear_match_scrut/1, xar_stbl_pat_tys/4, xar_trait_dispatch_idxs_loop/4, xar_trait_dispatch_idxs/2, xar_ty_match_bound_tv/3, xar_rust_pick_tv_from_idxs/6, xar_rust_pick_tv_from_args/4, xar_rust_arg_is_concrete_p/3, xar_rust_any_idx_concrete_p/5, xar_rust_call_bound_tv_in/4, xar_rust_call_bound_tv/3, xar_rust_clone_bound_args_typed/4, xar_rust_coerce_trait_str_args/4, xar_stbl_with_evset/2, xar_stbl_with_hdr_params/3, xar_cur_evset/1, xar_eff_tpset/2, xar_stbl_rust_dyn/2, xar_tparam_fresh/3, xar_disambig_tparams_loop/6, xar_eff_var_str_p/1, xar_partition_tparams_loop/3, xar_partition_tparams/1, xar_value_tparams/1, xar_trait_form_p/1, xar_trait_hdr/1, xar_trait_default_def_p/1, xar_trait_bodyless_def_p/1, xar_t11_marker_p/1, xar_default_as_decl/1, xar_trait_methods/1, xar_trait_defaults/1, xar_trait_default_lows/1, xar_trait_supers/1, xar_trait_super_raws/1, xar_trait_super_closure/2, xar_strip_rest_marker/2, xar_trait_method_parts/1, xar_impl_form_p/1, xar_impl_cons_shape_p/1, xar_impl_param_p/1, xar_impl_cons/1, xar_impl_hdr/1, xar_impl_members/1, xar_ty_expr_label_in/3, xar_ty_expr_label/1, xar_label_ident_loop/4, xar_label_ident/1, xar_key_mod/1, xar_key_base/1, xar_slash_to_dash_loop/4, xar_slash_to_dash/1, xar_impl_base_raw_in/3, xar_impl_base_raw/2, xar_impl_member_rename/3, xar_impl_member_generic/2, xar_impl_member_name/1, xar_impl_renamed_members_in/3, xar_impl_renamed_members/1, xar_param_syms/2, xar_make_forwarder_def_in/3, xar_make_forwarder_def/2, xar_trait_fwd_defs_loop/5, xar_trait_forwarder_defs/2, xar_trait_disp_defs_loop/5, xar_trait_dispatch_defs/2, xar_impl_expansion_parts_in/4, xar_impl_expansion_defs/2, xar_expand_impl_forms_ctx/4, xar_expand_impl_forms_in/4, xar_expand_impl_forms/2, xar_subst_tyvar/3, xar_name_norm/1, xar_user_norms/1, xar_fresh_name/2, xar_trait_default_fn_sym/2, xar_trait_default_ref/2, xar_default_parts/1, xar_trait_self_bound/3, xar_trait_default_fn_def/3, xar_default_mono_p/2, xar_trait_default_stub/4, xar_impl_mono_stub_lows/1, xar_impl_default_stub_lows/1, xar_impl_member_stub_p/2, xar_synth_def_p/2, xar_trait_synth_names/1, xar_t11_desugar/2, xar_num_kind_of_type/1, xar_num_type_uses/1, xar_np_expr/4, xar_np_def/4, xar_t11_num_pass/2, xar_num_impls_last/2, xar_t11_prepare/2, xar_t11_stbl/3, xar_t11_fresh/2, xar_t11_int_name/2, xar_t11_num_name/1, xar_t11_num_prelude/2, xar_t11_erl_num_helpers/1, xar_def_sig_parts/1, xar_bang_sym_p/1, xar_bang_sym_name/1, xar_cap_type_arg_p/1, xar_evset_eff_arg_p/3, xar_builtin_type_ctor_p/1, xar_eff_type_arg_p/3, xar_strip_eff_args_loop/4, xar_any_eff_shaped_arg_p/1, xar_strip_eff_type_args/4, xar_vec_len_lit/1, xar_vec_tail_len/1, xar_prim_vec_len/1, xar_prim_vec_head_p/1, xar_len_cmt/1, xar_prim_vec_elem/2, xar_go_prim_vec_elem/1, xar_cpp_prim_vec_elem/1, xar_erl_prim_vec_elem/1, xar_disambig_tparams/3, xar_known_prim_type_p/1, xar_all_tparams_has_p/2, xar_resolve_type_tparams/3, xar_has_zero_type_in_ctx_p/3, xar_is_type_expr_list_ctx_p/4, xar_is_type_expr_ctx_p/4, xar_is_type_expr_in_p/3, xar_is_type_expr_p/2, xar_split_typed_param/1, xar_split_typed_item/1, xar_split_let_lhs/1, xar_paren_close_idx/4, xar_paren_wrapped_p/1, xar_flatten_or_args_loop/2, xar_flatten_or_args/1, xar_ty_nil_member_p/1, xar_or_split_nil_loop/3, xar_ty_opt_p/1, xar_canon_or_nil_ty/1, xar_type_alias_target/3, xar_expand_ty_alias/4, xar_dedup_strs_loop/3, xar_dedup_strs/1, xar_strip_blk_cmts/1, xar_strip_blk_cmts_list/2, xar_render_type_list_in/6, xar_render_type_list/5, xar_ts_fn_args_loop/3, xar_render_type_in/5, xar_render_type/4, xar_tparam_strs_to_set/2, xar_ext_type_app_p/2, xar_any_eff_arg_for_evset_p/2, xar_struct_fields_ctx/4, xar_struct_fields_with/3, xar_struct_fields/2, xar_field_names_loop/2, xar_field_tys_loop/3, xar_split_contracts_loop/4, xar_cap_name_valid_p/1, xar_cap_sym_valid_p/1, xar_cap_sym_valid_ev_p/2, xar_cap_list_valid_p/1, xar_cap_list_valid_ev_p/2, xar_cap_spec_valid_p/1, xar_cap_spec_valid_ev_p/2, xar_eff_sym_valid_p/1, xar_eff_spec_valid_p/1, xar_cap_spec_pure_p/1, xar_split_defun_cap_ev/2, xar_split_defun_cap/1, xar_fmt_cap_spec_list/2, xar_fmt_cap_spec/1, xar_split_ret_refinement_tp/4, xar_split_ret_refinement_ctx/3, xar_split_ret_refinement/2, xar_split_defun_body/1, xar_split_defun_parts_ev/2, xar_split_defun_parts_ex/1, xar_split_defun_parts/1, xar_push_list_rev/2, xar_is_io_builtin_p/1, xar_prescan_expr_loop/6, xar_data_fields_have_name_p/3, xar_data_variants_have_field_p/3, xar_data_pick_dtag_loop/3, xar_data_pick_dtag/1, xar_data_self_flags/3, xar_scan_decl_cases/1, xar_doc_strip_semi/3, xar_doc_strip_cr/3, xar_doc_divider_loop/4, xar_doc_add_comment_line/4, xar_doc_blank_loop/3, xar_doc_blank_line_p/1, xar_doc_trim_head/1, xar_doc_finalize/1, xar_doc_put/3, xar_doc_skip_ws/5, xar_scan_docblocks_loop/11, xar_scan_docblocks/1, xar_pascal_base_for/2, xar_add_tparams_map/2, xar_mod_add_struct_def_names/3, xar_mod_add_data_var_defs/2, xar_mod_add_variant_field_defs/3, xar_prescan_mod_exps/3, xar_mod_put_def/3, xar_data_var_raws/2, xar_prescan_data_variants/5, xar_impl_rec_form/1, xar_impl_rec_mod/1, xar_impl_rec_al/1, xar_impl_rec_uq/1, xar_impl_rec_env/2, xar_ctx_extract_pfx_loop/5, xar_ctx_aliases/1, xar_ctx_unqual/1, xar_resolve_trait_key_raw/5, xar_resolve_trait_key_env/3, xar_resolve_trait_key_ctx/3, xar_method_trait_in/3, xar_prescan_trait_methods/5, xar_prescan_trait/4, xar_put_exp_list/2, xar_prescan_expand_trait_exps_loop/4, xar_prescan_expand_trait_exps/2, xar_prescan_impl_names/3, xar_prescan_impl_ctx/4, xar_trait_form_of/2, xar_trait_impl_recs/2, xar_trait_impls/2, xar_impl_is_last_rec_p/3, xar_impl_is_last_in_mod_p/4, xar_trait_has_impl_in_mod_p/2, xar_method_trait/2, xar_trait_owns_method_p/3, xar_trait_pascal_in/5, xar_trait_pascal/3, xar_prescan_type_hdrs_loop/4, xar_mod_ctx_empty/1, xar_mod_ctx_add_only/3, xar_mod_ctx_add_all_mod/3, xar_mod_ctx_add_only_keys/3, xar_mod_ctx_apply_import/3, xar_prescan_type_fields_loop/4, xar_prescan_param_preds/2, xar_prescan_top_loop_mod/13, xar_prescan_varfns_loop/3, xar_lambda_rest_k/1, xar_prescan_lamvars_put/3, xar_prescan_lamvars_binds/2, xar_prescan_lamvars_params/2, xar_prescan_lamvars_push/2, xar_prescan_lamvars_loop/2, xar_lamvar_call_k/2, xar_sized_vec_push/3, xar_sized_vec_child_tpset/2, xar_sized_vec_form_p/3, xar_prescan_sized_vec_loop/2, xar_prescan_top_loop/11, xar_prescan_with_cases/2, xar_prescan/1, xar_format_effects/1, xar_render_py_tvar_names/2, xar_render_banner/2]).
-export_type([xar_strlist/0, xar_strset/0, xar_strmap/0, xar_parseres/0, xar_mapfn/2, xar_pred/1]).

%% Shared type aliases for common renderer containers and pure higher-order callbacks.
-type xar_strlist() :: list(string()).

-type xar_strset() :: #{string() => boolean()}.

-type xar_strmap() :: #{string() => string()}.

-type xar_parseres() :: {boolean(), any()}.

-type xar_mapfn(A, B) :: fun((A) -> B).

-type xar_pred(A) :: fun((A) -> boolean()).

%% Hygienic 3-way language dispatch (evaluates lang once): py | js/ts | rust.
% @macro
xar_lang_case(Lang, PyExpr, JsExpr, RsExpr) ->
    ['let', [['lang#', Lang]], ['if', [equal, 'lang#', "py"], PyExpr, ['if', ['or', [equal, 'lang#', "js"], [equal, 'lang#', "ts"]], JsExpr, RsExpr]]].

%% Discovered pure macro (via alien-fmt --discover-macros)
%% Two-way string-equality shorthand used across dispatch checks to avoid repeating `equal`.
% @macro
xar_str_eq2(X, A, B) ->
    ['or', [equal, X, A], [equal, X, B]].

%% Flush the pending source span [seg, i) of a byte-slicing scanner onto its reversed output list.
% @macro
xar_core_m_flush(S, Seg, I, Acc) ->
    ['if', ['fx>', I, Seg], [cons, [sub, S, Seg, I], Acc], Acc].

%% Hygienic multi-substring assertion helper (evaluates hay once).
% @macro
xar_has_all_in(H, Needles) ->
    case (Needles =:= nil orelse Needles =:= []) of
        true -> ['not', nil];
        false ->
            case al_null(al_cdr(Needles)) of
                true -> ['xar-str-contains-p', H, al_car(Needles)];
                false -> ['and', ['xar-str-contains-p', H, al_car(Needles)], (['xar-has-all-in'] ++ [H] ++ al_cdr(Needles))]
            end
    end.

%% Evaluate the haystack once and assert that every listed substring appears in it.
% @macro
xar_has_all(Hay, Needles) ->
    case (Needles =:= nil orelse Needles =:= []) of
        true -> [progn, Hay, ['not', nil]];
        false -> ['let', [['h#', Hay]], (['xar-has-all-in'] ++ ['h#'] ++ Needles)]
    end.

%% Self-test parse-and-report wrapper (single-eval, 0-body safe).
% @macro
xar_with_parsed(Label, FormsVar, SrcExpr, Body) ->
    Bforms = case (Body =:= nil orelse Body =:= []) of
        true -> [nil];
        false -> Body
    end,
    ['let', [['lbl#', Label], ['pres#', ['xar-parse-lisp', SrcExpr]]], ['if', [null, [car, 'pres#']], ['xar-st-report', 'lbl#', nil, [cdr, 'pres#']], (['let'] ++ [[[FormsVar, [cdr, 'pres#']]]] ++ Bforms)]].

%% Write rendered py/js to temp dir, validate with python3/node, unlink, run body.
% @macro
xar_with_py_js_check(Td, Stem, PyOut, JsOut, PyOk, PyErr, JsOk, JsErr, Body) ->
    Bforms = case (Body =:= nil orelse Body =:= []) of
        true -> [nil];
        false -> Body
    end,
    ['let*', [['td#', Td], ['stem#', Stem], ['pyo#', PyOut], ['jso#', JsOut], ['pyp#', ['xar-path-join', 'td#', [cat, 'stem#', ".py"]]], ['jsp#', ['xar-path-join', 'td#', [cat, 'stem#', ".js"]]]], [progn, ['write-file', 'pyp#', 'pyo#'], ['write-file', 'jsp#', 'jso#'], [bind, [PyOk, PyErr], ['xar-validate-py', 'pyp#'], [bind, [JsOk, JsErr], ['xar-validate-js', 'jsp#'], ([progn] ++ [['xar-safe-unlink', 'pyp#']] ++ [['xar-safe-unlink', 'jsp#']] ++ Bforms)]]]].

%% Write rendered output bytes directly to stdout (fd 1) without appending an extraneous trailing newline.
% !caps: !io
% -spec xar_write_stdout(string()) -> any().
xar_write_stdout(S) ->
    case (al_len(S) =:= 0) of
        true -> nil;
        false -> write_stdout(S)
    end.

%% Write a diagnostic directly to stderr (fd 2), never falling back to stdout.
% !caps: !io
% -spec xar_write_stderr(string()) -> any().
xar_write_stderr(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (al_at(S, -1) =:= 10) of
            true -> print_err(al_sub(S, 0, al_wrap((N - 1))));
            false -> print_err(S)
        end
    end.

%% Emit a prefixed `alien-render: error:` message to stderr and return CLI exit code 1.
% !caps: (!io !fs)
% -spec xar_err(string()) -> integer().
xar_err(Msg) ->
    xar_write_stderr(("alien-render: error: " ++ Msg ++ "\n")),
    1.

%% Tail-recursive `rev-append` prepending reversed list elements onto an existing tail without stack
%% growth.
% -spec xar_rev_append(list(A), any()) -> any().
xar_rev_append(Rxs, Tail) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Tail;
        false -> xar_rev_append(al_cdr(Rxs), al_cons(al_car(Rxs), Tail))
    end.

%% Tail-recursive list concatenation built on `xar-rev-append` for pure-by-default stack safety.
% -spec xar_append_fast(list(A), list(A)) -> list(A).
xar_append_fast(Xs, Ys) ->
    xar_rev_append(lists:reverse(Xs), Ys).

%% Tail-recursively apply a pure transform function to every element of a list.
% -spec xar_map_list_loop(list(A), xar_mapfn(A, B), list(B)) -> list(B).
xar_map_list_loop(Xs, F, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xar_map_list_loop(al_cdr(Xs), F, al_cons(F(al_car(Xs)), Acc))
    end.

%% Map a pure checked function over a list preserving element order.
% -spec xar_map_list(list(A), xar_mapfn(A, B)) -> list(B).
xar_map_list(Xs, F) ->
    xar_map_list_loop(Xs, F, nil).

%% Check whether a pure predicate holds for every element of a list.
% -spec xar_all_p(list(A), xar_pred(A)) -> boolean().
xar_all_p(Xs, Pred) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(Pred(al_car(Xs))) of
            true -> xar_all_p(al_cdr(Xs), Pred);
            false -> nil
        end
    end.

%% Tail-recursive accumulator keeping only the list elements a pure predicate accepts.
% -spec xar_filter_loop(list(A), xar_pred(A), list(A)) -> list(A).
xar_filter_loop(Xs, Pred, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xar_filter_loop(
                al_cdr(Xs),
                Pred,
                case al_truthy(Pred(al_car(Xs))) of
                    true -> al_cons(al_car(Xs), Acc);
                    false -> Acc
                end
            );
            false -> lists:reverse(Acc)
        end
    end.

%% Keep the elements of a list a pure predicate accepts, preserving order and tolerating a dotted tail.
% -spec xar_filter(list(A), xar_pred(A)) -> list(A).
xar_filter(Xs, Pred) ->
    xar_filter_loop(Xs, Pred, nil).

%% Tail-recursive accumulator measuring a proper list's length, returning -1 if a dotted tail is
%% encountered.
xar_proper_list_len_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xar_proper_list_len_loop(al_cdr(Xs), al_wrap((Acc + 1)));
            false -> -1
        end
    end.

%% Return the length of a proper list, or -1 for improper/dotted lists.
xar_proper_list_len(Xs) ->
    xar_proper_list_len_loop(Xs, 0).

%% Predicate checking that a value is nil or a nil-terminated proper list.
xar_proper_list_p(Xs) ->
    (xar_proper_list_len(Xs) >= 0).

%% Compute non-negative elapsed milliseconds since a monotonic nanosecond timestamp.
% !caps: !io
xar_ms_since(T0) ->
    Dt = (sys_time_ns() - T0),
    case (Dt < 0) of
        true -> 0;
        false -> al_div(Dt, 1000000)
    end.

%% Format a nanosecond duration as rounded milliseconds with one decimal digit (e.g. `12.3`).
xar_format_ms(DtNs) ->
    SafeDt = case (DtNs < 0) of
        true -> 0;
        false -> DtNs
    end,
    Tenths = al_div((SafeDt + 50000), 100000),
    Whole = al_div(Tenths, 10),
    Frac = al_mod(Tenths, 10),
    (al_str(Whole) ++ "." ++ al_str(Frac)).

%% Return true if a path exists on disk and is not a directory.
% !caps: !fs-ro
xar_regular_file_p(Path) ->
    St = sys_stat(Path),
    ((not (St =:= nil orelse St =:= [])) andalso (not al_truthy(al_nth(3, St)))).

%% Unlink a temporary file only if the path is non-nil and refers to an existing regular file.
% !caps: !fs
xar_safe_unlink(Path) ->
    case ((not (Path =:= nil orelse Path =:= [])) andalso al_truthy(xar_regular_file_p(Path))) of
        true -> sys_unlink(Path);
        false -> nil
    end.

%% Join a directory prefix and child path with `/`, avoiding duplicate slashes.
% -spec xar_path_join(string(), string()) -> string().
xar_path_join(Dir, Name) ->
    case (al_len(Dir) =:= 0) of
        true -> Name;
        false -> case (al_at(Dir, al_wrap((al_len(Dir) - 1))) =:= 47) of
            true -> (Dir ++ Name);
            false -> (Dir ++ "/" ++ Name)
        end
    end.

%% Tail-recursively count newline bytes in a buffer using SSE2 `bytes-find-byte`.
% -spec xar_count_lines_loop(string(), integer(), integer(), integer()) -> integer().
xar_count_lines_loop(S, I, N, Acc) ->
    Hit = bytes_find_byte(S, I, 10),
    case (Hit < 0) of
        true -> Acc;
        false -> xar_count_lines_loop(S, al_wrap((Hit + 1)), N, al_wrap((Acc + 1)))
    end.

%% Count logical lines in a rendered source string, counting a final unterminated line as one.
% -spec xar_count_lines(string()) -> integer().
xar_count_lines(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> 0;
        false ->
            Nls = xar_count_lines_loop(S, 0, N, 0),
            case (al_at(S, al_wrap((N - 1))) =:= 10) of
                true -> Nls;
                false -> al_wrap((Nls + 1))
            end
    end.

%% Return true if a haystack byte string contains the given substring.
% -spec xar_str_contains_p(string(), string()) -> boolean().
xar_str_contains_p(Hay, Needle) ->
    case (al_len(Needle) =:= 0) of
        true -> true;
        false -> (string_find(Hay, Needle, 0) >= 0)
    end.

%% Build a run of spaces in 8-space chunks for deep indentation levels beyond the precomputed cache.
% -spec xar_spaces_loop(integer(), xar_strlist()) -> string().
xar_spaces_loop(N, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> case (N >= 8) of
            true -> xar_spaces_loop(al_wrap((N - 8)), al_cons("        ", Acc));
            false -> xar_spaces_loop(al_wrap((N - 1)), al_cons(" ", Acc))
        end
    end.

%% Return 4-space indentation for Python and Rust output, fast-pathing nesting depths 0..6.
% -spec xar_indent(integer()) -> string().
xar_indent(Lvl) ->
    case Lvl of
        0 -> "";
        1 -> "    ";
        2 -> "        ";
        3 -> "            ";
        4 -> "                ";
        5 -> "                    ";
        6 -> "                        ";
        _ -> xar_spaces_loop(al_wrap((Lvl * 4)), nil)
    end.

%% Return 2-space indentation for JS/TS output, fast-pathing nesting depths 0..6.
% -spec xar_indent2(integer()) -> string().
xar_indent2(Lvl) ->
    case Lvl of
        0 -> "";
        1 -> "  ";
        2 -> "    ";
        3 -> "      ";
        4 -> "        ";
        5 -> "          ";
        6 -> "            ";
        _ -> xar_spaces_loop(al_wrap((Lvl * 2)), nil)
    end.

%% Select 2-space indentation for JS/TS and 4-space indentation for Python/Rust.
% -spec xar_lang_indent(string(), integer()) -> string().
xar_lang_indent(Lang, Lvl) ->
    case al_truthy(xar_str_eq2(Lang, "js", "ts")) of
        true -> xar_indent2(Lvl);
        false -> xar_indent(Lvl)
    end.

%% Return one indentation step string for any supported human target language.
% -spec xar_lang_unit(string()) -> string().
xar_lang_unit(Lang) ->
    case al_truthy(xar_str_eq2(Lang, "js", "ts")) of
        true -> "  ";
        false -> case (Lang =:= "go") of
            true -> "\t";
            false -> "    "
        end
    end.

%% Tail-recursively prepend PAD after every non-trailing newline that is not followed by another newline.
% -spec xar_indent_cont_loop(string(), integer(), integer(), string(), integer(), xar_strlist()) -> string().
xar_indent_cont_loop(S, I, N, Pad, Seg, Acc) ->
    Pos = string_find(S, "\n", I),
    case (Pos < 0) of
        true -> bytes_concat(lists:reverse(xar_core_m_flush(S, Seg, N, Acc)));
        false ->
            Nxt = al_wrap((Pos + 1)),
            case ((Nxt >= N) orelse (al_at(S, Nxt) =:= 10)) of
                true -> xar_indent_cont_loop(S, Nxt, N, Pad, Nxt, al_cons(al_sub(S, Seg, Nxt), Acc));
                false -> xar_indent_cont_loop(S, Nxt, N, Pad, Nxt, [Pad | al_cons(al_sub(S, Seg, Nxt), Acc)])
            end
    end.

%% Align continuation lines (lines 2..N) of a multi-line expression string S to indent prefix PAD.
% -spec xar_indent_cont(string(), string()) -> string().
xar_indent_cont(S, Pad) ->
    case ((al_len(Pad) =:= 0) orelse (string_find(S, "\n", 0) < 0)) of
        true -> S;
        false -> xar_indent_cont_loop(S, 0, al_len(S), Pad, 0, nil)
    end.

%% Check whether a sequence of rendered items contains any newline or exceeds LIMIT columns on one line.
% -spec xar_list_needs_wrap_p(xar_strlist(), integer(), integer()) -> boolean().
xar_list_needs_wrap_p(Items, Total, Limit) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> (Total > Limit);
        false ->
            It = al_car(Items),
            case (string_find(It, "\n", 0) >= 0) of
                true -> true;
                false ->
                    NextTot = al_wrap((Total + al_wrap((al_len(It) + case al_null(al_cdr(Items)) of
    true -> 0;
    false -> 2
end)))),
                    case (NextTot > Limit) of
                        true -> true;
                        false -> xar_list_needs_wrap_p(al_cdr(Items), NextTot, Limit)
                    end
            end
    end.

%% Render wrapped delimited items one per indented line, optionally omitting the trailing comma on the last item.
% -spec xar_fmt_delim_items_loop(xar_strlist(), string(), boolean(), xar_strlist()) -> string().
xar_fmt_delim_items_loop(Items, Unit, Trail, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            It = xar_indent_cont(al_car(Items), Unit),
            Rem = al_cdr(Items),
            EndS = case ((not (Rem =:= nil orelse Rem =:= [])) orelse al_truthy(Trail)) of
                true -> ",\n";
                false -> "\n"
            end,
            xar_fmt_delim_items_loop(Rem, Unit, Trail, al_cons((Unit ++ It ++ EndS), Acc))
    end.

%% Format OPEN + ITEMS + CLOSE inline when short and single-line, or wrapped across indented lines when long.
% -spec xar_fmt_delim(string(), string(), xar_strlist(), string(), boolean(), integer()) -> string().
xar_fmt_delim(Open, Close, Items, Unit, Trail, Limit) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> (Open ++ Close);
        false -> case (al_null(al_cdr(Items)) andalso (string_find(al_car(Items), "\n", 0) < 0)) of
            true -> (Open ++ al_car(Items) ++ Close);
            false -> case al_truthy(xar_list_needs_wrap_p(Items, al_wrap((al_len(Open) + al_len(Close))), Limit)) of
                true -> (Open ++ "\n" ++ xar_fmt_delim_items_loop(Items, Unit, Trail, nil) ++ Close);
                false -> (Open ++ string_join(Items, ", ") ++ Close)
            end
        end
    end.

%% Render wrapped binary-operator operands with trailing OP and no newline before `)` so Go ASI, JS/TS, Rust, Python, and Erlang all parse cleanly.
% -spec xar_fmt_bin_chain_loop(xar_strlist(), string(), string(), boolean(), xar_strlist()) -> string().
xar_fmt_bin_chain_loop(Parts, Op, Unit, First, Acc) ->
    case (Parts =:= nil orelse Parts =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            It = xar_indent_cont(al_car(Parts), Unit),
            Rem = al_cdr(Parts),
            Pfx = case al_truthy(First) of
                true -> "(";
                false -> Unit
            end,
            EndS = case (Rem =:= nil orelse Rem =:= []) of
                true -> ")";
                false -> (" " ++ Op ++ "\n")
            end,
            xar_fmt_bin_chain_loop(Rem, Op, Unit, nil, al_cons((Pfx ++ It ++ EndS), Acc))
    end.

%% Format an n-ary logical operator chain inline when short, or wrapped inside parens with trailing operators when long.
% -spec xar_fmt_bin_chain(xar_strlist(), string(), string(), integer()) -> string().
xar_fmt_bin_chain(Parts, Op, Unit, Limit) ->
    Sep = (" " ++ Op ++ " "),
    Np = xar_proper_list_len(Parts),
    Gaps = case (Np > 1) of
        true -> al_wrap((Np - 1));
        false -> 0
    end,
    case (not al_truthy(xar_list_needs_wrap_p(Parts, al_wrap((2 + al_wrap((al_len(Op) * Gaps)))), Limit))) of
        true -> ("(" ++ string_join(Parts, Sep) ++ ")");
        false -> xar_fmt_bin_chain_loop(Parts, Op, Unit, true, nil)
    end.

%% Scan string S for any newline occurring at delimiter depth 0 outside quoted string literals.
% -spec xar_has_depth0_nl_loop(string(), integer(), integer(), integer(), integer(), boolean()) -> boolean().
xar_has_depth0_nl_loop(S, I, N, Depth, InStr, Esc) ->
    case (I >= N) of
        true -> nil;
        false ->
            Cc = al_at(S, I),
            case (not (InStr =:= 0)) of
                true -> case al_truthy(Esc) of
                    true -> xar_has_depth0_nl_loop(S, al_wrap((I + 1)), N, Depth, InStr, nil);
                    false -> case (Cc =:= 92) of
                        true -> xar_has_depth0_nl_loop(S, al_wrap((I + 1)), N, Depth, InStr, true);
                        false -> case (Cc =:= InStr) of
                            true -> xar_has_depth0_nl_loop(S, al_wrap((I + 1)), N, Depth, 0, nil);
                            false -> xar_has_depth0_nl_loop(S, al_wrap((I + 1)), N, Depth, InStr, nil)
                        end
                    end
                end;
                false -> case ((Cc =:= 34) orelse (Cc =:= 39)) of
                    true -> xar_has_depth0_nl_loop(S, al_wrap((I + 1)), N, Depth, Cc, nil);
                    false -> case ((Cc =:= 40) orelse (Cc =:= 91) orelse (Cc =:= 123)) of
                        true -> xar_has_depth0_nl_loop(S, al_wrap((I + 1)), N, al_wrap((Depth + 1)), 0, nil);
                        false -> case ((Cc =:= 41) orelse (Cc =:= 93) orelse (Cc =:= 125)) of
                            true -> xar_has_depth0_nl_loop(
                                S,
                                al_wrap((I + 1)),
                                N,
                                case (Depth > 0) of
                                    true -> al_wrap((Depth - 1));
                                    false -> 0
                                end,
                                0,
                                nil
                            );
                            false -> case ((Cc =:= 10) andalso (Depth =:= 0)) of
                                true -> true;
                                false -> xar_has_depth0_nl_loop(S, al_wrap((I + 1)), N, Depth, 0, nil)
                            end
                        end
                    end
                end
            end
    end.

%% Parenthesize a multi-line Python condition whenever a newline occurs at delimiter depth 0 so `if`/`elif`/`case` headers stay syntax-valid.
% -spec xar_wrap_py_cond(string()) -> string().
xar_wrap_py_cond(C) ->
    case (string_find(C, "\n", 0) < 0) of
        true -> C;
        false -> case al_truthy(xar_has_depth0_nl_loop(C, 0, al_len(C), 0, 0, nil)) of
            true -> ("(\n    " ++ xar_indent_cont(C, "    ") ++ "\n)");
            false -> C
        end
    end.

%% Convert a 0..15 nibble into its lowercase ASCII hexadecimal byte.
% -spec xar_hex_nibble(integer()) -> string().
xar_hex_nibble(V) ->
    case (V < 10) of
        true -> bytes_byte(al_wrap((48 + V)));
        false -> bytes_byte(al_wrap((87 + V)))
    end.

%% Escape quotes, backslashes, and ASCII control bytes for double-quoted target string literals.
% -spec xar_escape_ctrl(integer()) -> string().
xar_escape_ctrl(Cc) ->
    case Cc of
        10 -> "\\n";
        13 -> "\\r";
        9 -> "\\t";
        34 -> "\\\"";
        92 -> "\\\\";
        _ -> ("\\x" ++ xar_hex_nibble(((Cc bsr 4) band 15)) ++ xar_hex_nibble((Cc band 15)))
    end.

%% Tail-recursively slice and escape a byte string into a double-quoted host string literal.
% -spec xar_escape_str_loop(string(), integer(), integer(), integer(), xar_strlist()) -> string().
xar_escape_str_loop(S, I, N, Seg, Acc) ->
    case (I >= N) of
        true ->
            Acc2 = xar_core_m_flush(S, Seg, I, Acc),
            bytes_concat(al_cons("\"", lists:reverse(al_cons("\"", Acc2))));
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= 34) orelse (Cc =:= 92) orelse (Cc < 32) orelse (Cc =:= 127)) of
                true ->
                    Acc2_1 = xar_core_m_flush(S, Seg, I, Acc),
                    xar_escape_str_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons(xar_escape_ctrl(Cc), Acc2_1));
                false -> xar_escape_str_loop(S, al_wrap((I + 1)), N, Seg, Acc)
            end
    end.

%% Render an Alien string as a double-quoted literal with standard escapes for quotes, backslashes,
%% and control bytes.
% -spec xar_escape_str(string()) -> string().
xar_escape_str(S) ->
    xar_escape_str_loop(S, 0, al_len(S), 0, nil).

%% ---- non-UTF-8 string bytes -------------------------------------------------------------------------------------
%% Alien strings are byte strings. Python/JS/TS/Rust source must be valid UTF-8, so every byte of the rendered text that
%% is not part of a well-formed UTF-8 sequence is written as an escape: Python/JS/TS use the surrogateescape convention
%% the views' al_* helpers already assume (byte 0xB -> U+DC<B>, `\udcXX`); Rust (str literals cannot hold raw bytes)
%% uses U+FFFD (`\u{FFFD}`), a documented lossy view. Well-formed sequences pass through untouched.
%% Verify that a byte at the given index is in bounds and within an inclusive UTF-8 byte range.
xar_cont_p(S, I, N, Lo, Hi) ->
    ((I < N) andalso (al_at(S, I) >= Lo) andalso (al_at(S, I) =< Hi)).

%% Return the valid UTF-8 sequence length (1..4) starting at the current offset, or 0 for
%% ill-formed/surrogate/overlong bytes.
xar_utf8_seq_len(S, I, N) ->
    C = al_at(S, I),
    case (C < 128) of
        true -> 1;
        false -> case ((C >= 194) andalso (C =< 223)) of
            true -> case al_truthy(xar_cont_p(S, al_wrap((I + 1)), N, 128, 191)) of
                true -> 2;
                false -> 0
            end;
            false -> case (C =:= 224) of
                true -> case (al_truthy(xar_cont_p(S, al_wrap((I + 1)), N, 160, 191)) andalso
                    al_truthy(xar_cont_p(S, al_wrap((I + 2)), N, 128, 191))) of
                    true -> 3;
                    false -> 0
                end;
                false -> case (C =:= 237) of
                    true -> case (al_truthy(xar_cont_p(S, al_wrap((I + 1)), N, 128, 159)) andalso
                        al_truthy(xar_cont_p(S, al_wrap((I + 2)), N, 128, 191))) of
                        true -> 3;
                        false -> 0
                    end;
                    false -> case ((C >= 225) andalso (C =< 239)) of
                        true -> case (al_truthy(xar_cont_p(S, al_wrap((I + 1)), N, 128, 191)) andalso
                            al_truthy(xar_cont_p(S, al_wrap((I + 2)), N, 128, 191))) of
                            true -> 3;
                            false -> 0
                        end;
                        false -> case (C =:= 240) of
                            true -> case (al_truthy(xar_cont_p(S, al_wrap((I + 1)), N, 144, 191)) andalso
                                al_truthy(xar_cont_p(S, al_wrap((I + 2)), N, 128, 191)) andalso
                                al_truthy(xar_cont_p(S, al_wrap((I + 3)), N, 128, 191))) of
                                true -> 4;
                                false -> 0
                            end;
                            false -> case ((C >= 241) andalso (C =< 243)) of
                                true -> case (al_truthy(xar_cont_p(S, al_wrap((I + 1)), N, 128, 191)) andalso
                                    al_truthy(xar_cont_p(S, al_wrap((I + 2)), N, 128, 191)) andalso
                                    al_truthy(xar_cont_p(S, al_wrap((I + 3)), N, 128, 191))) of
                                    true -> 4;
                                    false -> 0
                                end;
                                false -> case (C =:= 244) of
                                    true -> case (al_truthy(xar_cont_p(S, al_wrap((I + 1)), N, 128, 143)) andalso
                                        al_truthy(xar_cont_p(S, al_wrap((I + 2)), N, 128, 191)) andalso
                                        al_truthy(xar_cont_p(S, al_wrap((I + 3)), N, 128, 191))) of
                                        true -> 4;
                                        false -> 0
                                    end;
                                    false -> 0
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Format an isolated non-UTF-8 byte as `\udcXX` surrogateescape (Py/JS/TS) or `\u{FFFD}` (Rust).
xar_bad_byte_esc(C, Lang) ->
    case (Lang =:= "rust") of
        true -> "\\u{FFFD}";
        false -> ("\\udc" ++ xar_hex_nibble(((C bsr 4) band 15)) ++ xar_hex_nibble((C band 15)))
    end.

%% SWAR fast-path scanning 4 bytes at a time with `0x80808080` to skip pure-ASCII spans in string literals.
xar_ascii_scan4(S, I, Lim) ->
    case (I > Lim) of
        true -> I;
        false -> case ((bytes_u32_at(S, I) band 2155905152) =:= 0) of
            true -> xar_ascii_scan4(S, al_wrap((I + 4)), Lim);
            false -> I
        end
    end.

%% Find the first non-ASCII byte (>= 128) at or after `i` by combining 4-byte SWAR scanning with a scalar tail scan.
xar_find_non_ascii(S, I, N) ->
    I0 = xar_ascii_scan4(S, I, al_wrap((N - 4))),
    xar_find_non_ascii_tail(S, I0, N).

%% Finish scanning for a byte >= 128 one byte at a time after `xar-ascii-scan4` stops at a high bit or the final <4 bytes.
xar_find_non_ascii_tail(S, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case (al_at(S, I) >= 128) of
            true -> I;
            false -> xar_find_non_ascii_tail(S, al_wrap((I + 1)), N)
        end
    end.

%% Find the next NUL once per span; n is the sentinel when no more remain.
% local
% -spec xar_find_nul(string(), integer(), integer()) -> integer().
xar_find_nul(S, I, N) ->
    P = bytes_find_byte(S, I, 0),
    case (P < 0) of
        true -> N;
        false -> P
    end.

%% Preserve valid UTF-8, escaping malformed bytes and replacing raw NULs without rescanning the suffix.
% local
% -spec xar_fix_bytes_loop(string(), integer(), integer(), integer(), integer(), string(), xar_strlist()) -> string().
xar_fix_bytes_loop(S, I, N, Seg, Nul, Lang, Acc) ->
    case (I >= N) of
        true ->
            case ((Acc =:= nil orelse Acc =:= []) andalso (Seg =:= 0)) of
                true -> S;
                false -> bytes_concat(lists:reverse(xar_core_m_flush(S, Seg, N, Acc)))
            end;
        false ->
            C = al_at(S, I),
            case (C =:= 0) of
                true -> Next = al_wrap((I + 1)),
                xar_fix_bytes_loop(
                    S,
                    Next,
                    N,
                    Next,
                    xar_find_nul(S, Next, N),
                    Lang,
                    al_cons("?", xar_core_m_flush(S, Seg, I, Acc))
                );
                false -> case (C < 128) of
                    true -> xar_fix_bytes_loop(S, xar_find_non_ascii(S, al_wrap((I + 1)), Nul), N, Seg, Nul, Lang, Acc);
                    false -> K = xar_utf8_seq_len(S, I, N),
                    case (K > 0) of
                        true -> xar_fix_bytes_loop(S, al_wrap((I + K)), N, Seg, Nul, Lang, Acc);
                        false ->
                            xar_fix_bytes_loop(
                                S,
                                al_wrap((I + 1)),
                                N,
                                al_wrap((I + 1)),
                                Nul,
                                Lang,
                                al_cons(xar_bad_byte_esc(C, Lang), xar_core_m_flush(S, Seg, I, Acc))
                            )
                    end
                end
            end
    end.

%% Sanitize rendered target source so every non-UTF-8 byte becomes a valid host escape sequence and
%% zero raw NUL bytes remain.
% -spec xar_fix_bytes(string(), string()) -> string().
xar_fix_bytes(S, Lang) ->
    N = al_len(S),
    Nul = xar_find_nul(S, 0, N),
    P = xar_find_non_ascii(S, 0, Nul),
    case (P >= N) of
        true -> S;
        false -> xar_fix_bytes_loop(S, P, N, 0, Nul, Lang, nil)
    end.

%% Tail-recursively populate a unique map-backed membership set from a list of keys.
% !unique: M: (!map a bool), -> (!map a bool)
% -spec xar_list_to_set_loop(list(A), #{A => boolean()}) -> #{A => boolean()}.
xar_list_to_set_loop(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xar_list_to_set_loop(al_cdr(Xs), al_put(M, al_car(Xs), true))
    end.

%% Convert a list of keys into an O(1)-lookup map set.
% -spec xar_list_to_set(list(A)) -> #{A => boolean()}.
xar_list_to_set(Xs) ->
    xar_list_to_set_loop(Xs, #{}).

%% Tail-recursively copy vector elements from back to front into a cons list.
% -spec xar_vec_to_list_loop(list(A), integer(), list(A)) -> list(A).
xar_vec_to_list_loop(V, I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false -> xar_vec_to_list_loop(V, al_wrap((I - 1)), al_cons(al_at(V, I), Acc))
    end.

%% Convert a vector into a proper list preserving element order.
% -spec xar_vec_to_list(list(A)) -> list(A).
xar_vec_to_list(V) ->
    xar_vec_to_list_loop(V, al_wrap((al_len(V) - 1)), nil).

%% Detect the 3-byte UTF-8 U+2028/U+2029 line/paragraph separators (E2 80 A8/A9) that start at byte I.
% local
% -spec xar_core_m_ls_ps_p(any(), any(), any(), any()) -> boolean().
xar_core_m_ls_ps_p(S, I, N, Cc) ->
    ((Cc =:= 226) andalso
        (al_wrap((I + 2)) < N) andalso
        (al_at(S, al_wrap((I + 1))) =:= 128) andalso
        ((al_at(S, al_wrap((I + 2))) =:= 168) orelse (al_at(S, al_wrap((I + 2))) =:= 169))).

%% Collapse whitespace (including UTF-8 U+2028/U+2029), replace NUL and ill-formed UTF-8 bytes, and
%% truncate to 120 bytes for `--annotate` comments.
xar_compact_str_loop(S, I, N, Seg, Acc, LastWs) ->
    case ((I >= N) orelse (I >= 120)) of
        true ->
            Acc2 = xar_core_m_flush(S, Seg, I, Acc),
            Out = case ((Acc =:= nil orelse Acc =:= []) andalso (Seg =:= 0) andalso (I >= N)) of
                true -> S;
                false -> bytes_concat(lists:reverse(Acc2))
            end,
            case (I < N) of
                true -> (Out ++ "...");
                false -> Out
            end;
        false ->
            Cc = al_at(S, I),
            case (Cc =:= 0) of
                true -> Acc2_1 = xar_core_m_flush(S, Seg, I, Acc),
                xar_compact_str_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons("?", Acc2_1), nil);
                false -> case al_truthy(xar_core_m_ls_ps_p(S, I, N, Cc)) of
                    true -> Acc2_2 = xar_core_m_flush(S, Seg, I, Acc),
                    xar_compact_str_loop(
                        S,
                        al_wrap((I + 3)),
                        N,
                        al_wrap((I + 3)),
                        case al_truthy(LastWs) of
                            true -> Acc2_2;
                            false -> al_cons(" ", Acc2_2)
                        end,
                        true
                    );
                    false -> case ((Cc =:= 10) orelse (Cc =:= 13) orelse (Cc =:= 9) orelse (Cc =:= 32)) of
                        true -> Acc2_3 = xar_core_m_flush(S, Seg, I, Acc),
                        xar_compact_str_loop(
                            S,
                            al_wrap((I + 1)),
                            N,
                            al_wrap((I + 1)),
                            case al_truthy(LastWs) of
                                true -> Acc2_3;
                                false -> al_cons(" ", Acc2_3)
                            end,
                            true
                        );
                        false -> case (Cc >= 128) of
                            true -> K = xar_utf8_seq_len(S, I, N),
                            case (K > 0) of
                                true -> xar_compact_str_loop(S, al_wrap((I + K)), N, Seg, Acc, nil);
                                false ->
                                    Acc2_4 = xar_core_m_flush(S, Seg, I, Acc),
                                    xar_compact_str_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons("?", Acc2_4), nil)
                            end;
                            false -> xar_compact_str_loop(S, al_wrap((I + 1)), N, Seg, Acc, nil)
                        end
                    end
                end
            end
    end.

%% Strip line breaks (including U+2028/U+2029), NUL bytes, and ill-formed UTF-8 bytes, and break `*/`
%% inside block comments so rendered comments stay syntactically safe across all targets.
xar_sanitize_comment_loop(S, I, N, Seg, IsBlock, Acc) ->
    case (I >= N) of
        true ->
            case ((Acc =:= nil orelse Acc =:= []) andalso (Seg =:= 0)) of
                true -> S;
                false -> bytes_concat(lists:reverse(xar_core_m_flush(S, Seg, I, Acc)))
            end;
        false ->
            Cc = al_at(S, I),
            case (Cc =:= 0) of
                true -> Acc2 = xar_core_m_flush(S, Seg, I, Acc),
                xar_sanitize_comment_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), IsBlock, al_cons("?", Acc2));
                false -> case ((Cc =:= 10) orelse (Cc =:= 13)) of
                    true -> Acc2_1 = xar_core_m_flush(S, Seg, I, Acc),
                    xar_sanitize_comment_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), IsBlock, al_cons(" ", Acc2_1));
                    false -> case al_truthy(xar_core_m_ls_ps_p(S, I, N, Cc)) of
                        true -> Acc2_2 = xar_core_m_flush(S, Seg, I, Acc),
                        xar_sanitize_comment_loop(S, al_wrap((I + 3)), N, al_wrap((I + 3)), IsBlock, al_cons(" ", Acc2_2));
                        false -> case (al_truthy(IsBlock) andalso
                            (Cc =:= 42) andalso
                            (al_wrap((I + 1)) < N) andalso
                            (al_at(S, al_wrap((I + 1))) =:= 47)) of
                            true -> Acc2_3 = xar_core_m_flush(S, Seg, I, Acc),
                            xar_sanitize_comment_loop(S, al_wrap((I + 2)), N, al_wrap((I + 2)), IsBlock, al_cons("* /", Acc2_3));
                            false -> case (Cc >= 128) of
                                true -> K = xar_utf8_seq_len(S, I, N),
                                case (K > 0) of
                                    true -> xar_sanitize_comment_loop(S, al_wrap((I + K)), N, Seg, IsBlock, Acc);
                                    false ->
                                        Acc2_4 = xar_core_m_flush(S, Seg, I, Acc),
                                        xar_sanitize_comment_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), IsBlock, al_cons("?", Acc2_4))
                                end;
                                false -> xar_sanitize_comment_loop(S, al_wrap((I + 1)), N, Seg, IsBlock, Acc)
                            end
                        end
                    end
                end
            end
    end.

%% Make arbitrary text safe to embed inside a single-line or block comment in any target language.
xar_sanitize_comment(S, IsBlock) ->
    xar_sanitize_comment_loop(S, 0, al_len(S), 0, IsBlock, nil).

%% Format a single-line source annotation comment showing the original Alien S-expression for
%% `--annotate`.
xar_annotate_line(Form, Lang) ->
    case al_truthy(xar_t11_synth_def_p(Form)) of
        true -> "";
        false ->
            Pfx = case (Lang =:= "py") of
                true -> "# Alien: ";
                false -> case (Lang =:= "erl") of
                    true -> "% Alien: ";
                    false -> case (Lang =:= "compact") of
                        true -> "; Alien: ";
                        false -> "// Alien: "
                    end
                end
            end,
            Raw = format_sexp(xar_t11_src_view(Form)),
            Cmp = xar_compact_str_loop(Raw, 0, al_len(Raw), 0, nil, nil),
            (Pfx ++ Cmp ++ "\n")
    end.

%% True for a shared default function the Wave-T11 desugaring synthesized (a `def-` whose name has the
%% `-default-` stem), which `--annotate` must never present as user source.
% -spec xar_t11_synth_def_p(any()) -> boolean().
xar_t11_synth_def_p(Form) ->
    case (is_list(Form) andalso Form =/= []) of
        true ->
            case is_atom(al_car(Form)) of
                true ->
                    case (al_str(al_car(Form)) =:= "def-") of
                        true ->
                            case al_pairp(al_cdr(Form)) of
                                true ->
                                    begin
                                        H = al_car(al_cdr(Form)),
                                        (string_find(
    string:lowercase(al_str(case (is_list(H) andalso H =/= []) of
        true -> al_car(H);
        false -> H
    end)),
    "-default-",
    0
) >= 0)
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Source view of a prepared form for `--annotate`: drop internal markers and synthesized default
%% stubs, and spell checked numeric helper calls back as the arithmetic they stand for.
xar_t11_src_view(Form) ->
    case (not (is_list(Form) andalso Form =/= [])) of
        true -> Form;
        false -> case (al_truthy(xar_impl_form_p(Form)) andalso (not al_null(xar_impl_default_stub_lows(Form)))) of
            true -> xar_t11_src_view_list(
                xar_filter(
                    Form,
                    fun(D) -> (not (al_truthy(xar_t11_marker_p(D)) orelse
                        ((is_list(D) andalso D =/= []) andalso
                            al_truthy(xar_np_def_p(D)) andalso
                            al_truthy(xar_impl_member_stub_p(Form, D))))) end
                ),
                nil
            );
            false -> case (is_atom(al_car(Form)) andalso al_truthy(xar_t11_helper_op(al_str(al_car(Form))))) of
                true -> Op = xar_t11_helper_op(al_str(al_car(Form))),
                Args = xar_t11_src_view_list(al_cdr(Form), nil),
                case (Op =:= "from") of
                    true -> al_car(Args);
                    false -> case ((is_list(Args) andalso Args =/= []) andalso
                        al_pairp(al_car(Args)) andalso
                        is_atom(al_car(al_car(Args))) andalso
                        (al_str(al_car(al_car(Args))) =:= Op) andalso
                        al_truthy(xar_str_in_list_p(Op, ["+", "-", "*"]))) of
                        true -> al_cons(al_car(al_car(Args)), xar_append_fast(al_cdr(al_car(Args)), al_cdr(Args)));
                        false -> al_cons(al_sym(Op), Args)
                    end
                end;
                false -> xar_t11_src_view_list(xar_filter(Form, fun(D_1) -> (not al_truthy(xar_t11_marker_p(D_1))) end), nil)
            end
        end
    end.

%% Map `xar-t11-src-view` over a proper list.
% local
xar_t11_src_view_list(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> xar_rev_append(Acc, Xs);
        false -> xar_t11_src_view_list(al_cdr(Xs), al_cons(xar_t11_src_view(al_car(Xs)), Acc))
    end.

%% Source operator of a checked numeric helper name (`al-int-add` -> `+`), or `nil`.
% local
% -spec xar_t11_helper_op(string()) -> any().
xar_t11_helper_op(Nm) ->
    case al_truthy(xar_str_eq2(Nm, "al-int-add", "al-num-add")) of
        true -> "+";
        false -> case al_truthy(xar_str_eq2(Nm, "al-int-sub", "al-num-sub")) of
            true -> "-";
            false -> case al_truthy(xar_str_eq2(Nm, "al-int-mul", "al-num-mul")) of
                true -> "*";
                false -> case (Nm =:= "al-num-from") of
                    true -> "from";
                    false -> case (Nm =:= "al-num-lt") of
                        true -> "<";
                        false -> case (Nm =:= "al-num-gt") of
                            true -> ">";
                            false -> case (Nm =:= "al-num-le") of
                                true -> "<=";
                                false -> case (Nm =:= "al-num-ge") of
                                    true -> ">=";
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
xar_skip_shebang(S, N) ->
    case ((N >= 2) andalso (al_at(S, 0) =:= 35) andalso (al_at(S, 1) =:= 33)) of
        true ->
            Nl = bytes_find_byte(S, 2, 10),
            case (Nl < 0) of
                true -> N;
                false -> al_wrap((Nl + 1))
            end;
        false -> 0
    end.

%% Advance past ASCII whitespace and `;`-to-newline comments during raw-source scanning.
xar_skip_ws(S, Idx, N) ->
    P = bytes_skip_ws(S, Idx),
    case (P >= N) of
        true -> N;
        false -> case (al_at(S, P) =:= 59) of
            true -> Nl = bytes_find_byte(S, al_wrap((P + 1)), 10),
            case (Nl < 0) of
                true -> N;
                false -> xar_skip_ws(S, al_wrap((Nl + 1)), N)
            end;
            false -> P
        end
    end.

%% Locate the first backslash before a closing quote, or return -1 when the string needs no
%% unescaping.
xar_find_bs_before(S, Idx, End) ->
    case (Idx >= End) of
        true -> -1;
        false -> case (al_at(S, Idx) =:= 92) of
            true -> Idx;
            false -> xar_find_bs_before(S, al_wrap((Idx + 1)), End)
        end
    end.

%% |...| raw-text token scanner for the span-preserving rewriters below: at a token start `|` the token runs to the matching
%% unescaped `|` (backslash escapes the next byte), exactly like the compiler's reader; elsewhere `|` is an ordinary atom byte.
xar_bar_end(S, I, N) ->
    case (I >= N) of
        true -> N;
        false ->
            C = al_at(S, I),
            case (C =:= 92) of
                true -> xar_bar_end(S, al_wrap((I + 2)), N);
                false -> case (C =:= 124) of
                    true -> al_wrap((I + 1));
                    false -> xar_bar_end(S, al_wrap((I + 1)), N)
                end
            end
    end.

%% Return the end offset of an atom token, matching `|...|` escaped symbols identically to the
%% compiler reader.
xar_atom_end(S, I, N, From) ->
    case (al_at(S, I) =:= 124) of
        true -> xar_bar_end(S, al_wrap((I + 1)), N);
        false -> bytes_scan_atom(S, From)
    end.

%% Skip a balanced S-expression body (starting with `depth >= 1` inside `(`) using native scanners.
% local
% -spec xar_fast_skip_sexpr(string(), integer(), integer(), integer()) -> integer().
xar_fast_skip_sexpr(Src, Idx, N, Depth) ->
    P = bytes_skip_ws(Src, Idx),
    case (P >= N) of
        true -> N;
        false ->
            Cc = al_at(Src, P),
            case (Cc =:= 41) of
                true -> case (Depth =< 1) of
                    true -> al_wrap((P + 1));
                    false -> xar_fast_skip_sexpr(Src, al_wrap((P + 1)), N, al_wrap((Depth - 1)))
                end;
                false -> case (Cc =:= 40) of
                    true -> xar_fast_skip_sexpr(Src, al_wrap((P + 1)), N, al_wrap((Depth + 1)));
                    false -> case (Cc =:= 59) of
                        true -> Nl = bytes_find_byte(Src, al_wrap((P + 1)), 10),
                        case (Nl < 0) of
                            true -> N;
                            false -> xar_fast_skip_sexpr(Src, al_wrap((Nl + 1)), N, Depth)
                        end;
                        false -> case (Cc =:= 34) of
                            true -> xar_fast_skip_sexpr(Src, xar_cs_skip_str(Src, al_wrap((P + 1)), N), N, Depth);
                            false -> case (Cc =:= 124) of
                                true -> xar_fast_skip_sexpr(Src, xar_bar_end(Src, al_wrap((P + 1)), N), N, Depth);
                                false -> case ((Cc =:= 35) andalso (al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 40)) of
                                    true -> xar_fast_skip_sexpr(Src, al_wrap((P + 2)), N, al_wrap((Depth + 1)));
                                    false -> case ((Cc =:= 39) orelse (Cc =:= 96)) of
                                        true -> xar_fast_skip_sexpr(Src, al_wrap((P + 1)), N, Depth);
                                        false -> case (Cc =:= 44) of
                                            true -> Step = case ((al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 64)) of
                                                true -> 2;
                                                false -> 1
                                            end,
                                            xar_fast_skip_sexpr(Src, al_wrap((P + Step)), N, Depth);
                                            false -> End = bytes_scan_atom(Src, al_wrap((P + 1))),
                                            xar_fast_skip_sexpr(
                                                Src,
                                                case (End =< P) of
                                                    true -> al_wrap((P + 1));
                                                    false -> End
                                                end,
                                                N,
                                                Depth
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

%% Reader: the compiler's own builtin parse-lisp (authoritative). The only adaptation is the renderer's AST convention for
%% vector literals: #(a b) is carried as (__xa_vec_lit a b).
%% Tail-recursively rewrite vector literals inside a cons list (preserving dotted tails) into
%% `(__xa_vec_lit ...)` forms.
xar_vl_list(X, Acc) ->
    case (is_list(X) andalso X =/= []) of
        true -> xar_vl_list(al_cdr(X), al_cons(xar_vl(al_car(X)), Acc));
        false -> xar_rev_append(Acc, xar_vl(X))
    end.

%% Rewrite a parsed vector literal into the renderer's `(__xa_vec_lit elem ...)` AST representation.
xar_vl_vec(V, I, Acc) ->
    case (I < 0) of
        true -> al_cons('__xa_vec_lit', Acc);
        false -> xar_vl_vec(V, al_wrap((I - 1)), al_cons(xar_vl(al_at(V, I)), Acc))
    end.

%% Recursively adapt `parse-lisp` output by converting vector literals into `(__xa_vec_lit ...)` AST
%% nodes.
xar_vl(X) ->
    case (is_list(X) andalso X =/= []) of
        true -> xar_vl_list(X, nil);
        false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
            true -> xar_vl_vec(X, al_wrap((al_len(X) - 1)), nil);
            false -> X
        end
    end.

%% the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
xar_lc_first(Msg) ->
    case (is_list(Msg) andalso (al_len(Msg) > 0)) of
        true -> (string:lowercase(al_sub(Msg, 0, 1)) ++ al_sub(Msg, 1, al_len(Msg)));
        false -> Msg
    end.

%% Zero-allocation check: does parsed AST contain any vector literal #( ... )?
xar_has_vec_loop(X) ->
    case (is_list(X) andalso X =/= []) of
        true -> A = al_car(X),
        case ((is_tuple(A) andalso element(1, A) =:= al_vec) orelse
            ((is_list(A) andalso A =/= []) andalso al_truthy(xar_has_vec_loop(A)))) of
            true -> true;
            false -> xar_has_vec_loop(al_cdr(X))
        end;
        false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
            true -> true;
            false -> nil
        end
    end.

%% Parse Alien source via pure `try-parse-lisp`, normalizing vector literals and
%% lower-casing error text.
% -spec xar_parse_lisp(string()) -> xar_parseres().
xar_parse_lisp(Src) ->
    R = al_try_parse_lisp(Src),
    case (al_at(R, 0) =:= ok) of
        true ->
            Ast = al_at(R, 1),
            al_cons(true, case ((string_find(Src, "#(", 0) < 0) orelse (not al_truthy(xar_has_vec_loop(Ast)))) of
    true -> Ast;
    false -> xar_vl(Ast)
end);
        false -> al_cons(nil, xar_lc_first(al_at(R, 1)))
    end.

%% Reserved Python 3 keywords (including soft keywords `match`/`case`/`type`) that cannot be emitted
%% as bare identifiers.
% -spec xar_kw_py() -> map().
xar_kw_py() ->
    xar_list_to_set(
        [
            "False",
            "None",
            "True",
            "and",
            "as",
            "assert",
            "async",
            "await",
            "break",
            "class",
            "continue",
            "def",
            "del",
            "elif",
            "else",
            "except",
            "finally",
            "for",
            "from",
            "global",
            "if",
            "import",
            "in",
            "is",
            "lambda",
            "nonlocal",
            "not",
            "or",
            "pass",
            "raise",
            "return",
            "try",
            "while",
            "with",
            "yield",
            "match",
            "case",
            "type"
        ]
    ).

%% Reserved JavaScript/TypeScript keywords and strict-mode forbidden identifiers.
% -spec xar_kw_js() -> map().
xar_kw_js() ->
    xar_list_to_set(
        [
            "var",
            "let",
            "const",
            "function",
            "return",
            "class",
            "new",
            "delete",
            "in",
            "of",
            "default",
            "switch",
            "case",
            "break",
            "continue",
            "try",
            "catch",
            "finally",
            "throw",
            "typeof",
            "void",
            "this",
            "super",
            "import",
            "export",
            "null",
            "true",
            "false",
            "do",
            "while",
            "for",
            "if",
            "else",
            "with",
            "yield",
            "await",
            "async",
            "enum",
            "interface",
            "package",
            "private",
            "protected",
            "public",
            "static",
            "implements",
            "debugger",
            "arguments",
            "eval",
            "extends",
            "instanceof"
        ]
    ).

%% Reserved Rust keywords (including strict and reserved-for-future keywords).
% -spec xar_kw_rust() -> map().
xar_kw_rust() ->
    xar_list_to_set(
        [
            "fn",
            "let",
            "mut",
            "match",
            "if",
            "else",
            "loop",
            "while",
            "for",
            "in",
            "return",
            "struct",
            "enum",
            "impl",
            "trait",
            "pub",
            "use",
            "mod",
            "type",
            "const",
            "static",
            "ref",
            "move",
            "self",
            "Self",
            "super",
            "crate",
            "where",
            "as",
            "break",
            "continue",
            "true",
            "false",
            "async",
            "await",
            "dyn",
            "box",
            "extern",
            "unsafe",
            "abstract",
            "become",
            "do",
            "final",
            "macro",
            "override",
            "priv",
            "try",
            "typeof",
            "unsized",
            "virtual",
            "yield"
        ]
    ).

%% Return the reserved-keyword map for the selected target language.
% -spec xar_kw_map(string()) -> map().
xar_kw_map(Lang) ->
    case (Lang =:= "py") of
        true -> xar_kw_py();
        false -> case al_truthy(xar_str_eq2(Lang, "js", "ts")) of
            true -> xar_kw_js();
            false -> xar_kw_rust()
        end
    end.

%% Test whether an ASCII byte is alphanumeric or an underscore.
xar_is_alnum_or_under(Cc) ->
    (((Cc >= 97) andalso (Cc =< 122)) orelse
        ((Cc >= 65) andalso (Cc =< 90)) orelse
        ((Cc >= 48) andalso (Cc =< 57)) orelse
        (Cc =:= 95)).

%% Uppercase an ASCII lowercase letter byte while leaving other bytes unchanged.
xar_cap_cc(Cc) ->
    case ((Cc >= 97) andalso (Cc =< 122)) of
        true -> bytes_byte(al_wrap((Cc - 32)));
        false -> bytes_byte(Cc)
    end.

%% Return true for targets that use camelCase identifier sanitization (JS and TS).
xar_is_camel(Lang) ->
    xar_str_eq2(Lang, "js", "ts").

%% Map Lisp punctuation (`?`, `!`, `+`, `*`, `/`, `<`, `>`, `=`, `.`, `:`) to valid snake_case or
%% camelCase identifier tokens.
xar_san_special(Cc, Camel, HasOut) ->
    case Cc of
        63 -> case al_truthy(Camel) of
            true -> "P";
            false -> "_p"
        end;
        33 -> case al_truthy(Camel) of
            true -> "Bang";
            false -> "_bang"
        end;
        43 -> case al_truthy(Camel) of
            true -> "Plus";
            false -> "_plus_"
        end;
        42 -> case al_truthy(Camel) of
            true -> "Star";
            false -> "_star_"
        end;
        47 -> case al_truthy(Camel) of
            true -> "Div";
            false -> "_div_"
        end;
        60 -> case al_truthy(Camel) of
            true -> "Lt";
            false -> "_lt_"
        end;
        62 -> case al_truthy(Camel) of
            true -> "Gt";
            false -> "_gt_"
        end;
        61 -> case al_truthy(Camel) of
            true -> "Eq";
            false -> "_eq_"
        end;
        46 -> case al_truthy(Camel) of
            true -> "Dot";
            false -> "_dot_"
        end;
        58 -> "_";
        _ -> case al_truthy(HasOut) of
            true -> "_";
            false -> "_"
        end
    end.

%% Tail-recursively sanitize an Alien symbol into a valid snake_case or camelCase identifier, turning
%% `->` into `to`/`_to_`.
xar_san_loop(S, I, N, Seg, Camel, CapNext, Acc) ->
    case (I >= N) of
        true ->
            case ((Acc =:= nil orelse Acc =:= []) andalso (Seg =:= 0)) of
                true -> S;
                false -> bytes_concat(lists:reverse(xar_core_m_flush(S, Seg, I, Acc)))
            end;
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= 45) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 62)) of
                true -> Acc2 = xar_core_m_flush(S, Seg, I, Acc),
                Tok = case al_truthy(Camel) of
                    true ->
                        case (Acc2 =:= nil orelse Acc2 =:= []) of
                            true -> "to";
                            false -> "To"
                        end;
                    false -> "_to_"
                end,
                xar_san_loop(S, al_wrap((I + 2)), N, al_wrap((I + 2)), Camel, Camel, al_cons(Tok, Acc2));
                false -> case (Cc =:= 45) of
                    true -> Acc2_1 = xar_core_m_flush(S, Seg, I, Acc),
                    case al_truthy(Camel) of
                        true ->
                            xar_san_loop(
                                S,
                                al_wrap((I + 1)),
                                N,
                                al_wrap((I + 1)),
                                Camel,
                                (not (Acc2_1 =:= nil orelse Acc2_1 =:= [])),
                                case (Acc2_1 =:= nil orelse Acc2_1 =:= []) of
                                    true -> al_cons("_", Acc2_1);
                                    false -> Acc2_1
                                end
                            );
                        false -> xar_san_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), Camel, nil, al_cons("_", Acc2_1))
                    end;
                    false -> case al_truthy(xar_is_alnum_or_under(Cc)) of
                        true -> case (al_truthy(CapNext) andalso (Cc >= 97) andalso (Cc =< 122)) of
                            true ->
                                Acc2_2 = xar_core_m_flush(S, Seg, I, Acc),
                                xar_san_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), Camel, nil, al_cons(xar_cap_cc(Cc), Acc2_2));
                            false -> xar_san_loop(S, al_wrap((I + 1)), N, Seg, Camel, nil, Acc)
                        end;
                        false -> Acc2_3 = xar_core_m_flush(S, Seg, I, Acc),
                        Tok_1 = xar_san_special(Cc, Camel, (not (Acc2_3 =:= nil orelse Acc2_3 =:= []))),
                        xar_san_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), Camel, nil, al_cons(Tok_1, Acc2_3))
                    end
                end
            end
    end.

%% Ensure a sanitized identifier is non-empty, does not start with a digit, and does not collide with
%% a target keyword.
xar_fix_ident_head(S, Kw) ->
    S1 = case (al_len(S) =:= 0) of
        true -> "_";
        false -> S
    end,
    C0 = al_at(S1, 0),
    S2 = case ((C0 >= 48) andalso (C0 =< 57)) of
        true -> ("_" ++ S1);
        false -> S1
    end,
    case maps:is_key(S2, Kw) of
        true -> (S2 ++ "_");
        false -> S2
    end.

%% Find the byte index of the last `/` in a symbol name, or -1 if none exists.
xar_last_slash_loop(S, I, N, Last) ->
    case (I >= N) of
        true -> Last;
        false ->
            xar_last_slash_loop(
                S,
                al_wrap((I + 1)),
                N,
                case (al_at(S, I) =:= 47) of
                    true -> I;
                    false -> Last
                end
            )
    end.

%% Return the `mod/member` split index of a symbol name (its last `/`), or -1 for slash-free names and
%% the division operators `/`, `fx/` and `f64/`.
% local
xar_core_m_sym_slash(Raw, N) ->
    case ((Raw =:= "/") orelse
        (Raw =:= "fx/") orelse
        (Raw =:= "f64/") orelse
        (bytes_find_byte(Raw, 0, 47) < 0)) of
        true -> -1;
        false -> xar_last_slash_loop(Raw, 0, N, -1)
    end.

%% Split a dotted module path (e.g. `a.b.c`) into its component segment strings.
% -spec xar_split_dot_loop(string(), integer(), integer(), integer(), xar_strlist()) -> xar_strlist().
xar_split_dot_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> lists:reverse(al_cons(al_sub(S, Start, N), Acc));
        false -> case (al_at(S, I) =:= 46) of
            true -> xar_split_dot_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons(al_sub(S, Start, I), Acc));
            false -> xar_split_dot_loop(S, al_wrap((I + 1)), N, Start, Acc)
        end
    end.

%% Sanitize each segment of a dotted module path into a target-valid identifier.
% -spec xar_fmt_mod_segs(xar_strlist(), string(), map(), xar_strlist()) -> xar_strlist().
xar_fmt_mod_segs(Segs, Lang, Kw, Acc) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> xar_map_list(Segs, fun(Seg) -> xar_sanitize_ident(Seg, Lang, Kw) end);
        false ->
            xar_append_fast(
                lists:reverse(Acc),
                xar_map_list(Segs, fun(Seg_1) -> xar_sanitize_ident(Seg_1, Lang, Kw) end)
            )
    end.

%% Render a dotted Alien module path using `::` in Rust and `.` in Python/JS/TS.
% -spec xar_fmt_mod_path(string(), string(), map()) -> string().
xar_fmt_mod_path(Modraw, Lang, Kw) ->
    Sep = case (Lang =:= "rust") of
        true -> "::";
        false -> "."
    end,
    Segs = xar_split_dot_loop(Modraw, 0, al_len(Modraw), 0, nil),
    Fsegs = xar_fmt_mod_segs(Segs, Lang, Kw, nil),
    string_join(Fsegs, Sep).

%% Infer the target language (`rust`, `py`, or `ts`) from sentinel keys present in a keyword map.
xar_kw_lang_from_map(Kw) ->
    case maps:is_key("mut", Kw) of
        true -> "rust";
        false -> case maps:is_key("elif", Kw) of
            true -> "py";
            false -> "ts"
        end
    end.

%% Sanitize a raw symbol using the precomputed injective mangling override (`mg:`) when available,
%% preserving `_`.
xar_sanitize_ident(Raw, Lang, Kw) ->
    case (Raw =:= "_") of
        true -> "_";
        false ->
            Sc = maps:get(scache, Kw, nil),
            Hit = case (Sc =:= nil orelse Sc =:= []) of
                true -> nil;
                false -> maps:get(Raw, Sc, nil)
            end,
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> Hit;
                false ->
                    Mg = maps:get(("mg: " ++ Raw), Kw, nil),
                    case (not (Mg =:= nil orelse Mg =:= [])) of
                        true -> Mg;
                        false -> xar_sanitize_ident_base(Raw, Lang, Kw)
                    end
            end
    end.

%% `p/m` is a module-qualified reference only when p names a module or import alias declared by the program
%% (the keyword map built by xar-build-mangle carries "qm: <lowercase name>") and the whole symbol is not itself
%% a top-level declaration or one of its helpers ("tl: <lowercase name>", e.g. accessor `|m/s-x|` of struct `|m/s|`).
%% Any other name containing `/` (a def, let or lambda binder such as `a/b`) is an ordinary symbol: `/` is sanitized
%% like every other special char, never turned into `a.b` / `a::b`. Without a mangling table the legacy rule applies.
xar_qual_prefix_ok(Raw, Pfx, Kw) ->
    ((not al_truthy(xar_top_slash_sym_p(Raw, Kw))) andalso
        ((not maps:is_key("qm-on", Kw)) orelse maps:is_key(("qm: " ++ string:lowercase(Pfx)), Kw))).

%% Test whether a whole symbol was marked as a top-level slash-bearing declaration (or a derived
%% helper of one), so splitting it at the slash would resolve it to the wrong entity.
xar_top_slash_sym_p(Raw, Kw) ->
    ((not (Kw =:= nil orelse Kw =:= [])) andalso maps:is_key(("tl: " ++ string:lowercase(Raw)), Kw)).

%% Base non-injective identifier sanitizer that splits declared `mod/member` paths and sanitizes bare
%% Lisp names.
xar_sanitize_ident_base(Raw, Lang, Kw) ->
    case (Raw =:= "_") of
        true -> "_";
        false ->
            N = al_len(Raw),
            Sl = xar_core_m_sym_slash(Raw, N),
            case ((Sl > 0) andalso
                (al_wrap((Sl + 1)) < N) andalso
                al_truthy(xar_qual_prefix_ok(Raw, al_sub(Raw, 0, Sl), Kw))) of
                true ->
                    Pfx = al_sub(Raw, 0, Sl),
                    Mem = al_sub(Raw, al_wrap((Sl + 1)), N),
                    Sep = case (Lang =:= "rust") of
                        true -> "::";
                        false -> "."
                    end,
                    (xar_fmt_mod_path(Pfx, Lang, Kw) ++ Sep ++ xar_sanitize_ident(Mem, Lang, Kw));
                false ->
                    Camel = xar_is_camel(Lang),
                    Base = xar_san_loop(Raw, 0, N, 0, Camel, nil, nil),
                    Fixed = xar_fix_ident_head(Base, Kw),
                    case ((Lang =:= "rust") andalso (Fixed =:= "_")) of
                        true -> "_wild";
                        false -> Fixed
                    end
            end
    end.

%% Tail-recursively convert an Alien type or variant name into PascalCase, expanding `->` to `To`.
xar_pascal_loop(S, I, N, CapNext, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= 45) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 62)) of
                true -> xar_pascal_loop(S, al_wrap((I + 2)), N, true, al_cons("To", Acc));
                false -> case ((Cc =:= 45) orelse (Cc =:= 95)) of
                    true -> xar_pascal_loop(S, al_wrap((I + 1)), N, true, Acc);
                    false -> case al_truthy(xar_is_alnum_or_under(Cc)) of
                        true -> Ch = case al_truthy(CapNext) of
                            true -> xar_cap_cc(Cc);
                            false -> bytes_byte(Cc)
                        end,
                        xar_pascal_loop(S, al_wrap((I + 1)), N, nil, al_cons(Ch, Acc));
                        false -> Tok = xar_san_special(Cc, true, (not (Acc =:= nil orelse Acc =:= []))),
                        xar_pascal_loop(S, al_wrap((I + 1)), N, true, al_cons(Tok, Acc))
                    end
                end
            end
    end.

%% Sanitize a raw type or variant name into a keyword-safe PascalCase identifier.
xar_pascal_ident(Raw, Kw) ->
    Base = xar_pascal_loop(Raw, 0, al_len(Raw), true, nil),
    xar_fix_ident_head(Base, Kw).

%% Sanitize dotted module segments and join them with `_` for flattened single-file Py/JS prefixes.
% -spec xar_mod_flat_segs_loop(xar_strlist(), string(), map(), xar_strlist()) -> string().
xar_mod_flat_segs_loop(Segs, Lang, Kw, Acc) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> string_join(lists:reverse(Acc), "_");
        false ->
            xar_mod_flat_segs_loop(
                al_cdr(Segs),
                Lang,
                Kw,
                al_cons(xar_sanitize_ident(al_car(Segs), Lang, Kw), Acc)
            )
    end.

%% Convert dotted module segments into concatenated PascalCase tokens for flattened Py/JS type
%% prefixes.
% -spec xar_mod_pascal_segs_loop(xar_strlist(), map(), xar_strlist()) -> string().
xar_mod_pascal_segs_loop(Segs, Kw, Acc) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            P = xar_pascal_loop(al_car(Segs), 0, al_len(al_car(Segs)), true, nil),
            xar_mod_pascal_segs_loop(al_cdr(Segs), Kw, al_cons(xar_fix_ident_head(P, Kw), Acc))
    end.

%% Build the flattened `mod_sub` value prefix used when lowering inline modules into top-level Py/JS
%% code.
% -spec xar_mod_flat_pfx(string(), string(), map()) -> string().
xar_mod_flat_pfx(Mlow, Lang, Kw) ->
    Segs = xar_split_dot_loop(Mlow, 0, al_len(Mlow), 0, nil),
    xar_mod_flat_segs_loop(Segs, Lang, Kw, nil).

%% Build the flattened PascalCase type prefix used when lowering inline module types into Py/JS.
% -spec xar_mod_pascal_pfx(string(), map()) -> string().
xar_mod_pascal_pfx(Mlow, Kw) ->
    Segs = xar_split_dot_loop(Mlow, 0, al_len(Mlow), 0, nil),
    xar_mod_pascal_segs_loop(Segs, Kw, nil).

%% Check whether a lowercased module name was declared inline in the current file's symbol table.
xar_inline_mod_p(Mlow, Stbl) ->
    ((not (Stbl =:= nil orelse Stbl =:= [])) andalso
        (not (Mlow =:= nil orelse Mlow =:= [])) andalso
        maps:is_key(("__inline_mod_" ++ Mlow), Stbl)).

%% Check whether a lowercased alias name collides with the root namespace segment of any inline module.
xar_inline_mod_root_p(Alow, Stbl) ->
    ((not (Stbl =:= nil orelse Stbl =:= [])) andalso
        (not (Alow =:= nil orelse Alow =:= [])) andalso
        maps:is_key(("__inline_mod_root_" ++ Alow), Stbl)).

%% Resolve a TypeScript qualified `alias/member` reference to its effective prefix (`alias` rename for
%% disambiguated external ES imports, or full `a.b` namespace path when an inline alias collides with
%% an inline module root).
xar_ts_resolve_alias_pfx(Raw, Env, Stbl) ->
    case ((Env =:= nil orelse Env =:= []) orelse (Stbl =:= nil orelse Stbl =:= [])) of
        true -> {values, nil, nil};
        false ->
            N = al_len(Raw),
            Sl = xar_core_m_sym_slash(Raw, N),
            case ((Sl > 0) andalso
                (al_wrap((Sl + 1)) < N) andalso
                (not al_truthy(xar_top_slash_sym_p(Raw, xar_env_kw(Env))))) of
                true ->
                    Pfx = string:lowercase(al_sub(Raw, 0, Sl)),
                    Mem = al_sub(Raw, al_wrap((Sl + 1)), N),
                    Al = xar_env_aliases(Env),
                    TsAl = case (Al =:= nil orelse Al =:= []) of
                        true -> nil;
                        false -> maps:get(("__ts_alias_" ++ Pfx), Al, nil)
                    end,
                    case (not (TsAl =:= nil orelse TsAl =:= [])) of
                        true -> {values, TsAl, Mem};
                        false ->
                            Tm = case (Al =:= nil orelse Al =:= []) of
                                true -> nil;
                                false -> maps:get(Pfx, Al, nil)
                            end,
                            case ((not (Tm =:= nil orelse Tm =:= [])) andalso
                                al_truthy(xar_inline_mod_p(Tm, Stbl)) andalso
                                al_truthy(xar_inline_mod_root_p(Pfx, Stbl))) of
                                true -> {values, xar_fmt_mod_path(Tm, "ts", xar_env_kw(Env)), Mem};
                                false -> {values, nil, nil}
                            end
                    end;
                false -> {values, nil, nil}
            end
    end.

%% Check whether an inline module defines a given value/function/accessor symbol.
xar_mod_has_def_p(Mlow, Syml, Stbl) ->
    case (not (Stbl =:= nil orelse Stbl =:= [])) of
        true ->
            case (not (Mlow =:= nil orelse Mlow =:= [])) of
                true ->
                    begin
                        Md = maps:get(("__mod_defs_" ++ Mlow), Stbl, nil),
                        ((not (Md =:= nil orelse Md =:= [])) andalso maps:is_key(Syml, Md))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check whether an inline module declares a given struct, type alias, or algebraic data type/variant.
xar_mod_has_type_p(Mlow, Syml, Stbl) ->
    ((not (Stbl =:= nil orelse Stbl =:= [])) andalso
        (not (Mlow =:= nil orelse Mlow =:= [])) andalso
        maps:is_key(("__mod_type_" ++ Mlow ++ "/" ++ Syml), Stbl)).

%% Return true when a raw type/variant name was declared directly at top level (never a module member).
xar_top_type_p(Raw, Stbl) ->
    ((not (Stbl =:= nil orelse Stbl =:= [])) andalso
        maps:is_key(("__top_type_" ++ string:lowercase(Raw)), Stbl)).

%% Resolve a qualified, module-local, or unqualified-imported symbol to its owning inline module and
%% bare member name.
xar_resolve_mod_sym(Raw, IsType, Env, Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> {values, nil, nil};
        false ->
            Low = string:lowercase(Raw),
            Cm = xar_env_curmod(Env),
            case (al_truthy(IsType) andalso al_truthy(xar_mod_has_type_p(Cm, Low, Stbl))) of
                true -> {values, Cm, Raw};
                false ->
                    N = al_len(Raw),
                    Sl = xar_core_m_sym_slash(Raw, N),
                    case ((Sl > 0) andalso (al_wrap((Sl + 1)) < N)) of
                        true ->
                            Pfx = string:lowercase(al_sub(Raw, 0, Sl)),
                            Mem = al_sub(Raw, al_wrap((Sl + 1)), N),
                            Al = xar_env_aliases(Env),
                            Tm = case (Al =:= nil orelse Al =:= []) of
                                true -> Pfx;
                                false -> al_map_get_or(Al, Pfx, Pfx)
                            end,
                            case (al_truthy(xar_inline_mod_p(Tm, Stbl)) andalso
                                (not al_truthy(xar_top_slash_sym_p(Raw, xar_env_kw(Env)))) andalso
                                (not (al_truthy(IsType) andalso
                                    (not al_truthy(xar_mod_has_type_p(Tm, string:lowercase(Mem), Stbl))) andalso
                                    al_truthy(xar_top_type_p(Raw, Stbl))))) of
                                true -> {values, Tm, Mem};
                                false -> {values, nil, nil}
                            end;
                        false ->
                            HitCm = case al_truthy(IsType) of
                                true -> xar_mod_has_type_p(Cm, Low, Stbl);
                                false -> xar_mod_has_def_p(Cm, Low, Stbl)
                            end,
                            case al_truthy(HitCm) of
                                true -> {values, Cm, Raw};
                                false ->
                                    Uq = xar_env_unqual(Env),
                                    Tm_1 = case (Uq =:= nil orelse Uq =:= []) of
                                        true -> nil;
                                        false -> maps:get(Low, Uq, nil)
                                    end,
                                    case al_truthy(xar_inline_mod_p(Tm_1, Stbl)) of
                                        true -> {values, Tm_1, Raw};
                                        false -> {values, nil, nil}
                                    end
                            end
                    end
            end
    end.

%% Return the collision-resolved `__pascal_<key>` base recorded by the pre-scan, or NAME's plain
%% PascalCase spelling when the symbol table has no entry.
% local
xar_core_m_pascal_base(Stbl, Key, Name) ->
    Hit = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get(("__pascal_" ++ Key), Stbl, nil)
    end,
    case (Hit =:= nil orelse Hit =:= []) of
        true -> xar_pascal_loop(Name, 0, al_len(Name), true, nil);
        false -> Hit
    end.

%% Look up the PascalCase base the enclosing inline module declared for a type name, or nil outside a
%% module or when the module declares no such type.
% local
xar_core_m_curmod_pascal(Raw, Env, Stbl) ->
    Cm = case (Env =:= nil orelse Env =:= []) of
        true -> nil;
        false -> xar_env_curmod(Env)
    end,
    case ((not (Cm =:= nil orelse Cm =:= [])) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
        true -> maps:get(("__pascal_" ++ Cm ++ "/" ++ string:lowercase(Raw)), Stbl, nil);
        false -> nil
    end.

%% Resolve a type/variant name to its collision-free PascalCase identifier, prefixing inline-module
%% types in Py/JS and honoring module-local declaration casing and colliding TS namespace aliases.
xar_lookup_pascal_in(Raw, Env, Stbl, Kw, Lang) ->
    case al_truthy(xar_str_eq2(Lang, "py", "js")) of
        true -> {values, Tmod, Mem} = xar_resolve_mod_sym(Raw, true, Env, Stbl),
        case (not (Tmod =:= nil orelse Tmod =:= [])) of
            true ->
                Mbase = xar_core_m_pascal_base(Stbl, (Tmod ++ "/" ++ string:lowercase(Mem)), Mem),
                xar_fix_ident_head((xar_mod_pascal_pfx(Tmod, Kw) ++ "__" ++ Mbase), Kw);
            false -> xar_lookup_pascal(Raw, Stbl, Kw)
        end;
        false -> case (Lang =:= "ts") of
            true -> HitCm = xar_core_m_curmod_pascal(Raw, Env, Stbl),
            case (not (HitCm =:= nil orelse HitCm =:= [])) of
                true -> xar_fix_ident_head(HitCm, Kw);
                false -> case al_truthy(xar_top_type_p(Raw, Stbl)) of
                    true -> xar_lookup_pascal(Raw, Stbl, Kw);
                    false -> {values, Tpfx, Mem_1} = xar_ts_resolve_alias_pfx(Raw, Env, Stbl),
                    case (not (Tpfx =:= nil orelse Tpfx =:= [])) of
                        true ->
                            Al = xar_env_aliases(Env),
                            Sl = xar_last_slash_loop(Raw, 0, al_len(Raw), -1),
                            PfxLow = string:lowercase(al_sub(Raw, 0, Sl)),
                            Tm = case (Al =:= nil orelse Al =:= []) of
                                true -> nil;
                                false -> maps:get(PfxLow, Al, nil)
                            end,
                            Qlow = case (Tm =:= nil orelse Tm =:= []) of
                                true -> string:lowercase(Mem_1);
                                false -> (Tm ++ "/" ++ string:lowercase(Mem_1))
                            end,
                            Mbase_1 = xar_core_m_pascal_base(Stbl, Qlow, Mem_1),
                            (Tpfx ++ "." ++ xar_fix_ident_head(Mbase_1, Kw));
                        false -> xar_lookup_pascal(Raw, Stbl, Kw)
                    end
                end
            end;
            false -> HitCm_1 = xar_core_m_curmod_pascal(Raw, Env, Stbl),
            case (not (HitCm_1 =:= nil orelse HitCm_1 =:= [])) of
                true -> xar_fix_ident_head(HitCm_1, Kw);
                false -> xar_lookup_pascal(Raw, Stbl, Kw)
            end
        end
    end.

%% Look up a type or variant's collision-resolved PascalCase name in the symbol table, supporting
%% `mod/Type` paths only when the prefix is a declared module/alias and the name is not a top-level bare type.
xar_lookup_pascal(Raw, Stbl, Kw) ->
    N = al_len(Raw),
    Sl = xar_core_m_sym_slash(Raw, N),
    case ((Sl > 0) andalso
        (al_wrap((Sl + 1)) < N) andalso
        al_truthy(xar_qual_prefix_ok(Raw, al_sub(Raw, 0, Sl), Kw)) andalso
        (not al_truthy(xar_top_type_p(Raw, Stbl)))) of
        true ->
            Pfx = al_sub(Raw, 0, Sl),
            Mem = al_sub(Raw, al_wrap((Sl + 1)), N),
            Lang = xar_kw_lang_from_map(Kw),
            Sep = case (Lang =:= "rust") of
                true -> "::";
                false -> "."
            end,
            Mbase = xar_core_m_pascal_base(Stbl, string:lowercase(Raw), Mem),
            (xar_fmt_mod_path(Pfx, Lang, Kw) ++ Sep ++ xar_fix_ident_head(Mbase, Kw));
        false -> xar_fix_ident_head(xar_core_m_pascal_base(Stbl, string:lowercase(Raw), Raw), Kw)
    end.

%% Scope env: (vec rmap used kw curmod aliases unqual)
%% Create a fresh scope environment initialized with the target language's plain keyword map.
xar_env_empty(Lang) ->
    al_vec([#{}, #{}, xar_kw_map(Lang), nil, #{}, #{}]).

%% Create a fresh scope environment initialized with the program's injective-mangled keyword map from
%% the symbol table.
xar_env_empty_s(Lang, Stbl) ->
    al_vec([#{}, #{}, xar_stbl_kw(Stbl, Lang), nil, #{}, #{}]).

%% Read the raw-symbol-to-rendered-identifier rename map from a scope environment vector.
% -spec xar_env_rmap(list()) -> any().
xar_env_rmap(Env) ->
    al_at(Env, 0).

%% Read the set of rendered identifiers already bound in the current lexical scope.
% -spec xar_env_used(list()) -> any().
xar_env_used(Env) ->
    al_at(Env, 1).

%% Read the keyword and injective-mangling table from a scope environment vector.
% -spec xar_env_kw(list()) -> any().
xar_env_kw(Env) ->
    al_at(Env, 2).

%% Read the enclosing inline module name (or nil at top level) from a scope environment.
% -spec xar_env_curmod(list()) -> any().
xar_env_curmod(Env) ->
    al_vec_get_or(Env, 3, nil).

%% Read the import-alias map (`alias -> module`) from a scope environment.
% -spec xar_env_aliases(list()) -> any().
xar_env_aliases(Env) ->
    al_vec_get_or(Env, 4, nil).

%% Read the unqualified-import map (`member -> module`) from a scope environment.
% -spec xar_env_unqual(list()) -> any().
xar_env_unqual(Env) ->
    al_vec_get_or(Env, 5, nil).

%% Return a copy of the scope environment updated with a new module context, import aliases, and
%% unqualified imports.
% -spec xar_env_with_mod(list(), any(), any(), any()) -> list().
xar_env_with_mod(Env, Curmod, Aliases, Unqual) ->
    al_vec([xar_env_rmap(Env), xar_env_used(Env), xar_env_kw(Env), Curmod, Aliases, Unqual]).

%% Return a copy of the scope environment with an updated set of used rendered names.
% -spec xar_env_with_used(list(), any()) -> list().
xar_env_with_used(Env, Used) ->
    al_vec([
        xar_env_rmap(Env),
        Used,
        xar_env_kw(Env),
        xar_env_curmod(Env),
        xar_env_aliases(Env),
        xar_env_unqual(Env)
    ]).

%% Merge a list of rendered identifier names into a `used` set to prevent inner shadow collisions.
% -spec xar_merge_used_loop(xar_strlist(), xar_strset()) -> xar_strset().
xar_merge_used_loop(Ks, Dst) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dst;
        false -> xar_merge_used_loop(al_cdr(Ks), al_put(Dst, al_car(Ks), true))
    end.

%% Pick the lowest unused `base_N` suffix that collides with neither local bindings nor program-wide
%% mangled names.
xar_env_fresh_loop(Base, K, Used, Kw) ->
    Cand = (Base ++ "_" ++ al_str(K)),
    case (maps:is_key(Cand, Used) orelse maps:is_key(("out: " ++ Cand), Kw)) of
        true -> xar_env_fresh_loop(Base, al_wrap((K + 1)), Used, Kw);
        false -> Cand
    end.

%% Allocate a lexical binder in the scope environment, deduplicating shadows and renaming away from
%% renderer-internal names.
xar_env_alloc(RawSym, Env, Lang, DedupAlways) ->
    Raw = case is_atom(RawSym) of
        true -> al_str(RawSym);
        false -> "_v"
    end,
    Kw = xar_env_kw(Env),
    Base = xar_sanitize_ident(Raw, Lang, Kw),
    Rmap = xar_env_rmap(Env),
    Used = xar_env_used(Env),
    NeedFresh = case case (al_truthy(xar_is_camel(Lang)) orelse al_truthy(DedupAlways)) of
        true ->
            maps:is_key(Base, Used);
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case case al_truthy(DedupAlways) of true -> maps:is_key(Base, Used); false -> nil end of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    maps:is_key(("int: " ++ Base), Kw)
            end
    end,
    Chosen = case al_truthy(NeedFresh) of
        true -> xar_env_fresh_loop(Base, 2, Used, Kw);
        false -> Base
    end,
    Nrmap = al_put(Rmap, Raw, Chosen),
    Nused = al_put(al_put(Used, Chosen, true), ("__xar_loc_" ++ Raw), true),
    {values, Chosen, al_vec([Nrmap, Nused, Kw, xar_env_curmod(Env), xar_env_aliases(Env), xar_env_unqual(Env)])}.

%% Collect the `__xar_loc_*` shadow markers from a `used` map so a rebuilt body scope keeps knowing
%% which raw names a binder masks.
xar_env_loc_marks_loop(Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> case ((al_len(al_car(Ks)) >= 10) andalso (al_sub(al_car(Ks), 0, 10) =:= "__xar_loc_")) of
            true -> xar_env_loc_marks_loop(al_cdr(Ks), al_cons(al_car(Ks), Acc));
            false -> xar_env_loc_marks_loop(al_cdr(Ks), Acc)
        end
    end.

%% Return the `__xar_loc_*` marker keys of a `used` map.
xar_env_loc_marks(Used) ->
    case (Used =:= nil orelse Used =:= []) of
        true -> nil;
        false -> xar_env_loc_marks_loop(maps:keys(Used), nil)
    end.

%% Allocate a binder like `xar-env-alloc`, keeping wildcard `_` unrenamed unless deduplication is
%% forced.
xar_env_alloc_wild(RawSym, Env, Lang, DedupAlways) ->
    Raw = case is_atom(RawSym) of
        true -> al_str(RawSym);
        false -> "_"
    end,
    case ((Raw =:= "_") andalso (not al_truthy(DedupAlways))) of
        true -> {values, "_", Env};
        false -> xar_env_alloc(RawSym, Env, Lang, DedupAlways)
    end.

%% Resolve a symbol reference through lexical renames and module scoping, optionally qualifying a
%% bare Rust trait method with an unambiguous bound in scope.
% -spec xar_env_lookup_in_opt(any(), any(), any(), any(), boolean()) -> any().
xar_env_lookup_in_opt(Raw, Env, Stbl, Lang, QualBound) ->
    Hit = maps:get(Raw, xar_env_rmap(Env), nil),
    case (al_truthy(Hit) andalso (not ((Lang =:= "rust") andalso (Hit =:= "_")))) of
        true -> Hit;
        false -> case al_truthy(xar_str_eq2(Lang, "py", "js")) of
            true -> {values, Tmod, Mem} = xar_resolve_mod_sym(Raw, nil, Env, Stbl),
            case (not (Tmod =:= nil orelse Tmod =:= [])) of
                true ->
                    Kw = xar_env_kw(Env),
                    xar_fix_ident_head(
                        (xar_mod_flat_pfx(Tmod, Lang, Kw) ++ "__" ++ xar_sanitize_ident(Mem, Lang, Kw)),
                        Kw
                    );
                false -> xar_sanitize_ident(Raw, Lang, xar_env_kw(Env))
            end;
            false -> case (Lang =:= "ts") of
                true -> {values, Tpfx, Mem_1} = xar_ts_resolve_alias_pfx(Raw, Env, Stbl),
                case (not (Tpfx =:= nil orelse Tpfx =:= [])) of
                    true ->
                        Kw_1 = xar_env_kw(Env),
                        (Tpfx ++ "." ++ xar_sanitize_ident(Mem_1, "ts", Kw_1));
                    false ->
                        Kw_2 = xar_env_kw(Env),
                        Low = string:lowercase(Raw),
                        Cm = xar_env_curmod(Env),
                        Uq = xar_env_unqual(Env),
                        HasTr = ((not (Stbl =:= nil orelse Stbl =:= [])) andalso maps:is_key("__has_traits", Stbl)),
                        Tm = case ((Uq =:= nil orelse Uq =:= []) orelse (not al_truthy(HasTr))) of
                            true -> nil;
                            false -> maps:get(Low, Uq, nil)
                        end,
                        CmTkey = case (al_truthy(HasTr) andalso (not (Cm =:= nil orelse Cm =:= []))) of
                            true -> xar_method_trait((Cm ++ "/" ++ Low), Stbl);
                            false -> nil
                        end,
                        CmExtFwd = case (not (CmTkey =:= nil orelse CmTkey =:= [])) of
                            true ->
                                begin
                                    Recs = xar_trait_impl_recs(CmTkey, Stbl),
                                    ((not (Recs =:= nil orelse Recs =:= [])) andalso
                                        (not (xar_impl_rec_mod(xar_list_last(Recs)) =:= Cm)))
                                end;
                            false -> nil
                        end,
                        case ((not (Tm =:= nil orelse Tm =:= [])) andalso al_truthy(xar_inline_mod_p(Tm, Stbl))) of
                            true -> (xar_fmt_mod_path(Tm, "ts", Kw_2) ++ "." ++ xar_sanitize_ident(Raw, "ts", Kw_2));
                            false -> case al_truthy(CmExtFwd) of
                                true -> (xar_fmt_mod_path(Cm, "ts", Kw_2) ++ "." ++ xar_sanitize_ident(Raw, "ts", Kw_2));
                                false -> xar_sanitize_ident(Raw, Lang, Kw_2)
                            end
                        end
                end;
                false -> case (Lang =:= "rust") of
                    true -> Kw_3 = xar_env_kw(Env),
                    Id = xar_sanitize_ident(Raw, Lang, Kw_3),
                    Tv = case al_truthy(QualBound) of
                        true -> xar_cur_bound_tv_in(Raw, Env, Stbl);
                        false -> nil
                    end,
                    Cm_1 = xar_env_curmod(Env),
                    case (not (Tv =:= nil orelse Tv =:= [])) of
                        true -> (Tv ++ "::" ++ xar_sanitize_ident(xar_key_base(Raw), Lang, Kw_3));
                        false -> case (Id =:= "_") of
                            true -> "_wild";
                            false -> case ((not (Cm_1 =:= nil orelse Cm_1 =:= [])) andalso
                                (not (Stbl =:= nil orelse Stbl =:= [])) andalso
                                maps:is_key("__has_traits", Stbl) andalso
                                (bytes_find_byte(Raw, 0, 47) < 0) andalso
                                (not al_truthy(xar_mod_has_def_p(Cm_1, string:lowercase(Raw), Stbl))) andalso
                                al_truthy(begin
                                    {values, Tl, Mlow} = xar_method_trait_in(Raw, Env, Stbl),
                                    case (not (Tl =:= nil orelse Tl =:= [])) of
                                        true ->
                                            case al_null(xar_key_mod(Tl)) of
                                                true ->
                                                    xar_trait_owns_method_p(Tl, Mlow, Stbl);
                                                false -> nil
                                            end;
                                        false -> nil
                                    end
                                end)) of
                                true -> ("crate::" ++ Id);
                                false -> Id
                            end
                        end
                    end;
                    false -> xar_sanitize_ident(Raw, Lang, xar_env_kw(Env))
                end
            end
        end
    end.

%% Resolve a symbol reference through lexical renames first, then inline-module flattening (Py/JS) or
%% colliding TS namespace alias expansion, then base sanitization.
xar_env_lookup_in(Raw, Env, Stbl, Lang) ->
    xar_env_lookup_in_opt(Raw, Env, Stbl, Lang, true).

%% Look up a symbol's rendered identifier in the current lexical environment without inline-module
%% resolution.
xar_env_lookup(Sym, Env, Lang) ->
    xar_env_lookup_in(al_str(Sym), Env, nil, Lang).

%% Look up a raw symbol string's rendered identifier in the current lexical environment.
xar_env_lookup_str(Raw, Env, Lang) ->
    xar_env_lookup_in(Raw, Env, nil, Lang).

%% Exclude the reader's two distinguished constants from identifier mangling.
% local
% -spec xar_mangle_symbol_p(any()) -> boolean().
xar_mangle_symbol_p(X) ->
    (is_atom(X) andalso (not (X =:= nil orelse X =:= [])) andalso (not (X =:= true))).

%% Walk list spines directly, saving a continuation only for a compound child with remaining siblings.
% local
% !unique: Seen: (!map any bool)
% -spec xar_collect_syms(any(), list(any()), #{any() => boolean()}, xar_strlist()) -> xar_strlist().
xar_collect_syms(X, Stk, Seen, Acc) ->
    case (is_list(X) andalso X =/= []) of
        true -> Head = al_car(X),
        Tail = al_cdr(X),
        case ((is_list(Head) andalso Head =/= []) orelse
            (is_tuple(Head) andalso element(1, Head) =:= al_vec)) of
            true -> xar_collect_syms(
                Head,
                case (Tail =:= nil orelse Tail =:= []) of
                    true -> Stk;
                    false -> al_cons(Tail, Stk)
                end,
                Seen,
                Acc
            );
            false -> case (al_truthy(xar_mangle_symbol_p(Head)) andalso (not maps:is_key(Head, Seen))) of
                true -> xar_collect_syms(Tail, Stk, al_put(Seen, Head, true), al_cons(al_str(Head), Acc));
                false -> xar_collect_syms(Tail, Stk, Seen, Acc)
            end
        end;
        false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
            true -> xar_collect_syms(xar_vec_to_list(X), Stk, Seen, Acc);
            false -> Found = case al_truthy(xar_mangle_symbol_p(X)) of true -> (not maps:is_key(X, Seen)); false -> nil end,
            case (Stk =:= nil orelse Stk =:= []) of
                true -> lists:reverse(case al_truthy(Found) of
    true -> al_cons(al_str(X), Acc);
    false -> Acc
end);
                false -> case al_truthy(Found) of
                    true -> xar_collect_syms(al_car(Stk), al_cdr(Stk), al_put(Seen, X, true), al_cons(al_str(X), Acc));
                    false -> xar_collect_syms(al_car(Stk), al_cdr(Stk), Seen, Acc)
                end
            end
        end
    end.

%% Find the lowest `base_N` candidate unused by both already-assigned names and every symbol's base
%% form.
% -spec xar_mangle_fresh(string(), integer(), map(), xar_strset()) -> string().
xar_mangle_fresh(Base, K, Taken, Bases) ->
    Cand = (Base ++ "_" ++ al_str(K)),
    case (maps:is_key(Cand, Taken) orelse maps:is_key(Cand, Bases)) of
        true -> xar_mangle_fresh(Base, al_wrap((K + 1)), Taken, Bases);
        false -> Cand
    end.

%% Seed the taken-name table with all `al_*` runtime helper names so user identifiers never shadow
%% emitted helpers.
% -spec xar_mangle_reserved(string()) -> map().
xar_mangle_reserved(Lang) ->
    xar_list_to_set(xar_helper_names()).

%% Identifiers the renderer itself emits (quote/cons helpers, prelude names, host-language builtins it calls). A user
%% name that sanitizes onto one of them is renamed (`sym` -> `sym_2`), so user code can never capture or forge a helper;
%% the builtin that legitimately owns the name (not defined by the program) keeps it.
% -spec xar_internal_names() -> xar_strset().
xar_internal_names() ->
    xar_list_to_set(
        [
            "sym",
            "cons",
            "head",
            "tail",
            "concat",
            "apply",
            "isStruct",
            "raise_err",
            "catch_return",
            "return_val",
            "string_to_symbol",
            "map_put",
            "map_del",
            "force",
            "par_let",
            "parLet",
            "print",
            "str",
            "int",
            "list",
            "sum",
            "max",
            "min",
            "abs",
            "len",
            "isinstance",
            "float",
            "bool",
            "range",
            "dict",
            "set",
            "tuple",
            "String",
            "Number",
            "BigInt",
            "Math",
            "Array",
            "Map",
            "Error",
            "Object",
            "TextEncoder",
            "TextDecoder",
            "Float32Array",
            "Float64Array",
            "Int32Array",
            "Uint8Array",
            "Infinity",
            "NaN",
            "undefined",
            "vec",
            "Vec",
            "Some",
            "None",
            "Ok",
            "Err",
            "Box",
            "Val",
            "Option",
            "Result",
            "String",
            "f64",
            "i64",
            "AlienTruthy",
            "is_alien_truthy",
            "alien_truthy_always"
        ]
    ).

%% Record every final program-wide mangled identifier under `out: <name>` so local fresh-name
%% allocation avoids them.
% -spec xar_mangle_marks(xar_strlist(), map()) -> map().
xar_mangle_marks(Ks, Kw) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Kw;
        false -> xar_mangle_marks(al_cdr(Ks), al_put(Kw, ("out: " ++ al_car(Ks)), true))
    end.

%% Names of top-level defs (raw), anywhere in the program including module bodies.
xar_user_defs_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            F = al_car(Stk),
            Rest = al_cdr(Stk),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_user_defs_loop(Rest, Acc);
                false -> case (((al_car(F) =:= def) orelse
                        (al_car(F) =:= defun) orelse
                        (al_car(F) =:= 'def-') orelse
                        (al_car(F) =:= 'defun-local')) andalso
                    al_pairp(al_cdr(F)) andalso
                    al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) of
                    true -> {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                    xar_user_defs_loop(Rest, al_put(Acc, Fraw, true));
                    false -> case ((al_car(F) =:= defmacro) andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> xar_user_defs_loop(Rest, al_put(Acc, al_str(al_car(al_cdr(F))), true));
                        false -> case ((al_car(F) =:= module) andalso al_pairp(al_cdr(F))) of
                            true -> xar_user_defs_loop(xar_append_fast(al_cdr(al_cdr(F)), Rest), Acc);
                            false -> xar_user_defs_loop(Rest, Acc)
                        end
                    end
                end
            end
    end.

%% Declared module names and import aliases (lowercase), for the `p/m` qualification rule.
xar_qual_mods_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            F = al_car(Stk),
            Rest = al_cdr(Stk),
            case (not ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                al_pairp(al_cdr(F)) andalso
                is_atom(al_car(al_cdr(F))))) of
                true -> xar_qual_mods_loop(Rest, Acc);
                false -> case (al_car(F) =:= module) of
                    true -> xar_qual_mods_loop(
                        xar_append_fast(al_cdr(al_cdr(F)), Rest),
                        al_put(Acc, ("qm: " ++ string:lowercase(al_str(al_car(al_cdr(F))))), true)
                    );
                    false -> case (al_car(F) =:= import) of
                        true -> {values, HasAl, Alias, _Ho, _On} = xar_parse_import_opts(al_cdr(al_cdr(F)), nil, nil, nil, nil),
                        A1 = al_put(Acc, ("qm: " ++ string:lowercase(al_str(al_car(al_cdr(F))))), true),
                        xar_qual_mods_loop(
                            Rest,
                            case (al_truthy(HasAl) andalso is_atom(Alias)) of
                                true -> al_put(A1, ("qm: " ++ string:lowercase(al_str(Alias))), true);
                                false -> A1
                            end
                        );
                        false -> xar_qual_mods_loop(Rest, Acc)
                    end
                end
            end
    end.

%% Insert a list of keys into a map under a shared string prefix (e.g. `int: ` for internal names).
% -spec xar_mangle_marks_pfx(xar_strlist(), string(), map()) -> map().
xar_mangle_marks_pfx(Ks, Pfx, Kw) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Kw;
        false -> xar_mangle_marks_pfx(al_cdr(Ks), Pfx, al_put(Kw, (Pfx ++ al_car(Ks)), true))
    end.

%% Precompute sanitized target-language base identifiers in one pass, returning both the occupied base set and raw-to-base map for collision avoidance.
% -spec xar_mangle_bases_and_map(xar_strlist(), string(), map(), xar_strset(), xar_strmap()) -> any().
xar_mangle_bases_and_map(Names, Lang, Kw, Bases, Bmap) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> {values, Bases, Bmap};
        false ->
            Raw = al_car(Names),
            B = xar_sanitize_ident_base(Raw, Lang, Kw),
            xar_mangle_bases_and_map(al_cdr(Names), Lang, Kw, al_put(Bases, B, true), al_put(Bmap, Raw, B))
    end.

%% Assign injective `mg:` renames across all program symbols while allowing non-redefined builtins to
%% keep internal host names.
% -spec xar_mangle_assign2(xar_strlist(), string(), map(), xar_strset(), xar_strmap(), map(), xar_strmap(), xar_strmap(), xar_strset(), xar_strset()) -> any().
xar_mangle_assign2(Names, Lang, Kw, Bases, Bmap, Taken, Ov, Scache, Udefs, Inames) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> {values, Taken, Ov, Scache};
        false ->
            Raw = al_car(Names),
            B = maps:get(Raw, Bmap, nil),
            OwnerOk = ((maps:get(B, Taken, nil) =:= internal) andalso al_null(maps:get(Raw, Udefs, nil))),
            Cacheable = (bytes_find_byte(Raw, 0, 47) < 0),
            case ((Raw =:= "_") orelse (not maps:is_key(B, Taken)) orelse al_truthy(OwnerOk)) of
                true ->
                    xar_mangle_assign2(
                        al_cdr(Names),
                        Lang,
                        Kw,
                        Bases,
                        Bmap,
                        al_put(Taken, B, Raw),
                        Ov,
                        case al_truthy(Cacheable) of
                            true -> al_put(Scache, Raw, B);
                            false -> Scache
                        end,
                        Udefs,
                        Inames
                    );
                false ->
                    Cand = xar_mangle_fresh(B, 2, Taken, Bases),
                    xar_mangle_assign2(
                        al_cdr(Names),
                        Lang,
                        Kw,
                        Bases,
                        Bmap,
                        al_put(Taken, Cand, Raw),
                        al_put(Ov, ("mg: " ++ Raw), Cand),
                        case al_truthy(Cacheable) of
                            true -> al_put(Scache, Raw, Cand);
                            false -> Scache
                        end,
                        Udefs,
                        Inames
                    )
            end
    end.

%% Tag renderer-internal and host-builtin names in the taken map so user defs colliding with them get
%% renamed.
% -spec xar_mark_internal(xar_strlist(), map()) -> map().
xar_mark_internal(Ks, Taken) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Taken;
        false -> xar_mark_internal(al_cdr(Ks), al_put(Taken, al_car(Ks), internal))
    end.

%% Record one `tl:` mark for a slash-bearing top-level name, unless the module its prefix names
%% defines that exact member itself, so genuine `module/member` references keep splitting.
xar_top_slash_mark_one(Nm, Stbl, Kw) ->
    Low = string:lowercase(Nm),
    N = al_len(Low),
    Sl = xar_last_slash_loop(Low, 0, N, -1),
    case ((Sl > 0) andalso
        (al_wrap((Sl + 1)) < N) andalso
        (not al_truthy(xar_mod_has_def_p(al_sub(Low, 0, Sl), al_sub(Low, al_wrap((Sl + 1)), N), Stbl))) andalso
        (not al_truthy(xar_mod_has_type_p(al_sub(Low, 0, Sl), al_sub(Low, al_wrap((Sl + 1)), N), Stbl)))) of
        true -> al_put(Kw, ("tl: " ++ Low), true);
        false -> Kw
    end.

%% Mark a top-level struct's field accessors and updaters (`X-field`, `X-with-field`) so they stay
%% whole names when the struct's own name contains a slash.
xar_top_slash_field_marks(Base, Fields, Stbl, Kw) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Kw;
        false ->
            F = string:lowercase(al_str(al_car(Fields))),
            xar_top_slash_field_marks(
                Base,
                al_cdr(Fields),
                Stbl,
                xar_top_slash_mark_one(
                    (Base ++ "-with-" ++ F),
                    Stbl,
                    xar_top_slash_mark_one((Base ++ "-" ++ F), Stbl, Kw)
                )
            )
    end.

%% Walk the symbol table and mark every slash-bearing top-level declaration plus its derived
%% `make-`/`-p`/field helpers, so `|m/s-x|` reads as an accessor of top-level `|m/s|`, not module `m`.
xar_top_slash_marks_loop(Ks, Stbl, Kw) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Kw;
        false ->
            K = al_car(Ks),
            case ((al_len(K) > 11) andalso
                (al_sub(K, 0, 11) =:= "__top_type_") andalso
                (xar_last_slash_loop(K, 11, al_len(K), -1) > 0)) of
                true ->
                    Base = al_sub(K, 11, al_len(K)),
                    Kw1 = xar_top_slash_mark_one(Base, Stbl, Kw),
                    Kw2 = xar_top_slash_mark_one(("make-" ++ Base), Stbl, Kw1),
                    Kw3 = xar_top_slash_mark_one((Base ++ "-p"), Stbl, Kw2),
                    xar_top_slash_marks_loop(
                        al_cdr(Ks),
                        Stbl,
                        xar_top_slash_field_marks(Base, maps:get(Base, Stbl, nil), Stbl, Kw3)
                    );
                false -> xar_top_slash_marks_loop(al_cdr(Ks), Stbl, Kw)
            end
    end.

%% Seed a keyword table with the program's top-level slash-name marks before any identifier is
%% sanitized, so mangling and rendering agree on which names are module-qualified.
xar_top_slash_marks(Stbl, Kw) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> Kw;
        false -> xar_top_slash_marks_loop(maps:keys(Stbl), Stbl, Kw)
    end.

%% Collect the raw `make-<struct>` constructor names the Rust backend synthesizes. They never appear as symbols in
%% the source, so without them the mangling table is not injective over the names actually emitted: `(struct a-b ...)`
%% beside `(struct a_b ...)`, or `(struct point ...)` beside a user `make_point` def, would collide on one `pub fn`.
xar_synth_ctor_names(Stk, Seen, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Stk),
            Rest = al_cdr(Stk),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_synth_ctor_names(Rest, Seen, Acc);
                false -> case ((al_car(F) =:= module) andalso al_pairp(al_cdr(F))) of
                    true -> xar_synth_ctor_names(xar_append_fast(al_cdr(al_cdr(F)), Rest), Seen, Acc);
                    false -> case (((al_car(F) =:= struct) orelse (al_car(F) =:= defstruct)) andalso al_pairp(al_cdr(F))) of
                        true -> {values, _Ssym, Sraw, _Tps} = xar_split_type_hdr(al_car(al_cdr(F))),
                        Nm = ("make-" ++ Sraw),
                        case ((al_len(Sraw) =:= 0) orelse maps:is_key(Nm, Seen)) of
                            true -> xar_synth_ctor_names(Rest, Seen, Acc);
                            false -> xar_synth_ctor_names(Rest, al_put(Seen, Nm, true), al_cons(Nm, Acc))
                        end;
                        false -> xar_synth_ctor_names(Rest, Seen, Acc)
                    end
                end
            end
    end.

%% Build the seen-set of already-collected program symbols so a synthesized constructor name is never mangled twice.
% -spec xar_name_set(xar_strlist(), xar_strset()) -> xar_strset().
xar_name_set(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false -> xar_name_set(al_cdr(Names), al_put(Acc, al_car(Names), true))
    end.

%% Build the per-target keyword + injective-mangling table (`qm:`, `tl:`, `int:`, `mg:`, `out:`) for
%% an entire parsed program.
% -spec xar_build_mangle(any(), string(), any()) -> map().
xar_build_mangle(Forms, Lang, Stbl) ->
    Kw00 = al_put(xar_kw_map(Lang), "qm-on", true),
    Kw0 = xar_top_slash_marks(Stbl, xar_merge_map(Kw00, xar_qual_mods_loop(Forms, #{}))),
    Names0 = xar_collect_syms(Forms, nil, #{}, nil),
    Names = case (Lang =:= "rust") of
        true -> xar_append_fast(Names0, xar_synth_ctor_names(Forms, xar_name_set(Names0, #{}), nil));
        false -> Names0
    end,
    Udefs = xar_user_defs_loop(Forms, #{}),
    Inames = xar_internal_names(),
    Taken0 = xar_mark_internal(maps:keys(Inames), xar_mangle_reserved(Lang)),
    Kw1 = xar_mangle_marks_pfx(maps:keys(Inames), "int: ", Kw0),
    {values, Bases, Bmap} = xar_mangle_bases_and_map(Names, Lang, Kw0, #{}, #{}),
    {values, Taken, Ov, Scache} = xar_mangle_assign2(Names, Lang, Kw0, Bases, Bmap, Taken0, #{}, #{}, Udefs, Inames),
    al_put(xar_mangle_marks(maps:keys(Taken), xar_merge_map(Kw1, Ov)), scache, Scache).

%% Return a map containing all entries of the base map overlaid with entries from an extra map.
% -spec xar_merge_map(#{K => V}, #{K => V}) -> #{K => V}.
xar_merge_map(M, Extra) ->
    xar_merge_keys(M, Extra, maps:keys(Extra)).

%% Tail-recursively copy a key list from an overlay map into a target map.
% -spec xar_merge_keys(#{K => V}, #{K => V}, list(K)) -> #{K => V}.
xar_merge_keys(M, Extra, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false -> xar_merge_keys(al_put(M, al_car(Ks), maps:get(al_car(Ks), Extra, nil)), Extra, al_cdr(Ks))
    end.

%% Keyword map for LANG that carries the program's mangling table (falls back to plain).
% -spec xar_stbl_kw(any(), string()) -> map().
xar_stbl_kw(Stbl, Lang) ->
    K = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get(("__kw_" ++ Lang), Stbl, nil)
    end,
    case (K =:= nil orelse K =:= []) of
        true -> xar_kw_map(Lang);
        false -> K
    end.

%% Type / variant names go through PascalCase, which is not injective either
%% (`foo-bar` and `foo_bar` -> FooBar).  Disambiguate with a numeric suffix.
%% Check whether a symbol-table key is a recorded PascalCase type or variant entry (`__pascal_*`).
% -spec xar_pascal_key_p(string()) -> boolean().
xar_pascal_key_p(K) ->
    ((al_len(K) > 9) andalso (al_sub(K, 0, 9) =:= "__pascal_")).

%% Extract the unqualified lowercased type/variant name from a `__pascal_*` symbol-table key,
%% preserving slashes inside top-level bare symbols while stripping inline module prefixes.
% -spec xar_pascal_ulow(string(), map()) -> string().
xar_pascal_ulow(K, Stbl) ->
    Low = al_sub(K, 9, al_len(K)),
    case maps:is_key(("__top_type_" ++ Low), Stbl) of
        true -> Low;
        false ->
            Sl = bytes_find_byte(Low, 0, 47),
            case ((Sl > 0) andalso
                (al_wrap((Sl + 1)) < al_len(Low)) andalso
                al_truthy(xar_inline_mod_p(al_sub(Low, 0, Sl), Stbl))) of
                true -> al_sub(Low, al_wrap((Sl + 1)), al_len(Low));
                false -> Low
            end
    end.

%% Collect unique unqualified PascalCase keys and their base rendered names to detect case-folding
%% collisions.
% -spec xar_pascal_collect(xar_strlist(), map(), map(), xar_strlist()) -> any().
xar_pascal_collect(Ks, Stbl, Bases, Order) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> {values, Bases, lists:reverse(Order)};
        false ->
            K = al_car(Ks),
            case (al_truthy(xar_pascal_key_p(K)) andalso
                (not maps:is_key(("low: " ++ xar_pascal_ulow(K, Stbl)), Bases))) of
                true ->
                    Ul = xar_pascal_ulow(K, Stbl),
                    xar_pascal_collect(
                        al_cdr(Ks),
                        Stbl,
                        al_put(al_put(Bases, ("low: " ++ Ul), maps:get(K, Stbl, nil)), ("all: " ++ maps:get(K, Stbl, nil)), true),
                        al_cons(Ul, Order)
                    );
                false -> xar_pascal_collect(al_cdr(Ks), Stbl, Bases, Order)
            end
    end.

%% Pick the first unused numeric suffix (`Name2`, `Name3`, ...) that avoids both assigned and base
%% PascalCase names.
% -spec xar_pascal_fresh(string(), integer(), xar_strset(), map()) -> string().
xar_pascal_fresh(B, K, Taken, All) ->
    Cand = (B ++ al_str(K)),
    case (maps:is_key(Cand, Taken) orelse maps:is_key(("all: " ++ Cand), All)) of
        true -> xar_pascal_fresh(B, al_wrap((K + 1)), Taken, All);
        false -> Cand
    end.

%% Assign disambiguated PascalCase names for any distinct Alien types/variants that collapse to the
%% same PascalCase spelling.
% -spec xar_pascal_assign(xar_strlist(), map(), xar_strset(), xar_strmap()) -> xar_strmap().
xar_pascal_assign(Lows, Bases, Taken, Final) ->
    case (Lows =:= nil orelse Lows =:= []) of
        true -> Final;
        false ->
            Low = al_car(Lows),
            B = maps:get(("low: " ++ Low), Bases, nil),
            case maps:is_key(B, Taken) of
                true ->
                    Cand = xar_pascal_fresh(B, 2, Taken, Bases),
                    xar_pascal_assign(al_cdr(Lows), Bases, al_put(Taken, Cand, true), al_put(Final, Low, Cand));
                false -> xar_pascal_assign(al_cdr(Lows), Bases, al_put(Taken, B, true), Final)
            end
    end.

%% Rewrite colliding `__pascal_*` entries in the symbol table with their disambiguated names.
% -spec xar_pascal_apply(xar_strlist(), map(), xar_strmap()) -> map().
xar_pascal_apply(Ks, Stbl, Final) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Stbl;
        false ->
            K = al_car(Ks),
            Hit = case al_truthy(xar_pascal_key_p(K)) of
                true -> maps:get(xar_pascal_ulow(K, Stbl), Final, nil);
                false -> nil
            end,
            xar_pascal_apply(
                al_cdr(Ks),
                case (Hit =:= nil orelse Hit =:= []) of
                    true -> Stbl;
                    false -> al_put(Stbl, K, Hit)
                end,
                Final
            )
    end.

%% Make PascalCase type and variant rendering injective across the whole file so distinct types never
%% share a class/enum name.
xar_fix_pascal_collisions(Stbl) ->
    Ks = maps:keys(Stbl),
    {values, Bases, Lows} = xar_pascal_collect(Ks, Stbl, #{}, nil),
    Final = xar_pascal_assign(Lows, Bases, #{}, #{}),
    xar_pascal_apply(Ks, Stbl, Final).

%% Strip a leading `!` uniqueness sigil from a type-name string, returning `(values had-bang
%% base-name)`.
xar_strip_bang(S) ->
    case ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33)) of
        true -> {values, true, al_sub(S, 1, al_len(S))};
        false -> {values, nil, S}
    end.

%% Return true when a type symbol or parameterized unique container carries Alien's leading `!` linear/unique ownership sigil.
xar_ty_is_unique_p(Ty) ->
    case is_atom(Ty) of
        true -> S = al_str(Ty),
        ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33));
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty))) of
            true -> {values, Isb, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
            case al_truthy(Isb) of true -> xar_str_eq2(Hn, "vec", "map"); false -> nil end;
            false -> nil
        end
    end.

%% Lowercased parameter name of one generic header element: a bare type parameter, or the head of a
%% Wave-T9C constrained group `(a Ord Show)`.
% -spec xar_tparam_elt_name(any()) -> string().
xar_tparam_elt_name(X) ->
    case ((is_list(X) andalso X =/= []) andalso is_atom(al_car(X))) of
        true -> string:lowercase(al_str(al_car(X)));
        false -> string:lowercase(al_str(X))
    end.

%% Collect the raw (case-preserving) names of a proper symbol list, used for Wave-T9C constraint
%% names so targets can render `A: Ord` with the declaration's own spelling.
% -spec xar_sym_raw_strs(any(), xar_strlist()) -> xar_strlist().
xar_sym_raw_strs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xar_sym_raw_strs(al_cdr(Xs), al_cons(al_str(al_car(Xs)), Acc));
            false -> lists:reverse(Acc)
        end
    end.

%% Constraint names declared on one generic header element, in source order, empty for an
%% unconstrained parameter.
% -spec xar_tparam_elt_constraints(any()) -> xar_strlist().
xar_tparam_elt_constraints(X) ->
    case ((is_list(X) andalso X =/= []) andalso
        al_truthy(xar_proper_list_p(X)) andalso
        is_atom(al_car(X))) of
        true -> xar_sym_raw_strs(al_cdr(X), nil);
        false -> nil
    end.

%% Extract lowercased generic type parameter names from a parameterized type header, accepting the
%% Wave-T9C constrained form `(a Ord)` beside a bare `a`.
xar_tparam_strs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xar_tparam_strs(al_cdr(Xs), al_cons(xar_tparam_elt_name(al_car(Xs)), Acc));
            false -> lists:reverse(Acc)
        end
    end.

%% Split a `struct`/`data`/`type` header (plain symbol or `(Name T1 T2)`) into `(values sym raw-name
%% tparams)`.
xar_split_type_hdr(Hdr) ->
    case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr))) of
        true -> {values, al_car(Hdr), al_str(al_car(Hdr)), xar_tparam_strs(al_cdr(Hdr), nil)};
        false ->
            {values, Hdr, case is_atom(Hdr) of
    true -> al_str(Hdr);
    false -> ""
end, nil}
    end.

%% Return true when every element of a proper list is a symbol (validating generic type parameter lists).
% -spec xar_all_syms_p(any()) -> boolean().
xar_all_syms_p(Xs) ->
    case al_truthy(xar_proper_list_p(Xs)) of
        true ->
            xar_all_p(Xs, fun(X) -> is_atom(X) end);
        false -> nil
    end.

%% Recognize a Wave-T9C constrained generic header element `(a Ord Show)`: a type-parameter symbol
%% followed by at least one trait-constraint name.
% -spec xar_tparam_constrained_p(any()) -> boolean().
xar_tparam_constrained_p(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xar_proper_list_p(X)) of
                true ->
                    case is_atom(al_car(X)) of
                        true ->
                            case (not al_null(al_car(X))) of
                                true ->
                                    case (not (al_car(X) =:= true)) of
                                        true ->
                                            case al_pairp(al_cdr(X)) of true -> xar_all_syms_p(al_cdr(X)); false -> nil end;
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

%% Check whether a `def`/`def-`/`defun`/`defun-local` header is a symbol or a proper `(name tp1 ...)`
%% list whose parameters are bare symbols or Wave-T9C constrained groups.
xar_fn_hdr_p(Hdr) ->
    case is_atom(Hdr) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(Hdr) andalso Hdr =/= []) of
                true ->
                    case al_truthy(xar_proper_list_p(Hdr)) of
                        true ->
                            case is_atom(al_car(Hdr)) of
                                true ->
                                    case (not al_null(al_car(Hdr))) of
                                        true ->
                                            case (not (al_car(Hdr) =:= true)) of
                                                true ->
                                                    xar_all_p(
                                                        al_cdr(Hdr),
                                                        fun(X) -> case is_atom(X) of
                                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                                _ ->
                                                                    xar_tparam_constrained_p(X)
                                                            end end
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
            end
    end.

%% Build the `lowercased parameter -> constraint names` map of a generic header tail, the single
%% source every target renderer reads Wave-T9C bounds from.
xar_hdr_constraints_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> Cs = xar_tparam_elt_constraints(al_car(Xs)),
            xar_hdr_constraints_loop(
                al_cdr(Xs),
                case (Cs =:= nil orelse Cs =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, xar_tparam_elt_name(al_car(Xs)), Cs)
                end
            );
            false -> Acc
        end
    end.

%% Constraint map of a `def` header (empty when the declaration constrains nothing).
xar_hdr_constraints(Hdr) ->
    case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr))) of
        true -> xar_hdr_constraints_loop(al_cdr(Hdr), #{});
        false -> #{}
    end.

%% Constraint-name lists aligned with a declaration's value type parameters, so bound rendering
%% walks parameters and bounds in lockstep.
xar_tparam_bounds(Tps, Cmap, Acc) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> lists:reverse(Acc);
        false -> xar_tparam_bounds(al_cdr(Tps), Cmap, al_cons(al_map_get_or(Cmap, al_car(Tps), nil), Acc))
    end.

%% True when at least one of a declaration's type parameters carries a Wave-T9C constraint.
% -spec xar_any_bounds_p(any()) -> boolean().
xar_any_bounds_p(Bounds) ->
    case (Bounds =:= nil orelse Bounds =:= []) of
        true -> nil;
        false -> case (not al_null(al_car(Bounds))) of
            true -> true;
            false -> xar_any_bounds_p(al_cdr(Bounds))
        end
    end.

%% Split a function header (symbol or `(name tp1 ...)`) into `(values fn-sym raw-name tparams)`.
xar_split_fn_hdr(Hdr) ->
    case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr))) of
        true -> {values, al_car(Hdr), al_str(al_car(Hdr)), xar_tparam_strs(al_cdr(Hdr), nil)};
        false ->
            {values, Hdr, case is_atom(Hdr) of
    true -> al_str(Hdr);
    false -> ""
end, nil}
    end.

%% Attach the active generic type-parameter set to an immutable symbol table copy for scoped type rendering.
xar_stbl_with_tpset(Stbl, Tpset) ->
    case (Tpset =:= nil orelse Tpset =:= []) of
        true -> Stbl;
        false ->
            al_put(case (Stbl =:= nil orelse Stbl =:= []) of
    true -> #{};
    false -> Stbl
end, "__cur_tpset", Tpset)
    end.

%% Check whether a string already appears in a string list.
% -spec xar_str_in_list_p(string(), xar_strlist()) -> boolean().
xar_str_in_list_p(S, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= S) of
            true -> true;
            false -> xar_str_in_list_p(S, al_cdr(Xs))
        end
    end.

%% Index one parameter's constraints by canonical trait key, preserving every parameter that carries
%% the same trait in declaration order so multi-parameter Rust call sites can pick the matching bound.
% -spec xar_bounds_add_traits(any(), string(), any(), any(), any()) -> any().
xar_bounds_add_traits(Cs, Tvname, Env, Stbl, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Acc;
        false ->
            xar_bounds_add_traits(
                al_cdr(Cs),
                Tvname,
                Env,
                Stbl,
                begin
                    K = xar_resolve_trait_key_env(al_car(Cs), Env, Stbl),
                    Prev = al_map_get_or(Acc, K, nil),
                    case al_truthy(xar_str_in_list_p(Tvname, Prev)) of
                        true -> Acc;
                        false -> al_put(Acc, K, xar_append_fast(Prev, [Tvname]))
                    end
                end
            )
    end.

%% Walk a declaration's parameters and constraint lists in lockstep, building `trait-key -> rendered
%% parameter list`.
xar_stbl_bounds_map(Tps, Bounds, Tpset, Env, Stbl, Acc) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> Acc;
        false ->
            Tv = al_map_get_or(Tpset, al_car(Tps), al_car(Tps)),
            Cs = case (Bounds =:= nil orelse Bounds =:= []) of
                true -> nil;
                false -> al_car(Bounds)
            end,
            xar_stbl_bounds_map(
                al_cdr(Tps),
                case (Bounds =:= nil orelse Bounds =:= []) of
                    true -> nil;
                    false -> al_cdr(Bounds)
                end,
                Tpset,
                Env,
                Stbl,
                case (Cs =:= nil orelse Cs =:= []) of
                    true -> Acc;
                    false -> xar_bounds_add_traits(Cs, Tv, Env, Stbl, Acc)
                end
            )
    end.

%% Attach the enclosing declaration's Wave-T9C bounds to a symbol-table copy, resolving each trait
%% name in `env` so Rust call sites qualify module-scoped trait methods as `A::m(..)` too.
xar_stbl_with_bounds_in(Stbl, Env, Tps, Bounds, Tpset) ->
    M = xar_stbl_bounds_map(Tps, Bounds, Tpset, Env, Stbl, #{}),
    case (al_len(maps:keys(M)) =:= 0) of
        true -> Stbl;
        false ->
            al_put(case (Stbl =:= nil orelse Stbl =:= []) of
    true -> #{};
    false -> Stbl
end, "__cur_bounds", M)
    end.

%% Attach top-level Wave-T9C bounds to a symbol-table copy when no module scope is active.
xar_stbl_with_bounds(Stbl, Tps, Bounds, Tpset) ->
    xar_stbl_with_bounds_in(Stbl, nil, Tps, Bounds, Tpset).

%% All rendered type parameters in scope whose bound declares a trait method resolved in `env`, in declaration order.
% -spec xar_cur_bound_tvs_in(string(), any(), any()) -> any().
xar_cur_bound_tvs_in(Raw, Env, Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false ->
            Bm = maps:get("__cur_bounds", Stbl, nil),
            case (Bm =:= nil orelse Bm =:= []) of
                true -> nil;
                false ->
                    {values, Tl, _Mlow} = xar_method_trait_in(Raw, Env, Stbl),
                    case (Tl =:= nil orelse Tl =:= []) of
                        true -> nil;
                        false -> maps:get(Tl, Bm, nil)
                    end
            end
    end.

%% All rendered type parameters in scope whose bound declares a bare trait method, in declaration order.
% -spec xar_cur_bound_tvs(string(), any()) -> any().
xar_cur_bound_tvs(Mlow, Stbl) ->
    xar_cur_bound_tvs_in(Mlow, nil, Stbl).

%% Unambiguous rendered type parameter whose bound declares a trait method resolved in `env`, or `nil`.
% -spec xar_cur_bound_tv_in(string(), any(), any()) -> any().
xar_cur_bound_tv_in(Raw, Env, Stbl) ->
    Tvs = xar_cur_bound_tvs_in(Raw, Env, Stbl),
    case ((is_list(Tvs) andalso Tvs =/= []) andalso al_null(al_cdr(Tvs))) of
        true -> al_car(Tvs);
        false -> nil
    end.

%% Unambiguous rendered type parameter whose bound declares a bare trait method, or `nil`.
% -spec xar_cur_bound_tv(string(), any()) -> any().
xar_cur_bound_tv(Mlow, Stbl) ->
    xar_cur_bound_tv_in(Mlow, nil, Stbl).

%% Record typed parameter raw type expressions into `acc`, clearing untyped names so shadowing stays
%% accurate when Rust resolves trait dispatch arguments.
xar_stbl_put_param_tys_loop(Params, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> Acc;
        false -> case (is_atom(al_car(Params)) andalso (string:lowercase(al_str(al_car(Params))) =:= "&rest")) of
            true -> xar_stbl_put_param_tys_loop(al_cdr(Params), Acc);
            false -> {values, Psym, HasTy, Ty, _Hp, _Pr} = xar_split_typed_param(al_car(Params)),
            K = string:lowercase(al_str(Psym)),
            xar_stbl_put_param_tys_loop(
                al_cdr(Params),
                case al_truthy(HasTy) of
                    true -> al_put(Acc, K, Ty);
                    false -> al_put(Acc, K, nil)
                end
            )
        end
    end.

%% Attach the enclosing function's parameter type expressions to `stbl` for Rust trait-call dispatch
%% and non-Clone function-argument handling.
xar_stbl_with_param_tys(Stbl, Params) ->
    Prev = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> #{};
        false -> al_map_get_or(Stbl, "__cur_var_tys", #{})
    end,
    al_put(case (Stbl =:= nil orelse Stbl =:= []) of
    true -> #{};
    false -> Stbl
end, "__cur_var_tys", xar_stbl_put_param_tys_loop(Params, Prev)).

%% Check whether a raw Alien type expression is a `(fn ...)` / `(function ...)` type (ignoring `!`).
% -spec xar_ty_is_fn_p(any()) -> boolean().
xar_ty_is_fn_p(Ty) ->
    case (is_list(Ty) andalso Ty =/= []) of
        true ->
            case is_atom(al_car(Ty)) of
                true ->
                    begin
                        {values, _Isb, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
                        xar_str_eq2(Hn, "fn", "function")
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Extract the compile-time length of a sized vector type (`(f64-vec N)`, `(vec T N)`, `(pvec T N)`),
%% or `-1` when the type is not length-indexed.
% -spec xar_ty_sized_len(any()) -> integer().
xar_ty_sized_len(Ty) ->
    case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty))) of
        true ->
            {values, _Isb, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
            case al_truthy(xar_prim_vec_head_p(Hn)) of
                true -> xar_prim_vec_len(al_cdr(Ty));
                false -> case ((Hn =:= "vec") orelse (Hn =:= "pvec")) of
                    true -> xar_vec_tail_len(al_cdr(Ty));
                    false -> -1
                end
            end;
        false -> -1
    end.

%% Last element of a non-empty proper list, used to inspect the tail value of a `progn` expression.
xar_list_last(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case (not al_pairp(al_cdr(Xs))) of
            true -> al_car(Xs);
            false -> xar_list_last(al_cdr(Xs))
        end
    end.

%% Best-effort inference of a call argument's raw Alien type expression from literals, tracked
%% parameter/local types, container indexing, primitive ops, and simple conditionals.
xar_infer_arg_ty(Arg, Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> case is_float(Arg) of
            true -> f64;
            false -> case is_number(Arg) of
                true -> i64;
                false -> case is_list(Arg) of
                    true -> str;
                    false -> case (Arg =:= true) of
                        true -> bool;
                        false -> case (is_atom(Arg) andalso (not (Arg =:= nil orelse Arg =:= []))) of
                            true -> Vt = maps:get("__cur_var_tys", Stbl, nil),
                            case (Vt =:= nil orelse Vt =:= []) of
                                true -> nil;
                                false -> maps:get(string:lowercase(al_str(Arg)), Vt, nil)
                            end;
                            false -> case ((is_list(Arg) andalso Arg =/= []) andalso is_atom(al_car(Arg))) of
                                true -> Hn = string:lowercase(al_str(al_car(Arg))),
                                Args = al_cdr(Arg),
                                case (((Hn =:= "at") orelse
                                        (Hn =:= "vec-ref") orelse
                                        (Hn =:= "pvec-ref") orelse
                                        (Hn =:= "vec-get-or") orelse
                                        (Hn =:= "pvec-get-or") orelse
                                        (Hn =:= "car") orelse
                                        (Hn =:= "list-head-or")) andalso
                                    (is_list(Args) andalso Args =/= [])) of
                                    true -> Cty = xar_infer_arg_ty(al_car(Args), Stbl),
                                    case ((is_list(Cty) andalso Cty =/= []) andalso is_atom(al_car(Cty)) andalso al_pairp(al_cdr(Cty))) of
                                        true ->
                                            {values, _Isb, Chn} = xar_strip_bang(string:lowercase(al_str(al_car(Cty)))),
                                            case ((Chn =:= "vec") orelse (Chn =:= "pvec") orelse (Chn =:= "list")) of
                                                true -> al_car(al_cdr(Cty));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                    false -> case ((Hn =:= "if") andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                        true -> T1 = xar_infer_arg_ty(al_car(al_cdr(Args)), Stbl),
                                        case (not (T1 =:= nil orelse T1 =:= [])) of
                                            true -> T1;
                                            false -> case al_pairp(al_cdr(al_cdr(Args))) of
                                                true -> xar_infer_arg_ty(al_car(al_cdr(al_cdr(Args))), Stbl);
                                                false -> nil
                                            end
                                        end;
                                        false -> case ((Hn =:= "progn") andalso (is_list(Args) andalso Args =/= [])) of
                                            true -> xar_infer_arg_ty(xar_list_last(Args), Stbl);
                                            false -> case ((Hn =:= "fx+") orelse
                                                (Hn =:= "fx-") orelse
                                                (Hn =:= "fx*") orelse
                                                (Hn =:= "fx/") orelse
                                                (Hn =:= "fxmod") orelse
                                                (Hn =:= "fxand") orelse
                                                (Hn =:= "fxor") orelse
                                                (Hn =:= "fxxor") orelse
                                                (Hn =:= "fxshl") orelse
                                                (Hn =:= "fxshr") orelse
                                                (Hn =:= "+") orelse
                                                (Hn =:= "-") orelse
                                                (Hn =:= "*") orelse
                                                (Hn =:= "/") orelse
                                                (Hn =:= "mod") orelse
                                                (Hn =:= "len") orelse
                                                (Hn =:= "str-len") orelse
                                                (Hn =:= "vec-len") orelse
                                                (Hn =:= "pvec-len") orelse
                                                (Hn =:= "int")) of
                                                true -> i64;
                                                false -> case ((Hn =:= "f64+") orelse
                                                    (Hn =:= "f64-") orelse
                                                    (Hn =:= "f64*") orelse
                                                    (Hn =:= "f64/") orelse
                                                    (Hn =:= "f64-sqrt") orelse
                                                    (Hn =:= "f64")) of
                                                    true -> f64;
                                                    false -> case ((Hn =:= "cat") orelse
                                                        (Hn =:= "str") orelse
                                                        (Hn =:= "sub") orelse
                                                        (Hn =:= "string-append") orelse
                                                        (Hn =:= "substring")) of
                                                        true -> str;
                                                        false -> case ((Hn =:= "not") orelse
                                                            (Hn =:= "=") orelse
                                                            (Hn =:= "<") orelse
                                                            (Hn =:= ">") orelse
                                                            (Hn =:= "<=") orelse
                                                            (Hn =:= ">=") orelse
                                                            (Hn =:= "fx=") orelse
                                                            (Hn =:= "fx<") orelse
                                                            (Hn =:= "fx>") orelse
                                                            (Hn =:= "fx<=") orelse
                                                            (Hn =:= "fx>=") orelse
                                                            (Hn =:= "f64=") orelse
                                                            (Hn =:= "f64<") orelse
                                                            (Hn =:= "f64>") orelse
                                                            (Hn =:= "equal") orelse
                                                            (Hn =:= "eq") orelse
                                                            (Hn =:= "null")) of
                                                            true -> bool;
                                                            false -> nil
                                                        end
                                                    end
                                                end
                                            end
                                        end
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

%% Update `__cur_var_tys` for parallel `let`/`par-let` bindings so local aliases propagate type
%% parameters and shadowed names never leak outer types.
xar_stbl_let_tys_loop(Bnds, OuterStbl, Acc) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> Acc;
        false ->
            B = al_car(Bnds),
            Lhs = case (is_list(B) andalso B =/= []) of
                true -> al_car(B);
                false -> B
            end,
            Rhs = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_car(al_cdr(B));
                false -> nil
            end,
            {values, Sym, HasTy, Ty} = xar_split_let_lhs(Lhs),
            Ity = case al_truthy(HasTy) of
                true -> Ty;
                false -> xar_infer_arg_ty(Rhs, OuterStbl)
            end,
            xar_stbl_let_tys_loop(al_cdr(Bnds), OuterStbl, al_put(Acc, string:lowercase(al_str(Sym)), Ity))
    end.

%% Update `__cur_var_tys` sequentially for `let*` bindings.
xar_stbl_letstar_tys_loop(Bnds, Stbl) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> Stbl;
        false ->
            B = al_car(Bnds),
            Lhs = case (is_list(B) andalso B =/= []) of
                true -> al_car(B);
                false -> B
            end,
            Rhs = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_car(al_cdr(B));
                false -> nil
            end,
            {values, Sym, HasTy, Ty} = xar_split_let_lhs(Lhs),
            Ity = case al_truthy(HasTy) of
                true -> Ty;
                false -> xar_infer_arg_ty(Rhs, Stbl)
            end,
            Vt = al_map_get_or(Stbl, "__cur_var_tys", #{}),
            St2 = al_put(Stbl, "__cur_var_tys", al_put(Vt, string:lowercase(al_str(Sym)), Ity)),
            xar_stbl_letstar_tys_loop(al_cdr(Bnds), St2)
    end.

%% Return an updated `stbl` carrying `let`/`par-let`/`let*` binding types when Rust trait bounds or
%% trait declarations are active, leaving `stbl` untouched otherwise.
% -spec xar_stbl_let_tys(any(), any(), boolean(), string()) -> any().
xar_stbl_let_tys(Stbl, Bnds, IsStar, Lang) ->
    case ((Lang =:= "rust") andalso
        (not (Stbl =:= nil orelse Stbl =:= [])) andalso
        (maps:is_key("__cur_bounds", Stbl) orelse maps:is_key("__has_traits", Stbl))) of
        true ->
            case al_truthy(IsStar) of
                true -> xar_stbl_letstar_tys_loop(Bnds, Stbl);
                false ->
                    Vt = al_map_get_or(Stbl, "__cur_var_tys", #{}),
                    al_put(Stbl, "__cur_var_tys", xar_stbl_let_tys_loop(Bnds, Stbl, Vt))
            end;
        false -> Stbl
    end.

%% Return an updated `stbl` recording lambda parameter types when Rust trait bounds or traits are active.
% -spec xar_stbl_lambda_tys(any(), any(), string()) -> any().
xar_stbl_lambda_tys(Stbl, Params, Lang) ->
    case ((Lang =:= "rust") andalso
        (not (Stbl =:= nil orelse Stbl =:= [])) andalso
        (maps:is_key("__cur_bounds", Stbl) orelse maps:is_key("__has_traits", Stbl))) of
        true -> xar_stbl_with_param_tys(Stbl, Params);
        false -> Stbl
    end.

%% Update `__cur_var_tys` for `mv-let`/`bind` binders: declared binder types win, then element types
%% inferred from a direct `(values ...)` (or single-value) producer, else `nil` to clear shadowed outer types.
xar_stbl_mvlet_tys_loop(Vars, Vals, OuterStbl, Acc) ->
    case (not (is_list(Vars) andalso Vars =/= [])) of
        true -> Acc;
        false ->
            {values, Sym, HasTy, Ty} = xar_split_let_lhs(al_car(Vars)),
            HasV = (is_list(Vals) andalso Vals =/= []),
            Ity = case al_truthy(HasTy) of
                true -> Ty;
                false -> case al_truthy(HasV) of
                    true -> xar_infer_arg_ty(al_car(Vals), OuterStbl);
                    false -> nil
                end
            end,
            Acc2 = case (is_atom(Sym) andalso (not (al_str(Sym) =:= "_"))) of
                true -> al_put(Acc, string:lowercase(al_str(Sym)), Ity);
                false -> Acc
            end,
            xar_stbl_mvlet_tys_loop(
                al_cdr(Vars),
                case al_truthy(HasV) of
                    true -> al_cdr(Vals);
                    false -> nil
                end,
                OuterStbl,
                Acc2
            )
    end.

%% Return an updated `stbl` recording `mv-let`/`bind` binder types when Rust trait bounds or traits are active.
% -spec xar_stbl_mvlet_tys(any(), any(), any(), string()) -> any().
xar_stbl_mvlet_tys(Stbl, Vars, Prod, Lang) ->
    case ((Lang =:= "rust") andalso
        (not (Stbl =:= nil orelse Stbl =:= [])) andalso
        (maps:is_key("__cur_bounds", Stbl) orelse maps:is_key("__has_traits", Stbl)) andalso
        al_truthy(xar_proper_list_p(Vars))) of
        true ->
            Vals = case ((is_list(Prod) andalso Prod =/= []) andalso
                is_atom(al_car(Prod)) andalso
                (string:lowercase(al_str(al_car(Prod))) =:= "values")) of
                true -> al_cdr(Prod);
                false -> case ((is_list(Vars) andalso Vars =/= []) andalso al_null(al_cdr(Vars))) of
                    true -> [Prod];
                    false -> nil
                end
            end,
            Vt = al_map_get_or(Stbl, "__cur_var_tys", #{}),
            al_put(Stbl, "__cur_var_tys", xar_stbl_mvlet_tys_loop(Vars, Vals, Stbl, Vt));
        false -> Stbl
    end.

%% Propagate struct/ADT field types into constructor sub-patterns and clear/retype shadowed match binders.
xar_stbl_pat_tys_fields(Args, Ftys, Env, Stbl, Vt) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> Vt;
        false ->
            Ft = case (is_list(Ftys) andalso Ftys =/= []) of
                true -> al_car(Ftys);
                false -> nil
            end,
            Frem = case (is_list(Ftys) andalso Ftys =/= []) of
                true -> al_cdr(Ftys);
                false -> nil
            end,
            xar_stbl_pat_tys_fields(
                al_cdr(Args),
                Frem,
                Env,
                Stbl,
                xar_stbl_pat_tys_loop(al_car(Args), Ft, Env, Stbl, Vt)
            )
    end.

%% Apply `xar-stbl-pat-tys-loop` across every branch of an `(or ...)` pattern.
xar_stbl_pat_tys_or(Alts, Hint, Env, Stbl, Vt) ->
    case (not (is_list(Alts) andalso Alts =/= [])) of
        true -> Vt;
        false ->
            xar_stbl_pat_tys_or(
                al_cdr(Alts),
                Hint,
                Env,
                Stbl,
                xar_stbl_pat_tys_loop(al_car(Alts), Hint, Env, Stbl, Vt)
            )
    end.

%% Record every symbol bound by `pat` in `vt`, using `hint` or resolved struct/ADT field types so shadowed
%% names never retain an outer type-parameter binding inside match guards or bodies.
xar_stbl_pat_tys_loop(Pat, Hint, Env, Stbl, Vt) ->
    case ((Pat =:= nil orelse Pat =:= []) orelse
        (Pat =:= true) orelse
        is_number(Pat) orelse
        is_float(Pat) orelse
        is_list(Pat)) of
        true -> Vt;
        false -> case is_atom(Pat) of
            true -> Nm = al_str(Pat),
            case ((Nm =:= "_") orelse
                (Nm =:= "nil") orelse
                (Nm =:= "t") orelse
                al_truthy(xar_adt_zero_field_in_p(Pat, Env, Stbl))) of
                true -> Vt;
                false -> al_put(Vt, string:lowercase(Nm), Hint)
            end;
            false -> case (not (is_list(Pat) andalso Pat =/= [])) of
                true -> Vt;
                false -> case (is_atom(al_car(Pat)) andalso ((al_car(Pat) =:= quote) orelse (al_car(Pat) =:= '__xa_vec_lit'))) of
                    true -> Vt;
                    false -> case is_atom(al_car(Pat)) of
                        true -> Hn = al_str(al_car(Pat)),
                        Args = al_cdr(Pat),
                        case (Hn =:= "or") of
                            true -> xar_stbl_pat_tys_or(Args, Hint, Env, Stbl, Vt);
                            false ->
                                Ftys = xar_stbl_get_field_tys_in(Hn, Env, Stbl),
                                xar_stbl_pat_tys_fields(Args, Ftys, Env, Stbl, Vt)
                        end;
                        false -> Vt
                    end
                end
            end
        end
    end.

%% Clear the transient match-scrutinee type hint on `stbl` before descending into an inner arm or `recv-match`.
xar_stbl_clear_match_scrut(Stbl) ->
    case ((not (Stbl =:= nil orelse Stbl =:= [])) andalso maps:is_key("__cur_match_scrut_ty", Stbl)) of
        true -> al_put(Stbl, "__cur_match_scrut_ty", nil);
        false -> Stbl
    end.

%% Return an updated `stbl` carrying pattern binder types for a `match`/`recv-match` arm when Rust trait
%% bounds or traits are active.
% -spec xar_stbl_pat_tys(any(), any(), any(), string()) -> any().
xar_stbl_pat_tys(Stbl, Pat, Env, Lang) ->
    case ((Lang =:= "rust") andalso
        (not (Stbl =:= nil orelse Stbl =:= [])) andalso
        (maps:is_key("__cur_bounds", Stbl) orelse maps:is_key("__has_traits", Stbl))) of
        true ->
            Hint = maps:get("__cur_match_scrut_ty", Stbl, nil),
            Vt = al_map_get_or(Stbl, "__cur_var_tys", #{}),
            St2 = al_put(Stbl, "__cur_var_tys", xar_stbl_pat_tys_loop(Pat, Hint, Env, Stbl, Vt)),
            xar_stbl_clear_match_scrut(St2);
        false -> Stbl
    end.

%% Collect all parameter indices of a trait method whose declared type is the trait's type variable.
% -spec xar_trait_dispatch_idxs_loop(any(), string(), integer(), any()) -> any().
xar_trait_dispatch_idxs_loop(Params, Tyvar, I, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            {values, _Ps, HasTy, Ty} = xar_split_typed_item(al_car(Params)),
            xar_trait_dispatch_idxs_loop(
                al_cdr(Params),
                Tyvar,
                al_wrap((I + 1)),
                case (al_truthy(HasTy) andalso is_atom(Ty) andalso (string:lowercase(al_str(Ty)) =:= Tyvar)) of
                    true -> al_cons(I, Acc);
                    false -> Acc
                end
            )
    end.

%% All parameter indices of trait method `mlow` declared with the trait's implementing type variable.
% -spec xar_trait_dispatch_idxs(string(), any()) -> any().
xar_trait_dispatch_idxs(Mlow, Tf) ->
    case (Tf =:= nil orelse Tf =:= []) of
        true -> [0];
        false ->
            {values, _Tr, Tyvar} = xar_trait_hdr(Tf),
            Decls = xar_filter(xar_trait_methods(Tf), fun(D) -> (string:lowercase(al_str(al_car(D))) =:= Mlow) end),
            case ((Decls =:= nil orelse Decls =:= []) orelse (Tyvar =:= "")) of
                true -> nil;
                false -> xar_trait_dispatch_idxs_loop(al_car(al_cdr(al_car(Decls))), Tyvar, 0, nil)
            end
    end.

%% Resolve an inferred raw type expression to a matching rendered type parameter in `tvs`, or `nil`.
% -spec xar_ty_match_bound_tv(any(), any(), xar_strlist()) -> any().
xar_ty_match_bound_tv(Aty, Tpset, Tvs) ->
    case (is_atom(Aty) andalso (not (Tpset =:= nil orelse Tpset =:= []))) of
        true ->
            {values, _Isb, Nm} = xar_strip_bang(string:lowercase(al_str(Aty))),
            Tv = maps:get(Nm, Tpset, nil),
            case (is_list(Tv) andalso al_truthy(xar_str_in_list_p(Tv, Tvs))) of
                true -> Tv;
                false -> nil
            end;
        false -> nil
    end.

%% Pick the qualifying Rust type parameter by checking the trait method's dispatch argument indices.
% -spec xar_rust_pick_tv_from_idxs(any(), any(), integer(), any(), xar_strlist(), any()) -> any().
xar_rust_pick_tv_from_idxs(Idxs, Args, Nargs, Tpset, Tvs, Stbl) ->
    case (Idxs =:= nil orelse Idxs =:= []) of
        true -> nil;
        false ->
            Idx = al_car(Idxs),
            case ((Idx >= 0) andalso (Idx < Nargs)) of
                true ->
                    Hit = xar_ty_match_bound_tv(xar_infer_arg_ty(al_nth(Idx, Args), Stbl), Tpset, Tvs),
                    case (not (Hit =:= nil orelse Hit =:= [])) of
                        true -> Hit;
                        false -> xar_rust_pick_tv_from_idxs(al_cdr(Idxs), Args, Nargs, Tpset, Tvs, Stbl)
                    end;
                false -> xar_rust_pick_tv_from_idxs(al_cdr(Idxs), Args, Nargs, Tpset, Tvs, Stbl)
            end
    end.

%% Fallback scan across all call arguments when no trait dispatch index matched.
% -spec xar_rust_pick_tv_from_args(any(), any(), xar_strlist(), any()) -> any().
xar_rust_pick_tv_from_args(Args, Tpset, Tvs, Stbl) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> nil;
        false ->
            Hit = xar_ty_match_bound_tv(xar_infer_arg_ty(al_car(Args), Stbl), Tpset, Tvs),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> Hit;
                false -> xar_rust_pick_tv_from_args(al_cdr(Args), Tpset, Tvs, Stbl)
            end
    end.

%% True when a call argument is a concrete literal or carries a known non-type-parameter type.
% -spec xar_rust_arg_is_concrete_p(any(), any(), any()) -> boolean().
xar_rust_arg_is_concrete_p(Arg, Tpset, Stbl) ->
    case (is_number(Arg) orelse
        is_float(Arg) orelse
        is_list(Arg) orelse
        (Arg =:= nil orelse Arg =:= []) orelse
        (Arg =:= true)) of
        true -> true;
        false -> Aty = xar_infer_arg_ty(Arg, Stbl),
        case (Aty =:= nil orelse Aty =:= []) of
            true -> nil;
            false -> case is_atom(Aty) of
                true -> {values, _Isb, Nm} = xar_strip_bang(string:lowercase(al_str(Aty))),
                ((Tpset =:= nil orelse Tpset =:= []) orelse (not maps:is_key(Nm, Tpset)));
                false -> true
            end
        end
    end.

%% True when any trait-dispatch argument at indices `idxs` is concrete rather than a type parameter.
% -spec xar_rust_any_idx_concrete_p(any(), any(), integer(), any(), any()) -> boolean().
xar_rust_any_idx_concrete_p(Idxs, Args, Nargs, Tpset, Stbl) ->
    case (Idxs =:= nil orelse Idxs =:= []) of
        true -> nil;
        false ->
            Idx = al_car(Idxs),
            case ((Idx >= 0) andalso
                (Idx < Nargs) andalso
                al_truthy(xar_rust_arg_is_concrete_p(al_nth(Idx, Args), Tpset, Stbl))) of
                true -> true;
                false -> xar_rust_any_idx_concrete_p(al_cdr(Idxs), Args, Nargs, Tpset, Stbl)
            end
    end.

%% Pick the Rust type parameter (`A`, `B`, ...) that qualifies a trait-method call site resolved in `env`
%% from its actual dispatch arguments, or `nil` when the call should stay unqualified.
% -spec xar_rust_call_bound_tv_in(string(), any(), any(), any()) -> any().
xar_rust_call_bound_tv_in(Raw, Args, Env, Stbl) ->
    Tvs = xar_cur_bound_tvs_in(Raw, Env, Stbl),
    case (Tvs =:= nil orelse Tvs =:= []) of
        true -> nil;
        false ->
            {values, Tl, Mlow} = xar_method_trait_in(Raw, Env, Stbl),
            Tpset = xar_eff_tpset(nil, Stbl),
            Tf = case (Tl =:= nil orelse Tl =:= []) of
                true -> nil;
                false -> xar_trait_form_of(Tl, Stbl)
            end,
            Idxs = xar_trait_dispatch_idxs(Mlow, Tf),
            Nargs = xar_proper_list_len(Args),
            Hit = xar_rust_pick_tv_from_idxs(Idxs, Args, Nargs, Tpset, Tvs, Stbl),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> Hit;
                false -> case al_null(al_cdr(Tvs)) of
                    true -> case al_truthy(xar_rust_any_idx_concrete_p(Idxs, Args, Nargs, Tpset, Stbl)) of
                        true -> nil;
                        false -> al_car(Tvs)
                    end;
                    false -> xar_rust_pick_tv_from_args(Args, Tpset, Tvs, Stbl)
                end
            end
    end.

%% Pick the Rust type parameter qualifying a bare trait-method call site without module context.
% -spec xar_rust_call_bound_tv(string(), any(), any()) -> any().
xar_rust_call_bound_tv(Raw, Args, Stbl) ->
    xar_rust_call_bound_tv_in(Raw, Args, nil, Stbl).

%% Prepare arguments for a Rust bound-qualified trait call: borrow `(fn ...)`-typed identifiers with
%% `&` (since `impl Fn` is not `Clone` and `&F` implements `Fn`), and `.clone()` other identifiers.
% -spec xar_rust_clone_bound_args_typed(any(), any(), any(), xar_strlist()) -> xar_strlist().
xar_rust_clone_bound_args_typed(RawArgs, Vals, Stbl, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> lists:reverse(Acc);
        false ->
            V = al_car(Vals),
            HasRaw = (is_list(RawArgs) andalso RawArgs =/= []),
            R = case al_truthy(HasRaw) of
                true -> al_car(RawArgs);
                false -> nil
            end,
            Rrem = case al_truthy(HasRaw) of
                true -> al_cdr(RawArgs);
                false -> nil
            end,
            Out = case al_truthy(xar_ident_like_p(V)) of
                true ->
                    case (al_truthy(HasRaw) andalso al_truthy(xar_ty_is_fn_p(xar_infer_arg_ty(R, Stbl)))) of
                        true -> ("&" ++ V);
                        false -> (V ++ ".clone()")
                    end;
                false -> V
            end,
            xar_rust_clone_bound_args_typed(Rrem, al_cdr(Vals), Stbl, al_cons(Out, Acc))
    end.

%% Convert concrete `str` arguments to owned `String` (`.to_string()`) on unqualified Rust trait-method
%% forwarder calls, matching `impl Trait for String` when Alien string literals or locals render as `&str`.
% -spec xar_rust_coerce_trait_str_args(any(), any(), any(), xar_strlist()) -> xar_strlist().
xar_rust_coerce_trait_str_args(RawArgs, Vals, Stbl, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> lists:reverse(Acc);
        false ->
            V = al_car(Vals),
            HasRaw = (is_list(RawArgs) andalso RawArgs =/= []),
            R = case al_truthy(HasRaw) of
                true -> al_car(RawArgs);
                false -> nil
            end,
            Rrem = case al_truthy(HasRaw) of
                true -> al_cdr(RawArgs);
                false -> nil
            end,
            Out = case (al_truthy(HasRaw) andalso (xar_infer_arg_ty(R, Stbl) =:= str)) of
                true -> (xar_wrap_recv(V) ++ ".to_string()");
                false -> V
            end,
            xar_rust_coerce_trait_str_args(Rrem, al_cdr(Vals), Stbl, al_cons(Out, Acc))
    end.

%% Attach the enclosing function's declared `!e` effect-variable set to an immutable symbol table copy, so a type
%% application on an imported or otherwise unresolved constructor (`(ExtRouter !e)`) still erases its effect
%% argument instead of leaking an undeclared target type parameter.
xar_stbl_with_evset(Stbl, Evset) ->
    case (Evset =:= nil orelse Evset =:= []) of
        true -> Stbl;
        false ->
            al_put(case (Stbl =:= nil orelse Stbl =:= []) of
    true -> #{};
    false -> Stbl
end, "__cur_evset", Evset)
    end.

%% Attach the enclosing declaration's value type-parameter set and `!e` effect-variable set to `stbl`.
xar_stbl_with_hdr_params(Stbl, Tpset, Tparams) ->
    {values, _Vtps, Evars} = xar_partition_tparams(Tparams),
    Evset = case (Evars =:= nil orelse Evars =:= []) of
        true -> nil;
        false -> xar_tparam_strs_to_set(Evars, #{})
    end,
    xar_stbl_with_evset(xar_stbl_with_tpset(Stbl, Tpset), Evset).

%% Resolve the enclosing function's effect-variable set from the symbol table's scoped slot.
xar_cur_evset(Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get("__cur_evset", Stbl, nil)
    end.

%% Resolve the active generic type-parameter set from an explicit argument or the symbol table's scoped slot.
xar_eff_tpset(Tpset, Stbl) ->
    case (not (Tpset =:= nil orelse Tpset =:= [])) of
        true -> Tpset;
        false -> case (Stbl =:= nil orelse Stbl =:= []) of
            true -> nil;
            false -> maps:get("__cur_tpset", Stbl, nil)
        end
    end.

%% Mark a symbol-table copy so Rust `(fn ...)` types inside aliases, structs, ADTs, containers, or nested fn types emit `Box<dyn Fn(...) -> R>`.
xar_stbl_rust_dyn(Stbl, Lang) ->
    case (Lang =:= "rust") of
        true ->
            al_put(case (Stbl =:= nil orelse Stbl =:= []) of
    true -> #{};
    false -> Stbl
end, "__rust_dyn_fn", true);
        false -> Stbl
    end.

%% Find the first unused numeric suffix (`Base2`, `Base3`, ...) for disambiguating colliding generic type parameters.
% -spec xar_tparam_fresh(string(), integer(), xar_strset()) -> string().
xar_tparam_fresh(Base, K, Taken) ->
    Cand = (Base ++ al_str(K)),
    case maps:is_key(Cand, Taken) of
        true -> xar_tparam_fresh(Base, al_wrap((K + 1)), Taken);
        false -> Cand
    end.

%% Disambiguate generic type parameters per declaration into distinct PascalCase identifiers and a `raw-low -> rendered` lookup map.
xar_disambig_tparams_loop(Tps, Kw, IsGo, Taken, AccVs, Tpmap) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> {values, lists:reverse(AccVs), Tpmap};
        false ->
            Tp = al_car(Tps),
            Base = case al_truthy(IsGo) of
                true -> xar_go_pascal_ident(Tp, Kw);
                false -> xar_pascal_ident(Tp, Kw)
            end,
            Chosen = case maps:is_key(Base, Taken) of
                true -> xar_tparam_fresh(Base, 2, Taken);
                false -> Base
            end,
            Ntaken = al_put(Taken, Chosen, true),
            Ntpmap = case maps:is_key(Tp, Tpmap) of
                true -> Tpmap;
                false -> al_put(Tpmap, Tp, Chosen)
            end,
            xar_disambig_tparams_loop(al_cdr(Tps), Kw, IsGo, Ntaken, al_cons(Chosen, AccVs), Ntpmap)
    end.

%% Return true if a lowercased generic header parameter is a `!`-prefixed effect variable (e.g. `!e`).
% -spec xar_eff_var_str_p(string()) -> boolean().
xar_eff_var_str_p(S) ->
    ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33)).

%% Tail-recursively partition generic header parameters into value type parameters and `!`-prefixed effect variables.
xar_partition_tparams_loop(Tps, AccT, AccE) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> {values, lists:reverse(AccT), lists:reverse(AccE)};
        false ->
            Tp = al_car(Tps),
            case al_truthy(xar_eff_var_str_p(Tp)) of
                true -> xar_partition_tparams_loop(al_cdr(Tps), AccT, al_cons(Tp, AccE));
                false -> xar_partition_tparams_loop(al_cdr(Tps), al_cons(Tp, AccT), AccE)
            end
    end.

%% Split a generic header parameter list into `(values value-tparams effect-vars)` preserving declaration order.
xar_partition_tparams(Tps) ->
    xar_partition_tparams_loop(Tps, nil, nil).

%% Value (non-effect) parameters of a declared type header, the arity a target type application carries.
xar_value_tparams(Tps) ->
    {values, Vtps, _Evs} = xar_partition_tparams(Tps),
    Vtps.

%% Recognize a `(trait (Ord a) (m (params) -> R) ...)` declaration, the Wave-T9C trait form whose
%% header names the trait and its single implementing type variable.
% -spec xar_trait_form_p(any()) -> boolean().
xar_trait_form_p(F) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case is_atom(al_car(F)) of
                true ->
                    case (al_str(al_car(F)) =:= "trait") of
                        true ->
                            case (xar_proper_list_len(F) >= 2) of
                                true ->
                                    case is_atom(al_car(al_cdr(F))) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case al_pairp(al_car(al_cdr(F))) of
                                                true ->
                                                    case al_truthy(xar_proper_list_p(al_car(al_cdr(F)))) of
                                                        true ->
                                                            is_atom(al_car(al_car(al_cdr(F))));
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
    end.

%% Split a trait header into `(values raw-name tyvar-low)`, where the type variable is `""` for the
%% bare `(trait Name ...)` spelling.
xar_trait_hdr(F) ->
    H = al_car(al_cdr(F)),
    case is_atom(H) of
        true -> {values, al_str(H), ""};
        false ->
            {values, al_str(al_car(H)), case al_pairp(al_cdr(H)) of
    true -> string:lowercase(al_str(al_car(al_cdr(H))));
    false -> ""
end}
    end.

%% Recognize a Wave-T11 default method `(def m (params) [-> R] body...)` inside a trait body (also
%% spelled `def-`, `defun` or `defun-local`), the shape whose body every impl omitting `m` reaches;
%% a header with no body after its `-> R` marker is a declaration, not a default.
% -spec xar_trait_default_def_p(any()) -> boolean().
xar_trait_default_def_p(D) ->
    case (is_list(D) andalso D =/= []) of
        true ->
            case is_atom(al_car(D)) of
                true ->
                    case (al_truthy(xar_str_eq2(al_str(al_car(D)), "def", "def-")) orelse
                        al_truthy(xar_str_eq2(al_str(al_car(D)), "defun", "defun-local"))) of
                        true ->
                            case al_truthy(xar_proper_list_p(D)) of
                                true ->
                                    case (xar_proper_list_len(D) >= 4) of
                                        true ->
                                            case is_atom(al_car(al_cdr(D))) of
                                                true ->
                                                    case al_truthy(xar_proper_list_p(al_car(al_cdr(al_cdr(D))))) of
                                                        true ->
                                                            begin
                                                                Rest = al_cdr(al_cdr(al_cdr(D))),
                                                                case (is_atom(al_car(Rest)) andalso al_truthy(xar_str_eq2(al_str(al_car(Rest)), "->", "|->|"))) of
                                                                    true -> (xar_proper_list_len(Rest) >= 3);
                                                                    false -> true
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
    end.

%% Recognize a bodyless `(def m (params) -> R)` inside a trait: a required method declaration spelled
%% with a definition head, never a default.
% -spec xar_trait_bodyless_def_p(any()) -> boolean().
xar_trait_bodyless_def_p(D) ->
    case (is_list(D) andalso D =/= []) of
        true ->
            case is_atom(al_car(D)) of
                true ->
                    case (al_truthy(xar_str_eq2(al_str(al_car(D)), "def", "def-")) orelse
                        al_truthy(xar_str_eq2(al_str(al_car(D)), "defun", "defun-local"))) of
                        true ->
                            case al_truthy(xar_proper_list_p(D)) of
                                true ->
                                    case (xar_proper_list_len(D) >= 3) of
                                        true ->
                                            case is_atom(al_car(al_cdr(D))) of
                                                true ->
                                                    case al_truthy(xar_proper_list_p(al_car(al_cdr(al_cdr(D))))) of
                                                        true ->
                                                            (not al_truthy(xar_trait_default_def_p(D)));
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

%% Recognize the `:super` keyword that introduces a trait's supertrait header or header list.
% local
% -spec xar_super_kw_p(any()) -> boolean().
xar_super_kw_p(X) ->
    (is_atom(X) andalso (string:lowercase(al_str(X)) =:= ":super")).

%% Recognize a renderer-internal `(:alien-... ...)` marker entry, which is never a trait method.
% -spec xar_t11_marker_p(any()) -> boolean().
xar_t11_marker_p(D) ->
    case (is_list(D) andalso D =/= []) of
        true ->
            case is_atom(al_car(D)) of
                true ->
                    begin
                        S = al_str(al_car(D)),
                        ((al_len(S) > 7) andalso (al_sub(S, 0, 7) =:= ":alien-"))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Declaration-shaped view `(m (params) -> R)` of a default method, so signature consumers treat
%% defaulted and required methods alike.
xar_default_as_decl(D) ->
    Rest = al_cdr(al_cdr(al_cdr(D))),
    case ((is_list(Rest) andalso Rest =/= []) andalso
        is_atom(al_car(Rest)) andalso
        al_truthy(xar_str_eq2(al_str(al_car(Rest)), "->", "|->|")) andalso
        al_pairp(al_cdr(Rest))) of
        true -> [al_car(al_cdr(D)), al_car(al_cdr(al_cdr(D))), al_car(Rest), al_car(al_cdr(Rest))];
        false -> [al_car(al_cdr(D)), al_car(al_cdr(al_cdr(D)))]
    end.

%% Walk a trait body collecting method headers: skip `:super` and its operand and internal markers,
%% turn default definitions into declaration headers, and drop malformed entries.
% local
xar_trait_items_loop(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xar_super_kw_p(al_car(Xs))) of
            true -> xar_trait_items_loop(
                case al_pairp(al_cdr(Xs)) of
                    true -> al_cdr(al_cdr(Xs));
                    false -> nil
                end,
                Acc
            );
            false -> case al_truthy(xar_trait_default_def_p(al_car(Xs))) of
                true -> xar_trait_items_loop(al_cdr(Xs), al_cons(xar_default_as_decl(al_car(Xs)), Acc));
                false -> case al_truthy(xar_t11_marker_p(al_car(Xs))) of
                    true -> xar_trait_items_loop(al_cdr(Xs), Acc);
                    false -> case al_truthy(xar_trait_bodyless_def_p(al_car(Xs))) of
                        true -> xar_trait_items_loop(al_cdr(Xs), al_cons(xar_default_as_decl(al_car(Xs)), Acc));
                        false -> D = al_car(Xs),
                        xar_trait_items_loop(
                            al_cdr(Xs),
                            case ((is_list(D) andalso D =/= []) andalso
                                is_atom(al_car(D)) andalso
                                al_truthy(xar_proper_list_p(D)) andalso
                                (xar_proper_list_len(D) >= 2) andalso
                                (not al_truthy(xar_str_eq2(al_str(al_car(D)), "def", "def-"))) andalso
                                (not al_truthy(xar_str_eq2(al_str(al_car(D)), "defun", "defun-local")))) of
                                true -> al_cons(D, Acc);
                                false -> Acc
                            end
                        )
                    end
                end
            end
        end
    end.

%% Method declaration headers of a trait (required and defaulted alike), in source order.
xar_trait_methods(F) ->
    xar_trait_items_loop(al_cdr(al_cdr(F)), nil).

%% Default method definitions of a trait (`(def m ...)` entries with real bodies), in source order.
xar_trait_defaults(F) ->
    xar_filter(al_cdr(al_cdr(F)), fun(D) -> xar_trait_default_def_p(D) end).

%% Lowercased names of a trait's default methods.
xar_trait_default_lows(F) ->
    xar_map_list(xar_trait_defaults(F), fun(D) -> string:lowercase(al_str(al_car(al_cdr(D)))) end).

%% Find the operand following `:super` in a trait body, or `nil` when the trait has no supertraits.
% local
xar_trait_super_arg(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case (al_truthy(xar_super_kw_p(al_car(Xs))) andalso al_pairp(al_cdr(Xs))) of
            true -> al_car(al_cdr(Xs));
            false -> xar_trait_super_arg(al_cdr(Xs))
        end
    end.

%% Supertrait headers of a trait: `:super (Eq a)` yields one header and `:super ((Eq a) (Show a))`
%% a list of them; anything else yields none.
xar_trait_supers(F) ->
    X = xar_trait_super_arg(al_cdr(al_cdr(F))),
    case ((is_list(X) andalso X =/= []) andalso is_atom(al_car(X))) of
        true -> [X];
        false -> case ((is_list(X) andalso X =/= []) andalso
            al_truthy(xar_proper_list_p(X)) andalso
            al_truthy(xar_all_p(X, fun(H) -> ((is_list(H) andalso H =/= []) andalso is_atom(al_car(H))) end))) of
            true -> X;
            false -> nil
        end
    end.

%% Raw supertrait names of a trait (`Eq`, `Show`), the spellings bounds and extends clauses use.
xar_trait_super_raws(F) ->
    xar_map_list(xar_trait_supers(F), fun(H) -> al_str(al_car(H)) end).

%% Transitive supertrait closure of a trait, breadth first and deduplicated, resolving each
%% supertrait through `lookup` (a `tlow -> trait-form` function); a cycle cannot loop.
xar_trait_super_closure(F, Lookup) ->
    xar_super_closure_loop(xar_trait_super_raws(F), Lookup, #{}, nil).

%% Worklist step of `xar-trait-super-closure`.
% local
xar_super_closure_loop(Todo, Lookup, Seen, Acc) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true -> lists:reverse(Acc);
        false -> case maps:is_key(string:lowercase(al_car(Todo)), Seen) of
            true -> xar_super_closure_loop(al_cdr(Todo), Lookup, Seen, Acc);
            false -> R = al_car(Todo),
            Tf = Lookup(string:lowercase(R)),
            More = case (Tf =:= nil orelse Tf =:= []) of
                true -> nil;
                false -> xar_trait_super_raws(Tf)
            end,
            xar_super_closure_loop(
                xar_append_fast(al_cdr(Todo), More),
                Lookup,
                al_put(Seen, string:lowercase(R), true),
                al_cons(R, Acc)
            )
        end
    end.

%% Drop the `&rest` marker from a parameter list, keeping the typed tail parameter itself, so trait
%% signatures and generated forwarders never declare a phantom parameter for the marker.
xar_strip_rest_marker(Params, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> lists:reverse(Acc);
        false -> case (is_atom(al_car(Params)) andalso (string:lowercase(al_str(al_car(Params))) =:= "&rest")) of
            true -> xar_strip_rest_marker(al_cdr(Params), Acc);
            false -> xar_strip_rest_marker(al_cdr(Params), al_cons(al_car(Params), Acc))
        end
    end.

%% Split a trait method header into `(values raw-name params has-ret ret-expr)`, reading the `-> R`
%% marker the declaration shares with `def`.
xar_trait_method_parts(D) ->
    Raw = al_str(al_car(D)),
    Params = xar_strip_rest_marker(al_car(al_cdr(D)), nil),
    Rest = al_cdr(al_cdr(D)),
    HasRet = case (is_list(Rest) andalso Rest =/= []) of
        true ->
            case is_atom(al_car(Rest)) of
                true ->
                    case al_truthy(xar_str_eq2(al_str(al_car(Rest)), "->", "|->|")) of
                        true ->
                            al_pairp(al_cdr(Rest));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    {values, Raw, Params, HasRet, case al_truthy(HasRet) of
    true -> al_car(al_cdr(Rest));
    false -> nil
end}.

%% Recognize an `(impl (Ord i64) (def m ...) ...)` declaration (Wave-T9C) or its parameterized
%% Wave-T11 form `(impl ((a Ord)) (Ord (list a)) ...)` binding one trait to a generic type.
% -spec xar_impl_form_p(any()) -> boolean().
xar_impl_form_p(F) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case is_atom(al_car(F)) of
                true ->
                    case (al_str(al_car(F)) =:= "impl") of
                        true ->
                            case (xar_proper_list_len(F) >= 2) of
                                true ->
                                    case al_pairp(al_car(al_cdr(F))) of
                                        true ->
                                            case al_truthy(xar_proper_list_p(al_car(al_cdr(F)))) of
                                                true ->
                                                    case is_atom(al_car(al_car(al_cdr(F)))) of
                                                        true -> al_pairp(al_cdr(al_car(al_cdr(F))));
                                                        false ->
                                                            case al_truthy(xar_impl_cons_shape_p(al_car(al_cdr(F)))) of
                                                                true ->
                                                                    case al_pairp(al_cdr(al_cdr(F))) of
                                                                        true ->
                                                                            case al_pairp(al_car(al_cdr(al_cdr(F)))) of
                                                                                true ->
                                                                                    case al_truthy(xar_proper_list_p(al_car(al_cdr(al_cdr(F))))) of
                                                                                        true ->
                                                                                            (is_atom(al_car(al_car(al_cdr(al_cdr(F))))) andalso al_pairp(al_cdr(al_car(al_cdr(al_cdr(F))))));
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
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
    end.

%% Recognize the Wave-T11 constraint list `((a Ord) (b))` that opens a parameterized impl.
% -spec xar_impl_cons_shape_p(any()) -> boolean().
xar_impl_cons_shape_p(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xar_proper_list_p(X)) of
                true ->
                    xar_all_p(
                        X,
                        fun(C) -> case (is_list(C) andalso C =/= []) of
                                true ->
                                    case is_atom(al_car(C)) of
                                        true ->
                                            case al_truthy(xar_proper_list_p(C)) of
                                                true ->
                                                    xar_all_p(al_cdr(C), fun(S) -> is_atom(S) end);
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end end
                    );
                false -> nil
            end;
        false -> nil
    end.

%% True for a parameterized impl `(impl ((a Ord)) (Ord (list a)) ...)`.
% -spec xar_impl_param_p(any()) -> boolean().
xar_impl_param_p(F) ->
    al_pairp(al_car(al_car(al_cdr(F)))).

%% Header `(Trait Type)` of an impl, skipping the constraint list of a parameterized impl.
% local
xar_impl_hdr_form(F) ->
    case al_truthy(xar_impl_param_p(F)) of
        true -> al_car(al_cdr(al_cdr(F)));
        false -> al_car(al_cdr(F))
    end.

%% Constraint list `((a Ord) ...)` of a parameterized impl, or `nil` for a concrete one.
xar_impl_cons(F) ->
    case al_truthy(xar_impl_param_p(F)) of
        true -> al_car(al_cdr(F));
        false -> nil
    end.

%% Split an impl header into `(values trait-raw type-expr)`.
xar_impl_hdr(F) ->
    H = xar_impl_hdr_form(F),
    {values, al_str(al_car(H)), al_car(al_cdr(H))}.

%% Member `def` forms of an impl, ignoring anything that is not a well-formed definition.
xar_impl_members(F) ->
    xar_filter(
        case al_truthy(xar_impl_param_p(F)) of
            true -> al_cdr(al_cdr(al_cdr(F)));
            false -> al_cdr(al_cdr(F))
        end,
        fun(D) -> case (is_list(D) andalso D =/= []) of
                true ->
                    case is_atom(al_car(D)) of
                        true ->
                            case (al_truthy(xar_str_eq2(al_str(al_car(D)), "def", "def-")) orelse
                                al_truthy(xar_str_eq2(al_str(al_car(D)), "defun", "defun-local"))) of
                                true ->
                                    case (xar_proper_list_len(D) >= 3) of true -> xar_fn_hdr_p(al_car(al_cdr(D))); false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end end
    ).

%% Flatten a type expression into a lowercase dashed label resolved in `env`/`stbl`, qualifying
%% any inline-module type with its owning module (`Pt` inside `module m` -> `"m-pt"`, `geo/Color`
%% -> `"geo-color"`) so impl-record labels never collide across modules defining same-named types.
% -spec xar_ty_expr_label_in(any(), any(), any()) -> string().
xar_ty_expr_label_in(Ty, Env, Stbl) ->
    case is_atom(Ty) of
        true -> Raw = al_str(Ty),
        case ((Env =:= nil orelse Env =:= []) orelse (Stbl =:= nil orelse Stbl =:= [])) of
            true -> string:lowercase(Raw);
            false ->
                {values, Tmod, Mem} = xar_resolve_mod_sym(Raw, true, Env, Stbl),
                case (Tmod =:= nil orelse Tmod =:= []) of
                    true -> string:lowercase(Raw);
                    false -> (xar_slash_to_dash(Tmod) ++ "-" ++ string:lowercase(Mem))
                end
        end;
        false -> case (Ty =:= nil orelse Ty =:= []) of
            true -> "nil";
            false -> case (is_list(Ty) andalso Ty =/= []) of
                true -> string_join(xar_map_list(Ty, fun(X) -> xar_ty_expr_label_in(X, Env, Stbl) end), "-");
                false -> string:lowercase(al_str(Ty))
            end
        end
    end.

%% Flatten a type expression into a lowercase dashed label (`i64`, `point`, `list-i64`) used to build
%% per-impl function and type names that stay injective across impls of one trait.
% -spec xar_ty_expr_label(any()) -> string().
xar_ty_expr_label(Ty) ->
    case is_atom(Ty) of
        true -> string:lowercase(al_str(Ty));
        false -> case (Ty =:= nil orelse Ty =:= []) of
            true -> "nil";
            false -> case (is_list(Ty) andalso Ty =/= []) of
                true -> string_join(xar_map_list(Ty, fun(X) -> xar_ty_expr_label(X) end), "-");
                false -> string:lowercase(al_str(Ty))
            end
        end
    end.

%% Map a label's bytes to identifier-safe characters, turning separators into `_` so impl labels are
%% legal names in every target.
% -spec xar_label_ident_loop(string(), integer(), integer(), xar_strlist()) -> string().
xar_label_ident_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(S, I),
            xar_label_ident_loop(
                S,
                al_wrap((I + 1)),
                N,
                al_cons(case (((C >= 48) andalso (C =< 57)) orelse
                    ((C >= 65) andalso (C =< 90)) orelse
                    ((C >= 97) andalso (C =< 122))) of
                    true -> al_sub(S, I, al_wrap((I + 1)));
                    false -> "_"
                end, Acc)
            )
    end.

%% Identifier-safe spelling of a label built from a type expression.
% -spec xar_label_ident(string()) -> string().
xar_label_ident(S) ->
    xar_label_ident_loop(S, 0, al_len(S), nil).

%% Module prefix of a canonical slash-qualified key (`"m/ord"` -> `"m"`), or `nil` for a bare key.
% -spec xar_key_mod(string()) -> any().
xar_key_mod(K) ->
    N = al_len(K),
    Sl = xar_last_slash_loop(K, 0, N, -1),
    case ((Sl > 0) andalso (al_wrap((Sl + 1)) < N)) of
        true -> al_sub(K, 0, Sl);
        false -> nil
    end.

%% Unqualified base segment of a canonical key (`"m/ord"` -> `"ord"`, `"ord"` -> `"ord"`).
% -spec xar_key_base(string()) -> string().
xar_key_base(K) ->
    N = al_len(K),
    Sl = xar_last_slash_loop(K, 0, N, -1),
    case ((Sl > 0) andalso (al_wrap((Sl + 1)) < N)) of
        true -> al_sub(K, al_wrap((Sl + 1)), N);
        false -> K
    end.

%% Replace `/` bytes with `-` in a canonical trait key so cross-module impl helper names stay bare identifiers.
% -spec xar_slash_to_dash_loop(string(), integer(), integer(), xar_strlist()) -> string().
xar_slash_to_dash_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            xar_slash_to_dash_loop(
                S,
                al_wrap((I + 1)),
                N,
                al_cons(case (al_at(S, I) =:= 47) of
                    true -> "-";
                    false -> al_sub(S, I, al_wrap((I + 1)))
                end, Acc)
            )
    end.

%% Dash-separated spelling of a canonical trait key (`"m/ord"` -> `"m-ord"`).
% -spec xar_slash_to_dash(string()) -> string().
xar_slash_to_dash(S) ->
    xar_slash_to_dash_loop(S, 0, al_len(S), nil).

%% Dashed base name of one impl (`ord-i64` in its declaring module, `m-ord-box` for cross-module impls),
%% the stem every target derives its impl function names from.
% -spec xar_impl_base_raw_in(string(), any(), any()) -> string().
xar_impl_base_raw_in(Tkey, ImplMod, Ty) ->
    Tmod = xar_key_mod(Tkey),
    Tbase = xar_key_base(Tkey),
    Tstem = case ((Tmod =:= nil orelse Tmod =:= []) orelse (Tmod =:= ImplMod)) of
        true -> Tbase;
        false -> xar_slash_to_dash(Tkey)
    end,
    (Tstem ++ "-" ++ xar_ty_expr_label(Ty)).

%% Dashed base name of one impl without module context (`ord-i64`).
% -spec xar_impl_base_raw(any(), any()) -> string().
xar_impl_base_raw(TraitRaw, Ty) ->
    (string:lowercase(TraitRaw) ++ "-" ++ xar_ty_expr_label(Ty)).

%% Rewrite one impl member into a uniquely named top-level `def` (`cmp` -> `ord-i64-cmp`) so the
%% ordinary function renderers emit its body and targets without overloading keep distinct names.
%% A parameterized impl's constraints become the member's constrained generic header.
xar_impl_member_rename(Base, D, Cs) ->
    Hdr = al_car(al_cdr(D)),
    Mraw = case is_atom(Hdr) of
        true -> al_str(Hdr);
        false -> al_str(al_car(Hdr))
    end,
    Nsym = al_sym((Base ++ "-" ++ string:lowercase(Mraw))),
    Own = case is_atom(Hdr) of
        true -> nil;
        false -> al_cdr(Hdr)
    end,
    Tps = xar_append_fast(Cs, Own),
    Nhdr = case (Tps =:= nil orelse Tps =:= []) of
        true -> Nsym;
        false -> al_cons(Nsym, Tps)
    end,
    [al_car(D) | al_cons(Nhdr, al_cdr(al_cdr(D)))].

%% Give an impl member the impl's constrained generic header while keeping its source name, the shape
%% overloading targets (C++20) and Rust impl items render a parameterized impl member from.
xar_impl_member_generic(D, Cs) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> D;
        false ->
            Hdr = al_car(al_cdr(D)),
            Own = case is_atom(Hdr) of
                true -> nil;
                false -> al_cdr(Hdr)
            end,
            Nm = case is_atom(Hdr) of
                true -> Hdr;
                false -> al_car(Hdr)
            end,
            [al_car(D) | al_cons(al_cons(Nm, xar_append_fast(Cs, Own)), al_cdr(al_cdr(D)))]
    end.

%% Method name of an impl member as written in the source.
% -spec xar_impl_member_name(any()) -> string().
xar_impl_member_name(D) ->
    Hdr = al_car(al_cdr(D)),
    case is_atom(Hdr) of
        true -> al_str(Hdr);
        false -> al_str(al_car(Hdr))
    end.

%% All renamed member definitions of an impl using canonical trait key `tkey` and enclosing module `impl-mod`.
% -spec xar_impl_renamed_members_in(any(), string(), any()) -> any().
xar_impl_renamed_members_in(F, Tkey, ImplMod) ->
    {values, _Traw, Ty} = xar_impl_hdr(F),
    Base = xar_impl_base_raw_in(Tkey, ImplMod, Ty),
    Cs = xar_impl_cons(F),
    xar_map_list(xar_impl_members(F), fun(D) -> xar_impl_member_rename(Base, D, Cs) end).

%% All renamed member definitions of an impl without module context.
xar_impl_renamed_members(F) ->
    {values, Traw, Ty} = xar_impl_hdr(F),
    Base = xar_impl_base_raw(Traw, Ty),
    xar_map_list(xar_impl_members(F), fun(D) -> xar_impl_member_rename(Base, D, xar_impl_cons(F)) end).

%% Parameter symbols of a definition's parameter list, the argument names a synthesized forwarder
%% passes straight through.
xar_param_syms(Params, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            {values, Psym, _Ht, _Ty} = xar_split_typed_item(al_car(Params)),
            xar_param_syms(al_cdr(Params), al_cons(Psym, Acc))
    end.

%% Build the synthesized `(def cmp (params) -> R (ord-i64-cmp x y))` forwarder for one trait method
%% with a single impl record, qualifying the callee with the impl's module when it differs from the trait's module.
% -spec xar_make_forwarder_def_in(string(), string(), any()) -> any().
xar_make_forwarder_def_in(Mlow, Tkey, Rec) ->
    Impl = xar_impl_rec_form(Rec),
    Imod = xar_impl_rec_mod(Rec),
    Tmod = xar_key_mod(Tkey),
    {values, _Traw, Ty} = xar_impl_hdr(Impl),
    D = al_car(xar_filter(
    xar_impl_members(Impl),
    fun(M) -> (string:lowercase(xar_impl_member_name(M)) =:= Mlow) end
)),
    FnBase = (xar_impl_base_raw_in(Tkey, Imod, Ty) ++ "-" ++ Mlow),
    Fn = al_sym(case ((not (Imod =:= nil orelse Imod =:= [])) andalso (not (Imod =:= Tmod))) of
    true -> (Imod ++ "/" ++ FnBase);
    false -> FnBase
end),
    {values, Params, HasRet, Ret} = xar_def_sig_parts(D),
    Call = al_cons(Fn, xar_param_syms(Params, nil)),
    case al_truthy(HasRet) of
        true -> [def, al_sym(Mlow), Params, al_sym("->"), Ret, Call];
        false -> [def, al_sym(Mlow), Params, Call]
    end.

%% Build a synthesized forwarder definition for a bare impl form without module context.
% -spec xar_make_forwarder_def(string(), any()) -> any().
xar_make_forwarder_def(Mlow, Impl) ->
    xar_make_forwarder_def_in(
        Mlow,
        begin
            {values, Traw, _Ty} = xar_impl_hdr(Impl),
            string:lowercase(Traw)
        end,
        al_vec([Impl, nil, #{}, #{}])
    ).

%% Collect one synthesized forwarder per trait method that exactly one impl provides and that the
%% trait owns in its module.
xar_trait_fwd_defs_loop(Mlows, Tkey, Recs, Stbl, Acc) ->
    case (Mlows =:= nil orelse Mlows =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Mlow = al_car(Mlows),
            Defs = xar_filter(Recs, fun(R) -> xar_impl_has_member_p(xar_impl_rec_form(R), Mlow) end),
            xar_trait_fwd_defs_loop(
                al_cdr(Mlows),
                Tkey,
                Recs,
                Stbl,
                case ((Defs =:= nil orelse Defs =:= []) orelse
                    (not al_null(al_cdr(Defs))) orelse
                    (not al_truthy(xar_trait_owns_method_p(Tkey, Mlow, Stbl)))) of
                    true -> Acc;
                    false -> al_cons(xar_make_forwarder_def_in(Mlow, Tkey, al_car(Defs)), Acc)
                end
            )
    end.

%% Synthesized monomorphic forwarder definitions of a trait.
% -spec xar_trait_forwarder_defs(string(), any()) -> any().
xar_trait_forwarder_defs(Tkey, Stbl) ->
    Tf = xar_trait_form_of(Tkey, Stbl),
    Recs = xar_trait_impl_recs(Tkey, Stbl),
    xar_trait_fwd_defs_loop(
        xar_trait_method_lows(Tf, xar_trait_impls(Tkey, Stbl)),
        Tkey,
        Recs,
        Stbl,
        nil
    ).

%% Collect one synthesized definition per trait method that several impls provide, so the name and
%% arity of a dispatching forwarder are registered even where its clauses are emitted by hand.
xar_trait_disp_defs_loop(Mlows, Tkey, Recs, Stbl, Acc) ->
    case (Mlows =:= nil orelse Mlows =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Mlow = al_car(Mlows),
            Defs = xar_filter(Recs, fun(R) -> xar_impl_has_member_p(xar_impl_rec_form(R), Mlow) end),
            xar_trait_disp_defs_loop(
                al_cdr(Mlows),
                Tkey,
                Recs,
                Stbl,
                case ((Defs =:= nil orelse Defs =:= []) orelse
                    al_null(al_cdr(Defs)) orelse
                    (not al_truthy(xar_trait_owns_method_p(Tkey, Mlow, Stbl)))) of
                    true -> Acc;
                    false -> al_cons(xar_make_forwarder_def_in(Mlow, Tkey, al_car(Defs)), Acc)
                end
            )
    end.

%% Synthesized definitions standing in for a trait's multi-impl dispatchers.
% -spec xar_trait_dispatch_defs(string(), any()) -> any().
xar_trait_dispatch_defs(Tkey, Stbl) ->
    Tf = xar_trait_form_of(Tkey, Stbl),
    Recs = xar_trait_impl_recs(Tkey, Stbl),
    xar_trait_disp_defs_loop(
        xar_trait_method_lows(Tf, xar_trait_impls(Tkey, Stbl)),
        Tkey,
        Recs,
        Stbl,
        nil
    ).

%% Return `(values impl-member-defs forwarder-defs)` for an impl resolved under canonical trait key `tkey`
%% and enclosing module `impl-mod`, so callers register impl helpers in `impl-mod` and forwarders in `tmod`.
% -spec xar_impl_expansion_parts_in(any(), string(), any(), any()) -> any().
xar_impl_expansion_parts_in(F, Tkey, ImplMod, Stbl) ->
    Mems = xar_impl_renamed_members_in(F, Tkey, ImplMod),
    Recs = xar_trait_impl_recs(Tkey, Stbl),
    Fwds = case al_truthy(xar_impl_is_last_rec_p(F, ImplMod, Recs)) of
        true -> xar_append_fast(xar_trait_forwarder_defs(Tkey, Stbl), xar_trait_dispatch_defs(Tkey, Stbl));
        false -> nil
    end,
    {values, Mems, Fwds}.

%% Definitions one impl contributes to a target without module context.
xar_impl_expansion_defs(F, Stbl) ->
    {values, Traw, _Ty} = xar_impl_hdr(F),
    {values, Mems, Fwds} = xar_impl_expansion_parts_in(F, string:lowercase(Traw), nil, Stbl),
    xar_append_fast(Mems, Fwds).

%% Replace every `impl` block by its canonical per-impl member definitions in `mod-ctx`/`stbl`,
%% tracking `(import ...)` forms in source order so aliased or unqualified trait impls resolve cleanly.
xar_expand_impl_forms_ctx(Forms, ModCtx, Stbl, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (al_str(al_car(F)) =:= "import") andalso
                (not (Stbl =:= nil orelse Stbl =:= []))) of
                true -> xar_expand_impl_forms_ctx(
                    al_cdr(Forms),
                    xar_mod_ctx_apply_import(ModCtx, F, Stbl),
                    Stbl,
                    al_cons(F, Acc)
                );
                false -> case al_truthy(xar_impl_form_p(F)) of
                    true -> {values, Traw, _Ty} = xar_impl_hdr(F),
                    Cm = case (ModCtx =:= nil orelse ModCtx =:= []) of
                        true -> nil;
                        false -> maps:get("__curmod", ModCtx, nil)
                    end,
                    Tkey = case (Stbl =:= nil orelse Stbl =:= []) of
                        true -> string:lowercase(Traw);
                        false -> xar_resolve_trait_key_ctx(Traw, ModCtx, Stbl)
                    end,
                    xar_expand_impl_forms_ctx(
                        al_cdr(Forms),
                        ModCtx,
                        Stbl,
                        xar_rev_append(xar_impl_renamed_members_in(F, Tkey, Cm), Acc)
                    );
                    false -> xar_expand_impl_forms_ctx(al_cdr(Forms), ModCtx, Stbl, al_cons(F, Acc))
                end
            end
    end.

%% Replace every `impl` block by its canonical per-impl member definitions in scope `env`/`stbl` for name collection.
xar_expand_impl_forms_in(Forms, Env, Stbl, Acc) ->
    Mctx = case (Env =:= nil orelse Env =:= []) of
        true -> xar_mod_ctx_empty(nil);
        false -> xar_env_to_mod_ctx(Env)
    end,
    xar_expand_impl_forms_ctx(Forms, Mctx, Stbl, Acc).

%% Replace every `impl` block by the per-impl definitions it expands to without module context.
xar_expand_impl_forms(Forms, Acc) ->
    xar_expand_impl_forms_in(Forms, nil, nil, Acc).

%% Replace the trait's type variable by `ty` throughout a type expression, so a default method's
%% signature can be restated for one impl's concrete (or parameterized) type.
% -spec xar_subst_tyvar(any(), string(), any()) -> any().
xar_subst_tyvar(X, Tv, Ty) ->
    case (is_atom(X) andalso (string:lowercase(al_str(X)) =:= Tv)) of
        true -> Ty;
        false -> case (is_list(X) andalso X =/= []) of
            true -> al_cons(xar_subst_tyvar(al_car(X), Tv, Ty), xar_subst_tyvar(al_cdr(X), Tv, Ty));
            false -> X
        end
    end.

%% Restate a parameter list with the trait's type variable replaced by `ty` in every annotation.
% local
% -spec xar_subst_params(any(), string(), any(), any()) -> any().
xar_subst_params(Params, Tv, Ty, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Params),
            xar_subst_params(
                al_cdr(Params),
                Tv,
                Ty,
                al_cons(case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso al_pairp(al_cdr(P))) of
                    true -> al_cons(al_car(P), xar_subst_tyvar(al_cdr(P), Tv, Ty));
                    false -> P
                end, Acc)
            )
    end.

%% Normalized spelling of a name for cross-target collision checks: lowercase with `-` and `_`
%% removed, so `Ord_list_a`, `ord-list-a` and `OrdListA` all compare equal.
% -spec xar_name_norm(string()) -> string().
xar_name_norm(S) ->
    xar_name_norm_loop(string:lowercase(S), 0, nil).

%% Byte loop of `xar-name-norm`.
% local
% -spec xar_name_norm_loop(string(), integer(), xar_strlist()) -> string().
xar_name_norm_loop(S, I, Acc) ->
    case (I >= al_len(S)) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(S, I),
            xar_name_norm_loop(
                S,
                al_wrap((I + 1)),
                case ((C =:= 45) orelse (C =:= 95)) of
                    true -> Acc;
                    false -> al_cons(al_sub(S, I, al_wrap((I + 1))), Acc)
                end
            )
    end.

%% Add the normalized names a declaration introduces (definition, struct, type, ADT and variant,
%% trait, module members) to `acc`, the set synthesized names must never collide with.
% local
xar_user_norms_loop(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false -> F = al_car(Forms),
        xar_user_norms_loop(
            al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F)))) of
                true -> Acc;
                false ->
                    Hn = al_str(al_car(F)),
                    H = al_car(al_cdr(F)),
                    case (Hn =:= "module") of
                        true -> xar_user_norms_loop(al_cdr(al_cdr(F)), Acc);
                        false -> case (Hn =:= "data") of
                            true -> xar_user_norms_variants(
                                al_cdr(al_cdr(F)),
                                al_put(Acc, xar_name_norm(
                                    al_str(case (is_list(H) andalso H =/= []) of
                                        true -> al_car(H);
                                        false -> H
                                    end)
                                ), true)
                            );
                            false -> case (is_atom(H) orelse ((is_list(H) andalso H =/= []) andalso is_atom(al_car(H)))) of
                                true -> al_put(Acc, xar_name_norm(
                al_str(case (is_list(H) andalso H =/= []) of
                    true -> al_car(H);
                    false -> H
                end)
            ), true);
                                false -> case (is_atom(al_car(F)) andalso al_null(al_cdr(F))) of
                                    true -> Acc;
                                    false -> Acc
                                end
                            end
                        end
                    end
            end
        )
    end.

%% Add the normalized name of every ADT variant (bare symbol or `(Variant fields...)`).
% local
xar_user_norms_variants(Vs, Acc) ->
    case (not (is_list(Vs) andalso Vs =/= [])) of
        true -> Acc;
        false -> case is_atom(al_car(Vs)) of
            true -> xar_user_norms_variants(al_cdr(Vs), al_put(Acc, xar_name_norm(al_str(al_car(Vs))), true));
            false -> case (al_pairp(al_car(Vs)) andalso is_atom(al_car(al_car(Vs)))) of
                true -> xar_user_norms_variants(al_cdr(Vs), al_put(Acc, xar_name_norm(al_str(al_car(al_car(Vs)))), true));
                false -> xar_user_norms_variants(al_cdr(Vs), Acc)
            end
        end
    end.

%% Normalized names a program declares, including bare ADT variant symbols.
xar_user_norms(Forms) ->
    xar_user_norms_loop(Forms, #{}).

%% First of `base`, `base2`, `base3`, ... whose normalized spelling is not in `taken`.
% -spec xar_fresh_name(string(), any()) -> string().
xar_fresh_name(Base, Taken) ->
    case ((Taken =:= nil orelse Taken =:= []) orelse (not maps:is_key(xar_name_norm(Base), Taken))) of
        true -> Base;
        false -> xar_fresh_name_loop(Base, 2, Taken)
    end.

%% Suffix search of `xar-fresh-name`.
% local
% -spec xar_fresh_name_loop(string(), integer(), any()) -> string().
xar_fresh_name_loop(Base, K, Taken) ->
    Cand = (Base ++ al_str(K)),
    case maps:is_key(xar_name_norm(Cand), Taken) of
        true -> xar_fresh_name_loop(Base, al_wrap((K + 1)), Taken);
        false -> Cand
    end.

%% Name of the shared function holding a trait default's real body: the `(:alien-default-fn m name)`
%% marker the desugaring left in the trait, else the canonical `ord-default-le` spelling.
% -spec xar_trait_default_fn_sym(any(), string()) -> any().
xar_trait_default_fn_sym(Tf, Mlow) ->
    Hit = al_car(xar_filter(
    al_cdr(al_cdr(Tf)),
    fun(X) -> case al_truthy(xar_t11_marker_p(X)) of
            true ->
                ((al_str(al_car(X)) =:= ":alien-default-fn") andalso
                    al_pairp(al_cdr(X)) andalso
                    (string:lowercase(al_str(al_car(al_cdr(X)))) =:= Mlow));
            false -> nil
        end end
)),
    case ((is_list(Hit) andalso Hit =/= []) andalso al_pairp(al_cdr(al_cdr(Hit)))) of
        true -> al_car(al_cdr(al_cdr(Hit)));
        false ->
            {values, Traw, _Tv} = xar_trait_hdr(Tf),
            al_sym((string:lowercase(Traw) ++ "-default-" ++ Mlow))
    end.

%% Symbol the trait's own scope names a default's shared function by: the `(:alien-default-ref m sym)`
%% marker (module-qualified when the function lives beside impls in another module), else its name.
% -spec xar_trait_default_ref(any(), string()) -> any().
xar_trait_default_ref(Tf, Mlow) ->
    Hit = al_car(xar_filter(
    al_cdr(al_cdr(Tf)),
    fun(X) -> case al_truthy(xar_t11_marker_p(X)) of
            true ->
                ((al_str(al_car(X)) =:= ":alien-default-ref") andalso
                    al_pairp(al_cdr(X)) andalso
                    (string:lowercase(al_str(al_car(al_cdr(X)))) =:= Mlow));
            false -> nil
        end end
)),
    case ((is_list(Hit) andalso Hit =/= []) andalso al_pairp(al_cdr(al_cdr(Hit)))) of
        true -> al_car(al_cdr(al_cdr(Hit)));
        false -> xar_trait_default_fn_sym(Tf, Mlow)
    end.

%% Reference to a shared default function homed in scope `home` from code in scope `from`: the bare
%% name within the same scope or towards the top level, else `module/name`.
% local
% -spec xar_t11_scoped_ref(any(), string(), string()) -> any().
xar_t11_scoped_ref(Nm, Home, From) ->
    case ((Home =:= From) orelse (Home =:= "")) of
        true -> Nm;
        false -> al_sym((al_sub(Home, 1, al_len(Home)) ++ "/" ++ al_str(Nm)))
    end.

%% Pieces of a default method `(def m params [-> R] body...)` as `(values params has-ret ret body)`.
xar_default_parts(D) ->
    Params = al_car(al_cdr(al_cdr(D))),
    Rest = al_cdr(al_cdr(al_cdr(D))),
    HasRet = case (is_list(Rest) andalso Rest =/= []) of
        true ->
            case is_atom(al_car(Rest)) of
                true ->
                    case al_truthy(xar_str_eq2(al_str(al_car(Rest)), "->", "|->|")) of
                        true ->
                            al_pairp(al_cdr(Rest));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    {values, Params, HasRet, case al_truthy(HasRet) of
    true -> al_car(al_cdr(Rest));
    false -> nil
end, case al_truthy(HasRet) of
    true -> al_cdr(al_cdr(Rest));
    false -> Rest
end}.

%% Constraint entry `(a Ord Eq Base ...)` naming the trait and its transitive supertraits, the bound a
%% Rust default body needs so every inherited method resolves through `Self::`.
xar_trait_self_bound(F, Tvsym, Lookup) ->
    [Tvsym | al_cons(al_car(al_car(al_cdr(F))), xar_map_list(xar_trait_super_closure(F, Lookup), fun(R) -> al_sym(R) end))].

%% True when a default method's signature mentions the trait's type variable (a parameter or the
%% return type), the case its shared function must be generic over.
% local
% -spec xar_default_mentions_tyvar_p(any(), any(), any(), string()) -> boolean().
xar_default_mentions_tyvar_p(Params, HasRet, Ret, Tyvar) ->
    case (not (Tyvar =:= "")) of
        true ->
            case (not (xar_subst_params(Params, Tyvar, 'xar-no-tyvar', nil) =:= xar_strip_nonlist(Params))) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(HasRet) of
                        true ->
                            (not (xar_subst_tyvar(Ret, Tyvar, 'xar-no-tyvar') =:= Ret));
                        false -> nil
                    end
            end;
        false -> nil
    end.

%% Normalize a parameter list to a proper list for comparisons (a dotted or atom tail is dropped).
% local
xar_strip_nonlist(Xs) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> al_cons(al_car(Xs), xar_strip_nonlist(al_cdr(Xs)));
        false -> nil
    end.

%% Shared module-private function carrying one default's real body: `(def- (ord-default-le (a Ord)) ...)`
%% (the trait bound implies its supertraits). Go leaves the parameter unconstrained because its trait
%% dictionaries live on impl structs, never on the type itself; a default whose signature never
%% mentions the type variable stays a plain function, since no call could infer it.
% -spec xar_trait_default_fn_def(any(), any(), string()) -> any().
xar_trait_default_fn_def(F, D, Lang) ->
    {values, _Traw, Tyvar} = xar_trait_hdr(F),
    {values, Params, HasRet, Ret, Body} = xar_default_parts(D),
    Nm = xar_trait_default_fn_sym(F, string:lowercase(al_str(al_car(al_cdr(D))))),
    Generic = xar_default_mentions_tyvar_p(Params, HasRet, Ret, Tyvar),
    Tp = case (Lang =:= "go") of
        true -> al_car(al_cdr(al_car(al_cdr(F))));
        false -> [al_car(al_cdr(al_car(al_cdr(F)))), al_car(al_car(al_cdr(F)))]
    end,
    Hdr = case al_truthy(Generic) of
        true -> [Nm, Tp];
        false -> Nm
    end,
    case al_truthy(HasRet) of
        true -> ['def-' | [Hdr | [Params | [al_sym("->") | al_cons(Ret, Body)]]]];
        false -> ['def-' | [Hdr | al_cons(Params, Body)]]
    end.

%% True for a default whose type variable appears in its return type but in no parameter: no call can
%% infer a shared generic function's type parameter, so each impl gets the body monomorphized instead.
% -spec xar_default_mono_p(any(), any()) -> boolean().
xar_default_mono_p(F, D) ->
    {values, _Traw, Tyvar} = xar_trait_hdr(F),
    {values, Params, HasRet, Ret, _Body} = xar_default_parts(D),
    case (not (Tyvar =:= "")) of
        true ->
            case (xar_subst_params(Params, Tyvar, 'xar-no-tyvar', nil) =:= xar_strip_nonlist(Params)) of
                true ->
                    case al_truthy(HasRet) of
                        true ->
                            (not (xar_subst_tyvar(Ret, Tyvar, 'xar-no-tyvar') =:= Ret));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Per-impl stub for an omitted default method: the default's signature restated for the impl type,
%% forwarding to the shared default function (or, for a return-only type variable, carrying the
%% monomorphized body itself), so every target's impl machinery sees a full method set.
% -spec xar_trait_default_stub(any(), any(), any(), string()) -> any().
xar_trait_default_stub(F, D, Ty, Scope) ->
    {values, _Traw, Tyvar} = xar_trait_hdr(F),
    {values, Params, HasRet, Ret, Body} = xar_default_parts(D),
    Fn = xar_t11_scoped_ref(
        xar_trait_default_fn_sym(F, string:lowercase(al_str(al_car(al_cdr(D))))),
        xar_trait_default_home(F),
        Scope
    ),
    Ps = case (Tyvar =:= "") of
        true -> Params;
        false -> xar_subst_params(Params, Tyvar, Ty, nil)
    end,
    Tail = case al_truthy(xar_default_mono_p(F, D)) of
        true -> Body;
        false -> [al_cons(Fn, xar_param_syms(xar_strip_rest_marker(Params, nil), nil))]
    end,
    case al_truthy(HasRet) of
        true ->
            [def | [al_car(al_cdr(D)) | [Ps | [al_sym("->") | al_cons(case (Tyvar =:= "") of
    true -> Ret;
    false -> xar_subst_tyvar(Ret, Tyvar, Ty)
end, Tail)]]]];
        false -> [def | [al_car(al_cdr(D)) | al_cons(Ps, Tail)]]
    end.

%% Lowercased names of the monomorphized (return-only type variable) defaults an impl inherits.
xar_impl_mono_stub_lows(F) ->
    Hit = al_car(xar_filter(
    al_cdr(al_cdr(F)),
    fun(X) -> ((is_list(X) andalso X =/= []) andalso
            is_atom(al_car(X)) andalso
            (al_str(al_car(X)) =:= ":alien-default-mono")) end
)),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false -> al_cdr(Hit)
    end.

%% Marker an impl carries naming the default methods it inherits, so targets with native defaults
%% (Rust trait defaults, Go embedding) skip the stub and reach the trait's own default instead.
xar_impl_default_stub_lows(F) ->
    Hit = al_car(xar_filter(
    al_cdr(al_cdr(F)),
    fun(X) -> ((is_list(X) andalso X =/= []) andalso
            is_atom(al_car(X)) andalso
            (al_str(al_car(X)) =:= ":alien-default-stubs")) end
)),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false -> al_cdr(Hit)
    end.

%% True when an impl member is a synthesized default stub rather than a user override.
% -spec xar_impl_member_stub_p(any(), any()) -> boolean().
xar_impl_member_stub_p(F, D) ->
    xar_str_in_list_p(string:lowercase(xar_impl_member_name(D)), xar_impl_default_stub_lows(F)).

%% True when a top-level form is a shared default function the desugaring synthesized (its name is
%% registered under `__synth_defs`), which annotations must never present as user source.
% -spec xar_synth_def_p(any(), any()) -> boolean().
xar_synth_def_p(F, Stbl) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case is_atom(al_car(F)) of
                true ->
                    case al_pairp(al_cdr(F)) of
                        true ->
                            case (not (Stbl =:= nil orelse Stbl =:= [])) of
                                true ->
                                    case maps:is_key("__synth_defs", Stbl) of
                                        true ->
                                            begin
                                                H = al_car(al_cdr(F)),
                                                maps:is_key(string:lowercase(al_str(case (is_list(H) andalso H =/= []) of
    true -> al_car(H);
    false -> H
end)), maps:get("__synth_defs", Stbl, nil))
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

%% Lowercased shared default-function names a marked trait records.
xar_trait_synth_names(Tf) ->
    xar_map_list(
        xar_filter(
            al_cdr(al_cdr(Tf)),
            fun(X) -> case al_truthy(xar_t11_marker_p(X)) of
                    true ->
                        ((al_str(al_car(X)) =:= ":alien-default-fn") andalso al_pairp(al_cdr(al_cdr(X))));
                    false -> nil
                end end
        ),
        fun(X_1) -> string:lowercase(al_str(al_car(al_cdr(al_cdr(X_1))))) end
    ).

%% Canonical Wave-T11 key of a trait declared in `scope`: the scope path and the lowercased trait
%% name (`Ord` at the top level is `"/ord"`, `Ord` inside `ma` is `"/ma/ord"`), so two modules
%% declaring same-name traits never share one table entry, home scope or default-function name.
% local
% -spec xar_t11_decl_key(string(), string()) -> string().
xar_t11_decl_key(Raw, Scope) ->
    (Scope ++ "/" ++ string:lowercase(Raw)).

%% Enclosing scope of a Wave-T11 scope path (`"/ma/mb"` -> `"/ma"`, `"/ma"` and `""` -> `""`).
% local
% -spec xar_t11_scope_up(string()) -> string().
xar_t11_scope_up(Scope) ->
    Sl = xar_last_slash_loop(Scope, 0, al_len(Scope), -1),
    case (Sl > 0) of
        true -> al_sub(Scope, 0, Sl);
        false -> ""
    end.

%% Nearest key of `keys` naming `low` as seen from `scope`: that scope first, then each enclosing
%% scope out to the top level, `nil` when no enclosing scope declares it.
% local
% -spec xar_t11_key_up(string(), string(), any()) -> any().
xar_t11_key_up(Low, Scope, Keys) ->
    K = (Scope ++ "/" ++ Low),
    case maps:is_key(K, Keys) of
        true -> K;
        false -> case (Scope =:= "") of
            true -> nil;
            false -> xar_t11_key_up(Low, xar_t11_scope_up(Scope), Keys)
        end
    end.

%% The one key of `ks` whose base segment is `base`, or `nil` when none or several match: the
%% last-resort fallback that keeps an aliased or re-exported trait spelling resolving while a
%% genuinely ambiguous same-name pair stays scope-resolved.
% local
% -spec xar_t11_key_by_base(any(), string(), any()) -> any().
xar_t11_key_by_base(Ks, Base, Hit) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Hit;
        false -> case (not (xar_key_base(al_car(Ks)) =:= Base)) of
            true -> xar_t11_key_by_base(al_cdr(Ks), Base, Hit);
            false -> case (Hit =:= nil orelse Hit =:= []) of
                true -> xar_t11_key_by_base(al_cdr(Ks), Base, al_car(Ks));
                false -> nil
            end
        end
    end.

%% Canonical key the trait reference `traw` names from `scope`: a module-qualified spelling as an
%% absolute path first, then the nearest enclosing scope, then the sole trait of that base name.
% local
% -spec xar_t11_resolve_key(string(), string(), any()) -> any().
xar_t11_resolve_key(Traw, Scope, Keys) ->
    Low = string:lowercase(Traw),
    Abs = case (bytes_find_byte(Low, 0, 47) >= 0) of
        true -> ("/" ++ Low);
        false -> ""
    end,
    Hit = case ((al_len(Abs) > 0) andalso maps:is_key(Abs, Keys)) of
        true -> Abs;
        false -> xar_t11_key_up(Low, Scope, Keys)
    end,
    case (Hit =:= nil orelse Hit =:= []) of
        true -> xar_t11_key_by_base(maps:keys(Keys), xar_key_base(Low), nil);
        false -> Hit
    end.

%% True when a shared default-function name is already claimed: by user source anywhere, or by
%% another defaulting trait whose shared functions are homed in the same scope.
% local
% -spec xar_t11_name_claimed_p(string(), string(), any(), any()) -> boolean().
xar_t11_name_claimed_p(Nm, Home, Taken, Claims) ->
    Norm = xar_name_norm(Nm),
    (maps:is_key(Norm, Taken) orelse maps:is_key((Home ++ "|" ++ Norm), Claims)).

%% Suffix search of `xar-t11-fresh-in-home`.
% local
% -spec xar_t11_fresh_in_home_loop(string(), integer(), string(), any(), any()) -> string().
xar_t11_fresh_in_home_loop(Base, K, Home, Taken, Claims) ->
    Cand = (Base ++ al_str(K)),
    case al_truthy(xar_t11_name_claimed_p(Cand, Home, Taken, Claims)) of
        true -> xar_t11_fresh_in_home_loop(Base, al_wrap((K + 1)), Home, Taken, Claims);
        false -> Cand
    end.

%% `base`, or the first numbered variant of it that no user definition and no trait homed in `home`
%% has claimed.
% local
% -spec xar_t11_fresh_in_home(string(), string(), any(), any()) -> string().
xar_t11_fresh_in_home(Base, Home, Taken, Claims) ->
    case al_truthy(xar_t11_name_claimed_p(Base, Home, Taken, Claims)) of
        true -> xar_t11_fresh_in_home_loop(Base, 2, Home, Taken, Claims);
        false -> Base
    end.

%% Fresh shared-function names for a trait's defaults, threading the per-home claim set so two
%% same-name traits whose functions land in one scope never claim the same name.
% local
% -spec xar_t11_fresh_names(string(), string(), any(), any(), any(), any()) -> any().
xar_t11_fresh_names(Base, Home, Ms, Taken, Claims, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> {values, lists:reverse(Acc), Claims};
        false ->
            Nm = xar_t11_fresh_in_home((Base ++ "-default-" ++ al_car(Ms)), Home, Taken, Claims),
            xar_t11_fresh_names(
                Base,
                Home,
                al_cdr(Ms),
                Taken,
                al_put(Claims, (Home ++ "|" ++ xar_name_norm(Nm)), true),
                al_cons(al_sym(Nm), Acc)
            )
    end.

%% Give each default of a trait a collision-free shared function name, recorded as
%% `(:alien-default-fn m name)` markers appended to the trait form; returns the marked trait and the
%% per-home claim set extended with the names it minted.
% local
% -spec xar_t11_name_defaults(any(), any(), any(), string(), string(), any()) -> any().
xar_t11_name_defaults(F, Taken, Claims, Scope, Tkey, Homes) ->
    {values, Traw, _Tv} = xar_trait_hdr(F),
    Ms = xar_trait_default_lows(F),
    Home = al_map_get_or(Homes, Tkey, Scope),
    {values, Names, Claims2} = xar_t11_fresh_names(string:lowercase(Traw), Home, Ms, Taken, Claims, nil),
    {values, xar_append_fast(
    F,
    xar_append_fast(
        xar_map_list(
            xar_zip_pairs(Ms, Names, nil),
            fun(P) -> [al_sym(":alien-default-fn"), al_sym(al_car(P)), al_cdr(P)] end
        ),
        al_cons([al_sym(":alien-default-home"), Home], xar_map_list(
            xar_zip_pairs(Ms, Names, nil),
            fun(P_1) -> [al_sym(":alien-default-ref"), al_sym(al_car(P_1)), xar_t11_scoped_ref(al_cdr(P_1), Home, Scope)] end
        ))
    )
), Claims2}.

%% Pair two lists element-wise into `(a . b)` conses.
% local
xar_zip_pairs(Xs, Ys, Acc) ->
    case ((not (is_list(Xs) andalso Xs =/= [])) orelse (not (is_list(Ys) andalso Ys =/= []))) of
        true -> lists:reverse(Acc);
        false -> xar_zip_pairs(al_cdr(Xs), al_cdr(Ys), al_cons(al_cons(al_car(Xs), al_car(Ys)), Acc))
    end.

%% Home scope a marked trait recorded for its shared default functions.
% local
% -spec xar_trait_default_home(any()) -> string().
xar_trait_default_home(Tf) ->
    Hit = al_car(xar_filter(
    al_cdr(al_cdr(Tf)),
    fun(X) -> case al_truthy(xar_t11_marker_p(X)) of
            true ->
                (al_str(al_car(X)) =:= ":alien-default-home");
            false -> nil
        end end
)),
    case ((is_list(Hit) andalso Hit =/= []) andalso al_pairp(al_cdr(Hit))) of
        true -> al_car(al_cdr(Hit));
        false -> ""
    end.

%% Rewrite every defaulting trait (top level and inside inline modules) with its default-name
%% markers, and collect the rewritten traits into a `canonical-key -> trait-form` table; the claimed
%% name set is threaded so names minted in one scope stay distinct from those minted in another.
% local
% -spec xar_t11_mark_traits(any(), any(), string(), any(), any(), any(), any()) -> any().
xar_t11_mark_traits(Forms, Taken, Scope, Homes, Tbl, Claims, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> {values, lists:reverse(Acc), Tbl, Claims};
        false ->
            F = al_car(Forms),
            case (al_truthy(xar_trait_form_p(F)) andalso (not al_null(xar_trait_defaults(F)))) of
                true -> {values, Traw, _Tv} = xar_trait_hdr(F),
                Tkey = xar_t11_decl_key(Traw, Scope),
                {values, Nf, Claims2} = xar_t11_name_defaults(F, Taken, Claims, Scope, Tkey, Homes),
                xar_t11_mark_traits(
                    al_cdr(Forms),
                    Taken,
                    Scope,
                    Homes,
                    al_put(Tbl, Tkey, Nf),
                    Claims2,
                    al_cons(Nf, Acc)
                );
                false -> case ((is_list(F) andalso F =/= []) andalso
                    is_atom(al_car(F)) andalso
                    (al_str(al_car(F)) =:= "module") andalso
                    al_pairp(al_cdr(F))) of
                    true -> {values, Body, Tbl2, Claims2_1} = xar_t11_mark_traits(
                        al_cdr(al_cdr(F)),
                        Taken,
                        (Scope ++ "/" ++ string:lowercase(al_str(al_car(al_cdr(F))))),
                        Homes,
                        Tbl,
                        Claims,
                        nil
                    ),
                    xar_t11_mark_traits(
                        al_cdr(Forms),
                        Taken,
                        Scope,
                        Homes,
                        Tbl2,
                        Claims2_1,
                        al_cons([al_car(F) | al_cons(al_car(al_cdr(F)), Body)], Acc)
                    );
                    false -> xar_t11_mark_traits(al_cdr(Forms), Taken, Scope, Homes, Tbl, Claims, al_cons(F, Acc))
                end
            end
    end.

%% Set of the canonical keys of every defaulting trait (top level and in modules).
% local
% -spec xar_t11_dflt_keys(any(), string(), any()) -> any().
xar_t11_dflt_keys(Forms, Scope, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false -> case (al_truthy(xar_trait_form_p(al_car(Forms))) andalso
            (not al_null(xar_trait_defaults(al_car(Forms))))) of
            true -> xar_t11_dflt_keys(
                al_cdr(Forms),
                Scope,
                begin
                    {values, Traw, _Tv} = xar_trait_hdr(al_car(Forms)),
                    al_put(Acc, xar_t11_decl_key(Traw, Scope), true)
                end
            );
            false -> case (al_pairp(al_car(Forms)) andalso
                is_atom(al_car(al_car(Forms))) andalso
                (al_str(al_car(al_car(Forms))) =:= "module") andalso
                al_pairp(al_cdr(al_car(Forms)))) of
                true -> xar_t11_dflt_keys(
                    al_cdr(Forms),
                    Scope,
                    xar_t11_dflt_keys(
                        al_cdr(al_cdr(al_car(Forms))),
                        (Scope ++ "/" ++ string:lowercase(al_str(al_car(al_cdr(al_car(Forms)))))),
                        Acc
                    )
                );
                false -> xar_t11_dflt_keys(al_cdr(Forms), Scope, Acc)
            end
        end
    end.

%% Complete one impl with stubs for the defaults it omits plus the marker naming them.
% local
% -spec xar_t11_fill_impl(any(), any(), string()) -> any().
xar_t11_fill_impl(F, Tbl, Scope) ->
    {values, Traw, Ty} = xar_impl_hdr(F),
    Tkey = xar_t11_resolve_key(Traw, Scope, Tbl),
    Tf = case (Tkey =:= nil orelse Tkey =:= []) of
        true -> nil;
        false -> maps:get(Tkey, Tbl, nil)
    end,
    case (Tf =:= nil orelse Tf =:= []) of
        true -> F;
        false ->
            Have = xar_map_list(xar_impl_members(F), fun(D) -> string:lowercase(xar_impl_member_name(D)) end),
            Miss = xar_filter(
                xar_trait_defaults(Tf),
                fun(D_1) -> (not al_truthy(xar_str_in_list_p(string:lowercase(al_str(al_car(al_cdr(D_1)))), Have))) end
            ),
            case (Miss =:= nil orelse Miss =:= []) of
                true -> F;
                false ->
                    xar_append_fast(
                        F,
                        [al_cons(al_sym(":alien-default-stubs"), xar_map_list(Miss, fun(D_2) -> string:lowercase(al_str(al_car(al_cdr(D_2)))) end)) | al_cons(al_cons(al_sym(":alien-default-mono"), xar_map_list(
                            xar_filter(Miss, fun(D_3) -> xar_default_mono_p(Tf, D_3) end),
                            fun(D_4) -> string:lowercase(al_str(al_car(al_cdr(D_4)))) end
                        )), xar_map_list(Miss, fun(D_5) -> xar_trait_default_stub(Tf, D_5, Ty, Scope) end))]
                    )
            end
    end.

%% Shared default functions of the defaulting traits homed in one scope (a return-only type variable
%% default has no callable shared generic in C++20 or Go, whose impls carry its body instead).
% local
% -spec xar_t11_scope_default_fns(any(), any(), string(), any()) -> any().
xar_t11_scope_default_fns(Tlows, Tbl, Lang, Acc) ->
    case (Tlows =:= nil orelse Tlows =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Tf = maps:get(al_car(Tlows), Tbl, nil),
            xar_t11_scope_default_fns(
                al_cdr(Tlows),
                Tbl,
                Lang,
                xar_rev_append(
                    xar_map_list(
                        xar_filter(
                            xar_trait_defaults(Tf),
                            fun(D) -> (not (al_truthy(xar_str_eq2(Lang, "cpp", "go")) andalso al_truthy(xar_default_mono_p(Tf, D)))) end
                        ),
                        fun(D_1) -> xar_trait_default_fn_def(Tf, D_1, Lang) end
                    ),
                    Acc
                )
            )
    end.

%% Scope (`""` for the top level, else the module path) where each defaulting trait's shared functions
%% live: beside its last impl, where its forwarders are emitted, else beside the trait itself.
% local
% -spec xar_t11_home_scopes(any(), string(), any(), any()) -> any().
xar_t11_home_scopes(Forms, Scope, Tbl, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            xar_t11_home_scopes(
                al_cdr(Forms),
                Scope,
                Tbl,
                case (al_truthy(xar_trait_form_p(F)) andalso (not al_null(xar_trait_defaults(F)))) of
                    true -> {values, Traw, _Tv} = xar_trait_hdr(F),
                    K = xar_t11_decl_key(Traw, Scope),
                    case maps:is_key(("i:" ++ K), Acc) of
                        true -> Acc;
                        false -> al_put(Acc, K, Scope)
                    end;
                    false -> case al_truthy(xar_impl_form_p(F)) of
                        true -> {values, Traw_1, _Ty} = xar_impl_hdr(F),
                        K_1 = xar_t11_resolve_key(Traw_1, Scope, Tbl),
                        case (K_1 =:= nil orelse K_1 =:= []) of
                            true -> Acc;
                            false -> al_put(al_put(Acc, K_1, Scope), ("i:" ++ K_1), true)
                        end;
                        false -> case ((is_list(F) andalso F =/= []) andalso
                            is_atom(al_car(F)) andalso
                            (al_str(al_car(F)) =:= "module") andalso
                            al_pairp(al_cdr(F))) of
                            true -> xar_t11_home_scopes(
                                al_cdr(al_cdr(F)),
                                (Scope ++ "/" ++ string:lowercase(al_str(al_car(al_cdr(F))))),
                                Tbl,
                                Acc
                            );
                            false -> Acc
                        end
                    end
                end
            )
    end.

%% Traits whose shared default functions are homed in `scope`.
% local
% -spec xar_t11_scope_traits(any(), string(), any()) -> any().
xar_t11_scope_traits(Homes, Scope, Tbl) ->
    xar_filter(maps:keys(Tbl), fun(K) -> (al_map_get_or(Homes, K, "") =:= Scope) end).

%% Fill impls and append each scope's shared default functions at the end of that scope (the top
%% level or an inline module body), keeping positional docblock indices aligned. Rust renders
%% defaults inside the trait and gets stubs only.
% local
% -spec xar_t11_fill_scope(any(), any(), string(), string(), any()) -> any().
xar_t11_fill_scope(Forms, Tbl, Lang, Scope, Homes) ->
    Filled = xar_map_list(
        Forms,
        fun(F) -> case al_truthy(xar_impl_form_p(F)) of
                true -> xar_t11_fill_impl(F, Tbl, Scope);
                false -> case ((is_list(F) andalso F =/= []) andalso
                    is_atom(al_car(F)) andalso
                    (al_str(al_car(F)) =:= "module") andalso
                    al_pairp(al_cdr(F))) of
                    true -> [al_car(F) | al_cons(al_car(al_cdr(F)), xar_t11_fill_scope(
            al_cdr(al_cdr(F)),
            Tbl,
            Lang,
            (Scope ++ "/" ++ string:lowercase(al_str(al_car(al_cdr(F))))),
            Homes
        ))];
                    false -> F
                end
            end end
    ),
    case (Lang =:= "rust") of
        true -> Filled;
        false ->
            xar_append_fast(
                Filled,
                xar_t11_scope_default_fns(xar_t11_scope_traits(Homes, Scope, Tbl), Tbl, Lang, nil)
            )
    end.

%% Wave-T11 pre-pass: name each default's shared function collision-free, stub omitted default
%% methods into every impl (descending into inline modules) and home the shared functions.
% -spec xar_t11_desugar(any(), string()) -> any().
xar_t11_desugar(Forms, Lang) ->
    Taken = xar_user_norms(Forms),
    Homes = xar_t11_home_scopes(Forms, "", xar_t11_dflt_keys(Forms, "", #{}), #{}),
    {values, Marked, Tbl, _Claims} = xar_t11_mark_traits(Forms, Taken, "", Homes, #{}, #{}, nil),
    case (al_len(maps:keys(Tbl)) =:= 0) of
        true -> Forms;
        false -> xar_t11_fill_scope(Marked, Tbl, Lang, "", Homes)
    end.

%% Numeric kind of a type annotation: `int` for the exact integer, `num` for any number (`number` is
%% its alias), else `nil`.
xar_num_kind_of_type(Ty) ->
    case is_atom(Ty) of
        true ->
            S = string:lowercase(al_str(Ty)),
            case (S =:= "int") of
                true -> int;
                false -> case al_truthy(xar_str_eq2(S, "num", "number")) of
                    true -> num;
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Walk every form for an `int`, `num` or `number` symbol outside call-head and quoted positions,
%% returning `(values uses-int uses-num)` straight from the AST (comments and strings never count).
xar_num_type_uses(Forms) ->
    xar_num_uses_loop(Forms, nil, nil).

%% Worklist walk of `xar-num-type-uses`.
% local
xar_num_uses_loop(Todo, Ui, Un) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true -> {values, Ui, Un};
        false -> case (not (is_list(Todo) andalso Todo =/= [])) of
            true -> {values, Ui, Un};
            false -> X = al_car(Todo),
            case is_atom(X) of
                true -> K = xar_num_kind_of_type(X),
                xar_num_uses_loop(
                    al_cdr(Todo),
                    case Ui of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (K =:= int) end,
                    case Un of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (K =:= num) end
                );
                false -> case ((is_list(X) andalso X =/= []) andalso
                    is_atom(al_car(X)) andalso
                    al_truthy(xar_str_eq2(al_str(al_car(X)), "quote", "quasiquote"))) of
                    true -> xar_num_uses_loop(al_cdr(Todo), Ui, Un);
                    false -> case ((is_list(X) andalso X =/= []) andalso is_atom(al_car(X))) of
                        true -> xar_num_uses_loop(xar_append_fast(xar_strip_nonlist0(al_cdr(X)), al_cdr(Todo)), Ui, Un);
                        false -> case (is_list(X) andalso X =/= []) of
                            true -> xar_num_uses_loop(xar_append_fast(xar_strip_nonlist0(X), al_cdr(Todo)), Ui, Un);
                            false -> xar_num_uses_loop(al_cdr(Todo), Ui, Un)
                        end
                    end
                end
            end
        end
    end.

%% Proper-list prefix of a possibly dotted list.
% local
xar_strip_nonlist0(Xs) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> al_cons(al_car(Xs), xar_strip_nonlist0(al_cdr(Xs)));
        false -> nil
    end.

%% Header name of a definition form, lowercased, or `""`.
% local
% -spec xar_np_def_name(any()) -> string().
xar_np_def_name(F) ->
    H = al_car(al_cdr(F)),
    case is_atom(H) of
        true -> string:lowercase(al_str(H));
        false -> case ((is_list(H) andalso H =/= []) andalso is_atom(al_car(H))) of
            true -> string:lowercase(al_str(al_car(H)));
            false -> ""
        end
    end.

%% True for a `def`/`def-`/`defun`/`defun-local` form with a parameter list.
% local
% -spec xar_np_def_p(any()) -> boolean().
xar_np_def_p(F) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case is_atom(al_car(F)) of
                true ->
                    case (al_truthy(xar_str_eq2(al_str(al_car(F)), "def", "def-")) orelse
                        al_truthy(xar_str_eq2(al_str(al_car(F)), "defun", "defun-local"))) of
                        true ->
                            (al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Return kind and per-parameter kinds of a definition, the call-site facts the pass needs.
% local
xar_np_sig(F) ->
    Params = al_car(al_cdr(al_cdr(F))),
    Rest = al_cdr(al_cdr(al_cdr(F))),
    Rk = case ((is_list(Rest) andalso Rest =/= []) andalso
        is_atom(al_car(Rest)) andalso
        al_truthy(xar_str_eq2(al_str(al_car(Rest)), "->", "|->|")) andalso
        al_pairp(al_cdr(Rest))) of
        true -> xar_num_kind_of_type(al_car(al_cdr(Rest)));
        false -> nil
    end,
    al_vec([Rk, xar_np_param_kinds(Params, nil)]).

%% Kinds of a parameter list (stopping at `&rest`, whose collected list is never numeric).
% local
xar_np_param_kinds(Params, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> lists:reverse(Acc);
        false -> case (is_atom(al_car(Params)) andalso (string:lowercase(al_str(al_car(Params))) =:= "&rest")) of
            true -> lists:reverse(Acc);
            false -> case (al_pairp(al_car(Params)) andalso al_pairp(al_cdr(al_car(Params)))) of
                true -> xar_np_param_kinds(
                    al_cdr(Params),
                    al_cons(xar_num_kind_of_type(al_car(al_cdr(al_car(Params)))), Acc)
                );
                false -> xar_np_param_kinds(al_cdr(Params), al_cons(nil, Acc))
            end
        end
    end.

%% Collect `fn-low -> #(ret-kind param-kinds)` for every definition (top level and in modules).
% local
xar_np_ftbl(Forms, Tbl) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Tbl;
        false -> case al_truthy(xar_np_def_p(al_car(Forms))) of
            true -> xar_np_ftbl(al_cdr(Forms), al_put(Tbl, xar_np_def_name(al_car(Forms)), xar_np_sig(al_car(Forms))));
            false -> case (al_pairp(al_car(Forms)) andalso
                is_atom(al_car(al_car(Forms))) andalso
                (al_str(al_car(al_car(Forms))) =:= "module")) of
                true -> xar_np_ftbl(al_cdr(Forms), xar_np_ftbl(al_cdr(al_cdr(al_car(Forms))), Tbl));
                false -> xar_np_ftbl(al_cdr(Forms), Tbl)
            end
        end
    end.

%% Bind typed parameters to their numeric kinds and shadow untyped ones.
% local
xar_np_bind_params(Params, Env) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> Env;
        false -> case is_atom(al_car(Params)) of
            true -> xar_np_bind_params(al_cdr(Params), maps:remove(string:lowercase(al_str(al_car(Params))), Env));
            false -> case (al_pairp(al_car(Params)) andalso
                is_atom(al_car(al_car(Params))) andalso
                al_pairp(al_cdr(al_car(Params)))) of
                true -> K = xar_num_kind_of_type(al_car(al_cdr(al_car(Params)))),
                Nm = string:lowercase(al_str(al_car(al_car(Params)))),
                xar_np_bind_params(
                    al_cdr(Params),
                    case (K =:= nil orelse K =:= []) of
                        true -> maps:remove(Nm, Env);
                        false -> al_put(Env, Nm, K)
                    end
                );
                false -> xar_np_bind_params(al_cdr(Params), Env)
            end
        end
    end.

%% Helper symbol for one checked operation (`al-int-add`, `al-num-mul`, ...).
% local
% -spec xar_np_op_sym(string(), string()) -> any().
xar_np_op_sym(Kind, Op) ->
    al_sym(("al-" ++ Kind ++ "-" ++ xar_np_op_name(Op))).

%% Name of an arithmetic operator inside a helper symbol.
% local
% -spec xar_np_op_name(string()) -> string().
xar_np_op_name(Op) ->
    case (Op =:= "+") of
        true -> "add";
        false -> case (Op =:= "-") of
            true -> "sub";
            false -> "mul"
        end
    end.

%% Fold operands left-associatively into nested binary helper calls.
% local
xar_np_fold(Hs, Args) ->
    case al_null(al_cdr(Args)) of
        true -> al_car(Args);
        false -> xar_np_fold(Hs, al_cons([Hs, al_car(Args), al_car(al_cdr(Args))], al_cdr(al_cdr(Args))))
    end.

%% Wrap a Rust value bound for a `num` slot in `al-num-from` unless it is already a `num`.
% local
% -spec xar_np_num_arg(any(), any(), string()) -> any().
xar_np_num_arg(E, K, Lang) ->
    case ((Lang =:= "rust") andalso (not (K =:= num))) of
        true -> [al_sym("al-num-from"), E];
        false -> E
    end.

%% Rewrite a list of expressions, returning `(values exprs kinds)`.
% local
% -spec xar_np_list(any(), any(), any(), string(), any(), any()) -> any().
xar_np_list(Xs, Env, Ftbl, Lang, AccE, AccK) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> {values, lists:reverse(AccE), lists:reverse(AccK)};
        false ->
            {values, E, K} = xar_np_expr(al_car(Xs), Env, Ftbl, Lang),
            xar_np_list(al_cdr(Xs), Env, Ftbl, Lang, al_cons(E, AccE), al_cons(K, AccK))
    end.

%% Rewrite call arguments for a callee whose parameters have numeric kinds (Rust `num` slots).
% local
% -spec xar_np_call_args(any(), any(), any(), string(), any()) -> any().
xar_np_call_args(Es, Ks, Pks, Lang, Acc) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> lists:reverse(Acc);
        false -> xar_np_call_args(
            al_cdr(Es),
            al_cdr(Ks),
            case (is_list(Pks) andalso Pks =/= []) of
                true -> al_cdr(Pks);
                false -> nil
            end,
            Lang,
            al_cons(case ((is_list(Pks) andalso Pks =/= []) andalso (al_car(Pks) =:= num)) of
                true -> xar_np_num_arg(al_car(Es), al_car(Ks), Lang);
                false -> al_car(Es)
            end, Acc)
        )
    end.

%% Rewrite `let`/`let*`/`par-let` bindings, threading numeric kinds into the body environment.
% local
% -spec xar_np_bindings(any(), any(), any(), any(), string(), boolean(), any()) -> any().
xar_np_bindings(Bs, Env0, Env, Ftbl, Lang, Seq, Acc) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> {values, lists:reverse(Acc), Env};
        false ->
            B = al_car(Bs),
            case (not ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B)))) of
                true -> xar_np_bindings(al_cdr(Bs), Env0, Env, Ftbl, Lang, Seq, al_cons(B, Acc));
                false ->
                    Lhs = al_car(B),
                    Typed = ((is_list(Lhs) andalso Lhs =/= []) andalso is_atom(al_car(Lhs)) andalso al_pairp(al_cdr(Lhs))),
                    Nm = case al_truthy(Typed) of
                        true -> string:lowercase(al_str(al_car(Lhs)));
                        false -> case is_atom(Lhs) of
                            true -> string:lowercase(al_str(Lhs));
                            false -> ""
                        end
                    end,
                    Dk = case al_truthy(Typed) of
                        true -> xar_num_kind_of_type(al_car(al_cdr(Lhs)));
                        false -> nil
                    end,
                    {values, Ie, Ik} = xar_np_expr(
                        al_car(al_cdr(B)),
                        case al_truthy(Seq) of
                            true -> Env;
                            false -> Env0
                        end,
                        Ftbl,
                        Lang
                    ),
                    K = case al_truthy(Typed) of
                        true -> Dk;
                        false -> Ik
                    end,
                    Ie2 = case (Dk =:= num) of
                        true -> xar_np_num_arg(Ie, Ik, Lang);
                        false -> Ie
                    end,
                    Env2 = case (Nm =:= "") of
                        true -> Env;
                        false -> case (K =:= nil orelse K =:= []) of
                            true -> maps:remove(Nm, Env);
                            false -> al_put(Env, Nm, K)
                        end
                    end,
                    xar_np_bindings(
                        al_cdr(Bs),
                        Env0,
                        Env2,
                        Ftbl,
                        Lang,
                        Seq,
                        al_cons([Lhs | al_cons(Ie2, al_cdr(al_cdr(B)))], Acc)
                    )
            end
    end.

%% Rewrite one expression, returning `(values expr kind)`: arithmetic touching a `num` operand calls
%% the checked `al-num-*` helpers in every non-JS target, arithmetic touching an `int` operand calls the
%% checked `al-int-*` helpers in the fixed-width targets (Rust, Go, C++20), and Rust `num` slots get
%% explicit conversions. JavaScript and TypeScript need none: BigInt and Number already behave so.
% -spec xar_np_expr(any(), any(), any(), string()) -> any().
xar_np_expr(E, Env, Ftbl, Lang) ->
    case (is_atom(E) andalso (not (E =:= nil orelse E =:= [])) andalso (not (E =:= true))) of
        true -> {values, E, al_map_get_or(Env, string:lowercase(al_str(E)), nil)};
        false -> case (not (is_list(E) andalso E =/= [])) of
            true -> {values, E, nil};
            false -> case (not is_atom(al_car(E))) of
                true -> {values, Es, _Ks} = xar_np_list(E, Env, Ftbl, Lang, nil, nil),
                {values, Es, nil};
                false -> Hn = string:lowercase(al_str(al_car(E))),
                case al_truthy(xar_str_eq2(Hn, "quote", "quasiquote")) of
                    true -> {values, E, nil};
                    false -> case (((Hn =:= "+") orelse (Hn =:= "-") orelse (Hn =:= "*")) andalso
                        al_pairp(al_cdr(E)) andalso
                        al_truthy(xar_proper_list_p(E))) of
                        true -> {values, Es_1, Ks} = xar_np_list(al_cdr(E), Env, Ftbl, Lang, nil, nil),
                        HasNum = xar_str_in_list_p(
                            "num",
                            xar_map_list(
                                Ks,
                                fun(K) -> case (K =:= nil orelse K =:= []) of
                                        true -> "";
                                        false -> al_str(K)
                                    end end
                            )
                        ),
                        HasInt = xar_str_in_list_p(
                            "int",
                            xar_map_list(
                                Ks,
                                fun(K_1) -> case (K_1 =:= nil orelse K_1 =:= []) of
                                        true -> "";
                                        false -> al_str(K_1)
                                    end end
                            )
                        ),
                        Fixed = xar_str_eq2(Lang, "rust", "go"),
                        IntOk = case Fixed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (Lang =:= "cpp") end,
                        Args = case ((Hn =:= "-") andalso al_null(al_cdr(Es_1))) of
                            true -> al_cons(0, Es_1);
                            false -> Es_1
                        end,
                        case al_truthy(HasNum) of
                            true -> {values, xar_np_fold(xar_np_op_sym("num", Hn), Args), num};
                            false -> case (al_truthy(HasInt) andalso al_truthy(IntOk)) of
                                true -> {values, xar_np_fold(xar_np_op_sym("int", Hn), Args), int};
                                false -> case al_truthy(HasInt) of
                                    true -> {values, al_cons(al_car(E), Es_1), int};
                                    false -> {values, al_cons(al_car(E), Es_1), nil}
                                end
                            end
                        end;
                        false -> case ((Lang =:= "go") andalso
                            (al_truthy(xar_str_eq2(Hn, "<", ">")) orelse al_truthy(xar_str_eq2(Hn, "<=", ">="))) andalso
                            al_pairp(al_cdr(E)) andalso
                            al_pairp(al_cdr(al_cdr(E))) andalso
                            al_null(al_cdr(al_cdr(al_cdr(E))))) of
                            true -> {values, Es_2, Ks_1} = xar_np_list(al_cdr(E), Env, Ftbl, Lang, nil, nil),
                            case ((al_car(Ks_1) =:= num) orelse (al_car(al_cdr(Ks_1)) =:= num)) of
                                true ->
                                    {values, al_cons(al_sym(("al-num-" ++ case (Hn =:= "<") of
    true -> "lt";
    false -> case (Hn =:= ">") of
        true -> "gt";
        false -> case (Hn =:= "<=") of
            true -> "le";
            false -> "ge"
        end
    end
end)), Es_2), nil};
                                false -> {values, al_cons(al_car(E), Es_2), nil}
                            end;
                            false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                al_pairp(al_cdr(E)) andalso
                                al_truthy(xar_proper_list_p(al_car(al_cdr(E))))) of
                                true -> {values, Bs, Env2} = xar_np_bindings(al_car(al_cdr(E)), Env, Env, Ftbl, Lang, (Hn =:= "let*"), nil),
                                {values, Body, Ks_2} = xar_np_list(al_cdr(al_cdr(E)), Env2, Ftbl, Lang, nil, nil),
                                {values, [al_car(E) | al_cons(Bs, Body)], case (Ks_2 =:= nil orelse Ks_2 =:= []) of
    true -> nil;
    false -> xar_list_last(Ks_2)
end};
                                false -> case ((Hn =:= "lambda") andalso al_pairp(al_cdr(E))) of
                                    true -> {values, Body_1, _Ks_1} = xar_np_list(al_cdr(al_cdr(E)), xar_np_bind_params(al_car(al_cdr(E)), Env), Ftbl, Lang, nil, nil),
                                    {values, [al_car(E) | al_cons(al_car(al_cdr(E)), Body_1)], nil};
                                    false -> case al_truthy(xar_np_def_p(E)) of
                                        true -> {values, xar_np_def(E, Env, Ftbl, Lang), nil};
                                        false -> case ((Hn =:= "if") andalso al_pairp(al_cdr(E))) of
                                            true -> {values, Es_3, Ks_3} = xar_np_list(al_cdr(E), Env, Ftbl, Lang, nil, nil),
                                            {values, al_cons(al_car(E), Es_3), case al_pairp(al_cdr(Ks_3)) of
    true ->
        case al_car(al_cdr(Ks_3)) of
            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
            _ ->
                case al_pairp(al_cdr(al_cdr(Ks_3))) of
                    true -> al_car(al_cdr(al_cdr(Ks_3)));
                    false -> nil
                end
        end;
    false -> nil
end};
                                            false -> case (Hn =:= "progn") of
                                                true -> {values, Es_4, Ks_4} = xar_np_list(al_cdr(E), Env, Ftbl, Lang, nil, nil),
                                                {values, al_cons(al_car(E), Es_4), case (Ks_4 =:= nil orelse Ks_4 =:= []) of
    true -> nil;
    false -> xar_list_last(Ks_4)
end};
                                                false -> case maps:is_key(Hn, Ftbl) of
                                                    true -> {values, Es_5, Ks_5} = xar_np_list(al_cdr(E), Env, Ftbl, Lang, nil, nil),
                                                    Sig = maps:get(Hn, Ftbl, nil),
                                                    {values, al_cons(al_car(E), xar_np_call_args(Es_5, Ks_5, al_at(Sig, 1), Lang, nil)), al_at(Sig, 0)};
                                                    false -> case al_truthy(xar_proper_list_p(E)) of
                                                        true -> {values, Es_6, _Ks_2} = xar_np_list(al_cdr(E), Env, Ftbl, Lang, nil, nil),
                                                        {values, al_cons(al_car(E), Es_6), nil};
                                                        false -> {values, E, nil}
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

%% Rewrite one definition's body under its typed parameters, converting a Rust `num` function's
%% non-`num` tail value with `al-num-from`.
% -spec xar_np_def(any(), any(), any(), string()) -> any().
xar_np_def(F, Env, Ftbl, Lang) ->
    Params = al_car(al_cdr(al_cdr(F))),
    Rest = al_cdr(al_cdr(al_cdr(F))),
    HasRet = case (is_list(Rest) andalso Rest =/= []) of
        true ->
            case is_atom(al_car(Rest)) of
                true ->
                    case al_truthy(xar_str_eq2(al_str(al_car(Rest)), "->", "|->|")) of
                        true ->
                            al_pairp(al_cdr(Rest));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Rk = case al_truthy(HasRet) of
        true -> xar_num_kind_of_type(al_car(al_cdr(Rest)));
        false -> nil
    end,
    Pre = case al_truthy(HasRet) of
        true -> [al_car(Rest), al_car(al_cdr(Rest))];
        false -> nil
    end,
    Tail = case al_truthy(HasRet) of
        true -> al_cdr(al_cdr(Rest));
        false -> Rest
    end,
    Env2 = xar_np_bind_params(Params, Env),
    {values, Es, Ks} = xar_np_list(Tail, Env2, Ftbl, Lang, nil, nil),
    Es2 = case ((Rk =:= num) andalso
        (Lang =:= "rust") andalso
        (is_list(Es) andalso Es =/= []) andalso
        (not (xar_list_last(Ks) =:= num))) of
        true -> xar_append_fast(xar_np_butlast(Es, nil), [[al_sym("al-num-from"), xar_list_last(Es)]]);
        false -> Es
    end,
    [al_car(F) | [al_car(al_cdr(F)) | al_cons(Params, xar_append_fast(Pre, Es2))]].

%% All elements of a proper list except its last.
% local
xar_np_butlast(Xs, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> lists:reverse(Acc);
        false -> xar_np_butlast(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Rewrite the definitions of one scope: top-level and module definitions, impl members and trait
%% default bodies.
% local
% -spec xar_np_forms(any(), any(), string()) -> any().
xar_np_forms(Forms, Ftbl, Lang) ->
    xar_map_list(
        Forms,
        fun(F) -> case al_truthy(xar_np_def_p(F)) of
                true -> xar_np_def(F, #{}, Ftbl, Lang);
                false -> case ((is_list(F) andalso F =/= []) andalso
                    is_atom(al_car(F)) andalso
                    al_truthy(xar_str_eq2(al_str(al_car(F)), "impl", "trait")) andalso
                    al_pairp(al_cdr(F))) of
                    true -> [al_car(F) | al_cons(al_car(al_cdr(F)), xar_map_list(
            al_cdr(al_cdr(F)),
            fun(D) -> case al_truthy(xar_np_def_p(D)) of
                    true -> xar_np_def(D, #{}, Ftbl, Lang);
                    false -> D
                end end
        ))];
                    false -> case ((is_list(F) andalso F =/= []) andalso
                        is_atom(al_car(F)) andalso
                        (al_str(al_car(F)) =:= "module") andalso
                        al_pairp(al_cdr(F))) of
                        true -> [al_car(F) | al_cons(al_car(al_cdr(F)), xar_np_forms(al_cdr(al_cdr(F)), Ftbl, Lang))];
                        false -> F
                    end
                end
            end end
    ).

%% Wave-T11 numeric pass: route arithmetic on `int` / `num` values through checked helpers so no
%% target silently wraps or mixes an exact integer with an f64 (only when the program uses them).
% -spec xar_t11_num_pass(any(), string()) -> any().
xar_t11_num_pass(Forms, Lang) ->
    case al_truthy(xar_str_eq2(Lang, "js", "ts")) of
        true -> Forms;
        false ->
            {values, Ui, Un} = xar_num_type_uses(Forms),
            case (not (al_truthy(Ui) orelse al_truthy(Un))) of
                true -> Forms;
                false -> xar_np_forms(Forms, xar_np_ftbl(Forms, #{}), Lang)
            end
    end.

%% Stable reorder moving dispatch entries whose head label (read by `label-of`) is `num`/`number`
%% after all others, so the any-number impl never shadows an `int`, `i64` or `f64` impl.
xar_num_impls_last(Xs, LabelOf) ->
    xar_append_fast(
        xar_filter(Xs, fun(X) -> (not al_truthy(xar_str_eq2(LabelOf(X), "num", "number"))) end),
        xar_filter(Xs, fun(X_1) -> xar_str_eq2(LabelOf(X_1), "num", "number") end)
    ).

%% Prepare a program for one target: desugar default methods, route `int`/`num` arithmetic through
%% checked helpers, and return `(values forms info)`, where `info` maps `norms` (user names), `ui` /
%% `un` (whether `int` / `num` types appear) and `helpers` (checked helpers called) read off the AST.
% -spec xar_t11_prepare(any(), string()) -> any().
xar_t11_prepare(Forms, Lang) ->
    Norms = xar_user_norms(Forms),
    {values, Ui, Un} = xar_num_type_uses(Forms),
    Out = xar_t11_num_pass(xar_t11_desugar(Forms, Lang), Lang),
    {values, Out, al_put(al_put(al_put(al_put(#{}, "norms", Norms), "ui", Ui), "un", Un), "helpers", xar_t11_helper_uses(Out, #{}))}.

%% Set of checked-helper stems (`int_add`, `num_from`, ...) called anywhere in the prepared forms,
%% read from call heads only, so a string or comment naming a helper never emits it.
% local
xar_t11_helper_uses(Todo, Acc) ->
    case (not (is_list(Todo) andalso Todo =/= [])) of
        true -> Acc;
        false -> case (not al_pairp(al_car(Todo))) of
            true -> xar_t11_helper_uses(al_cdr(Todo), Acc);
            false -> X = al_car(Todo),
            Hd = al_car(X),
            Acc2 = case (is_atom(Hd) andalso (not al_null(xar_t11_helper_op(al_str(Hd))))) of
                true -> al_put(Acc, xar_t11_helper_stem(al_str(Hd)), true);
                false -> Acc
            end,
            case (is_atom(Hd) andalso al_truthy(xar_str_eq2(al_str(Hd), "quote", "quasiquote"))) of
                true -> xar_t11_helper_uses(al_cdr(Todo), Acc2);
                false -> xar_t11_helper_uses(xar_append_fast(xar_strip_nonlist0(X), al_cdr(Todo)), Acc2)
            end
        end
    end.

%% Helper stem of a checked helper symbol (`al-int-add` -> `int_add`).
% local
% -spec xar_t11_helper_stem(string()) -> string().
xar_t11_helper_stem(Nm) ->
    Rest = al_sub(Nm, 3, al_len(Nm)),
    D = string_find(Rest, "-", 0),
    (al_sub(Rest, 0, D) ++ "_" ++ al_sub(Rest, al_wrap((D + 1)), al_len(Rest))).

%% Record the user-name set, the AST facts and the collision-free numeric type names of one target.
% -spec xar_t11_stbl(any(), any(), string()) -> any().
xar_t11_stbl(Stbl, Info, Lang) ->
    Norms = maps:get("norms", Info, nil),
    S0 = al_put(al_put(al_put(al_put(case (Stbl =:= nil orelse Stbl =:= []) of
    true -> #{};
    false -> Stbl
end, "__user_norms", Norms), "__t11_uses_int", maps:get("ui", Info, nil)), "__t11_uses_num", maps:get("un", Info, nil)), "__t11_helpers", maps:get("helpers", Info, nil)),
    IntBase = case (Lang =:= "rust") of
        true -> "AlienInt";
        false -> "AlInt"
    end,
    al_put(al_put(S0, "__t11_int_name", xar_fresh_name(IntBase, Norms)), "__t11_num_name", xar_fresh_name("AlienNum", Norms)).

%% Collision-free spelling of a synthesized top-level name in the target (`OrdDefaults`, `Ord_i64`).
% -spec xar_t11_fresh(string(), any()) -> string().
xar_t11_fresh(Base, Stbl) ->
    xar_fresh_name(
        Base,
        case (Stbl =:= nil orelse Stbl =:= []) of
            true -> nil;
            false -> maps:get("__user_norms", Stbl, nil)
        end
    ).

%% Rendered name of the exact-integer type alias in Rust, Go and C++20.
% -spec xar_t11_int_name(any(), string()) -> string().
xar_t11_int_name(Stbl, Lang) ->
    al_map_get_or(case (Stbl =:= nil orelse Stbl =:= []) of
    true -> #{};
    false -> Stbl
end, "__t11_int_name", case (Lang =:= "rust") of
    true -> "AlienInt";
    false -> "AlInt"
end).

%% Rendered name of the Rust any-number type.
% -spec xar_t11_num_name(any()) -> string().
xar_t11_num_name(Stbl) ->
    al_map_get_or(case (Stbl =:= nil orelse Stbl =:= []) of
    true -> #{};
    false -> Stbl
end, "__t11_num_name", "AlienNum").

%% Exact-numeric preamble of one target: the `int`/`num` type aliases the program's types use and the
%% checked helpers the prepared AST calls, each stating the target's limit so no answer is silently wrong.
% -spec xar_t11_num_prelude(string(), any()) -> string().
xar_t11_num_prelude(Lang, Stbl) ->
    Used = al_map_get_or(case (Stbl =:= nil orelse Stbl =:= []) of
    true -> #{};
    false -> Stbl
end, "__t11_helpers", #{}),
    AnyNum = (maps:is_key("num_add", Used) orelse
        maps:is_key("num_sub", Used) orelse
        maps:is_key("num_mul", Used) orelse
        maps:is_key("num_from", Used) orelse
        maps:is_key("num_lt", Used) orelse
        maps:is_key("num_gt", Used) orelse
        maps:is_key("num_le", Used) orelse
        maps:is_key("num_ge", Used)),
    AnyInt = (maps:is_key("int_add", Used) orelse
        maps:is_key("int_sub", Used) orelse
        maps:is_key("int_mul", Used)),
    Ui = case AnyInt of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case AnyNum of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (not (Stbl =:= nil orelse Stbl =:= [])) of
                        true ->
                            maps:get("__t11_uses_int", Stbl, nil);
                        false -> nil
                    end
            end
    end,
    Un = case AnyNum of
        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
        _ ->
            case (not (Stbl =:= nil orelse Stbl =:= [])) of
                true ->
                    maps:get("__t11_uses_num", Stbl, nil);
                false -> nil
            end
    end,
    case (Lang =:= "rust") of
        true -> xar_t11_rust_prelude(Stbl, Ui, Un, AnyInt, AnyNum);
        false -> case (Lang =:= "cpp") of
            true -> xar_t11_cpp_prelude(Stbl, Ui, AnyInt, AnyNum);
            false -> case (Lang =:= "go") of
                true -> xar_t11_go_prelude(Stbl, Ui, AnyInt, AnyNum, Used);
                false -> case (Lang =:= "py") of
                    true -> case al_truthy(AnyNum) of
                        true -> xar_t11_py_num_helpers();
                        false -> ""
                    end;
                    false -> ""
                end
            end
        end
    end.

%% Rust `int`/`num` aliases and checked helpers: `int` is `i128`, `num` an enum of exact integer or f64.
% local
% -spec xar_t11_rust_prelude(any(), any(), any(), any(), any()) -> string().
xar_t11_rust_prelude(Stbl, Ui, Un, AnyInt, AnyNum) ->
    Iname = xar_t11_int_name(Stbl, "rust"),
    Nname = xar_t11_num_name(Stbl),
    (case (al_truthy(Ui) orelse al_truthy(Un)) of
    true -> ("// Alien `int` is an exact integer; this Rust view spells it i128 (" ++ Iname ++ "): int arithmetic is checked and\n" ++ "// panics past the i128 range, and an integer literal outside it is a compile error.\n" ++ "pub type " ++ Iname ++ " = i128;\n");
    false -> ""
end ++ case (al_truthy(AnyInt) orelse al_truthy(AnyNum) orelse al_truthy(Un)) of
    true -> (xar_t11_rust_int_fn("add", "checked_add", Iname) ++ xar_t11_rust_int_fn("sub", "checked_sub", Iname) ++ xar_t11_rust_int_fn("mul", "checked_mul", Iname));
    false -> ""
end ++ case al_truthy(Un) of
    true -> ("// Alien `num` is any number: an exact integer or an f64; mixing the two in arithmetic or a comparison panics,\n" ++ "// as Alien raises a type error.\n" ++ "#[derive(Debug, Clone, Copy, PartialEq)]\n" ++ "pub enum " ++ Nname ++ " {\n    Int(" ++ Iname ++ "),\n    F64(f64),\n}\n" ++ xar_t11_rust_from(Nname, "i32", ("Int(x as " ++ Iname ++ ")")) ++ xar_t11_rust_from(Nname, "i64", ("Int(x as " ++ Iname ++ ")")) ++ xar_t11_rust_from(Nname, "i128", "Int(x)") ++ xar_t11_rust_from(Nname, "f64", "F64(x)") ++ "impl PartialOrd for " ++ Nname ++ " {\n" ++ "    fn partial_cmp(&self, o: &Self) -> Option<std::cmp::Ordering> {\n" ++ "        match (self, o) {\n" ++ "            (" ++ Nname ++ "::Int(a), " ++ Nname ++ "::Int(b)) => a.partial_cmp(b),\n" ++ "            (" ++ Nname ++ "::F64(a), " ++ Nname ++ "::F64(b)) => a.partial_cmp(b),\n" ++ "            _ => panic!(\"Alien num comparison: cannot mix int and f64\"),\n" ++ "        }\n    }\n}\n" ++ "impl std::fmt::Display for " ++ Nname ++ " {\n" ++ "    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {\n" ++ "        match self {\n            " ++ Nname ++ "::Int(v) => write!(f, \"{}\", v),\n            " ++ Nname ++ "::F64(v) => write!(f, \"{:?}\", v),\n        }\n    }\n}\n" ++ "pub fn al_num_from<T: Into<" ++ Nname ++ ">>(x: T) -> " ++ Nname ++ " {\n    x.into()\n}\n" ++ "pub fn al_num_arith(a: " ++ Nname ++ ", b: " ++ Nname ++ ", op: char) -> " ++ Nname ++ " {\n" ++ "    match (a, b) {\n" ++ "        (" ++ Nname ++ "::Int(x), " ++ Nname ++ "::Int(y)) => " ++ Nname ++ "::Int(match op { '+' => al_int_add(x, y), '-' => al_int_sub(x, y), _ => al_int_mul(x, y) }),\n" ++ "        (" ++ Nname ++ "::F64(x), " ++ Nname ++ "::F64(y)) => " ++ Nname ++ "::F64(match op { '+' => x + y, '-' => x - y, _ => x * y }),\n" ++ "        _ => panic!(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\"),\n" ++ "    }\n}\n" ++ xar_t11_rust_num_fn("add", "+", "Add", Nname) ++ xar_t11_rust_num_fn("sub", "-", "Sub", Nname) ++ xar_t11_rust_num_fn("mul", "*", "Mul", Nname));
    false -> ""
end ++ case (al_truthy(Ui) orelse al_truthy(Un)) of
    true -> "\n";
    false -> ""
end).

%% One checked Rust `int` helper.
% local
% -spec xar_t11_rust_int_fn(string(), string(), string()) -> string().
xar_t11_rust_int_fn(Op, Chk, Iname) ->
    ("pub fn al_int_" ++ Op ++ "(a: impl Into<" ++ Iname ++ ">, b: impl Into<" ++ Iname ++ ">) -> " ++ Iname ++ " {\n" ++ "    a.into()." ++ Chk ++ "(b.into()).expect(\"Alien int overflow: exceeds the Rust view's i128 range\")\n}\n").

%% One `From` conversion into the Rust `num` enum.
% local
% -spec xar_t11_rust_from(string(), string(), string()) -> string().
xar_t11_rust_from(Nname, Src, A) ->
    ("impl From<" ++ Src ++ "> for " ++ Nname ++ " {\n    fn from(x: " ++ Src ++ ") -> Self {\n        " ++ Nname ++ "::" ++ A ++ "\n    }\n}\n").

%% One Rust `num` helper plus its operator impl.
% local
% -spec xar_t11_rust_num_fn(string(), string(), string(), string()) -> string().
xar_t11_rust_num_fn(Op, SymOp, Tr, Nname) ->
    ("pub fn al_num_" ++ Op ++ "(a: impl Into<" ++ Nname ++ ">, b: impl Into<" ++ Nname ++ ">) -> " ++ Nname ++ " {\n" ++ "    al_num_arith(a.into(), b.into(), '" ++ SymOp ++ "')\n}\n" ++ "impl std::ops::" ++ Tr ++ " for " ++ Nname ++ " {\n    type Output = " ++ Nname ++ ";\n" ++ "    fn " ++ Op ++ "(self, o: " ++ Nname ++ ") -> " ++ Nname ++ " {\n        al_num_arith(self, o, '" ++ SymOp ++ "')\n    }\n}\n").

%% C++20 `int` alias and checked helpers: `int` is a 64-bit `AlInt`, `num` an `AlVal`.
% local
% -spec xar_t11_cpp_prelude(any(), any(), any(), any()) -> string().
xar_t11_cpp_prelude(Stbl, Ui, AnyInt, AnyNum) ->
    Iname = xar_t11_int_name(Stbl, "cpp"),
    (case al_truthy(Ui) of
    true -> ("// Alien `int` is an exact integer; this C++20 view spells it as 64-bit " ++ Iname ++ ": int arithmetic is checked and\n" ++ "// throws std::overflow_error past the int64_t range, as does evaluating an integer literal beyond it.\n" ++ "using " ++ Iname ++ " = int64_t;\n");
    false -> ""
end ++ case (al_truthy(AnyInt) orelse al_truthy(AnyNum)) of
    true -> (xar_t11_cpp_int_fn("add", Iname) ++ xar_t11_cpp_int_fn("sub", Iname) ++ xar_t11_cpp_int_fn("mul", Iname));
    false -> ""
end ++ case al_truthy(AnyNum) of
    true -> ("// Alien `num` (any number) is an AlVal holding an int64_t or a double; mixing the two in arithmetic\n" ++ "// throws std::domain_error, as Alien raises a type error.\n" ++ "[[nodiscard]] inline AlVal al_num_arith(const AlVal& a, const AlVal& b, char op) {\n" ++ "  if (a.is_int() && b.is_int()) return AlVal(op == '+' ? al_int_add(a.iv, b.iv) : op == '-' ? al_int_sub(a.iv, b.iv) : al_int_mul(a.iv, b.iv));\n" ++ "  if (a.is_f64() && b.is_f64()) return AlVal(op == '+' ? a.fv + b.fv : op == '-' ? a.fv - b.fv : a.fv * b.fv);\n" ++ "  throw std::domain_error(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\");\n" ++ "}\n" ++ "[[nodiscard]] inline AlVal al_num_add(const AlVal& a, const AlVal& b) { return al_num_arith(a, b, '+'); }\n" ++ "[[nodiscard]] inline AlVal al_num_sub(const AlVal& a, const AlVal& b) { return al_num_arith(a, b, '-'); }\n" ++ "[[nodiscard]] inline AlVal al_num_mul(const AlVal& a, const AlVal& b) { return al_num_arith(a, b, '*'); }\n");
    false -> ""
end ++ case al_truthy(Ui) of
    true -> "\n";
    false -> ""
end).

%% One checked C++20 `int` helper.
% local
% -spec xar_t11_cpp_int_fn(string(), string()) -> string().
xar_t11_cpp_int_fn(Op, Iname) ->
    ("[[nodiscard]] inline " ++ Iname ++ " al_int_" ++ Op ++ "(" ++ Iname ++ " a, " ++ Iname ++ " b) {\n" ++ "  " ++ Iname ++ " r;\n" ++ "  if (__builtin_" ++ Op ++ "_overflow(a, b, &r)) throw std::overflow_error(\"Alien int overflow: exceeds the C++20 view's 64-bit range\");\n" ++ "  return r;\n}\n").

%% Go `int` alias and checked helpers: `int` is a 64-bit `AlInt`, `num` an `any`.
% local
% -spec xar_t11_go_prelude(any(), any(), any(), any(), any()) -> string().
xar_t11_go_prelude(Stbl, Ui, AnyInt, AnyNum, Used) ->
    Iname = xar_t11_int_name(Stbl, "go"),
    (case al_truthy(Ui) of
    true -> ("// Alien `int` is an exact integer; this Go view spells it as 64-bit " ++ Iname ++ ": int arithmetic is checked and\n" ++ "// panics past the int64 range, and an integer literal beyond it is a compile error.\n" ++ "type " ++ Iname ++ " = int64\n\n");
    false -> ""
end ++ case (al_truthy(AnyInt) orelse al_truthy(AnyNum)) of
    true -> ("func alIntAdd(a, b " ++ Iname ++ ") " ++ Iname ++ " {\n\tr := a + b\n\tif (b > 0 && r < a) || (b < 0 && r > a) {\n\t\tpanic(\"Alien int overflow: exceeds the Go view's 64-bit range\")\n\t}\n\treturn r\n}\n\n" ++ "func alIntSub(a, b " ++ Iname ++ ") " ++ Iname ++ " {\n\tr := a - b\n\tif (b < 0 && r < a) || (b > 0 && r > a) {\n\t\tpanic(\"Alien int overflow: exceeds the Go view's 64-bit range\")\n\t}\n\treturn r\n}\n\n" ++ "func alIntMul(a, b " ++ Iname ++ ") " ++ Iname ++ " {\n\tif a == 0 || b == 0 {\n\t\treturn 0\n\t}\n\tr := a * b\n" ++ "\tif r/b != a || (a == -1 && b == -1<<63) || (b == -1 && a == -1<<63) {\n\t\tpanic(\"Alien int overflow: exceeds the Go view's 64-bit range\")\n\t}\n\treturn r\n}\n\n");
    false -> ""
end ++ case al_truthy(AnyNum) of
    true -> ("// Alien `num` (any number) is an any holding an int64 or a float64; mixing the two panics, as Alien raises a type error.\n" ++ "func alNumInt(x any) (" ++ Iname ++ ", bool) {\n\tswitch v := x.(type) {\n\tcase int64:\n\t\treturn v, true\n\tcase int:\n\t\treturn " ++ Iname ++ "(v), true\n\t}\n\treturn 0, false\n}\n\n" ++ "func alNumArith(a, b any, op byte) any {\n\tai, aok := alNumInt(a)\n\tbi, bok := alNumInt(b)\n\tif aok && bok {\n\t\tswitch op {\n\t\tcase '+':\n\t\t\treturn alIntAdd(ai, bi)\n\t\tcase '-':\n\t\t\treturn alIntSub(ai, bi)\n\t\t}\n\t\treturn alIntMul(ai, bi)\n\t}\n" ++ "\taf, afok := a.(float64)\n\tbf, bfok := b.(float64)\n\tif afok && bfok {\n\t\tswitch op {\n\t\tcase '+':\n\t\t\treturn af + bf\n\t\tcase '-':\n\t\t\treturn af - bf\n\t\t}\n\t\treturn af * bf\n\t}\n" ++ "\tpanic(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\")\n}\n\n" ++ "func alNumAdd(a, b any) any { return alNumArith(a, b, '+') }\n\n" ++ "func alNumSub(a, b any) any { return alNumArith(a, b, '-') }\n\n" ++ "func alNumMul(a, b any) any { return alNumArith(a, b, '*') }\n\n");
    false -> ""
end ++ case (maps:is_key("num_lt", Used) orelse
    maps:is_key("num_gt", Used) orelse
    maps:is_key("num_le", Used) orelse
    maps:is_key("num_ge", Used)) of
    true -> ("func alNumCmp(a, b any) int {\n\tai, aok := alNumInt(a)\n\tbi, bok := alNumInt(b)\n\tif aok && bok {\n\t\tif ai < bi {\n\t\t\treturn -1\n\t\t} else if ai > bi {\n\t\t\treturn 1\n\t\t}\n\t\treturn 0\n\t}\n" ++ "\taf, afok := a.(float64)\n\tbf, bfok := b.(float64)\n\tif afok && bfok {\n\t\tif af < bf {\n\t\t\treturn -1\n\t\t} else if af > bf {\n\t\t\treturn 1\n\t\t}\n\t\treturn 0\n\t}\n" ++ "\tpanic(\"Alien num comparison: cannot mix int and f64\")\n}\n\n" ++ "func alNumLt(a, b any) bool { return alNumCmp(a, b) < 0 }\n\n" ++ "func alNumGt(a, b any) bool { return alNumCmp(a, b) > 0 }\n\n" ++ "func alNumLe(a, b any) bool { return alNumCmp(a, b) <= 0 }\n\n" ++ "func alNumGe(a, b any) bool { return alNumCmp(a, b) >= 0 }\n\n");
    false -> ""
end).

%% Python checked `num` helpers: mixing an int with a float raises TypeError, as Alien does.
% local
% -spec xar_t11_py_num_helpers() -> string().
xar_t11_py_num_helpers() ->
    ("def _al_num_chk(a, b):  # Alien `num`: an exact int or a float; mixing the two is a type error as in Alien\n" ++ "    if isinstance(a, bool) or isinstance(b, bool) or (type(a) is float) != (type(b) is float):\n" ++ "        raise TypeError(\"Alien num arithmetic: cannot mix int and f64\")\n" ++ "def al_num_add(a, b): _al_num_chk(a, b); return a + b\n" ++ "def al_num_sub(a, b): _al_num_chk(a, b); return a - b\n" ++ "def al_num_mul(a, b): _al_num_chk(a, b); return a * b\n").

%% Erlang checked `num` helpers appended after the module's functions when the prepared AST calls them.
% -spec xar_t11_erl_num_helpers(any()) -> string().
xar_t11_erl_num_helpers(Info) ->
    case (not al_truthy(begin
        H = maps:get("helpers", Info, nil),
        (maps:is_key("num_add", H) orelse maps:is_key("num_sub", H) orelse maps:is_key("num_mul", H))
    end)) of
        true -> "";
        false -> ("%% Alien `num`: an exact integer or a float; mixing the two is a type error as in Alien\n" ++ "al_num_add(A, B) when is_integer(A), is_integer(B); is_float(A), is_float(B) -> A + B;\n" ++ "al_num_add(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).\n\n" ++ "al_num_sub(A, B) when is_integer(A), is_integer(B); is_float(A), is_float(B) -> A - B;\n" ++ "al_num_sub(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).\n\n" ++ "al_num_mul(A, B) when is_integer(A), is_integer(B); is_float(A), is_float(B) -> A * B;\n" ++ "al_num_mul(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).\n\n")
    end.

%% Parameter list, return marker and return type of a definition, the pieces a generated forwarder or
%% interface method reuses verbatim.
xar_def_sig_parts(D) ->
    Params = xar_strip_rest_marker(al_car(al_cdr(al_cdr(D))), nil),
    Rest = al_cdr(al_cdr(al_cdr(D))),
    {values, HasRet, RawRet, _Hc, _Cs, _Rq, _En, _Dc, _Body} = xar_split_defun_parts_ev(Rest, nil),
    {values, Params, HasRet, RawRet}.

%% Recognize a `!`-prefixed symbol in a type-argument position (a static capability `!io`, a declared
%% `!e` effect variable, or a `!Type` uniqueness sigil), which is the only shape an effect argument takes.
% -spec xar_bang_sym_p(any()) -> boolean().
xar_bang_sym_p(X) ->
    case is_atom(X) of
        true ->
            begin
                S = al_str(X),
                ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33))
            end;
        false -> nil
    end.

%% Lowercased name of a `!`-prefixed symbol with the sigil removed (`!fs-ro` -> `fs-ro`).
% -spec xar_bang_sym_name(any()) -> string().
xar_bang_sym_name(X) ->
    S = al_str(X),
    string:lowercase(al_sub(S, 1, al_len(S))).

%% Recognize a static capability argument (`!io`, `!fs-ro`, ...) applied to an effect-parameterized type.
% -spec xar_cap_type_arg_p(any()) -> boolean().
xar_cap_type_arg_p(X) ->
    case al_truthy(xar_bang_sym_p(X)) of
        true ->
            xar_cap_name_valid_p(xar_bang_sym_name(X));
        false -> nil
    end.

%% Recognize an effect argument filling a slot the applied header does not resolve: when the type constructor is
%% imported or otherwise unknown, a `!`-symbol naming one of the enclosing function's declared effect variables is
%% an effect argument, never a value type (a `!Node` uniqueness sigil names no effect variable and stays a value).
% -spec xar_evset_eff_arg_p(any(), any(), any()) -> boolean().
xar_evset_eff_arg_p(A, Tp, Evset) ->
    case (Tp =:= "") of
        true ->
            case (not (Evset =:= nil orelse Evset =:= [])) of
                true ->
                    case al_truthy(xar_bang_sym_p(A)) of
                        true ->
                            maps:is_key(string:lowercase(al_str(A)), Evset);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Recognize built-in Alien type constructors whose arguments must never be stripped as user effect arguments.
% -spec xar_builtin_type_ctor_p(string()) -> boolean().
xar_builtin_type_ctor_p(Hn) ->
    case (Hn =:= "?") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Hn =:= "or") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Hn =:= "tuple") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (Hn =:= "values") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (Hn =:= "future") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case (Hn =:= "pid") of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case (Hn =:= "list") of
                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                        _ ->
                                                            case (Hn =:= "vec") of
                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                _ ->
                                                                    case (Hn =:= "pvec") of
                                                                        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                        _ ->
                                                                            case (Hn =:= "map") of
                                                                                AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                _ ->
                                                                                    case (Hn =:= "pair") of
                                                                                        AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                        _ ->
                                                                                            case (Hn =:= "fn") of
                                                                                                AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                _ ->
                                                                                                    case (Hn =:= "function") of
                                                                                                        AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                        _ ->
                                                                                                            case (Hn =:= "struct") of
                                                                                                                AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                _ ->
                                                                                                                    xar_prim_vec_head_p(Hn)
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

%% Recognize one erased effect argument of a type application: a capability (`!io`), a capability set
%% (`(!io !fs)`), the pure spec `()` (on declared effect slots or unresolved constructors), any `!`-symbol
%% filling a declared `!e` slot of the applied header, or a declared effect variable applied to an unresolved constructor.
% -spec xar_eff_type_arg_p(any(), any(), any()) -> boolean().
xar_eff_type_arg_p(A, Tp, Evset) ->
    TpEff = case is_list(Tp) of true -> xar_eff_var_str_p(Tp); false -> nil end,
    case al_truthy(xar_bang_sym_p(A)) of
        true -> case xar_cap_type_arg_p(A) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case TpEff of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        xar_evset_eff_arg_p(A, Tp, Evset)
                end
        end;
        false -> case (A =:= nil orelse A =:= []) of
            true -> case TpEff of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> (Tp =:= "") end;
            false -> case ((is_list(A) andalso A =/= []) andalso
                al_truthy(xar_proper_list_p(A)) andalso
                al_truthy(xar_all_p(A, fun xar_eff_sym_valid_p/1))) of
                true -> true;
                false -> nil
            end
        end
    end.

%% Walk a type application's arguments against the applied declaration's header parameters in
%% lockstep, dropping every argument that fills an `!e` effect slot (or names a capability directly).
xar_strip_eff_args_loop(Args, Tps, Evset, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Args),
            Tp = case (is_list(Tps) andalso Tps =/= []) of
                true -> al_car(Tps);
                false -> ""
            end,
            RemTps = case (is_list(Tps) andalso Tps =/= []) of
                true -> al_cdr(Tps);
                false -> nil
            end,
            case al_truthy(xar_eff_type_arg_p(A, Tp, Evset)) of
                true -> xar_strip_eff_args_loop(al_cdr(Args), RemTps, Evset, Acc);
                false -> xar_strip_eff_args_loop(al_cdr(Args), RemTps, Evset, al_cons(A, Acc))
            end
    end.

%% Cheap guard: could any argument be an effect spec at all (so the applied header is resolved only
%% for the rare effect-parameterized application)?
% -spec xar_any_eff_shaped_arg_p(any()) -> boolean().
xar_any_eff_shaped_arg_p(Args) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> nil;
        false -> case (al_null(al_car(Args)) orelse
            al_truthy(xar_bang_sym_p(al_car(Args))) orelse
            (al_pairp(al_car(Args)) andalso
                al_truthy(xar_proper_list_p(al_car(Args))) andalso
                al_truthy(xar_all_p(al_car(Args), fun xar_eff_sym_valid_p/1)))) of
            true -> true;
            false -> xar_any_eff_shaped_arg_p(al_cdr(Args))
        end
    end.

%% Erase effect arguments from `(Router !io)` / `(Route str i64 !io)` / `(Router ())` so every target's
%% type parameter list carries value types only; built-in constructors, uniqueness sigils (`!vec`, `!Node`),
%% and the `compact` view are untouched.
xar_strip_eff_type_args(Args, Hn, Stbl, ModCtx) ->
    case (al_truthy(xar_builtin_type_ctor_p(Hn)) orelse (not al_truthy(xar_any_eff_shaped_arg_p(Args)))) of
        true -> Args;
        false -> xar_strip_eff_args_loop(Args, xar_resolve_type_tparams(Hn, Stbl, ModCtx), xar_cur_evset(Stbl), nil)
    end.

%% Literal natural-number length of a length-indexed vector annotation, or -1 when the argument is
%% missing, is not an integer literal, is negative, or exceeds i64 (`(vec T n)` with a symbolic `n`
%% stays unindexed).
% -spec xar_vec_len_lit(any()) -> integer().
xar_vec_len_lit(X) ->
    case (is_number(X) andalso (not is_float(X)) andalso (X >= 0) andalso (X =< 9223372036854775807)) of
        true -> X;
        false -> -1
    end.

%% Declared length of `(vec T N)` / `(pvec T N)`, or -1 for a plain one-argument vector annotation.
% -spec xar_vec_tail_len(any()) -> integer().
xar_vec_tail_len(Args) ->
    case ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_null(al_cdr(al_cdr(Args)))) of
        true -> xar_vec_len_lit(al_car(al_cdr(Args)));
        false -> -1
    end.

%% Declared length of a primitive `(f64-vec N)`-style annotation, or -1 when it carries no literal length.
% -spec xar_prim_vec_len(any()) -> integer().
xar_prim_vec_len(Args) ->
    case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
        true -> xar_vec_len_lit(al_car(Args));
        false -> -1
    end.

%% Recognize the five length-indexable primitive vector heads (`f64-vec`, `i64-vec`, `f32-vec`, `i32-vec`, `u8-vec`).
% -spec xar_prim_vec_head_p(string()) -> boolean().
xar_prim_vec_head_p(Nm) ->
    ((Nm =:= "f64-vec") orelse
        (Nm =:= "i64-vec") orelse
        (Nm =:= "f32-vec") orelse
        (Nm =:= "i32-vec") orelse
        (Nm =:= "u8-vec")).

%% `/* len=N */` provenance comment appended to targets whose type system cannot carry the length itself.
% -spec xar_len_cmt(integer()) -> string().
xar_len_cmt(N) ->
    (" /* len=" ++ al_str(N) ++ " */").

%% Element type of a primitive length-indexed vector in Python, JS/TS, or Rust (Rust uses it to build `[T; N]`).
% -spec xar_prim_vec_elem(string(), string()) -> string().
xar_prim_vec_elem(Nm, Lang) ->
    case (Nm =:= "f64-vec") of
        true -> xar_lang_case(Lang, "float", "number", "f64");
        false -> case (Nm =:= "f32-vec") of
            true -> xar_lang_case(Lang, "float", "number", "f32");
            false -> case (Nm =:= "i64-vec") of
                true -> xar_lang_case(Lang, "int", "bigint", "i64");
                false -> case (Nm =:= "i32-vec") of
                    true -> xar_lang_case(Lang, "int", "number", "i32");
                    false -> xar_lang_case(Lang, "int", "number", "u8")
                end
            end
        end
    end.

%% Go element type of a primitive length-indexed vector, used to build `[]T /* len=N */`.
% -spec xar_go_prim_vec_elem(string()) -> string().
xar_go_prim_vec_elem(Nm) ->
    case (Nm =:= "f64-vec") of
        true -> "float64";
        false -> case (Nm =:= "f32-vec") of
            true -> "float32";
            false -> case (Nm =:= "i64-vec") of
                true -> "int64";
                false -> case (Nm =:= "i32-vec") of
                    true -> "int32";
                    false -> "uint8"
                end
            end
        end
    end.

%% C++20 element type of a primitive length-indexed vector, used to build `std::vector<T> /* len=N */`.
% -spec xar_cpp_prim_vec_elem(string()) -> string().
xar_cpp_prim_vec_elem(Nm) ->
    case (Nm =:= "f64-vec") of
        true -> "double";
        false -> case (Nm =:= "f32-vec") of
            true -> "float";
            false -> case (Nm =:= "i64-vec") of
                true -> "int64_t";
                false -> case (Nm =:= "i32-vec") of
                    true -> "int32_t";
                    false -> "uint8_t"
                end
            end
        end
    end.

%% Erlang element type of a primitive length-indexed vector: Erlang lists carry no length, so
%% `(f64-vec N)` is the same `list(float())` its unindexed spelling renders as.
% -spec xar_erl_prim_vec_elem(string()) -> string().
xar_erl_prim_vec_elem(Nm) ->
    case ((Nm =:= "f64-vec") orelse (Nm =:= "f32-vec")) of
        true -> "float()";
        false -> "integer()"
    end.

%% Convert a declaration's generic type parameters (excluding `!`-prefixed effect variables) into collision-free target identifiers and a scoped lookup map.
xar_disambig_tparams(Tps, Kw, IsGo) ->
    {values, Vtps, _Evs} = xar_partition_tparams(Tps),
    case (Vtps =:= nil orelse Vtps =:= []) of
        true -> {values, nil, nil};
        false -> xar_disambig_tparams_loop(Vtps, Kw, IsGo, #{}, nil, #{})
    end.

%% Recognize Alien's built-in primitive and container type names (ignoring any leading `!` uniqueness
%% sigil).
xar_known_prim_type_p(Nm0) ->
    {values, _Ub, Nm} = xar_strip_bang(Nm0),
    ((Nm =:= "i64") orelse
        (Nm =:= "int") orelse
        (Nm =:= "fixnum") orelse
        (Nm =:= "num") orelse
        (Nm =:= "number") orelse
        (Nm =:= "f64") orelse
        (Nm =:= "float") orelse
        (Nm =:= "bool") orelse
        (Nm =:= "boolean") orelse
        (Nm =:= "str") orelse
        (Nm =:= "string") orelse
        (Nm =:= "sym") orelse
        (Nm =:= "symbol") orelse
        (Nm =:= "slice") orelse
        (Nm =:= "f64-vec") orelse
        (Nm =:= "i64-vec") orelse
        (Nm =:= "f32-vec") orelse
        (Nm =:= "i32-vec") orelse
        (Nm =:= "u8-vec") orelse
        (Nm =:= "vec") orelse
        (Nm =:= "vector") orelse
        (Nm =:= "pvec") orelse
        (Nm =:= "map") orelse
        (Nm =:= "pid") orelse
        (Nm =:= "any") orelse
        (Nm =:= "val") orelse
        (Nm =:= "list") orelse
        (Nm =:= "pair") orelse
        (Nm =:= "tuple") orelse
        (Nm =:= "future") orelse
        (Nm =:= "fn") orelse
        (Nm =:= "function") orelse
        (Nm =:= "values") orelse
        (Nm =:= "struct")).

%% Check whether a lowercased symbol was declared as a generic type parameter anywhere in the file.
xar_all_tparams_has_p(Nm, Stbl) ->
    case (not (Stbl =:= nil orelse Stbl =:= [])) of
        true ->
            begin
                Atp = maps:get("__all_tparams", Stbl, nil),
                ((not (Atp =:= nil orelse Atp =:= [])) andalso maps:is_key(Nm, Atp))
            end;
        false -> nil
    end.

%% Look up the declared type-parameter list for a generic type across qualified, module-local,
%% imported, and top-level scopes.
xar_resolve_type_tparams(Hn, Stbl, ModCtx) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false ->
            Sl = xar_last_slash_loop(Hn, 0, al_len(Hn), -1),
            case ((Sl > 0) andalso (al_wrap((Sl + 1)) < al_len(Hn))) of
                true ->
                    Pfx = al_sub(Hn, 0, Sl),
                    Mem = al_sub(Hn, al_wrap((Sl + 1)), al_len(Hn)),
                    Al = case (ModCtx =:= nil orelse ModCtx =:= []) of
                        true -> nil;
                        false -> maps:get(("__al_" ++ Pfx), ModCtx, nil)
                    end,
                    Tm = case (Al =:= nil orelse Al =:= []) of
                        true -> Pfx;
                        false -> Al
                    end,
                    maps:get(("__type_tparams_" ++ Tm ++ "/" ++ Mem), Stbl, nil);
                false ->
                    HitCm = case (ModCtx =:= nil orelse ModCtx =:= []) of
                        true -> nil;
                        false ->
                            Cm = maps:get("__curmod", ModCtx, nil),
                            case (Cm =:= nil orelse Cm =:= []) of
                                true -> nil;
                                false -> maps:get(("__type_tparams_" ++ Cm ++ "/" ++ Hn), Stbl, nil)
                            end
                    end,
                    case (not (HitCm =:= nil orelse HitCm =:= [])) of
                        true -> HitCm;
                        false ->
                            Uq = case (ModCtx =:= nil orelse ModCtx =:= []) of
                                true -> nil;
                                false -> maps:get(("__uq_" ++ Hn), ModCtx, nil)
                            end,
                            HitUq = case (Uq =:= nil orelse Uq =:= []) of
                                true -> nil;
                                false -> maps:get(("__type_tparams_" ++ Uq ++ "/" ++ Hn), Stbl, nil)
                            end,
                            case (not (HitUq =:= nil orelse HitUq =:= [])) of
                                true -> HitUq;
                                false -> maps:get(("__type_tparams_" ++ Hn), Stbl, nil)
                            end
                    end
            end
    end.

%% Check whether a type name resolves to a known non-generic (0-arity) struct or ADT in the current
%% module context.
xar_has_zero_type_in_ctx_p(Nm, Stbl, ModCtx) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false ->
            Sl = xar_last_slash_loop(Nm, 0, al_len(Nm), -1),
            case ((Sl > 0) andalso (al_wrap((Sl + 1)) < al_len(Nm))) of
                true ->
                    Pfx = al_sub(Nm, 0, Sl),
                    Mem = al_sub(Nm, al_wrap((Sl + 1)), al_len(Nm)),
                    Al = case (ModCtx =:= nil orelse ModCtx =:= []) of
                        true -> nil;
                        false -> maps:get(("__al_" ++ Pfx), ModCtx, nil)
                    end,
                    Tm = case (Al =:= nil orelse Al =:= []) of
                        true -> Pfx;
                        false -> Al
                    end,
                    (maps:is_key(("__type_" ++ Tm ++ "/" ++ Mem), Stbl) andalso
                        al_null(maps:get(("__type_tparams_" ++ Tm ++ "/" ++ Mem), Stbl, nil)));
                false ->
                    HitCm = case (ModCtx =:= nil orelse ModCtx =:= []) of
                        true -> nil;
                        false ->
                            Cm = maps:get("__curmod", ModCtx, nil),
                            ((not (Cm =:= nil orelse Cm =:= [])) andalso
                                maps:is_key(("__type_" ++ Cm ++ "/" ++ Nm), Stbl) andalso
                                al_null(maps:get(("__type_tparams_" ++ Cm ++ "/" ++ Nm), Stbl, nil)))
                    end,
                    case al_truthy(HitCm) of
                        true -> true;
                        false ->
                            Uq = case (ModCtx =:= nil orelse ModCtx =:= []) of
                                true -> nil;
                                false -> maps:get(("__uq_" ++ Nm), ModCtx, nil)
                            end,
                            case ((not (Uq =:= nil orelse Uq =:= [])) andalso
                                maps:is_key(("__type_" ++ Uq ++ "/" ++ Nm), Stbl) andalso
                                al_null(maps:get(("__type_tparams_" ++ Uq ++ "/" ++ Nm), Stbl, nil))) of
                                true -> true;
                                false ->
                                    ((maps:is_key(Nm, Stbl) orelse maps:is_key(("__type_" ++ Nm), Stbl)) andalso
                                        al_null(maps:get(("__type_tparams_" ++ Nm), Stbl, nil)))
                            end
                    end
            end
    end.

%% Return true when every element of a list is a valid Alien type expression in the current module
%% context.
xar_is_type_expr_list_ctx_p(Xs, Stbl, Tpset, ModCtx) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            al_truthy(xar_is_type_expr_ctx_p(al_car(Xs), Stbl, Tpset, ModCtx))) of
            true -> xar_is_type_expr_list_ctx_p(al_cdr(Xs), Stbl, Tpset, ModCtx);
            false -> nil
        end
    end.

%% Validate whether an S-expression is a well-formed Alien type annotation (primitive, generic param,
%% compound, or user type).
xar_is_type_expr_ctx_p(Ty, Stbl, Tpset, ModCtx) ->
    case is_atom(Ty) of
        true -> {values, Isb, Nm} = xar_strip_bang(string:lowercase(al_str(Ty))),
        case al_truthy(Isb) of
            true ->
                case xar_known_prim_type_p(Nm) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case ((not (Tpset =:= nil orelse Tpset =:= [])) andalso maps:is_key(Nm, Tpset)) of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                xar_all_tparams_has_p(Nm, Stbl)
                        end
                end;
            false ->
                case xar_known_prim_type_p(Nm) of
                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                    _ ->
                        case ((not (Tpset =:= nil orelse Tpset =:= [])) andalso maps:is_key(Nm, Tpset)) of
                            AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                            _ ->
                                case xar_all_tparams_has_p(Nm, Stbl) of
                                    AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                    _ ->
                                        xar_has_zero_type_in_ctx_p(Nm, Stbl, ModCtx)
                                end
                        end
                end
        end;
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso
            al_truthy(xar_proper_list_p(Ty)) andalso
            is_atom(al_car(Ty)) andalso
            (not al_null(al_car(Ty))) andalso
            (not (al_car(Ty) =:= true))) of
            true -> {values, Isb_1, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
            Args = al_cdr(Ty),
            N = xar_proper_list_len(Args),
            case (al_truthy(Isb_1) andalso (Hn =:= "vec")) of
                true -> case ((N =:= 1) orelse ((N =:= 2) andalso (xar_vec_tail_len(Args) >= 0))) of
                    true ->
                        xar_is_type_expr_ctx_p(al_car(Args), Stbl, Tpset, ModCtx);
                    false -> nil
                end;
                false -> case (al_truthy(Isb_1) andalso (Hn =:= "map")) of
                    true -> case (N =:= 2) of
                        true ->
                            xar_is_type_expr_list_ctx_p(Args, Stbl, Tpset, ModCtx);
                        false -> nil
                    end;
                    false -> case al_truthy(xar_prim_vec_head_p(Hn)) of
                        true -> ((N =:= 1) andalso (xar_prim_vec_len(Args) >= 0));
                        false -> case al_truthy(Isb_1) of
                            true -> nil;
                            false -> case ((Hn =:= "vec") orelse (Hn =:= "pvec")) of
                                true -> case ((N =:= 1) orelse ((N =:= 2) andalso (xar_vec_tail_len(Args) >= 0))) of
                                    true ->
                                        xar_is_type_expr_ctx_p(al_car(Args), Stbl, Tpset, ModCtx);
                                    false -> nil
                                end;
                                false -> case ((Hn =:= "list") orelse (Hn =:= "?") orelse (Hn =:= "future")) of
                                    true -> case (N =:= 1) of
                                        true ->
                                            xar_is_type_expr_ctx_p(al_car(Args), Stbl, Tpset, ModCtx);
                                        false -> nil
                                    end;
                                    false -> case al_truthy(xar_str_eq2(Hn, "map", "pair")) of
                                        true -> case (N =:= 2) of
                                            true ->
                                                xar_is_type_expr_list_ctx_p(Args, Stbl, Tpset, ModCtx);
                                            false -> nil
                                        end;
                                        false -> case al_truthy(xar_str_eq2(Hn, "values", "tuple")) of
                                            true -> xar_is_type_expr_list_ctx_p(Args, Stbl, Tpset, ModCtx);
                                            false -> case (Hn =:= "struct") of
                                                true -> case (N =:= 1) of
                                                    true ->
                                                        xar_is_type_expr_ctx_p(al_car(Args), Stbl, Tpset, ModCtx);
                                                    false -> nil
                                                end;
                                                false -> case (Hn =:= "or") of
                                                    true -> case (N >= 2) of
                                                        true ->
                                                            xar_is_type_expr_list_ctx_p(Args, Stbl, Tpset, ModCtx);
                                                        false -> nil
                                                    end;
                                                    false -> case (Hn =:= "pid") of
                                                        true -> case (N =:= 1) of
                                                            true ->
                                                                xar_is_type_expr_ctx_p(al_car(Args), Stbl, Tpset, ModCtx);
                                                            false -> nil
                                                        end;
                                                        false -> case al_truthy(xar_str_eq2(Hn, "fn", "function")) of
                                                            true -> case ((N =:= 2) orelse
                                                                ((N =:= 3) andalso al_truthy(xar_eff_spec_valid_p(al_car(al_cdr(al_cdr(Args))))))) of
                                                                true ->
                                                                    case al_truthy(xar_proper_list_p(al_car(Args))) of
                                                                        true ->
                                                                            case al_truthy(xar_is_type_expr_list_ctx_p(al_car(Args), Stbl, Tpset, ModCtx)) of
                                                                                true ->
                                                                                    xar_is_type_expr_ctx_p(al_car(al_cdr(Args)), Stbl, Tpset, ModCtx);
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                            false -> Lowhd = string:lowercase(al_str(al_car(Ty))),
                                                            Tps = xar_resolve_type_tparams(Lowhd, Stbl, ModCtx),
                                                            Vargs = xar_strip_eff_type_args(Args, Lowhd, Stbl, ModCtx),
                                                            case (not (Tps =:= nil orelse Tps =:= [])) of
                                                                true ->
                                                                    case (xar_proper_list_len(Vargs) =:= xar_proper_list_len(xar_value_tparams(Tps))) of
                                                                        true ->
                                                                            xar_is_type_expr_list_ctx_p(Vargs, Stbl, Tpset, ModCtx);
                                                                        false -> nil
                                                                    end;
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
                        end
                    end
                end
            end;
            false -> nil
        end
    end.

%% Convenience wrapper validating a type expression with local type parameters and no module context.
xar_is_type_expr_in_p(Ty, Stbl, Tpset) ->
    xar_is_type_expr_ctx_p(Ty, Stbl, Tpset, nil).

%% Convenience wrapper validating a type expression against the top-level symbol table.
xar_is_type_expr_p(Ty, Stbl) ->
    xar_is_type_expr_ctx_p(Ty, Stbl, nil, nil).

%% Destructure a parameter or field item into `(values sym has-ty ty has-pred pred)` supporting `(x
%% T)` and `(x T pred)` refinements.
xar_split_typed_param(Item) ->
    case ((is_list(Item) andalso Item =/= []) andalso
        is_atom(al_car(Item)) andalso
        al_pairp(al_cdr(Item))) of
        true -> case al_null(al_cdr(al_cdr(Item))) of
            true -> {values, al_car(Item), true, al_car(al_cdr(Item)), nil, nil};
            false -> case al_null(al_cdr(al_cdr(al_cdr(Item)))) of
                true -> {values, al_car(Item), true, al_car(al_cdr(Item)), true, al_car(al_cdr(al_cdr(Item)))};
                false -> {values, '_', nil, nil, nil, nil}
            end
        end;
        false -> case is_atom(Item) of
            true -> {values, Item, nil, nil, nil, nil};
            false -> {values, '_', nil, nil, nil, nil}
        end
    end.

%% Destructure a possibly typed field/parameter `(name Type)` into `(values sym has-ty ty)`.
xar_split_typed_item(Item) ->
    {values, Sym, HasTy, Ty, _Hp, _P} = xar_split_typed_param(Item),
    {values, Sym, HasTy, Ty}.

%% Split a `let` binder into `(values lhs has-ty ty)` when written with a gradual type annotation `(x
%% Type)`.
xar_split_let_lhs(Lhs) ->
    case ((is_list(Lhs) andalso Lhs =/= []) andalso
        is_atom(al_car(Lhs)) andalso
        al_pairp(al_cdr(Lhs)) andalso
        al_null(al_cdr(al_cdr(Lhs)))) of
        true -> {values, al_car(Lhs), true, al_car(al_cdr(Lhs))};
        false -> {values, Lhs, nil, nil}
    end.

%% Find the index closing the parenthesis opened at index 0, or -1 when it is never closed.
xar_paren_close_idx(S, I, N, Depth) ->
    case (I >= N) of
        true -> -1;
        false -> case (al_at(S, I) =:= 40) of
            true -> xar_paren_close_idx(S, al_wrap((I + 1)), N, al_wrap((Depth + 1)));
            false -> case (al_at(S, I) =:= 41) of
                true -> case (Depth =< 1) of
                    true -> I;
                    false -> xar_paren_close_idx(S, al_wrap((I + 1)), N, al_wrap((Depth - 1)))
                end;
                false -> xar_paren_close_idx(S, al_wrap((I + 1)), N, Depth)
            end
        end
    end.

%% True only when a rendered type string is wrapped in ONE outer parenthesis pair, so a union of two
%% parenthesized function types is still parenthesized before `[]` or `| null` is appended.
xar_paren_wrapped_p(S) ->
    N = al_len(S),
    ((N >= 2) andalso
        (al_at(S, 0) =:= 40) andalso
        (xar_paren_close_idx(S, 0, N, 0) =:= al_wrap((N - 1)))).

%% Splice a nested closed union's members into its parent so `(or i64 (or str bool))` renders as one
%% flat set of alternatives on every target (unions are associative, and Go block comments cannot
%% nest).
xar_flatten_or_args_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(Xs)) andalso
            is_atom(al_car(al_car(Xs))) andalso
            al_truthy(xar_proper_list_p(al_car(Xs))) andalso
            (string:lowercase(al_str(al_car(al_car(Xs)))) =:= "or")) of
            true -> xar_flatten_or_args_loop(al_cdr(Xs), xar_rev_append(xar_flatten_or_args(al_cdr(al_car(Xs))), Acc));
            false -> xar_flatten_or_args_loop(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Flatten the member list of a closed union, recursively splicing nested `(or ...)` members.
xar_flatten_or_args(Xs) ->
    case al_truthy(xar_proper_list_p(Xs)) of
        true -> xar_flatten_or_args_loop(Xs, nil);
        false -> Xs
    end.

%% Recognize the `nil` member of a closed union, written either as the empty list or as the bare
%% symbol `nil`, so `(or T nil)` can be hoisted into the nullable wrapper every target spells itself.
xar_ty_nil_member_p(X) ->
    ((X =:= nil orelse X =:= []) orelse
        (is_atom(X) andalso (string:lowercase(al_str(X)) =:= "nil"))).

%% Partition a flattened union member list into "saw a nil member" plus the surviving members.
xar_or_split_nil_loop(Xs, Has, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> {values, Has, lists:reverse(Acc)};
        false -> case al_truthy(xar_ty_nil_member_p(al_car(Xs))) of
            true -> xar_or_split_nil_loop(al_cdr(Xs), true, Acc);
            false -> xar_or_split_nil_loop(al_cdr(Xs), Has, al_cons(al_car(Xs), Acc))
        end
    end.

%% Recognize the nullable wrapper `(? T)` so a canonicalized union never nests two of them.
xar_ty_opt_p(Ty) ->
    ((is_list(Ty) andalso Ty =/= []) andalso
        is_atom(al_car(Ty)) andalso
        (not al_null(al_car(Ty))) andalso
        (al_str(al_car(Ty)) =:= "?") andalso
        al_pairp(al_cdr(Ty))).

%% Canonicalize a closed union that lists `nil` among its members into the nullable wrapper `(? T)`,
%% so every target emits its own idiomatic nullable spelling instead of falling back to the dynamic
%% `Any`/`unknown`/`AlienVal`/`any` type that a literal `nil` alternative would otherwise force.
xar_canon_or_nil_ty(Ty) ->
    case (not ((is_list(Ty) andalso Ty =/= []) andalso
        is_atom(al_car(Ty)) andalso
        (not al_null(al_car(Ty))) andalso
        al_truthy(xar_proper_list_p(Ty)))) of
        true -> Ty;
        false ->
            Hn = string:lowercase(al_str(al_car(Ty))),
            case (Hn =:= "or") of
                true -> {values, HasNil, Mems} = xar_or_split_nil_loop(xar_flatten_or_args(al_cdr(Ty)), nil, nil),
                case (not al_truthy(HasNil)) of
                    true -> Ty;
                    false ->
                        Base = case (Mems =:= nil orelse Mems =:= []) of
                            true -> nil;
                            false -> case al_null(al_cdr(Mems)) of
                                true -> al_car(Mems);
                                false -> al_cons('or', Mems)
                            end
                        end,
                        case (Base =:= nil orelse Base =:= []) of
                            true -> nil;
                            false -> ['?', xar_canon_or_nil_ty(Base)]
                        end
                end;
                false -> case ((Hn =:= "?") andalso al_pairp(al_cdr(Ty))) of
                    true -> Inner = xar_canon_or_nil_ty(al_car(al_cdr(Ty))),
                    case al_truthy(xar_ty_opt_p(Inner)) of
                        true -> Inner;
                        false -> case (Inner =:= al_car(al_cdr(Ty))) of
                            true -> Ty;
                            false -> ['?', Inner]
                        end
                    end;
                    false -> Ty
                end
            end
    end.

%% Resolve a bare, non-generic type-alias name to the type expression it was declared with, honoring
%% module-qualified names, the enclosing module, and unqualified imports; nil when it names no alias.
xar_type_alias_target(Ty, Env, Stbl) ->
    case ((Stbl =:= nil orelse Stbl =:= []) orelse
        (Ty =:= nil orelse Ty =:= []) orelse
        (not is_atom(Ty))) of
        true -> nil;
        false ->
            Raw = al_str(Ty),
            N = al_len(Raw),
            Sl = xar_last_slash_loop(Raw, 0, N, -1),
            case ((Sl > 0) andalso (al_wrap((Sl + 1)) < N)) of
                true ->
                    Pfx = string:lowercase(al_sub(Raw, 0, Sl)),
                    Meml = string:lowercase(al_sub(Raw, al_wrap((Sl + 1)), N)),
                    Al = case (Env =:= nil orelse Env =:= []) of
                        true -> nil;
                        false -> xar_env_aliases(Env)
                    end,
                    Tm = case (Al =:= nil orelse Al =:= []) of
                        true -> Pfx;
                        false -> al_map_get_or(Al, Pfx, Pfx)
                    end,
                    maps:get(("__type_target_" ++ Tm ++ "/" ++ Meml), Stbl, nil);
                false ->
                    Low = string:lowercase(Raw),
                    Cm = case (Env =:= nil orelse Env =:= []) of
                        true -> nil;
                        false -> xar_env_curmod(Env)
                    end,
                    HitCm = case (Cm =:= nil orelse Cm =:= []) of
                        true -> nil;
                        false -> maps:get(("__type_target_" ++ Cm ++ "/" ++ Low), Stbl, nil)
                    end,
                    case (not (HitCm =:= nil orelse HitCm =:= [])) of
                        true -> HitCm;
                        false ->
                            Uq = case (Env =:= nil orelse Env =:= []) of
                                true -> nil;
                                false -> xar_env_unqual(Env)
                            end,
                            Tm_1 = case (Uq =:= nil orelse Uq =:= []) of
                                true -> nil;
                                false -> maps:get(Low, Uq, nil)
                            end,
                            HitUq = case (Tm_1 =:= nil orelse Tm_1 =:= []) of
                                true -> nil;
                                false -> maps:get(("__type_target_" ++ Tm_1 ++ "/" ++ Low), Stbl, nil)
                            end,
                            case (not (HitUq =:= nil orelse HitUq =:= [])) of
                                true -> HitUq;
                                false -> maps:get(("__type_target_" ++ Low), Stbl, nil)
                            end
                    end
            end
    end.

%% Follow a chain of bare type aliases to the underlying type expression, bounded so a cyclic
%% declaration can never spin, and returning the original expression when nothing resolves.
xar_expand_ty_alias(Ty, Env, Stbl, Depth) ->
    case (Depth =< 0) of
        true -> Ty;
        false ->
            Tgt = xar_type_alias_target(Ty, Env, Stbl),
            case (Tgt =:= nil orelse Tgt =:= []) of
                true -> Ty;
                false -> xar_expand_ty_alias(Tgt, Env, Stbl, al_wrap((Depth - 1)))
            end
    end.

%% Drop duplicate rendered union alternatives, preserving first-occurrence order, so targets that
%% collapse several Alien types onto one spelling (`sym` and `str` both become `str` in Python) do
%% not print that spelling twice.
xar_dedup_strs_loop(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case maps:is_key(al_car(Xs), Seen) of
            true -> xar_dedup_strs_loop(al_cdr(Xs), Seen, Acc);
            false -> xar_dedup_strs_loop(al_cdr(Xs), al_put(Seen, al_car(Xs), true), al_cons(al_car(Xs), Acc))
        end
    end.

%% Deduplicate a list of rendered type strings in declaration order.
xar_dedup_strs(Xs) ->
    xar_dedup_strs_loop(Xs, #{}, nil).

%% Remove `/* ... */` spans from a rendered type string so a nested union comment never lands inside
%% an enclosing union comment (block comments nest in neither Go nor C++).
xar_strip_blk_cmts(S) ->
    I = string_find(S, "/*", 0),
    case (I < 0) of
        true -> S;
        false ->
            E = string_find(S, "*/", al_wrap((I + 2))),
            case (E < 0) of
                true -> S;
                false -> xar_strip_blk_cmts((xar_trim(al_sub(S, 0, I)) ++ al_sub(S, al_wrap((E + 2)), al_len(S))))
            end
    end.

%% Strip embedded block comments from every rendered union alternative in order.
xar_strip_blk_cmts_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xar_strip_blk_cmts_list(al_cdr(Xs), al_cons(xar_strip_blk_cmts(al_car(Xs)), Acc))
    end.

%% Render a list of Alien type expressions into target-language type strings in order.
xar_render_type_list_in(Tys, Lang, Kw, Env, Stbl, Acc) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xar_render_type_list_in(
                al_cdr(Tys),
                Lang,
                Kw,
                Env,
                Stbl,
                al_cons(xar_render_type_in(al_car(Tys), Lang, Kw, Env, Stbl), Acc)
            )
    end.

%% Render a list of Alien type expressions without a lexical/module scope environment.
xar_render_type_list(Tys, Lang, Kw, Stbl, Acc) ->
    xar_render_type_list_in(Tys, Lang, Kw, nil, Stbl, Acc).

%% Synthesize positional TypeScript function-type parameter lists (`a0: T0, a1: T1`).
xar_ts_fn_args_loop(Tys, Idx, Acc) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            xar_ts_fn_args_loop(
                al_cdr(Tys),
                al_wrap((Idx + 1)),
                al_cons(("a" ++ al_str(Idx) ++ ": " ++ al_car(Tys)), Acc)
            )
    end.

%% Translate an Alien type expression (primitives, typed arrays, containers, closed unions, typed
%% actor handles, `values`, `fn`, user/generic types) into Python, TS, or Rust syntax.
xar_render_type_in(Ty0, Lang, Kw, Env, Stbl) ->
    Ty = xar_canon_or_nil_ty(Ty0),
    IsJs = xar_str_eq2(Lang, "js", "ts"),
    case is_atom(Ty) of
        true -> {values, Isb, Nm0} = xar_strip_bang(string:lowercase(al_str(Ty))),
        Nm = Nm0,
        RawSym = case al_truthy(Isb) of
            true -> al_sub(al_str(Ty), 1, al_len(al_str(Ty)));
            false -> al_str(Ty)
        end,
        EffTp = xar_eff_tpset(nil, Stbl),
        case ((not (EffTp =:= nil orelse EffTp =:= [])) andalso maps:is_key(Nm, EffTp)) of
            true -> Hit = maps:get(Nm, EffTp, nil),
            case is_list(Hit) of
                true -> Hit;
                false -> xar_pascal_ident(Nm, Kw)
            end;
            false -> case al_truthy(xar_str_eq2(Nm, "i64", "fixnum")) of
                true -> xar_lang_case(Lang, "int", "bigint", "i64");
                false -> case (Nm =:= "int") of
                    true -> xar_lang_case(Lang, "int", "bigint", xar_t11_int_name(Stbl, "rust"));
                    false -> case al_truthy(xar_str_eq2(Nm, "num", "number")) of
                        true -> xar_lang_case(Lang, "int | float", "(bigint | number)", xar_t11_num_name(Stbl));
                        false -> case al_truthy(xar_str_eq2(Nm, "f64", "float")) of
                            true -> xar_lang_case(Lang, "float", "number", "f64");
                            false -> case al_truthy(xar_str_eq2(Nm, "bool", "boolean")) of
                                true -> case al_truthy(IsJs) of
                                    true -> "boolean";
                                    false -> "bool"
                                end;
                                false -> case al_truthy(xar_str_eq2(Nm, "str", "string")) of
                                    true -> xar_lang_case(Lang, "str", "string", "String");
                                    false -> case al_truthy(xar_str_eq2(Nm, "sym", "symbol")) of
                                        true -> xar_lang_case(Lang, "str", "string", "Symbol");
                                        false -> case (Nm =:= "slice") of
                                            true -> xar_lang_case(Lang, "str", "string", "&str");
                                            false -> case (Nm =:= "f64-vec") of
                                                true -> xar_lang_case(Lang, "list[float]", "Float64Array", "Vec<f64>");
                                                false -> case (Nm =:= "i64-vec") of
                                                    true -> xar_lang_case(Lang, "list[int]", "bigint[]", "Vec<i64>");
                                                    false -> case (Nm =:= "f32-vec") of
                                                        true -> xar_lang_case(Lang, "list[float]", "Float32Array", "Vec<f32>");
                                                        false -> case (Nm =:= "i32-vec") of
                                                            true -> xar_lang_case(Lang, "list[int]", "Int32Array", "Vec<i32>");
                                                            false -> case (Nm =:= "u8-vec") of
                                                                true -> xar_lang_case(Lang, "list[int]", "Uint8Array", "Vec<u8>");
                                                                false -> case (Nm =:= "pid") of
                                                                    true -> "Pid";
                                                                    false -> case ((Nm =:= "any") orelse (Nm =:= "val") orelse (Nm =:= "t")) of
                                                                        true -> xar_lang_case(Lang, "Any", "unknown", "Val");
                                                                        false -> case ((Nm =:= "list") orelse (Nm =:= "vec") orelse (Nm =:= "vector") orelse (Nm =:= "pvec")) of
                                                                            true -> xar_lang_case(Lang, "list[Any]", "readonly unknown[]", "Vec<Val>");
                                                                            false -> case (Nm =:= "map") of
                                                                                true -> xar_lang_case(Lang, "dict[Any, Any]", "ReadonlyMap<unknown, unknown>", "HashMap<Val, Val>");
                                                                                false -> case (Nm =:= "pair") of
                                                                                    true -> xar_lang_case(Lang, "tuple[Any, Any]", "[unknown, unknown]", "(Val, Val)");
                                                                                    false -> case (Nm =:= "future") of
                                                                                        true -> xar_lang_case(Lang, "Future[Any]", "Promise<any>", "Future<Value>");
                                                                                        false -> case (Nm =:= "tuple") of
                                                                                            true -> xar_lang_case(Lang, "tuple[Any, ...]", "readonly unknown[]", "Vec<Val>");
                                                                                            false -> case (Env =:= nil orelse Env =:= []) of
                                                                                                true -> xar_lookup_pascal(RawSym, Stbl, Kw);
                                                                                                false -> xar_lookup_pascal_in(RawSym, Env, Stbl, Kw, Lang)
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
        end;
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty))) of
            true -> {values, _Isb, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
            Args = xar_strip_eff_type_args(al_cdr(Ty), Hn, Stbl, xar_env_to_mod_ctx(Env)),
            StblSub = xar_stbl_rust_dyn(Stbl, Lang),
            case (Hn =:= "?") of
                true -> Inner = case (is_list(Args) andalso Args =/= []) of
                    true -> xar_render_type_in(al_car(Args), Lang, Kw, Env, StblSub);
                    false -> xar_render_type_in(any, Lang, Kw, Env, StblSub)
                end,
                case (Lang =:= "py") of
                    true -> (Inner ++ " | None");
                    false -> case (Lang =:= "js") of
                        true -> ("(" ++ Inner ++ " | null)");
                        false -> case (Lang =:= "ts") of
                            true -> case (al_truthy(xar_str_contains_p(Inner, "=>")) andalso (not al_truthy(xar_paren_wrapped_p(Inner)))) of
                                true -> ("(" ++ Inner ++ ") | null");
                                false -> (Inner ++ " | null")
                            end;
                            false -> ("Option<" ++ Inner ++ ">")
                        end
                    end
                end;
                false -> case (Hn =:= "tuple") of
                    true -> Ts = xar_render_type_list_in(Args, Lang, Kw, Env, StblSub, nil),
                    xar_lang_case(
                        Lang,
                        case (Ts =:= nil orelse Ts =:= []) of
                            true -> "tuple[()]";
                            false -> ("tuple[" ++ string_join(Ts, ", ") ++ "]")
                        end,
                        ("[" ++ string_join(Ts, ", ") ++ "]"),
                        case (Ts =:= nil orelse Ts =:= []) of
                            true -> "()";
                            false -> case al_null(al_cdr(Ts)) of
                                true -> ("(" ++ al_car(Ts) ++ ",)");
                                false -> ("(" ++ string_join(Ts, ", ") ++ ")")
                            end
                        end
                    );
                    false -> case (Hn =:= "future") of
                        true -> Elem = case (is_list(Args) andalso Args =/= []) of
                            true -> xar_render_type_in(al_car(Args), Lang, Kw, Env, StblSub);
                            false -> xar_lang_case(Lang, "Any", "any", "Value")
                        end,
                        xar_lang_case(
                            Lang,
                            ("Future[" ++ Elem ++ "]"),
                            ("Promise<" ++ Elem ++ ">"),
                            ("Future<" ++ Elem ++ ">")
                        );
                        false -> case ((Hn =:= "list") orelse (Hn =:= "vec") orelse (Hn =:= "pvec")) of
                            true -> Elem_1 = case (is_list(Args) andalso Args =/= []) of
                                true -> xar_render_type_in(al_car(Args), Lang, Kw, Env, StblSub);
                                false -> xar_render_type_in(any, Lang, Kw, Env, StblSub)
                            end,
                            Vlen = case (Hn =:= "list") of
                                true -> -1;
                                false -> xar_vec_tail_len(Args)
                            end,
                            TsArr = case ((al_truthy(xar_str_contains_p(Elem_1, "=>")) orelse
                                    al_truthy(xar_str_contains_p(Elem_1, " | ")) orelse
                                    al_truthy(xar_str_contains_p(Elem_1, "/*")) orelse
                                    ((al_len(Elem_1) >= 9) andalso (al_sub(Elem_1, 0, 9) =:= "readonly "))) andalso
                                (not al_truthy(xar_paren_wrapped_p(Elem_1)))) of
                                true -> ("readonly (" ++ Elem_1 ++ ")[]");
                                false -> ("readonly " ++ Elem_1 ++ "[]")
                            end,
                            case (Vlen < 0) of
                                true -> xar_lang_case(Lang, ("list[" ++ Elem_1 ++ "]"), TsArr, ("Vec<" ++ Elem_1 ++ ">"));
                                false -> case (Lang =:= "py") of
                                    true -> ("Annotated[list[" ++ Elem_1 ++ "], " ++ al_str(Vlen) ++ "]");
                                    false -> case (Lang =:= "js") of
                                        true -> ("Array<" ++ Elem_1 ++ ">");
                                        false -> case (Lang =:= "ts") of
                                            true -> (TsArr ++ xar_len_cmt(Vlen));
                                            false -> ("[" ++ Elem_1 ++ "; " ++ al_str(Vlen) ++ "]")
                                        end
                                    end
                                end
                            end;
                            false -> case al_truthy(xar_prim_vec_head_p(Hn)) of
                                true -> Vlen_1 = xar_prim_vec_len(Args),
                                Base = xar_render_type_in(al_car(Ty), Lang, Kw, Env, Stbl),
                                case (Vlen_1 < 0) of
                                    true -> Base;
                                    false -> case (Lang =:= "py") of
                                        true -> ("Annotated[" ++ Base ++ ", " ++ al_str(Vlen_1) ++ "]");
                                        false -> case (Lang =:= "js") of
                                            true -> Base;
                                            false -> case (Lang =:= "ts") of
                                                true -> (Base ++ xar_len_cmt(Vlen_1));
                                                false -> ("[" ++ xar_prim_vec_elem(Hn, Lang) ++ "; " ++ al_str(Vlen_1) ++ "]")
                                            end
                                        end
                                    end
                                end;
                                false -> case (Hn =:= "map") of
                                    true -> Kt = case (is_list(Args) andalso Args =/= []) of
                                        true -> xar_render_type_in(al_car(Args), Lang, Kw, Env, StblSub);
                                        false -> xar_render_type_in(any, Lang, Kw, Env, StblSub)
                                    end,
                                    Vt = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                        true -> xar_render_type_in(al_car(al_cdr(Args)), Lang, Kw, Env, StblSub);
                                        false -> xar_render_type_in(any, Lang, Kw, Env, StblSub)
                                    end,
                                    xar_lang_case(
                                        Lang,
                                        ("dict[" ++ Kt ++ ", " ++ Vt ++ "]"),
                                        ("ReadonlyMap<" ++ Kt ++ ", " ++ Vt ++ ">"),
                                        ("HashMap<" ++ Kt ++ ", " ++ Vt ++ ">")
                                    );
                                    false -> case (Hn =:= "pair") of
                                        true -> At = case (is_list(Args) andalso Args =/= []) of
                                            true -> xar_render_type_in(al_car(Args), Lang, Kw, Env, StblSub);
                                            false -> xar_render_type_in(any, Lang, Kw, Env, StblSub)
                                        end,
                                        Bt = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                            true -> xar_render_type_in(al_car(al_cdr(Args)), Lang, Kw, Env, StblSub);
                                            false -> xar_render_type_in(any, Lang, Kw, Env, StblSub)
                                        end,
                                        xar_lang_case(
                                            Lang,
                                            ("tuple[" ++ At ++ ", " ++ Bt ++ "]"),
                                            ("[" ++ At ++ ", " ++ Bt ++ "]"),
                                            ("(" ++ At ++ ", " ++ Bt ++ ")")
                                        );
                                        false -> case (Hn =:= "values") of
                                            true -> Ts_1 = xar_render_type_list_in(Args, Lang, Kw, Env, StblSub, nil),
                                            xar_lang_case(
                                                Lang,
                                                case (Ts_1 =:= nil orelse Ts_1 =:= []) of
                                                    true -> "tuple[()]";
                                                    false -> case al_null(al_cdr(Ts_1)) of
                                                        true -> al_car(Ts_1);
                                                        false -> ("tuple[" ++ string_join(Ts_1, ", ") ++ "]")
                                                    end
                                                end,
                                                case ((is_list(Ts_1) andalso Ts_1 =/= []) andalso al_null(al_cdr(Ts_1))) of
                                                    true -> al_car(Ts_1);
                                                    false -> ("[" ++ string_join(Ts_1, ", ") ++ "]")
                                                end,
                                                case (Ts_1 =:= nil orelse Ts_1 =:= []) of
                                                    true -> "()";
                                                    false -> case al_null(al_cdr(Ts_1)) of
                                                        true -> al_car(Ts_1);
                                                        false -> ("(" ++ string_join(Ts_1, ", ") ++ ")")
                                                    end
                                                end
                                            );
                                            false -> case al_truthy(xar_str_eq2(Hn, "fn", "function")) of
                                                true -> Ps = case ((is_list(Args) andalso Args =/= []) andalso al_truthy(xar_proper_list_p(al_car(Args)))) of
                                                    true -> xar_render_type_list_in(al_car(Args), Lang, Kw, Env, StblSub, nil);
                                                    false -> nil
                                                end,
                                                Rt = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                    true -> xar_render_type_in(al_car(al_cdr(Args)), Lang, Kw, Env, StblSub);
                                                    false -> xar_render_type_in(any, Lang, Kw, Env, StblSub)
                                                end,
                                                RsDyn = ((Lang =:= "rust") andalso
                                                    (not (Stbl =:= nil orelse Stbl =:= [])) andalso
                                                    maps:is_key("__rust_dyn_fn", Stbl)),
                                                xar_lang_case(
                                                    Lang,
                                                    ("Callable[[" ++ string_join(Ps, ", ") ++ "], " ++ Rt ++ "]"),
                                                    ("((" ++ xar_ts_fn_args_loop(Ps, 0, nil) ++ ") => " ++ Rt ++ ")"),
                                                    case al_truthy(RsDyn) of
                                                        true -> ("Box<dyn Fn(" ++ string_join(Ps, ", ") ++ ") -> " ++ Rt ++ ">");
                                                        false -> ("impl Fn(" ++ string_join(Ps, ", ") ++ ") -> " ++ Rt)
                                                    end
                                                );
                                                false -> case (Hn =:= "struct") of
                                                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                                                        true -> xar_render_type_in(al_car(Args), Lang, Kw, Env, Stbl);
                                                        false -> xar_render_type_in(any, Lang, Kw, Env, Stbl)
                                                    end;
                                                    false -> case (Hn =:= "or") of
                                                        true -> Ts_2 = xar_dedup_strs(xar_render_type_list_in(xar_flatten_or_args(Args), Lang, Kw, Env, StblSub, nil)),
                                                        case (Ts_2 =:= nil orelse Ts_2 =:= []) of
                                                            true -> xar_render_type_in(any, Lang, Kw, Env, StblSub);
                                                            false -> case al_null(al_cdr(Ts_2)) of
                                                                true -> al_car(Ts_2);
                                                                false -> case (Lang =:= "py") of
                                                                    true -> string_join(Ts_2, " | ");
                                                                    false -> case (Lang =:= "js") of
                                                                        true -> ("(" ++ string_join(Ts_2, " | ") ++ ")");
                                                                        false -> case (Lang =:= "ts") of
                                                                            true -> string_join(Ts_2, " | ");
                                                                            false -> ("AlienVal<(" ++ string_join(Ts_2, ", ") ++ ")>")
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end;
                                                        false -> case (Hn =:= "pid") of
                                                            true -> case (is_list(Args) andalso Args =/= []) of
                                                                true ->
                                                                    M = xar_render_type_in(al_car(Args), Lang, Kw, Env, StblSub),
                                                                    case (Lang =:= "py") of
                                                                        true -> ("Pid[" ++ M ++ "]");
                                                                        false -> ("Pid<" ++ M ++ ">")
                                                                    end;
                                                                false -> "Pid"
                                                            end;
                                                            false -> Cname = case (Env =:= nil orelse Env =:= []) of
                                                                true -> xar_lookup_pascal(al_str(al_car(Ty)), Stbl, Kw);
                                                                false -> xar_lookup_pascal_in(al_str(al_car(Ty)), Env, Stbl, Kw, Lang)
                                                            end,
                                                            Ts_3 = xar_render_type_list_in(Args, Lang, Kw, Env, StblSub, nil),
                                                            case (Ts_3 =:= nil orelse Ts_3 =:= []) of
                                                                true -> Cname;
                                                                false -> case (Lang =:= "py") of
                                                                    true -> (Cname ++ "[" ++ string_join(Ts_3, ", ") ++ "]");
                                                                    false -> (Cname ++ "<" ++ string_join(Ts_3, ", ") ++ ">")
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
            end;
            false -> xar_render_type_in(any, Lang, Kw, Env, Stbl)
        end
    end.

%% Translate an Alien type expression into target syntax without an active module scope.
xar_render_type(Ty, Lang, Kw, Stbl) ->
    xar_render_type_in(Ty, Lang, Kw, nil, Stbl).

%% Insert a list of generic type-parameter names into a lookup set.
% -spec xar_tparam_strs_to_set(xar_strlist(), xar_strset()) -> xar_strset().
xar_tparam_strs_to_set(Tps, M) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> M;
        false -> xar_tparam_strs_to_set(al_cdr(Tps), al_put(M, al_car(Tps), true))
    end.

%% Check whether a compound type application carries a module-qualified constructor or an effect-shaped argument
%% (e.g. `(ExtRouter !e)`, `(ExtRouter !io)`, `(ExtRouter ())`, `(m/ExtBox i64)`) so single-field structs using
%% imported/external parameterized types are never split into two untyped fields.
% -spec xar_ext_type_app_p(any(), any()) -> boolean().
xar_ext_type_app_p(Ty, Evset) ->
    case (is_list(Ty) andalso Ty =/= []) of
        true ->
            case is_atom(al_car(Ty)) of
                true ->
                    case (not al_null(al_car(Ty))) of
                        true ->
                            case (not (al_car(Ty) =:= true)) of
                                true ->
                                    case al_truthy(xar_proper_list_p(Ty)) of
                                        true ->
                                            case al_pairp(al_cdr(Ty)) of
                                                true ->
                                                    begin
                                                        Hs = al_str(al_car(Ty)),
                                                        case (string_find(Hs, "/", 0) >= 0) of
                                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                            _ ->
                                                                xar_any_eff_arg_for_evset_p(al_cdr(Ty), Evset)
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
    end.

%% True when any argument of a type application is a concrete capability, `()`, capability list, or active `!e`.
% -spec xar_any_eff_arg_for_evset_p(any(), any()) -> boolean().
xar_any_eff_arg_for_evset_p(Args, Evset) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> nil;
        false -> case al_truthy(begin
            A = al_car(Args),
            case (A =:= nil orelse A =:= []) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xar_cap_type_arg_p(A) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xar_evset_eff_arg_p(A, "", Evset) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (is_list(A) andalso A =/= []) of
                                        true ->
                                            case al_truthy(xar_proper_list_p(A)) of
                                                true ->
                                                    xar_all_p(A, fun xar_eff_sym_valid_p/1);
                                                false -> nil
                                            end;
                                        false -> nil
                                    end
                            end
                    end
            end
        end) of
            true -> true;
            false -> xar_any_eff_arg_for_evset_p(al_cdr(Args), Evset)
        end
    end.

%% Stats vec: (vec defuns structs eff-fns sys-exec jit spawn pmap stbl io)
%% Normalize both `(struct S f1 f2)` and `(struct S (f1 f2))` field syntax, distinguishing a single
%% typed field `(x i64)` (including imported effect-parameterized types) from a field list.
xar_struct_fields_ctx(Form, Stbl, Tpset, ModCtx) ->
    R2 = al_cdr(al_cdr(Form)),
    case (R2 =:= nil orelse R2 =:= []) of
        true -> nil;
        false -> case al_pairp(al_cdr(R2)) of
            true -> R2;
            false -> F0 = al_car(R2),
            case (F0 =:= nil orelse F0 =:= []) of
                true -> nil;
                false -> case is_atom(F0) of
                    true -> R2;
                    false -> case (is_list(F0) andalso F0 =/= []) of
                        true -> case (is_atom(al_car(F0)) andalso
                            al_pairp(al_cdr(F0)) andalso
                            al_null(al_cdr(al_cdr(F0))) andalso
                            (al_truthy(xar_is_type_expr_ctx_p(al_car(al_cdr(F0)), Stbl, Tpset, ModCtx)) orelse
                                al_truthy(xar_ext_type_app_p(al_car(al_cdr(F0)), xar_cur_evset(Stbl))))) of
                            true -> R2;
                            false -> F0
                        end;
                        false -> R2
                    end
                end
            end
        end
    end.

%% Extract normalized struct field specs using a local type-parameter set and no module context.
xar_struct_fields_with(Form, Stbl, Tpset) ->
    xar_struct_fields_ctx(Form, Stbl, Tpset, nil).

%% Extract normalized struct field specs by deriving the type- and effect-parameter sets from the struct header.
xar_struct_fields(Form, Stbl) ->
    {values, _Sym, _Raw, Tps} = xar_split_type_hdr(al_car(al_cdr(Form))),
    Tpset = xar_tparam_strs_to_set(xar_value_tparams(Tps), #{}),
    StblTp = xar_stbl_with_hdr_params(Stbl, Tpset, Tps),
    xar_struct_fields_with(Form, StblTp, Tpset).

%% Strip optional type annotations from struct/variant field specs, returning bare field name symbols.
xar_field_names_loop(Fields, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false ->
            {values, Fnm, _Has, _Ty} = xar_split_typed_item(al_car(Fields)),
            xar_field_names_loop(al_cdr(Fields), al_cons(Fnm, Acc))
    end.

%% Extract raw field type expressions (`nil` for untyped or type-parameterized fields) from struct/variant specs.
xar_field_tys_loop(Fields, Tpset, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false ->
            {values, _Fnm, HasTy, Ty} = xar_split_typed_item(al_car(Fields)),
            Keep = case al_truthy(HasTy) of
                true ->
                    case (not is_atom(Ty)) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (Tpset =:= nil orelse Tpset =:= []) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    begin
                                        {values, _Isb, Nm} = xar_strip_bang(string:lowercase(al_str(Ty))),
                                        (not maps:is_key(Nm, Tpset))
                                    end
                            end
                    end;
                false -> nil
            end,
            xar_field_tys_loop(
                al_cdr(Fields),
                Tpset,
                al_cons(case al_truthy(Keep) of
                    true -> Ty;
                    false -> nil
                end, Acc)
            )
    end.

%% Peel leading `(requires ...)`, `(ensures ...)`, and `(decreases ...)` contract clauses off a
%% function body.
xar_split_contracts_loop(Forms, ReqsRev, EnsRev, DecsRev) ->
    case ((is_list(Forms) andalso Forms =/= []) andalso
        al_pairp(al_cdr(Forms)) andalso
        al_pairp(al_car(Forms)) andalso
        is_atom(al_car(al_car(Forms)))) of
        true ->
            Hn = string:lowercase(al_str(al_car(al_car(Forms)))),
            case (Hn =:= "requires") of
                true -> xar_split_contracts_loop(
                    al_cdr(Forms),
                    xar_rev_append(al_cdr(al_car(Forms)), ReqsRev),
                    EnsRev,
                    DecsRev
                );
                false -> case (Hn =:= "ensures") of
                    true -> xar_split_contracts_loop(
                        al_cdr(Forms),
                        ReqsRev,
                        xar_rev_append(al_cdr(al_car(Forms)), EnsRev),
                        DecsRev
                    );
                    false -> case (Hn =:= "decreases") of
                        true -> xar_split_contracts_loop(
                            al_cdr(Forms),
                            ReqsRev,
                            EnsRev,
                            xar_rev_append(al_cdr(al_car(Forms)), DecsRev)
                        );
                        false -> {values, lists:reverse(ReqsRev), lists:reverse(EnsRev), lists:reverse(DecsRev), Forms}
                    end
                end
            end;
        false ->
            {values, lists:reverse(ReqsRev), lists:reverse(EnsRev), lists:reverse(DecsRev), case (Forms =:= nil orelse Forms =:= []) of
    true -> [nil];
    false -> Forms
end}
    end.

%% Recognize the twelve static capability/effect names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`,
%% `actors`, `jit`, `try`, `dyn`, `ffi`, `pure`).
xar_cap_name_valid_p(Low) ->
    ((Low =:= "io") orelse
        (Low =:= "fs-ro") orelse
        (Low =:= "fs-rw") orelse
        (Low =:= "fs") orelse
        (Low =:= "net") orelse
        (Low =:= "exec") orelse
        (Low =:= "actors") orelse
        (Low =:= "jit") orelse
        (Low =:= "try") orelse
        (Low =:= "dyn") orelse
        (Low =:= "ffi") orelse
        (Low =:= "pure")).

%% Validate a single static `!cap` capability annotation symbol.
xar_cap_sym_valid_p(X) ->
    case is_atom(X) of
        true ->
            begin
                S = al_str(X),
                case (al_len(S) > 1) of
                    true ->
                        case (al_at(S, 0) =:= 33) of
                            true ->
                                xar_cap_name_valid_p(string:lowercase(al_sub(S, 1, al_len(S))));
                            false -> nil
                        end;
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Validate a single `!`-prefixed capability or declared effect-variable symbol in a `def` header.
xar_cap_sym_valid_ev_p(X, Evset) ->
    case xar_cap_sym_valid_p(X) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((not (Evset =:= nil orelse Evset =:= [])) andalso
                is_atom(X) andalso
                maps:is_key(string:lowercase(al_str(X)), Evset))
    end.

%% Validate that every element of a capability list `(!io !fs ...)` is a valid static capability symbol.
% -spec xar_cap_list_valid_p(any()) -> boolean().
xar_cap_list_valid_p(Xs) ->
    case al_truthy(xar_proper_list_p(Xs)) of
        true ->
            xar_all_p(Xs, fun xar_cap_sym_valid_p/1);
        false -> nil
    end.

%% Validate that every element of a capability/effect list is a static capability or declared effect variable.
% -spec xar_cap_list_valid_ev_p(any(), any()) -> boolean().
xar_cap_list_valid_ev_p(Xs, Evset) ->
    case al_truthy(xar_proper_list_p(Xs)) of
        true ->
            xar_all_p(Xs, fun(X) -> xar_cap_sym_valid_ev_p(X, Evset) end);
        false -> nil
    end.

%% Check whether a form is a valid static capability spec (`!cap` or non-empty proper list `(!cap ...)`).
xar_cap_spec_valid_p(C0) ->
    case xar_cap_sym_valid_p(C0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(C0) andalso C0 =/= []) of
                true ->
                    case al_truthy(xar_proper_list_p(C0)) of true -> xar_cap_list_valid_p(C0); false -> nil end;
                false -> nil
            end
    end.

%% Check whether a form is a valid `def` capability/effect spec under the function's declared effect-variable set.
xar_cap_spec_valid_ev_p(C0, Evset) ->
    case xar_cap_sym_valid_ev_p(C0, Evset) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(C0) andalso C0 =/= []) of
                true ->
                    case al_truthy(xar_proper_list_p(C0)) of
                        true ->
                            xar_cap_list_valid_ev_p(C0, Evset);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Validate a single `!`-prefixed effect/capability symbol in `(fn (A ...) R eff)` type position.
xar_eff_sym_valid_p(X) ->
    case is_atom(X) of
        true ->
            begin
                S = al_str(X),
                ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33))
            end;
        false -> nil
    end.

%% Check whether a form is a valid 3rd-argument `(fn ...)` effect spec (`()`, `!pure`, `!cap`, `!e`, or `(!cap !e ...)`).
xar_eff_spec_valid_p(C0) ->
    case (C0 =:= nil orelse C0 =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xar_eff_sym_valid_p(C0) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (is_list(C0) andalso C0 =/= []) of
                        true ->
                            case al_truthy(xar_proper_list_p(C0)) of
                                true ->
                                    xar_all_p(C0, fun xar_eff_sym_valid_p/1);
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Return true if a capability spec denotes pure-only (`!pure` or `(!pure ...)`).
xar_cap_spec_pure_p(C0) ->
    case is_atom(C0) of
        true -> (string:lowercase(al_str(C0)) =:= "!pure");
        false -> case ((is_list(C0) andalso C0 =/= []) andalso al_truthy(xar_proper_list_p(C0))) of
            true -> xar_all_p(C0, fun(X) -> (is_atom(X) andalso (string:lowercase(al_str(X)) =:= "!pure")) end);
            false -> nil
        end
    end.

%% Peel an optional static capability or declared effect-variable spec from a function header when followed by a body.
xar_split_defun_cap_ev(Rest, Evset) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso al_pairp(al_cdr(Rest))) of
        true ->
            C0 = al_car(Rest),
            case al_truthy(xar_cap_spec_valid_ev_p(C0, Evset)) of
                true -> {values, true, C0, al_cdr(Rest)};
                false -> {values, nil, nil, Rest}
            end;
        false -> {values, nil, nil, Rest}
    end.

%% Peel an optional static capability annotation (`!io` or `(!io !fs)`) from a function's header when
%% followed by a body.
xar_split_defun_cap(Rest) ->
    xar_split_defun_cap_ev(Rest, nil).

%% Format a multi-capability spec list back into `(!a !b)` text for rendered doc comments.
xar_fmt_cap_spec_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> ("(" ++ string_join(lists:reverse(Acc), " ") ++ ")");
        false -> xar_fmt_cap_spec_list(al_cdr(Xs), al_cons(al_str(al_car(Xs)), Acc))
    end.

%% Render a single or list capability spec as readable Alien text for header comments.
xar_fmt_cap_spec(C0) ->
    case is_atom(C0) of
        true -> al_str(C0);
        false -> case (is_list(C0) andalso C0 =/= []) of
            true -> xar_fmt_cap_spec_list(C0, nil);
            false -> ""
        end
    end.

%% Split a refined return type `(T pred)` from a compound type expression while honoring local type parameters.
xar_split_ret_refinement_tp(Rawret, Stbl, Tpset, ModCtx) ->
    case ((is_list(Rawret) andalso Rawret =/= []) andalso
        al_truthy(xar_proper_list_p(Rawret)) andalso
        al_pairp(al_cdr(Rawret)) andalso
        al_null(al_cdr(al_cdr(Rawret)))) of
        true ->
            T0 = al_car(Rawret),
            P0 = al_car(al_cdr(Rawret)),
            case (P0 =:= result) of
                true -> {values, T0, true, P0};
                false -> case ((not (is_list(P0) andalso P0 =/= [])) orelse
                    al_truthy(xar_is_type_expr_ctx_p(Rawret, Stbl, Tpset, ModCtx))) of
                    true -> {values, Rawret, nil, nil};
                    false -> {values, T0, true, P0}
                end
            end;
        false -> {values, Rawret, nil, nil}
    end.

%% Split a refined return type `(T pred)` from a compound type expression (such as `(list i64)`) in
%% function signatures.
xar_split_ret_refinement_ctx(Rawret, Stbl, ModCtx) ->
    xar_split_ret_refinement_tp(Rawret, Stbl, nil, ModCtx).

%% Top-level wrapper splitting a refined return type `(T pred)` without a module context.
xar_split_ret_refinement(Rawret, Stbl) ->
    xar_split_ret_refinement_ctx(Rawret, Stbl, nil).

%% Peel an optional `-> RetType` annotation off the start of a function's body forms.
xar_split_defun_body(Rest) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso
        is_atom(al_car(Rest)) andalso
        (al_car(Rest) =:= '->') andalso
        al_pairp(al_cdr(Rest)) andalso
        al_pairp(al_cdr(al_cdr(Rest)))) of
        true -> {values, true, al_car(al_cdr(Rest)), al_cdr(al_cdr(Rest))};
        false ->
            {values, nil, nil, case (Rest =:= nil orelse Rest =:= []) of
    true -> [nil];
    false -> Rest
end}
    end.

%% Parse a function header's optional return type, capability/effect spec (honoring declared `evset`), contract clauses, and body.
xar_split_defun_parts_ev(Rest, Evset) ->
    {values, HasRet, RetTy, AfterRet} = xar_split_defun_body(Rest),
    {values, HasCap, CapSpec, Rem} = xar_split_defun_cap_ev(AfterRet, Evset),
    {values, Reqs, Ens, Decs, Body} = xar_split_contracts_loop(Rem, nil, nil, nil),
    {values, HasRet, RetTy, HasCap, CapSpec, Reqs, Ens, Decs, Body}.

%% Parse a function header's optional return type, static capability spec, contract clauses
%% (`requires`/`ensures`/`decreases`), and body.
xar_split_defun_parts_ex(Rest) ->
    xar_split_defun_parts_ev(Rest, nil).

%% Parse a function's return type, contracts, and body while ignoring its capability annotation.
xar_split_defun_parts(Rest) ->
    {values, HasRet, RetTy, _Hc, _Cs, Reqs, Ens, Decs, Body} = xar_split_defun_parts_ex(Rest),
    {values, HasRet, RetTy, Reqs, Ens, Decs, Body}.

%% Push elements of a (possibly dotted) S-expression onto an explicit worklist stack for
%% tail-recursive traversal.
xar_push_list_rev(Xs, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xar_push_list_rev(al_cdr(Xs), al_cons(al_car(Xs), Stk));
            false -> al_cons(Xs, Stk)
        end
    end.

%% Test whether a callee name is an mmap, Unix-socket, or streaming subprocess pipe I/O primitive
%% counted in the render summary banner.
xar_is_io_builtin_p(Hn) ->
    ((Hn =:= "mmap-file") orelse
        (Hn =:= "unix-listen") orelse
        (Hn =:= "unix-accept") orelse
        (Hn =:= "unix-connect") orelse
        (Hn =:= "unix-read-line") orelse
        (Hn =:= "unix-write") orelse
        (Hn =:= "unix-close") orelse
        (Hn =:= "proc-spawn") orelse
        (Hn =:= "proc-write") orelse
        (Hn =:= "proc-read-line") orelse
        (Hn =:= "proc-wait")).

%% Tail-recursive AST walk counting effectful primitives (`sys-exec`, JIT, `spawn`, `pmap`,
%% mmap/socket I/O) outside quotes.
xar_prescan_expr_loop(Stk, Sx, Jt, Sp, Pm, Io) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> {values, Sx, Jt, Sp, Pm, Io};
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not (is_list(E) andalso E =/= [])) of
                true -> xar_prescan_expr_loop(Rem, Sx, Jt, Sp, Pm, Io);
                false ->
                    Hd = al_car(E),
                    case (not is_atom(Hd)) of
                        true -> xar_prescan_expr_loop(xar_push_list_rev(E, Rem), Sx, Jt, Sp, Pm, Io);
                        false ->
                            Hn = al_str(Hd),
                            case al_truthy(xar_str_eq2(Hn, "quote", "__xa_vec_lit")) of
                                true -> xar_prescan_expr_loop(Rem, Sx, Jt, Sp, Pm, Io);
                                false ->
                                    Nsx = case (Hn =:= "sys-exec") of
                                        true -> al_wrap((Sx + 1));
                                        false -> Sx
                                    end,
                                    Njt = case ((Hn =:= "xa-jit-call") orelse
                                        (Hn =:= "xa-jit-sandbox") orelse
                                        (Hn =:= "xa-jit-sandbox-stats") orelse
                                        (Hn =:= "xa-jit-sandbox-isolated")) of
                                        true -> al_wrap((Jt + 1));
                                        false -> Jt
                                    end,
                                    Nsp = case (Hn =:= "spawn") of
                                        true -> al_wrap((Sp + 1));
                                        false -> Sp
                                    end,
                                    Npm = case (Hn =:= "pmap") of
                                        true -> al_wrap((Pm + 1));
                                        false -> Pm
                                    end,
                                    Nio = case al_truthy(xar_is_io_builtin_p(Hn)) of
                                        true -> al_wrap((Io + 1));
                                        false -> Io
                                    end,
                                    xar_prescan_expr_loop(xar_push_list_rev(al_cdr(E), Rem), Nsx, Njt, Nsp, Npm, Nio)
                            end
                    end
            end
    end.

%% Check whether any field of a `data` variant sanitizes to a candidate JS/TS discriminant property
%% name.
xar_data_fields_have_name_p(Fields, Target, Kw) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> nil;
        false ->
            {values, Fsym, _Has, _Ty} = xar_split_typed_item(al_car(Fields)),
            Fnm = xar_sanitize_ident(al_str(Fsym), "js", Kw),
            case (Fnm =:= Target) of
                true -> true;
                false -> xar_data_fields_have_name_p(al_cdr(Fields), Target, Kw)
            end
    end.

%% Check whether any variant of an ADT already uses a candidate discriminant property name.
xar_data_variants_have_field_p(Variants, Target, Kw) ->
    case (Variants =:= nil orelse Variants =:= []) of
        true -> nil;
        false ->
            V = al_car(Variants),
            case ((is_list(V) andalso V =/= []) andalso
                al_truthy(xar_data_fields_have_name_p(al_cdr(V), Target, Kw))) of
                true -> true;
                false -> xar_data_variants_have_field_p(al_cdr(Variants), Target, Kw)
            end
    end.

%% Prepend `_` to the JS/TS ADT discriminant tag (`tag`, `_tag`, ...) until it avoids every variant
%% field name.
xar_data_pick_dtag_loop(Variants, Cand, Kw) ->
    case al_truthy(xar_data_variants_have_field_p(Variants, Cand, Kw)) of
        true -> xar_data_pick_dtag_loop(Variants, ("_" ++ Cand), Kw);
        false -> Cand
    end.

%% Choose a collision-free discriminant property name (`tag` by default) for a JS/TS tagged-union ADT.
xar_data_pick_dtag(Variants) ->
    xar_data_pick_dtag_loop(Variants, "tag", xar_kw_js()).

%% Mark which variant fields recursively reference the enclosing ADT so Rust rendering wraps them in
%% `Box<T>`.
xar_data_self_flags(Fields, Tlow, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false ->
            {values, _Fsym, HasTy, Ty} = xar_split_typed_item(al_car(Fields)),
            IsSelf = case al_truthy(HasTy) of
                true ->
                    ((is_atom(Ty) andalso (string:lowercase(al_str(Ty)) =:= Tlow)) orelse
                        ((is_list(Ty) andalso Ty =/= []) andalso
                            is_atom(al_car(Ty)) andalso
                            (string:lowercase(al_str(al_car(Ty))) =:= Tlow)));
                false -> nil
            end,
            xar_data_self_flags(al_cdr(Fields), Tlow, al_cons(IsSelf, Acc))
    end.

%% Record the original spelling only for tokens that contribute to the casing map.
% local
% -spec xar_decl_case_put(string(), integer(), integer(), map()) -> map().
xar_decl_case_put(Src, Start, End, Cases) ->
    Tok = al_sub(Src, Start, End),
    al_put(Cases, string:lowercase(Tok), Tok).

%% Single-pass raw-source scanner capturing original declaration casing of `data`, `struct`, and
%% variant names before reader case-folding.
% local
% -spec xar_scan_decl_cases_loop(string(), integer(), integer(), integer(), integer(), boolean(), boolean(), map()) -> map().
xar_scan_decl_cases_loop(Src, Idx, N, Depth, Kind, Inmod, Quoted, Cases) ->
    P = xar_skip_ws(Src, Idx, N),
    case (P >= N) of
        true -> Cases;
        false ->
            Cc = al_at(Src, P),
            DTop = case al_truthy(Inmod) of
                true -> 2;
                false -> 1
            end,
            DHdr = case al_truthy(Inmod) of
                true -> 3;
                false -> 2
            end,
            case (Cc =:= 39) of
                true -> xar_scan_decl_cases_loop(
                    Src,
                    al_wrap((P + 1)),
                    N,
                    Depth,
                    Kind,
                    Inmod,
                    case (Depth =:= 0) of
                        true -> true;
                        false -> Quoted
                    end,
                    Cases
                );
                false -> case (Cc =:= 34) of
                    true -> End = xar_cs_skip_str(Src, al_wrap((P + 1)), N),
                    Nkind = case ((Depth =:= DTop) andalso ((Kind =:= 1) orelse (Kind =:= 2) orelse (Kind =:= 3))) of
                        true -> 0;
                        false -> Kind
                    end,
                    xar_scan_decl_cases_loop(Src, End, N, Depth, Nkind, Inmod, nil, Cases);
                    false -> case ((Cc =:= 35) andalso (al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 40)) of
                        true -> case (Depth =:= 0) of
                            true ->
                                xar_scan_decl_cases_loop(
                                    Src,
                                    xar_fast_skip_sexpr(Src, al_wrap((P + 2)), N, 1),
                                    N,
                                    0,
                                    0,
                                    nil,
                                    nil,
                                    Cases
                                );
                            false ->
                                Nkind_1 = case ((Depth =:= DTop) andalso (Kind =:= 4)) of
                                    true -> 6;
                                    false -> case ((Depth =:= DTop) andalso ((Kind =:= 1) orelse (Kind =:= 2) orelse (Kind =:= 3))) of
                                        true -> 0;
                                        false -> Kind
                                    end
                                end,
                                xar_scan_decl_cases_loop(Src, al_wrap((P + 2)), N, al_wrap((Depth + 1)), Nkind_1, Inmod, nil, Cases)
                        end;
                        false -> case (Cc =:= 40) of
                            true -> case ((Depth =:= 0) andalso al_truthy(Quoted)) of
                                true ->
                                    xar_scan_decl_cases_loop(
                                        Src,
                                        xar_fast_skip_sexpr(Src, al_wrap((P + 1)), N, 1),
                                        N,
                                        0,
                                        0,
                                        nil,
                                        nil,
                                        Cases
                                    );
                                false ->
                                    Nkind_2 = case (Depth =:= 0) of
                                        true -> 1;
                                        false -> case ((Depth =:= 1) andalso (Kind =:= 11)) of
                                            true -> 1;
                                            false -> case ((Depth =:= DTop) andalso (Kind =:= 2)) of
                                                true -> 7;
                                                false -> case ((Depth =:= DTop) andalso (Kind =:= 3)) of
                                                    true -> 8;
                                                    false -> case ((Depth =:= DTop) andalso (Kind =:= 4)) of
                                                        true -> 5;
                                                        false -> case ((Depth =:= DTop) andalso ((Kind =:= 1) orelse (Kind =:= 2) orelse (Kind =:= 3))) of
                                                            true -> 0;
                                                            false -> case ((Depth =:= DHdr) andalso (Kind =:= 5)) of
                                                                true -> 6;
                                                                false -> Kind
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end,
                                    xar_scan_decl_cases_loop(Src, al_wrap((P + 1)), N, al_wrap((Depth + 1)), Nkind_2, Inmod, nil, Cases)
                            end;
                            false -> case (Cc =:= 41) of
                                true -> case (Depth =< 0) of
                                    true -> xar_scan_decl_cases_loop(Src, al_wrap((P + 1)), N, 0, 0, nil, nil, Cases);
                                    false ->
                                        Nd = al_wrap((Depth - 1)),
                                        Ninmod = case (Nd =:= 0) of
                                            true -> nil;
                                            false -> Inmod
                                        end,
                                        NdTop = case al_truthy(Ninmod) of
                                            true -> 2;
                                            false -> 1
                                        end,
                                        Nkind_3 = case (Nd =:= 0) of
                                            true -> 0;
                                            false -> case (al_truthy(Ninmod) andalso (Nd =:= 1)) of
                                                true -> 11;
                                                false -> case ((Nd =:= NdTop) andalso
                                                    ((Kind =:= 5) orelse (Kind =:= 6) orelse (Kind =:= 7) orelse (Kind =:= 9))) of
                                                    true -> 4;
                                                    false -> Kind
                                                end
                                            end
                                        end,
                                        xar_scan_decl_cases_loop(Src, al_wrap((P + 1)), N, Nd, Nkind_3, Ninmod, nil, Cases)
                                end;
                                false -> End0 = xar_atom_end(Src, P, N, P),
                                End_1 = case (End0 =< P) of
                                    true -> al_wrap((P + 1));
                                    false -> End0
                                end,
                                case ((Depth =:= DTop) andalso (Kind =:= 1)) of
                                    true -> Low = string:lowercase(al_sub(Src, P, End_1)),
                                    Nk = case (Low =:= "data") of
                                        true -> 2;
                                        false -> case ((Low =:= "struct") orelse
                                            (Low =:= "defstruct") orelse
                                            (Low =:= "type") orelse
                                            (Low =:= "trait")) of
                                            true -> 3;
                                            false -> case ((Depth =:= 1) andalso (Low =:= "module")) of
                                                true -> 10;
                                                false -> 0
                                            end
                                        end
                                    end,
                                    case (Nk =:= 0) of
                                        true ->
                                            xar_scan_decl_cases_loop(
                                                Src,
                                                xar_fast_skip_sexpr(Src, End_1, N, 1),
                                                N,
                                                case al_truthy(Inmod) of
                                                    true -> 1;
                                                    false -> 0
                                                end,
                                                case al_truthy(Inmod) of
                                                    true -> 11;
                                                    false -> 0
                                                end,
                                                Inmod,
                                                nil,
                                                Cases
                                            );
                                        false -> xar_scan_decl_cases_loop(Src, End_1, N, Depth, Nk, Inmod, nil, Cases)
                                    end;
                                    false -> case ((Depth =:= 1) andalso (Kind =:= 10)) of
                                        true -> xar_scan_decl_cases_loop(Src, End_1, N, Depth, 11, true, nil, Cases);
                                        false -> case ((Depth =:= DTop) andalso (Kind =:= 2)) of
                                            true -> xar_scan_decl_cases_loop(
                                                Src,
                                                End_1,
                                                N,
                                                Depth,
                                                4,
                                                Inmod,
                                                nil,
                                                xar_decl_case_put(Src, P, End_1, Cases)
                                            );
                                            false -> case ((Depth =:= DTop) andalso (Kind =:= 3)) of
                                                true -> xar_scan_decl_cases_loop(
                                                    Src,
                                                    xar_fast_skip_sexpr(Src, End_1, N, 1),
                                                    N,
                                                    case al_truthy(Inmod) of
                                                        true -> 1;
                                                        false -> 0
                                                    end,
                                                    case al_truthy(Inmod) of
                                                        true -> 11;
                                                        false -> 0
                                                    end,
                                                    Inmod,
                                                    nil,
                                                    xar_decl_case_put(Src, P, End_1, Cases)
                                                );
                                                false -> case ((Depth =:= DHdr) andalso (Kind =:= 7)) of
                                                    true -> xar_scan_decl_cases_loop(
                                                        Src,
                                                        End_1,
                                                        N,
                                                        Depth,
                                                        9,
                                                        Inmod,
                                                        nil,
                                                        xar_decl_case_put(Src, P, End_1, Cases)
                                                    );
                                                    false -> case ((Depth =:= DHdr) andalso (Kind =:= 8)) of
                                                        true -> xar_scan_decl_cases_loop(
                                                            Src,
                                                            xar_fast_skip_sexpr(Src, End_1, N, 2),
                                                            N,
                                                            case al_truthy(Inmod) of
                                                                true -> 1;
                                                                false -> 0
                                                            end,
                                                            case al_truthy(Inmod) of
                                                                true -> 11;
                                                                false -> 0
                                                            end,
                                                            Inmod,
                                                            nil,
                                                            xar_decl_case_put(Src, P, End_1, Cases)
                                                        );
                                                        false -> case ((Depth =:= DTop) andalso (Kind =:= 4)) of
                                                            true -> xar_scan_decl_cases_loop(
                                                                Src,
                                                                End_1,
                                                                N,
                                                                Depth,
                                                                4,
                                                                Inmod,
                                                                nil,
                                                                xar_decl_case_put(Src, P, End_1, Cases)
                                                            );
                                                            false -> case ((Depth =:= DHdr) andalso (Kind =:= 5)) of
                                                                true -> xar_scan_decl_cases_loop(
                                                                    Src,
                                                                    End_1,
                                                                    N,
                                                                    Depth,
                                                                    6,
                                                                    Inmod,
                                                                    nil,
                                                                    xar_decl_case_put(Src, P, End_1, Cases)
                                                                );
                                                                false -> xar_scan_decl_cases_loop(Src, End_1, N, Depth, Kind, Inmod, nil, Cases)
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

%% Build a lowercased-to-original-case map for type and variant declarations from raw Alien source
%% text.
xar_scan_decl_cases(Src) ->
    case ((Src =:= nil orelse Src =:= []) orelse (not is_list(Src))) of
        true -> #{};
        false ->
            N = al_len(Src),
            xar_scan_decl_cases_loop(Src, xar_skip_shebang(Src, N), N, 0, 0, nil, nil, #{})
    end.

%% Advance past leading `;` comment delimiters so extracted docblock text begins at the comment body.
xar_doc_strip_semi(S, I, End) ->
    case ((I < End) andalso (al_at(S, I) =:= 59)) of
        true -> xar_doc_strip_semi(S, al_wrap((I + 1)), End);
        false -> I
    end.

%% Trim trailing CR bytes from CRLF comment lines so scanned docblocks stay LF-normalized.
xar_doc_strip_cr(S, I, End) ->
    case ((End > I) andalso (al_at(S, al_wrap((End - 1))) =:= 13)) of
        true -> xar_doc_strip_cr(S, I, al_wrap((End - 1)));
        false -> End
    end.

%% Detect decorative divider lines (`===`, `---`, `***`, etc.) so section rules never attach as docblocks.
xar_doc_divider_loop(S, I, N, Cnt) ->
    case (I >= N) of
        true -> (Cnt >= 3);
        false ->
            C = al_at(S, I),
            case ((C =:= 32) orelse (C =:= 9)) of
                true -> xar_doc_divider_loop(S, al_wrap((I + 1)), N, Cnt);
                false -> case ((C =:= 61) orelse
                    (C =:= 45) orelse
                    (C =:= 95) orelse
                    (C =:= 42) orelse
                    (C =:= 126) orelse
                    (C =:= 35)) of
                    true -> xar_doc_divider_loop(S, al_wrap((I + 1)), N, al_wrap((Cnt + 1)));
                    false -> nil
                end
            end
    end.

%% Strip comment delimiters and one optional space from a comment line, resetting pending lines on divider banners.
xar_doc_add_comment_line(Src, I, End, Pending) ->
    E = xar_doc_strip_cr(Src, I, End),
    S0 = xar_doc_strip_semi(Src, I, E),
    S1 = case ((S0 < E) andalso (al_at(Src, S0) =:= 32)) of
        true -> al_wrap((S0 + 1));
        false -> S0
    end,
    Line = al_sub(Src, S1, E),
    case al_truthy(xar_doc_divider_loop(Line, 0, al_len(Line), 0)) of
        true -> nil;
        false -> al_cons(Line, Pending)
    end.

%% Tail-recursively check whether a slice contains only spaces, tabs, or CR bytes for docblock trimming.
xar_doc_blank_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            C = al_at(S, I),
            case ((C =:= 32) orelse (C =:= 9) orelse (C =:= 13)) of
                true -> xar_doc_blank_loop(S, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Check whether a scanned docblock line is whitespace-only so outer blank lines can be stripped.
xar_doc_blank_line_p(S) ->
    xar_doc_blank_loop(S, 0, al_len(S)).

%% Drop leading blank lines from an accumulated docblock line list before finalizing it.
xar_doc_trim_head(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(xar_doc_blank_line_p(al_car(Xs))) of
            true -> xar_doc_trim_head(al_cdr(Xs));
            false -> Xs
        end
    end.

%% Trim outer blank lines and restore top-to-bottom order for a collected docblock, returning nil if empty.
xar_doc_finalize(Pending) ->
    T1 = xar_doc_trim_head(Pending),
    case (T1 =:= nil orelse T1 =:= []) of
        true -> nil;
        false -> xar_doc_trim_head(lists:reverse(T1))
    end.

%% Finalize pending docblock lines and store them under a form's positional key when non-empty.
xar_doc_put(Docmap, Key, Pending) ->
    Lines = xar_doc_finalize(Pending),
    case (Lines =:= nil orelse Lines =:= []) of
        true -> Docmap;
        false -> al_put(Docmap, Key, Lines)
    end.

%% Advance past whitespace and comments at docblock-eligible depths, collecting contiguous comment lines and resetting on blank lines.
xar_doc_skip_ws(Src, I, N, AtBol, Pending) ->
    case (I >= N) of
        true -> {values, N, Pending};
        false ->
            Cc = al_at(Src, I),
            case ((Cc =:= 32) orelse (Cc =:= 9) orelse (Cc =:= 13) orelse (Cc =:= 11) orelse (Cc =:= 12)) of
                true -> xar_doc_skip_ws(Src, al_wrap((I + 1)), N, AtBol, Pending);
                false -> case (Cc =:= 10) of
                    true -> xar_doc_skip_ws(
                        Src,
                        al_wrap((I + 1)),
                        N,
                        true,
                        case al_truthy(AtBol) of
                            true -> nil;
                            false -> Pending
                        end
                    );
                    false -> case (Cc =:= 59) of
                        true -> Nl = bytes_find_byte(Src, al_wrap((I + 1)), 10),
                        End = case (Nl < 0) of
                            true -> N;
                            false -> Nl
                        end,
                        Nxt = case (Nl < 0) of
                            true -> N;
                            false -> al_wrap((Nl + 1))
                        end,
                        Npend = case al_truthy(AtBol) of
                            true -> xar_doc_add_comment_line(Src, I, End, Pending);
                            false -> Pending
                        end,
                        xar_doc_skip_ws(Src, Nxt, N, true, Npend);
                        false -> {values, I, Pending}
                    end
                end
            end
    end.

%% Walk raw Alien source tracking paren depth and top-level `(module ...)` state to index contiguous docblocks
%% under `t:<idx>` (top-level) and `m:<mod>:<subidx>` (module-level) positional keys.
xar_scan_docblocks_loop(Src, Idx, N, Depth, ModSt, TopIdx, SubIdx, Quoted, AtBol, Pending, Docmap) ->
    CollectP = ((not al_truthy(Quoted)) andalso ((Depth =:= 0) orelse ((Depth =:= 1) andalso (ModSt =:= 3)))),
    {values, P, Pend} = case al_truthy(CollectP) of
        true -> xar_doc_skip_ws(Src, Idx, N, AtBol, Pending);
        false -> {values, xar_skip_ws(Src, Idx, N), nil}
    end,
    case (P >= N) of
        true -> Docmap;
        false ->
            Cc = al_at(Src, P),
            case ((Cc =:= 39) orelse (Cc =:= 96) orelse (Cc =:= 44)) of
                true -> Step = case ((Cc =:= 44) andalso (al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 64)) of
                    true -> 2;
                    false -> 1
                end,
                Nmod = case ((Depth =:= 1) andalso ((ModSt =:= 1) orelse (ModSt =:= 2))) of
                    true -> 0;
                    false -> ModSt
                end,
                Nq = case ((Depth =:= 0) orelse ((Depth =:= 1) andalso (ModSt =:= 3))) of
                    true -> true;
                    false -> Quoted
                end,
                xar_scan_docblocks_loop(
                    Src,
                    al_wrap((P + Step)),
                    N,
                    Depth,
                    Nmod,
                    TopIdx,
                    SubIdx,
                    Nq,
                    nil,
                    nil,
                    Docmap
                );
                false -> case (Cc =:= 34) of
                    true -> Nxt = xar_cs_skip_str(Src, al_wrap((P + 1)), N),
                    Nmod_1 = case ((Depth =:= 1) andalso ((ModSt =:= 1) orelse (ModSt =:= 2))) of
                        true -> 0;
                        false -> ModSt
                    end,
                    Ntop = case (Depth =:= 0) of
                        true -> al_wrap((TopIdx + 1));
                        false -> TopIdx
                    end,
                    Nsub = case ((Depth =:= 1) andalso (ModSt =:= 3)) of
                        true -> al_wrap((SubIdx + 1));
                        false -> SubIdx
                    end,
                    xar_scan_docblocks_loop(Src, Nxt, N, Depth, Nmod_1, Ntop, Nsub, nil, nil, nil, Docmap);
                    false -> case ((Cc =:= 35) andalso (al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 40)) of
                        true -> case (Depth =:= 0) of
                            true -> xar_scan_docblocks_loop(
                                Src,
                                xar_fast_skip_sexpr(Src, al_wrap((P + 2)), N, 1),
                                N,
                                0,
                                0,
                                al_wrap((TopIdx + 1)),
                                0,
                                nil,
                                nil,
                                nil,
                                Docmap
                            );
                            false -> case ((Depth =:= 1) andalso (ModSt =:= 3)) of
                                true -> xar_scan_docblocks_loop(
                                    Src,
                                    xar_fast_skip_sexpr(Src, al_wrap((P + 2)), N, 1),
                                    N,
                                    1,
                                    3,
                                    TopIdx,
                                    al_wrap((SubIdx + 1)),
                                    nil,
                                    nil,
                                    nil,
                                    Docmap
                                );
                                false -> Nmod_2 = case ((Depth =:= 1) andalso ((ModSt =:= 1) orelse (ModSt =:= 2))) of
                                    true -> 0;
                                    false -> ModSt
                                end,
                                xar_scan_docblocks_loop(
                                    Src,
                                    al_wrap((P + 2)),
                                    N,
                                    al_wrap((Depth + 1)),
                                    Nmod_2,
                                    TopIdx,
                                    SubIdx,
                                    nil,
                                    nil,
                                    nil,
                                    Docmap
                                )
                            end
                        end;
                        false -> case (Cc =:= 40) of
                            true -> case (Depth =:= 0) of
                                true -> case al_truthy(Quoted) of
                                    true ->
                                        xar_scan_docblocks_loop(
                                            Src,
                                            xar_fast_skip_sexpr(Src, al_wrap((P + 1)), N, 1),
                                            N,
                                            0,
                                            0,
                                            al_wrap((TopIdx + 1)),
                                            0,
                                            nil,
                                            nil,
                                            nil,
                                            Docmap
                                        );
                                    false ->
                                        Dm2 = xar_doc_put(Docmap, ("t:" ++ al_str(TopIdx)), Pend),
                                        xar_scan_docblocks_loop(Src, al_wrap((P + 1)), N, 1, 1, TopIdx, 0, nil, nil, nil, Dm2)
                                end;
                                false -> case ((Depth =:= 1) andalso (ModSt =:= 3)) of
                                    true -> Dm2_1 = case al_truthy(Quoted) of
                                        true -> Docmap;
                                        false -> xar_doc_put(Docmap, ("m:" ++ al_str(TopIdx) ++ ":" ++ al_str(SubIdx)), Pend)
                                    end,
                                    xar_scan_docblocks_loop(
                                        Src,
                                        xar_fast_skip_sexpr(Src, al_wrap((P + 1)), N, 1),
                                        N,
                                        1,
                                        3,
                                        TopIdx,
                                        al_wrap((SubIdx + 1)),
                                        nil,
                                        nil,
                                        nil,
                                        Dm2_1
                                    );
                                    false -> Nmod_3 = case ((Depth =:= 1) andalso ((ModSt =:= 1) orelse (ModSt =:= 2))) of
                                        true -> 0;
                                        false -> ModSt
                                    end,
                                    xar_scan_docblocks_loop(
                                        Src,
                                        al_wrap((P + 1)),
                                        N,
                                        al_wrap((Depth + 1)),
                                        Nmod_3,
                                        TopIdx,
                                        SubIdx,
                                        nil,
                                        nil,
                                        nil,
                                        Docmap
                                    )
                                end
                            end;
                            false -> case (Cc =:= 41) of
                                true -> case (Depth =< 0) of
                                    true -> xar_scan_docblocks_loop(Src, al_wrap((P + 1)), N, 0, 0, TopIdx, 0, nil, nil, nil, Docmap);
                                    false -> case (Depth =:= 1) of
                                        true -> xar_scan_docblocks_loop(
                                            Src,
                                            al_wrap((P + 1)),
                                            N,
                                            0,
                                            0,
                                            al_wrap((TopIdx + 1)),
                                            0,
                                            nil,
                                            nil,
                                            nil,
                                            Docmap
                                        );
                                        false -> case ((Depth =:= 2) andalso (ModSt =:= 3)) of
                                            true -> xar_scan_docblocks_loop(
                                                Src,
                                                al_wrap((P + 1)),
                                                N,
                                                1,
                                                3,
                                                TopIdx,
                                                al_wrap((SubIdx + 1)),
                                                nil,
                                                nil,
                                                nil,
                                                Docmap
                                            );
                                            false -> xar_scan_docblocks_loop(
                                                Src,
                                                al_wrap((P + 1)),
                                                N,
                                                al_wrap((Depth - 1)),
                                                ModSt,
                                                TopIdx,
                                                SubIdx,
                                                nil,
                                                nil,
                                                nil,
                                                Docmap
                                            )
                                        end
                                    end
                                end;
                                false -> End0 = xar_atom_end(Src, P, N, P),
                                End = case (End0 =< P) of
                                    true -> al_wrap((P + 1));
                                    false -> End0
                                end,
                                case (Depth =:= 0) of
                                    true -> xar_scan_docblocks_loop(Src, End, N, 0, 0, al_wrap((TopIdx + 1)), 0, nil, nil, nil, Docmap);
                                    false -> case ((Depth =:= 1) andalso (ModSt =:= 1)) of
                                        true -> Tok = al_sub(Src, P, End),
                                        Low = string:lowercase(Tok),
                                        case ((Low =:= "module") orelse (Tok =:= "|module|")) of
                                            true -> xar_scan_docblocks_loop(Src, End, N, 1, 2, TopIdx, 0, nil, nil, nil, Docmap);
                                            false ->
                                                xar_scan_docblocks_loop(
                                                    Src,
                                                    xar_fast_skip_sexpr(Src, End, N, 1),
                                                    N,
                                                    0,
                                                    0,
                                                    al_wrap((TopIdx + 1)),
                                                    0,
                                                    nil,
                                                    nil,
                                                    nil,
                                                    Docmap
                                                )
                                        end;
                                        false -> case ((Depth =:= 1) andalso (ModSt =:= 2)) of
                                            true -> xar_scan_docblocks_loop(Src, End, N, 1, 3, TopIdx, 0, nil, nil, nil, Docmap);
                                            false -> case ((Depth =:= 1) andalso (ModSt =:= 3)) of
                                                true -> xar_scan_docblocks_loop(Src, End, N, 1, 3, TopIdx, al_wrap((SubIdx + 1)), nil, nil, nil, Docmap);
                                                false -> xar_scan_docblocks_loop(Src, End, N, Depth, ModSt, TopIdx, SubIdx, nil, nil, nil, Docmap)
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

%% Build a positional docblock map from raw Alien source text, returning an empty map for non-string or nil input.
xar_scan_docblocks(Src) ->
    case ((Src =:= nil orelse Src =:= []) orelse (not is_list(Src))) of
        true -> #{};
        false ->
            N = al_len(Src),
            xar_scan_docblocks_loop(Src, xar_skip_shebang(Src, N), N, 0, 0, 0, 0, nil, true, nil, #{})
    end.

%% Compute the base PascalCase identifier for a type or variant, honoring original source casing when
%% scanned.
xar_pascal_base_for(Raw, Cases) ->
    Low = string:lowercase(Raw),
    Orig = begin
        C = case (Cases =:= nil orelse Cases =:= []) of
            true -> nil;
            false -> maps:get(Low, Cases, nil)
        end,
        case (C =:= nil orelse C =:= []) of
            true -> Raw;
            false -> C
        end
    end,
    xar_pascal_loop(Orig, 0, al_len(Orig), true, nil).

%% Record declared generic value type parameters (excluding `!e` effect vars) and their Python TypeVar names in the symbol table.
xar_add_tparams_map(Tps, Stbl) ->
    {values, Vtps, _Evs} = xar_partition_tparams(Tps),
    case (Vtps =:= nil orelse Vtps =:= []) of
        true -> Stbl;
        false ->
            {values, Tvars, _Tpm} = xar_disambig_tparams(Vtps, xar_kw_py(), nil),
            Old = maps:get("__all_tparams", Stbl, nil),
            M0 = case (Old =:= nil orelse Old =:= []) of
                true -> #{};
                false -> Old
            end,
            M1 = xar_tparam_strs_to_set(Vtps, M0),
            Oldv = maps:get("__all_tvar_names", Stbl, nil),
            V0 = case (Oldv =:= nil orelse Oldv =:= []) of
                true -> #{};
                false -> Oldv
            end,
            V1 = xar_tparam_strs_to_set(Tvars, V0),
            al_put(al_put(al_put(Stbl, "__all_tparams", M1), "__all_tvar_names", V1), "__has_generics", true)
    end.

%% Register generated `<struct>-<field>` getters and `<struct>-with-<field>` updaters in an inline
%% module's definition set.
xar_mod_add_struct_def_names(Mdefs, Slow, Fnames) ->
    case (Fnames =:= nil orelse Fnames =:= []) of
        true -> Mdefs;
        false ->
            Fn = string:lowercase(al_str(al_car(Fnames))),
            D1 = al_put(al_put(Mdefs, (Slow ++ "-" ++ Fn), true), (Slow ++ "-with-" ++ Fn), true),
            xar_mod_add_struct_def_names(D1, Slow, al_cdr(Fnames))
    end.

%% Register ADT variant constructors, `-p` predicates, and `<variant>-<field>` accessors in an inline
%% module's definition set.
xar_mod_add_data_var_defs(Mdefs, Variants) ->
    case (Variants =:= nil orelse Variants =:= []) of
        true -> Mdefs;
        false ->
            V = al_car(Variants),
            case is_atom(V) of
                true -> Vlow = string:lowercase(al_str(V)),
                xar_mod_add_data_var_defs(al_put(al_put(Mdefs, Vlow, true), (Vlow ++ "-p"), true), al_cdr(Variants));
                false -> case ((is_list(V) andalso V =/= []) andalso is_atom(al_car(V))) of
                    true -> Vlow_1 = string:lowercase(al_str(al_car(V))),
                    Fnames = xar_field_names_loop(al_cdr(V), nil),
                    D0 = al_put(al_put(Mdefs, Vlow_1, true), (Vlow_1 ++ "-p"), true),
                    D1 = xar_mod_add_variant_field_defs(D0, Vlow_1, Fnames),
                    xar_mod_add_data_var_defs(D1, al_cdr(Variants));
                    false -> xar_mod_add_data_var_defs(Mdefs, al_cdr(Variants))
                end
            end
    end.

%% Register `<variant>-<field>` accessor names for one ADT variant in an inline module's definition
%% set.
xar_mod_add_variant_field_defs(Mdefs, Vlow, Fnames) ->
    case (Fnames =:= nil orelse Fnames =:= []) of
        true -> Mdefs;
        false ->
            Fn = string:lowercase(al_str(al_car(Fnames))),
            xar_mod_add_variant_field_defs(al_put(Mdefs, (Vlow ++ "-" ++ Fn), true), Vlow, al_cdr(Fnames))
    end.

%% Record an inline module's `(export ...)` symbols (or `*`/`:all` wildcard export) in the symbol
%% table.
xar_prescan_mod_exps(Args, Stbl, Mlow) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Stbl;
        false ->
            A = al_car(Args),
            case is_atom(A) of
                true ->
                    Low = string:lowercase(al_str(A)),
                    case al_truthy(xar_str_eq2(Low, "*", ":all")) of
                        true -> xar_prescan_mod_exps(al_cdr(Args), al_put(Stbl, ("__mod_exp_all_" ++ Mlow), true), Mlow);
                        false ->
                            Cur = maps:get(("__mod_exps_" ++ Mlow), Stbl, nil),
                            M1 = al_put(case (Cur =:= nil orelse Cur =:= []) of
    true -> #{};
    false -> Cur
end, Low, true),
                            xar_prescan_mod_exps(al_cdr(Args), al_put(Stbl, ("__mod_exps_" ++ Mlow), M1), Mlow)
                    end;
                false -> xar_prescan_mod_exps(al_cdr(Args), Stbl, Mlow)
            end
    end.

%% Add a lowercased value/function name to an inline module's `__mod_defs_<mod>` registry when inside
%% a module.
xar_mod_put_def(Stbl, ModPfx, SymLow) ->
    case (ModPfx =:= nil orelse ModPfx =:= []) of
        true -> Stbl;
        false ->
            Cur = maps:get(("__mod_defs_" ++ ModPfx), Stbl, nil),
            al_put(Stbl, ("__mod_defs_" ++ ModPfx), al_put(case (Cur =:= nil orelse Cur =:= []) of
    true -> #{};
    false -> Cur
end, SymLow, true))
    end.

%% Collect raw variant names of a `(data ...)` declaration in source order so renderers can emit
%% tag/class runtime dispatch checks across multi-impl trait forwarders.
xar_data_var_raws(Vs, Acc) ->
    case (not (is_list(Vs) andalso Vs =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            V = al_car(Vs),
            xar_data_var_raws(
                al_cdr(Vs),
                case is_atom(V) of
                    true -> al_cons(al_str(V), Acc);
                    false -> case ((is_list(V) andalso V =/= []) andalso is_atom(al_car(V))) of
                        true -> al_cons(al_str(al_car(V)), Acc);
                        false -> Acc
                    end
                end
            )
    end.

%% Register every variant of a `data` ADT in the symbol table with its fields, owning ADT, recursion
%% flags, and PascalCase base.
xar_prescan_data_variants(Tlow, Variants, Stbl, Cases, ModPfx) ->
    case (Variants =:= nil orelse Variants =:= []) of
        true -> Stbl;
        false ->
            V = al_car(Variants),
            case is_atom(V) of
                true -> Vraw = al_str(V),
                Vlow = string:lowercase(Vraw),
                Pbase = xar_pascal_base_for(Vraw, Cases),
                Key = case (ModPfx =:= nil orelse ModPfx =:= []) of
                    true -> Vlow;
                    false -> (ModPfx ++ "/" ++ Vlow)
                end,
                St00 = al_put(al_put(al_put(al_put(Stbl, Key, nil), ("__adt_" ++ Key), Tlow), ("__adt_self_" ++ Key), nil), ("__pascal_" ++ Key), Pbase),
                St0 = al_put(St00, (case (ModPfx =:= nil orelse ModPfx =:= []) of
    true -> "__top_type_";
    false -> "__mod_type_"
end ++ Key), true),
                xar_prescan_data_variants(Tlow, al_cdr(Variants), St0, Cases, ModPfx);
                false -> case ((is_list(V) andalso V =/= []) andalso is_atom(al_car(V))) of
                    true -> Vraw_1 = al_str(al_car(V)),
                    Vlow_1 = string:lowercase(Vraw_1),
                    Pbase_1 = xar_pascal_base_for(Vraw_1, Cases),
                    Fnames = xar_field_names_loop(al_cdr(V), nil),
                    Tkey = case (ModPfx =:= nil orelse ModPfx =:= []) of
                        true -> Tlow;
                        false -> (ModPfx ++ "/" ++ Tlow)
                    end,
                    Ttps = maps:get(("__type_tparams_" ++ Tkey), Stbl, nil),
                    Ttpset = case (Ttps =:= nil orelse Ttps =:= []) of
                        true -> nil;
                        false -> xar_tparam_strs_to_set(Ttps, #{})
                    end,
                    Ftys = xar_field_tys_loop(al_cdr(V), Ttpset, nil),
                    Sflags = xar_data_self_flags(al_cdr(V), Tlow, nil),
                    Key_1 = case (ModPfx =:= nil orelse ModPfx =:= []) of
                        true -> Vlow_1;
                        false -> (ModPfx ++ "/" ++ Vlow_1)
                    end,
                    St00_1 = al_put(al_put(al_put(al_put(al_put(Stbl, Key_1, Fnames), ("__ftys_" ++ Key_1), Ftys), ("__adt_" ++ Key_1), Tlow), ("__adt_self_" ++ Key_1), Sflags), ("__pascal_" ++ Key_1), Pbase_1),
                    St0_1 = al_put(St00_1, (case (ModPfx =:= nil orelse ModPfx =:= []) of
    true -> "__top_type_";
    false -> "__mod_type_"
end ++ Key_1), true),
                    xar_prescan_data_variants(Tlow, al_cdr(Variants), St0_1, Cases, ModPfx);
                    false -> xar_prescan_data_variants(Tlow, al_cdr(Variants), Stbl, Cases, ModPfx)
                end
            end
    end.

%% Extract the `(impl ...)` form from a prescanned impl record vector `#(form impl-mod aliases unqual)`.
xar_impl_rec_form(R) ->
    case (is_tuple(R) andalso element(1, R) =:= al_vec) of
        true -> al_at(R, 0);
        false -> R
    end.

%% Extract the enclosing inline module name (or `nil`) from a prescanned impl record.
xar_impl_rec_mod(R) ->
    case (is_tuple(R) andalso element(1, R) =:= al_vec) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% Extract the import-alias map from a prescanned impl record.
xar_impl_rec_al(R) ->
    case (is_tuple(R) andalso element(1, R) =:= al_vec) of
        true -> al_at(R, 2);
        false -> #{}
    end.

%% Extract the unqualified-import map from a prescanned impl record.
xar_impl_rec_uq(R) ->
    case (is_tuple(R) andalso element(1, R) =:= al_vec) of
        true -> al_at(R, 3);
        false -> #{}
    end.

%% Rebuild a scope env matching the module and import scope where impl record `r` was written.
xar_impl_rec_env(R, Env) ->
    al_vec([#{}, #{}, xar_env_kw(Env), xar_impl_rec_mod(R), xar_impl_rec_al(R), xar_impl_rec_uq(R)]).

%% Extract alias (`__al_*`) or unqualified-import (`__uq_*`) submaps from a prescan `mod-ctx` map.
% -spec xar_ctx_extract_pfx_loop(any(), any(), string(), integer(), any()) -> any().
xar_ctx_extract_pfx_loop(Ks, ModCtx, Pfx, Plen, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            xar_ctx_extract_pfx_loop(
                al_cdr(Ks),
                ModCtx,
                Pfx,
                Plen,
                case ((al_len(K) > Plen) andalso (al_sub(K, 0, Plen) =:= Pfx)) of
                    true -> al_put(Acc, al_sub(K, Plen, al_len(K)), maps:get(K, ModCtx, nil));
                    false -> Acc
                end
            )
    end.

%% Extract the alias map (`alias -> mod`) from a prescan `mod-ctx`.
xar_ctx_aliases(ModCtx) ->
    case (ModCtx =:= nil orelse ModCtx =:= []) of
        true -> #{};
        false -> xar_ctx_extract_pfx_loop(maps:keys(ModCtx), ModCtx, "__al_", 5, #{})
    end.

%% Extract the unqualified-import map (`sym -> mod`) from a prescan `mod-ctx`.
xar_ctx_unqual(ModCtx) ->
    case (ModCtx =:= nil orelse ModCtx =:= []) of
        true -> #{};
        false -> xar_ctx_extract_pfx_loop(maps:keys(ModCtx), ModCtx, "__uq_", 5, #{})
    end.

%% Resolve a surface trait name (`Ord`, `m/Ord`, `o/Ord`) to its canonical key (`"ord"` or `"m/ord"`).
% -spec xar_resolve_trait_key_raw(string(), any(), any(), any(), any()) -> string().
xar_resolve_trait_key_raw(Traw, Curmod, Aliases, Unqual, Stbl) ->
    N = al_len(Traw),
    Sl = xar_last_slash_loop(Traw, 0, N, -1),
    case ((Sl > 0) andalso (al_wrap((Sl + 1)) < N)) of
        true ->
            Pfx = string:lowercase(al_sub(Traw, 0, Sl)),
            Mem = string:lowercase(al_sub(Traw, al_wrap((Sl + 1)), N)),
            Tm = case (Aliases =:= nil orelse Aliases =:= []) of
                true -> Pfx;
                false -> al_map_get_or(Aliases, Pfx, Pfx)
            end,
            (Tm ++ "/" ++ Mem);
        false ->
            Low = string:lowercase(Traw),
            UqM = case (Unqual =:= nil orelse Unqual =:= []) of
                true -> nil;
                false -> maps:get(Low, Unqual, nil)
            end,
            case ((not (Curmod =:= nil orelse Curmod =:= [])) andalso
                (not (Stbl =:= nil orelse Stbl =:= [])) andalso
                maps:is_key(("__trait_" ++ Curmod ++ "/" ++ Low), Stbl)) of
                true -> (Curmod ++ "/" ++ Low);
                false -> case ((not (UqM =:= nil orelse UqM =:= [])) andalso
                    (not (Stbl =:= nil orelse Stbl =:= [])) andalso
                    maps:is_key(("__trait_" ++ UqM ++ "/" ++ Low), Stbl)) of
                    true -> (UqM ++ "/" ++ Low);
                    false -> case ((not (Stbl =:= nil orelse Stbl =:= [])) andalso maps:is_key(("__trait_" ++ Low), Stbl)) of
                        true -> Low;
                        false -> case ((not (UqM =:= nil orelse UqM =:= [])) andalso
                            (not (Stbl =:= nil orelse Stbl =:= [])) andalso
                            al_truthy(xar_inline_mod_p(UqM, Stbl))) of
                            true -> (UqM ++ "/" ++ Low);
                            false -> Low
                        end
                    end
                end
            end
    end.

%% Resolve a surface trait name in a rendering scope `env` to its canonical trait key.
% -spec xar_resolve_trait_key_env(string(), any(), any()) -> string().
xar_resolve_trait_key_env(Traw, Env, Stbl) ->
    case (Env =:= nil orelse Env =:= []) of
        true -> xar_resolve_trait_key_raw(Traw, nil, nil, nil, Stbl);
        false ->
            xar_resolve_trait_key_raw(
                Traw,
                xar_env_curmod(Env),
                xar_env_aliases(Env),
                xar_env_unqual(Env),
                Stbl
            )
    end.

%% Resolve a surface trait name in a prescan `mod-ctx` to its canonical trait key.
% -spec xar_resolve_trait_key_ctx(string(), any(), any()) -> string().
xar_resolve_trait_key_ctx(Traw, ModCtx, Stbl) ->
    case (ModCtx =:= nil orelse ModCtx =:= []) of
        true -> xar_resolve_trait_key_raw(Traw, nil, nil, nil, Stbl);
        false ->
            N = al_len(Traw),
            Sl = xar_last_slash_loop(Traw, 0, N, -1),
            case ((Sl > 0) andalso (al_wrap((Sl + 1)) < N)) of
                true ->
                    Pfx = string:lowercase(al_sub(Traw, 0, Sl)),
                    Mem = string:lowercase(al_sub(Traw, al_wrap((Sl + 1)), N)),
                    Tm = al_map_get_or(ModCtx, ("__al_" ++ Pfx), Pfx),
                    (Tm ++ "/" ++ Mem);
                false ->
                    Low = string:lowercase(Traw),
                    Cm = maps:get("__curmod", ModCtx, nil),
                    UqM = maps:get(("__uq_" ++ Low), ModCtx, nil),
                    case ((not (Cm =:= nil orelse Cm =:= [])) andalso
                        (not (Stbl =:= nil orelse Stbl =:= [])) andalso
                        maps:is_key(("__trait_" ++ Cm ++ "/" ++ Low), Stbl)) of
                        true -> (Cm ++ "/" ++ Low);
                        false -> case ((not (UqM =:= nil orelse UqM =:= [])) andalso
                            (not (Stbl =:= nil orelse Stbl =:= [])) andalso
                            maps:is_key(("__trait_" ++ UqM ++ "/" ++ Low), Stbl)) of
                            true -> (UqM ++ "/" ++ Low);
                            false -> case ((not (Stbl =:= nil orelse Stbl =:= [])) andalso maps:is_key(("__trait_" ++ Low), Stbl)) of
                                true -> Low;
                                false -> case ((not (UqM =:= nil orelse UqM =:= [])) andalso
                                    (not (Stbl =:= nil orelse Stbl =:= [])) andalso
                                    al_truthy(xar_inline_mod_p(UqM, Stbl))) of
                                    true -> (UqM ++ "/" ++ Low);
                                    false -> Low
                                end
                            end
                        end
                    end
            end
    end.

%% Resolve a surface method call head (`cmp`, `m/cmp`, `o/cmp`) in `env` to `(values canonical-trait-key bare-method-low)`.
% -spec xar_method_trait_in(string(), any(), any()) -> any().
xar_method_trait_in(Raw, Env, Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> {values, nil, string:lowercase(Raw)};
        false ->
            N = al_len(Raw),
            Sl = case ((Raw =:= "/") orelse (Raw =:= "fx/") orelse (Raw =:= "f64/")) of
                true -> -1;
                false -> xar_last_slash_loop(Raw, 0, N, -1)
            end,
            case ((Sl > 0) andalso (al_wrap((Sl + 1)) < N)) of
                true ->
                    Pfx = string:lowercase(al_sub(Raw, 0, Sl)),
                    Mem = string:lowercase(al_sub(Raw, al_wrap((Sl + 1)), N)),
                    Al = case (Env =:= nil orelse Env =:= []) of
                        true -> nil;
                        false -> xar_env_aliases(Env)
                    end,
                    Tm = case (Al =:= nil orelse Al =:= []) of
                        true -> Pfx;
                        false -> al_map_get_or(Al, Pfx, Pfx)
                    end,
                    {values, maps:get(("__trait_of_" ++ Tm ++ "/" ++ Mem), Stbl, nil), Mem};
                false ->
                    Low = string:lowercase(Raw),
                    Cm = case (Env =:= nil orelse Env =:= []) of
                        true -> nil;
                        false -> xar_env_curmod(Env)
                    end,
                    Uq = case (Env =:= nil orelse Env =:= []) of
                        true -> nil;
                        false -> xar_env_unqual(Env)
                    end,
                    Tm_1 = case (Uq =:= nil orelse Uq =:= []) of
                        true -> nil;
                        false -> maps:get(Low, Uq, nil)
                    end,
                    HitCm = case (Cm =:= nil orelse Cm =:= []) of
                        true -> nil;
                        false -> maps:get(("__trait_of_" ++ Cm ++ "/" ++ Low), Stbl, nil)
                    end,
                    HitUq = case (Tm_1 =:= nil orelse Tm_1 =:= []) of
                        true -> nil;
                        false -> maps:get(("__trait_of_" ++ Tm_1 ++ "/" ++ Low), Stbl, nil)
                    end,
                    case (not (HitCm =:= nil orelse HitCm =:= [])) of
                        true -> {values, HitCm, Low};
                        false -> case (not (HitUq =:= nil orelse HitUq =:= [])) of
                            true -> {values, HitUq, Low};
                            false -> {values, maps:get(("__trait_of_" ++ Low), Stbl, nil), Low}
                        end
                    end
            end
    end.

%% Record each trait method's owning canonical trait key, module def entry, and lowercased name list.
% -spec xar_prescan_trait_methods(string(), any(), any(), any(), any()) -> any().
xar_prescan_trait_methods(Tkey, ModPfx, Ms, Stbl, Macc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> al_put(Stbl, ("__trait_methods_" ++ Tkey), lists:reverse(Macc));
        false ->
            Mlow = string:lowercase(al_str(al_car(al_car(Ms)))),
            Mkey = case (ModPfx =:= nil orelse ModPfx =:= []) of
                true -> Mlow;
                false -> (ModPfx ++ "/" ++ Mlow)
            end,
            K = ("__trait_of_" ++ Mkey),
            S1 = case maps:is_key(K, Stbl) of
                true -> Stbl;
                false -> al_put(Stbl, K, Tkey)
            end,
            S2 = xar_mod_put_def(S1, ModPfx, Mlow),
            xar_prescan_trait_methods(Tkey, ModPfx, al_cdr(Ms), S2, al_cons(Mlow, Macc))
    end.

%% Register a Wave-T9C `trait` declaration under its canonical key (`ord` or `m/ord`), its PascalCase
%% base, its method index, and its enclosing module's definition table.
xar_prescan_trait(F, Stbl, Cases, ModPfx) ->
    {values, Traw, _Tv} = xar_trait_hdr(F),
    Tlow = string:lowercase(Traw),
    Tkey = case (ModPfx =:= nil orelse ModPfx =:= []) of
        true -> Tlow;
        false -> (ModPfx ++ "/" ++ Tlow)
    end,
    S0 = al_put(al_put(al_put(al_put(xar_mod_put_def(Stbl, ModPfx, Tlow), ("__trait_" ++ Tkey), F), ("__trait_pascal_" ++ Tkey), xar_pascal_base_for(Traw, Cases)), "__has_traits", true), "__has_trait_decl", true),
    Syn = xar_trait_synth_names(F),
    S1 = case (Syn =:= nil orelse Syn =:= []) of
        true -> S0;
        false -> al_put(S0, "__synth_defs", xar_rev_set_add(Syn, al_map_get_or(S0, "__synth_defs", #{})))
    end,
    xar_prescan_trait_methods(Tkey, ModPfx, xar_trait_methods(F), S1, nil).

%% Add every string of a list to a set map, the shape `__synth_defs` keeps its names in.
% local
xar_rev_set_add(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xar_rev_set_add(al_cdr(Xs), al_put(M, al_car(Xs), true))
    end.

%% Add a list of lowercased method names into an inline module's export map `exps`.
xar_put_exp_list(Ms, Exps) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> Exps;
        false -> xar_put_exp_list(al_cdr(Ms), al_put(Exps, al_car(Ms), true))
    end.

%% Extend `__mod_exps_<mpfx>` with the methods of every exported trait declared in `mpfx`, matching
%% the compiler rule that `(export Ord)` exports `Ord`'s methods with it.
% -spec xar_prescan_expand_trait_exps_loop(any(), string(), any(), any()) -> any().
xar_prescan_expand_trait_exps_loop(Ks, Mpfx, Stbl, Exps) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Exps;
        false ->
            Ms = maps:get(("__trait_methods_" ++ Mpfx ++ "/" ++ al_car(Ks)), Stbl, nil),
            xar_prescan_expand_trait_exps_loop(
                al_cdr(Ks),
                Mpfx,
                Stbl,
                case (Ms =:= nil orelse Ms =:= []) of
                    true -> Exps;
                    false -> xar_put_exp_list(Ms, Exps)
                end
            )
    end.

%% Apply trait-method export expansion to `__mod_exps_<mpfx>` after a module body finishes Pass 1.
% -spec xar_prescan_expand_trait_exps(any(), string()) -> any().
xar_prescan_expand_trait_exps(Stbl, Mpfx) ->
    Exps = maps:get(("__mod_exps_" ++ Mpfx), Stbl, nil),
    case (Exps =:= nil orelse Exps =:= []) of
        true -> Stbl;
        false -> al_put(Stbl, ("__mod_exps_" ++ Mpfx), xar_prescan_expand_trait_exps_loop(maps:keys(Exps), Mpfx, Stbl, Exps))
    end.

%% Register the per-impl function names an impl expands into, so module-scope resolution and name
%% mangling treat them exactly like hand-written top-level definitions.
xar_prescan_impl_names(Ds, Stbl, ModPfx) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Stbl;
        false ->
            {values, _Fs, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(al_car(Ds)))),
            xar_prescan_impl_names(al_cdr(Ds), xar_mod_put_def(Stbl, ModPfx, string:lowercase(Fraw)), ModPfx)
    end.

%% Append one `impl` record (carrying its source module and import context) to its canonical trait's
%% implementation list, mark the synthesized default stubs it inherits, and register its expanded
%% member names in `mod-pfx`.
xar_prescan_impl_ctx(F, Stbl, ModCtx, ModPfx) ->
    {values, Traw, Ty} = xar_impl_hdr(F),
    Tkey = xar_resolve_trait_key_ctx(Traw, ModCtx, Stbl),
    K = ("__impls_" ++ Tkey),
    Prev = al_map_get_or(Stbl, K, nil),
    Rec = al_vec([F, ModPfx, xar_ctx_aliases(ModCtx), xar_ctx_unqual(ModCtx)]),
    S0 = al_put(al_put(Stbl, K, xar_append_fast(Prev, [Rec])), "__has_traits", true),
    S1 = xar_mark_stub_defs(xar_impl_default_stub_lows(F), xar_impl_base_raw_in(Tkey, ModPfx, Ty), S0),
    xar_prescan_impl_names(xar_impl_renamed_members_in(F, Tkey, ModPfx), S1, ModPfx).

%% Record the expanded names of an impl's synthesized default stubs (`ord-i64-le`) under
%% `__stub_def_<name>`, so annotations can leave them out.
% local
% -spec xar_mark_stub_defs(any(), string(), any()) -> any().
xar_mark_stub_defs(Lows, Base, Stbl) ->
    case (Lows =:= nil orelse Lows =:= []) of
        true -> Stbl;
        false ->
            xar_mark_stub_defs(
                al_cdr(Lows),
                Base,
                al_put(Stbl, ("__stub_def_" ++ Base ++ "-" ++ al_car(Lows)), true)
            )
    end.

%% Trait declaration form registered under a canonical trait key (`"ord"` or `"m/ord"`), or `nil`.
xar_trait_form_of(Tkey, Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get(("__trait_" ++ Tkey), Stbl, nil)
    end.

%% Impl records `#(form impl-mod aliases unqual)` registered for a canonical trait key, in source order.
xar_trait_impl_recs(Tkey, Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> al_map_get_or(Stbl, ("__impls_" ++ Tkey), nil)
    end.

%% Impl AST forms registered for a canonical trait key, in source order.
xar_trait_impls(Tkey, Stbl) ->
    xar_map_list(xar_trait_impl_recs(Tkey, Stbl), fun(R) -> xar_impl_rec_form(R) end).

%% True when `(f, impl-mod)` is the last registered impl record in `recs`.
% -spec xar_impl_is_last_rec_p(any(), any(), any()) -> boolean().
xar_impl_is_last_rec_p(F, ImplMod, Recs) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> true;
        false -> case al_null(al_cdr(Recs)) of
            true -> ((F =:= xar_impl_rec_form(al_car(Recs))) andalso (ImplMod =:= xar_impl_rec_mod(al_car(Recs))));
            false -> xar_impl_is_last_rec_p(F, ImplMod, al_cdr(Recs))
        end
    end.

%% Accept a `struct`/`type`/`data` header that is a bare name symbol or a `(Name tparam ...)` list.
% local
% -spec xar_core_m_type_hdr_p(any()) -> boolean().
xar_core_m_type_hdr_p(Hdr) ->
    (is_atom(Hdr) orelse ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr)))).

%% True when `(f, impl-mod)` is the last impl record in `recs` that belongs to module `want-mod`.
% -spec xar_impl_is_last_in_mod_p(any(), any(), any(), any()) -> boolean().
xar_impl_is_last_in_mod_p(F, ImplMod, WantMod, Recs) ->
    InMod = xar_filter(Recs, fun(R) -> (xar_impl_rec_mod(R) =:= WantMod) end),
    case (not (InMod =:= nil orelse InMod =:= [])) of
        true ->
            xar_impl_is_last_rec_p(F, ImplMod, InMod);
        false -> nil
    end.

%% True when `recs` contains at least one impl record written inside `want-mod`.
% -spec xar_trait_has_impl_in_mod_p(any(), any()) -> boolean().
xar_trait_has_impl_in_mod_p(WantMod, Recs) ->
    (not al_null(xar_filter(Recs, fun(R) -> (xar_impl_rec_mod(R) =:= WantMod) end))).

%% Lowercased canonical trait key declaring a method key (`"cmp"` or `"m/cmp"`), or `nil`.
xar_method_trait(Mkey, Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get(("__trait_of_" ++ Mkey), Stbl, nil)
    end.

%% True when a trait `tkey` may own the monomorphic forwarder of method `mlow` in its declaring module:
%% that module must not define `mlow` as an ordinary function, and no earlier trait in that module
%% may declare the same method.
% -spec xar_trait_owns_method_p(string(), string(), any()) -> boolean().
xar_trait_owns_method_p(Tkey, Mlow, Stbl) ->
    Tmod = xar_key_mod(Tkey),
    Mkey = case (Tmod =:= nil orelse Tmod =:= []) of
        true -> Mlow;
        false -> (Tmod ++ "/" ++ Mlow)
    end,
    case (not maps:is_key(("__def_name_" ++ Mkey), Stbl)) of
        true ->
            begin
                Owner = xar_method_trait(Mkey, Stbl),
                ((Owner =:= nil orelse Owner =:= []) orelse (Owner =:= Tkey))
            end;
        false -> nil
    end.

%% Rendered trait name for a target identifier namespace, honoring module qualification in Py/JS
%% (`M__Ord`), TS (`Ord` / `m.Ord`), and Rust (`Ord` / `crate::m::Ord` / `crate::Ord`).
% -spec xar_trait_pascal_in(string(), any(), any(), any(), string()) -> string().
xar_trait_pascal_in(Traw, Env, Stbl, Kw, Lang) ->
    Tkey = xar_resolve_trait_key_env(Traw, Env, Stbl),
    Tmod = xar_key_mod(Tkey),
    Tbase = xar_key_base(Tkey),
    Hit = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get(("__trait_pascal_" ++ Tkey), Stbl, nil)
    end,
    Pbase = xar_fix_ident_head(
        case (Hit =:= nil orelse Hit =:= []) of
            true -> xar_pascal_loop(Tbase, 0, al_len(Tbase), true, nil);
            false -> Hit
        end,
        Kw
    ),
    Cm = case (Env =:= nil orelse Env =:= []) of
        true -> nil;
        false -> xar_env_curmod(Env)
    end,
    case ((Tmod =:= nil orelse Tmod =:= []) andalso
        (Lang =:= "rust") andalso
        (not (Cm =:= nil orelse Cm =:= []))) of
        true -> ("crate::" ++ Pbase);
        false -> case (Tmod =:= nil orelse Tmod =:= []) of
            true -> Pbase;
            false -> case al_truthy(xar_str_eq2(Lang, "py", "js")) of
                true -> xar_fix_ident_head((xar_mod_pascal_pfx(Tmod, Kw) ++ "__" ++ Pbase), Kw);
                false -> case (Lang =:= "ts") of
                    true -> case (Cm =:= Tmod) of
                        true -> Pbase;
                        false -> (xar_fmt_mod_path(Tmod, "ts", Kw) ++ "." ++ Pbase)
                    end;
                    false -> case (Lang =:= "rust") of
                        true -> case (Cm =:= Tmod) of
                            true -> Pbase;
                            false -> ("crate::" ++ xar_fmt_mod_path(Tmod, "rust", Kw) ++ "::" ++ Pbase)
                        end;
                        false -> Pbase
                    end
                end
            end
        end
    end.

%% Rendered trait name without module scope (falls back to raw spelling for external traits).
% -spec xar_trait_pascal(any(), any(), any()) -> string().
xar_trait_pascal(Traw, Stbl, Kw) ->
    Tlow = string:lowercase(Traw),
    Hit = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get(("__trait_pascal_" ++ Tlow), Stbl, nil)
    end,
    xar_fix_ident_head(
        case (Hit =:= nil orelse Hit =:= []) of
            true -> xar_pascal_loop(Traw, 0, al_len(Traw), true, nil);
            false -> Hit
        end,
        Kw
    ).

%% First pre-scan pass registering inline modules, exports, defs, `struct`/`data` headers, type
%% parameters, and ADT variants.
xar_prescan_type_hdrs_loop(Forms, Stbl, Cases, ModPfx) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Stbl;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_prescan_type_hdrs_loop(Rem, Stbl, Cases, ModPfx);
                false ->
                    Hn = al_str(al_car(F)),
                    case ((Hn =:= "module") andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> Mpfx = string:lowercase(al_str(al_car(al_cdr(F)))),
                        Mroot = al_car(xar_split_dot_loop(Mpfx, 0, al_len(Mpfx), 0, nil)),
                        S0 = al_put(al_put(Stbl, ("__inline_mod_" ++ Mpfx), true), ("__inline_mod_root_" ++ Mroot), true),
                        S1 = xar_prescan_type_hdrs_loop(al_cdr(al_cdr(F)), S0, Cases, Mpfx),
                        S2 = xar_prescan_expand_trait_exps(S1, Mpfx),
                        xar_prescan_type_hdrs_loop(Rem, S2, Cases, ModPfx);
                        false -> case ((Hn =:= "export") andalso (not (ModPfx =:= nil orelse ModPfx =:= []))) of
                            true -> xar_prescan_type_hdrs_loop(Rem, xar_prescan_mod_exps(al_cdr(F), Stbl, ModPfx), Cases, ModPfx);
                            false -> case al_truthy(xar_trait_form_p(F)) of
                                true -> xar_prescan_type_hdrs_loop(Rem, xar_prescan_trait(F, Stbl, Cases, ModPfx), Cases, ModPfx);
                                false -> case al_truthy(xar_impl_form_p(F)) of
                                    true -> xar_prescan_type_hdrs_loop(Rem, al_put(Stbl, "__has_traits", true), Cases, ModPfx);
                                    false -> case (((Hn =:= "defun") orelse (Hn =:= "defun-local") orelse (Hn =:= "def") orelse (Hn =:= "def-")) andalso
                                        al_pairp(al_cdr(F)) andalso
                                        al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) of
                                        true -> {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                                        Low = string:lowercase(Fraw),
                                        Dkey = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                            true -> Low;
                                            false -> (ModPfx ++ "/" ++ Low)
                                        end,
                                        xar_prescan_type_hdrs_loop(
                                            Rem,
                                            al_put(xar_mod_put_def(Stbl, ModPfx, Low), ("__def_name_" ++ Dkey), true),
                                            Cases,
                                            ModPfx
                                        );
                                        false -> case ((Hn =:= "type") andalso
                                            al_pairp(al_cdr(F)) andalso
                                            al_pairp(al_cdr(al_cdr(F))) andalso
                                            al_truthy(xar_core_m_type_hdr_p(al_car(al_cdr(F))))) of
                                            true -> {values, _Tsym, Traw, Tps} = xar_split_type_hdr(al_car(al_cdr(F))),
                                            Tlow = string:lowercase(Traw),
                                            Tpbase = xar_pascal_base_for(Traw, Cases),
                                            Key = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                                true -> Tlow;
                                                false -> (ModPfx ++ "/" ++ Tlow)
                                            end,
                                            St00 = al_put(al_put(al_put(Stbl, ("__type_" ++ Key), true), ("__pascal_" ++ Key), Tpbase), "__has_type_alias", true),
                                            St0a = al_put(St00, (case (ModPfx =:= nil orelse ModPfx =:= []) of
    true -> "__top_type_";
    false -> "__mod_type_"
end ++ Key), true),
                                            St0 = case (Tps =:= nil orelse Tps =:= []) of
                                                true -> al_put(St0a, ("__type_target_" ++ Key), al_car(al_cdr(al_cdr(F))));
                                                false -> St0a
                                            end,
                                            St1 = case (Tps =:= nil orelse Tps =:= []) of
                                                true -> St0;
                                                false -> al_put(St0, ("__type_tparams_" ++ Key), Tps)
                                            end,
                                            St2 = xar_mod_put_def(St1, ModPfx, Tlow),
                                            xar_prescan_type_hdrs_loop(Rem, St2, Cases, ModPfx);
                                            false -> case (al_truthy(xar_str_eq2(Hn, "defstruct", "struct")) andalso
                                                al_pairp(al_cdr(F)) andalso
                                                al_truthy(xar_core_m_type_hdr_p(al_car(al_cdr(F))))) of
                                                true -> {values, _Ssym, Sname, Tps_1} = xar_split_type_hdr(al_car(al_cdr(F))),
                                                Slow = string:lowercase(Sname),
                                                Pbase = xar_pascal_base_for(Sname, Cases),
                                                Key_1 = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                                    true -> Slow;
                                                    false -> (ModPfx ++ "/" ++ Slow)
                                                end,
                                                St00_1 = al_put(al_put(al_put(Stbl, ("__type_" ++ Key_1), true), ("__is_struct_" ++ Key_1), true), ("__pascal_" ++ Key_1), Pbase),
                                                St0_1 = al_put(St00_1, (case (ModPfx =:= nil orelse ModPfx =:= []) of
    true -> "__top_type_";
    false -> "__mod_type_"
end ++ Key_1), true),
                                                St1_1 = case (Tps_1 =:= nil orelse Tps_1 =:= []) of
                                                    true -> St0_1;
                                                    false -> xar_add_tparams_map(Tps_1, al_put(St0_1, ("__type_tparams_" ++ Key_1), Tps_1))
                                                end,
                                                St2_1 = xar_mod_put_def(
                                                    xar_mod_put_def(xar_mod_put_def(St1_1, ModPfx, Slow), ModPfx, ("make-" ++ Slow)),
                                                    ModPfx,
                                                    (Slow ++ "-p")
                                                ),
                                                xar_prescan_type_hdrs_loop(Rem, St2_1, Cases, ModPfx);
                                                false -> case ((Hn =:= "data") andalso
                                                    al_pairp(al_cdr(F)) andalso
                                                    al_truthy(xar_core_m_type_hdr_p(al_car(al_cdr(F))))) of
                                                    true -> {values, _Tsym_1, Traw_1, Tps_2} = xar_split_type_hdr(al_car(al_cdr(F))),
                                                    Tlow_1 = string:lowercase(Traw_1),
                                                    Tpbase_1 = xar_pascal_base_for(Traw_1, Cases),
                                                    Dtag = xar_data_pick_dtag(al_cdr(al_cdr(F))),
                                                    Vraws = xar_data_var_raws(al_cdr(al_cdr(F)), nil),
                                                    Key_2 = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                                        true -> Tlow_1;
                                                        false -> (ModPfx ++ "/" ++ Tlow_1)
                                                    end,
                                                    St00_2 = al_put(al_put(al_put(al_put(Stbl, ("__type_" ++ Key_2), true), ("__adt_dtag_" ++ Key_2), Dtag), ("__adt_vraws_" ++ Key_2), Vraws), ("__pascal_" ++ Key_2), Tpbase_1),
                                                    St0_2 = al_put(St00_2, (case (ModPfx =:= nil orelse ModPfx =:= []) of
    true -> "__top_type_";
    false -> "__mod_type_"
end ++ Key_2), true),
                                                    St1_2 = case (Tps_2 =:= nil orelse Tps_2 =:= []) of
                                                        true -> St0_2;
                                                        false -> xar_add_tparams_map(Tps_2, al_put(St0_2, ("__type_tparams_" ++ Key_2), Tps_2))
                                                    end,
                                                    St2_2 = xar_mod_put_def(xar_mod_put_def(St1_2, ModPfx, Tlow_1), ModPfx, (Tlow_1 ++ "-p")),
                                                    Md0 = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                                        true -> #{};
                                                        false -> al_map_get_or(St2_2, ("__mod_defs_" ++ ModPfx), #{})
                                                    end,
                                                    Md1 = xar_mod_add_data_var_defs(Md0, al_cdr(al_cdr(F))),
                                                    St3 = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                                        true -> St2_2;
                                                        false -> al_put(St2_2, ("__mod_defs_" ++ ModPfx), Md1)
                                                    end,
                                                    St4 = xar_prescan_data_variants(Tlow_1, al_cdr(al_cdr(F)), St3, Cases, ModPfx),
                                                    xar_prescan_type_hdrs_loop(Rem, al_put(St4, "__has_adt", true), Cases, ModPfx);
                                                    false -> xar_prescan_type_hdrs_loop(Rem, Stbl, Cases, ModPfx)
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

%% Create a module-resolution context map seeded with the current inline module name (if any).
xar_mod_ctx_empty(Curmod) ->
    case (Curmod =:= nil orelse Curmod =:= []) of
        true -> #{};
        false -> al_put(#{}, "__curmod", Curmod)
    end.

%% Bind explicitly listed `:only` imported symbols to their source module in a pre-scan module
%% context.
xar_mod_ctx_add_only(Ctx, Tm, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Ctx;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xar_mod_ctx_add_only(
                al_put(Ctx, ("__uq_" ++ string:lowercase(al_str(al_car(Xs)))), Tm),
                Tm,
                al_cdr(Xs)
            );
            false -> Ctx
        end
    end.

%% Bind all exported or defined symbols of an imported inline module into a pre-scan module context.
xar_mod_ctx_add_all_mod(Ctx, Tm, Mdefs) ->
    case (Mdefs =:= nil orelse Mdefs =:= []) of
        true -> Ctx;
        false -> xar_mod_ctx_add_only_keys(Ctx, Tm, maps:keys(Mdefs))
    end.

%% Tail-recursively register a list of lowercased member keys as unqualified imports from a target
%% module.
xar_mod_ctx_add_only_keys(Ctx, Tm, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Ctx;
        false -> xar_mod_ctx_add_only_keys(al_put(Ctx, ("__uq_" ++ al_car(Ks)), Tm), Tm, al_cdr(Ks))
    end.

%% Update a pre-scan module context with an `(import ...)` form's alias (`:as`), `:only` filter, or
%% whole-module exports.
xar_mod_ctx_apply_import(Ctx, F, Stbl) ->
    case (not (al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F))))) of
        true -> Ctx;
        false ->
            Tm = string:lowercase(al_str(al_car(al_cdr(F)))),
            {values, HasAl, Alias, HasOn, Onlys} = xar_parse_import_opts(al_cdr(al_cdr(F)), nil, nil, nil, nil),
            Apfx = case al_truthy(HasAl) of
                true -> string:lowercase(al_str(Alias));
                false -> Tm
            end,
            C1 = al_put(Ctx, ("__al_" ++ Apfx), Tm),
            case al_truthy(HasAl) of
                true -> C1;
                false -> case (al_truthy(HasOn) andalso al_truthy(xar_proper_list_p(Onlys))) of
                    true -> xar_mod_ctx_add_only(C1, Tm, Onlys);
                    false -> Exps = case (Stbl =:= nil orelse Stbl =:= []) of
                        true -> nil;
                        false -> maps:get(("__mod_exps_" ++ Tm), Stbl, nil)
                    end,
                    case (not (Exps =:= nil orelse Exps =:= [])) of
                        true -> xar_mod_ctx_add_all_mod(C1, Tm, Exps);
                        false ->
                            xar_mod_ctx_add_all_mod(
                                C1,
                                Tm,
                                case (Stbl =:= nil orelse Stbl =:= []) of
                                    true -> nil;
                                    false -> maps:get(("__mod_defs_" ++ Tm), Stbl, nil)
                                end
                            )
                    end
                end
            end
    end.

%% Second pre-scan pass resolving `struct` field lists (now that all type headers are known) and
%% registering struct accessors.
xar_prescan_type_fields_loop(Forms, Stbl, ModCtx, ModPfx) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Stbl;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_prescan_type_fields_loop(Rem, Stbl, ModCtx, ModPfx);
                false ->
                    Hn = al_str(al_car(F)),
                    case ((Hn =:= "module") andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> Mpfx = string:lowercase(al_str(al_car(al_cdr(F)))),
                        S1 = xar_prescan_type_fields_loop(al_cdr(al_cdr(F)), Stbl, xar_mod_ctx_empty(Mpfx), Mpfx),
                        xar_prescan_type_fields_loop(Rem, S1, ModCtx, ModPfx);
                        false -> case (Hn =:= "import") of
                            true -> xar_prescan_type_fields_loop(Rem, Stbl, xar_mod_ctx_apply_import(ModCtx, F, Stbl), ModPfx);
                            false -> case al_truthy(xar_impl_form_p(F)) of
                                true -> xar_prescan_type_fields_loop(Rem, xar_prescan_impl_ctx(F, Stbl, ModCtx, ModPfx), ModCtx, ModPfx);
                                false -> case (al_truthy(xar_str_eq2(Hn, "defstruct", "struct")) andalso
                                    al_pairp(al_cdr(F)) andalso
                                    al_truthy(xar_core_m_type_hdr_p(al_car(al_cdr(F))))) of
                                    true -> {values, _Ssym, Sname, Tps} = xar_split_type_hdr(al_car(al_cdr(F))),
                                    Slow = string:lowercase(Sname),
                                    Tpset = xar_tparam_strs_to_set(xar_value_tparams(Tps), #{}),
                                    StblTp = xar_stbl_with_hdr_params(Stbl, Tpset, Tps),
                                    Fields = xar_struct_fields_ctx(F, StblTp, Tpset, ModCtx),
                                    Fnames = xar_field_names_loop(Fields, nil),
                                    Ftys = xar_field_tys_loop(Fields, Tpset, nil),
                                    St0 = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                        true -> al_put(al_put(al_put(Stbl, Sname, Fnames), Slow, Fnames), ("__ftys_" ++ Slow), Ftys);
                                        false ->
                                            Qlow = (ModPfx ++ "/" ++ Slow),
                                            Md0 = al_map_get_or(Stbl, ("__mod_defs_" ++ ModPfx), #{}),
                                            al_put(al_put(al_put(al_put(Stbl, (ModPfx ++ "/" ++ Sname), Fnames), Qlow, Fnames), ("__ftys_" ++ Qlow), Ftys), ("__mod_defs_" ++ ModPfx), xar_mod_add_struct_def_names(Md0, Slow, Fnames))
                                    end,
                                    xar_prescan_type_fields_loop(Rem, St0, ModCtx, ModPfx);
                                    false -> xar_prescan_type_fields_loop(Rem, Stbl, ModCtx, ModPfx)
                                end
                            end
                        end
                    end
            end
    end.

%% Extract refinement predicate expressions from typed function parameters so effect pre-scanning
%% inspects them too.
xar_prescan_param_preds(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Ps) andalso Ps =/= []) of
            true -> {values, _Sym, _Ht, _Ty, Hp, Pred} = xar_split_typed_param(al_car(Ps)),
            xar_prescan_param_preds(
                al_cdr(Ps),
                case al_truthy(Hp) of
                    true -> al_cons(Pred, Acc);
                    false -> Acc
                end
            );
            false -> lists:reverse(Acc)
        end
    end.

%% Third pre-scan pass counting functions, types, effectful definitions, and effectful primitives
%% across top-level and module bodies.
xar_prescan_top_loop_mod(Forms, Df, St, Ef, Sx, Jt, Sp, Pm, Io, Stbl, Cases, ModCtx, ModPfx) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_vec([Df, St, Ef, Sx, Jt, Sp, Pm, Stbl, Io]);
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not (is_list(F) andalso F =/= [])) of
                true -> xar_prescan_top_loop_mod(Rem, Df, St, Ef, Sx, Jt, Sp, Pm, Io, Stbl, Cases, ModCtx, ModPfx);
                false ->
                    Hd = al_car(F),
                    case (not is_atom(Hd)) of
                        true ->
                            {values, Nsx, Njt, Nsp, Npm, Nio} = xar_prescan_expr_loop([F], Sx, Jt, Sp, Pm, Io),
                            xar_prescan_top_loop_mod(Rem, Df, St, Ef, Nsx, Njt, Nsp, Npm, Nio, Stbl, Cases, ModCtx, ModPfx);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "module") andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F)))) of
                                true -> Mpfx = string:lowercase(al_str(al_car(al_cdr(F)))),
                                Mres = xar_prescan_top_loop_mod(
                                    al_cdr(al_cdr(F)),
                                    Df,
                                    St,
                                    Ef,
                                    Sx,
                                    Jt,
                                    Sp,
                                    Pm,
                                    Io,
                                    Stbl,
                                    Cases,
                                    xar_mod_ctx_empty(Mpfx),
                                    Mpfx
                                ),
                                xar_core_m_prescan_resume(Rem, Mres, Cases, ModCtx, ModPfx);
                                false -> case (Hn =:= "import") of
                                    true -> xar_prescan_top_loop_mod(
                                        Rem,
                                        Df,
                                        St,
                                        Ef,
                                        Sx,
                                        Jt,
                                        Sp,
                                        Pm,
                                        Io,
                                        Stbl,
                                        Cases,
                                        xar_mod_ctx_apply_import(ModCtx, F, Stbl),
                                        ModPfx
                                    );
                                    false -> case (Hn =:= "export") of
                                        true -> xar_prescan_top_loop_mod(Rem, Df, St, Ef, Sx, Jt, Sp, Pm, Io, Stbl, Cases, ModCtx, ModPfx);
                                        false -> case al_truthy(xar_trait_form_p(F)) of
                                            true -> xar_prescan_top_loop_mod(Rem, Df, St, Ef, Sx, Jt, Sp, Pm, Io, Stbl, Cases, ModCtx, ModPfx);
                                            false -> case al_truthy(xar_impl_form_p(F)) of
                                                true -> {values, Traw, _Ty} = xar_impl_hdr(F),
                                                Tkey = xar_resolve_trait_key_ctx(Traw, ModCtx, Stbl),
                                                Mres_1 = xar_prescan_top_loop_mod(
                                                    xar_impl_renamed_members_in(F, Tkey, ModPfx),
                                                    Df,
                                                    St,
                                                    Ef,
                                                    Sx,
                                                    Jt,
                                                    Sp,
                                                    Pm,
                                                    Io,
                                                    Stbl,
                                                    Cases,
                                                    ModCtx,
                                                    ModPfx
                                                ),
                                                xar_core_m_prescan_resume(Rem, Mres_1, Cases, ModCtx, ModPfx);
                                                false -> case ((Hn =:= "defun") orelse (Hn =:= "defun-local") orelse (Hn =:= "def") orelse (Hn =:= "def-")) of
                                                    true -> Tps0 = case (al_pairp(al_cdr(F)) andalso al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) of
                                                        true ->
                                                            {values, _Fs, _Fr, Ts} = xar_split_fn_hdr(al_car(al_cdr(F))),
                                                            Ts;
                                                        false -> nil
                                                    end,
                                                    {values, Tps, Evars} = xar_partition_tparams(Tps0),
                                                    Tpset = case (Tps =:= nil orelse Tps =:= []) of
                                                        true -> nil;
                                                        false -> xar_tparam_strs_to_set(Tps, #{})
                                                    end,
                                                    Evset = case (Evars =:= nil orelse Evars =:= []) of
                                                        true -> nil;
                                                        false -> xar_tparam_strs_to_set(Evars, #{})
                                                    end,
                                                    Rest = case (al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F)))) of
                                                        true -> al_cdr(al_cdr(al_cdr(F)));
                                                        false -> nil
                                                    end,
                                                    Ppreds = case (al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F)))) of
                                                        true -> xar_prescan_param_preds(al_car(al_cdr(al_cdr(F))), nil);
                                                        false -> nil
                                                    end,
                                                    {values, Hr, Rty, Hc, Cs, Reqs, Ens, Decs, Body} = xar_split_defun_parts_ev(Rest, Evset),
                                                    {values, _Rbase, Hrp, Rpred} = case al_truthy(Hr) of
                                                        true -> xar_split_ret_refinement_tp(Rty, Stbl, Tpset, ModCtx);
                                                        false -> {values, nil, nil, nil}
                                                    end,
                                                    E0 = xar_push_list_rev(
                                                        Ppreds,
                                                        xar_push_list_rev(
                                                            Reqs,
                                                            xar_push_list_rev(Ens, xar_push_list_rev(Decs, xar_push_list_rev(Body, nil)))
                                                        )
                                                    ),
                                                    AllE = case al_truthy(Hrp) of
                                                        true -> al_cons(Rpred, E0);
                                                        false -> E0
                                                    end,
                                                    IsEff = case al_truthy(Hc) of true -> (not al_truthy(xar_cap_spec_pure_p(Cs))); false -> nil end,
                                                    {values, Nsx_1, Njt_1, Nsp_1, Npm_1, Nio_1} = xar_prescan_expr_loop(AllE, Sx, Jt, Sp, Pm, Io),
                                                    xar_prescan_top_loop_mod(
                                                        Rem,
                                                        al_wrap((Df + 1)),
                                                        St,
                                                        case al_truthy(IsEff) of
                                                            true -> al_wrap((Ef + 1));
                                                            false -> Ef
                                                        end,
                                                        Nsx_1,
                                                        Njt_1,
                                                        Nsp_1,
                                                        Npm_1,
                                                        Nio_1,
                                                        Stbl,
                                                        Cases,
                                                        ModCtx,
                                                        ModPfx
                                                    );
                                                    false -> case ((Hn =:= "type") andalso al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F)))) of
                                                        true -> xar_prescan_top_loop_mod(Rem, Df, St, Ef, Sx, Jt, Sp, Pm, Io, Stbl, Cases, ModCtx, ModPfx);
                                                        false -> case ((Hn =:= "defstruct") orelse (Hn =:= "struct") orelse (Hn =:= "data")) of
                                                            true -> case (al_pairp(al_cdr(F)) andalso al_truthy(xar_core_m_type_hdr_p(al_car(al_cdr(F))))) of
                                                                true ->
                                                                    xar_prescan_top_loop_mod(
                                                                        Rem,
                                                                        Df,
                                                                        al_wrap((St + 1)),
                                                                        Ef,
                                                                        Sx,
                                                                        Jt,
                                                                        Sp,
                                                                        Pm,
                                                                        Io,
                                                                        Stbl,
                                                                        Cases,
                                                                        ModCtx,
                                                                        ModPfx
                                                                    );
                                                                false -> xar_prescan_top_loop_mod(Rem, Df, St, Ef, Sx, Jt, Sp, Pm, Io, Stbl, Cases, ModCtx, ModPfx)
                                                            end;
                                                            false -> {values, Nsx_2, Njt_2, Nsp_2, Npm_2, Nio_2} = xar_prescan_expr_loop([F], Sx, Jt, Sp, Pm, Io),
                                                            xar_prescan_top_loop_mod(
                                                                Rem,
                                                                Df,
                                                                St,
                                                                Ef,
                                                                Nsx_2,
                                                                Njt_2,
                                                                Nsp_2,
                                                                Npm_2,
                                                                Nio_2,
                                                                Stbl,
                                                                Cases,
                                                                ModCtx,
                                                                ModPfx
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
    end.

%% Continue the top-level pre-scan over REM from the counters and symbol table a nested module or
%% impl-body pre-scan returned as #(df st ef sx jt sp pm stbl io).
% local
xar_core_m_prescan_resume(Rem, Mres, Cases, ModCtx, ModPfx) ->
    xar_prescan_top_loop_mod(
        Rem,
        al_at(Mres, 0),
        al_at(Mres, 1),
        al_at(Mres, 2),
        al_at(Mres, 3),
        al_at(Mres, 4),
        al_at(Mres, 5),
        al_at(Mres, 6),
        al_at(Mres, 8),
        al_at(Mres, 7),
        Cases,
        ModCtx,
        ModPfx
    ).

%% Record every variadic `&rest` function as `__varfn_<key>` -> fixed leading parameter count, so a
%% target without variadics (Rust) can pack a call's trailing arguments into the single tail argument
%% its rendered parameter list declares.
xar_prescan_varfns_loop(Forms, Stbl, ModPfx) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Stbl;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_prescan_varfns_loop(Rem, Stbl, ModPfx);
                false ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    Flen = xar_proper_list_len(F),
                    case ((Hn =:= "module") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> xar_prescan_varfns_loop(
                            Rem,
                            xar_prescan_varfns_loop(al_cdr(al_cdr(F)), Stbl, string:lowercase(al_str(al_car(al_cdr(F))))),
                            ModPfx
                        );
                        false -> case ((Flen >= 3) andalso
                            ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso
                            al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) of
                            true -> {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                            K = xar_fn_fixed_arity(al_car(al_cdr(al_cdr(F))), nil, 0),
                            Low = string:lowercase(Fraw),
                            Key = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                true -> Low;
                                false -> (ModPfx ++ "/" ++ Low)
                            end,
                            xar_prescan_varfns_loop(
                                Rem,
                                case (K >= 0) of
                                    true -> al_put(Stbl, ("__varfn_" ++ Key), K);
                                    false -> Stbl
                                end,
                                ModPfx
                            );
                            false -> xar_prescan_varfns_loop(Rem, Stbl, ModPfx)
                        end
                    end
            end
    end.

%% Fixed leading parameter count of a `(lambda (... &rest tail) ...)` form, or -1 when the
%% expression is not a variadic lambda, so a target without variadic closures can pack its tail.
xar_lambda_rest_k(E) ->
    case ((is_list(E) andalso E =/= []) andalso
        is_atom(al_car(E)) andalso
        (not al_null(al_car(E))) andalso
        (string:lowercase(al_str(al_car(E))) =:= "lambda") andalso
        al_pairp(al_cdr(E)) andalso
        al_pairp(al_car(al_cdr(E)))) of
        true -> xar_fn_fixed_arity(al_car(al_cdr(E)), nil, 0);
        false -> -1
    end.

%% Record one local binder in the `__lamvar_` table, poisoning the entry to -1 as soon as the same
%% name is bound twice with different shapes so no call site is ever packed on a guess.
xar_prescan_lamvars_put(Stbl, Nm, K) ->
    Key = ("__lamvar_" ++ string:lowercase(Nm)),
    Prev = maps:get(Key, Stbl, nil),
    case (Prev =:= nil orelse Prev =:= []) of
        true -> al_put(Stbl, Key, K);
        false -> case (Prev =:= K) of
            true -> Stbl;
            false -> al_put(Stbl, Key, -1)
        end
    end.

%% Record every `let`/`let*`/`bind` binder, mapping a name bound to a variadic `&rest` lambda to its
%% fixed arity and poisoning every other binder of that name.
xar_prescan_lamvars_binds(Bs, Stbl) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> Stbl;
        false ->
            B = al_car(Bs),
            S1 = case ((is_list(B) andalso B =/= []) andalso
                is_atom(al_car(B)) andalso
                (not al_null(al_car(B))) andalso
                al_pairp(al_cdr(B))) of
                true -> xar_prescan_lamvars_put(Stbl, al_str(al_car(B)), xar_lambda_rest_k(al_car(al_cdr(B))));
                false -> case (is_atom(B) andalso (not (B =:= nil orelse B =:= []))) of
                    true -> xar_prescan_lamvars_put(Stbl, al_str(B), -1);
                    false -> Stbl
                end
            end,
            xar_prescan_lamvars_binds(al_cdr(Bs), S1)
    end.

%% Poison every function or lambda parameter name, since a parameter holding a closure carries no
%% statically known rest arity.
xar_prescan_lamvars_params(Ps, Stbl) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true ->
            case (is_atom(Ps) andalso (not (Ps =:= nil orelse Ps =:= []))) of
                true -> xar_prescan_lamvars_put(Stbl, al_str(Ps), -1);
                false -> Stbl
            end;
        false ->
            P = al_car(Ps),
            Nm = case (is_atom(P) andalso (not (P =:= nil orelse P =:= []))) of
                true -> al_str(P);
                false -> case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso (not al_null(al_car(P)))) of
                    true -> al_str(al_car(P));
                    false -> nil
                end
            end,
            S1 = case (Nm =:= nil orelse Nm =:= []) of
                true -> Stbl;
                false -> xar_prescan_lamvars_put(Stbl, Nm, -1)
            end,
            xar_prescan_lamvars_params(al_cdr(Ps), S1)
    end.

%% Push a form's children onto the pre-scan work list, skipping the improper lists the typed
%% append rejects (quoted dotted pairs reach this walk as ordinary data).
xar_prescan_lamvars_push(Xs, Rem) ->
    case al_truthy(xar_proper_list_p(Xs)) of
        true -> xar_append_fast(Xs, Rem);
        false -> Rem
    end.

%% Walk every form recording which local names always hold a variadic `&rest` lambda, so Rust, C++20
%% and Erlang can pack the trailing arguments of a `funcall` on such a name into the single list or
%% vector parameter their rendered closure signature declares.
xar_prescan_lamvars_loop(Stk, Stbl) ->
    case (not (is_list(Stk) andalso Stk =/= [])) of
        true -> Stbl;
        false ->
            F = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not (is_list(F) andalso F =/= [])) of
                true -> xar_prescan_lamvars_loop(Rem, Stbl);
                false -> case (not (is_atom(al_car(F)) andalso (not al_null(al_car(F))))) of
                    true -> xar_prescan_lamvars_loop(xar_prescan_lamvars_push(F, Rem), Stbl);
                    false -> Hn = string:lowercase(al_str(al_car(F))),
                    case (al_pairp(al_cdr(F)) andalso
                        ((Hn =:= "let") orelse
                            (Hn =:= "let*") orelse
                            (Hn =:= "par-let") orelse
                            (Hn =:= "bind") orelse
                            (Hn =:= "mv-let"))) of
                        true -> xar_prescan_lamvars_loop(
                            xar_prescan_lamvars_push(al_cdr(al_cdr(F)), Rem),
                            xar_prescan_lamvars_binds(al_car(al_cdr(F)), Stbl)
                        );
                        false -> case ((Hn =:= "lambda") andalso al_pairp(al_cdr(F))) of
                            true -> xar_prescan_lamvars_loop(
                                xar_prescan_lamvars_push(al_cdr(al_cdr(F)), Rem),
                                xar_prescan_lamvars_params(al_car(al_cdr(F)), Stbl)
                            );
                            false -> case (al_pairp(al_cdr(F)) andalso
                                al_pairp(al_cdr(al_cdr(F))) andalso
                                ((Hn =:= "def") orelse
                                    (Hn =:= "def-") orelse
                                    (Hn =:= "defun") orelse
                                    (Hn =:= "defun-local") orelse
                                    (Hn =:= "defmacro"))) of
                                true -> xar_prescan_lamvars_loop(
                                    xar_prescan_lamvars_push(al_cdr(al_cdr(al_cdr(F))), Rem),
                                    xar_prescan_lamvars_params(al_car(al_cdr(al_cdr(F))), Stbl)
                                );
                                false -> case al_truthy(xar_str_eq2(Hn, "quote", "quasiquote")) of
                                    true -> xar_prescan_lamvars_loop(Rem, Stbl);
                                    false -> xar_prescan_lamvars_loop(xar_prescan_lamvars_push(al_cdr(F), Rem), Stbl)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Fixed leading parameter count of the variadic `&rest` lambda a `funcall` targets, whether written
%% inline or named by a local binding the pre-scan proved always holds one; -1 when neither applies.
xar_lamvar_call_k(Callee, Stbl) ->
    K = xar_lambda_rest_k(Callee),
    case (K >= 0) of
        true -> K;
        false -> case ((Stbl =:= nil orelse Stbl =:= []) orelse
            (Callee =:= nil orelse Callee =:= []) orelse
            (not is_atom(Callee))) of
            true -> -1;
            false -> Hit = maps:get(("__lamvar_" ++ string:lowercase(al_str(Callee))), Stbl, nil),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> -1;
                false -> Hit
            end
        end
    end.

%% Push every element of a form onto the length-indexed-vector scan worklist paired with its active type-param set.
xar_sized_vec_push(F, Tpset, Stk) ->
    case (not (is_list(F) andalso F =/= [])) of
        true -> Stk;
        false -> xar_sized_vec_push(al_cdr(F), Tpset, al_cons(al_cons(al_car(F), Tpset), Stk))
    end.

%% Extract the enclosing declaration's value type-parameter set when a form introduces a generic header,
%% so `(vec a 4)` inside `(def (f a) ...)` / `(struct (S a) ...)` / `(data (D a) ...)` / `(type (T a) ...)`
%% is recognized as a length-indexed vector and emits Python's `from typing import Annotated`.
xar_sized_vec_child_tpset(F, CurTpset) ->
    case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
        true ->
            Hn = string:lowercase(al_str(al_car(F))),
            case ((Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local")) of
                true -> case al_truthy(xar_fn_hdr_p(al_car(al_cdr(F)))) of
                    true ->
                        {values, _Fs, _Fr, Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                        Vtps = xar_value_tparams(Tps),
                        case (Vtps =:= nil orelse Vtps =:= []) of
                            true -> CurTpset;
                            false ->
                                xar_tparam_strs_to_set(
                                    Vtps,
                                    case (CurTpset =:= nil orelse CurTpset =:= []) of
                                        true -> #{};
                                        false -> CurTpset
                                    end
                                )
                        end;
                    false -> CurTpset
                end;
                false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data") orelse (Hn =:= "type")) of
                    true -> case al_pairp(al_car(al_cdr(F))) of
                        true ->
                            {values, _Ts, _Tr, Tps_1} = xar_split_type_hdr(al_car(al_cdr(F))),
                            Vtps_1 = xar_value_tparams(Tps_1),
                            case (Vtps_1 =:= nil orelse Vtps_1 =:= []) of
                                true -> CurTpset;
                                false ->
                                    xar_tparam_strs_to_set(
                                        Vtps_1,
                                        case (CurTpset =:= nil orelse CurTpset =:= []) of
                                            true -> #{};
                                            false -> CurTpset
                                        end
                                    )
                            end;
                        false -> CurTpset
                    end;
                    false -> CurTpset
                end
            end;
        false -> CurTpset
    end.

%% Recognize a length-indexed vector annotation (`(vec T N)`, `(pvec T N)`, `(f64-vec N)`, ...), using
%% the element type (under the active generic `tpset`) to reject value forms such as `(vec 1 2)`.
xar_sized_vec_form_p(F, Stbl, Tpset) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case is_atom(al_car(F)) of
                true ->
                    case (not al_null(al_car(F))) of
                        true ->
                            case (not (al_car(F) =:= true)) of
                                true ->
                                    case al_truthy(xar_proper_list_p(F)) of
                                        true ->
                                            begin
                                                {values, _Isb, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(F)))),
                                                Args = al_cdr(F),
                                                case al_truthy(xar_prim_vec_head_p(Hn)) of
                                                    true -> (xar_prim_vec_len(Args) >= 0);
                                                    false -> case ((Hn =:= "vec") orelse (Hn =:= "pvec")) of
                                                        true -> case (xar_vec_tail_len(Args) >= 0) of
                                                            true ->
                                                                xar_is_type_expr_ctx_p(
                                                                    al_car(Args),
                                                                    Stbl,
                                                                    case (Tpset =:= nil orelse Tpset =:= []) of
                                                                        true -> #{};
                                                                        false -> Tpset
                                                                    end,
                                                                    nil
                                                                );
                                                            false -> nil
                                                        end;
                                                        false -> nil
                                                    end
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
    end.

%% Flag programs that annotate a length-indexed vector anywhere, so the Python view imports
%% `Annotated` exactly when its `Annotated[list[T], N]` annotations need the name.
xar_prescan_sized_vec_loop(Stk, Stbl) ->
    case (not (is_list(Stk) andalso Stk =/= [])) of
        true -> Stbl;
        false ->
            It = al_car(Stk),
            F = al_car(It),
            Tpset = al_cdr(It),
            Rem = al_cdr(Stk),
            case (not (is_list(F) andalso F =/= [])) of
                true -> xar_prescan_sized_vec_loop(Rem, Stbl);
                false -> case al_truthy(xar_sized_vec_form_p(F, Stbl, Tpset)) of
                    true -> al_put(Stbl, "__has_sized_vec", true);
                    false -> xar_prescan_sized_vec_loop(xar_sized_vec_push(F, xar_sized_vec_child_tpset(F, Tpset), Rem), Stbl)
                end
            end
    end.

%% Run the four-phase pre-scan (type headers, struct fields, variadic functions, effect/def counts)
%% and return the summary stats vector.
xar_prescan_top_loop(Forms, Df, St, Ef, Sx, Jt, Sp, Pm, Io, Stbl, Cases) ->
    S1 = xar_prescan_type_hdrs_loop(Forms, Stbl, Cases, nil),
    S1b = case maps:is_key("__has_adt", S1) of
        true -> S1;
        false -> al_put(S1, "__no_adt", true)
    end,
    S2 = xar_prescan_type_fields_loop(Forms, S1b, #{}, nil),
    S3 = xar_prescan_varfns_loop(Forms, S2, nil),
    S4 = xar_prescan_lamvars_loop(Forms, S3),
    S5 = xar_prescan_sized_vec_loop([[Forms]], S4),
    xar_prescan_top_loop_mod(Forms, Df, St, Ef, Sx, Jt, Sp, Pm, Io, S5, Cases, #{}, nil).

%% Pre-scan parsed forms using a pre-extracted raw-source declaration casing table.
xar_prescan_with_cases(Forms, Cases) ->
    xar_prescan_top_loop(Forms, 0, 0, 0, 0, 0, 0, 0, 0, #{}, Cases).

%% Pre-scan parsed forms with an empty casing table when original source text is unavailable.
xar_prescan(Forms) ->
    xar_prescan_with_cases(Forms, #{}).

%% Format non-zero effect counts (`sys-exec`, `xa-jit-call`, `spawn`, `pmap`, `io`) into a
%% comma-separated banner summary.
% -spec xar_format_effects(list()) -> any().
xar_format_effects(Stats) ->
    Sx = al_at(Stats, 3),
    Jt = al_at(Stats, 4),
    Sp = al_at(Stats, 5),
    Pm = al_at(Stats, 6),
    Io = al_vec_get_or(Stats, 8, 0),
    P5 = case (Io > 0) of
        true -> [("io=" ++ al_str(Io))];
        false -> nil
    end,
    P4 = case (Pm > 0) of
        true -> al_cons(("pmap=" ++ al_str(Pm)), P5);
        false -> P5
    end,
    P3 = case (Sp > 0) of
        true -> al_cons(("spawn=" ++ al_str(Sp)), P4);
        false -> P4
    end,
    P2 = case (Jt > 0) of
        true -> al_cons(("xa-jit-call=" ++ al_str(Jt)), P3);
        false -> P3
    end,
    P1 = case (Sx > 0) of
        true -> al_cons(("sys-exec=" ++ al_str(Sx)), P2);
        false -> P2
    end,
    case (P1 =:= nil orelse P1 =:= []) of
        true -> nil;
        false -> string_join(P1, ", ")
    end.

%% Emit deduplicated `T = TypeVar("T")` declarations for all generic TypeVar names used in a Python rendering.
% -spec xar_render_py_tvar_names(xar_strlist(), xar_strlist()) -> string().
xar_render_py_tvar_names(Vs, Acc) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Tv = al_car(Vs),
            xar_render_py_tvar_names(al_cdr(Vs), al_cons((Tv ++ " = TypeVar(\"" ++ Tv ++ "\")\n"), Acc))
    end.

%% Emit the target-language file header banner (summary stats, effects, JS BigInt note, and Python
%% dataclass/typing imports).
xar_render_banner(Stats, Lang) ->
    Df = al_at(Stats, 0),
    St = al_at(Stats, 1),
    Ef = al_at(Stats, 2),
    Stbl = al_at(Stats, 7),
    HasGen = ((not (Stbl =:= nil orelse Stbl =:= [])) andalso maps:is_key("__has_generics", Stbl)),
    Cmt = case (Lang =:= "py") of
        true -> "# ";
        false -> "// "
    end,
    Lname = case (Lang =:= "py") of
        true -> "python";
        false -> Lang
    end,
    Head = (Cmt ++ "[Alien pure view (" ++ Lname ++ ") | " ++ al_str(Df) ++ " fns, " ++ al_str(St) ++ " structs | " ++ al_str(Ef) ++ " effectful]\n"),
    Eff = xar_format_effects(Stats),
    EffLine = case (Eff =:= nil orelse Eff =:= []) of
        true -> "";
        false -> (Cmt ++ "effects: " ++ Eff ++ "\n")
    end,
    IntLine = case ((Lang =:= "js") orelse (Lang =:= "ts")) of
        true -> (Cmt ++ "integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;\n" ++ Cmt ++ "mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.\n");
        false -> ""
    end,
    PyDc = case ((Lang =:= "py") andalso (St > 0)) of
        true -> "from __future__ import annotations\nfrom dataclasses import dataclass\n";
        false -> ""
    end,
    PyGen = case ((Lang =:= "py") andalso al_truthy(HasGen)) of
        true ->
            Atv = maps:get("__all_tvar_names", Stbl, nil),
            Vs = case (Atv =:= nil orelse Atv =:= []) of
                true -> nil;
                false -> maps:keys(Atv)
            end,
            (case (St > 0) of
    true -> "";
    false -> "from __future__ import annotations\n"
end ++ "from typing import Generic, TypeVar\n" ++ xar_render_py_tvar_names(Vs, nil));
        false -> ""
    end,
    PyAnn = case ((Lang =:= "py") andalso
        (not (Stbl =:= nil orelse Stbl =:= [])) andalso
        maps:is_key("__has_sized_vec", Stbl)) of
        true ->
            (case ((St > 0) orelse al_truthy(HasGen)) of
    true -> "";
    false -> "from __future__ import annotations\n"
end ++ "from typing import Annotated\n");
        false -> ""
    end,
    PyTr = case ((Lang =:= "py") andalso
        (not (Stbl =:= nil orelse Stbl =:= [])) andalso
        maps:is_key("__has_trait_decl", Stbl)) of
        true ->
            (case ((St > 0) orelse al_truthy(HasGen) orelse (al_len(PyAnn) > 0)) of
    true -> "";
    false -> "from __future__ import annotations\n"
end ++ "from typing import Protocol\n");
        false -> ""
    end,
    (Head ++ EffLine ++ IntLine ++ PyDc ++ PyGen ++ PyAnn ++ PyTr).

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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    case K >= 0 andalso K < Len of
        true -> lists:nth(K + 1, L);
        false -> D
    end;
al_vec_get_or(_, _, _) -> erlang:error(badarg).

al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);
al_try_parse_lisp(_) -> erlang:error(badarg).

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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

