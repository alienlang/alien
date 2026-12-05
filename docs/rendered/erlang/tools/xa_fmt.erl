% [Alien pure view (erlang) | 469 fns, 0 structs | 35 effectful]
% effects: sys-exec=24, pmap=2
-module(alien_mod).
-export([xaf_ws_p/1, xaf_delim_p/1, xaf_list_len_loop/2, xaf_list_len/1, xaf_rev_append/2, xaf_append/2, xaf_any_p/2, xaf_all_p/2, xaf_spaces_loop/2, xaf_spaces/1, xaf_line_col_loop/3, xaf_line_col/2, xaf_has_nl/1, xaf_trim_right_loop/2, xaf_trim_right/1, xaf_first_nl_pos/1, xaf_lit_p/1, xaf_step_mode/1, xaf_scan_mode/5, xaf_line_has_cmt_loop/5, xaf_has_trailing_line_cmt/1, xaf_find_last_nl/2, xaf_mk_item/3, xaf_item_triv/1, xaf_item_node/1, xaf_item_eol/1, xaf_node_kind/1, xaf_node_start/1, xaf_node_end/1, xaf_node_col/1, xaf_is_sym_node/1, xaf_digits_end/3, xaf_exp_end/3, xaf_atom_is_num_p/1, xaf_bar_name_loop/4, xaf_bar_low/1, xaf_sym_low/1, xaf_list_head_low/1, xaf_skip_lit_loop/5, xaf_scan_eol_cmt/3, xaf_scan_trivia_loop/6, xaf_bare_dot_item_p/1, xaf_dot_penult_p/1, xaf_merge_dot_tail/2, xaf_shebang_end/1, xaf_parse_cst/1, xaf_thread_bad_head_p/1, xaf_is_kw_sym_p/1, xaf_has_kw_arg_p/1, xaf_is_user_mac_p/2, xaf_is_core_fn_p/1, xaf_add_mac_names/3, xaf_collect_mod_macs/2, xaf_collect_export_syms/2, xaf_collect_mod_exports/2, xaf_collect_top_pass1/4, xaf_collect_imports_pass2/3, xaf_collect_scope_types/3, xaf_collect_mod_raw_types/2, xaf_merge_map_keys/3, xaf_bind_imp_types_loop/7, xaf_apply_type_imports/4, xaf_build_mod_type_maps/5, xaf_collect_hdr_evars/2, xaf_collect_evars_items/2, xaf_attach_type_maps/3, xaf_collect_macros_with_mods/2, xaf_collect_macros_with_mmods/2, xaf_collect_macros_loop/2, xaf_push_item_nodes/2, xaf_push_item_nodes_qq/3, xaf_mentions_push_children/3, xaf_mentions_sym_loop/2, xaf_mentions_sym/2, xaf_mentions_any_loop/2, xaf_mentions_any/2, xaf_has_user_mac_call_loop/2, xaf_has_user_mac_call_p/2, xaf_items_have_user_mac_call_p/2, xaf_has_internal_sym_loop/1, xaf_items_have_internal_sym_p/1, xaf_items_mention_sym/2, xaf_pure_atom_p/1, xaf_all_pure_atoms_p/1, xaf_pure_literal_p/1, xaf_node_struct_eq_list/2, xaf_node_struct_eq/2, xaf_bnd_lhs_sym/1, xaf_bnd_plain_sym/1, xaf_bnd_rhs_item/1, xaf_bnd_valid_p/1, xaf_all_bnds_valid_p/1, xaf_par_let_seq_safe_loop/3, xaf_par_let_seq_safe_p/2, xaf_cap_sym_p/1, xaf_is_builtin_type_name_p/1, xaf_bang_type_sym_p/1, xaf_push_type_items/5, xaf_type_alias_arg_top_p/3, xaf_evar_sym_p/2, xaf_node_has_bang_type_loop/5, xaf_lhs_is_uniq_p/2, xaf_bind_params_map/2, xaf_bind_let_bnds_map/2, xaf_bind_bnds_map/2, xaf_strip_blank_triv/2, xaf_prepend_triv_to_item/2, xaf_item_extra_cmts/1, xaf_mk_sym_item/1, xaf_mk_list_node/2, xaf_split_last_loop/2, xaf_item_has_cmts_p/1, xaf_items_have_cmts_p/1, xaf_match_thread_step/4, xaf_pairs_to_step_items/5, xaf_thread_suffix_loop/6, xaf_peel_leaf_safe_sym/2, xaf_maybe_peel_init/4, xaf_match_thread_body/4, xaf_try_thread_letstar/5, xaf_flatten_let_loop/5, xaf_cond_test_safe_p/1, xaf_collect_elseif_loop/3, xaf_try_elseif_to_cond/2, xaf_and_splice_ok_p/1, xaf_and_parts/1, xaf_try_then_guard/2, xaf_valid_macro_binder_p/1, xaf_has_trailing_hash_p/1, xaf_has_trailing_hash_node_p/1, xaf_is_gs_sym_p/1, xaf_is_gs_node_p/1, xaf_param_lhs_sym/1, xaf_qq_inner/1, xaf_unq_inner/1, xaf_is_unq_splice_p/1, xaf_is_any_qq_p/1, xaf_ast_node_count_items/2, xaf_ast_node_count/1, xaf_cst_cmts_append_triv/2, xaf_cst_item_cmts/2, xaf_cst_items_cmts/2, xaf_cst_node_cmts_acc/2, xaf_triv_has_cmt_p/1, xaf_cst_item_has_cmts_p/1, xaf_cst_items_has_cmts_p/1, xaf_cst_has_cmts_p/1, xaf_cst_node_cmts/1, xaf_core_unshadowed_p/3, xaf_pure_op_p/1, xaf_is_core_sym_p/1, xaf_tmpl_sym_mod_unsafe_p/2, xaf_binder_mod_unsafe_p/2, xaf_pat_binders_mod_ok_items/2, xaf_pat_binders_mod_ok_p/2, xaf_expr_pure_items_p/3, xaf_expr_pure_p/3, xaf_bind_pat_vars_items/2, xaf_bind_pat_vars/2, xaf_type_hdr_name/1, xaf_bind_tparams_map/2, xaf_type_hdr_tparams/1, xaf_is_builtin_type_node_p/2, xaf_add_struct_field/3, xaf_add_struct_topdefs/3, xaf_add_struct_form_defs/4, xaf_add_data_var_fields/3, xaf_add_data_topdefs/2, xaf_collect_scope_defs/3, xaf_put_str_list/2, xaf_macros_exports_list/0, xaf_valid_alias_sym_p/1, xaf_parse_only_syms/3, xaf_parse_macros_imp_opts/5, xaf_find_imp_alias/1, xaf_collect_alias_conflicts/3, xaf_t1_put_if_allowed/7, xaf_apply_import_to_fctx/5, xaf_t1_uses_name_p/2, xaf_is_t1_active_head_p/2, xaf_t1_target/3, xaf_list_mem_str/2, xaf_t2_reserved_name_p/1, xaf_t2_parse_params/3, xaf_t2_quote_literal_ok_items/1, xaf_t2_quote_literal_ok_p/1, xaf_t2_validate_let_bnds/8, xaf_t2_static_type_items_ok_p/2, xaf_t2_static_type_ok_p/2, xaf_t2_validate_sym_binders/8, xaf_t2_validate_case_cls/5, xaf_t2_validate_match_cls/6, xaf_t2_validate_items/5, xaf_t2_validate_tmpl/5, xaf_t2_all_params_used_p/2, xaf_t2_bad_tmpl_head_p/1, xaf_collect_t2_macros/5, xaf_build_fold_ctx_init/3, xaf_progn_unwrap_ok_p/4, xaf_try_fold_if_t1/2, xaf_try_fold_let_t1/3, xaf_gs_scope_collides_sym_p/3, xaf_gs_scope_captured_by_arg_p/3, xaf_match_gs_binder/5, xaf_match_literal_binder_node/4, xaf_match_let_bnds/8, xaf_match_sym_binders/8, xaf_match_case_cls/4, xaf_match_match_cls/5, xaf_match_tmpl_items/4, xaf_match_tmpl/5, xaf_inst_tmpl_items/4, xaf_inst_tmpl/3, xaf_build_t2_args/3, xaf_try_one_t2_core/8, xaf_try_one_t2/4, xaf_try_fold_t2_loop/7, xaf_try_fold_t2/3, xaf_finish_list_node/6, xaf_xform_thread_steps/5, xaf_defun_head_p/1, xaf_xform_decl_items/5, xaf_xform_scope_items/8, xaf_xform_let_bnds/7, xaf_bind_pat_specials/2, xaf_xform_match_cls/5, xaf_xform_let_form/4, xaf_xform_if_form/3, xaf_skip_defun_header/1, xaf_skip_lambda_header/1, xaf_skip_defun_contracts/2, xaf_xform_node/3, xaf_xform_node_inner/3, xaf_flatten_andor_items/6, xaf_count_lead_spaces/3, xaf_reindent_lines/6, xaf_reindent_span/5, xaf_emit_triv/3, xaf_emit_close/3, xaf_emit_item_body/3, xaf_emit_lines_loop/4, xaf_emit_let_bnds/5, xaf_emit_cond_clause/3, xaf_emit_cond_clauses/4, xaf_find_last_slash/2, xaf_base_sym_name/1, xaf_emit_inline_args/4, xaf_emit_defun_hdr/4, xaf_emit_trait_impl/6, xaf_emit_node/3, xaf_emit_top_loop/3, xaf_emit_checked/4, xaf_ref_parse/1, xaf_bar_escape_atom/4, xaf_guard_lead_shebang/2, xaf_format_checked/2, xaf_checked_out/2, xaf_format_source/2, xaf_disc_str_cmp_loop/5, xaf_disc_str_cmp/2, xaf_disc_all_digits_p/3, xaf_disc_parse_nonneg_int/1, xaf_disc_valid_prefix_chars_p/3, xaf_disc_valid_prefix_p/1, xaf_disc_node_count_loop/3, xaf_disc_node_count_capped/2, xaf_disc_strip_spans_items/2, xaf_disc_strip_spans/1, xaf_disc_canon_items/2, xaf_disc_canon_str/1, xaf_disc_del_if_has/2, xaf_disc_fresh_binder_p/2, xaf_disc_alpha_params/5, xaf_disc_del_pat_vars_items/2, xaf_disc_del_pat_vars/2, xaf_disc_alpha_let_bnds/7, xaf_disc_alpha_items/5, xaf_disc_alpha_case_cls/5, xaf_disc_alpha_match_cls/5, xaf_disc_alpha_node/4, xaf_disc_alpha_norm/2, xaf_disc_push_rev_frames/4, xaf_disc_push_items/4, xaf_disc_prep_let_bnds/5, xaf_disc_push_pairs_rev/3, xaf_disc_push_case_cls/4, xaf_disc_push_match_cls/4, xaf_disc_push_cond_cls/4, xaf_disc_push_thread_steps/4, xaf_disc_skip_form_p/2, xaf_disc_walk_loop/7, xaf_disc_finalize_sites/3, xaf_disc_collect_syms_loop/2, xaf_disc_collect_top_forms/10, xaf_disc_parse_all_files/4, xaf_disc_skel_atom/2, xaf_disc_skel_let_bnds/5, xaf_disc_skel_cond_cls/4, xaf_disc_skel_items/4, xaf_disc_skel/3, xaf_disc_skel_coarse/1, xaf_disc_skel_extra/1, xaf_disc_find_eq_arg/3, xaf_disc_rep_classes/5, xaf_disc_skel_rep/1, xaf_disc_add_bucket/4, xaf_disc_head_arity_key/1, xaf_disc_finalize_site_idx/2, xaf_disc_site_subkey/2, xaf_disc_index_sites/5, xaf_disc_exact_eq_list/2, xaf_disc_exact_eq/2, xaf_disc_is_hole_p/1, xaf_disc_non_tmpl_node_p/1, xaf_disc_sanitize_items/3, xaf_disc_sanitize_let_bnds/3, xaf_disc_sanitize_init/2, xaf_disc_lgg_items/4, xaf_disc_lgg_let_bnds/4, xaf_disc_lgg_cond_cls/4, xaf_disc_lgg_case_cls/4, xaf_disc_lgg_pair/3, xaf_disc_reindex_holes_items/3, xaf_disc_reindex_holes/2, xaf_disc_lgg_fold/3, xaf_disc_lgg_bucket/1, xaf_disc_extract_let_bnds/8, xaf_disc_extract_items/5, xaf_disc_param_gensyms/2, xaf_disc_note_captures/3, xaf_disc_extract_match_cls/5, xaf_disc_extract_holes/5, xaf_disc_update_purity/5, xaf_disc_init_pure_map/3, xaf_disc_init_pairs_inner/6, xaf_disc_init_pairs_outer/5, xaf_disc_filter_pairs/4, xaf_disc_check_bucket_loop/8, xaf_disc_find_merge_parent/2, xaf_disc_assign_params_loop/6, xaf_disc_binder_params/4, xaf_disc_unquote_param/1, xaf_disc_fill_holes_items/4, xaf_disc_fill_holes/3, xaf_disc_renum_let_bnds/6, xaf_disc_renum_items/4, xaf_disc_renum_params/4, xaf_disc_renum_gs/3, xaf_disc_make_pset/2, xaf_disc_validate_cand/2, xaf_disc_tmpl_free_let_bnds/5, xaf_disc_tmpl_free_items/3, xaf_disc_tmpl_free_syms/3, xaf_disc_captures_bound_p/2, xaf_disc_child_flt/1, xaf_disc_child_match_p/2, xaf_disc_node_flt_ok/3, xaf_disc_count_matches_loop/11, xaf_disc_tmpl_subkey/2, xaf_disc_count_matches/4, xaf_disc_score_template/7, xaf_disc_eval_family/6, xaf_disc_sample_seeds/5, xaf_disc_eval_seed_pairs/6, xaf_disc_eval_seeds/5, xaf_disc_eval_buckets/7, xaf_disc_cand_better_p/2, xaf_disc_split_loop/4, xaf_disc_merge_loop/4, xaf_disc_merge_sort/2, xaf_disc_sort_cands/1, xaf_disc_take_loop/3, xaf_disc_join_params/2, xaf_disc_next_free_name/3, xaf_disc_format_cands/6, xaf_discover_sources/2, xaf_disc_read_files/2, xaf_discover_files/2, xaf_check_comments_preserved/2, xaf_st_case/4, xaf_st_cmt_ok/3, xaf_st_parse_err/3, xaf_run_fold_self_tests/0, xaf_st_count_substr/4, xaf_st_disc_roundtrip/6, xaf_run_discover_self_tests/0, xaf_run_audit_regression_tests/0, xaf_st_atomic_guards/0, xaf_st_shebang_eof_stdout/0, xaf_run_wave2_typing_self_tests/0, xaf_run_n08_n09_self_tests/0, xaf_run_wave_t7_self_tests/0, xaf_run_wave_t9a_self_tests/0, xaf_run_wave_t9b_self_tests/0, xaf_run_wave_t9c_self_tests/0, xaf_run_wave_t11_self_tests/0, xaf_st_t11_types/0, xaf_st_t11_supertraits/0, xaf_st_t11_param_impls/0, xaf_st_t11_headers/0, xaf_st_t11_idempotence/0, xaf_st_t11_impl_members/0, xaf_run_self_test/0, xaf_write_stdout/1, xaf_not_regular_p/1, xaf_sh_portable_fns/0, xaf_atomic_script/0, xaf_write_atomic/2, xaf_process_files/5, xaf_parse_cli_files/2, xaf_disc_value_missing_p/1, xaf_parse_cli/7, xaf_usage_line/0, xaf_print_help/0, xaf_cli_error/1, xaf_cli_config/1, xaf_cli_mode_error/6, xaf_st_self_test_conflict_p/1, xaf_st_cli_discovery_modes/0, xa_cli_main/0, al_toplevel/0]).
-export_type([xaf_strlist/0, xaf_strset/0, xaf_strmap/0, xaf_parseres/0, xaf_pred/1, xaf_cmp/1]).

%% Shared type aliases for common formatter containers and pure higher-order callbacks.
-type xaf_strlist() :: list(string()).

-type xaf_strset() :: #{string() => boolean()}.

-type xaf_strmap() :: #{string() => string()}.

-type xaf_parseres() :: {boolean(), any()}.

-type xaf_pred(A) :: fun((A) -> boolean()).

-type xaf_cmp(A) :: fun((A, A) -> boolean()).

%% Rebuild CST item replacing its node while preserving lead-triv & eol-cmt (single-eval).
% @macro
xaf_item_with_node(It, Nd) ->
    ['let', [['it#', It]], ['xaf-mk-item', ['xaf-item-triv', 'it#'], Nd, ['xaf-item-eol', 'it#']]].

%% Return (values t (xaf-mk-list-node items trail)) if chg, else (values nil orig).
% @macro
xaf_ret_list_if(Chg, Items, Trail, Orig) ->
    ['if', Chg, [values, ['not', nil], ['xaf-mk-list-node', Items, Trail]], [values, nil, Orig]].

%% Eager self-test runner (runs every form without short-circuiting) + unchanged helper.
% @macro
xaf_all_pass(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> ['not', nil];
        false ->
            case al_null(al_cdr(Forms)) of
                true -> al_car(Forms);
                false -> ['let', [['ok#', al_car(Forms)], ['rest#', (['xaf-all-pass'] ++ al_cdr(Forms))]], ['and', 'ok#', 'rest#']]
            end
    end.

%% Self-test helper asserting that formatting leaves a source snippet byte-identical.
% @macro
xaf_st_unchanged(Name, Src, Flags) ->
    ['let', [['s#', Src]], ['xaf-st-case', Name, 's#', 's#', Flags]].

%% Classify ASCII whitespace bytes (space, tab, LF, CR) for tokenization.
% -spec xaf_ws_p(integer()) -> boolean().
xaf_ws_p(Cc) ->
    ((Cc =:= 32) orelse (Cc =:= 9) orelse (Cc =:= 10) orelse (Cc =:= 13)).

%% Identify delimiter bytes that terminate plain atoms in the Alien reader grammar.
% -spec xaf_delim_p(integer()) -> boolean().
xaf_delim_p(Cc) ->
    case xaf_ws_p(Cc) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Cc =:= 40) orelse
                (Cc =:= 41) orelse
                (Cc =:= 59) orelse
                (Cc =:= 34) orelse
                (Cc =:= 39) orelse
                (Cc =:= 44) orelse
                (Cc =:= 96))
    end.

%% Tail-recursive accumulator measuring list length without stack growth.
% -spec xaf_list_len_loop(list(A), integer()) -> integer().
xaf_list_len_loop(Xs, N) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> N;
        false -> xaf_list_len_loop(al_cdr(Xs), al_wrap((N + 1)))
    end.

%% Compute proper list length for AST/CST arity and bounds checks.
% -spec xaf_list_len(list(A)) -> integer().
xaf_list_len(Xs) ->
    xaf_list_len_loop(Xs, 0).

%% Prepend reversed elements onto a tail list in linear time.
% -spec xaf_rev_append(list(A), list(A)) -> list(A).
xaf_rev_append(Rxs, Tail) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Tail;
        false -> xaf_rev_append(al_cdr(Rxs), al_cons(al_car(Rxs), Tail))
    end.

%% Non-destructively concatenate two lists for trivia and AST item splicing.
% -spec xaf_append(list(A), list(A)) -> list(A).
xaf_append(Xs, Ys) ->
    xaf_rev_append(lists:reverse(Xs), Ys).

%% Check whether a pure predicate holds for at least one element of a list.
% -spec xaf_any_p(list(A), xaf_pred(A)) -> boolean().
xaf_any_p(Xs, Pred) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(Pred(al_car(Xs))) of
            true -> true;
            false -> xaf_any_p(al_cdr(Xs), Pred)
        end
    end.

%% Check whether a pure predicate holds for every element of a list.
% -spec xaf_all_p(list(A), xaf_pred(A)) -> boolean().
xaf_all_p(Xs, Pred) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(Pred(al_car(Xs))) of
            true -> xaf_all_p(al_cdr(Xs), Pred);
            false -> nil
        end
    end.

%% Build an indentation string using 16-, 4-, and 1-space chunks to cut allocations.
% -spec xaf_spaces_loop(integer(), xaf_strlist()) -> string().
xaf_spaces_loop(N, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> case (N >= 16) of
            true -> xaf_spaces_loop(al_wrap((N - 16)), al_cons("                ", Acc));
            false -> case (N >= 4) of
                true -> xaf_spaces_loop(al_wrap((N - 4)), al_cons("    ", Acc));
                false -> xaf_spaces_loop(al_wrap((N - 1)), al_cons(" ", Acc))
            end
        end
    end.

%% Produce an indentation prefix of ASCII spaces for emitted lines.
% -spec xaf_spaces(integer()) -> string().
xaf_spaces(N) ->
    case (N =< 0) of
        true -> "";
        false -> xaf_spaces_loop(N, nil)
    end.

%% Scan backward from a byte offset to the preceding newline to find its column.
% -spec xaf_line_col_loop(string(), integer(), integer()) -> integer().
xaf_line_col_loop(Src, Pos, I) ->
    case (I < 0) of
        true -> Pos;
        false -> case (al_at(Src, I) =:= 10) of
            true -> al_wrap((Pos - al_wrap((I + 1))));
            false -> xaf_line_col_loop(Src, Pos, al_wrap((I - 1)))
        end
    end.

%% Compute the 0-based source column of a token for span-preserving reindentation.
% -spec xaf_line_col(string(), integer()) -> integer().
xaf_line_col(Src, Pos) ->
    xaf_line_col_loop(Src, Pos, al_wrap((Pos - 1))).

%% Check whether a rendered fragment spans multiple lines to decide inline vs. block layout.
% -spec xaf_has_nl(string()) -> boolean().
xaf_has_nl(S) ->
    (bytes_find_byte(S, 0, 10) >= 0).

%% Strip trailing horizontal whitespace and CR bytes from the end of a comment slice.
% -spec xaf_trim_right_loop(string(), integer()) -> string().
xaf_trim_right_loop(S, I) ->
    case (I =< 0) of
        true -> "";
        false ->
            C = al_at(S, al_wrap((I - 1))),
            case ((C =:= 32) orelse (C =:= 9) orelse (C =:= 13)) of
                true -> xaf_trim_right_loop(S, al_wrap((I - 1)));
                false -> al_sub(S, 0, I)
            end
    end.

%% Normalize captured comment text by removing trailing spaces, tabs, and CR.
% -spec xaf_trim_right(string()) -> string().
xaf_trim_right(S) ->
    xaf_trim_right_loop(S, al_len(S)).

%% Locate the first newline byte in a string, or -1 if single-line.
% -spec xaf_first_nl_pos(string()) -> integer().
xaf_first_nl_pos(S) ->
    bytes_find_byte(S, 0, 10).

%% Scanner state shared by every raw-text scanner below; it mirrors the builtin reader's tokenizer (parse-lisp) exactly.
%% Mode: nil = at a token start (after whitespace, a delimiter or a closed literal), 1 = inside a plain atom (a `|` there is an
%% ordinary byte), 34 = inside "string", 124 = inside |symbol|. Inside a literal a backslash escapes the next byte and only the
%% matching unescaped terminator closes it (`;` `(` `"` ... are ordinary bytes there). `esc` = previous byte was an escaping
%% backslash.
%% Check whether the raw-text scanner is currently inside a string or |symbol| literal.
xaf_lit_p(M) ->
    case al_truthy(M) of true -> ((M =:= 34) orelse (M =:= 124)); false -> nil end.

%% Advance the raw-text scanner mode on one non-literal, non-comment byte.
xaf_step_mode(C) ->
    case (C =:= 34) of
        true -> 34;
        false -> case (C =:= 124) of
            true -> 124;
            false -> case al_truthy(xaf_delim_p(C)) of
                true -> nil;
                false -> 1
            end
        end
    end.

%% Mode after consuming s[i,end). A `;` outside a literal skips to the end of its line. Mode 1 never survives a line end.
xaf_scan_mode(S, I, End, M, Esc) ->
    case (I >= End) of
        true ->
            case (M =:= 1) of
                true -> nil;
                false -> M
            end;
        false ->
            C = al_at(S, I),
            case al_truthy(xaf_lit_p(M)) of
                true -> case al_truthy(Esc) of
                    true -> xaf_scan_mode(S, al_wrap((I + 1)), End, M, nil);
                    false -> case (C =:= 92) of
                        true -> xaf_scan_mode(S, al_wrap((I + 1)), End, M, true);
                        false -> case (C =:= M) of
                            true -> xaf_scan_mode(S, al_wrap((I + 1)), End, nil, nil);
                            false -> xaf_scan_mode(S, al_wrap((I + 1)), End, M, nil)
                        end
                    end
                end;
                false -> case (C =:= 59) of
                    true -> Nl = bytes_find_byte(S, I, 10),
                    case ((Nl < 0) orelse (Nl >= End)) of
                        true -> nil;
                        false -> xaf_scan_mode(S, Nl, End, nil, nil)
                    end;
                    false -> case ((M =:= 1) andalso (C =:= 124)) of
                        true -> xaf_scan_mode(S, al_wrap((I + 1)), End, 1, nil);
                        false -> xaf_scan_mode(S, al_wrap((I + 1)), End, xaf_step_mode(C), nil)
                    end
                end
            end
    end.

%% Does s[i,n) (one line, starting in mode m) contain a `;` comment outside any literal?
xaf_line_has_cmt_loop(S, I, N, M, Esc) ->
    case (I >= N) of
        true -> nil;
        false ->
            C = al_at(S, I),
            case al_truthy(xaf_lit_p(M)) of
                true -> case al_truthy(Esc) of
                    true -> xaf_line_has_cmt_loop(S, al_wrap((I + 1)), N, M, nil);
                    false -> case (C =:= 92) of
                        true -> xaf_line_has_cmt_loop(S, al_wrap((I + 1)), N, M, true);
                        false -> case (C =:= M) of
                            true -> xaf_line_has_cmt_loop(S, al_wrap((I + 1)), N, nil, nil);
                            false -> xaf_line_has_cmt_loop(S, al_wrap((I + 1)), N, M, nil)
                        end
                    end
                end;
                false -> case (C =:= 59) of
                    true -> true;
                    false -> case ((M =:= 1) andalso (C =:= 124)) of
                        true -> xaf_line_has_cmt_loop(S, al_wrap((I + 1)), N, 1, nil);
                        false -> xaf_line_has_cmt_loop(S, al_wrap((I + 1)), N, xaf_step_mode(C), nil)
                    end
                end
            end
    end.

%% Detect a live `;` comment on a rendered block's final line so closing parens break safely.
xaf_has_trailing_line_cmt(S) ->
    case (bytes_find_byte(S, 0, 59) < 0) of
        true -> nil;
        false ->
            N = al_len(S),
            Ls = xaf_find_last_nl(S, al_wrap((N - 1))),
            St = al_wrap((Ls + 1)),
            M0 = xaf_scan_mode(S, 0, St, nil, nil),
            xaf_line_has_cmt_loop(S, St, N, M0, nil)
    end.

%% Scan backward for the final newline byte to isolate a string's last line.
xaf_find_last_nl(S, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= 10) of
            true -> I;
            false -> xaf_find_last_nl(S, al_wrap((I - 1)))
        end
    end.

%% Construct a CST item pairing a node with its leading trivia and end-of-line comment.
xaf_mk_item(Triv, Node, Eol) ->
    al_vec([item, Triv, Node, Eol]).

%% Access the leading comments and blank-line markers attached to a CST item.
xaf_item_triv(It) ->
    al_at(It, 1).

%% Access the underlying CST node wrapped by an item.
xaf_item_node(It) ->
    al_at(It, 2).

%% Access the trailing same-line comment string attached to a CST item.
xaf_item_eol(It) ->
    al_at(It, 3).

%% Read the structural tag ('atom, 'quote, 'list, 'vec, or 'dot) of a CST node.
xaf_node_kind(Nd) ->
    al_at(Nd, 0).

%% Read a CST node's original source start offset (-1 for rewritten synthetic nodes).
xaf_node_start(Nd) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> al_at(Nd, 3);
        false -> case (K =:= quote) of
            true -> al_at(Nd, 3);
            false -> case (K =:= dot) of
                true -> al_at(Nd, 4);
                false -> al_at(Nd, 3)
            end
        end
    end.

%% Read a CST node's original source end offset for verbatim span emission.
xaf_node_end(Nd) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> al_at(Nd, 4);
        false -> case (K =:= quote) of
            true -> al_at(Nd, 4);
            false -> case (K =:= dot) of
                true -> al_at(Nd, 5);
                false -> al_at(Nd, 4)
            end
        end
    end.

%% Read a CST node's original starting column to compute reindentation deltas.
xaf_node_col(Nd) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> al_at(Nd, 5);
        false -> case (K =:= quote) of
            true -> al_at(Nd, 5);
            false -> case (K =:= dot) of
                true -> al_at(Nd, 6);
                false -> al_at(Nd, 5)
            end
        end
    end.

%% Distinguish symbol atoms (including |...| escapes) from strings and numeric literals.
xaf_is_sym_node(Nd) ->
    case (al_at(Nd, 0) =:= atom) of true -> al_at(Nd, 6); false -> nil end.

%% Exactly parse-lisp's number grammar (xa-std-is-int-str / xa-std-fl-lit-p): an integer is -?DIGITS; an f64 literal is
%% [+-]?DIGITS(.DIGITS)?([eE][+-]?DIGITS)? with a fraction or an exponent and nothing left over. Everything else (`+5`, `1.`,
%% `.5`, `1e`, `1abc`, `0x1f`, `-`) is a symbol.
%% Scan past a contiguous ASCII digit run for reader-exact number classification.
% -spec xaf_digits_end(string(), integer(), integer()) -> integer().
xaf_digits_end(S, I, N) ->
    case (I >= N) of
        true -> I;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> xaf_digits_end(S, al_wrap((I + 1)), N);
                false -> I
            end
    end.

%% Validate and advance past an optional float exponent (`e`/`E` with sign and digits).
xaf_exp_end(S, I, N) ->
    case ((I < N) andalso ((al_at(S, I) =:= 101) orelse (al_at(S, I) =:= 69))) of
        true ->
            J = case ((al_wrap((I + 1)) < N) andalso
                ((al_at(S, al_wrap((I + 1))) =:= 45) orelse (al_at(S, al_wrap((I + 1))) =:= 43))) of
                true -> al_wrap((I + 2));
                false -> al_wrap((I + 1))
            end,
            K = xaf_digits_end(S, J, N),
            case (K =:= J) of
                true -> -1;
                false -> K
            end;
        false -> I
    end.

%% Classify whether an unquoted atom token parses as an integer or f64 literal in parse-lisp.
xaf_atom_is_num_p(Raw) ->
    N = al_len(Raw),
    case (N =:= 0) of
        true -> nil;
        false ->
            C0 = al_at(Raw, 0),
            case (not (((C0 >= 48) andalso (C0 =< 57)) orelse (C0 =:= 45) orelse (C0 =:= 43))) of
                true -> nil;
                false ->
                    I1 = case ((C0 =:= 45) orelse (C0 =:= 43)) of
                        true -> 1;
                        false -> 0
                    end,
                    E1 = xaf_digits_end(Raw, I1, N),
                    case (E1 =:= I1) of
                        true -> nil;
                        false ->
                            Dot = ((E1 < N) andalso (al_at(Raw, E1) =:= 46)),
                            E2 = case al_truthy(Dot) of
                                true -> xaf_digits_end(Raw, al_wrap((E1 + 1)), N);
                                false -> E1
                            end,
                            case (al_truthy(Dot) andalso (E2 =:= al_wrap((E1 + 1)))) of
                                true -> nil;
                                false -> case ((not al_truthy(Dot)) andalso (E1 =:= N)) of
                                    true -> (not (C0 =:= 43));
                                    false -> E3 = xaf_exp_end(Raw, E2, N),
                                    case (E3 =:= N) of
                                        true ->
                                            case Dot of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (E3 > E2) end;
                                        false -> nil
                                    end
                                end
                            end
                    end
            end
    end.

%% Name of a |...| symbol token: the bytes between the bars with `\n` `\t` `\r` unescaped and any other `\x` read as x.
xaf_bar_name_loop(Raw, I, N, Acc) ->
    case (I >= al_wrap((N - 1))) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> case (al_at(Raw, I) =:= 92) of
            true -> E = al_at(Raw, al_wrap((I + 1))),
            xaf_bar_name_loop(
                Raw,
                al_wrap((I + 2)),
                N,
                al_cons(case (E =:= 110) of
                    true -> "\n";
                    false -> case (E =:= 116) of
                        true -> "\t";
                        false -> case (E =:= 114) of
                            true -> "\r";
                            false -> al_sub(Raw, al_wrap((I + 1)), al_wrap((I + 2)))
                        end
                    end
                end, Acc)
            );
            false -> xaf_bar_name_loop(Raw, al_wrap((I + 1)), N, al_cons(al_sub(Raw, I, al_wrap((I + 1))), Acc))
        end
    end.

%% Matching key of a symbol token. A plain atom is its lower-cased text; |name| is the SAME symbol as the plain atom `name`
%% (so it keys like it, including |t| / |T| -> "t"), except that names the reader would not read back as a symbol (nil,
%% numbers, `.`, `"`-leading names, the empty name) or names already starting with "|" get a "|" prefix so the map is
%% bijective and no plain atom, string literal, or distinct bar symbol can ever alias another.
xaf_bar_low(Raw) ->
    Name = xaf_bar_name_loop(Raw, 1, al_len(Raw), nil),
    Low = string:lowercase(Name),
    case ((Low =:= "nil") orelse
        (Name =:= ".") orelse
        (al_len(Name) =:= 0) orelse
        (al_at(Low, 0) =:= 124) orelse
        (al_at(Low, 0) =:= 34) orelse
        al_truthy(xaf_atom_is_num_p(Name))) of
        true -> ("|" ++ Low);
        false -> Low
    end.

%% Return the canonical lowercased matching key of a symbol node, or nil for non-symbols.
xaf_sym_low(Nd) ->
    case al_truthy(xaf_is_sym_node(Nd)) of
        true -> al_at(Nd, 2);
        false -> nil
    end.

%% Extract the lowercased head symbol name of a non-empty list node for form dispatch.
% -spec xaf_list_head_low(list()) -> any().
xaf_list_head_low(Nd) ->
    case (al_at(Nd, 0) =:= list) of
        true ->
            Hd = al_list_head_or(al_at(Nd, 1), nil),
            case (Hd =:= nil orelse Hd =:= []) of
                true -> nil;
                false -> xaf_sym_low(xaf_item_node(Hd))
            end;
        false -> nil
    end.

%% Scan an escaped string or |symbol| in one pass, carrying the last line start.
% -spec xaf_skip_lit_loop(string(), integer(), integer(), integer(), integer()) -> any().
xaf_skip_lit_loop(Src, I, N, Term, Ls) ->
    case (I >= N) of
        true ->
            {values, nil, case (Term =:= 34) of
    true -> "Unterminated string literal";
    false -> "Unterminated |symbol|"
end, Ls};
        false ->
            C = al_at(Src, I),
            Next = al_wrap((I + 1)),
            case (C =:= Term) of
                true -> {values, true, Next, Ls};
                false -> case (C =:= 92) of
                    true -> case (Next >= N) of
                        true -> xaf_skip_lit_loop(Src, N, N, Term, Ls);
                        false ->
                            After = al_wrap((Next + 1)),
                            xaf_skip_lit_loop(
                                Src,
                                After,
                                N,
                                Term,
                                case (al_at(Src, Next) =:= 10) of
                                    true -> After;
                                    false -> Ls
                                end
                            )
                    end;
                    false -> xaf_skip_lit_loop(
                        Src,
                        Next,
                        N,
                        Term,
                        case (C =:= 10) of
                            true -> Next;
                            false -> Ls
                        end
                    )
                end
            end
    end.

%% Check whether an ASCII string contains any uppercase A..Z byte, avoiding string-downcase allocation when already lowercase.
% local
% -spec xaf_has_upper_p(string(), integer(), integer()) -> boolean().
xaf_has_upper_p(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            C = al_at(S, I),
            case ((C >= 65) andalso (C =< 90)) of
                true -> true;
                false -> xaf_has_upper_p(S, al_wrap((I + 1)), N)
            end
    end.

%% Return `s` unchanged when already lowercase, falling back to `string-downcase` only when A..Z is present.
% local
% -spec xaf_fast_downcase(string()) -> string().
xaf_fast_downcase(S) ->
    case al_truthy(xaf_has_upper_p(S, 0, al_len(S))) of
        true -> string:lowercase(S);
        false -> S
    end.

%% Advance past contiguous horizontal ASCII whitespace (` `, `\t`, `\r`) in a tight loop.
% local
% -spec xaf_skip_horiz_ws(string(), integer(), integer()) -> integer().
xaf_skip_horiz_ws(Src, I, N) ->
    case (I >= N) of
        true -> N;
        false ->
            C = al_at(Src, I),
            case ((C =:= 32) orelse (C =:= 9) orelse (C =:= 13)) of
                true -> xaf_skip_horiz_ws(Src, al_wrap((I + 1)), N);
                false -> I
            end
    end.

%% Consume horizontal whitespace and an optional trailing `;` comment on the same line.
% -spec xaf_scan_eol_cmt(string(), integer(), integer()) -> any().
xaf_scan_eol_cmt(Src, I, N) ->
    P = xaf_skip_horiz_ws(Src, I, N),
    case ((P < N) andalso (al_at(Src, P) =:= 59)) of
        true ->
            Nl = bytes_find_byte(Src, P, 10),
            End = case (Nl < 0) of
                true -> N;
                false -> Nl
            end,
            Txt = xaf_trim_right(al_sub(Src, P, End)),
            {values, Txt, End};
        false -> {values, "", P}
    end.

%% Advance past leading trivia, also tracking current line-start offset ls in O(1).
%% Collect leading comments and blank-line separators preceding the next token.
% -spec xaf_scan_trivia_loop(string(), integer(), integer(), integer(), integer(), any()) -> any().
xaf_scan_trivia_loop(Src, I, N, Nls, Ls, Acc) ->
    case (I >= N) of
        true -> {values, lists:reverse(Acc), I, Ls};
        false ->
            C = al_at(Src, I),
            case ((C =:= 32) orelse (C =:= 9) orelse (C =:= 13)) of
                true -> xaf_scan_trivia_loop(Src, xaf_skip_horiz_ws(Src, al_wrap((I + 1)), N), N, Nls, Ls, Acc);
                false -> case (C =:= 10) of
                    true -> Next = bytes_skip_ws(Src, al_wrap((I + 1))),
                    Last = xaf_find_last_nl(Src, al_wrap((Next - 1))),
                    Blank = ((Nls > 0) orelse (Last > I)),
                    N2 = case al_truthy(Blank) of
                        true -> 2;
                        false -> 1
                    end,
                    xaf_scan_trivia_loop(
                        Src,
                        Next,
                        N,
                        N2,
                        al_wrap((Last + 1)),
                        case (al_truthy(Blank) andalso (Nls < 2)) of
                            true -> al_cons(al_cons(blank, 1), Acc);
                            false -> Acc
                        end
                    );
                    false -> case (C =:= 59) of
                        true -> Nl = bytes_find_byte(Src, I, 10),
                        End = case (Nl < 0) of
                            true -> N;
                            false -> Nl
                        end,
                        Txt = xaf_trim_right(al_sub(Src, I, End)),
                        Nxt = case (Nl < 0) of
                            true -> N;
                            false -> al_wrap((Nl + 1))
                        end,
                        Ls2 = case (Nl < 0) of
                            true -> Ls;
                            false -> al_wrap((Nl + 1))
                        end,
                        xaf_scan_trivia_loop(Src, Nxt, N, 1, Ls2, al_cons(al_cons(cmt, Txt), Acc));
                        false -> {values, lists:reverse(Acc), I, Ls}
                    end
                end
            end
    end.

%% Wrap pending quote prefixes inside-out, scanning for trailing comments only on the complete item.
% local
% -spec xaf_attach_node(string(), list(), integer(), list(list()), list({any(), any()})) -> any().
xaf_attach_node(Src, Node, EndPos, Quotes, Triv) ->
    case (Quotes =:= nil orelse Quotes =:= []) of
        true ->
            {values, Eol, Nxt} = xaf_scan_eol_cmt(Src, EndPos, al_len(Src)),
            {values, Nxt, xaf_mk_item(Triv, Node, Eol)};
        false ->
            Q = al_car(Quotes),
            Inner = xaf_mk_item(Triv, Node, ""),
            Wrapped = al_vec([quote, al_at(Q, 0), Inner, al_at(Q, 1), EndPos, al_at(Q, 2)]),
            xaf_attach_node(Src, Wrapped, EndPos, al_cdr(Quotes), al_at(Q, 3))
    end.

%% Dotted pairs follow parse-lisp exactly: a bare unquoted `.` token is a normal item until its list closes; it is the
%% dotted-pair marker only when it is the PENULTIMATE item and at least one item precedes it (so `(. a)`, `(a . b c)` and
%% `#(. 1)` keep `.` as an ordinary symbol, while `(a . b)` is dotted and `#(a . b)` is rejected). A quoted dot (`'.`) or
%% the symbol |.| is never a marker (those are quote / bar nodes, not the bare atom ".").
%% Recognize a bare unquoted `.` atom that may serve as a dotted-pair separator on list close.
xaf_bare_dot_item_p(It) ->
    Nd = xaf_item_node(It),
    ((al_at(Nd, 0) =:= atom) andalso (al_at(Nd, 1) =:= ".")).

%% Check whether a reversed list's penultimate item is a bare `.` with at least one head element.
xaf_dot_penult_p(Ritems) ->
    case (is_list(Ritems) andalso Ritems =/= []) of
        true ->
            case al_pairp(al_cdr(Ritems)) of
                true ->
                    case al_pairp(al_cdr(al_cdr(Ritems))) of
                        true ->
                            xaf_bare_dot_item_p(al_car(al_cdr(Ritems)));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Fold any leading/EOL comments on the `.` separator into the dotted tail item so none are lost.
xaf_merge_dot_tail(DotIt, TailIt) ->
    Eol = xaf_item_eol(DotIt),
    Extra = case (al_len(Eol) > 0) of
        true -> [al_cons(cmt, Eol)];
        false -> nil
    end,
    xaf_mk_item(
        xaf_append(xaf_item_triv(DotIt), xaf_append(Extra, xaf_item_triv(TailIt))),
        xaf_item_node(TailIt),
        xaf_item_eol(TailIt)
    ).

%% Finish one streaming item at top level; otherwise tail-call the specialized reader.
% @macro
xaf_parse_next(Single, Loop, Src, Pos, N, Ls, Frames, Item, Ritems) ->
    Resume = [Loop, Src, Pos, N, Ls, Frames, nil, [cons, Item, Ritems]],
    case al_truthy(Single) of
        true -> ['if', [null, Frames], [values, [quote, ok], Item, Pos, Ls], Resume];
        false -> Resume
    end.

%% Preserve the two reader result protocols without branching on mode at runtime.
% @macro
xaf_parse_error(Single, Msg, Pos, Ls) ->
    case al_truthy(Single) of
        true -> [values, [quote, err], Msg, Pos, Ls];
        false -> [values, nil, Msg, nil]
    end.

%% Generate the shared EOL fast path, with the appropriate top-level continuation.
% @macro
xaf_define_parse_add(Single, Name, Loop) ->
    ['def-', Name, [[src, str], ['end-pos', i64], [n, i64], [ls, i64], [frames, [list, vec]], [quotes, [list, vec]], [triv, [list, pair]], [ritems, [list, vec]], [node, vec]], ['cond', [['not', [null, quotes]], [bind, [next, item], ['xaf-attach-node', src, node, 'end-pos', quotes, triv], ['xaf-parse-next', Single, Loop, src, next, n, ls, frames, item, ritems]]], [['fx>=', 'end-pos', n], ['xaf-parse-next', Single, Loop, src, n, n, ls, frames, [vec, [quote, item], triv, node, ""], ritems]], [true, ['let', [[c1, [byte, src, 'end-pos']]], ['cond', [['or', ['fx=', c1, 41], ['fx=', c1, 10]], ['xaf-parse-next', Single, Loop, src, 'end-pos', n, ls, frames, [vec, [quote, item], triv, node, ""], ritems]], [['and', ['fx=', c1, 32], ['fx<', ['fx+', 'end-pos', 1], n], ['let', [[c2, [byte, src, ['fx+', 'end-pos', 1]]]], ['and', ['fx>', c2, 32], ['not', ['fx=', c2, 59]]]]], ['xaf-parse-next', Single, Loop, src, ['fx+', 'end-pos', 1], n, ls, frames, [vec, [quote, item], triv, node, ""], ritems]], [true, [bind, [eol, next], ['xaf-scan-eol-cmt', src, 'end-pos', n], ['xaf-parse-next', Single, Loop, src, next, n, ls, frames, [vec, [quote, item], triv, node, eol], ritems]]]]]]]].

%% Generate both readers from one scanner so full and streaming mode recognize identical tokens.
% @macro
xaf_define_parse_loop(Single, Loop, Attach) ->
    ['def-', Loop, [[src, str], [i, i64], [n, i64], [ls, i64], [frames, [list, vec]], [quotes, [list, vec]], [ritems, [list, vec]]], [bind, [triv, p, ls1], ['if', ['and', ['fx<', i, n], ['let', [[c0, [byte, src, i]]], ['and', ['fx>', c0, 32], ['not', ['fx=', c0, 59]]]]], [values, nil, i, ls], ['xaf-scan-trivia-loop', src, i, n, 0, ls, nil]], ['if', ['fx>=', p, n], ['if', ['or', [pairp, frames], [pairp, quotes]], ['xaf-parse-error', Single, "Unclosed '(' or '#(' or dangling quote", n, ls1], case al_truthy(Single) of
    true -> [values, [quote, eof], nil, n, ls1];
    false -> [values, true, [reverse, ritems], triv]
end], ['let', [[c, [byte, src, p]]], ['cond', [['or', ['fx=', c, 39], ['fx=', c, 96], ['fx=', c, 44]], ['let*', [[splice, ['and', ['fx=', c, 44], ['fx<', ['fx+', p, 1], n], ['fx=', [byte, src, ['fx+', p, 1]], 64]]], [qstr, ['cond', [['fx=', c, 39], "'"], [['fx=', c, 96], "`"], [splice, ",@"], [true, ","]]], [next, ['fx+', p, ['if', splice, 2, 1]]]], [Loop, src, next, n, ls1, frames, [cons, [vec, qstr, p, ['fx-', p, ls1], triv], quotes], ritems]]], [['or', ['fx=', c, 40], ['and', ['fx=', c, 35], ['fx<', ['fx+', p, 1], n], ['fx=', [byte, src, ['fx+', p, 1]], 40]]], ['let', [[fr, [vec, ['if', ['fx=', c, 40], [quote, list], [quote, vec]], p, ['fx-', p, ls1], ritems, quotes, triv]]], [Loop, src, ['fx+', p, ['if', ['fx=', c, 40], 1, 2]], n, ls1, [cons, fr, frames], nil, nil]]], [['fx=', c, 41], ['if', ['or', [null, frames], [pairp, quotes]], ['xaf-parse-error', Single, "Unexpected ')'", p, ls1], ['let*', [[fr, [car, frames]], [kind, [at, fr, 0]], [start, [at, fr, 1]], [col, [at, fr, 2]], ['end-pos', ['fx+', p, 1]], [dotted, ['xaf-dot-penult-p', ritems]]], ['if', ['and', dotted, [eq, kind, [quote, vec]]], ['xaf-parse-error', Single, "Dotted pair syntax not allowed inside vector literal", p, ls1], ['let', [[node, ['if', dotted, [vec, [quote, dot], [reverse, [cddr, ritems]], ['xaf-merge-dot-tail', [cadr, ritems], [car, ritems]], triv, start, 'end-pos', col], [vec, kind, [reverse, ritems], triv, start, 'end-pos', col]]]], [Attach, src, 'end-pos', n, ls1, [cdr, frames], [at, fr, 4], [at, fr, 5], [at, fr, 3], node]]]]]], [['or', ['fx=', c, 34], ['fx=', c, 124]], [bind, [ok, 'end-pos', ls2], ['xaf-skip-lit-loop', src, ['fx+', p, 1], n, c, ls1], ['if', [null, ok], ['xaf-parse-error', Single, 'end-pos', p, ls1], ['let*', [[raw, [sub, src, p, 'end-pos']], [node, [vec, [quote, atom], raw, ['if', ['fx=', c, 34], raw, ['xaf-bar-low', raw]], p, 'end-pos', ['fx-', p, ls1], ['not', ['fx=', c, 34]]]]], [Attach, src, 'end-pos', n, ls2, frames, quotes, triv, ritems, node]]]]], [true, ['let*', [['end-pos', ['bytes-scan-atom', src, p]], [raw, [sub, src, p, 'end-pos']], [numeric, ['and', ['or', ['fx=', c, 45], ['fx=', c, 43], ['and', ['fx>=', c, 48], ['fx<=', c, 57]]], ['xaf-atom-is-num-p', raw]]], [node, [vec, [quote, atom], raw, ['xaf-fast-downcase', raw], p, 'end-pos', ['fx-', p, ls1], ['not', numeric]]]], [Attach, src, 'end-pos', n, ls1, frames, quotes, triv, ritems, node]]]]]]]].

%% Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
% -spec xaf_shebang_end(string()) -> integer().
xaf_shebang_end(Src) ->
    N = al_len(Src),
    case ((N >= 2) andalso (al_at(Src, 0) =:= 35) andalso (al_at(Src, 1) =:= 33)) of
        true ->
            Nl = bytes_find_byte(Src, 2, 10),
            case (Nl < 0) of
                true -> N;
                false -> al_wrap((Nl + 1))
            end;
        false -> 0
    end.

%% Parse Alien source text into top-level CST items plus trailing end-of-file trivia.
xaf_parse_cst(Src) ->
    N = al_len(Src),
    SbEnd = xaf_shebang_end(Src),
    Start = case ((SbEnd > 0) andalso (al_at(Src, al_wrap((SbEnd - 1))) =:= 10)) of
        true -> al_wrap((SbEnd - 1));
        false -> SbEnd
    end,
    xaf_parse_loop(Src, Start, N, SbEnd, nil, nil, nil).

%% Reject special forms and control constructs that cannot be safely rewritten into `->>` steps.
xaf_thread_bad_head_p(Hn) ->
    ((Hn =:= "quote") orelse
        (Hn =:= "quasiquote") orelse
        (Hn =:= "unquote") orelse
        (Hn =:= "unquote-splicing") orelse
        (Hn =:= "defmacro") orelse
        (Hn =:= "__xa_vec_lit") orelse
        (Hn =:= "if") orelse
        (Hn =:= "cond") orelse
        (Hn =:= "case") orelse
        (Hn =:= "match") orelse
        (Hn =:= "recv-match") orelse
        (Hn =:= "let") orelse
        (Hn =:= "let*") orelse
        (Hn =:= "par-let") orelse
        (Hn =:= "mv-let") orelse
        (Hn =:= "bind") orelse
        (Hn =:= "lambda") orelse
        (Hn =:= "progn") orelse
        (Hn =:= "and") orelse
        (Hn =:= "or") orelse
        (Hn =:= "def") orelse
        (Hn =:= "defun") orelse
        (Hn =:= "def-") orelse
        (Hn =:= "defun-local") orelse
        (Hn =:= "struct") orelse
        (Hn =:= "defstruct") orelse
        (Hn =:= "data") orelse
        (Hn =:= "module") orelse
        (Hn =:= "trait") orelse
        (Hn =:= "impl") orelse
        (Hn =:= "import") orelse
        (Hn =:= "export") orelse
        (Hn =:= "extern-c") orelse
        (Hn =:= "export-c") orelse
        (Hn =:= "ffi-callback") orelse
        (Hn =:= "c-fn") orelse
        (Hn =:= "setq") orelse
        (Hn =:= "defvar") orelse
        (Hn =:= "while") orelse
        (Hn =:= "with-arena") orelse
        (Hn =:= "catch-return") orelse
        (Hn =:= "return-val") orelse
        (Hn =:= "values") orelse
        (Hn =:= "future") orelse
        (Hn =:= "map") orelse
        (Hn =:= "->>")).

%% Check whether a node is a colon-prefixed keyword symbol (e.g., `:field`).
xaf_is_kw_sym_p(Nd) ->
    case al_truthy(xaf_is_sym_node(Nd)) of
        true ->
            begin
                S = al_at(Nd, 2),
                ((al_len(S) > 1) andalso (al_at(S, 0) =:= 58))
            end;
        false -> nil
    end.

%% Detect keyword arguments in a call so keyword-macro invocations are never threaded.
% -spec xaf_has_kw_arg_p(list(list())) -> boolean().
xaf_has_kw_arg_p(Items) ->
    xaf_any_p(Items, fun(It) -> xaf_is_kw_sym_p(xaf_item_node(It)) end).

%% Test whether `name` is registered in `bound`'s macro set without allocating a prefixed lookup key.
% local
% -spec xaf_has_mac_p(string(), map()) -> boolean().
xaf_has_mac_p(Name, Bound) ->
    Ms = maps:get("__xaf_mac_set__", Bound, nil),
    ((not (Ms =:= nil orelse Ms =:= [])) andalso maps:is_key(Name, Ms)).

%% Record one macro name into `bound`'s `"__xaf_mac_set__"` sub-map.
% local
% -spec xaf_put_mac(map(), string()) -> map().
xaf_put_mac(Bmap, Name) ->
    Ms = maps:get("__xaf_mac_set__", Bmap, nil),
    al_put(Bmap, "__xaf_mac_set__", al_put(case (Ms =:= nil orelse Ms =:= []) of
    true -> #{};
    false -> Ms
end, Name, true)).

%% Record one local top-level def name into `bound`'s `"__xaf_ldef_set__"` sub-map.
% local
% -spec xaf_put_ldef(map(), string()) -> map().
xaf_put_ldef(Bmap, Name) ->
    Ls = maps:get("__xaf_ldef_set__", Bmap, nil),
    al_put(Bmap, "__xaf_ldef_set__", al_put(case (Ls =:= nil orelse Ls =:= []) of
    true -> #{};
    false -> Ls
end, Name, true)).

%% Identify calls to user-defined, compiler-internal, or opaque imported macros to block unsafe rewrites.
xaf_is_user_mac_p(Hn, Bound) ->
    case (not (Hn =:= nil orelse Hn =:= [])) of
        true ->
            case ((al_len(Hn) > 2) andalso
                (al_at(Hn, 0) =:= 120) andalso
                ((Hn =:= "xa-asm") orelse
                    (Hn =:= "xa-emit") orelse
                    (Hn =:= "xa-cmod-upd") orelse
                    (Hn =:= "xa-fnctx-upd"))) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xaf_has_mac_p(Hn, Bound) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case maps:is_key("__xaf_ext_imp__", Bound) of
                                true ->
                                    case al_truthy(begin
                                        Ls = maps:get("__xaf_ldef_set__", Bound, nil),
                                        ((Ls =:= nil orelse Ls =:= []) orelse (not maps:is_key(Hn, Ls)))
                                    end) of
                                        true ->
                                            ((not al_truthy(xaf_thread_bad_head_p(Hn))) andalso (not al_truthy(xaf_is_core_fn_p(Hn))));
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end
            end;
        false -> nil
    end.

%% Whitelist built-in core functions known not to be macros even when opaque imports are present.
xaf_is_core_fn_p(Hn) ->
    ((Hn =:= "+") orelse
        (Hn =:= "-") orelse
        (Hn =:= "*") orelse
        (Hn =:= "/") orelse
        (Hn =:= "mod") orelse
        (Hn =:= "=") orelse
        (Hn =:= "<") orelse
        (Hn =:= ">") orelse
        (Hn =:= "<=") orelse
        (Hn =:= ">=") orelse
        (Hn =:= "fx+") orelse
        (Hn =:= "fx-") orelse
        (Hn =:= "fx*") orelse
        (Hn =:= "fx/") orelse
        (Hn =:= "fxmod") orelse
        (Hn =:= "fx=") orelse
        (Hn =:= "fx<") orelse
        (Hn =:= "fx>") orelse
        (Hn =:= "fx<=") orelse
        (Hn =:= "fx>=") orelse
        (Hn =:= "cons") orelse
        (Hn =:= "car") orelse
        (Hn =:= "cdr") orelse
        (Hn =:= "cadr") orelse
        (Hn =:= "cddr") orelse
        (Hn =:= "list") orelse
        (Hn =:= "null") orelse
        (Hn =:= "not") orelse
        (Hn =:= "eq") orelse
        (Hn =:= "equal") orelse
        (Hn =:= "pairp") orelse
        (Hn =:= "symbolp") orelse
        (Hn =:= "stringp") orelse
        (Hn =:= "numberp") orelse
        (Hn =:= "append") orelse
        (Hn =:= "reverse") orelse
        (Hn =:= "nth") orelse
        (Hn =:= "len") orelse
        (Hn =:= "at") orelse
        (Hn =:= "put") orelse
        (Hn =:= "get") orelse
        (Hn =:= "has") orelse
        (Hn =:= "del") orelse
        (Hn =:= "cat") orelse
        (Hn =:= "sub") orelse
        (Hn =:= "str") orelse
        (Hn =:= "sym") orelse
        (Hn =:= "int") orelse
        (Hn =:= "vec") orelse
        (Hn =:= "map-get-or") orelse
        (Hn =:= "get-or") orelse
        (Hn =:= "vec-get-or") orelse
        (Hn =:= "pvec-get-or") orelse
        (Hn =:= "list-head-or") orelse
        (Hn =:= "try-parse-lisp") orelse
        (Hn =:= "print") orelse
        (Hn =:= "error")).

%% Register macro names (bare or module-prefixed) into the lexical bound/macro tracking map.
xaf_add_mac_names(Pfx, Mns, Acc) ->
    case (Mns =:= nil orelse Mns =:= []) of
        true -> Acc;
        false ->
            xaf_add_mac_names(
                Pfx,
                al_cdr(Mns),
                xaf_put_mac(
                    Acc,
                    case (Pfx =:= nil orelse Pfx =:= []) of
                        true -> al_car(Mns);
                        false -> (Pfx ++ "/" ++ al_car(Mns))
                    end
                )
            )
    end.

%% Gather `defmacro` names declared directly inside a `(module ...)` body.
xaf_collect_mod_macs(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
                true ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case ((Hn =:= "defmacro") andalso al_pairp(al_cdr(Xs))) of
                        true ->
                            Mn = xaf_sym_low(xaf_item_node(al_car(al_cdr(Xs)))),
                            xaf_collect_mod_macs(
                                al_cdr(Items),
                                case (Mn =:= nil orelse Mn =:= []) of
                                    true -> Acc;
                                    false -> al_cons(Mn, Acc)
                                end
                            );
                        false -> xaf_collect_mod_macs(al_cdr(Items), Acc)
                    end;
                false -> xaf_collect_mod_macs(al_cdr(Items), Acc)
            end
    end.

%% Collect exported symbol names listed inside an `(export ...)` clause.
xaf_collect_export_syms(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            S = xaf_sym_low(xaf_item_node(al_car(Items))),
            xaf_collect_export_syms(
                al_cdr(Items),
                case (S =:= nil orelse S =:= []) of
                    true -> Acc;
                    false -> al_cons(S, Acc)
                end
            )
    end.

%% Aggregate all symbols exported by a `(module ...)` body for import resolution.
xaf_collect_mod_exports(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
                true ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case (Hn =:= "export") of
                        true -> xaf_collect_mod_exports(al_cdr(Items), xaf_collect_export_syms(al_cdr(Xs), Acc));
                        false -> xaf_collect_mod_exports(al_cdr(Items), Acc)
                    end;
                false -> xaf_collect_mod_exports(al_cdr(Items), Acc)
            end
    end.

%% First-pass scope scan indexing top-level macros, local defs, and in-file module definitions.
xaf_collect_top_pass1(Items, Bmap, Mmods, Mexports) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, Bmap, Mmods, Mexports};
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
                true ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case ((Hn =:= "defmacro") andalso al_pairp(al_cdr(Xs))) of
                        true -> Mn = xaf_sym_low(xaf_item_node(al_car(al_cdr(Xs)))),
                        xaf_collect_top_pass1(
                            al_cdr(Items),
                            case (Mn =:= nil orelse Mn =:= []) of
                                true -> Bmap;
                                false -> xaf_put_mac(Bmap, Mn)
                            end,
                            Mmods,
                            Mexports
                        );
                        false -> case (al_truthy(xaf_defun_head_p(Hn)) andalso al_pairp(al_cdr(Xs))) of
                            true -> Fn = xaf_type_hdr_name(xaf_item_node(al_car(al_cdr(Xs)))),
                            xaf_collect_top_pass1(
                                al_cdr(Items),
                                case (Fn =:= nil orelse Fn =:= []) of
                                    true -> Bmap;
                                    false -> xaf_put_ldef(Bmap, Fn)
                                end,
                                Mmods,
                                Mexports
                            );
                            false -> case ((Hn =:= "module") andalso al_pairp(al_cdr(Xs))) of
                                true -> Modn = xaf_sym_low(xaf_item_node(al_car(al_cdr(Xs)))),
                                case (Modn =:= nil orelse Modn =:= []) of
                                    true -> xaf_collect_top_pass1(al_cdr(Items), Bmap, Mmods, Mexports);
                                    false ->
                                        Mmacs = xaf_collect_mod_macs(al_cdr(al_cdr(Xs)), nil),
                                        Mexps = xaf_collect_mod_exports(al_cdr(al_cdr(Xs)), nil),
                                        B2 = xaf_add_mac_names(Modn, Mmacs, Bmap),
                                        xaf_collect_top_pass1(al_cdr(Items), B2, al_put(Mmods, Modn, Mmacs), al_put(Mexports, Modn, Mexps))
                                end;
                                false -> xaf_collect_top_pass1(al_cdr(Items), Bmap, Mmods, Mexports)
                            end
                        end
                    end;
                false -> xaf_collect_top_pass1(al_cdr(Items), Bmap, Mmods, Mexports)
            end
    end.

%% Second-pass scan resolving `(import ...)` forms to propagate module macro visibility and external-import flags.
xaf_collect_imports_pass2(Items, Mmods, Bmap) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Bmap;
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
                true ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case ((Hn =:= "import") andalso al_pairp(al_cdr(Xs))) of
                        true -> Modn = xaf_sym_low(xaf_item_node(al_car(al_cdr(Xs)))),
                        case (Modn =:= nil orelse Modn =:= []) of
                            true -> xaf_collect_imports_pass2(al_cdr(Items), Mmods, Bmap);
                            false -> case (not maps:is_key(Modn, Mmods)) of
                                true -> xaf_collect_imports_pass2(al_cdr(Items), Mmods, al_put(Bmap, "__xaf_ext_imp__", true));
                                false -> Mmacs = al_map_get_or(Mmods, Modn, nil),
                                Rest = al_cdr(al_cdr(Xs)),
                                R0 = al_list_head_or(Rest, nil),
                                Kw = case (R0 =:= nil orelse R0 =:= []) of
                                    true -> nil;
                                    false -> xaf_sym_low(xaf_item_node(R0))
                                end,
                                B2 = case ((Kw =:= ":as") andalso al_pairp(al_cdr(Rest))) of
                                    true -> Al = xaf_sym_low(xaf_item_node(al_car(al_cdr(Rest)))),
                                    case (Al =:= nil orelse Al =:= []) of
                                        true -> Bmap;
                                        false -> xaf_add_mac_names(Al, Mmacs, Bmap)
                                    end;
                                    false -> xaf_add_mac_names(nil, Mmacs, Bmap)
                                end,
                                xaf_collect_imports_pass2(al_cdr(Items), Mmods, B2)
                            end
                        end;
                        false -> case ((Hn =:= "module") andalso al_pairp(al_cdr(Xs)) andalso al_pairp(al_cdr(al_cdr(Xs)))) of
                            true -> xaf_collect_imports_pass2(
                                al_cdr(Items),
                                Mmods,
                                xaf_collect_imports_pass2(al_cdr(al_cdr(Xs)), Mmods, Bmap)
                            );
                            false -> xaf_collect_imports_pass2(al_cdr(Items), Mmods, Bmap)
                        end
                    end;
                false -> xaf_collect_imports_pass2(al_cdr(Items), Mmods, Bmap)
            end
    end.

%% Collect direct `(type ...)` alias definitions and nominal `struct`/`data` declarations in one scope.
xaf_collect_scope_types(Items, Owner, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
                true ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case ((Hn =:= "type") andalso (xaf_list_len(Xs) =:= 3)) of
                        true -> HdrNd = xaf_item_node(al_car(al_cdr(Xs))),
                        Tname = xaf_type_hdr_name(HdrNd),
                        xaf_collect_scope_types(
                            al_cdr(Items),
                            Owner,
                            case (Tname =:= nil orelse Tname =:= []) of
                                true -> Acc;
                                false -> al_put(Acc, Tname, al_vec([xaf_type_hdr_tparams(HdrNd), xaf_item_node(al_nth(2, Xs)), Owner, Tname]))
                            end
                        );
                        false -> case (((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data")) andalso
                            al_pairp(al_cdr(Xs))) of
                            true -> Sname = xaf_type_hdr_name(xaf_item_node(al_car(al_cdr(Xs)))),
                            xaf_collect_scope_types(
                                al_cdr(Items),
                                Owner,
                                case ((Sname =:= nil orelse Sname =:= []) orelse maps:is_key(Sname, Acc)) of
                                    true -> Acc;
                                    false -> al_put(Acc, Sname, nominal)
                                end
                            );
                            false -> xaf_collect_scope_types(al_cdr(Items), Owner, Acc)
                        end
                    end;
                false -> xaf_collect_scope_types(al_cdr(Items), Owner, Acc)
            end
    end.

%% Collect raw local type and struct/data tables for every top-level `(module ...)` body in the file.
xaf_collect_mod_raw_types(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
                true ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case ((Hn =:= "module") andalso al_pairp(al_cdr(Xs))) of
                        true ->
                            Modn = xaf_sym_low(xaf_item_node(al_car(al_cdr(Xs)))),
                            case (Modn =:= nil orelse Modn =:= []) of
                                true -> xaf_collect_mod_raw_types(al_cdr(Items), Acc);
                                false ->
                                    Mt = xaf_collect_scope_types(al_cdr(al_cdr(Xs)), Modn, #{}),
                                    xaf_collect_mod_raw_types(
                                        al_cdr(Items),
                                        case (al_len(Mt) > 0) of
                                            true -> al_put(Acc, Modn, Mt);
                                            false -> Acc
                                        end
                                    )
                            end;
                        false -> xaf_collect_mod_raw_types(al_cdr(Items), Acc)
                    end;
                false -> xaf_collect_mod_raw_types(al_cdr(Items), Acc)
            end
    end.

%% Overlay all key-value entries from one scope map onto another.
xaf_merge_map_keys(Ks, Src, Dst) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dst;
        false ->
            K = al_car(Ks),
            xaf_merge_map_keys(al_cdr(Ks), Src, al_put(Dst, K, maps:get(K, Src, nil)))
    end.

%% Bind exported module type aliases and nominal types into an importing scope map respecting `:as` and `:only`.
xaf_bind_imp_types_loop(Exps, Mt, Pfx, Alias, Onlymap, HasOnly, Tmap) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> Tmap;
        false ->
            Tn = al_car(Exps),
            case (not maps:is_key(Tn, Mt)) of
                true -> xaf_bind_imp_types_loop(al_cdr(Exps), Mt, Pfx, Alias, Onlymap, HasOnly, Tmap);
                false ->
                    Ent = maps:get(Tn, Mt, nil),
                    InOnly = ((not al_truthy(HasOnly)) orelse maps:is_key(Tn, Onlymap)),
                    T1 = case ((Alias =:= nil orelse Alias =:= []) orelse al_truthy(InOnly)) of
                        true -> al_put(Tmap, (Pfx ++ "/" ++ Tn), Ent);
                        false -> Tmap
                    end,
                    T2 = case ((Alias =:= nil orelse Alias =:= []) andalso al_truthy(InOnly)) of
                        true -> al_put(T1, Tn, Ent);
                        false -> T1
                    end,
                    xaf_bind_imp_types_loop(al_cdr(Exps), Mt, Pfx, Alias, Onlymap, HasOnly, T2)
            end
    end.

%% Apply in-file `(import ...)` clauses in one scope to bring exported module type aliases into view.
xaf_apply_type_imports(Items, RawMtypes, Mexports, Tmap) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Tmap;
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
                true ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case ((Hn =:= "import") andalso al_pairp(al_cdr(Xs))) of
                        true ->
                            Modn = xaf_sym_low(xaf_item_node(al_car(al_cdr(Xs)))),
                            case ((Modn =:= nil orelse Modn =:= []) orelse (not maps:is_key(Modn, RawMtypes))) of
                                true -> xaf_apply_type_imports(al_cdr(Items), RawMtypes, Mexports, Tmap);
                                false ->
                                    {values, Ok, Alias, Onlymap, Onlykeys, HasOnly} = xaf_parse_macros_imp_opts(al_cdr(al_cdr(Xs)), nil, #{}, nil, nil),
                                    case (Ok =:= nil orelse Ok =:= []) of
                                        true -> xaf_apply_type_imports(al_cdr(Items), RawMtypes, Mexports, Tmap);
                                        false ->
                                            Pfx = case (Alias =:= nil orelse Alias =:= []) of
                                                true -> Modn;
                                                false -> Alias
                                            end,
                                            Exps = al_map_get_or(Mexports, Modn, nil),
                                            Mt = maps:get(Modn, RawMtypes, nil),
                                            xaf_apply_type_imports(
                                                al_cdr(Items),
                                                RawMtypes,
                                                Mexports,
                                                xaf_bind_imp_types_loop(Exps, Mt, Pfx, Alias, Onlymap, HasOnly, Tmap)
                                            )
                                    end
                            end;
                        false -> xaf_apply_type_imports(al_cdr(Items), RawMtypes, Mexports, Tmap)
                    end;
                false -> xaf_apply_type_imports(al_cdr(Items), RawMtypes, Mexports, Tmap)
            end
    end.

%% Build per-module effective type maps combining top-level types, module imports, and local overrides.
xaf_build_mod_type_maps(Items, TopRaw, RawMtypes, Mexports, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
                true ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case ((Hn =:= "module") andalso al_pairp(al_cdr(Xs))) of
                        true ->
                            Modn = xaf_sym_low(xaf_item_node(al_car(al_cdr(Xs)))),
                            case (Modn =:= nil orelse Modn =:= []) of
                                true -> xaf_build_mod_type_maps(al_cdr(Items), TopRaw, RawMtypes, Mexports, Acc);
                                false ->
                                    MRaw = al_map_get_or(RawMtypes, Modn, #{}),
                                    MImp = xaf_apply_type_imports(al_cdr(al_cdr(Xs)), RawMtypes, Mexports, TopRaw),
                                    MTmap = xaf_merge_map_keys(maps:keys(MRaw), MRaw, MImp),
                                    xaf_build_mod_type_maps(al_cdr(Items), TopRaw, RawMtypes, Mexports, al_put(Acc, Modn, MTmap))
                            end;
                        false -> xaf_build_mod_type_maps(al_cdr(Items), TopRaw, RawMtypes, Mexports, Acc)
                    end;
                false -> xaf_build_mod_type_maps(al_cdr(Items), TopRaw, RawMtypes, Mexports, Acc)
            end
    end.

%% Collect the `!`-prefixed effect-variable names of one parameterized header `(Name !e ...)`.
xaf_collect_hdr_evars(Pitems, Acc) ->
    case (Pitems =:= nil orelse Pitems =:= []) of
        true -> Acc;
        false ->
            Pn = xaf_item_node(al_car(Pitems)),
            case (al_truthy(xaf_is_sym_node(Pn)) andalso
                al_truthy(begin
                    S = al_at(Pn, 2),
                    ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33))
                end)) of
                true -> xaf_collect_hdr_evars(al_cdr(Pitems), al_put(Acc, al_at(Pn, 2), true));
                false -> xaf_collect_hdr_evars(al_cdr(Pitems), Acc)
            end
    end.

%% Scan a scope's `type`/`struct`/`data`/`def` headers (descending into inline modules) for declared
%% effect variables, so `!e` in a type argument is never mistaken for a unique `!Type` marker.
xaf_collect_evars_items(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case (not ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1)))) of
                true -> xaf_collect_evars_items(al_cdr(Items), Acc);
                false ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case ((Hn =:= "module") andalso al_pairp(al_cdr(Xs))) of
                        true -> xaf_collect_evars_items(al_cdr(Items), xaf_collect_evars_items(al_cdr(al_cdr(Xs)), Acc));
                        false -> case (al_truthy(xaf_trait_impl_head_p(Hn)) andalso al_pairp(al_cdr(Xs))) of
                            true -> {values, Hdr, Members} = xaf_split_trait_impl_hdr(Hn, al_cdr(Xs)),
                            H0 = xaf_item_node(al_car(Hdr)),
                            Acc1 = case ((Hn =:= "trait") andalso (al_at(H0, 0) =:= list) andalso al_pairp(al_at(H0, 1))) of
                                true -> xaf_collect_hdr_evars(al_cdr(al_at(H0, 1)), Acc);
                                false -> case ((Hn =:= "impl") andalso
                                    al_pairp(al_cdr(Hdr)) andalso
                                    (al_at(H0, 0) =:= list) andalso
                                    al_pairp(al_at(H0, 1))) of
                                    true -> xaf_collect_hdr_evars(al_at(H0, 1), Acc);
                                    false -> Acc
                                end
                            end,
                            xaf_collect_evars_items(al_cdr(Items), xaf_collect_evars_items(Members, Acc1));
                            false -> case (((Hn =:= "type") orelse
                                    (Hn =:= "struct") orelse
                                    (Hn =:= "defstruct") orelse
                                    (Hn =:= "data") orelse
                                    (Hn =:= "def") orelse
                                    (Hn =:= "def-") orelse
                                    (Hn =:= "defun") orelse
                                    (Hn =:= "defun-local")) andalso
                                al_pairp(al_cdr(Xs))) of
                                true -> Hdr_1 = xaf_item_node(al_car(al_cdr(Xs))),
                                xaf_collect_evars_items(
                                    al_cdr(Items),
                                    case ((al_at(Hdr_1, 0) =:= list) andalso al_pairp(al_at(Hdr_1, 1))) of
                                        true -> xaf_collect_hdr_evars(al_cdr(al_at(Hdr_1, 1)), Acc);
                                        false -> Acc
                                    end
                                );
                                false -> xaf_collect_evars_items(al_cdr(Items), Acc)
                            end
                        end
                    end
            end
    end.

%% Attach top-level and per-module type-alias maps onto the scope map when any type declarations exist.
xaf_attach_type_maps(Items, Mexports, Bmap) ->
    TopRaw = xaf_collect_scope_types(Items, "", #{}),
    RawMtypes = xaf_collect_mod_raw_types(Items, #{}),
    case ((al_len(TopRaw) =:= 0) andalso (al_len(RawMtypes) =:= 0)) of
        true -> Bmap;
        false ->
            TopTmap = xaf_apply_type_imports(Items, RawMtypes, Mexports, TopRaw),
            AllTmaps = xaf_build_mod_type_maps(Items, TopRaw, RawMtypes, Mexports, al_put(#{}, "", TopTmap)),
            al_put(al_put(Bmap, "__xaf_types__", TopTmap), "__xaf_mtypes__", AllTmaps)
    end.

%% Run both collection passes to build the macro/def/type-alias map alongside per-module macro and export tables.
xaf_collect_macros_with_mods(Items, Acc) ->
    {values, B1, Mmods, Mexports} = xaf_collect_top_pass1(Items, Acc, #{}, #{}),
    B2 = xaf_collect_imports_pass2(Items, Mmods, B1),
    Evars = xaf_collect_evars_items(Items, #{}),
    B2e = case (al_len(Evars) =:= 0) of
        true -> B2;
        false -> al_put(B2, "__xaf_evars__", Evars)
    end,
    B3 = xaf_attach_type_maps(Items, Mexports, B2e),
    {values, B3, Mmods, Mexports}.

%% Convenience wrapper returning the collected macro map and per-module macro table.
xaf_collect_macros_with_mmods(Items, Acc) ->
    {values, B2, Mmods, Mexports} = xaf_collect_macros_with_mods(Items, Acc),
    {values, B2, Mmods}.

%% Convenience wrapper returning only the collected macro/def visibility map.
xaf_collect_macros_loop(Items, Acc) ->
    {values, B2, Mmods, Mexports} = xaf_collect_macros_with_mods(Items, Acc),
    B2.

%% Push the CST nodes of an item list onto an explicit traversal stack.
xaf_push_item_nodes(Items, Stk) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Stk;
        false -> xaf_push_item_nodes(al_cdr(Items), al_cons(xaf_item_node(al_car(Items)), Stk))
    end.

%% Push CST nodes paired with their current quasiquote nesting depth onto a traversal stack.
xaf_push_item_nodes_qq(Items, Qq, Stk) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Stk;
        false -> xaf_push_item_nodes_qq(al_cdr(Items), Qq, al_cons(al_cons(xaf_item_node(al_car(Items)), Qq), Stk))
    end.

%% Expand a compound CST node onto the mention-search stack while updating quasiquote depth accurately.
xaf_mentions_push_children(Nd, Qq, Rem) ->
    K = al_at(Nd, 0),
    case (K =:= quote) of
        true -> Qstr = al_at(Nd, 1),
        Inner = xaf_item_node(al_at(Nd, 2)),
        case (Qstr =:= "'") of
            true -> case (Qq =:= 0) of
                true -> Rem;
                false -> al_cons(al_cons(Inner, Qq), Rem)
            end;
            false -> case (Qstr =:= "`") of
                true -> al_cons(al_cons(Inner, al_wrap((Qq + 1))), Rem);
                false -> case ((Qstr =:= ",") orelse (Qstr =:= ",@")) of
                    true -> al_cons(al_cons(Inner, case (Qq > 0) of
    true -> al_wrap((Qq - 1));
    false -> 0
end), Rem);
                    false -> al_cons(al_cons(Inner, Qq), Rem)
                end
            end
        end;
        false -> case (K =:= vec) of
            true -> xaf_push_item_nodes_qq(al_at(Nd, 1), Qq, Rem);
            false -> case (K =:= dot) of
                true -> al_cons(al_cons(xaf_item_node(al_at(Nd, 2)), Qq), xaf_push_item_nodes_qq(al_at(Nd, 1), Qq, Rem));
                false -> case (K =:= list) of
                    true -> Items = al_at(Nd, 1),
                    case (Items =:= nil orelse Items =:= []) of
                        true -> Rem;
                        false ->
                            Hn = xaf_sym_low(xaf_item_node(al_car(Items))),
                            case (Hn =:= "quote") of
                                true -> case (Qq =:= 0) of
                                    true -> Rem;
                                    false -> xaf_push_item_nodes_qq(al_cdr(Items), Qq, Rem)
                                end;
                                false -> case (Hn =:= "quasiquote") of
                                    true -> xaf_push_item_nodes_qq(al_cdr(Items), al_wrap((Qq + 1)), Rem);
                                    false -> case ((Hn =:= "unquote") orelse (Hn =:= "unquote-splicing")) of
                                        true -> xaf_push_item_nodes_qq(
                                            al_cdr(Items),
                                            case (Qq > 0) of
                                                true -> al_wrap((Qq - 1));
                                                false -> 0
                                            end,
                                            Rem
                                        );
                                        false -> xaf_push_item_nodes_qq(Items, Qq, Rem)
                                    end
                                end
                            end
                    end;
                    false -> Rem
                end
            end
        end
    end.

%% Explicit-stack search checking whether a target symbol appears evaluated (qq=0) in a subtree.
xaf_mentions_sym_loop(Stk, Target) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Ent = al_car(Stk),
            Nd = al_car(Ent),
            Qq = al_cdr(Ent),
            Rem = al_cdr(Stk),
            case (al_at(Nd, 0) =:= atom) of
                true ->
                    case ((Qq =:= 0) andalso al_truthy(xaf_is_sym_node(Nd)) andalso (al_at(Nd, 2) =:= Target)) of
                        true -> true;
                        false -> xaf_mentions_sym_loop(Rem, Target)
                    end;
                false -> xaf_mentions_sym_loop(xaf_mentions_push_children(Nd, Qq, Rem), Target)
            end
    end.

%% Determine if a CST subtree references a symbol in evaluated position (guarding against capture).
xaf_mentions_sym(Nd, Target) ->
    xaf_mentions_sym_loop([al_cons(Nd, 0)], Target).

%% Explicit-stack search checking if any symbol from a map appears evaluated in a subtree.
xaf_mentions_any_loop(Stk, Tmap) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Ent = al_car(Stk),
            Nd = al_car(Ent),
            Qq = al_cdr(Ent),
            Rem = al_cdr(Stk),
            case (al_at(Nd, 0) =:= atom) of
                true ->
                    case ((Qq =:= 0) andalso al_truthy(xaf_is_sym_node(Nd)) andalso maps:is_key(al_at(Nd, 2), Tmap)) of
                        true -> true;
                        false -> xaf_mentions_any_loop(Rem, Tmap)
                    end;
                false -> xaf_mentions_any_loop(xaf_mentions_push_children(Nd, Qq, Rem), Tmap)
            end
    end.

%% Determine if a CST subtree references any symbol in a set (used for parallel-let safety).
xaf_mentions_any(Nd, Tmap) ->
    case (al_len(Tmap) =:= 0) of
        true -> nil;
        false -> xaf_mentions_any_loop([al_cons(Nd, 0)], Tmap)
    end.

%% t if nd contains (at quasiquote depth 0, outside quotes) a call whose head is a user/opaque macro.
%% Such calls may expand to arbitrary symbols, so textual capture checks are unsound.
xaf_has_user_mac_call_loop(Stk, Bound) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Ent = al_car(Stk),
            Nd = al_car(Ent),
            Qq = al_cdr(Ent),
            Rem = al_cdr(Stk),
            K = al_at(Nd, 0),
            case ((K =:= list) andalso (Qq =:= 0)) of
                true -> Items = al_at(Nd, 1),
                Hn = case (is_list(Items) andalso Items =/= []) of
                    true -> xaf_sym_low(xaf_item_node(al_car(Items)));
                    false -> nil
                end,
                case (Hn =:= "quote") of
                    true -> xaf_has_user_mac_call_loop(Rem, Bound);
                    false -> case al_truthy(xaf_is_user_mac_p(Hn, Bound)) of
                        true -> true;
                        false -> xaf_has_user_mac_call_loop(xaf_mentions_push_children(Nd, Qq, Rem), Bound)
                    end
                end;
                false -> case ((K =:= quote) orelse (K =:= vec) orelse (K =:= dot) orelse (K =:= list)) of
                    true -> xaf_has_user_mac_call_loop(xaf_mentions_push_children(Nd, Qq, Rem), Bound);
                    false -> xaf_has_user_mac_call_loop(Rem, Bound)
                end
            end
    end.

%% Check whether an expression contains an unquoted user/opaque macro call whose expansion could capture variables.
xaf_has_user_mac_call_p(Nd, Bound) ->
    xaf_has_user_mac_call_loop([al_cons(Nd, 0)], Bound).

%% Check whether any item in a list contains an unquoted user or opaque macro call.
xaf_items_have_user_mac_call_p(Items, Bound) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> nil;
        false -> case al_truthy(xaf_has_user_mac_call_p(xaf_item_node(al_car(Items)), Bound)) of
            true -> true;
            false -> xaf_items_have_user_mac_call_p(al_cdr(Items), Bound)
        end
    end.

%% t if nd contains (anywhere, including inside quotes) a compiler-internal __xa*/__xam* symbol.
xaf_has_internal_sym_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Nd = al_car(Stk),
            Rem = al_cdr(Stk),
            K = al_at(Nd, 0),
            case (K =:= atom) of
                true -> Low = al_at(Nd, 2),
                case (al_truthy(xaf_is_sym_node(Nd)) andalso
                    (al_len(Low) >= 4) andalso
                    al_truthy(string_eq_at(Low, 0, "__xa"))) of
                    true -> true;
                    false -> xaf_has_internal_sym_loop(Rem)
                end;
                false -> case (K =:= quote) of
                    true -> xaf_has_internal_sym_loop(al_cons(xaf_item_node(al_at(Nd, 2)), Rem));
                    false -> case ((K =:= list) orelse (K =:= vec)) of
                        true -> xaf_has_internal_sym_loop(xaf_push_item_nodes(al_at(Nd, 1), Rem));
                        false -> case (K =:= dot) of
                            true -> xaf_has_internal_sym_loop(al_cons(xaf_item_node(al_at(Nd, 2)), xaf_push_item_nodes(al_at(Nd, 1), Rem)));
                            false -> xaf_has_internal_sym_loop(Rem)
                        end
                    end
                end
            end
    end.

%% Check whether any item in a list references compiler-internal `__xa*` symbols.
xaf_items_have_internal_sym_p(Items) ->
    xaf_has_internal_sym_loop(xaf_push_item_nodes(Items, nil)).

%% Test whether any item in a list references a given symbol in evaluated position.
xaf_items_mention_sym(Items, Target) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> nil;
        false -> case al_truthy(xaf_mentions_sym(xaf_item_node(al_car(Items)), Target)) of
            true -> true;
            false -> xaf_items_mention_sym(al_cdr(Items), Target)
        end
    end.

%% Check whether a node is an atom or simple quote that cannot have evaluation side effects.
xaf_pure_atom_p(Nd) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> true;
        false -> case (K =:= quote) of
            true -> (al_at(Nd, 1) =:= "'");
            false -> case ((K =:= list) andalso (xaf_list_head_low(Nd) =:= "quote")) of
                true -> true;
                false -> nil
            end
        end
    end.

%% Verify that all intermediate arguments in a nested call are pure atoms so unwrapping preserves evaluation order.
% -spec xaf_all_pure_atoms_p(list(list())) -> boolean().
xaf_all_pure_atoms_p(Items) ->
    xaf_all_p(Items, fun(It) -> xaf_pure_atom_p(xaf_item_node(It)) end).

%% Recognize pure constant literals (nil, t, numbers, strings, quoted atoms) safe to deduplicate in guards.
xaf_pure_literal_p(Nd) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> Raw = al_at(Nd, 1),
        Low = al_at(Nd, 2),
        case (Low =:= "nil") of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case (Low =:= "t") of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        case ((al_len(Raw) > 0) andalso (al_at(Raw, 0) =:= 34)) of
                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                            _ ->
                                xaf_atom_is_num_p(Raw)
                        end
                end
        end;
        false -> case (K =:= quote) of
            true -> ((al_at(Nd, 1) =:= "'") andalso (al_at(xaf_item_node(al_at(Nd, 2)), 0) =:= atom));
            false -> case ((K =:= list) andalso
                (xaf_list_head_low(Nd) =:= "quote") andalso
                (xaf_list_len(al_at(Nd, 1)) =:= 2)) of
                true -> (al_at(xaf_item_node(al_car(al_cdr(al_at(Nd, 1)))), 0) =:= atom);
                false -> nil
            end
        end
    end.

%% Recursively compare two item lists for structural AST equality ignoring comments and spans.
xaf_node_struct_eq_list(Xs, Ys) ->
    case ((Xs =:= nil orelse Xs =:= []) andalso (Ys =:= nil orelse Ys =:= [])) of
        true -> true;
        false -> case ((Xs =:= nil orelse Xs =:= []) orelse (Ys =:= nil orelse Ys =:= [])) of
            true -> nil;
            false -> case al_truthy(xaf_node_struct_eq(xaf_item_node(al_car(Xs)), xaf_item_node(al_car(Ys)))) of
                true -> xaf_node_struct_eq_list(al_cdr(Xs), al_cdr(Ys));
                false -> nil
            end
        end
    end.

%% Compare two CST nodes for canonical structural equality (using lowercased symbol keys and atom-kind parity).
xaf_node_struct_eq(A, B) ->
    Ka = al_at(A, 0),
    Kb = al_at(B, 0),
    case (not (Ka =:= Kb)) of
        true -> nil;
        false -> case (Ka =:= atom) of
            true -> ((xaf_is_sym_node(A) =:= xaf_is_sym_node(B)) andalso (al_at(A, 2) =:= al_at(B, 2)));
            false -> case (Ka =:= quote) of
                true -> case (al_at(A, 1) =:= al_at(B, 1)) of
                    true ->
                        xaf_node_struct_eq(xaf_item_node(al_at(A, 2)), xaf_item_node(al_at(B, 2)));
                    false -> nil
                end;
                false -> case ((Ka =:= list) orelse (Ka =:= vec)) of
                    true -> xaf_node_struct_eq_list(al_at(A, 1), al_at(B, 1));
                    false -> case (Ka =:= dot) of
                        true -> case al_truthy(xaf_node_struct_eq_list(al_at(A, 1), al_at(B, 1))) of
                            true ->
                                xaf_node_struct_eq(xaf_item_node(al_at(A, 2)), xaf_item_node(al_at(B, 2)));
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Extract the bound variable name from either a plain `x` or typed `(x Type)` binding LHS.
xaf_bnd_lhs_sym(BndNd) ->
    case ((al_at(BndNd, 0) =:= list) andalso (xaf_list_len(al_at(BndNd, 1)) =:= 2)) of
        true ->
            Lhs = xaf_item_node(al_car(al_at(BndNd, 1))),
            case al_truthy(xaf_is_sym_node(Lhs)) of
                true -> al_at(Lhs, 2);
                false -> case ((al_at(Lhs, 0) =:= list) andalso
                    al_pairp(al_at(Lhs, 1)) andalso
                    al_truthy(xaf_is_sym_node(xaf_item_node(al_car(al_at(Lhs, 1)))))) of
                    true -> al_at(xaf_item_node(al_car(al_at(Lhs, 1))), 2);
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Extract the bound variable name only when the binding LHS is an untyped plain symbol.
xaf_bnd_plain_sym(BndNd) ->
    case ((al_at(BndNd, 0) =:= list) andalso (xaf_list_len(al_at(BndNd, 1)) =:= 2)) of
        true ->
            Lhs = xaf_item_node(al_car(al_at(BndNd, 1))),
            case al_truthy(xaf_is_sym_node(Lhs)) of
                true -> al_at(Lhs, 2);
                false -> nil
            end;
        false -> nil
    end.

%% Return the RHS expression item of a two-element `(lhs rhs)` let-binding node.
xaf_bnd_rhs_item(BndNd) ->
    al_car(al_cdr(al_at(BndNd, 1))).

%% Verify that a let-binding node is a well-formed 2-element list with a recognizable LHS symbol.
xaf_bnd_valid_p(BndNd) ->
    ((al_at(BndNd, 0) =:= list) andalso
        (xaf_list_len(al_at(BndNd, 1)) =:= 2) andalso
        (not al_null(xaf_bnd_lhs_sym(BndNd)))).

%% Ensure every binding in a let/let* header is well-formed before attempting flattening.
% -spec xaf_all_bnds_valid_p(list(list())) -> boolean().
xaf_all_bnds_valid_p(Bitems) ->
    xaf_all_p(Bitems, fun(It) -> xaf_bnd_valid_p(xaf_item_node(It)) end).

%% Walk parallel `let` bindings checking that no RHS mentions an earlier binder in the same header.
xaf_par_let_seq_safe_loop(Bitems, Seen, Bound) ->
    case (Bitems =:= nil orelse Bitems =:= []) of
        true -> true;
        false ->
            Bnd = xaf_item_node(al_car(Bitems)),
            Nm = xaf_bnd_lhs_sym(Bnd),
            Rhs = xaf_item_node(xaf_bnd_rhs_item(Bnd)),
            case (al_truthy(xaf_mentions_any(Rhs, Seen)) orelse
                ((al_len(Seen) > 0) andalso al_truthy(xaf_has_user_mac_call_p(Rhs, Bound)))) of
                true -> nil;
                false ->
                    xaf_par_let_seq_safe_loop(
                        al_cdr(Bitems),
                        case (Nm =:= nil orelse Nm =:= []) of
                            true -> Seen;
                            false -> al_put(Seen, Nm, true)
                        end,
                        Bound
                    )
            end
    end.

%% Decide whether a parallel `let` can be safely converted to sequential `let*` without changing scoping.
xaf_par_let_seq_safe_p(Bitems, Bound) ->
    case ((Bitems =:= nil orelse Bitems =:= []) orelse al_null(al_cdr(Bitems))) of
        true -> true;
        false -> xaf_par_let_seq_safe_loop(Bitems, #{}, Bound)
    end.

%% Distinguish effect capability markers (`!io`, `!fs`, `!ffi`, etc.) from linear/unique `!Type` annotations.
xaf_cap_sym_p(S) ->
    ((S =:= "!io") orelse
        (S =:= "!fs") orelse
        (S =:= "!fs-ro") orelse
        (S =:= "!fs-rw") orelse
        (S =:= "!net") orelse
        (S =:= "!exec") orelse
        (S =:= "!actors") orelse
        (S =:= "!jit") orelse
        (S =:= "!try") orelse
        (S =:= "!dyn") orelse
        (S =:= "!ffi") orelse
        (S =:= "!pure")).

%% Recognize built-in Alien type names and keywords so unresolved external types can be distinguished.
xaf_is_builtin_type_name_p(S) ->
    ((S =:= "any") orelse
        (S =:= "t") orelse
        (S =:= "nil") orelse
        (S =:= "_") orelse
        (S =:= "i64") orelse
        (S =:= "int") orelse
        (S =:= "fixnum") orelse
        (S =:= "num") orelse
        (S =:= "number") orelse
        (S =:= "f64") orelse
        (S =:= "float") orelse
        (S =:= "bool") orelse
        (S =:= "boolean") orelse
        (S =:= "str") orelse
        (S =:= "string") orelse
        (S =:= "sym") orelse
        (S =:= "symbol") orelse
        (S =:= "slice") orelse
        (S =:= "bytes") orelse
        (S =:= "chan") orelse
        (S =:= "f64-vec") orelse
        (S =:= "i64-vec") orelse
        (S =:= "f32-vec") orelse
        (S =:= "i32-vec") orelse
        (S =:= "u8-vec") orelse
        (S =:= "vec") orelse
        (S =:= "vector") orelse
        (S =:= "pvec") orelse
        (S =:= "map") orelse
        (S =:= "pid") orelse
        (S =:= "pair") orelse
        (S =:= "list") orelse
        (S =:= "?") orelse
        (S =:= "or") orelse
        (S =:= "tuple") orelse
        (S =:= "future") orelse
        (S =:= "fn") orelse
        (S =:= "function") orelse
        (S =:= "values") orelse
        (S =:= "struct") orelse
        (S =:= "data") orelse
        (S =:= "type") orelse
        (S =:= "module") orelse
        (S =:= "import")).

%% Test whether a symbol string is a non-capability linear/unique `!Type` marker.
xaf_bang_type_sym_p(S) ->
    ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33) andalso (not al_truthy(xaf_cap_sym_p(S)))).

%% Push type-argument CST nodes onto the uniqueness-resolution worklist under the caller's scope.
xaf_push_type_items(Items, Tmap, Tps, TopP, Stk) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Stk;
        false ->
            xaf_push_type_items(
                al_cdr(Items),
                Tmap,
                Tps,
                TopP,
                al_cons(al_vec([xaf_item_node(al_car(Items)), Tmap, Tps, TopP]), Stk)
            )
    end.

%% Return true when a parameterized type alias body can expose a type argument at top-level position.
xaf_type_alias_arg_top_p(Ebody, Etps, Ntmap) ->
    case al_truthy(xaf_is_sym_node(Ebody)) of
        true -> maps:is_key(al_at(Ebody, 2), Etps);
        false -> case ((al_at(Ebody, 0) =:= list) andalso al_pairp(al_at(Ebody, 1))) of
            true -> Hd = xaf_item_node(al_car(al_at(Ebody, 1))),
            case (not al_truthy(xaf_is_sym_node(Hd))) of
                true -> nil;
                false ->
                    Hs = al_at(Hd, 2),
                    ((Hs =:= "or") orelse
                        ((not al_truthy(xaf_is_builtin_type_name_p(Hs))) andalso
                            (not ((not (Ntmap =:= nil orelse Ntmap =:= [])) andalso (maps:get(Hs, Ntmap, nil) =:= nominal)))))
            end;
            false -> nil
        end
    end.

%% True when a `!`-prefixed type argument names an effect variable declared by a header in this file
%% (`(struct (Router !e) ...)`) rather than a linear/unique `!Type` ownership marker.
% -spec xaf_evar_sym_p(any(), any()) -> boolean().
xaf_evar_sym_p(S, Evars) ->
    ((not (Evars =:= nil orelse Evars =:= [])) andalso maps:is_key(S, Evars)).

%% Search a type annotation AST (resolving local and module-scoped `(type ...)` aliases safely
%% with cycle/DAG memoization) for any linear/unique `!Type` ownership marker.
xaf_node_has_bang_type_loop(Stk, AllTmaps, HasExtImp, Evars, Seen) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Fr = al_car(Stk),
            Rem = al_cdr(Stk),
            Nd = al_at(Fr, 0),
            Tmap = al_at(Fr, 1),
            Tps = al_at(Fr, 2),
            TopP = al_at(Fr, 3),
            K = al_at(Nd, 0),
            case al_truthy(xaf_is_sym_node(Nd)) of
                true -> S = al_at(Nd, 2),
                case al_truthy(xaf_bang_type_sym_p(S)) of
                    true -> case al_truthy(xaf_evar_sym_p(S, Evars)) of
                        true -> xaf_node_has_bang_type_loop(Rem, AllTmaps, HasExtImp, Evars, Seen);
                        false -> true
                    end;
                    false -> case ((not (Tps =:= nil orelse Tps =:= [])) andalso maps:is_key(S, Tps)) of
                        true -> xaf_node_has_bang_type_loop(Rem, AllTmaps, HasExtImp, Evars, Seen);
                        false -> case ((not (Tmap =:= nil orelse Tmap =:= [])) andalso maps:is_key(S, Tmap)) of
                            true -> Ent = maps:get(S, Tmap, nil),
                            case ((Ent =:= nominal) orelse (al_len(al_at(Ent, 0)) > 0)) of
                                true -> xaf_node_has_bang_type_loop(Rem, AllTmaps, HasExtImp, Evars, Seen);
                                false ->
                                    Eowner = al_at(Ent, 2),
                                    Ckey = (al_str(al_len(Eowner)) ++ ":" ++ Eowner ++ ":" ++ al_at(Ent, 3)),
                                    case maps:is_key(Ckey, Seen) of
                                        true -> xaf_node_has_bang_type_loop(Rem, AllTmaps, HasExtImp, Evars, Seen);
                                        false ->
                                            Ntmap = case (AllTmaps =:= nil orelse AllTmaps =:= []) of
                                                true -> Tmap;
                                                false -> al_map_get_or(AllTmaps, Eowner, Tmap)
                                            end,
                                            xaf_node_has_bang_type_loop(
                                                al_cons(al_vec([al_at(Ent, 1), Ntmap, al_at(Ent, 0), TopP]), Rem),
                                                AllTmaps,
                                                HasExtImp,
                                                Evars,
                                                al_put(Seen, Ckey, true)
                                            )
                                    end
                            end;
                            false -> case (al_truthy(TopP) andalso
                                al_truthy(HasExtImp) andalso
                                (not al_truthy(xaf_is_builtin_type_name_p(S)))) of
                                true -> true;
                                false -> xaf_node_has_bang_type_loop(Rem, AllTmaps, HasExtImp, Evars, Seen)
                            end
                        end
                    end
                end;
                false -> case (K =:= list) of
                    true -> Items = al_at(Nd, 1),
                    case (Items =:= nil orelse Items =:= []) of
                        true -> xaf_node_has_bang_type_loop(Rem, AllTmaps, HasExtImp, Evars, Seen);
                        false ->
                            HdNd = xaf_item_node(al_car(Items)),
                            Args = al_cdr(Items),
                            case (not al_truthy(xaf_is_sym_node(HdNd))) of
                                true ->
                                    xaf_node_has_bang_type_loop(
                                        xaf_push_type_items(Items, Tmap, Tps, nil, Rem),
                                        AllTmaps,
                                        HasExtImp,
                                        Evars,
                                        Seen
                                    );
                                false ->
                                    Hs = al_at(HdNd, 2),
                                    case al_truthy(xaf_bang_type_sym_p(Hs)) of
                                        true -> true;
                                        false -> case ((Hs =:= "struct") orelse (Hs =:= "fn") orelse (Hs =:= "function")) of
                                            true -> xaf_node_has_bang_type_loop(Rem, AllTmaps, HasExtImp, Evars, Seen);
                                            false -> case ((not ((not (Tps =:= nil orelse Tps =:= [])) andalso maps:is_key(Hs, Tps))) andalso
                                                (not (Tmap =:= nil orelse Tmap =:= [])) andalso
                                                maps:is_key(Hs, Tmap)) of
                                                true -> Ent_1 = maps:get(Hs, Tmap, nil),
                                                case (Ent_1 =:= nominal) of
                                                    true ->
                                                        xaf_node_has_bang_type_loop(
                                                            xaf_push_type_items(Args, Tmap, Tps, nil, Rem),
                                                            AllTmaps,
                                                            HasExtImp,
                                                            Evars,
                                                            Seen
                                                        );
                                                    false ->
                                                        Etps = al_at(Ent_1, 0),
                                                        Ebody = al_at(Ent_1, 1),
                                                        Eowner_1 = al_at(Ent_1, 2),
                                                        Ntmap_1 = case (AllTmaps =:= nil orelse AllTmaps =:= []) of
                                                            true -> Tmap;
                                                            false -> al_map_get_or(AllTmaps, Eowner_1, Tmap)
                                                        end,
                                                        ArgTop = case al_truthy(TopP) of true -> xaf_type_alias_arg_top_p(Ebody, Etps, Ntmap_1); false -> nil end,
                                                        Rem1 = xaf_push_type_items(Args, Tmap, Tps, ArgTop, Rem),
                                                        Ckey_1 = (al_str(al_len(Eowner_1)) ++ ":" ++ Eowner_1 ++ ":" ++ al_at(Ent_1, 3)),
                                                        case maps:is_key(Ckey_1, Seen) of
                                                            true -> xaf_node_has_bang_type_loop(Rem1, AllTmaps, HasExtImp, Evars, Seen);
                                                            false ->
                                                                xaf_node_has_bang_type_loop(
                                                                    al_cons(al_vec([Ebody, Ntmap_1, Etps, TopP]), Rem1),
                                                                    AllTmaps,
                                                                    HasExtImp,
                                                                    Evars,
                                                                    al_put(Seen, Ckey_1, true)
                                                                )
                                                        end
                                                end;
                                                false -> case (al_truthy(TopP) andalso
                                                    al_truthy(HasExtImp) andalso
                                                    (not ((not (Tps =:= nil orelse Tps =:= [])) andalso maps:is_key(Hs, Tps))) andalso
                                                    (not al_truthy(xaf_is_builtin_type_name_p(Hs)))) of
                                                    true -> true;
                                                    false -> xaf_node_has_bang_type_loop(
                                                        xaf_push_type_items(
                                                            Args,
                                                            Tmap,
                                                            Tps,
                                                            case (Hs =:= "or") of
                                                                true -> TopP;
                                                                false -> nil
                                                            end,
                                                            Rem
                                                        ),
                                                        AllTmaps,
                                                        HasExtImp,
                                                        Evars,
                                                        Seen
                                                    )
                                                end
                                            end
                                        end
                                    end
                            end
                    end;
                    false -> xaf_node_has_bang_type_loop(Rem, AllTmaps, HasExtImp, Evars, Seen)
                end
            end
    end.

%% Walk the CST list spines to find uniqueness annotations or imports without a work cell per token.
% local
% -spec xaf_items_have_uq_or_imp_loop(list(list()), list(list(list()))) -> boolean().
xaf_items_have_uq_or_imp_loop(Items, Stack) ->
    case (Items =:= nil orelse Items =:= []) of
        true ->
            case (is_list(Stack) andalso Stack =/= []) of
                true ->
                    xaf_items_have_uq_or_imp_loop(al_car(Stack), al_cdr(Stack));
                false -> nil
            end;
        false ->
            Nd = xaf_item_node(al_car(Items)),
            Rest = al_cdr(Items),
            Kind = al_at(Nd, 0),
            case (Kind =:= list) of
                true -> Children = al_at(Nd, 1),
                case (Children =:= nil orelse Children =:= []) of
                    true -> xaf_items_have_uq_or_imp_loop(Rest, Stack);
                    false -> case (xaf_sym_low(xaf_item_node(al_car(Children))) =:= "import") of
                        true -> true;
                        false -> xaf_items_have_uq_or_imp_loop(
                            Children,
                            case (Rest =:= nil orelse Rest =:= []) of
                                true -> Stack;
                                false -> al_cons(Rest, Stack)
                            end
                        )
                    end
                end;
                false -> case ((Kind =:= atom) andalso
                    al_truthy(al_at(Nd, 6)) andalso
                    al_truthy(begin
                        Name = al_at(Nd, 2),
                        ((al_len(Name) > 1) andalso
                            (al_at(Name, 0) =:= 33) andalso
                            (not al_truthy(xaf_cap_sym_p(Name))))
                    end)) of
                    true -> true;
                    false -> xaf_items_have_uq_or_imp_loop(Rest, Stack)
                end
            end
    end.

%% Check whether a typed binding or parameter carries (directly or via `(type ...)` aliases) a unique `!Type` annotation.
xaf_lhs_is_uniq_p(LhsNd, Bmap) ->
    case (al_at(LhsNd, 0) =:= list) of
        true ->
            case al_pairp(al_at(LhsNd, 1)) of
                true ->
                    case al_pairp(al_cdr(al_at(LhsNd, 1))) of
                        true ->
                            begin
                                Tmap = case (Bmap =:= nil orelse Bmap =:= []) of
                                    true -> nil;
                                    false -> maps:get("__xaf_types__", Bmap, nil)
                                end,
                                AllTmaps = case (Bmap =:= nil orelse Bmap =:= []) of
                                    true -> nil;
                                    false -> maps:get("__xaf_mtypes__", Bmap, nil)
                                end,
                                FnTps = case (Bmap =:= nil orelse Bmap =:= []) of
                                    true -> nil;
                                    false -> maps:get("__xaf_fn_tparams__", Bmap, nil)
                                end,
                                Evars = case (Bmap =:= nil orelse Bmap =:= []) of
                                    true -> nil;
                                    false -> maps:get("__xaf_evars__", Bmap, nil)
                                end,
                                HasExt = ((not (Bmap =:= nil orelse Bmap =:= [])) andalso maps:is_key("__xaf_ext_imp__", Bmap)),
                                xaf_node_has_bang_type_loop(
                                    [al_vec([xaf_item_node(al_car(al_cdr(al_at(LhsNd, 1)))), Tmap, FnTps, true])],
                                    AllTmaps,
                                    HasExt,
                                    Evars,
                                    #{}
                                )
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Record function/lambda/bind parameter names (tagging unique `!Type` params and skipping `&rest`) in the lexical scope map.
xaf_bind_params_map(Pitems, Bmap) ->
    case (Pitems =:= nil orelse Pitems =:= []) of
        true -> Bmap;
        false ->
            Pn = xaf_item_node(al_car(Pitems)),
            case al_truthy(xaf_is_sym_node(Pn)) of
                true -> S = al_at(Pn, 2),
                xaf_bind_params_map(
                    al_cdr(Pitems),
                    case (S =:= "&rest") of
                        true -> Bmap;
                        false -> al_put(Bmap, S, true)
                    end
                );
                false -> case ((al_at(Pn, 0) =:= list) andalso
                    al_pairp(al_at(Pn, 1)) andalso
                    al_truthy(xaf_is_sym_node(xaf_item_node(al_car(al_at(Pn, 1)))))) of
                    true -> Nm = al_at(xaf_item_node(al_car(al_at(Pn, 1))), 2),
                    case (Nm =:= "&rest") of
                        true -> xaf_bind_params_map(al_cdr(Pitems), Bmap);
                        false ->
                            Tag = case al_truthy(xaf_lhs_is_uniq_p(Pn, Bmap)) of
                                true -> uniq;
                                false -> true
                            end,
                            xaf_bind_params_map(al_cdr(Pitems), al_put(Bmap, Nm, Tag))
                    end;
                    false -> xaf_bind_params_map(al_cdr(Pitems), Bmap)
                end
            end
    end.

%% Record let-binding LHS names (tagging unique `!Type` bindings) in the lexical scope map.
xaf_bind_let_bnds_map(Bitems, Bmap) ->
    case (Bitems =:= nil orelse Bitems =:= []) of
        true -> Bmap;
        false ->
            Bnd = xaf_item_node(al_car(Bitems)),
            Nm = xaf_bnd_lhs_sym(Bnd),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xaf_bind_let_bnds_map(al_cdr(Bitems), Bmap);
                false ->
                    LhsNd = xaf_item_node(al_car(al_at(Bnd, 1))),
                    Tag = case al_truthy(xaf_lhs_is_uniq_p(LhsNd, Bmap)) of
                        true -> uniq;
                        false -> true
                    end,
                    xaf_bind_let_bnds_map(al_cdr(Bitems), al_put(Bmap, Nm, Tag))
            end
    end.

%% Record let-binding LHS names as shadowed in the lexical scope map.
xaf_bind_bnds_map(Bitems, Bmap) ->
    case (Bitems =:= nil orelse Bitems =:= []) of
        true -> Bmap;
        false ->
            Nm = xaf_bnd_lhs_sym(xaf_item_node(al_car(Bitems))),
            xaf_bind_bnds_map(
                al_cdr(Bitems),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Bmap;
                    false -> al_put(Bmap, Nm, true)
                end
            )
    end.

%% Filter blank-line entries out of trivia lists, retaining only actual comment entries.
xaf_strip_blank_triv(Triv, Acc) ->
    case (Triv =:= nil orelse Triv =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(al_car(Triv)) =:= cmt) of
            true -> xaf_strip_blank_triv(al_cdr(Triv), al_cons(al_car(Triv), Acc));
            false -> xaf_strip_blank_triv(al_cdr(Triv), Acc)
        end
    end.

%% Attach relocated comments to the front of a CST item's leading trivia so comments survive rewrites.
xaf_prepend_triv_to_item(Extra, It) ->
    case (Extra =:= nil orelse Extra =:= []) of
        true -> It;
        false -> xaf_mk_item(xaf_append(Extra, xaf_item_triv(It)), xaf_item_node(It), xaf_item_eol(It))
    end.

%% Collect both leading and EOL comments from an absorbed wrapper item for lossless relocation.
xaf_item_extra_cmts(It) ->
    Lead = xaf_strip_blank_triv(xaf_item_triv(It), nil),
    Eol = xaf_item_eol(It),
    case (al_len(Eol) > 0) of
        true -> xaf_append(Lead, [al_cons(cmt, Eol)]);
        false -> Lead
    end.

%% Create a synthetic symbol CST item with no trivia for newly synthesized form heads.
xaf_mk_sym_item(Name) ->
    xaf_mk_item(nil, al_vec([atom, Name, string:lowercase(Name), -1, -1, -1, true]), "").

%% Create a synthetic list CST node (start=-1) that will be formatted by the emitter.
xaf_mk_list_node(Items, Trail) ->
    al_vec([list, Items, Trail, -1, -1, -1]).

%% Split a non-empty list into its leading prefix elements and its final element.
% -spec xaf_split_last_loop(list(A), list(A)) -> any().
xaf_split_last_loop(Xs, Acc) ->
    case al_null(al_cdr(Xs)) of
        true -> {values, lists:reverse(Acc), al_car(Xs)};
        false -> xaf_split_last_loop(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Check whether a CST item carries any leading or end-of-line comments.
% -spec xaf_item_has_cmts_p(list()) -> boolean().
xaf_item_has_cmts_p(It) ->
    ((not al_null(xaf_strip_blank_triv(xaf_item_triv(It), nil))) orelse
        (al_len(xaf_item_eol(It)) > 0)).

%% Check whether any item in a list carries comments that would be lost or reordered by a rewrite.
% -spec xaf_items_have_cmts_p(list(list())) -> boolean().
xaf_items_have_cmts_p(Items) ->
    xaf_any_p(Items, fun xaf_item_has_cmts_p/1).

%% Match call (fn a1 ... ak target) or nested pure-arg (fn1 a... (fn2 b... target))
%% where target does not occur in intermediate args and comments will not be dropped/reordered.
%% Returns (values t step-pairs-list) in execution order, or (values nil nil).
xaf_match_thread_step(Nd, Target, AllowUnwrap, Bound) ->
    case ((not (al_at(Nd, 0) =:= list)) orelse (not al_null(xaf_strip_blank_triv(al_at(Nd, 2), nil)))) of
        true -> {values, nil, nil};
        false ->
            Items = al_at(Nd, 1),
            case ((Items =:= nil orelse Items =:= []) orelse al_null(al_cdr(Items))) of
                true -> {values, nil, nil};
                false ->
                    HdIt = al_car(Items),
                    HdNd = xaf_item_node(HdIt),
                    Hn = xaf_sym_low(HdNd),
                    case ((Hn =:= nil orelse Hn =:= []) orelse
                        (Hn =:= Target) orelse
                        al_truthy(xaf_thread_bad_head_p(Hn)) orelse
                        al_truthy(xaf_is_user_mac_p(Hn, Bound)) orelse
                        al_truthy(xaf_has_kw_arg_p(al_cdr(Items))) orelse
                        al_truthy(xaf_item_has_cmts_p(HdIt))) of
                        true -> {values, nil, nil};
                        false ->
                            {values, Mid, LastIt} = xaf_split_last_loop(al_cdr(Items), nil),
                            LastNd = xaf_item_node(LastIt),
                            case (al_truthy(xaf_items_mention_sym(Mid, Target)) orelse al_truthy(xaf_item_has_cmts_p(LastIt))) of
                                true -> {values, nil, nil};
                                false -> case (al_truthy(xaf_is_sym_node(LastNd)) andalso (al_at(LastNd, 2) =:= Target)) of
                                    true -> StepNd = case (Mid =:= nil orelse Mid =:= []) of
                                        true -> HdNd;
                                        false -> xaf_mk_list_node(al_cons(xaf_mk_item(nil, HdNd, ""), Mid), nil)
                                    end,
                                    {values, true, [al_cons(nil, StepNd)]};
                                    false -> case (al_truthy(AllowUnwrap) andalso
                                        (not (Hn =:= "f64-vec-axpy")) andalso
                                        (al_at(LastNd, 0) =:= list) andalso
                                        al_truthy(xaf_all_pure_atoms_p(Mid)) andalso
                                        (not al_truthy(xaf_items_have_cmts_p(Mid)))) of
                                        true -> {values, Ok, InnerPairs} = xaf_match_thread_step(LastNd, Target, AllowUnwrap, Bound),
                                        case (Ok =:= nil orelse Ok =:= []) of
                                            true -> {values, nil, nil};
                                            false ->
                                                StepNd_1 = case (Mid =:= nil orelse Mid =:= []) of
                                                    true -> HdNd;
                                                    false -> xaf_mk_list_node(al_cons(xaf_mk_item(nil, HdNd, ""), Mid), nil)
                                                end,
                                                {values, true, xaf_append(InnerPairs, [al_cons(nil, StepNd_1)])}
                                        end;
                                        false -> {values, nil, nil}
                                    end
                                end
                            end
                    end
            end
    end.

%% Convert matched thread-step nodes into CST items, attaching absorbed leading and EOL comments.
xaf_pairs_to_step_items(Pairs, LeadCmts, TailEol, Firstp, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Pairs),
            Extra = al_car(P),
            Nd = al_cdr(P),
            Triv = case al_truthy(Firstp) of
                true -> xaf_append(LeadCmts, Extra);
                false -> Extra
            end,
            Eol = case al_null(al_cdr(Pairs)) of
                true -> TailEol;
                false -> ""
            end,
            It = xaf_mk_item(Triv, Nd, Eol),
            xaf_pairs_to_step_items(al_cdr(Pairs), LeadCmts, TailEol, nil, al_cons(It, Acc))
    end.

%% Walk bindings backwards from body to find longest sound thread-last suffix.
%% rbitems: reversed list of binding items (b_N, b_{N-1}, ...)
%% cur-step-items: accumulated step items (in forward order)
%% absorbed: number of bindings absorbed so far
%% Returns (values prefix-bitems-rev init-item steps-items absorbed-cnt)
xaf_thread_suffix_loop(Rbitems, CurVar, CurStepItems, Absorbed, AllowUnwrap, Bound) ->
    case (Rbitems =:= nil orelse Rbitems =:= []) of
        true -> {values, nil, nil, CurStepItems, Absorbed};
        false ->
            Bi = al_car(Rbitems),
            Bnd = xaf_item_node(Bi),
            Vnm = xaf_bnd_plain_sym(Bnd),
            case ((Vnm =:= nil orelse Vnm =:= []) orelse (not (Vnm =:= CurVar))) of
                true -> {values, Rbitems, nil, CurStepItems, Absorbed};
                false ->
                    LhsIt = al_car(al_at(Bnd, 1)),
                    RhsIt = xaf_bnd_rhs_item(Bnd),
                    RhsNd = xaf_item_node(RhsIt),
                    RemRb = al_cdr(Rbitems),
                    BPre = xaf_append(xaf_strip_blank_triv(xaf_item_triv(Bi), nil), xaf_item_extra_cmts(LhsIt)),
                    BPost = xaf_append(
                        xaf_strip_blank_triv(al_at(Bnd, 2), nil),
                        case (al_len(xaf_item_eol(Bi)) > 0) of
                            true -> [al_cons(cmt, xaf_item_eol(Bi))];
                            false -> nil
                        end
                    ),
                    StepsPost = case ((is_list(CurStepItems) andalso CurStepItems =/= []) andalso
                        (not (BPost =:= nil orelse BPost =:= []))) of
                        true -> al_cons(xaf_prepend_triv_to_item(BPost, al_car(CurStepItems)), al_cdr(CurStepItems));
                        false -> CurStepItems
                    end,
                    case (RemRb =:= nil orelse RemRb =:= []) of
                        true -> {values, nil, xaf_prepend_triv_to_item(BPre, RhsIt), StepsPost, al_wrap((Absorbed + 1))};
                        false ->
                            PrevBnd = xaf_item_node(al_car(RemRb)),
                            PrevVar = xaf_bnd_plain_sym(PrevBnd),
                            case (PrevVar =:= nil orelse PrevVar =:= []) of
                                true -> {values, RemRb, xaf_prepend_triv_to_item(BPre, RhsIt), StepsPost, al_wrap((Absorbed + 1))};
                                false ->
                                    {values, Ok, StPairs} = xaf_match_thread_step(RhsNd, PrevVar, AllowUnwrap, Bound),
                                    case ((Ok =:= nil orelse Ok =:= []) orelse
                                        ((not (PrevVar =:= CurVar)) andalso al_truthy(xaf_items_mention_sym(StepsPost, PrevVar)))) of
                                        true -> {values, RemRb, xaf_prepend_triv_to_item(BPre, RhsIt), StepsPost, al_wrap((Absorbed + 1))};
                                        false ->
                                            Lead = xaf_append(BPre, xaf_strip_blank_triv(xaf_item_triv(RhsIt), nil)),
                                            NewIts = xaf_pairs_to_step_items(StPairs, Lead, xaf_item_eol(RhsIt), true, nil),
                                            xaf_thread_suffix_loop(
                                                RemRb,
                                                PrevVar,
                                                xaf_append(NewIts, StepsPost),
                                                al_wrap((Absorbed + 1)),
                                                AllowUnwrap,
                                                Bound
                                            )
                                    end
                            end
                    end
            end
    end.

%% Return the peelable leaf symbol key if an initial call peels safely to a non-unique symbol
%% without reordering side effects, borrows, or comments; otherwise nil.
xaf_peel_leaf_safe_sym(Nd, Bound) ->
    case al_truthy(xaf_is_sym_node(Nd)) of
        true -> S = al_at(Nd, 2),
        case (maps:get(S, Bound, nil) =:= uniq) of
            true -> nil;
            false -> S
        end;
        false -> case ((al_at(Nd, 0) =:= list) andalso
            al_null(xaf_strip_blank_triv(al_at(Nd, 2), nil)) andalso
            al_pairp(al_at(Nd, 1)) andalso
            al_pairp(al_cdr(al_at(Nd, 1)))) of
            true -> Items = al_at(Nd, 1),
            HdIt = al_car(Items),
            Hn = xaf_sym_low(xaf_item_node(HdIt)),
            case ((Hn =:= nil orelse Hn =:= []) orelse
                (Hn =:= "f64-vec-axpy") orelse
                al_truthy(xaf_thread_bad_head_p(Hn)) orelse
                al_truthy(xaf_is_user_mac_p(Hn, Bound)) orelse
                al_truthy(xaf_has_kw_arg_p(al_cdr(Items))) orelse
                al_truthy(xaf_item_has_cmts_p(HdIt))) of
                true -> nil;
                false ->
                    {values, Mid, LastIt} = xaf_split_last_loop(al_cdr(Items), nil),
                    case (al_truthy(xaf_all_pure_atoms_p(Mid)) andalso
                        (not al_truthy(xaf_items_have_cmts_p(Mid))) andalso
                        (not al_truthy(xaf_item_has_cmts_p(LastIt)))) of
                        true ->
                            Leaf = xaf_peel_leaf_safe_sym(xaf_item_node(LastIt), Bound),
                            case ((not (Leaf =:= nil orelse Leaf =:= [])) andalso
                                (not al_truthy(xaf_items_mention_sym(Mid, Leaf)))) of
                                true -> Leaf;
                                false -> nil
                            end;
                        false -> nil
                    end
            end;
            false -> nil
        end
    end.

%% Optionally peel init-item = (fn a1 ... ak init0) -> init0 + (fn a1 ... ak)
%% recursively while evaluation order, borrow/consume order, comment order, and !T uniqueness are preserved.
xaf_maybe_peel_init(InitIt, Steps, Bound, AllowNested) ->
    Nd = xaf_item_node(InitIt),
    case ((not (al_at(Nd, 0) =:= list)) orelse (not al_null(xaf_strip_blank_triv(al_at(Nd, 2), nil)))) of
        true -> {values, InitIt, Steps};
        false ->
            Items = al_at(Nd, 1),
            case ((Items =:= nil orelse Items =:= []) orelse al_null(al_cdr(Items))) of
                true -> {values, InitIt, Steps};
                false ->
                    HdIt = al_car(Items),
                    HdNd = xaf_item_node(HdIt),
                    Hn = xaf_sym_low(HdNd),
                    case ((Hn =:= nil orelse Hn =:= []) orelse
                        (Hn =:= "f64-vec-axpy") orelse
                        al_truthy(xaf_thread_bad_head_p(Hn)) orelse
                        al_truthy(xaf_is_user_mac_p(Hn, Bound)) orelse
                        al_truthy(xaf_has_kw_arg_p(al_cdr(Items))) orelse
                        al_truthy(xaf_item_has_cmts_p(HdIt))) of
                        true -> {values, InitIt, Steps};
                        false ->
                            {values, Mid, LastIt} = xaf_split_last_loop(al_cdr(Items), nil),
                            LastNd = xaf_item_node(LastIt),
                            OkSym = case al_truthy(xaf_is_sym_node(LastNd)) of
                                true ->
                                    ((not (maps:get(al_at(LastNd, 2), Bound, nil) =:= uniq)) andalso
                                        (not al_truthy(xaf_items_mention_sym(Mid, al_at(LastNd, 2)))) andalso
                                        (not al_truthy(xaf_items_have_user_mac_call_p(Mid, Bound))));
                                false -> nil
                            end,
                            NestLeaf = case (al_truthy(AllowNested) andalso
                                (al_at(LastNd, 0) =:= list) andalso
                                al_truthy(xaf_all_pure_atoms_p(Mid))) of
                                true -> xaf_peel_leaf_safe_sym(LastNd, Bound);
                                false -> nil
                            end,
                            OkNest = ((not (NestLeaf =:= nil orelse NestLeaf =:= [])) andalso
                                (not al_truthy(xaf_items_mention_sym(Mid, NestLeaf)))),
                            case ((al_truthy(OkSym) orelse al_truthy(OkNest)) andalso
                                (not al_truthy(xaf_item_has_cmts_p(LastIt))) andalso
                                (not al_truthy(xaf_items_have_cmts_p(Mid)))) of
                                true ->
                                    InitCmts = xaf_strip_blank_triv(xaf_item_triv(InitIt), nil),
                                    StNd = case (Mid =:= nil orelse Mid =:= []) of
                                        true -> HdNd;
                                        false -> xaf_mk_list_node(al_cons(xaf_mk_item(nil, HdNd, ""), Mid), nil)
                                    end,
                                    StIt = xaf_mk_item(nil, StNd, xaf_item_eol(InitIt)),
                                    NewInit = xaf_mk_item(InitCmts, LastNd, ""),
                                    xaf_maybe_peel_init(NewInit, al_cons(StIt, Steps), Bound, AllowNested);
                                false -> {values, InitIt, Steps}
                            end
                    end
            end
    end.

%% Match body against last-var: either a normal call (fn ... last-var) OR an existing (->> init s1 ...)
%% where init is last-var (or matches last-var) and last-var does not occur in s1...
xaf_match_thread_body(BodyIt, LastVar, AllowUnwrap, Bound) ->
    Bnd = xaf_item_node(BodyIt),
    case ((xaf_list_head_low(Bnd) =:= "->>") andalso
        al_pairp(al_cdr(al_at(Bnd, 1))) andalso
        (not al_truthy(xaf_item_has_cmts_p(al_car(al_at(Bnd, 1)))))) of
        true ->
            Args = al_cdr(al_at(Bnd, 1)),
            InitIt = al_car(Args),
            InitNd = xaf_item_node(InitIt),
            Steps = al_cdr(Args),
            Blead = xaf_strip_blank_triv(xaf_item_triv(BodyIt), nil),
            Beol = case (al_len(xaf_item_eol(BodyIt)) > 0) of
                true -> [al_cons(cmt, xaf_item_eol(BodyIt))];
                false -> nil
            end,
            Btr = xaf_append(xaf_strip_blank_triv(al_at(Bnd, 2), nil), Beol),
            case al_truthy(xaf_items_mention_sym(Steps, LastVar)) of
                true -> {values, nil, nil, nil};
                false -> case (al_truthy(xaf_is_sym_node(InitNd)) andalso
                    (al_at(InitNd, 2) =:= LastVar) andalso
                    (is_list(Steps) andalso Steps =/= [])) of
                    true -> Icmts = xaf_append(Blead, xaf_item_extra_cmts(InitIt)),
                    Steps2 = al_cons(xaf_prepend_triv_to_item(Icmts, al_car(Steps)), al_cdr(Steps)),
                    {values, true, Steps2, Btr};
                    false -> {values, Ok, Bpairs} = xaf_match_thread_step(InitNd, LastVar, AllowUnwrap, Bound),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, nil, nil};
                        false ->
                            Ilead = xaf_append(Blead, xaf_strip_blank_triv(xaf_item_triv(InitIt), nil)),
                            Psteps = xaf_pairs_to_step_items(Bpairs, Ilead, xaf_item_eol(InitIt), true, nil),
                            {values, true, xaf_append(Psteps, Steps), Btr}
                    end
                end
            end;
        false ->
            {values, Ok_1, Bpairs_1} = xaf_match_thread_step(Bnd, LastVar, AllowUnwrap, Bound),
            case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                true -> {values, nil, nil, nil};
                false ->
                    Blead_1 = xaf_strip_blank_triv(xaf_item_triv(BodyIt), nil),
                    FirstSteps = xaf_pairs_to_step_items(Bpairs_1, Blead_1, xaf_item_eol(BodyIt), true, nil),
                    {values, true, FirstSteps, nil}
            end
    end.

%% Try turning suffix of (let* bnds-it body-it) into (->> ...)
%% Requires >= 2 chained bindings (i.e. >= 3 expressions) so trivial 1-let stays readable.
xaf_try_thread_letstar(HdIt, BndsIt, BodyIt, Trail, Bound) ->
    case maps:is_key("->>", Bound) of
        true -> {values, nil, nil};
        false ->
            BndsNd = xaf_item_node(BndsIt),
            Bitems = al_at(BndsNd, 1),
            AllowUnwrap = al_null(maps:get("__xaf_uq_file__", Bound, nil)),
            case ((Bitems =:= nil orelse Bitems =:= []) orelse al_null(al_cdr(Bitems))) of
                true -> {values, nil, nil};
                false ->
                    Rbitems = lists:reverse(Bitems),
                    LastBnd = xaf_item_node(al_car(Rbitems)),
                    LastVar = xaf_bnd_plain_sym(LastBnd),
                    case (LastVar =:= nil orelse LastVar =:= []) of
                        true -> {values, nil, nil};
                        false ->
                            {values, Ok, FirstSteps0, Btrail} = xaf_match_thread_body(BodyIt, LastVar, AllowUnwrap, Bound),
                            case (Ok =:= nil orelse Ok =:= []) of
                                true -> {values, nil, nil};
                                false ->
                                    BAfter = xaf_append(
                                        xaf_strip_blank_triv(al_at(BndsNd, 2), nil),
                                        case (al_len(xaf_item_eol(BndsIt)) > 0) of
                                            true -> [al_cons(cmt, xaf_item_eol(BndsIt))];
                                            false -> nil
                                        end
                                    ),
                                    FirstSteps = case ((is_list(FirstSteps0) andalso FirstSteps0 =/= []) andalso
                                        (not (BAfter =:= nil orelse BAfter =:= []))) of
                                        true -> al_cons(xaf_prepend_triv_to_item(BAfter, al_car(FirstSteps0)), al_cdr(FirstSteps0));
                                        false -> FirstSteps0
                                    end,
                                    {values, RemRb, InitIt, Steps, Absorbed} = xaf_thread_suffix_loop(Rbitems, LastVar, FirstSteps, 0, AllowUnwrap, Bound),
                                    case (Absorbed < 2) of
                                        true -> {values, nil, nil};
                                        false ->
                                            HdCmts = xaf_append(xaf_item_extra_cmts(HdIt), xaf_strip_blank_triv(xaf_item_triv(BndsIt), nil)),
                                            Pfx = lists:reverse(RemRb),
                                            InitBound = xaf_bind_let_bnds_map(Pfx, Bound),
                                            case (maps:is_key("->>", InitBound) orelse
                                                ((not (Pfx =:= nil orelse Pfx =:= [])) andalso
                                                    (not al_null(al_cdr(Pfx))) andalso
                                                    maps:is_key("let*", Bound))) of
                                                true -> {values, nil, nil};
                                                false ->
                                                    {values, Init2, Steps2} = xaf_maybe_peel_init(InitIt, Steps, InitBound, AllowUnwrap),
                                                    Init3 = case ((Pfx =:= nil orelse Pfx =:= []) andalso (not (HdCmts =:= nil orelse HdCmts =:= []))) of
                                                        true -> xaf_prepend_triv_to_item(HdCmts, Init2);
                                                        false -> Init2
                                                    end,
                                                    ThNd = xaf_mk_list_node([xaf_mk_sym_item("->>") | al_cons(Init3, Steps2)], xaf_append(Btrail, Trail)),
                                                    case (Pfx =:= nil orelse Pfx =:= []) of
                                                        true -> {values, true, ThNd};
                                                        false ->
                                                            HdSym = case al_null(al_cdr(Pfx)) of
                                                                true -> "let";
                                                                false -> "let*"
                                                            end,
                                                            Pfx2 = case (HdCmts =:= nil orelse HdCmts =:= []) of
                                                                true -> Pfx;
                                                                false -> al_cons(xaf_prepend_triv_to_item(HdCmts, al_car(Pfx)), al_cdr(Pfx))
                                                            end,
                                                            {values, true, xaf_mk_list_node(
    [
        xaf_mk_sym_item(HdSym),
        xaf_mk_item(nil, xaf_mk_list_node(Pfx2, nil), ""),
        xaf_mk_item(nil, ThNd, "")
    ],
    nil
)}
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Transform A: Flatten nested (let ...) / (let* ...) into a single (let* ...)
%% Preserves every comment in exact source order!
xaf_flatten_let_loop(CurNd, AccBnds, AccTrail, AnyMerged, Bound) ->
    Items = al_at(CurNd, 1),
    Body = al_cdr(al_cdr(Items)),
    case ((AnyMerged =:= nil orelse AnyMerged =:= []) andalso
        ((Body =:= nil orelse Body =:= []) orelse
            (not al_null(al_cdr(Body))) orelse
            al_truthy(begin
                B0Hn = xaf_list_head_low(xaf_item_node(al_car(Body))),
                (not ((B0Hn =:= "let") orelse (B0Hn =:= "let*")))
            end))) of
        true -> {values, nil, CurNd};
        false ->
            HdIt = al_car(Items),
            Hn = xaf_sym_low(xaf_item_node(HdIt)),
            BndsIt = al_car(al_cdr(Items)),
            BndsNd = xaf_item_node(BndsIt),
            CurTrail = xaf_strip_blank_triv(al_at(CurNd, 2), nil),
            case ((not (al_at(BndsNd, 0) =:= list)) orelse
                (Body =:= nil orelse Body =:= []) orelse
                (not al_truthy(xaf_all_bnds_valid_p(al_at(BndsNd, 1))))) of
                true -> {values, nil, CurNd};
                false ->
                    Bitems = al_at(BndsNd, 1),
                    IsLet = (Hn =:= "let"),
                    SeqOk = case al_truthy(IsLet) of
                        true -> xaf_par_let_seq_safe_p(Bitems, Bound);
                        false -> true
                    end,
                    case ((AnyMerged =:= nil orelse AnyMerged =:= []) andalso (not al_truthy(SeqOk))) of
                        true -> {values, nil, CurNd};
                        false ->
                            PreBnds = xaf_append(xaf_item_extra_cmts(HdIt), xaf_strip_blank_triv(xaf_item_triv(BndsIt), nil)),
                            Bitems2 = case ((is_list(Bitems) andalso Bitems =/= []) andalso (not (PreBnds =:= nil orelse PreBnds =:= []))) of
                                true -> al_cons(xaf_prepend_triv_to_item(PreBnds, al_car(Bitems)), al_cdr(Bitems));
                                false -> Bitems
                            end,
                            Nacc = xaf_append(AccBnds, Bitems2),
                            AfterBnds0 = xaf_append(
                                case (Bitems =:= nil orelse Bitems =:= []) of
                                    true -> PreBnds;
                                    false -> nil
                                end,
                                xaf_strip_blank_triv(al_at(BndsNd, 2), nil)
                            ),
                            AfterBnds = case (al_len(xaf_item_eol(BndsIt)) > 0) of
                                true -> xaf_append(AfterBnds0, [al_cons(cmt, xaf_item_eol(BndsIt))]);
                                false -> AfterBnds0
                            end,
                            Ntrail = xaf_append(CurTrail, AccTrail),
                            case al_null(al_cdr(Body)) of
                                true -> B0It = al_car(Body),
                                B0Nd = xaf_item_node(B0It),
                                B0Hn_1 = xaf_list_head_low(B0Nd),
                                case (((B0Hn_1 =:= "let") orelse (B0Hn_1 =:= "let*")) andalso
                                    (xaf_list_len(al_at(B0Nd, 1)) >= 3) andalso
                                    al_truthy(begin
                                        Ib = xaf_item_node(al_car(al_cdr(al_at(B0Nd, 1)))),
                                        case (al_at(Ib, 0) =:= list) of
                                            true ->
                                                case al_truthy(xaf_all_bnds_valid_p(al_at(Ib, 1))) of
                                                    true ->
                                                        case (B0Hn_1 =:= "let*") of
                                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                            _ ->
                                                                xaf_par_let_seq_safe_p(al_at(Ib, 1), Bound)
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end
                                    end)) of
                                    true -> B0Lead = xaf_append(AfterBnds, xaf_strip_blank_triv(xaf_item_triv(B0It), nil)),
                                    B0Eol = case (al_len(xaf_item_eol(B0It)) > 0) of
                                        true -> [al_cons(cmt, xaf_item_eol(B0It))];
                                        false -> nil
                                    end,
                                    Iitems = al_at(B0Nd, 1),
                                    IhdIt = xaf_prepend_triv_to_item(B0Lead, al_car(Iitems)),
                                    NextNd = xaf_mk_list_node(al_cons(IhdIt, al_cdr(Iitems)), al_at(B0Nd, 2)),
                                    xaf_flatten_let_loop(NextNd, Nacc, xaf_append(B0Eol, Ntrail), true, Bound);
                                    false -> case al_truthy(AnyMerged) of
                                        true -> Body2 = case (AfterBnds =:= nil orelse AfterBnds =:= []) of
                                            true -> Body;
                                            false -> al_cons(xaf_prepend_triv_to_item(AfterBnds, al_car(Body)), al_cdr(Body))
                                        end,
                                        {values, true, xaf_mk_list_node(
    [xaf_mk_sym_item("let*") | al_cons(xaf_mk_item(nil, xaf_mk_list_node(Nacc, nil), ""), Body2)],
    Ntrail
)};
                                        false -> {values, nil, CurNd}
                                    end
                                end;
                                false -> case al_truthy(AnyMerged) of
                                    true -> Body2_1 = case (AfterBnds =:= nil orelse AfterBnds =:= []) of
                                        true -> Body;
                                        false -> al_cons(xaf_prepend_triv_to_item(AfterBnds, al_car(Body)), al_cdr(Body))
                                    end,
                                    {values, true, xaf_mk_list_node(
    [xaf_mk_sym_item("let*") | al_cons(xaf_mk_item(nil, xaf_mk_list_node(Nacc, nil), ""), Body2_1)],
    Ntrail
)};
                                    false -> {values, nil, CurNd}
                                end
                            end
                    end
            end
    end.

%% Transform C: Nested else-if chains -> (cond ...)
%% Reject `t`/`else`/`otherwise` as `if` tests when building `cond` so default clauses aren't misread.
xaf_cond_test_safe_p(TstNd) ->
    Low = xaf_sym_low(TstNd),
    (not ((Low =:= "t") orelse (Low =:= "else") orelse (Low =:= "otherwise"))).

%% Flatten a right-nested chain of 3-arg `if` forms (and trailing `cond`) into `cond` clauses while preserving comments.
xaf_collect_elseif_loop(CurNd, AccCls, AccTrail) ->
    Hn = xaf_list_head_low(CurNd),
    case ((Hn =:= "if") andalso (xaf_list_len(al_at(CurNd, 1)) =:= 4)) of
        true -> Items = al_at(CurNd, 1),
        HdIt = al_car(Items),
        TstIt = al_car(al_cdr(Items)),
        ThnIt = al_nth(2, Items),
        ElsIt = al_nth(3, Items),
        case (not al_truthy(xaf_cond_test_safe_p(xaf_item_node(TstIt)))) of
            true -> {values, lists:reverse(AccCls), xaf_mk_item(nil, CurNd, ""), AccTrail};
            false ->
                ClLead = xaf_append(xaf_item_extra_cmts(HdIt), xaf_strip_blank_triv(xaf_item_triv(TstIt), nil)),
                ClNd = xaf_mk_list_node([xaf_mk_item(nil, xaf_item_node(TstIt), xaf_item_eol(TstIt)), ThnIt], nil),
                ClIt = xaf_mk_item(ClLead, ClNd, ""),
                ElsCmts = xaf_strip_blank_triv(xaf_item_triv(ElsIt), nil),
                ElsEol = case (al_len(xaf_item_eol(ElsIt)) > 0) of
                    true -> [al_cons(cmt, xaf_item_eol(ElsIt))];
                    false -> nil
                end,
                ElsNd = xaf_item_node(ElsIt),
                CurTr = xaf_strip_blank_triv(al_at(CurNd, 2), nil),
                Ntrail = xaf_append(CurTr, AccTrail),
                case ((xaf_list_head_low(ElsNd) =:= "if") andalso
                    (xaf_list_len(al_at(ElsNd, 1)) =:= 4) andalso
                    al_truthy(xaf_cond_test_safe_p(xaf_item_node(al_car(al_cdr(al_at(ElsNd, 1))))))) of
                    true -> Eitems = al_at(ElsNd, 1),
                    Ehd = xaf_prepend_triv_to_item(ElsCmts, al_car(Eitems)),
                    Nxt = xaf_mk_list_node(al_cons(Ehd, al_cdr(Eitems)), al_at(ElsNd, 2)),
                    xaf_collect_elseif_loop(Nxt, al_cons(ClIt, AccCls), xaf_append(ElsEol, Ntrail));
                    false -> case ((xaf_list_head_low(ElsNd) =:= "cond") andalso al_pairp(al_cdr(al_at(ElsNd, 1)))) of
                        true -> Icls = al_cdr(al_at(ElsNd, 1)),
                        IhdCmts = xaf_append(ElsCmts, xaf_item_extra_cmts(al_car(al_at(ElsNd, 1)))),
                        Icls2 = case (IhdCmts =:= nil orelse IhdCmts =:= []) of
                            true -> Icls;
                            false -> al_cons(xaf_prepend_triv_to_item(IhdCmts, al_car(Icls)), al_cdr(Icls))
                        end,
                        AllCls = xaf_append(lists:reverse(al_cons(ClIt, AccCls)), Icls2),
                        InnerTr = xaf_strip_blank_triv(al_at(ElsNd, 2), nil),
                        {values, AllCls, nil, xaf_append(InnerTr, xaf_append(ElsEol, Ntrail))};
                        false -> {values, lists:reverse(al_cons(ClIt, AccCls)), ElsIt, Ntrail}
                    end
                end
        end;
        false -> {values, lists:reverse(AccCls), xaf_mk_item(nil, CurNd, ""), AccTrail}
    end.

%% Transform C: rewrite nested else-if chains into `(cond ...)` when `t` and `cond` are unshadowed.
xaf_try_elseif_to_cond(Nd, Bound) ->
    case (maps:is_key("t", Bound) orelse maps:is_key("cond", Bound)) of
        true -> {values, nil, Nd};
        false ->
            Items = al_at(Nd, 1),
            case (not (xaf_list_len(Items) =:= 4)) of
                true -> {values, nil, Nd};
                false ->
                    ElsNd = xaf_item_node(al_nth(3, Items)),
                    Ehn = xaf_list_head_low(ElsNd),
                    case (((Ehn =:= "if") andalso (xaf_list_len(al_at(ElsNd, 1)) =:= 4)) orelse
                        ((Ehn =:= "cond") andalso al_pairp(al_cdr(al_at(ElsNd, 1))))) of
                        true ->
                            {values, Cls, LastEls, Trail} = xaf_collect_elseif_loop(Nd, nil, nil),
                            case ((Cls =:= nil orelse Cls =:= []) orelse
                                ((not (LastEls =:= nil orelse LastEls =:= [])) andalso al_null(al_cdr(Cls)))) of
                                true -> {values, nil, Nd};
                                false ->
                                    AllCls = case (LastEls =:= nil orelse LastEls =:= []) of
                                        true -> Cls;
                                        false ->
                                            TCl = xaf_mk_item(
                                                xaf_strip_blank_triv(xaf_item_triv(LastEls), nil),
                                                xaf_mk_list_node(
                                                    [xaf_mk_sym_item("t"), xaf_mk_item(nil, xaf_item_node(LastEls), xaf_item_eol(LastEls))],
                                                    nil
                                                ),
                                                ""
                                            ),
                                            xaf_append(Cls, [TCl])
                                    end,
                                    {values, true, xaf_mk_list_node(al_cons(xaf_mk_sym_item("cond"), AllCls), Trail)}
                            end;
                        false -> {values, nil, Nd}
                    end
            end
    end.

%% Transform D: (if c1 (if c2 body alt) alt) -> (if (and c1 c2) body alt)
%% Check that an existing `(and ...)` test has no inner wrapper comments blocking argument splicing.
xaf_and_splice_ok_p(Nd) ->
    case ((xaf_list_head_low(Nd) =:= "and") andalso al_pairp(al_cdr(al_at(Nd, 1)))) of
        true ->
            ((not al_truthy(xaf_item_has_cmts_p(al_car(al_at(Nd, 1))))) andalso
                al_null(xaf_strip_blank_triv(al_at(Nd, 2), nil)));
        false -> true
    end.

%% Extract the operand list of an `(and ...)` node, or wrap a non-`and` test as a singleton list.
xaf_and_parts(Nd) ->
    case ((xaf_list_head_low(Nd) =:= "and") andalso al_pairp(al_cdr(al_at(Nd, 1)))) of
        true -> al_cdr(al_at(Nd, 1));
        false -> [xaf_mk_item(nil, Nd, "")]
    end.

%% Transform D: collapse `(if c1 (if c2 body alt) alt)` with identical pure-literal `alt` into `(if (and c1 c2) body alt)`.
xaf_try_then_guard(Nd, Bound) ->
    case maps:is_key("and", Bound) of
        true -> {values, nil, Nd};
        false ->
            Items = al_at(Nd, 1),
            case (not (xaf_list_len(Items) =:= 4)) of
                true -> {values, nil, Nd};
                false ->
                    Hd1It = al_car(Items),
                    Tst1It = al_car(al_cdr(Items)),
                    Thn1It = al_nth(2, Items),
                    Els1It = al_nth(3, Items),
                    Thn1Nd = xaf_item_node(Thn1It),
                    Els1Nd = xaf_item_node(Els1It),
                    case ((xaf_list_head_low(Thn1Nd) =:= "if") andalso
                        (xaf_list_len(al_at(Thn1Nd, 1)) =:= 4) andalso
                        al_truthy(xaf_pure_literal_p(Els1Nd)) andalso
                        al_truthy(xaf_node_struct_eq(Els1Nd, xaf_item_node(al_nth(3, al_at(Thn1Nd, 1)))))) of
                        true ->
                            Titems = al_at(Thn1Nd, 1),
                            Hd2It = al_car(Titems),
                            Tst2It = al_car(al_cdr(Titems)),
                            BodyIt = al_nth(2, Titems),
                            Els2It = al_nth(3, Titems),
                            case (al_truthy(xaf_item_has_cmts_p(Hd1It)) orelse
                                al_truthy(xaf_item_has_cmts_p(Hd2It)) orelse
                                (al_len(xaf_item_eol(Tst1It)) > 0) orelse
                                (al_len(xaf_item_eol(Tst2It)) > 0) orelse
                                (al_len(xaf_item_eol(Thn1It)) > 0) orelse
                                al_truthy(xaf_item_has_cmts_p(Els2It)) orelse
                                (not al_null(xaf_strip_blank_triv(al_at(Thn1Nd, 2), nil))) orelse
                                (not al_truthy(xaf_and_splice_ok_p(xaf_item_node(Tst1It)))) orelse
                                (not al_truthy(xaf_and_splice_ok_p(xaf_item_node(Tst2It))))) of
                                true -> {values, nil, Nd};
                                false ->
                                    P1 = xaf_and_parts(xaf_item_node(Tst1It)),
                                    P2 = xaf_and_parts(xaf_item_node(Tst2It)),
                                    AndNd = xaf_mk_list_node(al_cons(xaf_mk_sym_item("and"), xaf_append(P1, P2)), nil),
                                    Cmts = xaf_append(
                                        xaf_strip_blank_triv(xaf_item_triv(Tst1It), nil),
                                        xaf_append(
                                            xaf_strip_blank_triv(xaf_item_triv(Thn1It), nil),
                                            xaf_strip_blank_triv(xaf_item_triv(Tst2It), nil)
                                        )
                                    ),
                                    {values, true, xaf_mk_list_node(
    [xaf_mk_sym_item("if"), xaf_mk_item(Cmts, AndNd, ""), BodyIt, Els1It],
    al_at(Nd, 2)
)}
                            end;
                        false -> {values, nil, Nd}
                    end
            end
    end.

%% Exact match with lib/macros.aln valid-binder-p on lowercased symbol name.
xaf_valid_macro_binder_p(Low) ->
    case (Low =:= nil orelse Low =:= []) of
        true -> nil;
        false ->
            N = al_len(Low),
            case (N =:= 0) of
                true -> nil;
                false -> case (Low =:= "nil") of
                    true -> nil;
                    false -> case (Low =:= "|nil") of
                        true -> nil;
                        false -> case (Low =:= "|") of
                            true -> nil;
                            false -> case (Low =:= "t") of
                                true -> nil;
                                false -> case (al_at(Low, 0) =:= 58) of
                                    true -> nil;
                                    false -> case (al_at(Low, 0) =:= 33) of
                                        true -> nil;
                                        false -> case (Low =:= "&rest") of
                                            true -> nil;
                                            false -> case (Low =:= "quote") of
                                                true -> nil;
                                                false -> case (Low =:= "quasiquote") of
                                                    true -> nil;
                                                    false -> case (Low =:= "unquote") of
                                                        true -> nil;
                                                        false -> case (Low =:= "unquote-splicing") of
                                                            true -> nil;
                                                            false -> case ((N >= 5) andalso (al_sub(Low, 0, 5) =:= "__xa_")) of
                                                                true -> nil;
                                                                false -> case ((N >= 6) andalso (al_sub(Low, 0, 6) =:= "__xam_")) of
                                                                    true -> nil;
                                                                    false -> case ((N >= 7) andalso (al_sub(Low, 0, 7) =:= "xa-std-")) of
                                                                        true -> nil;
                                                                        false -> case (bytes_find_byte(Low, 0, 47) >= 0) of
                                                                            true -> nil;
                                                                            false -> true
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

%% Check whether a lowercased symbol ends with `#` (auto-gensym suffix syntax).
xaf_has_trailing_hash_p(Low) ->
    case (Low =:= nil orelse Low =:= []) of
        true -> nil;
        false ->
            N = al_len(Low),
            ((N >= 2) andalso (al_at(Low, al_wrap((N - 1))) =:= 35))
    end.

%% Test whether a CST node is a symbol ending with `#`.
xaf_has_trailing_hash_node_p(Nd) ->
    case al_truthy(xaf_is_sym_node(Nd)) of
        true ->
            xaf_has_trailing_hash_p(al_at(Nd, 2));
        false -> nil
    end.

%% Identify valid auto-gensym names (`foo#`, excluding keywords, caps, and qualified paths).
xaf_is_gs_sym_p(Low) ->
    case (Low =:= nil orelse Low =:= []) of
        true -> nil;
        false ->
            N = al_len(Low),
            ((N >= 2) andalso
                (al_at(Low, al_wrap((N - 1))) =:= 35) andalso
                (not (al_at(Low, 0) =:= 58)) andalso
                (not (al_at(Low, 0) =:= 33)) andalso
                (bytes_find_byte(Low, 0, 47) < 0))
    end.

%% Test whether a CST node is a valid auto-gensym symbol.
xaf_is_gs_node_p(Nd) ->
    case al_truthy(xaf_is_sym_node(Nd)) of true -> xaf_is_gs_sym_p(al_at(Nd, 2)); false -> nil end.

%% Extract the parameter name from either a plain symbol or a typed `(name Type)` parameter.
xaf_param_lhs_sym(Nd) ->
    case al_truthy(xaf_is_sym_node(Nd)) of
        true -> al_at(Nd, 2);
        false -> case ((al_at(Nd, 0) =:= list) andalso
            al_pairp(al_at(Nd, 1)) andalso
            al_truthy(xaf_is_sym_node(xaf_item_node(al_car(al_at(Nd, 1)))))) of
            true -> al_at(xaf_item_node(al_car(al_at(Nd, 1))), 2);
            false -> nil
        end
    end.

%% Unwrap the template body of either `` `form `` or `(quasiquote form)`.
xaf_qq_inner(Nd) ->
    K = al_at(Nd, 0),
    case ((K =:= quote) andalso (al_at(Nd, 1) =:= "`")) of
        true -> xaf_item_node(al_at(Nd, 2));
        false -> case ((K =:= list) andalso
            (xaf_list_len(al_at(Nd, 1)) =:= 2) andalso
            (xaf_list_head_low(Nd) =:= "quasiquote")) of
            true -> xaf_item_node(al_car(al_cdr(al_at(Nd, 1))));
            false -> nil
        end
    end.

%% Unwrap the expression inside either `,expr` or `(unquote expr)`.
xaf_unq_inner(Nd) ->
    K = al_at(Nd, 0),
    case ((K =:= quote) andalso (al_at(Nd, 1) =:= ",")) of
        true -> xaf_item_node(al_at(Nd, 2));
        false -> case ((K =:= list) andalso
            (xaf_list_len(al_at(Nd, 1)) =:= 2) andalso
            (xaf_list_head_low(Nd) =:= "unquote")) of
            true -> xaf_item_node(al_car(al_cdr(al_at(Nd, 1))));
            false -> nil
        end
    end.

%% Detect unquote-splicing forms (`,@x` or `(unquote-splicing x)`), which Tier 2 templates forbid.
xaf_is_unq_splice_p(Nd) ->
    K = al_at(Nd, 0),
    (((K =:= quote) andalso (al_at(Nd, 1) =:= ",@")) orelse
        ((K =:= list) andalso (xaf_list_head_low(Nd) =:= "unquote-splicing"))).

%% Detect nested quasiquote forms, which Tier 2 template validation rejects.
xaf_is_any_qq_p(Nd) ->
    K = al_at(Nd, 0),
    (((K =:= quote) andalso (al_at(Nd, 1) =:= "`")) orelse
        ((K =:= list) andalso (xaf_list_head_low(Nd) =:= "quasiquote"))).

%% Sum AST node counts across a list of CST items for shrinkage gating.
xaf_ast_node_count_items(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            xaf_ast_node_count_items(
                al_cdr(Items),
                al_wrap((Acc + xaf_ast_node_count(xaf_item_node(al_car(Items)))))
            )
    end.

%% Count total CST nodes in a subtree to ensure macro folds strictly reduce AST size.
xaf_ast_node_count(Nd) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> 1;
        false -> case (K =:= quote) of
            true -> al_wrap((1 + xaf_ast_node_count(xaf_item_node(al_at(Nd, 2)))));
            false -> case ((K =:= list) orelse (K =:= vec)) of
                true -> xaf_ast_node_count_items(al_at(Nd, 1), 1);
                false -> case (K =:= dot) of
                    true -> al_wrap((xaf_ast_node_count_items(al_at(Nd, 1), 1) + xaf_ast_node_count(xaf_item_node(al_at(Nd, 2)))));
                    false -> 1
                end
            end
        end
    end.

%% Accumulate comment strings from a trivia list in source order.
xaf_cst_cmts_append_triv(Triv, Acc) ->
    case (Triv =:= nil orelse Triv =:= []) of
        true -> Acc;
        false ->
            T0 = al_car(Triv),
            xaf_cst_cmts_append_triv(
                al_cdr(Triv),
                case (al_car(T0) =:= cmt) of
                    true -> al_cons(al_cdr(T0), Acc);
                    false -> Acc
                end
            )
    end.

%% Collect all comments attached to a CST item (leading trivia, inner node, and EOL).
xaf_cst_item_cmts(It, Acc) ->
    A1 = xaf_cst_cmts_append_triv(xaf_item_triv(It), Acc),
    A2 = xaf_cst_node_cmts_acc(xaf_item_node(It), A1),
    Eol = xaf_item_eol(It),
    case (al_len(Eol) > 0) of
        true -> al_cons(Eol, A2);
        false -> A2
    end.

%% Collect all comments across a sequence of CST items in source order.
xaf_cst_items_cmts(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false -> xaf_cst_items_cmts(al_cdr(Items), xaf_cst_item_cmts(al_car(Items), Acc))
    end.

%% Recursively collect every comment inside a CST node to verify lossless preservation.
xaf_cst_node_cmts_acc(Nd, Acc) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> Acc;
        false -> case (K =:= quote) of
            true -> xaf_cst_item_cmts(al_at(Nd, 2), Acc);
            false -> case ((K =:= list) orelse (K =:= vec)) of
                true -> xaf_cst_cmts_append_triv(al_at(Nd, 2), xaf_cst_items_cmts(al_at(Nd, 1), Acc));
                false -> case (K =:= dot) of
                    true -> xaf_cst_cmts_append_triv(
                        al_at(Nd, 3),
                        xaf_cst_item_cmts(al_at(Nd, 2), xaf_cst_items_cmts(al_at(Nd, 1), Acc))
                    );
                    false -> Acc
                end
            end
        end
    end.

%% Fast-path check for whether a trivia list holds any `'cmt` entry so macro folding can skip comment-diffing when none exist.
xaf_triv_has_cmt_p(Triv) ->
    case (Triv =:= nil orelse Triv =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Triv)) =:= cmt) of
            true -> true;
            false -> xaf_triv_has_cmt_p(al_cdr(Triv))
        end
    end.

%% Check whether a CST item carries leading, end-of-line, or nested comments so lossless folding can short-circuit on comment-free nodes.
xaf_cst_item_has_cmts_p(It) ->
    case xaf_triv_has_cmt_p(xaf_item_triv(It)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_len(xaf_item_eol(It)) > 0) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xaf_cst_has_cmts_p(xaf_item_node(It))
            end
    end.

%% Return true on the first CST item in a list that contains any comment.
xaf_cst_items_has_cmts_p(Items) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> nil;
        false -> case al_truthy(xaf_cst_item_has_cmts_p(al_car(Items))) of
            true -> true;
            false -> xaf_cst_items_has_cmts_p(al_cdr(Items))
        end
    end.

%% Recursively detect whether any comment lives inside a CST node (quotes, lists, vectors, and dotted pairs).
xaf_cst_has_cmts_p(Nd) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> nil;
        false -> case (K =:= quote) of
            true -> xaf_cst_item_has_cmts_p(al_at(Nd, 2));
            false -> case ((K =:= list) orelse (K =:= vec)) of
                true -> case xaf_triv_has_cmt_p(al_at(Nd, 2)) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xaf_cst_items_has_cmts_p(al_at(Nd, 1))
                end;
                false -> case (K =:= dot) of
                    true -> case xaf_triv_has_cmt_p(al_at(Nd, 3)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xaf_cst_item_has_cmts_p(al_at(Nd, 2)) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    xaf_cst_items_has_cmts_p(al_at(Nd, 1))
                            end
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Return the ordered list of all comment strings inside a CST node for equality checking.
xaf_cst_node_cmts(Nd) ->
    lists:reverse(xaf_cst_node_cmts_acc(Nd, nil)).

%% Check whether a trait method declaration or an impl member definition in this file binds a name.
%% This set only ever blocks a fold (a call to such a name resolves to the method, not to a macro);
%% it is deliberately separate from `topdefs`, which `xaf-tmpl-sym-mod-unsafe-p` also reads to permit folds.
% local
xaf_tim_shadowed_p(Sym, Bound) ->
    case ((Sym =:= nil orelse Sym =:= []) orelse (Bound =:= nil orelse Bound =:= [])) of
        true -> nil;
        false ->
            M = maps:get("__xaf_tim_defs__", Bound, nil),
            ((not (M =:= nil orelse M =:= [])) andalso (not al_null(maps:get(Sym, M, nil))))
    end.

%% Verify a core operator or target macro name is not shadowed by locals, top-level defs, or macros.
xaf_core_unshadowed_p(Sym, Bound, Fctx) ->
    Topdefs = al_at(Fctx, 2),
    Mcnts = al_at(Fctx, 3),
    (al_null(maps:get(Sym, Bound, nil)) andalso
        al_null(maps:get(Sym, Topdefs, nil)) andalso
        al_null(maps:get(Sym, Mcnts, nil)) andalso
        (not al_truthy(xaf_tim_shadowed_p(Sym, Bound))) andalso
        (not al_truthy(xaf_has_mac_p(Sym, Bound)))).

%% Whitelist side-effect-free pure operations safe to duplicate when collapsing repeated macro parameters.
xaf_pure_op_p(Hn) ->
    ((Hn =:= "+") orelse
        (Hn =:= "-") orelse
        (Hn =:= "*") orelse
        (Hn =:= "fx+") orelse
        (Hn =:= "fx-") orelse
        (Hn =:= "fx*") orelse
        (Hn =:= "f64+") orelse
        (Hn =:= "f64-") orelse
        (Hn =:= "f64*") orelse
        (Hn =:= "bitand") orelse
        (Hn =:= "bitor") orelse
        (Hn =:= "bitxor") orelse
        (Hn =:= "shl") orelse
        (Hn =:= "shr") orelse
        (Hn =:= "fxand") orelse
        (Hn =:= "fxor") orelse
        (Hn =:= "fxxor") orelse
        (Hn =:= "fxshl") orelse
        (Hn =:= "fxshr") orelse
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
        (Hn =:= "f64<=") orelse
        (Hn =:= "f64>=") orelse
        (Hn =:= "eq") orelse
        (Hn =:= "equal") orelse
        (Hn =:= "null") orelse
        (Hn =:= "not") orelse
        (Hn =:= "pairp") orelse
        (Hn =:= "symbolp") orelse
        (Hn =:= "stringp") orelse
        (Hn =:= "numberp") orelse
        (Hn =:= "vecp") orelse
        (Hn =:= "mapp") orelse
        (Hn =:= "cons") orelse
        (Hn =:= "list") orelse
        (Hn =:= "vec") orelse
        (Hn =:= "len") orelse
        (Hn =:= "cat") orelse
        (Hn =:= "str") orelse
        (Hn =:= "string-downcase") orelse
        (Hn =:= "string-upcase") orelse
        (Hn =:= "reverse") orelse
        (Hn =:= "append") orelse
        (Hn =:= "and") orelse
        (Hn =:= "or") orelse
        (Hn =:= "if")).

%% Identify built-in core symbols and keywords that remain safe even in scopes with opaque imports.
xaf_is_core_sym_p(S) ->
    case (S =:= "t") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (S =:= "nil") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (S =:= "else") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (S =:= "otherwise") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (S =:= "_") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case ((al_len(S) > 0) andalso (al_at(S, 0) =:= 58)) of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case xaf_thread_bad_head_p(S) of
                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                        _ ->
                                                            case xaf_is_core_fn_p(S) of
                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                _ ->
                                                                    case xaf_pure_op_p(S) of
                                                                        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                        _ ->
                                                                            ((S =:= "f64/") orelse
                                                                                (S =:= "bytes-concat") orelse
                                                                                (S =:= "bytes-find-byte") orelse
                                                                                (S =:= "string-find") orelse
                                                                                (S =:= "char-code-at") orelse
                                                                                (S =:= "read-file") orelse
                                                                                (S =:= "write-file") orelse
                                                                                (S =:= "map-keys") orelse
                                                                                (S =:= "map-len") orelse
                                                                                (S =:= "map-get") orelse
                                                                                (S =:= "map-has") orelse
                                                                                (S =:= "map-put") orelse
                                                                                (S =:= "map-del") orelse
                                                                                (S =:= "make-map") orelse
                                                                                (S =:= "vec-len") orelse
                                                                                (S =:= "vec-ref") orelse
                                                                                (S =:= "pvecp") orelse
                                                                                (S =:= "pvec-empty") orelse
                                                                                (S =:= "pvec-len") orelse
                                                                                (S =:= "pvec-ref") orelse
                                                                                (S =:= "pvec-set") orelse
                                                                                (S =:= "pvec-push") orelse
                                                                                (S =:= "i64") orelse
                                                                                (S =:= "f64") orelse
                                                                                (S =:= "num") orelse
                                                                                (S =:= "number") orelse
                                                                                (S =:= "bool") orelse
                                                                                (S =:= "any") orelse
                                                                                (S =:= "pvec") orelse
                                                                                (S =:= "f64-vec") orelse
                                                                                (S =:= "i64-vec") orelse
                                                                                (S =:= "f32-vec") orelse
                                                                                (S =:= "i32-vec") orelse
                                                                                (S =:= "u8-vec"))
                                                                    end
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Reject template symbols that module qualification or opaque imports could rebind at expansion time.
xaf_tmpl_sym_mod_unsafe_p(Sym, Fctx) ->
    case ((Fctx =:= nil orelse Fctx =:= []) orelse (Sym =:= nil orelse Sym =:= [])) of
        true -> nil;
        false ->
            Sl = xaf_find_last_slash(Sym, al_wrap((al_len(Sym) - 1))),
            case ((Sl > 0) andalso
                (not (Sym =:= "/")) andalso
                (not (Sym =:= "fx/")) andalso
                (not (Sym =:= "f64/"))) of
                true -> maps:is_key(al_sub(Sym, 0, Sl), al_at(Fctx, 6));
                false ->
                    ModLocals = al_at(Fctx, 4),
                    ImpSyms = al_at(Fctx, 5),
                    HasOpaque = al_at(Fctx, 7),
                    FileTopdefs = al_at(Fctx, 8),
                    case ((not (ModLocals =:= nil orelse ModLocals =:= [])) andalso maps:is_key(Sym, ModLocals)) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case maps:is_key(Sym, ImpSyms) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case al_truthy(HasOpaque) of
                                        true ->
                                            ((not al_truthy(xaf_is_core_sym_p(Sym))) andalso (not maps:is_key(Sym, FileTopdefs)));
                                        false -> nil
                                    end
                            end
                    end
            end
    end.

%% Reject literal binders in templates or `when-let` that would shadow module-local or imported symbols.
xaf_binder_mod_unsafe_p(V, Fctx) ->
    case ((Fctx =:= nil orelse Fctx =:= []) orelse (V =:= nil orelse V =:= [])) of
        true -> nil;
        false ->
            ModLocals = al_at(Fctx, 4),
            ImpSyms = al_at(Fctx, 5),
            HasOpaque = al_at(Fctx, 7),
            case HasOpaque of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (((not (ModLocals =:= nil orelse ModLocals =:= [])) andalso maps:is_key(V, ModLocals)) orelse
                        maps:is_key(V, ImpSyms))
            end
    end.

%% Check that all sub-patterns in a list avoid module-unsafe binder shadowing.
xaf_pat_binders_mod_ok_items(Items, Fctx) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> true;
        false -> case al_truthy(xaf_pat_binders_mod_ok_p(xaf_item_node(al_car(Items)), Fctx)) of
            true -> xaf_pat_binders_mod_ok_items(al_cdr(Items), Fctx);
            false -> nil
        end
    end.

%% Verify a `match` pattern binds no symbol that collides with module-local or imported names.
xaf_pat_binders_mod_ok_p(PatNd, Fctx) ->
    case (Fctx =:= nil orelse Fctx =:= []) of
        true -> true;
        false ->
            K = al_at(PatNd, 0),
            case (K =:= atom) of
                true -> case al_truthy(xaf_is_sym_node(PatNd)) of
                    true ->
                        Low = al_at(PatNd, 2),
                        case ((Low =:= "_") orelse
                            (Low =:= "nil") orelse
                            (Low =:= "t") orelse
                            ((al_len(Low) > 0) andalso (al_at(Low, 0) =:= 58))) of
                            true -> true;
                            false -> (not al_truthy(xaf_binder_mod_unsafe_p(Low, Fctx)))
                        end;
                    false -> true
                end;
                false -> case (K =:= quote) of
                    true -> true;
                    false -> case (K =:= vec) of
                        true -> xaf_pat_binders_mod_ok_items(al_at(PatNd, 1), Fctx);
                        false -> case (K =:= dot) of
                            true -> case al_truthy(xaf_pat_binders_mod_ok_items(al_at(PatNd, 1), Fctx)) of
                                true ->
                                    xaf_pat_binders_mod_ok_p(xaf_item_node(al_at(PatNd, 2)), Fctx);
                                false -> nil
                            end;
                            false -> case (K =:= list) of
                                true -> Items = al_at(PatNd, 1),
                                case ((Items =:= nil orelse Items =:= []) orelse
                                    (xaf_sym_low(xaf_item_node(al_car(Items))) =:= "quote")) of
                                    true -> true;
                                    false -> xaf_pat_binders_mod_ok_items(al_cdr(Items), Fctx)
                                end;
                                false -> true
                            end
                        end
                    end
                end
            end
    end.

%% Check that every argument item in a call is provably side-effect-free.
xaf_expr_pure_items_p(Items, Bound, Fctx) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> true;
        false -> case al_truthy(xaf_expr_pure_p(xaf_item_node(al_car(Items)), Bound, Fctx)) of
            true -> xaf_expr_pure_items_p(al_cdr(Items), Bound, Fctx);
            false -> nil
        end
    end.

%% Determine if an expression is provably pure so duplicating it across repeated macro parameters preserves semantics.
xaf_expr_pure_p(Nd, Bound, Fctx) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> true;
        false -> case (K =:= quote) of
            true -> (al_at(Nd, 1) =:= "'");
            false -> case (K =:= vec) of
                true -> true;
                false -> case (K =:= list) of
                    true -> Items = al_at(Nd, 1),
                    case (Items =:= nil orelse Items =:= []) of
                        true -> nil;
                        false ->
                            Hn = xaf_sym_low(xaf_item_node(al_car(Items))),
                            case (Hn =:= nil orelse Hn =:= []) of
                                true -> nil;
                                false -> case (Hn =:= "quote") of
                                    true -> xaf_core_unshadowed_p("quote", Bound, Fctx);
                                    false -> case (al_truthy(xaf_pure_op_p(Hn)) andalso
                                        al_truthy(xaf_core_unshadowed_p(Hn, Bound, Fctx)) andalso
                                        (not al_truthy(xaf_is_user_mac_p(Hn, Bound)))) of
                                        true -> xaf_expr_pure_items_p(al_cdr(Items), Bound, Fctx);
                                        false -> nil
                                    end
                                end
                            end
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Add all pattern-bound variables across a list of sub-patterns to the lexical bound map.
xaf_bind_pat_vars_items(Items, Bound) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Bound;
        false -> xaf_bind_pat_vars_items(al_cdr(Items), xaf_bind_pat_vars(xaf_item_node(al_car(Items)), Bound))
    end.

%% Collect variables bound by a `match` pattern into the lexical scope map.
xaf_bind_pat_vars(PatNd, Bound) ->
    K = al_at(PatNd, 0),
    case (K =:= atom) of
        true -> case al_truthy(xaf_is_sym_node(PatNd)) of
            true ->
                Low = al_at(PatNd, 2),
                case ((Low =:= "_") orelse (Low =:= "nil") orelse ((al_len(Low) > 0) andalso (al_at(Low, 0) =:= 58))) of
                    true -> Bound;
                    false -> al_put(Bound, Low, true)
                end;
            false -> Bound
        end;
        false -> case (K =:= quote) of
            true -> Bound;
            false -> case (K =:= vec) of
                true -> xaf_bind_pat_vars_items(al_at(PatNd, 1), Bound);
                false -> case (K =:= dot) of
                    true -> xaf_bind_pat_vars(xaf_item_node(al_at(PatNd, 2)), xaf_bind_pat_vars_items(al_at(PatNd, 1), Bound));
                    false -> case (K =:= list) of
                        true -> Items = al_at(PatNd, 1),
                        case (Items =:= nil orelse Items =:= []) of
                            true -> Bound;
                            false ->
                                Hn = xaf_sym_low(xaf_item_node(al_car(Items))),
                                case (Hn =:= "quote") of
                                    true -> Bound;
                                    false -> xaf_bind_pat_vars_items(al_cdr(Items), Bound)
                                end
                        end;
                        false -> Bound
                    end
                end
            end
        end
    end.

%% Scope definition & macro harvesting for Tier 1 and Tier 2
%% Extract the type or field name from either a plain symbol or parameterized `(Name T...)` header.
xaf_type_hdr_name(Nd) ->
    case al_truthy(xaf_is_sym_node(Nd)) of
        true -> al_at(Nd, 2);
        false -> case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
            true -> xaf_sym_low(xaf_item_node(al_car(al_at(Nd, 1))));
            false -> nil
        end
    end.

%% Resolve one generic header element to its type variable: bare `a` or constrained `(a Ord Show)`.
%% Returns nil for `!`-prefixed effect variables and anything that is not a type variable.
% local
xaf_tparam_name(Pn) ->
    Snd = case al_truthy(xaf_is_sym_node(Pn)) of
        true -> Pn;
        false -> case ((al_at(Pn, 0) =:= list) andalso al_pairp(al_at(Pn, 1))) of
            true -> H = xaf_item_node(al_car(al_at(Pn, 1))),
            case al_truthy(xaf_is_sym_node(H)) of
                true -> H;
                false -> nil
            end;
            false -> nil
        end
    end,
    case (Snd =:= nil orelse Snd =:= []) of
        true -> nil;
        false ->
            S = al_at(Snd, 2),
            case ((al_len(S) > 0) andalso (not (al_at(S, 0) =:= 33))) of
                true -> S;
                false -> nil
            end
    end.

%% Collect value type parameter names from a header list, skipping `!`-prefixed effect variables.
xaf_bind_tparams_map(Pitems, Bmap) ->
    case (Pitems =:= nil orelse Pitems =:= []) of
        true -> Bmap;
        false ->
            Nm = xaf_tparam_name(xaf_item_node(al_car(Pitems))),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xaf_bind_tparams_map(al_cdr(Pitems), Bmap);
                false -> xaf_bind_tparams_map(al_cdr(Pitems), al_put(Bmap, Nm, true))
            end
    end.

%% Collect generic value type parameter names from a parameterized `def`/`struct`/`data` header (excluding `!e` effect vars).
xaf_type_hdr_tparams(Nd) ->
    case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1)) andalso al_pairp(al_cdr(al_at(Nd, 1)))) of
        true -> xaf_bind_tparams_map(al_cdr(al_at(Nd, 1)), #{});
        false -> #{}
    end.

%% Recognize built-in, `!Type`, compound, or type-parameter annotations in struct field specs.
xaf_is_builtin_type_node_p(Nd, Tparams) ->
    case (al_at(Nd, 0) =:= list) of
        true -> true;
        false -> case al_truthy(xaf_is_sym_node(Nd)) of
            true -> S = al_at(Nd, 2),
            (maps:is_key(S, Tparams) orelse
                ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33)) orelse
                (S =:= "int") orelse
                (S =:= "i64") orelse
                (S =:= "f64") orelse
                (S =:= "num") orelse
                (S =:= "number") orelse
                (S =:= "str") orelse
                (S =:= "string") orelse
                (S =:= "bool") orelse
                (S =:= "any") orelse
                (S =:= "list") orelse
                (S =:= "vec") orelse
                (S =:= "pvec") orelse
                (S =:= "map") orelse
                (S =:= "pair") orelse
                (S =:= "tuple") orelse
                (S =:= "future") orelse
                (S =:= "f64-vec") orelse
                (S =:= "i64-vec") orelse
                (S =:= "f32-vec") orelse
                (S =:= "i32-vec") orelse
                (S =:= "u8-vec") orelse
                (S =:= "bytes") orelse
                (S =:= "chan") orelse
                (S =:= "pid") orelse
                (S =:= "symbol") orelse
                (S =:= "sym") orelse
                (S =:= "fn"));
            false -> nil
        end
    end.

%% Register generated `struct-field` accessor and `struct-with-field` updater names in topdefs.
xaf_add_struct_field(Sname, Fn, Topdefs) ->
    case (Fn =:= nil orelse Fn =:= []) of
        true -> Topdefs;
        false -> al_put(al_put(Topdefs, (Sname ++ "-" ++ Fn), true), (Sname ++ "-with-" ++ Fn), true)
    end.

%% Register field accessors/updaters for every field spec in a `struct` definition.
xaf_add_struct_topdefs(Sname, Fields, Topdefs) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Topdefs;
        false ->
            Fnd = xaf_item_node(al_car(Fields)),
            Fn = xaf_type_hdr_name(Fnd),
            xaf_add_struct_topdefs(Sname, al_cdr(Fields), xaf_add_struct_field(Sname, Fn, Topdefs))
    end.

%% Register constructor, predicate, and field helpers generated by a `struct`/`defstruct` form.
xaf_add_struct_form_defs(Sn, HdrNd, R2, Topdefs) ->
    T1 = al_put(al_put(al_put(Topdefs, Sn, true), ("make-" ++ Sn), true), (Sn ++ "-p"), true),
    case (R2 =:= nil orelse R2 =:= []) of
        true -> T1;
        false -> case (al_null(al_cdr(R2)) andalso (al_at(xaf_item_node(al_car(R2)), 0) =:= list)) of
            true -> F0its = al_at(xaf_item_node(al_car(R2)), 1),
            case (F0its =:= nil orelse F0its =:= []) of
                true -> T1;
                false -> case (al_at(xaf_item_node(al_car(F0its)), 0) =:= list) of
                    true -> xaf_add_struct_topdefs(Sn, F0its, T1);
                    false -> case (not (xaf_list_len(F0its) =:= 2)) of
                        true -> xaf_add_struct_topdefs(Sn, F0its, T1);
                        false -> Tparams = xaf_type_hdr_tparams(HdrNd),
                        A0 = xaf_sym_low(xaf_item_node(al_car(F0its))),
                        BNd = xaf_item_node(al_car(al_cdr(F0its))),
                        T2 = xaf_add_struct_field(Sn, A0, T1),
                        case al_truthy(xaf_is_builtin_type_node_p(BNd, Tparams)) of
                            true -> T2;
                            false -> xaf_add_struct_field(Sn, xaf_sym_low(BNd), T2)
                        end
                    end
                end
            end;
            false -> xaf_add_struct_topdefs(Sn, R2, T1)
        end
    end.

%% Register field accessor names generated for an ADT variant's payload fields.
xaf_add_data_var_fields(Vname, Fspecs, Topdefs) ->
    case (Fspecs =:= nil orelse Fspecs =:= []) of
        true -> Topdefs;
        false ->
            Fnd = xaf_item_node(al_car(Fspecs)),
            Fn = xaf_type_hdr_name(Fnd),
            xaf_add_data_var_fields(
                Vname,
                al_cdr(Fspecs),
                case (Fn =:= nil orelse Fn =:= []) of
                    true -> Topdefs;
                    false -> al_put(Topdefs, (Vname ++ "-" ++ Fn), true)
                end
            )
    end.

%% Register constructors, predicates, and field accessors for every variant of a `data` definition.
xaf_add_data_topdefs(Vars, Topdefs) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> Topdefs;
        false ->
            Vnd = xaf_item_node(al_car(Vars)),
            Vn = xaf_type_hdr_name(Vnd),
            case (Vn =:= nil orelse Vn =:= []) of
                true -> xaf_add_data_topdefs(al_cdr(Vars), Topdefs);
                false ->
                    T1 = al_put(al_put(Topdefs, Vn, true), (Vn ++ "-p"), true),
                    T2 = case ((al_at(Vnd, 0) =:= list) andalso al_pairp(al_cdr(al_at(Vnd, 1)))) of
                        true -> xaf_add_data_var_fields(Vn, al_cdr(al_at(Vnd, 1)), T1);
                        false -> T1
                    end,
                    xaf_add_data_topdefs(al_cdr(Vars), T2)
            end
    end.

%% Harvest all top-level/module value definitions and macro occurrence counts for shadowing checks.
xaf_collect_scope_defs(Items, Topdefs, Mcnts) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, Topdefs, Mcnts};
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
                true ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case ((Hn =:= "defmacro") andalso al_pairp(al_cdr(Xs))) of
                        true -> Mn = xaf_sym_low(xaf_item_node(al_car(al_cdr(Xs)))),
                        case (Mn =:= nil orelse Mn =:= []) of
                            true -> xaf_collect_scope_defs(al_cdr(Items), Topdefs, Mcnts);
                            false ->
                                xaf_collect_scope_defs(
                                    al_cdr(Items),
                                    Topdefs,
                                    al_put(Mcnts, Mn, al_wrap((al_map_get_or(Mcnts, Mn, 0) + 1)))
                                )
                        end;
                        false -> case (al_truthy(xaf_defun_head_p(Hn)) andalso al_pairp(al_cdr(Xs))) of
                            true -> Fn = xaf_type_hdr_name(xaf_item_node(al_car(al_cdr(Xs)))),
                            xaf_collect_scope_defs(
                                al_cdr(Items),
                                case (Fn =:= nil orelse Fn =:= []) of
                                    true -> Topdefs;
                                    false -> al_put(Topdefs, Fn, true)
                                end,
                                Mcnts
                            );
                            false -> case ((Hn =:= "defvar") andalso al_pairp(al_cdr(Xs))) of
                                true -> Fn_1 = xaf_sym_low(xaf_item_node(al_car(al_cdr(Xs)))),
                                xaf_collect_scope_defs(
                                    al_cdr(Items),
                                    case (Fn_1 =:= nil orelse Fn_1 =:= []) of
                                        true -> Topdefs;
                                        false -> al_put(Topdefs, Fn_1, true)
                                    end,
                                    Mcnts
                                );
                                false -> case (((Hn =:= "struct") orelse (Hn =:= "defstruct")) andalso al_pairp(al_cdr(Xs))) of
                                    true -> HdrNd = xaf_item_node(al_car(al_cdr(Xs))),
                                    Sn = xaf_type_hdr_name(HdrNd),
                                    T2 = case (Sn =:= nil orelse Sn =:= []) of
                                        true -> Topdefs;
                                        false -> xaf_add_struct_form_defs(Sn, HdrNd, al_cdr(al_cdr(Xs)), Topdefs)
                                    end,
                                    xaf_collect_scope_defs(al_cdr(Items), T2, Mcnts);
                                    false -> case ((Hn =:= "data") andalso al_pairp(al_cdr(Xs))) of
                                        true -> Dn = xaf_type_hdr_name(xaf_item_node(al_car(al_cdr(Xs)))),
                                        T1 = case (Dn =:= nil orelse Dn =:= []) of
                                            true -> Topdefs;
                                            false -> al_put(al_put(Topdefs, Dn, true), (Dn ++ "-p"), true)
                                        end,
                                        T2_1 = xaf_add_data_topdefs(al_cdr(al_cdr(Xs)), T1),
                                        xaf_collect_scope_defs(al_cdr(Items), T2_1, Mcnts);
                                        false -> case ((Hn =:= "type") andalso al_pairp(al_cdr(Xs))) of
                                            true -> Tn = xaf_type_hdr_name(xaf_item_node(al_car(al_cdr(Xs)))),
                                            xaf_collect_scope_defs(
                                                al_cdr(Items),
                                                case (Tn =:= nil orelse Tn =:= []) of
                                                    true -> Topdefs;
                                                    false -> al_put(Topdefs, Tn, true)
                                                end,
                                                Mcnts
                                            );
                                            false -> xaf_collect_scope_defs(al_cdr(Items), Topdefs, Mcnts)
                                        end
                                    end
                                end
                            end
                        end
                    end;
                false -> xaf_collect_scope_defs(al_cdr(Items), Topdefs, Mcnts)
            end
    end.

%% Insert a list of string keys into a HAMT map with value `t`.
% -spec xaf_put_str_list(xaf_strlist(), xaf_strset()) -> xaf_strset().
xaf_put_str_list(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false -> xaf_put_str_list(al_cdr(Ks), al_put(M, al_car(Ks), true))
    end.

%% Return the canonical list of macro names exported by standard `lib/macros.aln`.
% -spec xaf_macros_exports_list() -> xaf_strlist().
xaf_macros_exports_list() ->
    [
        "when",
        "unless",
        "if-let",
        "when-let",
        "->",
        "doto",
        "let-ok",
        "cond-let",
        "some->",
        "as->",
        "cond->",
        "and-let*",
        "let-result",
        "let-some",
        "newtype",
        "do-with"
    ].

%% Validate a module alias or `:only` symbol name (non-keyword, non-cap, unqualified).
xaf_valid_alias_sym_p(Low) ->
    ((not (Low =:= nil orelse Low =:= [])) andalso
        (al_len(Low) > 0) andalso
        (not (al_at(Low, 0) =:= 58)) andalso
        (not (al_at(Low, 0) =:= 33)) andalso
        (bytes_find_byte(Low, 0, 47) < 0)).

%% Parse the symbol list following `:only` in an `(import ...)` form.
xaf_parse_only_syms(Items, Acc, Ks) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, true, Acc, lists:reverse(Ks)};
        false ->
            S = xaf_sym_low(xaf_item_node(al_car(Items))),
            case ((not (S =:= nil orelse S =:= [])) andalso al_truthy(xaf_valid_alias_sym_p(S))) of
                true -> xaf_parse_only_syms(al_cdr(Items), al_put(Acc, S, true), al_cons(S, Ks));
                false -> {values, nil, nil, nil}
            end
    end.

%% Parse `:as` and `:only` options on an `(import ...)` form, failing closed on unknown options.
xaf_parse_macros_imp_opts(Opts, Alias, Onlymap, Onlykeys, HasOnly) ->
    case (Opts =:= nil orelse Opts =:= []) of
        true -> {values, true, Alias, Onlymap, Onlykeys, HasOnly};
        false ->
            Kw = xaf_sym_low(xaf_item_node(al_car(Opts))),
            case (Kw =:= ":as") of
                true -> case ((not (Alias =:= nil orelse Alias =:= [])) orelse al_null(al_cdr(Opts))) of
                    true -> {values, nil, nil, nil, nil, nil};
                    false ->
                        Al = xaf_sym_low(xaf_item_node(al_car(al_cdr(Opts)))),
                        case (not al_truthy(xaf_valid_alias_sym_p(Al))) of
                            true -> {values, nil, nil, nil, nil, nil};
                            false -> xaf_parse_macros_imp_opts(al_cdr(al_cdr(Opts)), Al, Onlymap, Onlykeys, HasOnly)
                        end
                end;
                false -> case (Kw =:= ":only") of
                    true -> case (al_truthy(HasOnly) orelse al_null(al_cdr(Opts))) of
                        true -> {values, nil, nil, nil, nil, nil};
                        false ->
                            Ond = xaf_item_node(al_car(al_cdr(Opts))),
                            case (not (al_at(Ond, 0) =:= list)) of
                                true -> {values, nil, nil, nil, nil, nil};
                                false ->
                                    {values, Ok, Om, Oks} = xaf_parse_only_syms(al_at(Ond, 1), #{}, nil),
                                    case (Ok =:= nil orelse Ok =:= []) of
                                        true -> {values, nil, nil, nil, nil, nil};
                                        false -> xaf_parse_macros_imp_opts(al_cdr(al_cdr(Opts)), Alias, Om, Oks, true)
                                    end
                            end
                    end;
                    false -> {values, nil, nil, nil, nil, nil}
                end
            end
    end.

%% Extract the `:as` alias symbol from an import option list, if present.
xaf_find_imp_alias(Opts) ->
    case (Opts =:= nil orelse Opts =:= []) of
        true -> nil;
        false ->
            Kw = xaf_sym_low(xaf_item_node(al_car(Opts))),
            case ((Kw =:= ":as") andalso al_pairp(al_cdr(Opts))) of
                true -> xaf_sym_low(xaf_item_node(al_car(al_cdr(Opts))));
                false -> xaf_find_imp_alias(al_cdr(Opts))
            end
    end.

%% Detect module alias collisions across imports so Tier 1 folding never emits an ambiguous prefix.
xaf_collect_alias_conflicts(Items, Mmods, Amap) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Amap;
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
                true ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case ((Hn =:= "import") andalso al_pairp(al_cdr(Xs))) of
                        true ->
                            Modn = xaf_sym_low(xaf_item_node(al_car(al_cdr(Xs)))),
                            case (Modn =:= nil orelse Modn =:= []) of
                                true -> xaf_collect_alias_conflicts(al_cdr(Items), Mmods, Amap);
                                false ->
                                    Al0 = xaf_find_imp_alias(al_cdr(al_cdr(Xs))),
                                    Al = case (Al0 =:= nil orelse Al0 =:= []) of
                                        true -> Modn;
                                        false -> Al0
                                    end,
                                    Prev = maps:get(Al, Amap, nil),
                                    Val = case (maps:is_key(Al, Mmods) andalso (not (Al =:= Modn))) of
                                        true -> "__conflict__";
                                        false -> case ((not (Prev =:= nil orelse Prev =:= [])) andalso (not (Prev =:= Modn))) of
                                            true -> "__conflict__";
                                            false -> Modn
                                        end
                                    end,
                                    xaf_collect_alias_conflicts(al_cdr(Items), Mmods, al_put(Amap, Al, Val))
                            end;
                        false -> xaf_collect_alias_conflicts(al_cdr(Items), Mmods, Amap)
                    end;
                false -> xaf_collect_alias_conflicts(al_cdr(Items), Mmods, Amap)
            end
    end.

%% Activate a Tier 1 macro (`when`/`unless`/`when-let`/`if-let`) in the fold table unless shadowed or filtered.
% -spec xaf_t1_put_if_allowed(xaf_strmap(), string(), string(), any(), any(), xaf_strset(), any()) -> xaf_strmap().
xaf_t1_put_if_allowed(T1Map, Cname, Pfx, Onlymap, HasOnly, ImpSyms, Alias) ->
    case (maps:is_key(Cname, T1Map) orelse
        ((Alias =:= nil orelse Alias =:= []) andalso maps:is_key(Cname, ImpSyms)) orelse
        (al_truthy(HasOnly) andalso al_null(maps:get(Cname, Onlymap, nil)))) of
        true -> T1Map;
        false -> al_put(T1Map, Cname, (Pfx ++ Cname))
    end.

%% Update the fold context in source order upon encountering an `(import ...)` form.
xaf_apply_import_to_fctx(Nd, Fctx, Mmods, ModExports, Aconf) ->
    case ((Fctx =:= nil orelse Fctx =:= []) orelse (not (al_at(Nd, 0) =:= list))) of
        true -> Fctx;
        false ->
            Xs = al_at(Nd, 1),
            case ((Xs =:= nil orelse Xs =:= []) orelse
                al_null(al_cdr(Xs)) orelse
                (not (xaf_sym_low(xaf_item_node(al_car(Xs))) =:= "import"))) of
                true -> Fctx;
                false ->
                    T1Map = al_at(Fctx, 0),
                    T2List = al_at(Fctx, 1),
                    Topdefs = al_at(Fctx, 2),
                    Mcnts = al_at(Fctx, 3),
                    ModLocals = al_at(Fctx, 4),
                    ImpSyms = al_at(Fctx, 5),
                    ImpAliases = al_at(Fctx, 6),
                    HasOpaque = al_at(Fctx, 7),
                    FileTopdefs = al_at(Fctx, 8),
                    Modn = xaf_sym_low(xaf_item_node(al_car(al_cdr(Xs)))),
                    case (Modn =:= nil orelse Modn =:= []) of
                        true -> al_vec([T1Map, T2List, Topdefs, Mcnts, ModLocals, ImpSyms, ImpAliases, true, FileTopdefs]);
                        false ->
                            {values, Ok, Alias, Onlymap, Onlykeys, HasOnly} = xaf_parse_macros_imp_opts(al_cdr(al_cdr(Xs)), nil, nil, nil, nil),
                            case (Ok =:= nil orelse Ok =:= []) of
                                true ->
                                    Al0 = xaf_find_imp_alias(al_cdr(al_cdr(Xs))),
                                    Aliases2 = case (Al0 =:= nil orelse Al0 =:= []) of
                                        true -> ImpAliases;
                                        false -> al_put(ImpAliases, Al0, true)
                                    end,
                                    al_vec([T1Map, T2List, Topdefs, Mcnts, ModLocals, ImpSyms, Aliases2, true, FileTopdefs]);
                                false ->
                                    Aliases2_1 = case (Alias =:= nil orelse Alias =:= []) of
                                        true -> ImpAliases;
                                        false -> al_put(ImpAliases, Alias, true)
                                    end,
                                    IsLocalMod = maps:is_key(Modn, ModExports),
                                    IsStdMacros = ((Modn =:= "macros") andalso
                                        (not maps:is_key("macros", Mmods)) andalso
                                        (not al_truthy(IsLocalMod))),
                                    T1New = case (al_truthy(IsStdMacros) andalso
                                        ((Alias =:= nil orelse Alias =:= []) orelse (maps:get(Alias, Aconf, nil) =:= "macros"))) of
                                        true ->
                                            Pfx = case (Alias =:= nil orelse Alias =:= []) of
                                                true -> "";
                                                false -> (Alias ++ "/")
                                            end,
                                            M1 = xaf_t1_put_if_allowed(T1Map, "when", Pfx, Onlymap, HasOnly, ImpSyms, Alias),
                                            M2 = xaf_t1_put_if_allowed(M1, "unless", Pfx, Onlymap, HasOnly, ImpSyms, Alias),
                                            M3 = xaf_t1_put_if_allowed(M2, "when-let", Pfx, Onlymap, HasOnly, ImpSyms, Alias),
                                            M4 = xaf_t1_put_if_allowed(M3, "if-let", Pfx, Onlymap, HasOnly, ImpSyms, Alias),
                                            M4;
                                        false -> T1Map
                                    end,
                                    case (not (Alias =:= nil orelse Alias =:= [])) of
                                        true -> al_vec([T1New, T2List, Topdefs, Mcnts, ModLocals, ImpSyms, Aliases2_1, HasOpaque, FileTopdefs]);
                                        false -> case al_truthy(HasOnly) of
                                            true -> al_vec([
                                                T1New,
                                                T2List,
                                                Topdefs,
                                                Mcnts,
                                                ModLocals,
                                                xaf_put_str_list(Onlykeys, ImpSyms),
                                                Aliases2_1,
                                                HasOpaque,
                                                FileTopdefs
                                            ]);
                                            false -> case al_truthy(IsLocalMod) of
                                                true -> al_vec([
                                                    T1New,
                                                    T2List,
                                                    Topdefs,
                                                    Mcnts,
                                                    ModLocals,
                                                    xaf_put_str_list(maps:get(Modn, ModExports, nil), ImpSyms),
                                                    Aliases2_1,
                                                    HasOpaque,
                                                    FileTopdefs
                                                ]);
                                                false -> case al_truthy(IsStdMacros) of
                                                    true -> al_vec([
                                                        T1New,
                                                        T2List,
                                                        Topdefs,
                                                        Mcnts,
                                                        ModLocals,
                                                        xaf_put_str_list(xaf_macros_exports_list(), ImpSyms),
                                                        Aliases2_1,
                                                        HasOpaque,
                                                        FileTopdefs
                                                    ]);
                                                    false -> al_vec([T1New, T2List, Topdefs, Mcnts, ModLocals, ImpSyms, Aliases2_1, true, FileTopdefs])
                                                end
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Check whether a head symbol matches any currently active Tier 1 macro name (bare or aliased).
% -spec xaf_t1_uses_name_p(xaf_strmap(), string()) -> boolean().
xaf_t1_uses_name_p(T1Map, Nm) ->
    ((maps:get("when", T1Map, nil) =:= Nm) orelse
        (maps:get("unless", T1Map, nil) =:= Nm) orelse
        (maps:get("when-let", T1Map, nil) =:= Nm) orelse
        (maps:get("if-let", T1Map, nil) =:= Nm)).

%% Test whether a list head is an active Tier 1 macro in the current lexical scope.
xaf_is_t1_active_head_p(Hn, Bound) ->
    Fctx = maps:get("__xaf_fold_ctx__", Bound, nil),
    case ((Fctx =:= nil orelse Fctx =:= []) orelse (Hn =:= nil orelse Hn =:= [])) of
        true -> nil;
        false -> xaf_t1_uses_name_p(al_at(Fctx, 0), Hn)
    end.

%% Resolve the emitted name for a Tier 1 macro if imported and unshadowed in the current scope.
xaf_t1_target(Cname, Bound, Fctx) ->
    Target = maps:get(Cname, al_at(Fctx, 0), nil),
    case (Target =:= nil orelse Target =:= []) of
        true -> nil;
        false -> case al_truthy(xaf_core_unshadowed_p(Target, Bound, Fctx)) of
            true -> Target;
            false -> nil
        end
    end.

%% Tier 2 harvesting: validate pure quasiquote template macros
%% Check string membership in a list (used for gensym scope tracking).
% -spec xaf_list_mem_str(xaf_strlist(), string()) -> boolean().
xaf_list_mem_str(Xs, S) ->
    xaf_any_p(Xs, fun(X) -> (X =:= S) end).

%% Reject special forms, contracts, and proof directives as Tier 2 foldable macro names.
xaf_t2_reserved_name_p(Nm) ->
    case xaf_thread_bad_head_p(Nm) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Nm =:= "requires") orelse
                (Nm =:= "ensures") orelse
                (Nm =:= "decreases") orelse
                (Nm =:= "invariant") orelse
                (Nm =:= "law") orelse
                (Nm =:= "bidi-law") orelse
                (Nm =:= "verify-theorem") orelse
                (Nm =:= "nil") orelse
                (Nm =:= "t"))
    end.

%% Validate a Tier 2 macro's parameter list (unique plain binders, no `&rest` or `#` suffix).
xaf_t2_parse_params(Pitems, Seen, Acc) ->
    case (Pitems =:= nil orelse Pitems =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> {values, nil, nil, nil};
                false -> {values, true, lists:reverse(Acc), Seen}
            end;
        false ->
            Pnd = xaf_item_node(al_car(Pitems)),
            case (not al_truthy(xaf_is_sym_node(Pnd))) of
                true -> {values, nil, nil, nil};
                false ->
                    Low = al_at(Pnd, 2),
                    case ((not al_truthy(xaf_valid_macro_binder_p(Low))) orelse
                        al_truthy(xaf_has_trailing_hash_p(Low)) orelse
                        maps:is_key(Low, Seen)) of
                        true -> {values, nil, nil, nil};
                        false -> xaf_t2_parse_params(al_cdr(Pitems), al_put(Seen, Low, true), al_cons(Low, Acc))
                    end
            end
    end.

%% Check that all items inside a quoted list literal in a template contain no unquotes or `#` symbols.
% -spec xaf_t2_quote_literal_ok_items(list(list())) -> boolean().
xaf_t2_quote_literal_ok_items(Items) ->
    xaf_all_p(Items, fun(It) -> xaf_t2_quote_literal_ok_p(xaf_item_node(It)) end).

%% Verify a quoted datum inside a Tier 2 template is a pure constant without unquotes or gensym suffixes.
xaf_t2_quote_literal_ok_p(Nd) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> (not al_truthy(xaf_has_trailing_hash_node_p(Nd)));
        false -> case (K =:= quote) of
            true -> case (al_at(Nd, 1) =:= "'") of
                true ->
                    xaf_t2_quote_literal_ok_p(xaf_item_node(al_at(Nd, 2)));
                false -> nil
            end;
            false -> case (K =:= list) of
                true -> case (not al_truthy(xaf_is_unq_splice_p(Nd))) of
                    true ->
                        case (not al_truthy(xaf_is_any_qq_p(Nd))) of
                            true ->
                                case al_null(xaf_unq_inner(Nd)) of
                                    true ->
                                        xaf_t2_quote_literal_ok_items(al_at(Nd, 1));
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Validate `let`/`let*` bindings in a Tier 2 template, tracking in-scope auto-gensyms and module safety.
xaf_t2_validate_let_bnds(Bitems, Pset, GsScope, SeqP, Used, SeenLhs, NewGs, Fctx) ->
    case (Bitems =:= nil orelse Bitems =:= []) of
        true ->
            {values, true, Used, case al_truthy(SeqP) of
    true -> GsScope;
    false -> xaf_append(NewGs, GsScope)
end};
        false ->
            Bnd = xaf_item_node(al_car(Bitems)),
            case ((not (al_at(Bnd, 0) =:= list)) orelse (not (xaf_list_len(al_at(Bnd, 1)) =:= 2))) of
                true -> {values, nil, nil, nil};
                false ->
                    Lhs = xaf_item_node(al_car(al_at(Bnd, 1))),
                    Rhs = xaf_item_node(al_car(al_cdr(al_at(Bnd, 1)))),
                    {values, Ok1, U1} = xaf_t2_validate_tmpl(Rhs, Pset, GsScope, Used, Fctx),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, nil, nil, nil};
                        false -> case al_truthy(xaf_is_gs_node_p(Lhs)) of
                            true -> Gs = al_at(Lhs, 2),
                            case (al_truthy(xaf_list_mem_str(GsScope, Gs)) orelse al_truthy(xaf_list_mem_str(SeenLhs, Gs))) of
                                true -> {values, nil, nil, nil};
                                false ->
                                    xaf_t2_validate_let_bnds(
                                        al_cdr(Bitems),
                                        Pset,
                                        case al_truthy(SeqP) of
                                            true -> al_cons(Gs, GsScope);
                                            false -> GsScope
                                        end,
                                        SeqP,
                                        U1,
                                        al_cons(Gs, SeenLhs),
                                        al_cons(Gs, NewGs),
                                        Fctx
                                    )
                            end;
                            false -> {values, Ok2, U2} = xaf_t2_validate_binder_node(Lhs, Pset, GsScope, U1, Fctx),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> {values, nil, nil, nil};
                                false -> xaf_t2_validate_let_bnds(al_cdr(Bitems), Pset, GsScope, SeqP, U2, SeenLhs, NewGs, Fctx)
                            end
                        end
                    end
            end
    end.

%% Verify that a list of CST items inside a Tier-2 static type position is static and module-safe.
xaf_t2_static_type_items_ok_p(Items, Fctx) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> true;
        false -> case al_truthy(xaf_t2_static_type_ok_p(xaf_item_node(al_car(Items)), Fctx)) of
            true -> xaf_t2_static_type_items_ok_p(al_cdr(Items), Fctx);
            false -> nil
        end
    end.

%% Verify that a Tier-2 template static type CST node (lambda return type or typed binder annotation)
%% is purely static (no `,`, `,@`, `` ` ``, `'`, `(quote ...)`, or `x#`) and has no module-unsafe symbols.
xaf_t2_static_type_ok_p(Nd, Fctx) ->
    case (not al_null(xaf_unq_inner(Nd))) of
        true -> nil;
        false -> case al_truthy(xaf_is_unq_splice_p(Nd)) of
            true -> nil;
            false -> case al_truthy(xaf_is_any_qq_p(Nd)) of
                true -> nil;
                false -> case al_truthy(xaf_has_trailing_hash_node_p(Nd)) of
                    true -> nil;
                    false -> case (al_at(Nd, 0) =:= quote) of
                        true -> nil;
                        false -> case (al_at(Nd, 0) =:= atom) of
                            true -> case al_truthy(xaf_is_sym_node(Nd)) of
                                true -> (not al_truthy(xaf_tmpl_sym_mod_unsafe_p(al_at(Nd, 2), Fctx)));
                                false -> true
                            end;
                            false -> case (al_at(Nd, 0) =:= list) of
                                true -> case (xaf_list_head_low(Nd) =:= "quote") of
                                    true -> nil;
                                    false -> xaf_t2_static_type_items_ok_p(al_at(Nd, 1), Fctx)
                                end;
                                false -> case (al_at(Nd, 0) =:= vec) of
                                    true -> xaf_t2_static_type_items_ok_p(al_at(Nd, 1), Fctx);
                                    false -> case (al_at(Nd, 0) =:= dot) of
                                        true -> case al_truthy(xaf_t2_static_type_items_ok_p(al_at(Nd, 1), Fctx)) of
                                            true ->
                                                xaf_t2_static_type_ok_p(xaf_item_node(al_at(Nd, 2)), Fctx);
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
    end.

%% Validate a non-gensym, non-&rest Tier-2 binder (unquoted param, plain sym, or typed `(var Type)` with static type).
% local
xaf_t2_validate_binder_node(Nd, Pset, GsScope, Used, Fctx) ->
    case (not al_null(xaf_unq_inner(Nd))) of
        true -> xaf_t2_validate_tmpl(Nd, Pset, GsScope, Used, Fctx);
        false -> case al_truthy(xaf_is_sym_node(Nd)) of
            true -> Bnm = al_at(Nd, 2),
            case (al_truthy(xaf_valid_macro_binder_p(Bnm)) andalso
                (not al_truthy(xaf_has_trailing_hash_p(Bnm))) andalso
                (not al_truthy(xaf_binder_mod_unsafe_p(Bnm, Fctx))) andalso
                (not al_truthy(xaf_tmpl_sym_mod_unsafe_p(Bnm, Fctx)))) of
                true -> {values, true, Used};
                false -> {values, nil, nil}
            end;
            false -> case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1)) andalso al_pairp(al_cdr(al_at(Nd, 1)))) of
                true -> V0 = xaf_item_node(al_car(al_at(Nd, 1))),
                case (not al_truthy(xaf_is_sym_node(V0))) of
                    true -> {values, nil, nil};
                    false ->
                        Bnm_1 = al_at(V0, 2),
                        case (al_truthy(xaf_valid_macro_binder_p(Bnm_1)) andalso
                            (not al_truthy(xaf_has_trailing_hash_p(Bnm_1))) andalso
                            (not al_truthy(xaf_binder_mod_unsafe_p(Bnm_1, Fctx))) andalso
                            (not al_truthy(xaf_tmpl_sym_mod_unsafe_p(Bnm_1, Fctx))) andalso
                            al_truthy(xaf_t2_static_type_items_ok_p(al_cdr(al_at(Nd, 1)), Fctx))) of
                            true -> {values, true, Used};
                            false -> {values, nil, nil}
                        end
                end;
                false -> {values, nil, nil}
            end
        end
    end.

%% Validate `lambda`/`bind` parameter lists in a Tier 2 template for unique gensyms, static typed binders, and trailing `&rest`.
xaf_t2_validate_sym_binders(Vitems, Pset, GsScope, Used, SeenLhs, NewGs, Fctx, AllowRest) ->
    case (Vitems =:= nil orelse Vitems =:= []) of
        true -> {values, true, Used, xaf_append(NewGs, GsScope)};
        false ->
            Vnd = xaf_item_node(al_car(Vitems)),
            case (al_truthy(xaf_is_sym_node(Vnd)) andalso (al_at(Vnd, 2) =:= "&rest")) of
                true -> case (al_truthy(AllowRest) andalso al_pairp(al_cdr(Vitems)) andalso al_null(al_cdr(al_cdr(Vitems)))) of
                    true -> xaf_t2_validate_sym_binders(al_cdr(Vitems), Pset, GsScope, Used, SeenLhs, NewGs, Fctx, nil);
                    false -> {values, nil, nil, nil}
                end;
                false -> case al_truthy(xaf_is_gs_node_p(Vnd)) of
                    true -> Gs = al_at(Vnd, 2),
                    case (al_truthy(xaf_list_mem_str(GsScope, Gs)) orelse al_truthy(xaf_list_mem_str(SeenLhs, Gs))) of
                        true -> {values, nil, nil, nil};
                        false ->
                            xaf_t2_validate_sym_binders(
                                al_cdr(Vitems),
                                Pset,
                                GsScope,
                                Used,
                                al_cons(Gs, SeenLhs),
                                al_cons(Gs, NewGs),
                                Fctx,
                                AllowRest
                            )
                    end;
                    false -> {values, Ok1, U1} = xaf_t2_validate_binder_node(Vnd, Pset, GsScope, Used, Fctx),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, nil, nil, nil};
                        false -> xaf_t2_validate_sym_binders(al_cdr(Vitems), Pset, GsScope, U1, SeenLhs, NewGs, Fctx, AllowRest)
                    end
                end
            end
    end.

%% Validate `case` clauses in a Tier 2 template, allowing constant tags or unquoted parameter tags.
xaf_t2_validate_case_cls(Cls, Pset, GsScope, Used, Fctx) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> {values, true, Used};
        false ->
            Cnd = xaf_item_node(al_car(Cls)),
            case ((not (al_at(Cnd, 0) =:= list)) orelse al_null(al_at(Cnd, 1))) of
                true -> {values, nil, nil};
                false ->
                    Tag = xaf_item_node(al_car(al_at(Cnd, 1))),
                    Body = al_cdr(al_at(Cnd, 1)),
                    case (not al_null(xaf_unq_inner(Tag))) of
                        true -> {values, Okt, Ut} = xaf_t2_validate_tmpl(Tag, Pset, GsScope, Used, Fctx),
                        case (Okt =:= nil orelse Okt =:= []) of
                            true -> {values, nil, nil};
                            false ->
                                {values, Okb, Ub} = xaf_t2_validate_items(Body, Pset, GsScope, Ut, Fctx),
                                case (Okb =:= nil orelse Okb =:= []) of
                                    true -> {values, nil, nil};
                                    false -> xaf_t2_validate_case_cls(al_cdr(Cls), Pset, GsScope, Ub, Fctx)
                                end
                        end;
                        false -> case (not al_truthy(xaf_t2_quote_literal_ok_p(Tag))) of
                            true -> {values, nil, nil};
                            false -> {values, Okb_1, Ub_1} = xaf_t2_validate_items(Body, Pset, GsScope, Used, Fctx),
                            case (Okb_1 =:= nil orelse Okb_1 =:= []) of
                                true -> {values, nil, nil};
                                false -> xaf_t2_validate_case_cls(al_cdr(Cls), Pset, GsScope, Ub_1, Fctx)
                            end
                        end
                    end
            end
    end.

%% Validate `match`/`recv-match` clauses in a Tier 2 template, checking pattern binder safety.
xaf_t2_validate_match_cls(Cls, Pset, GsScope, Used, Fctx, IsRecv) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> {values, true, Used};
        false ->
            Cnd = xaf_item_node(al_car(Cls)),
            case ((not (al_at(Cnd, 0) =:= list)) orelse
                al_null(al_at(Cnd, 1)) orelse
                al_null(al_cdr(al_at(Cnd, 1)))) of
                true -> {values, nil, nil};
                false ->
                    Pat = xaf_item_node(al_car(al_at(Cnd, 1))),
                    Rest = al_cdr(al_at(Cnd, 1)),
                    IsAfter = case al_truthy(IsRecv) of
                        true ->
                            ((al_at(Pat, 0) =:= list) andalso
                                al_pairp(al_at(Pat, 1)) andalso
                                (xaf_sym_low(xaf_item_node(al_car(al_at(Pat, 1)))) =:= ":after"));
                        false -> nil
                    end,
                    case ((not al_truthy(IsAfter)) andalso (not al_truthy(xaf_pat_binders_mod_ok_p(Pat, Fctx)))) of
                        true -> {values, nil, nil};
                        false ->
                            {values, Okp, Up} = xaf_t2_validate_tmpl(Pat, Pset, GsScope, Used, Fctx),
                            case (Okp =:= nil orelse Okp =:= []) of
                                true -> {values, nil, nil};
                                false ->
                                    {values, Okb, Ub} = xaf_t2_validate_items(Rest, Pset, GsScope, Up, Fctx),
                                    case (Okb =:= nil orelse Okb =:= []) of
                                        true -> {values, nil, nil};
                                        false -> xaf_t2_validate_match_cls(al_cdr(Cls), Pset, GsScope, Ub, Fctx, IsRecv)
                                    end
                            end
                    end
            end
    end.

%% Validate every item in a Tier 2 template list and accumulate which macro parameters are referenced.
xaf_t2_validate_items(Items, Pset, GsScope, Used, Fctx) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, true, Used};
        false ->
            {values, Ok1, U1} = xaf_t2_validate_tmpl(xaf_item_node(al_car(Items)), Pset, GsScope, Used, Fctx),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, nil};
                false -> xaf_t2_validate_items(al_cdr(Items), Pset, GsScope, U1, Fctx)
            end
    end.

%% Certify that a quasiquoted `defmacro` body is a pure, hygienic Tier 2 template safe for anti-unification.
xaf_t2_validate_tmpl(Nd, Pset, GsScope, Used, Fctx) ->
    case (al_truthy(xaf_is_unq_splice_p(Nd)) orelse al_truthy(xaf_is_any_qq_p(Nd))) of
        true -> {values, nil, nil};
        false -> case (not al_null(xaf_unq_inner(Nd))) of
            true -> U = xaf_unq_inner(Nd),
            case (al_truthy(xaf_is_sym_node(U)) andalso maps:is_key(al_at(U, 2), Pset)) of
                true -> {values, true, al_put(Used, al_at(U, 2), true)};
                false -> {values, nil, nil}
            end;
            false -> K = al_at(Nd, 0),
            case (K =:= atom) of
                true -> case al_truthy(xaf_is_gs_node_p(Nd)) of
                    true -> case al_truthy(xaf_list_mem_str(GsScope, al_at(Nd, 2))) of
                        true -> {values, true, Used};
                        false -> {values, nil, nil}
                    end;
                    false -> case al_truthy(xaf_has_trailing_hash_node_p(Nd)) of
                        true -> {values, nil, nil};
                        false -> case (al_truthy(xaf_is_sym_node(Nd)) andalso
                            al_truthy(xaf_tmpl_sym_mod_unsafe_p(al_at(Nd, 2), Fctx))) of
                            true -> {values, nil, nil};
                            false -> {values, true, Used}
                        end
                    end
                end;
                false -> case (K =:= quote) of
                    true -> case ((al_at(Nd, 1) =:= "'") andalso
                        al_truthy(xaf_t2_quote_literal_ok_p(xaf_item_node(al_at(Nd, 2))))) of
                        true -> {values, true, Used};
                        false -> {values, nil, nil}
                    end;
                    false -> case (K =:= list) of
                        true -> Items = al_at(Nd, 1),
                        case (Items =:= nil orelse Items =:= []) of
                            true -> {values, true, Used};
                            false ->
                                Hd = xaf_item_node(al_car(Items)),
                                Hn = xaf_sym_low(Hd),
                                case (Hn =:= "quote") of
                                    true -> case ((xaf_list_len(Items) =:= 2) andalso
                                        al_truthy(xaf_t2_quote_literal_ok_p(xaf_item_node(al_car(al_cdr(Items)))))) of
                                        true -> {values, true, Used};
                                        false -> {values, nil, nil}
                                    end;
                                    false -> case (((Hn =:= "let") orelse
                                            (Hn =:= "let*") orelse
                                            ((Hn =:= "par-let") andalso
                                                (xaf_list_len(Items) >= 3) andalso
                                                (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list) andalso
                                                al_truthy(xaf_all_bnds_valid_p(al_at(xaf_item_node(al_car(al_cdr(Items))), 1))))) andalso
                                        (xaf_list_len(Items) >= 3) andalso
                                        (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                        true -> {values, Okb, Ub, Gs2} = xaf_t2_validate_let_bnds(
                                            al_at(xaf_item_node(al_car(al_cdr(Items))), 1),
                                            Pset,
                                            GsScope,
                                            (Hn =:= "let*"),
                                            Used,
                                            nil,
                                            nil,
                                            Fctx
                                        ),
                                        case (Okb =:= nil orelse Okb =:= []) of
                                            true -> {values, nil, nil};
                                            false -> xaf_t2_validate_items(al_cdr(al_cdr(Items)), Pset, Gs2, Ub, Fctx)
                                        end;
                                        false -> case ((Hn =:= "lambda") andalso
                                            (xaf_list_len(Items) >= 3) andalso
                                            (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                            true -> {values, Okp, Up, Gs2_1} = xaf_t2_validate_sym_binders(
                                                al_at(xaf_item_node(al_car(al_cdr(Items))), 1),
                                                Pset,
                                                GsScope,
                                                Used,
                                                nil,
                                                nil,
                                                Fctx,
                                                true
                                            ),
                                            case (Okp =:= nil orelse Okp =:= []) of
                                                true -> {values, nil, nil};
                                                false ->
                                                    {values, Lhdr, Lbody} = xaf_skip_lambda_header(al_cdr(al_cdr(Items))),
                                                    case (not al_truthy(xaf_t2_static_type_items_ok_p(Lhdr, Fctx))) of
                                                        true -> {values, nil, nil};
                                                        false -> xaf_t2_validate_items(Lbody, Pset, Gs2_1, Up, Fctx)
                                                    end
                                            end;
                                            false -> case (((Hn =:= "mv-let") orelse (Hn =:= "bind")) andalso
                                                (xaf_list_len(Items) >= 4) andalso
                                                (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                                true -> {values, Okpr, Upr} = xaf_t2_validate_tmpl(xaf_item_node(al_nth(2, Items)), Pset, GsScope, Used, Fctx),
                                                case (Okpr =:= nil orelse Okpr =:= []) of
                                                    true -> {values, nil, nil};
                                                    false ->
                                                        {values, Okv, Uv, Gs2_2} = xaf_t2_validate_sym_binders(
                                                            al_at(xaf_item_node(al_car(al_cdr(Items))), 1),
                                                            Pset,
                                                            GsScope,
                                                            Upr,
                                                            nil,
                                                            nil,
                                                            Fctx,
                                                            nil
                                                        ),
                                                        case (Okv =:= nil orelse Okv =:= []) of
                                                            true -> {values, nil, nil};
                                                            false -> xaf_t2_validate_items(al_cdr(al_cdr(al_cdr(Items))), Pset, Gs2_2, Uv, Fctx)
                                                        end
                                                end;
                                                false -> case ((Hn =:= "case") andalso (xaf_list_len(Items) >= 2)) of
                                                    true -> {values, Okk, Uk} = xaf_t2_validate_tmpl(xaf_item_node(al_car(al_cdr(Items))), Pset, GsScope, Used, Fctx),
                                                    case (Okk =:= nil orelse Okk =:= []) of
                                                        true -> {values, nil, nil};
                                                        false -> xaf_t2_validate_case_cls(al_cdr(al_cdr(Items)), Pset, GsScope, Uk, Fctx)
                                                    end;
                                                    false -> case ((Hn =:= "match") andalso (xaf_list_len(Items) >= 2)) of
                                                        true -> {values, Oks, Us} = xaf_t2_validate_tmpl(xaf_item_node(al_car(al_cdr(Items))), Pset, GsScope, Used, Fctx),
                                                        case (Oks =:= nil orelse Oks =:= []) of
                                                            true -> {values, nil, nil};
                                                            false -> xaf_t2_validate_match_cls(al_cdr(al_cdr(Items)), Pset, GsScope, Us, Fctx, nil)
                                                        end;
                                                        false -> case (Hn =:= "recv-match") of
                                                            true -> xaf_t2_validate_match_cls(al_cdr(Items), Pset, GsScope, Used, Fctx, true);
                                                            false -> xaf_t2_validate_items(Items, Pset, GsScope, Used, Fctx)
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                        end;
                        false -> {values, nil, nil}
                    end
                end
            end
        end
    end.

%% Ensure every declared Tier 2 macro parameter appears at least once in its template.
xaf_t2_all_params_used_p(Params, Used) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> true;
        false -> case maps:is_key(al_car(Params), Used) of
            true -> xaf_t2_all_params_used_p(al_cdr(Params), Used);
            false -> nil
        end
    end.

%% Recognize a bare type-variable symbol valid in a parameterized `impl` constraint list
%% (plain non-builtin, non-keyword, non-`!`, unqualified identifier).
% local
% -spec xaf_impl_tyvar_sym_p(list()) -> boolean().
xaf_impl_tyvar_sym_p(Nd) ->
    case al_truthy(xaf_is_sym_node(Nd)) of
        true ->
            begin
                S = al_at(Nd, 2),
                ((al_len(S) > 0) andalso
                    (not (al_at(S, 0) =:= 58)) andalso
                    (not (al_at(S, 0) =:= 33)) andalso
                    (bytes_find_byte(S, 0, 47) < 0) andalso
                    (not al_truthy(xaf_is_builtin_type_name_p(S))))
            end;
        false -> nil
    end.

%% Recognize a trait name symbol inside a `(tyvar Trait ...)` constraint clause.
% local
% -spec xaf_impl_trait_sym_p(list()) -> boolean().
xaf_impl_trait_sym_p(Nd) ->
    case al_truthy(xaf_is_sym_node(Nd)) of
        true ->
            begin
                S = al_at(Nd, 2),
                ((al_len(S) > 0) andalso (not (al_at(S, 0) =:= 58)) andalso (not (al_at(S, 0) =:= 33)))
            end;
        false -> nil
    end.

%% Check whether one element of an `impl` constraint list is `(tyvar Trait ...)`, a bare tyvar, or an `!e` effect var.
% local
% -spec xaf_impl_cons_elem_p(list()) -> boolean().
xaf_impl_cons_elem_p(It) ->
    Nd = xaf_item_node(It),
    case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
        true -> Xs = al_at(Nd, 1),
        case al_truthy(xaf_impl_tyvar_sym_p(xaf_item_node(al_car(Xs)))) of
            true ->
                xaf_all_p(al_cdr(Xs), fun(TIt) -> xaf_impl_trait_sym_p(xaf_item_node(TIt)) end);
            false -> nil
        end;
        false -> case al_truthy(xaf_impl_tyvar_sym_p(Nd)) of
            true -> true;
            false -> case al_truthy(xaf_is_sym_node(Nd)) of
                true -> S = al_at(Nd, 2),
                ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33) andalso (not al_truthy(xaf_cap_sym_p(S))));
                false -> nil
            end
        end
    end.

%% Recognize the leading constraint list `((a Ord) ...)` (or single bare tyvar `(a)`) of a parameterized `impl`,
%% distinguishing it from concrete `(Trait Type ...)` headers even when the first body form is a macro call.
% local
% -spec xaf_impl_cons_shape_p(list()) -> boolean().
xaf_impl_cons_shape_p(Nd) ->
    case (al_at(Nd, 0) =:= list) of
        true ->
            case al_pairp(al_at(Nd, 1)) of
                true ->
                    begin
                        Xs = al_at(Nd, 1),
                        X0 = xaf_item_node(al_car(Xs)),
                        case ((al_at(X0, 0) =:= list) orelse al_null(al_cdr(Xs))) of
                            true ->
                                xaf_all_p(Xs, fun(It) -> xaf_impl_cons_elem_p(It) end);
                            false -> nil
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Split the arguments after `trait` or `impl` into `(values hdr-items member-items)`, keeping
%% `:super <arg>` on `trait` and a leading `<constraints> <trait-app>` pair on parameterized `impl` as header.
% local
% -spec xaf_split_trait_impl_hdr(string(), list(list())) -> any().
xaf_split_trait_impl_hdr(Hn, Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> {values, nil, nil};
        false ->
            A0 = al_car(Args),
            Rest = al_cdr(Args),
            case ((Hn =:= "trait") andalso
                (is_list(Rest) andalso Rest =/= []) andalso
                (xaf_sym_low(xaf_item_node(al_car(Rest))) =:= ":super") andalso
                al_pairp(al_cdr(Rest))) of
                true -> {values, [A0, al_car(Rest), al_car(al_cdr(Rest))], al_cdr(al_cdr(Rest))};
                false -> case ((Hn =:= "impl") andalso
                    (is_list(Rest) andalso Rest =/= []) andalso
                    al_truthy(xaf_impl_cons_shape_p(xaf_item_node(A0))) andalso
                    al_truthy(begin
                        A1Nd = xaf_item_node(al_car(Rest)),
                        case (al_at(A1Nd, 0) =:= list) of
                            true ->
                                case al_pairp(al_at(A1Nd, 1)) of
                                    true ->
                                        case al_pairp(al_cdr(al_at(A1Nd, 1))) of
                                            true ->
                                                begin
                                                    H1 = xaf_sym_low(xaf_item_node(al_car(al_at(A1Nd, 1)))),
                                                    ((not (H1 =:= nil orelse H1 =:= [])) andalso (not al_truthy(xaf_defun_head_p(H1))))
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end)) of
                    true -> {values, [A0, al_car(Rest)], al_cdr(Rest)};
                    false -> {values, [A0], Rest}
                end
            end
    end.

%% Name bound by one `trait` or `impl` member: the head of a bodyless method declaration, or the
%% defined name of a `def`/`def-`/`defun`/`defun-local` member (plain or parameterized header).
% local
xaf_trait_impl_member_name(Nd) ->
    case (not ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1)))) of
        true -> nil;
        false ->
            Xs = al_at(Nd, 1),
            Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
            case (Hn =:= nil orelse Hn =:= []) of
                true -> nil;
                false -> case al_truthy(xaf_defun_head_p(Hn)) of
                    true -> case al_pairp(al_cdr(Xs)) of
                        true -> xaf_type_hdr_name(xaf_item_node(al_car(al_cdr(Xs))));
                        false -> nil
                    end;
                    false -> Hn
                end
            end
    end.

%% Collect the member names declared by every `trait` and defined by every `impl` in a scope,
%% descending into inline modules, so folding never emits a call those methods would capture.
% local
xaf_collect_trait_impl_defs(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case (not ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1)))) of
                true -> xaf_collect_trait_impl_defs(al_cdr(Items), Acc);
                false ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case ((Hn =:= "module") andalso al_pairp(al_cdr(Xs))) of
                        true -> xaf_collect_trait_impl_defs(al_cdr(Items), xaf_collect_trait_impl_defs(al_cdr(al_cdr(Xs)), Acc));
                        false -> case (al_truthy(xaf_trait_impl_head_p(Hn)) andalso al_pairp(al_cdr(Xs))) of
                            true -> {values, _Hdr, Members} = xaf_split_trait_impl_hdr(Hn, al_cdr(Xs)),
                            xaf_collect_trait_impl_defs(al_cdr(Items), xaf_collect_member_names(Members, Acc));
                            false -> xaf_collect_trait_impl_defs(al_cdr(Items), Acc)
                        end
                    end
            end
    end.

%% Fold one trait/impl body into the shadow set, skipping members that declare no name.
% local
xaf_collect_member_names(Members, Acc) ->
    case (Members =:= nil orelse Members =:= []) of
        true -> Acc;
        false ->
            Nm = xaf_trait_impl_member_name(xaf_item_node(al_car(Members))),
            xaf_collect_member_names(
                al_cdr(Members),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, Nm, true)
                end
            )
    end.

%% Recognize the `trait` and `impl` declaration heads, whose headers and method declarations
%% are never expression sites for rewriting, folding, or discovery.
% local
xaf_trait_impl_head_p(Name) ->
    ((Name =:= "trait") orelse (Name =:= "impl")).

%% Reject top-level definition forms, quotes, and unquoted heads as Tier 2 template roots.
xaf_t2_bad_tmpl_head_p(Hd) ->
    case (not al_null(xaf_unq_inner(Hd))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xaf_is_unq_splice_p(Hd) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xaf_is_any_qq_p(Hd) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xaf_has_trailing_hash_node_p(Hd) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    begin
                                        Hn = xaf_sym_low(Hd),
                                        case (Hn =:= "def") of
                                            AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                            _ ->
                                                case (Hn =:= "defun") of
                                                    AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                    _ ->
                                                        case (Hn =:= "def-") of
                                                            AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                            _ ->
                                                                case (Hn =:= "defun-local") of
                                                                    AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                    _ ->
                                                                        case (Hn =:= "defmacro") of
                                                                            AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                            _ ->
                                                                                case (Hn =:= "defvar") of
                                                                                    AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                    _ ->
                                                                                        case (Hn =:= "struct") of
                                                                                            AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                            _ ->
                                                                                                case (Hn =:= "defstruct") of
                                                                                                    AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                    _ ->
                                                                                                        case (Hn =:= "data") of
                                                                                                            AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                            _ ->
                                                                                                                case (Hn =:= "module") of
                                                                                                                    AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                    _ ->
                                                                                                                        case (Hn =:= "import") of
                                                                                                                            AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15;
                                                                                                                            _ ->
                                                                                                                                case (Hn =:= "export") of
                                                                                                                                    AlOr_16 when AlOr_16 =/= nil, AlOr_16 =/= false -> AlOr_16;
                                                                                                                                    _ ->
                                                                                                                                        case (Hn =:= "extern-c") of
                                                                                                                                            AlOr_17 when AlOr_17 =/= nil, AlOr_17 =/= false -> AlOr_17;
                                                                                                                                            _ ->
                                                                                                                                                case (Hn =:= "export-c") of
                                                                                                                                                    AlOr_18 when AlOr_18 =/= nil, AlOr_18 =/= false -> AlOr_18;
                                                                                                                                                    _ ->
                                                                                                                                                        case xaf_trait_impl_head_p(Hn) of
                                                                                                                                                            AlOr_19 when AlOr_19 =/= nil, AlOr_19 =/= false -> AlOr_19;
                                                                                                                                                            _ ->
                                                                                                                                                                ((Hn =:= "quote") orelse
                                                                                                                                                                    (Hn =:= "quasiquote") orelse
                                                                                                                                                                    (Hn =:= "unquote") orelse
                                                                                                                                                                    (Hn =:= "unquote-splicing"))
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

%% Harvest unique, unshadowed pure quasiquote `defmacro` definitions in a scope as Tier 2 fold specs.
xaf_collect_t2_macros(Items, Topdefs, Mcnts, Fctx0, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case ((al_at(Nd, 0) =:= list) andalso
                (xaf_list_len(al_at(Nd, 1)) =:= 4) andalso
                (xaf_list_head_low(Nd) =:= "defmacro")) of
                true ->
                    Xs = al_at(Nd, 1),
                    Mnd = xaf_item_node(al_car(al_cdr(Xs))),
                    Pnd = xaf_item_node(al_nth(2, Xs)),
                    Bnd = xaf_item_node(al_nth(3, Xs)),
                    Mlow = xaf_sym_low(Mnd),
                    case ((not (Mlow =:= nil orelse Mlow =:= [])) andalso
                        al_truthy(xaf_valid_macro_binder_p(Mlow)) andalso
                        (not al_truthy(xaf_t2_reserved_name_p(Mlow))) andalso
                        (maps:get(Mlow, Mcnts, nil) =:= 1) andalso
                        al_null(maps:get(Mlow, Topdefs, nil)) andalso
                        (al_at(Pnd, 0) =:= list)) of
                        true ->
                            {values, Okp, Params, Pset} = xaf_t2_parse_params(al_at(Pnd, 1), #{}, nil),
                            Tmpl = case al_truthy(Okp) of
                                true -> xaf_qq_inner(Bnd);
                                false -> nil
                            end,
                            case (al_truthy(Okp) andalso
                                (not (Tmpl =:= nil orelse Tmpl =:= [])) andalso
                                (al_at(Tmpl, 0) =:= list) andalso
                                al_pairp(al_at(Tmpl, 1)) andalso
                                (not al_truthy(xaf_t2_bad_tmpl_head_p(xaf_item_node(al_car(al_at(Tmpl, 1))))))) of
                                true ->
                                    {values, Okt, Used} = xaf_t2_validate_tmpl(Tmpl, Pset, nil, #{}, Fctx0),
                                    case (al_truthy(Okt) andalso al_truthy(xaf_t2_all_params_used_p(Params, Used))) of
                                        true ->
                                            xaf_collect_t2_macros(
                                                al_cdr(Items),
                                                Topdefs,
                                                Mcnts,
                                                Fctx0,
                                                al_cons(al_vec([al_at(Mnd, 1), Mlow, Params, Tmpl, xaf_disc_tmpl_free_syms(Tmpl, #{}, nil)]), Acc)
                                            );
                                        false -> xaf_collect_t2_macros(al_cdr(Items), Topdefs, Mcnts, Fctx0, Acc)
                                    end;
                                false -> xaf_collect_t2_macros(al_cdr(Items), Topdefs, Mcnts, Fctx0, Acc)
                            end;
                        false -> xaf_collect_t2_macros(al_cdr(Items), Topdefs, Mcnts, Fctx0, Acc)
                    end;
                false -> xaf_collect_t2_macros(al_cdr(Items), Topdefs, Mcnts, Fctx0, Acc)
            end
    end.

%% Initialize a scope's fold context with harvested definitions, module-local tables, and Tier 2 macro specs.
xaf_build_fold_ctx_init(Items, IsMod, FileTopdefs) ->
    {values, Topdefs, Mcnts} = xaf_collect_scope_defs(Items, #{}, #{}),
    ModLocals = case al_truthy(IsMod) of
        true -> xaf_put_str_list(maps:keys(Mcnts), Topdefs);
        false -> nil
    end,
    Ftd = case (FileTopdefs =:= nil orelse FileTopdefs =:= []) of
        true -> Topdefs;
        false -> FileTopdefs
    end,
    Fctx0 = al_vec([#{}, nil, Topdefs, Mcnts, ModLocals, #{}, #{}, nil, Ftd]),
    T2List = xaf_collect_t2_macros(Items, Topdefs, Mcnts, Fctx0, nil),
    al_vec([#{}, T2List, Topdefs, Mcnts, ModLocals, #{}, #{}, nil, Ftd]).

%% Tier 1 Folding: when, unless, when-let, if-let
%% Check whether a `(progn ...)` branch can be spliced into `when`/`unless`/`when-let` without losing comments.
xaf_progn_unwrap_ok_p(Nd, It, Nb, Fctx) ->
    case (al_at(Nd, 0) =:= list) of
        true ->
            case (xaf_list_head_low(Nd) =:= "progn") of
                true ->
                    case al_pairp(al_cdr(al_at(Nd, 1))) of
                        true ->
                            case al_truthy(xaf_core_unshadowed_p("progn", Nb, Fctx)) of
                                true ->
                                    ((not al_truthy(xaf_item_has_cmts_p(al_car(al_at(Nd, 1))))) andalso
                                        al_null(xaf_strip_blank_triv(al_at(Nd, 2), nil)) andalso
                                        (al_len(xaf_item_eol(It)) =:= 0));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Tier 1 fold: rewrite `(if c body nil)` to `when` and `(if c nil body)` to `unless` with shrinkage/comment checks.
xaf_try_fold_if_t1(Nd, Bound) ->
    Fctx = maps:get("__xaf_fold_ctx__", Bound, nil),
    case ((Fctx =:= nil orelse Fctx =:= []) orelse
        (not (al_at(Nd, 0) =:= list)) orelse
        (not (xaf_list_len(al_at(Nd, 1)) =:= 4))) of
        true -> {values, nil, Nd};
        false ->
            Items = al_at(Nd, 1),
            HdIt = al_car(Items),
            CIt = al_car(al_cdr(Items)),
            ThnIt = al_nth(2, Items),
            ElsIt = al_nth(3, Items),
            ThnNd = xaf_item_node(ThnIt),
            ElsNd = xaf_item_node(ElsIt),
            ThnNil = (xaf_sym_low(ThnNd) =:= "nil"),
            ElsNil = (xaf_sym_low(ElsNd) =:= "nil"),
            case ((not (xaf_sym_low(xaf_item_node(HdIt)) =:= "if")) orelse
                al_truthy(xaf_item_has_cmts_p(HdIt)) orelse
                (not al_truthy(xaf_core_unshadowed_p("if", Bound, Fctx))) orelse
                (not al_truthy(xaf_core_unshadowed_p("nil", Bound, Fctx)))) of
                true -> {values, nil, Nd};
                false -> case (al_truthy(ElsNil) andalso (not al_truthy(ThnNil))) of
                    true -> Tgt = xaf_t1_target("when", Bound, Fctx),
                    case ((Tgt =:= nil orelse Tgt =:= []) orelse al_truthy(xaf_item_has_cmts_p(ElsIt))) of
                        true -> {values, nil, Nd};
                        false ->
                            BodyIts = case al_truthy(xaf_progn_unwrap_ok_p(ThnNd, ThnIt, Bound, Fctx)) of
                                true ->
                                    Pargs = al_cdr(al_at(ThnNd, 1)),
                                    Plead = xaf_strip_blank_triv(xaf_item_triv(ThnIt), nil),
                                    case (Plead =:= nil orelse Plead =:= []) of
                                        true -> Pargs;
                                        false -> al_cons(xaf_prepend_triv_to_item(Plead, al_car(Pargs)), al_cdr(Pargs))
                                    end;
                                false -> [ThnIt]
                            end,
                            Res = xaf_mk_list_node([xaf_mk_sym_item(Tgt) | al_cons(CIt, BodyIts)], al_at(Nd, 2)),
                            case ((xaf_ast_node_count(Res) < xaf_ast_node_count(Nd)) andalso
                                (xaf_cst_node_cmts(Nd) =:= xaf_cst_node_cmts(Res))) of
                                true -> {values, true, Res};
                                false -> {values, nil, Nd}
                            end
                    end;
                    false -> case (al_truthy(ThnNil) andalso (not al_truthy(ElsNil))) of
                        true -> Tgt_1 = xaf_t1_target("unless", Bound, Fctx),
                        case ((Tgt_1 =:= nil orelse Tgt_1 =:= []) orelse al_truthy(xaf_item_has_cmts_p(ThnIt))) of
                            true -> {values, nil, Nd};
                            false ->
                                BodyIts_1 = case al_truthy(xaf_progn_unwrap_ok_p(ElsNd, ElsIt, Bound, Fctx)) of
                                    true ->
                                        Pargs_1 = al_cdr(al_at(ElsNd, 1)),
                                        Plead_1 = xaf_strip_blank_triv(xaf_item_triv(ElsIt), nil),
                                        case (Plead_1 =:= nil orelse Plead_1 =:= []) of
                                            true -> Pargs_1;
                                            false -> al_cons(xaf_prepend_triv_to_item(Plead_1, al_car(Pargs_1)), al_cdr(Pargs_1))
                                        end;
                                    false -> [ElsIt]
                                end,
                                Res_1 = xaf_mk_list_node([xaf_mk_sym_item(Tgt_1) | al_cons(CIt, BodyIts_1)], al_at(Nd, 2)),
                                case ((xaf_ast_node_count(Res_1) < xaf_ast_node_count(Nd)) andalso
                                    (xaf_cst_node_cmts(Nd) =:= xaf_cst_node_cmts(Res_1))) of
                                    true -> {values, true, Res_1};
                                    false -> {values, nil, Nd}
                                end
                        end;
                        false -> {values, nil, Nd}
                    end
                end
            end
    end.

%% Tier 1 fold: rewrite `(let ((v expr)) (if v then else))` to `when-let` or `if-let` when hygiene and comments hold.
xaf_try_fold_let_t1(Nd, Bound, Flags) ->
    Fctx = maps:get("__xaf_fold_ctx__", Bound, nil),
    case ((Fctx =:= nil orelse Fctx =:= []) orelse
        (not (al_at(Nd, 0) =:= list)) orelse
        (not (xaf_list_len(al_at(Nd, 1)) =:= 3))) of
        true -> {values, nil, Nd};
        false ->
            Items = al_at(Nd, 1),
            HdIt = al_car(Items),
            BndsIt = al_car(al_cdr(Items)),
            BodyIt = al_nth(2, Items),
            BndsNd = xaf_item_node(BndsIt),
            BodyNd = xaf_item_node(BodyIt),
            case ((not (xaf_sym_low(xaf_item_node(HdIt)) =:= "let")) orelse
                (not (al_at(BndsNd, 0) =:= list)) orelse
                (not (xaf_list_len(al_at(BndsNd, 1)) =:= 1)) orelse
                (not (al_at(BodyNd, 0) =:= list)) orelse
                (not (xaf_list_len(al_at(BodyNd, 1)) =:= 4)) orelse
                (not (xaf_list_head_low(BodyNd) =:= "if")) orelse
                al_truthy(xaf_item_has_cmts_p(HdIt)) orelse
                al_truthy(xaf_item_has_cmts_p(BndsIt)) orelse
                (not al_null(xaf_strip_blank_triv(al_at(BndsNd, 2), nil))) orelse
                (al_len(xaf_item_eol(BodyIt)) > 0) orelse
                (not al_null(xaf_strip_blank_triv(al_at(BodyNd, 2), nil))) orelse
                (not al_truthy(xaf_core_unshadowed_p("let", Bound, Fctx))) orelse
                (not al_truthy(xaf_core_unshadowed_p("if", Bound, Fctx))) orelse
                (not al_truthy(xaf_core_unshadowed_p("nil", Bound, Fctx)))) of
                true -> {values, nil, Nd};
                false ->
                    Bi = al_car(al_at(BndsNd, 1)),
                    BndNd = xaf_item_node(Bi),
                    V = xaf_bnd_plain_sym(BndNd),
                    IfIts = al_at(BodyNd, 1),
                    IfHdIt = al_car(IfIts),
                    CondIt = al_car(al_cdr(IfIts)),
                    ThnIt = al_nth(2, IfIts),
                    ElsIt = al_nth(3, IfIts),
                    CondSym = xaf_sym_low(xaf_item_node(CondIt)),
                    ThnNd = xaf_item_node(ThnIt),
                    ElsNd = xaf_item_node(ElsIt),
                    ThnNil = (xaf_sym_low(ThnNd) =:= "nil"),
                    ElsNil = (xaf_sym_low(ElsNd) =:= "nil"),
                    case ((V =:= nil orelse V =:= []) orelse
                        (not al_truthy(xaf_valid_macro_binder_p(V))) orelse
                        al_truthy(xaf_binder_mod_unsafe_p(V, Fctx)) orelse
                        (V =:= "if") orelse
                        (V =:= "let") orelse
                        (not (CondSym =:= V)) orelse
                        al_truthy(xaf_item_has_cmts_p(IfHdIt)) orelse
                        al_truthy(xaf_item_has_cmts_p(CondIt))) of
                        true -> {values, nil, Nd};
                        false ->
                            Nb = al_put(Bound, V, true),
                            LhsIt = al_car(al_at(BndNd, 1)),
                            RhsIt = al_car(al_cdr(al_at(BndNd, 1))),
                            BodyLead = xaf_strip_blank_triv(xaf_item_triv(BodyIt), nil),
                            case (al_truthy(ElsNil) andalso (not al_truthy(ThnNil))) of
                                true -> Tgt = xaf_t1_target("when-let", Bound, Fctx),
                                case ((Tgt =:= nil orelse Tgt =:= []) orelse al_truthy(xaf_item_has_cmts_p(ElsIt))) of
                                    true -> {values, nil, Nd};
                                    false ->
                                        {values, Rchg, Rhs2} = xaf_xform_node(xaf_item_node(RhsIt), Bound, Flags),
                                        Bi2 = case al_truthy(Rchg) of
                                            true -> xaf_item_with_node(Bi, xaf_mk_list_node([LhsIt, xaf_item_with_node(RhsIt, Rhs2)], al_at(BndNd, 2)));
                                            false -> Bi
                                        end,
                                        case al_truthy(xaf_progn_unwrap_ok_p(ThnNd, ThnIt, Nb, Fctx)) of
                                            true ->
                                                {values, Pchg, Pbody2} = xaf_xform_items(al_cdr(al_at(ThnNd, 1)), Nb, Flags),
                                                Lead = xaf_append(BodyLead, xaf_strip_blank_triv(xaf_item_triv(ThnIt), nil)),
                                                BIts = case (Lead =:= nil orelse Lead =:= []) of
                                                    true -> Pbody2;
                                                    false -> al_cons(xaf_prepend_triv_to_item(Lead, al_car(Pbody2)), al_cdr(Pbody2))
                                                end,
                                                Res = xaf_mk_list_node([xaf_mk_sym_item(Tgt) | al_cons(Bi2, BIts)], al_at(Nd, 2)),
                                                PostCnt = al_wrap((9 + al_wrap((xaf_ast_node_count(xaf_item_node(Bi2)) + xaf_ast_node_count_items(Pbody2, 0))))),
                                                case ((xaf_ast_node_count(Res) < PostCnt) andalso (xaf_cst_node_cmts(Nd) =:= xaf_cst_node_cmts(Res))) of
                                                    true -> {values, true, Res};
                                                    false -> {values, nil, Nd}
                                                end;
                                            false ->
                                                {values, Tchg, Thn2} = xaf_xform_node(ThnNd, Nb, Flags),
                                                ThnIt2 = xaf_prepend_triv_to_item(
                                                    BodyLead,
                                                    case al_truthy(Tchg) of
                                                        true -> xaf_item_with_node(ThnIt, Thn2);
                                                        false -> ThnIt
                                                    end
                                                ),
                                                Res_1 = xaf_mk_list_node([xaf_mk_sym_item(Tgt), Bi2, ThnIt2], al_at(Nd, 2)),
                                                PostCnt_1 = al_wrap((7 + al_wrap((xaf_ast_node_count(xaf_item_node(Bi2)) + xaf_ast_node_count(Thn2))))),
                                                case ((not (xaf_sym_low(Thn2) =:= "nil")) andalso
                                                    (xaf_ast_node_count(Res_1) < PostCnt_1) andalso
                                                    (xaf_cst_node_cmts(Nd) =:= xaf_cst_node_cmts(Res_1))) of
                                                    true -> {values, true, Res_1};
                                                    false -> {values, nil, Nd}
                                                end
                                        end
                                end;
                                false -> case (not al_truthy(ElsNil)) of
                                    true -> Tgt_1 = xaf_t1_target("if-let", Bound, Fctx),
                                    case ((Tgt_1 =:= nil orelse Tgt_1 =:= []) orelse
                                        al_truthy(xaf_mentions_sym(ElsNd, V)) orelse
                                        al_truthy(xaf_has_user_mac_call_p(ElsNd, Bound))) of
                                        true -> {values, nil, Nd};
                                        false ->
                                            {values, Rchg_1, Rhs2_1} = xaf_xform_node(xaf_item_node(RhsIt), Bound, Flags),
                                            {values, Tchg_1, Thn2_1} = xaf_xform_node(ThnNd, Nb, Flags),
                                            {values, Echg, Els2} = xaf_xform_node(ElsNd, Nb, Flags),
                                            case ((xaf_sym_low(Els2) =:= "nil") orelse al_truthy(xaf_mentions_sym(Els2, V))) of
                                                true -> {values, nil, Nd};
                                                false ->
                                                    Bi2_1 = case al_truthy(Rchg_1) of
                                                        true ->
                                                            xaf_item_with_node(
                                                                Bi,
                                                                xaf_mk_list_node([LhsIt, xaf_item_with_node(RhsIt, Rhs2_1)], al_at(BndNd, 2))
                                                            );
                                                        false -> Bi
                                                    end,
                                                    ThnIt2_1 = xaf_prepend_triv_to_item(
                                                        BodyLead,
                                                        case al_truthy(Tchg_1) of
                                                            true -> xaf_item_with_node(ThnIt, Thn2_1);
                                                            false -> ThnIt
                                                        end
                                                    ),
                                                    ElsIt2 = case al_truthy(Echg) of
                                                        true -> xaf_item_with_node(ElsIt, Els2);
                                                        false -> ElsIt
                                                    end,
                                                    Res_2 = xaf_mk_list_node([xaf_mk_sym_item(Tgt_1), Bi2_1, ThnIt2_1, ElsIt2], al_at(Nd, 2)),
                                                    PostCnt_2 = al_wrap((6 + al_wrap((xaf_ast_node_count(xaf_item_node(Bi2_1)) + al_wrap((xaf_ast_node_count(Thn2_1) + xaf_ast_node_count(Els2))))))),
                                                    case ((xaf_ast_node_count(Res_2) < PostCnt_2) andalso
                                                        (xaf_cst_node_cmts(Nd) =:= xaf_cst_node_cmts(Res_2))) of
                                                        true -> {values, true, Res_2};
                                                        false -> {values, nil, Nd}
                                                    end
                                            end
                                    end;
                                    false -> {values, nil, Nd}
                                end
                            end
                    end
            end
    end.

%% Tier 2 Folding: Pure Template Macro Anti-Unification + Self-Certifying Round-Trip
%% menv = #(bound fctx gs-scope tloc)
%% mst  = #(pmap gsmap revgs)  (pmap maps param -> (cons nd bound))
%% Check whether a template literal symbol is shadowed by an in-scope auto-gensym binding.
xaf_gs_scope_collides_sym_p(Sym, GsScope, Gsmap) ->
    case (GsScope =:= nil orelse GsScope =:= []) of
        true -> nil;
        false -> case (maps:get(al_car(GsScope), Gsmap, nil) =:= Sym) of
            true -> true;
            false -> xaf_gs_scope_collides_sym_p(Sym, al_cdr(GsScope), Gsmap)
        end
    end.

%% Check whether a matched macro argument references a local variable bound by an enclosing template gensym.
xaf_gs_scope_captured_by_arg_p(ArgNd, GsScope, Gsmap) ->
    case (GsScope =:= nil orelse GsScope =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Mapped = maps:get(al_car(GsScope), Gsmap, nil),
            case (not (Mapped =:= nil orelse Mapped =:= [])) of
                true ->
                    xaf_mentions_sym(ArgNd, Mapped);
                false -> nil
            end
        end) of
            true -> true;
            false -> xaf_gs_scope_captured_by_arg_p(ArgNd, al_cdr(GsScope), Gsmap)
        end
    end.

%% Match a template auto-gensym binder against a source symbol, enforcing a 1-to-1 bijection across bindings.
xaf_match_gs_binder(Gs, CandNd, Gsmap, Revgs, NewGs) ->
    case ((not al_truthy(xaf_is_sym_node(CandNd))) orelse al_truthy(xaf_list_mem_str(NewGs, Gs))) of
        true -> {values, nil, nil, nil, nil};
        false ->
            Sym = al_at(CandNd, 2),
            case (not al_truthy(xaf_valid_macro_binder_p(Sym))) of
                true -> {values, nil, nil, nil, nil};
                false ->
                    Prev = maps:get(Gs, Gsmap, nil),
                    case (not (Prev =:= nil orelse Prev =:= [])) of
                        true -> case (Prev =:= Sym) of
                            true -> {values, true, Gsmap, Revgs, al_cons(Gs, NewGs)};
                            false -> {values, nil, nil, nil, nil}
                        end;
                        false -> case maps:is_key(Sym, Revgs) of
                            true -> {values, nil, nil, nil, nil};
                            false -> {values, true, al_put(Gsmap, Gs, Sym), al_put(Revgs, Sym, Gs), al_cons(Gs, NewGs)}
                        end
                    end
            end
    end.

%% Match a non-gensym template binder (plain, typed, or unquoted param) against a source binding LHS.
xaf_match_literal_binder_node(Tlhs, Nlhs, EvalMenv, Mst) ->
    case (not al_null(xaf_unq_inner(Tlhs))) of
        true -> Name = xaf_sym_low(Nlhs),
        Fctx = al_at(EvalMenv, 1),
        case ((al_truthy(xaf_valid_macro_binder_p(Name)) andalso
                (not al_truthy(xaf_has_trailing_hash_p(Name)))) orelse
            ((al_at(Nlhs, 0) =:= list) andalso
                al_pairp(al_at(Nlhs, 1)) andalso
                al_pairp(al_cdr(al_at(Nlhs, 1))) andalso
                al_truthy(begin
                    Pnm = xaf_param_lhs_sym(Nlhs),
                    case al_truthy(xaf_valid_macro_binder_p(Pnm)) of
                        true ->
                            (not al_truthy(xaf_has_trailing_hash_p(Pnm)));
                        false -> nil
                    end
                end) andalso
                al_truthy(xaf_t2_static_type_items_ok_p(al_cdr(al_at(Nlhs, 1)), Fctx)) andalso
                al_null(al_at(Fctx, 4)) andalso
                al_null(al_at(Fctx, 7)) andalso
                al_null(maps:keys(al_at(Fctx, 5))) andalso
                al_null(maps:keys(al_at(Fctx, 6))))) of
            true -> xaf_match_tmpl(Tlhs, Nlhs, EvalMenv, Mst, nil);
            false -> nil
        end;
        false -> case ((al_at(Tlhs, 0) =:= list) andalso
            (al_at(Nlhs, 0) =:= list) andalso
            al_pairp(al_at(Tlhs, 1)) andalso
            al_pairp(al_at(Nlhs, 1)) andalso
            (xaf_list_len(al_at(Tlhs, 1)) =:= xaf_list_len(al_at(Nlhs, 1)))) of
            true -> Mst1 = xaf_match_tmpl(
                xaf_item_node(al_car(al_at(Tlhs, 1))),
                xaf_item_node(al_car(al_at(Nlhs, 1))),
                EvalMenv,
                Mst,
                nil
            ),
            case ((not (Mst1 =:= nil orelse Mst1 =:= [])) andalso
                al_truthy(xaf_node_struct_eq_list(al_cdr(al_at(Tlhs, 1)), al_cdr(al_at(Nlhs, 1))))) of
                true -> Mst1;
                false -> nil
            end;
            false -> xaf_match_tmpl(Tlhs, Nlhs, EvalMenv, Mst, nil)
        end
    end.

%% Unify `let`/`let*`/`par-let` binding lists between a Tier 2 template and candidate AST while updating scope.
xaf_match_let_bnds(Titems, Nitems, OuterMenv, CurMenv, Mst, SeqP, NewGs, SeenPar) ->
    case ((Titems =:= nil orelse Titems =:= []) andalso (Nitems =:= nil orelse Nitems =:= [])) of
        true -> Ogs = al_at(OuterMenv, 2),
        Cbound = al_at(CurMenv, 0),
        Fctx = al_at(CurMenv, 1),
        Cgs = al_at(CurMenv, 2),
        Ctloc = al_at(CurMenv, 3),
        FinGs = case al_truthy(SeqP) of
            true -> Cgs;
            false -> xaf_append(NewGs, Ogs)
        end,
        {values, Mst, al_vec([Cbound, Fctx, FinGs, Ctloc])};
        false -> case ((Titems =:= nil orelse Titems =:= []) orelse (Nitems =:= nil orelse Nitems =:= [])) of
            true -> {values, nil, nil};
            false -> Tb = xaf_item_node(al_car(Titems)),
            Nb = xaf_item_node(al_car(Nitems)),
            case ((not (al_at(Tb, 0) =:= list)) orelse
                (not (al_at(Nb, 0) =:= list)) orelse
                (not (xaf_list_len(al_at(Tb, 1)) =:= 2)) orelse
                (not (xaf_list_len(al_at(Nb, 1)) =:= 2))) of
                true -> {values, nil, nil};
                false ->
                    Tlhs = xaf_item_node(al_car(al_at(Tb, 1))),
                    Trhs = xaf_item_node(al_car(al_cdr(al_at(Tb, 1)))),
                    Nlhs = xaf_item_node(al_car(al_at(Nb, 1))),
                    Nrhs = xaf_item_node(al_car(al_cdr(al_at(Nb, 1)))),
                    Bnm = xaf_bnd_lhs_sym(Nb),
                    Fctx_1 = al_at(CurMenv, 1),
                    case ((not al_truthy(SeqP)) andalso
                        (not (Bnm =:= nil orelse Bnm =:= [])) andalso
                        maps:is_key(Bnm, SeenPar)) of
                        true -> {values, nil, nil};
                        false ->
                            SeenPar2 = case (al_truthy(SeqP) orelse (Bnm =:= nil orelse Bnm =:= [])) of
                                true -> SeenPar;
                                false -> al_put(SeenPar, Bnm, true)
                            end,
                            EvalMenv = case al_truthy(SeqP) of
                                true -> CurMenv;
                                false -> OuterMenv
                            end,
                            Mst1 = xaf_match_tmpl(Trhs, Nrhs, EvalMenv, Mst, nil),
                            case (Mst1 =:= nil orelse Mst1 =:= []) of
                                true -> {values, nil, nil};
                                false ->
                                    Cbound_1 = al_at(CurMenv, 0),
                                    Cgs_1 = al_at(CurMenv, 2),
                                    Ctloc_1 = al_at(CurMenv, 3),
                                    case al_truthy(xaf_is_gs_node_p(Tlhs)) of
                                        true ->
                                            {values, Ok2, G2, R2, Ng2} = xaf_match_gs_binder(al_at(Tlhs, 2), Nlhs, al_at(Mst1, 1), al_at(Mst1, 2), NewGs),
                                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                                true -> {values, nil, nil};
                                                false ->
                                                    Mst2 = al_vec([al_at(Mst1, 0), G2, R2]),
                                                    Cbound2 = case (Bnm =:= nil orelse Bnm =:= []) of
                                                        true -> Cbound_1;
                                                        false -> al_put(Cbound_1, Bnm, true)
                                                    end,
                                                    Cgs2 = case al_truthy(SeqP) of
                                                        true -> al_cons(al_at(Tlhs, 2), Cgs_1);
                                                        false -> Cgs_1
                                                    end,
                                                    Cur2 = al_vec([Cbound2, Fctx_1, Cgs2, Ctloc_1]),
                                                    xaf_match_let_bnds(al_cdr(Titems), al_cdr(Nitems), OuterMenv, Cur2, Mst2, SeqP, Ng2, SeenPar2)
                                            end;
                                        false ->
                                            Tbnm = xaf_bnd_lhs_sym(Tb),
                                            case ((al_null(xaf_unq_inner(Tlhs)) andalso
                                                    (not (Tbnm =:= nil orelse Tbnm =:= [])) andalso
                                                    al_truthy(xaf_binder_mod_unsafe_p(Tbnm, Fctx_1))) orelse
                                                ((not al_null(xaf_unq_inner(Tlhs))) andalso
                                                    (not (Bnm =:= nil orelse Bnm =:= [])) andalso
                                                    al_truthy(xaf_binder_mod_unsafe_p(Bnm, Fctx_1)))) of
                                                true -> {values, nil, nil};
                                                false ->
                                                    Mst2_1 = xaf_match_literal_binder_node(Tlhs, Nlhs, EvalMenv, Mst1),
                                                    case (Mst2_1 =:= nil orelse Mst2_1 =:= []) of
                                                        true -> {values, nil, nil};
                                                        false ->
                                                            Cbound2_1 = case (Bnm =:= nil orelse Bnm =:= []) of
                                                                true -> Cbound_1;
                                                                false -> al_put(Cbound_1, Bnm, true)
                                                            end,
                                                            Ctloc2 = case (al_null(xaf_unq_inner(Tlhs)) andalso (not (Tbnm =:= nil orelse Tbnm =:= []))) of
                                                                true -> al_put(Ctloc_1, Tbnm, true);
                                                                false -> Ctloc_1
                                                            end,
                                                            Cur2_1 = al_vec([Cbound2_1, Fctx_1, Cgs_1, Ctloc2]),
                                                            xaf_match_let_bnds(al_cdr(Titems), al_cdr(Nitems), OuterMenv, Cur2_1, Mst2_1, SeqP, NewGs, SeenPar2)
                                                    end
                                            end
                                    end
                            end
                    end
            end
        end
    end.

%% Unify `lambda`/`mv-let`/`bind` parameter lists between a Tier 2 template and candidate AST.
xaf_match_sym_binders(Titems, Nitems, OuterMenv, CurMenv, Mst, NewGs, SeenPar, AllowRest) ->
    case ((Titems =:= nil orelse Titems =:= []) andalso (Nitems =:= nil orelse Nitems =:= [])) of
        true -> Cbound = al_at(CurMenv, 0),
        Fctx = al_at(CurMenv, 1),
        Ctloc = al_at(CurMenv, 3),
        {values, Mst, al_vec([Cbound, Fctx, xaf_append(NewGs, al_at(OuterMenv, 2)), Ctloc])};
        false -> case ((Titems =:= nil orelse Titems =:= []) orelse (Nitems =:= nil orelse Nitems =:= [])) of
            true -> {values, nil, nil};
            false -> Tn = xaf_item_node(al_car(Titems)),
            Nn = xaf_item_node(al_car(Nitems)),
            TRest = case al_truthy(xaf_is_sym_node(Tn)) of true -> (al_at(Tn, 2) =:= "&rest"); false -> nil end,
            NRest = case al_truthy(xaf_is_sym_node(Nn)) of true -> (al_at(Nn, 2) =:= "&rest"); false -> nil end,
            case (al_truthy(TRest) orelse al_truthy(NRest)) of
                true -> case (al_truthy(AllowRest) andalso
                    al_truthy(TRest) andalso
                    al_truthy(NRest) andalso
                    al_pairp(al_cdr(Titems)) andalso
                    al_null(al_cdr(al_cdr(Titems))) andalso
                    al_pairp(al_cdr(Nitems)) andalso
                    al_null(al_cdr(al_cdr(Nitems)))) of
                    true -> xaf_match_sym_binders(al_cdr(Titems), al_cdr(Nitems), OuterMenv, CurMenv, Mst, NewGs, SeenPar, nil);
                    false -> {values, nil, nil}
                end;
                false -> Bnm = xaf_param_lhs_sym(Nn),
                Cbound_1 = al_at(CurMenv, 0),
                Fctx_1 = al_at(CurMenv, 1),
                Cgs = al_at(CurMenv, 2),
                Ctloc_1 = al_at(CurMenv, 3),
                case ((not (Bnm =:= nil orelse Bnm =:= [])) andalso maps:is_key(Bnm, SeenPar)) of
                    true -> {values, nil, nil};
                    false ->
                        SeenPar2 = case (Bnm =:= nil orelse Bnm =:= []) of
                            true -> SeenPar;
                            false -> al_put(SeenPar, Bnm, true)
                        end,
                        case al_truthy(xaf_is_gs_node_p(Tn)) of
                            true ->
                                {values, Ok1, G1, R1, Ng1} = xaf_match_gs_binder(al_at(Tn, 2), Nn, al_at(Mst, 1), al_at(Mst, 2), NewGs),
                                case (Ok1 =:= nil orelse Ok1 =:= []) of
                                    true -> {values, nil, nil};
                                    false ->
                                        Mst1 = al_vec([al_at(Mst, 0), G1, R1]),
                                        Cbound2 = case (Bnm =:= nil orelse Bnm =:= []) of
                                            true -> Cbound_1;
                                            false -> al_put(Cbound_1, Bnm, true)
                                        end,
                                        Cur2 = al_vec([Cbound2, Fctx_1, Cgs, Ctloc_1]),
                                        xaf_match_sym_binders(
                                            al_cdr(Titems),
                                            al_cdr(Nitems),
                                            OuterMenv,
                                            Cur2,
                                            Mst1,
                                            Ng1,
                                            SeenPar2,
                                            AllowRest
                                        )
                                end;
                            false ->
                                Tbnm = xaf_param_lhs_sym(Tn),
                                case ((al_null(xaf_unq_inner(Tn)) andalso
                                        (not (Tbnm =:= nil orelse Tbnm =:= [])) andalso
                                        al_truthy(xaf_binder_mod_unsafe_p(Tbnm, Fctx_1))) orelse
                                    ((not al_null(xaf_unq_inner(Tn))) andalso
                                        (not (Bnm =:= nil orelse Bnm =:= [])) andalso
                                        al_truthy(xaf_binder_mod_unsafe_p(Bnm, Fctx_1)))) of
                                    true -> {values, nil, nil};
                                    false ->
                                        Mst1_1 = xaf_match_literal_binder_node(Tn, Nn, OuterMenv, Mst),
                                        case (Mst1_1 =:= nil orelse Mst1_1 =:= []) of
                                            true -> {values, nil, nil};
                                            false ->
                                                Cbound2_1 = case (Bnm =:= nil orelse Bnm =:= []) of
                                                    true -> Cbound_1;
                                                    false -> al_put(Cbound_1, Bnm, true)
                                                end,
                                                Ctloc2 = case (al_null(xaf_unq_inner(Tn)) andalso (not (Tbnm =:= nil orelse Tbnm =:= []))) of
                                                    true -> al_put(Ctloc_1, Tbnm, true);
                                                    false -> Ctloc_1
                                                end,
                                                Cur2_1 = al_vec([Cbound2_1, Fctx_1, Cgs, Ctloc2]),
                                                xaf_match_sym_binders(
                                                    al_cdr(Titems),
                                                    al_cdr(Nitems),
                                                    OuterMenv,
                                                    Cur2_1,
                                                    Mst1_1,
                                                    NewGs,
                                                    SeenPar2,
                                                    AllowRest
                                                )
                                        end
                                end
                        end
                end
            end
        end
    end.

%% Unify `case` clauses between a Tier 2 template and candidate AST.
xaf_match_case_cls(Tcls, Ncls, Menv, Mst) ->
    case ((Tcls =:= nil orelse Tcls =:= []) andalso (Ncls =:= nil orelse Ncls =:= [])) of
        true -> Mst;
        false -> case ((Tcls =:= nil orelse Tcls =:= []) orelse (Ncls =:= nil orelse Ncls =:= [])) of
            true -> nil;
            false -> Tc = xaf_item_node(al_car(Tcls)),
            Nc = xaf_item_node(al_car(Ncls)),
            case ((not (al_at(Tc, 0) =:= list)) orelse
                (not (al_at(Nc, 0) =:= list)) orelse
                al_null(al_at(Tc, 1)) orelse
                al_null(al_at(Nc, 1)) orelse
                (not (xaf_list_len(al_at(Tc, 1)) =:= xaf_list_len(al_at(Nc, 1))))) of
                true -> nil;
                false ->
                    Ttag = xaf_item_node(al_car(al_at(Tc, 1))),
                    Ntag = xaf_item_node(al_car(al_at(Nc, 1))),
                    Tbody = al_cdr(al_at(Tc, 1)),
                    Nbody = al_cdr(al_at(Nc, 1)),
                    Mst1 = case (not al_null(xaf_unq_inner(Ttag))) of
                        true -> xaf_match_tmpl(Ttag, Ntag, Menv, Mst, nil);
                        false -> case (al_truthy(xaf_t2_quote_literal_ok_p(Ttag)) andalso al_truthy(xaf_node_struct_eq(Ttag, Ntag))) of
                            true -> Mst;
                            false -> nil
                        end
                    end,
                    case (Mst1 =:= nil orelse Mst1 =:= []) of
                        true -> nil;
                        false ->
                            Mst2 = xaf_match_tmpl_items(Tbody, Nbody, Menv, Mst1),
                            case (Mst2 =:= nil orelse Mst2 =:= []) of
                                true -> nil;
                                false -> xaf_match_case_cls(al_cdr(Tcls), al_cdr(Ncls), Menv, Mst2)
                            end
                    end
            end
        end
    end.

%% Unify `match`/`recv-match` clauses between a Tier 2 template and candidate AST, binding pattern vars.
xaf_match_match_cls(Tcls, Ncls, Menv, Mst, IsRecv) ->
    case ((Tcls =:= nil orelse Tcls =:= []) andalso (Ncls =:= nil orelse Ncls =:= [])) of
        true -> Mst;
        false -> case ((Tcls =:= nil orelse Tcls =:= []) orelse (Ncls =:= nil orelse Ncls =:= [])) of
            true -> nil;
            false -> Tc = xaf_item_node(al_car(Tcls)),
            Nc = xaf_item_node(al_car(Ncls)),
            case ((not (al_at(Tc, 0) =:= list)) orelse
                (not (al_at(Nc, 0) =:= list)) orelse
                al_null(al_at(Tc, 1)) orelse
                al_null(al_at(Nc, 1)) orelse
                al_null(al_cdr(al_at(Tc, 1))) orelse
                al_null(al_cdr(al_at(Nc, 1))) orelse
                (not (xaf_list_len(al_at(Tc, 1)) =:= xaf_list_len(al_at(Nc, 1))))) of
                true -> nil;
                false ->
                    Tpat = xaf_item_node(al_car(al_at(Tc, 1))),
                    Npat = xaf_item_node(al_car(al_at(Nc, 1))),
                    Trest = al_cdr(al_at(Tc, 1)),
                    Nrest = al_cdr(al_at(Nc, 1)),
                    Fctx = al_at(Menv, 1),
                    IsAfter = case al_truthy(IsRecv) of
                        true ->
                            ((al_at(Tpat, 0) =:= list) andalso
                                al_pairp(al_at(Tpat, 1)) andalso
                                (xaf_sym_low(xaf_item_node(al_car(al_at(Tpat, 1)))) =:= ":after"));
                        false -> nil
                    end,
                    case ((not al_truthy(IsAfter)) andalso
                        ((not al_truthy(xaf_pat_binders_mod_ok_p(Tpat, Fctx))) orelse
                            (not al_truthy(xaf_pat_binders_mod_ok_p(Npat, Fctx))))) of
                        true -> nil;
                        false ->
                            Mst1 = xaf_match_tmpl(Tpat, Npat, Menv, Mst, nil),
                            case (Mst1 =:= nil orelse Mst1 =:= []) of
                                true -> nil;
                                false ->
                                    Bmenv = case al_truthy(IsAfter) of
                                        true -> Menv;
                                        false ->
                                            al_vec([
                                                xaf_bind_pat_vars(Npat, al_at(Menv, 0)),
                                                Fctx,
                                                al_at(Menv, 2),
                                                xaf_bind_pat_vars(Tpat, al_at(Menv, 3))
                                            ])
                                    end,
                                    Mst2 = xaf_match_tmpl_items(Trest, Nrest, Bmenv, Mst1),
                                    case (Mst2 =:= nil orelse Mst2 =:= []) of
                                        true -> nil;
                                        false -> xaf_match_match_cls(al_cdr(Tcls), al_cdr(Ncls), Menv, Mst2, IsRecv)
                                    end
                            end
                    end
            end
        end
    end.

%% Sequentially unify corresponding items of a template list and candidate list.
xaf_match_tmpl_items(Titems, Nitems, Menv, Mst) ->
    case ((Titems =:= nil orelse Titems =:= []) andalso (Nitems =:= nil orelse Nitems =:= [])) of
        true -> Mst;
        false -> case ((Titems =:= nil orelse Titems =:= []) orelse (Nitems =:= nil orelse Nitems =:= [])) of
            true -> nil;
            false -> Mst1 = xaf_match_tmpl(xaf_item_node(al_car(Titems)), xaf_item_node(al_car(Nitems)), Menv, Mst, nil),
            case (Mst1 =:= nil orelse Mst1 =:= []) of
                true -> nil;
                false -> xaf_match_tmpl_items(al_cdr(Titems), al_cdr(Nitems), Menv, Mst1)
            end
        end
    end.

%% Anti-unify a Tier 2 macro template against a candidate CST node with capture, purity, and shadowing guards.
xaf_match_tmpl(Tnd, Nd, Menv, Mst, IsHead) ->
    Unq = xaf_unq_inner(Tnd),
    Bound = al_at(Menv, 0),
    Fctx = al_at(Menv, 1),
    GsScope = al_at(Menv, 2),
    Tloc = al_at(Menv, 3),
    case (not (Unq =:= nil orelse Unq =:= [])) of
        true ->
            P = al_at(Unq, 2),
            Pmap = al_at(Mst, 0),
            Gsmap = al_at(Mst, 1),
            Revgs = al_at(Mst, 2),
            case (al_truthy(xaf_gs_scope_captured_by_arg_p(Nd, GsScope, Gsmap)) orelse
                ((not (GsScope =:= nil orelse GsScope =:= [])) andalso
                    al_truthy(xaf_has_user_mac_call_p(Nd, Bound)))) of
                true -> nil;
                false -> case maps:is_key(P, Pmap) of
                    true -> Prev = maps:get(P, Pmap, nil),
                    case (al_truthy(xaf_node_struct_eq(al_car(Prev), Nd)) andalso
                        al_truthy(xaf_expr_pure_p(al_car(Prev), al_cdr(Prev), Fctx)) andalso
                        al_truthy(xaf_expr_pure_p(Nd, Bound, Fctx))) of
                        true -> Mst;
                        false -> nil
                    end;
                    false -> al_vec([al_put(Pmap, P, al_cons(Nd, Bound)), Gsmap, Revgs])
                end
            end;
        false ->
            Tk = al_at(Tnd, 0),
            Nk = al_at(Nd, 0),
            case (not (Tk =:= Nk)) of
                true -> nil;
                false -> case (Tk =:= atom) of
                    true -> Gsmap_1 = al_at(Mst, 1),
                    case al_truthy(xaf_is_gs_node_p(Tnd)) of
                        true -> Gs = al_at(Tnd, 2),
                        case (al_truthy(xaf_list_mem_str(GsScope, Gs)) andalso
                            al_truthy(xaf_is_sym_node(Nd)) andalso
                            ((not al_truthy(IsHead)) orelse (not al_truthy(xaf_is_core_sym_p(al_at(Nd, 2))))) andalso
                            (al_at(Nd, 2) =:= maps:get(Gs, Gsmap_1, nil))) of
                            true -> Mst;
                            false -> nil
                        end;
                        false -> case al_truthy(xaf_has_trailing_hash_node_p(Tnd)) of
                            true -> nil;
                            false -> case al_truthy(xaf_is_sym_node(Tnd)) of
                                true -> Sym = al_at(Tnd, 2),
                                case (al_truthy(xaf_is_sym_node(Nd)) andalso
                                    (Sym =:= al_at(Nd, 2)) andalso
                                    (not al_truthy(xaf_gs_scope_collides_sym_p(Sym, GsScope, Gsmap_1))) andalso
                                    ((not al_truthy(IsHead)) orelse
                                        al_null(maps:get(Sym, Bound, nil)) orelse
                                        maps:is_key(Sym, Tloc)) andalso
                                    (maps:is_key(Sym, Tloc) orelse (not al_truthy(xaf_tmpl_sym_mod_unsafe_p(Sym, Fctx))))) of
                                    true -> Mst;
                                    false -> nil
                                end;
                                false -> case ((not al_truthy(xaf_is_sym_node(Nd))) andalso (al_at(Tnd, 2) =:= al_at(Nd, 2))) of
                                    true -> Mst;
                                    false -> nil
                                end
                            end
                        end
                    end;
                    false -> case (Tk =:= quote) of
                        true -> case ((al_at(Tnd, 1) =:= "'") andalso
                            al_truthy(xaf_t2_quote_literal_ok_p(xaf_item_node(al_at(Tnd, 2)))) andalso
                            al_truthy(xaf_node_struct_eq(Tnd, Nd))) of
                            true -> Mst;
                            false -> nil
                        end;
                        false -> case (Tk =:= list) of
                            true -> Tits = al_at(Tnd, 1),
                            Nits = al_at(Nd, 1),
                            case ((Tits =:= nil orelse Tits =:= []) andalso (Nits =:= nil orelse Nits =:= [])) of
                                true -> Mst;
                                false -> case ((Tits =:= nil orelse Tits =:= []) orelse (Nits =:= nil orelse Nits =:= [])) of
                                    true -> nil;
                                    false -> Tlen = xaf_list_len(Tits),
                                    case (not (Tlen =:= xaf_list_len(Nits))) of
                                        true -> nil;
                                        false ->
                                            Thd = xaf_item_node(al_car(Tits)),
                                            Nhd = xaf_item_node(al_car(Nits)),
                                            Thn = xaf_sym_low(Thd),
                                            case (Thn =:= "quote") of
                                                true -> case ((Tlen =:= 2) andalso
                                                    al_truthy(xaf_core_unshadowed_p("quote", Bound, Fctx)) andalso
                                                    al_truthy(xaf_t2_quote_literal_ok_p(xaf_item_node(al_car(al_cdr(Tits))))) andalso
                                                    al_truthy(xaf_node_struct_eq(Tnd, Nd))) of
                                                    true -> Mst;
                                                    false -> nil
                                                end;
                                                false -> Mst1 = xaf_match_tmpl(Thd, Nhd, Menv, Mst, true),
                                                case (Mst1 =:= nil orelse Mst1 =:= []) of
                                                    true -> nil;
                                                    false -> case (((Thn =:= "let") orelse
                                                            (Thn =:= "let*") orelse
                                                            ((Thn =:= "par-let") andalso
                                                                (Tlen >= 3) andalso
                                                                (al_at(xaf_item_node(al_car(al_cdr(Tits))), 0) =:= list) andalso
                                                                (al_at(xaf_item_node(al_car(al_cdr(Nits))), 0) =:= list) andalso
                                                                al_truthy(xaf_all_bnds_valid_p(al_at(xaf_item_node(al_car(al_cdr(Tits))), 1))) andalso
                                                                al_truthy(xaf_all_bnds_valid_p(al_at(xaf_item_node(al_car(al_cdr(Nits))), 1))))) andalso
                                                        (Tlen >= 3) andalso
                                                        (al_at(xaf_item_node(al_car(al_cdr(Tits))), 0) =:= list) andalso
                                                        (al_at(xaf_item_node(al_car(al_cdr(Nits))), 0) =:= list) andalso
                                                        al_truthy(xaf_core_unshadowed_p(Thn, Bound, Fctx))) of
                                                        true -> {values, Mst2, Bmenv} = xaf_match_let_bnds(
                                                            al_at(xaf_item_node(al_car(al_cdr(Tits))), 1),
                                                            al_at(xaf_item_node(al_car(al_cdr(Nits))), 1),
                                                            Menv,
                                                            Menv,
                                                            Mst1,
                                                            (Thn =:= "let*"),
                                                            nil,
                                                            #{}
                                                        ),
                                                        case (Mst2 =:= nil orelse Mst2 =:= []) of
                                                            true -> nil;
                                                            false -> xaf_match_tmpl_items(al_cdr(al_cdr(Tits)), al_cdr(al_cdr(Nits)), Bmenv, Mst2)
                                                        end;
                                                        false -> case ((Thn =:= "lambda") andalso
                                                            (Tlen >= 3) andalso
                                                            (al_at(xaf_item_node(al_car(al_cdr(Tits))), 0) =:= list) andalso
                                                            (al_at(xaf_item_node(al_car(al_cdr(Nits))), 0) =:= list) andalso
                                                            al_truthy(xaf_core_unshadowed_p("lambda", Bound, Fctx))) of
                                                            true -> {values, LhdrT, LbodyT} = xaf_skip_lambda_header(al_cdr(al_cdr(Tits))),
                                                            {values, LhdrN, LbodyN} = xaf_skip_lambda_header(al_cdr(al_cdr(Nits))),
                                                            case (not al_truthy(xaf_node_struct_eq_list(LhdrT, LhdrN))) of
                                                                true -> nil;
                                                                false ->
                                                                    {values, Mst2_1, Bmenv_1} = xaf_match_sym_binders(
                                                                        al_at(xaf_item_node(al_car(al_cdr(Tits))), 1),
                                                                        al_at(xaf_item_node(al_car(al_cdr(Nits))), 1),
                                                                        Menv,
                                                                        Menv,
                                                                        Mst1,
                                                                        nil,
                                                                        #{},
                                                                        true
                                                                    ),
                                                                    case (Mst2_1 =:= nil orelse Mst2_1 =:= []) of
                                                                        true -> nil;
                                                                        false -> xaf_match_tmpl_items(LbodyT, LbodyN, Bmenv_1, Mst2_1)
                                                                    end
                                                            end;
                                                            false -> case (((Thn =:= "mv-let") orelse (Thn =:= "bind")) andalso
                                                                (Tlen >= 4) andalso
                                                                (al_at(xaf_item_node(al_car(al_cdr(Tits))), 0) =:= list) andalso
                                                                (al_at(xaf_item_node(al_car(al_cdr(Nits))), 0) =:= list) andalso
                                                                al_truthy(xaf_core_unshadowed_p(Thn, Bound, Fctx))) of
                                                                true -> Mst2_2 = xaf_match_tmpl(xaf_item_node(al_nth(2, Tits)), xaf_item_node(al_nth(2, Nits)), Menv, Mst1, nil),
                                                                case (Mst2_2 =:= nil orelse Mst2_2 =:= []) of
                                                                    true -> nil;
                                                                    false ->
                                                                        {values, Mst3, Bmenv_2} = xaf_match_sym_binders(
                                                                            al_at(xaf_item_node(al_car(al_cdr(Tits))), 1),
                                                                            al_at(xaf_item_node(al_car(al_cdr(Nits))), 1),
                                                                            Menv,
                                                                            Menv,
                                                                            Mst2_2,
                                                                            nil,
                                                                            #{},
                                                                            nil
                                                                        ),
                                                                        case (Mst3 =:= nil orelse Mst3 =:= []) of
                                                                            true -> nil;
                                                                            false -> xaf_match_tmpl_items(al_cdr(al_cdr(al_cdr(Tits))), al_cdr(al_cdr(al_cdr(Nits))), Bmenv_2, Mst3)
                                                                        end
                                                                end;
                                                                false -> case ((Thn =:= "case") andalso
                                                                    (Tlen >= 2) andalso
                                                                    al_truthy(xaf_core_unshadowed_p("case", Bound, Fctx))) of
                                                                    true -> Mst2_3 = xaf_match_tmpl(
                                                                        xaf_item_node(al_car(al_cdr(Tits))),
                                                                        xaf_item_node(al_car(al_cdr(Nits))),
                                                                        Menv,
                                                                        Mst1,
                                                                        nil
                                                                    ),
                                                                    case (Mst2_3 =:= nil orelse Mst2_3 =:= []) of
                                                                        true -> nil;
                                                                        false -> xaf_match_case_cls(al_cdr(al_cdr(Tits)), al_cdr(al_cdr(Nits)), Menv, Mst2_3)
                                                                    end;
                                                                    false -> case ((Thn =:= "match") andalso
                                                                        (Tlen >= 2) andalso
                                                                        al_truthy(xaf_core_unshadowed_p("match", Bound, Fctx))) of
                                                                        true -> Mst2_4 = xaf_match_tmpl(
                                                                            xaf_item_node(al_car(al_cdr(Tits))),
                                                                            xaf_item_node(al_car(al_cdr(Nits))),
                                                                            Menv,
                                                                            Mst1,
                                                                            nil
                                                                        ),
                                                                        case (Mst2_4 =:= nil orelse Mst2_4 =:= []) of
                                                                            true -> nil;
                                                                            false -> xaf_match_match_cls(al_cdr(al_cdr(Tits)), al_cdr(al_cdr(Nits)), Menv, Mst2_4, nil)
                                                                        end;
                                                                        false -> case ((Thn =:= "recv-match") andalso al_truthy(xaf_core_unshadowed_p("recv-match", Bound, Fctx))) of
                                                                            true -> xaf_match_match_cls(al_cdr(Tits), al_cdr(Nits), Menv, Mst1, true);
                                                                            false -> xaf_match_tmpl_items(al_cdr(Tits), al_cdr(Nits), Menv, Mst1)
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
                    end
                end
            end
    end.

%% Instantiate every item of a template list for round-trip certification.
xaf_inst_tmpl_items(Titems, Pmap, Gsmap, Acc) ->
    case (Titems =:= nil orelse Titems =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nd2 = xaf_inst_tmpl(xaf_item_node(al_car(Titems)), Pmap, Gsmap),
            xaf_inst_tmpl_items(al_cdr(Titems), Pmap, Gsmap, al_cons(xaf_mk_item(nil, Nd2, ""), Acc))
    end.

%% Re-expand a matched Tier 2 template with its captured arguments and gensyms to certify structural equality.
xaf_inst_tmpl(Tnd, Pmap, Gsmap) ->
    Unq = xaf_unq_inner(Tnd),
    case (not (Unq =:= nil orelse Unq =:= [])) of
        true -> al_car(maps:get(al_at(Unq, 2), Pmap, nil));
        false ->
            K = al_at(Tnd, 0),
            case (K =:= atom) of
                true -> case al_truthy(xaf_is_gs_node_p(Tnd)) of
                    true ->
                        Mapped = maps:get(al_at(Tnd, 2), Gsmap, nil),
                        al_vec([atom, Mapped, Mapped, -1, -1, -1, true]);
                    false -> Tnd
                end;
                false -> case (K =:= quote) of
                    true -> Tnd;
                    false -> case (K =:= list) of
                        true -> case (xaf_list_head_low(Tnd) =:= "quote") of
                            true -> Tnd;
                            false -> xaf_mk_list_node(xaf_inst_tmpl_items(al_at(Tnd, 1), Pmap, Gsmap, nil), nil)
                        end;
                        false -> Tnd
                    end
                end
            end
    end.

%% Assemble the ordered macro call argument items from a matched parameter map.
xaf_build_t2_args(Params, Pmap, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> {values, true, lists:reverse(Acc)};
        false ->
            P = al_car(Params),
            case (not maps:is_key(P, Pmap)) of
                true -> {values, nil, nil};
                false ->
                    xaf_build_t2_args(
                        al_cdr(Params),
                        Pmap,
                        al_cons(xaf_mk_item(nil, al_car(maps:get(P, Pmap, nil)), ""), Acc)
                    )
            end
    end.

%% Core Tier 2 macro-folding matcher that checks shadowing, opaque imports, hygiene, AST shrinkage, comment preservation, and round-trip structural equality.
xaf_try_one_t2_core(Spec, Nd, Bound, Fctx, SkipTmplInt, FileHasInt, SiteHasCmts, KnownSz) ->
    MRaw = al_at(Spec, 0),
    MLow = al_at(Spec, 1),
    Params = al_at(Spec, 2),
    Tmpl = al_at(Spec, 3),
    case ((not al_null(maps:get(MLow, Bound, nil))) orelse
        al_truthy(xaf_tim_shadowed_p(MLow, Bound)) orelse
        al_truthy(al_at(Fctx, 7)) orelse
        al_truthy(xaf_t1_uses_name_p(al_at(Fctx, 0), MLow)) orelse
        maps:is_key(MLow, al_at(Fctx, 5))) of
        true -> {values, nil, nil, 0};
        false ->
            Em = #{},
            Menv0 = al_vec([Bound, Fctx, nil, Em]),
            Mst0 = al_vec([Em, Em, Em]),
            Mst = xaf_match_tmpl(Tmpl, Nd, Menv0, Mst0, nil),
            case ((Mst =:= nil orelse Mst =:= []) orelse
                al_truthy(xaf_has_user_mac_call_p(Tmpl, Bound)) orelse
                ((not al_truthy(SkipTmplInt)) andalso al_truthy(xaf_has_internal_sym_loop([Tmpl])))) of
                true -> {values, nil, nil, 0};
                false ->
                    Pmap = al_at(Mst, 0),
                    Gsmap = al_at(Mst, 1),
                    {values, Oka, ArgIts} = xaf_build_t2_args(Params, Pmap, nil),
                    case ((Oka =:= nil orelse Oka =:= []) orelse
                        (al_truthy(FileHasInt) andalso al_truthy(xaf_items_have_internal_sym_p(ArgIts)))) of
                        true -> {values, nil, nil, 0};
                        false ->
                            OldCnt = case (KnownSz > 0) of
                                true -> KnownSz;
                                false -> xaf_ast_node_count(Nd)
                            end,
                            NewCnt = al_wrap((2 + xaf_ast_node_count_items(ArgIts, 0))),
                            case (not (NewCnt < OldCnt)) of
                                true -> {values, nil, nil, 0};
                                false ->
                                    CallNd = xaf_mk_list_node(al_cons(xaf_mk_sym_item(MRaw), ArgIts), al_at(Nd, 2)),
                                    case (al_truthy(SiteHasCmts) andalso
                                        al_truthy(xaf_cst_has_cmts_p(Nd)) andalso
                                        (not (xaf_cst_node_cmts(Nd) =:= xaf_cst_node_cmts(CallNd)))) of
                                        true -> {values, nil, nil, 0};
                                        false ->
                                            Inst = xaf_inst_tmpl(Tmpl, Pmap, Gsmap),
                                            case al_truthy(xaf_node_struct_eq(Inst, Nd)) of
                                                true -> {values, true, CallNd, NewCnt};
                                                false -> {values, nil, nil, 0}
                                            end
                                    end
                            end
                    end
            end
    end.

%% Attempt to fold a CST node with one Tier 2 macro spec and verify round-trip equality, shrinkage, and comments.
xaf_try_one_t2(Spec, Nd, Bound, Fctx) ->
    xaf_try_one_t2_core(Spec, Nd, Bound, Fctx, nil, true, true, 0).

%% Try all candidate Tier 2 macros against a node and pick the smallest valid fold.
xaf_try_fold_t2_loop(Specs, Nd, Bound, Fctx, DiscoveryP, BestNd, BestCnt) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true ->
            case (BestNd =:= nil orelse BestNd =:= []) of
                true -> {values, nil, Nd};
                false -> {values, true, BestNd}
            end;
        false ->
            Spec = al_car(Specs),
            case (al_truthy(DiscoveryP) andalso al_truthy(xaf_disc_captures_bound_p(al_at(Spec, 4), Bound))) of
                true -> xaf_try_fold_t2_loop(al_cdr(Specs), Nd, Bound, Fctx, DiscoveryP, BestNd, BestCnt);
                false ->
                    {values, Ok, Cand, Cnt} = xaf_try_one_t2(Spec, Nd, Bound, Fctx),
                    case (al_truthy(Ok) andalso ((BestNd =:= nil orelse BestNd =:= []) orelse (Cnt < BestCnt))) of
                        true -> xaf_try_fold_t2_loop(al_cdr(Specs), Nd, Bound, Fctx, DiscoveryP, Cand, Cnt);
                        false -> xaf_try_fold_t2_loop(al_cdr(Specs), Nd, Bound, Fctx, DiscoveryP, BestNd, BestCnt)
                    end
            end
    end.

%% Entry point attempting Tier 2 macro folding on a list node when a fold context is active.
xaf_try_fold_t2(Nd, Bound, DiscoveryP) ->
    Fctx = maps:get("__xaf_fold_ctx__", Bound, nil),
    case ((Fctx =:= nil orelse Fctx =:= []) orelse
        (not (al_at(Nd, 0) =:= list)) orelse
        al_null(al_at(Fctx, 1))) of
        true -> {values, nil, Nd};
        false -> xaf_try_fold_t2_loop(al_at(Fctx, 1), Nd, Bound, Fctx, DiscoveryP, nil, 0)
    end.

%% Finalize a transformed list node and optionally run Tier 2 macro folding when enabled.
xaf_finish_list_node(Chg, Items, Trail, Orig, Bound, Flags) ->
    Cur = case al_truthy(Chg) of
        true -> xaf_mk_list_node(Items, Trail);
        false -> Orig
    end,
    case (al_truthy(al_at(Flags, 4)) andalso (not al_truthy(al_at(Flags, 5)))) of
        true ->
            {values, Fchg, Fnd} = xaf_try_fold_t2(Cur, Bound, nil),
            case al_truthy(Fchg) of
                true -> {values, true, Fnd};
                false -> {values, Chg, Cur}
            end;
        false -> {values, Chg, Cur}
    end.

%% ->> steps: a symbol-headed step is never macro-expanded by the expander, so only
%% transform its arguments, never the step node itself (no fold of the step head).
xaf_xform_thread_steps(Items, Bound, Flags, Acc, AnyChg) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, AnyChg, lists:reverse(Acc)};
        false ->
            It = al_car(Items),
            Snd = xaf_item_node(It),
            case ((al_at(Snd, 0) =:= list) andalso
                al_pairp(al_at(Snd, 1)) andalso
                al_truthy(xaf_is_sym_node(xaf_item_node(al_car(al_at(Snd, 1)))))) of
                true ->
                    {values, Chg, Args2} = xaf_xform_items(al_cdr(al_at(Snd, 1)), Bound, Flags),
                    It2 = case al_truthy(Chg) of
                        true -> xaf_item_with_node(It, xaf_mk_list_node(al_cons(al_car(al_at(Snd, 1)), Args2), al_at(Snd, 2)));
                        false -> It
                    end,
                    xaf_xform_thread_steps(
                        al_cdr(Items),
                        Bound,
                        Flags,
                        al_cons(It2, Acc),
                        case AnyChg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg end
                    );
                false ->
                    {values, Chg_1, Nd2} = xaf_xform_node(Snd, Bound, Flags),
                    It2_1 = case al_truthy(Chg_1) of
                        true -> xaf_item_with_node(It, Nd2);
                        false -> It
                    end,
                    xaf_xform_thread_steps(
                        al_cdr(Items),
                        Bound,
                        Flags,
                        al_cons(It2_1, Acc),
                        case AnyChg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Chg_1 end
                    )
            end
    end.

%% Transform siblings bottom-up, then reverse the rebuilt list after the first edit.
% local
% -spec xaf_xform_items_changed(list(list()), map(), list(), list(list())) -> any().
xaf_xform_items_changed(Items, Bound, Flags, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, true, lists:reverse(Acc)};
        false ->
            It = al_car(Items),
            Nd = xaf_item_node(It),
            case (al_at(Nd, 0) =:= list) of
                true ->
                    {values, Chg, Nd2} = xaf_xform_node(Nd, Bound, Flags),
                    xaf_xform_items_changed(
                        al_cdr(Items),
                        Bound,
                        Flags,
                        al_cons(case al_truthy(Chg) of
                            true -> xaf_item_with_node(It, Nd2);
                            false -> It
                        end, Acc)
                    );
                false -> xaf_xform_items_changed(al_cdr(Items), Bound, Flags, al_cons(It, Acc))
            end
    end.

%% Copy only the prefix that precedes an actual rewrite.
% local
% -spec xaf_xform_items_prefix(list(list()), integer(), list(list())) -> list(list()).
xaf_xform_items_prefix(Items, N, Acc) ->
    case (N =:= 0) of
        true -> Acc;
        false -> xaf_xform_items_prefix(al_cdr(Items), al_wrap((N - 1)), al_cons(al_car(Items), Acc))
    end.

%% Scan unchanged siblings without allocating; only list nodes are transformable.
% local
% -spec xaf_xform_items_loop(list(list()), map(), list(), list(list()), integer()) -> any().
xaf_xform_items_loop(Items, Bound, Flags, Orig, N) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, nil, Orig};
        false ->
            It = al_car(Items),
            Nd = xaf_item_node(It),
            case (al_at(Nd, 0) =:= list) of
                true ->
                    {values, Chg, Nd2} = xaf_xform_node(Nd, Bound, Flags),
                    case al_truthy(Chg) of
                        true ->
                            xaf_xform_items_changed(
                                al_cdr(Items),
                                Bound,
                                Flags,
                                al_cons(xaf_item_with_node(It, Nd2), xaf_xform_items_prefix(Orig, N, nil))
                            );
                        false -> xaf_xform_items_loop(al_cdr(Items), Bound, Flags, Orig, al_wrap((N + 1)))
                    end;
                false -> xaf_xform_items_loop(al_cdr(Items), Bound, Flags, Orig, al_wrap((N + 1)))
            end
    end.

%% Transform siblings under one lexical scope, sharing the input list when no node changed.
% local
% -spec xaf_xform_items(list(list()), map(), list()) -> any().
xaf_xform_items(Items, Bound, Flags) ->
    xaf_xform_items_loop(Items, Bound, Flags, Items, 0).

%% Recognize function definition heads (`def`, `defun`, `def-`, `defun-local`).
xaf_defun_head_p(Name) ->
    ((Name =:= "def") orelse
        (Name =:= "defun") orelse
        (Name =:= "def-") orelse
        (Name =:= "defun-local")).

%% Transform top-level or direct `(module ...)` declaration items, preserving `(type ...)` aliases untouched.
xaf_xform_decl_items(Items, Bound, Flags, Acc, AnyChg) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, AnyChg, lists:reverse(Acc)};
        false ->
            It = al_car(Items),
            Nd = xaf_item_node(It),
            case (xaf_list_head_low(Nd) =:= "type") of
                true -> xaf_xform_decl_items(al_cdr(Items), Bound, Flags, al_cons(It, Acc), AnyChg);
                false ->
                    {values, Chg, Nd2} = xaf_xform_node(Nd, Bound, Flags),
                    It2 = case al_truthy(Chg) of
                        true -> xaf_item_with_node(It, Nd2);
                        false -> It
                    end,
                    xaf_xform_decl_items(
                        al_cdr(Items),
                        Bound,
                        Flags,
                        al_cons(It2, Acc),
                        case AnyChg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg end
                    )
            end
    end.

%% Transform top-level or module items in source order, updating the fold context at each `import`.
xaf_xform_scope_items(Items, Bound, Flags, Mmods, Mexports, Aconf, Acc, AnyChg) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, AnyChg, lists:reverse(Acc)};
        false ->
            It = al_car(Items),
            Nd = xaf_item_node(It),
            Name = xaf_list_head_low(Nd),
            case (Name =:= "import") of
                true -> Fctx2 = xaf_apply_import_to_fctx(Nd, maps:get("__xaf_fold_ctx__", Bound, nil), Mmods, Mexports, Aconf),
                B2 = al_put(Bound, "__xaf_fold_ctx__", Fctx2),
                xaf_xform_scope_items(al_cdr(Items), B2, Flags, Mmods, Mexports, Aconf, al_cons(It, Acc), AnyChg);
                false -> case (Name =:= "type") of
                    true -> xaf_xform_scope_items(al_cdr(Items), Bound, Flags, Mmods, Mexports, Aconf, al_cons(It, Acc), AnyChg);
                    false -> case (al_truthy(al_at(Flags, 5)) andalso (not al_truthy(xaf_defun_head_p(Name)))) of
                        true -> xaf_xform_scope_items(al_cdr(Items), Bound, Flags, Mmods, Mexports, Aconf, al_cons(It, Acc), AnyChg);
                        false -> {values, Chg, Nd2} = xaf_xform_node(Nd, Bound, Flags),
                        It2 = case al_truthy(Chg) of
                            true -> xaf_item_with_node(It, Nd2);
                            false -> It
                        end,
                        xaf_xform_scope_items(
                            al_cdr(Items),
                            Bound,
                            Flags,
                            Mmods,
                            Mexports,
                            Aconf,
                            al_cons(It2, Acc),
                            case AnyChg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg end
                        )
                    end
                end
            end
    end.

%% Transform RHS expressions of `let`/`let*`/`par-let` bindings under the appropriate parallel or sequential scope.
xaf_xform_let_bnds(Bitems, EvalBound, CurBound, SeqP, Flags, Acc, AnyChg) ->
    case (Bitems =:= nil orelse Bitems =:= []) of
        true -> {values, AnyChg, lists:reverse(Acc), CurBound};
        false ->
            Bi = al_car(Bitems),
            Bnd = xaf_item_node(Bi),
            case ((al_at(Bnd, 0) =:= list) andalso
                al_truthy(begin
                    Bs = al_at(Bnd, 1),
                    ((is_list(Bs) andalso Bs =/= []) andalso
                        al_pairp(al_cdr(Bs)) andalso
                        al_null(al_cdr(al_cdr(Bs))))
                end)) of
                true ->
                    Bs_1 = al_at(Bnd, 1),
                    LhsIt = al_car(Bs_1),
                    RhsIt = al_car(al_cdr(Bs_1)),
                    LhsNd = xaf_item_node(LhsIt),
                    RhsNd = xaf_item_node(RhsIt),
                    Nm = case al_truthy(xaf_is_sym_node(LhsNd)) of
                        true -> al_at(LhsNd, 2);
                        false -> case ((al_at(LhsNd, 0) =:= list) andalso
                            al_pairp(al_at(LhsNd, 1)) andalso
                            al_truthy(xaf_is_sym_node(xaf_item_node(al_car(al_at(LhsNd, 1)))))) of
                            true -> al_at(xaf_item_node(al_car(al_at(LhsNd, 1))), 2);
                            false -> nil
                        end
                    end,
                    Tag = case ((al_at(LhsNd, 0) =:= list) andalso al_truthy(xaf_lhs_is_uniq_p(LhsNd, CurBound))) of
                        true -> uniq;
                        false -> true
                    end,
                    Eb = case al_truthy(SeqP) of
                        true -> CurBound;
                        false -> EvalBound
                    end,
                    Nb = case (Nm =:= nil orelse Nm =:= []) of
                        true -> CurBound;
                        false -> al_put(CurBound, Nm, Tag)
                    end,
                    case (al_at(RhsNd, 0) =:= list) of
                        true ->
                            {values, Chg, Rhs2} = xaf_xform_node(RhsNd, Eb, Flags),
                            Bi2 = case al_truthy(Chg) of
                                true -> xaf_item_with_node(Bi, xaf_mk_list_node([LhsIt, xaf_item_with_node(RhsIt, Rhs2)], al_at(Bnd, 2)));
                                false -> Bi
                            end,
                            xaf_xform_let_bnds(
                                al_cdr(Bitems),
                                EvalBound,
                                Nb,
                                SeqP,
                                Flags,
                                al_cons(Bi2, Acc),
                                case AnyChg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg end
                            );
                        false -> xaf_xform_let_bnds(al_cdr(Bitems), EvalBound, Nb, SeqP, Flags, al_cons(Bi, Acc), AnyChg)
                    end;
                false -> xaf_xform_let_bnds(al_cdr(Bitems), EvalBound, CurBound, SeqP, Flags, al_cons(Bi, Acc), AnyChg)
            end
    end.

%% Transform clause expressions, skipping the literal key in `case` but visiting the test in `cond`.
% local
% -spec xaf_xform_clauses(boolean(), list(list()), map(), list(), list(list()), boolean()) -> any().
xaf_xform_clauses(KeepKey, Cls, Bound, Flags, Acc, AnyChg) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> {values, AnyChg, lists:reverse(Acc)};
        false ->
            Ci = al_car(Cls),
            Cnd = xaf_item_node(Ci),
            case ((al_at(Cnd, 0) =:= list) andalso ((not al_truthy(KeepKey)) orelse al_pairp(al_at(Cnd, 1)))) of
                true ->
                    Items = al_at(Cnd, 1),
                    {values, Chg, Body} = xaf_xform_items(
                        case al_truthy(KeepKey) of
                            true -> al_cdr(Items);
                            false -> Items
                        end,
                        Bound,
                        Flags
                    ),
                    Ci2 = case al_truthy(Chg) of
                        true ->
                            xaf_item_with_node(
                                Ci,
                                xaf_mk_list_node(
                                    case al_truthy(KeepKey) of
                                        true -> al_cons(al_car(Items), Body);
                                        false -> Body
                                    end,
                                    al_at(Cnd, 2)
                                )
                            );
                        false -> Ci
                    end,
                    xaf_xform_clauses(
                        KeepKey,
                        al_cdr(Cls),
                        Bound,
                        Flags,
                        al_cons(Ci2, Acc),
                        case AnyChg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg end
                    );
                false -> xaf_xform_clauses(KeepKey, al_cdr(Cls), Bound, Flags, al_cons(Ci, Acc), AnyChg)
            end
    end.

%% Mark rewrite targets found in a pattern as shadowed in its clause.
% local
% -spec xaf_bind_pat_specials_loop(any(), map(), xaf_strlist()) -> map().
xaf_bind_pat_specials_loop(PatNd, Bound, Names) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Bound;
        false ->
            Name = al_car(Names),
            xaf_bind_pat_specials_loop(
                PatNd,
                case al_truthy(xaf_mentions_sym(PatNd, Name)) of
                    true -> al_put(Bound, Name, true);
                    false -> Bound
                end,
                al_cdr(Names)
            )
    end.

%% Keep formatter-introduced special forms from capturing pattern variables.
xaf_bind_pat_specials(PatNd, Bound) ->
    xaf_bind_pat_specials_loop(PatNd, Bound, ["t", "cond", "and", "or", "->>", "let*"]).

%% Transform `match`/`recv-match` clause guards and bodies with pattern variables added to the bound map.
xaf_xform_match_cls(Cls, Bound, Flags, Acc, AnyChg) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> {values, AnyChg, lists:reverse(Acc)};
        false ->
            Ci = al_car(Cls),
            Cnd = xaf_item_node(Ci),
            case ((al_at(Cnd, 0) =:= list) andalso
                al_pairp(al_at(Cnd, 1)) andalso
                al_pairp(al_cdr(al_at(Cnd, 1)))) of
                true ->
                    PatNd = xaf_item_node(al_car(al_at(Cnd, 1))),
                    B1 = xaf_bind_pat_specials(PatNd, Bound),
                    B2 = case al_truthy(al_at(Flags, 4)) of
                        true -> xaf_bind_pat_vars(PatNd, B1);
                        false -> B1
                    end,
                    Rest = al_cdr(al_at(Cnd, 1)),
                    case ((xaf_sym_low(xaf_item_node(al_car(Rest))) =:= ":when") andalso
                        al_pairp(al_cdr(Rest)) andalso
                        al_pairp(al_cdr(al_cdr(Rest)))) of
                        true ->
                            {values, Chg1, G2} = xaf_xform_node(xaf_item_node(al_car(al_cdr(Rest))), B2, Flags),
                            {values, Chg2, Bd2} = xaf_xform_items(al_cdr(al_cdr(Rest)), B2, Flags),
                            Chg = case Chg1 of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg2 end,
                            Ci2 = case al_truthy(Chg) of
                                true ->
                                    xaf_item_with_node(
                                        Ci,
                                        xaf_mk_list_node(
                                            [al_car(al_at(Cnd, 1)) | [al_car(Rest) | al_cons(xaf_item_with_node(al_car(al_cdr(Rest)), G2), Bd2)]],
                                            al_at(Cnd, 2)
                                        )
                                    );
                                false -> Ci
                            end,
                            xaf_xform_match_cls(
                                al_cdr(Cls),
                                Bound,
                                Flags,
                                al_cons(Ci2, Acc),
                                case AnyChg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Chg end
                            );
                        false ->
                            {values, Chg_1, Bd2_1} = xaf_xform_items(Rest, B2, Flags),
                            Ci2_1 = case al_truthy(Chg_1) of
                                true -> xaf_item_with_node(Ci, xaf_mk_list_node(al_cons(al_car(al_at(Cnd, 1)), Bd2_1), al_at(Cnd, 2)));
                                false -> Ci
                            end,
                            xaf_xform_match_cls(
                                al_cdr(Cls),
                                Bound,
                                Flags,
                                al_cons(Ci2_1, Acc),
                                case AnyChg of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> Chg_1 end
                            )
                    end;
                false -> xaf_xform_match_cls(al_cdr(Cls), Bound, Flags, al_cons(Ci, Acc), AnyChg)
            end
    end.

%% Orchestrate Tier 1 let-folding, iterative `let`/`let*` flattening, `->>` threading, and Tier 2 folding on let forms.
xaf_xform_let_form(Nd, Hn, Bound, Flags) ->
    Items = al_at(Nd, 1),
    BndsIt = al_car(al_cdr(Items)),
    BndsNd = xaf_item_node(BndsIt),
    Body = al_cdr(al_cdr(Items)),
    IsStar = (Hn =:= "let*"),
    case (not (al_at(BndsNd, 0) =:= list)) of
        true -> {values, nil, Nd};
        false ->
            {values, Lt1Chg, Lt1Nd} = case (al_truthy(al_at(Flags, 4)) andalso (not al_truthy(al_at(Flags, 5))) andalso (Hn =:= "let")) of
                true -> xaf_try_fold_let_t1(Nd, Bound, Flags);
                false -> {values, nil, Nd}
            end,
            case al_truthy(Lt1Chg) of
                true -> {values, true, Lt1Nd};
                false ->
                    {values, FlatChg, Fnd} = case (al_truthy(al_at(Flags, 0)) andalso
                        (not maps:is_key("let*", Bound)) andalso
                        ((Hn =:= "let") orelse (Hn =:= "let*"))) of
                        true -> xaf_flatten_let_loop(Nd, nil, nil, nil, Bound);
                        false -> {values, nil, Nd}
                    end,
                    Fitems = al_at(Fnd, 1),
                    Fhn = xaf_sym_low(xaf_item_node(al_car(Fitems))),
                    FbndsIt = al_car(al_cdr(Fitems)),
                    FbndsNd = xaf_item_node(FbndsIt),
                    Fbody = al_cdr(al_cdr(Fitems)),
                    Fstar = (Fhn =:= "let*"),
                    {values, Bchg, B2, Nb} = xaf_xform_let_bnds(al_at(FbndsNd, 1), Bound, Bound, Fstar, Flags, nil, nil),
                    {values, Bdchg, Bd2} = xaf_xform_items(Fbody, Nb, Flags),
                    Any1 = case FlatChg of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case Bchg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Bdchg end
                    end,
                    Cur = case al_truthy(Any1) of
                        true ->
                            xaf_mk_list_node(
                                [al_car(Fitems) | al_cons(xaf_item_with_node(
                                    FbndsIt,
                                    case al_truthy(Bchg) of
                                        true -> xaf_mk_list_node(B2, al_at(FbndsNd, 2));
                                        false -> FbndsNd
                                    end
                                ), Bd2)],
                                al_at(Fnd, 2)
                            );
                        false -> Nd
                    end,
                    {values, Flat2, Fnd2} = case (al_truthy(Bdchg) andalso
                        al_truthy(al_at(Flags, 0)) andalso
                        (not maps:is_key("let*", Bound)) andalso
                        ((Fhn =:= "let") orelse (Fhn =:= "let*"))) of
                        true -> xaf_flatten_let_loop(Cur, nil, nil, nil, Bound);
                        false -> {values, nil, Cur}
                    end,
                    Any2 = case Any1 of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> Flat2 end,
                    C2items = al_at(Fnd2, 1),
                    C2hn = xaf_sym_low(xaf_item_node(al_car(C2items))),
                    C2bnds = xaf_item_node(al_car(al_cdr(C2items))),
                    C2body = al_cdr(al_cdr(C2items)),
                    {values, ResChg, ResNd} = case (al_truthy(al_at(Flags, 1)) andalso
                        (C2hn =:= "let*") andalso
                        (is_list(C2body) andalso C2body =/= []) andalso
                        al_null(al_cdr(C2body)) andalso
                        (al_at(C2bnds, 0) =:= list)) of
                        true ->
                            {values, Tchg, Tnd} = xaf_try_thread_letstar(
                                al_car(C2items),
                                al_car(al_cdr(C2items)),
                                al_car(C2body),
                                al_at(Fnd2, 2),
                                Bound
                            ),
                            case al_truthy(Tchg) of
                                true -> {values, true, Tnd};
                                false -> {values, Any2, Fnd2}
                            end;
                        false -> {values, Any2, Fnd2}
                    end,
                    case (al_truthy(al_at(Flags, 4)) andalso (not al_truthy(al_at(Flags, 5)))) of
                        true ->
                            {values, M2chg, M2nd} = xaf_try_fold_t2(ResNd, Bound, nil),
                            case al_truthy(M2chg) of
                                true -> {values, true, M2nd};
                                false -> {values, ResChg, ResNd}
                            end;
                        false -> {values, ResChg, ResNd}
                    end
            end
    end.

%% Orchestrate then-guard `and` folding, else-if `cond` flattening, and Tier 1/Tier 2 folding on `if` forms.
xaf_xform_if_form(Nd, Bound, Flags) ->
    Items = al_at(Nd, 1),
    {values, Achg, A2} = xaf_xform_items(al_cdr(Items), Bound, Flags),
    Cur = case al_truthy(Achg) of
        true -> xaf_mk_list_node(al_cons(al_car(Items), A2), al_at(Nd, 2));
        false -> Nd
    end,
    {values, Gchg, Gnd} = case al_truthy(al_at(Flags, 3)) of
        true -> xaf_try_then_guard(Cur, Bound);
        false -> {values, nil, Cur}
    end,
    Cur2 = case al_truthy(Gchg) of
        true -> Gnd;
        false -> Cur
    end,
    {values, Cchg, Cnd} = case al_truthy(al_at(Flags, 2)) of
        true -> xaf_try_elseif_to_cond(Cur2, Bound);
        false -> {values, nil, Cur2}
    end,
    Cur3 = case al_truthy(Cchg) of
        true -> Cnd;
        false -> Cur2
    end,
    Any1 = case Achg of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case Gchg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Cchg end
    end,
    case ((not al_truthy(al_at(Flags, 4))) orelse al_truthy(al_at(Flags, 5))) of
        true -> {values, Any1, Cur3};
        false ->
            {values, T1chg, T1nd} = case (xaf_list_head_low(Cur3) =:= "if") of
                true -> xaf_try_fold_if_t1(Cur3, Bound);
                false -> {values, nil, Cur3}
            end,
            case al_truthy(T1chg) of
                true -> {values, true, T1nd};
                false ->
                    {values, T2chg, T2nd} = xaf_try_fold_t2(Cur3, Bound, nil),
                    case al_truthy(T2chg) of
                        true -> {values, true, T2nd};
                        false -> {values, Any1, Cur3}
                    end
            end
    end.

%% Partition optional `-> RetType` and `!cap` annotations from a function definition's body items.
xaf_skip_defun_header(Rest) ->
    H1 = case ((is_list(Rest) andalso Rest =/= []) andalso
        (xaf_sym_low(xaf_item_node(al_car(Rest))) =:= "->") andalso
        al_pairp(al_cdr(Rest)) andalso
        al_pairp(al_cdr(al_cdr(Rest)))) of
        true -> [al_car(Rest), al_car(al_cdr(Rest))];
        false -> nil
    end,
    R1 = case (H1 =:= nil orelse H1 =:= []) of
        true -> Rest;
        false -> al_cdr(al_cdr(Rest))
    end,
    C0 = case ((is_list(R1) andalso R1 =/= []) andalso al_pairp(al_cdr(R1))) of
        true -> xaf_item_node(al_car(R1));
        false -> nil
    end,
    IsCap = case (not (C0 =:= nil orelse C0 =:= [])) of
        true ->
            case case al_truthy(xaf_is_sym_node(C0)) of
                true ->
                    ((al_len(al_at(C0, 2)) > 0) andalso (al_at(al_at(C0, 2), 0) =:= 33));
                false -> nil
            end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (al_at(C0, 0) =:= list) of
                        true ->
                            case al_pairp(al_at(C0, 1)) of
                                true ->
                                    begin
                                        S = xaf_sym_low(xaf_item_node(al_car(al_at(C0, 1)))),
                                        ((not (S =:= nil orelse S =:= [])) andalso (al_len(S) > 0) andalso (al_at(S, 0) =:= 33))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end;
        false -> nil
    end,
    case al_truthy(IsCap) of
        true -> {values, xaf_append(H1, [al_car(R1)]), al_cdr(R1)};
        false -> {values, H1, R1}
    end.

%% Partition an optional `-> RetType` return-type annotation from a `lambda` body list.
xaf_skip_lambda_header(Rest) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso
        (xaf_sym_low(xaf_item_node(al_car(Rest))) =:= "->") andalso
        al_pairp(al_cdr(Rest)) andalso
        al_pairp(al_cdr(al_cdr(Rest)))) of
        true -> {values, [al_car(Rest), al_car(al_cdr(Rest))], al_cdr(al_cdr(Rest))};
        false -> {values, nil, Rest}
    end.

%% Separate leading `requires`/`ensures`/`decreases`/`invariant` contracts so formatting does not rewrite them.
xaf_skip_defun_contracts(Rest, Acc) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso al_pairp(al_cdr(Rest))) of
        true ->
            Hn = xaf_list_head_low(xaf_item_node(al_car(Rest))),
            case ((Hn =:= "requires") orelse
                (Hn =:= "ensures") orelse
                (Hn =:= "decreases") orelse
                (Hn =:= "invariant")) of
                true -> xaf_skip_defun_contracts(al_cdr(Rest), al_cons(al_car(Rest), Acc));
                false -> {values, lists:reverse(Acc), Rest}
            end;
        false -> {values, lists:reverse(Acc), Rest}
    end.

%% Transform only the member definitions (`def`, `def-`, `defun`, `defun-local` with a body, fixed-arity or
%% rest-symbol) of a `trait` or `impl` body; headers and bodyless declarations keep their source form.
% local
xaf_xform_trait_members(Items, Bound, Flags, Acc, AnyChg) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, AnyChg, lists:reverse(Acc)};
        false ->
            It = al_car(Items),
            Nd = xaf_item_node(It),
            Xs = case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
                true -> al_at(Nd, 1);
                false -> nil
            end,
            Defp = case (not (Xs =:= nil orelse Xs =:= [])) of
                true ->
                    case al_truthy(xaf_defun_head_p(xaf_sym_low(xaf_item_node(al_car(Xs))))) of
                        true ->
                            case (xaf_list_len(Xs) >= 4) of
                                true ->
                                    xaf_param_spec_node_p(xaf_item_node(al_nth(2, Xs)));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            case (Defp =:= nil orelse Defp =:= []) of
                true -> xaf_xform_trait_members(al_cdr(Items), Bound, Flags, al_cons(It, Acc), AnyChg);
                false ->
                    {values, Chg, Nd2} = xaf_xform_node(Nd, Bound, Flags),
                    It2 = case al_truthy(Chg) of
                        true -> xaf_item_with_node(It, Nd2);
                        false -> It
                    end,
                    xaf_xform_trait_members(
                        al_cdr(Items),
                        Bound,
                        Flags,
                        al_cons(It2, Acc),
                        case AnyChg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg end
                    )
            end
    end.

%% Declaration-level handler for `(trait (C a) [:super ...] ...)` and `(impl [<constraints>] (C T) ...)`:
%% never rewrite or fold the form itself, its header, or a bodyless method declaration; only descend into member bodies.
% local
xaf_xform_trait_impl_form(Nd, Hn, Items, Bound, Flags) ->
    {values, Hdr, Members} = xaf_split_trait_impl_hdr(Hn, al_cdr(Items)),
    H0 = xaf_item_node(al_car(Hdr)),
    B0 = case ((Hn =:= "trait") andalso
        (al_at(H0, 0) =:= list) andalso
        al_pairp(al_at(H0, 1)) andalso
        al_pairp(al_cdr(al_at(H0, 1)))) of
        true -> al_put(Bound, "__xaf_fn_tparams__", xaf_bind_tparams_map(al_cdr(al_at(H0, 1)), al_map_get_or(Bound, "__xaf_fn_tparams__", #{})));
        false -> case ((Hn =:= "impl") andalso
            al_pairp(al_cdr(Hdr)) andalso
            (al_at(H0, 0) =:= list) andalso
            al_pairp(al_at(H0, 1))) of
            true -> al_put(Bound, "__xaf_fn_tparams__", xaf_bind_tparams_map(al_at(H0, 1), al_map_get_or(Bound, "__xaf_fn_tparams__", #{})));
            false -> Bound
        end
    end,
    {values, Chg, Ms} = xaf_xform_trait_members(Members, B0, Flags, nil, nil),
    xaf_ret_list_if(Chg, al_cons(al_car(Items), xaf_append(Hdr, Ms)), al_at(Nd, 2), Nd).

%% Top-level CST node transformer; folds discovered templates in preorder before descending.
xaf_xform_node(Nd, Bound, Flags) ->
    case (al_truthy(al_at(Flags, 5)) andalso (al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
        true ->
            Head = xaf_item_node(al_car(al_at(Nd, 1))),
            Name = xaf_sym_low(Head),
            case ((Name =:= nil orelse Name =:= []) orelse
                al_truthy(xaf_disc_skip_form_p(Name, Bound)) orelse
                al_truthy(xaf_t2_bad_tmpl_head_p(Head))) of
                true -> xaf_xform_node_inner(Nd, Bound, Flags);
                false ->
                    {values, Folded, Result} = xaf_try_fold_t2(Nd, Bound, true),
                    case al_truthy(Folded) of
                        true -> {values, true, Result};
                        false -> xaf_xform_node_inner(Nd, Bound, Flags)
                    end
            end;
        false -> xaf_xform_node_inner(Nd, Bound, Flags)
    end.

%% Check whether a head symbol belongs to the skip-untouched special/declaration forms (fast first-byte dispatch).
% local
% -spec xaf_skip_head_p(string(), integer()) -> boolean().
xaf_skip_head_p(Hn, C0) ->
    case C0 of
        113 -> ((Hn =:= "quote") orelse (Hn =:= "quasiquote"));
        117 -> ((Hn =:= "unquote") orelse (Hn =:= "unquote-splicing"));
        100 -> ((Hn =:= "defmacro") orelse (Hn =:= "defstruct") orelse (Hn =:= "data"));
        95 -> (Hn =:= "__xa_vec_lit");
        115 -> (Hn =:= "struct");
        101 -> ((Hn =:= "export") orelse (Hn =:= "extern-c") orelse (Hn =:= "export-c"));
        105 -> (Hn =:= "import");
        108 -> (Hn =:= "law");
        98 -> (Hn =:= "bidi-law");
        118 -> (Hn =:= "verify-theorem");
        _ -> nil
    end.

%% Transform a normal function-call list node, skipping head inspection and `xaf-finish-list-node` in standard mode.
% local
xaf_xform_call_default(Nd, Items, Bound, Flags) ->
    case ((not al_truthy(al_at(Flags, 4))) andalso
        (not (al_at(xaf_item_node(al_car(Items)), 0) =:= list))) of
        true ->
            {values, Chg, Xs2} = xaf_xform_items(al_cdr(Items), Bound, Flags),
            case al_truthy(Chg) of
                true -> {values, true, xaf_mk_list_node(al_cons(al_car(Items), Xs2), al_at(Nd, 2))};
                false -> {values, nil, Nd}
            end;
        false ->
            {values, Chg_1, Xs2_1} = xaf_xform_items(Items, Bound, Flags),
            xaf_finish_list_node(Chg_1, Xs2_1, al_at(Nd, 2), Nd, Bound, Flags)
    end.

%% Recognize a `def` or `lambda` parameter-list node: a parenthesized list, `nil`, or a bare rest symbol.
% local
xaf_param_spec_node_p(Nd) ->
    case (al_at(Nd, 0) =:= list) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xaf_is_sym_node(Nd)
    end.

%% Extend `bmap` with all parameter names from a list, empty `nil`, or bare rest-symbol parameter spec.
% local
xaf_bind_param_spec(Nd, Bmap) ->
    case (al_at(Nd, 0) =:= list) of
        true -> xaf_bind_params_map(al_at(Nd, 1), Bmap);
        false -> case al_truthy(xaf_is_sym_node(Nd)) of
            true -> S = al_at(Nd, 2),
            case (S =:= "nil") of
                true -> Bmap;
                false -> al_put(Bmap, S, true)
            end;
            false -> Bmap
        end
    end.

%% Dispatch lexical-scope-aware AST transformations across all Alien special forms and function calls.
xaf_xform_node_inner(Nd, Bound, Flags) ->
    K = al_at(Nd, 0),
    case (not (K =:= list)) of
        true -> {values, nil, Nd};
        false -> Items = al_at(Nd, 1),
        case (Items =:= nil orelse Items =:= []) of
            true -> {values, nil, Nd};
            false ->
                Hn = xaf_sym_low(xaf_item_node(al_car(Items))),
                case ((Hn =:= nil orelse Hn =:= []) orelse (al_len(Hn) =:= 0)) of
                    true -> xaf_xform_call_default(Nd, Items, Bound, Flags);
                    false ->
                        C0 = al_at(Hn, 0),
                        case (al_truthy(xaf_skip_head_p(Hn, C0)) orelse
                            al_truthy(xaf_is_user_mac_p(Hn, Bound)) orelse
                            (al_truthy(al_at(Flags, 4)) andalso
                                ((Hn =:= "requires") orelse
                                    (Hn =:= "ensures") orelse
                                    (Hn =:= "decreases") orelse
                                    (Hn =:= "invariant") orelse
                                    al_truthy(xaf_is_t1_active_head_p(Hn, Bound))))) of
                            true -> {values, nil, Nd};
                            false ->
                                case C0 of
                                    100 -> case (al_truthy(xaf_defun_head_p(Hn)) andalso
                                        (xaf_list_len(Items) >= 4) andalso
                                        al_truthy(xaf_param_spec_node_p(xaf_item_node(al_nth(2, Items))))) of
                                        true ->
                                            HdrNd = xaf_item_node(al_car(al_cdr(Items))),
                                            PNd = xaf_item_node(al_nth(2, Items)),
                                            B1 = case ((al_at(HdrNd, 0) =:= list) andalso
                                                al_pairp(al_at(HdrNd, 1)) andalso
                                                al_pairp(al_cdr(al_at(HdrNd, 1)))) of
                                                true -> al_put(Bound, "__xaf_fn_tparams__", xaf_bind_tparams_map(al_cdr(al_at(HdrNd, 1)), al_map_get_or(Bound, "__xaf_fn_tparams__", #{})));
                                                false -> Bound
                                            end,
                                            B2 = xaf_bind_param_spec(PNd, B1),
                                            {values, Hdr, Rest1} = xaf_skip_defun_header(al_cdr(al_cdr(al_cdr(Items)))),
                                            {values, Ctrs, Body} = xaf_skip_defun_contracts(Rest1, nil),
                                            {values, Chg, Body2} = xaf_xform_items(Body, B2, Flags),
                                            xaf_ret_list_if(
                                                Chg,
                                                [al_car(Items) | [al_car(al_cdr(Items)) | al_cons(al_nth(2, Items), xaf_append(Hdr, xaf_append(Ctrs, Body2)))]],
                                                al_at(Nd, 2),
                                                Nd
                                            );
                                        false -> xaf_xform_call_default(Nd, Items, Bound, Flags)
                                    end;
                                    109 -> case ((Hn =:= "module") andalso (xaf_list_len(Items) >= 3)) of
                                        true -> Modn = xaf_sym_low(xaf_item_node(al_car(al_cdr(Items)))),
                                        Mmacs = xaf_collect_mod_macs(al_cdr(al_cdr(Items)), nil),
                                        Mtypes = maps:get("__xaf_mtypes__", Bound, nil),
                                        Mb00 = xaf_add_mac_names(nil, Mmacs, Bound),
                                        Mb0 = case ((not (Modn =:= nil orelse Modn =:= [])) andalso
                                            (not (Mtypes =:= nil orelse Mtypes =:= [])) andalso
                                            maps:is_key(Modn, Mtypes)) of
                                            true -> al_put(Mb00, "__xaf_types__", maps:get(Modn, Mtypes, nil));
                                            false -> Mb00
                                        end,
                                        case al_truthy(al_at(Flags, 4)) of
                                            true ->
                                                Mmods = maps:get("__xaf_mmods__", Bound, nil),
                                                Mexports = maps:get("__xaf_mexports__", Bound, nil),
                                                Ftd = maps:get("__xaf_file_topdefs__", Bound, nil),
                                                Mfctx = xaf_build_fold_ctx_init(al_cdr(al_cdr(Items)), true, Ftd),
                                                Maconf = xaf_collect_alias_conflicts(al_cdr(al_cdr(Items)), Mmods, #{}),
                                                Mb = al_put(Mb0, "__xaf_fold_ctx__", Mfctx),
                                                {values, Chg_1, B2_1} = xaf_xform_scope_items(al_cdr(al_cdr(Items)), Mb, Flags, Mmods, Mexports, Maconf, nil, nil),
                                                xaf_ret_list_if(Chg_1, [al_car(Items) | al_cons(al_car(al_cdr(Items)), B2_1)], al_at(Nd, 2), Nd);
                                            false ->
                                                {values, Chg_2, B2_2} = xaf_xform_decl_items(al_cdr(al_cdr(Items)), Mb0, Flags, nil, nil),
                                                xaf_ret_list_if(Chg_2, [al_car(Items) | al_cons(al_car(al_cdr(Items)), B2_2)], al_at(Nd, 2), Nd)
                                        end;
                                        false -> case ((Hn =:= "mv-let") andalso
                                            (xaf_list_len(Items) >= 4) andalso
                                            (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                            true -> Vitems = al_at(xaf_item_node(al_car(al_cdr(Items))), 1),
                                            B2_3 = xaf_bind_params_map(Vitems, Bound),
                                            {values, Chg1, P2} = xaf_xform_node(xaf_item_node(al_nth(2, Items)), Bound, Flags),
                                            {values, Chg2, Bd2} = xaf_xform_items(al_cdr(al_cdr(al_cdr(Items))), B2_3, Flags),
                                            xaf_finish_list_node(
                                                case Chg1 of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg2 end,
                                                [al_car(Items) | [al_car(al_cdr(Items)) | al_cons(xaf_item_with_node(al_nth(2, Items), P2), Bd2)]],
                                                al_at(Nd, 2),
                                                Nd,
                                                Bound,
                                                Flags
                                            );
                                            false -> case ((Hn =:= "match") andalso (xaf_list_len(Items) >= 2)) of
                                                true -> {values, Chg1_1, S2} = xaf_xform_node(xaf_item_node(al_car(al_cdr(Items))), Bound, Flags),
                                                {values, Chg2_1, C2} = xaf_xform_match_cls(al_cdr(al_cdr(Items)), Bound, Flags, nil, nil),
                                                xaf_finish_list_node(
                                                    case Chg1_1 of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Chg2_1 end,
                                                    [al_car(Items) | al_cons(xaf_item_with_node(al_car(al_cdr(Items)), S2), C2)],
                                                    al_at(Nd, 2),
                                                    Nd,
                                                    Bound,
                                                    Flags
                                                );
                                                false -> xaf_xform_call_default(Nd, Items, Bound, Flags)
                                            end
                                        end
                                    end;
                                    108 -> case (((Hn =:= "let") orelse (Hn =:= "let*")) andalso (xaf_list_len(Items) >= 3)) of
                                        true -> xaf_xform_let_form(Nd, Hn, Bound, Flags);
                                        false -> case ((Hn =:= "lambda") andalso
                                            (xaf_list_len(Items) >= 3) andalso
                                            al_truthy(xaf_param_spec_node_p(xaf_item_node(al_car(al_cdr(Items)))))) of
                                            true -> B2_4 = xaf_bind_param_spec(xaf_item_node(al_car(al_cdr(Items))), Bound),
                                            {values, Lhdr, Lbody} = xaf_skip_lambda_header(al_cdr(al_cdr(Items))),
                                            {values, Chg_3, Bd2_1} = xaf_xform_items(Lbody, B2_4, Flags),
                                            xaf_finish_list_node(
                                                Chg_3,
                                                [al_car(Items) | al_cons(al_car(al_cdr(Items)), xaf_append(Lhdr, Bd2_1))],
                                                al_at(Nd, 2),
                                                Nd,
                                                Bound,
                                                Flags
                                            );
                                            false -> xaf_xform_call_default(Nd, Items, Bound, Flags)
                                        end
                                    end;
                                    112 -> case ((Hn =:= "par-let") andalso (xaf_list_len(Items) >= 3)) of
                                        true -> xaf_xform_let_form(Nd, Hn, Bound, Flags);
                                        false -> xaf_xform_call_default(Nd, Items, Bound, Flags)
                                    end;
                                    98 -> case ((Hn =:= "bind") andalso
                                        (xaf_list_len(Items) >= 4) andalso
                                        (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                        true ->
                                            Vitems_1 = al_at(xaf_item_node(al_car(al_cdr(Items))), 1),
                                            B2_5 = xaf_bind_params_map(Vitems_1, Bound),
                                            {values, Chg1_2, P2_1} = xaf_xform_node(xaf_item_node(al_nth(2, Items)), Bound, Flags),
                                            {values, Chg2_2, Bd2_2} = xaf_xform_items(al_cdr(al_cdr(al_cdr(Items))), B2_5, Flags),
                                            xaf_finish_list_node(
                                                case Chg1_2 of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> Chg2_2 end,
                                                [al_car(Items) | [al_car(al_cdr(Items)) | al_cons(xaf_item_with_node(al_nth(2, Items), P2_1), Bd2_2)]],
                                                al_at(Nd, 2),
                                                Nd,
                                                Bound,
                                                Flags
                                            );
                                        false -> xaf_xform_call_default(Nd, Items, Bound, Flags)
                                    end;
                                    105 -> case (Hn =:= "if") of
                                        true -> xaf_xform_if_form(Nd, Bound, Flags);
                                        false -> case ((Hn =:= "impl") andalso al_null(maps:get(Hn, Bound, nil)) andalso (xaf_list_len(Items) >= 2)) of
                                            true -> xaf_xform_trait_impl_form(Nd, Hn, Items, Bound, Flags);
                                            false -> xaf_xform_call_default(Nd, Items, Bound, Flags)
                                        end
                                    end;
                                    116 -> case ((Hn =:= "trait") andalso al_null(maps:get(Hn, Bound, nil)) andalso (xaf_list_len(Items) >= 2)) of
                                        true -> xaf_xform_trait_impl_form(Nd, Hn, Items, Bound, Flags);
                                        false -> xaf_xform_call_default(Nd, Items, Bound, Flags)
                                    end;
                                    99 -> case (Hn =:= "cond") of
                                        true -> {values, Chg_4, Cls2} = xaf_xform_clauses(nil, al_cdr(Items), Bound, Flags, nil, nil),
                                        xaf_finish_list_node(Chg_4, al_cons(al_car(Items), Cls2), al_at(Nd, 2), Nd, Bound, Flags);
                                        false -> case ((Hn =:= "case") andalso (xaf_list_len(Items) >= 2)) of
                                            true -> {values, Chg1_3, K2} = xaf_xform_node(xaf_item_node(al_car(al_cdr(Items))), Bound, Flags),
                                            {values, Chg2_3, C2_1} = xaf_xform_clauses(true, al_cdr(al_cdr(Items)), Bound, Flags, nil, nil),
                                            xaf_finish_list_node(
                                                case Chg1_3 of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> Chg2_3 end,
                                                [al_car(Items) | al_cons(xaf_item_with_node(al_car(al_cdr(Items)), K2), C2_1)],
                                                al_at(Nd, 2),
                                                Nd,
                                                Bound,
                                                Flags
                                            );
                                            false -> xaf_xform_call_default(Nd, Items, Bound, Flags)
                                        end
                                    end;
                                    114 -> case (Hn =:= "recv-match") of
                                        true ->
                                            {values, Chg_5, C2_2} = xaf_xform_match_cls(al_cdr(Items), Bound, Flags, nil, nil),
                                            xaf_finish_list_node(Chg_5, al_cons(al_car(Items), C2_2), al_at(Nd, 2), Nd, Bound, Flags);
                                        false -> xaf_xform_call_default(Nd, Items, Bound, Flags)
                                    end;
                                    45 -> case ((Hn =:= "->>") andalso al_pairp(al_cdr(Items))) of
                                        true ->
                                            {values, Chg1_4, Init2} = xaf_xform_node(xaf_item_node(al_car(al_cdr(Items))), Bound, Flags),
                                            {values, Chg2_4, Steps2} = xaf_xform_thread_steps(al_cdr(al_cdr(Items)), Bound, Flags, nil, nil),
                                            xaf_finish_list_node(
                                                case Chg1_4 of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> Chg2_4 end,
                                                [al_car(Items) | al_cons(case al_truthy(Chg1_4) of
                                                    true -> xaf_item_with_node(al_car(al_cdr(Items)), Init2);
                                                    false -> al_car(al_cdr(Items))
                                                end, Steps2)],
                                                al_at(Nd, 2),
                                                Nd,
                                                Bound,
                                                Flags
                                            );
                                        false -> xaf_xform_call_default(Nd, Items, Bound, Flags)
                                    end;
                                    AlCase_1 when AlCase_1 =:= 97; AlCase_1 =:= 111 -> case (al_truthy(al_at(Flags, 3)) andalso
                                        ((Hn =:= "and") orelse (Hn =:= "or")) andalso
                                        (not maps:is_key(Hn, Bound)) andalso
                                        al_pairp(al_cdr(Items))) of
                                        true ->
                                            {values, Achg, A2} = xaf_xform_items(al_cdr(Items), Bound, Flags),
                                            {values, Fchg, FlatA, Ftrail} = xaf_flatten_andor_items(A2, Hn, nil, nil, al_at(Nd, 2), nil),
                                            xaf_finish_list_node(
                                                case Achg of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> Fchg end,
                                                al_cons(al_car(Items), FlatA),
                                                Ftrail,
                                                Nd,
                                                Bound,
                                                Flags
                                            );
                                        false -> xaf_xform_call_default(Nd, Items, Bound, Flags)
                                    end;
                                    _ -> xaf_xform_call_default(Nd, Items, Bound, Flags)
                                end
                        end
                end
        end
    end.

%% Splice nested same-operator `(and ...)` or `(or ...)` children while preserving comments and skipping 0-arg forms.
xaf_flatten_andor_items(Items, Op, Acc, AccTrail, OrigTrail, Chg) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, Chg, lists:reverse(Acc), xaf_append(AccTrail, OrigTrail)};
        false ->
            It = al_car(Items),
            Nd = xaf_item_node(It),
            case ((xaf_list_head_low(Nd) =:= Op) andalso al_pairp(al_cdr(al_at(Nd, 1)))) of
                true ->
                    Cargs = al_cdr(al_at(Nd, 1)),
                    Lead = xaf_append(xaf_strip_blank_triv(xaf_item_triv(It), nil), xaf_item_extra_cmts(al_car(al_at(Nd, 1)))),
                    Eol = xaf_item_eol(It),
                    Cargs2 = case (Lead =:= nil orelse Lead =:= []) of
                        true -> Cargs;
                        false -> al_cons(xaf_prepend_triv_to_item(Lead, al_car(Cargs)), al_cdr(Cargs))
                    end,
                    Ctrail0 = xaf_strip_blank_triv(al_at(Nd, 2), nil),
                    Ctrail = case (al_len(Eol) > 0) of
                        true -> xaf_append(Ctrail0, [al_cons(cmt, Eol)]);
                        false -> Ctrail0
                    end,
                    Rem = al_cdr(Items),
                    case ((is_list(Rem) andalso Rem =/= []) andalso (not (Ctrail =:= nil orelse Ctrail =:= []))) of
                        true ->
                            xaf_flatten_andor_items(
                                al_cons(xaf_prepend_triv_to_item(Ctrail, al_car(Rem)), al_cdr(Rem)),
                                Op,
                                xaf_rev_append(Cargs2, Acc),
                                AccTrail,
                                OrigTrail,
                                true
                            );
                        false ->
                            xaf_flatten_andor_items(
                                Rem,
                                Op,
                                xaf_rev_append(Cargs2, Acc),
                                xaf_append(AccTrail, Ctrail),
                                OrigTrail,
                                true
                            )
                    end;
                false -> xaf_flatten_andor_items(al_cdr(Items), Op, al_cons(It, Acc), AccTrail, OrigTrail, Chg)
            end
    end.

%% Scan string literal state across [i, end)
%% Count leading ASCII space characters on a line to compute relative indentation shifts.
xaf_count_lead_spaces(S, I, N) ->
    case (I >= N) of
        true -> 0;
        false -> case (al_at(S, I) =:= 32) of
            true -> al_wrap((1 + xaf_count_lead_spaces(S, al_wrap((I + 1)), N)));
            false -> 0
        end
    end.

%% Shift indentation of subsequent lines in a verbatim span while leaving multi-line string/|symbol| bodies untouched.
xaf_reindent_lines(S, I, N, Delta, Instr, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Nl = bytes_find_byte(S, I, 10),
            Lend = case (Nl < 0) of
                true -> N;
                false -> Nl
            end,
            Nxt = case (Nl < 0) of
                true -> N;
                false -> al_wrap((Nl + 1))
            end,
            Line = al_sub(S, I, Lend),
            NlS = case (Nl < 0) of
                true -> "";
                false -> "\n"
            end,
            Instr2 = xaf_scan_mode(S, I, Lend, Instr, nil),
            case (al_truthy(xaf_lit_p(Instr)) orelse (al_len(Line) =:= 0)) of
                true -> xaf_reindent_lines(S, Nxt, N, Delta, Instr2, al_cons((Line ++ NlS), Acc));
                false ->
                    Lsp = xaf_count_lead_spaces(S, I, Lend),
                    Nind = al_wrap((Lsp + Delta)),
                    Cind = case (Nind < 0) of
                        true -> 0;
                        false -> Nind
                    end,
                    Rest = al_sub(S, al_wrap((I + Lsp)), Lend),
                    xaf_reindent_lines(S, Nxt, N, Delta, Instr2, al_cons((xaf_spaces(Cind) ++ Rest ++ NlS), Acc))
            end
    end.

%% Emit an untouched source span verbatim, reindenting continuation lines only when its starting column changed.
xaf_reindent_span(Src, St, En, OldCol, NewCol) ->
    Raw = al_sub(Src, St, En),
    case ((OldCol =:= NewCol) orelse (not al_truthy(xaf_has_nl(Raw)))) of
        true -> Raw;
        false ->
            Nl = bytes_find_byte(Raw, 0, 10),
            First = al_sub(Raw, 0, al_wrap((Nl + 1))),
            Instr1 = xaf_scan_mode(Raw, 0, Nl, nil, nil),
            Delta = al_wrap((NewCol - OldCol)),
            (First ++ xaf_reindent_lines(Raw, al_wrap((Nl + 1)), al_len(Raw), Delta, Instr1, nil))
    end.

%% Render leading blank lines and `;` comments aligned to the target column.
xaf_emit_triv(Triv, Col, Acc) ->
    case (Triv =:= nil orelse Triv =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            T0 = al_car(Triv),
            case (al_car(T0) =:= blank) of
                true -> xaf_emit_triv(al_cdr(Triv), Col, al_cons("\n", Acc));
                false -> xaf_emit_triv(al_cdr(Triv), Col, al_cons((xaf_spaces(Col) ++ al_cdr(T0) ++ "\n"), Acc))
            end
    end.

%% Close a formatted S-expression, breaking onto a new indented line if trailing comments are present.
xaf_emit_close(BodyS, Trail, Col) ->
    TrS = xaf_emit_triv(xaf_strip_blank_triv(Trail, nil), Col, nil),
    NeedNl = case (al_len(TrS) > 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xaf_has_trailing_line_cmt(BodyS)
    end,
    case al_truthy(NeedNl) of
        true -> (BodyS ++ "\n" ++ TrS ++ xaf_spaces(Col) ++ ")");
        false -> (BodyS ++ ")")
    end.

%% Emit a CST item's node followed by any attached same-line EOL comment.
xaf_emit_item_body(Src, It, Col) ->
    S = xaf_emit_node(Src, xaf_item_node(It), Col),
    Eol = xaf_item_eol(It),
    case (al_len(Eol) > 0) of
        true -> (S ++ " " ++ Eol);
        false -> S
    end.

%% Render a sequence of CST items one per line aligned to a common column.
xaf_emit_lines_loop(Src, Items, Col, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            It = al_car(Items),
            Tr = xaf_emit_triv(xaf_item_triv(It), Col, nil),
            Bs = xaf_emit_item_body(Src, It, Col),
            Sep = case al_null(al_cdr(Items)) of
                true -> "";
                false -> "\n"
            end,
            xaf_emit_lines_loop(Src, al_cdr(Items), Col, al_cons((Tr ++ xaf_spaces(Col) ++ Bs ++ Sep), Acc))
    end.

%% Render `let`/`let*` binding pairs aligned under the opening binding paren, keeping comments intact.
xaf_emit_let_bnds(Src, Bitems, Bcol, Acc, Firstp) ->
    case (Bitems =:= nil orelse Bitems =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            It = al_car(Bitems),
            Tr = xaf_emit_triv(xaf_item_triv(It), Bcol, nil),
            Bs = xaf_emit_item_body(Src, It, Bcol),
            Sep = case al_null(al_cdr(Bitems)) of
                true -> "";
                false -> "\n"
            end,
            case (al_truthy(Firstp) andalso (al_len(Tr) =:= 0)) of
                true -> xaf_emit_let_bnds(Src, al_cdr(Bitems), Bcol, al_cons((Bs ++ Sep), Acc), nil);
                false ->
                    Pfx = case al_truthy(Firstp) of
                        true -> ("\n" ++ Tr ++ xaf_spaces(Bcol));
                        false -> (Tr ++ xaf_spaces(Bcol))
                    end,
                    xaf_emit_let_bnds(Src, al_cdr(Bitems), Bcol, al_cons((Pfx ++ Bs ++ Sep), Acc), nil)
            end
    end.

%% Render one `cond` clause inline if short and comment-free, otherwise as a multi-line indented block.
xaf_emit_cond_clause(Src, Ci, Col) ->
    Cnd = xaf_item_node(Ci),
    Tr = xaf_emit_triv(xaf_item_triv(Ci), Col, nil),
    Eol = xaf_item_eol(Ci),
    EolS = case (al_len(Eol) > 0) of
        true -> (" " ++ Eol);
        false -> ""
    end,
    case (not (al_at(Cnd, 0) =:= list)) of
        true -> (Tr ++ xaf_spaces(Col) ++ xaf_emit_node(Src, Cnd, Col) ++ EolS);
        false ->
            Citems = al_at(Cnd, 1),
            case ((Citems =:= nil orelse Citems =:= []) orelse (xaf_node_start(Cnd) >= 0)) of
                true -> (Tr ++ xaf_spaces(Col) ++ xaf_emit_node(Src, Cnd, Col) ++ EolS);
                false -> case (xaf_list_len(Citems) =:= 2) of
                    true -> TIt = al_car(Citems),
                    BIt = al_car(al_cdr(Citems)),
                    TTr = xaf_strip_blank_triv(xaf_item_triv(TIt), nil),
                    Ts = xaf_emit_item_body(Src, TIt, al_wrap((Col + 1))),
                    BTr = xaf_item_triv(BIt),
                    BsInline = xaf_emit_item_body(Src, BIt, ((Col + 2) + al_len(Ts))),
                    InlineOk = ((TTr =:= nil orelse TTr =:= []) andalso
                        (BTr =:= nil orelse BTr =:= []) andalso
                        al_null(al_at(Cnd, 2)) andalso
                        (not al_truthy(xaf_has_nl(Ts))) andalso
                        (not al_truthy(xaf_has_trailing_line_cmt(Ts))) andalso
                        (not al_truthy(xaf_has_nl(BsInline))) andalso
                        (not al_truthy(xaf_has_trailing_line_cmt(BsInline))) andalso
                        ((((Col + 3) + al_len(Ts)) + al_len(BsInline)) =< 78)),
                    case al_truthy(InlineOk) of
                        true -> (Tr ++ xaf_spaces(Col) ++ "(" ++ Ts ++ " " ++ BsInline ++ ")" ++ EolS);
                        false ->
                            Bcol = al_wrap((Col + 1)),
                            TtrS = xaf_emit_triv(TTr, Bcol, nil),
                            THdr = case (TTr =:= nil orelse TTr =:= []) of
                                true -> ("(" ++ Ts);
                                false -> ("(\n" ++ TtrS ++ xaf_spaces(Bcol) ++ Ts)
                            end,
                            BtrS = xaf_emit_triv(BTr, Bcol, nil),
                            Bs = xaf_emit_item_body(Src, BIt, Bcol),
                            Inner = (THdr ++ "\n" ++ BtrS ++ xaf_spaces(Bcol) ++ Bs),
                            (Tr ++ xaf_spaces(Col) ++ xaf_emit_close(Inner, al_at(Cnd, 2), Bcol) ++ EolS)
                    end;
                    false -> TIt_1 = al_car(Citems),
                    TTr_1 = xaf_strip_blank_triv(xaf_item_triv(TIt_1), nil),
                    Bcol_1 = al_wrap((Col + 1)),
                    Ts_1 = xaf_emit_item_body(Src, TIt_1, Bcol_1),
                    THdr_1 = case (TTr_1 =:= nil orelse TTr_1 =:= []) of
                        true -> ("(" ++ Ts_1);
                        false -> ("(\n" ++ xaf_emit_triv(TTr_1, Bcol_1, nil) ++ xaf_spaces(Bcol_1) ++ Ts_1)
                    end,
                    RestS = xaf_emit_lines_loop(Src, al_cdr(Citems), Bcol_1, nil),
                    Inner_1 = (THdr_1 ++ "\n" ++ RestS),
                    (Tr ++ xaf_spaces(Col) ++ xaf_emit_close(Inner_1, al_at(Cnd, 2), Bcol_1) ++ EolS)
                end
            end
    end.

%% Render all clauses of a `cond` form separated by newlines.
xaf_emit_cond_clauses(Src, Cls, Col, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            S = xaf_emit_cond_clause(Src, al_car(Cls), Col),
            Sep = case al_null(al_cdr(Cls)) of
                true -> "";
                false -> "\n"
            end,
            xaf_emit_cond_clauses(Src, al_cdr(Cls), Col, al_cons((S ++ Sep), Acc))
    end.

%% Scan backward for `/` to separate module prefixes from base symbol names.
xaf_find_last_slash(S, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= 47) of
            true -> I;
            false -> xaf_find_last_slash(S, al_wrap((I - 1)))
        end
    end.

%% Strip any `mod/` qualifier from a symbol to recognize aliased Tier 1 layout forms.
xaf_base_sym_name(Hn) ->
    case (Hn =:= nil orelse Hn =:= []) of
        true -> nil;
        false ->
            Sl = xaf_find_last_slash(Hn, al_wrap((al_len(Hn) - 1))),
            case (Sl < 0) of
                true -> Hn;
                false -> al_sub(Hn, al_wrap((Sl + 1)), al_len(Hn))
            end
    end.

%% Try rendering call arguments onto one line; return nil if any argument has comments or newlines.
xaf_emit_inline_args(Src, Items, Col, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            It = al_car(Items),
            Tr = xaf_item_triv(It),
            Eol = xaf_item_eol(It),
            S = xaf_emit_node(Src, xaf_item_node(It), Col),
            case ((not (Tr =:= nil orelse Tr =:= [])) orelse (al_len(Eol) > 0) orelse al_truthy(xaf_has_nl(S))) of
                true -> nil;
                false -> xaf_emit_inline_args(Src, al_cdr(Items), ((Col + 1) + al_len(S)), al_cons((" " ++ S), Acc))
            end
    end.

%% Render a function definition's optional `-> RetType` and `!cap` annotations inline when single-line, or cleanly aligned when multiline.
xaf_emit_defun_hdr(Src, Hdr, Col, HdrCol) ->
    case (Hdr =:= nil orelse Hdr =:= []) of
        true -> "";
        false ->
            Hs = xaf_emit_inline_args(Src, Hdr, HdrCol, nil),
            case (not (Hs =:= nil orelse Hs =:= [])) of
                true -> Hs;
                false ->
                    Hcol = al_wrap((Col + 2)),
                    AIt = al_car(Hdr),
                    case (al_pairp(al_cdr(Hdr)) andalso
                        (xaf_sym_low(xaf_item_node(AIt)) =:= "->") andalso
                        (al_len(xaf_item_eol(AIt)) =:= 0) andalso
                        al_null(xaf_item_triv(al_car(al_cdr(Hdr))))) of
                        true ->
                            ATr = xaf_emit_triv(xaf_item_triv(AIt), Hcol, nil),
                            RS = xaf_emit_item_body(Src, al_car(al_cdr(Hdr)), al_wrap((Hcol + 3))),
                            Rest = al_cdr(al_cdr(Hdr)),
                            RestS = case (Rest =:= nil orelse Rest =:= []) of
                                true -> "";
                                false -> ("\n" ++ xaf_emit_lines_loop(Src, Rest, Hcol, nil))
                            end,
                            ("\n" ++ ATr ++ xaf_spaces(Hcol) ++ "-> " ++ RS ++ RestS);
                        false -> ("\n" ++ xaf_emit_lines_loop(Src, Hdr, Hcol, nil))
                    end
            end
    end.

%% Render additional `trait` (`:super <arg>`) or parameterized `impl` (`<trait-app>`) header items
%% on the opening line when comment-free, breaking to `col + 2` only for leading trivia or prior EOL comments.
% local
% -spec xaf_emit_trait_hdr_rest(string(), list(list()), integer(), integer(), xaf_strlist()) -> string().
xaf_emit_trait_hdr_rest(Src, Items, Col, CurCol, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            It = al_car(Items),
            Tr = xaf_item_triv(It),
            Eol = xaf_item_eol(It),
            NeedNl = ((CurCol < 0) orelse (not (Tr =:= nil orelse Tr =:= []))),
            Icol = case al_truthy(NeedNl) of
                true -> al_wrap((Col + 2));
                false -> al_wrap((CurCol + 1))
            end,
            Pfx = case al_truthy(NeedNl) of
                true -> ("\n" ++ xaf_emit_triv(Tr, Icol, nil) ++ xaf_spaces(Icol));
                false -> " "
            end,
            Bs = xaf_emit_item_body(Src, It, Icol),
            NextCol = case ((al_len(Eol) > 0) orelse al_truthy(xaf_has_nl(Bs))) of
                true -> -1;
                false -> al_wrap((Icol + al_len(Bs)))
            end,
            xaf_emit_trait_hdr_rest(Src, al_cdr(Items), Col, NextCol, al_cons((Pfx ++ Bs), Acc))
    end.

%% Wave-T11 trait and impl arm of `xaf-emit-node`: lays out a `trait`/`impl` form's header items and its members,
%% keeping the first header item on the head line when it carries no leading trivia.
xaf_emit_trait_impl(Src, Hn, Args, HdS, Trail, Col) ->
    {values, Hdr, Members} = xaf_split_trait_impl_hdr(Hn, Args),
    A0 = al_car(Hdr),
    HdrS = case al_null(xaf_item_triv(A0)) of
        true ->
            A0Col = ((Col + al_len(Hn)) + 2),
            A0S = xaf_emit_item_body(Src, A0, A0Col),
            EndCol = case ((al_len(xaf_item_eol(A0)) > 0) orelse al_truthy(xaf_has_nl(A0S))) of
                true -> -1;
                false -> al_wrap((A0Col + al_len(A0S)))
            end,
            (" " ++ A0S ++ xaf_emit_trait_hdr_rest(Src, al_cdr(Hdr), Col, EndCol, nil));
        false -> xaf_emit_trait_hdr_rest(Src, Hdr, Col, -1, nil)
    end,
    RestS = case (Members =:= nil orelse Members =:= []) of
        true -> "";
        false -> ("\n" ++ xaf_emit_lines_loop(Src, Members, al_wrap((Col + 2)), nil))
    end,
    xaf_emit_close(("(" ++ HdS ++ HdrS ++ RestS), Trail, al_wrap((Col + 2))).

%% Pretty-print a CST node: verbatim-reindent unmodified spans and lay out rewritten forms cleanly.
xaf_emit_node(Src, Nd, Col) ->
    St = xaf_node_start(Nd),
    case (St >= 0) of
        true -> xaf_reindent_span(Src, St, xaf_node_end(Nd), xaf_node_col(Nd), Col);
        false ->
            K = al_at(Nd, 0),
            case (K =:= atom) of
                true -> al_at(Nd, 1);
                false -> case (K =:= quote) of
                    true -> Qi = al_at(Nd, 2),
                    Qtr = xaf_strip_blank_triv(xaf_item_triv(Qi), nil),
                    case (Qtr =:= nil orelse Qtr =:= []) of
                        true -> (al_at(Nd, 1) ++ xaf_emit_item_body(Src, Qi, al_wrap((Col + al_len(al_at(Nd, 1))))));
                        false -> (al_at(Nd, 1) ++ "\n" ++ xaf_emit_triv(Qtr, Col, nil) ++ xaf_spaces(Col) ++ xaf_emit_item_body(Src, Qi, Col))
                    end;
                    false -> case (K =:= dot) of
                        true -> Items = al_at(Nd, 1),
                        TailIt = al_at(Nd, 2),
                        Trail = al_at(Nd, 3),
                        InlHd = case (Trail =:= nil orelse Trail =:= []) of
                            true -> xaf_emit_inline_args(Src, Items, al_wrap((Col + 1)), nil);
                            false -> nil
                        end,
                        TTr = xaf_item_triv(TailIt),
                        TEol = xaf_item_eol(TailIt),
                        TS = case ((not (InlHd =:= nil orelse InlHd =:= [])) andalso
                            (TTr =:= nil orelse TTr =:= []) andalso
                            (al_len(TEol) =:= 0)) of
                            true -> xaf_emit_node(Src, xaf_item_node(TailIt), ((Col + 4) + al_len(InlHd)));
                            false -> nil
                        end,
                        case ((not (InlHd =:= nil orelse InlHd =:= [])) andalso
                            (not (TS =:= nil orelse TS =:= [])) andalso
                            (not al_truthy(xaf_has_nl(TS))) andalso
                            ((((Col + 5) + al_len(InlHd)) + al_len(TS)) =< 80)) of
                            true -> ("(" ++ al_sub(InlHd, 1, al_len(InlHd)) ++ " . " ++ TS ++ ")");
                            false ->
                                Bcol = al_wrap((Col + 2)),
                                HdS = xaf_emit_lines_loop(Src, Items, Bcol, nil),
                                TTrS = xaf_emit_triv(TTr, Bcol, nil),
                                TBs = xaf_emit_item_body(Src, TailIt, al_wrap((Bcol + 2))),
                                xaf_emit_close(("(\n" ++ HdS ++ "\n" ++ TTrS ++ xaf_spaces(Bcol) ++ ". " ++ TBs), Trail, Bcol)
                        end;
                        false -> case (K =:= vec) of
                            true -> Items_1 = al_at(Nd, 1),
                            Trail_1 = al_at(Nd, 2),
                            case (Items_1 =:= nil orelse Items_1 =:= []) of
                                true -> xaf_emit_close("#(", Trail_1, al_wrap((Col + 2)));
                                false ->
                                    Inl = case (Trail_1 =:= nil orelse Trail_1 =:= []) of
                                        true -> xaf_emit_inline_args(Src, Items_1, al_wrap((Col + 2)), nil);
                                        false -> nil
                                    end,
                                    case ((not (Inl =:= nil orelse Inl =:= [])) andalso (((Col + 2) + al_len(Inl)) =< 78)) of
                                        true -> ("#(" ++ al_sub(Inl, 1, al_len(Inl)) ++ ")");
                                        false ->
                                            xaf_emit_close(
                                                ("#(\n" ++ xaf_emit_lines_loop(Src, Items_1, al_wrap((Col + 2)), nil)),
                                                Trail_1,
                                                al_wrap((Col + 2))
                                            )
                                    end
                            end;
                            false -> case (K =:= list) of
                                true -> Items_2 = al_at(Nd, 1),
                                Trail_2 = al_at(Nd, 2),
                                case (Items_2 =:= nil orelse Items_2 =:= []) of
                                    true -> xaf_emit_close("(", Trail_2, al_wrap((Col + 2)));
                                    false ->
                                        HdIt = al_car(Items_2),
                                        HdNd = xaf_item_node(HdIt),
                                        Hn = xaf_sym_low(HdNd),
                                        Args = al_cdr(Items_2),
                                        HdS_1 = xaf_emit_node(Src, HdNd, al_wrap((Col + 1))),
                                        case al_truthy(xaf_item_has_cmts_p(HdIt)) of
                                            true -> HdTr = xaf_strip_blank_triv(xaf_item_triv(HdIt), nil),
                                            HdB = xaf_emit_item_body(
                                                Src,
                                                HdIt,
                                                case (HdTr =:= nil orelse HdTr =:= []) of
                                                    true -> al_wrap((Col + 1));
                                                    false -> al_wrap((Col + 2))
                                                end
                                            ),
                                            Pfx = case (HdTr =:= nil orelse HdTr =:= []) of
                                                true -> ("(" ++ HdB);
                                                false -> ("(\n" ++ xaf_emit_triv(HdTr, al_wrap((Col + 2)), nil) ++ xaf_spaces(al_wrap((Col + 2))) ++ HdB)
                                            end,
                                            RestS = case (Args =:= nil orelse Args =:= []) of
                                                true -> "";
                                                false -> ("\n" ++ xaf_emit_lines_loop(Src, Args, al_wrap((Col + 2)), nil))
                                            end,
                                            xaf_emit_close((Pfx ++ RestS), Trail_2, al_wrap((Col + 2)));
                                            false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                                (is_list(Args) andalso Args =/= []) andalso
                                                al_pairp(al_cdr(Args)) andalso
                                                (al_at(xaf_item_node(al_car(Args)), 0) =:= list)) of
                                                true -> BndsIt = al_car(Args),
                                                BndsNd = xaf_item_node(BndsIt),
                                                Bitems = al_at(BndsNd, 1),
                                                BndsTr = xaf_strip_blank_triv(xaf_item_triv(BndsIt), nil),
                                                BndsEol = xaf_item_eol(BndsIt),
                                                BndsEolS = case (al_len(BndsEol) > 0) of
                                                    true -> (" " ++ BndsEol);
                                                    false -> ""
                                                end,
                                                Bcol_1 = case (BndsTr =:= nil orelse BndsTr =:= []) of
                                                    true -> ((Col + al_len(Hn)) + 3);
                                                    false -> al_wrap((Col + 3))
                                                end,
                                                Bstr = case (Bitems =:= nil orelse Bitems =:= []) of
                                                    true -> xaf_emit_close("(", al_at(BndsNd, 2), Bcol_1);
                                                    false -> xaf_emit_close(("(" ++ xaf_emit_let_bnds(Src, Bitems, Bcol_1, nil, true)), al_at(BndsNd, 2), Bcol_1)
                                                end,
                                                BodyS = xaf_emit_lines_loop(Src, al_cdr(Args), al_wrap((Col + 2)), nil),
                                                Inner = case (BndsTr =:= nil orelse BndsTr =:= []) of
                                                    true -> ("(" ++ HdS_1 ++ " " ++ Bstr ++ BndsEolS ++ "\n" ++ BodyS);
                                                    false -> ("(" ++ HdS_1 ++ "\n" ++ xaf_emit_triv(BndsTr, al_wrap((Col + 2)), nil) ++ xaf_spaces(al_wrap((Col + 2))) ++ Bstr ++ BndsEolS ++ "\n" ++ BodyS)
                                                end,
                                                xaf_emit_close(Inner, Trail_2, al_wrap((Col + 2)));
                                                false -> case ((Hn =:= "->>") andalso (is_list(Args) andalso Args =/= [])) of
                                                    true -> InitIt = al_car(Args),
                                                    Steps = al_cdr(Args),
                                                    InitTr = xaf_strip_blank_triv(xaf_item_triv(InitIt), nil),
                                                    InitS = xaf_emit_item_body(Src, InitIt, al_wrap((Col + 5))),
                                                    case (Steps =:= nil orelse Steps =:= []) of
                                                        true ->
                                                            case (InitTr =:= nil orelse InitTr =:= []) of
                                                                true -> xaf_emit_close(("(->> " ++ InitS), Trail_2, al_wrap((Col + 2)));
                                                                false ->
                                                                    xaf_emit_close(
                                                                        ("(->>\n" ++ xaf_emit_triv(InitTr, al_wrap((Col + 2)), nil) ++ xaf_spaces(al_wrap((Col + 2))) ++ xaf_emit_item_body(Src, InitIt, al_wrap((Col + 2)))),
                                                                        Trail_2,
                                                                        al_wrap((Col + 2))
                                                                    )
                                                            end;
                                                        false ->
                                                            StS = xaf_emit_lines_loop(Src, Steps, al_wrap((Col + 2)), nil),
                                                            Hdr = case ((InitTr =:= nil orelse InitTr =:= []) andalso (not al_truthy(xaf_has_nl(InitS)))) of
                                                                true -> ("(->> " ++ InitS ++ "\n");
                                                                false -> ("(->>\n" ++ xaf_emit_triv(InitTr, al_wrap((Col + 2)), nil) ++ xaf_spaces(al_wrap((Col + 2))) ++ xaf_emit_item_body(Src, InitIt, al_wrap((Col + 2))) ++ "\n")
                                                            end,
                                                            xaf_emit_close((Hdr ++ StS), Trail_2, al_wrap((Col + 2)))
                                                    end;
                                                    false -> case (Hn =:= "cond") of
                                                        true -> case (Args =:= nil orelse Args =:= []) of
                                                            true -> xaf_emit_close("(cond", Trail_2, al_wrap((Col + 2)));
                                                            false ->
                                                                Cs = xaf_emit_cond_clauses(Src, Args, al_wrap((Col + 2)), nil),
                                                                xaf_emit_close(("(cond\n" ++ Cs), Trail_2, al_wrap((Col + 2)))
                                                        end;
                                                        false -> case ((Hn =:= "if") andalso (xaf_list_len(Args) >= 2)) of
                                                            true -> TIt = al_car(Args),
                                                            TS_1 = xaf_emit_item_body(Src, TIt, al_wrap((Col + 4))),
                                                            TTr_1 = xaf_strip_blank_triv(xaf_item_triv(TIt), nil),
                                                            BS = xaf_emit_lines_loop(Src, al_cdr(Args), al_wrap((Col + 2)), nil),
                                                            Hdr_1 = case (TTr_1 =:= nil orelse TTr_1 =:= []) of
                                                                true -> ("(if " ++ TS_1 ++ "\n");
                                                                false -> ("(if\n" ++ xaf_emit_triv(TTr_1, al_wrap((Col + 2)), nil) ++ xaf_spaces(al_wrap((Col + 2))) ++ xaf_emit_item_body(Src, TIt, al_wrap((Col + 2))) ++ "\n")
                                                            end,
                                                            xaf_emit_close((Hdr_1 ++ BS), Trail_2, al_wrap((Col + 2)));
                                                            false -> case (al_truthy(xaf_defun_head_p(Hn)) andalso
                                                                (xaf_list_len(Args) >= 3) andalso
                                                                (not al_truthy(xaf_item_has_cmts_p(al_car(Args)))) andalso
                                                                (not al_truthy(xaf_item_has_cmts_p(al_car(al_cdr(Args)))))) of
                                                                true -> {values, Hdr_2, Body} = xaf_skip_defun_header(al_cdr(al_cdr(Args))),
                                                                NmCol = ((Col + al_len(Hn)) + 2),
                                                                NmS = xaf_emit_item_body(Src, al_car(Args), NmCol),
                                                                NmMl = xaf_has_nl(NmS),
                                                                PsCol = case al_truthy(NmMl) of
                                                                    true -> al_wrap((Col + 2));
                                                                    false -> al_wrap((al_wrap((NmCol + al_len(NmS))) + 1))
                                                                end,
                                                                PsSep = case al_truthy(NmMl) of
                                                                    true -> ("\n" ++ xaf_spaces(PsCol));
                                                                    false -> " "
                                                                end,
                                                                PsS = xaf_emit_item_body(Src, al_car(al_cdr(Args)), PsCol),
                                                                HdrCol = case al_truthy(xaf_has_nl(PsS)) of
                                                                    true -> al_wrap((Col + 2));
                                                                    false -> al_wrap((al_wrap((PsCol + al_len(PsS))) + 1))
                                                                end,
                                                                HdrS = xaf_emit_defun_hdr(Src, Hdr_2, Col, HdrCol),
                                                                BS_1 = xaf_emit_lines_loop(Src, Body, al_wrap((Col + 2)), nil),
                                                                xaf_emit_close(
                                                                    ("(" ++ HdS_1 ++ " " ++ NmS ++ PsSep ++ PsS ++ HdrS ++ "\n" ++ BS_1),
                                                                    Trail_2,
                                                                    al_wrap((Col + 2))
                                                                );
                                                                false -> case (((Hn =:= "mv-let") orelse (Hn =:= "bind")) andalso
                                                                    (xaf_list_len(Args) >= 3) andalso
                                                                    (not al_truthy(xaf_item_has_cmts_p(al_car(Args))))) of
                                                                    true -> VsS = xaf_emit_item_body(Src, al_car(Args), ((Col + al_len(Hn)) + 2)),
                                                                    PrIt = al_car(al_cdr(Args)),
                                                                    PrS = xaf_emit_item_body(Src, PrIt, (((Col + al_len(Hn)) + 3) + al_len(VsS))),
                                                                    BS_2 = xaf_emit_lines_loop(Src, al_cdr(al_cdr(Args)), al_wrap((Col + 2)), nil),
                                                                    Hdr_3 = case (al_null(xaf_item_triv(PrIt)) andalso
                                                                        (not al_truthy(xaf_has_nl(PrS))) andalso
                                                                        (((((Col + al_len(Hn)) + 4) + al_len(VsS)) + al_len(PrS)) =< 84)) of
                                                                        true -> ("(" ++ HdS_1 ++ " " ++ VsS ++ " " ++ PrS ++ "\n");
                                                                        false -> ("(" ++ HdS_1 ++ " " ++ VsS ++ "\n" ++ xaf_emit_triv(xaf_item_triv(PrIt), al_wrap((Col + 2)), nil) ++ xaf_spaces(al_wrap((Col + 2))) ++ xaf_emit_item_body(Src, PrIt, al_wrap((Col + 2))) ++ "\n")
                                                                    end,
                                                                    xaf_emit_close((Hdr_3 ++ BS_2), Trail_2, al_wrap((Col + 2)));
                                                                    false -> case ((Hn =:= "lambda") andalso
                                                                        (is_list(Args) andalso Args =/= []) andalso
                                                                        (not al_truthy(xaf_item_has_cmts_p(al_car(Args))))) of
                                                                        true -> {values, Lhdr, Lbody} = xaf_skip_lambda_header(al_cdr(Args)),
                                                                        PsCol_1 = ((Col + al_len(Hn)) + 2),
                                                                        PsS_1 = xaf_emit_item_body(Src, al_car(Args), PsCol_1),
                                                                        HdrCol_1 = case al_truthy(xaf_has_nl(PsS_1)) of
                                                                            true -> al_wrap((Col + 2));
                                                                            false -> al_wrap((al_wrap((PsCol_1 + al_len(PsS_1))) + 1))
                                                                        end,
                                                                        HdrS_1 = xaf_emit_defun_hdr(Src, Lhdr, Col, HdrCol_1),
                                                                        RestS_1 = case (Lbody =:= nil orelse Lbody =:= []) of
                                                                            true -> "";
                                                                            false -> ("\n" ++ xaf_emit_lines_loop(Src, Lbody, al_wrap((Col + 2)), nil))
                                                                        end,
                                                                        xaf_emit_close(("(" ++ HdS_1 ++ " " ++ PsS_1 ++ HdrS_1 ++ RestS_1), Trail_2, al_wrap((Col + 2)));
                                                                        false -> case ((is_list(Args) andalso Args =/= []) andalso
                                                                            ((Hn =:= "case") orelse (Hn =:= "match") orelse (Hn =:= "module")) andalso
                                                                            (not al_truthy(xaf_item_has_cmts_p(al_car(Args))))) of
                                                                            true -> A0S = xaf_emit_item_body(Src, al_car(Args), ((Col + al_len(Hn)) + 2)),
                                                                            RestS_2 = case al_null(al_cdr(Args)) of
                                                                                true -> "";
                                                                                false -> ("\n" ++ xaf_emit_lines_loop(Src, al_cdr(Args), al_wrap((Col + 2)), nil))
                                                                            end,
                                                                            xaf_emit_close(("(" ++ HdS_1 ++ " " ++ A0S ++ RestS_2), Trail_2, al_wrap((Col + 2)));
                                                                            false -> case ((is_list(Args) andalso Args =/= []) andalso
                                                                                al_truthy(xaf_trait_impl_head_p(Hn)) andalso
                                                                                (al_at(xaf_item_node(al_car(Args)), 0) =:= list)) of
                                                                                true -> xaf_emit_trait_impl(Src, Hn, Args, HdS_1, Trail_2, Col);
                                                                                false -> case ((Hn =:= "progn") orelse (Hn =:= "with-arena") orelse (Hn =:= "recv-match")) of
                                                                                    true -> case (Args =:= nil orelse Args =:= []) of
                                                                                        true -> xaf_emit_close(("(" ++ HdS_1), Trail_2, al_wrap((Col + 2)));
                                                                                        false ->
                                                                                            xaf_emit_close(
                                                                                                ("(" ++ HdS_1 ++ "\n" ++ xaf_emit_lines_loop(Src, Args, al_wrap((Col + 2)), nil)),
                                                                                                Trail_2,
                                                                                                al_wrap((Col + 2))
                                                                                            )
                                                                                    end;
                                                                                    false -> case al_truthy(begin
                                                                                        Bn = xaf_base_sym_name(Hn),
                                                                                        ((is_list(Args) andalso Args =/= []) andalso
                                                                                            (xaf_list_len(Args) >= 3) andalso
                                                                                            ((Bn =:= "if-let") orelse (Bn =:= "when") orelse (Bn =:= "unless") orelse (Bn =:= "when-let")))
                                                                                    end) of
                                                                                        true -> A0It = al_car(Args),
                                                                                        A0S_1 = xaf_emit_item_body(Src, A0It, ((Col + 2) + al_len(HdS_1))),
                                                                                        RestS_3 = xaf_emit_lines_loop(Src, al_cdr(Args), al_wrap((Col + 2)), nil),
                                                                                        case (al_null(xaf_item_triv(A0It)) andalso
                                                                                            (not al_truthy(xaf_has_nl(A0S_1))) andalso
                                                                                            ((((Col + 3) + al_len(HdS_1)) + al_len(A0S_1)) =< 76)) of
                                                                                            true -> xaf_emit_close(("(" ++ HdS_1 ++ " " ++ A0S_1 ++ "\n" ++ RestS_3), Trail_2, al_wrap((Col + 2)));
                                                                                            false ->
                                                                                                xaf_emit_close(
                                                                                                    ("(" ++ HdS_1 ++ "\n" ++ xaf_emit_lines_loop(Src, Args, al_wrap((Col + 2)), nil)),
                                                                                                    Trail_2,
                                                                                                    al_wrap((Col + 2))
                                                                                                )
                                                                                        end;
                                                                                        false -> Inl_1 = case ((Trail_2 =:= nil orelse Trail_2 =:= []) andalso (not al_truthy(xaf_has_nl(HdS_1)))) of
                                                                                            true -> xaf_emit_inline_args(Src, Args, ((Col + 1) + al_len(HdS_1)), nil);
                                                                                            false -> nil
                                                                                        end,
                                                                                        case ((not (Inl_1 =:= nil orelse Inl_1 =:= [])) andalso
                                                                                            ((((Col + 2) + al_len(HdS_1)) + al_len(Inl_1)) =< 80)) of
                                                                                            true -> ("(" ++ HdS_1 ++ Inl_1 ++ ")");
                                                                                            false -> case (Args =:= nil orelse Args =:= []) of
                                                                                                true -> xaf_emit_close(("(" ++ HdS_1), Trail_2, al_wrap((Col + 2)));
                                                                                                false -> A0It_1 = al_car(Args),
                                                                                                A0S_2 = xaf_emit_item_body(Src, A0It_1, ((Col + 2) + al_len(HdS_1))),
                                                                                                case (al_null(xaf_item_triv(A0It_1)) andalso
                                                                                                    (not al_truthy(xaf_has_nl(A0S_2))) andalso
                                                                                                    ((((Col + 3) + al_len(HdS_1)) + al_len(A0S_2)) =< 76)) of
                                                                                                    true ->
                                                                                                        RestS_4 = case al_null(al_cdr(Args)) of
                                                                                                            true -> "";
                                                                                                            false -> ("\n" ++ xaf_emit_lines_loop(Src, al_cdr(Args), al_wrap((Col + 2)), nil))
                                                                                                        end,
                                                                                                        xaf_emit_close(("(" ++ HdS_1 ++ " " ++ A0S_2 ++ RestS_4), Trail_2, al_wrap((Col + 2)));
                                                                                                    false ->
                                                                                                        xaf_emit_close(
                                                                                                            ("(" ++ HdS_1 ++ "\n" ++ xaf_emit_lines_loop(Src, Args, al_wrap((Col + 2)), nil)),
                                                                                                            Trail_2,
                                                                                                            al_wrap((Col + 2))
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
                                end;
                                false -> ""
                            end
                        end
                    end
                end
            end
    end.

%% Render top-level CST items as fragments for a single final join with the shebang and trailing trivia.
xaf_emit_top_loop(Src, Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            It = al_car(Items),
            Tr = xaf_emit_triv(xaf_item_triv(It), 0, nil),
            Bs = xaf_emit_item_body(Src, It, 0),
            xaf_emit_top_loop(Src, al_cdr(Items), ["\n" | [Bs | al_cons(Tr, Acc)]])
    end.

%% Join formatted fragments once before checking the output against the compiler reader.
% -spec xaf_emit_checked(string(), string(), any(), any()) -> any().
xaf_emit_checked(Src, SbPfx, Items, Trail) ->
    Gitems = xaf_guard_lead_shebang(SbPfx, Items),
    Body = xaf_emit_top_loop(Src, Gitems, [SbPfx]),
    Out = bytes_concat(lists:reverse(al_cons(xaf_emit_triv(Trail, 0, nil), Body))),
    xaf_checked_out(SbPfx, Out).

%% The compiler's own reader (pure builtin try-parse-lisp) is the oracle for what is valid source. Run it inside
%% an arena and drop the parsed AST immediately on ok so large files never pin tens of MB on the GC heap.
% -spec xaf_ref_parse(string()) -> xaf_parseres().
xaf_ref_parse(Src) ->
    % with-arena
    R = al_try_parse_lisp(Src),
    case (al_at(R, 0) =:= ok) of
        true -> [true];
        false -> al_cons(nil, al_at(R, 1))
    end.

%% Bar-quote a bare atom (escaping '|' and '\') so a leading `#!` symbol cannot become a byte-0 shebang.
% -spec xaf_bar_escape_atom(string(), integer(), integer(), xaf_strlist()) -> string().
xaf_bar_escape_atom(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(al_cons("|", Acc)));
        false ->
            C = al_at(S, I),
            case (C =:= 124) of
                true -> xaf_bar_escape_atom(S, al_wrap((I + 1)), N, al_cons("\\|", Acc));
                false -> case (C =:= 92) of
                    true -> xaf_bar_escape_atom(S, al_wrap((I + 1)), N, al_cons("\\\\", Acc));
                    false -> xaf_bar_escape_atom(S, al_wrap((I + 1)), N, al_cons(al_sub(S, I, al_wrap((I + 1))), Acc))
                end
            end
    end.

%% Guard the first top-level item against starting at byte offset 0 with `#!` when the input had no shebang.
% -spec xaf_guard_lead_shebang(string(), any()) -> any().
xaf_guard_lead_shebang(SbPfx, Items) ->
    case ((al_len(SbPfx) > 0) orelse (Items =:= nil orelse Items =:= [])) of
        true -> Items;
        false ->
            It = al_car(Items),
            Nd = xaf_item_node(It),
            case (al_null(xaf_item_triv(It)) andalso
                (al_at(Nd, 0) =:= atom) andalso
                al_truthy(begin
                    Raw = al_at(Nd, 1),
                    ((al_len(Raw) >= 2) andalso (al_at(Raw, 0) =:= 35) andalso (al_at(Raw, 1) =:= 33))
                end)) of
                true ->
                    Raw_1 = al_at(Nd, 1),
                    Qraw = xaf_bar_escape_atom(Raw_1, 0, al_len(Raw_1), ["|"]),
                    Nnd = al_vec([atom, Qraw, al_at(Nd, 2), -1, -1, 0, true]),
                    al_cons(xaf_mk_item(nil, Nnd, xaf_item_eol(It)), al_cdr(Items));
                false -> Items
            end
    end.

%% Advance past ASCII whitespace and `;`-to-newline comments during zero-CST raw prescanning.
% local
% -spec xaf_raw_skip_ws(string(), integer(), integer()) -> integer().
xaf_raw_skip_ws(Src, I, N) ->
    P = bytes_skip_ws(Src, I),
    case (P >= N) of
        true -> N;
        false -> case (al_at(Src, P) =:= 59) of
            true -> Nl = bytes_find_byte(Src, al_wrap((P + 1)), 10),
            case (Nl < 0) of
                true -> N;
                false -> xaf_raw_skip_ws(Src, al_wrap((Nl + 1)), N)
            end;
            false -> P
        end
    end.

%% Skip a balanced S-expression starting with `depth >= 1` after `(` or `#(`, returning `(values ok next-pos)` without CST allocation.
% local
% -spec xaf_raw_skip_balanced(string(), integer(), integer(), integer()) -> any().
xaf_raw_skip_balanced(Src, I, N, Depth) ->
    P = xaf_raw_skip_ws(Src, I, N),
    case (P >= N) of
        true -> {values, nil, N};
        false ->
            C = al_at(Src, P),
            case (C =:= 41) of
                true -> case (Depth =< 1) of
                    true -> {values, true, al_wrap((P + 1))};
                    false -> xaf_raw_skip_balanced(Src, al_wrap((P + 1)), N, al_wrap((Depth - 1)))
                end;
                false -> case (C =:= 40) of
                    true -> xaf_raw_skip_balanced(Src, al_wrap((P + 1)), N, al_wrap((Depth + 1)));
                    false -> case ((C =:= 35) andalso (al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 40)) of
                        true -> xaf_raw_skip_balanced(Src, al_wrap((P + 2)), N, al_wrap((Depth + 1)));
                        false -> case ((C =:= 34) orelse (C =:= 124)) of
                            true -> {values, Ok, EndPos, _Ls} = xaf_skip_lit_loop(Src, al_wrap((P + 1)), N, C, 0),
                            case (Ok =:= nil orelse Ok =:= []) of
                                true -> {values, nil, N};
                                false -> xaf_raw_skip_balanced(Src, EndPos, N, Depth)
                            end;
                            false -> case ((C =:= 39) orelse (C =:= 96)) of
                                true -> xaf_raw_skip_balanced(Src, al_wrap((P + 1)), N, Depth);
                                false -> case (C =:= 44) of
                                    true -> Step = case ((al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 64)) of
                                        true -> 2;
                                        false -> 1
                                    end,
                                    xaf_raw_skip_balanced(Src, al_wrap((P + Step)), N, Depth);
                                    false -> End = bytes_scan_atom(Src, P),
                                    xaf_raw_skip_balanced(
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
    end.

%% Skip one single raw datum (used for quoted forms that `xaf-items-have-uq-or-imp-loop` does not descend into).
% local
% -spec xaf_raw_skip_datum(string(), integer(), integer()) -> any().
xaf_raw_skip_datum(Src, I, N) ->
    P = xaf_raw_skip_ws(Src, I, N),
    case (P >= N) of
        true -> {values, nil, N};
        false ->
            C = al_at(Src, P),
            case (C =:= 41) of
                true -> {values, nil, P};
                false -> case (C =:= 40) of
                    true -> xaf_raw_skip_balanced(Src, al_wrap((P + 1)), N, 1);
                    false -> case ((C =:= 35) andalso (al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 40)) of
                        true -> xaf_raw_skip_balanced(Src, al_wrap((P + 2)), N, 1);
                        false -> case ((C =:= 34) orelse (C =:= 124)) of
                            true -> {values, Ok, EndPos, _Ls} = xaf_skip_lit_loop(Src, al_wrap((P + 1)), N, C, 0),
                            case (Ok =:= nil orelse Ok =:= []) of
                                true -> {values, nil, N};
                                false -> {values, true, EndPos}
                            end;
                            false -> case ((C =:= 39) orelse (C =:= 96)) of
                                true -> xaf_raw_skip_datum(Src, al_wrap((P + 1)), N);
                                false -> case (C =:= 44) of
                                    true -> Step = case ((al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 64)) of
                                        true -> 2;
                                        false -> 1
                                    end,
                                    xaf_raw_skip_datum(Src, al_wrap((P + Step)), N);
                                    false -> End = bytes_scan_atom(Src, P),
                                    {values, true, case (End =< P) of
    true -> al_wrap((P + 1));
    false -> End
end}
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Scan a balanced list body (`depth >= 1`) without building CST nodes, tracking whether any unquoted `(import ...)` or non-cap `!Type` appears.
% local
% -spec xaf_scan_uq_and_skip(string(), integer(), integer(), integer(), boolean(), boolean()) -> any().
xaf_scan_uq_and_skip(Src, I, N, Depth, AtHead, HasUq) ->
    P = xaf_raw_skip_ws(Src, I, N),
    case (P >= N) of
        true -> {values, nil, N, HasUq};
        false ->
            C = al_at(Src, P),
            case (C =:= 41) of
                true -> case (Depth =< 1) of
                    true -> {values, true, al_wrap((P + 1)), HasUq};
                    false -> xaf_scan_uq_and_skip(Src, al_wrap((P + 1)), N, al_wrap((Depth - 1)), nil, HasUq)
                end;
                false -> case (C =:= 40) of
                    true -> case al_truthy(HasUq) of
                        true ->
                            {values, Ok, End} = xaf_raw_skip_balanced(Src, al_wrap((P + 1)), N, al_wrap((Depth + 1))),
                            {values, Ok, End, true};
                        false -> xaf_scan_uq_and_skip(Src, al_wrap((P + 1)), N, al_wrap((Depth + 1)), true, nil)
                    end;
                    false -> case ((C =:= 35) andalso (al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 40)) of
                        true -> {values, Ok_1, End_1} = xaf_raw_skip_balanced(Src, al_wrap((P + 2)), N, 1),
                        case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                            true -> {values, nil, N, HasUq};
                            false -> xaf_scan_uq_and_skip(Src, End_1, N, Depth, nil, HasUq)
                        end;
                        false -> case ((C =:= 39) orelse (C =:= 96) orelse (C =:= 44)) of
                            true -> Step = case ((C =:= 44) andalso (al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 64)) of
                                true -> 2;
                                false -> 1
                            end,
                            {values, Ok_2, End_2} = xaf_raw_skip_datum(Src, al_wrap((P + Step)), N),
                            case (Ok_2 =:= nil orelse Ok_2 =:= []) of
                                true -> {values, nil, N, HasUq};
                                false -> xaf_scan_uq_and_skip(Src, End_2, N, Depth, nil, HasUq)
                            end;
                            false -> case (C =:= 34) of
                                true -> {values, Ok_3, End_3, _Ls} = xaf_skip_lit_loop(Src, al_wrap((P + 1)), N, 34, 0),
                                case (Ok_3 =:= nil orelse Ok_3 =:= []) of
                                    true -> {values, nil, N, HasUq};
                                    false -> xaf_scan_uq_and_skip(Src, End_3, N, Depth, nil, HasUq)
                                end;
                                false -> case (C =:= 124) of
                                    true -> {values, Ok_4, End_4, _Ls_1} = xaf_skip_lit_loop(Src, al_wrap((P + 1)), N, 124, 0),
                                    case (Ok_4 =:= nil orelse Ok_4 =:= []) of
                                        true -> {values, nil, N, HasUq};
                                        false ->
                                            Nuq = case al_truthy(HasUq) of
                                                true -> true;
                                                false ->
                                                    Low = xaf_bar_low(al_sub(Src, P, End_4)),
                                                    case case al_truthy(AtHead) of true -> (Low =:= "import"); false -> nil end of
                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                        _ ->
                                                            ((al_len(Low) > 1) andalso (al_at(Low, 0) =:= 33) andalso (not al_truthy(xaf_cap_sym_p(Low))))
                                                    end
                                            end,
                                            case al_truthy(Nuq) of
                                                true ->
                                                    {values, Ok2, End2} = xaf_raw_skip_balanced(Src, End_4, N, Depth),
                                                    {values, Ok2, End2, true};
                                                false -> xaf_scan_uq_and_skip(Src, End_4, N, Depth, nil, nil)
                                            end
                                    end;
                                    false -> End_5 = bytes_scan_atom(Src, P),
                                    Nuq_1 = case al_truthy(HasUq) of
                                        true -> true;
                                        false -> case ((C =:= 33) andalso (al_wrap((End_5 - P)) > 1)) of
                                            true -> (not al_truthy(xaf_cap_sym_p(xaf_fast_downcase(al_sub(Src, P, End_5)))));
                                            false -> case (al_truthy(AtHead) andalso (al_wrap((End_5 - P)) =:= 6) andalso ((C =:= 105) orelse (C =:= 73))) of
                                                true -> (xaf_fast_downcase(al_sub(Src, P, End_5)) =:= "import");
                                                false -> nil
                                            end
                                        end
                                    end,
                                    case al_truthy(Nuq_1) of
                                        true ->
                                            {values, Ok2_1, End2_1} = xaf_raw_skip_balanced(Src, End_5, N, Depth),
                                            {values, Ok2_1, End2_1, true};
                                        false -> xaf_scan_uq_and_skip(Src, End_5, N, Depth, nil, nil)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Extract the lowercased function name (second token or `(name ...)` head) from a raw `(def* ...)` header.
% local
% -spec xaf_raw_peek_defun_name(string(), integer(), integer()) -> any().
xaf_raw_peek_defun_name(Src, I, N) ->
    P0 = xaf_raw_skip_ws(Src, I, N),
    case (P0 >= N) of
        true -> nil;
        false ->
            C0 = al_at(Src, P0),
            P = case (C0 =:= 40) of
                true -> xaf_raw_skip_ws(Src, al_wrap((P0 + 1)), N);
                false -> P0
            end,
            case (P >= N) of
                true -> nil;
                false ->
                    C = al_at(Src, P),
                    case ((C =:= 40) orelse
                        (C =:= 41) orelse
                        (C =:= 34) orelse
                        (C =:= 39) orelse
                        (C =:= 96) orelse
                        (C =:= 44)) of
                        true -> nil;
                        false -> case (C =:= 124) of
                            true -> {values, Ok, End, _Ls} = xaf_skip_lit_loop(Src, al_wrap((P + 1)), N, 124, 0),
                            case al_truthy(Ok) of
                                true -> xaf_bar_low(al_sub(Src, P, End));
                                false -> nil
                            end;
                            false -> End_1 = bytes_scan_atom(Src, P),
                            Raw = al_sub(Src, P, End_1),
                            case (((C =:= 45) orelse (C =:= 43) orelse ((C >= 48) andalso (C =< 57))) andalso
                                al_truthy(xaf_atom_is_num_p(Raw))) of
                                true -> nil;
                                false -> xaf_fast_downcase(Raw)
                            end
                        end
                    end
            end
    end.

%% Confirm a raw `has-uq` hit on one top-level form at offset `p` via exact CST `xaf-items-have-uq-or-imp-loop` inside an arena.
% local
% -spec xaf_stream_confirm_uq(string(), integer(), integer()) -> atom().
xaf_stream_confirm_uq(Src, P, N) ->
    % with-arena
    {values, St, It, _End, _Ls} = xaf_parse_one_loop(Src, P, N, 0, nil, nil, nil),
    case (not (St =:= ok)) of
        true -> err;
        false -> case al_truthy(xaf_items_have_uq_or_imp_loop([It], nil)) of
            true -> yes;
            false -> no
        end
    end.

%% Preserve declarations for scope analysis instead of skipping them as raw data.
% local
% -spec xaf_prescan_decl(string(), integer(), integer(), list(list()), map(), boolean()) -> any().
xaf_prescan_decl(Src, Pos, N, Decls, Ldefs, HasUq) ->
    {values, St, Item, End, _Ls} = xaf_parse_one_loop(Src, Pos, N, 0, nil, nil, nil),
    case (St =:= ok) of
        true -> xaf_stream_prescan(Src, End, N, al_cons(Item, Decls), Ldefs, HasUq);
        false -> {values, err, nil, Ldefs, HasUq}
    end.

%% Skip a non-declaration list, confirming the first suspected unique type or import against exact CST syntax.
% local
% -spec xaf_prescan_list_body(string(), integer(), integer(), integer(), list(list()), map(), boolean(), boolean()) -> any().
xaf_prescan_list_body(Src, Start, Body, N, Decls, Ldefs, HasUq, ScanUq) ->
    {values, Ok, End, FoundUq} = xaf_scan_uq_and_skip(Src, Body, N, 1, nil, ScanUq),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, err, nil, Ldefs, HasUq};
        false -> case ((not al_truthy(HasUq)) andalso al_truthy(FoundUq)) of
            true -> Cf = xaf_stream_confirm_uq(Src, Start, N),
            case (Cf =:= err) of
                true -> {values, err, nil, Ldefs, HasUq};
                false -> xaf_stream_prescan(Src, End, N, Decls, Ldefs, (Cf =:= yes))
            end;
            false -> xaf_stream_prescan(Src, End, N, Decls, Ldefs, HasUq)
        end
    end.

%% Pass 1 of streaming formatter: scan top-level forms collecting declaration CST items, local def names, and `!Type`/`import` presence.
% local
% -spec xaf_stream_prescan(string(), integer(), integer(), list(list()), map(), boolean()) -> any().
xaf_stream_prescan(Src, I, N, Decls, Ldefs, HasUq) ->
    P = xaf_raw_skip_ws(Src, I, N),
    case (P >= N) of
        true -> {values, ok, lists:reverse(Decls), Ldefs, HasUq};
        false ->
            C = al_at(Src, P),
            case (C =:= 41) of
                true -> {values, err, nil, Ldefs, HasUq};
                false -> case ((C =:= 39) orelse (C =:= 96) orelse (C =:= 44)) of
                    true -> Step = case ((C =:= 44) andalso (al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 64)) of
                        true -> 2;
                        false -> 1
                    end,
                    {values, Ok, End} = xaf_raw_skip_datum(Src, al_wrap((P + Step)), N),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, err, nil, Ldefs, HasUq};
                        false -> xaf_stream_prescan(Src, End, N, Decls, Ldefs, HasUq)
                    end;
                    false -> case ((C =:= 35) andalso (al_wrap((P + 1)) < N) andalso (al_at(Src, al_wrap((P + 1))) =:= 40)) of
                        true -> {values, Ok_1, End_1} = xaf_raw_skip_balanced(Src, al_wrap((P + 2)), N, 1),
                        case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                            true -> {values, err, nil, Ldefs, HasUq};
                            false -> xaf_stream_prescan(Src, End_1, N, Decls, Ldefs, HasUq)
                        end;
                        false -> case (C =:= 34) of
                            true -> {values, Ok_2, End_2, _Ls} = xaf_skip_lit_loop(Src, al_wrap((P + 1)), N, 34, 0),
                            case (Ok_2 =:= nil orelse Ok_2 =:= []) of
                                true -> {values, err, nil, Ldefs, HasUq};
                                false -> xaf_stream_prescan(Src, End_2, N, Decls, Ldefs, HasUq)
                            end;
                            false -> case (C =:= 124) of
                                true -> {values, Ok_3, End_3, _Ls_1} = xaf_skip_lit_loop(Src, al_wrap((P + 1)), N, 124, 0),
                                case (Ok_3 =:= nil orelse Ok_3 =:= []) of
                                    true -> {values, err, nil, Ldefs, HasUq};
                                    false ->
                                        Nuq = case HasUq of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                begin
                                                    Low = xaf_bar_low(al_sub(Src, P, End_3)),
                                                    ((al_len(Low) > 1) andalso (al_at(Low, 0) =:= 33) andalso (not al_truthy(xaf_cap_sym_p(Low))))
                                                end
                                        end,
                                        xaf_stream_prescan(Src, End_3, N, Decls, Ldefs, Nuq)
                                end;
                                false -> case (C =:= 40) of
                                    true -> Hp = xaf_raw_skip_ws(Src, al_wrap((P + 1)), N),
                                    case (Hp >= N) of
                                        true -> {values, err, nil, Ldefs, HasUq};
                                        false ->
                                            Hc = al_at(Src, Hp),
                                            case (Hc =:= 41) of
                                                true -> xaf_stream_prescan(Src, al_wrap((Hp + 1)), N, Decls, Ldefs, HasUq);
                                                false -> case (Hc =:= 124) of
                                                    true -> xaf_prescan_decl(Src, P, N, Decls, Ldefs, HasUq);
                                                    false -> case ((Hc =:= 40) orelse
                                                        (Hc =:= 34) orelse
                                                        (Hc =:= 39) orelse
                                                        (Hc =:= 96) orelse
                                                        (Hc =:= 44) orelse
                                                        ((Hc =:= 35) andalso (al_wrap((Hp + 1)) < N) andalso (al_at(Src, al_wrap((Hp + 1))) =:= 40))) of
                                                        true -> xaf_prescan_list_body(Src, P, Hp, N, Decls, Ldefs, HasUq, HasUq);
                                                        false -> Hend = bytes_scan_atom(Src, Hp),
                                                        Hlen = al_wrap((Hend - Hp)),
                                                        Hn = xaf_fast_downcase(al_sub(Src, Hp, Hend)),
                                                        case (Hn =:= "module") of
                                                            true -> {values, Ok_4, End_4} = xaf_raw_skip_balanced(Src, Hend, N, 1),
                                                            case (Ok_4 =:= nil orelse Ok_4 =:= []) of
                                                                true -> {values, err, nil, Ldefs, HasUq};
                                                                false -> case (al_wrap((al_wrap((End_4 - P)) * 4)) > N) of
                                                                    true -> {values, fallback, nil, Ldefs, HasUq};
                                                                    false -> xaf_prescan_decl(Src, P, N, Decls, Ldefs, HasUq)
                                                                end
                                                            end;
                                                            false -> case ((Hn =:= "defmacro") orelse
                                                                (Hn =:= "import") orelse
                                                                (Hn =:= "type") orelse
                                                                (Hn =:= "struct") orelse
                                                                (Hn =:= "defstruct") orelse
                                                                (Hn =:= "data") orelse
                                                                (Hn =:= "trait") orelse
                                                                (Hn =:= "impl")) of
                                                                true -> xaf_prescan_decl(Src, P, N, Decls, Ldefs, HasUq);
                                                                false -> case al_truthy(xaf_defun_head_p(Hn)) of
                                                                    true -> Hp2 = xaf_raw_skip_ws(Src, Hend, N),
                                                                    PolyHdr = ((Hp2 < N) andalso (al_at(Src, Hp2) =:= 40)),
                                                                    Fn = xaf_raw_peek_defun_name(Src, Hend, N),
                                                                    Ldefs2 = case (Fn =:= nil orelse Fn =:= []) of
                                                                        true -> Ldefs;
                                                                        false -> al_put(Ldefs, Fn, true)
                                                                    end,
                                                                    case al_truthy(PolyHdr) of
                                                                        true -> xaf_prescan_decl(Src, P, N, Decls, Ldefs2, HasUq);
                                                                        false -> xaf_prescan_list_body(Src, P, Hend, N, Decls, Ldefs2, HasUq, HasUq)
                                                                    end;
                                                                    false -> Nuq0 = case HasUq of
                                                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                                        _ ->
                                                                            ((Hc =:= 33) andalso (Hlen > 1) andalso (not al_truthy(xaf_cap_sym_p(Hn))))
                                                                    end,
                                                                    xaf_prescan_list_body(Src, P, Hend, N, Decls, Ldefs, HasUq, Nuq0)
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                    end;
                                    false -> End_5 = bytes_scan_atom(Src, P),
                                    Nuq_1 = case HasUq of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            ((C =:= 33) andalso
                                                (al_wrap((End_5 - P)) > 1) andalso
                                                (not al_truthy(xaf_cap_sym_p(xaf_fast_downcase(al_sub(Src, P, End_5))))))
                                    end,
                                    xaf_stream_prescan(Src, End_5, N, Decls, Ldefs, Nuq_1)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Pass 2 of streaming formatter: parse and check one top-level form at a time inside its own small arena.
% local
% -spec xaf_stream_check_loop(string(), integer(), integer(), integer(), map(), list()) -> atom().
xaf_stream_check_loop(Src, Pos, N, Ls, B0, Flags) ->
    Step = begin
        % with-arena
        {values, St, It, NextPos, NextLs} = xaf_parse_one_loop(Src, Pos, N, Ls, nil, nil, nil),
        case (St =:= eof) of
            true -> al_vec([eof, NextPos, NextLs]);
            false -> case (St =:= err) of
                true -> al_vec([err, 0, 0]);
                false -> Nd = xaf_item_node(It),
                case (xaf_list_head_low(Nd) =:= "type") of
                    true -> al_vec([ok, NextPos, NextLs]);
                    false ->
                        {values, Chg, _Nd2} = xaf_xform_node(Nd, B0, Flags),
                        al_vec([
                            case al_truthy(Chg) of
                                true -> changed;
                                false -> ok
                            end,
                            NextPos,
                            NextLs
                        ])
                end
            end
        end
    end,
    St_1 = al_at(Step, 0),
    case (St_1 =:= ok) of
        true -> xaf_stream_check_loop(Src, al_at(Step, 1), N, al_at(Step, 2), B0, Flags);
        false -> case (St_1 =:= eof) of
            true -> clean;
            false -> case (St_1 =:= changed) of
                true -> changed;
                false -> err
            end
        end
    end.

%% Format already-parsed CST items (building scope tables, transforming, emitting, and checking rewritten output).
% local
% -spec xaf_format_parsed(string(), list(), any(), any()) -> any().
xaf_format_parsed(Src, Flags, Items, Trail) ->
    SbPfx = al_sub(Src, 0, xaf_shebang_end(Src)),
    HasUq = xaf_items_have_uq_or_imp_loop(Items, nil),
    InitB = case al_truthy(HasUq) of
        true -> al_put(#{}, "__xaf_uq_file__", true);
        false -> #{}
    end,
    {values, B0, Mmods, Mexports} = xaf_collect_macros_with_mods(Items, InitB),
    case al_truthy(al_vec_get_or(Flags, 4, nil)) of
        true ->
            Fctx0 = xaf_build_fold_ctx_init(Items, nil, nil),
            Aconf = xaf_collect_alias_conflicts(Items, Mmods, #{}),
            Tim = xaf_collect_trait_impl_defs(Items, #{}),
            B0t = case (al_len(Tim) =:= 0) of
                true -> B0;
                false -> al_put(B0, "__xaf_tim_defs__", Tim)
            end,
            B1 = al_put(al_put(al_put(al_put(B0t, "__xaf_mmods__", Mmods), "__xaf_mexports__", Mexports), "__xaf_file_topdefs__", al_at(Fctx0, 2)), "__xaf_fold_ctx__", Fctx0),
            {values, Chg, Items2} = xaf_xform_scope_items(Items, B1, Flags, Mmods, Mexports, Aconf, nil, nil),
            case (not al_truthy(Chg)) of
                true -> {values, true, nil, Src};
                false -> xaf_emit_checked(Src, SbPfx, Items2, Trail)
            end;
        false ->
            {values, Chg_1, Items2_1} = xaf_xform_decl_items(Items, B0, Flags, nil, nil),
            case (not al_truthy(Chg_1)) of
                true -> {values, true, nil, Src};
                false -> xaf_emit_checked(Src, SbPfx, Items2_1, Trail)
            end
    end.

%% Parse, collect scope/macro tables, transform, emit, and re-parse-check a source string.
% -spec xaf_format_checked(string(), list()) -> any().
xaf_format_checked(Src, Flags) ->
    {values, Ok, Items, Trail} = xaf_parse_cst(Src),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, ("internal reader disagreement (parse-lisp accepts this source): " ++ Items), nil};
        false -> xaf_format_parsed(Src, Flags, Items, Trail)
    end.

%% Run full-file CST formatting inside an arena, deferring `xaf-ref-parse` to syntax-error fallback and rewritten-output validation.
% local
% -spec xaf_format_full(string(), list()) -> any().
xaf_format_full(Src, Flags) ->
    Res = begin
        % with-arena
        {values, Ok, Items, Trail} = xaf_parse_cst(Src),
        case (Ok =:= nil orelse Ok =:= []) of
            true -> al_vec(['parse-err', Items, nil]);
            false ->
                {values, Fok, Chg, Out} = xaf_format_parsed(Src, Flags, Items, Trail),
                al_vec([Fok, Chg, Out])
        end
    end,
    case (al_at(Res, 0) =:= 'parse-err') of
        true ->
            Ref = xaf_ref_parse(Src),
            case al_truthy(al_car(Ref)) of
                true -> {values, nil, ("internal reader disagreement (parse-lisp accepts this source): " ++ al_at(Res, 1)), nil};
                false -> {values, nil, al_cdr(Ref), nil}
            end;
        false -> {values, al_at(Res, 0), al_at(Res, 1), al_at(Res, 2)}
    end.

%% Verify rewritten output still parses and preserves the exact byte-0 shebang prefix (fail closed).
% -spec xaf_checked_out(string(), string()) -> any().
xaf_checked_out(SbPfx, Out) ->
    Chk = xaf_ref_parse(Out),
    OutSb = al_sub(Out, 0, xaf_shebang_end(Out)),
    case al_null(al_car(Chk)) of
        true -> {values, nil, ("internal error: rewritten output does not parse: " ++ al_cdr(Chk)), nil};
        false -> case (not (OutSb =:= SbPfx)) of
            true -> {values, nil, "internal error: rewritten output altered byte-0 shebang prefix", nil};
            false -> {values, true, true, Out}
        end
    end.

%% Public formatting pipeline: use per-form arena streaming on large standard-mode inputs, falling back to full-file CST emit on edits or `try-parse-lisp` on parse errors.
% -spec xaf_format_source(string(), list()) -> any().
xaf_format_source(Src, Flags) ->
    N = al_len(Src),
    case (al_truthy(al_vec_get_or(Flags, 4, nil)) orelse (N =< 4096)) of
        true -> xaf_format_full(Src, Flags);
        false ->
            SbEnd = xaf_shebang_end(Src),
            Start = case ((SbEnd > 0) andalso (al_at(Src, al_wrap((SbEnd - 1))) =:= 10)) of
                true -> al_wrap((SbEnd - 1));
                false -> SbEnd
            end,
            {values, Pst, Decls, Ldefs, HasUq0} = xaf_stream_prescan(Src, SbEnd, N, nil, #{}, nil),
            case (Pst =:= err) of
                true -> xaf_format_full(Src, Flags);
                false -> case (Pst =:= fallback) of
                    true -> xaf_format_full(Src, Flags);
                    false -> HasUq = case HasUq0 of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xaf_items_have_uq_or_imp_loop(Decls, nil)
                    end,
                    InitB0 = case al_truthy(HasUq) of
                        true -> al_put(#{}, "__xaf_uq_file__", true);
                        false -> #{}
                    end,
                    InitB = case (al_len(Ldefs) > 0) of
                        true -> al_put(InitB0, "__xaf_ldef_set__", Ldefs);
                        false -> InitB0
                    end,
                    {values, B0, _Mm, _Me} = xaf_collect_macros_with_mods(Decls, InitB),
                    Res = xaf_stream_check_loop(Src, Start, N, SbEnd, B0, Flags),
                    case (Res =:= clean) of
                        true -> {values, true, nil, Src};
                        false -> xaf_format_full(Src, Flags)
                    end
                end
            end
    end.

%% Lexicographically compare two strings byte-by-byte for deterministic candidate tie-breaking.
% -spec xaf_disc_str_cmp_loop(string(), string(), integer(), integer(), integer()) -> integer().
xaf_disc_str_cmp_loop(A, B, I, Na, Nb) ->
    case ((I >= Na) andalso (I >= Nb)) of
        true -> 0;
        false -> case (I >= Na) of
            true -> -1;
            false -> case (I >= Nb) of
                true -> 1;
                false -> Ca = al_at(A, I),
                Cb = al_at(B, I),
                case (Ca < Cb) of
                    true -> -1;
                    false -> case (Ca > Cb) of
                        true -> 1;
                        false -> xaf_disc_str_cmp_loop(A, B, al_wrap((I + 1)), Na, Nb)
                    end
                end
            end
        end
    end.

%% Compare two canonical template strings to guarantee deterministic MDL ranking order.
% -spec xaf_disc_str_cmp(string(), string()) -> integer().
xaf_disc_str_cmp(A, B) ->
    xaf_disc_str_cmp_loop(A, B, 0, al_len(A), al_len(B)).

%% Check that a CLI argument consists solely of ASCII decimal digits.
% -spec xaf_disc_all_digits_p(string(), integer(), integer()) -> boolean().
xaf_disc_all_digits_p(S, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> xaf_disc_all_digits_p(S, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Parse a bounded non-negative CLI integer (<= 9 digits, rejecting BigInt overflow).
xaf_disc_parse_nonneg_int(S) ->
    N = al_len(S),
    case ((N > 0) andalso (N =< 9) andalso al_truthy(xaf_disc_all_digits_p(S, 0, N))) of
        true -> {values, true, al_int(S)};
        false -> {values, nil, 0}
    end.

%% Verify that a `--discover-prefix` string contains only printable non-delimiter, non-slash ASCII bytes.
xaf_disc_valid_prefix_chars_p(S, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            C = al_at(S, I),
            case ((C > 32) andalso (C < 127) andalso (not al_truthy(xaf_delim_p(C))) andalso (not (C =:= 47))) of
                true -> xaf_disc_valid_prefix_chars_p(S, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Validate `--discover-prefix` so generated macro names are legal, non-reserved, non-gensym identifiers.
xaf_disc_valid_prefix_p(Pfx) ->
    N = al_len(Pfx),
    case ((N =:= 0) orelse (not al_truthy(xaf_disc_valid_prefix_chars_p(Pfx, 0, N)))) of
        true -> nil;
        false ->
            Sample = (Pfx ++ "1"),
            Low = string:lowercase(Sample),
            case (not al_truthy(xaf_atom_is_num_p(Sample))) of
                true ->
                    case al_truthy(xaf_valid_macro_binder_p(Low)) of
                        true ->
                            ((not al_truthy(xaf_t2_reserved_name_p(Low))) andalso (not al_truthy(xaf_is_gs_sym_p(Low))));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Explicit-stack node counter that stops early once a subtree exceeds the size cap.
xaf_disc_node_count_loop(Stk, Acc, Cap) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false -> case (Acc > Cap) of
            true -> Acc;
            false -> Nd = al_car(Stk),
            Rem = al_cdr(Stk),
            K = al_at(Nd, 0),
            Acc1 = al_wrap((Acc + 1)),
            case (K =:= atom) of
                true -> xaf_disc_node_count_loop(Rem, Acc1, Cap);
                false -> case (K =:= quote) of
                    true -> xaf_disc_node_count_loop(al_cons(xaf_item_node(al_at(Nd, 2)), Rem), Acc1, Cap);
                    false -> case ((K =:= list) orelse (K =:= vec)) of
                        true -> xaf_disc_node_count_loop(xaf_push_item_nodes(al_at(Nd, 1), Rem), Acc1, Cap);
                        false -> case (K =:= dot) of
                            true -> xaf_disc_node_count_loop(
                                al_cons(xaf_item_node(al_at(Nd, 2)), xaf_push_item_nodes(al_at(Nd, 1), Rem)),
                                Acc1,
                                Cap
                            );
                            false -> xaf_disc_node_count_loop(Rem, Acc1, Cap)
                        end
                    end
                end
            end
        end
    end.

%% Measure AST node count up to a cap to filter out tiny or oversized discovery sites quickly.
xaf_disc_node_count_capped(Nd, Cap) ->
    xaf_disc_node_count_loop([Nd], 0, Cap).

%% Strip source spans and trivia from a list of CST items.
xaf_disc_strip_spans_items(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nd2 = xaf_disc_strip_spans(xaf_item_node(al_car(Items))),
            xaf_disc_strip_spans_items(al_cdr(Items), al_cons(xaf_mk_item(nil, Nd2, ""), Acc))
    end.

%% Remove original source spans and comments from a CST node to produce a clean synthetic template.
xaf_disc_strip_spans(Nd) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> al_vec([atom, al_at(Nd, 1), al_at(Nd, 2), -1, -1, -1, al_at(Nd, 6)]);
        false -> case (K =:= quote) of
            true -> al_vec([
                quote,
                al_at(Nd, 1),
                xaf_mk_item(nil, xaf_disc_strip_spans(xaf_item_node(al_at(Nd, 2))), ""),
                -1,
                -1,
                -1
            ]);
            false -> case (K =:= list) of
                true -> xaf_mk_list_node(xaf_disc_strip_spans_items(al_at(Nd, 1), nil), nil);
                false -> case (K =:= vec) of
                    true -> al_vec([vec, xaf_disc_strip_spans_items(al_at(Nd, 1), nil), nil, -1, -1, -1]);
                    false -> case (K =:= dot) of
                        true -> al_vec([
                            dot,
                            xaf_disc_strip_spans_items(al_at(Nd, 1), nil),
                            xaf_mk_item(nil, xaf_disc_strip_spans(xaf_item_node(al_at(Nd, 2))), ""),
                            nil,
                            -1,
                            -1,
                            -1
                        ]);
                        false -> Nd
                    end
                end
            end
        end
    end.

%% Render list items into a canonical single-spaced string for template deduplication.
xaf_disc_canon_items(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            S = xaf_disc_canon_str(xaf_item_node(al_car(Items))),
            Acc2 = case (Acc =:= nil orelse Acc =:= []) of
                true -> [S];
                false -> [S | al_cons(" ", Acc)]
            end,
            xaf_disc_canon_items(al_cdr(Items), Acc2)
    end.

%% Serialize a normalized AST/template into a canonical string key for dedup and tie-breaking.
xaf_disc_canon_str(Nd) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> al_at(Nd, 1);
        false -> case (K =:= quote) of
            true -> (al_at(Nd, 1) ++ xaf_disc_canon_str(xaf_item_node(al_at(Nd, 2))));
            false -> case (K =:= list) of
                true -> ("(" ++ xaf_disc_canon_items(al_at(Nd, 1), nil) ++ ")");
                false -> case (K =:= vec) of
                    true -> ("#(" ++ xaf_disc_canon_items(al_at(Nd, 1), nil) ++ ")");
                    false -> case (K =:= dot) of
                        true -> ("(" ++ xaf_disc_canon_items(al_at(Nd, 1), nil) ++ " . " ++ xaf_disc_canon_str(xaf_item_node(al_at(Nd, 2))) ++ ")");
                        false -> ""
                    end
                end
            end
        end
    end.

%% Remove a shadowed symbol from an alpha-renaming map if present.
xaf_disc_del_if_has(M, K) ->
    case ((not (K =:= nil orelse K =:= [])) andalso maps:is_key(K, M)) of
        true -> maps:remove(K, M);
        false -> M
    end.

%% Check whether a local binder node can be safely alpha-renamed to a fresh `vN#` auto-gensym.
xaf_disc_fresh_binder_p(Nd, Used) ->
    case al_truthy(xaf_is_sym_node(Nd)) of
        true ->
            case al_truthy(xaf_valid_macro_binder_p(al_at(Nd, 2))) of
                true ->
                    ((not al_truthy(xaf_is_core_sym_p(al_at(Nd, 2)))) andalso
                        (not al_truthy(xaf_is_gs_node_p(Nd))) andalso
                        (not maps:is_key(al_at(Nd, 2), Used)));
                false -> nil
            end;
        false -> nil
    end.

%% Alpha-normalize `lambda`/`bind` parameter lists (renaming binders when scoped discovery is active).
xaf_disc_alpha_params(Pitems, Rmap, Used, Gcnt, Acc) ->
    case (Pitems =:= nil orelse Pitems =:= []) of
        true -> {values, xaf_mk_list_node(lists:reverse(Acc), nil), Rmap, Used, Gcnt};
        false ->
            Pn = xaf_item_node(al_car(Pitems)),
            Nm = xaf_param_lhs_sym(Pn),
            case (maps:is_key('scoped-binders', Rmap) andalso al_truthy(xaf_disc_fresh_binder_p(Pn, Used))) of
                true ->
                    Gs = ("v" ++ al_str(Gcnt) ++ "#"),
                    xaf_disc_alpha_params(
                        al_cdr(Pitems),
                        al_put(Rmap, Nm, Gs),
                        al_put(Used, Nm, true),
                        al_wrap((Gcnt + 1)),
                        al_cons(xaf_mk_sym_item(Gs), Acc)
                    );
                false ->
                    xaf_disc_alpha_params(
                        al_cdr(Pitems),
                        xaf_disc_del_if_has(Rmap, Nm),
                        Used,
                        Gcnt,
                        al_cons(xaf_mk_item(nil, xaf_disc_strip_spans(Pn), ""), Acc)
                    )
            end
    end.

%% Drop pattern-bound symbols across a list of sub-patterns from the alpha-renaming map.
xaf_disc_del_pat_vars_items(Items, Rmap) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Rmap;
        false ->
            xaf_disc_del_pat_vars_items(
                al_cdr(Items),
                xaf_disc_del_pat_vars(xaf_item_node(al_car(Items)), Rmap)
            )
    end.

%% Remove `match` pattern binders from the alpha-renaming map so inner references stay unrenamed.
xaf_disc_del_pat_vars(PatNd, Rmap) ->
    K = al_at(PatNd, 0),
    case (K =:= atom) of
        true -> case al_truthy(xaf_is_sym_node(PatNd)) of
            true ->
                Low = al_at(PatNd, 2),
                case ((Low =:= "_") orelse (Low =:= "nil") orelse ((al_len(Low) > 0) andalso (al_at(Low, 0) =:= 58))) of
                    true -> Rmap;
                    false -> xaf_disc_del_if_has(Rmap, Low)
                end;
            false -> Rmap
        end;
        false -> case (K =:= quote) of
            true -> Rmap;
            false -> case (K =:= vec) of
                true -> xaf_disc_del_pat_vars_items(al_at(PatNd, 1), Rmap);
                false -> case (K =:= dot) of
                    true -> xaf_disc_del_pat_vars(
                        xaf_item_node(al_at(PatNd, 2)),
                        xaf_disc_del_pat_vars_items(al_at(PatNd, 1), Rmap)
                    );
                    false -> case (K =:= list) of
                        true -> Items = al_at(PatNd, 1),
                        case ((Items =:= nil orelse Items =:= []) orelse
                            (xaf_sym_low(xaf_item_node(al_car(Items))) =:= "quote")) of
                            true -> Rmap;
                            false -> xaf_disc_del_pat_vars_items(al_cdr(Items), Rmap)
                        end;
                        false -> Rmap
                    end
                end
            end
        end
    end.

%% Alpha-rename fresh `let`/`let*` binders to canonical `v0#`, `v1#`, ... auto-gensyms.
xaf_disc_alpha_let_bnds(Bitems, OuterRmap, CurRmap, UsedOrig, Gcnt, SeqP, Acc) ->
    case (Bitems =:= nil orelse Bitems =:= []) of
        true -> {values, lists:reverse(Acc), CurRmap, UsedOrig, Gcnt};
        false ->
            Bi = al_car(Bitems),
            Bnd = xaf_item_node(Bi),
            case ((al_at(Bnd, 0) =:= list) andalso (xaf_list_len(al_at(Bnd, 1)) =:= 2)) of
                true ->
                    Lhs = xaf_item_node(al_car(al_at(Bnd, 1))),
                    Rhs = xaf_item_node(al_car(al_cdr(al_at(Bnd, 1)))),
                    EvalRmap = case al_truthy(SeqP) of
                        true -> CurRmap;
                        false -> OuterRmap
                    end,
                    {values, Rhs2, U1, G1} = xaf_disc_alpha_node(Rhs, EvalRmap, UsedOrig, Gcnt),
                    case al_truthy(xaf_disc_fresh_binder_p(Lhs, U1)) of
                        true ->
                            Sym = al_at(Lhs, 2),
                            Gs = ("v" ++ al_str(G1) ++ "#"),
                            Lhs2 = al_vec([atom, Gs, Gs, -1, -1, -1, true]),
                            Nbnd = xaf_mk_list_node([xaf_mk_item(nil, Lhs2, ""), xaf_mk_item(nil, Rhs2, "")], nil),
                            xaf_disc_alpha_let_bnds(
                                al_cdr(Bitems),
                                OuterRmap,
                                al_put(CurRmap, Sym, Gs),
                                al_put(U1, Sym, true),
                                al_wrap((G1 + 1)),
                                SeqP,
                                al_cons(xaf_mk_item(nil, Nbnd, ""), Acc)
                            );
                        false ->
                            Nm = xaf_bnd_lhs_sym(Bnd),
                            Lhs2_1 = xaf_disc_strip_spans(Lhs),
                            Nbnd_1 = xaf_mk_list_node([xaf_mk_item(nil, Lhs2_1, ""), xaf_mk_item(nil, Rhs2, "")], nil),
                            xaf_disc_alpha_let_bnds(
                                al_cdr(Bitems),
                                OuterRmap,
                                xaf_disc_del_if_has(CurRmap, Nm),
                                U1,
                                G1,
                                SeqP,
                                al_cons(xaf_mk_item(nil, Nbnd_1, ""), Acc)
                            )
                    end;
                false ->
                    xaf_disc_alpha_let_bnds(
                        al_cdr(Bitems),
                        OuterRmap,
                        CurRmap,
                        UsedOrig,
                        Gcnt,
                        SeqP,
                        al_cons(xaf_mk_item(nil, xaf_disc_strip_spans(Bnd), ""), Acc)
                    )
            end
    end.

%% Alpha-normalize every item in a list, threading the fresh-gensym counter.
xaf_disc_alpha_items(Items, Rmap, UsedOrig, Gcnt, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, lists:reverse(Acc), UsedOrig, Gcnt};
        false ->
            {values, Nd2, U1, G1} = xaf_disc_alpha_node(xaf_item_node(al_car(Items)), Rmap, UsedOrig, Gcnt),
            xaf_disc_alpha_items(al_cdr(Items), Rmap, U1, G1, al_cons(xaf_mk_item(nil, Nd2, ""), Acc))
    end.

%% Alpha-normalize `case` clause bodies while preserving literal datum keys verbatim.
xaf_disc_alpha_case_cls(Cls, Rmap, UsedOrig, Gcnt, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> {values, lists:reverse(Acc), UsedOrig, Gcnt};
        false ->
            Cnd = xaf_item_node(al_car(Cls)),
            case ((al_at(Cnd, 0) =:= list) andalso al_pairp(al_at(Cnd, 1))) of
                true ->
                    K2 = xaf_disc_strip_spans(xaf_item_node(al_car(al_at(Cnd, 1)))),
                    {values, B2, U1, G1} = xaf_disc_alpha_items(al_cdr(al_at(Cnd, 1)), Rmap, UsedOrig, Gcnt, nil),
                    Nc = xaf_mk_list_node(al_cons(xaf_mk_item(nil, K2, ""), B2), nil),
                    xaf_disc_alpha_case_cls(al_cdr(Cls), Rmap, U1, G1, al_cons(xaf_mk_item(nil, Nc, ""), Acc));
                false ->
                    xaf_disc_alpha_case_cls(
                        al_cdr(Cls),
                        Rmap,
                        UsedOrig,
                        Gcnt,
                        al_cons(xaf_mk_item(nil, xaf_disc_strip_spans(Cnd), ""), Acc)
                    )
            end
    end.

%% Alpha-normalize `match`/`recv-match` clause guards and bodies while respecting pattern shadowing.
xaf_disc_alpha_match_cls(Cls, Rmap, UsedOrig, Gcnt, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> {values, lists:reverse(Acc), UsedOrig, Gcnt};
        false ->
            Cnd = xaf_item_node(al_car(Cls)),
            case ((al_at(Cnd, 0) =:= list) andalso
                al_pairp(al_at(Cnd, 1)) andalso
                al_pairp(al_cdr(al_at(Cnd, 1)))) of
                true ->
                    Pat = xaf_item_node(al_car(al_at(Cnd, 1))),
                    Pat2 = xaf_disc_strip_spans(Pat),
                    Rmap2 = xaf_disc_del_pat_vars(Pat, Rmap),
                    Rest = al_cdr(al_at(Cnd, 1)),
                    case ((xaf_sym_low(xaf_item_node(al_car(Rest))) =:= ":when") andalso
                        al_pairp(al_cdr(Rest)) andalso
                        al_pairp(al_cdr(al_cdr(Rest)))) of
                        true ->
                            {values, G2, U1, Gc1} = xaf_disc_alpha_node(xaf_item_node(al_car(al_cdr(Rest))), Rmap2, UsedOrig, Gcnt),
                            {values, Bd2, U2, Gc2} = xaf_disc_alpha_items(al_cdr(al_cdr(Rest)), Rmap2, U1, Gc1, nil),
                            Nc = xaf_mk_list_node(
                                [xaf_mk_item(nil, Pat2, "") | [xaf_mk_sym_item(":when") | al_cons(xaf_mk_item(nil, G2, ""), Bd2)]],
                                nil
                            ),
                            xaf_disc_alpha_match_cls(al_cdr(Cls), Rmap, U2, Gc2, al_cons(xaf_mk_item(nil, Nc, ""), Acc));
                        false ->
                            {values, Bd2_1, U1_1, Gc1_1} = xaf_disc_alpha_items(Rest, Rmap2, UsedOrig, Gcnt, nil),
                            Nc_1 = xaf_mk_list_node(al_cons(xaf_mk_item(nil, Pat2, ""), Bd2_1), nil),
                            xaf_disc_alpha_match_cls(al_cdr(Cls), Rmap, U1_1, Gc1_1, al_cons(xaf_mk_item(nil, Nc_1, ""), Acc))
                    end;
                false ->
                    xaf_disc_alpha_match_cls(
                        al_cdr(Cls),
                        Rmap,
                        UsedOrig,
                        Gcnt,
                        al_cons(xaf_mk_item(nil, xaf_disc_strip_spans(Cnd), ""), Acc)
                    )
            end
    end.

%% Normalize local binders to canonical `vN#` names so structurally identical expressions cluster together.
xaf_disc_alpha_node(Nd, Rmap, UsedOrig, Gcnt) ->
    K = al_at(Nd, 0),
    case (K =:= atom) of
        true -> case (al_truthy(xaf_is_sym_node(Nd)) andalso maps:is_key(al_at(Nd, 2), Rmap)) of
            true ->
                Gs = maps:get(al_at(Nd, 2), Rmap, nil),
                {values, al_vec([atom, Gs, Gs, -1, -1, -1, true]), UsedOrig, Gcnt};
            false -> {values, al_vec([atom, al_at(Nd, 1), al_at(Nd, 2), -1, -1, -1, al_at(Nd, 6)]), UsedOrig, Gcnt}
        end;
        false -> case (K =:= quote) of
            true -> {values, xaf_disc_strip_spans(Nd), UsedOrig, Gcnt};
            false -> case (K =:= list) of
                true -> Items = al_at(Nd, 1),
                case (Items =:= nil orelse Items =:= []) of
                    true -> {values, xaf_mk_list_node(nil, nil), UsedOrig, Gcnt};
                    false ->
                        Hn = xaf_sym_low(xaf_item_node(al_car(Items))),
                        case (Hn =:= "quote") of
                            true -> {values, xaf_disc_strip_spans(Nd), UsedOrig, Gcnt};
                            false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                (xaf_list_len(Items) >= 3) andalso
                                (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                true -> {values, B2, R2, U1, G1} = xaf_disc_alpha_let_bnds(
                                    al_at(xaf_item_node(al_car(al_cdr(Items))), 1),
                                    Rmap,
                                    Rmap,
                                    UsedOrig,
                                    Gcnt,
                                    (Hn =:= "let*"),
                                    nil
                                ),
                                {values, Bd2, U2, G2} = xaf_disc_alpha_items(al_cdr(al_cdr(Items)), R2, U1, G1, nil),
                                {values, xaf_mk_list_node(
    [xaf_mk_item(nil, xaf_disc_strip_spans(xaf_item_node(al_car(Items))), "") | al_cons(xaf_mk_item(nil, xaf_mk_list_node(B2, nil), ""), Bd2)],
    nil
), U2, G2};
                                false -> case ((Hn =:= "lambda") andalso
                                    (xaf_list_len(Items) >= 3) andalso
                                    (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                    true -> {values, Ps2, Rmap2, U1_1, G1_1} = xaf_disc_alpha_params(al_at(xaf_item_node(al_car(al_cdr(Items))), 1), Rmap, UsedOrig, Gcnt, nil),
                                    {values, Lhdr, Lbody} = xaf_skip_lambda_header(al_cdr(al_cdr(Items))),
                                    Lhdr2 = xaf_disc_strip_spans_items(Lhdr, nil),
                                    {values, Bd2_1, U2_1, G2_1} = xaf_disc_alpha_items(Lbody, Rmap2, U1_1, G1_1, nil),
                                    {values, xaf_mk_list_node(
    [xaf_mk_item(nil, xaf_disc_strip_spans(xaf_item_node(al_car(Items))), "") | al_cons(xaf_mk_item(nil, Ps2, ""), xaf_append(Lhdr2, Bd2_1))],
    nil
), U2_1, G2_1};
                                    false -> case (((Hn =:= "mv-let") orelse (Hn =:= "bind")) andalso
                                        (xaf_list_len(Items) >= 4) andalso
                                        (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                        true -> {values, P2, U1_2, G1_2} = xaf_disc_alpha_node(xaf_item_node(al_nth(2, Items)), Rmap, UsedOrig, Gcnt),
                                        {values, Vs2, Rmap2_1, U2_2, G2_2} = xaf_disc_alpha_params(al_at(xaf_item_node(al_car(al_cdr(Items))), 1), Rmap, U1_2, G1_2, nil),
                                        {values, Bd2_2, U3, G3} = xaf_disc_alpha_items(al_cdr(al_cdr(al_cdr(Items))), Rmap2_1, U2_2, G2_2, nil),
                                        {values, xaf_mk_list_node(
    [xaf_mk_item(nil, xaf_disc_strip_spans(xaf_item_node(al_car(Items))), "") | [xaf_mk_item(nil, Vs2, "") | al_cons(xaf_mk_item(nil, P2, ""), Bd2_2)]],
    nil
), U3, G3};
                                        false -> case ((Hn =:= "case") andalso (xaf_list_len(Items) >= 2)) of
                                            true -> {values, K2, U1_3, G1_3} = xaf_disc_alpha_node(xaf_item_node(al_car(al_cdr(Items))), Rmap, UsedOrig, Gcnt),
                                            {values, C2, U2_3, G2_3} = xaf_disc_alpha_case_cls(al_cdr(al_cdr(Items)), Rmap, U1_3, G1_3, nil),
                                            {values, xaf_mk_list_node(
    [xaf_mk_item(nil, xaf_disc_strip_spans(xaf_item_node(al_car(Items))), "") | al_cons(xaf_mk_item(nil, K2, ""), C2)],
    nil
), U2_3, G2_3};
                                            false -> case ((Hn =:= "match") andalso (xaf_list_len(Items) >= 2)) of
                                                true -> {values, S2, U1_4, G1_4} = xaf_disc_alpha_node(xaf_item_node(al_car(al_cdr(Items))), Rmap, UsedOrig, Gcnt),
                                                {values, C2_1, U2_4, G2_4} = xaf_disc_alpha_match_cls(al_cdr(al_cdr(Items)), Rmap, U1_4, G1_4, nil),
                                                {values, xaf_mk_list_node(
    [xaf_mk_item(nil, xaf_disc_strip_spans(xaf_item_node(al_car(Items))), "") | al_cons(xaf_mk_item(nil, S2, ""), C2_1)],
    nil
), U2_4, G2_4};
                                                false -> case (Hn =:= "recv-match") of
                                                    true -> {values, C2_2, U1_5, G1_5} = xaf_disc_alpha_match_cls(al_cdr(Items), Rmap, UsedOrig, Gcnt, nil),
                                                    {values, xaf_mk_list_node(
    al_cons(xaf_mk_item(nil, xaf_disc_strip_spans(xaf_item_node(al_car(Items))), ""), C2_2),
    nil
), U1_5, G1_5};
                                                    false -> {values, Xs2, U1_6, G1_6} = xaf_disc_alpha_items(Items, Rmap, UsedOrig, Gcnt, nil),
                                                    {values, xaf_mk_list_node(Xs2, nil), U1_6, G1_6}
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                end;
                false -> {values, xaf_disc_strip_spans(Nd), UsedOrig, Gcnt}
            end
        end
    end.

%% Entry point for alpha-normalizing a candidate site (optionally renaming lambda/bind parameters in scoped mode).
xaf_disc_alpha_norm(Nd, ScopedP) ->
    {values, Nd2, U, G} = xaf_disc_alpha_node(
        Nd,
        case al_truthy(ScopedP) of
            true -> al_put(#{}, 'scoped-binders', true);
            false -> #{}
        end,
        #{},
        0
    ),
    Nd2.

%% Push reversed items as `'enter` frames onto the discovery DFS stack in source order.
xaf_disc_push_rev_frames(Ritems, Bound, Fctx, Stk) ->
    case (Ritems =:= nil orelse Ritems =:= []) of
        true -> Stk;
        false ->
            xaf_disc_push_rev_frames(
                al_cdr(Ritems),
                Bound,
                Fctx,
                al_cons(al_vec([enter, xaf_item_node(al_car(Ritems)), Bound, Fctx]), Stk)
            )
    end.

%% Schedule a list of expression items for left-to-right preorder DFS site extraction.
xaf_disc_push_items(Items, Bound, Fctx, Stk) ->
    xaf_disc_push_rev_frames(lists:reverse(Items), Bound, Fctx, Stk).

%% Collect `(rhs . eval-bound)` pairs and the body scope for `let`/`let*`/`par-let` during site extraction.
xaf_disc_prep_let_bnds(Bitems, EvalBound, CurBound, SeqP, Acc) ->
    case (Bitems =:= nil orelse Bitems =:= []) of
        true -> {values, lists:reverse(Acc), CurBound};
        false ->
            Bnd = xaf_item_node(al_car(Bitems)),
            case ((al_at(Bnd, 0) =:= list) andalso (xaf_list_len(al_at(Bnd, 1)) =:= 2)) of
                true ->
                    LhsIt = al_car(al_at(Bnd, 1)),
                    RhsNd = xaf_item_node(al_car(al_cdr(al_at(Bnd, 1)))),
                    Nm = xaf_bnd_lhs_sym(Bnd),
                    Tag = case al_truthy(xaf_lhs_is_uniq_p(xaf_item_node(LhsIt), CurBound)) of
                        true -> uniq;
                        false -> true
                    end,
                    Eb = case al_truthy(SeqP) of
                        true -> CurBound;
                        false -> EvalBound
                    end,
                    Nb = case (Nm =:= nil orelse Nm =:= []) of
                        true -> CurBound;
                        false -> al_put(CurBound, Nm, Tag)
                    end,
                    xaf_disc_prep_let_bnds(al_cdr(Bitems), EvalBound, Nb, SeqP, al_cons(al_cons(RhsNd, Eb), Acc));
                false -> xaf_disc_prep_let_bnds(al_cdr(Bitems), EvalBound, CurBound, SeqP, Acc)
            end
    end.

%% Push reversed `(node . bound)` pairs onto the discovery DFS stack.
xaf_disc_push_pairs_rev(Rpairs, Fctx, Stk) ->
    case (Rpairs =:= nil orelse Rpairs =:= []) of
        true -> Stk;
        false ->
            P = al_car(Rpairs),
            xaf_disc_push_pairs_rev(
                al_cdr(Rpairs),
                Fctx,
                al_cons(al_vec([enter, al_car(P), al_cdr(P), Fctx]), Stk)
            )
    end.

%% Schedule `case` clause body expressions onto the discovery DFS stack.
xaf_disc_push_case_cls(Rcls, Bound, Fctx, Stk) ->
    case (Rcls =:= nil orelse Rcls =:= []) of
        true -> Stk;
        false ->
            Cnd = xaf_item_node(al_car(Rcls)),
            case ((al_at(Cnd, 0) =:= list) andalso al_pairp(al_at(Cnd, 1))) of
                true ->
                    xaf_disc_push_case_cls(
                        al_cdr(Rcls),
                        Bound,
                        Fctx,
                        xaf_disc_push_items(al_cdr(al_at(Cnd, 1)), Bound, Fctx, Stk)
                    );
                false -> xaf_disc_push_case_cls(al_cdr(Rcls), Bound, Fctx, Stk)
            end
    end.

%% Schedule `match`/`recv-match` clause guards and bodies with pattern variables bound.
xaf_disc_push_match_cls(Rcls, Bound, Fctx, Stk) ->
    case (Rcls =:= nil orelse Rcls =:= []) of
        true -> Stk;
        false ->
            Cnd = xaf_item_node(al_car(Rcls)),
            case ((al_at(Cnd, 0) =:= list) andalso
                al_pairp(al_at(Cnd, 1)) andalso
                al_pairp(al_cdr(al_at(Cnd, 1)))) of
                true ->
                    PatNd = xaf_item_node(al_car(al_at(Cnd, 1))),
                    B1 = xaf_bind_pat_specials(PatNd, Bound),
                    B2 = xaf_bind_pat_vars(PatNd, B1),
                    Rest = al_cdr(al_at(Cnd, 1)),
                    case ((xaf_sym_low(xaf_item_node(al_car(Rest))) =:= ":when") andalso
                        al_pairp(al_cdr(Rest)) andalso
                        al_pairp(al_cdr(al_cdr(Rest)))) of
                        true ->
                            _Th1 = Stk,
                            _Th2 = xaf_disc_push_items(al_cdr(al_cdr(Rest)), B2, Fctx, _Th1),
                            _Th3 = al_cons(al_vec([enter, xaf_item_node(al_car(al_cdr(Rest))), B2, Fctx]), _Th2),
                            xaf_disc_push_match_cls(al_cdr(Rcls), Bound, Fctx, _Th3);
                        false -> xaf_disc_push_match_cls(al_cdr(Rcls), Bound, Fctx, xaf_disc_push_items(Rest, B2, Fctx, Stk))
                    end;
                false -> xaf_disc_push_match_cls(al_cdr(Rcls), Bound, Fctx, Stk)
            end
    end.

%% Schedule all test and body expressions of `cond` clauses onto the discovery DFS stack.
xaf_disc_push_cond_cls(Rcls, Bound, Fctx, Stk) ->
    case (Rcls =:= nil orelse Rcls =:= []) of
        true -> Stk;
        false ->
            Cnd = xaf_item_node(al_car(Rcls)),
            case (al_at(Cnd, 0) =:= list) of
                true ->
                    xaf_disc_push_cond_cls(
                        al_cdr(Rcls),
                        Bound,
                        Fctx,
                        xaf_disc_push_items(al_at(Cnd, 1), Bound, Fctx, Stk)
                    );
                false -> xaf_disc_push_cond_cls(al_cdr(Rcls), Bound, Fctx, Stk)
            end
    end.

%% ->> steps: the expander never macro-expands a symbol step head, so never record
%% the step node itself as a fold site; only its argument subtrees.
xaf_disc_push_thread_steps(Rsteps, Bound, Fctx, Stk) ->
    case (Rsteps =:= nil orelse Rsteps =:= []) of
        true -> Stk;
        false ->
            Snd = xaf_item_node(al_car(Rsteps)),
            case ((al_at(Snd, 0) =:= list) andalso
                al_pairp(al_at(Snd, 1)) andalso
                al_truthy(xaf_is_sym_node(xaf_item_node(al_car(al_at(Snd, 1)))))) of
                true -> xaf_disc_push_thread_steps(
                    al_cdr(Rsteps),
                    Bound,
                    Fctx,
                    xaf_disc_push_items(al_cdr(al_at(Snd, 1)), Bound, Fctx, Stk)
                );
                false -> case (al_at(Snd, 0) =:= list) of
                    true -> xaf_disc_push_thread_steps(
                        al_cdr(Rsteps),
                        Bound,
                        Fctx,
                        al_cons(al_vec([enter, Snd, Bound, Fctx]), Stk)
                    );
                    false -> xaf_disc_push_thread_steps(al_cdr(Rsteps), Bound, Fctx, Stk)
                end
            end
    end.

%% Skip non-expression forms, quotes, contracts, defs, trait/impl declarations, and user/Tier-1 macros during discovery site extraction.
xaf_disc_skip_form_p(Hn, Bound) ->
    case (Hn =:= "quote") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Hn =:= "quasiquote") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Hn =:= "unquote") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (Hn =:= "unquote-splicing") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (Hn =:= "defmacro") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case (Hn =:= "__xa_vec_lit") of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case (Hn =:= "struct") of
                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                        _ ->
                                                            case (Hn =:= "defstruct") of
                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                _ ->
                                                                    case (Hn =:= "data") of
                                                                        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                        _ ->
                                                                            case (Hn =:= "export") of
                                                                                AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                _ ->
                                                                                    case (Hn =:= "import") of
                                                                                        AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                        _ ->
                                                                                            case (Hn =:= "extern-c") of
                                                                                                AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                _ ->
                                                                                                    case (Hn =:= "export-c") of
                                                                                                        AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                        _ ->
                                                                                                            case (Hn =:= "law") of
                                                                                                                AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                _ ->
                                                                                                                    case (Hn =:= "bidi-law") of
                                                                                                                        AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15;
                                                                                                                        _ ->
                                                                                                                            case (Hn =:= "verify-theorem") of
                                                                                                                                AlOr_16 when AlOr_16 =/= nil, AlOr_16 =/= false -> AlOr_16;
                                                                                                                                _ ->
                                                                                                                                    case (Hn =:= "requires") of
                                                                                                                                        AlOr_17 when AlOr_17 =/= nil, AlOr_17 =/= false -> AlOr_17;
                                                                                                                                        _ ->
                                                                                                                                            case (Hn =:= "ensures") of
                                                                                                                                                AlOr_18 when AlOr_18 =/= nil, AlOr_18 =/= false -> AlOr_18;
                                                                                                                                                _ ->
                                                                                                                                                    case (Hn =:= "decreases") of
                                                                                                                                                        AlOr_19 when AlOr_19 =/= nil, AlOr_19 =/= false -> AlOr_19;
                                                                                                                                                        _ ->
                                                                                                                                                            case (Hn =:= "invariant") of
                                                                                                                                                                AlOr_20 when AlOr_20 =/= nil, AlOr_20 =/= false -> AlOr_20;
                                                                                                                                                                _ ->
                                                                                                                                                                    case (Hn =:= "def") of
                                                                                                                                                                        AlOr_21 when AlOr_21 =/= nil, AlOr_21 =/= false -> AlOr_21;
                                                                                                                                                                        _ ->
                                                                                                                                                                            case (Hn =:= "defun") of
                                                                                                                                                                                AlOr_22 when AlOr_22 =/= nil, AlOr_22 =/= false -> AlOr_22;
                                                                                                                                                                                _ ->
                                                                                                                                                                                    case (Hn =:= "def-") of
                                                                                                                                                                                        AlOr_23 when AlOr_23 =/= nil, AlOr_23 =/= false -> AlOr_23;
                                                                                                                                                                                        _ ->
                                                                                                                                                                                            case (Hn =:= "defun-local") of
                                                                                                                                                                                                AlOr_24 when AlOr_24 =/= nil, AlOr_24 =/= false -> AlOr_24;
                                                                                                                                                                                                _ ->
                                                                                                                                                                                                    case case al_truthy(xaf_trait_impl_head_p(Hn)) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            al_null(maps:get(Hn, Bound, nil));
                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                    end of
                                                                                                                                                                                                        AlOr_25 when AlOr_25 =/= nil, AlOr_25 =/= false -> AlOr_25;
                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                            case xaf_is_user_mac_p(Hn, Bound) of
                                                                                                                                                                                                                AlOr_26 when AlOr_26 =/= nil, AlOr_26 =/= false -> AlOr_26;
                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                    xaf_is_t1_active_head_p(Hn, Bound)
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
                    end
            end
    end.

%% Explicit-stack DFS over expressions inside a file.
%% Records raw sites #(file-idx in-id nd bound fctx fn-has-cmts file-has-int) in sites-rev and out-id in out-map[in-id].
xaf_disc_walk_loop(Stk, FileIdx, FnHasCmts, FileHasInt, Seq, SitesRev, OutMap) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> {values, Seq, SitesRev, OutMap};
        false ->
            Fr = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_at(Fr, 0),
            case (Tag =:= exit) of
                true ->
                    xaf_disc_walk_loop(
                        Rem,
                        FileIdx,
                        FnHasCmts,
                        FileHasInt,
                        Seq,
                        SitesRev,
                        al_put(OutMap, al_at(Fr, 1), Seq)
                    );
                false ->
                    Nd = al_at(Fr, 1),
                    Bound = al_at(Fr, 2),
                    Fctx = al_at(Fr, 3),
                    K = al_at(Nd, 0),
                    case (not (K =:= list)) of
                        true -> xaf_disc_walk_loop(Rem, FileIdx, FnHasCmts, FileHasInt, Seq, SitesRev, OutMap);
                        false ->
                            Items = al_at(Nd, 1),
                            case (Items =:= nil orelse Items =:= []) of
                                true -> xaf_disc_walk_loop(Rem, FileIdx, FnHasCmts, FileHasInt, Seq, SitesRev, OutMap);
                                false ->
                                    Hd = xaf_item_node(al_car(Items)),
                                    Hn = xaf_sym_low(Hd),
                                    case al_truthy(xaf_disc_skip_form_p(Hn, Bound)) of
                                        true -> xaf_disc_walk_loop(Rem, FileIdx, FnHasCmts, FileHasInt, Seq, SitesRev, OutMap);
                                        false ->
                                            InId = al_wrap((Seq + 1)),
                                            RecOk = ((not (Hn =:= nil orelse Hn =:= [])) andalso (not al_truthy(xaf_t2_bad_tmpl_head_p(Hd)))),
                                            Sites2 = case al_truthy(RecOk) of
                                                true -> al_cons(al_vec([FileIdx, InId, Nd, Bound, Fctx, FnHasCmts, FileHasInt]), SitesRev);
                                                false -> SitesRev
                                            end,
                                            Rem1 = al_cons(al_vec([exit, InId]), Rem),
                                            Stk2 = case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                                (xaf_list_len(Items) >= 3) andalso
                                                (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                                true -> {values, RhsPairs, Nb} = xaf_disc_prep_let_bnds(
                                                    al_at(xaf_item_node(al_car(al_cdr(Items))), 1),
                                                    Bound,
                                                    Bound,
                                                    (Hn =:= "let*"),
                                                    nil
                                                ),
                                                S1 = xaf_disc_push_items(al_cdr(al_cdr(Items)), Nb, Fctx, Rem1),
                                                xaf_disc_push_pairs_rev(lists:reverse(RhsPairs), Fctx, S1);
                                                false -> case (((Hn =:= "mv-let") orelse (Hn =:= "bind")) andalso
                                                    (xaf_list_len(Items) >= 4) andalso
                                                    (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                                    true -> B2 = xaf_bind_params_map(al_at(xaf_item_node(al_car(al_cdr(Items))), 1), Bound),
                                                    S1_1 = xaf_disc_push_items(al_cdr(al_cdr(al_cdr(Items))), B2, Fctx, Rem1),
                                                    al_cons(al_vec([enter, xaf_item_node(al_nth(2, Items)), Bound, Fctx]), S1_1);
                                                    false -> case ((Hn =:= "lambda") andalso
                                                        (xaf_list_len(Items) >= 3) andalso
                                                        al_truthy(xaf_param_spec_node_p(xaf_item_node(al_car(al_cdr(Items)))))) of
                                                        true -> B2_1 = xaf_bind_param_spec(xaf_item_node(al_car(al_cdr(Items))), Bound),
                                                        {values, _Lhdr, Lbody} = xaf_skip_lambda_header(al_cdr(al_cdr(Items))),
                                                        xaf_disc_push_items(Lbody, B2_1, Fctx, Rem1);
                                                        false -> case ((Hn =:= "case") andalso (xaf_list_len(Items) >= 2)) of
                                                            true -> S1_2 = xaf_disc_push_case_cls(lists:reverse(al_cdr(al_cdr(Items))), Bound, Fctx, Rem1),
                                                            al_cons(al_vec([enter, xaf_item_node(al_car(al_cdr(Items))), Bound, Fctx]), S1_2);
                                                            false -> case ((Hn =:= "match") andalso (xaf_list_len(Items) >= 2)) of
                                                                true -> S1_3 = xaf_disc_push_match_cls(lists:reverse(al_cdr(al_cdr(Items))), Bound, Fctx, Rem1),
                                                                al_cons(al_vec([enter, xaf_item_node(al_car(al_cdr(Items))), Bound, Fctx]), S1_3);
                                                                false -> case (Hn =:= "recv-match") of
                                                                    true -> xaf_disc_push_match_cls(lists:reverse(al_cdr(Items)), Bound, Fctx, Rem1);
                                                                    false -> case (Hn =:= "cond") of
                                                                        true -> xaf_disc_push_cond_cls(lists:reverse(al_cdr(Items)), Bound, Fctx, Rem1);
                                                                        false -> case ((Hn =:= "->>") andalso al_pairp(al_cdr(Items))) of
                                                                            true -> S1_4 = xaf_disc_push_thread_steps(lists:reverse(al_cdr(al_cdr(Items))), Bound, Fctx, Rem1),
                                                                            al_cons(al_vec([enter, xaf_item_node(al_car(al_cdr(Items))), Bound, Fctx]), S1_4);
                                                                            false -> xaf_disc_push_items(
                                                                                case (Hn =:= nil orelse Hn =:= []) of
                                                                                    true -> Items;
                                                                                    false -> al_cdr(Items)
                                                                                end,
                                                                                Bound,
                                                                                Fctx,
                                                                                Rem1
                                                                            )
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end,
                                            xaf_disc_walk_loop(Stk2, FileIdx, FnHasCmts, FileHasInt, InId, Sites2, OutMap)
                                    end
                            end
                    end
            end
    end.

%% Attach each site's DFS exit timestamp (`out-id`) for O(1) non-overlapping match skipping.
xaf_disc_finalize_sites(RawSites, OutMap, Acc) ->
    case (RawSites =:= nil orelse RawSites =:= []) of
        true -> Acc;
        false ->
            S = al_car(RawSites),
            InId = al_at(S, 1),
            OutId = maps:get(InId, OutMap, nil),
            xaf_disc_finalize_sites(
                al_cdr(RawSites),
                OutMap,
                al_cons(al_vec([
                    al_at(S, 0),
                    InId,
                    case (OutId =:= nil orelse OutId =:= []) of
                        true -> InId;
                        false -> OutId
                    end,
                    al_at(S, 2),
                    al_at(S, 3),
                    al_at(S, 4),
                    al_at(S, 5),
                    al_at(S, 6),
                    0
                ]), Acc)
            )
    end.

%% Collect every symbol occurring anywhere in a file so generated macro names never collide.
xaf_disc_collect_syms_loop(Stk, Used) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Used;
        false ->
            Nd = al_car(Stk),
            Rem = al_cdr(Stk),
            K = al_at(Nd, 0),
            case (K =:= atom) of
                true -> case al_truthy(xaf_is_sym_node(Nd)) of
                    true -> xaf_disc_collect_syms_loop(Rem, al_put(Used, al_at(Nd, 2), true));
                    false -> xaf_disc_collect_syms_loop(Rem, Used)
                end;
                false -> case (K =:= quote) of
                    true -> xaf_disc_collect_syms_loop(al_cons(xaf_item_node(al_at(Nd, 2)), Rem), Used);
                    false -> case ((K =:= list) orelse (K =:= vec)) of
                        true -> xaf_disc_collect_syms_loop(xaf_push_item_nodes(al_at(Nd, 1), Rem), Used);
                        false -> case (K =:= dot) of
                            true -> xaf_disc_collect_syms_loop(
                                xaf_push_item_nodes(al_at(Nd, 1), al_cons(xaf_item_node(al_at(Nd, 2)), Rem)),
                                Used
                            );
                            false -> xaf_disc_collect_syms_loop(Rem, Used)
                        end
                    end
                end
            end
    end.

%% Walk top-level definitions in a file, updating import fold contexts and extracting expression sites from function bodies.
xaf_disc_collect_top_forms(Items, Bound, Fctx, Mmods, Mexports, Aconf, FileIdx, Seq, SitesRev, OutMap) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, Seq, SitesRev, OutMap};
        false ->
            Nd = xaf_item_node(al_car(Items)),
            case ((al_at(Nd, 0) =:= list) andalso al_pairp(al_at(Nd, 1))) of
                true ->
                    Xs = al_at(Nd, 1),
                    Hn = xaf_sym_low(xaf_item_node(al_car(Xs))),
                    case (Hn =:= "import") of
                        true -> Fctx2 = xaf_apply_import_to_fctx(Nd, Fctx, Mmods, Mexports, Aconf),
                        B2 = al_put(Bound, "__xaf_fold_ctx__", Fctx2),
                        xaf_disc_collect_top_forms(
                            al_cdr(Items),
                            B2,
                            Fctx2,
                            Mmods,
                            Mexports,
                            Aconf,
                            FileIdx,
                            Seq,
                            SitesRev,
                            OutMap
                        );
                        false -> case (al_truthy(xaf_defun_head_p(Hn)) andalso
                            (xaf_list_len(Xs) >= 4) andalso
                            al_truthy(xaf_param_spec_node_p(xaf_item_node(al_nth(2, Xs))))) of
                            true -> HdrNd = xaf_item_node(al_car(al_cdr(Xs))),
                            PNd = xaf_item_node(al_nth(2, Xs)),
                            B1 = case (al_at(HdrNd, 0) =:= list) of
                                true -> al_put(Bound, "__xaf_fn_tparams__", xaf_type_hdr_tparams(HdrNd));
                                false -> Bound
                            end,
                            B2_1 = xaf_bind_param_spec(PNd, B1),
                            FnHasCmts = xaf_cst_has_cmts_p(Nd),
                            FnHasInt = xaf_has_internal_sym_loop([Nd]),
                            {values, Hdr, Rest1} = xaf_skip_defun_header(al_cdr(al_cdr(al_cdr(Xs)))),
                            {values, Ctrs, Body} = xaf_skip_defun_contracts(Rest1, nil),
                            Stk0 = xaf_disc_push_items(Body, B2_1, Fctx, nil),
                            {values, Seq2, Sites2, Om2} = xaf_disc_walk_loop(Stk0, FileIdx, FnHasCmts, FnHasInt, Seq, SitesRev, OutMap),
                            xaf_disc_collect_top_forms(
                                al_cdr(Items),
                                Bound,
                                Fctx,
                                Mmods,
                                Mexports,
                                Aconf,
                                FileIdx,
                                Seq2,
                                Sites2,
                                Om2
                            );
                            false -> xaf_disc_collect_top_forms(
                                al_cdr(Items),
                                Bound,
                                Fctx,
                                Mmods,
                                Mexports,
                                Aconf,
                                FileIdx,
                                Seq,
                                SitesRev,
                                OutMap
                            )
                        end
                    end;
                false ->
                    xaf_disc_collect_top_forms(
                        al_cdr(Items),
                        Bound,
                        Fctx,
                        Mmods,
                        Mexports,
                        Aconf,
                        FileIdx,
                        Seq,
                        SitesRev,
                        OutMap
                    )
            end
    end.

%% Parse all input files, extract expression sites with lexical contexts, and collect all used symbol names.
xaf_disc_parse_all_files(SrcPairs, FileIdx, AccSites, Used) ->
    case (SrcPairs =:= nil orelse SrcPairs =:= []) of
        true -> {values, true, lists:reverse(AccSites), Used};
        false ->
            Pair = al_car(SrcPairs),
            Path = al_car(Pair),
            Src = al_cdr(Pair),
            {values, Ok, Items, Trail} = xaf_parse_cst(Src),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, ("alien-fmt parse error in " ++ Path ++ ": " ++ Items), Used};
                false ->
                    HasUq = xaf_items_have_uq_or_imp_loop(Items, nil),
                    InitB = case al_truthy(HasUq) of
                        true -> al_put(#{}, "__xaf_uq_file__", true);
                        false -> #{}
                    end,
                    {values, B0, Mmods, Mexports} = xaf_collect_macros_with_mods(Items, InitB),
                    Fctx0 = xaf_build_fold_ctx_init(Items, nil, nil),
                    Aconf = xaf_collect_alias_conflicts(Items, Mmods, #{}),
                    B1 = al_put(al_put(al_put(al_put(B0, "__xaf_mmods__", Mmods), "__xaf_mexports__", Mexports), "__xaf_file_topdefs__", al_at(Fctx0, 2)), "__xaf_fold_ctx__", Fctx0),
                    U1 = xaf_put_str_list(
                        maps:keys(al_at(Fctx0, 2)),
                        xaf_put_str_list(maps:keys(al_at(Fctx0, 3)), xaf_put_str_list(maps:keys(Mmods), Used))
                    ),
                    U2 = xaf_disc_collect_syms_loop(xaf_push_item_nodes(Items, nil), U1),
                    {values, Seq, SitesRev, OutMap} = xaf_disc_collect_top_forms(Items, B1, Fctx0, Mmods, Mexports, Aconf, FileIdx, 0, nil, #{}),
                    Fsites = xaf_disc_finalize_sites(SitesRev, OutMap, nil),
                    Acc2 = xaf_rev_append(Fsites, AccSites),
                    xaf_disc_parse_all_files(al_cdr(SrcPairs), al_wrap((FileIdx + 1)), Acc2, U2)
            end
    end.

%% Produce the skeleton token for an atom (preserving gensyms, booleans, keywords, and optionally short literals).
xaf_disc_skel_atom(Nd, ExactLitP) ->
    Raw = al_at(Nd, 1),
    Low = al_at(Nd, 2),
    case al_truthy(xaf_is_gs_node_p(Nd)) of
        true -> Low;
        false -> case ((Low =:= "nil") orelse (Low =:= "t")) of
            true -> Low;
            false -> case ((al_len(Raw) > 0) andalso (al_at(Raw, 0) =:= 58)) of
                true -> Low;
                false -> case ((al_len(Raw) > 0) andalso (al_at(Raw, 0) =:= 34)) of
                    true -> case (al_truthy(ExactLitP) andalso (al_len(Raw) =< 18)) of
                        true -> Raw;
                        false -> "$S"
                    end;
                    false -> case al_truthy(xaf_atom_is_num_p(Raw)) of
                        true -> case al_truthy(ExactLitP) of
                            true -> Raw;
                            false -> "$N"
                        end;
                        false -> "_"
                    end
                end
            end
        end
    end.

%% Build the skeleton string for a `let`/`let*` binding header.
xaf_disc_skel_let_bnds(Bitems, D, ExactLitP, MaskRhsP, Acc) ->
    case (Bitems =:= nil orelse Bitems =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Bnd = xaf_item_node(al_car(Bitems)),
            S = case ((al_at(Bnd, 0) =:= list) andalso (xaf_list_len(al_at(Bnd, 1)) =:= 2)) of
                true ->
                    Lhs = xaf_item_node(al_car(al_at(Bnd, 1))),
                    Rhs = xaf_item_node(al_car(al_cdr(al_at(Bnd, 1)))),
                    Ls = case al_truthy(xaf_is_gs_node_p(Lhs)) of
                        true -> al_at(Lhs, 2);
                        false -> "_"
                    end,
                    Rs = case al_truthy(MaskRhsP) of
                        true -> "_";
                        false -> xaf_disc_skel(Rhs, al_wrap((D - 1)), ExactLitP)
                    end,
                    ("(" ++ Ls ++ " " ++ Rs ++ ")");
                false -> "_"
            end,
            Acc2 = case (Acc =:= nil orelse Acc =:= []) of
                true -> [S];
                false -> [S | al_cons(" ", Acc)]
            end,
            xaf_disc_skel_let_bnds(al_cdr(Bitems), D, ExactLitP, MaskRhsP, Acc2)
    end.

%% Build the skeleton string for `cond` clauses at a bounded depth.
xaf_disc_skel_cond_cls(Cls, D, ExactLitP, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Cnd = xaf_item_node(al_car(Cls)),
            S = case (al_at(Cnd, 0) =:= list) of
                true -> ("(" ++ xaf_disc_skel_items(al_at(Cnd, 1), al_wrap((D - 1)), ExactLitP, nil) ++ ")");
                false -> "_"
            end,
            Acc2 = case (Acc =:= nil orelse Acc =:= []) of
                true -> [S];
                false -> [S | al_cons(" ", Acc)]
            end,
            xaf_disc_skel_cond_cls(al_cdr(Cls), D, ExactLitP, Acc2)
    end.

%% Build the space-separated skeleton string for a sequence of CST items.
xaf_disc_skel_items(Items, D, ExactLitP, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            S = xaf_disc_skel(xaf_item_node(al_car(Items)), D, ExactLitP),
            Acc2 = case (Acc =:= nil orelse Acc =:= []) of
                true -> [S];
                false -> [S | al_cons(" ", Acc)]
            end,
            xaf_disc_skel_items(al_cdr(Items), D, ExactLitP, Acc2)
    end.

%% Compute a depth-bounded structural skeleton key to bucket potentially anti-unifiable sites.
xaf_disc_skel(Nd, D, ExactLitP) ->
    K = al_at(Nd, 0),
    case (D =< 0) of
        true -> case (K =:= atom) of
            true -> Low = al_at(Nd, 2),
            case (al_truthy(xaf_is_gs_node_p(Nd)) orelse (Low =:= "nil") orelse (Low =:= "t")) of
                true -> Low;
                false -> "_"
            end;
            false -> case ((K =:= quote) andalso (al_at(Nd, 1) =:= "'")) of
                true -> "'_";
                false -> "_"
            end
        end;
        false -> case (K =:= atom) of
            true -> xaf_disc_skel_atom(Nd, ExactLitP);
            false -> case (K =:= quote) of
                true -> case (al_at(Nd, 1) =:= "'") of
                    true ->
                        In = xaf_item_node(al_at(Nd, 2)),
                        case ((al_at(In, 0) =:= atom) andalso (al_truthy(ExactLitP) orelse (D >= 2))) of
                            true -> ("'" ++ al_at(In, 1));
                            false -> "'_"
                        end;
                    false -> "_"
                end;
                false -> case (K =:= list) of
                    true -> Items = al_at(Nd, 1),
                    case (Items =:= nil orelse Items =:= []) of
                        true -> "()";
                        false ->
                            Hd = xaf_item_node(al_car(Items)),
                            Hn = xaf_sym_low(Hd),
                            case (Hn =:= "quote") of
                                true -> case ((xaf_list_len(Items) =:= 2) andalso (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= atom)) of
                                    true -> ("'" ++ al_at(xaf_item_node(al_car(al_cdr(Items))), 1));
                                    false -> "'_"
                                end;
                                false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                    (xaf_list_len(Items) >= 3) andalso
                                    (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                    true -> Bs = xaf_disc_skel_let_bnds(al_at(xaf_item_node(al_car(al_cdr(Items))), 1), D, ExactLitP, nil, nil),
                                    Bds = xaf_disc_skel_items(al_cdr(al_cdr(Items)), al_wrap((D - 1)), ExactLitP, nil),
                                    ("(" ++ Hn ++ " (" ++ Bs ++ ") " ++ Bds ++ ")");
                                    false -> case ((Hn =:= "cond") andalso al_pairp(al_cdr(Items))) of
                                        true -> ("(cond " ++ xaf_disc_skel_cond_cls(al_cdr(Items), D, ExactLitP, nil) ++ ")");
                                        false -> Hs = case (Hn =:= nil orelse Hn =:= []) of
                                            true -> xaf_disc_skel(Hd, al_wrap((D - 1)), ExactLitP);
                                            false -> al_at(Hd, 1)
                                        end,
                                        As = case al_null(al_cdr(Items)) of
                                            true -> "";
                                            false -> (" " ++ xaf_disc_skel_items(al_cdr(Items), al_wrap((D - 1)), ExactLitP, nil))
                                        end,
                                        ("(" ++ Hs ++ As ++ ")")
                                    end
                                end
                            end
                    end;
                    false -> "_"
                end
            end
        end
    end.

%% Coarse skeleton focusing on let-body or first-child/if-guard shape.
xaf_disc_skel_coarse(Nd) ->
    Items = al_at(Nd, 1),
    Hd = xaf_item_node(al_car(Items)),
    Hn = xaf_sym_low(Hd),
    N = xaf_list_len(Items),
    case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
        (N >= 3) andalso
        (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
        true -> Bs = xaf_disc_skel_let_bnds(al_at(xaf_item_node(al_car(al_cdr(Items))), 1), 1, nil, true, nil),
        Bds = xaf_disc_skel_items(al_cdr(al_cdr(Items)), 2, nil, nil),
        ("1:(" ++ Hn ++ " (" ++ Bs ++ ") " ++ Bds ++ ")");
        false -> case ((Hn =:= "if") andalso (N =:= 4)) of
            true -> Ts = xaf_disc_skel(xaf_item_node(al_car(al_cdr(Items))), 1, nil),
            S1 = xaf_disc_skel(xaf_item_node(al_nth(2, Items)), 0, nil),
            S2 = xaf_disc_skel(xaf_item_node(al_nth(3, Items)), 0, nil),
            ("1:(if " ++ Ts ++ " " ++ S1 ++ " " ++ S2 ++ ")");
            false -> case (N >= 2) of
                true -> A0 = xaf_disc_skel(xaf_item_node(al_car(al_cdr(Items))), 1, nil),
                ("1:(" ++ al_at(Hd, 1) ++ "/" ++ al_str(N) ++ " " ++ A0 ++ ")");
                false -> nil
            end
        end
    end.

%% Compute an extra shallow skeleton key capturing `let`/`let*` shape and `if`-with-nil/t idioms.
xaf_disc_skel_extra(Nd) ->
    Items = al_at(Nd, 1),
    Hd = xaf_item_node(al_car(Items)),
    Hn = xaf_sym_low(Hd),
    N = xaf_list_len(Items),
    case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
        (N >= 3) andalso
        (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
        true -> Bs = xaf_disc_skel_let_bnds(al_at(xaf_item_node(al_car(al_cdr(Items))), 1), 1, nil, true, nil),
        Bds = xaf_disc_skel_items(al_cdr(al_cdr(Items)), 1, nil, nil),
        ("4:(" ++ Hn ++ " (" ++ Bs ++ ") " ++ Bds ++ ")");
        false -> case ((Hn =:= "if") andalso (N =:= 4)) of
            true -> S1 = xaf_disc_skel(xaf_item_node(al_nth(2, Items)), 0, nil),
            S2 = xaf_disc_skel(xaf_item_node(al_nth(3, Items)), 0, nil),
            case ((S1 =:= "nil") orelse (S2 =:= "nil") orelse (S1 =:= "t") orelse (S2 =:= "t")) of
                true -> ("4:(if _ " ++ S1 ++ " " ++ S2 ++ ")");
                false -> nil
            end;
            false -> nil
        end
    end.

%% Repeated-arg equality-class key for lists with 2..6 args (catches (* e e) etc.).
%% Find the earliest index of a structurally equal argument to assign repetition equivalence classes.
xaf_disc_find_eq_arg(Nd, Seen, Idx) ->
    case (Seen =:= nil orelse Seen =:= []) of
        true -> -1;
        false -> case al_truthy(xaf_node_struct_eq(Nd, al_car(Seen))) of
            true -> Idx;
            false -> xaf_disc_find_eq_arg(Nd, al_cdr(Seen), al_wrap((Idx + 1)))
        end
    end.

%% Encode repeated-argument positions (e.g., `0,0`) for calls with 2-6 arguments, or nil if none repeat.
xaf_disc_rep_classes(Args, Seen, NextC, HasDup, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true ->
            case al_truthy(HasDup) of
                true -> bytes_concat(lists:reverse(Acc));
                false -> nil
            end;
        false ->
            Nd = xaf_item_node(al_car(Args)),
            Found = xaf_disc_find_eq_arg(Nd, Seen, 0),
            Sep = case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> ","
            end,
            case (Found >= 0) of
                true -> xaf_disc_rep_classes(al_cdr(Args), Seen, NextC, true, al_cons((Sep ++ al_str(Found)), Acc));
                false ->
                    xaf_disc_rep_classes(
                        al_cdr(Args),
                        xaf_append(Seen, [Nd]),
                        al_wrap((NextC + 1)),
                        HasDup,
                        al_cons((Sep ++ al_str(NextC)), Acc)
                    )
            end
    end.

%% Build a repeated-argument bucket key (catching patterns like `(* e e)` across distinct subtrees).
xaf_disc_skel_rep(Nd) ->
    Items = al_at(Nd, 1),
    N = xaf_list_len(Items),
    case ((N >= 3) andalso (N =< 7)) of
        true ->
            Cls = xaf_disc_rep_classes(al_cdr(Items), nil, 0, nil, nil),
            case (Cls =:= nil orelse Cls =:= []) of
                true -> nil;
                false -> ("R:" ++ al_at(xaf_item_node(al_car(Items)), 1) ++ "/" ++ al_str(N) ++ ":" ++ Cls)
            end;
        false -> nil
    end.

%% Insert an expression instance into a skeleton bucket while preserving first-seen key order.
xaf_disc_add_bucket(Bmap, Bkeys, Key, Inst) ->
    case (Key =:= nil orelse Key =:= []) of
        true -> {values, Bmap, Bkeys};
        false -> case maps:is_key(Key, Bmap) of
            true -> {values, al_put(Bmap, Key, al_cons(Inst, maps:get(Key, Bmap, nil))), Bkeys};
            false -> {values, al_put(Bmap, Key, [Inst]), al_cons(Key, Bkeys)}
        end
    end.

%% Build a `head#arity` index key to narrow whole-program match counting to compatible sites.
xaf_disc_head_arity_key(Nd) ->
    Items = al_at(Nd, 1),
    Hn = xaf_sym_low(xaf_item_node(al_car(Items))),
    (Hn ++ "#" ++ al_str(xaf_list_len(Items))).

%% Reverse each accumulated candidate-site list into source order and prepend its count for O(1) bucket pruning during discovery.
xaf_disc_finalize_site_idx(Ks, SiteIdx) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> SiteIdx;
        false ->
            K = al_car(Ks),
            Rs = maps:get(K, SiteIdx, nil),
            Fs = lists:reverse(Rs),
            xaf_disc_finalize_site_idx(al_cdr(Ks), al_put(SiteIdx, K, al_cons(xaf_list_len(Fs), Fs)))
    end.

%% Secondary exact index key for sites whose child-1 is a non-empty list with symbol head or an atom.
xaf_disc_site_subkey(Hak, Nd) ->
    Its = al_at(Nd, 1),
    case (not al_pairp(al_cdr(Its))) of
        true -> nil;
        false ->
            C1 = xaf_item_node(al_car(al_cdr(Its))),
            K = al_at(C1, 0),
            case (K =:= atom) of
                true -> (Hak ++ ":A:" ++ al_at(C1, 2));
                false -> case ((K =:= list) andalso al_pairp(al_at(C1, 1))) of
                    true -> Hd = xaf_item_node(al_car(al_at(C1, 1))),
                    case al_truthy(xaf_is_sym_node(Hd)) of
                        true -> (Hak ++ ":L:" ++ al_str(xaf_list_len(al_at(C1, 1))) ++ ":" ++ al_at(Hd, 2));
                        false -> nil
                    end;
                    false -> nil
                end
            end
    end.

%% Index extracted sites by `head#arity` and assign medium-sized sites to multi-depth skeleton buckets.
xaf_disc_index_sites(Sites, ScopedP, SiteIdx, Bmap, Bkeys) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> {values, xaf_disc_finalize_site_idx(maps:keys(SiteIdx), SiteIdx), Bmap, lists:reverse(Bkeys)};
        false ->
            S = al_car(Sites),
            Nd = al_at(S, 3),
            Bound = al_at(S, 4),
            Fctx = al_at(S, 5),
            Sz = xaf_disc_node_count_capped(Nd, 81),
            S2 = case (Sz =< 80) of
                true -> al_vec([al_at(S, 0), al_at(S, 1), al_at(S, 2), Nd, Bound, Fctx, al_at(S, 6), al_at(S, 7), Sz]);
                false -> S
            end,
            Hak = xaf_disc_head_arity_key(Nd),
            SiteIdx1 = al_put(SiteIdx, Hak, al_cons(S2, al_map_get_or(SiteIdx, Hak, nil))),
            Subk = xaf_disc_site_subkey(Hak, Nd),
            SiteIdx2 = case (Subk =:= nil orelse Subk =:= []) of
                true -> SiteIdx1;
                false -> al_put(SiteIdx1, Subk, al_cons(S2, al_map_get_or(SiteIdx1, Subk, nil)))
            end,
            case ((Sz < 5) orelse (Sz > 80)) of
                true -> xaf_disc_index_sites(al_cdr(Sites), ScopedP, SiteIdx2, Bmap, Bkeys);
                false ->
                    Anorm = xaf_disc_alpha_norm(Nd, ScopedP),
                    Inst = al_vec([Anorm, Bound, Fctx]),
                    K1 = xaf_disc_skel_coarse(Anorm),
                    K2 = ("2:" ++ xaf_disc_skel(Anorm, 2, nil)),
                    K3 = ("3:" ++ xaf_disc_skel(Anorm, 3, true)),
                    K4 = xaf_disc_skel_extra(Anorm),
                    Kr = xaf_disc_skel_rep(Anorm),
                    {values, Bm1, Bk1} = xaf_disc_add_bucket(Bmap, Bkeys, K1, Inst),
                    {values, Bm2, Bk2} = xaf_disc_add_bucket(Bm1, Bk1, K2, Inst),
                    {values, Bm3, Bk3} = xaf_disc_add_bucket(Bm2, Bk2, K3, Inst),
                    {values, Bm4, Bk4} = xaf_disc_add_bucket(Bm3, Bk3, K4, Inst),
                    {values, Bm5, Bk5} = xaf_disc_add_bucket(Bm4, Bk4, Kr, Inst),
                    xaf_disc_index_sites(al_cdr(Sites), ScopedP, SiteIdx2, Bm5, Bk5)
            end
    end.

%% Compare two item lists for exact raw-text and structure equality during LGG computation.
xaf_disc_exact_eq_list(Xs, Ys) ->
    case ((Xs =:= nil orelse Xs =:= []) andalso (Ys =:= nil orelse Ys =:= [])) of
        true -> true;
        false -> case ((Xs =:= nil orelse Xs =:= []) orelse (Ys =:= nil orelse Ys =:= [])) of
            true -> nil;
            false -> case al_truthy(xaf_disc_exact_eq(xaf_item_node(al_car(Xs)), xaf_item_node(al_car(Ys)))) of
                true -> xaf_disc_exact_eq_list(al_cdr(Xs), al_cdr(Ys));
                false -> nil
            end
        end
    end.

%% Compare two CST nodes for exact raw-text and tag equality (stricter than case-insensitive structural equality).
xaf_disc_exact_eq(A, B) ->
    Ka = al_at(A, 0),
    Kb = al_at(B, 0),
    case (not (Ka =:= Kb)) of
        true -> nil;
        false -> case (Ka =:= atom) of
            true -> ((xaf_is_sym_node(A) =:= xaf_is_sym_node(B)) andalso (al_at(A, 1) =:= al_at(B, 1)));
            false -> case (Ka =:= quote) of
                true -> case (al_at(A, 1) =:= al_at(B, 1)) of
                    true ->
                        xaf_disc_exact_eq(xaf_item_node(al_at(A, 2)), xaf_item_node(al_at(B, 2)));
                    false -> nil
                end;
                false -> case ((Ka =:= list) orelse (Ka =:= vec)) of
                    true -> xaf_disc_exact_eq_list(al_at(A, 1), al_at(B, 1));
                    false -> case (Ka =:= dot) of
                        true -> case al_truthy(xaf_disc_exact_eq_list(al_at(A, 1), al_at(B, 1))) of
                            true ->
                                xaf_disc_exact_eq(xaf_item_node(al_at(A, 2)), xaf_item_node(al_at(B, 2)));
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Check whether a generalized LGG node is a placeholder `hole`.
xaf_disc_is_hole_p(Nd) ->
    (al_at(Nd, 0) =:= hole).

%% Identify AST nodes (vectors, dotted pairs, quotes/unquotes) that cannot appear literally inside a template.
xaf_disc_non_tmpl_node_p(Nd) ->
    K = al_at(Nd, 0),
    case (K =:= vec) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (K =:= dot) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xaf_is_any_qq_p(Nd) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xaf_is_unq_splice_p(Nd) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    ((not al_null(xaf_unq_inner(Nd))) orelse
                                        ((K =:= quote) andalso
                                            (not ((al_at(Nd, 1) =:= "'") andalso al_truthy(xaf_t2_quote_literal_ok_p(Nd))))))
                            end
                    end
            end
    end.

%% Sanitize a list of CST items by replacing non-template nodes with holes.
xaf_disc_sanitize_items(Items, Hcnt, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, lists:reverse(Acc), Hcnt};
        false ->
            {values, Nd2, Hc2} = xaf_disc_sanitize_init(xaf_item_node(al_car(Items)), Hcnt),
            xaf_disc_sanitize_items(al_cdr(Items), Hc2, al_cons(xaf_mk_item(nil, Nd2, ""), Acc))
    end.

%% Sanitize `let`/`let*` bindings before starting LGG folding, failing on non-template LHS nodes.
xaf_disc_sanitize_let_bnds(Bitems, Hcnt, Acc) ->
    case (Bitems =:= nil orelse Bitems =:= []) of
        true -> {values, true, lists:reverse(Acc), Hcnt};
        false ->
            Bnd = xaf_item_node(al_car(Bitems)),
            case ((al_at(Bnd, 0) =:= list) andalso (xaf_list_len(al_at(Bnd, 1)) =:= 2)) of
                true ->
                    Lhs = xaf_item_node(al_car(al_at(Bnd, 1))),
                    Rhs = xaf_item_node(al_car(al_cdr(al_at(Bnd, 1)))),
                    case al_truthy(xaf_disc_non_tmpl_node_p(Lhs)) of
                        true -> {values, nil, nil, Hcnt};
                        false ->
                            {values, Rhs2, Hc2} = xaf_disc_sanitize_init(Rhs, Hcnt),
                            Nb = xaf_mk_list_node([xaf_mk_item(nil, xaf_disc_strip_spans(Lhs), ""), xaf_mk_item(nil, Rhs2, "")], nil),
                            xaf_disc_sanitize_let_bnds(al_cdr(Bitems), Hc2, al_cons(xaf_mk_item(nil, Nb, ""), Acc))
                    end;
                false -> {values, nil, nil, Hcnt}
            end
    end.

%% Convert a bucket's first instance into an initial LGG template with non-template subtrees replaced by holes.
xaf_disc_sanitize_init(Nd, Hcnt) ->
    case al_truthy(xaf_disc_non_tmpl_node_p(Nd)) of
        true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
        false -> case (al_at(Nd, 0) =:= atom) of
            true -> {values, al_vec([atom, al_at(Nd, 1), al_at(Nd, 2), -1, -1, -1, al_at(Nd, 6)]), Hcnt};
            false -> case (al_at(Nd, 0) =:= quote) of
                true -> {values, xaf_disc_strip_spans(Nd), Hcnt};
                false -> case (al_at(Nd, 0) =:= list) of
                    true -> Items = al_at(Nd, 1),
                    case (Items =:= nil orelse Items =:= []) of
                        true -> {values, xaf_mk_list_node(nil, nil), Hcnt};
                        false ->
                            Hn = xaf_sym_low(xaf_item_node(al_car(Items))),
                            case (Hn =:= "quote") of
                                true -> case ((xaf_list_len(Items) =:= 2) andalso
                                    al_truthy(xaf_t2_quote_literal_ok_p(xaf_item_node(al_car(al_cdr(Items)))))) of
                                    true -> {values, xaf_disc_strip_spans(Nd), Hcnt};
                                    false -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))}
                                end;
                                false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                    (xaf_list_len(Items) >= 3) andalso
                                    (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                    true -> {values, Okb, B2, Hc1} = xaf_disc_sanitize_let_bnds(al_at(xaf_item_node(al_car(al_cdr(Items))), 1), Hcnt, nil),
                                    case (Okb =:= nil orelse Okb =:= []) of
                                        true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                        false ->
                                            {values, Bd2, Hc2} = xaf_disc_sanitize_items(al_cdr(al_cdr(Items)), Hc1, nil),
                                            {values, xaf_mk_list_node(
    [xaf_mk_item(nil, xaf_disc_strip_spans(xaf_item_node(al_car(Items))), "") | al_cons(xaf_mk_item(nil, xaf_mk_list_node(B2, nil), ""), Bd2)],
    nil
), Hc2}
                                    end;
                                    false -> {values, Xs2, Hc1_1} = xaf_disc_sanitize_items(Items, Hcnt, nil),
                                    {values, xaf_mk_list_node(Xs2, nil), Hc1_1}
                                end
                            end
                    end;
                    false -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))}
                end
            end
        end
    end.

%% Compute pairwise LGG across two equal-length item lists, aborting if holes exceed 16.
xaf_disc_lgg_items(Aitems, Bitems, Hcnt, Acc) ->
    case (Hcnt > 16) of
        true -> {values, nil, nil, Hcnt};
        false -> case ((Aitems =:= nil orelse Aitems =:= []) andalso (Bitems =:= nil orelse Bitems =:= [])) of
            true -> {values, true, lists:reverse(Acc), Hcnt};
            false -> case ((Aitems =:= nil orelse Aitems =:= []) orelse (Bitems =:= nil orelse Bitems =:= [])) of
                true -> {values, nil, nil, Hcnt};
                false -> {values, N2, Hc2} = xaf_disc_lgg_pair(xaf_item_node(al_car(Aitems)), xaf_item_node(al_car(Bitems)), Hcnt),
                case (Hc2 > 16) of
                    true -> {values, nil, nil, Hc2};
                    false -> xaf_disc_lgg_items(al_cdr(Aitems), al_cdr(Bitems), Hc2, al_cons(xaf_mk_item(nil, N2, ""), Acc))
                end
            end
        end
    end.

%% Compute pairwise LGG across `let`/`let*` bindings, requiring identical binder symbols on the LHS.
xaf_disc_lgg_let_bnds(Aitems, Bitems, Hcnt, Acc) ->
    case (Hcnt > 16) of
        true -> {values, nil, nil, Hcnt};
        false -> case ((Aitems =:= nil orelse Aitems =:= []) andalso (Bitems =:= nil orelse Bitems =:= [])) of
            true -> {values, true, lists:reverse(Acc), Hcnt};
            false -> case ((Aitems =:= nil orelse Aitems =:= []) orelse (Bitems =:= nil orelse Bitems =:= [])) of
                true -> {values, nil, nil, Hcnt};
                false -> Ab = xaf_item_node(al_car(Aitems)),
                Bb = xaf_item_node(al_car(Bitems)),
                case ((not (al_at(Ab, 0) =:= list)) orelse
                    (not (al_at(Bb, 0) =:= list)) orelse
                    (not (xaf_list_len(al_at(Ab, 1)) =:= 2)) orelse
                    (not (xaf_list_len(al_at(Bb, 1)) =:= 2))) of
                    true -> {values, nil, nil, Hcnt};
                    false ->
                        Alhs = xaf_item_node(al_car(al_at(Ab, 1))),
                        Arhs = xaf_item_node(al_car(al_cdr(al_at(Ab, 1)))),
                        Blhs = xaf_item_node(al_car(al_at(Bb, 1))),
                        Brhs = xaf_item_node(al_car(al_cdr(al_at(Bb, 1)))),
                        case (not ((al_at(Alhs, 0) =:= atom) andalso
                            (al_at(Blhs, 0) =:= atom) andalso
                            (xaf_is_sym_node(Alhs) =:= xaf_is_sym_node(Blhs)) andalso
                            (al_at(Alhs, 1) =:= al_at(Blhs, 1)))) of
                            true -> {values, nil, nil, Hcnt};
                            false ->
                                {values, Rhs2, Hc2} = xaf_disc_lgg_pair(Arhs, Brhs, Hcnt),
                                case (Hc2 > 16) of
                                    true -> {values, nil, nil, Hc2};
                                    false ->
                                        Nb = xaf_mk_list_node(
                                            [
                                                xaf_mk_item(nil, al_vec([atom, al_at(Alhs, 1), al_at(Alhs, 2), -1, -1, -1, al_at(Alhs, 6)]), ""),
                                                xaf_mk_item(nil, Rhs2, "")
                                            ],
                                            nil
                                        ),
                                        xaf_disc_lgg_let_bnds(al_cdr(Aitems), al_cdr(Bitems), Hc2, al_cons(xaf_mk_item(nil, Nb, ""), Acc))
                                end
                        end
                end
            end
        end
    end.

%% Compute pairwise LGG across `cond` clauses of matching length.
xaf_disc_lgg_cond_cls(Acls, Bcls, Hcnt, Acc) ->
    case (Hcnt > 16) of
        true -> {values, nil, nil, Hcnt};
        false -> case ((Acls =:= nil orelse Acls =:= []) andalso (Bcls =:= nil orelse Bcls =:= [])) of
            true -> {values, true, lists:reverse(Acc), Hcnt};
            false -> case ((Acls =:= nil orelse Acls =:= []) orelse (Bcls =:= nil orelse Bcls =:= [])) of
                true -> {values, nil, nil, Hcnt};
                false -> Ac = xaf_item_node(al_car(Acls)),
                Bc = xaf_item_node(al_car(Bcls)),
                case ((not (al_at(Ac, 0) =:= list)) orelse
                    (not (al_at(Bc, 0) =:= list)) orelse
                    (not (xaf_list_len(al_at(Ac, 1)) =:= xaf_list_len(al_at(Bc, 1))))) of
                    true -> {values, nil, nil, Hcnt};
                    false ->
                        {values, Okc, Xs2, Hc2} = xaf_disc_lgg_items(al_at(Ac, 1), al_at(Bc, 1), Hcnt, nil),
                        case (Okc =:= nil orelse Okc =:= []) of
                            true -> {values, nil, nil, Hc2};
                            false ->
                                xaf_disc_lgg_cond_cls(
                                    al_cdr(Acls),
                                    al_cdr(Bcls),
                                    Hc2,
                                    al_cons(xaf_mk_item(nil, xaf_mk_list_node(Xs2, nil), ""), Acc)
                                )
                        end
                end
            end
        end
    end.

%% Compute pairwise LGG across `case` clauses, requiring identical datum keys.
xaf_disc_lgg_case_cls(Acls, Bcls, Hcnt, Acc) ->
    case (Hcnt > 16) of
        true -> {values, nil, nil, Hcnt};
        false -> case ((Acls =:= nil orelse Acls =:= []) andalso (Bcls =:= nil orelse Bcls =:= [])) of
            true -> {values, true, lists:reverse(Acc), Hcnt};
            false -> case ((Acls =:= nil orelse Acls =:= []) orelse (Bcls =:= nil orelse Bcls =:= [])) of
                true -> {values, nil, nil, Hcnt};
                false -> Ac = xaf_item_node(al_car(Acls)),
                Bc = xaf_item_node(al_car(Bcls)),
                case ((not (al_at(Ac, 0) =:= list)) orelse
                    (not (al_at(Bc, 0) =:= list)) orelse
                    (not (xaf_list_len(al_at(Ac, 1)) =:= xaf_list_len(al_at(Bc, 1)))) orelse
                    al_null(al_at(Ac, 1)) orelse
                    (not al_truthy(xaf_disc_exact_eq(xaf_item_node(al_car(al_at(Ac, 1))), xaf_item_node(al_car(al_at(Bc, 1))))))) of
                    true -> {values, nil, nil, Hcnt};
                    false ->
                        {values, Okb, B2, Hc2} = xaf_disc_lgg_items(al_cdr(al_at(Ac, 1)), al_cdr(al_at(Bc, 1)), Hcnt, nil),
                        case (Okb =:= nil orelse Okb =:= []) of
                            true -> {values, nil, nil, Hc2};
                            false ->
                                Nc = xaf_mk_list_node(al_cons(al_car(al_at(Ac, 1)), B2), nil),
                                xaf_disc_lgg_case_cls(al_cdr(Acls), al_cdr(Bcls), Hc2, al_cons(xaf_mk_item(nil, Nc, ""), Acc))
                        end
                end
            end
        end
    end.

%% Compute Plotkin's least general generalization (anti-unification) of two AST nodes with a 16-hole cap.
xaf_disc_lgg_pair(A, B, Hcnt) ->
    case al_truthy(xaf_disc_is_hole_p(A)) of
        true -> {values, A, Hcnt};
        false -> case (al_truthy(xaf_disc_non_tmpl_node_p(A)) orelse al_truthy(xaf_disc_non_tmpl_node_p(B))) of
            true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
            false -> case (not (al_at(A, 0) =:= al_at(B, 0))) of
                true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                false -> case (al_at(A, 0) =:= atom) of
                    true -> case ((xaf_is_sym_node(A) =:= xaf_is_sym_node(B)) andalso (al_at(A, 1) =:= al_at(B, 1))) of
                        true -> {values, al_vec([atom, al_at(A, 1), al_at(A, 2), -1, -1, -1, al_at(A, 6)]), Hcnt};
                        false -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))}
                    end;
                    false -> case (al_at(A, 0) =:= quote) of
                        true -> case ((al_at(A, 1) =:= "'") andalso
                            (al_at(B, 1) =:= "'") andalso
                            al_truthy(xaf_t2_quote_literal_ok_p(A)) andalso
                            al_truthy(xaf_disc_exact_eq(A, B))) of
                            true -> {values, xaf_disc_strip_spans(A), Hcnt};
                            false -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))}
                        end;
                        false -> case (al_at(A, 0) =:= list) of
                            true -> Aitems = al_at(A, 1),
                            Bitems = al_at(B, 1),
                            case ((Aitems =:= nil orelse Aitems =:= []) andalso (Bitems =:= nil orelse Bitems =:= [])) of
                                true -> {values, xaf_mk_list_node(nil, nil), Hcnt};
                                false -> case ((Aitems =:= nil orelse Aitems =:= []) orelse
                                    (Bitems =:= nil orelse Bitems =:= []) orelse
                                    (not (xaf_list_len(Aitems) =:= xaf_list_len(Bitems)))) of
                                    true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                    false -> Ahd = xaf_item_node(al_car(Aitems)),
                                    Bhd = xaf_item_node(al_car(Bitems)),
                                    Ahn = xaf_sym_low(Ahd),
                                    Bhn = xaf_sym_low(Bhd),
                                    case ((Ahn =:= nil orelse Ahn =:= []) orelse
                                        (Bhn =:= nil orelse Bhn =:= []) orelse
                                        (not (al_at(Ahd, 1) =:= al_at(Bhd, 1)))) of
                                        true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                        false -> case (Ahn =:= "quote") of
                                            true -> case ((xaf_list_len(Aitems) =:= 2) andalso
                                                al_truthy(xaf_t2_quote_literal_ok_p(xaf_item_node(al_car(al_cdr(Aitems))))) andalso
                                                al_truthy(xaf_disc_exact_eq(A, B))) of
                                                true -> {values, xaf_disc_strip_spans(A), Hcnt};
                                                false -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))}
                                            end;
                                            false -> case (((Ahn =:= "let") orelse (Ahn =:= "let*") orelse (Ahn =:= "par-let")) andalso
                                                (xaf_list_len(Aitems) >= 3) andalso
                                                (al_at(xaf_item_node(al_car(al_cdr(Aitems))), 0) =:= list) andalso
                                                (al_at(xaf_item_node(al_car(al_cdr(Bitems))), 0) =:= list)) of
                                                true -> {values, Okb, B2, Hc1} = xaf_disc_lgg_let_bnds(
                                                    al_at(xaf_item_node(al_car(al_cdr(Aitems))), 1),
                                                    al_at(xaf_item_node(al_car(al_cdr(Bitems))), 1),
                                                    Hcnt,
                                                    nil
                                                ),
                                                case (Okb =:= nil orelse Okb =:= []) of
                                                    true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                                    false ->
                                                        {values, Okbd, Bd2, Hc2} = xaf_disc_lgg_items(al_cdr(al_cdr(Aitems)), al_cdr(al_cdr(Bitems)), Hc1, nil),
                                                        case (Okbd =:= nil orelse Okbd =:= []) of
                                                            true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                                            false ->
                                                                {values, xaf_mk_list_node(
    [xaf_mk_item(nil, al_vec([atom, al_at(Ahd, 1), Ahn, -1, -1, -1, true]), "") | al_cons(xaf_mk_item(nil, xaf_mk_list_node(B2, nil), ""), Bd2)],
    nil
), Hc2}
                                                        end
                                                end;
                                                false -> case ((Ahn =:= "cond") andalso al_pairp(al_cdr(Aitems))) of
                                                    true -> {values, Okc, C2, Hc1_1} = xaf_disc_lgg_cond_cls(al_cdr(Aitems), al_cdr(Bitems), Hcnt, nil),
                                                    case (Okc =:= nil orelse Okc =:= []) of
                                                        true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                                        false ->
                                                            {values, xaf_mk_list_node(
    al_cons(xaf_mk_item(nil, al_vec([atom, al_at(Ahd, 1), Ahn, -1, -1, -1, true]), ""), C2),
    nil
), Hc1_1}
                                                    end;
                                                    false -> case ((Ahn =:= "lambda") andalso
                                                        (xaf_list_len(Aitems) >= 3) andalso
                                                        al_truthy(xaf_disc_exact_eq(xaf_item_node(al_car(al_cdr(Aitems))), xaf_item_node(al_car(al_cdr(Bitems)))))) of
                                                        true -> {values, LhdrA, LbodyA} = xaf_skip_lambda_header(al_cdr(al_cdr(Aitems))),
                                                        {values, LhdrB, LbodyB} = xaf_skip_lambda_header(al_cdr(al_cdr(Bitems))),
                                                        case (not al_truthy(xaf_disc_exact_eq_list(LhdrA, LhdrB))) of
                                                            true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                                            false ->
                                                                {values, Okbd_1, Bd2_1, Hc1_2} = xaf_disc_lgg_items(LbodyA, LbodyB, Hcnt, nil),
                                                                case (Okbd_1 =:= nil orelse Okbd_1 =:= []) of
                                                                    true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                                                    false ->
                                                                        {values, xaf_mk_list_node(
    [xaf_mk_item(nil, al_vec([atom, al_at(Ahd, 1), Ahn, -1, -1, -1, true]), "") | al_cons(al_car(al_cdr(Aitems)), xaf_append(LhdrA, Bd2_1))],
    nil
), Hc1_2}
                                                                end
                                                        end;
                                                        false -> case (((Ahn =:= "mv-let") orelse (Ahn =:= "bind")) andalso
                                                            (xaf_list_len(Aitems) >= 4) andalso
                                                            al_truthy(xaf_disc_exact_eq(xaf_item_node(al_car(al_cdr(Aitems))), xaf_item_node(al_car(al_cdr(Bitems)))))) of
                                                            true -> {values, P2, Hc1_3} = xaf_disc_lgg_pair(xaf_item_node(al_nth(2, Aitems)), xaf_item_node(al_nth(2, Bitems)), Hcnt),
                                                            case (Hc1_3 > 16) of
                                                                true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                                                false ->
                                                                    {values, Okbd_2, Bd2_2, Hc2_1} = xaf_disc_lgg_items(al_cdr(al_cdr(al_cdr(Aitems))), al_cdr(al_cdr(al_cdr(Bitems))), Hc1_3, nil),
                                                                    case (Okbd_2 =:= nil orelse Okbd_2 =:= []) of
                                                                        true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                                                        false ->
                                                                            {values, xaf_mk_list_node(
    [xaf_mk_item(nil, al_vec([atom, al_at(Ahd, 1), Ahn, -1, -1, -1, true]), "") | [al_car(al_cdr(Aitems)) | al_cons(xaf_mk_item(nil, P2, ""), Bd2_2)]],
    nil
), Hc2_1}
                                                                    end
                                                            end;
                                                            false -> case (((Ahn =:= "case") orelse (Ahn =:= "match")) andalso (xaf_list_len(Aitems) >= 2)) of
                                                                true -> {values, K2, Hc1_4} = xaf_disc_lgg_pair(
                                                                    xaf_item_node(al_car(al_cdr(Aitems))),
                                                                    xaf_item_node(al_car(al_cdr(Bitems))),
                                                                    Hcnt
                                                                ),
                                                                case (Hc1_4 > 16) of
                                                                    true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                                                    false ->
                                                                        {values, Okc_1, C2_1, Hc2_2} = xaf_disc_lgg_case_cls(al_cdr(al_cdr(Aitems)), al_cdr(al_cdr(Bitems)), Hc1_4, nil),
                                                                        case (Okc_1 =:= nil orelse Okc_1 =:= []) of
                                                                            true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                                                            false ->
                                                                                {values, xaf_mk_list_node(
    [xaf_mk_item(nil, al_vec([atom, al_at(Ahd, 1), Ahn, -1, -1, -1, true]), "") | al_cons(xaf_mk_item(nil, K2, ""), C2_1)],
    nil
), Hc2_2}
                                                                        end
                                                                end;
                                                                false -> case ((Ahn =:= "lambda") orelse
                                                                    (Ahn =:= "mv-let") orelse
                                                                    (Ahn =:= "bind") orelse
                                                                    (Ahn =:= "case") orelse
                                                                    (Ahn =:= "match") orelse
                                                                    (Ahn =:= "recv-match")) of
                                                                    true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                                                    false -> {values, Oka, As2, Hc1_5} = xaf_disc_lgg_items(al_cdr(Aitems), al_cdr(Bitems), Hcnt, nil),
                                                                    case (Oka =:= nil orelse Oka =:= []) of
                                                                        true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
                                                                        false ->
                                                                            {values, xaf_mk_list_node(
    al_cons(xaf_mk_item(nil, al_vec([atom, al_at(Ahd, 1), Ahn, -1, -1, -1, true]), ""), As2),
    nil
), Hc1_5}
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
                            false -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))}
                        end
                    end
                end
            end
        end
    end.

%% Re-index holes in deterministic left-to-right DFS order so hole IDs are contiguous 0..H-1.
xaf_disc_reindex_holes_items(Items, Hcnt, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, lists:reverse(Acc), Hcnt};
        false ->
            {values, Nd2, Hc2} = xaf_disc_reindex_holes(xaf_item_node(al_car(Items)), Hcnt),
            xaf_disc_reindex_holes_items(al_cdr(Items), Hc2, al_cons(xaf_mk_item(nil, Nd2, ""), Acc))
    end.

%% Relabel LGG holes sequentially (0..H-1) in deterministic left-to-right DFS order.
xaf_disc_reindex_holes(Nd, Hcnt) ->
    case al_truthy(xaf_disc_is_hole_p(Nd)) of
        true -> {values, al_vec([hole, Hcnt]), al_wrap((Hcnt + 1))};
        false -> case (al_at(Nd, 0) =:= list) of
            true -> {values, Xs2, Hc2} = xaf_disc_reindex_holes_items(al_at(Nd, 1), Hcnt, nil),
            {values, xaf_mk_list_node(Xs2, nil), Hc2};
            false -> {values, Nd, Hcnt}
        end
    end.

%% Fold pairwise LGG over all instances in a bucket and reindex the resulting holes.
xaf_disc_lgg_fold(Cur, Rest, Hcnt) ->
    case (al_truthy(xaf_disc_is_hole_p(Cur)) orelse (Hcnt > 16)) of
        true -> {values, nil, nil, 0};
        false -> case (Rest =:= nil orelse Rest =:= []) of
            true -> {values, Cur2, Hc2} = xaf_disc_reindex_holes(Cur, 0),
            case ((Hc2 >= 1) andalso
                (Hc2 =< 16) andalso
                (al_at(Cur2, 0) =:= list) andalso
                al_pairp(al_at(Cur2, 1))) of
                true -> {values, true, Cur2, Hc2};
                false -> {values, nil, nil, 0}
            end;
            false -> {values, Nxt, Hc2_1} = xaf_disc_lgg_pair(Cur, al_at(al_car(Rest), 0), Hcnt),
            xaf_disc_lgg_fold(Nxt, al_cdr(Rest), Hc2_1)
        end
    end.

%% Generalize a bucket of alpha-normalized instances into a single hole-bearing template.
xaf_disc_lgg_bucket(Insts) ->
    {values, T0, Hc0} = xaf_disc_sanitize_init(al_at(al_car(Insts), 0), 0),
    xaf_disc_lgg_fold(T0, al_cdr(Insts), Hc0).

%% Track enclosing binding dependencies and exact lexical scope for purity checks.
%% Extract hole values and track enclosing gensym/lexical scopes across `let`/`let*` bindings.
xaf_disc_extract_let_bnds(Titems, Nitems, GsMap, OuterB, CurB, SeqP, NewGs, Hmap) ->
    case ((Titems =:= nil orelse Titems =:= []) andalso (Nitems =:= nil orelse Nitems =:= [])) of
        true -> {values, true, Hmap, case al_truthy(SeqP) of
    true -> GsMap;
    false -> NewGs
end, CurB};
        false -> case ((Titems =:= nil orelse Titems =:= []) orelse (Nitems =:= nil orelse Nitems =:= [])) of
            true -> {values, nil, nil, nil, nil};
            false -> Tb = xaf_item_node(al_car(Titems)),
            Nb = xaf_item_node(al_car(Nitems)),
            case ((not (al_at(Tb, 0) =:= list)) orelse
                (not (al_at(Nb, 0) =:= list)) orelse
                (not (xaf_list_len(al_at(Tb, 1)) =:= 2)) orelse
                (not (xaf_list_len(al_at(Nb, 1)) =:= 2))) of
                true -> {values, nil, nil, nil, nil};
                false ->
                    Tlhs = xaf_item_node(al_car(al_at(Tb, 1))),
                    Trhs = xaf_item_node(al_car(al_cdr(al_at(Tb, 1)))),
                    Nrhs = xaf_item_node(al_car(al_cdr(al_at(Nb, 1)))),
                    EvalB = case al_truthy(SeqP) of
                        true -> CurB;
                        false -> OuterB
                    end,
                    Bnm = xaf_bnd_lhs_sym(Nb),
                    CurB2 = case (Bnm =:= nil orelse Bnm =:= []) of
                        true -> CurB;
                        false -> al_put(CurB, Bnm, true)
                    end,
                    {values, Ok1, Hm1} = xaf_disc_extract_holes(Trhs, Nrhs, GsMap, EvalB, Hmap),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, nil, nil, nil, nil};
                        false -> case al_truthy(xaf_is_gs_node_p(Tlhs)) of
                            true -> Gs = al_at(Tlhs, 2),
                            xaf_disc_extract_let_bnds(
                                al_cdr(Titems),
                                al_cdr(Nitems),
                                case al_truthy(SeqP) of
                                    true -> al_put(GsMap, Gs, true);
                                    false -> GsMap
                                end,
                                OuterB,
                                CurB2,
                                SeqP,
                                al_put(NewGs, Gs, true),
                                Hm1
                            );
                            false -> xaf_disc_extract_let_bnds(al_cdr(Titems), al_cdr(Nitems), GsMap, OuterB, CurB2, SeqP, NewGs, Hm1)
                        end
                    end
            end
        end
    end.

%% Recursively extract concrete hole expressions across parallel template and instance item lists.
xaf_disc_extract_items(Titems, Nitems, GsMap, CurB, Hmap) ->
    case ((Titems =:= nil orelse Titems =:= []) andalso (Nitems =:= nil orelse Nitems =:= [])) of
        true -> {values, true, Hmap};
        false -> case ((Titems =:= nil orelse Titems =:= []) orelse (Nitems =:= nil orelse Nitems =:= [])) of
            true -> {values, nil, nil};
            false -> {values, Ok1, Hm1} = xaf_disc_extract_holes(
                xaf_item_node(al_car(Titems)),
                xaf_item_node(al_car(Nitems)),
                GsMap,
                CurB,
                Hmap
            ),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, nil};
                false -> xaf_disc_extract_items(al_cdr(Titems), al_cdr(Nitems), GsMap, CurB, Hm1)
            end
        end
    end.

%% Record auto-gensym parameter names from a template `lambda`/`bind` header into the active gensym map.
xaf_disc_param_gensyms(Items, GsMap) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> GsMap;
        false ->
            Param = xaf_item_node(al_car(Items)),
            xaf_disc_param_gensyms(
                al_cdr(Items),
                case al_truthy(xaf_is_gs_node_p(Param)) of
                    true -> al_put(GsMap, al_at(Param, 2), true);
                    false -> GsMap
                end
            )
    end.

%% Record any enclosing template gensym symbols referenced inside a hole's concrete expression.
xaf_disc_note_captures(Names, Nd, Captures) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Captures;
        false ->
            Name = al_car(Names),
            xaf_disc_note_captures(
                al_cdr(Names),
                Nd,
                case (maps:is_key(Name, Captures) orelse (not al_truthy(xaf_mentions_sym(Nd, Name)))) of
                    true -> Captures;
                    false -> al_put(Captures, Name, true)
                end
            )
    end.

%% Extract concrete hole expressions across `match` clauses while extending lexical scope with pattern variables.
xaf_disc_extract_match_cls(Tcls, Ncls, GsMap, CurB, Hmap) ->
    case ((Tcls =:= nil orelse Tcls =:= []) andalso (Ncls =:= nil orelse Ncls =:= [])) of
        true -> {values, true, Hmap};
        false -> case ((Tcls =:= nil orelse Tcls =:= []) orelse (Ncls =:= nil orelse Ncls =:= [])) of
            true -> {values, nil, nil};
            false -> Tc = xaf_item_node(al_car(Tcls)),
            Nc = xaf_item_node(al_car(Ncls)),
            case ((not (al_at(Tc, 0) =:= list)) orelse
                (not (al_at(Nc, 0) =:= list)) orelse
                al_null(al_at(Tc, 1)) orelse
                al_null(al_at(Nc, 1)) orelse
                (not (xaf_list_len(al_at(Tc, 1)) =:= xaf_list_len(al_at(Nc, 1))))) of
                true -> {values, nil, nil};
                false ->
                    Npat = xaf_item_node(al_car(al_at(Nc, 1))),
                    B2 = xaf_bind_pat_vars(Npat, CurB),
                    {values, Ok1, Hm1} = xaf_disc_extract_items(al_cdr(al_at(Tc, 1)), al_cdr(al_at(Nc, 1)), GsMap, B2, Hmap),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, nil, nil};
                        false -> xaf_disc_extract_match_cls(al_cdr(Tcls), al_cdr(Ncls), GsMap, CurB, Hm1)
                    end
            end
        end
    end.

%% Map each template hole ID to its concrete subtree and lexical bound map, recording any captured template gensyms.
xaf_disc_extract_holes(Tnd, Nd, GsMap, CurB, Hmap) ->
    case al_truthy(xaf_disc_is_hole_p(Tnd)) of
        true -> Next = al_put(Hmap, al_at(Tnd, 1), al_cons(Nd, CurB)),
        Captures = maps:get(captures, Hmap, nil),
        {values, true, case al_truthy(xaf_mentions_any(Nd, GsMap)) of
    true -> al_put(Next, captures, xaf_disc_note_captures(maps:keys(GsMap), Nd, Captures));
    false -> Next
end};
        false -> case ((al_at(Tnd, 0) =:= list) andalso (al_at(Nd, 0) =:= list)) of
            true -> Tits = al_at(Tnd, 1),
            Nits = al_at(Nd, 1),
            case ((Tits =:= nil orelse Tits =:= []) orelse (not (xaf_list_len(Tits) =:= xaf_list_len(Nits)))) of
                true ->
                    case ((Tits =:= nil orelse Tits =:= []) andalso (Nits =:= nil orelse Nits =:= [])) of
                        true -> {values, true, Hmap};
                        false -> {values, nil, nil}
                    end;
                false ->
                    Thn = xaf_sym_low(xaf_item_node(al_car(Tits))),
                    case (Thn =:= "quote") of
                        true -> {values, true, Hmap};
                        false -> case (((Thn =:= "let") orelse (Thn =:= "let*") orelse (Thn =:= "par-let")) andalso
                            (xaf_list_len(Tits) >= 3) andalso
                            (al_at(xaf_item_node(al_car(al_cdr(Tits))), 0) =:= list) andalso
                            (al_at(xaf_item_node(al_car(al_cdr(Nits))), 0) =:= list)) of
                            true -> {values, Okb, Hm1, Gs2, B2} = xaf_disc_extract_let_bnds(
                                al_at(xaf_item_node(al_car(al_cdr(Tits))), 1),
                                al_at(xaf_item_node(al_car(al_cdr(Nits))), 1),
                                GsMap,
                                CurB,
                                CurB,
                                (Thn =:= "let*"),
                                GsMap,
                                Hmap
                            ),
                            case (Okb =:= nil orelse Okb =:= []) of
                                true -> {values, nil, nil};
                                false -> xaf_disc_extract_items(al_cdr(al_cdr(Tits)), al_cdr(al_cdr(Nits)), Gs2, B2, Hm1)
                            end;
                            false -> case ((Thn =:= "lambda") andalso
                                (xaf_list_len(Tits) >= 3) andalso
                                (al_at(xaf_item_node(al_car(al_cdr(Nits))), 0) =:= list)) of
                                true -> B2_1 = xaf_bind_params_map(al_at(xaf_item_node(al_car(al_cdr(Nits))), 1), CurB),
                                Gs2_1 = xaf_disc_param_gensyms(al_at(xaf_item_node(al_car(al_cdr(Tits))), 1), GsMap),
                                {values, _LhdrT, LbodyT} = xaf_skip_lambda_header(al_cdr(al_cdr(Tits))),
                                {values, _LhdrN, LbodyN} = xaf_skip_lambda_header(al_cdr(al_cdr(Nits))),
                                xaf_disc_extract_items(LbodyT, LbodyN, Gs2_1, B2_1, Hmap);
                                false -> case (((Thn =:= "mv-let") orelse (Thn =:= "bind")) andalso
                                    (xaf_list_len(Tits) >= 4) andalso
                                    (al_at(xaf_item_node(al_car(al_cdr(Nits))), 0) =:= list)) of
                                    true -> {values, Okp, Hm1_1} = xaf_disc_extract_holes(
                                        xaf_item_node(al_nth(2, Tits)),
                                        xaf_item_node(al_nth(2, Nits)),
                                        GsMap,
                                        CurB,
                                        Hmap
                                    ),
                                    case (Okp =:= nil orelse Okp =:= []) of
                                        true -> {values, nil, nil};
                                        false ->
                                            B2_2 = xaf_bind_params_map(al_at(xaf_item_node(al_car(al_cdr(Nits))), 1), CurB),
                                            Gs2_2 = xaf_disc_param_gensyms(al_at(xaf_item_node(al_car(al_cdr(Tits))), 1), GsMap),
                                            xaf_disc_extract_items(
                                                al_cdr(al_cdr(al_cdr(Tits))),
                                                al_cdr(al_cdr(al_cdr(Nits))),
                                                Gs2_2,
                                                B2_2,
                                                Hm1_1
                                            )
                                    end;
                                    false -> case ((Thn =:= "match") andalso (xaf_list_len(Tits) >= 2)) of
                                        true -> {values, Ok1, Hm1_2} = xaf_disc_extract_holes(
                                            xaf_item_node(al_car(al_cdr(Tits))),
                                            xaf_item_node(al_car(al_cdr(Nits))),
                                            GsMap,
                                            CurB,
                                            Hmap
                                        ),
                                        case (Ok1 =:= nil orelse Ok1 =:= []) of
                                            true -> {values, nil, nil};
                                            false -> xaf_disc_extract_match_cls(al_cdr(al_cdr(Tits)), al_cdr(al_cdr(Nits)), GsMap, CurB, Hm1_2)
                                        end;
                                        false -> xaf_disc_extract_items(Tits, Nits, GsMap, CurB, Hmap)
                                    end
                                end
                            end
                        end
                    end
            end;
            false -> {values, true, Hmap}
        end
    end.

%% Purity-safe repeated-param collapsing across all instances in the bucket.
%% Intersect hole purity flags across instances so only holes pure at every site can be merged.
xaf_disc_update_purity(I, Hcnt, Hmap, Fctx, Pmap) ->
    case (I >= Hcnt) of
        true -> Pmap;
        false ->
            Prev = maps:get(I, Pmap, nil),
            Ent = maps:get(I, Hmap, nil),
            Keep = case al_truthy(Prev) of
                true ->
                    xaf_expr_pure_p(al_car(Ent), al_cdr(Ent), Fctx);
                false -> nil
            end,
            xaf_disc_update_purity(al_wrap((I + 1)), Hcnt, Hmap, Fctx, al_put(Pmap, I, Keep))
    end.

%% Initialize all hole purity flags to `t` before intersecting across bucket instances.
% !unique: Pmap: (!map i64 bool), -> (!map i64 bool)
% -spec xaf_disc_init_pure_map(integer(), integer(), #{integer() => boolean()}) -> #{integer() => boolean()}.
xaf_disc_init_pure_map(I, Hcnt, Pmap) ->
    case (I >= Hcnt) of
        true -> Pmap;
        false -> xaf_disc_init_pure_map(al_wrap((I + 1)), Hcnt, al_put(Pmap, I, true))
    end.

%% Seed candidate mergeable hole pairs `(i . j)` from the first instance where both holes are pure and identical.
xaf_disc_init_pairs_inner(I, J, Hcnt, Hmap, Pmap, Acc) ->
    case (J >= Hcnt) of
        true -> Acc;
        false ->
            Ok = case al_truthy(maps:get(I, Pmap, nil)) of
                true ->
                    case al_truthy(maps:get(J, Pmap, nil)) of
                        true ->
                            xaf_disc_exact_eq(al_car(maps:get(I, Hmap, nil)), al_car(maps:get(J, Hmap, nil)));
                        false -> nil
                    end;
                false -> nil
            end,
            xaf_disc_init_pairs_inner(
                I,
                al_wrap((J + 1)),
                Hcnt,
                Hmap,
                Pmap,
                case al_truthy(Ok) of
                    true -> al_cons(al_cons(I, J), Acc);
                    false -> Acc
                end
            )
    end.

%% Collect all initial pure identical hole pairs `(i . j)` across `0 <= i < j < hcnt`.
xaf_disc_init_pairs_outer(I, Hcnt, Hmap, Pmap, Acc) ->
    case (I >= Hcnt) of
        true -> lists:reverse(Acc);
        false ->
            xaf_disc_init_pairs_outer(
                al_wrap((I + 1)),
                Hcnt,
                Hmap,
                Pmap,
                xaf_disc_init_pairs_inner(I, al_wrap((I + 1)), Hcnt, Hmap, Pmap, Acc)
            )
    end.

%% Retain only hole pairs that remain pure and structurally identical in the current instance.
xaf_disc_filter_pairs(Pairs, Hmap, Pmap, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Pr = al_car(Pairs),
            H1 = al_car(Pr),
            H2 = al_cdr(Pr),
            Keep = case al_truthy(maps:get(H1, Pmap, nil)) of
                true ->
                    case al_truthy(maps:get(H2, Pmap, nil)) of
                        true ->
                            xaf_disc_exact_eq(al_car(maps:get(H1, Hmap, nil)), al_car(maps:get(H2, Hmap, nil)));
                        false -> nil
                    end;
                false -> nil
            end,
            xaf_disc_filter_pairs(
                al_cdr(Pairs),
                Hmap,
                Pmap,
                case al_truthy(Keep) of
                    true -> al_cons(Pr, Acc);
                    false -> Acc
                end
            )
    end.

%% Extract holes across every bucket instance to compute mergeable pure pairs and captured binders.
xaf_disc_check_bucket_loop(Tnd, Insts, Hcnt, FirstP, Pmap, Pairs, Captures, ScopedP) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> {values, true, Pairs, Captures};
        false ->
            Inst = al_car(Insts),
            Nd = al_at(Inst, 0),
            Bound = al_at(Inst, 1),
            Fctx = al_at(Inst, 2),
            {values, Ok, Hmap} = xaf_disc_extract_holes(Tnd, Nd, #{}, Bound, al_put(#{}, captures, Captures)),
            case ((Ok =:= nil orelse Ok =:= []) orelse
                ((not al_truthy(ScopedP)) andalso (not al_null(maps:keys(maps:get(captures, Hmap, nil)))))) of
                true -> {values, nil, nil, nil};
                false ->
                    Pmap2 = xaf_disc_update_purity(0, Hcnt, Hmap, Fctx, Pmap),
                    Pairs2 = case al_truthy(FirstP) of
                        true -> xaf_disc_init_pairs_outer(0, Hcnt, Hmap, Pmap2, nil);
                        false -> xaf_disc_filter_pairs(Pairs, Hmap, Pmap2, nil)
                    end,
                    xaf_disc_check_bucket_loop(
                        Tnd,
                        al_cdr(Insts),
                        Hcnt,
                        nil,
                        Pmap2,
                        Pairs2,
                        maps:get(captures, Hmap, nil),
                        ScopedP
                    )
            end
    end.

%% Find the earliest canonical hole ID that a repeated pure hole merges into, or -1 if distinct.
xaf_disc_find_merge_parent(H, Pairs) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> -1;
        false -> case (al_cdr(al_car(Pairs)) =:= H) of
            true -> al_car(al_car(Pairs));
            false -> xaf_disc_find_merge_parent(H, al_cdr(Pairs))
        end
    end.

%% Assign parameter names `p0..p5` to unique/merged holes, rejecting templates outside 1..6 parameters.
xaf_disc_assign_params_loop(H, Hcnt, Pairs, HToP, Pcnt, ParamsRev) ->
    case (H >= Hcnt) of
        true ->
            case ((Pcnt >= 1) andalso (Pcnt =< 6)) of
                true -> {values, true, HToP, lists:reverse(ParamsRev)};
                false -> {values, nil, nil, nil}
            end;
        false ->
            Par = xaf_disc_find_merge_parent(H, Pairs),
            case (Par >= 0) of
                true -> xaf_disc_assign_params_loop(
                    al_wrap((H + 1)),
                    Hcnt,
                    Pairs,
                    al_put(HToP, H, maps:get(Par, HToP, nil)),
                    Pcnt,
                    ParamsRev
                );
                false -> case (Pcnt >= 6) of
                    true -> {values, nil, nil, nil};
                    false -> Pname = ("p" ++ al_str(Pcnt)),
                    xaf_disc_assign_params_loop(
                        al_wrap((H + 1)),
                        Hcnt,
                        Pairs,
                        al_put(HToP, H, Pname),
                        al_wrap((Pcnt + 1)),
                        al_cons(Pname, ParamsRev)
                    )
                end
            end
    end.

%% Expose a binder as a syntax argument only when a hole uses it. The macro
%% reuses the caller's binder and splices its dependent fragment verbatim.
xaf_disc_binder_params(Names, Idx, Lifted, Params) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> {values, Lifted, Params};
        false ->
            Pname = ("b" ++ al_str(Idx)),
            xaf_disc_binder_params(
                al_cdr(Names),
                al_wrap((Idx + 1)),
                al_put(Lifted, al_car(Names), Pname),
                al_cons(Pname, Params)
            )
    end.

%% Build a synthetic `,param` unquote node for inserting a macro parameter into a quasiquote template.
xaf_disc_unquote_param(Name) ->
    al_vec([quote, ",", xaf_mk_sym_item(Name), -1, -1, -1]).

%% Replace holes and lifted binders with unquoted parameters across a list of template items.
xaf_disc_fill_holes_items(Items, HToP, Lifted, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nd2 = xaf_disc_fill_holes(xaf_item_node(al_car(Items)), HToP, Lifted),
            xaf_disc_fill_holes_items(al_cdr(Items), HToP, Lifted, al_cons(xaf_mk_item(nil, Nd2, ""), Acc))
    end.

%% Substitute LGG holes and captured scoped binders with `,pN` / `,bN` unquotes to form a macro template.
xaf_disc_fill_holes(Nd, HToP, Lifted) ->
    case al_truthy(xaf_disc_is_hole_p(Nd)) of
        true -> xaf_disc_unquote_param(maps:get(al_at(Nd, 1), HToP, nil));
        false -> case (al_truthy(xaf_is_gs_node_p(Nd)) andalso maps:is_key(al_at(Nd, 2), Lifted)) of
            true -> xaf_disc_unquote_param(maps:get(al_at(Nd, 2), Lifted, nil));
            false -> case ((al_at(Nd, 0) =:= list) andalso (not (xaf_list_head_low(Nd) =:= "quote"))) of
                true -> xaf_mk_list_node(xaf_disc_fill_holes_items(al_at(Nd, 1), HToP, Lifted, nil), nil);
                false -> Nd
            end
        end
    end.

%% Canonical renumbering of surviving auto-gensyms to v0#, v1#, ...
%% Renumber surviving auto-gensym binders inside `let`/`let*` headers to canonical `v0#`, `v1#`, ... order.
xaf_disc_renum_let_bnds(Bitems, OuterRen, CurRen, Gcnt, SeqP, Acc) ->
    case (Bitems =:= nil orelse Bitems =:= []) of
        true -> {values, lists:reverse(Acc), CurRen, Gcnt};
        false ->
            Bnd = xaf_item_node(al_car(Bitems)),
            case ((al_at(Bnd, 0) =:= list) andalso (xaf_list_len(al_at(Bnd, 1)) =:= 2)) of
                true ->
                    Lhs = xaf_item_node(al_car(al_at(Bnd, 1))),
                    Rhs = xaf_item_node(al_car(al_cdr(al_at(Bnd, 1)))),
                    EvalRen = case al_truthy(SeqP) of
                        true -> CurRen;
                        false -> OuterRen
                    end,
                    {values, Rhs2, G1} = xaf_disc_renum_gs(Rhs, EvalRen, Gcnt),
                    case al_truthy(xaf_is_gs_node_p(Lhs)) of
                        true ->
                            Old = al_at(Lhs, 2),
                            Ngs = ("v" ++ al_str(G1) ++ "#"),
                            Lhs2 = al_vec([atom, Ngs, Ngs, -1, -1, -1, true]),
                            Nb = xaf_mk_list_node([xaf_mk_item(nil, Lhs2, ""), xaf_mk_item(nil, Rhs2, "")], nil),
                            xaf_disc_renum_let_bnds(
                                al_cdr(Bitems),
                                OuterRen,
                                al_put(CurRen, Old, Ngs),
                                al_wrap((G1 + 1)),
                                SeqP,
                                al_cons(xaf_mk_item(nil, Nb, ""), Acc)
                            );
                        false ->
                            Nb_1 = xaf_mk_list_node([xaf_mk_item(nil, Lhs, ""), xaf_mk_item(nil, Rhs2, "")], nil),
                            xaf_disc_renum_let_bnds(
                                al_cdr(Bitems),
                                OuterRen,
                                CurRen,
                                G1,
                                SeqP,
                                al_cons(xaf_mk_item(nil, Nb_1, ""), Acc)
                            )
                    end;
                false -> xaf_disc_renum_let_bnds(al_cdr(Bitems), OuterRen, CurRen, Gcnt, SeqP, al_cons(al_car(Bitems), Acc))
            end
    end.

%% Apply canonical auto-gensym renumbering across a list of template items.
xaf_disc_renum_items(Items, Ren, Gcnt, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, lists:reverse(Acc), Gcnt};
        false ->
            {values, Nd2, G1} = xaf_disc_renum_gs(xaf_item_node(al_car(Items)), Ren, Gcnt),
            xaf_disc_renum_items(al_cdr(Items), Ren, G1, al_cons(xaf_mk_item(nil, Nd2, ""), Acc))
    end.

%% Renumber surviving auto-gensym parameters in `lambda`/`bind` headers to canonical `vN#` names.
xaf_disc_renum_params(Items, Ren, Gcnt, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, xaf_mk_list_node(lists:reverse(Acc), nil), Ren, Gcnt};
        false ->
            Param = xaf_item_node(al_car(Items)),
            case al_truthy(xaf_is_gs_node_p(Param)) of
                true ->
                    Gs = ("v" ++ al_str(Gcnt) ++ "#"),
                    xaf_disc_renum_params(
                        al_cdr(Items),
                        al_put(Ren, al_at(Param, 2), Gs),
                        al_wrap((Gcnt + 1)),
                        al_cons(xaf_mk_sym_item(Gs), Acc)
                    );
                false -> xaf_disc_renum_params(al_cdr(Items), Ren, Gcnt, al_cons(al_car(Items), Acc))
            end
    end.

%% Walk a template to canonically renumber remaining auto-gensyms in deterministic DFS order.
xaf_disc_renum_gs(Nd, Ren, Gcnt) ->
    case (not al_null(xaf_unq_inner(Nd))) of
        true -> {values, Nd, Gcnt};
        false -> case (al_at(Nd, 0) =:= atom) of
            true -> case (al_truthy(xaf_is_gs_node_p(Nd)) andalso maps:is_key(al_at(Nd, 2), Ren)) of
                true ->
                    Ngs = maps:get(al_at(Nd, 2), Ren, nil),
                    {values, al_vec([atom, Ngs, Ngs, -1, -1, -1, true]), Gcnt};
                false -> {values, Nd, Gcnt}
            end;
            false -> case (al_at(Nd, 0) =:= quote) of
                true -> {values, Nd, Gcnt};
                false -> case (al_at(Nd, 0) =:= list) of
                    true -> Items = al_at(Nd, 1),
                    case (Items =:= nil orelse Items =:= []) of
                        true -> {values, Nd, Gcnt};
                        false ->
                            Hn = xaf_sym_low(xaf_item_node(al_car(Items))),
                            case (Hn =:= "quote") of
                                true -> {values, Nd, Gcnt};
                                false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                    (xaf_list_len(Items) >= 3) andalso
                                    (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                    true -> {values, B2, Ren2, G1} = xaf_disc_renum_let_bnds(
                                        al_at(xaf_item_node(al_car(al_cdr(Items))), 1),
                                        Ren,
                                        Ren,
                                        Gcnt,
                                        (Hn =:= "let*"),
                                        nil
                                    ),
                                    {values, Bd2, G2} = xaf_disc_renum_items(al_cdr(al_cdr(Items)), Ren2, G1, nil),
                                    {values, xaf_mk_list_node(
    [al_car(Items) | al_cons(xaf_mk_item(nil, xaf_mk_list_node(B2, nil), ""), Bd2)],
    nil
), G2};
                                    false -> case ((Hn =:= "lambda") andalso
                                        (xaf_list_len(Items) >= 3) andalso
                                        (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                        true -> {values, Params, Ren2_1, G1_1} = xaf_disc_renum_params(al_at(xaf_item_node(al_car(al_cdr(Items))), 1), Ren, Gcnt, nil),
                                        {values, Lhdr, Lbody} = xaf_skip_lambda_header(al_cdr(al_cdr(Items))),
                                        {values, Body, G2_1} = xaf_disc_renum_items(Lbody, Ren2_1, G1_1, nil),
                                        {values, xaf_mk_list_node(
    [al_car(Items) | al_cons(xaf_mk_item(nil, Params, ""), xaf_append(Lhdr, Body))],
    nil
), G2_1};
                                        false -> case (((Hn =:= "mv-let") orelse (Hn =:= "bind")) andalso
                                            (xaf_list_len(Items) >= 4) andalso
                                            (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                            true -> {values, Producer, G1_2} = xaf_disc_renum_gs(xaf_item_node(al_nth(2, Items)), Ren, Gcnt),
                                            {values, Params_1, Ren2_2, G2_2} = xaf_disc_renum_params(al_at(xaf_item_node(al_car(al_cdr(Items))), 1), Ren, G1_2, nil),
                                            {values, Body_1, G3} = xaf_disc_renum_items(al_cdr(al_cdr(al_cdr(Items))), Ren2_2, G2_2, nil),
                                            {values, xaf_mk_list_node(
    [al_car(Items) | [xaf_mk_item(nil, Params_1, "") | al_cons(xaf_mk_item(nil, Producer, ""), Body_1)]],
    nil
), G3};
                                            false -> {values, Xs2, G1_3} = xaf_disc_renum_items(Items, Ren, Gcnt, nil),
                                            {values, xaf_mk_list_node(Xs2, nil), G1_3}
                                        end
                                    end
                                end
                            end
                    end;
                    false -> {values, Nd, Gcnt}
                end
            end
        end
    end.

%% Build a lookup map of a candidate template's declared parameter names.
xaf_disc_make_pset(Params, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false -> xaf_disc_make_pset(al_cdr(Params), al_put(Acc, al_car(Params), true))
    end.

%% Certify a discovered `(params, tmpl)` pair using the same Tier 2 validator used by `--fold-macros`.
xaf_disc_validate_cand(Params, Tmpl) ->
    K = xaf_list_len(Params),
    case ((K < 1) orelse
        (K > 6) orelse
        (not (al_at(Tmpl, 0) =:= list)) orelse
        al_null(al_at(Tmpl, 1)) orelse
        al_truthy(xaf_t2_bad_tmpl_head_p(xaf_item_node(al_car(al_at(Tmpl, 1)))))) of
        true -> nil;
        false ->
            Pset = xaf_disc_make_pset(Params, #{}),
            Fctx0 = al_vec([#{}, nil, #{}, #{}, nil, #{}, #{}, nil, #{}]),
            {values, Okt, Used} = xaf_t2_validate_tmpl(Tmpl, Pset, nil, #{}, Fctx0),
            case al_truthy(Okt) of true -> xaf_t2_all_params_used_p(Params, Used); false -> nil end
    end.

%% Collect free literal symbols in a candidate template (for non-anaphoric check)
%% Collect free literal symbols from `let`/`let*` binding RHSs while adding LHS binders to template-local scope.
xaf_disc_tmpl_free_let_bnds(Bitems, OuterL, CurL, SeqP, Acc) ->
    case (Bitems =:= nil orelse Bitems =:= []) of
        true -> {values, CurL, Acc};
        false ->
            Bnd = xaf_item_node(al_car(Bitems)),
            case ((al_at(Bnd, 0) =:= list) andalso (xaf_list_len(al_at(Bnd, 1)) =:= 2)) of
                true ->
                    Lhs = xaf_item_node(al_car(al_at(Bnd, 1))),
                    Rhs = xaf_item_node(al_car(al_cdr(al_at(Bnd, 1)))),
                    Acc1 = xaf_disc_tmpl_free_syms(
                        Rhs,
                        case al_truthy(SeqP) of
                            true -> CurL;
                            false -> OuterL
                        end,
                        Acc
                    ),
                    Bnm = xaf_bnd_lhs_sym(Bnd),
                    CurL2 = case (Bnm =:= nil orelse Bnm =:= []) of
                        true -> CurL;
                        false -> al_put(CurL, Bnm, true)
                    end,
                    xaf_disc_tmpl_free_let_bnds(al_cdr(Bitems), OuterL, CurL2, SeqP, Acc1);
                false -> xaf_disc_tmpl_free_let_bnds(al_cdr(Bitems), OuterL, CurL, SeqP, Acc)
            end
    end.

%% Accumulate free literal symbols across a list of template items.
xaf_disc_tmpl_free_items(Items, Tloc, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            xaf_disc_tmpl_free_items(
                al_cdr(Items),
                Tloc,
                xaf_disc_tmpl_free_syms(xaf_item_node(al_car(Items)), Tloc, Acc)
            )
    end.

%% Collect all free literal symbols in a candidate template to filter out anaphoric captures.
xaf_disc_tmpl_free_syms(Nd, Tloc, Acc) ->
    case (not al_null(xaf_unq_inner(Nd))) of
        true -> Acc;
        false -> case (al_at(Nd, 0) =:= quote) of
            true -> Acc;
            false -> case (al_at(Nd, 0) =:= atom) of
                true -> case (al_truthy(xaf_is_sym_node(Nd)) andalso (not al_truthy(xaf_is_gs_node_p(Nd)))) of
                    true ->
                        Low = al_at(Nd, 2),
                        case ((Low =:= "nil") orelse
                            (Low =:= "t") orelse
                            (al_at(Low, 0) =:= 58) orelse
                            (al_at(Low, 0) =:= 33) orelse
                            maps:is_key(Low, Tloc)) of
                            true -> Acc;
                            false -> al_cons(Low, Acc)
                        end;
                    false -> Acc
                end;
                false -> case (al_at(Nd, 0) =:= list) of
                    true -> Items = al_at(Nd, 1),
                    case (Items =:= nil orelse Items =:= []) of
                        true -> Acc;
                        false ->
                            Hn = xaf_sym_low(xaf_item_node(al_car(Items))),
                            case (Hn =:= "quote") of
                                true -> Acc;
                                false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                    (xaf_list_len(Items) >= 3) andalso
                                    (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                    true -> {values, Tloc2, Acc1} = xaf_disc_tmpl_free_let_bnds(
                                        al_at(xaf_item_node(al_car(al_cdr(Items))), 1),
                                        Tloc,
                                        Tloc,
                                        (Hn =:= "let*"),
                                        Acc
                                    ),
                                    xaf_disc_tmpl_free_items(al_cdr(al_cdr(Items)), Tloc2, Acc1);
                                    false -> case ((Hn =:= "lambda") andalso
                                        (xaf_list_len(Items) >= 3) andalso
                                        (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                        true -> {values, _Lhdr, Lbody} = xaf_skip_lambda_header(al_cdr(al_cdr(Items))),
                                        xaf_disc_tmpl_free_items(
                                            Lbody,
                                            xaf_bind_params_map(al_at(xaf_item_node(al_car(al_cdr(Items))), 1), Tloc),
                                            Acc
                                        );
                                        false -> case (((Hn =:= "mv-let") orelse (Hn =:= "bind")) andalso
                                            (xaf_list_len(Items) >= 4) andalso
                                            (al_at(xaf_item_node(al_car(al_cdr(Items))), 0) =:= list)) of
                                            true -> Acc1_1 = xaf_disc_tmpl_free_syms(xaf_item_node(al_nth(2, Items)), Tloc, Acc),
                                            xaf_disc_tmpl_free_items(
                                                al_cdr(al_cdr(al_cdr(Items))),
                                                xaf_bind_params_map(al_at(xaf_item_node(al_car(al_cdr(Items))), 1), Tloc),
                                                Acc1_1
                                            );
                                            false -> xaf_disc_tmpl_free_items(Items, Tloc, Acc)
                                        end
                                    end
                                end
                            end
                    end;
                    false -> Acc
                end
            end
        end
    end.

%% Test whether any free literal symbol in a template is shadowed by a site's lexical bindings.
xaf_disc_captures_bound_p(Fsyms, Bound) ->
    case (Fsyms =:= nil orelse Fsyms =:= []) of
        true -> nil;
        false -> case maps:is_key(al_car(Fsyms), Bound) of
            true -> true;
            false -> xaf_disc_captures_bound_p(al_cdr(Fsyms), Bound)
        end
    end.

%% Exact O(1) structural pre-filter on child 1 & child 2 of a template list.
%% Returns nil (wildcard) or #(list len head-low) / #(list-len len) / #(atom low).
xaf_disc_child_flt(Tc) ->
    case (not al_null(xaf_unq_inner(Tc))) of
        true -> nil;
        false -> case (al_at(Tc, 0) =:= atom) of
            true -> case al_truthy(xaf_is_gs_node_p(Tc)) of
                true -> nil;
                false -> al_vec([atom, al_at(Tc, 2)])
            end;
            false -> case (al_at(Tc, 0) =:= list) of
                true -> Its = al_at(Tc, 1),
                case (Its =:= nil orelse Its =:= []) of
                    true -> al_vec(['list-len', 0]);
                    false ->
                        Hd = xaf_item_node(al_car(Its)),
                        case (al_null(xaf_unq_inner(Hd)) andalso
                            al_truthy(xaf_is_sym_node(Hd)) andalso
                            (not al_truthy(xaf_is_gs_node_p(Hd)))) of
                            true -> al_vec([list, xaf_list_len(Its), al_at(Hd, 2)]);
                            false -> al_vec(['list-len', xaf_list_len(Its)])
                        end
                end;
                false -> nil
            end
        end
    end.

%% Evaluate a precomputed O(1) structural child filter (`'atom`, `'list`, or `'list-len`) against a candidate CST child node.
xaf_disc_child_match_p(Flt, Nc) ->
    case (Flt =:= nil orelse Flt =:= []) of
        true -> true;
        false ->
            Fk = al_at(Flt, 0),
            case (Fk =:= atom) of
                true -> ((al_at(Nc, 0) =:= atom) andalso (al_at(Nc, 2) =:= al_at(Flt, 1)));
                false -> case (Fk =:= list) of
                    true -> case (al_at(Nc, 0) =:= list) of
                        true ->
                            begin
                                Its = al_at(Nc, 1),
                                case (is_list(Its) andalso Its =/= []) of
                                    true ->
                                        begin
                                            Hd = xaf_item_node(al_car(Its)),
                                            case al_truthy(xaf_is_sym_node(Hd)) of
                                                true ->
                                                    ((al_at(Hd, 2) =:= al_at(Flt, 2)) andalso (xaf_list_len(Its) =:= al_at(Flt, 1)));
                                                false -> nil
                                            end
                                        end;
                                    false -> nil
                                end
                            end;
                        false -> nil
                    end;
                    false -> ((al_at(Nc, 0) =:= list) andalso (xaf_list_len(al_at(Nc, 1)) =:= al_at(Flt, 1)))
                end
            end
    end.

%% Apply child-1 and child-2 structural pre-filters to reject non-matching macro sites before running the full Tier 2 matcher.
xaf_disc_node_flt_ok(F1, F2, Nd) ->
    Its = al_at(Nd, 1),
    case ((F1 =:= nil orelse F1 =:= []) orelse
        al_truthy(xaf_disc_child_match_p(F1, xaf_item_node(al_car(al_cdr(Its)))))) of
        true ->
            case (F2 =:= nil orelse F2 =:= []) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xaf_disc_child_match_p(F2, xaf_item_node(al_nth(2, Its)))
            end;
        false -> nil
    end.

%% Count non-overlapping Tier 2 foldable matches and exact AST node savings across candidate sites.
xaf_disc_count_matches_loop(Spec, Fsyms, F1, F2, Sites, RemCnt, MinNeed, CurFile, SkipUntil, Cnt, Savings) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> {values, Cnt, Savings};
        false -> case (al_wrap((Cnt + RemCnt)) < MinNeed) of
            true -> {values, 0, 0};
            false -> S = al_car(Sites),
            Fidx = al_at(S, 0),
            InId = al_at(S, 1),
            OutId = al_at(S, 2),
            Nd = al_at(S, 3),
            Bound = al_at(S, 4),
            Fctx = al_at(S, 5),
            Sk = case (Fidx =:= CurFile) of
                true -> SkipUntil;
                false -> -1
            end,
            case ((InId =< Sk) orelse
                (not al_truthy(xaf_disc_node_flt_ok(F1, F2, Nd))) orelse
                al_truthy(xaf_disc_captures_bound_p(Fsyms, Bound))) of
                true ->
                    xaf_disc_count_matches_loop(
                        Spec,
                        Fsyms,
                        F1,
                        F2,
                        al_cdr(Sites),
                        al_wrap((RemCnt - 1)),
                        MinNeed,
                        Fidx,
                        Sk,
                        Cnt,
                        Savings
                    );
                false ->
                    {values, Ok, CallNd, Ncnt} = xaf_try_one_t2_core(Spec, Nd, Bound, Fctx, true, al_at(S, 7), al_at(S, 6), al_at(S, 8)),
                    case al_truthy(Ok) of
                        true ->
                            OldSz = case (al_at(S, 8) > 0) of
                                true -> al_at(S, 8);
                                false -> xaf_ast_node_count(Nd)
                            end,
                            xaf_disc_count_matches_loop(
                                Spec,
                                Fsyms,
                                F1,
                                F2,
                                al_cdr(Sites),
                                al_wrap((RemCnt - 1)),
                                MinNeed,
                                Fidx,
                                OutId,
                                al_wrap((Cnt + 1)),
                                al_wrap((Savings + al_wrap((OldSz - Ncnt))))
                            );
                        false ->
                            xaf_disc_count_matches_loop(
                                Spec,
                                Fsyms,
                                F1,
                                F2,
                                al_cdr(Sites),
                                al_wrap((RemCnt - 1)),
                                MinNeed,
                                Fidx,
                                Sk,
                                Cnt,
                                Savings
                            )
                    end
            end
        end
    end.

%% Build the secondary site-index key (`:A:<atom>` or `:L:<len>:<head>`) from a template's child-1 filter to narrow candidate site lookups.
xaf_disc_tmpl_subkey(Hak, F1) ->
    case (F1 =:= nil orelse F1 =:= []) of
        true -> nil;
        false -> case (al_at(F1, 0) =:= atom) of
            true -> (Hak ++ ":A:" ++ al_at(F1, 1));
            false -> case (al_at(F1, 0) =:= list) of
                true -> (Hak ++ ":L:" ++ al_str(al_at(F1, 1)) ++ ":" ++ al_at(F1, 2));
                false -> nil
            end
        end
    end.

%% Measure true non-overlapping match count and AST savings for a candidate template using the Tier 2 matcher.
xaf_disc_count_matches(Params, Tmpl, SiteIdx, MinNeed) ->
    Hak = xaf_disc_head_arity_key(Tmpl),
    Tits = al_at(Tmpl, 1),
    F1 = case al_pairp(al_cdr(Tits)) of
        true -> xaf_disc_child_flt(xaf_item_node(al_car(al_cdr(Tits))));
        false -> nil
    end,
    Subk = xaf_disc_tmpl_subkey(Hak, F1),
    Ent = maps:get(case (Subk =:= nil orelse Subk =:= []) of
    true -> Hak;
    false -> Subk
end, SiteIdx, nil),
    case ((Ent =:= nil orelse Ent =:= []) orelse
        (al_car(Ent) < MinNeed) orelse
        al_truthy(xaf_has_internal_sym_loop([Tmpl]))) of
        true -> {values, 0, 0};
        false ->
            Tot = al_car(Ent),
            Sites = al_cdr(Ent),
            F1Chk = case (Subk =:= nil orelse Subk =:= []) of
                true -> F1;
                false -> nil
            end,
            F2 = case (al_pairp(al_cdr(Tits)) andalso al_pairp(al_cdr(al_cdr(Tits)))) of
                true -> xaf_disc_child_flt(xaf_item_node(al_nth(2, Tits)));
                false -> nil
            end,
            Fsyms = xaf_disc_tmpl_free_syms(Tmpl, #{}, nil),
            Spec = al_vec(["__xaf_disc_cand__", "__xaf_disc_cand__", Params, Tmpl]),
            xaf_disc_count_matches_loop(Spec, Fsyms, F1Chk, F2, Sites, Tot, MinNeed, -1, -1, 0, 0)
    end.

%% Validate, deduplicate, and score a candidate template by MDL net node gain (`savings - def_overhead`).
xaf_disc_score_template(Params, Tmpl, SiteIdx, MinGain, ScopedP, Seen, Cands) ->
    case (not al_truthy(xaf_disc_validate_cand(Params, Tmpl))) of
        true -> {values, Seen, Cands};
        false ->
            Canon = xaf_disc_canon_str(Tmpl),
            case maps:is_key(Canon, Seen) of
                true -> {values, Seen, Cands};
                false ->
                    Seen2 = al_put(Seen, Canon, true),
                    Arity = xaf_list_len(Params),
                    TmplSz = xaf_ast_node_count(Tmpl),
                    UnitSavings = al_wrap((TmplSz - al_wrap((1 + Arity)))),
                    DefOv = al_wrap((case al_truthy(ScopedP) of
    true -> 5;
    false -> 4
end + al_wrap((Arity + TmplSz)))),
                    case ((not al_truthy(ScopedP)) andalso (UnitSavings =< 0)) of
                        true -> {values, Seen2, Cands};
                        false ->
                            NeedGain = al_wrap((MinGain + DefOv)),
                            MinNeed = case (al_truthy(ScopedP) orelse (NeedGain =< 0)) of
                                true -> 3;
                                false ->
                                    CeilM = al_wrap(al_div(al_wrap((NeedGain + al_wrap((UnitSavings - 1)))), UnitSavings)),
                                    case (CeilM > 3) of
                                        true -> CeilM;
                                        false -> 3
                                    end
                            end,
                            {values, Matches, Savings} = xaf_disc_count_matches(Params, Tmpl, SiteIdx, MinNeed),
                            Gain = al_wrap((case al_truthy(ScopedP) of
    true -> Savings;
    false -> al_wrap((Matches * UnitSavings))
end - DefOv)),
                            case ((Matches >= 3) andalso (Gain >= MinGain)) of
                                true -> {values, Seen2, al_cons(al_vec([Gain, Matches, Arity, TmplSz, Canon, Params, Tmpl]), Cands)};
                                false -> {values, Seen2, Cands}
                            end
                    end
            end
    end.

%% Generalize a family of instances via LGG, collapse pure repeated holes, renumber gensyms, and score the candidate.
xaf_disc_eval_family(Insts, SiteIdx, MinGain, ScopedP, Seen, Cands) ->
    {values, Okl, Tnd, Hcnt} = xaf_disc_lgg_bucket(Insts),
    case (Okl =:= nil orelse Okl =:= []) of
        true -> {values, Seen, Cands};
        false ->
            {values, Okp, Pairs, Captures} = xaf_disc_check_bucket_loop(
                Tnd,
                Insts,
                Hcnt,
                true,
                xaf_disc_init_pure_map(0, Hcnt, #{}),
                nil,
                #{},
                ScopedP
            ),
            case (Okp =:= nil orelse Okp =:= []) of
                true -> {values, Seen, Cands};
                false ->
                    {values, Oka, HToP, Params} = xaf_disc_assign_params_loop(0, Hcnt, Pairs, #{}, 0, nil),
                    case (Oka =:= nil orelse Oka =:= []) of
                        true -> {values, Seen, Cands};
                        false ->
                            {values, Lifted, Binders} = xaf_disc_binder_params(maps:keys(Captures), 0, #{}, nil),
                            Tmpl0 = xaf_disc_fill_holes(Tnd, HToP, Lifted),
                            AllParams = xaf_rev_append(Binders, Params),
                            {values, Tmpl, Gfin} = xaf_disc_renum_gs(Tmpl0, #{}, 0),
                            xaf_disc_score_template(AllParams, Tmpl, SiteIdx, MinGain, ScopedP, Seen, Cands)
                    end
            end
    end.

%% Use at most five evenly spaced seeds, including the endpoints. Each pair
%% proposes a template whose support is checked against all eligible sites.
xaf_disc_sample_seeds(Insts, Last, Pos, Picked, Acc) ->
    case (Picked =:= 5) of
        true -> lists:reverse(Acc);
        false -> case (Pos =:= al_wrap(al_div(al_wrap((Last * Picked)), 4))) of
            true -> xaf_disc_sample_seeds(
                al_cdr(Insts),
                Last,
                al_wrap((Pos + 1)),
                al_wrap((Picked + 1)),
                al_cons(al_car(Insts), Acc)
            );
            false -> xaf_disc_sample_seeds(al_cdr(Insts), Last, al_wrap((Pos + 1)), Picked, Acc)
        end
    end.

%% Propose pairwise higher-order templates between one seed and remaining seeds to overcome noisy buckets.
xaf_disc_eval_seed_pairs(Seed, Rest, SiteIdx, MinGain, Seen, Cands) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> {values, Seen, Cands};
        false ->
            {values, Seen2, Cands2} = xaf_disc_eval_family([Seed, al_car(Rest)], SiteIdx, MinGain, true, Seen, Cands),
            xaf_disc_eval_seed_pairs(Seed, al_cdr(Rest), SiteIdx, MinGain, Seen2, Cands2)
    end.

%% Evaluate all unordered pairs of sampled bucket seeds in higher-order discovery mode.
xaf_disc_eval_seeds(Seeds, SiteIdx, MinGain, Seen, Cands) ->
    case al_null(al_cdr(Seeds)) of
        true -> {values, Seen, Cands};
        false ->
            {values, Seen2, Cands2} = xaf_disc_eval_seed_pairs(al_car(Seeds), al_cdr(Seeds), SiteIdx, MinGain, Seen, Cands),
            xaf_disc_eval_seeds(al_cdr(Seeds), SiteIdx, MinGain, Seen2, Cands2)
    end.

%% Run template generalization and scoring over every skeleton bucket with at least 3 instances.
xaf_disc_eval_buckets(Bkeys, Bmap, SiteIdx, MinGain, ScopedP, Seen, Cands) ->
    case (Bkeys =:= nil orelse Bkeys =:= []) of
        true -> Cands;
        false ->
            Rinsts = maps:get(al_car(Bkeys), Bmap, nil),
            case ((Rinsts =:= nil orelse Rinsts =:= []) orelse
                al_null(al_cdr(Rinsts)) orelse
                al_null(al_cdr(al_cdr(Rinsts)))) of
                true -> xaf_disc_eval_buckets(al_cdr(Bkeys), Bmap, SiteIdx, MinGain, ScopedP, Seen, Cands);
                false ->
                    Insts = lists:reverse(Rinsts),
                    {values, Seen2, Cands2} = xaf_disc_eval_family(Insts, SiteIdx, MinGain, ScopedP, Seen, Cands),
                    case (al_truthy(ScopedP) andalso al_pairp(al_cdr(al_cdr(al_cdr(Insts))))) of
                        true ->
                            Size = xaf_list_len(Insts),
                            Seeds = case (Size =< 5) of
                                true -> Insts;
                                false -> xaf_disc_sample_seeds(Insts, al_wrap((Size - 1)), 0, 0, nil)
                            end,
                            {values, Seen3, Cands3} = xaf_disc_eval_seeds(Seeds, SiteIdx, MinGain, Seen2, Cands2),
                            xaf_disc_eval_buckets(al_cdr(Bkeys), Bmap, SiteIdx, MinGain, ScopedP, Seen3, Cands3);
                        false -> xaf_disc_eval_buckets(al_cdr(Bkeys), Bmap, SiteIdx, MinGain, ScopedP, Seen2, Cands2)
                    end
            end
    end.

%% Total order comparator ranking candidates by MDL gain DESC, match count DESC, then canonical string ASC.
% -spec xaf_disc_cand_better_p(list(), list()) -> boolean().
xaf_disc_cand_better_p(A, B) ->
    Ga = al_at(A, 0),
    Gb = al_at(B, 0),
    case (Ga > Gb) of
        true -> true;
        false -> case (Ga < Gb) of
            true -> nil;
            false -> Ma = al_at(A, 1),
            Mb = al_at(B, 1),
            case (Ma > Mb) of
                true -> true;
                false -> case (Ma < Mb) of
                    true -> nil;
                    false -> (xaf_disc_str_cmp(al_at(A, 4), al_at(B, 4)) < 0)
                end
            end
        end
    end.

%% Split a list into two alternating halves for deterministic merge sort.
% -spec xaf_disc_split_loop(list(A), list(A), list(A), boolean()) -> any().
xaf_disc_split_loop(Xs, Left, Right, Toggle) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, Left, Right};
        false -> case al_truthy(Toggle) of
            true -> xaf_disc_split_loop(al_cdr(Xs), al_cons(al_car(Xs), Left), Right, nil);
            false -> xaf_disc_split_loop(al_cdr(Xs), Left, al_cons(al_car(Xs), Right), true)
        end
    end.

%% Merge two sorted lists under a checked binary comparator.
% -spec xaf_disc_merge_loop(list(A), list(A), xaf_cmp(A), list(A)) -> list(A).
xaf_disc_merge_loop(Xs, Ys, Cmp, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xaf_rev_append(Acc, Ys);
        false -> case (Ys =:= nil orelse Ys =:= []) of
            true -> xaf_rev_append(Acc, Xs);
            false -> case al_truthy(Cmp(al_car(Xs), al_car(Ys))) of
                true -> xaf_disc_merge_loop(al_cdr(Xs), Ys, Cmp, al_cons(al_car(Xs), Acc));
                false -> xaf_disc_merge_loop(Xs, al_cdr(Ys), Cmp, al_cons(al_car(Ys), Acc))
            end
        end
    end.

%% Generic deterministic merge sort parameterized by a checked binary comparator.
% -spec xaf_disc_merge_sort(list(A), xaf_cmp(A)) -> list(A).
xaf_disc_merge_sort(Xs, Cmp) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Xs;
        false ->
            {values, L, R} = xaf_disc_split_loop(Xs, nil, nil, true),
            xaf_disc_merge_loop(xaf_disc_merge_sort(L, Cmp), xaf_disc_merge_sort(R, Cmp), Cmp, nil)
    end.

%% Deterministically merge-sort discovered macro candidates.
% -spec xaf_disc_sort_cands(list(list())) -> list(list()).
xaf_disc_sort_cands(Xs) ->
    xaf_disc_merge_sort(Xs, fun xaf_disc_cand_better_p/2).

%% Take the top-N highest-ranked items from a list.
% -spec xaf_disc_take_loop(list(A), integer(), list(A)) -> list(A).
xaf_disc_take_loop(Xs, N, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (N =< 0)) of
        true -> lists:reverse(Acc);
        false -> xaf_disc_take_loop(al_cdr(Xs), al_wrap((N - 1)), al_cons(al_car(Xs), Acc))
    end.

%% Format a macro parameter list as space-separated names.
% -spec xaf_disc_join_params(xaf_strlist(), xaf_strlist()) -> string().
xaf_disc_join_params(Params, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Acc2 = case (Acc =:= nil orelse Acc =:= []) of
                true -> [al_car(Params)];
                false -> [al_car(Params) | al_cons(" ", Acc)]
            end,
            xaf_disc_join_params(al_cdr(Params), Acc2)
    end.

%% Allocate the next `<prefix><idx>` macro name unused anywhere in the input files.
% -spec xaf_disc_next_free_name(string(), integer(), xaf_strset()) -> any().
xaf_disc_next_free_name(Prefix, Idx, Used) ->
    Cand = (Prefix ++ al_str(Idx)),
    Low = string:lowercase(Cand),
    case maps:is_key(Low, Used) of
        true -> xaf_disc_next_free_name(Prefix, al_wrap((Idx + 1)), Used);
        false -> {values, Cand, al_wrap((Idx + 1)), al_put(Used, Low, true)}
    end.

%% Pretty-print ranked macro candidates as ready-to-paste `(defmacro ...)` blocks with MDL stats.
xaf_disc_format_cands(Cands, Prefix, Rank, NameIdx, Used, Acc) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_car(Cands),
            Gain = al_at(C, 0),
            Matches = al_at(C, 1),
            Arity = al_at(C, 2),
            TmplSz = al_at(C, 3),
            Params = al_at(C, 5),
            Tmpl = al_at(C, 6),
            {values, Mname, NextIdx, Used2} = xaf_disc_next_free_name(Prefix, NameIdx, Used),
            Pstr = xaf_disc_join_params(Params, nil),
            QqNd = al_vec([quote, "`", xaf_mk_item(nil, Tmpl, ""), -1, -1, -1]),
            BodyS = xaf_emit_node("", QqNd, 2),
            Block = ("\n\n;; [" ++ al_str(Rank) ++ "] gain=" ++ al_str(Gain) ++ " matches=" ++ al_str(Matches) ++ " arity=" ++ al_str(Arity) ++ " tmpl_nodes=" ++ al_str(TmplSz) ++ "\n(defmacro " ++ Mname ++ " (" ++ Pstr ++ ")\n  " ++ BodyS ++ ")"),
            xaf_disc_format_cands(
                al_cdr(Cands),
                Prefix,
                al_wrap((Rank + 1)),
                NextIdx,
                Used2,
                al_cons(Block, Acc)
            )
    end.

%% End-to-end macro discovery pipeline over `(path . src)` pairs returning formatted `defmacro` suggestions.
% -spec xaf_discover_sources(list({string(), string()}), list()) -> any().
xaf_discover_sources(SrcPairs, Dcfg) ->
    Prefix = al_vec_get_or(Dcfg, 1, "auto-mac-"),
    MinGain = al_vec_get_or(Dcfg, 2, 25),
    MaxCnt = al_vec_get_or(Dcfg, 3, 15),
    ScopedP = al_vec_get_or(Dcfg, 4, nil),
    case (not al_truthy(xaf_disc_valid_prefix_p(Prefix))) of
        true -> {values, nil, ("alien-fmt: invalid --discover-prefix: " ++ Prefix), nil};
        false ->
            {values, Ok, Sites, Used} = xaf_disc_parse_all_files(SrcPairs, 0, nil, #{}),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Sites, nil};
                false ->
                    {values, SiteIdx, Bmap, Bkeys} = xaf_disc_index_sites(Sites, ScopedP, #{}, #{}, nil),
                    RawCands = xaf_disc_eval_buckets(Bkeys, Bmap, SiteIdx, MinGain, ScopedP, #{}, nil),
                    Sorted = xaf_disc_sort_cands(RawCands),
                    Top = xaf_disc_take_loop(Sorted, MaxCnt, nil),
                    Mode = case al_truthy(ScopedP) of
                        true -> "--discover-higher-order";
                        false -> "--discover-macros"
                    end,
                    Hdr = (";; alien-fmt " ++ Mode ++ ": " ++ al_str(xaf_list_len(Top)) ++ " candidate(s) (files=" ++ al_str(xaf_list_len(SrcPairs)) ++ " min_gain=" ++ al_str(MinGain) ++ " max=" ++ al_str(MaxCnt) ++ ")"),
                    Out = (Hdr ++ xaf_disc_format_cands(Top, Prefix, 1, 1, Used, nil)),
                    {values, true, Out, Top}
            end
    end.

%% Read all input file paths into `(path . content)` pairs for multi-file macro discovery.
% !caps: !fs
% -spec xaf_disc_read_files(xaf_strlist(), list({string(), string()})) -> list({string(), string()}).
xaf_disc_read_files(Files, Acc) ->
    case (Files =:= nil orelse Files =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Path = al_car(Files),
            Src = read_file(Path),
            xaf_disc_read_files(al_cdr(Files), al_cons(al_cons(Path, Src), Acc))
    end.

%% CLI runner for `--discover-macros` / `--discover-higher-order` that reads files and prints candidates.
% !caps: (!io !fs)
% -spec xaf_discover_files(xaf_strlist(), list()) -> integer().
xaf_discover_files(Files, Dcfg) ->
    SrcPairs = xaf_disc_read_files(Files, nil),
    {values, Ok, Out, Top} = xaf_discover_sources(SrcPairs, Dcfg),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> error(Out);
        false ->
            print(Out),
            0
    end.

%% Extract every `;` comment outside literals, skipping whole whitespace and atom runs.
% local
% -spec xaf_collect_cmts_loop(string(), integer(), integer(), xaf_strlist()) -> xaf_strlist().
xaf_collect_cmts_loop(S, I, N, Acc) ->
    P = bytes_skip_ws(S, I),
    case (P >= N) of
        true -> lists:reverse(Acc);
        false ->
            C = al_at(S, P),
            case (C =:= 59) of
                true -> Nl = bytes_find_byte(S, P, 10),
                End = case (Nl < 0) of
                    true -> N;
                    false -> Nl
                end,
                Txt = xaf_trim_right(al_sub(S, P, End)),
                Nxt = case (Nl < 0) of
                    true -> N;
                    false -> al_wrap((Nl + 1))
                end,
                xaf_collect_cmts_loop(S, Nxt, N, al_cons(Txt, Acc));
                false -> case ((C =:= 34) orelse (C =:= 124)) of
                    true -> {values, Ok, End_1, Ls} = xaf_skip_lit_loop(S, al_wrap((P + 1)), N, C, 0),
                    case al_truthy(Ok) of
                        true -> xaf_collect_cmts_loop(S, End_1, N, Acc);
                        false -> lists:reverse(Acc)
                    end;
                    false -> End_2 = bytes_scan_atom(S, P),
                    xaf_collect_cmts_loop(
                        S,
                        case (P =:= End_2) of
                            true -> al_wrap((P + 1));
                            false -> End_2
                        end,
                        N,
                        Acc
                    )
                end
            end
    end.

%% Verify that formatting neither dropped, altered, nor reordered any shebang line or comment.
% -spec xaf_check_comments_preserved(string(), string()) -> boolean().
xaf_check_comments_preserved(Before, After) ->
    case (Before =:= After) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                SbB = xaf_shebang_end(Before),
                SbA = xaf_shebang_end(After),
                ((al_sub(Before, 0, SbB) =:= al_sub(After, 0, SbA)) andalso
                    (xaf_collect_cmts_loop(Before, SbB, al_len(Before), nil) =:= xaf_collect_cmts_loop(After, SbA, al_len(After), nil)))
            end
    end.

%% Self-test assertion checking exact formatted output, lossless comment preservation, and idempotency.
% !caps: !io
% -spec xaf_st_case(string(), string(), string(), list()) -> boolean().
xaf_st_case(Name, Src, Expected, Flags) ->
    {values, Ok, Chg, Out} = xaf_format_source(Src, Flags),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> print(("[FAIL] " ++ Name ++ ": parse error: " ++ Chg)),
        nil;
        false -> case (not (Out =:= Expected)) of
            true -> print(("[FAIL] " ++ Name ++ "\n  expected:\n" ++ Expected ++ "\n  got:\n" ++ Out)),
            nil;
            false -> case (not al_truthy(xaf_check_comments_preserved(Src, Out))) of
                true -> print(("[FAIL] " ++ Name ++ ": comment mismatch")),
                nil;
                false -> {values, Ok2, Chg2, Out2} = xaf_format_source(Out, Flags),
                case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (Out2 =:= Out))) of
                    true ->
                        print(("[FAIL] " ++ Name ++ ": not idempotent\n" ++ Out2)),
                        nil;
                    false ->
                        print(("  [PASS] " ++ Name)),
                        true
                end
            end
        end
    end.

%% Self-test assertion verifying parse success, comment preservation, and idempotency without pinning exact layout.
% !caps: !io
% -spec xaf_st_cmt_ok(string(), string(), list()) -> boolean().
xaf_st_cmt_ok(Name, Src, Flags) ->
    {values, Ok, Chg, Out} = xaf_format_source(Src, Flags),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> print(("[FAIL] " ++ Name ++ ": parse error: " ++ Chg)),
        nil;
        false -> case (not al_truthy(xaf_check_comments_preserved(Src, Out))) of
            true -> print(("[FAIL] " ++ Name ++ ": comment mismatch\n  got:\n" ++ Out)),
            nil;
            false -> {values, Ok2, Chg2, Out2} = xaf_format_source(Out, Flags),
            case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (Out2 =:= Out))) of
                true ->
                    print(("[FAIL] " ++ Name ++ ": not idempotent\n  out1:\n" ++ Out ++ "\n  out2:\n" ++ Out2)),
                    nil;
                false ->
                    print(("  [PASS] " ++ Name)),
                    true
            end
        end
    end.

%% Self-test assertion verifying that malformed source is cleanly rejected by the parser.
% !caps: !io
% -spec xaf_st_parse_err(string(), string(), list()) -> boolean().
xaf_st_parse_err(Name, Src, Flags) ->
    {values, Ok, Chg, Out} = xaf_format_source(Src, Flags),
    case (Ok =:= nil orelse Ok =:= []) of
        true ->
            print(("  [PASS] " ++ Name)),
            true;
        false ->
            print(("[FAIL] " ++ Name ++ ": expected parse error, got ok")),
            nil
    end.

%% Self-test suite covering Tier 1 (`when`/`unless`/`when-let`/`if-let`) and Tier 2 template macro folding.
% !caps: (!io !fs !exec)
xaf_run_fold_self_tests() ->
    All = al_vec([true, true, true, true, nil, nil]),
    AllFold = al_vec([true, true, true, true, true, nil]),
    xaf_all_pass(
        [xaf_st_case(
            "fold-t1-when-single",
            "(import macros)\n(def f (x)\n  (if (> x 0)\n    (print x)\n    nil))\n",
            "(import macros)\n(def f (x)\n  (when (> x 0) (print x)))\n",
            AllFold
        ), xaf_st_case(
            "fold-t1-when-progn",
            "(import macros)\n(def f (x)\n  (if (> x 0)\n    (progn\n      (a x)\n      (b x))\n    nil))\n",
            "(import macros)\n(def f (x)\n  (when (> x 0)\n    (a x)\n    (b x)))\n",
            AllFold
        ), xaf_st_case(
            "fold-t1-unless-single",
            "(import macros)\n(def f (x)\n  (if (= x 0)\n    nil\n    (print x)))\n",
            "(import macros)\n(def f (x)\n  (unless (= x 0) (print x)))\n",
            AllFold
        ), xaf_st_case(
            "fold-t1-unless-progn",
            "(import macros)\n(def f (x)\n  (if (= x 0)\n    nil\n    (progn\n      (a x)\n      (b x))))\n",
            "(import macros)\n(def f (x)\n  (unless (= x 0)\n    (a x)\n    (b x)))\n",
            AllFold
        ), xaf_st_case(
            "fold-t1-when-let-single",
            "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (+ v 1)\n      nil)))\n",
            "(import macros)\n(def f (m k)\n  (when-let (v (get m k)) (+ v 1)))\n",
            AllFold
        ), xaf_st_case(
            "fold-t1-when-let-progn",
            "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (progn\n        (print v)\n        (+ v 1))\n      nil)))\n",
            "(import macros)\n(def f (m k)\n  (when-let (v (get m k))\n    (print v)\n    (+ v 1)))\n",
            AllFold
        ), xaf_st_case(
            "fold-t1-if-let",
            "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (+ v 1)\n      0)))\n",
            "(import macros)\n(def f (m k)\n  (if-let (v (get m k))\n    (+ v 1)\n    0))\n",
            AllFold
        ), xaf_st_case(
            "fold-t1-qualified-alias",
            "(import macros :as m)\n(def f (a b tbl k)\n  (list\n    (if a (g1) nil)\n    (if b nil (g2))\n    (let ((v (get tbl k)))\n      (if v (+ v 1) nil))\n    (let ((w (get tbl k)))\n      (if w (+ w 2) 0))))\n",
            "(import macros :as m)\n(def f (a b tbl k)\n  (list (m/when a (g1))\n    (m/unless b (g2))\n    (m/when-let (v (get tbl k)) (+ v 1))\n    (m/if-let (w (get tbl k))\n      (+ w 2)\n      0)))\n",
            AllFold
        ), xaf_st_case(
            "fold-t1-only-filter",
            "(import macros :only (when))\n(def f (a b m k)\n  (list\n    (if a 1 nil)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n",
            "(import macros :only (when))\n(def f (a b m k)\n  (list (when a 1)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n",
            AllFold
        ), xaf_st_unchanged(
            "fold-t1-default-flag-off",
            "(import macros)\n(def f (a m k)\n  (list\n    (if a 1 nil)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n",
            All
        ), xaf_st_unchanged(
            "fold-t1-no-import-macros",
            "(def f (a b m k)\n  (list\n    (if a 1 nil)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) nil))\n    (let ((w (get m k)))\n      (if w (+ w 1) 0))))\n",
            AllFold
        ), xaf_st_unchanged(
            "fold-t1-if-let-free-in-else-blocked",
            "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) (list v))))\n",
            AllFold
        ), xaf_st_case(
            "fold-t1-shadowed-blocked",
            "(import macros)\n(def unless (a b) b)\n(def f1 (when x)\n  (if x 1 nil))\n(def f2 (if x)\n  (if x 1 nil))\n(def f3 (let m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) 0)))\n(def f4 (progn x)\n  (if x (progn 1 2) nil))\n(def f5 (x a)\n  (match x\n    ((Mk when) (if a 1 nil))))\n(def f6 (x)\n  (if x nil 42))\n",
            "(import macros)\n(def unless (a b) b)\n(def f1 (when x)\n  (if x 1 nil))\n(def f2 (if x)\n  (if x 1 nil))\n(def f3 (let m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) 0)))\n(def f4 (progn x)\n  (when x (progn 1 2)))\n(def f5 (x a)\n  (match x\n    ((Mk when) (if a 1 nil))))\n(def f6 (x)\n  (if x nil 42))\n",
            AllFold
        ), xaf_st_unchanged(
            "fold-t1-skip-quote-contract-defmacro-vec",
            "(import macros)\n(defmacro my-m (c)\n  `(if ,c 1 nil))\n(def f ((x int)) -> int\n  (requires (if (> x 0) t nil))\n  (ensures (if (> result 0) t nil))\n  (list '(if x 1 nil) #((if x 1 nil))))\n",
            AllFold
        ), xaf_st_unchanged(
            "fold-t1-comment-in-discarded-wrapper",
            "(import macros)\n(def f (c m k)\n  (list\n    (if c\n      (a)\n      ;; keep-else-cmt\n      nil)\n    (if c (a) nil ; keep-eol\n      )\n    (let ((v (get m k))) ; keep-bnds-eol\n      (if v (+ v 1) 0))))\n",
            AllFold
        ), xaf_st_case(
            "fold-t1-nested-compose-idempotent",
            "(import macros)\n(def f (a b)\n  (let ((v (if a 1 nil)))\n    (if v\n      (progn\n        (if b nil 2)\n        (let ((x 1))\n          (let ((y 2))\n            (+ v x y))))\n      nil)))\n",
            "(import macros)\n(def f (a b)\n  (when-let (v (when a 1))\n    (unless b 2)\n    (let* ((x 1)\n           (y 2))\n      (+ v x y))))\n",
            AllFold
        ), xaf_st_case(
            "fold-t2-1arg-and-2arg",
            "(defmacro inc1 (x)\n  `(+ ,x 1))\n(defmacro add-mul (a b)\n  `(+ (* ,a 2) ,b))\n(def f (n y)\n  (list (+ n 1) (+ (* n 2) (+ y 1))))\n",
            "(defmacro inc1 (x)\n  `(+ ,x 1))\n(defmacro add-mul (a b)\n  `(+ (* ,a 2) ,b))\n(def f (n y)\n  (list (inc1 n) (add-mul n (inc1 y))))\n",
            AllFold
        ), xaf_st_case(
            "fold-t2-repeated-param-pure-vs-impure",
            "(defmacro sq (x)\n  `(* ,x ,x))\n(def f (a)\n  (list (* (+ a 1) (+ a 1)) (* (next-id) (next-id))))\n",
            "(defmacro sq (x)\n  `(* ,x ,x))\n(def f (a)\n  (list (sq (+ a 1)) (* (next-id) (next-id))))\n",
            AllFold
        ), xaf_st_case(
            "fold-t2-keeps-typed-binder-arguments",
            "(defmacro bind-some (v init) `(let ((,v ,init)) (+ (* 100 2) 500)))\n(def demo (n) (let (((x i64) n)) (+ (* 100 2) 500)))\n",
            "(defmacro bind-some (v init) `(let ((,v ,init)) (+ (* 100 2) 500)))\n(def demo (n)\n  (bind-some (x i64) n))\n",
            AllFold
        ), xaf_st_unchanged(
            "fold-t2-keeps-special-form-head-under-shadowing",
            "(defmacro guarded-lambda (value) `(lambda (fn#) (list (fn# t 120 232) (+ ,value 99) 130)))\n(def demo (n)\n  (lambda (if) (list (if t 120 232) (+ n 99) 130)))\n",
            AllFold
        ), xaf_st_case(
            "fold-t2-auto-gensym",
            "(defmacro dbl-let (x)\n  `(let ((tmp# ,x))\n     (+ tmp# tmp#)))\n(def f (y)\n  (let ((v (compute y)))\n    (+ v v)))\n",
            "(defmacro dbl-let (x)\n  `(let ((tmp# ,x))\n     (+ tmp# tmp#)))\n(def f (y)\n  (dbl-let (compute y)))\n",
            AllFold
        ), xaf_st_case(
            "fold-t2-auto-gensym-capture-blocked",
            "(defmacro let-plus (x body)\n  `(let ((tmp# ,x))\n     (+ tmp# ,body)))\n(def f (y)\n  (list\n    (let ((v 10))\n      (+ v (+ v 1)))\n    (let ((v 10))\n      (+ v (+ y 1)))))\n",
            "(defmacro let-plus (x body)\n  `(let ((tmp# ,x))\n     (+ tmp# ,body)))\n(def f (y)\n  (list\n    (let ((v 10))\n      (+ v (+ v 1)))\n    (let-plus 10 (+ y 1))))\n",
            AllFold
        ), xaf_st_unchanged(
            "fold-t2-shadowed-macro-and-head-blocked",
            "(defmacro inc1 (x)\n  `(+ ,x 1))\n(def f (inc1 n)\n  (+ n 1))\n(def g (+ n)\n  (+ n 1))\n",
            AllFold
        ), xaf_st_cmt_ok(
            "fold-t2-wrapper-comment-preserved",
            "(defmacro inc1 (x)\n  `(+ ,x 1))\n(def f (a b)\n  (list\n    (+ a ; keep-wrapper-cmt\n       1)\n    (+ (* a ; inside-arg\n          b)\n       1)))\n",
            AllFold
        ), xaf_st_unchanged(
            "fold-t1-fail-closed-except-and-local-macros",
            "(import macros :except (when))\n(def f (x)\n  (if x 1 nil))\n",
            AllFold
        ), xaf_st_case(
            "fold-t1-module-scoping",
            "(import macros)\n(module m1\n  (def f (x)\n    (if x 1 nil)))\n(module m2\n  (import macros :as mm)\n  (def g (x)\n    (if x 1 nil)))\n(def top (x)\n  (if x 1 nil))\n",
            "(import macros)\n(module m1\n  (def f (x)\n    (if x 1 nil)))\n(module m2\n  (import macros :as mm)\n  (def g (x)\n    (mm/when x 1)))\n(def top (x)\n  (when x 1))\n",
            AllFold
        ), xaf_st_unchanged(
            "fold-t1-invalid-binders-blocked",
            "(import macros)\n(def f (m k)\n  (list\n    (let (((v int) (get m k)))\n      (if v (+ v 1) 0))\n    (let ((__xa_v (get m k)))\n      (if __xa_v (+ __xa_v 1) 0))))\n",
            AllFold
        ), xaf_st_case(
            "fold-t2-gs-bijection-and-literal-collision",
            "(defmacro pair-add (x y)\n  `(let ((a# ,x) (b# ,y))\n     (+ a# b#)))\n(defmacro add-y (x)\n  `(let ((tmp# ,x))\n     (+ tmp# y)))\n(def f (y)\n  (list\n    (let ((u 1) (v 2))\n      (+ u v))\n    (let ((y 10))\n      (+ y y))\n    (let ((v 10))\n      (+ v y))))\n",
            "(defmacro pair-add (x y)\n  `(let ((a# ,x) (b# ,y))\n     (+ a# b#)))\n(defmacro add-y (x)\n  `(let ((tmp# ,x))\n     (+ tmp# y)))\n(def f (y)\n  (list (pair-add 1 2)\n    (let ((y 10))\n      (+ y y))\n    (add-y 10)))\n",
            AllFold
        ), xaf_st_unchanged(
            "fold-t2-invalid-templates-and-cmt-reorder-blocked",
            "(defmacro bad-rest (x &rest ys) `(+ ,x 1))\n(defmacro bad-spl (xs) `(list ,@xs))\n(defmacro bad-unused (x y) `(+ ,x 1))\n(defmacro bad-gs (x) `(+ free# ,x))\n(defmacro dup (x) `(+ ,x 1))\n(defmacro dup (x) `(+ ,x 2))\n(defmacro rev-sub (a b) `(- ,b ,a))\n(def f (x y)\n  (list (+ x 1) (+ x 2)\n    (- (+ x ; c1\n          1)\n       (+ y ; c2\n          2))))\n",
            AllFold
        )]
    ).

%% Count non-overlapping occurrences of a substring to verify folded macro call counts in tests.
xaf_st_count_substr(Hay, Needle, Pos, Acc) ->
    Hit = string_find(Hay, Needle, Pos),
    case (Hit < 0) of
        true -> Acc;
        false -> xaf_st_count_substr(Hay, Needle, al_wrap((Hit + al_len(Needle))), al_wrap((Acc + 1)))
    end.

%% Self-test helper verifying macro discovery, expected match/arity stats, round-trip folding, and idempotency.
% !caps: !io
xaf_st_disc_roundtrip(Name, Src, Dcfg, ExpMatches, ExpArity, ReqSubstr) ->
    {values, Ok, Out, Top} = xaf_discover_sources([al_cons("test.aln", Src)], Dcfg),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> print(("[FAIL] " ++ Name ++ ": discover error: " ++ Out)),
        nil;
        false -> case (Top =:= nil orelse Top =:= []) of
            true -> print(("[FAIL] " ++ Name ++ ": no candidates discovered\n" ++ Out)),
            nil;
            false -> C0 = al_car(Top),
            Gain = al_at(C0, 0),
            Matches = al_at(C0, 1),
            Arity = al_at(C0, 2),
            Pfx = al_at(Dcfg, 1),
            Mcall = ("(" ++ Pfx ++ "1 "),
            Combined = (Out ++ "\n\n" ++ Src),
            AllFold = case al_truthy(al_at(Dcfg, 4)) of
                true -> al_vec([nil, nil, nil, nil, true, true]);
                false -> al_vec([true, true, true, true, true, nil])
            end,
            case (not (Matches =:= ExpMatches)) of
                true -> print(("[FAIL] " ++ Name ++ ": expected matches=" ++ al_str(ExpMatches) ++ " got " ++ al_str(Matches) ++ "\n" ++ Out)),
                nil;
                false -> case (not (Arity =:= ExpArity)) of
                    true -> print(("[FAIL] " ++ Name ++ ": expected arity=" ++ al_str(ExpArity) ++ " got " ++ al_str(Arity) ++ "\n" ++ Out)),
                    nil;
                    false -> case (Gain =< 0) of
                        true -> print(("[FAIL] " ++ Name ++ ": expected gain>0 got " ++ al_str(Gain))),
                        nil;
                        false -> case ((al_len(ReqSubstr) > 0) andalso (string_find(Out, ReqSubstr, 0) < 0)) of
                            true -> print(("[FAIL] " ++ Name ++ ": missing '" ++ ReqSubstr ++ "' in:\n" ++ Out)),
                            nil;
                            false -> {values, Fok, Fchg, Fout} = xaf_format_source(Combined, AllFold),
                            case ((Fok =:= nil orelse Fok =:= []) orelse (Fchg =:= nil orelse Fchg =:= [])) of
                                true -> print(("[FAIL] " ++ Name ++ ": fold-macros failed or made no change\n" ++ Out)),
                                nil;
                                false -> case (not (xaf_st_count_substr(Fout, Mcall, 0, 0) =:= ExpMatches)) of
                                    true -> print(("[FAIL] " ++ Name ++ ": expected " ++ al_str(ExpMatches) ++ " folded calls, got:\n" ++ Fout)),
                                    nil;
                                    false -> case (not al_truthy(xaf_check_comments_preserved(Combined, Fout))) of
                                        true -> print(("[FAIL] " ++ Name ++ ": comment drift during fold")),
                                        nil;
                                        false -> {values, Fok2, Fchg2, Fout2} = xaf_format_source(Fout, AllFold),
                                        case ((Fok2 =:= nil orelse Fok2 =:= []) orelse (not (Fout2 =:= Fout))) of
                                            true ->
                                                print(("[FAIL] " ++ Name ++ ": fold not idempotent")),
                                                nil;
                                            false ->
                                                print(("  [PASS] " ++ Name)),
                                                true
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

%% Self-test suite covering LGG discovery, purity-safe collapsing, scoped holes, tie-breaking, and guards.
% !caps: (!io !fs !exec)
xaf_run_discover_self_tests() ->
    Dcfg1 = al_vec([true, "auto-mac-", 10, 1, nil]),
    DcfgLow = al_vec([true, "auto-mac-", 1, 15, nil]),
    Higher = al_vec([true, "auto-mac-", 1, 1, true]),
    xaf_all_pass(
        [xaf_st_disc_roundtrip(
            "discover-pure-pattern-and-fold",
            "(def f (a b c d)\n  ;; keep-fn-cmt\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))))\n",
            Dcfg1,
            4,
            1,
            "(defmacro auto-mac-1 (p0)"
        ), xaf_st_disc_roundtrip(
            "discover-auto-gensym-let-and-fold",
            "(def g (x y z w)\n  ;; keep-let-cmt\n  (list\n    (let ((a (f1 x))) (if (null a) 0 (+ a 1)))\n    (let ((b (f2 y))) (if (null b) 0 (+ b 1)))\n    (let ((c (f3 z))) (if (null c) 0 (+ c 1)))\n    (let ((d (f4 w))) (if (null d) 0 (+ d 1)))))\n",
            Dcfg1,
            4,
            1,
            "v0#"
        ), xaf_st_disc_roundtrip(
            "discover-impure-no-merge",
            "(def h (x y z w)\n  (list\n    (if (eq (tick1 x) 0) (+ (tick1 x) 1) -1)\n    (if (eq (tick2 y) 0) (+ (tick2 y) 1) -1)\n    (if (eq (tick3 z) 0) (+ (tick3 z) 1) -1)\n    (if (eq (tick4 w) 0) (+ (tick4 w) 1) -1)))\n",
            Dcfg1,
            4,
            2,
            "(defmacro auto-mac-1 (p0 p1)"
        ), xaf_st_disc_roundtrip(
            "discover-pure-repeated-param-merge",
            "(def p (x y z w)\n  (list\n    (if (eq (+ x 1) 0) (* (+ x 1) 2) -1)\n    (if (eq (- y 2) 0) (* (- y 2) 2) -1)\n    (if (eq (* z 3) 0) (* (* z 3) 2) -1)\n    (if (eq (fx+ w 4) 0) (* (fx+ w 4) 2) -1)))\n",
            Dcfg1,
            4,
            1,
            "(defmacro auto-mac-1 (p0)"
        ), xaf_st_disc_roundtrip(
            "discover-scoped-let-hole",
            "(def demo ()\n  (list\n    (let ((a (list 1 2 3)))\n      (if (and (pairp a) (pairp (cdr a)))\n        (list 'ok (car a) (len a) (+ (len a) 1))\n        (list 'empty nil 0 0)))\n    (let ((b (list 4 5 6)))\n      (if (and (pairp b) (pairp (cdr b)))\n        (list 'ok (car b) (len b) (len (reverse b)))\n        (list 'empty nil 0 0)))\n    (let ((c (list 7 8 9)))\n      (if (and (pairp c) (pairp (cdr c)))\n        (list 'ok (car c) (len c) (* (len c) 2))\n        (list 'empty nil 0 0)))\n    (let ((d (list 10 11 12)))\n      (if (and (pairp d) (pairp (cdr d)))\n        (list 'ok (car d) (len d) (car (reverse d)))\n        (list 'empty nil 0 0)))))\n",
            Higher,
            4,
            5,
            "(let ((,b0"
        ), xaf_st_disc_roundtrip(
            "discover-scoped-lambda-hole",
            "(def f ()\n  (list\n    (lambda (a) (if (and (pairp a) (pairp (cdr a))) (list 'ok (car a) (len a) (+ (len a) 1)) (list 'empty nil 0 0)))\n    (lambda (b) (if (and (pairp b) (pairp (cdr b))) (list 'ok (car b) (len b) (len (reverse b))) (list 'empty nil 0 0)))\n    (lambda (c) (if (and (pairp c) (pairp (cdr c))) (list 'ok (car c) (len c) (* (len c) 2)) (list 'empty nil 0 0)))\n    (lambda (d) (if (and (pairp d) (pairp (cdr d))) (list 'ok (car d) (len d) (car (reverse d))) (list 'empty nil 0 0)))))\n",
            Higher,
            4,
            2,
            "(lambda (,b0)"
        ), xaf_st_disc_roundtrip(
            "discover-refine-outlier-bucket",
            "(def demo (x y z w)\n  (list\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr x))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr y))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr z))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (mod w 8) 10) 20) 30) 41)))\n",
            Higher,
            3,
            1,
            "(mod (* (+ (fx+ (fx* (len (reverse (cdr ,p0)))"
        ), xaf_st_disc_roundtrip(
            "discover-fold-before-formatting",
            "(def demo (a b c d)\n  (list (if (pairp a) (if (pairp (cdr a)) (+ (len a) 1) 0) 0)\n        (if (pairp b) (if (pairp (cdr b)) (+ (len b) 1) 0) 0)\n        (if (pairp c) (if (pairp (cdr c)) (+ (len c) 1) 0) 0)\n        (if (pairp d) (if (pairp (cdr d)) (+ (len d) 1) 0) 0)))\n",
            Higher,
            4,
            1,
            "(if (pairp ,p0)"
        ), xaf_st_disc_roundtrip(
            "discover-fold-excludes-shadowing",
            "(defvar z 2)\n(def demo (a b c d)\n  (list (if (pairp a) (+ (len a) z) (car (cons z a)))\n        (if (pairp b) (+ (len b) z) (car (cons z b)))\n        (if (pairp c) (+ (len c) z) (car (cons z c)))\n        (let ((z 9))\n          (if (pairp d) (+ (len d) z) (car (cons z d))))))\n",
            Higher,
            3,
            1,
            "(+ (len ,p0) z)"
        ), begin
            Src = "(import external)\n(def demo (a b c d)\n  (list (if (pairp a) (+ (len a) 2) (car (cons 3 a)))\n        (if (pairp b) (+ (len b) 2) (car (cons 3 b)))\n        (if (pairp c) (+ (len c) 2) (car (cons 3 c)))\n        (if (pairp d) (+ (len d) 2) (car (cons 3 d)))))\n",
            Macro = "(defmacro auto-mac-1 (p0) `(if (pairp ,p0) (+ (len ,p0) 2) (car (cons 3 ,p0))))\n",
            {values, Ok, Out, Top} = xaf_discover_sources([al_cons("test.aln", Src)], Higher),
            case (al_truthy(Ok) andalso (Top =:= nil orelse Top =:= [])) of
                true ->
                    xaf_st_unchanged(
                        "discover-blocks-opaque-import-collision",
                        (Macro ++ Src),
                        al_vec([nil, nil, nil, nil, true, true])
                    );
                false ->
                    print(("[FAIL] discover-blocks-opaque-import-collision:\n" ++ Out)),
                    nil
            end
        end, begin
            SrcSkip = "(defmacro m (x) `(if (null ,x) 0 ,x))\n(def f ((a int) (b int)) -> int\n  (requires (if (null a) 0 a))\n  (ensures (if (null b) 0 b))\n  (list\n    '(if (null a) 0 a)\n    #((if (null a) 0 a) (if (null b) 0 b))\n    (if (null a) 0 a)\n    (if (null b) 0 b)\n    (if (null a) ; wrapper-cmt-1\n      0 a)\n    (if (null b) ; wrapper-cmt-2\n      0 b)))\n",
            {values, Ok_1, Out_1, Top_1} = xaf_discover_sources([al_cons("skip.aln", SrcSkip)], DcfgLow),
            case (al_truthy(Ok_1) andalso (Top_1 =:= nil orelse Top_1 =:= [])) of
                true ->
                    print("  [PASS] discover-skip-nonexpr-and-wrapper-cmt"),
                    true;
                false ->
                    print(("[FAIL] discover-skip-nonexpr-and-wrapper-cmt: expected 0 cands\n" ++ Out_1)),
                    nil
            end
        end, begin
            S1 = "(def f1 (a b)\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (+ (* a 2) 3)\n    (+ (* b 2) 3)))\n",
            S2 = "(def f2 (c d)\n  (list\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))\n    (+ (* c 2) 3)\n    (+ (* d 2) 3)))\n",
            Pairs = [al_cons("a.aln", S1), al_cons("b.aln", S2)],
            DcfgC = al_vec([true, "my-mac-", 1, 1, nil]),
            {values, Ok1, Out1, Top1} = xaf_discover_sources(Pairs, DcfgC),
            {values, Ok2, Out2, Top2} = xaf_discover_sources(Pairs, DcfgC),
            case (al_truthy(Ok1) andalso
                al_truthy(Ok2) andalso
                (Out1 =:= Out2) andalso
                (xaf_list_len(Top1) =:= 1) andalso
                (string_find(Out1, "(defmacro my-mac-1 ", 0) >= 0) andalso
                (string_find(Out1, "files=2", 0) >= 0)) of
                true ->
                    print("  [PASS] discover-deterministic-multifile-prefix-max"),
                    true;
                false ->
                    print(("[FAIL] discover-deterministic-multifile-prefix-max:\n" ++ Out1)),
                    nil
            end
        end, begin
            SrcTie = "(def t1 (a b c d)\n  (list\n    (zb (+ a 1) 2) (zb (+ b 1) 2) (zb (+ c 1) 2) (zb (+ d 1) 2)\n    (za (+ a 1) 2) (za (+ b 1) 2) (za (+ c 1) 2) (za (+ d 1) 2)))\n",
            {values, Ok_2, Out_2, Top_2} = xaf_discover_sources([al_cons("tie.aln", SrcTie)], DcfgLow),
            case (al_truthy(Ok_2) andalso
                (xaf_list_len(Top_2) =:= 2) andalso
                (al_at(al_car(Top_2), 4) =:= "(za (+ ,p0 1) 2)") andalso
                (al_at(al_car(al_cdr(Top_2)), 4) =:= "(zb (+ ,p0 1) 2)")) of
                true ->
                    print("  [PASS] discover-tiebreak-lexicographic"),
                    true;
                false ->
                    print(("[FAIL] discover-tiebreak-lexicographic:\n" ++ Out_2)),
                    nil
            end
        end]
    ).

%% Regression suite locking in adversarial-audit fixes for module scoping, capture, gensym bijection, and `->>` safety.
% !caps: (!io !fs !exec)
xaf_run_audit_regression_tests() ->
    AllFold = al_vec([true, true, true, true, true, nil]),
    DcfgLow = al_vec([true, "auto-mac-", 1, 15, nil]),
    xaf_all_pass(
        [xaf_st_unchanged(
            "audit-c1-mod-local-t2-blocked",
            "(def helper (x) (+ x 1000))\n(module m (export run)\n  (def helper (x) (+ x 1))\n  (defmacro inc-h (x) `(helper (+ ,x 2)))\n  (def run () (helper (+ 5 2))))\n",
            AllFold
        ), xaf_st_unchanged(
            "audit-c1-imported-and-aliased-t2-blocked",
            "(module foo (export bar) (def bar (x) (+ x 10)))\n(import foo)\n(import foo :as f)\n(defmacro m1 (x) `(bar (+ ,x 1)))\n(defmacro m2 (x) `(f/bar (+ ,x 1)))\n(def main () (list (bar (+ 5 1)) (f/bar (+ 5 1))))\n",
            AllFold
        ), xaf_st_case(
            "audit-c2-binder-shadows-import-blocked",
            "(import macros)\n(module foo (export bar) (def bar () 999))\n(import foo)\n(defmacro bind-bar (x b) `(let ((bar ,x)) ,b))\n(def main ()\n  (list\n    (let ((when 7)) (if when (+ when 1) nil))\n    (let ((bar 7)) (if bar (+ bar 1) nil))\n    (let ((bar 5)) (+ bar 1))))\n",
            "(import macros)\n(module foo (export bar) (def bar () 999))\n(import foo)\n(defmacro bind-bar (x b) `(let ((bar ,x)) ,b))\n(def main ()\n  (list (let ((when 7)) (if when (+ when 1) nil))\n    (let ((bar 7))\n      (when bar (+ bar 1)))\n    (let ((bar 5)) (+ bar 1))))\n",
            AllFold
        ), begin
            ST2 = "(defmacro m (x) `(list ,x :k#))\n(def main () (list 1 :k#))\n",
            SD = "(def f (a b c d)\n  (list\n    (list (+ a 2) ':tag# 0)\n    (list (+ b 2) ':tag# 0)\n    (list (+ c 2) ':tag# 0)\n    (list (+ d 2) ':tag# 0)))\n",
            Ok1 = xaf_st_unchanged("audit-c3-t2-trailing-hash-blocked", ST2, AllFold),
            {values, Dok, Dout, Dtop} = xaf_discover_sources([al_cons("c3.aln", SD)], DcfgLow),
            case (al_truthy(Ok1) andalso al_truthy(Dok) andalso (string_find(Dout, ":tag#", 0) < 0)) of
                true ->
                    print("  [PASS] audit-c3-discover-trailing-hash-blocked"),
                    true;
                false ->
                    print(("[FAIL] audit-c3-discover-trailing-hash-blocked:\n" ++ Dout)),
                    nil
            end
        end, xaf_st_case(
            "audit-h4-import-source-order",
            "(def f (x) (if x 1 nil))\n(import macros :only (when))\n(def g (x)\n  (list (if x 1 nil) (if x nil 42)))\n(import macros :as m)\n(def h (x)\n  (if x nil 42))\n",
            "(def f (x) (if x 1 nil))\n(import macros :only (when))\n(def g (x)\n  (list (when x 1) (if x nil 42)))\n(import macros :as m)\n(def h (x)\n  (m/unless x 42))\n",
            AllFold
        ), begin
            ST2_1 = "(defmacro m (x) `(lambda (+) (list ,x ,x 0 0)))\n(def f (a) (lambda (+) (list (+ a) (+ a) 0 0)))\n",
            SD_1 = "(def f (a b c d)\n  (list\n    (lambda (+) (list (+ a) (+ a) 0 0))\n    (lambda (+) (list (+ b) (+ b) 0 0))\n    (lambda (+) (list (+ c) (+ c) 0 0))\n    (lambda (+) (list (+ d) (+ d) 0 0))))\n",
            Ok1_1 = xaf_st_unchanged("audit-h5-t2-nested-shadowed-purity", ST2_1, AllFold),
            {values, Dok_1, Dout_1, Dtop_1} = xaf_discover_sources([al_cons("h5.aln", SD_1)], DcfgLow),
            case (al_truthy(Ok1_1) andalso
                al_truthy(Dok_1) andalso
                (string_find(Dout_1, "(list ,p0 ,p0 0 0)", 0) < 0)) of
                true ->
                    print("  [PASS] audit-h5-discover-nested-shadowed-purity"),
                    true;
                false ->
                    print(("[FAIL] audit-h5-discover-nested-shadowed-purity:\n" ++ Dout_1)),
                    nil
            end
        end, begin
            SCol = "(def auto-mac-1 (x) (+ x 99))\n(def f (a b c d)\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))))\n",
            {values, Dok_2, Dout_2, Dtop_2} = xaf_discover_sources([al_cons("h6.aln", SCol)], al_vec([true, "auto-mac-", 10, 1, nil])),
            case (al_truthy(Dok_2) andalso
                (string_find(Dout_2, "(defmacro auto-mac-2 (p0)", 0) >= 0) andalso
                (string_find(Dout_2, "(defmacro auto-mac-1 ", 0) < 0)) of
                true ->
                    print("  [PASS] audit-h6-discover-collision-free-name"),
                    true;
                false ->
                    print(("[FAIL] audit-h6-discover-collision-free-name:\n" ++ Dout_2)),
                    nil
            end
        end, xaf_st_unchanged(
            "audit-m7-parallel-dup-binder-blocked",
            "(defmacro m (x y) `(let ((a# ,x) (u ,y)) a#))\n(def f () (let ((u 10) (u 20)) u))\n",
            AllFold
        ), begin
            {values, Okb, Vb} = xaf_disc_parse_nonneg_int("999999999999999999999999999"),
            case (Okb =:= nil orelse Okb =:= []) of
                true ->
                    print("  [PASS] audit-m8-bigint-cli-rejected"),
                    true;
                false ->
                    print("[FAIL] audit-m8-bigint-cli-rejected"),
                    nil
            end
        end, begin
            SSt = "(import macros)\n(struct when x y)\n(def f (v) (if v 1 nil))\n",
            SAn = "(def f (r0)\n  (list\n    (if (and (not (null r0)) (eq (car r0) 'a)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'b)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'c)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'd)) (cdr r0) nil)))\n",
            Ok1_2 = xaf_st_unchanged("audit-m9-untyped-struct-shadows-when", SSt, AllFold),
            {values, Dok_3, Dout_3, Dtop_3} = xaf_discover_sources([al_cons("an.aln", SAn)], DcfgLow),
            case (al_truthy(Ok1_2) andalso al_truthy(Dok_3) andalso (Dtop_3 =:= nil orelse Dtop_3 =:= [])) of
                true ->
                    print("  [PASS] audit-non-anaphoric-r0-filtered"),
                    true;
                false ->
                    print(("[FAIL] audit-non-anaphoric-r0-filtered:\n" ++ Dout_3)),
                    nil
            end
        end, xaf_st_unchanged(
            "audit-r2-h1-anaphoric-mac-t1-blocked",
            "(import macros)\n(defmacro getv () `v)\n(def k2 (v c)\n  (let ((v (car c)))\n    (if v (+ v 1) (getv))))\n",
            AllFold
        ), xaf_st_unchanged(
            "audit-r2-h1-anaphoric-mac-t2-blocked",
            "(defmacro getv () `v)\n(defmacro or2 (e d) `(let ((r# ,e)) (if r# r# ,d)))\n(def k3 (v c)\n  (let ((v (car c)))\n    (if v v (list (getv) 0))))\n",
            AllFold
        ), xaf_st_unchanged(
            "audit-r2-h2-thread-step-not-folded",
            "(defmacro inc1 (a) `(+ ,a 1))\n(def f () (->> 10 (+ 5 1)))\n",
            AllFold
        ), begin
            SJ = "(defmacro inc1 (a) `(+ ,a 1))\n(def f (x)\n  (let* ((a (g x))\n         (a (+ a 1)))\n    (h a)))\n",
            {values, Ok1_3, C1, O1} = xaf_format_source(SJ, AllFold),
            {values, Ok2, C2, O2} = xaf_format_source(O1, AllFold),
            case (al_truthy(Ok1_3) andalso
                al_truthy(Ok2) andalso
                (C2 =:= nil orelse C2 =:= []) andalso
                ((string_find(O1, "->>", 0) < 0) orelse (string_find(O1, "(inc1", 0) < 0))) of
                true ->
                    print("  [PASS] audit-r2-h2-thread-then-fold-idempotent"),
                    true;
                false ->
                    print(("[FAIL] audit-r2-h2-thread-then-fold-idempotent:\n" ++ O1 ++ "\n---\n" ++ O2)),
                    nil
            end
        end, xaf_st_unchanged(
            "audit-r2-m3-internal-sym-arg-blocked",
            "(defmacro pair1 (a) `(cons ,a 1))\n(def f () (cons '__xa_mod_top 1))\n",
            AllFold
        ), xaf_st_unchanged(
            "audit-r3-h4-template-user-mac-blocked",
            "(defmacro getv () `v)\n(defmacro or3 (e)\n  `(let ((r# ,e))\n     (if r# r# (list (getv) 0))))\n(def k2 (v c)\n  (let ((v (car c)))\n    (if v v (list (getv) 0))))\n",
            AllFold
        ), xaf_st_unchanged(
            "audit-r3-m5-shadowed-thread-step-not-folded",
            "(defmacro inc1 (a) `(+ ,a 1))\n(def f (->> x) (->> x (+ 5 1)))\n",
            AllFold
        ), xaf_st_unchanged(
            "audit-r3-l6-internal-sym-template-blocked",
            "(defmacro pair1 (a) `(cons ,a '__xa_mod_top))\n(def f () (cons 1 '__xa_mod_top))\n",
            AllFold
        ), begin
            SUp = "(def f1 (a) (+ (+ a 10) (+ __XA_FOO 20)))\n(def f2 (b) (+ (+ b 10) (+ __XA_BAR 20)))\n(def f3 (c) (+ (+ c 10) (+ __XA_BAZ 20)))\n(def f4 (d) (+ (+ d 10) (+ __XA_QUX 20)))\n",
            SBar = "(def f1 (a) (+ (+ a 10) (+ |\\_\\_xa_foo| 20)))\n(def f2 (b) (+ (+ b 10) (+ |\\_\\_xa_bar| 20)))\n(def f3 (c) (+ (+ c 10) (+ |\\_\\_xa_baz| 20)))\n(def f4 (d) (+ (+ d 10) (+ |\\_\\_xa_qux| 20)))\n",
            {values, Ok1_4, _O1, T1} = xaf_discover_sources([al_cons("up.aln", SUp)], DcfgLow),
            {values, Ok2_1, _O2, T2} = xaf_discover_sources([al_cons("bar.aln", SBar)], DcfgLow),
            case (al_truthy(Ok1_4) andalso
                al_truthy(Ok2_1) andalso
                (T1 =:= nil orelse T1 =:= []) andalso
                (T2 =:= nil orelse T2 =:= [])) of
                true ->
                    print("  [PASS] audit-r4-h1-upper-bar-internal-sym-discover-blocked"),
                    true;
                false ->
                    print("[FAIL] audit-r4-h1-upper-bar-internal-sym-discover-blocked"),
                    nil
            end
        end, begin
            AllDef = al_vec([true, true, true, true, nil, nil]),
            xaf_all_pass(
                [xaf_st_unchanged(
                    "audit-r4-4-cond-bar-t-let-blocked",
                    "(def f (a b)\n  (let ((|t| nil))\n    (if a 1 (if b 2 3))))\n",
                    AllDef
                ), xaf_st_unchanged(
                    "audit-r4-4-cond-bar-T-param-blocked",
                    "(def f (|T| a b)\n  (if a 1 (if b 2 3)))\n",
                    AllDef
                ), xaf_st_unchanged(
                    "audit-r4-4-cond-bar-t-test-blocked",
                    "(def f (a b)\n  (if |t| 1 (if b 2 3)))\n",
                    AllDef
                ), xaf_st_unchanged(
                    "audit-r4-4-fold-iflet-bar-t-blocked",
                    "(import macros)\n(def f (x)\n  (let ((|t| x))\n    (if |t| (+ |t| 1) 99)))\n",
                    AllFold
                ), xaf_st_unchanged(
                    "audit-r4-4-fold-iflet-bar-nil-empty-blocked",
                    "(import macros)\n(def f (x)\n  (list\n    (let ((|nil| x)) (if |nil| (+ |nil| 1) 99))\n    (let ((|| x)) (if || (+ || 1) 99))))\n",
                    AllFold
                ), xaf_st_case(
                    "audit-rev-h4-bar-pipe-bijective-let",
                    "(def f (x)\n  (let ((|\\|12| x) (|12| 99))\n    (let ((z (+ |\\|12| |12|)))\n      z)))\n",
                    "(def f (x)\n  (let* ((|\\|12| x)\n         (|12| 99)\n         (z (+ |\\|12| |12|)))\n    z))\n",
                    AllDef
                ), xaf_st_case(
                    "audit-rev-h4-fold-bar-pipe-nil-valid-binder",
                    "(import macros)\n(def f (x)\n  (let ((|\\|nil| x))\n    (if |\\|nil| (+ |\\|nil| 1) 99)))\n",
                    "(import macros)\n(def f (x)\n  (if-let (|\\|nil| x)\n    (+ |\\|nil| 1)\n    99))\n",
                    AllFold
                ), xaf_st_unchanged(
                    "audit-sol-4-par-let-inner-macro-not-letstar",
                    "(defmacro get-x () `x)\n(def main ()\n  (let ((x 10))\n    (let ((x 20) (y (get-x)))\n      (list x y))))\n",
                    AllDef
                ), xaf_st_unchanged(
                    "audit-sol-4-par-let-outer-macro-not-letstar",
                    "(defmacro get-x () `x)\n(def main (x)\n  (let ((x 20) (y (get-x)))\n    (let ((z 30))\n      (list x y z))))\n",
                    AllDef
                )]
            )
        end]
    ).

%% Regression: the in-place writer must refuse hard-linked and read-only files and leave them untouched.
% !caps: (!io !fs !exec)
xaf_st_atomic_guards() ->
    D0 = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/xaf_st.XXXXXX\") && printf %s \"$d\""
        ],
        ""
    ),
    D = al_nth(1, D0),
    Setup = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; cd \"$1\" && printf old > plain && printf old > hl && ln hl hl2 && printf old > ro && chmod 444 ro",
            "_",
            D
        ],
        ""
    ),
    RPlain = sys_exec(["/bin/sh", "-c", xaf_atomic_script(), "_", (D ++ "/plain")], "new"),
    RHl = sys_exec(["/bin/sh", "-c", xaf_atomic_script(), "_", (D ++ "/hl")], "new"),
    RRo = sys_exec(["/bin/sh", "-c", xaf_atomic_script(), "_", (D ++ "/ro")], "new"),
    Chk = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; cd \"$1\" && [ \"$(cat plain)\" = new ] && [ \"$(cat hl)\" = old ] && [ \"$(cat hl2)\" = old ] && [ \"$(cat ro)\" = old ]",
            "_",
            D
        ],
        ""
    ),
    _Rm = sys_exec(
        ["/bin/sh", "-c", "PATH=/usr/bin:/bin; chmod -R -- u+w \"$1\"; rm -rf -- \"$1\"", "_", D],
        ""
    ),
    Ok = ((al_nth(0, Setup) =:= 0) andalso
        (al_nth(0, RPlain) =:= 0) andalso
        (al_nth(0, RHl) =:= 1) andalso
        (al_nth(0, RRo) =:= 1) andalso
        (al_nth(0, Chk) =:= 0)),
    case al_truthy(Ok) of
        true ->
            print("  [PASS] in-place writer refuses hard-linked and read-only files"),
            true;
        false ->
            print("[FAIL] in-place writer guards (hard link / read-only)"),
            nil
    end.

%% Regression (Sol #1 + Rev-H1): CLI stdout preserves EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair, and separates multi-file stdout.
% !caps: (!io !fs !exec !try)
xaf_st_shebang_eof_stdout() ->
    D0 = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/xaf_sb.XXXXXX\") && printf %s \"$d\""
        ],
        ""
    ),
    D = al_nth(1, D0),
    SelfR = al_try(fun() -> sys_readlink("/proc/self/exe") end),
    SelfExe = case ((al_at(SelfR, 0) =:= ok) andalso
        is_list(al_at(SelfR, 1)) andalso
        (al_len(al_at(SelfR, 1)) > 0)) of
        true -> al_at(SelfR, 1);
        false -> al_car(sys_argv())
    end,
    FSb = (D ++ "/shebang.aln"),
    FOk = (D ++ "/ok.aln"),
    FOut = (D ++ "/out.bin"),
    FCmp = (D ++ "/cmp.bin"),
    UDir = (D ++ "/u"),
    _W1 = write_file(FSb, "#!"),
    _W2 = write_file(FOk, "(def f () 1)\n"),
    _Mu = sys_mkdir(UDir),
    RPipe = sys_exec([SelfExe, FSb], ""),
    RFile = sys_exec(["/bin/sh", "-c", "\"$1\" \"$2\" > \"$3\"", "_", SelfExe, FSb, FOut], ""),
    FileBytes = case (al_nth(0, RFile) =:= 0) of
        true -> read_file(FOut);
        false -> ""
    end,
    RCmp = sys_exec(
        ["/bin/sh", "-c", "(\"$1\" \"$2\"; printf 'AFTER\\n') > \"$3\"", "_", SelfExe, FSb, FCmp],
        ""
    ),
    CmpBytes = case (al_nth(0, RCmp) =:= 0) of
        true -> read_file(FCmp);
        false -> ""
    end,
    RUnlk = sys_exec(
        [
            "/bin/sh",
            "-c",
            "exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-",
            "_",
            SelfExe,
            FSb,
            UDir
        ],
        ""
    ),
    UEntries = sys_readdir(UDir),
    RSock = sys_exec(
        [
            "/bin/sh",
            "-c",
            "if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi",
            "_",
            SelfExe,
            FSb
        ],
        ""
    ),
    RMulti = sys_exec([SelfExe, FSb, FOk], ""),
    _Rm = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; rm -rf -- \"$1\"", "_", D], ""),
    Ok = ((al_nth(0, D0) =:= 0) andalso
        (al_nth(0, RPipe) =:= 0) andalso
        (al_nth(1, RPipe) =:= "#!") andalso
        (al_nth(0, RFile) =:= 0) andalso
        (FileBytes =:= "#!") andalso
        (al_nth(0, RCmp) =:= 0) andalso
        (CmpBytes =:= "#!AFTER\n") andalso
        (al_nth(0, RUnlk) =:= 0) andalso
        (al_nth(1, RUnlk) =:= "#!") andalso
        (UEntries =:= nil orelse UEntries =:= []) andalso
        (al_nth(0, RSock) =:= 0) andalso
        (al_nth(0, RMulti) =:= 0) andalso
        (al_nth(1, RMulti) =:= "#!\n(def f () 1)\n")),
    case al_truthy(Ok) of
        true ->
            print("  [PASS] cli-stdout-preserves-eof-only-shebang"),
            true;
        false ->
            print(("[FAIL] cli-stdout-preserves-eof-only-shebang (pipe=" ++ format_sexp(al_nth(1, RPipe)) ++ " file=" ++ format_sexp(FileBytes) ++ " cmp=" ++ format_sexp(CmpBytes) ++ " unlk=" ++ format_sexp(al_nth(1, RUnlk)) ++ " u-ent=" ++ format_sexp(UEntries) ++ " sock-rc=" ++ al_str(al_nth(0, RSock)) ++ " multi=" ++ format_sexp(al_nth(1, RMulti)) ++ ")")),
            nil
    end.

%% Self-test suite verifying Wave 2 Haskell-style typing parity: type aliases, explicit fn type params, and checked `(fn ...)` types.
% !caps: (!io !fs !exec)
xaf_run_wave2_typing_self_tests() ->
    All = al_vec([true, true, true, true, nil, nil]),
    AllFold = al_vec([true, true, true, true, true, nil]),
    DcfgLow = al_vec([true, "auto-mac-", 1, 15, nil]),
    xaf_all_pass(
        [xaf_st_unchanged(
            "wave2-type-aliases-top-level",
            ";; Map variable names to integers.\n(type Env (map str i64))\n\n;; Parameterized table alias.\n(type (Table v) (map str v))\n",
            All
        ), xaf_st_unchanged(
            "wave2-type-aliases-skip-fold",
            "(defmacro mk-map (k v) `(map ,k ,v))\n(type Env (map str i64))\n(type (Table v) (map str v))\n(type Pred (fn (i64 str) bool))\n",
            AllFold
        ), begin
            SDisc = "(type T1 (map str (list i64)))\n(type T2 (map str (list i64)))\n(type T3 (map str (list i64)))\n(type T4 (map str (list i64)))\n",
            {values, Ok, Out, Top} = xaf_discover_sources([al_cons("w2.aln", SDisc)], DcfgLow),
            case (al_truthy(Ok) andalso (Top =:= nil orelse Top =:= [])) of
                true ->
                    print("  [PASS] wave2-type-aliases-skip-discover"),
                    true;
                false ->
                    print(("[FAIL] wave2-type-aliases-skip-discover:\n" ++ Out)),
                    nil
            end
        end, xaf_st_unchanged(
            "wave2-def-tparams-swap-unchanged",
            ";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n",
            All
        ), xaf_st_case(
            "wave2-def-tparams-swap-letstar",
            ";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a)\n  (let ((x (car p)))\n    (let ((y (cdr p)))\n      (cons y x))))\n",
            ";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a)\n  (let* ((x (car p))\n         (y (cdr p)))\n    (cons y x)))\n",
            All
        ), xaf_st_unchanged("wave2-def-local-tparams-id-unchanged", "(def- (id a) ((x a)) -> a x)\n", All), xaf_st_case(
            "wave2-def-local-tparams-thread",
            "(def- (pipe-id a) ((x a)) -> a\n  (let* ((y (f1 x))\n         (z (f2 y)))\n    (f3 z)))\n",
            "(def- (pipe-id a) ((x a)) -> a\n  (->> x\n    f1\n    f2\n    f3))\n",
            All
        ), xaf_st_case(
            "wave2-defun-and-defun-local-tparams",
            "(defun (const-fn a b) ((x a) (y b)) -> a\n  (let ((r x))\n    (let ((out r))\n      out)))\n\n(defun-local (apply-fn a b) ((f (fn (a) b)) (x a)) -> b !io\n  (if (null x)\n    (funcall f x)\n    (if (pairp x)\n      (funcall f x)\n      (funcall f x))))\n",
            "(defun (const-fn a b) ((x a) (y b)) -> a\n  (let* ((r x)\n         (out r))\n    out))\n\n(defun-local (apply-fn a b) ((f (fn (a) b)) (x a)) -> b !io\n  (cond\n    ((null x) (funcall f x))\n    ((pairp x) (funcall f x))\n    (t (funcall f x))))\n",
            All
        ), xaf_st_case(
            "wave2-checked-fn-types-all-positions",
            "(type Thunk (fn () i64))\n(type Pred (fn (i64 str) bool))\n(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n\n(def run-thunk ((f (fn () i64))) -> i64\n  (let ((v (funcall f)))\n    (let ((w (+ v 1)))\n      w)))\n\n(def (make-mapper a b) ()\n  -> (fn ((list a)\n          (fn (a) b))\n       (list b))\n  (lambda ((xs (list a)) (f (fn (a) b)))\n    (let (((p (fn (i64 str) bool)) (lambda ((n i64) (s str)) (> n 0))))\n      (let ((ys (map-impl xs f)))\n        ys))))\n",
            "(type Thunk (fn () i64))\n(type Pred (fn (i64 str) bool))\n(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n\n(def run-thunk ((f (fn () i64))) -> i64\n  (let* ((v (funcall f))\n         (w (+ v 1)))\n    w))\n\n(def (make-mapper a b) ()\n  -> (fn ((list a)\n          (fn (a) b))\n       (list b))\n  (lambda ((xs (list a)) (f (fn (a) b)))\n    (let* (((p (fn (i64 str) bool)) (lambda ((n i64) (s str)) (> n 0)))\n           (ys (map-impl xs f)))\n      ys)))\n",
            All
        ), xaf_st_case(
            "wave2-module-types-and-generic-defs",
            "(module w2\n  (export Env Table swap)\n\n  ;; Environment alias.\n  (type Env (map str i64))\n\n  ;; Table alias.\n  (type (Table v) (map str v))\n\n  ;; Swap pair.\n  (def (swap a b) ((p (pair a b))) -> (pair b a)\n    (let ((x (car p)))\n      (let ((y (cdr p)))\n        (cons y x))))\n\n  ;; Internal thunk helper.\n  (defun-local (call0 a) ((f (fn () i64)) (x a)) -> i64\n    (funcall f)))\n",
            "(module w2\n  (export Env Table swap)\n\n  ;; Environment alias.\n  (type Env (map str i64))\n\n  ;; Table alias.\n  (type (Table v) (map str v))\n\n  ;; Swap pair.\n  (def (swap a b) ((p (pair a b))) -> (pair b a)\n    (let* ((x (car p))\n           (y (cdr p)))\n      (cons y x)))\n\n  ;; Internal thunk helper.\n  (defun-local (call0 a) ((f (fn () i64)) (x a)) -> i64\n    (funcall f)))\n",
            All
        ), xaf_st_unchanged(
            "wave2-generic-def-shadows-tier1-macro",
            "(import macros)\n(def (when a) ((x a)) -> a x)\n(def f (c)\n  (if c 1 nil))\n",
            AllFold
        ), xaf_st_case(
            "wave2-generic-def-registers-local-def",
            "(import extmod)\n(def (step a) ((x a)) -> a x)\n(def f (acc)\n  (let* ((b (step acc))\n         (c (step b)))\n    (step c)))\n",
            "(import extmod)\n(def (step a) ((x a)) -> a x)\n(def f (acc)\n  (->> acc\n    step\n    step\n    step))\n",
            All
        ), xaf_st_unchanged(
            "wave2-ext-import-type-blocks-letstar",
            "(import ext)\n(def f (a)\n  (let ((x 1) (y (type a)))\n    (let ((z 3))\n      (list x y z))))\n",
            All
        ), xaf_st_unchanged(
            "wave2-ext-import-type-blocks-if-let",
            "(import macros)\n(import ext)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) (type))))\n",
            AllFold
        ), xaf_st_case(
            "wave2-expr-type-call-formatted-and-folded",
            "(type Env (map str i64))\n(def type (x) (+ x 1))\n(defmacro inc-type (x) `(type (+ ,x 1)))\n(def f (x)\n  (list\n    (type (let ((a x)) (let ((b (+ a 1))) b)))\n    (type (+ x 1))))\n",
            "(type Env (map str i64))\n(def type (x) (+ x 1))\n(defmacro inc-type (x) `(type (+ ,x 1)))\n(def f (x)\n  (list\n    (type\n      (let* ((a x)\n             (b (+ a 1)))\n        b))\n    (inc-type x)))\n",
            AllFold
        ), xaf_st_disc_roundtrip(
            "wave2-expr-type-call-discovered",
            "(def type (x) (+ x 1))\n(def f (a b c d)\n  (list\n    (type (+ a 1))\n    (type (+ b 1))\n    (type (+ c 1))\n    (type (+ d 1))))\n",
            al_vec([true, "auto-mac-", 1, 15, nil]),
            4,
            1,
            "(defmacro auto-mac-1 (p0)"
        ), xaf_st_case(
            "wave2-multiline-generic-hdr-and-params",
            "(def (swap a\n           b) ((p (pair a b))\n               (q (pair b a))) -> (pair b a)\n  (let ((x (car p)))\n    (let ((y (cdr p)))\n      (cons y x))))\n\n(module m\n  (def (swap2 a\n              b)\n    ((p (pair a b))\n     (q (pair b a))) -> (pair b a)\n    (let ((x (car p)))\n      (let ((y (cdr p)))\n        (cons y x)))))\n",
            "(def (swap a\n           b)\n  ((p (pair a b))\n   (q (pair b a))) -> (pair b a)\n  (let* ((x (car p))\n         (y (cdr p)))\n    (cons y x)))\n\n(module m\n  (def (swap2 a\n              b)\n    ((p (pair a b))\n     (q (pair b a))) -> (pair b a)\n    (let* ((x (car p))\n           (y (cdr p)))\n      (cons y x))))\n",
            All
        )]
    ).

%% Self-test suite covering N-08 (->> init peeling borrow/uniqueness order and type alias resolution) and N-09 (bar-quoted symbol vs literal distinction).
% !caps: (!io !fs !exec)
xaf_run_n08_n09_self_tests() ->
    All = al_vec([true, true, true, true, nil, nil]),
    AllFold = al_vec([true, true, true, true, true, nil]),
    xaf_all_pass(
        [xaf_st_case(
            "n08-no-peel-alias-borrow-order",
            "(type U (!vec i64))\n(def step1 ((n i64) (v U)) -> U (vec-set v 0 n))\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def good-before-fmt ((v U)) -> (vec i64)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n",
            "(type U (!vec i64))\n(def step1 ((n i64) (v U)) -> U (vec-set v 0 n))\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def good-before-fmt ((v U)) -> (vec i64)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n",
            All
        ), xaf_st_case(
            "n08-no-peel-untyped-mid-mentions-sym",
            "(def f (v)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n",
            "(def f (v)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n",
            All
        ), xaf_st_case(
            "n08-no-peel-imported-alias-borrow-and-consume",
            "(import ext_types)\n(def step1 ((n i64) (v U)) -> U v)\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def- consume ((v U)) -> U v)\n(def f1 ((v U)) -> (vec i64)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n(def- f2 ((v U)) -> (vec i64)\n  (let* ((a (consume v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n",
            "(import ext_types)\n(def step1 ((n i64) (v U)) -> U v)\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def- consume ((v U)) -> U v)\n(def f1 ((v U)) -> (vec i64)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n(def- f2 ((v U)) -> (vec i64)\n  (->> (consume v)\n    (step2 10)\n    (step3 20)))\n",
            All
        ), xaf_st_case(
            "n08-no-peel-transitive-and-param-uniq-aliases",
            "(type A (!vec i64))\n(type B A)\n(type (U a) (!vec a))\n(def- consume1 ((v B)) -> B v)\n(def- consume2 ((v (U i64))) -> (U i64) v)\n(def- use-b ((v B))\n  (let* ((a (consume1 v))\n         (b (g a)))\n    (h b)))\n(def- use-u ((v (U i64)))\n  (let* ((a (consume2 v))\n         (b (g a)))\n    (h b)))\n(def- use-let ()\n  (let* (((w B) (vec 1 2 3))\n         (a (consume1 w))\n         (b (g a)))\n    (h b)))\n",
            "(type A (!vec i64))\n(type B A)\n(type (U a) (!vec a))\n(def- consume1 ((v B)) -> B v)\n(def- consume2 ((v (U i64))) -> (U i64) v)\n(def- use-b ((v B))\n  (->> (consume1 v)\n    g\n    h))\n(def- use-u ((v (U i64)))\n  (->> (consume2 v)\n    g\n    h))\n(def- use-let ()\n  (let (((w B) (vec 1 2 3)))\n    (->> (consume1 w)\n      g\n      h)))\n",
            All
        ), xaf_st_case(
            "n08-no-peel-module-scoped-uniq-aliases",
            "(module m\n  (export U)\n  (type Priv (!vec i64))\n  (type U Priv)\n  (def- consume ((v U)) -> U v)\n  (def- f1 ((v U))\n    (let* ((a (consume v))\n           (b (g a)))\n      (h b)))\n  (def- f2 ((p Priv))\n    (let* ((a (consume p))\n           (b (g a)))\n      (h b))))\n(import m :as mm)\n(def- consume-top ((v mm/U)) -> mm/U v)\n(def- f3 ((v mm/U))\n  (let* ((a (consume-top v))\n         (b (g a)))\n    (h b)))\n",
            "(module m\n  (export U)\n  (type Priv (!vec i64))\n  (type U Priv)\n  (def- consume ((v U)) -> U v)\n  (def- f1 ((v U))\n    (->> (consume v)\n      g\n      h))\n  (def- f2 ((p Priv))\n    (->> (consume p)\n      g\n      h)))\n(import m :as mm)\n(def- consume-top ((v mm/U)) -> mm/U v)\n(def- f3 ((v mm/U))\n  (->> (consume-top v)\n    g\n    h))\n",
            All
        ), xaf_st_case(
            "n08-cyclic-alias-safe-and-tparam-shadows-alias",
            "(type CycA CycB)\n(type CycB CycA)\n(type a (!vec i64))\n(def f-cyc ((x CycA))\n  (let* ((p (g1 x))\n         (q (g2 p)))\n    (g3 q)))\n(def (f-gen a) ((x a)) -> a\n  (let* ((p (g1 x))\n         (q (g2 p)))\n    (g3 q)))\n",
            "(type CycA CycB)\n(type CycB CycA)\n(type a (!vec i64))\n(def f-cyc ((x CycA))\n  (->> x\n    g1\n    g2\n    g3))\n(def (f-gen a) ((x a)) -> a\n  (->> x\n    g1\n    g2\n    g3))\n",
            All
        ), xaf_st_unchanged(
            "n09-no-fold-bar-quoted-str-sym-vs-str",
            "(def f ((c1 bool) (c2 bool))\n  (let ((|\"foo\"| 999))\n    (if c1\n      (if c2\n        42\n        |\"foo\"|)\n      \"foo\")))\n",
            All
        ), xaf_st_unchanged(
            "n09-no-fold-bar-num-sym-vs-num",
            "(def f ((c1 bool) (c2 bool))\n  (let ((|123| 999))\n    (if c1\n      (if c2\n        42\n        |123|)\n      123)))\n",
            All
        ), xaf_st_unchanged(
            "n09-no-fold-quoted-bar-str-and-bar-nil",
            "(def f (c1 c2)\n  (list\n    (if c1 (if c2 42 '|\"foo\"|) '\"foo\")\n    (if c1 (if c2 42 '|123|) '123)\n    (if c1 (if c2 42 |nil|) nil)))\n",
            All
        ), xaf_st_unchanged(
            "n09-no-fold-t2-macro-bar-str-vs-str",
            "(defmacro dup (x) `(list ,x ,x))\n(def f ()\n  (let ((|\"foo\"| 999))\n    (list \"foo\" |\"foo\"|)))\n",
            AllFold
        ), xaf_st_case(
            "n09-fold-same-str-and-same-bar-sym-literals",
            "(def f (c1 c2)\n  (list\n    (if c1\n      (if c2\n        42\n        \"foo\")\n      \"foo\")\n    (if c1\n      (if c2\n        42\n        '|x|)\n      'x)\n    (if c1\n      (if c2\n        42\n        |t|)\n      t)))\n",
            "(def f (c1 c2)\n  (list\n    (if (and c1 c2)\n      42\n      \"foo\")\n    (if (and c1 c2)\n      42\n      'x)\n    (if (and c1 c2)\n      42\n      t)))\n",
            All
        ), case al_truthy(xaf_st_unchanged(
            "n09-nonliteral-bar-x-if-unchanged",
            "(def f (c1 c2 x)\n  (if c1\n    (if c2\n      42\n      |x|)\n    x))\n",
            All
        )) of
            true ->
                begin
                    {values, Ok, Its, _Tr} = xaf_parse_cst("\"foo\" |\"foo\"| |\"FOO\"| 123 |123| nil |nil| x |x|"),
                    A0 = xaf_item_node(al_nth(0, Its)),
                    A1 = xaf_item_node(al_nth(1, Its)),
                    A2 = xaf_item_node(al_nth(2, Its)),
                    A3 = xaf_item_node(al_nth(3, Its)),
                    A4 = xaf_item_node(al_nth(4, Its)),
                    A5 = xaf_item_node(al_nth(5, Its)),
                    A6 = xaf_item_node(al_nth(6, Its)),
                    A7 = xaf_item_node(al_nth(7, Its)),
                    A8 = xaf_item_node(al_nth(8, Its)),
                    Chk = case al_truthy(Ok) of
                        true ->
                            case (not al_truthy(xaf_node_struct_eq(A0, A1))) of
                                true ->
                                    case al_truthy(xaf_node_struct_eq(A1, A2)) of
                                        true ->
                                            case (not al_truthy(xaf_node_struct_eq(A3, A4))) of
                                                true ->
                                                    case (not al_truthy(xaf_node_struct_eq(A5, A6))) of
                                                        true ->
                                                            xaf_node_struct_eq(A7, A8);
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
                    print(
                        (case al_truthy(Chk) of
                            true -> "  [PASS] ";
                            false -> "[FAIL] "
                        end ++ "n09-struct-eq-atom-kinds")
                    ),
                    Chk
                end;
            false -> nil
        end]
    ).

%% Self-test suite covering Wave-T7 typing & effect enhancements: typed `lambda` with `-> RetType`,
%% typed `bind`/`mv-let`, effect-polymorphic `(def (f a !e) ... !e)`, `(? T)`, `(tuple ...)`, `(future T)`,
%% `(values ...)`, and 3-arg `(fn ... eff)` across flattening, folding, and macro discovery.
% !caps: (!io !fs !exec)
xaf_run_wave_t7_self_tests() ->
    All = al_vec([true, true, true, true, nil, nil]),
    AllFold = al_vec([true, true, true, true, true, nil]),
    DcfgLow = al_vec([true, "auto-mac-", 1, 15, nil]),
    xaf_all_pass(
        [xaf_st_unchanged(
            "t7-typed-lambda-unchanged",
            "(def make-fn () -> (fn (i64 any) (? i64))\n  (lambda ((x i64) y) -> (? i64)\n    (if (null y) nil (+ x y))))\n",
            All
        ), xaf_st_case(
            "t7-typed-lambda-letstar-and-header",
            "(def mk ()\n  (lambda ((x i64) y) -> (tuple i64 str)\n    (let ((a (+ x 1)))\n      (let ((b (* a 2)))\n        #(b \"ok\")))))\n",
            "(def mk ()\n  (lambda ((x i64) y) -> (tuple i64 str)\n    (let* ((a (+ x 1))\n           (b (* a 2)))\n      #(b \"ok\"))))\n",
            All
        ), xaf_st_case(
            "t7-typed-lambda-shadowing-safe",
            "(def f (a b)\n  (list\n    (lambda ((t i64) (x str)) -> i64\n      (if a 1 (if b 2 t)))\n    (lambda ((x t)) -> i64\n      (if a 1 (if b 2 3)))))\n",
            "(def f (a b)\n  (list\n    (lambda ((t i64) (x str)) -> i64\n      (if a 1 (if b 2 t)))\n    (lambda ((x t)) -> i64\n      (cond\n        (a 1)\n        (b 2)\n        (t 3)))))\n",
            All
        ), xaf_st_case(
            "t7-typed-bind-and-mvlet-flatten",
            "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"hi\")\n    (mv-let ((c (? i64)) d) (values a (len b))\n      (let ((x (+ c 1)))\n        (let ((y (+ x d)))\n          y)))))\n",
            "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"hi\")\n    (mv-let ((c (? i64)) d) (values a (len b))\n      (let* ((x (+ c 1))\n             (y (+ x d)))\n        y))))\n",
            All
        ), xaf_st_case(
            "t7-typed-bind-shadowing-safe",
            "(def f (a b)\n  (list\n    (bind ((t i64) (x str)) (values 1 \"a\")\n      (if a 1 (if b 2 t)))\n    (bind ((x t) (y i64)) (values 1 2)\n      (if a 1 (if b 2 3)))))\n",
            "(def f (a b)\n  (list\n    (bind ((t i64) (x str)) (values 1 \"a\")\n      (if a 1 (if b 2 t)))\n    (bind ((x t) (y i64)) (values 1 2)\n      (cond\n        (a 1)\n        (b 2)\n        (t 3)))))\n",
            All
        ), xaf_st_case(
            "t7-effect-poly-def-and-3arg-fn",
            "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n  (let ((x o))\n    (let ((y x))\n      (match y\n        (None None)\n        ((Some v) (Some (funcall f v)))))))\n\n(def (with-io a !e) ((f (fn (a) a (!io !e))) (g (fn () i64 ())) (x a)) -> a (!io !e)\n  (funcall f x))\n",
            "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n  (let* ((x o)\n         (y x))\n    (match y\n      (None None)\n      ((Some v) (Some (funcall f v))))))\n\n(def (with-io a !e) ((f (fn (a) a (!io !e))) (g (fn () i64 ())) (x a)) -> a (!io !e)\n  (funcall f x))\n",
            All
        ), xaf_st_unchanged(
            "t7-new-types-no-false-fold",
            "(defmacro mk-tup (a b) `(tuple ,a ,b))\n(type MaybeInt (? i64))\n(type Triple (tuple i64 str bool))\n(type IntFut (future i64))\n(type AnyFut future)\n(type Cb (fn (i64) str !io))\n(type PureCb (fn () i64 ()))\n(type Ret (values i64 str))\n(def f ((x (? i64))) -> (tuple i64 str)\n  (funcall (lambda ((a (? i64))) -> (tuple i64 str) #(1 \"ok\")) x))\n",
            AllFold
        ), begin
            SDisc = ("(def f ()\n" ++ "  (list\n" ++ "    (lambda ((a i64)) -> (tuple i64 str) #(a \"a\"))\n" ++ "    (lambda ((b str)) -> (tuple i64 str) #(1 b))\n" ++ "    (lambda ((c i64) (d str)) -> (tuple i64 str) #(c d))\n" ++ "    (lambda () -> (tuple i64 str) #(0 \"\"))))\n"),
            {values, Ok, Out, Top} = xaf_discover_sources([al_cons("t7.aln", SDisc)], DcfgLow),
            case (al_truthy(Ok) andalso (Top =:= nil orelse Top =:= [])) of
                true ->
                    print("  [PASS] t7-typed-lambda-skip-discover"),
                    true;
                false ->
                    print(("[FAIL] t7-typed-lambda-skip-discover:\n" ++ Out)),
                    nil
            end
        end, xaf_st_case(
            "t7-ext-import-new-types-thread",
            "(import ext)\n(def step1 ((x (? i64))) -> (? i64) x)\n(def step2 ((x (? i64))) -> (? i64) x)\n(def step3 ((x (? i64))) -> (? i64) x)\n(def f ((x (? i64)) (y (tuple i64 str)) (z (future i64))) -> (? i64)\n  (let* ((a (step1 x))\n         (b (step2 a)))\n    (step3 b)))\n",
            "(import ext)\n(def step1 ((x (? i64))) -> (? i64) x)\n(def step2 ((x (? i64))) -> (? i64) x)\n(def step3 ((x (? i64))) -> (? i64) x)\n(def f ((x (? i64)) (y (tuple i64 str)) (z (future i64))) -> (? i64)\n  (->> x\n    step1\n    step2\n    step3))\n",
            All
        ), xaf_st_case(
            "t7-typed-lambda-and-bind-thread",
            "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"ok\")\n    (funcall\n      (lambda ((x i64) y) -> i64\n        (let* ((p (g1 x))\n               (q (g2 p)))\n          (g3 q)))\n      a\n      b)))\n",
            "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"ok\")\n    (funcall\n      (lambda ((x i64) y) -> i64\n        (->> x\n          g1\n          g2\n          g3))\n      a\n      b)))\n",
            All
        ), xaf_st_unchanged(
            "t7-t2-reject-unquote-in-lambda-ret-type",
            "(defmacro m-splice (k) `(lambda (x) -> (tuple ,@k) (+ x ,k)))\n(def f () (lambda (x) -> (tuple ,@k) (+ x 10)))\n",
            AllFold
        ), xaf_st_unchanged(
            "w8-fmt1-lambda-ret-mod-local-struct-no-fold",
            "(module m\n  (export run)\n  (struct Box (v str))\n  (defmacro mk (a b)\n    `(lambda (x#) -> Box (if (> x# 0) ,a ,b)))\n  (def (run Box) ((p Box) (q Box)) -> Box\n    (funcall (lambda (x) -> Box (if (> x 0) p q)) 1)))\n",
            AllFold
        ), xaf_st_unchanged(
            "w8-fmt1-lambda-ret-compound-mod-local-no-fold",
            "(module m\n  (export run)\n  (struct Box (v str))\n  (defmacro mk (a b)\n    `(lambda (x#) -> (? (list Box)) (if (> x# 0) ,a ,b)))\n  (def (run Box) ((p (? (list Box))) (q (? (list Box)))) -> (? (list Box))\n    (funcall (lambda (x) -> (? (list Box)) (if (> x 0) p q)) 1)))\n",
            AllFold
        ), xaf_st_unchanged(
            "w8-fmt2-type-alias-mod-local-no-fold",
            "(module m\n  (export run)\n  (type MyTy str)\n  (defmacro mk (b)\n    `(lambda ((x MyTy)) (if (null x) ,b x)))\n  (def (run MyTy) ((p MyTy) (q MyTy)) -> MyTy\n    (funcall (lambda ((x MyTy)) (if (null x) q x)) p)))\n",
            AllFold
        ), xaf_st_unchanged(
            "w8-fmt2-generic-type-alias-mod-local-no-fold",
            "(module m\n  (export run)\n  (type (MyBox a) (list a))\n  (defmacro mk (b)\n    `(lambda ((x (MyBox i64))) (if (null x) ,b x)))\n  (def (run MyBox) ((p (MyBox i64)) (q (MyBox i64))) -> (MyBox i64)\n    (funcall (lambda ((x (MyBox i64))) (if (null x) q x)) p)))\n",
            AllFold
        ), xaf_st_unchanged(
            "ffi-extern-c-export-c-cap-preserve",
            "(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> f64)\n(def my-norm ((x f64) (y f64)) -> f64 !ffi\n  (c-hypot x y))\n(def pure-add ((a i64) (b i64)) -> i64\n  (+ a b))\n(export-c \"exact_add\" pure-add ((a i64) (b i64)) -> i64)\n",
            AllFold
        ), xaf_st_unchanged(
            "ffi-v2-c-fn-ffi-callback-preserve",
            "(extern-c c-apply \"c_apply\" ((f (c-fn ((a i64) (b i64)) -> i64)) (x i64)) -> i64)\n(def add2 ((a i64) (b i64)) -> i64\n  (+ a b))\n(def run ((x i64)) -> i64 !ffi\n  (let* ((cb (ffi-callback add2 ((a i64) (b i64)) -> i64))\n         (r (c-apply cb x)))\n    (c-apply (ffi-callback add2 ((a i64) (b i64)) -> i64) r)))\n",
            AllFold
        )]
    ).

%% Pad a fixture by joining identical lines without hand-unrolling the concatenation.
% local
% -spec xaf_st_repeat(integer(), string(), xaf_strlist()) -> string().
xaf_st_repeat(N, Line, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> xaf_st_repeat(al_wrap((N - 1)), Line, al_cons(Line, Acc))
    end.

%% Keep byte-exact fixture prefixes shared without using the formatter to build expected output.
% local
% !caps: !io
% -spec xaf_st_case_with_prefix(string(), string(), string(), string(), list()) -> boolean().
xaf_st_case_with_prefix(Name, Prefix, Src, Expected, Flags) ->
    xaf_st_case(Name, (Prefix ++ Src), (Prefix ++ Expected), Flags).

%% Both discovery modes must leave repeated type syntax out of their candidate sets.
% local
% !caps: !io
% -spec xaf_st_no_type_candidates(string(), string(), string(), list(), list()) -> boolean().
xaf_st_no_type_candidates(Name, Path, Src, Low, Ho) ->
    Inputs = [al_cons(Path, Src)],
    {values, Ok1, Out1, Top1} = xaf_discover_sources(Inputs, Low),
    {values, Ok2, Out2, Top2} = xaf_discover_sources(Inputs, Ho),
    case (al_truthy(Ok1) andalso
        (Top1 =:= nil orelse Top1 =:= []) andalso
        al_truthy(Ok2) andalso
        (Top2 =:= nil orelse Top2 =:= [])) of
        true ->
            print(("  [PASS] " ++ Name)),
            true;
        false ->
            print(("[FAIL] " ++ Name ++ ":\n" ++ Out1 ++ "\n" ++ Out2)),
            nil
    end.

%% Render a controlled three-step pipeline fixture independent of the formatter under test.
%% Rows are (header input first-binding second-binding keep-first); `keep-first` is true for unpeeled inputs.
% @macro
xaf_st_thread_typing(Name, Flags, Prelude, Defs) ->
    Steps = "(def step1 (x) x)\n(def step2 (x) x)\n(def step3 (x) x)\n",
    Build = fun(Self, Rows, Src, Expected) -> case (Rows =:= nil orelse Rows =:= []) of
            true -> [Src, Expected];
            false ->
                Row = al_car(Rows),
                Header = al_car(Row),
                Input = al_car(al_cdr(Row)),
                Binders = al_cdr(al_cdr(Row)),
                B1 = al_car(Binders),
                B2 = al_car(al_cdr(Binders)),
                KeepFirst = al_car(al_cdr(al_cdr(Binders))),
                Before = (Header ++ "\n  (let* ((" ++ B1 ++ " (step1 " ++ Input ++ ")) (" ++ B2 ++ " (step2 " ++ B1 ++ "))) (step3 " ++ B2 ++ ")))\n"),
                After = (Header ++ "\n  (->> " ++ case al_truthy(KeepFirst) of
    true -> ("(step1 " ++ Input ++ ")");
    false -> (Input ++ "\n    step1")
end ++ "\n    step2\n    step3))\n"),
                Self(Self, al_cdr(Rows), (Src ++ Before), (Expected ++ After))
        end end,
    Parts = Build(Build, Defs, "", ""),
    ['xaf-st-case-with-prefix', Name, [cat, Prelude, Steps], al_car(Parts), al_car(al_cdr(Parts)), Flags].

%% Self-test suite covering Wave-T9A typing features: closed unions `(or ...)`, typed actors `(pid M)`,
%% and typed `&rest` parameters across idempotent formatting, folding, discovery, and Tier-2 safety.
% !caps: (!io !fs !exec)
xaf_run_wave_t9a_self_tests() ->
    All = al_vec([true, true, true, true, nil, nil]),
    AllFold = al_vec([true, true, true, true, true, nil]),
    FoldDisc = al_vec([nil, nil, nil, nil, true, true]),
    DcfgLow = al_vec([true, "auto-mac-", 1, 15, nil]),
    DcfgHo = al_vec([true, "auto-mac-", 1, 15, true]),
    xaf_all_pass(
        [xaf_st_cmt_ok(
            "t9a-idempotent-unions-pids-rest",
            (";; Leading doc for union type\n" ++ "(type IntOrStr (or i64 str))\n" ++ "(type NestedUnion (or i64 ; int arm\n" ++ "                      (or str bool) ; nested arm\n" ++ "                      (pid (or i64 str))))\n" ++ "(type ComplexU (list (map str (? (fn ((pid (or i64 str))) (or bool str))))))\n" ++ "(def tell ((p (pid i64)) (n i64)) -> bool !actors\n" ++ "  (pidp p))\n" ++ "(def sum-all\n" ++ "  ((a i64) ; first param\n" ++ "   ;; rest marker\n" ++ "   &rest ; eol on rest\n" ++ "   (xs (list (or i64 (or str bool))))) ; eol on rest param\n" ++ "  ;; lead before arrow\n" ++ "  -> (or i64\n" ++ "         (or str (pid (or i64 bool))))\n" ++ "  (let ((x a))\n" ++ "    (let ((y (len xs)))\n" ++ "      (or x (or y 0)))))\n" ++ "(def- priv-rest ((x (or i64 str)) &rest (xs (list (pid (or i64 str))))) -> (pid (or i64 str))\n" ++ "  (car xs))\n" ++ "(defun old-rest ((a i64) &rest (xs (list i64))) -> i64\n" ++ "  (let ((s a)) (let ((n (len xs))) (+ s n))))\n" ++ "(defun-local old-local ((p (pid (or i64 str))) &rest (rs (list (or i64 str)))) -> (or i64 str)\n" ++ "  (funcall (lambda ((k (or i64 (or str bool))) &rest (ys (list i64))) -> (or i64 str)\n" ++ "             (or k (or (car ys) 0)))\n" ++ "    (car rs)))\n" ++ "(defmacro with-rest (a &rest body)\n" ++ "  `(let ((x# ,a)) ,@body))\n"),
            All
        ), xaf_st_case(
            "t9a-or-type-preserved-vs-value-flattened",
            ("(type NestedU (or i64 (or str bool)))\n" ++ "(struct Box (v (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n" ++ "(data Msg (Ping (v (or i64 (or str bool)))))\n" ++ "(def f ((x (or i64 (or str bool))) &rest (xs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n" ++ "  (let (((y (or i64 (or str bool))) (or x (or 1 2))))\n" ++ "    (par-let (((z (or i64 (or str bool))) (or y (or 3 4))))\n" ++ "      (bind ((w (or i64 (or str bool))) (p (pid (or i64 (or str bool))))) (values z (self))\n" ++ "        (funcall\n" ++ "          (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n" ++ "            (or k (or w (car rs))))\n" ++ "          w)))))\n"),
            ("(type NestedU (or i64 (or str bool)))\n" ++ "(struct Box (v (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n" ++ "(data Msg (Ping (v (or i64 (or str bool)))))\n" ++ "(def f ((x (or i64 (or str bool))) &rest (xs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n" ++ "  (let (((y (or i64 (or str bool))) (or x 1 2)))\n" ++ "    (par-let (((z (or i64 (or str bool))) (or y 3 4)))\n" ++ "      (bind ((w (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n" ++ "        (values z (self))\n" ++ "        (funcall\n" ++ "          (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n" ++ "            (or k w (car rs)))\n" ++ "          w)))))\n"),
            All
        ), xaf_st_case_with_prefix(
            "t9a-no-false-fold-macros",
            ("(defmacro wrap-or (x) `(or ,x str bool))\n" ++ "(defmacro wrap-pid (m) `(pid (or ,m str)))\n" ++ "(defmacro wrap-list (ty) `(list (or ,ty str)))\n" ++ "(type U1 (or i64 str bool))\n" ++ "(type P1 (pid (or i64 str)))\n" ++ "(type L1 (list (or i64 str)))\n" ++ "(def f ((x (or i64 str bool)) (p (pid (or i64 str))) &rest (xs (list (or i64 str)))) -> (or i64 str bool)\n" ++ "  (let (((y (or i64 str bool)) x))\n" ++ "    (bind ((z (or i64 str bool)) (q (pid (or i64 str)))) (values y p)\n" ++ "      (funcall\n" ++ "        (lambda ((k (or i64 str bool)) &rest (rs (list (or i64 str)))) -> (pid (or i64 str))\n"),
            "          (or k str bool))\n        z))))\n",
            "          (wrap-or k))\n        z))))\n",
            AllFold
        ), xaf_st_unchanged(
            "t9a-no-false-fold-discovered",
            ("(defmacro wrap-or (x) `(or ,x (or str bool)))\n" ++ "(defmacro wrap-pid (m) `(pid (or ,m str)))\n" ++ "(defmacro wrap-list (ty) `(list (or ,ty str)))\n" ++ "(type U1 (or i64 (or str bool)))\n" ++ "(type P1 (pid (or i64 str)))\n" ++ "(def f ((x (or i64 (or str bool))) (p (pid (or i64 str))) &rest (xs (list (or i64 str)))) -> (or i64 (or str bool))\n" ++ "  (let (((y (or i64 (or str bool))) x))\n" ++ "    (bind ((z (or i64 (or str bool))) (q (pid (or i64 str)))) (values y p)\n" ++ "      (funcall\n" ++ "        (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 str)))) -> (pid (or i64 str))\n" ++ "          q)\n" ++ "        z))))\n"),
            FoldDisc
        ), begin
            SDisc = ("(type U1 (or i64 (or str (pid (or bool i64)))))\n" ++ "(type U2 (or i64 (or str (pid (or bool i64)))))\n" ++ "(type U3 (or i64 (or str (pid (or bool i64)))))\n" ++ "(type U4 (or i64 (or str (pid (or bool i64)))))\n" ++ "(def f1 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n" ++ "(def f2 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n" ++ "(def f3 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n" ++ "(def f4 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n" ++ "(def g (p)\n" ++ "  (list\n" ++ "    (lambda ((a (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) a)\n" ++ "    (lambda ((b (or i64 (or str (pid bool)))) &rest (ys (list (or i64 str)))) -> (or i64 (pid str)) b)\n" ++ "    (lambda ((c (or i64 (or str (pid bool)))) &rest (zs (list (or i64 str)))) -> (or i64 (pid str)) c)\n" ++ "    (lambda ((d (or i64 (or str (pid bool)))) &rest (ws (list (or i64 str)))) -> (or i64 (pid str)) d)\n" ++ "    (let (((a (or i64 (or str (pid bool)))) 1)) a)\n" ++ "    (let (((b (or i64 (or str (pid bool)))) 2)) b)\n" ++ "    (let (((c (or i64 (or str (pid bool)))) 3)) c)\n" ++ "    (let (((d (or i64 (or str (pid bool)))) 4)) d)\n" ++ "    (par-let (((x (or i64 str)) 1) ((y (pid i64)) 2)) (+ x 10))\n" ++ "    (par-let (((x (or i64 bool)) 1) ((y (pid i64)) 2)) (+ x 10))\n" ++ "    (par-let (((x (or i64 f64)) 1) ((y (pid i64)) 2)) (+ x 10))\n" ++ "    (par-let (((x (or i64 sym)) 1) ((y (pid i64)) 2)) (+ x 10))\n" ++ "    (bind ((a (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 1 p) a)\n" ++ "    (bind ((b (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 2 p) b)\n" ++ "    (bind ((c (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 3 p) c)\n" ++ "    (bind ((d (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 4 p) d)))\n"),
            xaf_st_no_type_candidates("t9a-no-false-discover-macros-and-ho", "t9a.aln", SDisc, DcfgLow, DcfgHo)
        end, xaf_st_unchanged(
            "t9a-t2-reject-unquoted-and-modlocal-types",
            ("(module m\n" ++ "  (export run)\n" ++ "  (type MyTy str)\n" ++ "  (defmacro m-unq-param (ty v) `(lambda ((x (or i64 ,ty))) (+ (+ x 1) (+ ,v 2))))\n" ++ "  (defmacro m-unq-let (ty v) `(let (((x (or i64 ,ty)) ,v)) (+ (+ x 1) 2)))\n" ++ "  (defmacro m-unq-rest (ty v) `(lambda ((a i64) &rest (xs (list ,ty))) (+ (+ a (len xs)) (+ ,v 2))))\n" ++ "  (defmacro m-unq-ret-or (ty v) `(lambda (x) -> (or i64 ,ty) (+ (+ x 1) (+ ,v 2))))\n" ++ "  (defmacro m-unq-ret-pid (ty v) `(lambda (x) -> (pid ,ty) (+ (+ x 1) (+ ,v 2))))\n" ++ "  (defmacro m-mod-or (v) `(lambda ((x (or MyTy i64))) (+ (+ x 1) (+ ,v 2))))\n" ++ "  (defmacro m-mod-pid (v) `(lambda ((p (pid MyTy))) (+ (+ (pidp p) 1) (+ ,v 2))))\n" ++ "  (defmacro m-mod-rest (v) `(lambda ((a i64) &rest (xs (list MyTy))) (+ (+ a (len xs)) (+ ,v 2))))\n" ++ "  (def (run MyTy) ((p MyTy)) -> i64\n" ++ "    (list\n" ++ "      (lambda ((x (or i64 MyTy))) (+ (+ x 1) (+ 9 2)))\n" ++ "      (let (((x (or i64 MyTy)) 10)) (+ (+ x 1) 2))\n" ++ "      (lambda ((a i64) &rest (xs (list MyTy))) (+ (+ a (len xs)) (+ 9 2)))\n" ++ "      (lambda (x) -> (or i64 MyTy) (+ (+ x 1) (+ 9 2)))\n" ++ "      (lambda (x) -> (pid MyTy) (+ (+ x 1) (+ 9 2)))\n" ++ "      (lambda ((x (or MyTy i64))) (+ (+ x 1) (+ 9 2)))\n" ++ "      (lambda ((p (pid MyTy))) (+ (+ (pidp p) 1) (+ 9 2))))))\n"),
            AllFold
        ), xaf_st_unchanged(
            "t9a-t2-reject-invalid-rest-positions",
            ("(defmacro m-bind-rest (v) `(bind ((a i64) &rest (xs (list i64))) (values 1 2) (+ (+ a (len xs)) (+ ,v 2))))\n" ++ "(defmacro m-bad-rest-pos (v) `(lambda (&rest (xs (list i64)) (a i64)) (+ (+ a (len xs)) (+ ,v 2))))\n" ++ "(defmacro m-dangling-rest (v) `(lambda ((a i64) &rest) (+ (+ a 1) (+ ,v 2))))\n" ++ "(defmacro m-unq-match-rest (r v) `(lambda ((a i64) ,r) (+ (+ a 1) (+ ,v 2))))\n" ++ "(def f ()\n" ++ "  (list\n" ++ "    (bind ((a i64) &rest (xs (list i64))) (values 1 2) (+ (+ a (len xs)) (+ 9 2)))\n" ++ "    (lambda (&rest (xs (list i64)) (a i64)) (+ (+ a (len xs)) (+ 9 2)))\n" ++ "    (lambda ((a i64) &rest) (+ (+ a 1) (+ 9 2)))\n" ++ "    (lambda ((a i64) &rest) (+ (+ a 1) (+ 8 2)))))\n"),
            AllFold
        ), xaf_st_case(
            "t9a-t2-allow-valid-static-union-pid-rest",
            ("(defmacro mk-or (v) `(lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ ,v 2))))\n" ++ "(defmacro mk-pid (v) `(lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p ,v)))\n" ++ "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n" ++ "(def f (or pid q)\n" ++ "  (list\n" ++ "    (lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ 9 2)))\n" ++ "    (lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p q))\n" ++ "    (lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ 9 2)))))\n"),
            ("(defmacro mk-or (v) `(lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ ,v 2))))\n" ++ "(defmacro mk-pid (v) `(lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p ,v)))\n" ++ "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n" ++ "(def f (or pid q)\n" ++ "  (list (mk-or 9) (mk-pid q) (mk-rest 9)))\n"),
            AllFold
        ), xaf_st_thread_typing(
            "t9a-ext-import-union-pid-rest-thread",
            All,
            "(import ext)\n(type (OrStr a) (or a str))\n",
            [("(def f-or ((x (or i64 str))) -> (or i64 str)")("x", "a", "b", nil), ("(def f-or-ext ((x (or ExtU str))) -> (or ExtU str)")("x", "a", "b", true), ("(def f-or-alias-ext ((x (OrStr ExtU))) -> (OrStr ExtU)")("x", "a", "b", true), ("(def f-or-uniq ((x (or (!vec i64) str))) -> (or (!vec i64) str)")("x", "a", "b", true), ("(def f-pid ((p (pid i64))) -> (pid i64)")("p", "a", "b", nil), ("(def f-rest ((a i64) &rest (xs (list i64))) -> (list i64)")("xs", "p", "q", nil)]
        ), xaf_st_unchanged(
            "t9a-typed-rest-shadowing-safe",
            ("(def f-t ((a i64) &rest (t (list i64))) -> i64\n" ++ "  (if (= a 1) 10 (if (= a 2) 20 (len t))))\n" ++ "(def f-or ((a i64) &rest (or (list i64))) -> i64\n" ++ "  (or a (or 1 2)))\n" ++ "(def f-lam (a b)\n" ++ "  (lambda ((x i64) &rest (t (list i64))) -> i64\n" ++ "    (if a 1 (if b 2 (len t)))))\n"),
            All
        )]
    ).

%% Self-test suite covering Wave-T9B typing features: effect-parameterized `struct`/`data`/`type`
%% headers and their `!io` applications, plus length-indexed vectors `(vec T N)` and
%% `(f64-vec N)`..`(u8-vec N)`, across idempotent formatting, folding, discovery, and Tier-2 safety.
% !caps: (!io !fs !exec)
xaf_run_wave_t9b_self_tests() ->
    All = al_vec([true, true, true, true, nil, nil]),
    AllFold = al_vec([true, true, true, true, true, nil]),
    FoldDisc = al_vec([nil, nil, nil, nil, true, true]),
    DcfgLow = al_vec([true, "auto-mac-", 1, 15, nil]),
    DcfgHo = al_vec([true, "auto-mac-", 1, 15, true]),
    xaf_all_pass(
        [xaf_st_cmt_ok(
            "t9b-idempotent-effect-params-sized-vecs",
            (";; Effect-parameterized router and its length-indexed buffers.\n" ++ "(struct (Router !e) (id i64)) ; eol on struct\n" ++ "(struct (Route v w !e) ; eol on generic header\n" ++ "  (k v)\n" ++ "  (val w))\n" ++ "(data (Res a !e) (Ok (v a)) (Err (m str)))\n" ++ "(type (RouteOf a !e) (Route a i64 !e))\n" ++ "(type RouterIo (Router !io))\n" ++ "(type Cells (f64-vec 4)) ; four doubles\n" ++ ";; grid of pairs\n" ++ "(type Grid (vec (vec i64 2) 3))\n" ++ "(type Mask (u8-vec 8))\n" ++ "(type Counts (i64-vec 5))\n" ++ "(type Mixf (f32-vec 6))\n" ++ "(type Idx (i32-vec 7))\n" ++ "(struct Board\n" ++ "  ;; lead on field\n" ++ "  (cells (f64-vec 4))\n" ++ "  (tags (vec str 3))) ; eol on last field\n" ++ "(def t9b-sum\n" ++ "  ((b Board) ; the board\n" ++ "   (r (Router !io))\n" ++ "   &rest ; eol on rest\n" ++ "   (cs (list (f64-vec 4)))) ; eol on rest param\n" ++ "  ;; lead before arrow\n" ++ "  -> (vec str 3)\n" ++ "  (let (((xs (vec str 3)) (Board-tags b)))\n" ++ "    xs))\n" ++ "(defmacro with-cells (b &rest body)\n" ++ "  `(let (((cs (f64-vec 4)) (Board-cells ,b))) ,@body))\n"),
            All
        ), xaf_st_case(
            "t9b-sized-vec-types-preserved-vs-values-flattened",
            ("(struct (Router !e) (id i64))\n" ++ "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n" ++ "(def f ((b Board) (r (Router !io)) (g (vec (vec i64 2) 3))) -> i64\n" ++ "  (let (((cs (f64-vec 4)) (Board-cells b)))\n" ++ "    (let (((n (i64-vec 5)) (make-counts cs)))\n" ++ "      (or (len n) (or (len g) 0)))))\n"),
            ("(struct (Router !e) (id i64))\n" ++ "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n" ++ "(def f ((b Board) (r (Router !io)) (g (vec (vec i64 2) 3))) -> i64\n" ++ "  (let* (((cs (f64-vec 4)) (Board-cells b))\n" ++ "         ((n (i64-vec 5)) (make-counts cs)))\n" ++ "    (or (len n) (len g) 0)))\n"),
            All
        ), xaf_st_case(
            "t9b-no-false-fold-macros",
            ("(defmacro wrap-cells (x) `(vec ,x 3))\n" ++ "(defmacro mk-sized (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n" ++ "(type Cells (f64-vec 4))\n" ++ "(type Tags (vec str 3))\n" ++ "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n" ++ "  (let (((a (f64-vec 4)) cs))\n" ++ "    (bind ((b (f64-vec 4)) (q (vec str 3))) (values a ts)\n" ++ "      (funcall\n" ++ "        (lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ 9 2)))\n" ++ "        b))))\n"),
            ("(defmacro wrap-cells (x) `(vec ,x 3))\n" ++ "(defmacro mk-sized (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n" ++ "(type Cells (f64-vec 4))\n" ++ "(type Tags (vec str 3))\n" ++ "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n" ++ "  (let (((a (f64-vec 4)) cs))\n" ++ "    (bind ((b (f64-vec 4)) (q (vec str 3))) (values a ts)\n" ++ "      (funcall (mk-sized 9) b))))\n"),
            AllFold
        ), xaf_st_unchanged(
            "t9b-no-false-fold-discovered",
            ("(defmacro wrap-cells (x) `(vec ,x 3))\n" ++ "(defmacro wrap-f64 (n) `(f64-vec ,n))\n" ++ "(defmacro wrap-eff (e) `(Router ,e))\n" ++ "(struct (Router !e) (id i64))\n" ++ "(type Cells (f64-vec 4))\n" ++ "(type Tags (vec str 3))\n" ++ "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n" ++ "  (let (((a (f64-vec 4)) cs))\n" ++ "    (+ (len a) (len ts))))\n"),
            FoldDisc
        ), begin
            SDisc = ("(struct (Router !e) (id i64))\n" ++ "(type (RouteOf a !e) (Route a i64 !e))\n" ++ "(type U1 (vec (f64-vec 4) 3))\n" ++ "(type U2 (vec (f64-vec 4) 3))\n" ++ "(type U3 (vec (f64-vec 4) 3))\n" ++ "(type U4 (vec (f64-vec 4) 3))\n" ++ "(def f1 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n" ++ "(def f2 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n" ++ "(def f3 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n" ++ "(def f4 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n" ++ "(def g (p)\n" ++ "  (list\n" ++ "    (lambda ((a (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at a 0))\n" ++ "    (lambda ((b (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at b 0))\n" ++ "    (lambda ((c (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at c 0))\n" ++ "    (lambda ((d (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at d 0))))\n"),
            xaf_st_no_type_candidates("t9b-no-false-discover-macros-and-ho", "t9b.aln", SDisc, DcfgLow, DcfgHo)
        end, xaf_st_case_with_prefix(
            "t9b-t2-allow-valid-static-sized-vec-effect-arg",
            ("(struct (Router !e) (id i64))\n" ++ "(struct Board (cells (f64-vec 4)))\n" ++ "(defmacro mk-cells (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n" ++ "(defmacro mk-tags (v) `(lambda ((ts (vec str 3))) -> (vec str 3) (if (len ts) ts ,v)))\n" ++ "(defmacro mk-grid (v) `(lambda ((g (vec (vec i64 2) 3))) -> i64 (+ (len g) (+ ,v 2))))\n" ++ "(defmacro mk-let (v) `(let (((cs (f64-vec 4)) (Board-cells ,v))) (len cs)))\n" ++ "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list (u8-vec 8)))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n" ++ "(defmacro mk-eff (v) `(lambda ((r (Router !io))) -> (Router !io) (if ,v r r)))\n" ++ "(defmacro mk-evar (v) `(lambda ((r (Router !e))) -> i64 (+ (Router-id r) (+ ,v 2))))\n" ++ "(def f (b q)\n"),
            ("  (list\n" ++ "    (lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ 9 2)))\n" ++ "    (lambda ((ts (vec str 3))) -> (vec str 3) (if (len ts) ts q))\n" ++ "    (lambda ((g (vec (vec i64 2) 3))) -> i64 (+ (len g) (+ 9 2)))\n" ++ "    (let (((cs (f64-vec 4)) (Board-cells b))) (len cs))\n" ++ "    (lambda ((a i64) &rest (xs (list (u8-vec 8)))) -> i64 (+ (+ a (len xs)) (+ 9 2)))\n" ++ "    (lambda ((r (Router !io))) -> (Router !io) (if q r r))\n" ++ "    (lambda ((r (Router !e))) -> i64 (+ (Router-id r) (+ 9 2)))))\n"),
            ("  (list (mk-cells 9)\n" ++ "    (mk-tags q)\n" ++ "    (mk-grid 9)\n" ++ "    (mk-let b)\n" ++ "    (mk-rest 9)\n" ++ "    (mk-eff q)\n" ++ "    (mk-evar 9)))\n"),
            AllFold
        ), xaf_st_unchanged(
            "t9b-t2-reject-unquoted-length-and-modlocal",
            ("(module m\n" ++ "  (export run)\n" ++ "  (type MyTy str)\n" ++ "  (defmacro m-unq-len (n v) `(lambda ((xs (vec i64 ,n))) (+ (+ (len xs) 1) (+ ,v 2))))\n" ++ "  (defmacro m-unq-elem (ty v) `(lambda ((xs (vec ,ty 3))) (+ (+ (len xs) 1) (+ ,v 2))))\n" ++ "  (defmacro m-mod-vec (v) `(lambda ((xs (vec MyTy 3))) (+ (+ (len xs) 1) (+ ,v 2))))\n" ++ "  (defmacro m-mod-cells (v) `(let (((cs (f64-vec 4)) (make-cells MyTy))) (+ (len cs) (+ ,v 2))))\n" ++ "  (def (run MyTy) ((p MyTy)) -> i64\n" ++ "    (list\n" ++ "      (lambda ((xs (vec i64 3))) (+ (+ (len xs) 1) (+ 9 2)))\n" ++ "      (lambda ((xs (vec MyTy 3))) (+ (+ (len xs) 1) (+ 9 2)))\n" ++ "      (let (((cs (f64-vec 4)) (make-cells MyTy))) (+ (len cs) (+ 9 2))))))\n"),
            AllFold
        ), xaf_st_thread_typing(
            "t9b-effect-var-arg-not-unique-thread",
            All,
            ("(struct (Router !e) (id i64))\n" ++ "(type (RouteOf a !e) (Route a i64 !e))\n" ++ "(struct (Route v w !e) (k v) (val w))\n"),
            [("(def f-cells ((c (f64-vec 4))) -> (f64-vec 4)")("c", "a", "b", nil), ("(def f-grid ((g (vec (vec i64 2) 3))) -> (vec (vec i64 2) 3)")("g", "a", "b", nil), ("(def f-router ((r (Router !io))) -> (Router !io)")("r", "a", "b", nil), ("(def f-alias ((r (RouteOf str !io))) -> (RouteOf str !io)")("r", "a", "b", nil), ("(def f-uniq ((v (!vec i64))) -> (!vec i64)")("v", "a", "b", true)]
        )]
    ).

%% Wave T9C self-tests: `trait`/`impl` declarations and constrained generic headers stay byte-exact,
%% lay out one member per line when rebuilt, and are never folded or discovered as macro call sites.
% !caps: (!io !fs !exec)
xaf_run_wave_t9c_self_tests() ->
    All = al_vec([true, true, true, true, nil, nil]),
    AllFold = al_vec([true, true, true, true, true, nil]),
    FoldDisc = al_vec([nil, nil, nil, nil, true, true]),
    DcfgLow = al_vec([true, "auto-mac-", 1, 15, nil]),
    DcfgHo = al_vec([true, "auto-mac-", 1, 15, true]),
    SCanon = (";; Total ordering over one type.\n" ++ "(trait (Ord a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (eqv ((x a) (y a)) -> bool))\n" ++ "\n" ++ ";; Machine integers order by value.\n" ++ "(impl (Ord i64)\n" ++ "  (def cmp ((x i64) (y i64)) -> i64\n" ++ "    (cond\n" ++ "      ((fx< x y) -1)\n" ++ "      ((fx> x y) 1)\n" ++ "      (t 0)))\n" ++ "  (def- eqv ((x i64) (y i64)) -> bool (fx= x y)))\n" ++ "\n" ++ ";; Pick the larger of two ordered values, tagging the comparison.\n" ++ "(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n" ++ "  (if (fx> (cmp x y) 0) x y))\n" ++ "\n" ++ ";; Equality over one constrained type variable.\n" ++ "(def (same (a Eq)) ((x a) (y a)) -> bool\n" ++ "  (eqv x y))\n"),
    SMessyImpl = ("(trait (Ord a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (eqv ((x a) (y a)) -> bool))\n" ++ "\n" ++ "(impl (Ord i64)\n" ++ "       (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))\n" ++ "    (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n"),
    SMessyImplOut = ("(trait (Ord a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (eqv ((x a) (y a)) -> bool))\n" ++ "\n" ++ "(impl (Ord i64)\n" ++ "  (def cmp ((x i64) (y i64)) -> i64\n" ++ "    (cond\n" ++ "      ((fx< x y) -1)\n" ++ "      ((fx> x y) 1)\n" ++ "      (t 0)))\n" ++ "  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n"),
    STraitImplMacros = ("(defmacro cmp-sig (r)\n" ++ "  `(cmp ((x a) (y a)) -> ,r))\n" ++ "(defmacro ord-of (k)\n" ++ "  `(Ord (map ,k i64)))\n" ++ "(trait (Ord a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (eqv ((x a) (y a)) -> bool))\n" ++ "(impl (Ord (map str i64))\n" ++ "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" ++ "(def mirror (f)\n" ++ "  (list (f (cmp ((x a) (y a)) -> i64)) (f (Ord (map str i64)))))\n"),
    STraitImplMacrosOut = ("(defmacro cmp-sig (r)\n" ++ "  `(cmp ((x a) (y a)) -> ,r))\n" ++ "(defmacro ord-of (k)\n" ++ "  `(Ord (map ,k i64)))\n" ++ "(trait (Ord a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (eqv ((x a) (y a)) -> bool))\n" ++ "(impl (Ord (map str i64))\n" ++ "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" ++ "(def mirror (f)\n" ++ "  (list (f (cmp-sig i64)) (f (ord-of str))))\n"),
    SDiscTrait = ("(trait (Ord a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (eqv ((x a) (y a)) -> bool))\n" ++ "(trait (Eq a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (eqv ((x a) (y a)) -> bool))\n" ++ "(impl (Ord i64)\n" ++ "  (def c1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n" ++ "  (def c2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n"),
    SDiscDef = ("(def c1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n" ++ "(def c2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n"),
    xaf_all_pass(
        [xaf_st_unchanged("t9c-trait-impl-constrained-headers-stable", SCanon, All), xaf_st_unchanged("t9c-trait-impl-constrained-headers-stable-fold", SCanon, AllFold), xaf_st_case("t9c-impl-members-reindent-one-per-line", SMessyImpl, SMessyImplOut, All), xaf_st_case(
            "t9c-trait-member-never-collapsed-inline",
            "(trait (Sh a) (def shw ((x a)) -> str (let ((p (pre x))) (let ((q (post p))) (str q)))))\n",
            ("(trait (Sh a)\n" ++ "  (def shw ((x a)) -> str\n" ++ "    (->> x\n" ++ "      pre\n" ++ "      post\n" ++ "      str)))\n"),
            All
        ), xaf_st_case(
            "t9c-long-trait-impl-header-stays-on-head-line",
            ("(impl (Ordering (map str (vec (pair i64 i64) 32)) (list str) i64 bool f64)\n" ++ "       (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0))))\n" ++ "(trait (Ordering (vvvvvvvvvvvvvvvvvvvvvvvvvvvv a) (wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww b) c)\n" ++ "    (def cmp ((x a) (y b)) -> i64 (let ((p (pre x))) (let ((q (post p))) (fin q)))))\n"),
            ("(impl (Ordering (map str (vec (pair i64 i64) 32)) (list str) i64 bool f64)\n" ++ "  (def cmp ((x i64) (y i64)) -> i64\n" ++ "    (cond\n" ++ "      ((fx< x y) -1)\n" ++ "      ((fx> x y) 1)\n" ++ "      (t 0))))\n" ++ "(trait (Ordering (vvvvvvvvvvvvvvvvvvvvvvvvvvvv a) (wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww b) c)\n" ++ "  (def cmp ((x a) (y b)) -> i64\n" ++ "    (->> x\n" ++ "      pre\n" ++ "      post\n" ++ "      fin)))\n"),
            All
        ), xaf_st_case(
            "t9c-constrained-header-kept-on-def-line",
            ("(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n" ++ "  (let ((c (cmp x y)))\n" ++ "    (let ((d (sign c)))\n" ++ "      (if (fx> d 0) x y))))\n" ++ "(def (same (a Eq)) ((x a) (y a)) -> bool\n" ++ "  (let ((u (norm x)))\n" ++ "    (let ((v (norm y)))\n" ++ "      (eqv u v))))\n"),
            ("(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n" ++ "  (let* ((c (cmp x y))\n" ++ "         (d (sign c)))\n" ++ "    (if (fx> d 0) x y)))\n" ++ "(def (same (a Eq)) ((x a) (y a)) -> bool\n" ++ "  (let* ((u (norm x))\n" ++ "         (v (norm y)))\n" ++ "    (eqv u v)))\n"),
            All
        ), begin
            {values, Okf1, Chgf1, Outf1} = xaf_format_source(SMessyImpl, All),
            {values, Okf2, Chgf2, Outf2} = xaf_format_source(Outf1, All),
            {values, Okf3, Chgf3, Outf3} = xaf_format_source(Outf2, All),
            case (al_truthy(Okf1) andalso
                al_truthy(Okf2) andalso
                al_truthy(Okf3) andalso
                (not (Outf1 =:= SMessyImpl)) andalso
                (Outf2 =:= Outf1) andalso
                (Outf3 =:= Outf1)) of
                true ->
                    print("  [PASS] t9c-format-twice-equals-once"),
                    true;
                false ->
                    print(("[FAIL] t9c-format-twice-equals-once:\n" ++ Outf1 ++ "\n--\n" ++ Outf2)),
                    nil
            end
        end, xaf_st_case("t9c-no-false-fold-macros-trait-impl", STraitImplMacros, STraitImplMacrosOut, AllFold), xaf_st_case(
            "t9c-no-false-fold-discovered-trait-impl",
            STraitImplMacros,
            STraitImplMacrosOut,
            FoldDisc
        ), xaf_st_unchanged(
            "t9c-no-fold-whole-trait-impl-form",
            ("(defmacro mk-impl (b)\n" ++ "  `(impl (Ord i64)\n" ++ "     (def cmp ((x i64) (y i64)) -> i64 ,b)))\n" ++ "(defmacro mk-trait (nm)\n" ++ "  `(trait (,nm a)\n" ++ "     (cmp ((x a) (y a)) -> i64)\n" ++ "     (eqv ((x a) (y a)) -> bool)))\n" ++ "(impl (Ord i64)\n" ++ "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" ++ "(trait (Ord a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (eqv ((x a) (y a)) -> bool))\n"),
            AllFold
        ), xaf_st_case(
            "t9c-tier2-still-folds-impl-member-body",
            ("(defmacro inc1 (x)\n" ++ "  `(+ (* ,x 2) 1))\n" ++ "(def top-use ((n i64)) -> i64\n" ++ "  (+ (* n 2) 1))\n" ++ "(impl (Ord i64)\n" ++ "  (def cmp ((x i64) (y i64)) -> i64\n" ++ "    (+ (* x 2) 1)))\n"),
            ("(defmacro inc1 (x)\n" ++ "  `(+ (* ,x 2) 1))\n" ++ "(def top-use ((n i64)) -> i64\n" ++ "  (inc1 n))\n" ++ "(impl (Ord i64)\n" ++ "  (def cmp ((x i64) (y i64)) -> i64\n" ++ "    (inc1 x)))\n"),
            AllFold
        ), begin
            {values, Okd1, Outd1, Topd1} = xaf_discover_sources([al_cons("t9c-trait.aln", SDiscTrait)], DcfgLow),
            {values, Okd2, Outd2, Topd2} = xaf_discover_sources([al_cons("t9c-trait.aln", SDiscTrait)], DcfgHo),
            {values, Okd3, Outd3, Topd3} = xaf_discover_sources([al_cons("t9c-def.aln", SDiscDef)], DcfgLow),
            case (al_truthy(Okd1) andalso
                (Topd1 =:= nil orelse Topd1 =:= []) andalso
                al_truthy(Okd2) andalso
                (Topd2 =:= nil orelse Topd2 =:= []) andalso
                al_truthy(Okd3) andalso
                (xaf_list_len(Topd3) =:= 1)) of
                true ->
                    print("  [PASS] t9c-no-false-discover-macros-and-ho"),
                    true;
                false ->
                    print(("[FAIL] t9c-no-false-discover-macros-and-ho:\n" ++ Outd1 ++ "\n" ++ Outd2 ++ "\n" ++ Outd3)),
                    nil
            end
        end, xaf_st_thread_typing(
            "t9c-constrained-tparam-is-not-unique",
            All,
            "(import other/mod)\n",
            [("(def (f-plain a) ((c a)) -> a")("c", "p", "q", nil), ("(def (f-constrained (a Ord Eq) !e) ((c a)) -> a !e")("c", "p", "q", nil)]
        ), xaf_st_case(
            "t9c-no-fold-t1-shadowed-by-trait-method",
            ("(import macros)\n" ++ "(trait (Guard a) (when ((x a)) -> a))\n" ++ "(impl (Guard i64) (def when ((x i64)) -> i64 x))\n" ++ "(def (use-it (a Guard)) ((x a)) -> a\n" ++ "  (if (fx> 1 0) (when x) nil))\n" ++ "(def (other (a Guard)) ((x a)) -> a\n" ++ "  (let ((v (lookup x)))\n" ++ "    (if v (+ v 1) 0)))\n"),
            ("(import macros)\n" ++ "(trait (Guard a) (when ((x a)) -> a))\n" ++ "(impl (Guard i64) (def when ((x i64)) -> i64 x))\n" ++ "(def (use-it (a Guard)) ((x a)) -> a\n" ++ "  (if (fx> 1 0) (when x) nil))\n" ++ "(def (other (a Guard)) ((x a)) -> a\n" ++ "  (if-let (v (lookup x))\n" ++ "    (+ v 1)\n" ++ "    0))\n"),
            AllFold
        ), xaf_st_case(
            "t9c-fold-t1-when-no-trait-shadow",
            ("(import macros)\n" ++ "(trait (Guard a) (grd ((x a)) -> a))\n" ++ "(impl (Guard i64) (def grd ((x i64)) -> i64 x))\n" ++ "(def (use-it (a Guard)) ((x a)) -> a\n" ++ "  (if (fx> 1 0) (grd x) nil))\n"),
            ("(import macros)\n" ++ "(trait (Guard a) (grd ((x a)) -> a))\n" ++ "(impl (Guard i64) (def grd ((x i64)) -> i64 x))\n" ++ "(def (use-it (a Guard)) ((x a)) -> a\n" ++ "  (when (fx> 1 0) (grd x)))\n"),
            AllFold
        ), xaf_st_case_with_prefix(
            "t9c-no-fold-t2-macro-shadowed-by-impl-method",
            ("(defmacro cmp (x y)\n" ++ "  `(+ (* ,x 2) ,y))\n" ++ "(defmacro inc1 (x)\n" ++ "  `(+ (* ,x 3) 1))\n" ++ "(trait (Ord a)\n" ++ "  (cmp ((x a) (y a)) -> i64))\n" ++ "(impl (Ord i64)\n" ++ "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" ++ "(def (use-it (a Ord)) ((x i64) (y i64)) -> i64\n"),
            "  (list (+ (* x 2) y) (+ (* y 3) 1)))\n",
            "  (list (+ (* x 2) y) (inc1 y)))\n",
            AllFold
        ), xaf_st_unchanged(
            "t9c-no-fold-t2-shadowed-by-module-trait-method",
            ("(defmacro cmp (x y)\n" ++ "  `(+ (* ,x 2) ,y))\n" ++ "(module m\n" ++ "  (trait (Ord a)\n" ++ "    (cmp ((x a) (y a)) -> i64))\n" ++ "  (def use-m ((x i64) (y i64)) -> i64\n" ++ "    (+ (* x 2) y)))\n" ++ "(def use-top ((x i64) (y i64)) -> i64\n" ++ "  (+ (* x 2) y))\n"),
            AllFold
        ), xaf_st_case(
            "t9c-lexically-bound-trait-impl-names-still-formatted",
            ("(def uses-trait-var () -> i64\n" ++ "  (let ((trait (lambda (x y) (fx+ x y)))\n" ++ "        (impl (lambda (x y) (fx* x y))))\n" ++ "    (let ((a (trait 1 (if (fx> 2 1) 3 (if (fx> 1 0) 4 5)))))\n" ++ "      (impl a 2))))\n"),
            ("(def uses-trait-var () -> i64\n" ++ "  (let* ((trait (lambda (x y) (fx+ x y)))\n" ++ "         (impl (lambda (x y) (fx* x y)))\n" ++ "         (a\n" ++ "           (trait 1\n" ++ "             (cond\n" ++ "               ((fx> 2 1) 3)\n" ++ "               ((fx> 1 0) 4)\n" ++ "               (t 5)))))\n" ++ "    (impl a 2)))\n"),
            All
        ), xaf_st_case(
            "t9c-impl-member-spellings-and-rest-params",
            ("(impl (Ex i64)\n" ++ "  (def m1 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n" ++ "  (def- m2 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n" ++ "  (defun m3 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n" ++ "  (defun-local m4 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n" ++ "  (def m5 args (let ((p (f1 args))) (let ((q (f2 p))) (f3 q)))))\n"),
            ("(impl (Ex i64)\n" ++ "  (def m1 ((x i64)) -> i64\n" ++ "    (->> x\n" ++ "      f1\n" ++ "      f2\n" ++ "      f3))\n" ++ "  (def- m2 ((x i64)) -> i64\n" ++ "    (->> x\n" ++ "      f1\n" ++ "      f2\n" ++ "      f3))\n" ++ "  (defun m3 ((x i64)) -> i64\n" ++ "    (->> x\n" ++ "      f1\n" ++ "      f2\n" ++ "      f3))\n" ++ "  (defun-local m4 ((x i64)) -> i64\n" ++ "    (->> x\n" ++ "      f1\n" ++ "      f2\n" ++ "      f3))\n" ++ "  (def m5 args\n" ++ "    (->> args\n" ++ "      f1\n" ++ "      f2\n" ++ "      f3)))\n"),
            All
        ), xaf_st_case(
            "t9c-impl-member-effect-var-not-unique",
            ("(def step1 (x) x)\n" ++ "(def step2 (x) x)\n" ++ "(def step3 (x) x)\n" ++ "(impl (Ord i64)\n" ++ "  (def (cmp !e) ((r (Box !e))) -> (Box !e) !e\n" ++ "    (let* ((p (step1 r)) (q (step2 p))) (step3 q))))\n"),
            ("(def step1 (x) x)\n" ++ "(def step2 (x) x)\n" ++ "(def step3 (x) x)\n" ++ "(impl (Ord i64)\n" ++ "  (def (cmp !e) ((r (Box !e))) -> (Box !e) !e\n" ++ "    (->> r\n" ++ "      step1\n" ++ "      step2\n" ++ "      step3)))\n"),
            All
        ), xaf_st_unchanged(
            "w10-def-nil-params-preserves-return-type-and-contracts",
            ("(defmacro my-vec (a) `(or ,a (vec ,a 4)))\n" ++ "(def f nil -> (or i64 (vec i64 4))\n" ++ "  (ensures (if (> result 0) t (if (= result 0) t nil)))\n" ++ "  (vec 1 2 3 4))\n" ++ "(def g () -> (fn () (or i64 (vec i64 4)))\n" ++ "  (lambda nil -> (or i64 (vec i64 4))\n" ++ "    (vec 1 2 3 4)))\n"),
            AllFold
        ), xaf_st_case_with_prefix(
            "w10-def-nil-params-still-formats-body",
            "(def f nil -> (or i64 (or str bool))\n  (requires (and (> 1 0) (and (> 2 0) t)))\n",
            "  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n",
            "  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n",
            All
        ), begin
            {values, _Ok, Items, _Tr} = xaf_parse_cst("(a b . c)"),
            DotNd = xaf_disc_strip_spans(xaf_item_node(al_car(Items))),
            Emitted = xaf_emit_node("", DotNd, 0),
            Ok = (Emitted =:= "(a b . c)"),
            case al_truthy(Ok) of
                true ->
                    print("  [PASS] w10-emit-synthetic-dot-node"),
                    true;
                false ->
                    print(("[FAIL] w10-emit-synthetic-dot-node: got=" ++ Emitted)),
                    nil
            end
        end, xaf_st_thread_typing(
            "w10-stream-prescan-def-evar-parity",
            All,
            xaf_st_repeat(60, ";; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n", nil),
            [("(def (run-e !e) ((r (fn () i64 !e))) -> i64 !e")("r", "p", "q", nil)]
        )]
    ).

%% Wave T11 self-tests: `int`/`num` types, `:super` supertraits, default `def` trait methods,
%% and parameterized `impl` headers stay clean, idempotent, and free of false folding or discovery.
% !caps: (!io !fs !exec)
xaf_run_wave_t11_self_tests() ->
    xaf_all_pass([xaf_st_t11_types(), xaf_st_t11_supertraits(), xaf_st_t11_param_impls(), xaf_st_t11_headers(), xaf_st_t11_idempotence(), xaf_st_t11_impl_members()]).

%% Wave T11 part 1: `int` and `num` in every type position stay byte-identical, call positions still format
%% and thread, and neither macro folding nor type discovery fires on repeated type syntax.
% !caps: (!io !fs !exec)
xaf_st_t11_types() ->
    All = al_vec([true, true, true, true, nil, nil]),
    AllFold = al_vec([true, true, true, true, true, nil]),
    DcfgLow = al_vec([true, "auto-mac-", 1, 15, nil]),
    DcfgHo = al_vec([true, "auto-mac-", 1, 15, true]),
    SIntNumTypes = ("(type BigInt int)\n" ++ "(type Qty num)\n" ++ "(type OptInt (? int))\n" ++ "(type IntOrStr (or int str))\n" ++ "(type NumFn (fn (int) num))\n" ++ "(type IntNumTup (tuple int num))\n" ++ "(type IntNumVals (values int num))\n" ++ "(type Containers (pair (list int) (pair (vec num) (pair (map str int) (pvec int)))))\n" ++ "(struct Ledger (id int) (bal num) (tags (map str int)))\n" ++ "(struct Counter (val num))\n" ++ "(data Measure\n" ++ "  (Exact (n int))\n" ++ "  (Approx (v num))\n" ++ "  (Batch (xs (vec num)) (ys (pvec int))))\n" ++ "(def f1 ((a int) (b num) (c (? int)) (d (or int str))) -> (values int num)\n" ++ "  (let* (((x int) a)\n" ++ "         ((y num) b))\n" ++ "    (values x y)))\n" ++ "(def- f2 ((xs (list int)) (vs (vec num)) (m (map str int)) (p (pvec int)) (g (fn (int) num))) -> (tuple int num)\n" ++ "  (bind ((k int) (v num)) (f1 (car xs) (at vs 0) nil (car xs))\n" ++ "    (mv-let ((u int) (w num)) (values k (funcall g k))\n" ++ "      (list u w (len m) (len p)))))\n" ++ "(defun f3 ((x int) &rest (rs (list int))) -> (or int str)\n" ++ "  (let (((n int) (len rs)))\n" ++ "    (+ x n)))\n" ++ "(defun-local f4 ((f (fn (int) num))) -> (fn (int) num)\n" ++ "  (lambda ((z int)) -> num\n" ++ "    (funcall f z)))\n" ++ "(def f5 () -> (fn () int)\n" ++ "  (lambda nil -> int 0))\n"),
    xaf_all_pass(
        [xaf_st_unchanged("t11-int-num-all-type-positions-unchanged", SIntNumTypes, All), xaf_st_case(
            "t11-int-call-position-still-formatted-and-threaded",
            ("(import other/mod)\n" ++ "(def to-int-chain ((x num)) -> int\n" ++ "  (let ((a (str x)))\n" ++ "    (let ((b (int a)))\n" ++ "      (str b))))\n" ++ "(def parse-pair ((s str) (n int)) -> (values int num)\n" ++ "  (let (((v int) (int s)))\n" ++ "    (let (((w num) (+ v n)))\n" ++ "      (values v w))))\n"),
            ("(import other/mod)\n" ++ "(def to-int-chain ((x num)) -> int\n" ++ "  (->> x\n" ++ "    str\n" ++ "    int\n" ++ "    str))\n" ++ "(def parse-pair ((s str) (n int)) -> (values int num)\n" ++ "  (let* (((v int) (int s))\n" ++ "         ((w num) (+ v n)))\n" ++ "    (values v w)))\n"),
            All
        ), xaf_st_case_with_prefix(
            "t11-int-num-no-false-fold-macros",
            ("(defmacro wrap-list (x) `(list (list ,x)))\n" ++ "(defmacro wrap-vec (x) `(vec (vec ,x)))\n" ++ "(defmacro wrap-or (x) `(or ,x str bool))\n" ++ "(defmacro to-int-inc (x) `(+ (int ,x) 1))\n" ++ "(type IntList (list (list int)))\n" ++ "(type NumVec (vec (vec num)))\n" ++ "(type IntOrStr (or int str bool))\n" ++ "(struct Box (xs (list (list int))) (vs (vec (vec num))) (u (or int str bool)))\n" ++ "(data Val (IV (n int)) (NV (v num)) (LV (xs (list (list int)))))\n" ++ "(def f ((a (list (list int))) (b (vec (vec num))) (c (or int str bool)) &rest (rs (list (list int)))) -> (fn (int) num)\n" ++ "  (let (((y (or int str bool)) c))\n" ++ "    (bind ((p (list (list int))) (q (vec (vec num)))) (values a b)\n" ++ "      (lambda ((z int)) -> num\n"),
            "        (list (+ (int z) 1) (or y str bool))))))\n",
            "        (list (to-int-inc z) (wrap-or y))))))\n",
            AllFold
        ), begin
            SDisc = ("(type T1 (list int))\n" ++ "(type T2 (list int))\n" ++ "(type T3 (vec num))\n" ++ "(type T4 (vec num))\n" ++ "(type T5 (or int str))\n" ++ "(type T6 (or int str))\n" ++ "(type T7 (fn (int) num))\n" ++ "(type T8 (fn (int) num))\n" ++ "(def f1 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 1 2))\n" ++ "(def f2 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 3 4))\n" ++ "(def f3 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 5 6))\n" ++ "(def f4 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 7 8))\n" ++ "(def g ()\n" ++ "  (list\n" ++ "    (lambda nil -> (list int) nil)\n" ++ "    (lambda nil -> (list int) nil)\n" ++ "    (lambda nil -> (vec num) (vec))\n" ++ "    (lambda nil -> (vec num) (vec))))\n"),
            xaf_st_no_type_candidates(
                "t11-int-num-no-false-discover-macros-and-ho",
                "t11-types.aln",
                SDisc,
                DcfgLow,
                DcfgHo
            )
        end]
    ).

%% Wave T11 part 2: single and multiple `:super` supertrait headers stay unchanged, default trait-method
%% bodies still flatten, header comments survive, and a default method never shadows a macro of the same name.
% !caps: (!io !fs !exec)
xaf_st_t11_supertraits() ->
    All = al_vec([true, true, true, true, nil, nil]),
    AllFold = al_vec([true, true, true, true, true, nil]),
    SSuperCanon = ("(trait (Ord a) :super (Eq a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (def lt ((x a) (y a)) -> bool\n" ++ "    (fx< (cmp x y) 0)))\n" ++ "\n" ++ "(trait (PrettyOrd a) :super ((Eq a) (Show a))\n" ++ "  (pord ((x a) (y a)) -> i64)\n" ++ "  (def show-cmp ((x a) (y a)) -> str\n" ++ "    (str (pord x y))))\n"),
    xaf_all_pass(
        [xaf_st_unchanged("t11-supertrait-single-and-multi-unchanged", SSuperCanon, All), xaf_st_case(
            "t11-supertrait-default-method-flattened-bodyless-kept",
            ("(trait (Ord a) :super (Eq a)\n" ++ "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n" ++ "  (def lt ((x a) (y a)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r)))\n" ++ "  (def sign ((x a) (y a)) -> i64 (if (fx< (cmp x y) 0) -1 (if (fx> (cmp x y) 0) 1 0))))\n" ++ "(trait (RichOrd a) :super ((Eq a) (Show a))\n" ++ "  (rcmp ((x a) (y a)) -> i64)\n" ++ "  (def pipe ((x a)) -> str (let ((p (f1 x))) (let ((q (f2 p))) (f3 q)))))\n"),
            ("(trait (Ord a) :super (Eq a)\n" ++ "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n" ++ "  (def lt ((x a) (y a)) -> bool\n" ++ "    (let* ((c (cmp x y))\n" ++ "           (r (fx< c 0)))\n" ++ "      r))\n" ++ "  (def sign ((x a) (y a)) -> i64\n" ++ "    (cond\n" ++ "      ((fx< (cmp x y) 0) -1)\n" ++ "      ((fx> (cmp x y) 0) 1)\n" ++ "      (t 0))))\n" ++ "(trait (RichOrd a) :super ((Eq a) (Show a))\n" ++ "  (rcmp ((x a) (y a)) -> i64)\n" ++ "  (def pipe ((x a)) -> str\n" ++ "    (->> x\n" ++ "      f1\n" ++ "      f2\n" ++ "      f3)))\n"),
            All
        ), xaf_st_case(
            "t11-supertrait-header-comments-preserved",
            ("(trait (Ord a) :super (Eq a) ; extends Eq\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (def lt ((x a) (y a)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r))))\n" ++ "(trait (ShowOrd a)\n" ++ "  ;; requires both Eq and Show\n" ++ "  :super ((Eq a) (Show a))\n" ++ "  (def tag ((x a)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q)))))\n"),
            ("(trait (Ord a) :super (Eq a) ; extends Eq\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (def lt ((x a) (y a)) -> bool\n" ++ "    (let* ((c (cmp x y))\n" ++ "           (r (fx< c 0)))\n" ++ "      r)))\n" ++ "(trait (ShowOrd a)\n" ++ "  ;; requires both Eq and Show\n" ++ "  :super ((Eq a) (Show a))\n" ++ "  (def tag ((x a)) -> i64\n" ++ "    (->> x\n" ++ "      f1\n" ++ "      f2\n" ++ "      f3)))\n"),
            All
        ), xaf_st_case(
            "t11-default-trait-method-shadows-t1-and-t2-not-super",
            ("(import macros)\n" ++ "(defmacro lt (a b) `(< (* ,a 2) ,b))\n" ++ "(defmacro clone (x) `(+ (* ,x 3) 1))\n" ++ "(trait (Guard a) :super (Clone a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (def when ((x a)) -> a x)\n" ++ "  (def lt ((x a) (y a)) -> bool (fx< (cmp x y) 0)))\n" ++ "(def use-sites ((x i64) (y i64)) -> (list any)\n" ++ "  (list\n" ++ "    (if (fx> x 0) (when x) nil)\n" ++ "    (let ((v (lookup x)))\n" ++ "      (if v (+ v 1) 0))\n" ++ "    (< (* x 2) y)\n" ++ "    (+ (* x 3) 1)))\n"),
            ("(import macros)\n" ++ "(defmacro lt (a b) `(< (* ,a 2) ,b))\n" ++ "(defmacro clone (x) `(+ (* ,x 3) 1))\n" ++ "(trait (Guard a) :super (Clone a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (def when ((x a)) -> a x)\n" ++ "  (def lt ((x a) (y a)) -> bool (fx< (cmp x y) 0)))\n" ++ "(def use-sites ((x i64) (y i64)) -> (list any)\n" ++ "  (list (if (fx> x 0) (when x) nil)\n" ++ "    (if-let (v (lookup x))\n" ++ "      (+ v 1)\n" ++ "      0)\n" ++ "    (< (* x 2) y)\n" ++ "    (clone x)))\n"),
            AllFold
        )]
    ).

%% Wave T11 part 3: parameterized `impl` headers stay unchanged while their member bodies transform, an empty
%% parameterized impl is kept, and no trait or impl name is mistaken for a macro or a type parameter.
% !caps: (!io !fs !exec)
xaf_st_t11_param_impls() ->
    All = al_vec([true, true, true, true, nil, nil]),
    AllFold = al_vec([true, true, true, true, true, nil]),
    xaf_all_pass(
        [xaf_st_case(
            "t11-param-impl-headers-unchanged-bodies-transformed",
            ("(struct (Box a) (val a))\n" ++ "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n" ++ "(impl ((a Ord)) (Ord (list a))\n" ++ "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (if (null xs) -1 (if (null ys) 1 0))))\n" ++ "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" ++ "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 (let ((u (f1 p1))) (let ((v (f2 u))) (f3 v)))))\n" ++ "(impl ((a Ord)) (Ord (Box a))\n" ++ "  (def cmp ((x (Box a)) (y (Box a))) -> i64 (let ((vx (Box-val x))) (let ((vy (Box-val y))) (cmp vx vy)))))\n" ++ "(impl (a) (Show (Tree a))\n" ++ "  (def show ((t (Tree a))) -> str (let ((s (to-str t))) (let ((r (wrap s))) r))))\n"),
            ("(struct (Box a) (val a))\n" ++ "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n" ++ "(impl ((a Ord)) (Ord (list a))\n" ++ "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n" ++ "    (cond\n" ++ "      ((null xs) -1)\n" ++ "      ((null ys) 1)\n" ++ "      (t 0))))\n" ++ "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" ++ "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n" ++ "    (->> p1\n" ++ "      f1\n" ++ "      f2\n" ++ "      f3)))\n" ++ "(impl ((a Ord)) (Ord (Box a))\n" ++ "  (def cmp ((x (Box a)) (y (Box a))) -> i64\n" ++ "    (let* ((vx (Box-val x))\n" ++ "           (vy (Box-val y)))\n" ++ "      (cmp vx vy))))\n" ++ "(impl (a) (Show (Tree a))\n" ++ "  (def show ((t (Tree a))) -> str\n" ++ "    (let* ((s (to-str t))\n" ++ "           (r (wrap s)))\n" ++ "      r)))\n"),
            All
        ), xaf_st_case(
            "t11-param-impl-empty-and-no-false-trait-shadow",
            ("(struct Counter (val num))\n" ++ "(defmacro ord (x) `(+ (* ,x 2) 1))\n" ++ "(defmacro cmp (x y) `(- (* ,x 3) ,y))\n" ++ "(defmacro Counter-num (x) `(+ ,x 99))\n" ++ "(impl ((a Ord)) (Ord (list a)))\n" ++ "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" ++ "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" ++ "(def f ((x i64) (y i64)) -> (list i64)\n" ++ "  (list (+ (* x 2) 1) (- (* x 3) y) (+ x 99)))\n"),
            ("(struct Counter (val num))\n" ++ "(defmacro ord (x) `(+ (* ,x 2) 1))\n" ++ "(defmacro cmp (x y) `(- (* ,x 3) ,y))\n" ++ "(defmacro Counter-num (x) `(+ ,x 99))\n" ++ "(impl ((a Ord)) (Ord (list a)))\n" ++ "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" ++ "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" ++ "(def f ((x i64) (y i64)) -> (list i64)\n" ++ "  (list (ord x) (- (* x 3) y) (Counter-num x)))\n"),
            AllFold
        ), xaf_st_case(
            "t11-tparam-in-trait-default-and-param-impl-not-unique",
            ("(import other/mod)\n" ++ "(def step1 (x) x)\n" ++ "(def step2 (x) x)\n" ++ "(def step3 (x) x)\n" ++ "(trait (Ord a) :super (Eq a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (def norm ((x a)) -> a\n" ++ "    (let* ((p (step1 x)) (q (step2 p))) (step3 q))))\n" ++ "(impl ((a Ord)) (Ord (Box a))\n" ++ "  (def cmp ((x a) (y a)) -> i64\n" ++ "    (let* ((p (step1 x)) (q (step2 p))) (step3 q))))\n"),
            ("(import other/mod)\n" ++ "(def step1 (x) x)\n" ++ "(def step2 (x) x)\n" ++ "(def step3 (x) x)\n" ++ "(trait (Ord a) :super (Eq a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (def norm ((x a)) -> a\n" ++ "    (->> x\n" ++ "      step1\n" ++ "      step2\n" ++ "      step3)))\n" ++ "(impl ((a Ord)) (Ord (Box a))\n" ++ "  (def cmp ((x a) (y a)) -> i64\n" ++ "    (->> x\n" ++ "      step1\n" ++ "      step2\n" ++ "      step3)))\n"),
            All
        )]
    ).

%% Wave T11 part 4: macro folding inside trait and parameterized impl headers folds only real call sites, and
%% neither discovery mode proposes a candidate from a repeated supertrait header or default-method body.
% !caps: (!io !fs !exec)
xaf_st_t11_headers() ->
    AllFold = al_vec([true, true, true, true, true, nil]),
    FoldDisc = al_vec([nil, nil, nil, nil, true, true]),
    DcfgLow = al_vec([true, "auto-mac-", 1, 15, nil]),
    DcfgHo = al_vec([true, "auto-mac-", 1, 15, true]),
    xaf_all_pass(
        [begin
            SHdrFold = ("(defmacro super-eq (a) `(Eq (list ,a)))\n" ++ "(defmacro ord-list (a) `(Ord (list ,a)))\n" ++ "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n" ++ "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n" ++ "(trait (Ord a) :super (Eq (list a))\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (def bump ((x i64)) -> i64 (+ (* x 2) 1)))\n" ++ "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n" ++ "  (rcmp ((x a) (y a)) -> i64))\n" ++ "(impl ((a Ord)) (Ord (list a))\n" ++ "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (+ (* (len xs) 2) 1)))\n" ++ "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" ++ "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" ++ "(def mirror (f)\n" ++ "  (list (f (Eq (list a))) (f (Ord (list a))) (f (Ord (pair a b)))))\n"),
            SHdrFoldOut = ("(defmacro super-eq (a) `(Eq (list ,a)))\n" ++ "(defmacro ord-list (a) `(Ord (list ,a)))\n" ++ "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n" ++ "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n" ++ "(trait (Ord a) :super (Eq (list a))\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (def bump ((x i64)) -> i64\n" ++ "    (inc1 x)))\n" ++ "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n" ++ "  (rcmp ((x a) (y a)) -> i64))\n" ++ "(impl ((a Ord)) (Ord (list a))\n" ++ "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n" ++ "    (inc1 (len xs))))\n" ++ "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" ++ "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" ++ "(def mirror (f)\n" ++ "  (list (f (super-eq a)) (f (ord-list a)) (f (ord-pair a b))))\n"),
            SHdrDiscOut = ("(defmacro super-eq (a) `(Eq (list ,a)))\n" ++ "(defmacro ord-list (a) `(Ord (list ,a)))\n" ++ "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n" ++ "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n" ++ "(trait (Ord a) :super (Eq (list a))\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (def bump ((x i64)) -> i64 (+ (* x 2) 1)))\n" ++ "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n" ++ "  (rcmp ((x a) (y a)) -> i64))\n" ++ "(impl ((a Ord)) (Ord (list a))\n" ++ "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (+ (* (len xs) 2) 1)))\n" ++ "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" ++ "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" ++ "(def mirror (f)\n" ++ "  (list (f (super-eq a)) (f (ord-list a)) (f (ord-pair a b))))\n"),
            {values, Ok1, _C1, Out1} = xaf_format_source(SHdrFold, AllFold),
            {values, Ok2, _C2, Out2} = xaf_format_source(SHdrFold, FoldDisc),
            case (al_truthy(Ok1) andalso
                (Out1 =:= SHdrFoldOut) andalso
                al_truthy(Ok2) andalso
                (Out2 =:= SHdrDiscOut)) of
                true ->
                    print("  [PASS] t11-no-false-fold-macros-and-discovered-new-headers"),
                    true;
                false ->
                    print(("[FAIL] t11-no-false-fold-macros-and-discovered-new-headers:\n" ++ Out1 ++ "\n--\n" ++ Out2)),
                    nil
            end
        end, begin
            SDiscHdrs = ("(trait (Ord1 a) :super (Eq a)\n" ++ "  (c1 ((x a) (y a)) -> i64)\n" ++ "  (def d1 ((x a) (y a)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n" ++ "(trait (Ord2 a) :super ((Eq a) (Show a))\n" ++ "  (c2 ((x a) (y a)) -> i64)\n" ++ "  (def d2 ((x a) (y a)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n" ++ "(impl ((a Ord)) (Ord (list a))\n" ++ "  (def m1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n" ++ "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" ++ "  (def m2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n"),
            xaf_st_no_type_candidates(
                "t11-no-false-discover-new-headers-and-defaults",
                "t11-hdrs.aln",
                SDiscHdrs,
                DcfgLow,
                DcfgHo
            )
        end]
    ).

%% Wave T11 part 5: formatting every construct of the wave twice equals formatting it once, with and without
%% folding, and stream mode over a padded source agrees byte for byte with the whole-file run.
% !caps: (!io !fs !exec)
xaf_st_t11_idempotence() ->
    All = al_vec([true, true, true, true, nil, nil]),
    AllFold = al_vec([true, true, true, true, true, nil]),
    SIdempAll = ("(type Qty num)\n" ++ "(type IntPair (tuple int num))\n" ++ "(struct (Box a) (val a) (cnt int) (wt num))\n" ++ "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n" ++ "(trait (Ord a) :super (Eq a)\n" ++ "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n" ++ "  (def lt ((x a) (y a)) -> bool\n" ++ "    (let ((c (cmp x y)))\n" ++ "      (let ((r (fx< c 0)))\n" ++ "        r))))\n" ++ "(trait (RichOrd a) :super ((Eq a) (Show a))\n" ++ "  (rcmp ((x a) (y a)) -> int)\n" ++ "  (def rtag ((x a) (y a)) -> int\n" ++ "    (if (fx< (rcmp x y) 0) -1 (if (fx> (rcmp x y) 0) 1 0))))\n" ++ "(impl ((a Ord)) (Ord (list a))\n" ++ "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n" ++ "    (let ((n (len xs)))\n" ++ "      (let ((m (len ys)))\n" ++ "        (fx- n m)))))\n" ++ "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" ++ "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n" ++ "    (let ((a1 (step1 p1)))\n" ++ "      (let ((a2 (step2 a1)))\n" ++ "        (step3 a2)))))\n" ++ "(impl ((a Ord)) (Ord (Box a))\n" ++ "  (def cmp ((x (Box a)) (y (Box a))) -> i64\n" ++ "    (let ((vx (Box-val x)))\n" ++ "      (let ((vy (Box-val y)))\n" ++ "        (cmp vx vy)))))\n" ++ "(def parse-num ((s str) (k num)) -> int\n" ++ "  (let ((n (int s)))\n" ++ "    (let ((m (+ n k)))\n" ++ "      (int m))))\n"),
    xaf_all_pass(
        [begin
            {values, Ok1, _C1, Out1} = xaf_format_source(SIdempAll, All),
            {values, Ok2, Chg2, Out2} = xaf_format_source(Out1, All),
            {values, Ok3, Chg3, Out3} = xaf_format_source(Out2, All),
            {values, Okf1, _Cf1, Outf1} = xaf_format_source(SIdempAll, AllFold),
            {values, Okf2, Chgf2, Outf2} = xaf_format_source(Outf1, AllFold),
            case (al_truthy(Ok1) andalso
                al_truthy(Ok2) andalso
                al_truthy(Ok3) andalso
                al_truthy(Okf1) andalso
                al_truthy(Okf2) andalso
                (not (Out1 =:= SIdempAll)) andalso
                (not al_truthy(Chg2)) andalso
                (Out2 =:= Out1) andalso
                (not al_truthy(Chg3)) andalso
                (Out3 =:= Out1) andalso
                (not al_truthy(Chgf2)) andalso
                (Outf2 =:= Outf1)) of
                true ->
                    print("  [PASS] t11-idempotent-twice-equals-once-all-constructs"),
                    true;
                false ->
                    print(("[FAIL] t11-idempotent-twice-equals-once-all-constructs:\n" ++ Out1 ++ "\n--\n" ++ Out2)),
                    nil
            end
        end, begin
            Pad = xaf_st_repeat(60, ";; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n", nil),
            BigSrc = (Pad ++ SIdempAll),
            {values, Ok1_1, Chg1, Out1_1} = xaf_format_source(BigSrc, All),
            {values, Ok2_1, Chg2_1, Out2_1} = xaf_format_source(Out1_1, All),
            {values, OkSm, _Cs, OutSm} = xaf_format_source(SIdempAll, All),
            case (al_truthy(Ok1_1) andalso
                al_truthy(Chg1) andalso
                al_truthy(Ok2_1) andalso
                (not al_truthy(Chg2_1)) andalso
                al_truthy(OkSm) andalso
                (Out1_1 =:= (Pad ++ OutSm)) andalso
                (Out2_1 =:= Out1_1)) of
                true ->
                    print("  [PASS] t11-stream-mode-parity-all-constructs"),
                    true;
                false ->
                    print(("[FAIL] t11-stream-mode-parity-all-constructs:\n" ++ Out1_1)),
                    nil
            end
        end]
    ).

%% Wave T11 part 6: a macro call or a non-`def` form as an impl's first member stays a member rather than
%% becoming a header item, and every parameterized impl cons shape is classified the same way on a reformat.
% !caps: (!io !fs !exec)
xaf_st_t11_impl_members() ->
    All = al_vec([true, true, true, true, nil, nil]),
    xaf_all_pass(
        [begin
            SIn = ("(defmacro gen-cmp (x) `(def cmp ((a i64) (b i64)) -> i64 ,x))\n" ++ "(impl (Ord i64)\n" ++ "  (gen-cmp (let ((u (f1 1))) (let ((v (f2 u))) (f3 v))))\n" ++ "  (def lt ((x i64) (y i64)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r))))\n"),
            SOut = ("(defmacro gen-cmp (x) `(def cmp ((a i64) (b i64)) -> i64 ,x))\n" ++ "(impl (Ord i64)\n" ++ "  (gen-cmp (let ((u (f1 1))) (let ((v (f2 u))) (f3 v))))\n" ++ "  (def lt ((x i64) (y i64)) -> bool\n" ++ "    (let* ((c (cmp x y))\n" ++ "           (r (fx< c 0)))\n" ++ "      r)))\n"),
            {values, Ok1, Chg1, Out1} = xaf_format_source(SIn, All),
            {values, Ok2, Chg2, Out2} = xaf_format_source(Out1, All),
            case (al_truthy(Ok1) andalso
                al_truthy(Chg1) andalso
                (Out1 =:= SOut) andalso
                al_truthy(Ok2) andalso
                (not al_truthy(Chg2)) andalso
                (Out2 =:= Out1)) of
                true ->
                    print("  [PASS] t11-concrete-impl-macro-first-member-stays-member"),
                    true;
                false ->
                    print(("[FAIL] t11-concrete-impl-macro-first-member-stays-member:\n" ++ Out1)),
                    nil
            end
        end, begin
            SIn_1 = ("(impl (Ord Pt)\n" ++ "  (with-defaults (cmp eqv))\n" ++ "  (def lt ((x Pt) (y Pt)) -> bool (if (fx< (cmp x y) 0) t (if (fx> (cmp x y) 0) nil nil))))\n" ++ "(impl (Ord (Box i64))\n" ++ "  (note-impl \"box\")\n" ++ "  (def cmp ((x (Box i64)) (y (Box i64))) -> i64 (let ((a (Box-val x))) (let ((b (Box-val y))) (fx- a b)))))\n"),
            SOut_1 = ("(impl (Ord Pt)\n" ++ "  (with-defaults (cmp eqv))\n" ++ "  (def lt ((x Pt) (y Pt)) -> bool\n" ++ "    (cond\n" ++ "      ((fx< (cmp x y) 0) t)\n" ++ "      ((fx> (cmp x y) 0) nil)\n" ++ "      (t nil))))\n" ++ "(impl (Ord (Box i64))\n" ++ "  (note-impl \"box\")\n" ++ "  (def cmp ((x (Box i64)) (y (Box i64))) -> i64\n" ++ "    (let* ((a (Box-val x))\n" ++ "           (b (Box-val y)))\n" ++ "      (fx- a b))))\n"),
            {values, Ok1_1, Chg1_1, Out1_1} = xaf_format_source(SIn_1, All),
            {values, Ok2_1, Chg2_1, Out2_1} = xaf_format_source(Out1_1, All),
            case (al_truthy(Ok1_1) andalso
                al_truthy(Chg1_1) andalso
                (Out1_1 =:= SOut_1) andalso
                al_truthy(Ok2_1) andalso
                (not al_truthy(Chg2_1)) andalso
                (Out2_1 =:= Out1_1)) of
                true ->
                    print("  [PASS] t11-concrete-impl-nondef-first-member-stays-member"),
                    true;
                false ->
                    print(("[FAIL] t11-concrete-impl-nondef-first-member-stays-member:\n" ++ Out1_1)),
                    nil
            end
        end, begin
            SIn_2 = ("(defmacro gen-eq (x) `(def eqv ((a (list t)) (b (list t))) -> bool ,x))\n" ++ "(impl ((a Ord)) (Ord (list a))\n" ++ "  (gen-eq t)\n" ++ "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (let ((n (len xs))) (let ((m (len ys))) (fx- n m)))))\n" ++ "(impl ((a m/Ord) (b Ord)) (Ord (pair a b))\n" ++ "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 (let ((u (f1 p1))) (let ((v (f2 u))) (f3 v)))))\n" ++ "(impl ((a)) (Show (Box a))\n" ++ "  (def show ((x (Box a))) -> str (let ((s (to-str x))) (let ((r (wrap s))) r))))\n" ++ "(impl (a) (Show (Tree a))\n" ++ "  (def show ((t (Tree a))) -> str (let ((s (to-str t))) (let ((r (wrap s))) r))))\n"),
            SOut_2 = ("(defmacro gen-eq (x) `(def eqv ((a (list t)) (b (list t))) -> bool ,x))\n" ++ "(impl ((a Ord)) (Ord (list a))\n" ++ "  (gen-eq t)\n" ++ "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n" ++ "    (let* ((n (len xs))\n" ++ "           (m (len ys)))\n" ++ "      (fx- n m))))\n" ++ "(impl ((a m/Ord) (b Ord)) (Ord (pair a b))\n" ++ "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n" ++ "    (->> p1\n" ++ "      f1\n" ++ "      f2\n" ++ "      f3)))\n" ++ "(impl ((a)) (Show (Box a))\n" ++ "  (def show ((x (Box a))) -> str\n" ++ "    (let* ((s (to-str x))\n" ++ "           (r (wrap s)))\n" ++ "      r)))\n" ++ "(impl (a) (Show (Tree a))\n" ++ "  (def show ((t (Tree a))) -> str\n" ++ "    (let* ((s (to-str t))\n" ++ "           (r (wrap s)))\n" ++ "      r)))\n"),
            {values, Ok1_2, Chg1_2, Out1_2} = xaf_format_source(SIn_2, All),
            {values, Ok2_2, Chg2_2, Out2_2} = xaf_format_source(Out1_2, All),
            case (al_truthy(Ok1_2) andalso
                al_truthy(Chg1_2) andalso
                (Out1_2 =:= SOut_2) andalso
                al_truthy(Ok2_2) andalso
                (not al_truthy(Chg2_2)) andalso
                (Out2_2 =:= Out1_2)) of
                true ->
                    print("  [PASS] t11-param-impl-cons-shape-classified-and-idempotent"),
                    true;
                false ->
                    print(("[FAIL] t11-param-impl-cons-shape-classified-and-idempotent:\n" ++ Out1_2)),
                    nil
            end
        end]
    ).

%% Master `--self-test` suite exercising flattening, comment preservation, reader parity, atomic writes, folding, and discovery.
% !caps: (!io !fs !exec !try)
xaf_run_self_test() ->
    All = al_vec([true, true, true, true, nil, nil]),
    Ok_3 = xaf_all_pass(
        [xaf_st_case(
            "nested-let-to-letstar",
            "(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n",
            "(def f (x)\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (+ a b)))\n",
            All
        ), xaf_st_case(
            "buf-chain-to-thread",
            "(def emit (acc)\n  (let ((buf (xa-op1 \"label\" \"L1\" acc)))\n    (let ((buf (xa-op2 \"and-ri\" 1 31 buf)))\n      (xa-rt-epi-onto buf))))\n",
            "(def emit (acc)\n  (->> acc\n    (xa-op1 \"label\" \"L1\")\n    (xa-op2 \"and-ri\" 1 31)\n    xa-rt-epi-onto))\n",
            All
        ), xaf_st_case(
            "linear-renamed-chain-to-thread",
            "(def emit2 (mod)\n  (let ((m1 (xa-cmod-emit (list 1 11 0) mod)))\n    (let ((m2 (xa-cmod-emit (list 2 10 4 0) m1)))\n      (xa-cmod-emit (list 3 4 0 2) m2))))\n",
            "(def emit2 (mod)\n  (->> mod\n    (xa-cmod-emit (list 1 11 0))\n    (xa-cmod-emit (list 2 10 4 0))\n    (xa-cmod-emit (list 3 4 0 2))))\n",
            All
        ), xaf_st_case(
            "preserve-comments-in-thread",
            "(def emitc (acc)\n  ;; start\n  (let ((buf (xa-op1 \"label\" \"L1\" acc)))\n    ;; middle\n    (let ((buf (xa-op2 \"and-ri\" 1 31 buf)))\n      ;; end\n      (xa-op1 \"jmp\" \"done\" buf))))\n",
            "(def emitc (acc)\n  ;; start\n  (->> acc\n    (xa-op1 \"label\" \"L1\")\n    ;; middle\n    (xa-op2 \"and-ri\" 1 31)\n    ;; end\n    (xa-op1 \"jmp\" \"done\")))\n",
            All
        ), xaf_st_case(
            "elseif-to-cond",
            "(def g (x)\n  (if (= x 1)\n    10\n    (if (= x 2)\n      20\n      30)))\n",
            "(def g (x)\n  (cond\n    ((= x 1) 10)\n    ((= x 2) 20)\n    (t 30)))\n",
            All
        ), xaf_st_case(
            "then-guard-to-and",
            "(def h (a b)\n  (if a\n    (if b\n      42\n      nil)\n    nil))\n",
            "(def h (a b)\n  (if (and a b)\n    42\n    nil))\n",
            All
        ), xaf_st_unchanged(
            "no-corrupt-par-let-shadow",
            "(def s (a)\n  (let ((a 1) (b a))\n    (let ((c (+ a b)))\n      c)))\n",
            All
        ), xaf_st_unchanged(
            "no-cond-when-t-shadowed",
            "(def st (t x)\n  (if (= x 1)\n    10\n    (if (= x 2)\n      20\n      t)))\n",
            All
        ), xaf_st_case(
            "no-thread-when-double-use",
            "(def dbl (acc)\n  (let ((b (f acc)))\n    (let ((b (g b b)))\n      (h b))))\n",
            "(def dbl (acc)\n  (let* ((b (f acc))\n         (b (g b b)))\n    (h b)))\n",
            All
        ), xaf_st_unchanged(
            "skip-quoted-code",
            "(def q ()\n  '(let ((a 1)) (let ((b 2)) (if a (if b 1 2) 3))))\n",
            All
        ), xaf_st_case(
            "no-peel-impure-init-order",
            "(def ord (a)\n  (let ((b (f (err1 a) (err2 a))))\n    (let ((b (g b)))\n      (h b))))\n",
            "(def ord (a)\n  (->> (f (err1 a) (err2 a))\n    g\n    h))\n",
            All
        ), xaf_st_case(
            "nested-call-unwrap-in-thread",
            "(def nest (acc)\n  (let ((buf (xa-rt-data-q \"a\" 0 acc)))\n    (let ((buf (xa-rt-data-q \"c\" 0 (xa-rt-data-q \"b\" 0 buf))))\n      (xa-rt-data-q \"d\" 0 buf))))\n",
            "(def nest (acc)\n  (->> acc\n    (xa-rt-data-q \"a\" 0)\n    (xa-rt-data-q \"b\" 0)\n    (xa-rt-data-q \"c\" 0)\n    (xa-rt-data-q \"d\" 0)))\n",
            All
        ), xaf_st_case(
            "flatten-nested-and-or",
            "(def ao (a b c d)\n  (and a (and b (or c (or d nil)))))\n",
            "(def ao (a b c d)\n  (and a b (or c d nil)))\n",
            All
        ), xaf_st_unchanged("no-splice-empty-and", "(def ea (a)\n  (and a (and)))\n", All), xaf_st_unchanged("quote-delim-after-atom", "(def q2 (a)\n  (list a'(if c1 (if c2 1 2) 3)))\n", All), xaf_st_cmt_ok(
            "head-item-comment-preserved",
            "(def ; head-cmt\n  f (x)\n  (let ((a x))\n    (let ((b a))\n      b)))\n",
            All
        ), xaf_st_cmt_ok(
            "elseif-els-eol-and-trail-order",
            "(def f (x)\n  (if (= x 1)\n    10 ; thn1\n    (if (= x 2)\n      20\n      30 ; inner-els\n      ; inner-trail\n      ) ; els-eol\n    ; outer-trail\n    ))\n",
            All
        ), xaf_st_cmt_ok(
            "let-bnds-eol-and-trail-order",
            "(def f (x)\n  (let ((a x)) ; outer-bnds-eol\n    (let ((b a)) ; inner-bnds-eol\n      (+ a b)\n      ; inner-trail\n      )\n    ; outer-trail\n    ))\n",
            All
        ), xaf_st_cmt_ok(
            "thread-bnds-eol-and-trail-preserved",
            "(def f (acc)\n  (let ((buf (g1 acc))) ; b1-eol\n    (let ((buf (g2 buf))) ; b2-eol\n      (g3 buf)\n      ; t-inner\n      )\n    ; t-outer\n    ))\n",
            All
        ), xaf_st_cmt_ok(
            "if-and-andor-comments-preserved",
            "(def f (a b c)\n  (list\n    (if a ; tst1-eol\n      (if b ; tst2-eol\n        42\n        nil)\n      nil)\n    (and a (and ; spliced-hd\n      b c ; inner-trail\n      ) ; outer-trail\n      )))\n",
            All
        ), xaf_all_pass([xaf_st_cmt_ok("nested-quote-comment", "(def nq ()\n  ' ; q1\n  'a)\n", All), xaf_st_parse_err("reject-dotted-vec", "(def dv () #(1 . 2))\n", All)]), xaf_st_cmt_ok(
            "cond-test-leading-comment",
            "(def f (x)\n  (if\n    ;; tst-lead\n    (= x 1)\n    10\n    (if (= x 2) 20 30)))\n",
            All
        ), xaf_st_unchanged(
            "skip-const-vec-literal",
            "(def main ()\n  #((let ((a 1)) (let ((b 2)) (+ a b))) (if a 1 (if b 2 3))))\n",
            All
        ), xaf_st_case(
            "preserve-contracts-no-cond",
            "(def f ((x int)) -> int\n  (ensures (if (> x 0) (> result 0) (if (< x 0) (< result 0) (= result 0))))\n  (let ((a x))\n    (let ((b a))\n      b)))\n",
            "(def f ((x int)) -> int\n  (ensures (if (> x 0) (> result 0) (if (< x 0) (< result 0) (= result 0))))\n  (let* ((a x)\n         (b a))\n    b))\n",
            All
        ), xaf_st_case(
            "no-peel-unique-producer",
            "(def- consume ((v !vec)) -> !vec v)\n(def main ()\n  (let* ((a (consume (vec 1 2 3)))\n         (b (g a)))\n    (h b)))\n",
            "(def- consume ((v !vec)) -> !vec v)\n(def main ()\n  (->> (consume (vec 1 2 3))\n    g\n    h))\n",
            All
        ), xaf_st_case(
            "no-peel-unique-param",
            "(def- consume ((v !vec)) -> !vec v)\n(def use-v ((v !vec))\n  (let* ((a (consume v))\n         (b (g a)))\n    (h b)))\n",
            "(def- consume ((v !vec)) -> !vec v)\n(def use-v ((v !vec))\n  (->> (consume v)\n    g\n    h))\n",
            All
        ), xaf_st_case(
            "no-thread-when-shadowed",
            "(def f ((->> i64) (x i64)) -> i64\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (- b 3))))\n(def g (x)\n  (let* ((->> 1)\n         (a (g1 x))\n         (b (g2 a)))\n    (g3 b)))\n",
            "(def f ((->> i64) (x i64)) -> i64\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (- b 3)))\n(def g (x)\n  (let* ((->> 1)\n         (a (g1 x))\n         (b (g2 a)))\n    (g3 b)))\n",
            All
        ), xaf_st_unchanged(
            "no-letstar-when-shadowed",
            "(def f (let* x)\n  (let ((a x))\n    (let ((b a))\n      (+ a b))))\n",
            All
        ), xaf_st_unchanged(
            "no-cond-and-thread-in-match-shadow",
            "(def g (x a b y)\n  (list\n    (match x\n      ((Mk cond) (if a 1 (if b 2 3))))\n    (match x\n      ((Mk and) (if a (if b 1 nil) nil)))\n    (match x\n      ((Mk ->>) (let* ((p (g1 y)) (q (g2 p))) (g3 q))))))\n",
            All
        ), xaf_st_case(
            "preserve-quasiquote-unquote-splice",
            "(def qq (x xs)\n  (let ((a x))\n    (let ((b `(1 ,a ,@xs)))\n      b)))\n",
            "(def qq (x xs)\n  (let* ((a x)\n         (b `(1 ,a ,@xs)))\n    b))\n",
            All
        ), xaf_st_unchanged(
            "preserve-defmacro-and-calls",
            "(defmacro my-let-ok (bnds &rest body)\n  `(let ((r# ,(car bnds))) (if r# (progn ,@body) nil)))\n(def f (x)\n  (my-let-ok (x) (let ((a 1)) (let ((b 2)) (+ a b)))))\n",
            All
        ), xaf_st_unchanged(
            "no-thread-user-macro-call",
            "(defmacro mstep (x) `(+ ,x 1))\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (mstep b)))\n    (g2 b)))\n",
            All
        ), xaf_st_unchanged(
            "no-thread-mod-qualified-and-aliased-macro",
            "(module mm (export mstep) (defmacro mstep (x) `(+ ,x 1)))\n(import mm :as a)\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (mm/mstep b)))\n    (g2 b)))\n(def g (acc)\n  (let* ((b (g1 acc))\n         (b (a/mstep b)))\n    (g2 b)))\n",
            All
        ), xaf_st_unchanged(
            "no-thread-external-import-call",
            "(import extmod)\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (extmod/mstep b)))\n    (g2 b)))\n",
            All
        ), xaf_st_case(
            "mod-private-macro-does-not-leak",
            "(module mm (defmacro step (x) `(+ ,x 1)))\n(def step (x) (+ x 1))\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (step b)))\n    (g2 b)))\n",
            "(module mm (defmacro step (x) `(+ ,x 1)))\n(def step (x) (+ x 1))\n(def f (acc)\n  (->> acc\n    g1\n    step\n    g2))\n",
            All
        ), xaf_st_case(
            "bar-symbols-with-delimiters-kept-verbatim",
            "(def f (x)\n  (let ((a |x ; y|))\n    (let ((b (g |)| |\"| a)))\n      (+ a b))))\n",
            "(def f (x)\n  (let* ((a |x ; y|)\n         (b (g |)| |\"| a)))\n    (+ a b)))\n",
            All
        ), xaf_st_case(
            "bar-symbol-mentions-its-plain-name",
            "(def f (x)\n  (let* ((a (f1 x))\n         (b (g1 |a| a)))\n    (h b)))\n",
            "(def f (x)\n  (let* ((a (f1 x))\n         (b (g1 |a| a)))\n    (h b)))\n",
            All
        ), xaf_st_case(
            "multiline-bar-symbol-never-reindented",
            "(def f (x)\n  (let ((a |p;\n  q|))\n    (let ((b a))\n      (+ a b))))\n",
            "(def f (x)\n  (let* ((a |p;\n  q|)\n         (b a))\n    (+ a b)))\n",
            All
        ), case al_truthy(xaf_st_cmt_ok("comment-after-bar-with-quote", "(def f (x)\n  (list |a\"b| x)) ; real\n", All)) of
            true ->
                case al_truthy(begin
                    S = " \t\r\npre|mid ; first  \r\n|escaped\\|;inside| ; second\n\"escaped\\\";inside\nnext\" ; third\n",
                    Ok = (xaf_collect_cmts_loop(S, 0, al_len(S), nil) =:= ["; first", "; second", "; third"]),
                    case al_truthy(Ok) of
                        true -> true;
                        false ->
                            print("[FAIL] comment scanner token boundaries"),
                            nil
                    end
                end) of
                    true ->
                        case al_truthy(xaf_st_parse_err("reject-unterminated-bar", "(def f () |abc)\n", All)) of
                            true ->
                                xaf_st_parse_err("reject-dotted-vec-after-bar", "(def f () #(|a| . 2))\n", All);
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end, case al_truthy(xaf_st_case(
            "dot-is-ordinary-unless-penultimate-in-list",
            "(def f () (list '(. a) '(a . b c) #(. 1) '(a . b) '|.| '.))\n",
            "(def f () (list '(. a) '(a . b c) #(. 1) '(a . b) '|.| '.))\n",
            All
        )) of
            true ->
                xaf_st_cmt_ok("comment-between-dot-and-tail", "(def f () '(a . ; c\n b))\n", All);
            false -> nil
        end, begin
            Ok_1 = case al_truthy(xaf_atom_is_num_p("1.5")) of
                true ->
                    case al_truthy(xaf_atom_is_num_p("+1.5")) of
                        true ->
                            case al_truthy(xaf_atom_is_num_p("-0.0")) of
                                true ->
                                    case al_truthy(xaf_atom_is_num_p("1e5")) of
                                        true ->
                                            case al_truthy(xaf_atom_is_num_p("2E-3")) of
                                                true ->
                                                    case al_truthy(xaf_atom_is_num_p("-5")) of
                                                        true ->
                                                            case al_truthy(xaf_atom_is_num_p("5")) of
                                                                true ->
                                                                    ((not al_truthy(xaf_atom_is_num_p("+5"))) andalso
                                                                        (not al_truthy(xaf_atom_is_num_p("1."))) andalso
                                                                        (not al_truthy(xaf_atom_is_num_p(".5"))) andalso
                                                                        (not al_truthy(xaf_atom_is_num_p("1abc"))) andalso
                                                                        (not al_truthy(xaf_atom_is_num_p("-"))) andalso
                                                                        (not al_truthy(xaf_atom_is_num_p("1e"))) andalso
                                                                        (not al_truthy(xaf_atom_is_num_p("1.2.3"))) andalso
                                                                        (not al_truthy(xaf_atom_is_num_p("0x1f"))) andalso
                                                                        (not al_truthy(xaf_atom_is_num_p("1e+"))));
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
            print(
                (case al_truthy(Ok_1) of
                    true -> "  [PASS] ";
                    false -> "[FAIL] "
                end ++ "number-grammar-matches-reader")
            ),
            Ok_1
        end, begin
            Ok_2 = ((xaf_bar_low("|X|") =:= "x") andalso
                (xaf_bar_low("|nil|") =:= "|nil") andalso
                (xaf_bar_low("|T|") =:= "t") andalso
                (xaf_bar_low("|12|") =:= "|12") andalso
                (xaf_bar_low("||") =:= "|") andalso
                (xaf_bar_low("|.|") =:= "|.") andalso
                (xaf_bar_low("|\\|12|") =:= "||12") andalso
                (xaf_bar_low("|\\|nil|") =:= "||nil") andalso
                (xaf_bar_low("|\\|.|") =:= "||.") andalso
                (xaf_bar_low("|\\||") =:= "||") andalso
                (xaf_bar_low("|\"foo\"|") =:= "|\"foo\"") andalso
                (xaf_bar_low("|\\|\"foo\"|") =:= "||\"foo\"") andalso
                (xaf_bar_low("|\"|") =:= "|\"") andalso
                (xaf_bar_low("|a\\|b|") =:= "a|b") andalso
                (xaf_bar_low("|a\\nb|") =:= "a\nb")),
            print(
                (case al_truthy(Ok_2) of
                    true -> "  [PASS] ";
                    false -> "[FAIL] "
                end ++ "bar-symbol-keys")
            ),
            Ok_2
        end, xaf_st_case(
            "no-thread-kw-macro-and-compiler-macros",
            "(def f (ctx x)\n  (let* ((mx (g1 x))\n         (nctx (xa-fnctx-upd ctx :slot 1 :maxslot mx)))\n    (cons 0 nctx)))\n(def g (obj x)\n  (let* ((v (h1 x))\n         (o2 (ext-upd obj :field v)))\n    (h2 o2)))\n",
            "(def f (ctx x)\n  (let* ((mx (g1 x))\n         (nctx (xa-fnctx-upd ctx :slot 1 :maxslot mx)))\n    (cons 0 nctx)))\n(def g (obj x)\n  (let* ((v (h1 x))\n         (o2 (ext-upd obj :field v)))\n    (h2 o2)))\n",
            All
        ), case al_truthy(xaf_st_case(
            "no-capture-quasiquote-quote-unquote-let",
            "(def f (a)\n  (let ((a 1) (b `',a))\n    (let ((c (+ a b)))\n      c)))\n",
            "(def f (a)\n  (let ((a 1) (b `',a))\n    (let ((c (+ a b)))\n      c)))\n",
            All
        )) of
            true ->
                case al_truthy(xaf_st_case(
                    "no-capture-nested-quasiquote-quote-unquote",
                    "(def f (a)\n  (let ((a 1) (b ``',,a))\n    (let ((c (+ a b)))\n      c)))\n",
                    "(def f (a)\n  (let ((a 1) (b ``',,a))\n    (let ((c (+ a b)))\n      c)))\n",
                    All
                )) of
                    true ->
                        xaf_st_case(
                            "no-capture-explicit-quasiquote-quote-unquote",
                            "(def f (a)\n  (let ((a 1) (b (quasiquote (quote (unquote a)))))\n    (let ((c (+ a b)))\n      c)))\n",
                            "(def f (a)\n  (let ((a 1) (b (quasiquote (quote (unquote a)))))\n    (let ((c (+ a b)))\n      c)))\n",
                            All
                        );
                    false -> nil
                end;
            false -> nil
        end, case al_truthy(xaf_st_case(
            "no-thread-quasiquote-quote-unquote",
            "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 `',a b)))\n",
            "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 `',a b)))\n",
            All
        )) of
            true ->
                xaf_st_case(
                    "no-thread-nested-quasiquote-quote-unquote",
                    "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 ``',,a b)))\n",
                    "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 ``',,a b)))\n",
                    All
                );
            false -> nil
        end, xaf_st_case(
            "param-uniq-containers-no-thread",
            "(def f ((v (!vec i64)) (m (!map str i64)) (p (pvec i64))) -> (!vec i64)\n  (let* (((u (!vec i64)) (vec-set v 0 (map-get-or m \"a\" 0)))\n         (x (pvec-get-or p 0 (vec-get-or u 0 (list-head-or nil 1)))))\n    (vec-set u 0 x)))\n",
            "(def f ((v (!vec i64)) (m (!map str i64)) (p (pvec i64))) -> (!vec i64)\n  (let* (((u (!vec i64)) (vec-set v 0 (map-get-or m \"a\" 0)))\n         (x (pvec-get-or p 0 (vec-get-or u 0 (list-head-or nil 1)))))\n    (vec-set u 0 x)))\n",
            All
        ), xaf_st_case(
            "stdlib-helpers-and-macros-exports",
            "(import macros)\n(def f (s m)\n  (let-result ((forms (parse-lisp-result s)))\n    (let-some ((v (map-get-opt m \"k\")))\n      (cons v forms))))\n",
            "(import macros)\n(def f (s m)\n  (let-result ((forms (parse-lisp-result s)))\n    (let-some ((v (map-get-opt m \"k\")))\n      (cons v forms))))\n",
            All
        ), case al_truthy(xaf_st_case(
            "preserve-shebang-line-on-rewrite",
            "#!/usr/bin/env alien-run\n;; doc\n(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n",
            "#!/usr/bin/env alien-run\n;; doc\n(def f (x)\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (+ a b)))\n",
            All
        )) of
            true ->
                case al_truthy(xaf_st_case(
                    "preserve-shebang-blank-and-weird-chars",
                    "#!/usr/bin/env -S alien-run ; \"quote |bar\n\n; real comment\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n",
                    "#!/usr/bin/env -S alien-run ; \"quote |bar\n\n; real comment\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n",
                    All
                )) of
                    true ->
                        case al_truthy(xaf_st_case(
                            "preserve-shebang-only-no-newline",
                            "#!/usr/bin/env alien-run",
                            "#!/usr/bin/env alien-run",
                            All
                        )) of
                            true ->
                                case al_truthy(xaf_st_case(
                                    "no-promote-leading-space-hashbang-atom",
                                    " #!/bin/sh\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n",
                                    "|#!/bin/sh|\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n",
                                    All
                                )) of
                                    true ->
                                        case al_truthy(xaf_st_case(
                                            "no-promote-leading-nl-hashbang-atom-with-bar-bs",
                                            "\n#!a|b\\c ; note\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n",
                                            "|#!a\\|b\\\\c| ; note\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n",
                                            All
                                        )) of
                                            true ->
                                                xaf_st_parse_err("reject-shebang-after-space-with-unclosed", " #!/bin/sh (\n(def f () 1)\n", All);
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end, xaf_st_atomic_guards(), xaf_st_shebang_eof_stdout(), xaf_st_cli_discovery_modes(), xaf_run_fold_self_tests(), xaf_run_discover_self_tests(), xaf_run_audit_regression_tests(), xaf_run_wave2_typing_self_tests(), xaf_run_n08_n09_self_tests(), xaf_run_wave_t7_self_tests(), xaf_run_wave_t9a_self_tests(), xaf_run_wave_t9b_self_tests(), xaf_run_wave_t9c_self_tests(), xaf_run_wave_t11_self_tests()]
    ),
    case al_truthy(Ok_3) of
        true ->
            print("[PASS] alien-fmt self-test: 242/242 cases passed"),
            0;
        false ->
            print("[FAIL] alien-fmt self-test failed"),
            error("alien-fmt self-test failed")
    end.

%% Write formatted source bytes directly to stdout (fd 1) without appending an extraneous trailing newline.
% !caps: !io
% -spec xaf_write_stdout(string()) -> any().
xaf_write_stdout(S) ->
    case (al_len(S) =:= 0) of
        true -> nil;
        false -> write_stdout(S)
    end.

%% Check via shell test whether a path is a symlink or non-regular file so `-i` refuses to clobber it.
% !caps: !exec
% -spec xaf_not_regular_p(string()) -> boolean().
xaf_not_regular_p(Path) ->
    Ex = sys_exec(
        ["/bin/sh", "-c", "if [ -L \"$1\" ] || [ ! -f \"$1\" ]; then exit 0; else exit 1; fi", "_", Path],
        ""
    ),
    (al_nth(0, Ex) =:= 0).

%% POSIX shell prelude shared with alien/alien-run (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
%% runs GNU `stat -c FMT` or the BSD `stat -f` translation, `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`),
%% and `cp_mode` copies a mode (`chmod --reference`); the other helpers are unused here.
% -spec xaf_sh_portable_fns() -> string().
xaf_sh_portable_fns() ->
    "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; ".

%% Return the POSIX shell script that safely writes via temp-file + chmod + atomic rename with symlink/hardlink/RO guards.
% -spec xaf_atomic_script() -> string().
xaf_atomic_script() ->
    ("PATH=/usr/bin:/bin; " ++ xaf_sh_portable_fns() ++ "if [ -L \"$1\" ] || [ ! -f \"$1\" ]; then echo \"alien-fmt: refusing to overwrite symlink or non-regular file: $1\" >&2; exit 1; fi; if [ \"$(st %h -- \"$1\")\" != 1 ]; then echo \"alien-fmt: refusing to rewrite a file with multiple hard links (rename would break the link): $1\" >&2; exit 1; fi; case \"$(st %A -- \"$1\")\" in ??w*) ;; *) echo \"alien-fmt: refusing to overwrite a read-only file: $1\" >&2; exit 1;; esac; d=$(dirname -- \"$1\"); b=$(basename -- \"$1\"); t=$(mktemp -- \"$d/.${b}.fmt.XXXXXX\") || exit 1; cat > \"$t\" && cp_mode \"$1\" \"$t\" && mv_t \"$t\" \"$1\" || { rm -f -- \"$t\"; exit 1; }").

%% Atomically replace a regular file in place with formatted output via `xaf-atomic-script`.
% !caps: (!fs !exec)
% -spec xaf_write_atomic(string(), string()) -> boolean().
xaf_write_atomic(Path, Out) ->
    Ex = sys_exec(["/bin/sh", "-c", xaf_atomic_script(), "_", Path], Out),
    Rc = al_nth(0, Ex),
    case (Rc =:= 0) of
        true -> true;
        false -> error(("alien-fmt write error for " ++ Path ++ ": " ++ xaf_trim_right(al_nth(2, Ex))))
    end.

%% Format, check, or atomically rewrite each CLI input file while enforcing comment preservation.
% !caps: (!io !fs !exec)
% -spec xaf_process_files(xaf_strlist(), any(), any(), list(), integer()) -> integer().
xaf_process_files(Files, InPlace, CheckOnly, Flags, ChangedCnt) ->
    case (Files =:= nil orelse Files =:= []) of
        true ->
            case (al_truthy(CheckOnly) andalso (ChangedCnt > 0)) of
                true -> error(("alien-fmt --check: " ++ al_str(ChangedCnt) ++ " file(s) need formatting"));
                false -> 0
            end;
        false ->
            Path = al_car(Files),
            case (al_truthy(InPlace) andalso al_truthy(xaf_not_regular_p(Path))) of
                true -> error(("alien-fmt: refusing to format symlink or non-regular file in place: " ++ Path));
                false ->
                    Src = read_file(Path),
                    {values, Ok, Chg, Out} = xaf_format_source(Src, Flags),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> error(("alien-fmt parse error in " ++ Path ++ ": " ++ Chg));
                        false -> case ((not (Src =:= Out)) andalso (not al_truthy(xaf_check_comments_preserved(Src, Out)))) of
                            true -> error(("alien-fmt internal error: comment drift in " ++ Path));
                            false -> case al_truthy(CheckOnly) of
                                true -> case al_truthy(Chg) of
                                    true ->
                                        print(("[DIFF] " ++ Path)),
                                        xaf_process_files(al_cdr(Files), InPlace, CheckOnly, Flags, al_wrap((ChangedCnt + 1)));
                                    false -> xaf_process_files(al_cdr(Files), InPlace, CheckOnly, Flags, ChangedCnt)
                                end;
                                false -> case al_truthy(InPlace) of
                                    true -> case al_truthy(Chg) of
                                        true ->
                                            xaf_write_atomic(Path, Out),
                                            print(("[FMT] " ++ Path ++ " (" ++ al_str(al_len(Src)) ++ " -> " ++ al_str(al_len(Out)) ++ " B)")),
                                            xaf_process_files(al_cdr(Files), InPlace, CheckOnly, Flags, al_wrap((ChangedCnt + 1)));
                                        false -> xaf_process_files(al_cdr(Files), InPlace, CheckOnly, Flags, ChangedCnt)
                                    end;
                                    false -> HasMore = (not al_null(al_cdr(Files))),
                                    case (al_truthy(HasMore) andalso (al_len(Out) > 0) andalso (not (al_at(Out, -1) =:= 10))) of
                                        true -> xaf_write_stdout((Out ++ "\n"));
                                        false -> xaf_write_stdout(Out)
                                    end,
                                    xaf_process_files(al_cdr(Files), InPlace, CheckOnly, Flags, ChangedCnt)
                                end
                            end
                        end
                    end
            end
    end.

%% Collect all remaining arguments after `--` as literal file paths.
% -spec xaf_parse_cli_files(xaf_strlist(), xaf_strlist()) -> xaf_strlist().
xaf_parse_cli_files(Args, Files) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Files);
        false -> xaf_parse_cli_files(al_cdr(Args), al_cons(al_car(Args), Files))
    end.

%% Treat a following option as a missing discovery value, not as a prefix or number.
xaf_disc_value_missing_p(Args) ->
    case al_null(al_cdr(Args)) of
        true -> true;
        false ->
            Next = al_car(al_cdr(Args)),
            ((Next =:= "-i") orelse
                (Next =:= "-h") orelse
                ((al_len(Next) >= 2) andalso (al_at(Next, 0) =:= 45) andalso (al_at(Next, 1) =:= 45)))
    end.

%% Parse CLI flags (`-i`, `--check`, `--self-test`, `--no-*`, `--fold-*`, `--discover-*`) and file arguments.
%% Slot 6 of dcfg records explicit tuning (slots 4/5 track higher-order vs standard discovery), independently of the tuning values or the discovery mode.
xaf_parse_cli(Args, InPlace, CheckOnly, SelfTest, Flags, Dcfg, Files) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_vec([InPlace, CheckOnly, SelfTest, Flags, lists:reverse(Files), Dcfg]);
        false ->
            A = al_car(Args),
            case (A =:= "--") of
                true -> al_vec([InPlace, CheckOnly, SelfTest, Flags, xaf_parse_cli_files(al_cdr(Args), Files), Dcfg]);
                false -> case ((A =:= "-h") orelse (A =:= "--help")) of
                    true -> al_vec([help, nil, nil, Flags, nil, Dcfg]);
                    false -> case ((A =:= "-i") orelse (A =:= "--in-place")) of
                        true -> xaf_parse_cli(al_cdr(Args), true, CheckOnly, SelfTest, Flags, Dcfg, Files);
                        false -> case (A =:= "--check") of
                            true -> xaf_parse_cli(al_cdr(Args), InPlace, true, SelfTest, Flags, Dcfg, Files);
                            false -> case (A =:= "--self-test") of
                                true -> xaf_parse_cli(al_cdr(Args), InPlace, CheckOnly, true, Flags, Dcfg, Files);
                                false -> case (A =:= "--no-letstar") of
                                    true -> xaf_parse_cli(al_cdr(Args), InPlace, CheckOnly, SelfTest, al_put(Flags, 0, nil), Dcfg, Files);
                                    false -> case (A =:= "--no-thread") of
                                        true -> xaf_parse_cli(al_cdr(Args), InPlace, CheckOnly, SelfTest, al_put(Flags, 1, nil), Dcfg, Files);
                                        false -> case (A =:= "--no-cond") of
                                            true -> xaf_parse_cli(al_cdr(Args), InPlace, CheckOnly, SelfTest, al_put(Flags, 2, nil), Dcfg, Files);
                                            false -> case (A =:= "--no-and") of
                                                true -> xaf_parse_cli(al_cdr(Args), InPlace, CheckOnly, SelfTest, al_put(Flags, 3, nil), Dcfg, Files);
                                                false -> case (A =:= "--fold-macros") of
                                                    true -> xaf_parse_cli(al_cdr(Args), InPlace, CheckOnly, SelfTest, al_put(Flags, 4, true), Dcfg, Files);
                                                    false -> case (A =:= "--fold-discovered") of
                                                        true -> xaf_parse_cli(
                                                            al_cdr(Args),
                                                            InPlace,
                                                            CheckOnly,
                                                            SelfTest,
                                                            al_vec([nil, nil, nil, nil, true, true]),
                                                            Dcfg,
                                                            Files
                                                        );
                                                        false -> case (A =:= "--discover-macros") of
                                                            true -> xaf_parse_cli(
                                                                al_cdr(Args),
                                                                InPlace,
                                                                CheckOnly,
                                                                SelfTest,
                                                                Flags,
                                                                al_put(al_put(Dcfg, 0, true), 5, true),
                                                                Files
                                                            );
                                                            false -> case (A =:= "--discover-higher-order") of
                                                                true -> xaf_parse_cli(
                                                                    al_cdr(Args),
                                                                    InPlace,
                                                                    CheckOnly,
                                                                    SelfTest,
                                                                    Flags,
                                                                    al_put(al_put(Dcfg, 0, true), 4, true),
                                                                    Files
                                                                );
                                                                false -> case (A =:= "--discover-prefix") of
                                                                    true -> case al_truthy(xaf_disc_value_missing_p(Args)) of
                                                                        true -> al_vec(['usage-error', "--discover-prefix requires an argument", nil, Flags, nil, Dcfg]);
                                                                        false ->
                                                                            Pfx = al_car(al_cdr(Args)),
                                                                            case (not al_truthy(xaf_disc_valid_prefix_p(Pfx))) of
                                                                                true -> al_vec(['usage-error', ("invalid --discover-prefix: " ++ Pfx), nil, Flags, nil, Dcfg]);
                                                                                false ->
                                                                                    xaf_parse_cli(
                                                                                        al_cdr(al_cdr(Args)),
                                                                                        InPlace,
                                                                                        CheckOnly,
                                                                                        SelfTest,
                                                                                        Flags,
                                                                                        al_put(al_put(Dcfg, 1, Pfx), 6, true),
                                                                                        Files
                                                                                    )
                                                                            end
                                                                    end;
                                                                    false -> case ((A =:= "--discover-min-gain") orelse (A =:= "--discover-max")) of
                                                                        true -> case al_truthy(xaf_disc_value_missing_p(Args)) of
                                                                            true -> al_vec(['usage-error', (A ++ " requires an argument"), nil, Flags, nil, Dcfg]);
                                                                            false ->
                                                                                {values, Ok, V} = xaf_disc_parse_nonneg_int(al_car(al_cdr(Args))),
                                                                                case (Ok =:= nil orelse Ok =:= []) of
                                                                                    true -> al_vec(['usage-error', ("invalid " ++ A ++ ": " ++ al_car(al_cdr(Args))), nil, Flags, nil, Dcfg]);
                                                                                    false ->
                                                                                        Slot = case (A =:= "--discover-min-gain") of
                                                                                            true -> 2;
                                                                                            false -> 3
                                                                                        end,
                                                                                        xaf_parse_cli(
                                                                                            al_cdr(al_cdr(Args)),
                                                                                            InPlace,
                                                                                            CheckOnly,
                                                                                            SelfTest,
                                                                                            Flags,
                                                                                            al_put(al_put(Dcfg, Slot, V), 6, true),
                                                                                            Files
                                                                                        )
                                                                                end
                                                                        end;
                                                                        false -> case ((al_len(A) > 1) andalso (al_at(A, 0) =:= 45)) of
                                                                            true -> al_vec(['usage-error', ("unknown option: " ++ A), nil, Flags, nil, Dcfg]);
                                                                            false -> xaf_parse_cli(al_cdr(Args), InPlace, CheckOnly, SelfTest, Flags, Dcfg, al_cons(A, Files))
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

%% Return the one-line CLI usage summary for `alien-fmt`.
% -spec xaf_usage_line() -> string().
xaf_usage_line() ->
    "Usage: alien-fmt [--self-test | -i | --check | --discover-macros | --discover-higher-order] [--no-letstar] [--no-thread] [--no-cond] [--no-and] [--fold-macros | --fold-discovered] [--discover-prefix <pfx>] [--discover-min-gain <n>] [--discover-max <n>] [--] <file.aln ...>".

%% Print full CLI help text describing formatting, folding, and discovery options.
% !caps: !io
% -spec xaf_print_help() -> integer().
xaf_print_help() ->
    print(xaf_usage_line()),
    print("  -i, --in-place   Rewrite files in place (atomic rename; refuses symlinks, non-regular files,"),
    print("                   read-only files and files with more than one hard link)"),
    print("  --check          Report files that need formatting; exit 1 if any"),
    print("  --self-test      Run the built-in self-test"),
    print("  --fold-macros    Fold repeated shapes into lib/macros.aln (Tier 1) and in-file macros (Tier 2) calls"),
    print("  --fold-discovered  Fold the macros defined at the top of the input (see --discover-macros) back into the code"),
    print("  --discover-macros / --discover-higher-order  Choose one; cannot combine with -i, --check, or formatting flags"),
    print("  --discover-prefix <pfx>, --discover-min-gain <n>, --discover-max <n>  Tune macro discovery"),
    print("  --help, -h       Show this help message"),
    0.

%% Reports CLI usage errors without a Lisp backtrace.
% !caps: !io
% -spec xaf_cli_error(string()) -> integer().
xaf_cli_error(Msg) ->
    print_err(("alien-fmt: " ++ Msg ++ " (try --help)")),
    2.

%% Parse argv using shared CLI defaults; discovery tracks explicit mode/tuning even when values equal defaults.
xaf_cli_config(Args) ->
    xaf_parse_cli(
        Args,
        nil,
        nil,
        nil,
        al_vec([true, true, true, true, nil, nil]),
        al_vec([nil, "auto-mac-", 25, 15, nil, nil, nil]),
        nil
    ).

%% Reject combinations that would silently ignore a requested CLI action or setting.
xaf_cli_mode_error(InPlace, CheckOnly, SelfTest, Flags, Dcfg, Files) ->
    Formatting = case (not al_truthy(al_at(Flags, 0))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not al_truthy(al_at(Flags, 1))) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (not al_truthy(al_at(Flags, 2))) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (not al_truthy(al_at(Flags, 3))) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    al_at(Flags, 4)
                            end
                    end
            end
    end,
    Discovery = al_at(Dcfg, 0),
    Tuning = al_at(Dcfg, 6),
    case (al_truthy(SelfTest) andalso
        (al_truthy(InPlace) orelse
            al_truthy(CheckOnly) orelse
            al_truthy(Discovery) orelse
            al_truthy(Tuning) orelse
            al_truthy(Formatting) orelse
            (not (Files =:= nil orelse Files =:= [])))) of
        true -> "--self-test cannot be combined with formatting, discovery, or file arguments";
        false -> case (al_truthy(InPlace) andalso al_truthy(CheckOnly)) of
            true -> "-i/--in-place and --check are mutually exclusive";
            false -> case (al_truthy(al_at(Dcfg, 4)) andalso al_truthy(al_at(Dcfg, 5))) of
                true -> "--discover-macros and --discover-higher-order are mutually exclusive";
                false -> case (al_truthy(Tuning) andalso (not al_truthy(Discovery))) of
                    true -> "discovery tuning requires --discover-macros or --discover-higher-order";
                    false -> case (al_truthy(Discovery) andalso
                        (al_truthy(InPlace) orelse al_truthy(CheckOnly) orelse al_truthy(Formatting))) of
                        true -> "macro discovery cannot be combined with -i/--in-place, --check, or formatting flags";
                        false -> case ((Files =:= nil orelse Files =:= []) andalso
                            (al_truthy(InPlace) orelse
                                al_truthy(CheckOnly) orelse
                                al_truthy(Discovery) orelse
                                al_truthy(Formatting))) of
                            true -> "at least one input file is required";
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Check self-test conflicts at the parser boundary to avoid recursively invoking the self-test on failure.
xaf_st_self_test_conflict_p(Args) ->
    Cfg = xaf_cli_config(al_cons("--self-test", Args)),
    (xaf_cli_mode_error(
    al_at(Cfg, 0),
    al_at(Cfg, 1),
    al_at(Cfg, 2),
    al_at(Cfg, 3),
    al_at(Cfg, 5),
    al_at(Cfg, 4)
) =:= "--self-test cannot be combined with formatting, discovery, or file arguments").

%% Checks that discovery cannot mask a conflicting check, rewrite, fold, or self-test request.
% !caps: (!io !fs-ro !exec)
xaf_st_cli_discovery_modes() ->
    Self = sys_readlink("/proc/self/exe"),
    RCheck = sys_exec([Self, "--check", "--discover-macros", "unused.aln"], ""),
    RWrite = sys_exec([Self, "-i", "--discover-higher-order", "unused.aln"], ""),
    RFold = sys_exec([Self, "--fold-discovered", "--discover-macros", "unused.aln"], ""),
    RBoth = sys_exec([Self, "--discover-macros", "--discover-higher-order", "unused.aln"], ""),
    RReversed = sys_exec([Self, "--discover-higher-order", "--discover-macros", "unused.aln"], ""),
    RTuning = sys_exec([Self, "--discover-prefix", "foo", "unused.aln"], ""),
    REmpty = sys_exec([Self, "--check"], ""),
    Ok = case (al_nth(0, RCheck) =:= 2) of
        true ->
            case (string_find(al_nth(2, RCheck), "macro discovery cannot be combined", 0) >= 0) of
                true ->
                    case (al_nth(0, RWrite) =:= 2) of
                        true ->
                            case (string_find(al_nth(2, RWrite), "macro discovery cannot be combined", 0) >= 0) of
                                true ->
                                    case (al_nth(0, RFold) =:= 2) of
                                        true ->
                                            case (string_find(al_nth(2, RFold), "macro discovery cannot be combined", 0) >= 0) of
                                                true ->
                                                    case (al_nth(0, RBoth) =:= 2) of
                                                        true ->
                                                            case (string_find(al_nth(2, RBoth), "mutually exclusive", 0) >= 0) of
                                                                true ->
                                                                    case (al_nth(0, RReversed) =:= 2) of
                                                                        true ->
                                                                            case (al_nth(2, RReversed) =:= al_nth(2, RBoth)) of
                                                                                true ->
                                                                                    case (al_nth(0, RTuning) =:= 2) of
                                                                                        true ->
                                                                                            case (string_find(al_nth(2, RTuning), "discovery tuning requires", 0) >= 0) of
                                                                                                true ->
                                                                                                    case al_truthy(xaf_st_self_test_conflict_p(["--discover-macros"])) of
                                                                                                        true ->
                                                                                                            case al_truthy(xaf_st_self_test_conflict_p(["--no-letstar"])) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xaf_st_self_test_conflict_p(["--discover-prefix", "foo"])) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xaf_st_self_test_conflict_p(["--discover-min-gain", "25"])) of
                                                                                                                                true ->
                                                                                                                                    ((al_nth(0, REmpty) =:= 2) andalso
                                                                                                                                        (string_find(al_nth(2, REmpty), "at least one input file is required", 0) >= 0));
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
    print(
        (case al_truthy(Ok) of
            true -> "  [PASS] ";
            false -> "[FAIL] "
        end ++ "cli-discovery-modes-and-empty-check")
    ),
    Ok.

%% Top-level `alien-fmt` CLI entrypoint dispatching help, self-test, macro discovery, and file formatting.
% !caps: (!io !fs !exec !try)
% -spec xa_cli_main() -> integer().
xa_cli_main() ->
    Argv = sys_argv(),
    Args = case (Argv =:= nil orelse Argv =:= []) of
        true -> nil;
        false -> al_cdr(Argv)
    end,
    Cfg = xaf_cli_config(Args),
    InPlace = al_at(Cfg, 0),
    CheckOnly = al_at(Cfg, 1),
    SelfTest = al_at(Cfg, 2),
    Flags = al_at(Cfg, 3),
    Files = al_at(Cfg, 4),
    Dcfg = al_at(Cfg, 5),
    case (InPlace =:= help) of
        true -> xaf_print_help();
        false -> case (InPlace =:= 'usage-error') of
            true -> xaf_cli_error(CheckOnly);
            false -> Err = xaf_cli_mode_error(InPlace, CheckOnly, SelfTest, Flags, Dcfg, Files),
            case al_truthy(Err) of
                true -> xaf_cli_error(Err);
                false -> case al_truthy(SelfTest) of
                    true -> xaf_run_self_test();
                    false -> case (Files =:= nil orelse Files =:= []) of
                        true -> print(xaf_usage_line()),
                        0;
                        false -> case al_truthy(al_at(Dcfg, 0)) of
                            true -> xaf_discover_files(Files, Dcfg);
                            false -> xaf_process_files(Files, InPlace, CheckOnly, Flags, 0)
                        end
                    end
                end
            end
        end
    end.

al_toplevel() ->
    xaf_define_parse_add(nil, 'xaf-parse-add-fast', 'xaf-parse-loop'),
    xaf_define_parse_loop(nil, 'xaf-parse-loop', 'xaf-parse-add-fast'),
    xaf_define_parse_add(true, 'xaf-parse-one-add', 'xaf-parse-one-loop'),
    xaf_define_parse_loop(true, 'xaf-parse-one-loop', 'xaf-parse-one-add').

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

al_list_head_or(nil, D) -> D;
al_list_head_or([], D) -> D;
al_list_head_or([H | _], _) -> H;
al_list_head_or(_, _) -> erlang:error(badarg).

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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

